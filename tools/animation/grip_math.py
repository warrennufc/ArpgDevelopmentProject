"""Grip and elbow geometry that needs no Blender, so it can be unit tested.

grip.py, regrip.py, open_elbows.py and clip_checks.py call these with numpy arrays and
turn the answers back into Blender vectors.
"""

import math

import numpy as np

import joint_metrics as jm

SKIN = 0.0095  # finger half-thickness: bone line to skin
PALM = jm.PALM_DEPTH  # m, knuckle line to palm skin (2.6 cm on the castaway hand, less 2 mm of give)
# The steepest a handle can lie across the palm (degrees from the knuckle line) with all four
# fingers still wrapping it, measured on the castaway hand for handles of 1.1 to 1.9 cm
# radius: 25 closes evenly, 35 leaves the handle along the index finger.
WRAP_MAX_DIAG = 25.0
JOINT_MAX = (90, 110, 65)  # most a knuckle, middle and end joint bend in a grip (degrees)
CURL = (0.75, 1.0, 0.6)  # proximal : intermediate : distal share of one finger curl

GRIP_LIMIT = jm.LIMITS["grip_gap_cm"]  # most the palm may sit off the handle (joint_metrics.surface_gap)
DIAG_SLACK = 3.0  # degrees of measuring error allowed past WRAP_MAX_DIAG


def seat_back(r):
    """How far behind the knuckle line (toward the wrist) a handle of radius r sits in the
    palm. 2.2 cm puts it in the hollow of the palm, where all four fingers wrap it evenly;
    a thin wand held like a baton stays nearer the fingers, or the little finger loses it."""
    return jm.PALM_BACK if r >= 0.0125 else 0.012


def pca(points):
    """(centre, main axis, largest eigenvalue, trace) of a cloud of points."""
    P = np.asarray(points, dtype=float)
    c = P.mean(axis=0)
    d = P - c
    cov = d.T @ d / len(P)
    # power iteration for the largest eigenvector, then the eigenvalue spread
    v = np.array([1.0, 0.3, 0.2])
    v /= np.linalg.norm(v)
    for _ in range(60):
        w = cov @ v
        n = np.linalg.norm(w)
        if n < 1e-12:
            break
        v = w / n
    return c, v, float(np.linalg.norm(cov @ v)), float(np.trace(cov))


