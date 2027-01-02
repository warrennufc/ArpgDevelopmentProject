"""Tests for rank_fight.py: the rules and limits of spec 0019.

    python3 -m unittest tools/design/test_rank_fight.py
"""
import colorsys
import itertools
import json
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rank_fight as ranks

REACTION = 0.35  # an average player, spec 0007
# Pairs refused for what they ask of the player, not for a limit (spec 0019, under the trait table).
BY_HAND = {("duskhide", "galebound"), ("resistant", "steeped"), ("steeped", "overrunning")}
BLOCK = json.loads(re.search(r"```json\n(.*?)```", ranks.SPEC.read_text(), re.S).group(1))


def hue(colour):
    return 360 * colorsys.rgb_to_hsv(*(int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0]


class Model(unittest.TestCase):
    def test_enemies_without_traits_die_as_fast_as_in_doc_04(self):
        rows = re.findall(r"^\| (\d) \(level \d+\) \| (\w+) \| [\d.]+ s \| ([\d.]+) s \| ([\d.]+) s \| ([\d.]+) s \|",
                          ranks.DOC_04.read_text(), re.M)[:12]  # the first table of that shape
        self.assertEqual(len(rows), 12)
        for act, cls, *said in rows:
            for rank, seconds in zip(("normal", "magic", "rare"), said):
                found = ranks.trial(cls.lower(), act, ((rank, 1),), play="stands", immortal=True, trials=300)["seconds"]
                self.assertAlmostEqual(found / float(seconds), 1, delta=0.05, msg=(act, cls, rank))

    def test_standing_costs_more_with_the_traits_meant_for_it(self):
        for trait in ("twice_falling", "galebound"):
            for cls in ranks.CLASSES:
                moving, standing = (ranks.worth(cls, "2", (trait,), 400, play)["threat"] for play in ("moves", "stands"))
                self.assertGreater(standing, moving + 0.05, (trait, cls))


class Limits(unittest.TestCase):
    def test_traits_and_allowed_pairs_stay_inside(self):
        for traits in [(t,) for t in ranks.TRAITS] + ranks.pairs():
            self.assertEqual(ranks.over(ranks.worst(traits, 250)), [], traits)

    def test_every_refused_pair_has_a_reason(self):
        for pair in itertools.combinations(ranks.TRAITS, 2):
            one, two = (ranks.TRAITS[t] for t in pair)
            if one["family"] != two["family"] and not ranks.allowed(*pair) and pair not in BY_HAND:
                self.assertTrue(ranks.over(ranks.worst(pair, 250)), pair)

    def test_a_moving_hero_beats_the_packs_with_any_set(self):
        for act in ranks.ACTS:
            for rank in ("magic", "rare"):
                pack = tuple(ranks.RULES[f"{rank} pack"][act].items())
                for traits in ranks.sets(act, ranks.RULES["traits"][rank][act]):
                    wins = ranks.pack_wins(act, pack, traits, "moves", 150)
                    self.assertGreaterEqual(min(wins), ranks.RULES["pack_won_pct"] - 3, (act, rank, traits))  # 3: the dice


class Rules(unittest.TestCase):
    def test_every_rare_role_finds_enough_traits_in_every_act(self):
        for act in ranks.ACTS:
            for role in ranks.RULES["roles"]["rare"]:
                one = [t for t, row in ranks.TRAITS.items() if row["act"] <= int(act) and role in row["roles"]]
                self.assertGreaterEqual(len(one), 4)
                if ranks.RULES["traits"]["rare"][act] == 2:
                    self.assertGreaterEqual(len(ranks.pairs(act, role)), 5, (act, role))

    def test_never_is_said_on_both_sides(self):
        for name, row in ranks.TRAITS.items():
            for other in row["never"]:
                self.assertIn(name, ranks.TRAITS[other]["never"])

    def test_the_spec_s_data_block_is_the_tool_s(self):
        self.assertEqual(list(BLOCK["traits"]), list(ranks.TRAITS))
        for name, row in ranks.TRAITS.items():
            said = BLOCK["traits"][name]
            self.assertEqual({k: said[k] for k in row}, {k: list(v) if isinstance(v, tuple) else v for k, v in row.items()})
        n, t = ranks.NUMBERS, BLOCK["traits"]
        self.assertEqual(BLOCK["traits_most"], {k: list(v.values()) for k, v in ranks.RULES["traits"].items()})
        self.assertEqual(BLOCK["roles"], {k: list(v) for k, v in ranks.RULES["roles"].items()})
        self.assertEqual(BLOCK["size"], {k: ranks.RULES["size"][k] for k in ("magic", "rare")})
        self.assertEqual(BLOCK["warning_seconds"]["rare"], ranks.RULES["warning_seconds"]["rare"])
        self.assertEqual(BLOCK["warning_seconds"]["magic_always"],
                         {name: ranks.RULES["warning_seconds"]["magic, always"] for name in ranks.RULES["always warn longer"]})
        self.assertEqual(t["resistant"]["element_by_class"], {c: list(e) for c, e in n["resisted"].items()})
        self.assertEqual(t["armoured"]["armor_in_basic_hits"], n["armour_hits"])
        self.assertEqual((t["veiled"]["veil_pct_of_life"] / 100, t["veiled"]["back_after_seconds"]),
                         (n["veil_share"], n["veil_after"]))
        self.assertEqual((t["duskhide"]["dark_from_m"], t["duskhide"]["taken"]), (n["dark_from_m"], n["dark_taken"]))
        self.assertEqual((t["steeped"]["damage"], t["steeped"]["element_share"], t["steeped"]["element_by_act"],
                          t["steeped"]["chill_steps_most"]),
                         (n["steeped_damage"], n["steeped_share"], n["element"], n["chill_steps"]))
        self.assertEqual((t["twice_falling"]["second_after_seconds"], t["twice_falling"]["second_damage"]),
                         (n["second_after"], n["second_damage"]))
        self.assertEqual((t["ebbing"]["flood_seconds"], t["ebbing"]["ebb_seconds"], t["ebbing"]["taken"], t["ebbing"]["speed"]),
                         (n["flood_seconds"], n["ebb_seconds"], [n["flood_taken"], n["ebb_taken"]],
                          [n["flood_speed"], n["ebb_speed"]]))
        self.assertEqual((t["galebound"]["turn_every_seconds"], t["galebound"]["turn_shows_seconds"],
                          t["galebound"]["taken_into_wind"]),
                         (n["wind_seconds"], n["wind_turn_seconds"], n["into_wind_taken"]))
        self.assertEqual((t["overrunning"]["move_speed"], t["overrunning"]["stop_brake"],
                          t["overrunning"]["rest_after_miss_seconds"]), (n["run_speed"], n["run_brake"], n["open_seconds"]))


class Fairness(unittest.TestCase):
    def test_the_line_is_crossed_where_doc_03_says(self):
        self.assertEqual([ranks.over_the_line_from(*x) for x in (("chaser", "magic"), ("chaser", "rare"), ("ranged", "rare"))],
                         [40, 15, 50])

    def test_armoured_takes_what_the_skill_pages_say(self):
        for level in (8, 23, 53):
            basic = ranks.basic_hit("warrior", level)
            self.assertAlmostEqual(ranks.armour_takes("warrior", level, basic), 0.40)
            self.assertAlmostEqual(ranks.armour_takes("warrior", level, 2.6 * basic), 0.21, delta=0.005)
            self.assertLess(ranks.armour_takes("warrior", level, 1.5 * basic), 0.40, "a stronger hero loses less")

    def test_resisted_elements_are_ones_his_class_has(self):
        for cls, elements in ranks.NUMBERS["resisted"].items():
            skills = {a["element"] for a in ranks.load()[cls]["acts"].values()}
            self.assertEqual(set(elements), skills & {"fire", "frost", "lightning", "chaos"}, cls)

    def test_an_average_player_can_walk_out(self):
        self.assertAlmostEqual(ranks.walk_out(0.9), 0.28, delta=0.03)  # measured in the game, spec 0007
        size, warning = ranks.RULES["size"], ranks.RULES["warning_seconds"]
        self.assertLessEqual(REACTION + ranks.straight_out(size["rare"]), warning["rare"])
        self.assertAlmostEqual(ranks.straight_out(size["rare"]), 0.30, delta=0.005)

    def test_a_runner_s_slide_ends_before_its_blow_and_the_hero_is_faster(self):
        n = ranks.NUMBERS
        for rank in ("rare", "magic, always"):
            self.assertLessEqual(n["run_speed"] / n["run_brake"], ranks.RULES["warning_seconds"][rank])
        self.assertIn("overrunning", ranks.RULES["always warn longer"])
        self.assertAlmostEqual(n["run_speed"] ** 2 / 2 / n["run_brake"], 1.9, delta=0.02)
        self.assertLess(n["run_speed"], ranks.WALK["speed"])
        self.assertLess(ranks.WALK["speed"] * (1 - 0.1 * n["chill_steps"]), n["run_speed"], "why Steeped never overruns")

    def test_plates_never_look_like_a_warning(self):
        for colour in (BLOCK["plate"]["magic"], BLOCK["plate"]["rare"]):
            away = abs(hue(colour) - hue("#E0352B"))
            self.assertGreaterEqual(min(away, 360 - away), 45)


class Zones(unittest.TestCase):
    def test_counts(self):
        packs = ranks.placed()
        self.assertEqual(sum(p["tier"] == "magic" for p in packs), 0)
        self.assertEqual([sum(p["tier"] == "rare" and p["act"] == a for p in packs) for a in ranks.ACTS], [5, 10, 5, 6])
        refused = [p for p in packs if p["tier"] == "rare" and p["lead"] not in ranks.RULES["roles"]["rare"]]
        self.assertEqual((len(refused), sum(p["lead"] == "support" for p in refused)), (17, 7))


if __name__ == "__main__":
    unittest.main()
