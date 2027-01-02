"""Pure maths for the class dodges (issue #92): vectors, quaternions, leg IK, travel curves, flight and checks.

No Blender and no numpy, so CI can test it. Everything is in glTF / Godot axes: +X is the hero's left,
+Y is up, +Z is the way the hero faces. Vectors are 3-tuples and quaternions are (x, y, z, w).
"""
import json
import math
import os

GRAVITY = 9.81
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "joint_limits.json"), encoding="utf-8") as _fh:
    _LIMITS = json.load(_fh)

# ---------------------------------------------------------------- vectors


HIS_LEG = 0.912  # metres from hip to ankle of the soldier, on whom every recipe was keyed


def size(leg):
    """How large a hero with this leg is next to him. 1 for his own, to the last bit, so his clips stay as they are."""
    return round(leg / HIS_LEG, 3)


def merged(spec, changes):
    """spec with the changes of a tune file: objects are merged key by key, anything else is replaced."""
    if not (isinstance(spec, dict) and isinstance(changes, dict)):
        return changes
    return {**spec, **{k: merged(spec[k], v) if k in spec else v for k, v in changes.items()}}


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(dot(a, a))


def norm(a):
    n = length(a)
    return mul(a, 1.0 / n) if n > 1e-9 else (0.0, 0.0, 0.0)


def lerp(a, b, w):
    return tuple(x + (y - x) * w for x, y in zip(a, b))


# ---------------------------------------------------------------- quaternions


def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz,
    )


def qinv(q):
    return (-q[0], -q[1], -q[2], q[3])


def qnorm(q):
    n = math.sqrt(sum(c * c for c in q))
    return tuple(c / n for c in q)


def rotate(q, v):
    u = (q[0], q[1], q[2])
    t = mul(cross(u, v), 2.0)
    return add(add(v, mul(t, q[3])), cross(u, t))


def axis_angle(axis, degrees):
    half = math.radians(degrees) / 2
    x, y, z = norm(axis)
    s = math.sin(half)
    return (x * s, y * s, z * s, math.cos(half))


def slerp(a, b, w):
    d = sum(x * y for x, y in zip(a, b))
    if d < 0:
        b, d = tuple(-c for c in b), -d
    if d > 0.99995:
        return qnorm(tuple(x + (y - x) * w for x, y in zip(a, b)))
    t = math.acos(min(1.0, d))
    s = math.sin(t)
    ka, kb = math.sin((1 - w) * t) / s, math.sin(w * t) / s
    return tuple(x * ka + y * kb for x, y in zip(a, b))


def angle_between(a, b):
    """Degrees of turn from one rotation to the other, the short way round."""
    d = abs(sum(x * y for x, y in zip(a, b)))
    return math.degrees(2 * math.acos(min(1.0, d)))


def from_to(a, b):
    """The smallest turn that takes direction a to direction b."""
    a, b = norm(a), norm(b)
    d = dot(a, b)
    if d < -0.99999:
        side = cross(a, (1.0, 0.0, 0.0))
        if length(side) < 1e-3:
            side = cross(a, (0.0, 1.0, 0.0))
        return axis_angle(side, 180.0)
    c = cross(a, b)
    return qnorm((c[0], c[1], c[2], 1.0 + d))


# ---------------------------------------------------------------- curves


def smooth(t):
    """0 to 1 with no speed at either end."""
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def smoother(t):
    """0 to 1 with no speed and no acceleration at either end."""
    t = min(1.0, max(0.0, t))
    return t * t * t * (t * (6 * t - 15) + 10)


def ramp(t, a, b):
    return smoother((t - a) / (b - a)) if b > a else float(t >= a)


def hermite(keys, t):
    """Smooth curve through keys [(time, value[, speed]), ...]; value is a number or a tuple.

    A key without a speed gets the slope between its neighbours (zero at the two ends), so the curve
    never has a step in speed. Before the first and after the last key the end value holds.
    """
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    i = max(k for k in range(len(keys)) if keys[k][0] <= t)
    t0, t1 = keys[i][0], keys[i + 1][0]
    h = t1 - t0
    s = (t - t0) / h
    a, b = keys[i][1], keys[i + 1][1]
    va, vb = _speed(keys, i), _speed(keys, i + 1)
    h00, h10 = 2 * s**3 - 3 * s**2 + 1, s**3 - 2 * s**2 + s
    h01, h11 = -2 * s**3 + 3 * s**2, s**3 - s**2

    def one(p, q, vp, vq):
        return h00 * p + h10 * h * vp + h01 * q + h11 * h * vq

    if isinstance(a, tuple):
        return tuple(one(*c) for c in zip(a, b, va, vb))
    return one(a, b, va, vb)


def _speed(keys, i):
    if len(keys[i]) > 2:
        return keys[i][2]
    value = keys[i][1]
    if i == 0 or i == len(keys) - 1:
        return tuple(0.0 for _ in value) if isinstance(value, tuple) else 0.0
    t = keys[i + 1][0] - keys[i - 1][0]
    after, before = keys[i + 1][1], keys[i - 1][1]
    if isinstance(value, tuple):
        return tuple((q - p) / t for p, q in zip(before, after))
    return (after - before) / t


