"""Plain maths for hand_bones.py (no Blender), so it can be unit tested.

The palm bone stands in for the little-finger metacarpal: a real hand closes round a thick
handle by folding that side of the palm toward the thumb, which a rigid palm cannot do.
"""

import numpy as np

CUP_MAX_DEG = 16.0  # little-finger metacarpal flexes about 15-20 degrees in a power grip
CUP_FULL_CURL_DEG = 60.0  # little-finger knuckle curl at which the palm is fully cupped
MAX_INFLUENCES = 4  # glTF skins keep four bones per vertex; a fifth is dropped silently


def smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def palm_share(across, along):
    """Share of the Hand bone's weight that moves to the palm bone.

    across: 0 at the ring-finger knuckle, 1 at the little-finger knuckle (and beyond).
    along:  0 at the wrist, 1 at the knuckle line.
    The share is 0 on the thumb side of the ring finger and at the wrist, so the wrist
    ring and the other fingers deform exactly as before.
    """
    return smooth(np.asarray(across, dtype=float)) * smooth((np.asarray(along, dtype=float) - 0.15) / 0.55)


def cup_angle(curl_deg):
    """Palm cup in degrees for a little-finger knuckle curl in degrees."""
    return CUP_MAX_DEG * float(smooth(np.asarray(curl_deg, dtype=float) / CUP_FULL_CURL_DEG))


def cap_influences(weights, limit=MAX_INFLUENCES):
    """Keep the `limit` largest weights in each row and rescale to the row's old total."""
    w = np.array(weights, dtype=float)
    if w.shape[1] <= limit:
        return w
    total = w.sum(axis=1, keepdims=True)
    drop = np.argsort(w, axis=1)[:, : w.shape[1] - limit]
    np.put_along_axis(w, drop, 0.0, axis=1)
    kept = w.sum(axis=1, keepdims=True)
    return np.where(kept > 0, w * total / np.where(kept > 0, kept, 1.0), w)
