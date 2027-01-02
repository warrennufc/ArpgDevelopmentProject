"""joint_metrics.py on a made-up arm and a cylinder, where every answer is known."""
import math
import os
import sys

import numpy as np
import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import grip_math as gm  # noqa: E402
import joint_metrics as jm  # noqa: E402
import wrist_math as wm  # noqa: E402

SIDES = ("Left", "Right")
MIRROR = np.diag([-1.0, 1.0, 1.0])


def bone_turn(length, front):
    """A bone's turn: its own Y along `length`, its Z as near `front` as that allows."""
    y = jm.unit(np.asarray(length, float))
    z = jm.unit(front - y * float(np.asarray(front, float) @ y))
    return np.column_stack([np.cross(y, z), y, z])


class Arm:
    """An arm hanging down beside a body that faces +Z (Y up, left is +X), palm toward the thigh.

    The hand bone leans 10 degrees off the forearm, as on our hero, so that a tool which takes the bone
    for the forearm's line reads 10 degrees too many. A right arm is the left one mirrored.
    """

    def __init__(self, side):
        flip = np.eye(3) if side == "Left" else MIRROR
        self.side = side
        self.elbow, self.wrist = flip @ [0.2, 1.2, 0.0], flip @ [0.2, 0.92, 0.0]
        self.palm = flip @ [-1.0, 0.0, 0.0]
        self.index = np.array([0.0, 0.0, 1.0])
        self.knuckles = [flip @ [0.2, 0.83, z] for z in (0.03, 0.01, -0.01, -0.03)]
        lean = math.radians(10)
        self.fore = bone_turn([0.0, -1.0, 0.0], self.index)
        self.hand = bone_turn(flip @ [math.sin(lean), -math.cos(lean), 0.0], self.index)
        self.rest = jm.rest_hand(side, self.elbow, self.fore, self.wrist, self.hand, self.knuckles)

    def bent(self, axis, deg):
        """(elbow, forearm, wrist, hand) with the hand turned about the wrist."""
        return self.elbow, self.fore, self.wrist, wm.rotation(axis, deg) @ self.hand

    def toward(self, direction, deg):
        """The same, with the fingers swung `deg` degrees toward a direction square to the forearm."""
        return self.bent(np.cross([0.0, -1.0, 0.0], direction), deg)


@pytest.mark.parametrize("side", SIDES)
def test_a_hand_at_rest_reads_zero(side):
    arm = Arm(side)
    assert jm.wrist_angles(arm.rest, *arm.bent([1.0, 0.0, 0.0], 0)) == pytest.approx((0, 0, 0), abs=1e-9)
    line = arm.hand @ arm.rest.line
    assert jm.wrist_bend(line, arm.elbow, arm.wrist) == pytest.approx(0, abs=1e-9)


@pytest.mark.parametrize("side", SIDES)
def test_flexion_is_toward_the_palm_and_deviation_toward_the_index_finger(side):
    arm = Arm(side)
    for deg in (-60, -12, 12, 60, 100):  # the same signs on both hands
        flexion, deviation, _ = jm.wrist_angles(arm.rest, *arm.toward(arm.palm, deg))
        assert (flexion, deviation) == pytest.approx((-deg, 0), abs=1e-6)
        flexion, deviation, _ = jm.wrist_angles(arm.rest, *arm.toward(arm.index, deg))
        assert (flexion, deviation) == pytest.approx((0, -deg), abs=1e-6)


@pytest.mark.parametrize("side", SIDES)
def test_the_two_parts_never_add_up_to_more_than_the_bend(side):
    arm = Arm(side)
    way = -math.cos(math.radians(5)) * arm.palm - math.sin(math.radians(5)) * arm.index
    pose = arm.toward(way, 85)
    flexion, deviation, _ = jm.wrist_angles(arm.rest, *pose)
    assert math.hypot(flexion, deviation) == pytest.approx(85, abs=1e-6)
    assert jm.wrist_bend(pose[3] @ arm.rest.line, pose[0], pose[2]) == pytest.approx(85, abs=1e-6)
    # read from the side, this nearly straight bend would show 45 degrees of deviation
    assert deviation == pytest.approx(85 * math.sin(math.radians(5)), abs=1e-6)


