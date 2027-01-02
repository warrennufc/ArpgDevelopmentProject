"""Tests for spec 0011: its example save against the item and skill tables, the roll an item keeps, and save_gaps.py.

    python3 -m unittest tools/design/test_saving.py
"""
import json
import math
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import save_gaps as gaps
import skill_data

ITEMS = gaps.ROOT / "data" / "items"
BASES = {b["id"]: b for b in json.loads((ITEMS / "gear_bases.json").read_text())["bases"]}
MODS = {m["id"]: m for m in json.loads((ITEMS / "gear_mods.json").read_text())["mods"]}
DROPS = json.loads((ITEMS / "drops.json").read_text())
OPENS_AT = {1: 0, 2: 5, 3: 10, 4: 15, 5: 20}


def example():
    text = gaps.SPEC.read_text().split("<!-- example:start -->")[1].split("<!-- example:end -->")[0]
    return json.loads(text.strip().removeprefix("```json").removesuffix("```"))


def digits(mod):
    return 2 if any(isinstance(t["min"], float) or isinstance(t["max"], float) for t in mod["tiers"]) else 0


def value(mod_id, tier, roll):
    """The number the player sees: today's table at the item's roll."""
    mod = MODS[mod_id]
    row = mod["tiers"][[t["tier"] for t in mod["tiers"]].index(tier)]
    return round(row["min"] + roll * (row["max"] - row["min"]), digits(mod))


def base_range(base):
    """The one bonus of a base that is rolled, as (lowest, highest), or None."""
    ranges = [v for v in base["implicit"].values() if isinstance(v, list)]
    assert len(ranges) <= 1, base["id"]
    return ranges[0] if ranges else None


def rolled(low, high, roll):
    return round(low + roll * (high - low), 2 if isinstance(low, float) or isinstance(high, float) else 0)


class Example(unittest.TestCase):
    def setUp(self):
        self.save = example()
        self.level = self.save["hero"]["level"]

    def test_items_exist_and_could_have_dropped(self):
        items = [i for i in [*self.save["worn"].values(), *self.save["bag"]] if i]
        self.assertGreaterEqual(len(items), 3)
        for item in items:
            base = BASES[item["base"]]
            self.assertGreaterEqual(item["item_level"], base["drop_level"])
            most = max(map(int, DROPS["rarity"]["mods"].get(item["rarity"], {"0": 1})))
            self.assertLessEqual(len(item["mods"]), most)
            self.assertEqual("base_roll" in item, base_range(base) is not None)
            self.assertTrue(0 <= item.get("base_roll", 0) <= 1)
            self.assertEqual(bool(item["mods"]), item["rarity"] != "common")
            for mod in item["mods"]:
                row = next(t for t in MODS[mod["id"]]["tiers"] if t["tier"] == mod["tier"])
                self.assertGreaterEqual(item["item_level"], row["item_level"])
                self.assertTrue(0 <= mod["roll"] <= 1)
                self.assertIn(base["slot"], MODS[mod["id"]]["slots"])
        for item in self.save["worn"].values():
            self.assertLessEqual(BASES[item["base"]]["level_req"], self.level)

    def test_it_holds_what_the_smith_needs(self):
        """Spec 0012: the purse, the one line that can be reworked, and what gives no silver."""
        self.assertGreaterEqual(self.save["hero"]["silver"], 0)
        items = [i for i in [*self.save["worn"].values(), *self.save["bag"]] if i]
        reworked = [i for i in items if "reworked" in i]
        self.assertTrue(reworked and any("no_silver" in i for i in items))
        for item in reworked:
            self.assertIn(item["reworked"], [m["id"] for m in item["mods"]])
        for item in items:
            self.assertIs(item.get("no_silver", True), True)

    def test_the_axe_reads_as_the_spec_says(self):
        self.assertEqual([value(m["id"], m["tier"], m["roll"]) for m in self.save["worn"]["main_hand"]["mods"]], [6, 10])

    def test_the_ring_reads_as_the_spec_says(self):
        ring = self.save["worn"]["ring_1"]
        self.assertEqual(rolled(*base_range(BASES[ring["base"]]), ring["base_roll"]), 27)

    def test_skill_points_are_earned_and_tiers_open(self):
        data = skill_data.load()["warrior"]
        ranks, tiers = self.save["skills"]["ranks"], {}
        for row in [*data["effects"], *data["actives"]]:
            if row.get("tier"):
                tiers[row["id"]] = (row["tree"], int(row["tier"]))
        self.assertLessEqual(sum(ranks.values()), self.level - 1)
        for skill, rank in ranks.items():
            if skill in tiers:
                tree, tier = tiers[skill]
                below = sum(r for s, r in ranks.items() if s in tiers and tiers[s][0] == tree and tiers[s][1] < tier)
                self.assertGreaterEqual(below, OPENS_AT[tier], skill)
        self.assertEqual(len(self.save["skills"]["slots"]), 5)
        actives = {a["id"] for a in data["actives"]}
        for skill in filter(None, self.save["skills"]["slots"]):
            self.assertIn(skill, actives)
            self.assertTrue(skill in ranks or skill == "sundering_strike")

    def test_places_and_packs_exist(self):
        zones = {z["id"]: z for z in gaps.story()}
        for zone in [self.save["place"]["zone"], *self.save["waypoints"], *self.save["zones"]]:
            self.assertIn(zone, zones)
        for name, kept in self.save["zones"].items():
            packs = {p["id"]: p["count"] for p in zones[name]["packs"]}
            for pack, dead in kept["dead"].items():
                self.assertEqual(len(set(dead)), len(dead))
                self.assertTrue(set(dead) <= set(range(packs[pack])), pack)
            x0, y0, x1, y1 = zones[name]["bounds"]
            self.assertEqual(sum(kept["explored"]), math.ceil((x1 - x0) / 4) * math.ceil((y1 - y0) / 4))


