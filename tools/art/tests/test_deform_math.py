"""Tests for tools/art/deform_math.py. Run: pytest tools/art (needs numpy)."""

import math
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import deform_math as dm  # noqa: E402


class DeformMathTest(unittest.TestCase):
    def setUp(self):
        self.a = np.array([0.0, 0.0, 1.0])
        self.j = np.array([0.0, 0.0, 0.0])
        self.b = np.array([1.0, 0.0, 0.0])

    def test_seg_dist_clamps_to_ends(self):
        p = np.array([[2.0, 0.0, 0.0], [0.5, 0.3, 0.0]])
        d = dm.seg_dist(p, self.j, self.b)
        self.assertAlmostEqual(d[0], 1.0)
        self.assertAlmostEqual(d[1], 0.3)

    def test_polyline_takes_nearest_segment(self):
        p = np.array([[0.1, 0.0, 0.5]])
        self.assertAlmostEqual(dm.polyline_dist(p, self.a, self.j, self.b)[0], 0.1)

    def test_unchanged_pose_has_ratio_one(self):
        rest = np.array([[0.05, 0.05, 0.0], [0.03, 0.0, 0.03]])
        r = dm.radius_ratios(rest, rest, (self.a, self.j, self.b), (self.a, self.j, self.b))
        self.assertTrue(np.allclose(r, 1.0))

    def test_collapse_and_bulge_flags(self):
        self.assertEqual(dm.flag(*dm.joint_score(np.array([0.2] * 10))), "collapse")
        self.assertEqual(dm.flag(*dm.joint_score(np.array([1.6] * 10))), "bulge")
        self.assertEqual(dm.flag(*dm.joint_score(np.array([1.0] * 10))), "")
        self.assertEqual(dm.joint_score(np.array([])), (1.0, 1.0))

    def test_ring_mask_needs_weight_and_reach(self):
        pts = np.array([[0.01, 0.0, 0.0], [0.5, 0.0, 0.0], [0.0, 0.01, 0.0]])
        m = dm.ring_mask(pts, self.a, self.j, self.b, np.array([1.0, 1.0, 0.1]))
        self.assertEqual(m.tolist(), [True, False, False])

    def test_poke_only_for_covered_vertices(self):
        inf = np.inf
        # through the cloth; still under it; bare at rest; cloth lifted off; between two layers
        rest_out = np.array([0.01, 0.01, inf, 0.01, 0.01])
        posed_out = np.array([inf, 0.01, inf, inf, 0.002])
        posed_in = np.array([0.005, inf, 0.005, inf, 0.002])
        self.assertEqual(dm.poke_mask(rest_out, posed_out, posed_in).tolist(), [True, False, False, False, False])

    def test_twist_about_bone_axis(self):
        h = math.radians(120) / 2
        self.assertAlmostEqual(dm.twist_deg(math.cos(h), 0.0, math.sin(h), 0.0), 120.0)
        # A pure bend about X carries no roll.
        self.assertAlmostEqual(dm.twist_deg(math.cos(0.6), math.sin(0.6), 0.0, 0.0), 0.0)
        self.assertAlmostEqual(dm.twist_deg(-math.cos(h), 0.0, -math.sin(h), 0.0), 120.0)

    def test_budget(self):
        self.assertEqual(dm.over_budget("RightLowerArm", 178.0), 88.0)
        self.assertEqual(dm.over_budget("LeftLowerArm", -60.0), 0.0)
        self.assertEqual(dm.over_budget("RightShoulder", 170.0), 0.0)
        self.assertEqual(dm.over_budget("LeftLowerLeg", 55.0), 10.0)
        # the Quaternius idles hold a steady 42 deg shin roll: a pose, not a pinch
        self.assertEqual(dm.over_budget("RightLowerLeg", 42.0), 0.0)


if __name__ == "__main__":
    unittest.main()


def _rot(axis, deg):
    axis = np.asarray(axis, dtype=float) / np.linalg.norm(axis)
    t = math.radians(deg)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + math.sin(t) * k + (1 - math.cos(t)) * k @ k


class KneeRingTest(unittest.TestCase):
    """QA on #63: the 45 deg LowerLeg roll budget sits just above the idles'
    42 deg, so the knee must also be guarded by the ring-collapse ratio."""

    def setUp(self):
        self.a, self.j, self.b = np.array([0, 0, 0.45]), np.zeros(3), np.array([0, 0, -0.45])
        ang = np.linspace(0, 2 * np.pi, 48, endpoint=False)
        zs = np.linspace(-0.04, 0.04, 9)
        self.rest = np.array([[0.055 * math.cos(t), 0.055 * math.sin(t), z] for z in zs for t in ang])
        self.w = np.clip(0.5 - self.rest[:, 2] / 0.08, 0, 1)  # shin weight across the ring

    def _verdict(self, bend, roll):
        r = _rot([1, 0, 0], bend) @ _rot([0, 0, 1], roll)  # linear blend skinning
        posed = (1 - self.w)[:, None] * self.rest + self.w[:, None] * (self.rest @ r.T)
        ratios = dm.radius_ratios(self.rest, posed, (self.a, self.j, self.b), (self.a, self.j, r @ self.b))
        return dm.flag(*dm.joint_score(ratios))

    def test_turned_out_foot_roll_is_not_a_pinch(self):
        self.assertEqual(self._verdict(0, 40), "")
        self.assertFalse(dm.over_budget("LeftLowerLeg", 40.0))

    def test_collapse_catches_a_pinch_under_the_roll_budget(self):
        self.assertEqual(self._verdict(90, 40), "collapse")

    def test_collapse_catches_a_candy_wrapper_roll(self):
        self.assertEqual(self._verdict(0, 150), "collapse")
