"""Unit tests for tools/animation/motion_metrics.py (plain Python, no Blender needed).

    python -m pytest tools/animation/tests
"""
import math
import os
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import motion_metrics as mm  # noqa: E402

FPS = 60


def _stride(frames, period, speed, planted_drop=0.1):
    """Synthetic in-place two-leg cycle: each foot is planted half the cycle and slides back at `speed`."""
    left, right = [], []
    step = speed / FPS
    half = period // 2
    for i in range(frames + 1):
        for track, phase in ((left, 0), (right, half)):
            t = (i + phase) % period
            if t < half:  # planted: on the floor, sliding back
                y = step * (half / 2 - t)
                z = 0.0
            else:  # swinging: lifted, moving forward
                y = step * (t - half - half / 2)
                z = planted_drop * math.sin(math.pi * (t - half) / half)
            track.append((0.1 if track is left else -0.1, y, z))
    return left, right


def test_best_cycle_finds_the_true_period():
    period = 40
    feats = [[(math.sin(2 * math.pi * i / period), math.cos(2 * math.pi * i / period), 0.0)] for i in range(200)]
    err, _start, found = mm.best_cycle(feats, 30, 56)
    assert found == period
    assert err < 1e-9


def test_best_cycle_returns_none_when_window_is_too_short():
    assert mm.best_cycle([[(0.0, 0.0, 0.0)]] * 20, 30, 56) is None


def test_close_loop_makes_ends_meet_and_keeps_the_start():
    values = [0.0, 1.0, 2.0, 3.0, 4.0]
    out = mm.close_loop_values(values)
    assert out[0] == values[0]
    assert abs(out[-1] - out[0]) < 1e-12
    assert len(out) == len(values)


def test_close_loop_leaves_a_closed_curve_alone():
    values = [1.0, 2.0, 0.5, 1.0]
    assert mm.close_loop_values(values) == values


def test_continuous_quats_flips_only_the_far_hemisphere():
    q = (0.0, 0.0, 0.0, 1.0)
    neg = tuple(-c for c in q)
    out = mm.continuous_quats([q, neg, q, neg])
    assert out == [q, q, q, q]
    near = (0.1, 0.0, 0.0, 0.995)
    assert mm.continuous_quats([q, near]) == [q, near]


def test_travel_speed_ignores_vertical_bob():
    assert mm.travel_speed((0, 0, 1.0), (0, -1.9, 0.9), 60, FPS) == 1.9


def test_inplace_speed_reads_the_planted_foot():
    left, right = _stride(80, 40, speed=1.9)
    speed, planted = mm.inplace_speed(left, right, FPS)
    assert abs(speed - 1.9) < 0.01
    assert planted >= 70


def test_inplace_speed_of_an_idle_is_zero():
    still = [(0.1, 0.0, 0.0)] * 30
    speed, planted = mm.inplace_speed(still, [(-0.1, 0.0, 0.0)] * 30, FPS)
    assert speed == 0.0
    assert planted == 58


def test_inplace_speed_ignores_a_swinging_foot():
    left, right = _stride(80, 40, speed=1.2, planted_drop=0.3)
    lifted = [(x, y, z + 0.5) for x, y, z in right]  # right foot never touches the floor
    speed, _ = mm.inplace_speed(left, lifted, FPS)
    assert abs(speed - 1.2) < 0.01


def test_inplace_speed_of_feet_that_never_land_is_none():
    left, right = _stride(80, 40, speed=6.0)
    left = [(x, y, z + 0.4) for x, y, z in left]
    right = [(x, y, z + 0.4) for x, y, z in right]
    assert mm.inplace_speed(left, right, FPS) == (None, 0)
    assert not mm.plant_consistent(None, 0, 160, None)


def test_a_hovering_clip_counts_as_unplanted():
    # two constant tracks 20 cm off the ground used to read as 58 planted frames
    left = [(0.1, -0.03 * i, 0.2) for i in range(30)]
    right = [(-0.1, -0.03 * i, 0.2) for i in range(30)]
    assert mm.inplace_speed(left, right, FPS) == (None, 0)


def test_floor_can_be_the_rest_toe_height():
    left, right = _stride(80, 40, speed=1.9)
    raised = [[(x, y, z + 0.05) for x, y, z in t] for t in (left, right)]
    speed, _ = mm.inplace_speed(*raised, FPS, floor=0.05)
    assert abs(speed - 1.9) < 0.01


