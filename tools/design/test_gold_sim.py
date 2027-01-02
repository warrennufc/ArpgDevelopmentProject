"""Tests for gold_sim.py: the traders' prices, goods and linings of spec 0016.

    python3 -m unittest tools/design/test_gold_sim.py
"""
import random
import statistics
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gold_sim as gold
import loot_sim as sim
import smith_sim as smith

CHEST = next(b for b in sim.BASES if b["id"] == "plate_chest_b3")


def chest(**more):
    base = sim.rolled_base(CHEST, random.Random(1))
    return {"slot": "chest", "rarity": "magic", "item_level": 25, "need": 21, "base": base, "mods": {"stamina": 7},
            "stats": sim.item_stats(base, {"stamina": 7}, random.Random(1)), **more}


def dressed(**more):
    hero = gold.Customer("warrior")
    hero.level, hero.items = 30, {"chest": chest(**more)}
    hero.worn["chest"] = hero.items["chest"]["stats"]
    return hero


class Data(unittest.TestCase):
    def test_every_number_is_the_one_the_spec_states(self):
        """A change here is a change of the spec: rules 5 to 18 of 0016 name each of these."""
        told = {k: v for k, v in gold.RULES.items() if k not in ("spec", "note")}
        self.assertEqual(told, {
            "price_times": {"common": 1, "magic": 3, "rare": 8},
            "sell_share": 0.2,
            "unique_sells_as": "rare",
            "buy_back_places": 10,
            "shelf": {"common": 3, "magic": 4},
            "lining": {"base_prices": 28, "move_base_prices": 14, "slots": ["head", "chest", "gloves", "boots", "belt"],
                       "finds_compared_with_it": 0,
                       "kinds": {"sheepskin": {"stamina": 2}, "waxed_linen": {"all_res": 3}, "combed_wool": {"life_regen_pct": 0.05}}},
            "food": {"base_prices": 3, "kills": 500,
                     "dishes": {"salt_mutton": {"stamina": 3}, "herb_bannock": {"all_res": 5}, "bone_broth": {"life_regen_pct": 0.1}}}})

    def test_the_avoided_shares_come_from_the_balance_file(self):
        self.assertEqual(gold.AVOIDS, {"warrior": 0.5, "ranger": 0.7, "mage": 0.7})
        self.assertEqual(gold.LIMITS, {0.5: 5.0, 0.7: 8.0})


class Prices(unittest.TestCase):
    def test_the_spec_s_examples(self):
        self.assertEqual([gold.buy_price(r, 60) for r in ("common", "magic", "rare")], [125, 375, 1000])
        self.assertEqual([gold.sell_price(r, 60) for r in ("common", "magic", "rare", "unique")], [25, 75, 200, 200])
        self.assertEqual((gold.buy_price("common", 1), gold.sell_price("common", 1)), (7, 1))
        self.assertEqual([gold.lining_price(level) for level in (15, 30, 60)], [980, 1820, 3500])
        self.assertEqual([gold.move_price(level) for level in (15, 30, 60)], [490, 910, 1750])
        self.assertEqual([gold.food_price(level) for level in (10, 30, 60)], [75, 195, 375])
        self.assertEqual(gold.respec_price(59, 60), 7375)

    def test_no_round_of_buying_and_selling_pays(self):
        for level in range(1, 101):
            self.assertLess(gold.best_loop(level), 0, level)

    def test_the_check_would_find_a_loop(self):
        share = gold.RULES["sell_share"]
        gold.RULES["sell_share"] = 1.1
        try:
            self.assertGreater(gold.best_loop(30), 0)
        finally:
            gold.RULES["sell_share"] = share


