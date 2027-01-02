"""Two hands on the chaser's oar: where the shaft sits in the fists, and the arms that carry it.

Plain numpy, no Blender, so tools/animation/tests can check it. Points are metres in Blender's axes:
Z up, the body facing -Y, its right at -X. Turns are quaternions (w, x, y, z) that say how a bone
has turned in the world from its rest pose, as in locomotion.py.

The oar sits in the right fist with one fixed transform, so the right hand follows the oar exactly
and the left one is solved onto the shaft. What is free is how far each hand is rolled round the
shaft and where each elbow goes. solve_arm tries a grid of both on every frame and takes the path
through the frames that bends the wrists and the elbows least.
"""
import math

import numpy as np

SIDES = ("Left", "Right")
SIGN = {"Left": 1.0, "Right": -1.0}  # the way each arm points along X
RADIUS = 0.0185  # of the shaft where the hands are
PALM = 0.024  # metres from the knuckle line to the palm's skin (grip_math.PALM)
BACK = 0.022  # metres from the knuckle line to the hollow of the palm (grip_math.seat_back)
STRETCH = 0.985  # of the arm's length: no elbow locks
PALM_UP = 10.0  # degrees the forearm is turned palm up from the rest pose in the middle of its range
ROLLS, SWINGS = 20, 15  # steps of the search round the shaft and round the shoulder-to-wrist line
SETTLE = 12  # frames over which a clip's ends settle onto the pose they are given
WILD = 0.3  # how much more a joint costs that whips round in one frame


def fru(forward, right, up):
    """A point or direction given as forward, right, up."""
    return np.array([-right, -forward, up], float)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def qmul(a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    aw, ax, ay, az = np.moveaxis(a, -1, 0)
    bw, bx, by, bz = np.moveaxis(b, -1, 0)
    return np.stack([aw * bw - ax * bx - ay * by - az * bz, aw * bx + ax * bw + ay * bz - az * by,
                     aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw], -1)


def qinv(q):
    return np.asarray(q, float) * np.array([1.0, -1.0, -1.0, -1.0])


def qrot(q, v):
    q, v = np.asarray(q, float), np.asarray(v, float)
    t = 2.0 * np.cross(q[..., 1:], v)
    return v + q[..., :1] * t + np.cross(q[..., 1:], t)


def about(axis, angle):
    """Turn of `angle` radians about an axis; both may be arrays."""
    half = np.asarray(angle, float)[..., None] / 2
    return np.concatenate([np.cos(half), np.sin(half) * unit(axis)], -1)


def between(a, b):
    """The smallest turn that takes direction a onto direction b."""
    a, b = np.broadcast_arrays(unit(a), unit(b))
    w = 1.0 + np.sum(a * b, -1, keepdims=True)
    return unit(np.concatenate([np.maximum(w, 1e-9), np.cross(a, b)], -1))


def frame_turn(a0, b0, a1, b1):
    """The turn that takes direction a0 onto a1 and b0 as near as it can be onto b1."""
    def basis(a, b):
        x = unit(a)
        z = unit(np.cross(x, b))
        return np.stack([x, np.cross(z, x), z], -1)
    m = basis(a1, b1) @ np.swapaxes(basis(np.asarray(a0, float), np.asarray(b0, float)), -1, -2)
    return from_matrix(m)


def from_matrix(m):
    m = np.asarray(m, float)
    xx, yy, zz = m[..., 0, 0], m[..., 1, 1], m[..., 2, 2]
    parts = np.stack([1 + xx + yy + zz, 1 + xx - yy - zz, 1 - xx + yy - zz, 1 - xx - yy + zz], -1)
    rows = np.stack([
        np.stack([parts[..., 0], m[..., 2, 1] - m[..., 1, 2], m[..., 0, 2] - m[..., 2, 0],
                  m[..., 1, 0] - m[..., 0, 1]], -1),
        np.stack([m[..., 2, 1] - m[..., 1, 2], parts[..., 1], m[..., 0, 1] + m[..., 1, 0],
                  m[..., 0, 2] + m[..., 2, 0]], -1),
        np.stack([m[..., 0, 2] - m[..., 2, 0], m[..., 0, 1] + m[..., 1, 0], parts[..., 2],
                  m[..., 1, 2] + m[..., 2, 1]], -1),
        np.stack([m[..., 1, 0] - m[..., 0, 1], m[..., 0, 2] + m[..., 2, 0], m[..., 1, 2] + m[..., 2, 1],
                  parts[..., 3]], -1)], -2)
    best = np.argmax(parts, -1)
    return unit(np.take_along_axis(rows, best[..., None, None], -2)[..., 0, :])


def rotation_vector(q):
    q = np.where(np.asarray(q)[..., :1] < 0, -np.asarray(q, float), q)
    size = np.linalg.norm(q[..., 1:], axis=-1, keepdims=True)
    return unit(q[..., 1:]) * 2 * np.arctan2(size, q[..., :1])


def smooth(values, radius, loop=False):
    """Gaussian blur along the first axis; a track that is no loop keeps its two ends."""
    v = np.asarray(values, float)
    if radius <= 0:
        return v.copy()
    r = int(math.ceil(radius * 3))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / radius) ** 2)
    k /= k.sum()
    n = len(v)
    i = np.arange(n)[:, None] + np.arange(-r, r + 1)[None]
    if loop:
        return np.tensordot(k, v[i % n], (0, 1))
    far = v[np.clip(i, 0, n - 1)] * 1.0
    low, high = i < 0, i > n - 1  # mirrored through the ends, so that value and slope hold there
    far[low] = 2 * v[0] - v[np.clip(-i, 0, n - 1)][low]
    far[high] = 2 * v[-1] - v[np.clip(2 * (n - 1) - i, 0, n - 1)][high]
    return np.tensordot(k, far, (0, 1))


