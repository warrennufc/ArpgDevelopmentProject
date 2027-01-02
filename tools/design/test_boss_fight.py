"""Tests for boss_fight.py: the rules and numbers of spec 0018.

    python3 -m unittest tools/design/test_boss_fight.py
"""
import math
import random
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import boss_fight as b

DOC_04 = (b.ROOT / "docs" / "design" / "fundamentals" / "04-balance-targets.md").read_text()


def doc_rows(start):
    """The cells of every table row of doc 04 that begins like this."""
    return [[c.strip() for c in line.strip("|\n ").split("|")] for line in DOC_04.splitlines() if line.startswith(start)]


class TheHero(unittest.TestCase):
    def test_he_is_the_hero_of_doc_04(self):
        """Life, barrier and the whole boss fight without pause come out as simulate.gd wrote them."""
        for level in (8, 15, 23, 38, 53, 60):
            row = doc_rows(f"| {level} | ")
            life, barrier = next((float(r[1]), float(r[5].rstrip("%"))) for r in row if len(r) == 8 and r[3].endswith("%"))
            mage = b.build_hero("mage", level)
            self.assertAlmostEqual(mage["life"], life, delta=1)
            self.assertAlmostEqual(100 * mage["barrier"] / mage["life"], barrier, delta=0.6)
        for act, level in (("1", 8), ("2", 23), ("3", 38), ("4", 53)):
            for cls in b.CLASSES:
                row = next(r for r in doc_rows(f"| {act} (level {level}) | {cls.capitalize()} |") if "s" in r[6] and "to" in r[7])
                self.assertAlmostEqual(b.nonstop(cls, level), float(row[6].split()[0]), delta=2.0)

    def test_every_boss_fits_the_time_doc_04_gives_it(self):
        for act in b.T["acts"]:
            low, high = b.T["targets"]["boss_time_to_kill_seconds"][act]
            for cls in b.CLASSES:
                self.assertTrue(low <= b.nonstop(cls, b.boss_level(act)) <= high, (act, cls))


