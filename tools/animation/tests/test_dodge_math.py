"""Checks on the class dodges (issue #92): the maths, the recipe, and the finished clips of both heroes."""
import json
import math
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import dodge_math as dm  # noqa: E402
import key_dodges as kd  # noqa: E402

SHIPPED = os.path.join(HERE, "..", "..", "..", "assets", "animation")
with open(os.path.join(HERE, "..", "dodge_jobs.json")) as fh:
    JOBS = json.load(fh)["dodges"]
NAMES = ["leap", "dash", "blink_out", "blink_in", "leap_back", "dash_back"]


def near(a, b, tol=1e-6):
    return all(abs(x - y) <= tol for x, y in zip(a, b))


def test_quaternions_turn_and_undo():
    q = dm.axis_angle((0, 1, 0), 90)
    assert near(dm.rotate(q, (0, 0, 1)), (1, 0, 0))
    assert near(dm.rotate(dm.qmul(dm.qinv(q), q), (1, 2, 3)), (1, 2, 3))
    assert dm.angle_between(dm.slerp((0, 0, 0, 1), q, 0.5), q) == pytest.approx(45)


@pytest.mark.parametrize("b", [(0, 1, 0), (-1, 0, 0), (0.3, -0.2, 0.9), (1, 0, 0)])
def test_from_to_reaches_the_direction(b):
    assert near(dm.rotate(dm.from_to((1, 0, 0), b), (1, 0, 0)), dm.norm(b), 1e-5)


def test_two_bone_keeps_lengths_and_stops_at_full_reach():
    knee, ankle = dm.two_bone((0, 1, 0), (0, 0.2, 0.1), (0, 0, 1), 0.45, 0.46)
    assert near(ankle, (0, 0.2, 0.1))
    assert dm.length(dm.sub(knee, (0, 1, 0))) == pytest.approx(0.45)
    assert dm.length(dm.sub(ankle, knee)) == pytest.approx(0.46)
    assert knee[2] > 0.05  # bends forward
    _, far = dm.two_bone((0, 1, 0), (0, -5, 0), (0, 0, 1), 0.45, 0.46)
    assert far[1] > 0.08


def test_hermite_passes_its_keys_without_a_speed_step():
    keys = [(0, 0.0), (0.1, 1.0), (0.3, 0.5), (0.5, 0.5)]
    for t, v in keys:
        assert dm.hermite(keys, t) == pytest.approx(v)
    e = 1e-5
    for t, _ in keys[1:-1]:
        before = (dm.hermite(keys, t) - dm.hermite(keys, t - e)) / e
        after = (dm.hermite(keys, t + e) - dm.hermite(keys, t)) / e
        assert before == pytest.approx(after, abs=0.01)


def test_ballistic_is_real_gravity():
    def y(t):
        return dm.ballistic(t, 0.1, 1.0, 0.5, 0.9)

    assert y(0.1) == pytest.approx(1.0)
    assert y(0.5) == pytest.approx(0.9)
    e = 1e-3
    assert (y(0.3 + e) - 2 * y(0.3) + y(0.3 - e)) / e**2 == pytest.approx(-dm.GRAVITY, rel=1e-3)


@pytest.mark.parametrize("name,metres", [("leap", 5.0), ("dash", 5.0), ("leap_back", 5.0), ("dash_back", 5.0)])
def test_travel_starts_at_once_never_turns_back_and_covers_the_distance(name, metres):
    tr = JOBS[name]["travel"]
    path = [dm.travel(i / 240, tr["metres"], tr["seconds"], tr["rise"], tr["fall"], tr["start"]) for i in range(200)]
    assert path[0] == 0
    assert path[2] > 0.02  # already moving 1/120 s after the press
    assert all(b >= a for a, b in zip(path, path[1:]))
    assert path[-1] == pytest.approx(metres)