class Grip:
    """How a handle lies in one fist, from the rest places of that hand's joints."""

    def __init__(self, rest, side, diag):
        """diag: degrees the shaft's blade end leans from the knuckle line toward the fingers."""
        knuckle = {f: np.array(rest[f"{side}{f}Proximal"], float) for f in ("Index", "Middle", "Ring", "Little")}
        self.wrist = np.array(rest[side + "Hand"], float)
        middle = sum(knuckle.values()) / 4
        across = unit(knuckle["Index"] - knuckle["Little"])
        out = unit(middle - self.wrist)
        palm = unit(np.cross(out, across)) * SIGN[side]  # out of the palm, towards the curled fingers
        along = unit(out - across * (out @ across))
        a = math.radians(diag)
        self.shaft = unit(across * math.cos(a) + along * math.sin(a))  # from the butt to the blade
        self.palm = palm
        self.centre = middle + palm * (RADIUS + PALM) - along * BACK
        self.skin = middle + palm * PALM - along * BACK
        self.offset = self.centre - self.wrist


def slerp(a, b, w):
    """From turn a to turn b the short way; w is an array of shares."""
    return qmul(a, from_vector(rotation_vector(qmul(qinv(a), b)) * np.asarray(w, float)[:, None]))


def from_vector(v):
    size = np.linalg.norm(v, axis=-1)
    return np.concatenate([np.cos(size / 2)[..., None], np.sin(size / 2)[..., None] * unit(v)], -1)


