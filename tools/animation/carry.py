"""Weapon-ready carry for the upper body over captured locomotion: polearm across the front,
or bow up with the draw hand on the string.

    python tools/animation/carry.py --mode polearm --blend warrior_2h.blend --weapon MainHand_Sparth \
        --clips sword_idle,walk_heavy,run_heavy --out warrior_carry.blend
    python tools/animation/carry.py --mode bow --blend hero_keyed.blend \
        --clips idle,walk,run_jog_100style --out hero_bow_ready.blend

The legs, hips and trunk keep the captured motion; only the arms (and for the bow a part
of the trunk turn) are replaced, in the chest's frame, so the weapon still bobs and
twists with the stride. Writes "<clip>_carry" (polearm) or "<clip>_bowready" (bow).

- polearm: the main hand holds the shaft in front of the belly, the head points up and
  forward across to the main-hand side, the off hand holds lower toward the butt on the
  other side (the off-hand pose on the shaft comes from two_hand.py's grip target).
- bow: the bow arm holds the bow low in front, tipped forward; the draw hand rests on the
  string with the fingers hooked, ready to draw (M, 2026-12-20).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402
import keyed_motion  # noqa: E402
from key_bow import UP, curl, frame3, hand_axes, turn_about, two_bone  # noqa: E402

FWD = Vector((0, -1, 0))
RIGHT = FWD.cross(UP)  # -X


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=("polearm", "bow", "axeshield", "daggers", "wand"), required=True)
    p.add_argument("--blend", required=True)
    p.add_argument("--clips", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--spacing", type=float, default=0.38, help="polearm: metres between the hands")
    p.add_argument("--butt", type=float, default=0.10,
                   help="polearm: lower (left) hand's distance from the haft's end; axeshield: the hand's")
    p.add_argument("--bow-style", choices=("hang", "ready"), default="hang")
    p.add_argument("--tilt", type=float, default=35.0, help="daggers: degrees the blade leans from the knuckle line toward the fingers")
    p.add_argument("--shield", default="OffHand_Targe", help="axeshield: the forearm shield")
    p.add_argument("--casts", default="", help="wand: spell clips to mirror onto the wand hand")
    p.add_argument("--guard", default="", help="axeshield: attack clips that keep the main arm and get the shield guard")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def chest_frame(pb):
    """Chest position and a yaw-only frame (forward, right) that turns with the UpperChest."""
    m = pb["UpperChest"].matrix
    side = m.to_3x3() @ Vector((1, 0, 0))
    side.z = 0
    side.normalize()
    fwd = side.cross(UP)
    if fwd.dot(FWD) < 0:
        fwd, side = -fwd, -side
    return pb["UpperChest"].head.copy(), fwd, fwd.cross(UP)


def bake_clip(rig, base, name, pose_fn):
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    f0, f1 = (int(x) for x in base.frame_range)
    poses = []
    for f in range(f0, f1 + 1):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(f)
        vl.update()
        pose_fn()
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    act = base.copy()
    act.name = name
    act.use_fake_user = True
    rig.animation_data.action = act
    prev = {}
    for i, p in enumerate(poses):
        sc.frame_set(f0 + i)
        for b in pb:
            b.matrix_basis = p[b.name]
            q = b.rotation_quaternion
            if b.name in prev and q.dot(prev[b.name]) < 0:
                b.rotation_quaternion = -q
            prev[b.name] = b.rotation_quaternion.copy()
            b.keyframe_insert("rotation_quaternion", frame=f0 + i, group=b.name)
    print(f"  {name}: {len(poses)} frames")


def rest_hands(rig):
    """Each hand's rest matrix, knuckle point, knuckle line and palm normal."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    out = {}
    for side in ("Left", "Right"):
        k, across, palm = hand_axes(pb, side)
        out[side] = (pb[side + "Hand"].matrix.copy(), k, across, palm)
    return out