def test_contact_slide_speed_matches_a_clean_stride():
    left, right = _stride(80, 40, speed=1.9)
    assert abs(mm.contact_slide_speed(left, right, FPS) - 1.9) < 0.05


def test_a_clean_stride_is_plant_consistent():
    left, right = _stride(80, 40, speed=1.9)
    speed, planted = mm.inplace_speed(left, right, FPS)
    stride = mm.contact_slide_speed(left, right, FPS)
    assert mm.plant_consistent(speed, planted, 160, stride)


def test_jittering_feet_are_not_plant_consistent():
    # planted the whole time but shaking 10 cm back and forth: big frame slides, no real stride
    left = [(0.1, 0.05 * (-1) ** i, 0.0) for i in range(81)]
    right = [(-0.1, -0.05 * (-1) ** i, 0.0) for i in range(81)]
    speed, planted = mm.inplace_speed(left, right, FPS)
    stride = mm.contact_slide_speed(left, right, FPS)
    assert speed > 5.0
    assert not mm.plant_consistent(speed, planted, 160, stride)


def test_too_few_planted_frames_is_not_plant_consistent():
    assert not mm.plant_consistent(2.0, 20, 160, 2.0)


def test_an_idle_is_plant_consistent():
    still = [(0.1, 0.0, 0.0)] * 30
    other = [(-0.1, 0.0, 0.0)] * 30
    speed, planted = mm.inplace_speed(still, other, FPS)
    assert mm.plant_consistent(speed, planted, 58, mm.contact_slide_speed(still, other, FPS))


def test_a_noisy_mocap_idle_is_plant_consistent():
    # QA case: two planted feet with +-0.5 mm capture noise, 61 frames at 30 fps
    def noisy(x, seed):
        return [(x + 0.0005 * math.sin(i * 2.3 + seed), 0.0005 * math.cos(i * 1.7 + seed), 0.0) for i in range(61)]

    left, right = noisy(0.1, 0.0), noisy(-0.1, 1.0)
    speed, planted = mm.inplace_speed(left, right, 30)
    assert 0.0 < speed < mm.IDLE_SPEED
    assert mm.plant_consistent(speed, planted, 120, mm.contact_slide_speed(left, right, 30))


