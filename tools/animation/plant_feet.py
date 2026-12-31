"""Plants the feet of a locomotion loop: pure Python maths, no Blender, unit tested.

A captured loop put on a body with other proportions always slides a little: the feet hover, the
soles tip, and the foot that should hold the ground travels back faster or slower than the body
moves. This module rebuilds each stance as a real foot does it and leaves the swing to the capture:

- The foot leaves one footprint per stance. The footprint travels back at exactly the loop's
  native speed, so in the game it stands still on the ground.
- While the toes are up the foot rolls over the heel; then it lies flat; when the heel lifts it
  rolls over the ball with the toes flat; past the toe's bend limit it rolls over the toe tip.
- Between stances the difference to the capture is carried over by a smooth curve that keeps
  position and velocity, so nothing pops at touch-down or toe-off.
- The hips drop, smoothly, by just enough that no leg has to over-stretch.

Vectors are (x, y, z) tuples in metres, Z up, the body facing -Y. Quaternions are (w, x, y, z).
"""
import math

UP = (0.0, 0.0, 1.0)
HANG = (0.22, 0.75)  # share of the swing at which a hanging foot has dropped furthest, and is itself again


# --- small vector and quaternion helpers -------------------------------------------------------
def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(dot(a, a))


def unit(a):
    n = length(a)
    return mul(a, 1.0 / n) if n > 1e-12 else tuple(a)


def qmul(a, b):
    aw, ax, ay, az = a
    bw, bx, by, bz = b
    return (aw * bw - ax * bx - ay * by - az * bz, aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw)


def qinv(q):
    return (q[0], -q[1], -q[2], -q[3])


def qrotate(q, v):
    return qmul(qmul(q, (0.0,) + tuple(v)), qinv(q))[1:]


def axis_angle(axis, angle):
    s = math.sin(angle / 2)
    return (math.cos(angle / 2),) + mul(unit(axis), s)


def rotation_vector(q):
    """The rotation as axis times angle (radians), the short way round."""
    if q[0] < 0:
        q = mul(q, -1.0)
    s = length(q[1:])
    if s < 1e-9:
        return mul(q[1:], 2.0)
    return mul(q[1:], 2.0 * math.atan2(s, q[0]) / s)


def from_rotation_vector(v):
    angle = length(v)
    return (1.0,) + mul(v, 0.5) if angle < 1e-9 else axis_angle(v, angle)


def between(a, b):
    """The smallest rotation that turns direction a onto direction b."""
    a, b = unit(a), unit(b)
    c = dot(a, b)
    if c < -0.999999:
        side = cross(a, (1.0, 0.0, 0.0) if abs(a[0]) < 0.9 else (0.0, 1.0, 0.0))
        return axis_angle(side, math.pi)
    return unit((1.0 + c,) + cross(a, b))


def mix(a, b, w):
    return a + (b - a) * w


def smoothstep(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3.0 - 2.0 * u)


# --- the foot ----------------------------------------------------------------------------------
class Foot:
    """Rest geometry of one foot, sole flat on the floor and toes forward (-Y).

    ankle and ball are the joints; heel and tip are the points of the sole that touch the floor.
    """

    def __init__(self, ankle, ball, heel, tip, max_toe_bend=math.radians(42)):
        self.ankle, self.ball, self.heel, self.tip = ankle, ball, heel, tip
        self.max_toe_bend = max_toe_bend

    def toe_bend(self, pitch):
        """How far the toes bend up against the foot while the heel is lifted by `pitch` (< 0)."""
        lift = max(0.0, -pitch)
        return self.max_toe_bend * math.tanh(lift / self.max_toe_bend)

    def roll(self, pitch, yaw):
        """Ankle position relative to the footprint (the ball joint of the flat foot), plus toe bend."""
        turn = axis_angle(UP, yaw)
        if pitch >= 0:
            tilt = pitch_quat(pitch)
            offset = add(sub(self.heel, self.ball), qrotate(tilt, sub(self.ankle, self.heel)))
            return qrotate(turn, offset), 0.0
        bend = self.toe_bend(pitch)
        toes = pitch_quat(pitch + bend)
        ball = add(sub(self.tip, self.ball), qrotate(toes, sub(self.ball, self.tip)))
        return qrotate(turn, add(ball, qrotate(pitch_quat(pitch), sub(self.ankle, self.ball)))), bend