class Roll(unittest.TestCase):
    def test_every_value_comes_back_from_four_decimals(self):
        whole = 0
        for mod in MODS.values():
            step = 10 ** -digits(mod)
            for row in mod["tiers"]:
                for i in range(round((row["max"] - row["min"]) / step) + 1):
                    shown = round(row["min"] + i * step, digits(mod))
                    span = row["max"] - row["min"]
                    roll = round((shown - row["min"]) / span, 4) if span else 0.0
                    self.assertTrue(math.isclose(value(mod["id"], row["tier"], roll), shown), (mod["id"], shown, roll))
                    whole += digits(mod) == 0
        self.assertGreater(whole, 1000)


    def test_every_base_bonus_comes_back_too(self):
        """One base_roll is enough: no base has two bonuses that are rolled (base_range checks it)."""
        ranges = [r for r in map(base_range, BASES.values()) if r]
        self.assertGreaterEqual(len(ranges), 14)
        for low, high in ranges:
            step = 0.01 if isinstance(low, float) else 1
            for i in range(round((high - low) / step) + 1):
                shown = round(low + i * step, 2)
                self.assertTrue(math.isclose(rolled(low, high, round((shown - low) / (high - low), 4)), shown), (low, high, shown))


class Gaps(unittest.TestCase):
    def test_the_walk_goes_through_every_zone_once(self):
        built = {json.loads(p.read_text())["id"] for p in (gaps.ROOT / "data/world/levels").glob("act*/*.json")}
        self.assertEqual([z["id"] for z in gaps.story()][0], gaps.FIRST)
        self.assertEqual({z["id"] for z in gaps.story()}, built)
        self.assertEqual(len(gaps.story()), len(built))

    def test_pack_minutes(self):
        def minutes(tier, count, roster):
            return gaps.pack_minutes({"tier": tier, "count": count, "roster": roster}) * 13

        self.assertAlmostEqual(minutes("normal", 13, "drowned_oarsman"), 13)
        self.assertAlmostEqual(minutes("normal", 5, "sluagh_wretch"), 2)  # swarmers count 0.4
        self.assertAlmostEqual(minutes("rare", 3, "drowned_oarsman+sluagh_wretch"), 6.8)
        self.assertAlmostEqual(minutes("boss", 1, "wrack_mother"), 25)
        self.assertEqual(minutes("neutral", 9, "gulls"), 0)

    def test_walk_on_a_made_up_road(self):
        """A straight road 10 m wide with the waypoint 7 m beside its middle: nobody passes it farther off than 12 m."""
        def pack(x, count):
            return {"pos": [x, 20], "roster": "drowned_oarsman", "tier": "normal", "count": count, "radius": 2}

        zone = {
            "bounds": [0, 0, 100, 40], "cell": 0.5, "clearings": [], "pools": [], "togher": [],
            "paths": [{"points": [[5, 20, 0, 10], [95, 20, 0, 10]]}],
            "markers": {"player_spawn": [6, 20], "waypoint": [50, 27], "exit": [94, 20]},
            "packs": [pack(20, 13), pack(38, 26), pack(80, 39)],
        }
        before, after, past, nearest = gaps.walk(zone)
        self.assertAlmostEqual(before, 3)
        self.assertAlmostEqual(after, 3)
        self.assertEqual(past, 12)
        self.assertAlmostEqual(nearest, math.hypot(12, 7) - 2)


if __name__ == "__main__":
    unittest.main()
