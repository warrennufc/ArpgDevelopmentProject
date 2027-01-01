"""Tests for loot_sim.py: spec 0005's drop rules and the hero who wears the loot.

    python3 -m unittest tools/design/test_loot_sim.py
"""
import collections
import importlib.util
import json
import random
import unittest
from pathlib import Path

_spec = importlib.util.spec_from_file_location("loot_sim", Path(__file__).with_name("loot_sim.py"))
sim = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(sim)


class Recorder(sim.Shop):
    """Keeps what every item was made of."""

    def __init__(self, *args):
        super().__init__(*args)
        self.made = []

    def pool(self, base, item_level, maker, rarity="rare"):
        self.made.append((base, item_level, []))
        return super().pool(base, item_level, maker, rarity)

    def roll(self, mod_id, slot, item_level):
        value = super().roll(mod_id, slot, item_level)
        self.made[-1][2].append((mod_id, value[0]))
        return value


def drops(hero_class, level, count, rank="normal", at_least=""):
    shop = Recorder(hero_class, random.Random(7))
    return shop, [shop.item(level, rank, at_least) for _ in range(count)]


class DropRules(unittest.TestCase):
    def test_nothing_drops_above_its_item_level(self):
        for level in (1, 12, 30, 47):
            shop, _ = drops("warrior", level, 3000, "boss", "rare")
            self.assertGreater(len(shop.made), 200)
            for base, item_level, mods in shop.made:
                self.assertEqual(item_level, level + 2, "a boss drops two levels up")
                self.assertLessEqual(base["drop_level"], item_level)
                for mod_id, _value in mods:
                    self.assertLessEqual(sim.MODS[mod_id]["tiers"][0]["item_level"], item_level, mod_id)

    def test_a_rare_has_three_to_five_different_mods_and_three_of_a_kind_at_most(self):
        shop, _ = drops("ranger", 60, 4000, at_least="rare")
        for _base, _level, mods in shop.made:
            ids = [m for m, _ in mods]
            self.assertIn(len(ids), (3, 4, 5))
            self.assertEqual(len(ids), len(set(ids)))
            kinds = collections.Counter(sim.MODS[m]["type"] for m in ids)
            self.assertLessEqual(max(kinds.values()), 3)

    def test_mods_only_roll_on_their_slots_and_classes(self):
        shop, _ = drops("mage", 60, 4000, at_least="rare")
        for base, _level, mods in shop.made:
            for mod_id, _value in mods:
                mod = sim.MODS[mod_id]
                self.assertIn(base["slot"], mod["slots"])
                if base["slot"] not in ("ring", "amulet", "belt"):
                    self.assertIn(mod["class"] or "mage", ("mage",))

    def test_common_items_have_no_mods_and_rarity_follows_the_spec(self):
        shop, _ = drops("warrior", 40, 40000)
        share = collections.Counter(len(mods) for _, _, mods in shop.made)
        total = sum(share.values())
        self.assertAlmostEqual(share[0] / total, 0.68, delta=0.02)
        self.assertAlmostEqual((share[1] + share[2]) / total, 0.25, delta=0.02)

    def test_a_hero_only_gets_armour_led_by_his_own_material(self):
        for hero_class, row in sim.CLASSES.items():
            shop, _ = drops(hero_class, 60, 3000)
            for base, _level, _mods in shop.made:
                if "material" in base:
                    self.assertTrue(base["material"].startswith(row[0]), base["material"])


    def test_better_mobs_drop_better_items(self):
        shares = []
        for rank in ("normal", "magic", "rare", "boss"):
            shop, _ = drops("warrior", 40, 20000, rank)
            shares.append(sum(len(mods) >= 3 for _, _, mods in shop.made) / len(shop.made))
        # (6.5 + 0.5) x the multiplier, over the new total of all four weights.
        for share, times in zip(shares, (1, 1.5, 2.5, 4)):
            self.assertAlmostEqual(share, 7 * times / (68 + 32 * times), delta=0.015)

    def test_the_newest_band_drops_most(self):
        shop, _ = drops("warrior", 60, 40000)
        bands = collections.Counter(b["band"] for b, _, _ in shop.made if b["slot"] == "chest")
        total, newest = sum(bands.values()), max(bands)
        self.assertAlmostEqual(bands[newest] / total, 0.6, delta=0.04)
        self.assertAlmostEqual(bands[newest - 1] / total, 0.3, delta=0.04)

    def test_half_the_armour_is_his_own_material(self):
        for level, own in ((40, 0.5), (8, 0.5 / 0.7)):  # no hybrids yet at level 8, so their share is spread
            shop, seen = Recorder("mage", random.Random(3)), collections.Counter()
            for _ in range(20000):
                base, _maker = shop.base(level)
                if base and "material" in base:
                    seen[base["material"] == "runecloth"] += 1
            self.assertAlmostEqual(seen[True] / sum(seen.values()), own, delta=0.02)

    def test_a_boss_s_sure_rares_are_always_for_his_class(self):
        for hero_class, row in sim.CLASSES.items():
            for level in (5, 17, 62):  # before hybrids, and after two of the act bosses
                shop, armour = Recorder(hero_class, random.Random(5)), collections.Counter()
                for _ in range(4000):
                    base, maker = shop.base(level, for_class=True)
                    self.assertEqual(maker, hero_class)
                    self.assertEqual(base.get("class", hero_class), hero_class)
                    if "material" in base:
                        armour[base["material"] == row[0]] += 1
                    self.assertTrue(base.get("material", row[0]).startswith(row[0]))
                share = 1 if level < 11 else 0.5 / 0.8  # his own material against his hybrids, as for any other drop
                self.assertAlmostEqual(armour[True] / sum(armour.values()), share, delta=0.04)

    def test_a_strong_mod_asks_for_a_higher_level(self):
        _, items = drops("warrior", 60, 4000, at_least="rare")
        needs = [i["need"] for i in items if i]
        self.assertLessEqual(max(needs), 62)
        self.assertGreater(len(set(needs)), 5)
        shop = sim.Shop("warrior", random.Random(1))
        self.assertEqual({shop.roll("stamina", "chest", 1)[1] for _ in range(20)}, {1}, "the boost is free")


