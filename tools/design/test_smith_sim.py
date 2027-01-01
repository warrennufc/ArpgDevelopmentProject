"""Tests for smith_sim.py: the deals of spec 0012.

    python3 -m unittest tools/design/test_smith_sim.py
"""
import collections
import random
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_sim as sim
import smith_sim as smith

BASES = {b["id"]: b for b in sim.BASES}


def finds(hero_class, level, count, rarity):
    shop = sim.Shop(hero_class, random.Random(3))
    return [i for i in (shop.item(level, at_least=rarity) for _ in range(count)) if i]


def step_of(name, value, slot):
    """Which of its tiers a mod has, from 0. Some mods skip tiers, and two get a free one on some slots (spec 0005)."""
    boosted = name == "stamina" and slot in ("chest", "shield") or name == "cast_speed_pct" and slot == "staff"
    value /= 2 if name == "spell_damage_pct" and slot == "staff" else 1
    return next(i for i, t in enumerate(sim.MODS[name]["tiers"]) if value <= t["max"] + 1e-6) - boosted


class Deals(unittest.TestCase):
    def setUp(self):
        self.smith = smith.Smith("warrior", random.Random(5))

    def sides(self, item):
        return collections.Counter(sim.MODS[m]["type"] for m in item["mods"])

    def test_the_spec_s_example(self):
        axe = {"slot": "two_hand_axe", "rarity": "magic", "item_level": 17, "base": BASES["two_hand_axe_b2"],
               "mods": {"added_physical": 6, "strength": 10}}
        new = self.smith.renewed(axe, 25)
        self.assertEqual(new["base"]["name"], "Iron Sparth")
        self.assertEqual(new["mods"], {"added_physical": 8, "strength": 10})
        self.assertAlmostEqual(new["stats"]["weapon"], 47.5)
        self.assertEqual(smith.price("renew", 25, "two_hand_axe"), {"gold": 1320, "silver": 60})
        self.assertEqual(smith.price("renew", 25, "chest"), {"gold": 440, "silver": 20})
        self.assertIsNone(self.smith.renewed(new, 25), "nothing left to gain")

    def test_renew_never_takes_anything_away(self):
        for hero_class in sim.CLASSES:
            worker = smith.Smith(hero_class, random.Random(5))
            for found_at, level in ((6, 14), (20, 33), (40, 60)):
                for item in finds(hero_class, found_at, 300, "rare"):
                    new = worker.renewed(item, level)
                    if new is None:
                        continue
                    self.assertEqual(list(new["mods"]), list(item["mods"]))
                    self.assertGreaterEqual(new["base"].get("band", 0), item["base"].get("band", 0))
                    self.assertEqual(new["base"].get("material"), item["base"].get("material"))
                    self.assertLessEqual(new["base"]["level_req"], level)
                    for name, value in new["mods"].items():
                        self.assertGreaterEqual(value, item["mods"][name] - 1e-9, name)

    def test_each_mod_climbs_one_tier_and_stops_below_the_best_find(self):
        for item in finds("mage", 20, 400, "rare"):
            new = smith.Smith("mage", random.Random(5)).renewed(item, 60)
            for name, value in new["mods"].items():
                old, now = (step_of(name, v, item["slot"]) for v in (item["mods"][name], value))
                self.assertIn(now - old, (0, 1), name)
                if now > old:
                    self.assertLessEqual(sim.MODS[name]["tiers"][now]["item_level"], 45, "55 is the best a find can have at 60")

    def test_raising_keeps_the_lines_and_fills_up_by_the_usual_odds(self):
        chest = {"slot": "chest", "rarity": "common", "item_level": 40, "base": BASES["plate_chest_b4"], "mods": {}}
        counts = collections.Counter()
        for _ in range(4000):
            magic = self.smith.raised(chest)
            rare = self.smith.raised(magic)
            self.assertLessEqual(magic["mods"].items(), rare["mods"].items())
            self.assertLessEqual(max(self.sides(magic).values()), 1)
            self.assertLessEqual(max(self.sides(rare).values()), 3)
            counts[len(magic["mods"])] += 1
            counts[len(rare["mods"])] += 1
        for number, share in ((1, 0.6), (2, 0.4), (3, 0.5), (4, 0.35), (5, 0.15)):
            self.assertAlmostEqual(counts[number] / 4000, share, delta=0.03)

    def test_rework_changes_one_line_for_one_of_its_kind(self):
        for item in finds("warrior", 40, 300, "rare"):
            for line in item["mods"]:
                others = {k: v for k, v in item["mods"].items() if k != line}
                offers = self.smith.offers(item, line)
                self.assertEqual(len({o["worked"] for o in offers}), len(offers), "two different ones")
                for offer in offers:
                    self.assertLessEqual(others.items(), offer["mods"].items())
                    self.assertEqual(self.sides(offer), self.sides(item))
                    self.assertNotIn(offer["worked"], others)


    def test_skill_levels_are_only_found(self):
        staff = {"slot": "staff", "rarity": "rare", "item_level": 90, "base": BASES["staff_b6"], "mods": {"spell_damage_pct": 50}}
        worker = smith.Smith("mage", random.Random(5))
        made = {o["worked"] for _ in range(2000) for o in worker.offers(staff, "spell_damage_pct")}
        self.assertNotIn("skill_level", made)
        self.assertIn("added_fire", made)

    def test_a_targe_has_one_offer_where_it_has_one_prefix(self):
        targe = {"slot": "shield", "rarity": "rare", "item_level": 50, "base": BASES["shield_b5"], "mods": {"stamina": 10}}
        self.assertEqual(len(self.smith.offers(targe, "stamina")), 1)

    def test_prices_are_whole_numbers(self):
        self.assertEqual(smith.price("raise_to_rare", 20, "dagger"), {"gold": 338, "silver": 45})


class Players(unittest.TestCase):
    def test_only_the_reworked_line_can_be_reworked_again(self):
        hero = smith.Customer("warrior")
        item = {**next(i for i in finds("warrior", 40, 200, "rare") if i["slot"] == "chest")}
        item["worked"] = list(item["mods"])[1]
        hero.level, hero.items, hero.worn["chest"] = 40, {"chest": item}, item["stats"]
        deals = list(smith.Visit(hero, smith.Smith("warrior", random.Random(1)), {"gold": 1e6, "silver": 1e6}).choices())
        self.assertEqual([d[1] for d in deals].count("rework"), 1)

    def test_nobody_buys_what_he_cannot_pay(self):
        for kind in ("patient", "simple", "eager"):
            hero = smith.watched(("ranger", 1, kind))
            self.assertGreater(len(hero["deals"]), 5, kind)
            self.assertGreaterEqual(min(hero["purse"].values()), 0, kind)

    def test_the_same_drops_without_a_smith_as_in_loot_pace(self):
        log = smith.watched(("mage", 2, "none"))["log"]
        other = smith.pace.watched(("mage", 2))
        self.assertEqual([e[:4] for e in log], [e[:4] for e in other])
        self.assertEqual([e[5] for e in log], [e[5] for e in other])


if __name__ == "__main__":
    unittest.main()
