"""Pure maths for deform_check.py, kept free of bpy so it can be unit tested.

A joint is a polyline A-J-B (parent start, joint, child end). A skin vertex's
"radius" is its distance to that polyline. When a joint bends or twists badly
the skin near it collapses towards the bones (radius ratio well below 1) or
balloons out (well above 1).
"""

import numpy as np


def seg_dist(p, a, b):
    """Distance from each point in p (N x 3) to the segment a-b."""
    ab = b - a
    denom = float(ab @ ab) or 1e-12
    t = np.clip(((p - a) @ ab) / denom, 0.0, 1.0)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def polyline_dist(p, a, j, b):
    """Distance from each point to the two-segment polyline a-j-b."""
    return np.minimum(seg_dist(p, a, j), seg_dist(p, j, b))


def ring_mask(rest, a, j, b, weight, radius_cap=0.08, min_weight=0.3):
    """Vertices that belong to the joint: near j at rest and weighted to it."""
    reach = min(0.6 * min(np.linalg.norm(j - a), np.linalg.norm(b - j)), radius_cap)
    near = np.linalg.norm(rest - j, axis=1) <= reach
    return near & (weight >= min_weight)


def radius_ratios(rest, posed, rest_pts, posed_pts):
    """Per-vertex posed/rest distance to the joint polyline."""
    r0 = polyline_dist(rest, *rest_pts)
    r1 = polyline_dist(posed, *posed_pts)
    return r1 / np.maximum(r0, 1e-4)


def joint_score(ratios):
    """(p10, p90) of the ratios: p10 low = collapse, p90 high = bulge."""
    if len(ratios) == 0:
        return 1.0, 1.0
    return float(np.percentile(ratios, 10)), float(np.percentile(ratios, 90))


def poke_mask(rest_out, posed_out, posed_in, cover=0.025, deep=0.02):
    """Skin vertices with cloth over them at rest that have come through it when posed.

    *_out is how far a line from the vertex along the skin's own normal goes
    before it meets a garment (inf: never), posed_in the same going inward. Skin
    is through the cloth when nothing covers it any more and cloth lies just
    behind it. Cloth that has only lifted off is still in front, or is gone on
    both sides. Works for a single sheet and for cloth with a thickness.
    """
    return (rest_out <= cover) & (posed_out > deep) & (posed_in <= deep)


def flag(p10, p90, collapse=0.7, bulge=1.45):
    """Plain-words verdict for one joint in one frame."""
    if p10 < collapse:
        return "collapse"
    if p90 > bulge:
        return "bulge"
    return ""


# Largest roll (degrees, about the bone's own long axis, from rest) each bone
# can carry on our body before the skin near its parent joint pinches. Real
# forearm pronation lives in LowerArm; the hand itself barely rolls.
TWIST_BUDGET = {
    "UpperArm": 90.0,
    "LowerArm": 90.0,
    "Hand": 60.0,
    "UpperLeg": 45.0,
    "LowerLeg": 45.0,
}


def twist_deg(w, x, y, z):
    """Roll about local +Y (the bone axis) of a local rotation quaternion.

    Uses the swing-twist split: the twist part is (w, 0, y, 0) normalised.
    Result is in [-180, 180).
    """
    if abs(w) < 1e-12 and abs(y) < 1e-12:
        return 0.0
    deg = np.degrees(2.0 * np.arctan2(y, w))
    return float((deg + 180.0) % 360.0 - 180.0)


def over_budget(bone, twist):
    """Degrees past the budget for a humanoid bone name (0 when fine)."""
    for part, limit in TWIST_BUDGET.items():
        if bone.endswith(part):
            return max(0.0, abs(twist) - limit)
    return 0.0
