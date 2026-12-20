import math
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import half_joint_math as hj  # noqa: E402


class HalfJointMathTest(unittest.TestCase):
    def test_half_rotation_halves_the_angle(self):
        for deg in (30.0, 120.0, 178.0):
            a = math.radians(deg)
            w, x, y, z = hj.half_rotation(math.cos(a / 2), 0.0, math.sin(a / 2), 0.0)
            self.assertAlmostEqual(math.degrees(2 * math.acos(w)), deg / 2, places=6)
            self.assertAlmostEqual(x, 0.0)
            self.assertGreater(y, 0.0)

    def test_half_rotation_takes_short_way(self):
        a = math.radians(100)
        h1 = hj.half_rotation(math.cos(a / 2), math.sin(a / 2), 0.0, 0.0)
        h2 = hj.half_rotation(-math.cos(a / 2), -math.sin(a / 2), 0.0, 0.0)
        self.assertTrue(np.allclose(h1, h2))

    def test_identity_stays_identity(self):
        self.assertTrue(np.allclose(hj.half_rotation(1, 0, 0, 0), (1, 0, 0, 0)))

    def test_split_keeps_total_weight(self):
        wp, wc, wh = hj.split_weights([0.5, 0.2, 0.0], [0.5, 0.8, 1.0], [0.0, 0.03, 0.2], 0.08)
        self.assertTrue(np.allclose(wp + wc + wh, [1.0, 1.0, 1.0]))
        self.assertAlmostEqual(wh[0], hj.SHARE)
        self.assertAlmostEqual(wh[2], 0.0)  # outside the reach

    def test_share_falls_off_with_distance(self):
        s = hj.helper_share([0.0, 0.02, 0.04, 0.06, 0.08], 0.08)
        self.assertTrue(all(a > b for a, b in zip(s[:-1], s[1:])))
        self.assertEqual(s[-1], 0.0)

    def test_reach_is_capped(self):
        self.assertAlmostEqual(hj.reach(0.30, 0.27), hj.REACH_CAP)
        self.assertAlmostEqual(hj.reach(0.30, 0.10), 0.06)

    def test_helpers_cover_both_sides(self):
        self.assertEqual(len(hj.HELPERS), 6)
        self.assertEqual(hj.HELPERS["RightElbowHalf"], ("RightUpperArm", "RightLowerArm"))


if __name__ == "__main__":
    unittest.main()


def _axis_angle(axis, deg):
    axis = np.asarray(axis, dtype=float) / np.linalg.norm(axis)
    h = math.radians(deg) / 2
    return np.concatenate([[math.cos(h)], axis * math.sin(h)])


class SpreadRollTest(unittest.TestCase):
    def _check(self, rest_rel):
        bend = _axis_angle([1, 0, 0], 40)
        q_parent = _axis_angle([0, 1, 0], -24)
        q_child = hj.qmul(bend, hj.roll_y(178))
        before = hj.qmul(hj.qmul(q_parent, rest_rel), q_child)
        p2, c2 = hj.spread_roll(q_parent, q_child, rest_rel, 90.0)
        after = hj.qmul(hj.qmul(p2, rest_rel), c2)
        # Same world rotation for the child (q and -q are the same rotation).
        self.assertAlmostEqual(abs(float(np.dot(before, after))), 1.0, places=9)
        self.assertLessEqual(abs(hj.roll_of(c2)), 91.0)
        self.assertLessEqual(abs(hj.roll_of(p2)), 91.0)

    def test_world_rotation_kept_straight_rest(self):
        self._check(np.array([1.0, 0.0, 0.0, 0.0]))

    def test_world_rotation_kept_angled_rest(self):
        self._check(_axis_angle([0.3, 0.2, 1.0], 25))

    def test_small_roll_untouched(self):
        q_parent, q_child = hj.roll_y(10), hj.roll_y(50)
        p2, c2 = hj.spread_roll(q_parent, q_child, [1, 0, 0, 0], 90.0)
        self.assertTrue(np.allclose(p2, q_parent) and np.allclose(c2, q_child))

    def test_parent_keeps_its_direction(self):
        q_parent = _axis_angle([1, 0, 0], 30)
        p2, _ = hj.spread_roll(q_parent, hj.roll_y(170), [1, 0, 0, 0], 90.0)

        def y_axis(q):
            v = hj.qmul(hj.qmul(q, [0, 0, 1, 0]), hj.qconj(q))
            return v[1:]

        self.assertTrue(np.allclose(y_axis(q_parent), y_axis(p2)))