class Items(unittest.TestCase):
    def test_flat_defence_is_added_before_the_percent(self):
        base = {"slot": "chest", "implicit": {"armor": 100}}
        stats = sim.item_stats(base, {"armor_flat": 20, "defence_pct": 50}, random.Random(1))
        self.assertAlmostEqual(stats["armor"], 180)

    def test_weapon_damage_and_crit_are_local(self):
        base = {"slot": "two_hand_axe", "implicit": {}, "damage": [10, 20], "base_crit_pct": 5}
        stats = sim.item_stats(base, {"weapon_damage_pct": 100, "crit_chance": 4}, random.Random(1))
        self.assertAlmostEqual(stats["weapon"], 30)
        self.assertAlmostEqual(stats["crit"], 9, msg="points, not a percent of the 5")
        self.assertNotIn("crit_chance", stats, "it must not count twice")

    def test_a_skeans_own_crit_and_its_mod_add_up(self):
        base = {"slot": "dagger", "implicit": {"crit_chance": 2}, "damage": [4, 8], "base_crit_pct": 7.5}
        stats = sim.item_stats(base, {"crit_chance": 3}, random.Random(1))
        self.assertAlmostEqual(stats["crit"], 12.5)
        self.assertNotIn("crit_chance", stats)

    def test_a_staff_doubles_the_mod_and_nothing_is_halved_twice(self):
        base = {"slot": "amulet", "implicit": {}}
        stats = sim.item_stats(base, {"spell_damage_pct": 10}, random.Random(1))
        self.assertAlmostEqual(stats["spell_damage_pct"], 10, msg="the gear files hold the final number (#155)")
        shop = sim.Shop("mage", random.Random(1))
        top = max(t["max"] for t in sim.MODS["spell_damage_pct"]["tiers"] if t["item_level"] <= 60)
        rolls = [shop.roll("spell_damage_pct", "staff", 60)[0] for _ in range(2000)]
        self.assertLessEqual(max(rolls), 2 * top)
        self.assertGreater(max(rolls), top)

    def test_spell_damage_is_worth_nothing_to_a_warrior(self):
        for hero_class, counts in (("warrior", False), ("ranger", False), ("mage", True)):
            hero = sim.Hero(hero_class)
            gain = hero.score(hero.totals(("amulet", {"spell_damage_pct": 20}))) - hero.score(hero.totals())
            self.assertEqual(gain > 0, counts, hero_class)


