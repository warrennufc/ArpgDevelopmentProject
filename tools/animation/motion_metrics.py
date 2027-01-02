"""Pure-Python maths behind the retarget tools, kept free of Blender so it can be unit tested.

Vectors are plain (x, y, z) tuples with Z up; quaternions are (w, x, y, z) tuples.
retarget.py and retarget_bvh.py call these from inside Blender.
"""
import math
import statistics

# PLACEHOLDER limits (#89): IDLE_SPEED, POP_DISTANCE and DRIFT_DISTANCE are hard-coded here until
# the game's CombatFeel data exists; #89 moves them there. FOOT_SLIDE below is the walk/run limit.
# Slide speed (m/s) below which a loop counts as an idle: capture noise on planted feet
# (about 0.02 m/s on Quaternius/100STYLE idles) is far below what the game camera can show.
IDLE_SPEED = 0.05
# Largest move (m) a planted foot may make inside JUMP_WINDOW seconds of an idle. A 3 cm hop
# is easy to see from the game camera; capture noise moves a planted toe about 1-2 mm.
POP_DISTANCE = 0.01
JUMP_WINDOW = 0.1
# Largest spread (m) of one planted foot over a whole stance of an idle. Catches a slow creep
# that stays under POP_DISTANCE in every JUMP_WINDOW (3 cm over 0.4 s is visible at the game
# camera). Real captured idles spread 0.01-0.12 cm, so this leaves room for noise only.
DRIFT_DISTANCE = 0.01
# Moving loops (walk, run, strafe; #89 adds the game's own copy). Largest distance (m) a sole point
# that touches the ground may move over the ground in one stance while the loop plays at its native
# speed: spec 0003's foot_slide_max for walk and run, applied by check_locomotion.py. 1 cm is half a
# pixel at the game camera's 50 px per metre.
FOOT_SLIDE = 0.01
# A sole point touches the ground when it is less than this (m) above it, and it may go no deeper.
GROUND_BAND = 0.01
# Smallest share of the loop each foot must touch the ground. A real 6 m/s run is about 0.2-0.25.
MIN_GROUND_SHARE = 0.15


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


def inplace_speed(left, right, fps, contact_band=0.03, floor=0.0):
    """Ground speed (m/s) an in-place loop was captured at, read from its planted feet.

    left and right are per-frame toe positions. A foot counts as planted
    between two frames when it is within `contact_band` metres of `floor` on
    both. `floor` is the real ground (or the rest-pose toe height), never the
    lowest point of the clip, so a clip that hovers above the ground reads as
    unplanted. In an in-place clip a planted foot slides back at exactly the
    speed the body would travel, so playing the loop at velocity / speed keeps
    it planted in the game.
    Returns (median slide speed, number of planted foot-frames). An idle
    (planted, nothing slides) gives (0.0, n). A clip whose feet never touch the
    ground gives (None, 0): it has no native speed, and dividing a velocity by
    it must not happen.
    """
    speeds = []
    for track in (left, right):
        for a, b in zip(track, track[1:]):
            if a[2] - floor <= contact_band and b[2] - floor <= contact_band:
                speeds.append(math.hypot(b[0] - a[0], b[1] - a[1]) * fps)
    if not speeds:
        return None, 0
    return statistics.median(speeds), len(speeds)


