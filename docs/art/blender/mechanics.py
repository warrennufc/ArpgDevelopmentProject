"""Lifelike body mechanics layered on animate.py's key poses (script-only Blender).

M (19 Dec): lifelike, full-body movement - the hips and core turn the arms,
hands really hold the weapon, the body strains on a swing, and the bow is
drawn like a real bow. Key poses stay readable in animate.py; this module adds
what makes them move like a person:

* Kinetic chain: legs and hips start each move, then spine, chest, shoulders,
  and the arms and weapon arrive last (whip), while the head settles after.
  Done by shifting each bone group's keys in time (contact frames unchanged:
  the arms keep their timing).
* Planted feet: a foot that stays put between two key poses is locked to the
  ground with two-bone leg IK, so nothing slides; a foot that moves steps with
  a lifted, eased arc.
* Two-handed grip: the off hand is pinned to the haft of a two-handed weapon
  with arm IK, and lets go smoothly when the pose takes it away.
* Bow: the string is rebuilt as a bendable part of the bow with a "Draw" shape
  key (string pulled to the draw hand, limbs flex), keyed every frame from
  where the draw hand is, then released with a short string shiver.
"""
import math
import os

import bpy
from mathutils import Matrix, Quaternion, Vector

# ---------------------------------------------------------------- kinetic chain
# Frames at 60 fps; negative = earlier. Arms and hands are 0, so contact frames
# (which the game times its hits by) do not move.
LEGS = ("LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
        "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes")
CHAIN = dict({b: -6 for b in LEGS}, Hips=-6, Spine=-4, Chest=-3, UpperChest=-2,
             LeftShoulder=-1, RightShoulder=-1, Neck=2, Head=4)
CHAIN_SKIP = ("idle", "walk", "run")  # loops keep their own phase


def chain_shift(action_name, bone_name):
    if action_name in CHAIN_SKIP:
        return {"Neck": 2, "Head": 4}.get(bone_name, 0)
    return CHAIN.get(bone_name, 0)


# ---------------------------------------------------------------- two-bone IK
def _two_bone(root, target, l1, l2, pole):
    """Joint position for a two-bone chain from root to target, bending toward pole."""
    d_vec = target - root
    d = max(min(d_vec.length, l1 + l2 - 1e-4), abs(l1 - l2) + 1e-4)
    axis = d_vec.normalized()
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    p = pole - root
    perp = p - axis * p.dot(axis)
    if perp.length < 1e-6:
        perp = axis.orthogonal()
    return root + axis * a + perp.normalized() * h, root + axis * d


def _aim(world, direction):
    """Rotate a bone's world matrix so its Y axis points along direction (minimal twist)."""
    rot = world.to_3x3()
    r = rot.col[1].normalized().rotation_difference(direction.normalized()).to_matrix()
    return r @ rot


def _basis(arm, name, world, parent_world):
    """matrix_basis that puts bone `name` at `world` under a parent at `parent_world`."""
    b = arm.data.bones[name]
    rest = b.matrix_local
    if b.parent is None:
        return rest.inverted() @ world
    prest = b.parent.matrix_local
    return (parent_world @ prest.inverted() @ rest).inverted() @ world


def _chain_solve(arm, s, f, names, target, keep_end_rot=True):
    """IK names=(upper, lower, end) to put the end bone's head at target; returns new worlds."""
    up, lo, end = names
    W = s[f]
    h = W[up].translation
    k_fk = W[lo].translation
    e_fk = W[end].translation
    l1 = (k_fk - h).length
    l2 = (e_fk - k_fk).length
    knee, tip = _two_bone(h, target, l1, l2, k_fk)
    up_rot = _aim(W[up], knee - h)
    up_w = up_rot.to_4x4()
    up_w.translation = h
    follow = up_rot @ W[up].to_3x3().inverted() @ W[lo].to_3x3()
    lo_rot = _aim(follow.to_4x4(), tip - knee)
    lo_w = lo_rot.to_4x4()
    lo_w.translation = knee
    end_w = W[end].copy() if keep_end_rot else (lo_rot @ W[lo].to_3x3().inverted() @ W[end].to_3x3()).to_4x4()
    end_w.translation = tip
    return {up: up_w, lo: lo_w, end: end_w}


# ---------------------------------------------------------------- sampling
def _palm(W, side):
    wrist = W[side + "Hand"].translation
    knuck = W[side + "MiddleProximal"].translation
    return wrist + (knuck - wrist) * 0.9