def place_hand(pb, side, rest, across_t, palm_t, knuckle_t, pole):
    """Put a hand with its knuckle line along across_t, palm facing palm_t and knuckles at
    knuckle_t; the arm reaches it with the two-bone IK (elbow toward pole)."""
    m0, k0, across0, palm0 = rest[side]
    rot = frame3(across_t, palm_t) @ frame3(across0, palm0).transposed()
    m = (rot @ m0.to_3x3()).to_4x4()
    m.translation = knuckle_t - rot @ (k0 - m0.translation)
    two_bone(pb, side, m.translation, pole)
    pb[side + "Hand"].matrix = m
    bpy.context.view_layer.update()


def knuckles_for(side, across, palm, shaft_pt, r):
    """Knuckle point that puts a shaft of radius r (through shaft_pt) in the palm."""
    hand_dir = palm.cross(across) if side == "Right" else across.cross(palm)
    return shaft_pt - palm * (r + grip.PALM) + hand_dir.normalized() * 0.012


def shaft_geometry(weapon):
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)  # a long weapon: its main axis is the shaft
    t = [(p - centroid).dot(d) for p in verts]
    lo, hi = min(t), max(t)

    def spread(sel):
        pts = [p for p, x in zip(verts, t) if sel(x)]
        return max((((p - centroid) - d * (p - centroid).dot(d)).length for p in pts), default=0.0)

    to_head = d if spread(lambda x: x > hi - 0.35) > spread(lambda x: x < lo + 0.35) else -d
    tt = [(p - centroid).dot(to_head) for p in verts]
    top = max(tt)
    head_pts = [p for p, x in zip(verts, tt) if x > top - 0.35]
    hc = sum(head_pts, Vector()) / len(head_pts)
    blade = (hc - centroid) - to_head * (hc - centroid).dot(to_head)
    return centroid, to_head, blade.normalized(), min(tt)


