"""Unit tests for plant_feet.py, glb_clips.py, the walk/run plant check and the shipped locomotion glb.

    python -m pytest tools/animation/tests
"""
import json
import math
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import check_locomotion  # noqa: E402
import glb_clips  # noqa: E402
import motion_metrics as mm  # noqa: E402
import plant_feet as pf  # noqa: E402

FPS = 60
LIBRARY = os.path.join(HERE, "..", "..", "..", "assets", "animation", "hero_locomotion.glb")
HEROES = [LIBRARY, os.path.join(os.path.dirname(LIBRARY), "shieldmaiden_locomotion.glb")]
SLUAGH = os.path.join(os.path.dirname(LIBRARY), "sluagh_locomotion.glb")
FOOT = pf.Foot(ankle=(0.2, -0.02, 0.076), ball=(0.2, -0.155, 0.009), heel=(0.2, 0.05, 0.0), tip=(0.2, -0.245, 0.0))
FLAT = (1.0, 0.0, 0.0, 0.0)


def captured_step(n=40, speed=4.0, stance=12):
    """A sloppy captured foot: too slow on the ground, 4 cm too high, never quite flat."""
    ankles, turns = [], []
    for i in range(n):
        if i <= stance:
            y, z = -0.3 + speed / FPS * i, 0.115
        else:
            k, step = i - stance, (speed / FPS,)
            y = pf.carry_over((-0.3 + stance * step[0],), step, (-0.3,), step, k, n - stance)[0]
            z = 0.115 + 0.2 * math.sin(math.pi * k / (n - stance)) ** 2
        ankles.append((0.12, y, z))
        turns.append(pf.pitch_quat(math.radians(10 * math.cos(2 * math.pi * i / n))))
    return ankles, turns


def sole_tracks(ankles, turns, bends):
    frames = [pf.sole(FOOT, *pose) for pose in zip(ankles, turns, bends)]
    frames.append(frames[0])
    # the ball joint sits 9 mm above the sole
    return [[f[0] for f in frames], [pf.sub(f[1], (0, 0, FOOT.ball[2])) for f in frames], [f[2] for f in frames]]


def test_a_planted_stance_moves_exactly_with_the_ground():
    ankles, turns = captured_step()
    back = (0.0, 6.0 / FPS, 0.0)
    tracks = sole_tracks(*pf.plant_foot(FOOT, ankles, turns, (0, 9), back, fall=0.7))
    numbers = mm.moving_contacts(tracks, tracks, FPS, 6.0, 0.0, {"left": [[0.0, 9 / 40]]})
    assert numbers["max_stance_slide"] < 0.006
    assert numbers["lowest_sole"] > -0.001
    assert numbers["max_stance_hover"] < 0.001
    assert numbers["plant_consistent"]


def test_the_unplanted_capture_fails_the_same_check():
    ankles, turns = captured_step()
    tracks = sole_tracks(ankles, turns, [0.0] * 40)
    assert not mm.moving_contacts(tracks, tracks, FPS, 6.0)["plant_consistent"]


def test_the_foot_leaves_and_arrives_without_a_pop():
    ankles, turns = captured_step()
    out, _, _ = pf.plant_foot(FOOT, ankles, turns, (0, 9), (0.0, 0.1, 0.0))
    speed = [pf.sub(out[(i + 1) % 40], out[i]) for i in range(40)]
    jumps = [pf.length(pf.sub(speed[i], speed[i - 1])) for i in range(40)]
    assert max(jumps) < 0.06  # metres per frame, frame to frame; a cut to the capture jumps 0.1 or more


def test_the_roll_holds_the_heel_then_the_ball_then_the_tip():
    for degrees, point in ((20, 0), (-20, 2), (-60, 2)):
        pitch = math.radians(degrees)
        offset, bend = FOOT.roll(pitch, 0.0)
        ankle = pf.add(FOOT.ball, offset)
        held = pf.sole(FOOT, ankle, pf.pitch_quat(pitch), bend)[point]
        assert held == pytest.approx((FOOT.heel, FOOT.ball, FOOT.tip)[point], abs=1e-9)
    offset, bend = FOOT.roll(0.0, 0.0)
    assert pf.add(FOOT.ball, offset) == pytest.approx(FOOT.ankle)
    assert bend == 0.0


def test_settle_flattens_noise_and_keeps_real_angles():
    assert pf.settle(math.radians(4)) == 0.0
    assert pf.settle(math.radians(-30)) == pytest.approx(math.radians(-30))
    steps = [pf.settle(math.radians(a / 10)) for a in range(0, 300)]
    assert all(0 <= b - a < math.radians(0.25) for a, b in zip(steps, steps[1:]))