def haft_line(points):
    """(point, direction to the head, radius) of a hafted weapon's haft.

    The main axis of the whole mesh is pulled off the haft by a one-sided head (2-3 cm at
    the grip of an axe), which leaves the handle beside the fist instead of in it. The
    haft is found as the cylinder through the middle of the butt end that the most
    vertices lie on."""
    P = np.asarray(points, dtype=float)
    c, d, _, _ = pca(P)
    t = (P - c) @ d
    rad = np.linalg.norm((P - c) - np.outer(t, d), axis=1)
    lo, hi = t.min(), t.max()
    third = (hi - lo) / 3
    if rad[t > hi - third].max() < rad[t < lo + third].max():  # the wider end is the head
        d, t = -d, -t
        lo, hi = t.min(), t.max()
    butt = P[t < lo + 0.03].mean(axis=0)
    a = d / np.linalg.norm(d)
    u = np.cross(a, [0.0, 0.0, 1.0] if abs(a[2]) < 0.9 else [1.0, 0.0, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(a, u)
    best = (-1, a, 0.017)
    rel = P - butt
    for i in np.radians(np.arange(-8, 8.01, 0.5)):
        for j in np.radians(np.arange(-8, 8.01, 0.5)):
            ax = a + u * np.tan(i) + w * np.tan(j)
            ax /= np.linalg.norm(ax)
            rr = np.linalg.norm(rel - np.outer(rel @ ax, ax), axis=1)
            for r0 in np.arange(0.008, 0.0261, 0.001):
                n = int((np.abs(rr - r0) < 0.0015).sum())
                if n > best[0]:
                    best = (n, ax, float(r0))
    # The search starts from the mesh's main axis, so its answer shifts a few millimetres
    # with the weapon's pose. Settle it on the mesh itself: the line through the centres of
    # the full rings of vertices that lie on that cylinder.
    ax, r0 = best[1], best[2]
    tt = rel @ ax
    off = rel - np.outer(tt, ax)
    on = np.abs(np.linalg.norm(off, axis=1) - r0) < 0.003
    u2 = np.cross(ax, [0.0, 0.0, 1.0] if abs(ax[2]) < 0.9 else [1.0, 0.0, 0.0])
    u2 /= np.linalg.norm(u2)
    w2 = np.cross(ax, u2)
    centres, order, start = [], np.argsort(tt), 0
    idx = [k for k in order if on[k]]
    for n in range(1, len(idx) + 1):
        if n == len(idx) or tt[idx[n]] - tt[idx[n - 1]] > 0.005:
            ring = idx[start:n]
            start = n
            ang = np.sort(np.arctan2(off[ring] @ w2, off[ring] @ u2))
            gaps = np.diff(np.concatenate([ang, [ang[0] + 2 * np.pi]]))
            if len(ring) >= 6 and gaps.max() < np.radians(100):  # all the way round
                centres.append(P[ring].mean(axis=0))
    if len(centres) >= 2:
        C = np.array(centres)
        mid = C.mean(axis=0)
        line = np.linalg.svd(C - mid)[2][0]
        if line @ ax < 0:
            line = -line
        butt = mid + line * ((butt - mid) @ line)
        rr = np.linalg.norm((P[idx] - butt) - np.outer((P[idx] - butt) @ line, line), axis=1)
        return butt, line, float(np.median(rr))
    return butt, best[1], best[2]


def handle_span(points, c, d, hand_t):
    """A guarded weapon's handle along axis d through c: (t of its middle, radius), or None.

    A knife's handle is the stretch between the guard (the nearest wide ring) and the
    pommel end, on the side of the guard where the hand is (hand_t). A low-poly handle has
    rings only at its two ends, so its radius is read from the vertices past the guard."""
    P, c, d = np.asarray(points, dtype=float), np.asarray(c, dtype=float), np.asarray(d, dtype=float)
    t = (P - c) @ d
    rad = np.linalg.norm((P - c) - np.outer(t, d), axis=1)
    wide = t[rad > 0.022]
    if not len(wide):
        return None
    top = abs(hand_t - t.max()) < abs(hand_t - t.min())
    a, b = (wide.max(), t.max()) if top else (t.min(), wide.min())
    if not 0.07 <= b - a <= 0.18:
        return None
    far = (t >= a + 0.005) if top else (t <= b - 0.005)  # clear of the guard
    rs = np.sort(rad[(rad > 0.006) & (rad <= 0.022) & (t >= a) & (t <= b) & far])
    if not len(rs):
        return None
    return float((a + b) / 2), float(rs[len(rs) // 2])


def dist_to_shape(p, shape):
    """Signed distance from point p to a handle: ("sphere", centre, radius) or
    ("cyl", point on axis, unit axis, radius). Negative inside. Plain floats: the finger
    fit calls this many thousands of times."""
    c = shape[1]
    v = (p[0] - c[0], p[1] - c[1], p[2] - c[2])
    if shape[0] == "sphere":
        return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]) - shape[2]
    d, r = shape[2], shape[3]
    t = v[0] * d[0] + v[1] * d[1] + v[2] * d[2]
    return math.sqrt((v[0] - d[0] * t) ** 2 + (v[1] - d[1] * t) ** 2 + (v[2] - d[2] * t) ** 2) - r


def handle_diag(axis, index_knuckle, little_knuckle):
    """Degrees between a handle's axis and the knuckle line (0 = a hammer grip square
    across the palm, 90 = the handle lies along the fingers and cannot be gripped)."""
    a = np.asarray(axis, dtype=float)
    k = np.asarray(index_knuckle, dtype=float) - np.asarray(little_knuckle, dtype=float)
    c = abs(a @ k) / (np.linalg.norm(a) * np.linalg.norm(k))
    return math.degrees(math.acos(min(1.0, c)))


def grip_faults(gap_cm, diag_deg, baton=False):
    """What is wrong with a fist round a handle, as a list of words (empty = a closed grip):
    the palm is off the handle, or the handle lies too far along the fingers to wrap. A
    baton grip (a thin wand along the palm) has no angle limit."""
    out = []
    if gap_cm > GRIP_LIMIT:
        out.append(f"palm {gap_cm:.1f} cm off the handle (limit {GRIP_LIMIT:.0f})")
    if not baton and diag_deg > WRAP_MAX_DIAG + DIAG_SLACK:
        out.append(f"handle {diag_deg:.0f} deg off the knuckle line (limit {WRAP_MAX_DIAG:.0f})")
    return out


def turn_for(shoulder, elbow, wrist, out, limit):
    """(signed angle in radians, unit axis) about the shoulder-to-wrist line that carries
    the elbow toward `out`, no more than `limit` and never past straight out."""
    s, e, w, out = (np.asarray(x, dtype=float) for x in (shoulder, elbow, wrist, out))
    axis = (w - s) / np.linalg.norm(w - s)
    ev = (e - s) - axis * ((e - s) @ axis)
    o = out - axis * (out @ axis)
    if np.linalg.norm(ev) < 1e-4 or np.linalg.norm(o) < 0.2:  # arm straight, or reaching straight out to the side
        return 0.0, axis
    ang = math.atan2(axis @ np.cross(ev, o), ev @ o)
    return math.copysign(min(abs(ang), limit), ang), axis


def abduction(shoulder, elbow, out):
    """Degrees the upper arm leans out to the side (0 = hanging straight down or forward)."""
    v = np.asarray(elbow, dtype=float) - np.asarray(shoulder, dtype=float)
    return math.degrees(math.asin(max(-1.0, min(1.0, float(v @ np.asarray(out, dtype=float)) / np.linalg.norm(v)))))


def open_limit(mean_abduction, target, most, step=5):
    """Smallest turn (degrees, in `step`s, at most `most`) whose mean abduction reaches
    target; mean_abduction(limit_degrees) is the clip's mean with that turn allowed."""
    limit = 0
    while limit < most and mean_abduction(limit) < target:
        limit += step
    return limit