def test_twist_is_the_hand_bones_roll_and_bends_nothing():
    signs = []
    for side in SIDES:
        arm = Arm(side)
        flexion, deviation, twist = jm.wrist_angles(arm.rest, *arm.bent(arm.hand[:, 1], 70))
        assert abs(twist) == pytest.approx(70, abs=1e-6)
        signs.append(twist)
        # round the forearm itself: the wrist stays straight, whatever the hand bone's own lean
        flexion, deviation, _ = jm.wrist_angles(arm.rest, *arm.bent(arm.fore[:, 1], 70))
        assert (flexion, deviation) == pytest.approx((0, 0), abs=1e-6)
    assert signs[0] == pytest.approx(signs[1])  # the same turn about the bone is the same roll
    left, right = (Arm(s) for s in SIDES)
    turn = wm.rotation(left.hand[:, 1], 40)
    a = jm.wrist_angles(left.rest, left.elbow, left.fore, left.wrist, turn @ left.hand)[2]
    b = jm.wrist_angles(right.rest, right.elbow, right.fore, right.wrist, MIRROR @ turn @ MIRROR @ right.hand)[2]
    assert a == pytest.approx(-b)  # and the mirrored pose the opposite one


def test_the_arm_may_be_anywhere():
    arm, turn, shift = Arm("Left"), wm.rotation([0.3, 0.5, -0.8], 130), np.array([1.0, -2.0, 0.5])
    elbow, fore, wrist, hand = arm.toward(arm.palm + 0.3 * arm.index, 33)
    here = jm.wrist_angles(arm.rest, elbow, fore, wrist, hand)
    there = jm.wrist_angles(arm.rest, turn @ elbow + shift, turn @ fore, turn @ wrist + shift, turn @ hand)
    assert there == pytest.approx(here)
    assert jm.palm_point(arm.rest, turn @ wrist + shift, turn @ hand) == pytest.approx(
        turn @ jm.palm_point(arm.rest, wrist, hand) + shift)


@pytest.mark.parametrize("deg", (-179.0, -90.0, -1.0, 0.0, 45.0, 120.0, 179.0))
def test_bone_roll_ignores_the_bend(deg):
    bend, roll = wm.rotation([1.0, 0.0, 0.0], 50), wm.rotation([0.0, 1.0, 0.0], deg)
    assert jm.bone_roll(*jm.quaternion(bend @ roll)) == pytest.approx(deg, abs=1e-6)
    assert jm.bone_roll(*-jm.quaternion(roll)) == pytest.approx(deg, abs=1e-6)  # q and -q are one turn
    assert jm.bone_roll(*jm.quaternion(bend)) == pytest.approx(0, abs=1e-9)
    assert jm.turn_from_rest(roll, bend @ roll) == pytest.approx(50)


@pytest.mark.parametrize("side", SIDES)
def test_the_palm_point_is_on_the_palms_own_side(side):
    arm = Arm(side)
    assert jm.palm_normal(side, arm.wrist, arm.knuckles) == pytest.approx(arm.palm)
    middle = np.mean(arm.knuckles, axis=0)
    want = middle + 0.024 * arm.palm + [0.0, 0.022, 0.0]  # out of the palm, and up toward the wrist
    assert jm.palm_point(arm.rest, arm.wrist, arm.hand) == pytest.approx(want)
    assert jm.palm_centre(arm.wrist, arm.knuckles[1]) == pytest.approx((arm.wrist + arm.knuckles[1]) / 2)