def test_carry_over_meets_both_ends_with_their_speed():
    start, end = (0.0, 1.0, 0.0), (0.5, 0.0, 0.2)
    v0, v1 = (0.1, 0.0, 0.0), (0.0, -0.1, 0.0)

    def at(k):
        return pf.carry_over(start, v0, end, v1, k, 30)

    assert at(0) == pytest.approx(start)
    assert at(30) == pytest.approx(end)
    assert pf.mul(pf.sub(at(0.001), at(0)), 1000) == pytest.approx(v0, abs=1e-3)
    assert pf.mul(pf.sub(at(30), at(29.999)), 1000) == pytest.approx(v1, abs=1e-3)


def test_smooth_cover_never_dips_below_what_is_needed():
    need = [0.0] * 20 + [0.05] + [0.0] * 19
    cover = pf.smooth_cover(need, 3)
    assert all(c >= v - 1e-6 or v == 0.05 for c, v in zip(cover, need))
    assert cover[20] > 0.04


def test_a_hanging_foot_drops_its_toes_and_rises_without_a_flick():
    ankles, turns = captured_step()
    back = (0.0, 4.0 / FPS, 0.0)
    held = pf.plant_foot(FOOT, ankles, turns, (0, 12), back)
    ankle, turn, bend = pf.plant_foot(FOOT, ankles, turns, (0, 12), back, hang=math.radians(15))
    lower = [math.degrees(pf.pitch_yaw(a)[0] - pf.pitch_yaw(b)[0]) for a, b in zip(held[1], turn)]
    assert max(lower) == pytest.approx(15, abs=0.5)
    assert max(map(abs, lower[:13])) < 0.01, "the stance is left alone"
    assert abs(lower[-1]) < 0.01, "and so is the landing"
    low = [min(p[2] for p in pf.sole(FOOT, *pose)) for pose in zip(ankle, turn, bend)]
    assert min(low) > -0.001


def test_detect_stance_finds_a_stance_that_wraps_round_the_loop():
    n, back = 40, (0.0, 0.05, 0.0)
    points = []
    for i in range(n):
        k = (i + 5) % n  # the foot lands on frame 35
        z = 0.03 if k <= 15 else 0.2
        y = 0.05 * k if k <= 15 else 0.75 * (1 - (k - 15) / 25)
        points.append([(0.0, y, z)] * 3)
    first, last = pf.detect_stance(points, back)
    assert 35 <= first <= 36
    assert 48 <= last <= 50


def test_the_knee_keeps_its_side_and_the_bone_lengths():
    hip, ankle = (0.1, 0.0, 0.95), (0.1, 0.3, 0.12)
    knee = pf.solve_knee(hip, ankle, (0.1, -0.1, 0.5), (0.1, 0.0, 0.9), (0.1, 0.0, 0.1), 0.45, 0.46)
    assert pf.length(pf.sub(knee, hip)) == pytest.approx(0.45)
    assert pf.length(pf.sub(knee, ankle)) == pytest.approx(0.46)
    middle = pf.mul(pf.add(hip, ankle), 0.5)
    assert knee[1] < middle[1]  # still bends forward


def test_soft_reach_leaves_a_bent_leg_alone_and_never_locks_a_long_one():
    hip = (0.0, 0.0, 1.0)
    assert pf.soft_reach(hip, (0.0, 0.0, 0.2), 0.85, 0.9) == (0.0, 0.0, 0.2)
    assert pf.length(pf.sub(pf.soft_reach(hip, (0.0, 0.0, -0.5), 0.85, 0.9), hip)) <= 0.9


# --- the walk/run plant check -----------------------------------------------------------------
def step_cycle(speed, height=0.0, n=48, stance=21, dip=0.0):
    """Heel, ball and tip of a foot that slides back at `speed` in stance, `height` above the floor."""
    track = []
    for i in range(n + 1):
        k = i % n
        if k <= stance:
            y, z = speed / FPS * k, height - dip * math.sin(math.pi * k / stance)
        else:
            u = (k - stance) / (n - stance)
            y, z = speed / FPS * stance * (1 - u), height + 0.15 * math.sin(math.pi * u)
        track.append((0.1, y, z))
    return [[pf.add(p, (0.0, o, 0.0)) for p in track] for o in (0.05, -0.155, -0.245)]


def judge(track, speed, direction=0.0):
    return mm.moving_contacts(track, track, FPS, speed, direction, {"left": [[0.0, 21 / 48]]})


def test_a_clean_run_passes():
    assert judge(step_cycle(1.955), 1.955)["plant_consistent"]


