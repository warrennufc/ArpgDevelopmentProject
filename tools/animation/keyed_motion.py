"""Key tables and interpolation for the hand-keyed strikes (key_twohand.py, key_daggers.py).

Plain Python, no Blender, so tools/animation/tests can check the motion. Positions,
directions and trunk yaw all follow the same time-scaled Catmull-Rom (Hermite) curve
through the keys, so the weapon keeps its speed through the contact key: there is no
built-in hit-stop (M: hit-stop 0 ms; QA #35). Directions are normalised after the curve.
Coordinates are (forward, right, up) in the chest's frame, metres; yaw in degrees,
+ turns the chest to the hero's left.
"""
import math

SPACING = 0.38  # sparth: metres between the hands
SPARTH_REACH = 1.30  # sparth: rear hand to the blade
SKEAN_REACH = 0.24  # skean: handle centre to the point
BUTT = 0.20  # sparth: rear hand to the end of the haft
BUTT_STRIKES = ("twohand_jab",)  # strikes that hit with the end of the haft

# Sparth: "p" is the lower (butt) hand, the LEFT hand; the right hand is SPACING further up
# the haft toward the head. Guard (M 2026-12-20, the classic ARPG barbarian hold): both
# hands in front, the left low before the stomach, the right ahead of the right chest,
# the haft slanting up so the head stands above and ahead of the right shoulder, edge
# forward, ready to chop down.
BUTT_HAND, UPPER_HAND = "Left", "Right"
GUARD = dict(p=(0.30, -0.08, -0.32), s=(0.35, 0.55, 0.75), e=(1, 0, 0), yaw=0)

# name: (contact time in s, keys); key = (time, pose)
TWOHAND = {
    "twohand_cut": (0.55, [
        (0.00, GUARD),
        (0.40, dict(p=(-0.02, 0.22, 0.02), s=(-0.30, 0.40, 0.86), e=(0.6, 0, 0.4), yaw=-30)),
        (0.55, dict(p=(0.32, -0.02, -0.38), s=(0.78, -0.40, -0.48), e=(0.1, -0.4, -0.9), yaw=30)),
        (0.66, dict(p=(0.14, -0.26, -0.50), s=(0.12, -0.86, -0.50), e=(0, -0.5, -0.8), yaw=44)),
        (1.10, GUARD),
    ]),
    "twohand_rising": (0.50, [
        (0.00, GUARD),
        (0.35, dict(p=(0.10, -0.20, -0.52), s=(0.30, -0.70, -0.65), e=(0.3, 0, -0.9), yaw=35)),
        (0.50, dict(p=(0.30, 0.05, -0.20), s=(0.70, 0.55, 0.45), e=(0.2, 0.3, 0.9), yaw=-20)),
        (0.62, dict(p=(0.12, 0.27, 0.02), s=(-0.05, 0.68, 0.73), e=(0, 0.3, 0.9), yaw=-38)),
        (1.00, GUARD),
    ]),
    "twohand_jab": (0.32, [
        (0.00, GUARD),
        (0.20, dict(p=(0.05, 0.22, -0.30), s=(0.62, -0.45, 0.65), e=(1, 0, 0), yaw=-15)),
        (0.32, dict(p=(0.50, 0.08, -0.22), s=(0.30, -0.35, 0.89), e=(1, 0, 0), yaw=15)),
        (0.40, dict(p=(0.62, 0.06, -0.20), s=(0.28, -0.34, 0.90), e=(1, 0, 0), yaw=18)),
        (0.70, GUARD),
    ]),
}

IN_L, IN_R = (0, 1, 0), (0, -1, 0)  # palms facing the body's centre line
# loose knife guard (M 2026-12-20: "more loose", not up at the chin): hands at belly
# height, elbows relaxed, points forward and a little up
GUARD_L = dict(p=(0.30, -0.10, -0.24), t=(0.9, 0.1, 0.25), n=IN_L)
GUARD_R = dict(p=(0.18, 0.18, -0.32), t=(0.9, -0.1, 0.2), n=IN_R)

# name: (contact time, striking hand index 0 = left 1 = right, keys); key = (time, left, right, yaw)
DAGGERS = {
    "skean_jab": (0.22, 0, [
        (0.00, GUARD_L, GUARD_R, 0),
        (0.10, dict(p=(0.28, -0.04, 0.00), t=(0.9, 0.05, 0.3), n=IN_L), GUARD_R, 8),
        (0.22, dict(p=(0.62, 0.02, 0.02), t=(1, 0.05, 0.05), n=IN_L),
         dict(p=(0.20, 0.16, -0.06), t=(0.85, -0.1, 0.4), n=IN_R), -22),
        (0.29, dict(p=(0.76, 0.02, 0.02), t=(1, 0.05, 0.05), n=IN_L),
         dict(p=(0.20, 0.16, -0.06), t=(0.85, -0.1, 0.4), n=IN_R), -26),
        (0.55, GUARD_L, GUARD_R, 0),
    ]),
    "skean_slash": (0.34, 1, [
        (0.00, GUARD_L, GUARD_R, 0),
        (0.22, dict(p=(0.30, -0.10, 0.00), t=(0.85, 0.15, 0.4), n=IN_L),
         dict(p=(0.02, 0.26, 0.16), t=(0.1, 0.3, 0.95), n=(0, 1, 0)), -28),
        (0.34, dict(p=(0.26, -0.16, -0.04), t=(0.8, 0.2, 0.4), n=IN_L),
         dict(p=(0.50, 0.02, -0.02), t=(0.6, -0.8, 0.0), n=(0, 0, -1)), 18),
        (0.44, dict(p=(0.26, -0.16, -0.04), t=(0.8, 0.2, 0.4), n=IN_L),
         dict(p=(0.32, -0.26, -0.18), t=(0.2, -0.9, -0.3), n=(0, 0, -1)), 32),
        (0.80, GUARD_L, GUARD_R, 0),
    ]),
    "skean_thrust": (0.32, 1, [
        (0.00, GUARD_L, GUARD_R, 0),
        (0.20, dict(p=(0.32, -0.10, 0.06), t=(0.85, 0.15, 0.45), n=IN_L),
         dict(p=(0.06, 0.20, -0.26), t=(0.9, -0.05, 0.3), n=IN_R), -15),
        (0.32, dict(p=(0.26, -0.16, 0.08), t=(0.8, 0.2, 0.5), n=IN_L),
         dict(p=(0.56, 0.02, -0.12), t=(1, 0, 0.15), n=IN_R), 24),
        (0.39, dict(p=(0.26, -0.16, 0.08), t=(0.8, 0.2, 0.5), n=IN_L),
         dict(p=(0.72, 0.02, -0.12), t=(1, 0, 0.15), n=IN_R), 28),
        (0.70, GUARD_L, GUARD_R, 0),
    ]),
}


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def norm(a):
    n = math.sqrt(sum(x * x for x in a)) or 1.0
    return tuple(x / n for x in a)


