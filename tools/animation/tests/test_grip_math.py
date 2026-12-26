"""Pure-maths tests for the grip fit, the re-grip and the elbow opening (no Blender)."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import grip_math as gm  # noqa: E402


def ring(centre, axis, radius, n=12):
    axis = np.asarray(axis, dtype=float) / np.linalg.norm(axis)
    u = np.cross(axis, [0.0, 0.0, 1.0] if abs(axis[2]) < 0.9 else [1.0, 0.0, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(axis, u)
    return [np.asarray(centre) + radius * (math.cos(a) * u + math.sin(a) * w) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]


def axe(axis, length=0.9, radius=0.016):
    """A haft with a one-sided head at the far end, like the bearded axe."""
    axis = np.asarray(axis, dtype=float) / np.linalg.norm(axis)
    side = np.cross(axis, [0.0, 0.0, 1.0])
    side /= np.linalg.norm(side)
    pts = []
    for t in np.linspace(0.0, length, 10):
        pts += ring(axis * t, axis, radius)
    for t in np.linspace(length - 0.16, length - 0.02, 6):  # the blade, all on one side
        for out in (0.05, 0.10, 0.16):
            pts += [axis * t + side * out + np.array([0.0, 0.0, z]) for z in (-0.004, 0.004)]
    return np.array(pts) + np.array([0.3, -0.2, 1.0])


def test_seat_back_keeps_a_thin_wand_near_the_fingers():
    assert gm.seat_back(0.016) == 0.022
    assert gm.seat_back(0.0125) == 0.022
    assert gm.seat_back(0.009) == 0.012


def test_pca_finds_a_rod():
    d = np.array([1.0, 2.0, -0.5]) / np.linalg.norm([1.0, 2.0, -0.5])
    pts = np.concatenate([ring(d * t, d, 0.01) for t in np.linspace(-0.4, 0.4, 9)])
    c, v, lam, trace = gm.pca(pts)
    assert np.allclose(c, 0.0, atol=1e-9)
    assert abs(v @ d) > 0.9999
    assert lam > 0.99 * trace  # nearly all the spread is along the rod


def test_haft_line_is_not_pulled_off_the_haft_by_a_one_sided_head():
    axis = np.array([0.2, 0.1, 1.0])
    axis /= np.linalg.norm(axis)
    pts = axe(axis)
    butt, line, r = gm.haft_line(pts)
    assert math.degrees(math.acos(min(1.0, line @ axis))) < 0.5  # points to the head, along the haft
    assert abs(r - 0.016) < 0.0015
    # the butt lies on the haft's centre line, at the butt end
    rel = butt - np.array([0.3, -0.2, 1.0])
    assert np.linalg.norm(rel - axis * (rel @ axis)) < 0.002
    assert abs(rel @ axis) < 0.03
    # the whole mesh's main axis is off the haft, which is why haft_line exists
    _, whole, _, _ = gm.pca(pts)
    assert math.degrees(math.acos(min(1.0, abs(whole @ axis)))) > 1.0


def knife():
    """Blade from t = 0 up, a wide guard at 0, a 10 cm handle below it."""
    d = np.array([0.0, 0.0, 1.0])
    pts = ring(d * 0.25, d, 0.004) + ring(d * 0.01, d, 0.012)  # blade
    pts += ring(d * 0.0, d, 0.035)  # guard
    pts += ring(d * -0.008, d, 0.013) + ring(d * -0.10, d, 0.013)  # handle: rings at its ends only
    return np.array(pts), d


def test_handle_span_reads_the_handle_between_guard_and_pommel():
    pts, d = knife()
    c = np.zeros(3)
    mid, r = gm.handle_span(pts, c, d, hand_t=-0.06)
    assert abs(mid - -0.05) < 1e-6
    assert abs(r - 0.013) < 1e-6
    # the same knife read from the other end: the axis reversed
    mid2, r2 = gm.handle_span(pts, c, -d, hand_t=0.06)
    assert abs(mid2 - 0.05) < 1e-6 and abs(r2 - 0.013) < 1e-6


def test_handle_span_refuses_a_weapon_without_a_guard_or_with_a_wrong_length_handle():
    d = np.array([0.0, 0.0, 1.0])
    rod = np.array(ring(d * 0.0, d, 0.012) + ring(d * 0.3, d, 0.012))
    assert gm.handle_span(rod, np.zeros(3), d, 0.0) is None  # no wide ring
    pts, _ = knife()
    pts[:, 2] = np.where(pts[:, 2] < -0.05, pts[:, 2] - 0.2, pts[:, 2])  # a 30 cm "handle"
    assert gm.handle_span(pts, np.zeros(3), d, -0.06) is None


def test_dist_to_shape_is_signed_distance_to_the_handle_skin():
    cyl = ("cyl", (0.0, 0.0, 0.0), (0.0, 0.0, 1.0), 0.02)
    assert abs(gm.dist_to_shape((0.05, 0.0, 3.0), cyl) - 0.03) < 1e-12
    assert abs(gm.dist_to_shape((0.0, 0.01, -1.0), cyl) - -0.01) < 1e-12
    ball = ("sphere", (1.0, 0.0, 0.0), 0.05)
    assert abs(gm.dist_to_shape((1.0, 0.2, 0.0), ball) - 0.15) < 1e-12
    assert gm.dist_to_shape((1.0, 0.0, 0.01), ball) < 0


def test_handle_diag_measures_from_the_knuckle_line():
    index, little = (0.04, 0.0, 0.0), (-0.04, 0.0, 0.0)
    assert gm.handle_diag((1.0, 0.0, 0.0), index, little) < 1e-6
    assert abs(gm.handle_diag((-1.0, 0.0, 0.0), index, little)) < 1e-6  # a handle has no direction
    a = math.radians(25)
    assert abs(gm.handle_diag((math.cos(a), math.sin(a), 0.0), index, little) - 25) < 1e-6
    assert abs(gm.handle_diag((0.0, 1.0, 0.0), index, little) - 90) < 1e-6


def test_grip_faults_fail_an_open_or_unwrapped_fist():
    assert gm.grip_faults(-1.2, 25.0) == []  # palm pressed on, handle at the wrap limit
    assert gm.grip_faults(gm.GRIP_LIMIT, gm.WRAP_MAX_DIAG + gm.DIAG_SLACK) == []
    assert len(gm.grip_faults(2.1, 10.0)) == 1 and "off the handle" in gm.grip_faults(2.1, 10.0)[0]
    # the hanging one-handed axe that the kit build shipped for a day: 83 degrees, not gripped
    assert len(gm.grip_faults(0.0, 83.0)) == 1 and "knuckle line" in gm.grip_faults(0.0, 83.0)[0]
    assert len(gm.grip_faults(5.0, 83.0)) == 2
    assert gm.grip_faults(0.0, 66.0, baton=True) == []  # the wand is held like a baton
    assert len(gm.grip_faults(3.0, 66.0, baton=True)) == 1


S, W = np.array([0.2, 0.0, 1.4]), np.array([0.25, -0.3, 1.0])
OUT = np.array([1.0, 0.0, 0.0])


def turned_elbow(e, limit):
    ang, axis = gm.turn_for(S, e, W, OUT, limit)
    v = e - S
    c, s = math.cos(ang), math.sin(ang)
    return S + v * c + np.cross(axis, v) * s + axis * (axis @ v) * (1 - c), ang


def test_turn_for_opens_the_elbow_outward_and_keeps_the_arm_lengths():
    e = np.array([0.15, 0.02, 1.12])  # tucked in toward the ribs
    e2, ang = turned_elbow(e, math.radians(20))
    assert abs(abs(ang) - math.radians(20)) < 1e-9
    assert gm.abduction(S, e2, OUT) > gm.abduction(S, e, OUT) + 5
    assert abs(np.linalg.norm(e2 - S) - np.linalg.norm(e - S)) < 1e-9
    assert abs(np.linalg.norm(e2 - W) - np.linalg.norm(e - W)) < 1e-9  # the hand has not moved


def test_turn_for_never_goes_past_straight_out():
    e = np.array([0.15, 0.02, 1.12])
    e_full, full = turned_elbow(e, math.radians(180))
    for limit in (200, 360):
        assert abs(turned_elbow(e, math.radians(limit))[1] - full) < 1e-9
    # at the full turn the elbow is as far out as this arm can put it
    for step in (-0.05, 0.05):
        v = e_full - S
        axis = (W - S) / np.linalg.norm(W - S)
        c, s = math.cos(step), math.sin(step)
        other = S + v * c + np.cross(axis, v) * s + axis * (axis @ v) * (1 - c)
        assert gm.abduction(S, other, OUT) < gm.abduction(S, e_full, OUT)


def test_turn_for_leaves_a_straight_arm_alone():
    mid = (S + W) / 2
    assert gm.turn_for(S, mid, W, OUT, 1.0)[0] == 0.0
    # and an arm reaching straight out to the side has no "outward" to turn to
    assert gm.turn_for(S, S + [0.25, 0.0, -0.05], S + [0.5, 0.0, 0.0], OUT, 1.0)[0] == 0.0


def test_abduction_is_the_lean_out_to_the_side():
    assert abs(gm.abduction((0, 0, 0), (0, 0, -1), (1, 0, 0))) < 1e-9
    assert abs(gm.abduction((0, 0, 0), (0, 1, 0), (1, 0, 0))) < 1e-9
    assert abs(gm.abduction((0, 0, 0), (1, 0, -1), (1, 0, 0)) - 45) < 1e-9
    assert abs(gm.abduction((0, 0, 0), (2, 0, 0), (1, 0, 0)) - 90) < 1e-9


def test_open_limit_takes_the_smallest_turn_that_reaches_the_target():
    mean = lambda deg: 10 + deg * 0.5  # noqa: E731
    assert gm.open_limit(mean, 10, 60) == 0  # already there
    assert gm.open_limit(mean, 16, 60) == 15  # 10 gives 15, short; 15 gives 17.5
    assert gm.open_limit(mean, 80, 60) == 60  # capped
