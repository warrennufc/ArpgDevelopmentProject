"""Pure maths for half-joint helper bones (docs/art/blender/half_joints.py).

Our skeleton has no twist or helper bones, so the skin ring at an elbow, wrist
or knee is a straight blend of two bones. When the joint bends hard or rolls
past ~90 deg that blend collapses (pinch, candy wrapper). A half-joint helper
sits at the joint, parented to the upper bone, and always turns half as far as
the lower bone. Moving part of the ring's weight onto it spreads the bend and
the roll over the whole ring, which keeps the skin's volume.
"""

import numpy as np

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
# relative roll is large, so a big roll is shared between the two bones. The
# child's world rotation (and so the hand and the weapon) stays exactly the same.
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
    """Roll in degrees about local +Y (swing-twist split), in [-180, 180)."""
    deg = np.degrees(2.0 * np.arctan2(q[2], q[0]))
    return float((deg + 180.0) % 360.0 - 180.0)


def spread_roll(q_parent, q_child, rest_rel, limit):
    """Share a child's excess roll with its parent bone.

    q_parent, q_child: local (pose basis) rotations, w-first.
    rest_rel: the child's rest rotation in the parent's rest frame.
    Returns new (q_parent, q_child). parent * rest_rel * child is unchanged, so
    the child's world rotation is exactly the same; the parent only turns about
    its own long axis, so its direction is the same too.
    """
    q_parent = np.asarray(q_parent, dtype=float)
    q_child = np.asarray(q_child, dtype=float)
    r = np.asarray(rest_rel, dtype=float)
    # A tilted rest frame makes one pass land a few degrees off, so repeat.
    for _ in range(4):
        t_child = roll_of(q_child)
        if abs(t_child) <= limit + 0.5:
            break
        keep = float(np.clip((t_child + roll_of(q_parent)) / 2.0, -limit, limit))
        e = t_child - keep
        q_parent = qmul(q_parent, roll_y(e))
        q_child = qmul(qmul(qmul(qconj(r), roll_y(-e)), r), q_child)
    return q_parent, q_child
