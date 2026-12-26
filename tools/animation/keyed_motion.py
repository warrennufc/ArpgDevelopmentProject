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
UPPER_TO_EDGE = 1.08  # sparth: upper (right) hand to the middle of the edge (the weapon rides that hand)
UPPER_TO_END = 0.48  # sparth: upper hand to the end of the haft (carry.py --butt 0.10 + --spacing 0.38)
SKEAN_REACH = 0.24  # skean: handle centre to the point


# Sparth: "p" is the lower (butt) hand, the LEFT hand; the right hand is SPACING further up
# the haft toward the head. Guard (M 2026-12-20, the classic ARPG barbarian hold): both
# hands in front, the left low before the stomach, the right ahead of the right chest,
# the haft slanting up so the head stands above and ahead of the right shoulder, edge
# forward, ready to chop down.
BUTT_HAND, UPPER_HAND = "Left", "Right"
GUARD = dict(p=(0.30, -0.08, -0.32), s=(0.35, 0.55, 0.75), e=(1, 0, 0), yaw=0)

CHEST_HEIGHT = 1.00  # UpperChest above the floor in the crouched combat idle (sword_idle)
SPINE = 0.22  # hips to UpperChest: how far the chest travels when the trunk leans
SHOULDER = (0.0, 0.18, 0.24)  # shoulder joint from the UpperChest (forward, side, up)
# shoulder to the handle in a closed fist with the elbow a little soft (arm 0.544 m + fist);
# 0.60 locked the elbow straight and broke the wrist
ARM = 0.56
FRAME_YAW = 0.5  # the hand frame turns half the trunk yaw (carry.chest_frame averages it with the hero's forward)
AXE_TIMING = (0.40, 0.45)  # spec 0002 AttackData windup and recovery (PLACEHOLDER there)

