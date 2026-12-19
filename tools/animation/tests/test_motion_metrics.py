"""Unit tests for tools/animation/motion_metrics.py (plain Python, no Blender needed).

    python -m pytest tools/animation/tests
"""
import math
import os
import sys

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