class Goods(unittest.TestCase):
    def test_what_lies_on_the_shelf(self):
        for hero_class in sim.CLASSES:
            trader, material = gold.Trader(hero_class, random.Random(2)), sim.CLASSES[hero_class][0]
            for level in (1, 5, 12, 25, 47, 60):
                best = smith.smiths_level(level)
                for _ in range(40):
                    shelf = trader.shelf(level)
                    self.assertEqual([i["rarity"] for i in shelf], ["common"] * 3 + ["magic"] * 4)
                    for item in shelf:
                        base = item["base"]
                        self.assertNotIn(item["slot"], sim.WEAPON_CLASS)
                        self.assertLessEqual(item["need"], level, "he can wear it at once")
                        self.assertTrue(base.get("material", material).startswith(material))
                        if "band" in base:
                            line = gold.LINES[base["slot"], base.get("material")]
                            self.assertEqual(base["band"], max(b["band"] for b in line if b["drop_level"] <= level))
                        self.assertNotIn("skill_level", item["mods"])
                        for name, value in item["mods"].items():
                            free = name == "stamina" and item["slot"] == "chest"  # spec 0005's free tier
                            tiers = [t for t in sim.MODS[name]["tiers"] if t["item_level"] <= best]
                            most = sim.MODS[name]["tiers"][len(tiers) - 1 + free]["max"]
                            self.assertLessEqual(value, most + 1e-9, name)

    def test_the_shelf_changes_with_the_level_and_in_no_other_way(self):
        hero, state = dressed(), {"level": 0, "shelf": [], "worn": {}, "picks": []}
        visit = gold.Visit(hero, gold.Trader("warrior", random.Random(4)), {"gold": 0, "silver": 0}, state, [])
        visit.look_at_shelf()
        first = list(state["shelf"])
        self.assertEqual(len(first), 7)
        for _ in range(3):
            visit.look_at_shelf()
            self.assertTrue(len(state["shelf"]) == 7 and all(a is b for a, b in zip(state["shelf"], first)))
        gone = state["shelf"].pop()
        visit.look_at_shelf()
        self.assertEqual(len(state["shelf"]), 6, "a bought piece leaves a gap")
        hero.level += 1
        visit.look_at_shelf()
        self.assertEqual(len(state["shelf"]), 7)
        self.assertFalse(any(a is b for a in state["shelf"] for b in (*first, gone)))

    def test_a_find_he_replaces_from_the_shelf_gives_its_silver(self):
        for bought, silver in ((True, 0), (False, smith.RULES["silver_from_breaking"]["magic"])):
            hero = dressed(bought=bought)
            visit = gold.Visit(hero, None, {"gold": 0, "silver": 0}, {}, [])
            visit.wear(chest(stats={"armor": 9999, "stamina": 99}, bought=True))
            self.assertEqual(hero.silver, silver)

    def test_a_bought_piece_gives_no_silver_even_after_the_smith(self):
        for bought, silver in ((True, 0), (False, smith.RULES["silver_from_breaking"]["magic"])):
            hero = dressed(bought=bought)
            hero.items["chest"] = smith.Smith("warrior", random.Random(1)).renewed(hero.items["chest"], 35)
            hero.worn["chest"] = hero.items["chest"]["stats"]
            much = {"armor": 9999, "stamina": 99}
            hero.look_at(chest(stats=much))
            self.assertIs(hero.worn["chest"], much)
            self.assertEqual(hero.silver, silver)


class Linings(unittest.TestCase):
    def test_it_adds_its_line_and_belongs_to_the_piece(self):
        plain, lined = dressed(), dressed(lining="sheepskin")
        self.assertEqual(lined.totals()["stamina"] - plain.totals()["stamina"], 2)
        self.assertEqual(lined.totals(("chest", chest()["stats"])), plain.totals(), "a find has none")

    def test_the_smith_keeps_it(self):
        forge = smith.Smith("warrior", random.Random(1))
        item = chest(lining="combed_wool")
        for made in (forge.renewed(item, 40), forge.raised(item), *forge.offers(item, "stamina")):
            self.assertEqual(made["lining"], "combed_wool")

    def test_a_find_is_judged_without_the_lining(self):
        plain, lined = dressed(), dressed(lining="sheepskin")
        visits = [gold.Visit(h, None, {}, {}, []) for h in (plain, lined)]
        new = chest(stats={**chest()["stats"], "stamina": 9})
        self.assertGreater(visits[0].gain(new)[0], 0)
        self.assertAlmostEqual(visits[0].gain(new)[0], visits[1].gain(new)[0], places=12)

    def test_it_moves_to_the_better_piece_for_half_the_price(self):
        hero, spent = dressed(lining="sheepskin"), []
        hero.look_at(chest(stats={"armor": 9999, "stamina": 99}))
        self.assertNotIn("lining", hero.items["chest"])
        keep = 8 * 65
        poor = gold.Visit(hero, None, {"gold": 909 + keep, "silver": 0}, {"worn": {}, "picks": []}, spent)
        poor.move_linings()
        poor.line(99.0, 0.0)
        self.assertEqual(spent, [], "he can't pay, and doesn't buy a new one instead")
        gold.Visit(hero, None, {"gold": 910 + keep, "silver": 0}, {}, spent).move_linings()
        self.assertEqual(spent, [(30, "move", 910)])
        self.assertEqual((hero.items["chest"]["lining"], hero.spare), ("sheepskin", {}))

    def test_one_for_each_piece_and_gold_kept_for_the_smith(self):
        hero, spent = dressed(), []
        visit = gold.Visit(hero, None, {"gold": 1e6, "silver": 0}, {"worn": {}, "picks": []}, spent)
        visit.line(0.0, 20.0)
        self.assertEqual(spent, [], "he has worn it for no time yet")
        visit.line(20.0, 20.0)
        visit.line(40.0, 20.0)
        self.assertEqual(spent, [(30, "lining", 1820)])
        poor = gold.Visit(dressed(), None, {"gold": 1820 + 8 * 65 - 1, "silver": 0}, {"worn": {}, "picks": []}, spent)
        poor.line(0.0, 0.0)
        self.assertEqual(len(spent), 1)

    def test_weapons_and_jewellery_are_never_lined(self):
        hero, spent = dressed(), []
        weapon = next(b for b in sim.BASES if b["id"] == "two_hand_axe_b3")
        hero.items |= {p: {**chest(), "slot": p, "base": weapon} for p in ("two_hand_axe", "ring_1", "ring_2", "amulet")}
        visit = gold.Visit(hero, None, {"gold": 1e6, "silver": 0}, {"worn": {}, "picks": []}, spent)
        visit.line(0.0, 0.0)
        self.assertEqual([p for p, i in hero.items.items() if i.get("lining")], ["chest"])


