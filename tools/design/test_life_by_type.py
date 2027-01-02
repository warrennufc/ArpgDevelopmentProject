"""Tests for life_by_type.py: fundamentals 05, and that it agrees with docs 01 and 02 and with spec 0010's total.

    python3 -m unittest tools/design/test_life_by_type.py
"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import life_by_type as life
import loot_sim as sim

CLASSES = ("warrior", "ranger", "mage")
NONE = {t: 0 for t in life.TYPES[1:]}


def bare(**more):
    return {"life": 1000, "barrier": 0, "armor": 0, "dodge": 0, "block": 0, "resist": dict(NONE)} | more


class Watched(sim.Hero):
    def sheet(self, t):
        return super().sheet(t) | {"raw": dict(t)}


class Life(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.resists = life.resistances()
        # The same heroes once more, straight from what they wear, so that no two resistances can change places unseen.
        runs = [sim.play((c, seed, 60), hero_type=Watched)[1] for c in CLASSES for seed in range(life.HEROES)]
        cls.worn = {lv: {t: [min(75, run[lv]["raw"].get(t + "_res", 0)) for run in runs] for t in life.TYPES[1:]} for lv in (30, 60)}

    def hero(self, cls, level=60, targe=False):
        return life.average_hero(cls, level, self.resists, targe)

    def test_doc_01_s_examples(self):
        for cls, plain, slam in (("warrior", 2322, 1874), ("ranger", 2138, 1558), ("mage", 1872, 1872)):
            self.assertAlmostEqual(life.life_against(self.hero(cls), "physical", 60), plain, delta=1)
            self.assertAlmostEqual(life.life_against(self.hero(cls), "physical", 60, "boss"), slam, delta=1)
        targe = self.hero("warrior", targe=True)
        self.assertEqual(targe["block"], 26)
        self.assertAlmostEqual(life.life_against(targe, "physical", 60, "boss"), 2379, delta=2)

    def test_doc_02_s_blow_on_a_warrior_with_a_targe(self):
        hero = bare(armor=134.6, block=22)
        self.assertAlmostEqual(life.mob_hit(30), 38.4, delta=0.05)
        whole, blocked = (life.removed(hero, "physical", 38.4 * k) for k in (1, 0.3))
        self.assertAlmostEqual(100 * whole, 37.1, delta=0.1)
        self.assertAlmostEqual(100 * blocked, 63.0, delta=0.1)
        chance = life.blocks(hero)
        by_hand = ((1 - chance) * 24.2 + chance * 4.3) / 38.4
        self.assertAlmostEqual(life.gets_through(hero, "physical", 30), by_hand, delta=0.002)

    def test_a_new_hero_shows_his_life_five_times(self):
        for cls in CLASSES:
            for kind in life.TYPES:
                self.assertAlmostEqual(life.life_against(self.hero(cls, 1), kind, 1), 100)

    def test_the_caps(self):
        def fire(resist, **more):
            return life.life_against(bare(resist=NONE | {"fire": resist}, **more), "fire", 30)
        self.assertAlmostEqual(fire(200), fire(75))
        self.assertAlmostEqual(fire(200), 4000)
        self.assertAlmostEqual(fire(200, raised_cap=50), 10000)
        self.assertLess(fire(-20), 1000)
        self.assertAlmostEqual(life.life_against(bare(barrier=5000), "chaos", 30), 2000)
        for defence in ("armor", "dodge"):
            self.assertLess(life.life_against(bare(**{defence: 1e12}), "physical", 30), 10000.1)
        self.assertLess(life.blocks(bare(block=1e12)), 0.9001)

    def test_more_defence_never_hurts(self):
        for kind in life.TYPES:
            for key in ("life", "barrier", "armor", "dodge", "block"):
                seen = [life.life_against(bare(armor=50, block=10) | {key: v}, kind, 30) for v in (20, 200, 900, 3000)]
                self.assertEqual(seen, sorted(seen), (kind, key))

    def test_what_each_defence_reaches(self):
        for role, dodged in (("chaser", True), ("bruiser", False)):
            one = life.life_against(bare(dodge=300), "fire", 30, role)
            self.assertEqual(one > 1000.01, dodged, "heavy blows are never dodged")
        self.assertAlmostEqual(life.life_against(bare(armor=300), "chaos", 30), 1000, msg="Armor is for Physical only")
        self.assertGreater(life.life_against(bare(block=30), "chaos", 30), 1000, "Block works on every type")

    def blend(self, hero, level):
        """The total of spec 0010 from the five numbers, each type weighted as the act brings it."""
        share = sim.RULES["acts"][sim.act_of(level)]["elemental_share_pct"] / 100
        kinds = life.TYPES[1:] if level >= sim.ASSUMED["chaos_from"] else life.TYPES[1:4]
        parts = {"physical": 1 - share} | {k: share / len(kinds) for k in kinds}
        return 1 / sum(part / life.life_against(hero, kind, level) for kind, part in parts.items())

    def test_the_five_agree_with_the_sheet_s_total(self):
        for cls in CLASSES:
            for level in life.LEVELS:
                hero = self.hero(cls, level)
                self.assertAlmostEqual(self.blend(hero, level) / life.toughness(hero, level), 1, delta=0.001)

    def test_with_a_targe_the_total_reads_a_little_low(self):
        gaps = [self.blend(h, lv) / life.toughness(h, lv) - 1 for lv in life.LEVELS for h in [self.hero("warrior", lv, True)]]
        self.assertTrue(all(0.02 <= g <= 0.05 for g in gaps), gaps)

    def test_the_split_makes_the_average_hero_s_resistance(self):
        for level in (15, 30, 60):
            kinds = life.TYPES[1:] if level >= sim.ASSUMED["chaos_from"] else life.TYPES[1:4]
            mean = sum(self.resists[level][k] for k in kinds) / len(kinds)
            self.assertAlmostEqual(mean, life.expected("resistance_pct", level), delta=1.0)

    def test_each_resistance_guards_its_own_type(self):
        level = 60
        hero = self.hero("mage", level)
        for kind, values in self.worn[level].items():
            mean = sum(values) / len(values)
            self.assertAlmostEqual(life.pool(hero) / life.life_against(hero, kind, level), 1 - mean / 100, places=6, msg=kind)
        one = bare(resist=NONE | {"lightning": 50})
        self.assertEqual([round(life.life_against(one, k, 30)) for k in life.TYPES], [1000, 1000, 1000, 2000, 1000])

    def test_the_weak_spot(self):
        def mark(level, *numbers):
            return life.weak_spot(dict(zip(life.TYPES, numbers)), level)
        self.assertEqual(sim.ASSUMED["chaos_from"], 30)
        self.assertEqual(mark(29, 300, 200, 210, 220, 100), "fire", "no Chaos before enemies use it")
        self.assertEqual(mark(30, 300, 200, 210, 220, 100), "chaos")
        self.assertEqual(mark(30, 100.2, 200, 210, 99.9, 100), "physical", "a tie as shown")
        self.assertIsNone(mark(30, 100, 100, 100, 100, 100))
        self.assertIsNone(mark(10, 100, 100, 100, 100, 90))

    def test_the_page_says_what_the_sums_say(self):
        def blows(cls, kind, level):
            return life.life_against(self.hero(cls, level), kind, level) / life.mob_hit(level)
        page, at = life.PAGE.read_text(), {lv: self.resists[lv]["chaos"] for lv in (30, 38, 45, 60)}
        others = [self.resists[30][k] for k in ("fire", "frost", "lightning")]
        targe, ranger = self.hero("warrior", 60, True), self.hero("ranger", 60)
        none = sum(x == 0 for x in self.worn[30]["chaos"])
        heavy, plain = (life.number(life.life_against(ranger, "physical", 60, role)) for role in ("bruiser", "chaser"))
        ten = [life.number(life.life_against(self.hero("warrior", 10), k, 10)) for k in life.TYPES]
        for sentence in (
                f"has {at[30]:.1f}% against {min(others):.0f} to {max(others):.0f}% for the others",
                f"{blows('warrior', 'chaos', 30):.0f} Chaos blows but {blows('warrior', 'physical', 30):.0f} Physical ones",
                f"One average resistance ({life.expected('resistance_pct', 30):.0f}%)",
                f"{int(100 * none / (3 * life.HEROES))}% of heroes have none yet at level 30",
                f"about {at[38]:.0f}% at level 38, {at[45]:.0f}% at 45 and {at[60]:.0f}% at 60",
                f"drops at item level {sim.MODS['chaos_res']['tiers'][0]['item_level']}",
                f"before level {sim.ASSUMED['chaos_from']}",
                f"{plain} becomes {heavy}", f"Heavy blows can't be dodged: {heavy}.",
                f"hits for {life.mob_hit(60):.0f}. About {blows('ranger', 'physical', 60):.0f} such blows",
                f"shows {ten[0]} against {ten[3]} to {ten[1]} for the elements and {ten[4]} for Chaos",
                f"{self.hero('mage', 60)['barrier']:.0f} for the level 60 Mage",
                f"level 60: {life.number(life.toughness(targe, 60))}, and {life.number(self.blend(targe, 60))} by the exact rule"):
            self.assertIn(sentence, page)

    def test_the_page_is_up_to_date(self):
        self.assertEqual(life.updated(life.tables(self.resists)), life.PAGE.read_text())


if __name__ == "__main__":
    unittest.main()
