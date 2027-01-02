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
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "tools", "animation"))
import joint_metrics as jm  # noqa: E402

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
    """The point in the fist that a hand rolls and turns about here. It builds poses; gaps are
    measured from joint_metrics.palm_point."""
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
    return jm.bone_roll(*q)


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
    b = arm.data.bones
    line = b[side + "Hand"].matrix_local.to_3x3().inverted() @ (
        b[side + "Hand"].head_local - b[side + "LowerArm"].head_local)
    bend = jm.wrist_bend(hand.to_3x3() @ line, res[side + "LowerArm"].translation, hand.translation)
    cost = bend + 0.5 * max(0.0, abs(_twist(arm, side, res[side + "LowerArm"], hand)) - TWIST_FREE)
    return cost, res, knuck


def relax_wrists(arm, s, frames, solved, haft_local, side, tune=None, turns=None):
    """Roll one hand round the haft until its wrist is as straight as it can be (M, 21 Dec).

    The haft stays in the palm; only how the hand wraps it changes, and the
    arm follows by IK. Returns {frame: (old hand world, new hand world)} so the
    weapon hand's grip socket can be counter-rolled and the weapon stays put.
    """
    import numpy as np
    t = dict(swing_range=SWING_RANGE, swing_cost=SWING_COST, swing_move=SWING_MOVE, move=RELAX_MOVE)
    t.update({k: v for k, v in (tune or {}).items() if k not in ("Left", "Right")})
    t.update((tune or {}).get(side, {}))
    states = [(a, e) for a in range(-RELAX_RANGE, RELAX_RANGE + 1, RELAX_STEP)
              for e in range(-int(t["swing_range"]), int(t["swing_range"]) + 1, 10)]
    turns = turns or {}

    def haft(f):
        return (s[f]["RightHand"].to_3x3() @ (turns.get(f, Matrix.Identity(3)) @ haft_local)).normalized()
    cost = np.array([[_rolled(arm, s, f, side, haft(f), a, e)[0]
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
        axis = haft(f)
        old_hand = W[side + "Hand"].copy()
        _, res, knuck = _rolled(arm, s, f, side, axis, angle, swing)
        solved[f].update(res)
        W.update(res)
        W[side + "MiddleProximal"] = W[side + "MiddleProximal"].copy()
        W[side + "MiddleProximal"].translation = knuck
        moved[f] = (old_hand, res[side + "Hand"])
    return moved


def _straight(arm, W, side):
    """The hand's world matrix with the wrist locked in line with the forearm (M, 21 Dec).

    Only the fingers angle round a handle; the wrist keeps the rest pose's line
    to the forearm. The hand's own twist round its long axis (forearm roll) is
    kept, so the palm still faces the way the clip had it.
    """
    b = arm.data.bones
    rest = b[side + "LowerArm"].matrix_local.to_3x3().inverted() @ b[side + "Hand"].matrix_local.to_3x3()
    lo = W[side + "LowerArm"].to_3x3().normalized()
    # forearm roll (pronation) turns round the forearm's own long axis, so the hand keeps the
    # rest pose's line to the forearm whatever the roll
    rel = (lo.inverted() @ W[side + "Hand"].to_3x3().normalized()) @ rest.inverted()
    q = rel.to_quaternion()
    twist = Quaternion((q.w, 0.0, q.y, 0.0))
    twist = twist.normalized() if twist.magnitude > 1e-6 else Quaternion()
    m = (lo @ twist.to_matrix() @ rest).to_4x4()
    m.translation = W[side + "Hand"].translation
    return m


def straighten_hands(arm, s, frames, solved, sides):
    """Lock each listed wrist straight; the held weapon turns with the hand (its socket is a child)."""
    for f in frames:
        W = s[f]
        for side in sides:
            old = W[side + "Hand"]
            new = _straight(arm, W, side)
            knuck = new @ (old.inverted() @ W[side + "MiddleProximal"].translation)
            solved[f][side + "Hand"] = new
            W[side + "Hand"] = new
            W[side + "MiddleProximal"] = W[side + "MiddleProximal"].copy()
            W[side + "MiddleProximal"].translation = knuck


STRAIGHT_SWING = int(os.environ.get("STRAIGHT_SWING", 80))  # deg the elbow may lift or drop
STRAIGHT_STEP = 5
STRAIGHT_TWIST = float(os.environ.get("STRAIGHT_TWIST", 80))  # deg of forearm roll before it costs


def _held_axis(arm, side):
    """(object, long axis in object space) of the item held in this hand, or None."""
    best = None
    for ob in bpy.data.objects:
        if ob.type != "MESH" or ob.parent != arm or ob.parent_bone not in (side + "Hand", side + "HandGrip"):
            continue
        ext = [max(c[i] for c in ob.bound_box) - min(c[i] for c in ob.bound_box) for i in range(3)]
        i = max(range(3), key=lambda k: ext[k])
        if best is None or ext[i] > best[2]:
            axis = Vector((0.0, 0.0, 0.0))
            axis[i] = 1.0
            best = (ob, axis, ext[i])
    return None if best is None else best[:2]


def weapon_dirs(arm, frames, side):
    """Armature-space long-axis direction of the held item per frame, as the clip has it now."""
    held = _held_axis(arm, side)
    if held is None:
        return None
    ob, axis = held
    to_arm = arm.matrix_world.inverted()
    out = {}
    for f in frames:
        bpy.context.scene.frame_set(f)
        out[f] = ((to_arm @ ob.matrix_world).to_3x3() @ axis).normalized()
    return out


def _palm_normal_local(arm, side):
    """The palm's normal (joint_metrics.palm_normal) in the hand bone's frame, at rest."""
    b = arm.data.bones
    out = jm.palm_normal(side, b[side + "Hand"].head_local, [b[side + k].head_local for k in jm.KNUCKLES])
    return (b[side + "Hand"].matrix_local.to_3x3().inverted() @ Vector(out)).normalized()


def _straight_pose(arm, s, f, side, swing, w_hand, target, palm_off, seat=None, roll_max=None, slack=0.0):
    """Arm solved with the elbow swung `swing` deg and the wrist straight; forearm roll chosen
    so the held item points as close to `target` as it can. Returns (error deg, roll deg, worlds).

    seat=(palm normal in the hand, max deg, cost per deg): the item may also turn that far in
    the fist round the palm normal (the fingers take the angle, the haft stays across the palm);
    the chosen turn is returned in worlds["_seat"] (deg). roll_max caps the forearm roll (deg; past
    it the item turns instead of the forearm over-twisting); slack lets the wrist bend up to that
    many deg toward the target."""
    W = s[f]
    sh = W[side + "UpperArm"].translation
    wrist = W[side + "Hand"].translation
    W2 = dict(W)
    if swing:
        el = W[side + "LowerArm"].translation
        turn = Matrix.Rotation(math.radians(swing), 4, (wrist - sh).normalized())
        W2[side + "LowerArm"] = W[side + "LowerArm"].copy()
        W2[side + "LowerArm"].translation = sh + (turn @ (el - sh).to_4d()).to_3d()
    res = _chain_solve(arm, {f: W2}, f, (side + "UpperArm", side + "LowerArm", side + "Hand"), wrist)
    b = arm.data.bones
    rest = b[side + "LowerArm"].matrix_local.to_3x3().inverted() @ b[side + "Hand"].matrix_local.to_3x3()
    lo = res[side + "LowerArm"].to_3x3().normalized()
    t = lo.inverted() @ target  # roll is pronation round the forearm's long axis (its Y)
    phis = [0.0]
    if seat and seat[1] > 0:
        phis = [float(p) for p in range(-int(seat[1]), int(seat[1]) + 1, 5)]
    best = None
    for phi in phis:
        w = w_hand if not phi else Matrix.Rotation(math.radians(phi), 3, seat[0]) @ w_hand
        wf = rest @ w
        roll = math.atan2(t.x, t.z) - math.atan2(wf.x, wf.z)
        roll = (roll + math.pi) % (2 * math.pi) - math.pi
        if roll_max is not None:
            lim = math.radians(roll_max)
            roll = max(-lim, min(lim, roll))
        hand_rot = lo @ Matrix.Rotation(roll, 3, "Y") @ rest
        got = hand_rot @ w
        err = math.degrees(got.angle(target, 0.0))
        if slack and err > 1e-3:
            bend = min(err, slack)
            hand_rot = Matrix.Rotation(math.radians(bend), 3, got.cross(target).normalized()) @ hand_rot
            err -= bend
        score = err + (seat[2] * abs(phi) if seat else 0.0)
        if best is None or score < best[0]:
            best = (score, err, roll, hand_rot, phi)
    _, err, roll, hand_rot, phi = best
    hand = hand_rot.to_4x4()
    hand.translation = wrist
    res[side + "Hand"] = hand
    res["_seat"] = phi
    return err, math.degrees(roll), res


def straight_wrists(arm, s, frames, solved, side, dirs, tune=None, grip=None):
    """Wrist locked in line with the forearm (M, 21 Dec); the fingers alone angle round the handle.

    The held item turns with the hand, so to keep it pointing where the clip
    had it the forearm rolls (free) and the elbow lifts or drops; with
    tune["seat_max"] the item may also turn up to that many degrees in the fist
    round the palm normal (the fingers' angle, keyed on `grip`); whatever angle
    is left over turns the weapon a little. Path smoothed over the loop.
    Returns {frame: 3x3 turn of the item in the hand's frame}.
    """
    import numpy as np
    t = dict(swing_cost=0.15, err_cost=1.0, move=0.4, twist_cost=1.0, seat_max=0.0, seat_cost=0.3)
    t.update({k: v for k, v in (tune or {}).items() if k not in ("Left", "Right")})
    t.update((tune or {}).get(side, {}))  # per-hand overrides
    rng = int(t.get("swing_range", STRAIGHT_SWING))
    rmax, slack = t.get("roll_max"), float(t.get("slack", 0.0))
    states = list(range(-rng, rng + 1, STRAIGHT_STEP))
    seat = None
    if t["seat_max"] > 0 and grip:
        seat = (_palm_normal_local(arm, side), t["seat_max"], t["seat_cost"] / max(t["err_cost"], 1e-6))
    w_hand = {f: s[f][side + "Hand"].to_3x3().normalized().inverted() @ dirs[f] for f in frames}
    cost = []
    for f in frames:
        row = []
        for e in states:
            err, roll, res = _straight_pose(arm, s, f, side, e, w_hand[f], dirs[f], None, seat, rmax, slack)
            row.append(t["err_cost"] * err + t["swing_cost"] * abs(e)
                       + t["twist_cost"] * max(0.0, abs(roll) - STRAIGHT_TWIST)
                       + (t["seat_cost"] * abs(res["_seat"]) if seat else 0.0))
        cost.append(row)
    cost = np.array(cost)
    sa = np.array(states, dtype=float)
    step = t["move"] * np.abs(sa[:, None] - sa[None, :])
    n = len(frames)
    loop = np.concatenate([cost, cost, cost])
    acc, back = loop[0].copy(), []
    for i in range(1, len(loop)):
        tot = acc[:, None] + step
        back.append(tot.argmin(0))
        acc = tot.min(0) + loop[i]
    path = [int(acc.argmin())]
    for bk in reversed(back):
        path.append(int(bk[path[-1]]))
    path = path[::-1][n:2 * n]
    errs, phis, turns, worlds, hands = [], [], {}, {}, {}
    for i, f in enumerate(frames):
        W = s[f]
        err, _, res = _straight_pose(arm, s, f, side, states[path[i]], w_hand[f], dirs[f], None, seat,
                                     rmax, slack)
        phi = res.pop("_seat", 0.0)
        errs.append(err)
        phis.append(phi)
        old_hand = W[side + "Hand"].copy()
        new_hand = res[side + "Hand"]
        local = Matrix.Rotation(math.radians(phi), 3, seat[0]) if (seat and phi) else Matrix.Identity(3)
        turns[f] = local
        if seat and grip in W:
            piv = old_hand.inverted() @ _palm(W, side)
            m = Matrix.Translation(piv) @ local.to_4x4() @ Matrix.Translation(-piv)
            worlds[f] = new_hand @ m @ old_hand.inverted() @ W[grip]
            hands[f] = new_hand
        knuck = new_hand @ (old_hand.inverted() @ W[side + "MiddleProximal"].translation)
        solved[f].update(res)
        W.update(res)
        W[side + "MiddleProximal"] = W[side + "MiddleProximal"].copy()
        W[side + "MiddleProximal"].translation = knuck
        if f in worlds:
            W[grip] = worlds[f]
    if worlds:
        key_socket(arm, grip, frames, worlds, hands)
    if os.environ.get("STRAIGHT_DEBUG"):
        print("STRAIGHT", side, "swing", [states[p] for p in path][:: max(1, n // 8)],
              "weapon turn %.0f-%.0f" % (min(errs), max(errs)),
              "seat %.0f..%.0f" % (min(phis), max(phis)))
    return turns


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
           side_dirs=None, off_flip=False, straight=None, straight_tune=None, grip_shift=None, off_shift=None):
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
    tune_s = straight_tune
    grip = TWO_HANDED_GRIP.get(cls) if relax else None
    if grip and grip in arm.pose.bones:
        names.append(grip)
    else:
        grip = None
    straight = list(straight or [])
    dirs = {side: weapon_dirs(arm, frames, side) for side in straight}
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
        turns = {}
        if "Right" in straight and dirs.get("Right"):  # wrist straight; the haft turns with the hand
            turns = straight_wrists(arm, s, frames, solved, "Right", dirs["Right"], tune_s, grip) or {}
        elif relax:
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
            haft = (W["RightHand"].to_3x3() @ (turns.get(f, Matrix.Identity(3)) @ haft_local)).normalized()
            target_palm = _palm(W, "Right") + haft * spacing
            if grip_shift:  # the haft was moved in the right fist (animate "shift"): the off hand follows it
                target_palm = target_palm + W["RightHand"].to_3x3().normalized() @ Vector(grip_shift)
            if off_shift:  # and the off fist sits on the haft as the source's does (off-hand frame, m)
                target_palm = target_palm - W["LeftHand"].to_3x3().normalized() @ Vector(off_shift)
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
            relax_wrists(arm, s, frames, solved, haft_local, "Left", tune, turns)
    else:
        for side in straight:
            if dirs.get(side):
                straight_wrists(arm, s, frames, solved, side, dirs[side], tune_s)
            else:
                straighten_hands(arm, s, frames, solved, [side])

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
