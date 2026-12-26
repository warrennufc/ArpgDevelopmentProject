#!/usr/bin/env python3
"""Tests for the linear-route checks in zone_plan.py.

Run: python3 -m unittest tools/world/levels/test_zone_plan.py
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import zone_plan  # noqa: E402


def corridor(packs, extra_paths=(), extra_clearings=()):
    """A 200 m east-west lane, spawn at x=5, exit at x=195."""
    return {
        "bounds": [0, -40, 200, 40],
        "cell": 1.0,
        "paths": [{"id": "lane", "main": True, "points": [[0, 0, 0, 7], [200, 0, 0, 7]]}]
        + list(extra_paths),
        "clearings": list(extra_clearings),
        "pools": [],
        "togher": [],
        "markers": {"player_spawn": [5, 0], "entrance": [3, 0], "waypoint": [100, 0], "exit": [195, 0]},
        "packs": packs,
    }


def pack(i, x, y=0, count=5, tier="normal"):
    return {"id": f"p{i:02d}", "pos": [x, y], "count": count, "tier": tier}


EVEN = [pack(i, x) for i, x in enumerate(range(30, 200, 25))]


def run(z):
    _, _, _, _, _, floor = zone_plan.masks(z)
    ok, lines, _ = zone_plan.checks(z, floor)
    return ok, "\n".join(lines)


class LinearRouteTest(unittest.TestCase):
    def test_straight_lane_with_even_packs_passes(self):
        ok, out = run(corridor(EVEN))
        self.assertTrue(ok, out)

    def test_dead_end_branch_fails(self):
        spur = {"id": "spur", "main": False, "points": [[100, 0, 0, 6], [100, 35, 0, 6]]}
        ok, out = run(corridor(EVEN, [spur]))
        self.assertFalse(ok)
        self.assertIn("DEAD ENDS", out)
        self.assertIn("spur", out)

    def test_short_alcove_passes(self):
        nook = {"id": "nook", "main": False, "points": [[100, 0, 0, 6], [100, 12, 0, 6]]}
        ok, out = run(corridor(EVEN, [nook]))
        self.assertTrue(ok, out)

    def test_fork_that_rejoins_passes(self):
        # a second lane 14 m north that leaves and rejoins the main lane
        arm = {"id": "arm", "main": False, "points": [[60, 0, 0, 6], [75, 14, 0, 6], [125, 14, 0, 6], [140, 0, 0, 6]]}
        ok, out = run(corridor(EVEN, [arm]))
        self.assertTrue(ok, out)

    def test_pack_in_side_room_fails(self):
        spur = {"id": "spur", "main": False, "points": [[100, 0, 0, 6], [100, 35, 0, 6]]}
        ok, out = run(corridor(EVEN + [pack(99, 100, 33)], [spur]))
        self.assertIn("PACK OFF ROUTE: p99", out)

    def test_long_gap_fails(self):
        ok, out = run(corridor([pack(1, 30, count=20), pack(2, 40, count=20), pack(3, 190, count=20)]))
        self.assertFalse(ok)
        self.assertIn("PACK GAP", out)

    def test_sparse_mobs_fail(self):
        ok, out = run(corridor([pack(i, x, count=1) for i, x in enumerate(range(30, 200, 25))]))
        self.assertFalse(ok)
        self.assertIn("MOB DENSITY OUT OF BAND", out)

    def test_sprawling_clearing_fails(self):
        field = {"name": "field", "center": [100, 0], "radii": [30, 20]}
        ok, out = run(corridor(EVEN, extra_clearings=[field]))
        self.assertFalse(ok)
        self.assertIn("SPRAWLING GROUND", out)

    def test_layout_can_override_a_limit(self):
        spur = {"id": "spur", "main": False, "points": [[100, 0, 0, 6], [100, 35, 0, 6]]}
        z = corridor(EVEN, [spur])
        z["linear"] = {"max_detour": 40.0}
        ok, out = run(z)
        self.assertTrue(ok, out)


def town(services, packs=()):
    """The same lane as a town: no fights, services near the waypoint."""
    z = corridor(list(packs))
    z["markers"] = {"player_spawn": [60, 0], "entrance": [55, 0], "waypoint": [100, 0], "exit": [150, 0]}
    z["town"] = {"services": services, "folk": []}
    return z


def service(name, x, y=0):
    return {"id": name, "service": name, "pos": [x, y], "face": [x, y + 1], "open": True}


class TownTest(unittest.TestCase):
    def test_town_without_packs_passes(self):
        ok, out = run(town([service("smith", 90), service("stash", 120)]))
        self.assertTrue(ok, out)
        self.assertNotIn("PACK GAP", out)

    def test_pack_in_town_fails(self):
        ok, out = run(town([service("smith", 90)], [pack(1, 80)]))
        self.assertFalse(ok)
        self.assertIn("PACKS IN TOWN", out)

    def test_far_service_fails(self):
        ok, out = run(town([service("smith", 160)]))
        self.assertFalse(ok)
        self.assertIn("SERVICE TOO FAR: smith", out)

    def test_unreachable_service_fails(self):
        ok, out = run(town([service("smith", 90, 30)]))
        self.assertFalse(ok)
        self.assertIn("SERVICE NOT REACHABLE: smith", out)


if __name__ == "__main__":
    unittest.main()