def test_the_old_100style_hover_fails():
    # #73: run_jog_100style kept its soles 3-4 cm above the floor
    numbers = judge(step_cycle(1.955, height=0.035), 1.955)
    assert numbers["ground_share"] == 0.0
    assert numbers["max_stance_hover"] == pytest.approx(0.035, abs=1e-3)
    assert not numbers["plant_consistent"]


def test_the_old_sliding_jog_fails():
    # #83: the feet of the jog travelled back faster than the speed it was labelled with
    numbers = judge(step_cycle(4.9), 4.2)
    assert numbers["max_stance_slide"] > mm.FOOT_SLIDE
    assert not numbers["plant_consistent"]


def test_a_stance_may_slide_one_centimetre_and_no_more():
    """#89: FOOT_SLIDE is the limit that spec 0003's foot_slide_max quotes for walk and run."""
    stance = 21 / FPS  # seconds
    for slide, holds in ((0.9 * mm.FOOT_SLIDE, True), (1.1 * mm.FOOT_SLIDE, False)):
        numbers = judge(step_cycle(1.5 + slide / stance), 1.5)
        assert numbers["max_stance_slide"] == pytest.approx(slide, abs=1e-4)
        assert numbers["plant_consistent"] == holds
    spec = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "docs", "design", "specs",
                        "0003-combat-feel-targets.md")
    with open(spec, encoding="utf-8") as fh:
        row = next(line for line in fh if line.startswith("| `foot_slide_max` (walk and run)"))
    assert f"{mm.FOOT_SLIDE:g} m" in row and "PLACEHOLDER" not in row


def test_a_foot_through_the_floor_fails():
    assert not judge(step_cycle(1.955, dip=0.02), 1.955)["plant_consistent"]


def test_a_sideways_loop_is_judged_along_its_own_direction():
    forward = step_cycle(1.5)
    right = [[(p[1], p[0], p[2]) for p in track] for track in forward]  # ground passes to +X when going right
    assert judge(right, 1.5, 90)["plant_consistent"]
    assert not judge(right, 1.5, 0)["plant_consistent"]


# --- the shipped library ----------------------------------------------------------------------
@pytest.mark.parametrize("library", HEROES)
def test_every_shipped_loop_holds_its_feet(library):
    rows = check_locomotion.measure(library)
    assert {"walk", "run", "run_fast", "walk_back", "run_back", "run_back_left", "run_back_right", "run_left45",
            "run_right45", "strafe_walk_left", "strafe_walk_right"} <= set(rows)
    bad = {name: row["problems"] for name, row in rows.items() if not row["ok"]}
    assert not bad
    assert rows["run_fast"]["native_speed"] >= 5.0
    assert 6.0 <= rows["run_fast"]["pelvis_swing"] <= 8.0


def test_the_sluagh_hold_the_ground_too():
    rows = check_locomotion.measure(SLUAGH)
    assert set(rows) == {"sluagh_walk", "sluagh_chase", "sluagh_step_left", "sluagh_step_right"}
    assert not {name: row["problems"] for name, row in rows.items() if not row["ok"]}
    for name, row in rows.items():
        assert row["max_stance_slide"] < 0.01 and row["max_stance_hover"] < 0.01, name
        assert row["style"] == "sluagh", name  # so that no hero ever blends one in


def test_the_check_names_each_new_problem():
    fine = {"native_speed": 6.0, "plant_consistent": True, "knee": 0.98, "spike": 9.0, "clearance": 0.09, "skim": 0.05,
            "twist": 30.0, "pelvis_mean": 0.2, "right_lands": 0.5, "hand_back": -0.05, "hand_ahead": 0.38,
            "ankle": 30.0, "hand_aside": 0.18, "collarbone": 7.0}
    assert check_locomotion.problems(fine) == []
    for key, value in (("clearance", 0.05), ("skim", 0.01), ("twist", 105.0), ("pelvis_mean", -8.0),
                       ("right_lands", 0.34), ("hand_back", 0.05), ("hand_ahead", 0.2), ("hand_aside", 0.02),
                       ("collarbone", 24.0), ("ankle", 44.0)):
        assert len(check_locomotion.problems(dict(fine, **{key: value}))) == 1, key
    assert check_locomotion.problems(dict(fine, native_speed=1.0, clearance=0.05)) == []
    # a walk and a styled run may carry their arms quietly
    assert check_locomotion.problems(dict(fine, native_speed=1.0, hand_back=0.1, hand_ahead=0.2)) == []
    assert check_locomotion.problems(dict(fine, style="heavy", hand_back=0.1, hand_ahead=0.2)) == []


def test_swing_clearance_ignores_the_ends_of_the_swing():
    low = [0.0] * 11 + [0.01] + [0.03, 0.06, 0.1, 0.1, 0.09, 0.07, 0.03] + [0.01]
    middle, wide = check_locomotion.swing_clearance(low, 0.0, 0.5)
    assert (middle, wide) == (0.06, 0.03)


