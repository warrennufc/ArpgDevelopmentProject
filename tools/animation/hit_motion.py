"""Blender-free maths for the hero's hit reactions (hit_reactions.py drives it from Blender).

Everything here is plain Python on tuples, so tools/animation/tests can rebuild and measure a
reaction without Blender. Space is Blender's armature space: Z up, the hero faces -Y, the
hero's left is +X. Quaternions are (w, x, y, z).

A pose is `{"q": {bone: local basis quaternion}, "hips": (x, y, z)}`: a basis is the turn on top
of the bone's rest (Blender's matrix_basis; Godot's `rest * basis`), and `hips` is where the Hips
joint is. Bones that are not in `q` are at rest.
"""
import bisect
import math

IDENT = (1.0, 0.0, 0.0, 0.0)
UP = (0.0, 0.0, 1.0)
SIDES = ("Left", "Right")
TRUNK = ("Spine", "Chest", "UpperChest", "Neck", "Head")
ARMS = tuple(s + b for s in SIDES for b in ("Shoulder", "UpperArm", "LowerArm", "Hand"))
LEGS = tuple(s + b for s in SIDES for b in ("UpperLeg", "LowerLeg", "Foot", "Toes"))
# helper bones that sit at a joint and turn half as far as the lower bone
# (docs/art/character-rig-standard.md on the art branch)
HALF = {s + j + "Half": s + b for s in SIDES
        for j, b in (("Elbow", "LowerArm"), ("Wrist", "Hand"), ("Knee", "LowerLeg"))}
# Which way each attacker side pushes the body, and the turn about the vertical that re-aims a
# captured hit from the front (which pushes to +Y, backward) that way.
PUSH = {"front": (0.0, 1.0, 0.0), "back": (0.0, -1.0, 0.0), "left": (-1.0, 0.0, 0.0), "right": (1.0, 0.0, 0.0)}
AIM = {"front": 0.0, "back": math.pi, "left": math.pi / 2, "right": -math.pi / 2}


# --- vectors and quaternions -------------------------------------------------------------------
def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(dot(a, a))


def unit(a):
    n = length(a)
    return mul(a, 1.0 / n) if n > 1e-12 else (0.0, 0.0, 1.0)


def lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def qmul(a, b):
    aw, ax, ay, az = a
    bw, bx, by, bz = b
    return (aw * bw - ax * bx - ay * by - az * bz, aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw)


def qinv(q):
    return (q[0], -q[1], -q[2], -q[3])


def qnorm(q):
    n = math.sqrt(sum(c * c for c in q))
    return tuple(c / n for c in q)


def rot(q, v):
    w, x, y, z = q
    tx, ty, tz = 2 * (y * v[2] - z * v[1]), 2 * (z * v[0] - x * v[2]), 2 * (x * v[1] - y * v[0])
    return (v[0] + w * tx + y * tz - z * ty, v[1] + w * ty + z * tx - x * tz, v[2] + w * tz + x * ty - y * tx)


def axis_angle(axis, angle):
    s = math.sin(angle / 2)
    a = unit(axis)
    return (math.cos(angle / 2), a[0] * s, a[1] * s, a[2] * s)


def angle_of(q):
    """Turn of a quaternion, radians, the short way round (0..pi)."""
    return 2 * math.atan2(math.sqrt(q[1] ** 2 + q[2] ** 2 + q[3] ** 2), abs(q[0]))


def slerp(a, b, t):
    d = sum(x * y for x, y in zip(a, b))
    if d < 0:
        b, d = tuple(-c for c in b), -d
    if d > 0.99999:
        return qnorm(tuple(x + (y - x) * t for x, y in zip(a, b)))
    th = math.acos(min(1.0, d))
    s = math.sin(th)
    ka, kb = math.sin((1 - t) * th) / s, math.sin(t * th) / s
    return qnorm(tuple(ka * x + kb * y for x, y in zip(a, b)))


def scale_turn(q, k):
    """The same turn, k times as far (k may be over 1)."""
    if q[0] < 0:
        q = tuple(-c for c in q)
    ang = angle_of(q)
    if ang < 1e-9:
        return IDENT
    return axis_angle(q[1:], ang * k)


def between(a, b):
    """The smallest turn that takes direction a to direction b."""
    a, b = unit(a), unit(b)
    c = cross(a, b)
    s = length(c)
    if s < 1e-9:
        if dot(a, b) > 0:
            return IDENT
        side = cross(a, (1.0, 0.0, 0.0))
        return axis_angle(side if length(side) > 1e-3 else cross(a, (0.0, 1.0, 0.0)), math.pi)
    return axis_angle(c, math.atan2(s, dot(a, b)))


def smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def ramp(f, a, b):
    """0 up to frame a, 1 from frame b, eased in between."""
    return smooth((f - a) / (b - a)) if b > a else float(f >= a)


def curve(keys, x):
    """Monotone cubic (Fritsch-Carlson) through (x, y) keys: no overshoot, flat outside the ends."""
    xs = [k[0] for k in keys]
    ys = [k[1] for k in keys]
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    i = bisect.bisect_right(xs, x) - 1
    d = [(ys[j + 1] - ys[j]) / (xs[j + 1] - xs[j]) for j in range(len(xs) - 1)]

    def slope(j):
        if j == 0:
            return d[0]
        if j == len(d):
            return d[-1]
        if d[j - 1] * d[j] <= 0:
            return 0.0
        return 2 * d[j - 1] * d[j] / (d[j - 1] + d[j])

    h = xs[i + 1] - xs[i]
    u = (x - xs[i]) / h
    return ((2 * u**3 - 3 * u**2 + 1) * ys[i] + (u**3 - 2 * u**2 + u) * h * slope(i)
            + (3 * u**2 - 2 * u**3) * ys[i + 1] + (u**3 - u**2) * h * slope(i + 1))


# --- skeleton ----------------------------------------------------------------------------------
class Skeleton:
    """Rest data, parents first: [(name, parent or None, rest position, rest quaternion)] in the
    parent's frame."""

    def __init__(self, bones):
        self.bones = [(n, p, tuple(pos), tuple(q)) for n, p, pos, q in bones]
        self.names = [b[0] for b in self.bones]
        self.parent = {b[0]: b[1] for b in self.bones}
        self.rest_q = {b[0]: b[3] for b in self.bones}
        self.rest = self.fk({"q": {}, "hips": None})

    def fk(self, pose):
        """{bone: (position, rotation)} in armature space."""
        out = {}
        q = pose["q"]
        for name, parent, pos, rq in self.bones:
            if parent is None:
                wp, wq = pos, rq
            else:
                pp, pq = out[parent]
                wp, wq = add(pp, rot(pq, pos)), qmul(pq, rq)
            if name == "Hips" and pose["hips"] is not None:
                wp = pose["hips"]
            b = q.get(name)
            out[name] = (wp, qmul(wq, b) if b else wq)
        return out

    def basis_from_world(self, name, world_q, parent_q):
        """The basis that gives `name` a world rotation under a parent rotation."""
        return qnorm(qmul(qinv(qmul(parent_q, self.rest_q[name])), world_q))

    def mirror(self, pose):
        """The pose with left and right swapped (reflected in the X = 0 plane)."""
        q = {}
        for name, b in pose["q"].items():
            other = swap_side(name)
            # the rest pose is symmetric, so a basis reflects to the other side's basis
            q[other] = (b[0], b[1], -b[2], -b[3])
        h = pose["hips"]
        return {"q": q, "hips": (-h[0], h[1], h[2])}


def swap_side(name):
    if "Left" in name:
        return name.replace("Left", "Right")
    return name.replace("Right", "Left")


def copy_pose(p):
    return {"q": dict(p["q"]), "hips": p["hips"]}


def mix(a, b, t, only=None):
    """Blend pose a toward b; `only` limits the bones (and leaves the hips position alone)."""
    out = copy_pose(a)
    for n in (only if only is not None else set(a["q"]) | set(b["q"])):
        out["q"][n] = slerp(a["q"].get(n, IDENT), b["q"].get(n, IDENT), t)
    if only is None:
        out["hips"] = lerp(a["hips"], b["hips"], t)
    return out


def sample(clip, f):
    """The pose of a list of poses at a fractional frame."""
    f = min(max(f, 0.0), len(clip) - 1.0)
    i = min(int(f), len(clip) - 2) if len(clip) > 1 else 0
    return mix(clip[i], clip[i + 1], f - i) if len(clip) > 1 and f > i else copy_pose(clip[i])


def set_half_joints(pose):
    for half, lower in HALF.items():
        pose["q"][half] = scale_turn(pose["q"].get(lower, IDENT), 0.5)
    return pose


# --- re-aiming a captured hit ------------------------------------------------------------------
def swing_twist(q):
    """Split a world turn into (lean, spin): q = lean * spin, with the spin about the vertical."""
    n = math.hypot(q[0], q[3])
    if n < 1e-9:
        return q, IDENT
    spin = (q[0] / n, 0.0, 0.0, q[3] / n)
    return qmul(q, qinv(spin)), spin