# Sparth strikes. kind: "sweep" (contact = the tip crosses the aim line), "chop" (contact =
# the head comes down to CHOP_HEIGHT) or "butt" (contact = full extension of the butt end).
# Each key may add "step" (m the body has moved forward: lead foot steps, hips follow;
# every strike steps back to the guard in its recovery, so no root motion is needed),
# "lean" (deg the trunk bends forward)
# The weapon rides the right (upper) hand, so the edge is UPPER_TO_EDGE beyond it; "sp"
# (m between the hands) moves only the left hand along the haft.
CHOP_HEIGHT = 0.3
TWOHAND = {
    # hit 1: diagonal forehand from the high guard. The head goes back over the right
    # shoulder, drops to chest height behind the hero (outside the hit arc), then sweeps
    # right to left through the body band at full reach with a step in, and carries a
    # quarter turn past before recovering.
    "twohand_cut": dict(kind="sweep", keys=[
        (0.00, GUARD),
        (0.26, dict(p=(0.16, 0.38, 0.12), s=(-0.55, 0.60, 0.58), e=(0.3, 0.5, 0.8), yaw=-38)),
        (0.40, dict(p=(0.36, 0.22, -0.10), s=(0.25, 0.95, 0.05), e=(0.8, -0.2, 0.1), yaw=-10, step=0.15, lean=9)),
        (0.52, dict(p=(0.60, 0.00, -0.22), s=(0.95, -0.20, -0.12), e=(0.1, -0.9, -0.1), yaw=24, step=0.47, lean=25)),
        (0.66, dict(p=(0.30, -0.30, -0.32), s=(-0.05, -0.97, -0.20), e=(-0.6, -0.2, -0.1), yaw=50, step=0.47, lean=25)),
        (1.10, GUARD),
    ]),
    # hit 2: rising back-handed cut from knee height on the left, up and across to the right
    "twohand_rising": dict(kind="sweep", keys=[
        (0.00, GUARD),
        (0.30, dict(p=(0.40, -0.34, -0.40), s=(-0.20, -0.85, -0.50), e=(0.4, 0, -0.9), yaw=36)),
        (0.42, dict(p=(0.75, 0.0, -0.36), s=(0.55, -0.82, -0.10), e=(0.8, 0.2, 0.2), yaw=14, step=0.15, lean=9)),
        (0.52, dict(p=(0.60, 0.02, -0.26), s=(0.96, 0.20, 0.10), e=(0.1, 0.8, 0.5), yaw=-10, step=0.46, lean=32)),
        (0.64, dict(p=(0.32, 0.30, -0.10), s=(-0.08, 0.90, 0.42), e=(-0.5, 0.2, 0.8), yaw=-48, step=0.46, lean=25)),
        (1.00, GUARD),
    ]),
    # hit 3: overhead chop, the finisher. The head rises high behind the head (windup),
    # the hero steps in and the head comes straight down the aim line to the floor.
    "twohand_chop": dict(kind="chop", keys=[
        (0.00, GUARD),
        (0.30, dict(p=(0.12, 0.10, 0.46), s=(-0.45, 0.10, 0.89), e=(-0.89, 0, -0.45), yaw=-12)),
        (0.44, dict(p=(0.40, 0.04, 0.10), s=(0.85, 0.02, 0.52), e=(0.52, 0, -0.85), yaw=0, step=0.25, lean=15)),
        (0.54, dict(p=(0.30, 0.16, -0.12), s=(0.86, -0.18, -0.48), e=(-0.48, 0, -0.86), yaw=10, step=0.60, lean=38)),
        (0.66, dict(p=(0.44, 0.22, -0.26), s=(0.84, -0.28, -0.46), e=(-0.46, 0, -0.88), yaw=10, step=0.60, lean=34)),
        (0.92, dict(p=(0.44, 0.10, -0.30), s=(0.66, 0.30, 0.69), e=(0.7, 0, -0.7), yaw=3, step=0.57, lean=12)),
        (1.15, GUARD),
    ]),
    # butt jab: short strike with the end of the haft (a skill, not a combo hit)
    "twohand_jab": dict(kind="butt", keys=[
        (0.00, GUARD),
        (0.20, dict(p=(0.32, 0.14, -0.30), s=(0.45, 0.50, 0.74), e=(1, 0, 0), yaw=-15)),
        (0.32, dict(p=(0.50, 0.00, -0.20), s=(0.25, 0.45, 0.86), e=(1, 0, 0), yaw=15, step=0.20, lean=12)),
        (0.40, dict(p=(0.60, -0.02, -0.18), s=(0.22, 0.42, 0.88), e=(1, 0, 0), yaw=18, step=0.22, lean=13)),
        (0.70, GUARD),
    ]),
}

IN_L, IN_R = (0, 1, 0), (0, -1, 0)  # palms facing the body's centre line
# loose knife guard (M 2026-12-20: "more loose", not up at the chin): hands at belly
# height, elbows relaxed, points forward and a little up
GUARD_L = dict(p=(0.30, -0.10, -0.24), t=(0.9, 0.1, 0.25), n=IN_L)
GUARD_R = dict(p=(0.18, 0.18, -0.32), t=(0.9, -0.1, 0.2), n=IN_R)

