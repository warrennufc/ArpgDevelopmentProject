#!/usr/bin/env python3
"""The one-way-through limits (#211) hold in every built zone. Run: python3 -m unittest tools/design/test_zone_limits.py"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import zone_limits

LIMITS = zone_limits.plan.LINEAR
# The layout check forgives scraps of ground under 4 m2, so its deepest metre may lie a little over the limit.
SCRAP = 0.25


class ZoneLimitsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.zones = zone_limits.zones()

    def test_every_act_has_a_zone_to_fight_in(self):
        self.assertEqual({z["act"] for z in self.zones.values()}, {1, 2, 3, 4})

    def test_built_zones_keep_every_limit(self):
        for name, z in self.zones.items():
            with self.subTest(name):
                self.assertLessEqual(z["detour"], LIMITS["max_detour"] + SCRAP)
                self.assertLessEqual(z["pack_off"], LIMITS["max_detour"])
                self.assertLessEqual(z["opening"], LIMITS["max_opening"])
                self.assertLessEqual(z["gap"], LIMITS["max_pack_gap"])
                self.assertLessEqual(z["open"], LIMITS["max_open_width"])
                self.assertGreaterEqual(z["density"], LIMITS["min_mobs_per_100m"])
                self.assertLessEqual(z["density"], LIMITS["max_mobs_per_100m"])

    def test_the_story_takes_the_kills_doc_03_says(self):
        self.assertEqual(zone_limits.kills_per_act(), {1: 1420, 2: 2100, 3: 2100, 4: 2100})


if __name__ == "__main__":
    unittest.main()
