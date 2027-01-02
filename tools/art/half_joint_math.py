"""Pure maths for half-joint helper bones (docs/art/blender/half_joints.py).

Our skeleton has no twist or helper bones, so the skin ring at an elbow, wrist
or knee is a straight blend of two bones. When the joint bends hard or rolls
past ~90 deg that blend collapses (pinch, candy wrapper). A half-joint helper
sits at the joint, parented to the upper bone, and always turns half as far as
the lower bone. Moving part of the ring's weight onto it spreads the bend and
the roll over the whole ring, which keeps the skin's volume.
"""

import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "animation"))
from joint_metrics import bone_roll  # noqa: E402

# helper name: (parent bone, bone it follows at half rotation)
HELPERS = {}
for _s in ("Left", "Right"):
    HELPERS[_s + "ElbowHalf"] = (_s + "UpperArm", _s + "LowerArm")
    HELPERS[_s + "WristHalf"] = (_s + "LowerArm", _s + "Hand")
    HELPERS[_s + "KneeHalf"] = (_s + "UpperLeg", _s + "LowerLeg")

SHARE = 0.85  # most weight a vertex right on the joint gives the helper
REACH_CAP = 0.09  # metres


def reach(parent_len, child_len, cap=REACH_CAP):
    """How far from the joint the helper's influence reaches."""
    return min(0.6 * min(parent_len, child_len), cap)


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def helper_share(dist, radius, share=SHARE):
    """Fraction of a vertex's parent+child weight that moves to the helper."""
    return share * smoothstep(1.0 - np.asarray(dist, dtype=float) / radius)


def split_weights(w_parent, w_child, dist, radius, share=SHARE):
    """New (parent, child, helper) weights; their sum equals the old pair's."""
    f = helper_share(dist, radius, share)
    wp = np.asarray(w_parent, dtype=float)
    wc = np.asarray(w_child, dtype=float)
    return wp * (1.0 - f), wc * (1.0 - f), (wp + wc) * f


def half_rotation(w, x, y, z):
    """The quaternion that turns half as far (slerp from identity by 0.5)."""
    q = np.array([w, x, y, z], dtype=float)
    q /= np.linalg.norm(q)
    if q[0] < 0.0:  # take the short way round
        q = -q
    h = np.array([1.0 + q[0], q[1], q[2], q[3]])
    return tuple(h / np.linalg.norm(h))


# Roll handed up the chain before the helpers are keyed: (parent, child, most
# roll the child keeps). The skin ring between two bones pinches when their
# relative roll is large, so the excess goes to the bone above. The child's
# world rotation (and so the hand and the weapon) stays exactly the same.
ROLL_KNEE = 15.0  # degrees either side of the limit over which the sharing eases in
SPREAD_PASSES = 4
SETTLE_BEND = (40.0, 80.0)  # degrees of bend over which the repeat passes fade out
SPREAD = []
for _s in ("Left", "Right"):
    SPREAD.append((_s + "LowerArm", _s + "Hand", 60.0))
    SPREAD.append((_s + "UpperArm", _s + "LowerArm", 90.0))


def qmul(a, b):
    aw, ax, ay, az = a
    bw, bx, by, bz = b
    return np.array(
        [
            aw * bw - ax * bx - ay * by - az * bz,
            aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw,
        ]
    )


def qconj(q):
    return np.array([q[0], -q[1], -q[2], -q[3]])


def roll_y(deg):
    h = np.radians(deg) / 2.0
    return np.array([np.cos(h), 0.0, np.sin(h), 0.0])


def roll_of(q):
    """Roll in degrees about local +Y (joint_metrics.bone_roll), in [-180, 180)."""
    return bone_roll(*q)


def bend_of(q):
    """How far the bone's long axis (+Y) swings from rest, in degrees, 0 to 180."""
    return float(np.degrees(2.0 * np.arctan2(np.hypot(q[1], q[3]), np.hypot(q[0], q[2]))))


def unwrap(deg, prev):
    """deg moved by whole turns so it lands within 180 deg of prev (None: as is)."""
    if prev is None:
        return float(deg)
    return float(deg + 360.0 * np.round((prev - deg) / 360.0))


def kept_roll(deg, limit, knee=ROLL_KNEE):
    """How much of a roll the child keeps; the rest goes to the parent.

    All of it up to limit - knee, easing over to exactly limit at limit + knee.
    There is no jump and no kink: each extra degree hands over at most one degree.
    """
    a = abs(deg)
    if a <= limit - knee:
        return float(deg)
    if a >= limit + knee:
        return float(np.copysign(limit, deg))
    return float(np.copysign(a - (a - (limit - knee)) ** 2 / (4.0 * knee), deg))


def spread_roll(q_parent, q_child, rest_rel, limit, prev=None):
    """Hand a child's excess roll to its parent bone (how much: kept_roll).

    q_parent, q_child: local (pose basis) rotations, w-first.
    rest_rel: the child's rest rotation in the parent's rest frame.
    prev: the child's roll on the previous frame of the clip, as returned
    here. A roll of 179.9 then -179.9 deg is the same pose; reading it on the
    same side as the last frame stops a bone flipping ~240 deg in one frame.
    Within one clip a roll that keeps turning stays unwrapped (300, not -60).
    Reset prev at the start of each clip.
    Returns new (q_parent, q_child, roll). parent * rest_rel * child is
    unchanged, so the child's world rotation is exactly the same; the parent
    only turns about its own long axis, so its direction is the same too.
    """
    q_parent = np.asarray(q_parent, dtype=float)
    q_child = np.asarray(q_child, dtype=float)
    r = np.asarray(rest_rel, dtype=float)
    roll = unwrap(roll_of(q_child), prev)
    keep = kept_roll(roll, limit)
    if keep == roll:
        return q_parent, q_child, roll
    # With a tilted rest frame one pass leaves the child a few degrees off, so repeat, a
    # fixed number of times (stopping at a tolerance would be a step). On a hard bend
    # repeating diverges (a real elbow at 90 deg jumped 100 deg in one step), so the
    # repeats fade out with the bend and a bent joint may stay a few degrees over its limit.
    settle = float(smoothstep((SETTLE_BEND[1] - bend_of(q_child)) / (SETTLE_BEND[1] - SETTLE_BEND[0])))
    e = roll - keep
    for _ in range(SPREAD_PASSES):
        q_parent = qmul(q_parent, roll_y(e))
        q_child = qmul(qmul(qmul(qconj(r), roll_y(-e)), r), q_child)
        e = settle * (unwrap(roll_of(q_child), keep) - keep)
    return q_parent, q_child, roll


def spread_clip(tracks, rest_rel):
    """Run spread_roll over a whole clip.

    tracks: bone name -> list of local rotations, one per frame, all read from
    the source clip before anything is keyed. rest_rel: child -> rest rotation
    in the parent's frame. Returns new tracks for the bones that change on any
    frame; each covers every frame, so no source key is left in between.
    """
    out = {b: [np.asarray(q, dtype=float) for q in t] for b, t in tracks.items()}
    changed = set()
    for parent, child, limit in SPREAD:
        prev = None
        for i, (qp, qc) in enumerate(zip(out[parent], out[child])):
            new_p, new_c, prev = spread_roll(qp, qc, rest_rel[child], limit, prev)
            if not np.allclose(new_p, qp):
                changed |= {parent, child}
            out[parent][i], out[child][i] = new_p, new_c
    return {b: out[b] for b in changed}