def led(socket, shoulder, arm, info, rest, side, windows, ends):
    """Lets an arm lead the oar between two holds: in each window (first frame, last frame) its three joints turn
    the short way from the pose at one end to the pose at the other. `ends`: the joints' turns in the carry,
    which the arm has on the clip's first and last frame. The hand, and the oar in it, go where that takes them."""
    arm, names = dict(arm), [side + b for b in ("UpperArm", "LowerArm", "Hand")]
    chain = [socket] + [arm[b].copy() for b in names]
    local = [qmul(qinv(a), b) for a, b in zip(chain, chain[1:])]
    last = len(socket) - 1
    for first, end in windows:
        u = np.linspace(0, 1, end - first + 1)
        ease = u * u * (3 - 2 * u)
        for joint, home in zip(local, ends):
            a = home if first == 0 else joint[first]
            b = home if end == last else joint[end]
            joint[first:end + 1] = slerp(a, b, ease)
    turn, at, places = socket, shoulder, []
    for name, joint, child in zip(names, local, ("LowerArm", "Hand", None)):
        turn = arm[name] = qmul(turn, joint)
        if child:
            at = at + qrot(turn, np.array(rest[side + child], float) - np.array(rest[name], float))
            places.append(at)
    fore = unit(np.array(rest[side + "Hand"], float) - np.array(rest[side + "LowerArm"], float))
    bend = np.sum(qrot(arm[names[2]], fore) * qrot(arm[names[1]], fore), -1)
    info.update(elbow=places[0], wrist=places[1], hand=arm[names[2]], bend=np.degrees(np.arccos(np.clip(bend, -1, 1))))
    return arm, info


