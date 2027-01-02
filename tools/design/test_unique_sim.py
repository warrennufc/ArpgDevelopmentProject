"""Tests for uniques.json and unique_sim.py: the rules of spec 0017.

    python3 -m unittest tools/design/test_unique_sim.py
"""
import collections
import json
import random
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_sim as sim
import unique_sim as uniques

ALL = uniques.RULES["uniques"]
BASES = uniques.BASES
ROSTER = {pack["roster"].split("+")[0] for zone in (sim.ROOT / "data" / "world" / "levels").rglob("*.json")
          for pack in (json.loads(zone.read_text()).get("packs") or []) if pack.get("tier") in ("elite", "boss")}
# What a unique may change that is not a skill of its class. The dodges belong to a class too.
DODGES = {"leap_landing": "warrior", "dash": "ranger"}
RULES_OF_THE_GAME = {"basic_cooldown", "unhit_seconds", "death"}


def slot_of(unique):
    return BASES[unique["base"]]["slot"]


def skills_of(hero_class):
    return {row["id"] if isinstance(row, dict) else row for row in uniques.SKILLS[hero_class]["actives"]}


class Data(unittest.TestCase):
    def test_twelve_four_wearers_each_and_three_an_act(self):
        self.assertEqual(len(ALL), 12)
        self.assertEqual(len({u["id"] for u in ALL}), 12)
        self.assertEqual(collections.Counter(u["act"] for u in ALL), {1: 3, 2: 3, 3: 3, 4: 3})
        self.assertEqual(collections.Counter(u["class"] for u in ALL), {"warrior": 3, "ranger": 3, "mage": 3, None: 3})
        self.assertEqual({slot_of(u) for u in ALL if u["act"] == 1}, {"two_hand_axe", "bow", "staff"}, "the Alpha weapons come first")
        self.assertEqual(len({slot_of(u) for u in ALL}), 12, "no two fight for one place")

    def test_every_base_exists_and_can_drop_and_be_held(self):
        for u in ALL:
            base = BASES[u["base"]]
            self.assertLessEqual(base["drop_level"], u["item_level"], u["id"])
            self.assertEqual(base.get("class", u["class"]), u["class"], f"{u['id']}: a weapon belongs to one class")
            first, last = uniques.ACTS[u["act"] - 1]
            self.assertTrue(first <= u["item_level"] <= last + 2, u["id"])

    def test_four_lines_that_the_base_may_carry(self):
        for u in ALL:
            base, names = BASES[u["base"]], [line[0] for line in u["lines"]]
            shop = sim.Shop(u["class"] or "warrior", random.Random(1))
            pools = shop.pool(base, u["item_level"], u["class"], "rare")
            allowed = {name for names_, _ in pools.values() for name in names_}
            self.assertEqual(len(set(names)), 4, u["id"])
            self.assertLessEqual(set(names), allowed, f"{u['id']}: a mod its slot, material or class can't have")
            self.assertNotIn("skill_level", names, "+1 to skills is for rares")
            kinds = collections.Counter(sim.MODS[n]["type"] for n in names)
            self.assertLessEqual(max(kinds.values()), 3, u["id"])
            for name, first, last in u["lines"]:
                tiers = {t["tier"]: t["item_level"] for t in sim.MODS[name]["tiers"]}
                self.assertIn(first, tiers, f"{u['id']} {name}")
                self.assertIn(last, tiers, f"{u['id']} {name}")
                self.assertLessEqual(first, last)
                self.assertLessEqual(tiers[last], u["item_level"], f"{u['id']} {name}: a tier its level has not opened")
                if u["act"] >= 3:
                    best = max(t for t, opens in tiers.items() if opens <= u["item_level"])
                    self.assertLess(last, best, f"{u['id']} {name}: the best tier is for rares")

    def test_no_armor_on_the_targe(self):
        for u in ALL:
            if slot_of(u) == "shield":
                self.assertFalse({"armor_flat", "defence_pct"} & {line[0] for line in u["lines"]}, u["id"])
                self.assertNotIn("armor", made_stats(u))

    def test_each_changes_one_thing_that_exists_and_no_two_the_same(self):
        self.assertEqual(len({u["changes"] for u in ALL}), 12)
        for u in ALL:
            if u["changes"] in RULES_OF_THE_GAME:
                self.assertIsNone(u["class"], f"{u['id']}: a rule every hero has is for any class")
            elif u["changes"] in DODGES:
                self.assertEqual(u["class"], DODGES[u["changes"]])
            else:
                self.assertIn(u["changes"], skills_of(u["class"]), u["id"])

    def test_words(self):
        for u in ALL:
            self.assertLessEqual(len(u["name"].split()), 4, u["name"])
            self.assertTrue(u["name"].isascii() and u["flavour"].isascii(), u["name"])
            self.assertNotIn("{", uniques.words(u))
            numbers = {k for k in u["effect"] if k != "id"}
            self.assertTrue(numbers, u["id"])
        self.assertIn("+24% bonus damage", uniques.words(uniques.UNIQUES["corleys_paid_toll"]))

    def test_every_home_stands_in_a_zone(self):
        for u in ALL:
            self.assertIn(u["home"]["mob"], ROSTER, u["id"])

    def test_builds_exist(self):
        for u in ALL:
            if u["build"] != "any":
                self.assertIn(u["build"], {b["build"] for b in uniques.SKILLS[u["class"]]["builds"]})