def sample(arm, frames, names):
    scene = bpy.context.scene
    out = {}
    for f in frames:
        scene.frame_set(f)
        out[f] = {n: arm.pose.bones[n].matrix.copy() for n in names if n in arm.pose.bones}
    return out


def write(arm, frames, solved, s):
    """Key every frame of the solved bones (world matrices -> local rotations)."""
    prev = {}
    for f in frames:
        worlds = dict(s[f])
        worlds.update(solved.get(f, {}))
        for name, w in solved.get(f, {}).items():
            pb = arm.pose.bones[name]
            parent = arm.data.bones[name].parent
            pw = worlds.get(parent.name) if parent else None
            if parent is not None and pw is None:
                pw = s[f][parent.name]
            q = _basis(arm, name, w, pw).to_quaternion()
            last = prev.get(name)
            if last is not None and q.dot(last) < 0:
                q = -q
            prev[name] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)


# ---------------------------------------------------------------- feet
GROUND_LIFT = 0.12   # a foot above this (m) is airborne: leave it to the pose
STEP_MOVE = 0.07     # moves less than this between keys = planted
STEP_HEIGHT = 0.09


def _ease(t):
    return t * t * (3 - 2 * t)


def foot_targets(s, frames, key_frames, side):
    """Per-frame ankle targets: locked while planted, lifted arcs while stepping."""
    foot = side + "Foot"
    pos = {f: s[f][foot].translation.copy() for f in frames}
    keys = sorted(set(k for k in key_frames if k in pos))
    targets = {}
    anchor = pos[keys[0]]
    for a, b in zip(keys, keys[1:]):
        pa, pb = pos[a], pos[b]
        air = pa.z > GROUND_LIFT and pb.z > GROUND_LIFT
        moved = (pb - anchor).length
        for f in range(a, b + 1):
            if air or any(pos[g].z > GROUND_LIFT for g in (f,)):
                targets[f] = None
                continue
            if moved < STEP_MOVE:
                targets[f] = anchor
            else:
                t = _ease((f - a) / max(b - a, 1))
                p = anchor.lerp(pb, t)
                p.z += math.sin(t * math.pi) * STEP_HEIGHT * min(1.0, moved / 0.3)
                targets[f] = p
        if not air:
            anchor = anchor if moved < STEP_MOVE else pb
        else:
            anchor = pb
    return targets


# ---------------------------------------------------------------- relaxed wrists on a haft
RELAX_RANGE = int(os.environ.get("RELAX_RANGE", 120))   # deg: furthest a hand may roll round the haft
RELAX_STEP = 5
SWING_RANGE = int(os.environ.get("SWING_RANGE", 60))  # deg the elbow may lift or drop
SWING_COST = float(os.environ.get("SWING_COST", 0.1))  # per deg the elbow is moved off the clip
SWING_MOVE = float(os.environ.get("SWING_MOVE", 1.0))  # elbow change between frames, x RELAX_MOVE
RELAX_MOVE = float(os.environ.get("RELAX_MOVE", 0.4))  # cost per deg of change between frames
TWIST_FREE = float(os.environ.get("TWIST_FREE", 70))  # deg of forearm twist before it costs anything


def _twist(arm, side, lo_w, hand_w):
    """Forearm twist (deg) of the hand relative to the lower arm, measured from the rest pose."""
    rest = arm.data.bones[side + "LowerArm"].matrix_local.to_3x3().inverted() @ \
        arm.data.bones[side + "Hand"].matrix_local.to_3x3()
    rel = rest.inverted() @ (lo_w.to_3x3().inverted() @ hand_w.to_3x3())
    q = rel.to_quaternion()
    return abs(math.degrees(2 * math.atan2(q.y, q.w)) + 180) % 360 - 180


