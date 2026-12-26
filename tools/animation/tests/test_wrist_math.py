import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import wrist_math as wm  # noqa: E402

S = np.array([0.0, 0.0, 1.4])
U, F = 0.27, 0.28


def test_elbow_keeps_both_bone_lengths_and_its_side():
    old = np.array([0.1, 0.05, 1.15])
    wrist = np.array([0.05, -0.30, 1.10])
    e, w = wm.elbow_for(S, old, wrist, U, F)
    assert np.allclose(w, wrist)
    assert math.isclose(np.linalg.norm(e - S), U, abs_tol=1e-9)
    assert math.isclose(np.linalg.norm(w - e), F, abs_tol=1e-9)
    axis = wm.unit(wrist - S)
    side = lambda p: (p - S) - axis * ((p - S) @ axis)  # noqa: E731
    assert side(e) @ side(old) > 0  # still bent the way it was


def test_elbow_swing_turns_about_the_shoulder_wrist_line():
    old = np.array([0.1, 0.05, 1.15])
    wrist = np.array([0.05, -0.30, 1.10])
    e0, _ = wm.elbow_for(S, old, wrist, U, F)
    e1, _ = wm.elbow_for(S, old, wrist, U, F, swing=30)
    axis = wm.unit(wrist - S)
    a, b = (wm.unit((p - S) - axis * ((p - S) @ axis)) for p in (e0, e1))
    assert math.isclose(math.degrees(math.acos(a @ b)), 30, abs_tol=1e-6)
    assert math.isclose(np.linalg.norm(e1 - S), U, abs_tol=1e-9)


def test_wrist_out_of_reach_is_pulled_in_along_the_same_line():
    far = S + np.array([0.0, -1.0, 0.0])
    e, w = wm.elbow_for(S, S + np.array([0.0, -0.2, -0.1]), far, U, F)
    assert math.isclose(np.linalg.norm(w - S), (U + F) * wm.STRETCH, abs_tol=1e-9)
    assert np.allclose(wm.unit(w - S), [0.0, -1.0, 0.0])
    assert math.isclose(np.linalg.norm(w - e), F, abs_tol=1e-6)


def test_bend_is_zero_in_line_and_reads_the_angle():
    elbow, wrist = np.array([0.0, 0.0, 0.0]), np.array([0.0, -0.28, 0.0])
    assert wm.bend([0.0, -1.0, 0.0], elbow, wrist) < 1e-4
    line = wm.rotation([1.0, 0.0, 0.0], 35) @ np.array([0.0, -1.0, 0.0])
    assert math.isclose(wm.bend(line, elbow, wrist), 35, abs_tol=1e-6)


def test_cheapest_only_moves_when_the_move_pays_for_itself():
    # a roll of 40 takes the bend from 30 to 0
    worst = lambda r, s: abs(30 - 0.75 * r) + 0 * s  # noqa: E731
    rolls, swings = range(-60, 61, 10), range(-30, 31, 10)
    assert wm.cheapest(rolls, swings, worst, 0.05, 0.25) == (40, 0)  # a second hand: roll is cheap
    assert wm.cheapest(rolls, swings, worst, 1.0, 0.25) == (0, 0)  # dearer than the bend it saves


def test_smooth_loop_spreads_a_seam_jump_and_keeps_a_steady_track():
    steady = [12.0] * 20
    assert np.allclose(wm.smooth_loop(steady), steady)
    jump = [0.0] * 10 + [12.0] * 10  # 12 degrees in one frame, and back at the seam
    out = wm.smooth_loop(jump)
    steps = np.abs(np.diff(out + out[:1]))
    assert steps.max() < 5.0
    assert math.isclose(np.mean(out), np.mean(jump), abs_tol=1e-6)


def test_smooth_loop_unwraps_across_180():
    track = [178.0, 179.0, -179.0, -178.0, -179.0, 179.0]
    out = np.array(wm.smooth_loop(track))
    assert np.ptp(out) < 4.0  # no 358 degree swing


def test_angle_about_is_signed():
    z = [0.0, 0.0, 1.0]
    assert math.isclose(wm.angle_about(z, [1, 0, 0], [0, 1, 0.5]), 90, abs_tol=1e-6)
    assert math.isclose(wm.angle_about(z, [1, 0, 0], [0, -1, 0]), -90, abs_tol=1e-6)


def test_forearm_share_has_no_threshold():
    # half_joints.py's own sharing starts at 60 degrees and jumps 12 there; this must not
    rolls = [wm.forearm_share(r) for r in range(-170, 171)]
    assert max(abs(b - a) for a, b in zip(rolls, rolls[1:])) <= 0.5 + 1e-9
    assert wm.forearm_share(0.0) == 0.0
    assert wm.forearm_share(80.0) == 40.0
    assert wm.forearm_share(440.0) == 40.0