def pitch_quat(pitch):
    """Foot tilt about the side axis; positive lifts the toes."""
    return axis_angle((1.0, 0.0, 0.0), -pitch)


def pitch_yaw(q):
    """Pitch (toes up positive) and yaw of a foot turned by q from flat and forward."""
    f = qrotate(q, (0.0, -1.0, 0.0))
    return math.asin(min(1.0, max(-1.0, f[2]))), math.atan2(f[0], -f[1])


def settle(pitch, band=math.radians(5)):
    """Capture noise of a few degrees round flat becomes flat; larger angles keep their size."""
    a = abs(pitch)
    if a <= band:
        return 0.0
    # joins the identity smoothly: from 3 bands on the angle is unchanged
    u = (a - band) / (2 * band)
    out = a if u >= 1 else 3 * band * _knee(u)
    return math.copysign(out, pitch)


def foot_roll(u, strike, off, flat):
    """Foot pitch (radians) at stance phase u: lands toes up at `strike`, flat between the two phases
    in `flat`, then lifts the heel to `off` (negative). For captures too coarse to hold a stance."""
    if u < flat[0]:
        return strike * (1.0 - smoothstep(u / flat[0]))
    if u <= flat[1]:
        return 0.0
    v = (u - flat[1]) / (1.0 - flat[1])
    return off * v * v * (1.6 - 0.6 * v)


def _knee(u):
    """Cubic from (0, slope 0) to (1, slope 2/3): the slope of the identity in settle()'s units."""
    m = 2.0 / 3.0
    return (3 - m) * u * u + (m - 2) * u ** 3


# --- periodic tracks ---------------------------------------------------------------------------
def carry_over(start, start_rate, end, end_rate, k, span, reach=9):
    """Value at frame k (0..span) of a curve from start to end with the given rates per frame at its ends.

    The rates fade out within `reach` frames, so a fast start can't swing the middle of the curve
    out the way one long cubic would.
    """
    reach = min(reach, span / 2)

    def push(t):
        return t * (1 - t / reach) ** 2 if t < reach else 0.0

    w = smoothstep(k / span)
    a, b = push(k), -push(span - k)
    return tuple(p + (q - p) * w + m * a + n * b for p, q, m, n in zip(start, end, start_rate, end_rate))


def smooth_periodic(values, radius):
    """Gaussian-like blur of a loop of numbers (radius in frames)."""
    n = len(values)
    r = int(math.ceil(radius * 2.5))
    w = [math.exp(-0.5 * (k / radius) ** 2) for k in range(-r, r + 1)] if radius > 0 else [1.0]
    r = r if radius > 0 else 0
    total = sum(w)
    return [sum(w[k + r] * values[(i + k) % n] for k in range(-r, r + 1)) / total for i in range(n)]


def smooth_cover(values, radius):
    """A smooth loop of numbers that is never below `values`."""
    n = len(values)
    r = int(math.ceil(radius * 1.5))
    top = [max(values[(i + k) % n] for k in range(-r, r + 1)) for i in range(n)]
    return smooth_periodic(top, radius)


def sole_ends(ankle, ball):
    """The heel's back edge and the boot's tip on the ground, from the rest places of ankle and ball (facing -Y).

    Measured on both heroes' boots: the tip is 9 cm past the ball, and the heel about half the way from ankle to
    ball behind the ankle. Whole millimetres, so that the soldier's feet stay exactly what they were.
    """
    heel = round(ankle[1] + 0.52 * (ankle[1] - ball[1]), 3)
    return (ankle[0], heel, 0.0), (ball[0], round(ball[1] - 0.09, 3), 0.0)