def test_spin_steps_counts_a_reversal_in_full():
    turns = [dm.axis_angle((1, 0, 0), a) for a in (0, 10, 0)]
    spin, change = dm.spin_steps(turns)
    assert spin == pytest.approx(10)
    assert change == pytest.approx(20)


def test_a_tune_changes_only_what_it_names():
    spec = {"arms": {"Left": {"swing": [1, 2], "out": [3]}}, "seconds": 1}
    assert dm.merged(spec, {"arms": {"Left": {"swing": [5]}}}) == {"arms": {"Left": {"swing": [5], "out": [3]}},
                                                                 "seconds": 1}
    assert spec["arms"]["Left"]["swing"] == [1, 2]


def test_soft_limit_never_passes_the_limit_and_has_no_kink():
    assert dm.soft_limit(20, 28, 39) == 20
    assert 38 < dm.soft_limit(70, 28, 39) < 39
    e = 1e-4
    assert (dm.soft_limit(28 + e, 28, 39) - 28) / e == pytest.approx(1, abs=1e-3)


def test_heel_rises_only_as_far_as_the_ankle_needs():
    assert dm.heel_for_ankle(lambda heel: 20 - heel, 28, 39) == 0
    heel = dm.heel_for_ankle(lambda heel: 60 - 0.8 * heel, 28, 39)
    assert 60 - 0.8 * heel == pytest.approx(dm.soft_limit(60, 28, 39), abs=1e-4)


def test_peaks_keep_the_highest_and_stay_apart():
    assert dm.peaks([0, 3, 0, 5, 0, 0, 0, 4, 0, 1, 0], 2, 3) == [3, 7]


def test_calmed_spreads_a_turn_and_keeps_both_ends():
    step = [0.0] * 10 + [40.0] * 10
    out = [dm.calmed(step, 0.5, 4, i) for i in range(20)]
    assert out[0] == 0 and out[-1] == pytest.approx(20)
    assert dm.turn_steps(step) == 40 and dm.turn_steps(out) < 5
    assert dm.turn_steps([179.0, -179.0]) == pytest.approx(2)


def test_window_sums_find_a_pause():
    assert dm.window_sums([1, 1, 0, 0, 1], 2) == [2, 1, 0, 1]


# ---------------------------------------------------------------- the finished clips


# Metres that a pose moves go with the legs; the hero is 1. A knee that is nearly straight turns further for the
# same millimetre on shorter legs, so her clips may meet a little less closely (the game blends them).
SIZES = {"hero": 1.0, "shieldmaiden": 0.901}
MEET = {"hero": 1.5, "shieldmaiden": 2.0}  # degrees


@pytest.fixture(scope="module", params=list(SIZES))
def shipped(request):
    path = os.path.join(SHIPPED, request.param + "_dodges")
    with open(path + ".clips.json") as fh:
        meta = json.load(fh)
    glb = kd.Glb(path + ".glb")
    return meta, glb, {n: kd.measure(glb, n, meta[n]) for n in meta}, request.param


def test_every_dodge_is_there(shipped):
    meta, glb, *_ = shipped
    assert list(meta) == NAMES
    assert sorted(a["name"] for a in glb.json["animations"]) == sorted(NAMES)


@pytest.mark.parametrize("name", NAMES)
def test_feet_stay_planted_and_above_the_ground(shipped, name):
    got = shipped[2][name]
    assert got["slide_mm"] <= 10
    assert got["below_floor_mm"] <= 10


@pytest.mark.parametrize("name", NAMES)
def test_joints_never_pop_or_bend_the_wrong_way(shipped, name):
    got = shipped[2][name]
    assert got["spin_deg"][0] <= 38
    assert got["spin_change_deg"][0] <= 26
    assert got["knee_deg"][0] >= 3 and got["knee_deg"][1] <= 145
    assert got["elbow_deg"][1] <= 145


@pytest.mark.parametrize("name", NAMES)
def test_the_chest_never_whips_round(shipped, name):
    assert shipped[2][name]["chest_yaw_deg"] <= 13  # the first dash turned its chest 24 degrees in one frame


