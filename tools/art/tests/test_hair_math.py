import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import hair_math as hm  # noqa: E402

NAMES = ["Head", "UpperChest", "Neck", "Hair1", "Hair2"]
TIE = 1.65
FREE = 0.05  # metres off the skull: hangs clear of it


def let_go(joints, weights, height, gap=FREE):
    j, w = hm.let_go(np.array([joints]), np.array([weights], np.float32), NAMES, np.array([height]),
                     np.array([gap]), TIE)
    held = {}
    for bone, share in zip(j[0], w[0]):
        held[NAMES[bone]] = held.get(NAMES[bone], 0.0) + float(share)
    return held


class LetGoTest(unittest.TestCase):
    def test_the_back_no_longer_holds_the_tail(self):
        held = let_go([4, 3, 1, 2], [0.5, 0.2, 0.2, 0.1], TIE - 0.3)
        self.assertEqual(held["UpperChest"] if "UpperChest" in held else 0.0, 0.0)
        self.assertAlmostEqual(held["Hair2"], 5 / 7, places=5)
        self.assertAlmostEqual(held["Hair1"], 2 / 7, places=5)

    def test_hair_on_the_skull_stays_on_the_head(self):
        self.assertAlmostEqual(let_go([3, 0, 0, 0], [1, 0, 0, 0], TIE - 0.05, gap=0.004)["Head"], 1.0)

    def test_the_head_lets_go_gradually_below_the_tie(self):
        shares = [let_go([3, 0, 0, 0], [1, 0, 0, 0], TIE - d)["Head"] for d in (0.0, 0.02, 0.035, 0.05)]
        self.assertEqual(shares, sorted(shares, reverse=True))
        self.assertAlmostEqual(shares[0], 1.0)
        self.assertAlmostEqual(shares[-1], 0.0)

    def test_weights_always_add_up_to_one(self):
        for depth in (0.0, 0.01, 0.03, 0.2):
            for gap in (0.0, 0.012, 0.018, 0.05):
                held = let_go([4, 3, 1, 0], [0.4, 0.3, 0.2, 0.1], TIE - depth, gap)
                self.assertAlmostEqual(sum(held.values()), 1.0, places=5)

    def test_hair_that_is_not_on_the_tail_is_left_alone(self):
        self.assertEqual(let_go([0, 1, 0, 0], [0.75, 0.25, 0, 0], 1.7), {"Head": 0.75, "UpperChest": 0.25})


class StrandTest(unittest.TestCase):
    def test_roots_thin_out_from_the_edge(self):
        chance = hm.root_chance(np.array([0.0, 0.002, 0.008, 0.015, 0.03]))
        self.assertEqual(chance[0], 0.0)  # under the cards already
        self.assertTrue((np.diff(chance[1:]) < 0).all())
        self.assertEqual(chance[-1], 0.0)

    def test_a_strand_leaves_flat_and_runs_towards_its_aim(self):
        up = np.array([0.0, 0.0, 1.0])
        middle, side = hm.strand(np.zeros(3), up, np.array([1.0, 0.0, 1.0]), 0.02, 0.002, 3, (0.001, 0.002))
        self.assertTrue(np.allclose(middle[-1], [0.02, 0.0, 0.002]))
        self.assertTrue(np.allclose(np.abs(side), [0.0, 0.001, 0.0]))

    def test_a_strand_hides_only_what_lies_under_it(self):
        middle = np.array([[0.0, 0.0, 0.0], [0.01, 0.0, 0.0], [0.02, 0.0, 0.0]])
        spots = np.array([[0.015, 0.0005, 0.0], [0.015, 0.002, 0.0], [0.03, 0.0, 0.0], [0.0, 0.0, 0.0]])
        self.assertEqual(hm.under(spots, middle, 0.001).tolist(), [True, False, False, True])


if __name__ == "__main__":
    unittest.main()
