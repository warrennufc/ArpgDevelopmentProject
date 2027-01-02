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


class Prices(unittest.TestCase):
    def test_the_spec_s_examples(self):
        self.assertEqual([gold.buy_price(r, 60) for r in ("common", "magic", "rare")], [125, 375, 1000])
        self.assertEqual([gold.sell_price(r, 60) for r in ("common", "magic", "rare", "unique")], [25, 75, 200, 200])
        self.assertEqual((gold.buy_price("common", 1), gold.sell_price("common", 1)), (7, 1))
        self.assertEqual([gold.lining_price(level) for level in (15, 30, 60)], [980, 1820, 3500])
        self.assertEqual([gold.food_price(level) for level in (10, 30, 60)], [50, 130, 250])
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
    def test_it_adds_its_line_and_goes_with_the_piece(self):
        plain, lined = dressed(), dressed(lining="sheepskin")
        self.assertEqual(lined.totals()["stamina"] - plain.totals()["stamina"], 3)
        self.assertEqual(lined.totals(("chest", chest()["stats"])), plain.totals(), "a find has none")

    def test_the_smith_keeps_it(self):
        forge = smith.Smith("warrior", random.Random(1))
        item = chest(lining="combed_wool")
        for made in (forge.renewed(item, 40), forge.raised(item), *forge.offers(item, "stamina")):
            self.assertEqual(made["lining"], "combed_wool")

    def test_one_for_each_piece_and_gold_kept_for_the_smith(self):
        hero, spent = dressed(), []
        purse = {"gold": 1e6, "silver": 0}
        visit = gold.Visit(hero, None, purse, {"worn": {}}, spent)
        visit.line(0.0, 20.0)
        self.assertEqual(spent, [], "he has worn it for no time yet")
        visit.line(20.0, 20.0)
        visit.line(40.0, 20.0)
        self.assertEqual(spent, [(30, "lining", 1820)])
        poor = gold.Visit(dressed(), None, {"gold": 1820 + 8 * 65 - 1, "silver": 0}, {"worn": {}}, spent)
        poor.line(0.0, 0.0)
        self.assertEqual(len(spent), 1)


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

    def test_buying_takes_nothing_from_the_smith(self):
        deals = {kind: statistics.mean(h["smithed"] for h in self.found[kind]) for kind in self.found}
        self.assertGreater(deals["average"], 0.85 * deals["none"])

    def test_the_hoarder_cannot_buy_a_leap(self):
        count = [sum(e[1] == "lining" for e in h["spent"]) for h in self.found["hoarder"]]
        self.assertLessEqual(max(count), 12, "at most five at once, then only for pieces he has changed")


if __name__ == "__main__":
    unittest.main()