@pytest.mark.parametrize("name", NAMES)
def test_ankles_fold_no_further_than_a_loaded_human_ankle(shipped, name):
    """Measured from the shin upright over a flat foot. In a deeper crouch the heel lifts instead."""
    assert shipped[2][name]["ankle_deg"][1] <= 40


@pytest.mark.parametrize("name,least,most_out", [("leap", 12, 40), ("leap_back", 8, 40)])
def test_upper_body_never_still_in_flight(shipped, name, least, most_out):
    """In every tenth of a second of the leap both hands move against the chest, and they are never a scarecrow's."""
    got = shipped[2][name]
    assert got["hand_path_cm"][1] >= least * SIZES[shipped[3]]  # the slower hand; the old static hold had 1.5
    assert got["arm_out_deg"] <= most_out  # the old hold had 58


@pytest.mark.parametrize("kind", ["leap", "dash"])
def test_a_backward_dodge_moves_him_the_other_way_and_stays_as_low_or_high(shipped, kind):
    """He lands on the foot behind him first, sits back into the hips, and a dash stays 0.35 m down (spec 0006)."""
    meta, glb, _, who = shipped
    clips, rig = kd.Clips(glb), kd.Rig(glb)
    back = meta[kind + "_back"]
    assert back["backward"] and "backward" not in meta[kind]
    assert back["travel"] == meta[kind]["travel"]
    assert back["cancel_from"] == meta[kind]["cancel_from"]
    assert back["events"]["foot_plant_right"] < back["events"]["foot_plant_left"]
    lands = rig.place(*clips.pose(kind + "_back", round(back["events"]["land"] * kd.FPS)))
    assert lands["RightToes"][0][2] < lands["Hips"][0][2] - 0.3
    if kind == "dash":
        heads = [rig.place(*clips.pose("dash_back", i))["Head"][0][1] for i in range(back["frames"])]
        assert max(heads[7:20]) <= heads[-1] - 0.35 * SIZES[who]


def test_blink_recovers_lighter_than_the_leap(shipped):
    meta, glb, *_ = shipped
    clips, rig = kd.Clips(glb), kd.Rig(glb)

    def lowest(name, first):
        """Lowest hips, and how far the chest leans forward there."""
        worlds = [rig.place(*clips.pose(name, i)) for i in range(first, meta[name]["frames"])]
        low = min(worlds, key=lambda w: w["Hips"][0][1])
        up = dm.sub(low["Neck"][0], low["Hips"][0])
        return low["Hips"][0][1], math.degrees(math.atan2(up[2], up[1]))

    (leap_y, leap_lean), (blink_y, blink_lean) = lowest("leap", 33), lowest("blink_in", 0)
    assert blink_y > leap_y + 0.1
    assert blink_lean < leap_lean - 12


@pytest.mark.parametrize("name", NAMES)
def test_sound_events_match_the_feet(shipped, name):
    m = shipped[0][name]
    got = [(e["t"], e["event"]) for e in m["sound_events"]]
    assert got == sorted(got)
    assert all(0 <= t <= (m["frames"] - 1) / m["fps"] for t, _ in got)
    assert any(e == "cloth" for _, e in got)
    assert ((round(1 / 60, 4), "dodge") in got) == (name != "blink_in")  # blink_in is the second half of one dodge
    assert any(e.startswith("scuff") for _, e in got) == name.startswith("dash")
    for side in ("left", "right"):
        plants = [a for a, _ in m["plants"][side] if a > 0 or name == "blink_in"]
        feet = [t for t, e in got if e == "foot:" + side[0]]
        assert len(feet) == len(plants)
        assert all(-1e-3 <= t - a <= 1 / 60 for t, a in zip(feet, plants))
    lands = [t for t, e in got if e == "land"]
    assert lands == ([] if name == "blink_out" else [max(t for t, e in got if e.startswith("foot"))])