def made_stats(unique, rng=None):
    return uniques.made(unique, rng)["stats"]


class Items(unittest.TestCase):
    def test_the_spec_s_example(self):
        toll = uniques.UNIQUES["corleys_paid_toll"]
        self.assertEqual(uniques.needs(toll), 11)
        self.assertEqual([uniques.line_words(toll, line) for line in toll["lines"]],
                         ["Adds 2-6 Physical damage", "10-24% increased Damage (this weapon)", "+3-9 Strength",
                          "+2-3% to Critical Strike Chance"])

    def test_rolls_stay_in_range_and_vary(self):
        rng = random.Random(4)
        for u in ALL:
            for name, first, last in u["lines"]:
                low, high = uniques.span([name, first, last])
                times = 2 if name == "spell_damage_pct" and slot_of(u) == "staff" else 1
                values = [uniques.made(u, rng)["mods"][name] / times for _ in range(50)]
                self.assertTrue(all(low - 1e-9 <= v <= high + 1e-9 for v in values), f"{u['id']} {name}")
                self.assertEqual(len(set(values)) > 1, high > low)


class Drops(unittest.TestCase):
    def shop(self, hero_class="warrior", seed=3, kind="spec"):
        return uniques.shop_of(kind, [])(hero_class, random.Random(seed))

    def test_only_what_he_can_wear_near_the_mob_s_level(self):
        for hero_class in sim.CLASSES:
            shop = self.shop(hero_class)
            for item_level in (12, 24, 40, 62):
                for _ in range(200):
                    found = shop.unique(item_level)
                    self.assertIn(found["class"], (None, hero_class))
                    self.assertTrue(item_level - 30 <= found["item_level"] <= item_level)

    def test_below_level_12_it_is_still_a_rare(self):
        shop = self.shop()
        self.assertIsNone(shop.unique(11))
        found = [i for i in (shop.item(5, at_least="unique") for _ in range(50)) if i]
        self.assertTrue(found)
        self.assertTrue(all("unique" not in i for i in found))

    def test_one_he_has_not_had_is_four_times_as_likely(self):
        shop = self.shop()
        shop.seen = [("1", "corleys_paid_toll")]
        found = collections.Counter(shop.unique(24)["id"] for _ in range(4000))  # Toll and Count are open
        self.assertAlmostEqual(found["the_rowers_count"] / 4000, 0.8, delta=0.03)

    def test_the_boss_makes_up_for_an_act_without(self):
        for hero_class in sim.CLASSES:
            shop = self.shop(hero_class)
            shop.item(15, "boss")
            self.assertEqual([act for act, _ in shop.seen], ["1"])
        rest = [self.shop(seed=i) for i in range(400)]
        for shop in rest:
            shop.seen = [("1", "corleys_paid_toll")]
            shop.item(15, "boss")
        self.assertLess(sum(len(s.seen) > 1 for s in rest) / 400, 0.08, "an act that gave one leaves the boss at his usual odds")

    def test_the_sure_rares_stay_rares(self):
        shop = self.shop()
        shop.item(15, "boss", at_least="rare", for_class=True)
        self.assertEqual(shop.seen, [])