class Heroes(unittest.TestCase):
    def test_a_new_hero_has_a_plain_weapon_and_nothing_else(self):
        for hero_class in sim.CLASSES:
            hero = sim.Hero(hero_class)
            sheet = hero.sheet(hero.totals())
            self.assertAlmostEqual(sheet["weapon"], 1.0)
            for key in ("main_attribute", "stamina", "armor", "dodge", "mana_barrier", "resistance_pct"):
                self.assertEqual(sheet[key], 0, key)

    def test_he_wears_what_helps_and_leaves_the_rest(self):
        hero = sim.Hero("warrior")
        good = {"slot": "chest", "need": 1, "stats": {"armor": 40, "stamina": 5}}
        hero.look_at(good)
        self.assertIs(hero.worn["chest"], good["stats"])
        hero.look_at({"slot": "chest", "need": 1, "stats": {"armor": 10}})
        self.assertIs(hero.worn["chest"], good["stats"])
        hero.look_at({"slot": "chest", "need": 1, "stats": {"armor": 41, "stamina": 5}})
        self.assertIs(hero.worn["chest"], good["stats"], "not worth the swap")

    def test_an_item_for_later_waits_in_the_bag(self):
        hero = sim.Hero("ranger")
        hero.look_at({"slot": "chest", "need": 2, "stats": {"dodge": 40}})
        self.assertNotIn("chest", hero.worn)
        hero.level_up()
        self.assertIn("chest", hero.worn)

    def test_the_second_ring_takes_the_empty_finger(self):
        hero = sim.Hero("mage")
        for value in (10, 8):
            hero.look_at({"slot": "ring", "need": 1, "stats": {"intellect": value}})
        self.assertEqual(sorted(hero.worn[p]["intellect"] for p in ("ring_1", "ring_2")), [8, 10])

    def test_every_skill_point_counts_even_naked(self):
        hero = sim.Hero("warrior")
        hero.level = 60
        sheet = hero.sheet(hero.totals())
        self.assertAlmostEqual(sheet["main_attribute"], 29.5)
        self.assertAlmostEqual(sheet["stamina"], 19.47)

    def test_the_same_seed_plays_the_same_hero(self):
        self.assertEqual(sim.play(("mage", 3, 15)), sim.play(("mage", 3, 15)))

    def test_a_better_hero_scores_higher(self):
        hero = sim.Hero("warrior")
        bare = hero.score(hero.totals())
        for stat in ("armor", "stamina", "strength", "attack_speed_pct", "crit_damage", "fire_res", "life_regen_pct", "life_on_hit_pct"):
            self.assertGreater(hero.score(hero.totals(("chest", {stat: 20}))), bare, stat)


class LifeRegen(unittest.TestCase):
    """#324: worth picking in every act, never enough to out-heal the pack."""

    def test_a_full_set_is_worth_about_the_same_at_every_level(self):
        for hero_class in sim.CLASSES:
            found = [sim.play((hero_class, i, 53)) for i in range(12)]
            for level in (8, 23, 38, 53):
                for avoided, most in ((0, 20), (50, 35)):
                    gains = sorted(seen[level][f"regen_set_{avoided}"] for _, seen in found)
                    self.assertTrue(5 <= gains[len(gains) // 2] <= most, f"{hero_class} {level} {avoided}: {gains}")


class LifeOnHit(unittest.TestCase):
    """#335: a share of life once per attack; worth picking, never enough to out-heal the pack."""

    def test_a_full_set_is_worth_about_the_same_at_every_level(self):
        for hero_class in sim.CLASSES:
            found = [sim.play((hero_class, i, 53)) for i in range(12)]
            for level in (8, 23, 38, 53):
                for avoided, most in ((0, 25), (50, 35)):
                    gains = sorted(seen[level][f"on_hit_set_{avoided}"] for _, seen in found)
                    self.assertTrue(5 <= gains[len(gains) // 2] <= most, f"{hero_class} {level} {avoided}: {gains}")

    def test_a_faster_weapon_heals_more_often_up_to_twice_a_second(self):
        self.assertAlmostEqual(sim.heals_a_second("warrior", 0), 1 / 0.85)
        self.assertAlmostEqual(sim.heals_a_second("ranger", 20), 1.2 / 0.65)
        self.assertAlmostEqual(sim.heals_a_second("ranger", 100), 2, msg="two heals a second at most")
        hero = sim.Hero("warrior")
        bare = hero.lasts(hero.totals())
        self.assertGreater(hero.lasts(hero.totals(("gloves", {"life_on_hit_pct": 0.2}))), bare)

    def test_the_old_flat_roll_is_gone(self):
        self.assertNotIn("life_on_hit", sim.MODS)
        self.assertLessEqual(sim.best_roll("life_on_hit_pct", 100), 0.25)


class Files(unittest.TestCase):
    def test_the_hero_in_the_file_has_every_level(self):
        hero = json.loads(sim.RULES_FILE.read_text())["expected_hero"]
        for key, values in hero.items():
            if key != "note":
                self.assertEqual(len(values), len(sim.LEVELS), key)


if __name__ == "__main__":
    unittest.main()