def detect_stance(points, back, height=0.045, tolerance=0.45):
    """The frames in which a foot holds the ground, as (first, last), last may pass the loop's end.

    points is per frame the (heel, ball, tip) of the sole. A foot is down when its lowest point is
    within `height` of the lowest that foot ever gets and moves back about as fast as the ground.
    One missing frame inside a stance is bridged.
    """
    n = len(points)
    floor = min(p[2] for frame in points for p in frame)
    pace = length(back)
    down = []
    for i in range(n):
        k = min(range(3), key=lambda j: points[i][j][2])
        here = points[i][k]
        move = mul(sub(points[(i + 1) % n][k], points[i - 1][k]), 0.5)
        slip = math.hypot(move[0] - back[0], move[1] - back[1])
        down.append(here[2] - floor < height and slip < tolerance * pace)
    down = [d or (down[i - 1] and down[(i + 1) % n]) for i, d in enumerate(down)]
    if all(down) or not any(down):
        return None
    start = down.index(False)
    best, run = None, None
    for i in range(start + 1, start + n + 1):
        run = ((run[0], i) if run else (i, i)) if down[i % n] else None
        if run and (best is None or run[1] - run[0] > best[1] - best[0]):
            best = run
    shift = n if best[0] >= n else 0
    return best[0] - shift, best[1] - shift


def swing_floor(k, span, clearance, rise=0.3, land=0.4, fall=0.42):
    """Lowest height (m) the sole may have k frames into a swing of `span` frames.

    The foot peels off the ground over the first `rise` of the swing and comes down over the last
    `land` of it, never slower than `fall` m/s (at 60 fps) next to the ground, so it doesn't skim.
    """
    up, down = k / (rise * span), (span - k) / (land * span)
    ease = min(smoothstep(up), smoothstep(down))
    return max(clearance * ease, min(0.35 * clearance, min(k, span - k) * fall / 60.0))


def warp_phase(phase, right):
    """Source phase to read at a loop phase so that an event at `right` in the source comes at 0.5.

    Phase 0 stays put; the change of pace is spread over the loop as a cosine, so nothing jerks.
    """
    return phase + (right - 0.5) * (1.0 - math.cos(2.0 * math.pi * phase)) / 2.0


def plant_foot(foot, ankles, turns, stance, back, clearance=0.03, fall=0.42, place=None, roll=None,
               rise=0.3, land=0.4, hang=0.0):
    """New ankle positions, foot turns and toe bends for one foot of a loop.

    ankles and turns (foot rotation from flat) are per frame of an N-frame loop (no repeated last
    frame). stance is (first, last) in frames, last may pass N. back is the ground's move per frame.
    clearance, rise, land and fall are swing_floor's: how high the sole swings at least. place shifts
    the footprint (x, y) from where the capture put it. roll, (strike, off, flat) of foot_roll,
    replaces the captured foot pitch in the stance. hang (radians) lets the toes drop by up to this much
    more after they leave the ground, as a foot does that nobody pulls up.
    """
    n = len(ankles)
    first, last = stance
    frames = list(range(first, last + 1))
    raw = [pitch_yaw(turns[i % n]) for i in frames]
    pitches = [settle(p) for p, _ in raw]
    if roll:
        pitches = [foot_roll(k / (last - first), *roll) for k in range(last - first + 1)]
    flat = [y for (_, y), p in zip(raw, pitches) if abs(p) < math.radians(12)] or [y for _, y in raw]
    yaw = math.atan2(sum(math.sin(y) for y in flat), sum(math.cos(y) for y in flat))
    mid = (first + last) / 2
    rolled = [foot.roll(p, yaw) for p in pitches]
    # the footprint goes where the captured ankle path wants it on average over the stance
    err = (0.0, 0.0, 0.0)
    for i, (off, _) in zip(frames, rolled):
        err = add(err, sub(ankles[i % n], add(off, mul(back, i - mid))))
    print_at = mul(err, 1.0 / len(frames))
    print_at = (print_at[0], print_at[1], foot.ball[2])
    if place:
        print_at = add(print_at, (place[0], place[1], 0.0))
    new_ankles, new_turns, bends = [None] * n, [None] * n, [0.0] * n
    turn = axis_angle(UP, yaw)
    for i, p, (off, bend) in zip(frames, pitches, rolled):
        new_ankles[i % n] = add(print_at, add(off, mul(back, i - mid)))
        new_turns[i % n] = qmul(turn, pitch_quat(p))
        bends[i % n] = bend
    # swing: carry the difference to the capture across with matching speed at both ends
    span = n - (last - first)

    def gap(ankle, turn, i):
        return sub(ankle, ankles[i % n]), rotation_vector(qmul(turn, qinv(turns[i % n])))

    def onward(i, step):
        """Where the planted foot would be one frame past an end of its stance, minus the capture there."""
        here, inside = i % n, (i - step) % n
        turn_on = qmul(qmul(new_turns[here], qinv(new_turns[inside])), new_turns[here])
        return gap(sub(mul(new_ankles[here], 2.0), new_ankles[inside]), turn_on, i + step)

    # leaving and arriving at the planted foot's own speed, whatever the capture does at that moment
    a0, r0 = gap(new_ankles[last % n], new_turns[last % n], last)
    a1, r1 = gap(new_ankles[first % n], new_turns[first % n], first)
    (a0n, r0n), (a1p, r1p) = onward(last, 1), onward(first, -1)
    ma0, ma1, mr0, mr1 = sub(a0n, a0), sub(a1, a1p), sub(r0n, r0), sub(r1, r1p)
    end_bend = bends[last % n]
    for k in range(1, span):
        i, u = last + k, k / span
        new_ankles[i % n] = add(ankles[i % n], carry_over(a0, ma0, a1, ma1, k, span))
        new_turns[i % n] = qmul(from_rotation_vector(carry_over(r0, mr0, r1, mr1, k, span)), turns[i % n])
        if hang:
            drop = hang * smoothstep(u / HANG[0]) * (1.0 - smoothstep((u - HANG[0]) / (HANG[1] - HANG[0])))
            new_turns[i % n] = qmul(new_turns[i % n], pitch_quat(-drop))
        bends[i % n] = end_bend * (1.0 - smoothstep(u / 0.45)) + bends[first % n] * smoothstep((u - 0.6) / 0.4)
    # keep the sole clear of the ground
    lack = [0.0] * n
    for k in range(1, span):
        i = (last + k) % n
        low = min(p[2] for p in sole(foot, new_ankles[i], new_turns[i], bends[i]))
        lack[i] = max(0.0, swing_floor(k, span, clearance, rise, land, fall) - low)
    # the cover never cuts under the floor's curve but lifts a few frames early, which would flick a hanging foot up
    lift = (smooth_periodic if hang else smooth_cover)(lack, 1.5)
    for k in range(1, span):
        i = (last + k) % n
        edge = lack[i] if min(k, span - k) == 1 else lift[i]
        new_ankles[i] = add(new_ankles[i], (0.0, 0.0, edge))
    return new_ankles, new_turns, bends