def contact_slide_speed(left, right, fps, contact_band=0.03, floor=0.0, min_run=3, loop=False):
    """Speed from whole foot contacts: slide distance of each stance over its length.

    For every run of planted frames, the toe's net ground travel over the
    middle 60% of the stance (the stride the body makes while that foot holds
    the ground; the ends are dropped because touch-down and lift-off still
    move forward inside the contact band) is divided by that time (the
    cadence). Stances with fewer than `min_run` frame pairs left are ignored. Returns the mean
    over all stances, or None when there is no full stance. Unlike the median of
    frame-to-frame slides it is not fooled by a foot that jitters in place.
    With `loop`, the last sample repeats the first and is dropped, and each
    track is scanned from its first lifted frame, so a stance that wraps round
    the loop point counts as one whole stance instead of two short halves.
    """
    rates = []
    for track in (left, right):
        track = list(track)
        if loop:
            track = _from_first_lift(track[:-1], floor + contact_band)
        run = []
        for p in track + [None]:
            if p is not None and p[2] - floor <= contact_band:
                run.append(p)
                continue
            core = run[len(run) // 5: len(run) - len(run) // 5]
            if len(core) - 1 >= min_run:
                d = math.hypot(core[-1][0] - core[0][0], core[-1][1] - core[0][1])
                rates.append(d * fps / (len(core) - 1))
            run = []
    if not rates:
        return None
    return statistics.fmean(rates)


def max_planted_jump(left, right, fps, contact_band=0.03, floor=0.0, window=JUMP_WINDOW, loop=False):
    """Largest distance (m) a planted foot covers within `window` seconds of one stance.

    Averages hide a single pop: one 3 cm jump in a 4 s idle barely moves the
    frame median or the whole-stance slide. This looks at every pair of planted
    samples no more than `window` apart in the same stance, so a jump spread over a
    few frames at 60 fps counts as much as one in a single frame at 30 fps.
    The distance is 3D: a toe that rises 2.5 cm while still inside the contact
    band is a pop too. `window=None` compares every pair in the stance, which
    is the foot's whole drift (see max_planted_drift). With `loop`, a stance
    that wraps round the loop point is one stance, so a pop at the seam counts.
    Returns 0.0 when no foot is ever planted.
    """
    worst = 0.0
    stances = _stances(left, contact_band, floor, loop) + _stances(right, contact_band, floor, loop)
    for run in stances:
        span = len(run) if window is None else max(1, round(window * fps))
        for i, a in enumerate(run):
            for b in run[i + 1: i + 1 + span]:
                worst = max(worst, math.dist(a, b))
    return worst


def max_planted_drift(left, right, contact_band=0.03, floor=0.0, loop=False):
    """Largest distance (m) between any two samples of one stance: a planted foot's whole drift.

    A slow creep moves less than POP_DISTANCE in every JUMP_WINDOW but still
    shows; this catches it whatever its speed.
    """
    return max_planted_jump(left, right, 1.0, contact_band, floor, window=None, loop=loop)


def _stances(track, contact_band, floor, loop=False):
    """The runs of consecutive planted samples in one foot's track.

    With `loop`, the last sample repeats the first and is dropped, and the track
    is read from its first lifted frame (as in contact_slide_speed). A foot that
    never lifts is one stance that ends back at its start, so the seam is compared too.
    """
    track = list(track)
    if loop:
        track = track[:-1]
        top = floor + contact_band
        if all(p[2] <= top for p in track):
            track = track + track[:1]
        else:
            track = _from_first_lift(track, top)
    runs, run = [], []
    for p in track + [None]:
        if p is not None and p[2] - floor <= contact_band:
            run.append(p)
        elif run:
            runs.append(run)
            run = []
    return runs


def _from_first_lift(track, top):
    """The track rotated to start on its first frame above `top`; unchanged if the foot never lifts."""
    for i, p in enumerate(track):
        if p[2] > top:
            return track[i:] + track[:i]
    return track


def plant_consistent(
    speed,
    planted,
    total_foot_frames,
    stride_speed,
    min_fraction=0.25,
    tolerance=0.35,
    idle_speed=IDLE_SPEED,
    max_jump=None,
    pop_distance=POP_DISTANCE,
    max_drift=None,
    drift_distance=DRIFT_DISTANCE,
):
    """True when a loop's feet can be trusted to stay planted at velocity / speed.

    Needs at least `min_fraction` of all foot-frame pairs planted, and the
    frame-to-frame slide speed within `tolerance` (relative) of the
    whole-stance speed from contact_slide_speed. An idle (slide speed under
    `idle_speed`, where capture noise lives and slide can't be seen from the
    game camera) only needs the planted share, as long as its whole stances
    don't creep either: a planted foot that holds still and then jumps a few
    centimetres keeps the frame median at zero but shows in `stride_speed`.
    A single pop in a long idle is diluted in `stride_speed` too, so an idle is
    also refused when `max_jump` (from max_planted_jump) is over `pop_distance`,
    and a slow creep when `max_drift` (from max_planted_drift) is over
    `drift_distance`.
    """
    if speed is None or total_foot_frames <= 0 or planted / total_foot_frames < min_fraction:
        return False
    if speed < idle_speed:
        if max_jump is not None and max_jump > pop_distance:
            return False
        if max_drift is not None and max_drift > drift_distance:
            return False
        return stride_speed is None or stride_speed < idle_speed
    if not stride_speed:
        return False
    return abs(speed - stride_speed) <= tolerance * stride_speed


def loop_contacts(left, right, fps, floor=0.0):
    """In-place ground speed and the foot-plant numbers for one loop, as clips.json stores them.

    left and right are per-frame toe positions of a closed loop (the last frame repeats the
    first). Returns (speed, contacts); retarget.py and key_sway.py share it, so every loop's
    `plant_consistent` is judged the same way.
    """
    speed, planted = inplace_speed(left, right, fps, floor=floor)
    stride = contact_slide_speed(left, right, fps, floor=floor, loop=True)
    jump = max_planted_jump(left, right, fps, floor=floor, loop=True)
    drift = max_planted_drift(left, right, floor=floor, loop=True)
    total = len(left) + len(right) - 2
    contacts = {
        "planted_foot_frames": planted,
        "max_planted_jump": round(jump, 4),
        "max_planted_drift": round(drift, 4),
        "plant_consistent": plant_consistent(speed, planted, total, stride, max_jump=jump, max_drift=drift),
    }
    return speed, contacts



def ground_velocity(speed, direction):
    """How the ground passes under a loop, (x, y) in m/s, Z up and the body facing -Y.

    direction is the travel in degrees clockwise seen from above: 0 forward, 90 the hero's right, 180 back.
    """
    a = math.radians(direction)
    return speed * math.sin(a), speed * math.cos(a)


def ground_slide(track, ground, fps, floor=0.0, band=GROUND_BAND):
    """Worst distance (m) one sole point moves over the ground while it touches it, in one stance.

    track is a closed loop (the last sample repeats the first). In an in-place loop a planted point
    must travel with the ground, so the ground's own travel is taken out first.
    """
    worst = 0.0
    for run in _stances(track, band, floor, loop=True):
        still = [(p[0] - ground[0] * i / fps, p[1] - ground[1] * i / fps) for i, p in enumerate(run)]
        for i, a in enumerate(still):
            for b in still[i + 1:]:
                worst = max(worst, math.dist(a, b))
    return worst


def moving_contacts(left, right, fps, speed, direction=0.0, contacts=None):
    """The foot-plant numbers of a walk or run loop, as clips.json stores them.

    left and right are lists of sole-point tracks (heel, ball, toe tip) of a closed loop, with the
    ground at height 0. contacts holds the declared stances, {"left": [[start, end]], ...} in loop
    phases; without them only the ground share, slide and depth are judged. Returned lengths are metres:
    ground_share: share of the loop that each foot touches the ground (the lower of the two feet).
    max_stance_slide: worst ground_slide of any sole point.
    lowest_sole: how far the sole goes through the floor (negative) or stays above it.
    max_stance_hover: highest the lowest sole point gets inside a declared stance.
    """
    ground = ground_velocity(speed, direction)
    shares, slide, lowest, hover = [], 0.0, math.inf, 0.0
    for side, points in (("left", left), ("right", right)):
        n = len(points[0]) - 1
        low = [min(p[i][2] for p in points) for i in range(n)]
        shares.append(sum(z <= GROUND_BAND for z in low) / n)
        lowest = min([lowest] + low)
        slide = max([slide] + [ground_slide(p, ground, fps) for p in points])
        for start, end in (contacts or {}).get(side, []):
            for i in range(math.ceil(start * n - 0.01), math.floor(end * n + 0.01) + 1):
                hover = max(hover, low[i % n])
    ok = (min(shares) >= MIN_GROUND_SHARE and slide <= FOOT_SLIDE and lowest >= -GROUND_BAND
          and hover <= GROUND_BAND)
    return {
        "ground_share": round(min(shares), 3),
        "max_stance_slide": round(slide, 4),
        "lowest_sole": round(lowest, 4),
        "max_stance_hover": round(hover, 4),
        "plant_consistent": ok,
    }


# Standing sway: three partials whose periods divide the loop (1, 1/2, 1/3), so the loop is
# seamless. The half-loop partial leads (a ~5 s rhythm; one 10 s cycle looked static from the
# game camera), and the phases are picked so each lean in a loop has its own size and timing
# (for a 10 s loop: forward 100%, back 91%, forward 67%, back 52%, 2.9-3 s apart then 2 s).
SWAY_PARTIALS = ((1, 0.55, 2.0), (2, 1.0, 0.0), (3, 0.25, 0.5))


def _sway_raw(t, period):
    return sum(w * math.sin(2 * math.pi * k * t / period + ph) for k, w, ph in SWAY_PARTIALS)


_SWAY_PEAK = {}


def idle_sway(t, period=10.0, amplitude=0.035):
    """Front-to-back offset (m) of the hips at time t (s) for a relaxed standing sway.

    Quiet standing sways like an inverted pendulum about the ankles, slowly (well under
    1 Hz) and irregularly. The curve repeats every `period` seconds and its largest
    excursion either way is exactly `amplitude`.
    """
    if period not in _SWAY_PEAK:
        _SWAY_PEAK[period] = max(abs(_sway_raw(period * i / 2000, period)) for i in range(2000))
    return amplitude * _sway_raw(t % period, period) / _SWAY_PEAK[period]