def travel(t, distance, total, rise, fall, start=0.0):
    """Metres covered at time t: speed up over `rise` seconds, hold top speed, slow down over `fall`.

    `start` is the speed at time 0 as a share of top speed, so the very first frame already moves.
    The speed changes along smooth ramps, so the capsule never jerks.
    """
    # smooth(x) has an average of one half, so each ramp covers half its time at top speed
    top = distance / (total - rise * (1 - start) / 2 - fall / 2)
    if t <= 0:
        return 0.0
    t = min(t, total)

    def area(x):  # integral of smooth() from 0 to x
        return x**3 - x**4 / 2

    out = 0.0
    a = min(t, rise)
    if rise > 0:
        out += top * (start * a + (1 - start) * rise * area(a / rise))
    out += top * max(0.0, min(t, total - fall) - rise)
    if t > total - fall:
        x = (t - total + fall) / fall
        out += top * fall * (x - area(x))
    return out


def ballistic(t, t0, h0, t1, h1, gravity=GRAVITY):
    """Height at time t of a body that leaves h0 at t0 and comes down through h1 at t1."""
    return h0 + launch_speed(t0, h0, t1, h1, gravity) * (t - t0) - gravity * (t - t0) ** 2 / 2


def launch_speed(t0, h0, t1, h1, gravity=GRAVITY):
    return (h1 - h0) / (t1 - t0) + gravity * (t1 - t0) / 2


# ---------------------------------------------------------------- legs


def two_bone(root, target, pole, upper, lower, slack=0.999):
    """The middle joint of a two-bone limb from root to target that bends towards the direction `pole`.

    Returns (middle joint, end). The end stops short when the target is out of reach.
    """
    to = sub(target, root)
    reach = min(length(to), (upper + lower) * slack)
    u = norm(to)
    along = (upper * upper - lower * lower + reach * reach) / (2 * reach)
    out = math.sqrt(max(upper * upper - along * along, 0.0))
    side = norm(sub(pole, mul(u, dot(pole, u))))
    return add(root, add(mul(u, along), mul(side, out))), add(root, mul(u, reach))


def bend(a, b, c):
    """Degrees that joint b is bent: 0 when a, b and c lie on a straight line."""
    d = dot(norm(sub(b, a)), norm(sub(c, b)))
    return math.degrees(math.acos(max(-1.0, min(1.0, d))))


def soft_limit(x, soft, limit):
    """x up to `soft`, then easing towards `limit` without ever passing it. The slope never steps."""
    return x if x <= soft else limit - (limit - soft) * math.exp((soft - x) / (limit - soft))


# Degrees a foot may fold toward its shin, counted from the rest pose: easing from the first to the second.
# The limit is written down in joint_limits.json: dodges, gaits, hits and limb_checks.py all use it.
ANKLE_SOFT, ANKLE_LIMIT = 28.0, _LIMITS["ankle_up_deg"]
# The same for a dying body as it drops: no longer standing, it may fold its ankles a little further.
ANKLE_LIMIT_FALLING = _LIMITS["ankle_up_falling_deg"]


def heel_for_ankle(folded, soft, limit, most=80.0):
    """Degrees to raise the heel so that the ankle keeps inside its limit.

    folded(heel) is how far the ankle bends, in degrees, with the heel that high.
    """
    flat = folded(0.0)
    goal = soft_limit(flat, soft, limit)
    if goal >= flat:
        return 0.0
    lo, hi = 0.0, most
    for _ in range(30):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if folded(mid) > goal else (lo, mid)
    return hi


# ---------------------------------------------------------------- checks


def window_sums(values, size):
    """The sum of every run of `size` neighbours."""
    return [sum(values[i:i + size]) for i in range(max(1, len(values) - size + 1))]


def peaks(values, least, apart):
    """Indexes of the highest local peaks of at least `least`, no two closer than `apart`."""
    tops = [i for i in range(1, len(values) - 1) if values[i - 1] < values[i] >= values[i + 1] and values[i] >= least]
    out = []
    for i in sorted(tops, key=lambda i: -values[i]):
        if all(abs(i - j) >= apart for j in out):
            out.append(i)
    return sorted(out)


def max_slide(points):
    """The furthest a planted point gets from where it first touched down, in metres."""
    return max((length(sub(p, points[0])) for p in points), default=0.0)


def spin_steps(quats):
    """(largest turn in one frame, largest change of turn between two frames), in degrees."""
    turns = [angle_between(a, b) for a, b in zip(quats, quats[1:])]
    changes = []
    for a, b, c in zip(quats, quats[1:], quats[2:]):
        # compare the two turns as rotations, so a reversal counts in full
        changes.append(angle_between(qmul(b, qinv(a)), qmul(c, qinv(b))))
    return max(turns, default=0.0), max(changes, default=0.0)


def speed_steps(points, fps):
    """Change of speed from frame to frame, in metres per second, for a track of 3D points."""
    v = [mul(sub(b, a), fps) for a, b in zip(points, points[1:])]
    return [length(sub(b, a)) for a, b in zip(v, v[1:])]


def wrapped(degrees):
    """The same angle between -180 and 180."""
    return (degrees + 180.0) % 360.0 - 180.0


def turn_steps(headings):
    """The largest change of a heading from one frame to the next, in degrees."""
    return max((abs(wrapped(b - a)) for a, b in zip(headings, headings[1:])), default=0.0)


def calmed(values, keep, spread, i):
    """Value i of a track with only `keep` of its size and its changes spread over `spread` frames each way.

    The spread narrows towards both ends, so the first and last frames are only resized.
    """
    n = min(spread, i, len(values) - 1 - i)
    weights = [1 + math.cos(math.pi * k / (n + 1)) for k in range(-n, n + 1)]
    return keep * sum(w * values[i + k] for w, k in zip(weights, range(-n, n + 1))) / sum(weights)
