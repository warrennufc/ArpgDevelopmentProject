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
        rest_side = np.array([-0.01, -0.01, 0.01, -0.01])
        posed = np.array([0.005, -0.005, 0.01, 0.005])
        gap = np.array([0.01, 0.01, 0.01, 0.05])
        self.assertEqual(dm.poke_mask(rest_side, posed, gap).tolist(), [True, False, False, False])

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