def test_swing_floor_starts_and_ends_on_the_ground():
    curve = [pf.swing_floor(k, 28, 0.09) for k in range(29)]
    assert curve[0] == curve[28] == 0.0
    assert max(curve) == pytest.approx(0.09)
    assert min(curve[7:20]) > 0.08


def test_warp_phase_puts_the_right_foot_half_way_and_never_runs_back():
    for right in (0.342, 0.625):
        assert pf.warp_phase(0.0, right) == 0.0
        assert pf.warp_phase(0.5, right) == pytest.approx(right)
        steps = [pf.warp_phase(i / 100, right) for i in range(101)]
        assert steps[-1] == pytest.approx(1.0)
        assert all(b > a for a, b in zip(steps, steps[1:]))


@pytest.mark.parametrize("library", HEROES)
def test_clips_json_matches_the_glb_and_carries_the_contract(library):
    doc, _ = glb_clips.read_glb(library)
    with open(os.path.splitext(library)[0] + ".clips.json") as fh:
        meta = json.load(fh)
    assert {a["name"] for a in doc["animations"]} == set(meta)
    for anim in doc["animations"]:
        times = [doc["accessors"][s["input"]] for s in anim["samplers"]]
        info = meta[anim["name"]]
        assert info["frames"] == max(t["count"] for t in times), anim["name"]
        assert (info["frames"] - 1) / info["fps"] == pytest.approx(max(t["max"][0] for t in times), abs=1e-3)
        events = {e["event"]: e["t"] for e in info["sound_events"]}
        if info["native_speed"]:
            assert events["foot:l"] == 0.0
            assert events["foot:r"] == pytest.approx(
                info["contacts"]["right"][0][0] * (info["frames"] - 1) / info["fps"], abs=0.009)
        assert (info.get("style") == "heavy") == anim["name"].endswith("_heavy")
    directions = {n: meta[n]["direction"] for n in ("run_left45", "run_right45", "run_back_left", "run_back_right")}
    assert directions == {"run_left45": 315, "run_right45": 45, "run_back_left": 225, "run_back_right": 135}


@pytest.mark.parametrize("library", HEROES)
def test_every_shipped_loop_starts_on_the_left_foot(library):
    with open(os.path.splitext(library)[0] + ".clips.json") as fh:
        meta = json.load(fh)
    for name, clip in meta.items():
        if clip["native_speed"]:
            assert clip["contacts"]["left"][0][0] == 0.0, name


def test_a_glb_clip_is_copied_key_for_key(tmp_path):
    source = glb_clips.read_glb(LIBRARY)
    doc, buffer = glb_clips.read_glb(LIBRARY)
    doc["animations"] = [a for a in doc["animations"] if a["name"] != "idle_sway"]
    glb_clips.copy_animation(source, (doc, buffer), "idle_sway", lambda bone, path: path == "rotation")
    glb_clips.write_glb(str(tmp_path / "copy.glb"), doc, buffer)
    copy = glb_clips.read_glb(str(tmp_path / "copy.glb"))

    def keys(pair, bone):
        clip = next(a for a in pair[0]["animations"] if a["name"] == "idle_sway")
        for channel in clip["channels"]:
            target = channel["target"]
            if pair[0]["nodes"][target["node"]]["name"] == bone and target["path"] == "rotation":
                return glb_clips.accessor_bytes(*pair, clip["samplers"][channel["sampler"]]["output"])
        return None

    assert keys(copy, "Spine") == keys(source, "Spine") is not None


def test_a_foot_plant_without_its_sound_marker_fails_the_loop():
    meta = {
        "contacts": {"left": [[0.0, 0.4]], "right": [[0.5, 0.9]]},
        "sound_events": [{"t": 0.0, "event": "foot:l"}, {"t": 0.3333, "event": "foot:r"}],
    }
    assert check_locomotion.silent_plants(meta, 40) == []
    late = dict(meta, sound_events=[{"t": 0.0, "event": "foot:l"}, {"t": 0.3667, "event": "foot:r"}])
    assert check_locomotion.silent_plants(late, 40) == ["right foot plants in silence at frame 20"]
    none = dict(meta, sound_events=[{"t": 0.0, "event": "cloth"}])
    assert len(check_locomotion.silent_plants(none, 40)) == 2
    # a plant on the loop's last frame is the marker at its start
    seam = dict(meta, contacts={"left": [[0.99, 1.4]], "right": [[0.5, 0.9]]})
    assert check_locomotion.silent_plants(seam, 40) == []