def _rolled(arm, s, f, side, axis, angle, swing=0.0):
    """The arm re-solved with its hand rolled `angle` deg round the haft line through the palm.

    swing turns the elbow `swing` deg round the shoulder-to-wrist line (a person
    lifts or drops the elbow to keep the wrist straight).
    """
    W = s[f]
    palm = _palm(W, side)
    rot = Matrix.Rotation(math.radians(angle), 4, axis)
    hand = W[side + "Hand"].copy()
    hand = Matrix.Translation(palm) @ rot @ Matrix.Translation(-palm) @ hand
    knuck = hand @ (W[side + "Hand"].inverted() @ W[side + "MiddleProximal"].translation)
    W2 = dict(W)
    W2[side + "Hand"] = hand
    if swing:
        sh = W[side + "UpperArm"].translation
        el = W[side + "LowerArm"].translation
        turn = Matrix.Rotation(math.radians(swing), 4, (hand.translation - sh).normalized())
        W2[side + "LowerArm"] = W[side + "LowerArm"].copy()
        W2[side + "LowerArm"].translation = sh + (turn @ (el - sh).to_4d()).to_3d()
    res = _chain_solve(arm, {f: W2}, f, (side + "UpperArm", side + "LowerArm", side + "Hand"), hand.translation)
    res[side + "Hand"] = hand
    fore = (hand.translation - res[side + "LowerArm"].translation).normalized()
    bend = math.degrees(fore.angle((knuck - hand.translation).normalized(), 0.0))
    cost = bend + 0.5 * max(0.0, abs(_twist(arm, side, res[side + "LowerArm"], hand)) - TWIST_FREE)
    return cost, res, knuck


def relax_wrists(arm, s, frames, solved, haft_local, side, tune=None):
    """Roll one hand round the haft until its wrist is as straight as it can be (M, 21 Dec).

    The haft stays in the palm; only how the hand wraps it changes, and the
    arm follows by IK. Returns {frame: (old hand world, new hand world)} so the
    weapon hand's grip socket can be counter-rolled and the weapon stays put.
    """
    import numpy as np
    t = dict(swing_range=SWING_RANGE, swing_cost=SWING_COST, swing_move=SWING_MOVE, move=RELAX_MOVE)
    t.update(tune or {})
    states = [(a, e) for a in range(-RELAX_RANGE, RELAX_RANGE + 1, RELAX_STEP)
              for e in range(-int(t["swing_range"]), int(t["swing_range"]) + 1, 10)]
    cost = np.array([[_rolled(arm, s, f, side, (s[f]["RightHand"].to_3x3() @ haft_local).normalized(), a, e)[0]
                      + t["swing_cost"] * abs(e) + 0.02 * abs(a) for a, e in states] for f in frames])
    sa = np.array(states, dtype=float)
    # moving the hand or elbow between frames costs too, so the path is smooth (Viterbi)
    step = t["move"] * (np.abs(sa[:, None, 0] - sa[None, :, 0]) + t["swing_move"] * np.abs(sa[:, None, 1] - sa[None, :, 1]))
    n = len(frames)
    loop = np.concatenate([cost, cost, cost])  # gaits loop: solve three laps, keep the middle one
    acc, back = loop[0].copy(), []
    for i in range(1, len(loop)):
        tot = acc[:, None] + step
        back.append(tot.argmin(0))
        acc = tot.min(0) + loop[i]
    path = [int(acc.argmin())]
    for b in reversed(back):
        path.append(int(b[path[-1]]))
    path = path[::-1][n:2 * n]
    moved = {}
    for i, f in enumerate(frames):
        angle, swing = states[path[i]]
        W = s[f]
        axis = (W["RightHand"].to_3x3() @ haft_local).normalized()
        old_hand = W[side + "Hand"].copy()
        _, res, knuck = _rolled(arm, s, f, side, axis, angle, swing)
        solved[f].update(res)
        W.update(res)
        W[side + "MiddleProximal"] = W[side + "MiddleProximal"].copy()
        W[side + "MiddleProximal"].translation = knuck
        moved[f] = (old_hand, res[side + "Hand"])
    return moved


def key_socket(arm, grip, frames, worlds, hands):
    """Key a grip socket (location + rotation) so it sits at `worlds[f]` under its re-posed hand."""
    pb = arm.pose.bones[grip]
    pb.rotation_mode = "QUATERNION"
    prev = None
    for f in frames:
        m = _basis(arm, grip, worlds[f], hands[f])
        q = m.to_quaternion()
        if prev is not None and q.dot(prev) < 0:
            q = -q
        prev = q
        pb.rotation_quaternion = q
        pb.location = m.translation
        pb.keyframe_insert("rotation_quaternion", frame=f)
        pb.keyframe_insert("location", frame=f)