def reaimed(sk, base, ref, hit, aim, gain=1.0, gains=None, bones=TRUNK + ARMS, hips=False, spin=1.0):
    """`base` plus the captured change from `ref` to `hit`, turned about the vertical by `aim`.

    For every trunk bone, shoulder and upper arm the captured world-space turn away from the
    reference pose is taken relative to the hips, its axis is turned by `aim`, and it is put on
    the base pose. So a hit that threw the chest backward now throws it sideways or forward,
    with the capture's own size and timing. Elbows and wrists are hinges, so they keep the
    capture's local change. `gains` scales single bones. `spin` scales the part of the turn about
    the vertical, which means something else once the blow comes from another side.
    """
    gains = gains or {}
    turn = axis_angle(UP, aim)
    if not hips:  # the legs must not follow: read everything as if the pelvis had held still
        ref, hit = copy_pose(ref), copy_pose(hit)
        hit["q"]["Hips"] = ref["q"].get("Hips", IDENT)
    wr, wh, wb = sk.fk(ref), sk.fk(hit), sk.fk(base)
    out = copy_pose(base)
    names = (("Hips",) if hips else ()) + tuple(bones)
    # the capture's rig folds almost all of a bend into its top spine joint; ours would crease
    # there, so the same bend is shared evenly over the three
    low, top = (qmul(wh[n][1], qinv(wr[n][1])) for n in ("Hips", "UpperChest"))
    shared = {"Spine": slerp(low, top, 1 / 3), "Chest": slerp(low, top, 2 / 3)}
    world = {}
    for name in sk.names:
        parent = sk.parent[name]
        pq = world[parent] if parent else IDENT
        if name in names:
            k = gain * gains.get(name, 1.0)
            if name.endswith(("LowerArm", "Hand")):
                local = qmul(qinv(ref["q"].get(name, IDENT)), hit["q"].get(name, IDENT))
                out["q"][name] = qmul(base["q"].get(name, IDENT), scale_turn(local, k))
            else:
                lean, about = swing_twist(shared.get(name) or qmul(wh[name][1], qinv(wr[name][1])))
                w = qmul(qmul(turn, scale_turn(lean, k)), qinv(turn))
                w = qmul(w, scale_turn(about, k * spin))
                out["q"][name] = sk.basis_from_world(name, qmul(w, wb[name][1]), pq)
        world[name] = qmul(qmul(pq, sk.rest_q[name]), out["q"].get(name, IDENT))
    return out


def additive(base, posed, bones):
    """{bone: basis turn} that takes base to posed: what an additive layer adds on any clip."""
    return {n: qnorm(qmul(qinv(base["q"].get(n, IDENT)), posed["q"].get(n, IDENT))) for n in bones}


def spread_bend(sk, pose):
    """The same rib cage direction with the bend shared evenly over the three spine joints."""
    w = sk.fk(pose)
    low, top = (qmul(w[n][1], qinv(sk.rest[n][1])) for n in ("Hips", "UpperChest"))
    out = copy_pose(pose)
    parent = w["Hips"][1]
    for name, t in (("Spine", 1 / 3), ("Chest", 2 / 3), ("UpperChest", 1.0)):
        world = qmul(slerp(low, top, t), sk.rest[name][1])
        out["q"][name] = sk.basis_from_world(name, world, parent)
        parent = world
    return out


# --- legs --------------------------------------------------------------------------------------
REACH = 0.995  # a leg never locks dead straight


def leg_length(sk, side):
    r = sk.rest
    a, b, c = (r[side + n][0] for n in ("UpperLeg", "LowerLeg", "Foot"))
    return length(sub(b, a)), length(sub(c, b))


def overreach(sk, w, side, ankle):
    """How far (m) the hips must come down for this leg to reach the ankle target."""
    la, lb = leg_length(sk, side)
    limit = REACH * (la + lb)
    d = sub(w[side + "UpperLeg"][0], ankle)
    if length(d) <= limit:
        return 0.0
    return d[2] - math.sqrt(max(limit * limit - d[0] ** 2 - d[1] ** 2, 0.0))