class Stories(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        jobs = [(c, i) for c in sim.CLASSES for i in range(3)]
        cls.found = {kind: [gold.watched((*job, kind)) for job in jobs] for kind in ("none", "average", "hoarder")}

    def test_who_never_buys_is_spec_0012_s_patient_player(self):
        other = smith.watched(("warrior", 0, "patient"))
        hero = self.found["none"][0]
        self.assertEqual(hero["log"], other["log"])
        self.assertEqual(hero["purse"], other["purse"])

    def test_every_coin_is_counted(self):
        for heroes in self.found.values():
            for h in heroes:
                left = sum(e[2] for e in h["income"]) - sum(e[2] for e in h["spent"])
                self.assertAlmostEqual(h["purse"]["gold"], left, places=3)
                self.assertGreaterEqual(min(h["held"].values()), 0)

    def test_the_average_hero_ends_with_15_to_35_percent(self):
        self.assertGreater(gold.share_left(self.found["average"]), 0.15)
        self.assertLess(gold.share_left(self.found["average"]), 0.35)
        self.assertGreater(gold.share_left(self.found["none"]), 0.6)

    def test_meals_last_for_kills(self):
        for h in self.found["average"]:
            meals = sum(e[1] == "food" for e in h["spent"])
            self.assertTrue(9 <= meals <= len(h["log"]) / gold.RULES["food"]["kills"] + 1, meals)

    def test_each_lining_is_best_for_somebody_and_bannock_for_the_last_acts(self):
        best = {k: set() for k in gold.RULES["lining"]["kinds"]}
        for cls in sim.CLASSES:
            for level in gold.CHECKED:
                best[max(best, key=lambda k: gold.probed(self.found["average"], k, level, None, cls))].add((cls, level))
        self.assertTrue(all(best.values()), best)
        for level in (45, 60):
            worth = [gold.probed(self.found["average"], dish, level, 0.5) for dish in ("herb_bannock", "salt_mutton")]
            self.assertGreater(worth[0], worth[1], level)

    def test_nothing_is_stronger_than_the_limits(self):
        for kind in gold.RULES["lining"]["kinds"]:
            for share, most in gold.LIMITS.items():
                for level in gold.CHECKED:
                    self.assertLess(gold.rooted(gold.probed(self.found["average"], kind, level, share)), most + 0.5, (kind, level))
        for dish in gold.RULES["food"]["dishes"]:
            self.assertLess(gold.rooted(gold.probed(self.found["average"], dish, 30, 0.7)), 3.5, dish)

    def test_the_check_would_find_a_lining_that_is_too_strong(self):
        found = {"none": self.found["none"], "average": [{**h, "probes": {lv: {k: 10 * v for k, v in row.items()} for lv, row in
                                                          h["probes"].items()}} for h in self.found["average"]]}
        self.assertTrue(any("sheepskin" in line for line in gold.over_limits(found)))

    def test_buying_takes_nothing_from_the_smith(self):
        deals = {kind: statistics.mean(h["smithed"] for h in self.found[kind]) for kind in self.found}
        self.assertGreater(deals["average"], 0.85 * deals["none"])

    def test_the_hoarder_cannot_buy_more_than_five_places(self):
        for h in self.found["hoarder"]:
            self.assertLessEqual(max(h["lined"].values()), 5)
            self.assertEqual(h["lined"][49], 0)


if __name__ == "__main__":
    unittest.main()
