"""The one definition of each hand, wrist and bone-roll measure (issue #130). No Blender.

Every tool that measures a wrist, a bone's roll or a palm calls this file, so two tools can never give
two verdicts on one clip. Places are three numbers and turns are 3x3 matrices, in any one right-handed
space (Blender's armature space, glTF's or Godot's): only the joints' places and turns are used, never
which way up the space is. tests/support/kit_grip_probe.gd measures the wrist bend and the palm gap the
same way in Godot. Limits live in joint_limits.json, which the Godot test reads too.

Wrist (wrist_angles), in degrees from the rest pose, where the hand continues the forearm:
  flexion    the bend toward the back of the hand (+) or the palm (-);
  deviation  the bend toward the little finger (+) or the index finger (-);
  twist      the Hand bone's roll from rest (bone_roll). A mirrored hand reads the opposite sign.
Flexion and deviation are the two parts of one bend, so flexion^2 + deviation^2 = bend^2 and neither
ever reads more than the wrist is really bent. Reading each from its own side view does not do that: a wrist bent
85 degrees straight back with 5 degrees of deviation would show 45 degrees of it.

Bone roll (bone_roll): the turn from rest about the bone's own long axis (+Y), the twist part of the
swing-twist split of the bone's local turn, in [-180, 180).

Palm point (palm_point): the skin in the hollow of the palm, where a handle belongs. It lies under the
middle of the four knuckles, PALM_BACK toward the wrist and PALM_DEPTH out along the palm's normal.
Palm gap (surface_gap): from there to the nearest point of an item's surface, never to a vertex.
Palm centre (palm_centre): the middle of the line from the wrist to the middle knuckle, inside the
flesh. It says where a hand is (the boxes in hold_spec.json, centimetres along a haft), not how well it grips.
"""
import json
import math
import os
from dataclasses import dataclass

import numpy as np

with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "joint_limits.json"), encoding="utf-8") as _fh:
    LIMITS = json.load(_fh)
PALM_DEPTH = LIMITS["palm_depth_m"]
PALM_BACK = LIMITS["palm_back_m"]
KNUCKLES = ("IndexProximal", "MiddleProximal", "RingProximal", "LittleProximal")


def unit(v):
    n = float(np.linalg.norm(v))
    return v / n if n > 1e-12 else v


def _angle(a, b):
    """Degrees between two directions; exact for tiny angles too."""
    return math.degrees(math.atan2(float(np.linalg.norm(np.cross(a, b))), float(a @ b)))


def unscaled(m):
    """The turn in a 3x3 or 4x4 matrix, without its scale."""
    m = np.asarray(m, float)[:3, :3]
    return m / np.linalg.norm(m, axis=0)


def quaternion(m):
    """A 3x3 turn as (w, x, y, z)."""
    m = np.asarray(m, float)
    squares = np.array([1 + m[0, 0] + m[1, 1] + m[2, 2], 1 + m[0, 0] - m[1, 1] - m[2, 2],
                        1 - m[0, 0] + m[1, 1] - m[2, 2], 1 - m[0, 0] - m[1, 1] + m[2, 2]])
    (wx, wy, wz) = (m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1])
    (xy, xz, yz) = (m[0, 1] + m[1, 0], m[0, 2] + m[2, 0], m[1, 2] + m[2, 1])
    rows = ((squares[0], wx, wy, wz), (wx, squares[1], xy, xz), (wy, xy, squares[2], yz), (wz, xz, yz, squares[3]))
    return unit(np.array(rows[int(np.argmax(squares))]))


def bone_roll(w, x, y, z):  # noqa: ARG001 - the whole quaternion, so that no caller has to pick its parts
    """Degrees a bone rolls about its own length (+Y), from its local turn from rest; in [-180, 180)."""
    if abs(w) < 1e-12 and abs(y) < 1e-12:
        return 0.0
    return (math.degrees(2.0 * math.atan2(y, w)) + 180.0) % 360.0 - 180.0


def turn_from_rest(rest, now):
    """Degrees between a bone's turn in its parent at rest and now (both 3x3)."""
    q = quaternion(np.asarray(rest, float).T @ np.asarray(now, float))
    return math.degrees(2.0 * math.atan2(float(np.linalg.norm(q[1:])), abs(float(q[0]))))


