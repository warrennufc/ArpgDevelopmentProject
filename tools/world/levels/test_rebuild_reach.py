#!/usr/bin/env python3
"""Tests for the parts of rebuild_reach.py that need no build.

Run: python3 -m unittest tools/world/levels/test_rebuild_reach.py
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rebuild_reach  # noqa: E402

LAYOUT = {
    "lights": [
        {"pos": [10, 20], "why": "brazier by the gate"},
        {"pos": [30.5, 40], "why": "house fire, Mercury Lane"},
        {"pos": [50, 60], "why": "house fire, Chandlers' Stair"},
    ]
}


class RebuildReach(unittest.TestCase):
    def test_the_first_house_fire_moves_and_nothing_else(self):
        edited = rebuild_reach.moved(LAYOUT, "house fire", 1.0)
        self.assertEqual(edited["lights"][1]["pos"], [31.5, 40])
        self.assertEqual(edited["lights"][0], LAYOUT["lights"][0])
        self.assertEqual(edited["lights"][2], LAYOUT["lights"][2])

    def test_the_layout_given_is_left_as_it_was(self):
        rebuild_reach.moved(LAYOUT, "house fire", 1.0)
        self.assertEqual(LAYOUT["lights"][1]["pos"], [30.5, 40])

    def test_a_light_can_be_named(self):
        edited = rebuild_reach.moved(LAYOUT, "brazier", 2.0)
        self.assertEqual(edited["lights"][0]["pos"], [12, 20])

    def test_a_zone_without_that_light_is_an_error(self):
        with self.assertRaises(SystemExit):
            rebuild_reach.moved(LAYOUT, "candles", 1.0)

    def test_added_removed_and_changed_pieces_all_count(self):
        before = {"a.res": "1", "b.res": "2", "c.res": "3"}
        after = {"a.res": "1", "b.res": "9", "d.res": "4"}
        self.assertEqual(rebuild_reach.differing(before, after), ["b.res", "c.res", "d.res"])

    def test_the_limit_is_a_tenth_of_the_pieces(self):
        self.assertTrue(rebuild_reach.verdict(378, 2))
        self.assertTrue(rebuild_reach.verdict(380, 38))
        self.assertFalse(rebuild_reach.verdict(375, 267))
        self.assertFalse(rebuild_reach.verdict(0, 0))


if __name__ == "__main__":
    unittest.main()