def sole(foot, ankle, turn, bend):
    """World heel, ball joint and toe tip of a foot."""
    heel = add(ankle, qrotate(turn, sub(foot.heel, foot.ankle)))
    ball = add(ankle, qrotate(turn, sub(foot.ball, foot.ankle)))
    tip = add(ball, qrotate(qmul(turn, pitch_quat(bend)), sub(foot.tip, foot.ball)))
    return heel, ball, tip


# --- the leg -----------------------------------------------------------------------------------
def hip_drop(hips, ankles, reach):
    """How far one hip joint must sink in each frame so its ankle is within `reach`."""
    out = []
    for h, a in zip(hips, ankles):
        flat = math.hypot(h[0] - a[0], h[1] - a[1])
        if flat >= reach:
            out.append(h[2] - a[2])
        else:
            out.append(max(0.0, h[2] - a[2] - math.sqrt(reach * reach - flat * flat)))
    return out


def soft_reach(hip, ankle, start, limit):
    """Pull an ankle toward the hip so the leg never passes `limit`; untouched below `start` metres."""
    line = sub(ankle, hip)
    d = length(line)
    if d <= start:
        return ankle
    room = limit - start
    return add(hip, mul(line, (start + room * math.tanh((d - start) / room)) / d))


def solve_knee(hip, ankle, old_knee, old_hip, old_ankle, thigh, shin):
    """Knee position for a two-bone leg; the knee keeps the side it bent to in the capture."""
    line = sub(ankle, hip)
    d = min(length(line), (thigh + shin) * 0.99999)
    axis = unit(line)
    old_axis = unit(sub(old_ankle, old_hip))
    pole = sub(old_knee, old_hip)
    pole = sub(pole, mul(old_axis, dot(pole, old_axis)))
    pole = qrotate(between(old_axis, axis), pole)
    pole = unit(sub(pole, mul(axis, dot(pole, axis))))
    along = (thigh * thigh - shin * shin + d * d) / (2 * d)
    out = math.sqrt(max(0.0, thigh * thigh - along * along))
    return add(hip, add(mul(axis, along), mul(pole, out)))