def solve_arm(chest, shoulder, hold, shaft, rest, side, grip, loop=False, taste=None, reference=None,
              near=None, windows=()):
    """The turns of upper arm, forearm and hand on every frame.

    chest: turn of the UpperChest per frame; shoulder: the UpperArm joint; hold and shaft: where the middle
    of this fist goes and the direction to the blade. near: {"socket": turn of the collarbone per frame, "turns":
    the three joints' turns under their parents in the pose the game blends to, "most": degrees no joint should
    be away from them}. Returns {bone: turns} and {"bend": degrees...}.
    """
    # pole: out, up, back; twist, turns: the middle of the forearm's range and how far either way; firm: how
    # much it costs to leave that range; wrist: the price of a bent wrist against all else
    want = {"straight": True, "pole": (0.9, -0.5, 0.35), "twist": SIGN[side] * PALM_UP, "turns": 85, "firm": 1, "wrist": 1,
            **(taste or {})}
    n = len(hold)
    up0, low0, hand0 = (np.array(rest[side + b], float) for b in ("UpperArm", "LowerArm", "Hand"))
    upper, fore = np.linalg.norm(low0 - up0), np.linalg.norm(hand0 - low0)
    upper_dir, fore_dir = unit(low0 - up0), unit(hand0 - low0)
    hinge0 = unit(np.cross(upper_dir, fore_dir))
    base = np.zeros((n, 4))  # the hand on the shaft at roll 0, carried along without a twist
    base[0] = between(grip.shaft, shaft[0])
    for i in range(1, n):
        base[i] = qmul(between(shaft[i - 1], shaft[i]), base[i - 1])
    gap = 0.0
    if loop:  # what the trip round the loop twisted, given back evenly
        last = qmul(between(shaft[-1], shaft[0]), base[-1])
        gap = float(rotation_vector(qmul(last, qinv(base[0]))) @ shaft[0])
        base = qmul(about(shaft, -gap * np.arange(n) / n), base)
    out, up, back = want["pole"]
    pole = qrot(chest, np.array([SIGN[side] * out, back, up]))

    def pose(roll, swing):
        """Everything about the arm; roll and swing have the shape (frames, choices)."""
        k = (slice(None), None)
        hand = qmul(about(shaft[k], roll), base[k])
        wrist = hold[k] - qrot(hand, grip.offset)
        line = wrist - shoulder[k]
        far = np.linalg.norm(line, axis=-1)
        d = np.minimum(far, (upper + fore) * STRETCH)
        axis = unit(line)
        x = (d * d + upper ** 2 - fore ** 2) / (2 * d)
        h = np.sqrt(np.maximum(upper ** 2 - x * x, 1e-8))
        p = pole[k] - axis * np.sum(pole[k] * axis, -1, keepdims=True)
        p = qrot(about(axis, swing), unit(p))
        elbow = shoulder[k] + axis * x[..., None] + p * h[..., None]
        wrist = shoulder[k] + axis * d[..., None]
        a, f = unit(elbow - shoulder[k]), unit(wrist - elbow)
        hinge = unit(np.cross(a, f))
        q_up = frame_turn(upper_dir, hinge0, a, hinge)
        q_low = frame_turn(fore_dir, hinge0, f, hinge)
        local = qmul(qinv(q_low), hand)
        bent = np.degrees(np.arccos(np.clip(np.sum(qrot(hand, fore_dir) * f, -1), -1, 1)))
        arm = qrot(qinv(hand), f)  # the forearm as the hand sees it: straight when it is fore_dir
        flat = unit(grip.palm - fore_dir * (grip.palm @ fore_dir))
        dev, flex = arm @ np.cross(flat, fore_dir) * SIGN[side], arm @ flat
        size = bent / np.maximum(np.hypot(dev, flex), 1e-6)
        dev, flex = dev * size, flex * size
        twist = np.degrees(2 * np.arctan2(np.sum(local[..., 1:] * fore_dir, -1), local[..., 0]))
        twist = (twist + 180) % 360 - 180
        own = qmul(qinv(chest[k]), q_up)
        spin = np.degrees(2 * np.arctan2(np.sum(own[..., 1:] * upper_dir, -1), own[..., 0]))
        spin = (spin + 180) % 360 - 180
        return dict(hand=hand, wrist=wrist, elbow=elbow, up=q_up, low=q_low, bend=bent, dev=dev, flex=flex,
                    twist=twist, spin=spin, short=far - d, swing=swing)

    def price(p):
        if want["straight"]:
            c = (p["bend"] / 25) ** 2 + 8 * np.maximum(p["bend"] - 40, 0) / 20
        else:  # toward the little finger a wrist goes far, toward the thumb it does not
            dev, flex = p["dev"], np.abs(p["flex"])
            c = np.where(dev > 0, dev / 45, dev / 22) ** 2 + (flex / 45) ** 2
            c = c + np.maximum(dev - 40, 0) / 4 + np.maximum(-dev - 20, 0) / 4 + np.maximum(flex - 45, 0) / 4
            c = (c + (np.maximum(p["bend"] - 55, 0) / 8) ** 2) * want["wrist"]
        # the rest pose has the palms half down: from there a forearm turns further up than down
        turned = (p["twist"] - want["twist"] + 180) % 360 - 180
        c = c + (turned / 80) ** 2 + np.maximum(np.abs(turned) - want["turns"], 0) / 6 * want["firm"]
        c = c + 0.6 * (p["spin"] / 70) ** 2 + np.maximum(np.abs(p["spin"]) - 90, 0) / 10
        c = c + 1.2 * (1 - np.cos(p["swing"])) + (p["short"] / 0.01) ** 2
        # the elbow stays out of the ribs; in front of them it may come in
        seat = qrot(qinv(chest)[:, None], p["elbow"] - shoulder[:, None])
        inside = seat[..., 0] * SIGN[side] - 0.6 * np.minimum(seat[..., 1], 0)
        c = c + (np.maximum(0.02 - inside, 0) / 0.015) ** 2
        if near is not None:
            low = qmul(p["low"], about(fore_dir, np.radians(p["twist"] * 0.5)))
            chain = (near["socket"][:, None], p["up"], low, p["hand"])
            for parent, child, goal, most in zip(chain, chain[1:], near["turns"], np.broadcast_to(near["most"], 3)):
                away = np.sum(qmul(qinv(parent), child) * goal, -1)
                away = np.degrees(2 * np.arccos(np.clip(np.abs(away), 0, 1)))
                c = c + (np.maximum(away - most, 0) / near.get("soft", 8)) ** 2
        return c

    def track(roll, swing, pull):
        """The cheapest path through (frames, choices)."""
        p = pose(roll, swing)
        c = price(p)
        if reference is not None:  # the first and the last frame are given
            for at, f in ((0, 0), (-1, n - 1))[:reference.get("ends", 2)]:
                off = np.abs(np.sum(p["hand"][f] * reference["hand"][at], -1))
                c[f] += 400 * (1 - off) + (np.linalg.norm(p["elbow"][f] - reference["elbow"][at], axis=-1) / 0.01) ** 2
        for first, end in windows:
            c[first + (first > 0):end + (end == n - 1)] = 0.0  # led() fills these in
        order = list(range(n)) * (2 if loop else 1)
        total, came = c[order[0]].copy(), []
        for a, b in zip(order, order[1:]):
            move = np.linalg.norm(p["elbow"][b][None] - p["elbow"][a][:, None], axis=-1) / 0.03
            turned = (roll[b][None] - roll[a][:, None] + math.pi) % (2 * math.pi) - math.pi
            # an arm untwists the way it came: it never goes round past its end
            wound = sum(((p[k][b][None] - p[k][a][:, None]) / 15) ** 2 for k in ("twist", "spin"))
            way = move ** 2 + (turned / 0.15) ** 2 + wound
            cost = total[:, None] + pull * (way + WILD * way ** 2)
            best = np.argmin(cost, 0)
            came.append(best)
            total = cost[best, np.arange(len(best))] + c[b]
        path = [int(np.argmin(total))]
        for best in reversed(came):
            path.append(int(best[path[-1]]))
        path = path[::-1]
        pick = np.array(path[n:] if loop else path)
        i = np.arange(n)
        return np.unwrap(roll[i, pick]), np.unwrap(swing[i, pick])

    def grid(rolls, swings):
        r, s = np.meshgrid(rolls, swings, indexing="ij")
        return r.ravel(), s.ravel()

    r, s = grid(np.arange(ROLLS) * 2 * math.pi / ROLLS, np.arange(SWINGS) * 2 * math.pi / SWINGS)
    roll, swing = track(np.tile(r, (n, 1)), np.tile(s, (n, 1)), 0.15)
    for width in (0.14, 0.035):
        r, s = grid(np.linspace(-width, width, 7), np.linspace(-width, width, 7))
        roll, swing = track(roll[:, None] + r, swing[:, None] + s, 0.15)
    wide = want.get("smooth", 2.5)
    roll, swing = smooth(roll, wide, loop), smooth(swing, wide, loop)
    if not loop and reference is not None:  # the search ends on its grid: take the rest of the way to the ends
        for _ in range(2):  # the elbow's share moves with the wrist
            p = {k: v[:, 0] for k, v in pose(roll[:, None], swing[:, None]).items()}
            for at, f in ((0, 0), (-1, n - 1))[:reference.get("ends", 2)]:
                near_end = np.clip(1 - np.abs(np.arange(n) - f) / SETTLE, 0, 1)
                near_end = near_end * near_end * (3 - 2 * near_end)
                twist = rotation_vector(qmul(reference["hand"][at], qinv(p["hand"][f]))) @ shaft[f]
                axis = unit(p["wrist"][f] - shoulder[f])
                a, b = (e - shoulder[f] for e in (p["elbow"][f], reference["elbow"][at]))
                a, b = (v - axis * (v @ axis) for v in (a, b))
                roll = roll + near_end * twist
                swing = swing + near_end * math.atan2(np.cross(a, b) @ axis, a @ b)
    p = pose(roll[:, None], swing[:, None])
    p = {k: v[:, 0] for k, v in p.items()}
    # the forearm carries a steady half of the hand's roll, as straight_wrists.py does
    low = qmul(p["low"], about(fore_dir, np.radians(p["twist"] * 0.5)))
    turns = {side + "UpperArm": p["up"], side + "LowerArm": low, side + "Hand": p["hand"]}
    return turns, {k: p[k] for k in ("bend", "dev", "flex", "twist", "spin", "short", "elbow", "hand", "wrist")}


