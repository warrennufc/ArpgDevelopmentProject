"""Pure-Python maths behind the retarget tools, kept free of Blender so it can be unit tested.

Vectors are plain (x, y, z) tuples with Z up; quaternions are (w, x, y, z) tuples.
retarget.py and retarget_bvh.py call these from inside Blender.
"""
import math
import statistics


def _sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def _len_sq(v):
    return sum(x * x for x in v)


def best_cycle(features, pmin, pmax, max_start=150):
    """Find the cleanest loop in a run of per-frame feature vectors.

    features[i] is a list of 3D points for frame i (joints relative to the hips).
    Returns (error, start, period) with pmin <= period < pmax, where error is the
    summed squared distance between frame start and frame start + period.
    Returns None when the window is too short for any period.
    """
    best = None
    for a in range(0, min(max_start, len(features) - pmax - 1)):
        fa = features[a]
        for period in range(pmin, pmax):
            err = sum(_len_sq(_sub(x, y)) for x, y in zip(fa, features[a + period]))
            if best is None or err < best[0]:
                best = (err, a, period)
    return best


def close_loop_values(values):
    """Spread the last-minus-first gap linearly over a curve so its ends meet."""
    m = len(values) - 1
    if m <= 0:
        return list(values)
    err = values[0] - values[m]
    return [v + err * i / m for i, v in enumerate(values)]


def continuous_quats(quats):
    """Flip quaternion signs so neighbours stay in the same hemisphere (no 360-degree spins)."""
    out = []
    prev = None
    for q in quats:
        q = tuple(q)
        if prev is not None and sum(a * b for a, b in zip(q, prev)) < 0:
            q = tuple(-c for c in q)
        out.append(q)
        prev = q
    return out


def travel_speed(start, end, frames, fps):
    """Ground speed (m/s) of a clip that travels from start to end hips over `frames` frames."""
    if frames <= 0:
        return 0.0
    d = math.hypot(end[0] - start[0], end[1] - start[1])
    return d * fps / frames


def inplace_speed(left, right, fps, contact_band=0.03):
    """Ground speed (m/s) an in-place loop was captured at, read from its planted feet.

    left and right are per-frame toe positions. A foot counts as planted
    between two frames when it is within `contact_band` metres of the floor
    (the lowest toe point in the clip) on both. In an in-place clip a planted
    foot slides back at exactly the speed the body would travel, so playing the
    loop at velocity / speed keeps it planted in the game.
    Returns (median slide speed, number of planted foot-frames); (0.0, n) when
    nothing slides (idle). Few planted frames, or a speed far from what the
    stride suggests, means the source clip's feet are not plant-consistent.
    """
    floor = min(p[2] for p in list(left) + list(right))
    speeds = []
    for track in (left, right):
        for a, b in zip(track, track[1:]):
            if a[2] - floor <= contact_band and b[2] - floor <= contact_band:
                speeds.append(math.hypot(b[0] - a[0], b[1] - a[1]) * fps)
    if not speeds:
        return 0.0, 0
    return statistics.median(speeds), len(speeds)