def dist(a, b):
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def hermite(times, values, t):
    """Time-scaled Catmull-Rom through (times, values); values are tuples. The end keys
    use one-sided tangents, so the curve already moves on the first frame."""
    n = len(times)
    i = 0
    while i < n - 2 and t > times[i + 1]:
        i += 1
    t0, t1 = times[i], times[i + 1]
    h = t1 - t0
    u = min(1.0, max(0.0, (t - t0) / h))

    def tangent(j):
        a, b = max(j - 1, 0), min(j + 1, n - 1)
        return mul(sub(values[b], values[a]), 1.0 / (times[b] - times[a]))

    m0, m1 = mul(tangent(i), h), mul(tangent(i + 1), h)
    c = (2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u, -2 * u**3 + 3 * u**2, u**3 - u**2)
    return add(add(mul(values[i], c[0]), mul(m0, c[1])), add(mul(values[i + 1], c[2]), mul(m1, c[3])))


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def slerp(a, b, w):
    c = max(-1.0, min(1.0, dot(a, b)))
    th = math.acos(c)
    if th < 1e-6:
        return a
    sa = math.sin(th)
    return add(mul(a, math.sin((1 - w) * th) / sa), mul(b, math.sin(w * th) / sa))


def turn(times, dirs, t):
    """Direction at time t: slerp along each segment's great circle, but the angle
    advances on a Hermite curve whose angular speed at each key is the average of the
    neighbouring segments' (one-sided at the ends). So the turn keeps its speed through
    a key instead of easing to a stop there."""
    dirs = [norm(d) for d in dirs]
    n = len(times)
    i = 0
    while i < n - 2 and t > times[i + 1]:
        i += 1
    ang = [math.acos(max(-1.0, min(1.0, dot(dirs[j], dirs[j + 1])))) for j in range(n - 1)]

    def omega(j):
        a, b = max(j - 1, 0), min(j, n - 2)
        return (ang[a] + ang[b]) / ((times[a + 1] - times[a]) + (times[b + 1] - times[b])) if a != b \
            else ang[a] / (times[a + 1] - times[a])

    h = times[i + 1] - times[i]
    th = ang[i]
    if th < 1e-6:
        return dirs[i]
    u = min(1.0, max(0.0, (t - times[i]) / h))
    c = (2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u, -2 * u**3 + 3 * u**2, u**3 - u**2)
    a = omega(i) * h * c[1] + th * c[2] + omega(i + 1) * h * c[3]
    return slerp(dirs[i], dirs[i + 1], a / th)


def sample_twohand(keys, t):
    """Rear-hand position, haft direction, edge direction, trunk yaw at time t."""
    times = [k[0] for k in keys]
    p = hermite(times, [k[1]["p"] for k in keys], t)
    s = turn(times, [k[1]["s"] for k in keys], t)
    e = turn(times, [k[1]["e"] for k in keys], t)
    yaw = hermite(times, [(k[1]["yaw"],) for k in keys], t)[0]
    return p, s, e, yaw


def sample_daggers(keys, t):
    """((left p, tip, palm), (right p, tip, palm)), trunk yaw at time t."""
    times = [k[0] for k in keys]
    hands = []
    for idx in (1, 2):
        p = hermite(times, [k[idx]["p"] for k in keys], t)
        tip = turn(times, [k[idx]["t"] for k in keys], t)
        palm = turn(times, [k[idx]["n"] for k in keys], t)
        hands.append((p, tip, palm))
    return hands, hermite(times, [(k[3],) for k in keys], t)[0]


def blade_track(name, fps=60):
    """Chest-frame blade point per frame for a strike, and its contact frame."""
    if name in TWOHAND:
        contact, keys = TWOHAND[name]
        n = int(round(keys[-1][0] * fps)) + 1
        pts = []
        reach = -BUTT if name in BUTT_STRIKES else SPARTH_REACH
        for f in range(n):
            p, s, _, _ = sample_twohand(keys, f / fps)
            pts.append(add(p, mul(s, reach)))
    else:
        contact, hand, keys = DAGGERS[name]
        n = int(round(keys[-1][0] * fps)) + 1
        pts = []
        for f in range(n):
            hands, _ = sample_daggers(keys, f / fps)
            p, tip, _ = hands[hand]
            pts.append(add(p, mul(tip, SKEAN_REACH)))
    return pts, int(round(contact * fps))


def speeds(pts, fps=60):
    """Speed (m/s) arriving at each frame; frame 0 has none (0)."""
    return [0.0] + [dist(pts[i], pts[i - 1]) * fps for i in range(1, len(pts))]