class HerAttacks(unittest.TestCase):
    def test_warnings(self):
        base = b.T["life"]["base_in_reference_hits"] * b.reference_hit(b.boss_level())
        for name, a in b.ATTACKS.items():
            self.assertGreaterEqual(a["warn"], b.LEAST_WARNING[a["weight"]], name)
            self.assertEqual(a["weight"] == "heavy", a["times"] > 1, name)
            self.assertGreater(a["times"] * b.boss_hit(b.boss_level()) / base, 0.15, name)  # so each one must warn

    def test_an_average_player_walks_out_of_everything(self):
        for name, a in b.ATTACKS.items():
            self.assertLessEqual(b.ASSUMED["reaction"] + b.own_windup(a) + b.walk_out(a["out"]), a["warn"], name)
            self.assertLessEqual(a["out"], 4.0, name)  # a 5 m Leap clears it

    def test_the_floor_stays_free(self):
        for name, a in b.ATTACKS.items():
            self.assertLessEqual(b.floor_share(a["shape"]), 0.25, name)
        rx, ry = b.arena()["radii"]
        self.assertGreaterEqual(2 * min(rx, ry), 28)

    def test_two_blows_never_kill_a_full_hero(self):
        two = 2 * max(a["times"] for a in b.ATTACKS.values())
        for act in b.T["acts"]:
            level = b.boss_level(act)
            self.assertLess(two * b.boss_hit(level), b.build_hero("ranger", level)["life"], act)

    def test_every_attack_reaches_who_it_is_chosen_for(self):
        arc = b.ATTACKS["Low Claw"]
        self.assertLessEqual(arc["fits"][1], arc["shape"][1])
        self.assertLessEqual(b.ATTACKS["Hull Drop"]["fits"][1], b.ATTACKS["Hull Drop"]["shape"][1])
        self.assertLessEqual(b.ATTACKS["Oars"]["fits"][1], b.ATTACKS["Oars"]["shape"][3])
        for metres in (0, 3, 5.5, 6, 10, 14.5, 30):  # something known from the start fits everywhere
            self.assertTrue(any(a["fits"][0] <= metres <= a["fits"][1] and a["phase"] == 1 for a in b.ATTACKS.values()), metres)

    def test_keel_run_takes_as_long_as_the_way(self):
        self.assertEqual(b.contact("Keel Run", 9.5), (0.5, 9.5 / 14))
        rows = list(b.turns(True, until=30.0))
        run, after = next((a, c) for a, c in zip(rows, rows[1:]) if a[0] == "Keel Run")
        self.assertAlmostEqual(run[2] - run[1], 1.6 + 9.5 / 14)
        self.assertIn(after[0], ("Low Claw", "High Claw", "Hull Drop"))  # she stands where he stood

    def test_only_a_pair_cuts_a_rest(self):
        for ranged in (False, True):
            rows, pairs = list(b.turns(ranged, 0.0, until=300.0)), set()
            for one, two in zip(rows, rows[1:]):
                a = b.ATTACKS[one[0]]
                if one[3] - one[2] < a["rest"] - 1e-9:
                    self.assertEqual((two[0], two[1]), (a["after"], one[2]))
                    pairs.add((one[0], two[0]))
                else:
                    self.assertGreaterEqual(two[1] - one[3], 0.2 - 1e-9)  # she turns before the next attack
            self.assertEqual(pairs, {("Net", "Keel Run")} if ranged else {("Low Claw", "High Claw")})

    def test_rhythm(self):
        for ranged in (False, True):
            rows = list(b.turns(ranged, 60.0, until=300.0))
            self.assertGreaterEqual(rows[0][1], b.RULES["first_blow_after"])
            used = {}
            for before, now in zip(rows, rows[1:]):
                self.assertGreaterEqual(now[1], before[3] - 1e-9)  # one attack at a time
                self.assertGreaterEqual(now[2] - before[2], b.RULES["blow_gap"] - 1e-9)
            for name, start, _, _ in rows:
                if name in used:
                    self.assertGreaterEqual(start - used[name], b.ATTACKS[name]["cooldown"] - 1e-9)
                used[name] = start
                self.assertTrue(name != "Oars" or start >= 60 + b.RULES["phase_change"])
            for phase in (1, 2):
                v = b.pace(ranged, phase)
                self.assertLessEqual(v["window_gap"], 12)
                self.assertTrue(0.8 <= v["share"] <= 1.2, v)

    def test_near_and_far_cost_about_the_same(self):
        for phase in (1, 2):
            near, far = b.pace(False, phase)["share"], b.pace(True, phase)["share"]
            self.assertTrue(0.8 <= far / near <= 1.0, (near, far))


class TheFight(unittest.TestCase):
    def test_standing_still_loses_and_good_play_wins(self):
        for cls in b.CLASSES:
            self.assertEqual(b.trial(cls, "stands", fights=200)["win"], 0)
            new, average, good = (b.trial(cls, p, fights=300)["win"] for p in ("new", "average", "good"))
            self.assertLess(new, average)
            self.assertGreaterEqual(average, 0.5)
            self.assertGreaterEqual(good, 0.95)

    def test_phase_change_waits_for_the_attack_and_then_she_rests(self):
        rows = list(b.turns(False, 30.0, until=60.0))
        first = next(i for i, r in enumerate(rows) if r[1] >= 30)
        self.assertGreaterEqual(rows[first][1] - rows[first - 1][3], b.RULES["phase_change"] - 1e-9)

    def test_dice_are_fixed(self):
        self.assertEqual(b.trial("ranger", "new", fights=50), b.trial("ranger", "new", fights=50))

    def test_tries(self):
        wins, needs = b.tries("warrior", learns=0.0, fights=100)
        self.assertEqual(len(set(wins)), 1)
        self.assertAlmostEqual(needs, 1 / wins[0], delta=0.1)

    def test_a_blow_that_never_comes(self):
        hero = b.build_hero("warrior", 15)
        safe = {"attacks": 1.0, "light": 1.0, "heavy": 1.0}
        result = b.fight(hero, safe, random.Random(1), 15)
        self.assertTrue(result["won"] and result["blows"] == 0 and math.isclose(result["life"], 1.0))


class TheSpec(unittest.TestCase):
    def test_every_block_stands_in_it_once(self):
        text = b.SPEC.read_text()
        for name in b.BLOCKS:
            self.assertEqual(len(re.findall(f"<!-- /?boss:{name} -->", text)), 2, name)


if __name__ == "__main__":
    unittest.main()