def solve_leg(sk, pose, side, ankle, foot_q, knee_dir=None):
    """Turn hip and knee so the ankle is at `ankle` with the foot's world rotation `foot_q`.
    The knee bends the way the pose already bends it, or toward `knee_dir`."""
    up, lo, ft = side + "UpperLeg", side + "LowerLeg", side + "Foot"
    w = sk.fk(pose)
    a, k, c = w[up][0], w[lo][0], w[ft][0]
    la, lb = leg_length(sk, side)
    to = sub(ankle, a)
    dist = min(length(to), REACH * (la + lb))
    axis = unit(to)
    if knee_dir is None:
        knee_dir = sub(k, lerp(a, c, 0.5))
        if length(knee_dir) < 0.02:
            knee_dir = (0.0, -1.0, 0.0)
    bend = sub(knee_dir, mul(axis, dot(knee_dir, axis)))
    bend = unit(bend)
    x = (la * la - lb * lb + dist * dist) / (2 * dist)
    h = math.sqrt(max(la * la - x * x, 0.0))
    knee = add(a, add(mul(axis, x), mul(bend, h)))
    foot = add(a, mul(axis, dist))
    uq = qmul(between(sub(k, a), sub(knee, a)), w[up][1])
    # carry the shin with the thigh first, then bend it onto the ankle
    lq = qmul(between(sub(k, a), sub(knee, a)), w[lo][1])
    shin = rot(qmul(lq, qinv(w[lo][1])), sub(c, k))
    lq = qmul(between(shin, sub(foot, knee)), lq)
    out = copy_pose(pose)
    out["q"][up] = sk.basis_from_world(up, uq, w["Hips"][1])
    out["q"][lo] = sk.basis_from_world(lo, lq, uq)
    out["q"][ft] = sk.basis_from_world(ft, foot_q, lq)
    return out


def level_feet(sk, poses):
    """Poses of a hero who stands, with both soles flat on the ground and each foot pointing where it did.

    Only the legs change: the hips stay where they are, so the sway keeps its height, size and timing (#417).
    """
    out = []
    for p in poses:
        w = sk.fk(p)
        for s in SIDES:
            (ankle, foot), ball = sk.rest[s + "Foot"], sk.rest[s + "Toes"][0]
            at, now = w[s + "Foot"][0], w[s + "Toes"][0]
            way, flat = sub(now, at), sub(ball, ankle)
            turn = axis_angle(UP, math.atan2(way[1], way[0]) - math.atan2(flat[1], flat[0]))
            to = sub((now[0], now[1], ball[2]), rot(turn, flat))
            p = solve_leg(sk, p, s, to, qmul(turn, foot))
            p["q"][s + "Toes"] = IDENT
        out.append(p)
    return out


def hinge_leg(sk, pose, side, ankle, knee_dir):
    """Like solve_leg, for a leg that no longer stands: the whole leg turns so its knee points along
    `knee_dir`, and the knee stays a hinge even when the leg has flopped over sideways. The foot
    keeps its own bend at the ankle."""
    up, lo, ft = side + "UpperLeg", side + "LowerLeg", side + "Foot"
    w = sk.fk(pose)
    a = w[up][0]
    la, lb = leg_length(sk, side)
    to = sub(ankle, a)
    dist = min(max(length(to), 0.35 * (la + lb)), REACH * (la + lb))
    axis = unit(to)
    bend = unit(sub(knee_dir, mul(axis, dot(knee_dir, axis))))
    x = (la * la - lb * lb + dist * dist) / (2 * dist)
    knee = add(a, add(mul(axis, x), mul(bend, math.sqrt(max(la * la - x * x, 0.0)))))
    foot = add(a, mul(axis, dist))
    hinge = unit(cross(axis, bend))
    rest = [sk.rest[n][0] for n in (up, lo, ft)]
    out, parent = copy_pose(pose), w["Hips"][1]
    for name, d0, d in ((up, sub(rest[1], rest[0]), sub(knee, a)), (lo, sub(rest[2], rest[1]), sub(foot, knee))):
        d0, d = unit(d0), unit(d)
        swing = between(d0, d)
        side0 = unit(cross(d0, (0.0, -1.0, 0.0)))  # the hinge at rest: the knee bends forward
        now = rot(swing, side0)
        twist = math.atan2(dot(cross(now, hinge), d), dot(now, hinge))
        q = qmul(qmul(axis_angle(d, twist), swing), sk.rest[name][1])
        out["q"][name] = sk.basis_from_world(name, q, parent)
        parent = q
    return out