# ---------------------------------------------------------------- open elbows
def open_arms(arm, s, frames, solved, open_, side_dirs):
    """Carry the arms looser (M, 21 Dec "elbows too close to the body").

    open_ = {"left": {"elbow": deg, "out": m, "fwd": m, "abduct": deg}, "right": {...}}: the hand
    moves `out` metres away from the body (and `fwd` forward) by IK, rotation kept, and
    `abduct` swings the hand out round the shoulder (keeps the elbow's bend),
    then the elbow turns `elbow` deg round the shoulder-to-wrist line, outward.
    side_dirs = {"Left": world vector pointing out of the body on that side, ...}.
    """
    for side in ("Left", "Right"):
        o = open_.get(side.lower())
        if not o:
            continue
        names = (side + "UpperArm", side + "LowerArm", side + "Hand")
        out_v = side_dirs[side] * o.get("out", 0.0) + side_dirs["fwd"] * o.get("fwd", 0.0)
        deg = o.get("elbow", 0.0)
        for f in frames:
            W = s[f]
            hand = W[side + "Hand"].copy()
            hand.translation = hand.translation + out_v
            if o.get("abduct"):  # swing the whole arm out round the shoulder; the elbow keeps its bend
                sh = W[side + "UpperArm"].translation
                ax = side_dirs["fwd"] if side == "Left" else -side_dirs["fwd"]
                swing_m = Matrix.Translation(sh) @ Matrix.Rotation(math.radians(o["abduct"]), 4, ax) @ \
                    Matrix.Translation(-sh)
                hand = swing_m @ hand
            W2 = dict(W)
            if deg:
                sh = W[side + "UpperArm"].translation
                el = W[side + "LowerArm"].translation
                axis = (hand.translation - sh).normalized()
                best = None
                for sg in (1, -1):
                    turn = Matrix.Rotation(math.radians(deg * sg), 4, axis)
                    e2 = sh + (turn @ (el - sh).to_4d()).to_3d()
                    gain = (e2 - el).dot(side_dirs[side])
                    if best is None or gain > best[0]:
                        best = (gain, e2)
                W2[side + "LowerArm"] = W[side + "LowerArm"].copy()
                W2[side + "LowerArm"].translation = best[1]
            res = _chain_solve(arm, {f: W2}, f, names, hand.translation)
            res[side + "Hand"] = hand
            moved = hand.translation - W[side + "Hand"].translation
            solved[f].update(res)
            W.update(res)
            for extra in (side + "MiddleProximal", side + "HandGrip"):
                if extra in W:
                    W[extra] = W[extra].copy()
                    W[extra].translation += moved


# ---------------------------------------------------------------- settle pass
ARM_BONES = ("UpperArm", "LowerArm", "Hand", "MiddleProximal")
TWO_HANDED = {"warrior": "MainHand_Sparth"}  # class -> weapon held in both hands
TWO_HANDED_GRIP = {"warrior": "RightHandGrip"}  # its grip socket (animate.add_grip_bones)
GRIP_FULL, GRIP_FREE = 0.22, 0.42  # off-hand distance to its grip: pinned below, free above


def _haft_in_hand(arm, weapon):
    """The two-handed haft's long axis in the right hand bone's frame.

    Read from the weapon itself (its longest bounding-box axis), because the
    grip can be re-seated (animate.reseat_weapons); falls back to the art
    pipeline's rest grip, where hafts run along the hand's -Y.
    """
    rest_r = arm.data.bones["RightHand"].matrix_local.to_3x3()
    ob = bpy.data.objects.get(weapon)
    if ob is None:
        return rest_r.inverted() @ Vector((0, -1, 0))
    bpy.context.view_layer.update()
    xs = [c[0] for c in ob.bound_box]
    ys = [c[1] for c in ob.bound_box]
    zs = [c[2] for c in ob.bound_box]
    ext = [max(v) - min(v) for v in (xs, ys, zs)]
    axis = Vector((0, 0, 0))
    axis[ext.index(max(ext))] = 1.0
    in_arm = arm.matrix_world.inverted().to_3x3() @ (ob.matrix_world.to_3x3() @ axis)
    hand = arm.pose.bones["RightHand"].matrix.to_3x3()
    return (hand.inverted() @ in_arm).normalized()