def reseat(rig, weapon, rest, butt, r):
    """Re-seat a hafted weapon in the right hand the way a hammer grip holds an axe: haft
    along the knuckle line (thumb toward the head), blade in line with the knuckles, the
    hand `butt` metres from the end of the haft. Returns the fitted finger rotations."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    m0, k0, across0, palm0 = rest["Right"]
    hand_dir0 = palm0.cross(across0).normalized()
    centroid, to_head, blade, t_butt = shaft_geometry(weapon)
    q = centroid + to_head * (t_butt + butt)
    seat = k0 - hand_dir0 * 0.012 + palm0 * (r + grip.PALM)
    rot = frame3(across0, hand_dir0) @ frame3(to_head, blade).transposed()
    weapon.matrix_world = Matrix.Translation(seat) @ rot.to_4x4() @ Matrix.Translation(-q) @ weapon.matrix_world
    vl.update()
    for fb in [b for b in pb if b.name.startswith("Right") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    return grip.close_hand(rig, "Right", ("cyl", seat, across0, r))


def haft_radius(weapon):
    """Median distance of the haft's verts from its axis, over the 15 cm above the butt."""
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, to_head, _, t_butt = shaft_geometry(weapon)
    rs = sorted(((p - centroid) - to_head * (p - centroid).dot(to_head)).length
                for p in verts if (p - centroid).dot(to_head) < t_butt + 0.15)
    return rs[len(rs) // 2] if rs else 0.016


def shield_guard(rig, shield):
    """Returns a function that holds a forearm-strapped shield across the front of the
    chest: the forearm level and angled in toward the body's centre, the elbow out and
    down, the shield's face rolled to the front (slightly up), the hand a strap fist.
    This is the targe guard of sword-and-shield practice: the shield covers chin to belt
    on the off side and the weapon works over or round it."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    lo = pb["LeftLowerArm"]
    verts = [shield.matrix_world @ v.co for v in shield.data.vertices]
    c = sum(verts, Vector()) / len(verts)
    cov = Matrix(((0, 0, 0), (0, 0, 0), (0, 0, 0)))
    for p in verts:
        d = p - c
        for i in range(3):
            for j in range(3):
                cov[i][j] += d[i] * d[j]
    n = min_axis(cov)
    mid = (lo.head + lo.tail) / 2
    if (c - mid).dot(n) < 0:
        n = -n
    n_local = lo.matrix.to_3x3().transposed() @ n
    fist = bpy.data.actions.get("grip_" + shield.name)
    if fist:
        rig.animation_data.action = fist
        bpy.context.scene.frame_set(0)
        vl.update()
        fist_q = {b.name: b.rotation_quaternion.copy() for b in pb
                  if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)}
        rig.animation_data.action = None
    else:
        fist_q = grip.strap_fist(rig, "Left")

    def guard(chest, fwd, right):
        sl = pb["LeftUpperArm"].head.copy()
        wrist = chest + fwd * 0.42 - right * 0.02 - UP * 0.10
        two_bone(pb, "Left", wrist, sl - right * 0.30 - UP * 0.40 + fwd * 0.10)
        vl.update()
        axis = (lo.tail - lo.head).normalized()
        now = lo.matrix.to_3x3() @ n_local
        want = fwd + UP * 0.15
        now, want = now - axis * now.dot(axis), want - axis * want.dot(axis)
        ang = now.angle(want, 0.0)
        if now.cross(want).dot(axis) < 0:
            ang = -ang
        m = lo.matrix.copy()
        rm = Matrix.Rotation(ang, 3, axis) @ m.to_3x3()
        m2 = rm.to_4x4()
        m2.translation = m.translation
        lo.matrix = m2
        vl.update()
        pb["LeftHand"].matrix_basis = Matrix.Identity(4)
        for nme, qq in fist_q.items():
            pb[nme].rotation_quaternion = qq
        vl.update()

    return guard


def min_axis(cov):
    """Eigenvector of the smallest eigenvalue of a symmetric 3x3 (by inverse power steps)."""
    m = cov + Matrix.Identity(3) * 1e-9
    v = Vector((0.3, 0.5, 0.8))
    inv = m.inverted()
    for _ in range(60):
        v = (inv @ v).normalized()
    return v


def axeshield(rig, a):
    """One-handed weapon and forearm shield. The axe is re-seated in a hammer grip a hand's
    width from the end of the haft (thumb toward the head, edge in line with the knuckles),
    so the captured sword swings cut with the edge. Ready stance for idle and locomotion:
    shield guard across the chest, axe held at the right side in front of the hip, the
    haft rising forward with the edge to the front, ready to come over the shield.
    Attack clips listed in --guard keep their captured swing arm and get the shield guard
    on the other arm, so the shield never swings behind the back."""
    pb = rig.pose.bones
    weapon = bpy.data.objects[a.weapon]
    rest = rest_hands(rig)
    r = haft_radius(weapon)
    grips = reseat(rig, weapon, rest, a.butt, r)
    old = bpy.data.actions.get("grip_" + a.weapon)
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon)
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in grips.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    guard = shield_guard(rig, bpy.data.objects[a.shield])

    def frame():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        return chest, fwd, fwd.cross(UP)

    def ready():
        chest, fwd, right = frame()
        p = chest + right * 0.24 + fwd * 0.22 - UP * 0.40
        s_dir = (fwd * 0.30 + UP * 0.92 + right * 0.08).normalized()
        edge = (fwd - s_dir * fwd.dot(s_dir)).normalized()
        palm = s_dir.cross(edge).normalized()
        sr = pb["RightUpperArm"].head.copy()
        place_hand(pb, "Right", rest, s_dir, palm, knuckles_for("Right", s_dir, palm, p, r),
                   sr + right * 0.30 - UP * 0.30 - fwd * 0.30)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        guard(chest, fwd, right)

    def guard_only():
        guard(*frame())

    for clip in [c for c in a.clips.split(",") if c]:
        bake_clip(rig, bpy.data.actions[clip], clip + "_shieldready", ready)
    for clip in [c for c in a.guard.split(",") if c]:
        bake_clip(rig, bpy.data.actions[clip], clip + "_targe", guard_only)


def tilt_seat(rig, weapon, side, rest, tilt):
    """A dagger in an angled hammer grip: the handle runs diagonally across the palm, so
    the blade leaves the thumb side leaning `tilt` degrees from the knuckle line toward
    the fingers' direction (the way a fist really holds a short handle), instead of
    sticking straight out at 90 degrees to the forearm. Returns (fingers, haft radius)."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    m0, k0, across0, palm0 = rest[side]
    hand_dir0 = (palm0.cross(across0) if side == "Right" else across0.cross(palm0)).normalized()
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)
    ts = [(v - centroid).dot(d) for v in verts]
    if abs(min(ts) - (k0 - centroid).dot(d)) > abs(max(ts) - (k0 - centroid).dot(d)):
        d = -d  # d points from the handle end to the tip
    rs = sorted(((v - centroid) - d * (v - centroid).dot(d)).length
                for v in verts if abs((v - k0).dot(d)) < 0.03)
    r = min(max(rs[len(rs) // 2] if rs else 0.014, 0.010), 0.02)
    seat = k0 - hand_dir0 * 0.012 + palm0 * (r + grip.PALM)
    q = centroid + d * (seat - centroid).dot(d)
    want = across0 * math.cos(math.radians(tilt)) + hand_dir0 * math.sin(math.radians(tilt))
    rot = d.rotation_difference(want).to_matrix().to_4x4()
    weapon.matrix_world = Matrix.Translation(seat) @ rot @ Matrix.Translation(-q) @ weapon.matrix_world
    vl.update()
    for fb in [b for b in pb if b.name.startswith(side) and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    return grip.close_hand(rig, side, ("cyl", seat, want, r)), r


def hold_dagger(pb, rest, side, right, p, tip, pole, r, tilt, palm=None):
    """Place a hand holding a tilt_seat dagger: the handle centre at p, the blade pointing
    along tip, the palm facing palm (default: in toward the body's centre line)."""
    t = math.radians(tilt)
    if palm is None:
        palm = -right if side == "Right" else right
    tip = tip.normalized()
    palm = (palm - tip * palm.dot(tip)).normalized()
    sgn = -1 if side == "Right" else 1
    across = tip * math.cos(t) + palm.cross(tip) * math.sin(t) * sgn
    place_hand(pb, side, rest, across, palm, knuckles_for(side, across, palm, p, r), pole)


def daggers(rig, a):
    """Paired daggers. Both blades re-seated in an angled hammer grip (tilt_seat), then a
    knife-fighter's ready guard for idle and locomotion: hands up in front of the chest,
    the off hand leading ahead of the sternum, the main hand back by the ribs, elbows
    down and in, both points toward the target, palms facing in."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    grips, radius = {}, {}
    for side, name in (("Right", a.weapon), ("Left", a.shield)):
        g, radius[side] = tilt_seat(rig, bpy.data.objects[name], side, rest, a.tilt)
        print(f"  {name}: handle radius {radius[side]:.4f}")
        grips.update(g)
        old = bpy.data.actions.get("grip_" + name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new("grip_" + name)
        act.use_fake_user = True
        rig.animation_data.action = act
        for n, qq in g.items():
            pb[n].rotation_quaternion = qq
            pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)

    def hold(side, chest, fwd, right, p, tip, pole):
        hold_dagger(pb, rest, side, right, p, tip, pole, radius[side], a.tilt)

    def ready():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        right = fwd.cross(UP)
        sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
        to_w = Matrix((fwd, right, UP)).transposed()
        gl, gr = keyed_motion.GUARD_L, keyed_motion.GUARD_R
        hold("Left", chest, fwd, right, chest + to_w @ Vector(gl["p"]), to_w @ Vector(gl["t"]),
             sl - right * 0.25 - UP * 0.40)
        hold("Right", chest, fwd, right, chest + to_w @ Vector(gr["p"]), to_w @ Vector(gr["t"]),
             sr + right * 0.25 - UP * 0.40 - fwd * 0.10)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        vl.update()

    for clip in [c for c in a.clips.split(",") if c]:
        bake_clip(rig, bpy.data.actions[clip], clip + "_daggerready", ready)


def mirror_clip(rig, base, name):
    """Copy of a clip with left and right swapped (mirrored across the body's centre plane),
    so a captured off-hand cast becomes a main-hand cast. Each bone takes the mirrored
    rest-relative pose of its opposite: M_L = S M_R S (S Rest_R S)^-1 Rest_L."""
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    S = Matrix.Diagonal((-1, 1, 1, 1))
    rest = {b.name: b.bone.matrix_local.copy() for b in pb}

    def other(n):
        return "Right" + n[4:] if n.startswith("Left") else "Left" + n[5:] if n.startswith("Right") else n

    def depth(b):
        return len(b.parent_recursive)

    order = sorted(pb, key=depth)
    f0, f1 = (int(x) for x in base.frame_range)
    frames = []
    rig.animation_data.action = base
    for f in range(f0, f1 + 1):
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(f)
        vl.update()
        frames.append({b.name: b.matrix.copy() for b in pb})
    poses = []
    for mats in frames:
        rig.animation_data.action = None
        for b in order:
            o = other(b.name)
            b.matrix = S @ mats[o] @ S @ (S @ rest[o] @ S).inverted() @ rest[b.name]
            vl.update()
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    act = base.copy()
    act.name = name
    act.use_fake_user = True
    rig.animation_data.action = act
    prev = {}
    for i, p in enumerate(poses):
        sc.frame_set(f0 + i)
        for b in pb:
            b.matrix_basis = p[b.name]
            q = b.rotation_quaternion
            if b.name in prev and q.dot(prev[b.name]) < 0:
                b.rotation_quaternion = -q
            prev[b.name] = b.rotation_quaternion.copy()
            b.keyframe_insert("rotation_quaternion", frame=f0 + i, group=b.name)
            if b.name == "Hips":
                b.keyframe_insert("location", frame=f0 + i, group=b.name)
    print(f"  {name}: mirrored {len(poses)} frames")
    return act


def wand(rig, a):
    """Wand and focus. The wand is re-seated like a baton (handle diagonal in the fist,
    the shaft leaving past the index knuckle, tilt 60 degrees), so with a straight wrist
    it points where the arm points. Ready stance: wand low in front of the right hip
    pointing ahead and down, focus held palm-up in front of the stomach. Casts: the
    captured off-hand spell clips are mirrored so the wand hand casts; while the arm
    reaches out the wand is turned to point along the reach at the target, and the off
    hand holds the focus up in front of the chest, feeding the spell."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    g, r = tilt_seat(rig, bpy.data.objects[a.weapon], "Right", rest, a.tilt)
    old = bpy.data.actions.get("grip_" + a.weapon)
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon)
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in g.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    focus = bpy.data.objects[a.shield]
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    fk, facr, fpalm = hand_axes(pb, "Left")
    fc = sum((focus.matrix_world @ v.co for v in focus.data.vertices), Vector()) / len(focus.data.vertices)
    ball = fc - fk  # orb centre from the knuckles, rest pose
    m0 = pb["LeftHand"].matrix.to_3x3()
    ball_local = m0.transposed() @ ball
    upper = (pb["RightLowerArm"].head - pb["RightUpperArm"].head).length
    lower = (pb["RightHand"].head - pb["RightLowerArm"].head).length

    def frame():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        return chest, fwd, fwd.cross(UP)

    def hold_focus(chest, fwd, right, lift):
        # palm up, knuckle line pointing ahead, orb centre in front of the stomach or chest
        orb = chest + fwd * (0.30 + 0.08 * lift) - right * 0.10 + UP * (-0.22 + 0.22 * lift)
        across, palm = fwd, UP
        rot = frame3(across, palm) @ frame3(facr, fpalm).transposed()
        knuckle = orb - rot @ m0 @ ball_local
        place_hand(pb, "Left", rest, across, palm, knuckle,
                   pb["LeftUpperArm"].head - right * 0.30 - UP * 0.40 - fwd * 0.10)

    def ready():
        chest, fwd, right = frame()
        hold_dagger(pb, rest, "Right", right, chest + fwd * 0.22 + right * 0.20 - UP * 0.36,
                    fwd * 0.85 - UP * 0.45 + right * 0.1, pb["RightUpperArm"].head + right * 0.3 - UP * 0.3 - fwd * 0.3,
                    r, a.tilt)
        hold_focus(chest, fwd, right, 0.0)

    def cast():
        chest, fwd, right = frame()
        sh = pb["RightUpperArm"].head
        hand = pb["RightHand"].head.copy()
        ext = (hand - sh).length / (upper + lower)
        w = min(1.0, max(0.0, (ext - 0.55) / 0.35))
        w = w * w * (3 - 2 * w)
        reach = (hand - sh).normalized()
        down = (fwd * 0.85 - UP * 0.45).normalized()
        tip = down.slerp((reach + fwd).normalized(), w)
        k, across, palm = hand_axes(pb, "Right")
        hd = palm.cross(across).normalized()
        seat = k - hd * 0.012 + palm * (r + grip.PALM)
        hold_dagger(pb, rest, "Right", right, seat, tip, sh + right * 0.3 - UP * 0.4 - fwd * 0.2, r, a.tilt)
        hold_focus(chest, fwd, right, 1.0)

    for clip in [c for c in a.clips.split(",") if c]:
        bake_clip(rig, bpy.data.actions[clip], clip + "_wandready", ready)
    for clip in [c for c in a.casts.split(",") if c]:
        m = mirror_clip(rig, bpy.data.actions[clip], clip + "_mirror")
        bake_clip(rig, m, clip + "_wand", cast)
        bpy.data.actions.remove(m)


def polearm(rig, a):
    """Two-handed guard (keyed_motion.GUARD, the classic ARPG barbarian hold M asked for on
    2026-12-20): left hand low near the butt in front of the stomach, right hand
    `--spacing` further up ahead of the right chest, the head above and ahead of the right
    shoulder, edge forward, ready to chop down. Both thumbs point up the haft, knuckles
    forward, like a bat grip.

    The weapon is first re-seated in the right hand the way a hammer grip holds an axe:
    haft along the knuckle line (thumb toward the head), blade in line with the
    knuckles, the right hand `--butt` + `--spacing` metres from the end of the haft."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    r = 0.019
    grips = reseat(rig, bpy.data.objects[a.weapon], rest, a.butt + a.spacing, r)
    state = {}
    g = keyed_motion.GUARD

    def pose():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        right = fwd.cross(UP)
        to_w = Matrix((fwd, right, UP)).transposed()
        p_l = chest + to_w @ Vector(g["p"])  # lower hand, near the butt
        s_dir = (to_w @ Vector(g["s"])).normalized()
        p_r = p_l + s_dir * a.spacing  # upper hand, toward the head
        edge = to_w @ Vector(g["e"])
        blade_t = (edge - s_dir * edge.dot(s_dir)).normalized()
        palm_r = s_dir.cross(blade_t).normalized()
        sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
        place_hand(pb, "Right", rest, s_dir, palm_r, knuckles_for("Right", s_dir, palm_r, p_r, r),
                   sr + right * 0.35 - UP * 0.35 - fwd * 0.10)
        place_hand(pb, "Left", rest, s_dir, -palm_r, knuckles_for("Left", s_dir, -palm_r, p_l, r),
                   sl - right * 0.35 - UP * 0.40 - fwd * 0.10)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        vl.update()
        state.update(p_l=p_l, s=s_dir)

    first = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = first
    bpy.context.scene.frame_set(int(first.frame_range[0]))
    vl.update()
    pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    grips.update(grip.close_hand(rig, "Left", ("cyl", state["p_l"], state["s"], r)))
    # one finger pose for both hands, for Godot's grip layer
    old = bpy.data.actions.get("grip_" + a.weapon + "_2h")
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon + "_2h")
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in grips.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    # attack clips baked on the old seat no longer match the weapon: drop them
    for x in [x for x in bpy.data.actions if x.name.endswith("_2h") and not x.name.startswith("grip_")]:
        bpy.data.actions.remove(x)
    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_carry", pose)


def bow(rig, a):
    """--bow-style hang (default, M 2026-12-20: like the classic ARPG archer): the bow held
    low in the bow hand at the side, top tipped forward, the draw arm free; the shot
    (key_bow.py) raises it, nocks and draws in one motion.
    --bow-style ready: archery low ready: body a little side-on, bow arm reaching down and forward almost
    straight, bow upright with a slight cant, arrow nocked and pointing at the ground
    ahead, the draw hand hooked on the string in front of the body. From here the draw
    goes straight up to the anchor."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    bow_grip = {}
    state = {}

    def hang():
        # the bow carried low in the bow hand at the side, a little ahead of the thigh,
        # stave upright with the top tipped forward; the other arm keeps its captured swing
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        right = fwd.cross(UP)
        sl = pb["LeftUpperArm"].head.copy()
        g = sl - UP * 0.50 + fwd * 0.20 - right * 0.06
        stave = (UP + fwd * 0.45 - right * 0.08).normalized()
        palm = (right - stave * right.dot(stave)).normalized()  # toward the body
        r = 0.016
        place_hand(pb, "Left", rest, stave, palm, knuckles_for("Left", stave, palm, g, r),
                   sl - right * 0.30 - fwd * 0.25 - UP * 0.30)
        if bow_grip:
            for n, qq in bow_grip.items():
                pb[n].rotation_quaternion = qq
            vl.update()
        state.update(centre=g, stave=stave)

    def pose():
        if a.bow_style == "hang":
            return hang()
        for name, share in (("Spine", 0.3), ("Chest", 0.35), ("UpperChest", 0.35)):
            turn_about(pb, name, math.radians(-20) * share)
        turn_about(pb, "Neck", math.radians(10))
        turn_about(pb, "Head", math.radians(10))
        chest, fwd, right = chest_frame(pb)
        fwd, right = FWD, RIGHT  # the arrow points the way the hero faces
        aim = (fwd - UP * 0.8).normalized()
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        g = sl + aim * 0.56 + right * 0.08  # bow grip, arm nearly straight
        stave = UP + fwd * 0.8 + right * 0.25
        stave = (stave - aim * stave.dot(aim)).normalized()
        side = aim.cross(stave).normalized()  # the hero's right
        r = 0.016
        # bow hand: knuckles up the stave, palm toward the hero's right
        place_hand(pb, "Left", rest, stave, side, knuckles_for("Left", stave, side, g, r),
                   sl - right * 0.35 - UP * 0.3 - fwd * 0.2)
        # draw hand: hooked on the string at the nock, fingers toward the bow
        nock = g - aim * 0.17
        palm_r = -(aim.cross(stave)).normalized()  # right hand: palm = -(hand_dir x across)
        k_r = nock - aim * 0.035 + stave * 0.012
        place_hand(pb, "Right", rest, stave, palm_r, k_r, sr + right * 0.3 - UP * 0.4 + fwd * 0.05)
        if bow_grip:
            for n, qq in bow_grip.items():
                pb[n].rotation_quaternion = qq
            vl.update()
        curl(pb, "Right", 25, 75, 40, 1.0,
             {"Proximal": Quaternion((1, 0, 0), math.radians(40)), "Distal": Quaternion((1, 0, 0), math.radians(30))})
        state.update(centre=g, stave=stave)

    base = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = base
    bpy.context.scene.frame_set(int(base.frame_range[0]))
    vl.update()
    pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    bow_grip.update(grip.close_hand(rig, "Left", ("cyl", state["centre"], state["stave"], 0.016)))
    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_bowready", pose)


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    {"polearm": polearm, "bow": bow, "axeshield": axeshield, "daggers": daggers, "wand": wand}[a.mode](rig, a)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