def swing_profile(ankle, toe, fps=60, still=0.35, samples=13, min_frames=10, max_frames=40):
    """One foot's average swing from a captured track: progress, lift and foot pitch over the step.

    ankle and toe are per-frame (x, y, z). A swing is a run of frames where the toe travels faster
    than `still` m/s. Each is resampled to `samples` points and averaged. Lift and pitch are read
    against the foot standing flat (its lowest ankle), and eased to zero over the first and last
    quarter, because our steps start and end on a flat foot. Returns
    [(share of the step covered, ankle lift in m, foot pitch in radians, + = heel up)]
    and how many swings were averaged.
    """
    moving = [math.hypot(b[0] - a[0], b[1] - a[1]) * fps > still for a, b in zip(toe, toe[1:])]
    runs, start = [], None
    for i, m in enumerate(moving + [False]):
        if m and start is None:
            start = i
        elif not m and start is not None:
            if min_frames <= i - start <= max_frames and start > 0 and i < len(moving):
                runs.append((start, i))
            start = None

    def pitch(i):
        d = sub(ankle[i], toe[i])
        return math.atan2(d[2], math.hypot(d[0], d[1]))

    order = sorted(range(len(ankle)), key=lambda i: ankle[i][2])
    flat = order[len(order) // 50]
    flat_z, flat_pitch = ankle[flat][2], pitch(flat)
    rows = []
    for a, b in runs:
        span = math.hypot(toe[b][0] - toe[a][0], toe[b][1] - toe[a][1])
        if span < 0.2:
            continue
        ux, uy = (toe[b][0] - toe[a][0]) / span, (toe[b][1] - toe[a][1]) / span
        row = []
        for s in range(samples):
            t = s / (samples - 1)
            i = a + t * (b - a)
            j = min(int(i), b - 1)
            p, z = lerp(toe[j], toe[j + 1], i - j), ankle[j][2] + (ankle[j + 1][2] - ankle[j][2]) * (i - j)
            ease = smooth(min(t, 1 - t) / 0.25)
            pt = pitch(j) + (pitch(j + 1) - pitch(j)) * (i - j)
            row.append((((p[0] - toe[a][0]) * ux + (p[1] - toe[a][1]) * uy) / span,
                        (z - flat_z) * ease, (pt - flat_pitch) * ease))
        rows.append(row)
    if not rows:
        raise ValueError("no swings found")
    mean = [tuple(sum(r[s][k] for r in rows) / len(rows) for k in range(3)) for s in range(samples)]
    return mean, len(rows)


def at_profile(profile, u):
    u = min(max(u, 0.0), 1.0) * (len(profile) - 1)
    i = min(int(u), len(profile) - 2)
    return lerp(profile[i], profile[i + 1], u - i)


class Footwork:
    """Two feet that stand still or step: steps are (side, first frame, last frame, landing place
    (x, y), landing yaw in radians). A foot does not move outside its own steps."""

    def __init__(self, sk, base, steps, profile, lift=1.0):
        w = sk.fk(base)
        self.start = {s: (w[s + "Foot"][0], w[s + "Foot"][1], w[s + "Toes"][0]) for s in SIDES}
        self.steps = sorted(steps, key=lambda s: s[1])
        self.profile, self.lift = profile, lift

    def planted(self, side, f):
        return not any(s == side and a < f < b for s, a, b, _, _ in self.steps)

    def stances(self, side, last):
        """[[first, last frame]] of every stretch this foot stands still, up to frame `last`."""
        out, start = [], 0
        for s, a, b, _, _ in self.steps:
            if s == side:
                out.append([start, a])
                start = b
        return out + [[start, last]]

    def landings(self):
        return [(b, side) for side, a, b, _, _ in self.steps]

    def at(self, side, f):
        """(ankle position, foot rotation, height of heel lift share) at frame f."""
        p0, q0, toe0 = self.start[side]
        place, yaw = (p0[0], p0[1]), 0.0
        lift = pitch = 0.0
        for s, a, b, to, yw in self.steps:
            if s != side or f <= a:
                continue
            if f >= b:
                place, yaw = to, yw
                continue
            share, up, pt = at_profile(self.profile, (f - a) / (b - a))
            reach = math.hypot(to[0] - place[0], to[1] - place[1])
            k = min(1.0, math.sqrt(reach / 0.5)) * self.lift  # a short step lifts less, but still lifts
            share = min(max(share, 0.0), 1.0)
            place = (place[0] + (to[0] - place[0]) * share, place[1] + (to[1] - place[1]) * share)
            yaw += (yw - yaw) * share
            lift, pitch = max(0.0, up) * k, pt * k
        q = qmul(axis_angle(UP, yaw), q0)
        toe = rot(axis_angle(UP, yaw), sub(toe0, p0))
        side_axis = cross(UP, (toe[0], toe[1], 0.0))  # heel up turns the toes down about this
        tilt = axis_angle(side_axis, pitch)
        clear = max(0.0, toe[2] - rot(tilt, toe)[2] - lift)  # pointed toes never dip under the step
        return (place[0], place[1], p0[2] + lift + clear), qmul(tilt, q)


def heel_roll(ankle, q, toe_offset, hip, reach, at_least=0.0):
    """A planted foot the leg can't reach flat rolls up on its toes instead of sliding.

    Turns the foot about its toe joint until the ankle is within `reach` of the hip (at most 50
    degrees); returns the new ankle and foot rotation, with the toe exactly where it was, and the
    turn. `at_least` keeps some of an earlier roll, so a heel comes down over a few frames."""
    if at_least < 1e-3 and length(sub(hip, ankle)) <= reach:
        return ankle, q, 0.0
    toe = add(ankle, toe_offset)
    axis = unit(cross(UP, (toe_offset[0], toe_offset[1], 0.0)))
    lo, hi = min(at_least, math.radians(50)), math.radians(50)

    def turned(a):
        r = axis_angle(axis, a)
        return add(toe, rot(r, mul(toe_offset, -1.0))), r

    if length(sub(hip, turned(hi)[0])) > reach:
        lo = hi
    elif length(sub(hip, turned(lo)[0])) > reach:
        for _ in range(24):
            mid = (lo + hi) / 2
            if length(sub(hip, turned(mid)[0])) > reach:
                lo = mid
            else:
                hi = mid
        lo = hi
    a, r = turned(lo)
    return a, qmul(r, q), lo


# --- smoothing ---------------------------------------------------------------------------------
def cover(values, radius):
    """A smooth curve that is never below `values`: running maximum, then a running average of the
    same width. Used for hip drops and floor lifts, so a limit is met without a visible kink."""
    n = len(values)
    top = [max(values[max(0, i - radius): i + radius + 1]) for i in range(n)]
    return [sum(top[min(max(j, 0), n - 1)] for j in range(i - radius, i + radius + 1)) / (2 * radius + 1)
            for i in range(n)]


# --- floor contact -----------------------------------------------------------------------------
def lowest(world, points, bones=None):
    """(height, bone, point) of the lowest skin point. points is {bone: [offset in its frame]}."""
    best = (math.inf, None, None)
    for name in (bones if bones is not None else points):
        if name not in points:
            continue
        p, q = world[name]
        for o in points[name]:
            v = add(p, rot(q, o))
            if v[2] < best[0]:
                best = (v[2], name, v)
    return best


def part(sk, root):
    """root and everything below it."""
    out = {root}
    for n in sk.names:
        if sk.parent[n] in out:
            out.add(n)
    return [n for n in sk.names if n in out]


def turn_world(sk, pose, name, turn, world=None):
    """The pose with one bone (and what hangs from it) turned by a world-space turn."""
    w = world or sk.fk(pose)
    out = copy_pose(pose)
    out["q"][name] = sk.basis_from_world(name, qmul(turn, w[name][1]), w[sk.parent[name]][1])
    return out


def hand_to_thigh(world, side):
    """(gap, away): how near the hand's bones come to a thigh's middle line, and the way from it to them."""
    best = None
    for thigh in SIDES:
        hip, knee = world[thigh + "UpperLeg"][0], world[thigh + "LowerLeg"][0]
        line = sub(knee, hip)
        for part in ("Hand", "IndexProximal", "MiddleProximal", "LittleProximal"):
            at = world[side + part][0]
            off = sub(at, lerp(hip, knee, min(1.0, max(0.0, dot(sub(at, hip), line) / dot(line, line)))))
            if best is None or length(off) < best[0]:
                best = (length(off), off)
    return best


def clear_thighs(sk, poses, side, weight=lambda f: 1.0, gap=0.11, rounds=24):
    """Swing the arm about its shoulder so the hand stays `gap` from the thighs' middle lines: the thigh is
    about 8 cm thick there and the fist 3.

    Clearing each frame by itself makes the hand jump, so the push is spread over the frames around it: add
    what is missing, smooth, and go round again. The first frame, which follows another clip, stays as it is.
    """
    arm = side + "UpperArm"
    push = [(0.0, 0.0, 0.0)] * len(poses)
    out = list(poses)
    for _ in range(rounds):
        want = []
        for f, p in enumerate(out):
            w = sk.fk(p)
            near, off = hand_to_thigh(w, side)
            short = max(0.0, gap - near) * weight(f)
            # a hand right on the line has no way out of its own: it goes to its own side of the body
            aside = rot(w["Hips"][1], (0.03 if side == "Left" else -0.03, 0.0, 0.0))
            want.append(add(push[f], mul(unit(add(off, aside)), short)))
        if want == push:
            break
        last = len(want) - 1
        push = [
            add(mul(want[f], 0.5), mul(add(want[max(0, f - 1)], want[min(last, f + 1)]), 0.25)) if f else want[0]
            for f in range(len(want))
        ]
        push[0] = (0.0, 0.0, 0.0)
        for f, p in enumerate(poses):
            if length(push[f]) > 1e-4:
                w = sk.fk(p)
                reach = sub(w[side + "Hand"][0], w[arm][0])
                out[f] = turn_world(sk, p, arm, between(reach, add(reach, push[f])), w)
    return out


def lay_limb(sk, pose, name, points, target=0.0, only_up=False, limit=math.radians(60)):
    """Swing a limb about its joint until its lowest skin point is at `target` height.

    The limb turns in the vertical plane it already lies in, so it comes down to the floor (or up
    out of it) without changing where it points. With only_up it is left alone when it is clear.
    """
    group = part(sk, name)
    w = sk.fk(pose)
    low, _, at = lowest(w, points, group)
    if at is None or abs(low - target) < 5e-4 or (only_up and low >= target):
        return pose
    origin = w[name][0]
    reach = sub(at, origin)
    axis = cross((reach[0], reach[1], 0.0), UP)  # + turns the far end up
    if length(axis) < 1e-3:
        return pose
    lo, hi = (0.0, limit) if low < target else (-limit, 0.0)

    def height(a):
        t = axis_angle(axis, a)
        best = math.inf
        for n in group:
            if n in points:
                p, q = w[n]
                p = add(origin, rot(t, sub(p, origin)))
                q = qmul(t, q)
                best = min(best, min(p[2] + rot(q, o)[2] for o in points[n]))
        return best

    # the lowest point rises with the angle until the limb is upright, so bisect
    for _ in range(26):
        mid = (lo + hi) / 2
        if height(mid) < target:
            lo = mid
        else:
            hi = mid
    return turn_world(sk, pose, name, axis_angle(axis, hi), w)


def clear_feet(sk, pose, points, allow=0.0):
    """Lift any ankle whose foot is under the floor, bending hip and knee the way they already bend."""
    for side in SIDES:
        w = sk.fk(pose)
        low = lowest(w, points, (side + "Foot", side + "Toes"))[0]
        if low < -allow:
            p, q = w[side + "Foot"]
            pose = solve_leg(sk, pose, side, add(p, (0.0, 0.0, -allow - low)), q)
    return pose


def lay_arm(sk, pose, side, points, exact=False):
    """Bring an arm's elbow, wrist and fingertips up to the floor (or, with `exact`, down onto it).

    Each bone only tips up or down, keeping its compass direction, so an arm slides along the
    ground instead of flipping over when its shoulder is already lying on it. The shoulder itself
    shrugs a little (up to 20 degrees) to make room for the thick top of the arm."""
    w = sk.fk(pose)
    low = lowest(w, points, (side + "UpperArm",))[0]
    if low < 0:
        a, b = w[side + "Shoulder"][0], w[side + "UpperArm"][0]
        axis = cross((b[0] - a[0], b[1] - a[1], 0.0), UP)
        shrug = min(math.asin(min(1.0, -low / length(sub(b, a)))), math.radians(20))
        if length(axis) > 1e-3:
            pose = turn_world(sk, pose, side + "Shoulder", axis_angle(axis, shrug), w)
    for name, end, height in ((side + "UpperArm", side + "LowerArm", 0.05), (side + "LowerArm", side + "Hand", 0.035),
                              (side + "Hand", side + "MiddleDistal", 0.02)):
        w = sk.fk(pose)
        a, b = w[name][0], w[end][0]
        if not exact and b[2] >= height:
            continue
        d = sub(b, a)
        n = length(d)
        rise = min(max((height - a[2]) / n, -0.98), 0.98)
        flat = (d[0], d[1], 0.0) if math.hypot(d[0], d[1]) > 1e-4 else (0.0, -1.0, 0.0)
        to = add(mul(unit(flat), math.sqrt(1 - rise * rise)), (0.0, 0.0, rise))
        pose = turn_world(sk, pose, name, between(d, to), w)
    # the elbow or hand may be thicker than that: a last small lift
    return lay_limb(sk, pose, side + "Hand", points, only_up=True, limit=math.radians(20))


LIMBS = tuple(s + b for s in SIDES for b in ("UpperLeg", "LowerLeg"))
TORSO = ("Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder")
BODY = ("Hips",) + TORSO


def level_trunk(sk, pose, points):
    """Tip the whole body about the pelvis until pelvis and rib cage are equally low."""
    w = sk.fk(pose)
    a, _, pa = lowest(w, points, ("Hips",))
    b, _, pb = lowest(w, points, TORSO)
    flat = math.hypot(pb[0] - pa[0], pb[1] - pa[1])
    axis = cross((pb[0] - pa[0], pb[1] - pa[1], 0.0), UP)
    if flat < 0.05:
        return pose
    q = qmul(axis_angle(axis, math.atan2(a - b, flat)), w["Hips"][1])
    out = copy_pose(pose)
    out["q"]["Hips"] = sk.basis_from_world("Hips", q, w["Root"][1])
    return out


def rest_on_floor(sk, pose, points, limbs=LIMBS, rounds=3, sink=0.0, relax=()):
    """Lay a lying pose on the floor: trunk down first, then head, then each limb from the joint out.
    `relax` is (bone, share): how far each goes slack toward its rest first, because a dead body's
    back lies flat instead of holding the capture's crunch. `sink` presses into the ground."""
    pose = copy_pose(pose)
    for name, share in relax:
        pose["q"][name] = slerp(pose["q"].get(name, IDENT), IDENT, share)
    for _ in range(rounds):
        for _ in range(4):
            pose = level_trunk(sk, pose, points)
        low = lowest(sk.fk(pose), points, BODY)[0]
        pose["hips"] = add(pose["hips"], (0.0, 0.0, -low - sink))
        for name in ("Neck",) + tuple(limbs):
            pose = lay_limb(sk, pose, name, points, target=-sink,
                            limit=math.radians(30 if name == "Neck" else 60))
        for side in SIDES:
            pose = lay_arm(sk, pose, side, points, exact=True)
    return pose


def keep_above_floor(sk, pose, points, limbs=LIMBS, allow=0.0):
    """Push whatever is under the floor back out: limbs swing up, the trunk is lifted as one.
    Returns the pose and how far the trunk had to rise."""
    pose = copy_pose(pose)
    low = lowest(sk.fk(pose), points, BODY)[0]
    up = max(0.0, -allow - low)
    pose["hips"] = add(pose["hips"], (0.0, 0.0, up))
    for name in ("Neck",) + tuple(limbs):
        pose = lay_limb(sk, pose, name, points, target=-allow, only_up=True)
    for side in SIDES:
        pose = lay_arm(sk, pose, side, points)
    return pose, up


# --- measuring ---------------------------------------------------------------------------------
def displacement(sk, a, b, bones=("Head", "UpperChest", "LeftHand", "RightHand")):
    """Largest distance (m) any of these joints is moved between two poses."""
    wa, wb = sk.fk(a), sk.fk(b)
    return max(math.dist(wa[n][0], wb[n][0]) for n in bones)


def planted_slide(tracks, planted):
    """Largest ground distance (m) a foot moves inside any single stance.
    tracks {side: [(x, y, z)]}, planted {side: [bool]}, both per frame in world space."""
    worst = 0.0
    for side, track in tracks.items():
        origin = None
        for p, down in zip(track, planted[side]):
            if not down:
                origin = None
            elif origin is None:
                origin = p
            else:
                worst = max(worst, math.hypot(p[0] - origin[0], p[1] - origin[1]))
    return worst


# Largest turn away from rest (degrees) a joint may make. Rest is a relaxed A-pose, so these are
# whole-turn limits for the joint, set from the largest the approved captures reach plus a margin.
JOINT_LIMITS = {"Spine": 40, "Chest": 40, "UpperChest": 40, "Neck": 50, "Head": 50, "Shoulder": 45,
                "UpperArm": 150, "LowerArm": 150, "Hand": 75, "UpperLeg": 125, "LowerLeg": 150, "Foot": 70}


def joint_limit(name):
    for s in SIDES:
        if name.startswith(s):
            name = name[len(s):]
    return JOINT_LIMITS.get(name)


def within_limits(pose, skip=LEGS):
    """Ease any joint past its limit back to it (the legs are left alone: they hold the feet)."""
    out = copy_pose(pose)
    for name, q in pose["q"].items():
        lim = joint_limit(name)
        if lim is not None and name not in skip:
            a = math.degrees(angle_of(q))
            if a > lim:
                out["q"][name] = scale_turn(q, lim / a)
    return out


def over_limit(pose):
    """[(bone, degrees, limit)] for joints turned further from rest than a body allows."""
    out = []
    for name, q in pose["q"].items():
        lim = joint_limit(name)
        if lim is not None:
            a = math.degrees(angle_of(q))
            if a > lim + 0.5:
                out.append((name, round(a, 1), lim))
    return out