def settle(arm, cls, action_name, key_frames, start, end, legs=True, reach=None, relax=False, open_=None,
           side_dirs=None, off_flip=False):
    """Per-frame pass over the active action: planted feet and two-handed grip.

    legs=False leaves the feet alone (retargeted clips already plant them).
    reach (armature-space Vector) moves the weapon hand that far by IK, hand
    rotation kept, before the off hand is pinned back onto the haft; used to
    hold a weapon further from the body than the clip does.
    """
    frames = list(range(start, end + 1))
    names = ["Hips"] + [side + n for side in ("Left", "Right") for n in
                        ("UpperLeg", "LowerLeg", "Foot", "Shoulder") + ARM_BONES]
    tune = relax if isinstance(relax, dict) else None
    grip = TWO_HANDED_GRIP.get(cls) if relax else None
    if grip and grip in arm.pose.bones:
        names.append(grip)
    else:
        grip = None
    s = sample(arm, frames, names)
    solved = {f: {} for f in frames}

    # in-place gaits slide the planted foot back on purpose (the game moves the body)
    if legs and (cls != "sluagh" or action_name != "death") and action_name not in ("walk", "run"):
        for side in ("Left", "Right"):
            tg = foot_targets(s, frames, key_frames, side)
            for f in frames:
                t = tg.get(f)
                if t is not None:
                    solved[f].update(_chain_solve(arm, s, f, (side + "UpperLeg", side + "LowerLeg", side + "Foot"), t))

    if reach is not None and reach.length > 1e-4:
        arm_names = ("RightUpperArm", "RightLowerArm", "RightHand")
        for f in frames:
            W = s[f]
            res = _chain_solve(arm, s, f, arm_names, W["RightHand"].translation + reach)
            moved = res["RightHand"].translation - W["RightHand"].translation
            solved[f].update(res)
            W.update(res)
            W["RightMiddleProximal"] = W["RightMiddleProximal"].copy()
            W["RightMiddleProximal"].translation += moved
            if grip:
                W[grip] = W[grip].copy()
                W[grip].translation += moved

    if open_:
        o = dict(open_)
        if cls in TWO_HANDED:
            o.pop("left", None)  # the off hand is pinned to the haft below; widen it through its own pass
        open_arms(arm, s, frames, solved, o, side_dirs)

    if cls in TWO_HANDED:  # both hands on a two-handed haft in every clip (M, 20 Dec)
        haft_local = _haft_in_hand(arm, TWO_HANDED[cls])
        first = s[frames[0]]
        haft0 = (first["RightHand"].to_3x3() @ haft_local).normalized()
        if relax:
            moved = relax_wrists(arm, s, frames, solved, haft_local, "Right", tune)
            if grip:
                key_socket(arm, grip, frames, {f: s[f][grip] for f in frames}, {f: moved[f][1] for f in frames})
        spacing = (_palm(first, "Left") - _palm(first, "Right")).dot(haft0)
        if abs(spacing) < 0.2:
            spacing = 0.32 if spacing >= 0 else -0.32
        if off_flip:  # off hand on the other side of the weapon hand (e.g. toward the head)
            spacing = -spacing
        for f in frames:
            W = s[f]
            haft = (W["RightHand"].to_3x3() @ haft_local).normalized()
            target_palm = _palm(W, "Right") + haft * spacing
            off = (target_palm - _palm(W, "Left")).length
            # attacks keep both hands on the haft; a dodge lets go when the pose does
            w = 1.0 if action_name != "dodge" else 1.0 - min(max((off - GRIP_FULL) / (GRIP_FREE - GRIP_FULL), 0.0), 1.0)
            if w <= 0:
                continue
            wrist_fk = W["LeftHand"].translation
            target = wrist_fk.lerp(target_palm - (_palm(W, "Left") - wrist_fk), _ease(w))
            res = _chain_solve(arm, s, f, ("LeftUpperArm", "LeftLowerArm", "LeftHand"), target)
            solved[f].update(res)
            if relax:
                knuck = res["LeftHand"] @ (W["LeftHand"].inverted() @ W["LeftMiddleProximal"].translation)
                W.update(res)
                W["LeftMiddleProximal"] = W["LeftMiddleProximal"].copy()
                W["LeftMiddleProximal"].translation = knuck
        if open_ and open_.get("left", {}).get("elbow"):
            open_arms(arm, s, frames, solved, {"left": {"elbow": open_["left"]["elbow"]}}, side_dirs)
        if relax:
            relax_wrists(arm, s, frames, solved, haft_local, "Left", tune)

    write(arm, frames, solved, s)


# ---------------------------------------------------------------- bow
BOW = "MainHand_Longbow"
FLEX_TIP = 0.11      # limb tips come back toward the archer at full draw (m)
FLEX_IN = 0.025      # and in along the stave
SHIVER = (-0.16, 0.07, -0.03, 0.0)  # string weights on release, every 2 frames


def _islands(mesh):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    seen, out = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            comp.append(x.index)
            for e in x.link_edges:
                o = e.other_vert(x)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        out.append(comp)
    bm.free()
    return out


