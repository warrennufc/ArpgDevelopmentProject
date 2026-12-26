import json
import pathlib
import sys
import unittest

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "art"))
import half_joint_math as hj  # noqa: E402
import shoulder_math as sh  # noqa: E402

NEUTRAL = np.array([0.2, 0.7, 0.6]) / np.linalg.norm([0.2, 0.7, 0.6])


def random_turns(count, seed=4):
    q = np.random.default_rng(seed).normal(size=(count, 4))
    return q / np.linalg.norm(q, axis=1, keepdims=True)


def angle(a, b):
    return np.degrees(2.0 * np.arccos(min(1.0, abs(float(np.dot(a, b))))))


def along(q):
    w, x, y, z = q
    return np.array([2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)])


class ShoulderMathTest(unittest.TestCase):
    def test_rest_moves_nothing(self):
        for q in sh.helper_rotations([1.0, 0.0, 0.0, 0.0], NEUTRAL):
            self.assertLess(angle(q, [1.0, 0.0, 0.0, 0.0]), 1e-4)

    def test_swing_and_roll_put_the_arm_back_together(self):
        for q in random_turns(200):
            swing, roll = sh.swing_and_roll(q, NEUTRAL)
            self.assertLess(angle(hj.qmul(swing, hj.roll_y(roll)), q), 1e-4)

    def test_helpers_point_where_the_arm_points(self):
        for q in random_turns(200):
            _, unrolled, half_rolled = sh.helper_rotations(q, NEUTRAL)
            np.testing.assert_allclose(along(unrolled), along(q), atol=1e-6)
            np.testing.assert_allclose(along(half_rolled), along(q), atol=1e-6)

    def test_pure_roll_leaves_the_top_of_the_arm_still(self):
        half, unrolled, half_rolled = sh.helper_rotations(hj.roll_y(100.0), NEUTRAL)
        self.assertLess(angle(half, [1, 0, 0, 0]), 1e-4)
        self.assertLess(angle(unrolled, [1, 0, 0, 0]), 1e-4)
        self.assertAlmostEqual(angle(half_rolled, [1, 0, 0, 0]), 50.0, places=4)

    def test_no_jump_through_a_whole_turn_of_roll(self):
        rolls = np.linspace(-180.0, 180.0, 1441)
        halves = np.array([sh.half_roll(r) for r in rolls])
        self.assertAlmostEqual(halves[0], halves[-1], places=6)
        self.assertLess(np.abs(np.diff(halves)).max(), 2.5)  # 0.25 deg of roll a step
        for roll in (80.0, 163.0):  # 163 is the most any clip has: the arm must not be left with it alone
            self.assertAlmostEqual(sh.half_roll(roll), roll / 2.0)

    def test_split_keeps_the_weight_and_the_mean_turn(self):
        rng = np.random.default_rng(1)
        arm = rng.random(300) * 0.9
        chest = (1.0 - arm) * rng.random(300)
        place = rng.random(300) * 1.4 - 0.2
        c, half, unrolled, half_rolled, a = sh.split_arm(chest, arm, place)
        np.testing.assert_allclose(c + half + unrolled + half_rolled + a, chest + arm)
        np.testing.assert_allclose(half * 0.5 + unrolled + half_rolled + a, arm)
        self.assertGreaterEqual(min(x.min() for x in (c, half, unrolled, half_rolled, a)), 0.0)

    def test_split_leaves_pure_chest_and_the_elbow_end_alone(self):
        c, half, unrolled, half_rolled, a = sh.split_arm([1.0, 0.0], [0.0, 1.0], [0.1, 1.0])
        self.assertEqual([c[0], half[0], unrolled[0], half_rolled[0], a[0]], [1, 0, 0, 0, 0])
        self.assertEqual([c[1], half[1], unrolled[1], half_rolled[1], a[1]], [0, 0, 0, 0, 1])

    def test_limit_influences_has_no_jump_when_two_bones_trade_places(self):
        def row(t):
            return sh.limit_influences([[0.4, 0.3, 0.1, 0.1 + t, 0.1 - t]])[0]

        self.assertLess(np.abs(row(1e-6) - row(-1e-6)).max(), 1e-4)
        self.assertLessEqual((row(0.05) > 0).sum(), sh.MAX_INFLUENCES)
        self.assertAlmostEqual(row(0.05).sum(), 1.0)

    def test_smooth_evens_out_a_step_and_keeps_a_flat_field(self):
        edges = np.array([[i, i + 1] for i in range(9)])
        step = np.array([[0.0]] * 5 + [[1.0]] * 5)
        out = sh.smooth(step, edges)
        self.assertLess(np.abs(np.diff(out[:, 0])).max(), 0.35)
        np.testing.assert_allclose(sh.smooth(np.ones((10, 2)), edges), 1.0)

    def test_game_cases_are_up_to_date(self):
        """The game's JointHelpers is tested on the same cases (tests/unit/test_joint_helpers.gd)."""
        cases = json.loads((ROOT / "tests" / "data" / "shoulder_helper_cases.json").read_text())
        self.assertGreater(len(cases), 20)
        for case in cases:
            now = sh.helper_rotations(case["turn"], np.array(case["neutral"]))
            for q, kept in zip(now, case["helpers"]):
                self.assertLess(angle(q, kept), 0.1)


if __name__ == "__main__":
    unittest.main()
