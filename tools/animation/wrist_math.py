"""Arm geometry for the straight-wrist pass (straight_wrists.py), with no Blender in it so
it can be unit tested. Points and directions are numpy arrays of three numbers."""

import math

import numpy as np

STRETCH = 0.995  # of the arm's full length: the elbow never locks dead straight


def unit(v):
    n = float(np.linalg.norm(v))
    return v / n if n > 1e-9 else v


def rotation(axis, deg):
    """3x3 rotation of `deg` degrees about `axis` (Rodrigues)."""
    x, y, z = unit(np.asarray(axis, float))
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    a = math.radians(deg)
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * (k @ k)


def elbow_for(shoulder, elbow, wrist, upper, fore, swing=0.0):
    """Where the elbow goes for a wrist at `wrist`: on the side the old `elbow` was, swung
    `swing` degrees about the shoulder-to-wrist line. `upper` and `fore` are the two bone
    lengths. Returns (elbow, wrist); the wrist comes back pulled inside the arm's reach."""
    s, e, w = (np.asarray(p, float) for p in (shoulder, elbow, wrist))
    v = w - s
    d = min(float(np.linalg.norm(v)), (upper + fore) * STRETCH)
    axis = unit(v)
    w = s + axis * d
    x = (d * d + upper * upper - fore * fore) / (2 * d)
    h = math.sqrt(max(upper * upper - x * x, 0.0))
    side = (e - s) - axis * float((e - s) @ axis)
    if np.linalg.norm(side) < 1e-5:  # the old arm was dead straight: any side will do
        side = np.cross(axis, [0.0, 0.0, 1.0] if abs(axis[2]) < 0.9 else [1.0, 0.0, 0.0])
    side = rotation(axis, swing) @ unit(side)
    return s + axis * x + side * h, w


def bend(hand_line, elbow, wrist):
    """Degrees between the forearm (elbow to wrist) and `hand_line`, the direction the
    forearm has in a hand whose wrist is straight. 0 = the wrist is locked in line."""
    c = float(unit(np.asarray(hand_line, float)) @ unit(np.asarray(wrist, float) - np.asarray(elbow, float)))
    return math.degrees(math.acos(max(-1.0, min(1.0, c))))


def cheapest(rolls, swings, worst, roll_price, swing_price):
    """The (roll, swing) pair with the least worst-frame bend plus what the move itself costs."""
    return min(((r, s) for r in rolls for s in swings),
               key=lambda k: worst(*k) + roll_price * abs(k[0]) + swing_price * abs(k[1]))


def smooth_loop(values, passes=3):
    """Soften the frame-to-frame steps of a looping angle track (degrees, may wrap at 180).
    The track is unwrapped round the loop, each pass averages a frame with its two
    neighbours (1-2-1), and the loop's seam is treated like any other pair of frames."""
    v = np.asarray(values, float)
    n = len(v)
    if n < 3:
        return list(v)
    d = (np.diff(np.concatenate([v, v[:1]])) + 180.0) % 360.0 - 180.0  # steps, seam included
    d = d - d.sum() / n  # a loop comes back to where it started
    v = v[0] + np.concatenate([[0.0], np.cumsum(d)[:-1]])
    for _ in range(passes):
        v = (np.roll(v, 1) + 2 * v + np.roll(v, -1)) / 4
    return list(v)


def angle_about(axis, ref, v):
    """Signed degrees from `ref` to `v` about `axis`, both taken square to the axis."""
    a = unit(np.asarray(axis, float))
    r = np.asarray(ref, float) - a * float(np.asarray(ref, float) @ a)
    w = np.asarray(v, float) - a * float(np.asarray(v, float) @ a)
    return math.degrees(math.atan2(float(a @ np.cross(r, w)), float(r @ w)))


FOREARM_SHARE = 0.5  # of the hand's roll about the arm's length that the forearm bone carries


def forearm_share(hand_roll, share=FOREARM_SHARE):
    """Degrees the forearm rolls about its length for a hand whose roll on a hinge forearm is
    hand_roll: a steady share with no threshold, so it never steps from frame to frame."""
    return ((hand_roll + 180.0) % 360.0 - 180.0) * share
