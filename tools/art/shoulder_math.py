"""Pure maths for the shoulder helper bones (docs/art/blender/half_joints.py, issue #101).

The upper arm turns up to 135 deg and rolls up to 165 deg against the collarbone.
With the skin blended straight from chest to upper arm, the ring round the joint
collapses. Three helpers per side sit on the shoulder joint, are parented to the
collarbone (Shoulder), and split that turn into steps the skin can follow:

  <Side>ShoulderHalf    half the arm's swing, no roll    chest -> arm transition
  <Side>ArmUnrolled     all of the swing, no roll        top of the upper arm
  <Side>ArmHalfRolled   all of the swing, half the roll  middle of the upper arm
  <Side>UpperArm        everything                       elbow end

A pose only needs the arm's own rotation, no history, so the game computes the
helpers after every blend and hit reaction (scripts/art/joint_helpers.gd is the
same maths; tests/data/shoulder_helper_cases.json keeps the two in step).
Quaternions are (w, x, y, z), relative to rest, in the UpperArm's rest frame.
"""

import numpy as np
from half_joint_math import half_rotation, qconj, qmul, roll_of, roll_y, smoothstep

SIDES = ("Left", "Right")
STEPS = ("ShoulderHalf", "ArmUnrolled", "ArmHalfRolled")
HELPERS = {side + step: (side + "Shoulder", side + "UpperArm") for side in SIDES for step in STEPS}

# Roll is measured against an arm that hangs forward and a little out (left side,
# Blender armature space: +X hero's left, -Y forward, +Z up). The opposite
# direction, where roll has no meaning, is up behind the back: no arm gets there.
NEUTRAL = np.array([0.3, -0.81, -0.51]) / np.linalg.norm([0.3, -0.81, -0.51])
FULL_ROLL = 165.0  # no clip rolls further; past it the half-roll eases to 0, so that 180 and -180 agree

ROLL_FROM, ROLL_TO = 0.1, 0.85  # along the upper arm (0 shoulder, 1 elbow): roll runs in between
SMOOTH_PASSES = 6
REGION = (0.16, 0.24)  # metres from the joint: weights are smoothed in full, then not at all
COVER_GAP = (0.015, 0.03)  # skin this far under a garment moves with it in full, then not at all
BESIDE = (0.004, 0.015)  # and skin this far past the garment's edge likewise
LAYER_GAP = 0.006  # metres: cloth with an inside and an outside is thinner than this
PART = 0.006  # metres the inside of thick cloth is moved further in...
HEM = (0.005, 0.02)  # ...but not at an edge: from this close to one, to this far
TUCK = 0.006  # metres the covered skin is moved inward
MAX_INFLUENCES = 4


def neutral_in_bone(rest_rotation, side):
    """NEUTRAL in the UpperArm's own rest frame. rest_rotation: 3x3, bone to armature."""
    mirror = np.array([1.0 if side == "Left" else -1.0, 1.0, 1.0])
    return np.asarray(rest_rotation, dtype=float).T @ (NEUTRAL * mirror)


def arc(a, b):
    """Shortest turn from unit vector a to unit vector b."""
    q = np.concatenate([[1.0 + a @ b], np.cross(a, b)])
    n = np.linalg.norm(q)
    if n < 1e-6:  # straight opposite: any axis across a will do
        axis = np.cross(a, [1.0, 0.0, 0.0] if abs(a[0]) < 0.9 else [0.0, 0.0, 1.0])
        return np.concatenate([[0.0], axis / np.linalg.norm(axis)])
    return q / n


def swing_and_roll(q, neutral):
    """Split q = swing * roll_y(degrees). The swing is identity at rest."""
    w, x, y, z = np.asarray(q, dtype=float) / np.linalg.norm(q)
    along = np.array([2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)])
    swing = qmul(arc(neutral, along), arc(np.array([0.0, 1.0, 0.0]), neutral))
    return swing, roll_of(qmul(qconj(swing), [w, x, y, z]))


def half_roll(deg):
    """Half the roll, easing back to 0 between FULL_ROLL and 180 so it never jumps."""
    a = abs(deg)
    ease = 1.0 - smoothstep((a - FULL_ROLL) / (180.0 - FULL_ROLL))
    return float(np.copysign(min(a, FULL_ROLL) / 2.0 * ease, deg))


def helper_rotations(q, neutral):
    """Rotations of ShoulderHalf, ArmUnrolled and ArmHalfRolled for an UpperArm rotation q."""
    swing, roll = swing_and_roll(q, neutral)
    return np.array(half_rotation(*swing)), swing, qmul(swing, roll_y(half_roll(roll)))


def smooth(values, edges, passes=SMOOTH_PASSES):
    """Average every row of values with its neighbours, half and half, a few times."""
    values = np.asarray(values, dtype=float)
    count = np.maximum(np.bincount(edges.ravel(), minlength=len(values)), 1)[:, None]
    for _ in range(passes):
        total = np.zeros_like(values)
        np.add.at(total, edges[:, 0], values[edges[:, 1]])
        np.add.at(total, edges[:, 1], values[edges[:, 0]])
        values = np.where(count > 0, 0.5 * values + 0.5 * total / count, values)
    return values


def split_arm(chest, arm, along):
    """Hand the chest and UpperArm weights of each vertex on to the helpers.

    chest, arm: weight on all the body bones together, and on UpperArm.
    along: place along the upper arm, 0 at the shoulder, 1 at the elbow.
    Returns (chest, half, unrolled, half_rolled, arm); the sum stays the same, and
    so does the mean turn, so an arm keeps the direction its weights gave it.
    """
    chest, arm = np.asarray(chest, dtype=float), np.asarray(arm, dtype=float)
    total = chest + arm
    p = arm / np.maximum(total, 1e-9)
    on_arm = p * p * total
    r = np.clip((np.asarray(along, dtype=float) - ROLL_FROM) / (ROLL_TO - ROLL_FROM), 0.0, 1.0)
    return (
        (1.0 - p) ** 2 * total,
        2.0 * p * (1.0 - p) * total,
        on_arm * np.maximum(0.0, 1.0 - 2.0 * r),
        on_arm * (1.0 - np.abs(2.0 * r - 1.0)),
        on_arm * np.maximum(0.0, 2.0 * r - 1.0),
    )


def limit_influences(weights, most=MAX_INFLUENCES):
    """At most this many weights per row, summing to 1.

    The largest weight that has to go is taken off all of them, instead of just
    dropping it. Where two bones trade places between neighbouring vertices
    dropping one is a jump, and tears thin slits in the cloth.
    """
    weights = np.asarray(weights, dtype=float)
    if weights.shape[1] > most:
        weights = np.maximum(weights - np.sort(weights, axis=1)[:, -most - 1][:, None], 0.0)
    return weights / np.maximum(weights.sum(axis=1, keepdims=True), 1e-9)