def test_an_idle_whose_planted_foot_jumps_is_not_plant_consistent():
    # QA case: left foot planted all 61 frames at 30 fps but jumping 6 cm every 10 frames, right foot still.
    # The frame median stays 0, so only the whole-stance slide shows the pops.
    left = [(0.1, 0.06 * (i // 10), 0.0) for i in range(61)]
    right = [(-0.1, 0.0, 0.0)] * 61
    speed, planted = mm.inplace_speed(left, right, 30)
    stride = mm.contact_slide_speed(left, right, 30, loop=True)
    assert speed < mm.IDLE_SPEED
    assert stride >= mm.IDLE_SPEED
    assert not mm.plant_consistent(speed, planted, 120, stride)


def test_a_single_pop_in_a_long_idle_is_not_plant_consistent():
    # QA case: 4 s idle at 30 fps, left foot jumps 3 cm once halfway; the averages stay under the idle floor.
    left = [(0.1, 0.03 if i >= 60 else 0.0, 0.0) for i in range(121)]
    right = [(-0.1, 0.0, 0.0)] * 121
    speed, planted = mm.inplace_speed(left, right, 30)
    stride = mm.contact_slide_speed(left, right, 30, loop=True)
    jump = mm.max_planted_jump(left, right, 30)
    assert speed < mm.IDLE_SPEED and stride < mm.IDLE_SPEED
    assert jump == pytest.approx(0.03)
    assert not mm.plant_consistent(speed, planted, 240, stride, max_jump=jump)


def test_a_pop_spread_over_frames_at_60_fps_is_still_caught():
    # the same 3 cm jump over 4 frames at 60 fps (under 1 cm per frame) is still one pop inside 0.1 s
    left = [(0.1, min(max(i - 120, 0), 4) * 0.0075, 0.0) for i in range(241)]
    right = [(-0.1, 0.0, 0.0)] * 241
    assert mm.max_planted_jump(left, right, 60) == pytest.approx(0.03)


def test_capture_noise_is_not_a_pop():
    left = [(0.1 + 0.0005 * math.sin(i * 2.3), 0.0005 * math.cos(i * 1.7), 0.0) for i in range(121)]
    right = [(-0.1, 0.0, 0.0)] * 121
    jump = mm.max_planted_jump(left, right, 30)
    assert jump < mm.POP_DISTANCE
    speed, planted = mm.inplace_speed(left, right, 30)
    assert mm.plant_consistent(speed, planted, 240, mm.contact_slide_speed(left, right, 30, loop=True), max_jump=jump)


def test_a_lifted_foot_moving_is_not_a_pop():
    # a foot that leaves the ground and lands 20 cm away is a step, not a planted jump
    left = [(0.1, 0.0, 0.0)] * 30 + [(0.1, 0.1, 0.1)] + [(0.1, 0.2, 0.0)] * 30
    right = [(-0.1, 0.0, 0.0)] * 61
    assert mm.max_planted_jump(left, right, 30) == 0.0


def test_a_slow_shuffle_above_the_idle_floor_still_needs_a_real_stride():
    assert not mm.plant_consistent(0.3, 100, 160, None)


def test_a_stance_across_the_loop_seam_counts_once():
    # left foot planted on frames 0-9 and 30-39 of a 40-frame loop (one stance cut by the seam);
    # without loop handling both halves fall under min_run once their ends are trimmed
    period, step = 40, 1.0 / FPS
    left = []
    for i in range(period + 1):
        t = (i + 10) % period
        if t < 20:
            left.append((0.1, step * (10 - t), 0.0))
        else:
            left.append((0.1, step * (t - 30), 0.1))
    right = [(-0.1, 0.0, 0.2)] * (period + 1)  # never lands
    assert mm.contact_slide_speed(left, right, FPS, min_run=8) is None
    assert abs(mm.contact_slide_speed(left, right, FPS, min_run=8, loop=True) - 1.0) < 0.01


def test_loop_handling_leaves_an_idle_alone():
    still = [(0.1, 0.0, 0.0)] * 30
    other = [(-0.1, 0.0, 0.0)] * 30
    assert mm.contact_slide_speed(still, other, FPS, loop=True) == 0.0


def test_idle_sway_loops_seamlessly():
    for t in (0.0, 0.37, 4.2):
        assert mm.idle_sway(t) == pytest.approx(mm.idle_sway(t + 10.0))
    dt = 1e-4
    v0 = (mm.idle_sway(dt) - mm.idle_sway(-dt)) / (2 * dt)
    v1 = (mm.idle_sway(10.0 + dt) - mm.idle_sway(10.0 - dt)) / (2 * dt)
    assert v0 == pytest.approx(v1)


def test_idle_sway_stays_within_its_amplitude_and_moves_slowly():
    xs = [mm.idle_sway(i / 60) for i in range(600)]
    assert max(abs(x) for x in xs) == pytest.approx(0.035, rel=1e-3)
    speeds = [abs(b - a) * 60 for a, b in zip(xs, xs[1:])]
    assert max(speeds) < 0.08  # a drift, never a visible step
    assert max(xs) > 0.03 and min(xs) < -0.03  # really goes both forward and back


def test_idle_sway_is_not_a_plain_sine():
    # a pure sine leans exactly as far forward as back, every time; a person doesn't
    xs = [mm.idle_sway(i / 60) for i in range(600)]
    peaks = [abs(xs[i]) for i in range(1, 599) if (xs[i] - xs[i - 1]) * (xs[i + 1] - xs[i]) < 0]
    assert len(peaks) == 4  # two leans each way per 10 s loop
    assert max(peaks) - min(peaks) > 0.01  # and each one a different size


def test_a_planted_toe_that_rises_inside_the_contact_band_is_a_pop():
    # QA case on #72: the toe jumps 2.5 cm straight up but stays inside the 3 cm band, so it still counts as planted
    left = [(0.1, 0.0, 0.025 if i >= 60 else 0.0) for i in range(121)]
    right = [(-0.1, 0.0, 0.0)] * 121
    jump = mm.max_planted_jump(left, right, 30)
    assert jump == pytest.approx(0.025)
    speed, planted = mm.inplace_speed(left, right, 30)
    stride = mm.contact_slide_speed(left, right, 30, loop=True)
    assert not mm.plant_consistent(speed, planted, 240, stride, max_jump=jump)


@pytest.mark.parametrize("seconds", [0.3, 0.4, 1.0])
def test_a_slow_creep_in_an_idle_is_not_plant_consistent(seconds):
    # QA case on #72: 3 cm spread over 0.4 s stays under POP_DISTANCE in every 0.1 s window, yet it shows
    frames = round(seconds * 30)
    left = [(0.1, 0.03 * min(max(i - 60, 0), frames) / frames, 0.0) for i in range(181)]
    right = [(-0.1, 0.0, 0.0)] * 181
    speed, planted = mm.inplace_speed(left, right, 30)
    stride = mm.contact_slide_speed(left, right, 30, loop=True)
    jump = mm.max_planted_jump(left, right, 30)
    drift = mm.max_planted_drift(left, right)
    assert speed < mm.IDLE_SPEED and stride < mm.IDLE_SPEED
    assert drift == pytest.approx(0.03)
    assert not mm.plant_consistent(speed, planted, 360, stride, max_jump=jump, max_drift=drift)


def test_capture_noise_does_not_drift():
    left = [(0.1 + 0.0005 * math.sin(i * 2.3), 0.0005 * math.cos(i * 1.7), 0.0004 * math.sin(i)) for i in range(301)]
    right = [(-0.1, 0.0, 0.0)] * 301
    drift = mm.max_planted_drift(left, right)
    assert drift < mm.DRIFT_DISTANCE
    speed, planted = mm.inplace_speed(left, right, 30)
    stride = mm.contact_slide_speed(left, right, 30, loop=True)
    jump = mm.max_planted_jump(left, right, 30)
    assert mm.plant_consistent(speed, planted, 600, stride, max_jump=jump, max_drift=drift)


def test_a_pop_at_the_loop_seam_is_caught():
    # an idle loop whose planted foot ends 3 cm from where it starts pops every time the loop wraps;
    # the last sample repeats the first, as in every exported loop
    left = [(0.1, 0.03 * min(i, 89) / 89, 0.0) for i in range(90)] + [(0.1, 0.0, 0.0)]
    right = [(-0.1, 0.0, 0.0)] * 91
    assert mm.max_planted_jump(left[:-1], right[:-1], 30) < mm.POP_DISTANCE
    assert mm.max_planted_jump(left, right, 30, loop=True) == pytest.approx(0.03)


def test_a_stance_across_the_seam_is_one_stance():
    # the foot is planted at both ends of the loop and lifted in the middle; across the seam it holds still
    planted = [(0.1, 0.0, 0.0)] * 20
    left = planted + [(0.1, 0.1, 0.1)] * 21 + planted
    right = [(-0.1, 0.0, 0.0)] * 61
    assert mm.max_planted_jump(left, right, 30, loop=True) == 0.0
    assert mm.max_planted_drift(left, right, loop=True) == 0.0


def _stand(n, left_x=0.1, right_x=-0.1):
    return [(left_x, 0.0, 0.0)] * n, [(right_x, 0.0, 0.0)] * n


def test_loop_contacts_still_stance_is_consistent():
    lt, rt = _stand(61)
    speed, c = mm.loop_contacts(lt, rt, 60)
    assert speed == 0.0
    assert c["planted_foot_frames"] == 120
    assert c["max_planted_jump"] == 0.0 and c["max_planted_drift"] == 0.0
    assert c["plant_consistent"] is True


def test_loop_contacts_matches_the_separate_checks_on_a_popping_idle():
    lt, rt = _stand(61)
    lt = lt[:30] + [(0.13, 0.0, 0.0)] * 31  # a 3 cm pop half way through
    speed, c = mm.loop_contacts(lt, rt, 60)
    assert c["max_planted_jump"] == round(mm.max_planted_jump(lt, rt, 60, loop=True), 4)
    assert c["max_planted_drift"] == round(mm.max_planted_drift(lt, rt, loop=True), 4)
    assert c["plant_consistent"] is False


def test_loop_contacts_feet_off_the_ground_have_no_speed():
    lt = [(0.1, 0.0, 0.2)] * 31
    rt = [(-0.1, 0.0, 0.2)] * 31
    speed, c = mm.loop_contacts(lt, rt, 60)
    assert speed is None
    assert c["planted_foot_frames"] == 0
    assert c["plant_consistent"] is False
