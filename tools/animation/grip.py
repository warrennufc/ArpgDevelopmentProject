"""Fit each hand to the weapon it holds: seat the handle in the palm and close the fingers around it.

    python tools/animation/grip.py --blend hero.blend --weapons emberfall_weapons.glb \
        --fit MainHand_BeardedAxe,OffHand_Skean,... --out hero_grips.blend [--glb hero_with_grips.glb]

For each weapon (rigid on a hand bone, as Art exports them):
1. Find the handle near the palm: the weapon's vertices within 8 cm of the knuckles,
   their main axis (PCA) and radius. A round shape (the focus orb) is held as a sphere.
2. Turn the handle so it lies across the palm, then move it so it sits just inside
   the closed fingers.
3. Curl each finger joint (flexion is the bone's local X) until that segment's tip
   touches the handle surface; the thumb wraps from the other side.
Writes one action per weapon, "grip_<weapon>", holding only that hand's finger
bones, for Godot to layer over every clip (a finger-bone filter), and moves the
weapon objects to their fitted place.
"""
import os
import argparse
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FINGERS = {"Index": ("Proximal", "Intermediate", "Distal"), "Middle": ("Proximal", "Intermediate", "Distal"),
           "Ring": ("Proximal", "Intermediate", "Distal"), "Little": ("Proximal", "Intermediate", "Distal"),
           "Thumb": ("Metacarpal", "Proximal", "Distal")}
SKIN = 0.0095  # finger half-thickness: bone line to skin
PALM = 0.024  # knuckle line to palm skin (2.6 cm on the castaway hand, less 2 mm of give)
# The steepest a handle can lie across the palm (degrees from the knuckle line) with all four
# fingers still wrapping it, measured on the castaway hand for handles of 1.1 to 1.9 cm
# radius: 25 closes evenly, 35 leaves the handle along the index finger.
WRAP_MAX_DIAG = 25.0


def seat_back(r):
    """How far behind the knuckle line (toward the wrist) a handle of radius r sits in the
    palm. 2.2 cm puts it in the hollow of the palm, where all four fingers wrap it evenly;
    a thin wand held like a baton stays nearer the fingers, or the little finger loses it."""
    return 0.022 if r >= 0.0125 else 0.012