# Skeans. kind "thrust" (contact = the striking point reaches 85% of its full extension,
# still moving) or "sweep" (contact = the point crosses the aim line). hand: 0 left, 1 right.
# key = (time, left hand, right hand, trunk yaw, step, lean); step and lean as for the sparth.
# The hand frame turns half the trunk yaw, so a thrust aimed straight at the target is
# keyed turned against it (FRAME_YAW).
DAGGERS = {
    # lead-hand jab: a small chamber, a step in, the off shoulder turns in behind it
    "skean_jab": dict(kind="thrust", hand=0, keys=[
        (0.00, GUARD_L, GUARD_R, 0, 0.0, 0),
        (0.10, dict(p=(0.24, -0.06, -0.14), t=(0.95, 0.05, 0.25), n=IN_L), GUARD_R, 8, 0.05, 2),
        (0.22, dict(p=(0.66, -0.06, -0.06), t=(1, -0.2, 0.02), n=IN_L),
         dict(p=(0.20, 0.14, -0.20), t=(0.85, -0.1, 0.4), n=IN_R), -22, 0.30, 14),
        (0.29, dict(p=(0.70, -0.06, -0.06), t=(1, -0.21, 0.02), n=IN_L),
         dict(p=(0.20, 0.14, -0.20), t=(0.85, -0.1, 0.4), n=IN_R), -24, 0.32, 15),
        (0.55, GUARD_L, GUARD_R, 0, 0.0, 0),
    ]),
    # main-hand forehand slash: high right to low left, palm turning down, with a step
    "skean_slash": dict(kind="sweep", hand=1, keys=[
        (0.00, GUARD_L, GUARD_R, 0, 0.0, 0),
        (0.22, dict(p=(0.30, -0.12, -0.16), t=(0.85, 0.15, 0.4), n=IN_L),
         dict(p=(0.10, 0.30, 0.12), t=(0.1, 0.3, 0.95), n=(0, 1, 0)), -28, 0.10, 4),
        (0.34, dict(p=(0.26, -0.16, -0.10), t=(0.8, 0.2, 0.4), n=IN_L),
         dict(p=(0.56, 0.02, -0.10), t=(0.6, -0.8, 0.0), n=(0, 0, -1)), 18, 0.30, 12),
        (0.44, dict(p=(0.26, -0.16, -0.10), t=(0.8, 0.2, 0.4), n=IN_L),
         dict(p=(0.36, -0.28, -0.22), t=(0.2, -0.95, -0.25), n=(0, 0, -1)), 34, 0.30, 12),
        (0.80, GUARD_L, GUARD_R, 0, 0.0, 0),
    ]),
    # main-hand thrust from the hip under the guard
    "skean_thrust": dict(kind="thrust", hand=1, keys=[
        (0.00, GUARD_L, GUARD_R, 0, 0.0, 0),
        (0.20, dict(p=(0.32, -0.14, -0.10), t=(0.85, 0.15, 0.45), n=IN_L),
         dict(p=(0.10, 0.22, -0.30), t=(0.95, -0.05, 0.25), n=IN_R), -15, 0.05, 2),
        (0.32, dict(p=(0.26, -0.16, -0.06), t=(0.8, 0.2, 0.5), n=IN_L),
         dict(p=(0.62, 0.04, -0.16), t=(1, 0.21, 0.08), n=IN_R), 24, 0.30, 14),
        (0.39, dict(p=(0.26, -0.16, -0.06), t=(0.8, 0.2, 0.5), n=IN_L),
         dict(p=(0.66, 0.04, -0.16), t=(1, 0.23, 0.08), n=IN_R), 26, 0.32, 15),
        (0.70, GUARD_L, GUARD_R, 0, 0.0, 0),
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
    """Lower-hand position, haft direction, edge direction, trunk yaw at time t."""
    return sample_twohand_full(keys, t)[:4]


def chest_offset(step, lean):
    """Where the UpperChest has moved (forward, up) from the step and a forward lean (deg)."""
    a = math.radians(lean)
    return step + SPINE * math.sin(a), -SPINE * (1 - math.cos(a))


def shoulders(yaw, lean):
    """Left and right shoulder joints in the hand frame (which turns FRAME_YAW of the trunk
    yaw and does not pitch) for a trunk turned by yaw and leaned forward by lean."""
    rel = math.radians(yaw * (1 - FRAME_YAW))
    a = math.radians(lean)
    out = []
    for side in (-1, 1):  # left is -right
        f, r = 0.0, side * SHOULDER[1]
        f, r = f * math.cos(rel) + r * math.sin(rel), -f * math.sin(rel) + r * math.cos(rel)
        out.append((f + SHOULDER[2] * math.sin(a), r, SHOULDER[2] * math.cos(a)))
    return out


def sample_twohand_full(keys, t):
    """As sample_twohand, plus the body's step forward and the hand spacing."""
    times = [k[0] for k in keys]
    p = hermite(times, [k[1]["p"] for k in keys], t)
    s = turn(times, [k[1]["s"] for k in keys], t)
    e = turn(times, [k[1]["e"] for k in keys], t)
    yaw = hermite(times, [(k[1]["yaw"],) for k in keys], t)[0]
    step = hermite(times, [(k[1].get("step", 0.0),) for k in keys], t)[0]
    sp = hermite(times, [(k[1].get("sp", SPACING),) for k in keys], t)[0]
    lean = hermite(times, [(k[1].get("lean", 0.0),) for k in keys], t)[0]
    return p, s, e, yaw, step, sp, lean


def to_world(v, yaw, step, lean=0.0):
    """Hand-frame point -> world (forward, right, height), root's start at 0."""
    a = math.radians(yaw * FRAME_YAW)  # + turns to the hero's left
    df, du = chest_offset(step, lean)
    f, r, u = v
    return (f * math.cos(a) + r * math.sin(a) + df, -f * math.sin(a) + r * math.cos(a), u + CHEST_HEIGHT + du)


def twohand_world(name, fps=120):
    """Per-frame world tip (or butt end for "butt" strikes), and chest-frame hands and
    butt end, for checks."""
    keys = TWOHAND[name]["keys"]
    n = int(round(keys[-1][0] * fps)) + 1
    out = []
    for f in range(n):
        p, s, _, yaw, step, sp, lean = sample_twohand_full(keys, f / fps)
        sl, sr = shoulders(yaw, lean)
        upper = add(p, mul(s, sp))
        butt = add(upper, mul(s, -UPPER_TO_END))
        tip = butt if TWOHAND[name]["kind"] == "butt" else add(upper, mul(s, UPPER_TO_EDGE))
        out.append(dict(t=f / fps, tip=to_world(tip, yaw, step, lean), lower=p, upper=upper,
                        butt=butt, yaw=yaw, step=step, lean=lean,
                        arm_l=dist(p, sl), arm_r=dist(upper, sr)))
    return out


def angle_of(w):
    """Angle of a world point from the aim line, degrees, + to the hero's right."""
    return math.degrees(math.atan2(w[1], w[0]))


def contact_time(name, fps=120):
    """Contact marker from the motion itself (spec 0004 section 5a rule 1)."""
    tr = twohand_world(name, fps)
    kind = TWOHAND[name]["kind"]
    if kind == "sweep":
        for a, b in zip(tr, tr[1:]):
            if a["tip"][0] > 0 and b["tip"][0] > 0 and (a["tip"][1] > 0) != (b["tip"][1] > 0) and a["t"] > 0.1:
                return b["t"]
    elif kind == "chop":
        for a in tr:
            if a["t"] > 0.1 and a["tip"][2] <= CHOP_HEIGHT and a["tip"][0] > 0:
                return a["t"]
    else:  # thrust: the frame the point reaches 85% of its full extension, still moving
        far = max(x["tip"][0] for x in tr)
        for a in tr:
            if a["tip"][0] >= 0.85 * far:
                return a["t"]
    raise ValueError(f"{name}: no contact")


def sample_daggers(keys, t):
    """((left p, tip, palm), (right p, tip, palm)), trunk yaw at time t."""
    return sample_daggers_full(keys, t)[:2]


def sample_daggers_full(keys, t):
    """As sample_daggers, plus the step and the lean."""
    times = [k[0] for k in keys]
    hands = []
    for idx in (1, 2):
        p = hermite(times, [k[idx]["p"] for k in keys], t)
        tip = turn(times, [k[idx]["t"] for k in keys], t)
        palm = turn(times, [k[idx]["n"] for k in keys], t)
        hands.append((p, tip, palm))
    yaw, step, lean = (hermite(times, [(k[j],) for k in keys], t)[0] for j in (3, 4, 5))
    return hands, yaw, step, lean


def dagger_world(name, fps=120):
    """Per-frame world point of the striking skean, both hands, arm distances."""
    d = DAGGERS[name]
    keys = d["keys"]
    n = int(round(keys[-1][0] * fps)) + 1
    out = []
    for f in range(n):
        hands, yaw, step, lean = sample_daggers_full(keys, f / fps)
        p, tip, _ = hands[d["hand"]]
        sl, sr = shoulders(yaw, lean)
        a = math.radians(yaw * FRAME_YAW)
        tw = (tip[0] * math.cos(a) + tip[1] * math.sin(a), -tip[0] * math.sin(a) + tip[1] * math.cos(a), tip[2])
        out.append(dict(t=f / fps, tip=to_world(add(p, mul(tip, SKEAN_REACH)), yaw, step, lean), dir=tw,
                        arm_l=dist(hands[0][0], sl), arm_r=dist(hands[1][0], sr), yaw=yaw))
    return out


def dagger_contact(name, fps=120):
    tr = dagger_world(name, fps)
    if DAGGERS[name]["kind"] == "sweep":
        for a, b in zip(tr, tr[1:]):
            if a["t"] > 0.1 and a["tip"][0] > 0 and (a["tip"][1] > 0) != (b["tip"][1] > 0):
                return b["t"]
        raise ValueError(name)
    far = max(x["tip"][0] for x in tr)
    return next(x["t"] for x in tr if x["tip"][0] >= 0.85 * far)


def blade_track(name, fps=60):
    """Chest-frame blade point per frame for a strike, and its contact frame."""
    if name in TWOHAND:
        pts = [x["tip"] for x in twohand_world(name, fps)]
        contact = contact_time(name, fps)
    else:
        pts = [x["tip"] for x in dagger_world(name, fps)]
        contact = dagger_contact(name, fps)
    return pts, int(round(contact * fps))


def speeds(pts, fps=60):
    """Speed (m/s) arriving at each frame; frame 0 has none (0)."""
    return [0.0] + [dist(pts[i], pts[i - 1]) * fps for i in range(1, len(pts))]


def within_reach(pose):
    """Copy of a sparth key pose with the hands pulled in until both arms can reach them
    (lower hand from the left shoulder, upper hand from the right), keeping the haft's
    direction. Keys are written as the motion wants; this keeps them on a real body."""
    pose = dict(pose)
    sl, sr = shoulders(pose.get("yaw", 0), pose.get("lean", 0.0))
    s = norm(pose["s"])
    sp = pose.get("sp", SPACING)
    p = pose["p"]
    for _ in range(20):
        d = sub(p, sl)
        if math.sqrt(dot(d, d)) > ARM:
            p = add(sl, mul(norm(d), ARM))
        u = add(p, mul(s, sp))
        d = sub(u, sr)
        if math.sqrt(dot(d, d)) > ARM:
            p = add(p, sub(add(sr, mul(norm(d), ARM)), u))
    pose["p"] = tuple(round(x, 4) for x in p)
    return pose


GUARD = within_reach(GUARD)
for _strike in TWOHAND.values():
    _strike["keys"] = [(t, within_reach(k)) for t, k in _strike["keys"]]


def dagger_within_reach(key):
    t, left, right, yaw, step, lean = key
    sl, sr = shoulders(yaw, lean)
    out = []
    for hand, sh in ((left, sl), (right, sr)):
        hand = dict(hand)
        d = sub(hand["p"], sh)
        if math.sqrt(dot(d, d)) > ARM:
            hand["p"] = tuple(round(x, 4) for x in add(sh, mul(norm(d), ARM)))
        out.append(hand)
    return (t, out[0], out[1], yaw, step, lean)


for _strike in DAGGERS.values():
    _strike["keys"] = [dagger_within_reach(k) for k in _strike["keys"]]