def cylinder(centre, axis, radius, length, sides=256):
    """Triangles of a cylinder with flat ends."""
    turn = bone_turn(axis, [0.1, 0.2, 0.97])
    ring = [np.array([radius * math.cos(a), 0.0, radius * math.sin(a)]) for a in np.arange(sides) * math.tau / sides]
    up = np.array([0.0, length / 2, 0.0])
    out = []
    for p, q in zip(ring, ring[1:] + ring[:1]):
        out += [(p - up, q - up, p + up), (q - up, q + up, p + up), (p + up, q + up, up), (p - up, -up, q - up)]
    return np.array(out) @ turn.T + centre


@pytest.mark.parametrize("side", SIDES)
@pytest.mark.parametrize("gap", (0.0, 0.005, 0.02, 0.031, 0.5))
def test_the_gap_to_a_cylinder_is_known(side, gap):
    """A haft of 1.7 cm radius lies across the palm, `gap` off its skin."""
    arm = Arm(side)
    palm = jm.palm_point(arm.rest, arm.wrist, arm.hand)
    centre = palm + arm.palm * (0.017 + gap) + 0.2 * arm.index
    haft = cylinder(centre, arm.index, 0.017, 1.2)
    assert jm.surface_gap(palm, haft) == pytest.approx(gap, abs=2e-6)
    assert gm.dist_to_shape(palm, ("cyl", centre, arm.index, 0.017)) == pytest.approx(gap, abs=1e-9)


def test_the_gap_past_the_end_of_a_haft_and_over_a_long_triangle():
    haft = cylinder(np.zeros(3), np.array([0.0, 1.0, 0.0]), 0.02, 1.0)
    assert jm.surface_gap([0.0, 0.6, 0.0], haft) == pytest.approx(0.1)
    assert jm.surface_gap([0.05, 0.54, 0.0], haft) == pytest.approx(0.05, abs=1e-5)  # to the rim: 3 cm out, 4 cm up
    assert jm.surface_gap([0.05, 0.1, 0.0], haft) == pytest.approx(0.03, abs=1e-5)  # 40 cm from any vertex
    one = [[[0.0, 0.0, 0.0], [4.0, 0.0, 0.0], [0.0, 4.0, 0.0]]]
    for point, gap in (([1.0, 1.0, 2.0], 2), ([1.0, -3.0, 0.0], 3), ([-2.0, 1.0, 0.0], 2), ([4.0, 4.0, 1.0], 3),
                       ([-3.0, -4.0, 0.0], 5)):  # over it, past each of its sides, past a corner
        assert jm.surface_gap(point, one) == pytest.approx(gap)
    flat = [[[0.0, 0.0, 0.0]] * 3, [[1.0, 0.0, 0.0], [2.0, 0.0, 0.0], [3.0, 0.0, 0.0]]]
    assert jm.surface_gap([0.0, 3.0, 4.0], flat) == pytest.approx(5)  # triangles of no size still count


def test_the_limits_are_design_s():
    """Spec 0004 section 5b for hands and collarbones, docs/animation/joint-limits.md for the rest. They are
    raised or lowered there first."""
    assert {k: v for k, v in jm.LIMITS.items() if k != "_doc"} == {
        "hold_wrist_deg": 10.0, "strike_wrist_deg": 70.0, "grip_gap_cm": 2.0, "raised_hand_collarbone_deg": 5.0,
        "palm_depth_m": 0.024, "palm_back_m": 0.022,
        "knee_back_deg": 0.0, "knee_fold_deg": 150.0, "knee_side_deg": 15.0,
        "ankle_up_deg": 39.0, "ankle_up_falling_deg": 44.0, "ankle_down_deg": 60.0,
        "ankle_in_deg": 35.0, "ankle_out_deg": 25.0,
        "elbow_back_deg": 5.0, "elbow_fold_deg": 150.0, "elbow_side_deg": 20.0, "forearm_roll_deg": 90.0}