class Power(unittest.TestCase):
    def test_effects_do_something_and_only_where_they_should(self):
        """Every effect with a hero in plain gear: never worse than without it, and the one-target effects cost nothing."""
        for u in ALL:
            hero_class = u["class"] or "mage"
            level, slot = u["item_level"], slot_of(u)
            hero = sim.Hero(hero_class)
            hero.level = level
            best = 0
            for build in uniques.builds(hero_class, level, slot):
                hands = uniques.HANDS[build["setup"]]
                worn = [sim.item_stats(uniques.newest(h, level), {}, random.Random(1)) for h in hands]
                body = [sim.item_stats(uniques.newest(s, level, m), {}, random.Random(1)) for s in ("head", "chest", "gloves", "boots")
                        for m in ({"warrior": "plate", "ranger": "leather", "mage": "runecloth"}[hero_class],)]
                t = uniques.total(*worn, *body)
                for fight, n in (("boss", 1), ("pack", 5)):
                    gain = uniques.damage(build, hero, t, n, [u["effect"]]) / uniques.damage(build, hero, t, n) * \
                        uniques.endures(hero, t, fight, [u["effect"]]) / uniques.endures(hero, t, fight)
                    self.assertGreater(gain, 0.97, f"{u['id']} {build['build']} {fight}")
                    self.assertLess(gain, 1.45, f"{u['id']} {build['build']} {fight}")
                    best = max(best, gain)
            self.assertGreater(best, 1.03, f"{u['id']}: nobody would notice it")

    def test_the_short_quiet_helps_a_barrier(self):
        hero = sim.Hero("mage")
        hero.level = 38
        t = uniques.total(*(sim.item_stats(uniques.newest(slot, 38, material), {}, random.Random(1)) for slot, material in
                            (("staff", None), ("head", "runecloth"), ("chest", "runecloth"), ("gloves", "runecloth"))))
        self.assertGreater(uniques.boss_lasts(hero, t, 2.5), uniques.boss_lasts(hero, t, 4.0))

    def test_block_lasts_longer_in_front(self):
        self.assertGreater(uniques.blocked({"block_chance": 25}, "boss"), uniques.blocked({"block_chance": 25}, "pack"))
        self.assertEqual(uniques.blocked({}, "boss"), 1)


class Spec(unittest.TestCase):
    """The spec's own tables hold the targets, so nobody has to play the heroes again for it (CI checks that they are current)."""

    def test_every_unique_in_its_band(self):
        text = uniques.SPEC.read_text()
        block = text.split("<!-- power:start -->")[1].split("<!-- power:end -->")[0]
        rows = [[c.strip(" *") for c in line.split("|")[1:-1]] for line in block.splitlines() if line.startswith("| ")][2:]
        self.assertEqual({r[0] for r in rows}, {u["name"] for u in ALL})
        for name, _, _, overall, lines, niche, *_ in rows:
            self.assertTrue(0.90 <= float(overall) <= 1.15, name)
            self.assertTrue(0.90 <= float(lines) <= 1.05, f"{name}: its lines must not be better than a good rare's")
            self.assertLessEqual(float(niche.split()[0]), 1.35, name)

    def test_every_effect_is_written_out(self):
        text = uniques.SPEC.read_text()
        for u in ALL:
            self.assertIn(uniques.words(u), text, u["name"])
            self.assertIn(u["flavour"], text, u["name"])


if __name__ == "__main__":
    unittest.main()