def build_bow(arm, anchor_world):
    """Replace the bow's straight string with a bendable one and add the Draw shape key.

    anchor_world: where the draw hand's palm is at full draw (armature space, posed),
    converted here into the bow's own space with the bow at that same pose.
    Returns (bow, string_centre_local, nock_local) for per-frame weights.
    """
    bow = bpy.data.objects[BOW]
    me = bow.data
    anchor = bow.matrix_world.inverted() @ anchor_world
    co = [v.co.copy() for v in me.vertices]
    string = None
    for comp in _islands(me):
        pts = [co[i] for i in comp]
        ext = sorted((max(p[k] for p in pts) - min(p[k] for p in pts)) for k in range(3))
        if ext[2] > 1.2 and ext[1] < 0.01:
            string = comp
    if string is None:
        raise RuntimeError("bow string not found")
    s_pts = [co[i] for i in string]
    axis = max((Vector(p) - Vector(q) for p in s_pts for q in s_pts), key=lambda v: v.length).normalized()
    centre = sum(s_pts, Vector()) / len(s_pts)
    half = max((p - centre).dot(axis) for p in s_pts)
    top, bot = centre + axis * half, centre - axis * half
    stave = [i for i in range(len(co)) if i not in set(string)]
    grip = sum((co[i] for i in stave if abs((co[i] - centre).dot(axis)) < 0.08), Vector())
    grip /= max(1, len([i for i in stave if abs((co[i] - centre).dot(axis)) < 0.08]))
    belly = grip - centre
    belly = (belly - axis * belly.dot(axis)).normalized()

    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    uv_layer = bm.loops.layers.uv.active
    string_set = set(string)
    string_uv = None
    if uv_layer is not None:
        for f_ in bm.faces:
            if all(v.index in string_set for v in f_.verts):
                string_uv = f_.loops[0][uv_layer].uv.copy()
                break
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in string], context="VERTS")
    # new string: two thin 4-sided tubes, top -> nock -> bottom, sharing the nock ring
    side = axis.cross(belly).normalized()
    r = 0.0035  # reads at game distance
    rings = []
    for c in (top, centre, bot):
        rings.append([bm.verts.new(c + (side * math.cos(a) + belly * math.sin(a)) * r)
                      for a in (0, math.pi / 2, math.pi, 1.5 * math.pi)])
    for ra, rb in zip(rings, rings[1:]):
        for k in range(4):
            face = bm.faces.new((ra[k], ra[(k + 1) % 4], rb[(k + 1) % 4], rb[k]))
            face.material_index = 0
            face.smooth = True
            if uv_layer is not None and string_uv is not None:
                for loop in face.loops:
                    loop[uv_layer].uv = string_uv
    bm.verts.index_update()
    nock_ids = {v.index for v in rings[1]}
    bm.to_mesh(me)
    bm.free()

    bow.shape_key_add(name="Basis")
    key = bow.shape_key_add(name="Draw")
    for v in me.vertices:
        p = v.co
        u = (p - centre).dot(axis) / half
        if v.index in nock_ids:
            key.data[v.index].co = p + (anchor - centre)
            continue
        uu = min(abs(u), 1.0)
        bend = -belly * FLEX_TIP * uu * uu - axis * math.copysign(FLEX_IN * uu * uu, u)
        key.data[v.index].co = p + bend
    key.slider_min, key.slider_max = -1.0, 1.5
    return bow, centre, anchor


def bow_weights(arm, bow, centre, anchor, frames, draw_from, release):
    """Draw weight per frame: where the draw hand is along the string's pull line."""
    scene = bpy.context.scene
    pull = anchor - centre
    out = {}
    for f in frames:
        if f < draw_from or f >= release:
            out[f] = 0.0
            continue
        scene.frame_set(f)
        pb = {n: arm.pose.bones[n].matrix for n in ("RightHand", "RightMiddleProximal")}
        palm = pb["RightHand"].translation.lerp(pb["RightMiddleProximal"].translation, 0.9)
        local = bow.matrix_world.inverted() @ palm
        out[f] = max(0.0, min(1.25, (local - centre).dot(pull) / pull.length_squared))
    for i, w in enumerate(SHIVER):
        f = release + i * 2
        if f in out:
            out[f] = w
    return out


def key_bow(bow, name, weights):
    key = bow.data.shape_keys
    key.animation_data_create()
    act = bpy.data.actions.new(name + "_bow")
    act.use_fake_user = True
    key.animation_data.action = act
    blk = key.key_blocks["Draw"]
    for f, w in sorted(weights.items()):
        blk.value = w
        blk.keyframe_insert("value", frame=f)
    track = key.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, act)
    key.animation_data.action = None