JOINT_MAX = (90, 110, 65)  # most a knuckle, middle and end joint bend in a grip (degrees)
CURL = (0.75, 1.0, 0.6)  # proximal : intermediate : distal share of one finger curl
DEBUG = "--debug" in sys.argv or bool(os.environ.get("GRIP_DEBUG"))


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapons", required=True)
    p.add_argument("--fit", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--glb")
    p.add_argument("--debug", action="store_true")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def pca(points):
    n = len(points)
    c = sum(points, Vector()) / n
    cov = [[0.0] * 3 for _ in range(3)]
    for p in points:
        d = p - c
        for i in range(3):
            for j in range(3):
                cov[i][j] += d[i] * d[j] / n
    # power iteration for the largest eigenvector, then the eigenvalue spread
    v = Vector((1, 0.3, 0.2)).normalized()
    for _ in range(60):
        w = Vector([sum(cov[i][j] * v[j] for j in range(3)) for i in range(3)])
        if w.length < 1e-12:
            break
        v = w.normalized()
    lam1 = Vector([sum(cov[i][j] * v[j] for j in range(3)) for i in range(3)]).length
    trace = cov[0][0] + cov[1][1] + cov[2][2]
    return c, v, lam1, trace


def haft_line(points):
    """(point, direction to the head, radius) of a hafted weapon's haft.

    The main axis of the whole mesh is pulled off the haft by a one-sided head (2-3 cm at
    the grip of an axe), which leaves the handle beside the fist instead of in it. The
    haft is found as the cylinder through the middle of the butt end that the most
    vertices lie on."""
    import numpy as np
    c, d, _, _ = pca(points)
    P = np.array([tuple(p) for p in points])
    c, d = np.array(c), np.array(d)
    t = (P - c) @ d
    rad = np.linalg.norm((P - c) - np.outer(t, d), axis=1)
    lo, hi = t.min(), t.max()
    third = (hi - lo) / 3
    if rad[t > hi - third].max() < rad[t < lo + third].max():  # the wider end is the head
        d, t = -d, -t
        lo, hi = t.min(), t.max()
    butt = P[t < lo + 0.03].mean(axis=0)
    a = d / np.linalg.norm(d)
    u = np.cross(a, [0.0, 0.0, 1.0] if abs(a[2]) < 0.9 else [1.0, 0.0, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(a, u)
    best = (-1, a, 0.017)
    rel = P - butt
    for i in np.radians(np.arange(-8, 8.01, 0.5)):
        for j in np.radians(np.arange(-8, 8.01, 0.5)):
            ax = a + u * np.tan(i) + w * np.tan(j)
            ax /= np.linalg.norm(ax)
            rr = np.linalg.norm(rel - np.outer(rel @ ax, ax), axis=1)
            for r0 in np.arange(0.008, 0.0261, 0.001):
                n = int((np.abs(rr - r0) < 0.0015).sum())
                if n > best[0]:
                    best = (n, ax, float(r0))
    # The search starts from the mesh's main axis, so its answer shifts a few millimetres
    # with the weapon's pose. Settle it on the mesh itself: the line through the centres of
    # the full rings of vertices that lie on that cylinder.
    ax, r0 = best[1], best[2]
    tt = rel @ ax
    off = rel - np.outer(tt, ax)
    on = np.abs(np.linalg.norm(off, axis=1) - r0) < 0.003
    u2 = np.cross(ax, [0.0, 0.0, 1.0] if abs(ax[2]) < 0.9 else [1.0, 0.0, 0.0])
    u2 /= np.linalg.norm(u2)
    w2 = np.cross(ax, u2)
    centres, order, start = [], np.argsort(tt), 0
    idx = [k for k in order if on[k]]
    for n in range(1, len(idx) + 1):
        if n == len(idx) or tt[idx[n]] - tt[idx[n - 1]] > 0.005:
            ring = idx[start:n]
            start = n
            ang = np.sort(np.arctan2(off[ring] @ w2, off[ring] @ u2))
            gaps = np.diff(np.concatenate([ang, [ang[0] + 2 * np.pi]]))
            if len(ring) >= 6 and gaps.max() < np.radians(100):  # all the way round
                centres.append(P[ring].mean(axis=0))
    if len(centres) >= 2:
        C = np.array(centres)
        mid = C.mean(axis=0)
        line = np.linalg.svd(C - mid)[2][0]
        if line @ ax < 0:
            line = -line
        butt = mid + line * ((butt - mid) @ line)
        rr = np.linalg.norm((P[idx] - butt) - np.outer((P[idx] - butt) @ line, line), axis=1)
        return Vector(butt), Vector(line), float(np.median(rr))
    return Vector(butt), Vector(best[1]), best[2]


def remember_seat(rig, side, weapon, shape):
    """Keep the cylinder a hand was closed on, in that hand's own frame, so the last pass
    (regrip.py) closes the fist on exactly the handle the seat was built for."""
    _, c, d, r = shape
    inv = (rig.matrix_world @ rig.pose.bones[side + "Hand"].matrix).inverted()
    rig[f"seat_{side}_{weapon}"] = [*(inv @ c), *(inv.to_3x3() @ d), r]


def recall_seat(rig, side, weapon):
    """The remembered seat as a world-space shape in the current pose, or None."""
    v = rig.get(f"seat_{side}_{weapon}")
    if v is None:
        return None
    m = rig.matrix_world @ rig.pose.bones[side + "Hand"].matrix
    return ("cyl", m @ Vector(v[0:3]), (m.to_3x3() @ Vector(v[3:6])).normalized(), v[6])


def handle_span(points, c, d, hand_t):
    """A guarded weapon's handle along axis d through c: (t of its middle, radius), or None.

    A knife's handle is the stretch between the guard (the nearest wide ring) and the
    pommel end, on the side of the guard where the hand is (hand_t). A low-poly handle has
    rings only at its two ends, so its radius is read from the vertices past the guard."""
    t = [(p - c).dot(d) for p in points]
    rad = [((p - c) - d * x).length for p, x in zip(points, t)]
    wide = [x for x, r in zip(t, rad) if r > 0.022]
    if not wide:
        return None
    if abs(hand_t - max(t)) < abs(hand_t - min(t)):
        a, b = max(wide), max(t)
    else:
        a, b = min(t), min(wide)
    if not 0.07 <= b - a <= 0.18:
        return None
    far = (lambda x: x >= a + 0.005) if b == max(t) else (lambda x: x <= b - 0.005)  # clear of the guard
    rs = sorted(r for x, r in zip(t, rad) if 0.006 < r <= 0.022 and a <= x <= b and far(x))
    if not rs:
        return None
    return (a + b) / 2, rs[len(rs) // 2]


def dist_to_shape(p, shape):
    if shape[0] == "sphere":
        return (p - shape[1]).length - shape[2]
    _, c, d, r = shape
    v = p - c
    return (v - d * v.dot(d)).length - r


def attach(rig, path, names):
    for o in list(bpy.data.objects):  # a body exported with its kit may already carry the weapon
        if o.name.split(".")[0] in names and o.type == "MESH":
            bpy.data.objects.remove(o)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    out = {}
    for o in new:
        if o.type == "MESH" and o.parent_bone and o.name.split(".")[0] in names:
            mw, bone = o.matrix_world.copy(), o.parent_bone
            o.parent, o.parent_type, o.parent_bone = rig, "BONE", bone
            bpy.context.view_layer.update()
            o.matrix_world = mw
            o.name = o.name.split(".")[0]
            out[o.name] = o
    for o in new:
        if o.name not in out:
            bpy.data.objects.remove(o)
    return out


PRESS = 0.002  # how far soft finger flesh may press into a handle
_SKIN_POINTS = {}


def finger_skin(rig):
    """Skin points of every finger bone in that bone's own rest frame, read from the body
    mesh ({bone: [Vector]}). The bones run along the back of the fingers, not their middle,
    so contact with a handle has to be judged on the real skin, not on the bone line."""
    key = rig.name
    if key in _SKIN_POINTS:
        return _SKIN_POINTS[key]
    out = {}
    names = {s + f + seg for s in ("Left", "Right") for f, segs in FINGERS.items() for seg in segs}
    to_rig = rig.matrix_world.inverted()
    for obj in rig.children_recursive:
        if obj.type != "MESH" or not any(n in obj.vertex_groups for n in names):
            continue
        idx = {g.index: g.name for g in obj.vertex_groups if g.name in names}
        m = to_rig @ obj.matrix_world
        for v in obj.data.vertices:
            for g in v.groups:
                if g.group in idx and g.weight > 0.5:
                    out.setdefault(idx[g.group], []).append(m @ v.co)
    for n, pts in out.items():
        inv = rig.data.bones[n].matrix_local.inverted()
        step = max(1, len(pts) // 48)
        out[n] = [inv @ p for p in pts[::step]]
    _SKIN_POINTS[key] = out
    return out


def _thumb_touch(tb, clearance, pose):
    """Thumb on a round object: try each way of swinging the metacarpal and flexing the
    rest, keep the one whose tip ends nearest the surface without going through it."""
    best = None
    for ax0 in ("X", "Z"):
        for s0 in (1, -1):
            for a0 in (0, 15, 30, 45):
                for ax1 in ("X", "Z"):
                    for s1 in (1, -1):
                        ok = None
                        for step in range(0, 46):
                            t = math.radians(step * 2) * s1
                            rots = [(ax0, math.radians(a0) * s0), (ax1, t), (ax1, t * 0.8)]
                            if pose(tb, rots) < 0:
                                break
                            ok = rots
                        if ok is None:
                            continue
                        pose(tb, ok)
                        tip_gap = clearance(tb[-1])
                        if best is None or tip_gap < best[0]:
                            best = (tip_gap, ok)
    pose(tb, best[1] if best else [("X", 0)] * len(tb))


def _thumb_lock(tb, index, shape, rw, vl, pose):
    """Thumb in a closed fist round a handle: it crosses over the fingers and its pad lands
    on the back of the index finger's middle segment (the lock of a hammer or power grip),
    never through the handle. Where the index finger cannot wrap that far (a handle lying
    obliquely holds its first joint open), the thumb closes the ring on the index
    fingertip instead. Searched over the metacarpal's two swings and one flexion."""
    _, c, d, r = shape
    rad = math.radians

    def set_pose(ax, az, axis, flex):
        tb[0].rotation_quaternion = (Matrix.Rotation(az, 4, "Z") @ Matrix.Rotation(ax, 4, "X")).to_quaternion()
        tb[1].rotation_quaternion = Matrix.Rotation(flex, 4, axis).to_quaternion()
        tb[2].rotation_quaternion = Matrix.Rotation(flex * 0.8, 4, axis).to_quaternion()
        vl.update()
        return pose(tb, None)

    def search(target):
        def cost(ax, az, axis, flex):
            if set_pose(ax, az, axis, flex) < 0:
                return None
            # a thumb bent hard at the base looks broken: prefer the reach to come from flexion
            return ((rw @ tb[2].tail) - target).length + 0.004 * (abs(ax) + abs(az))

        best = None
        for axis in ("X", "Z"):
            for sign in (1, -1):
                for ax in range(-45, 46, 15):
                    for az in range(-45, 46, 15):
                        for flex in range(0, 81, 10):
                            k = cost(rad(ax), rad(az), axis, rad(flex) * sign)
                            if k is not None and (best is None or k < best[0]):
                                best = (k, ax, az, axis, flex * sign)
        if best is None:
            return None
        _, ax0, az0, axis, f0 = best
        for ax in range(ax0 - 10, ax0 + 11, 5):
            for az in range(az0 - 10, az0 + 11, 5):
                for flex in range(f0 - 8, f0 + 9, 4):
                    k = cost(rad(ax), rad(az), axis, rad(flex))
                    if k is not None and k < best[0]:
                        best = (k, ax, az, axis, flex)
        set_pose(rad(best[1]), rad(best[2]), best[3], rad(best[4]))
        return ((rw @ tb[2].tail) - target).length, best

    def outward(p, by):  # the bones run along the backs of the fingers
        out = (p - c) - d * (p - c).dot(d)
        return p + out.normalized() * by

    mid, tip = index[-2], index[-1]
    targets = [outward((rw @ mid.head).lerp(rw @ mid.tail, 0.55), 0.006), outward(rw @ tip.tail, 0.004)]
    found = None
    for which, target in enumerate(targets):
        got = search(target)
        if got and (found is None or got[0] < found[0]):
            found = (*got, which)
        if found and found[0] < 0.008:
            break
    if found is None:
        set_pose(0, 0, "X", 0)
        return
    best = found[1]
    set_pose(rad(best[1]), rad(best[2]), best[3], rad(best[4]))
    if DEBUG:
        print(f"   Thumb: swing {best[1]},{best[2]} flex {best[3]} {best[4]}  tip to index {('middle', 'tip')[found[2]]} {found[0] * 100:.1f} cm")


def close_hand(rig, side, shape):
    """Curl one hand's fingers and thumb onto shape ("cyl" or "sphere", world space)
    from wherever the hand is now. Returns {finger bone: quaternion}."""
    vl = bpy.context.view_layer
    pb = rig.pose.bones
    rw = rig.matrix_world

    skin = finger_skin(rig)

    def clearance(b):  # closest approach of the finger segment's skin to the handle surface
        pts = skin.get(b.name)
        if pts:
            m = rw @ b.matrix
            return min(dist_to_shape(m @ p, shape) for p in pts) + PRESS
        h, t = rw @ b.head, rw @ b.tail  # no skinned hand (gloves only): bone line and a fixed thickness
        return min(dist_to_shape(h.lerp(t, s / 4), shape) for s in range(1, 5)) - SKIN

    grip = {}

    floor = {}  # per bone: how deep its skin already sits in the handle with the hand open

    def pose(bones, rots):
        for b, (axis, rad) in zip(bones, rots or ()):
            b.rotation_quaternion = Matrix.Rotation(rad, 4, axis).to_quaternion()
        vl.update()
        return min(clearance(b) - floor.get(b.name, 0.0) for b in bones)

    def open_floor(bones):
        # skin by the knuckle can rest on the handle before the finger moves at all; closing
        # stops when a segment presses deeper than that, not at the first touch
        floor.update({b.name: 0.0 for b in bones})
        pose(bones, [("X", 0.0)] * len(bones))
        floor.update({b.name: min(0.0, clearance(b)) - 0.001 for b in bones})

    # fingers: one curl value drives all three joints in a natural ratio; close until
    # any segment touches, then let each later joint close on its own until it does too
    def close_finger(finger, press=0.0):
        bones = [pb[side + finger + s] for s in FINGERS[finger] if side + finger + s in pb]
        open_floor(bones)
        for b in bones:
            floor[b.name] -= press
        ok = 0.0
        for step in range(0, 101):
            t = math.radians(step * 1.2)
            if pose(bones, [("X", t * w) for w in CURL]) < 0:
                break
            ok = t
        angles = [ok * w for w in CURL]
        pose(bones, [("X", a) for a in angles])
        for j in range(1, len(bones)):
            while angles[j] < math.radians(JOINT_MAX[min(j, 2)]):
                angles[j] += math.radians(2)
                if pose(bones, [("X", a) for a in angles]) < 0:
                    angles[j] -= math.radians(2)
                    break
        pose(bones, [("X", a) for a in angles])
        return bones, angles

    done = {f: close_finger(f) for f in ("Index", "Middle", "Ring", "Little")}
    # A handle lying obliquely across the palm rests on the base of one finger, which then
    # cannot move without pressing in and would be left sticking out straight. A finger much
    # more open than the rest closes again with its flesh allowed to give a little more.
    most = max(sum(a) for _, a in done.values())
    for finger, (_, angles) in list(done.items()):
        if sum(angles) < 0.6 * most:
            for press in (0.003, 0.006):
                done[finger] = close_finger(finger, press)
                if DEBUG:
                    print(f"   {finger} again, press {press * 1000:.0f} mm: " + " ".join(f"{math.degrees(a):.0f}" for a in done[finger][1]))
                if sum(done[finger][1]) >= 0.6 * most:
                    break
            else:  # the handle rests on the finger's base: wrap it like its neighbours if
                # that does not put it through the handle, else keep the pressed closing
                bones, _ = done[finger]
                lead = max(done.values(), key=lambda d: sum(d[1]))[1]
                copied = [a * 0.9 for a in lead]
                if pose(bones, [("X", a) for a in copied]) >= 0:
                    done[finger] = (bones, copied)
    for finger, (bones, angles) in done.items():
        pose(bones, [("X", a) for a in angles])
        for b in bones:
            grip[b.name] = b.rotation_quaternion.copy()
        if DEBUG:
            print(f"   {finger}: " + " ".join(f"{math.degrees(a):.0f}" for a in angles), f"gap {min(clearance(b) for b in bones) * 100:.1f} cm")

    tb = [pb[side + "Thumb" + s] for s in FINGERS["Thumb"] if side + "Thumb" + s in pb]
    open_floor(tb)
    index = [pb[side + "Index" + x] for x in FINGERS["Index"] if side + "Index" + x in pb]
    if shape[0] == "cyl" and len(index) == 3 and len(tb) == 3:
        _thumb_lock(tb, index, shape, rw, vl, pose)
    else:
        _thumb_touch(tb, clearance, pose)
    for b in tb:
        grip[b.name] = b.rotation_quaternion.copy()
    return grip


def fit(rig, weapon, side):
    vl = bpy.context.view_layer
    pb = rig.pose.bones
    for b in pb:
        if b.name.startswith(side) and any(f in b.name for f in FINGERS):
            b.rotation_mode = "QUATERNION"
            b.rotation_quaternion = Quaternion()
    vl.update()
    rw = rig.matrix_world
    knuck = sum((rw @ pb[side + f + "Proximal"].head for f in ("Index", "Middle", "Ring", "Little")), Vector()) / 4
    hand_dir = (knuck - rw @ pb[side + "Hand"].head).normalized()
    palm_n = (rw.to_3x3() @ pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
    across = (rw @ pb[side + "IndexProximal"].head - rw @ pb[side + "LittleProximal"].head).normalized()
    mw = weapon.matrix_world
    verts = [mw @ v.co for v in weapon.data.vertices]
    # the part of the weapon the hand was posed round: the 4 cm nearest the knuckles
    near = [p for p in verts if (p - knuck).length < 0.04] or sorted(verts, key=lambda p: (p - knuck).length)[:60]
    c, d, lam1, trace = pca(near)
    lo = Vector([min(p[i] for p in verts) for i in range(3)])
    hi = Vector([max(p[i] for p in verts) for i in range(3)])
    ext = sorted(hi - lo)
    if ext[2] < 1.6 * ext[0]:  # the whole thing is round (the focus orb): cup it as a ball
        c = (lo + hi) / 2
        r = sum(ext) / 6 * 0.9
        target = knuck - hand_dir * 0.01 + palm_n * (r + PALM)
        weapon.matrix_world = Matrix.Translation(target - c) @ weapon.matrix_world
        shape = ("sphere", target, r)
        kind = f"ball r={r * 100:.1f} cm"
    elif lam1 < 0.45 * trace:  # no dominant axis near the palm: a knob
        r = sum((p - c).length for p in near) / len(near)
        target = knuck - hand_dir * 0.02 + palm_n * (r + PALM)
        weapon.matrix_world = Matrix.Translation(target - c) @ weapon.matrix_world
        shape = ("sphere", target, r)
        kind = "sphere"
    else:
        dists = sorted((((p - c) - d * (p - c).dot(d)).length for p in near))
        r = min(0.02, max(0.006, dists[len(dists) // 2]))
        # a power grip: the handle runs along the knuckle line, tipped a little toward
        # the wrist on the little-finger side, and lies in the palm just under the knuckles
        d_new = (across + hand_dir * 0.25).normalized()
        if d_new.dot(d) < 0:
            d_new = -d_new
        rot = d.rotation_difference(d_new).to_matrix().to_4x4()
        g = knuck - hand_dir * 0.012 + palm_n * (r + PALM)
        weapon.matrix_world = Matrix.Translation(g) @ rot @ Matrix.Translation(-c) @ weapon.matrix_world
        shape = ("cyl", g, d_new, r)
        kind = f"handle r={r * 100:.1f} cm"
    vl.update()
    grip = close_hand(rig, side, shape)
    if DEBUG:
        print("   palm_n", tuple(round(x, 2) for x in palm_n), "hand_dir", tuple(round(x, 2) for x in hand_dir),
              "across", tuple(round(x, 2) for x in across), "axis", tuple(round(x, 2) for x in (shape[2] if shape[0] == "cyl" else Vector())),
              "pca", round(lam1 / trace, 2), "near", len(near))
    return grip, kind


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    rig.animation_data.action = None
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    rig.data.pose_position = "POSE"
    names = a.fit.split(",")
    weapons = attach(rig, a.weapons, names)
    for name in names:
        w = weapons[name]
        side = "Right" if w.parent_bone.startswith("Right") else "Left"
        if not w.parent_bone.endswith("Hand"):
            print(f"{name}: rides on {w.parent_bone}, not a hand; the {side} hand gets a strap fist")
        grip, kind = fit(rig, w, side) if w.parent_bone.endswith("Hand") else (strap_fist(rig, side), "strap")
        act = bpy.data.actions.new("grip_" + name)
        act.use_fake_user = True
        rig.animation_data.action = act
        for bn, q in grip.items():
            rig.pose.bones[bn].rotation_quaternion = q
            rig.pose.bones[bn].keyframe_insert("rotation_quaternion", frame=0, group=bn)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.matrix_basis = Matrix.Identity(4)
        print(f"{name}: {side} hand, {kind}, {len(grip)} finger bones")
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    if a.glb:
        # the whole hero for Godot: body, hair, rags, fitted weapons, every clip and grip
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        for o in rig.children_recursive:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=a.glb, export_format="GLB", use_selection=True,
                                  export_animation_mode="ACTIONS", export_force_sampling=True)


def strap_fist(rig, side):
    """A loose fist round a 1.2 cm strap, for a targe worn on the forearm."""
    out = {}
    for finger, segs in FINGERS.items():
        for k, seg in enumerate(segs):
            name = side + finger + seg
            if name in rig.pose.bones:
                ang = (0.15 if finger == "Thumb" else (1.25, 1.35, 0.9)[k])
                out[name] = Matrix.Rotation(ang, 4, "X").to_quaternion()
    return out


if __name__ == "__main__":
    main()