@pytest.mark.parametrize("name", NAMES)
def test_first_frame_already_moves(shipped, name):
    clips = kd.Clips(shipped[1])
    a, b = clips.pose(name, 0), clips.pose(name, 1)
    moved = max(dm.angle_between(a[0][bone], b[0][bone]) for bone in a[0])
    assert moved > 2 or dm.length(dm.sub(a[1], b[1])) > 0.01


@pytest.mark.parametrize("name", ["leap", "leap_back"])
def test_the_jump_really_falls(shipped, name):
    """Between take-off and landing the hips follow one steady pull, the recipe's own, to within a millimetre."""
    meta, glb, *_ = shipped
    clips = kd.Clips(glb)
    first = math.ceil(JOBS[name]["air"]["takeoff"][0] * kd.FPS)
    last = math.floor(JOBS[name]["air"]["land"][0] * kd.FPS)
    y = [clips.pose(name, i)[1][1] for i in range(first, last + 1)]
    for a, b, c in zip(y, y[1:], y[2:]):
        assert (c - 2 * b + a) * kd.FPS**2 == pytest.approx(-JOBS[name]["air"]["gravity"], abs=0.1)


@pytest.mark.parametrize("name", ["leap", "leap_back"])
def test_the_leap_reads_as_a_jump_from_the_game_camera(shipped, name):
    """Spec 0006: hips 0.40 m above standing and both feet 0.5 m up at once. The head rises too, not just the legs."""
    meta, glb, *_ = shipped
    clips, rig = kd.Clips(glb), kd.Rig(glb)
    worlds = [rig.place(*clips.pose(name, i)) for i in range(meta[name]["frames"])]
    stand = worlds[meta[name]["stand_frame"]]

    def rise(world, bone):
        return world[bone][0][1] - stand[bone][0][1]

    top = max(worlds, key=lambda w: rise(w, "Hips"))
    assert rise(top, "Hips") >= 0.40
    assert min(rise(top, "LeftFoot"), rise(top, "RightFoot")) >= 0.5
    assert rise(top, "Head") >= 0.25  # the flat leap folded as it rose, so its head never got higher than 0.04


@pytest.mark.parametrize("name", NAMES)
def test_events_and_cancel_fit_in_the_clip(shipped, name):
    m = shipped[0][name]
    end = (m["frames"] - 1) / m["fps"]
    assert all(0 <= t <= end + 1e-3 for t in m["events"].values())
    assert 0 <= m["cancel_from"] <= end + 1e-3
    assert m["travel"][0] == [0.0, 0.0]


def test_dash_and_blink_say_when_nothing_can_hit(shipped):
    """Issue #17: Dash for its first 0.25 s, Blink until he appears again, Leap never."""
    meta = shipped[0]
    dash, out, back = (meta[n]["events"] for n in ("dash", "blink_out", "blink_in"))
    assert (dash["invulnerable_start"], dash["invulnerable_end"]) == (0, 0.25)
    assert out["invulnerable_start"] == 0
    assert back["invulnerable_end"] == back["appear"] == 0
    assert not any(e.startswith("invulnerable") for e in meta["leap"]["events"])


def test_clips_meet_in_the_standing_idle(shipped):
    """leap, dash and blink_in end in the pose that leap, dash and blink_out start from."""
    clips = kd.Clips(shipped[1])
    stand, hips = clips.pose("leap", 0)
    for name, frame in [("leap", -1), ("dash", 0), ("dash", -1), ("blink_out", 0), ("blink_in", -1),
                        ("leap_back", 0), ("leap_back", -1), ("dash_back", 0), ("dash_back", -1)]:
        pose, at = clips.pose(name, frame % shipped[0][name]["frames"])
        assert max(dm.angle_between(pose[b], stand[b]) for b in stand) < MEET[shipped[3]]
        assert dm.length(dm.sub(at, hips)) < 0.005