def palm_normal(side, wrist, knuckles):
    """The way the palm faces, out of the hand. knuckles: index, middle, ring and little."""
    index, middle, _, little = np.asarray(knuckles, float)
    out = unit(np.cross(index - little, middle - np.asarray(wrist, float)))
    return out if side == "Right" else -out


@dataclass(frozen=True)
class RestHand:
    """What the measures need of one hand in the rest pose. All in the Hand bone's own axes except `turn`."""
    line: np.ndarray  # the forearm's direction
    back: np.ndarray  # square to line, toward the palm: where the forearm goes when the hand bends back
    side: np.ndarray  # square to both, toward the index finger
    turn: np.ndarray  # the Hand bone's turn in the forearm bone's axes
    knuckle_line: np.ndarray  # from the little finger's knuckle to the index finger's
    palm: np.ndarray  # the palm point, from the wrist


def rest_hand(side, elbow, forearm_turn, wrist, hand_turn, knuckles):
    """Read a RestHand off the rest pose. knuckles: the index, middle, ring and little finger's knuckles."""
    elbow, wrist, knuckles = (np.asarray(p, float) for p in (elbow, wrist, knuckles))
    hand = np.asarray(hand_turn, float)
    line = unit(wrist - elbow)
    normal = palm_normal(side, wrist, knuckles)
    back = unit(normal - line * float(normal @ line))
    across = unit(knuckles[0] - knuckles[3])
    toward = np.cross(line, back)
    if toward @ across < 0:
        toward = -toward
    ahead = knuckles[1] - wrist
    ahead = unit(ahead - across * float(ahead @ across))  # square to the knuckle line, toward the fingers
    palm = knuckles.mean(axis=0) + normal * PALM_DEPTH - ahead * PALM_BACK - wrist
    return RestHand(*(hand.T @ v for v in (line, back, toward)), np.asarray(forearm_turn, float).T @ hand,
                    *(hand.T @ v for v in (across, palm)))


def wrist_bend(line, elbow, wrist):
    """Degrees between the forearm and `line`, the direction the forearm has when this hand's wrist is straight."""
    return _angle(np.asarray(line, float), np.asarray(wrist, float) - np.asarray(elbow, float))


def wrist_angles(rest, elbow, forearm_turn, wrist, hand_turn):
    """(flexion, deviation, twist) in degrees from rest; see the top of this file."""
    hand = np.asarray(hand_turn, float)
    f = hand.T @ unit(np.asarray(wrist, float) - np.asarray(elbow, float))
    flat, across = float(f @ rest.back), float(f @ rest.side)
    off = math.hypot(flat, across)
    bend = math.degrees(math.atan2(off, float(f @ rest.line)))
    share = bend / off if off > 1e-12 else 0.0
    local = rest.turn.T @ np.asarray(forearm_turn, float).T @ hand
    return flat * share, across * share, bone_roll(*quaternion(local))


def palm_point(rest, wrist, hand_turn):
    """The skin in the hollow of the palm, for a hand at `wrist` turned by `hand_turn`."""
    return np.asarray(wrist, float) + np.asarray(hand_turn, float) @ rest.palm


def palm_centre(wrist, middle_knuckle):
    """The middle of the hand, between the wrist and the middle knuckle. Takes one frame or a row of frames."""
    return (np.asarray(wrist, float) + np.asarray(middle_knuckle, float)) / 2


def surface_gap(point, triangles):
    """Distance from a point to the nearest point of a surface. triangles: N x 3 corners x 3."""
    p, t = np.asarray(point, float), np.asarray(triangles, float)
    a, b, c = t[:, 0], t[:, 1], t[:, 2]
    n = np.cross(b - a, c - a)
    size = (n * n).sum(1)
    flat = size > 1e-20
    size = np.where(flat, size, 1.0)
    v = (np.cross(p - a, c - a) * n).sum(1) / size
    w = (np.cross(b - a, p - a) * n).sum(1) / size
    over = flat & (v >= 0) & (w >= 0) & (v + w <= 1)  # the point stands over the triangle itself
    best = np.where(over, ((p - a) * n).sum(1) ** 2 / size, np.inf)
    for start, end in ((a, b), (b, c), (c, a)):
        edge = end - start
        along = np.clip(((p - start) * edge).sum(1) / np.maximum((edge * edge).sum(1), 1e-20), 0.0, 1.0)
        best = np.minimum(best, ((p - start - along[:, None] * edge) ** 2).sum(1))
    return math.sqrt(float(best.min()))