def collarbone(chest, neck_side, hold, rest, side, most=20.0, share=0.35):
    """Turns of one collarbone: it lifts and reaches after the hand, `most` degrees at the furthest."""
    at0, arm0 = np.array(rest[side + "Shoulder"], float), np.array(rest[side + "UpperArm"], float)
    bone = unit(arm0 - at0)
    chest = np.asarray(chest, float)
    at = neck_side
    arm = at + qrot(chest, arm0 - at0)
    want = qrot(qinv(chest), unit(hold - arm))  # the way to the hand, in the chest's own axes
    hang = unit(np.array([SIGN[side] * 0.35, -0.55, -0.75]))  # where a hand pulls the shoulder nowhere
    pull = rotation_vector(between(np.broadcast_to(hang, want.shape), want))
    lift = np.linalg.norm(pull, axis=-1, keepdims=True)
    size = math.radians(most) * np.tanh(lift * share / math.radians(most))
    axis = want - hang  # the shoulder follows the hand's way, seen from the collarbone's end
    axis = np.cross(np.broadcast_to(bone, axis.shape), axis)
    return qmul(chest, about(axis, size[:, 0]))


def hold_both(chest, chest_at, hold, shaft, rest, grips, spacing, loop=False, taste=None, reference=None,
              clavicle=20.0, near=None, windows=()):
    """Both arms on the oar. chest, chest_at: turn and place of the UpperChest; hold, shaft: the oar's middle of
    the right fist and its direction to the blade; spacing: metres from there back to the left fist.

    near: {"most": degrees, side: solve_arm's "turns"}; windows: see led(), for the right arm.
    Returns (turns per bone, report). Where the right arm is too short the oar comes along with its hand.
    """
    taste, reference = taste or {}, reference or {}
    origin = np.array(rest["UpperChest"], float)
    turns, report = {}, {}
    spacing = np.broadcast_to(np.asarray(spacing, float), (len(hold),))
    for side in ("Right", "Left"):
        goal = hold if side == "Right" else hold - shaft * spacing[:, None]
        root = chest_at + qrot(chest, np.array(rest[side + "Shoulder"], float) - origin)
        bone = collarbone(chest, root, goal, rest, side, clavicle)
        shoulder = root + qrot(bone, np.array(rest[side + "UpperArm"], float) - np.array(rest[side + "Shoulder"], float))
        own = {**near, "socket": bone, "turns": near[side]} if near and side in near else None
        arm, info = solve_arm(chest, shoulder, goal, shaft, rest, side, grips[side], loop, taste.get(side),
                              reference.get(side), own, windows if side == "Right" else ())
        if side == "Right" and windows:
            arm, info = led(bone, shoulder, arm, info, rest, side, windows, near[side])
        turns[side + "Shoulder"] = bone
        turns.update(arm)
        fist = info["wrist"] + qrot(info["hand"], grips[side].offset)
        if side == "Right":
            hold, shaft = fist, qrot(info["hand"], grips[side].shaft)
            report["hold"], report["shaft"] = hold, shaft
        skin = info["wrist"] + qrot(info["hand"], grips[side].skin - grips[side].wrist)
        away = skin - hold
        off = np.linalg.norm(away - shaft * np.sum(away * shaft, -1, keepdims=True), axis=-1)
        info["gap"] = np.abs(off - RADIUS)
        report[side] = info
    return turns, report


def weapon_grip(grip, rest_turn):
    """The oar under the RightHand bone as the glTF and Godot have it (Y up): position and (x, y, z, w).

    rest_turn: the bone's own turn in the rest pose, in glTF axes (w, x, y, z). The oar's +Y is the blade
    end; its flat faces (Z) look the way the palm does.
    """
    to_gltf = lambda v: np.array([v[0], v[2], -v[1]])  # noqa: E731
    y, face = to_gltf(grip.shaft), to_gltf(grip.palm)
    x = unit(np.cross(y, face))
    turn = qmul(qinv(rest_turn), from_matrix(np.stack([x, y, np.cross(x, y)], -1)))
    at = qrot(qinv(rest_turn), to_gltf(grip.offset))
    return {"bone": "RightHand", "position": [round(float(v), 5) for v in at],
            "quaternion": [round(float(turn[i]), 6) for i in (1, 2, 3, 0)]}
