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
RULES_OF_THE_GAME = {"basic_cooldown", "unhit_seconds", "dodge_ready"}
LEVELS = {  # item level, level he needs: the spec's table
    "corleys_paid_toll": (12, 11), "breedas_long_tally": (12, 11), "orlans_lit_crook": (12, 11), "garvans_borrowed_steps": (22, 21),
    "the_rowers_count": (24, 7), "the_door_of_dunkeel": (25, 21), "the_netmenders_hauberk": (34, 31), "brother_colls_cowl": (35, 31),
    "oonas_quiet_girdle": (38, 35), "the_glassblowers_wraps": (47, 41), "keelins_way_home": (52, 51), "the_torc_of_rathsolas": (54, 40)}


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

    def test_levels_and_drop_rules_are_the_specs(self):
        self.assertEqual({u["id"]: (u["item_level"], uniques.needs(u)) for u in ALL}, LEVELS)
        self.assertEqual(uniques.RULES["drop"], {
            "own_class": 1.0, "fits_his_hands_first": True, "levels_below": 30, "not_yet_found_weight": 4, "found_before_weight": 1,
            "boss_makes_up_for_an_act_without": True, "silver_from_breaking": 3})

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
            self.assertTrue(u["name"].isascii(), u["name"])
            self.assertNotIn("{", uniques.words(u))
            self.assertNotIn("flavour", u, "story content is on hold")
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
            for item_level in (12, 24, 43, 62):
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

    def test_it_fits_his_hands_when_one_does(self):
        bow, skeans = self.shop("ranger"), self.shop("ranger")
        skeans.holds = ("dagger", "dagger")
        self.assertEqual({bow.unique(12)["id"] for _ in range(50)}, {"breedas_long_tally"})
        self.assertEqual({skeans.unique(12)["id"] for _ in range(50)}, {"breedas_long_tally"}, "nothing else there yet: the bow")
        self.assertNotIn("keelins_way_home", {bow.unique(62)["id"] for _ in range(300)})
        self.assertIn("keelins_way_home", {skeans.unique(62)["id"] for _ in range(300)})
        self.assertNotIn("breedas_long_tally", {skeans.unique(30)["id"] for _ in range(300)})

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


class Effects(unittest.TestCase):
    """Each effect by itself, as its card says it."""

    def duel(self, name, build, level, n=1, worn=True):
        unique = uniques.UNIQUES[name]
        hero = sim.Hero(next(c for c in sim.CLASSES if any(b["build"] == build for b in uniques.SKILLS[c]["builds"])))
        hero.level = level
        fight = uniques.Duel(uniques.build_at(uniques.SKILLS, hero.cls, build, level), hero, {"weapon": 50, "added": 5, "crit": 5},
                             [unique["effect"]] if worn else (), n=n)
        fight.t = 10.0
        return fight

    def test_toll_spends_up_to_five_stacks(self):
        fight = self.duel("corleys_paid_toll", "Reaper", 30)
        fight.stacks, fight.last_hit = 5, fight.t
        self.assertEqual(fight.one_skill("sundering_strike")["unique"], 120)
        fight.press("sundering_strike")
        self.assertEqual(fight.stacks, 0)
        plain = self.duel("corleys_paid_toll", "Reaper", 30, worn=False)
        plain.stacks, plain.last_hit = 5, plain.t
        plain.press("sundering_strike")
        self.assertEqual(plain.stacks, 5)

    def test_toll_in_red_harvest_counts_five_and_spends_none(self):
        fight = self.duel("corleys_paid_toll", "Reaper", 30)
        fight.win["red_harvest"] = fight.t + 10
        fight.stacks, fight.last_hit = 10, fight.t
        self.assertEqual(fight.one_skill("sundering_strike")["unique"], 120)
        fight.press("sundering_strike")
        self.assertGreaterEqual(fight.stacks, 5)

    def test_tally_holds_four_arrows_for_six_seconds(self):
        fight = self.duel("breedas_long_tally", "lane_warden", 30)
        for _ in range(6):
            fight.press("basic")
        fight.advance(fight.t + 1)
        self.assertEqual(fight.lodged, 4)
        fight.press("blast_shot")
        fight.advance(fight.t + 1)
        self.assertEqual(fight.lodged, 0)
        burst = fight.dealt["lodged"]
        self.assertAlmostEqual(burst / (4 * 0.35 * fight.sp), 1 + fight.inc / 100, delta=0.3)
        fight.press("basic")
        fight.advance(fight.t + 7)
        fight.press("blast_shot")
        fight.advance(fight.t + 1)
        self.assertEqual(fight.dealt["lodged"], burst, "after 6 s they are gone")

    def test_crook_lights_three_bolts_of_twenty_percent(self):
        fight = self.duel("orlans_lit_crook", "long_burn", 12)
        before = self.hit(fight)
        fight.press("fireball")
        fight.advance(fight.t + 0.5)
        self.assertEqual(fight.lit_basics, 3)
        fight.targets[0].shock = 0
        self.assertAlmostEqual(self.hit(fight) / before, 1 + 20 / (100 + fight.inc), delta=0.02)
        self.hit(fight)
        self.assertEqual(fight.lit_basics, 1)
        self.hit(fight)
        self.assertAlmostEqual(self.hit(fight), before, delta=0.02 * before)

    @staticmethod
    def hit(fight):
        """What one basic attack deals."""
        before = fight.dealt.get("basic", 0)
        fight.press("basic")
        fight.advance(fight.t + 0.5)
        return fight.dealt["basic"] - before

    def test_count_pays_once_after_a_skill(self):
        fight = self.duel("the_rowers_count", "Reaper", 30)
        fight.press("cleave")
        for off in (0.75, 0.25, 0.25):
            before = fight.cd["headlong"]
            fight.press("basic")
            self.assertAlmostEqual(before - fight.cd["headlong"], off)

    def test_no_count_makes_a_skill_ready_for_the_next_pair(self):
        """The no-loop proof: the quickest skill and swing at the speed cap, against the shortest cooldown at its cap."""
        acts = [a for c in sim.CLASSES for a in uniques.SKILLS[c]["acts"].values()]
        quickest = min(a["windup"] + a["recovery"] for a in acts) + min(v[3] for v in uniques.SETUP.values())
        gone = quickest / (1 + uniques.sim.RULES["offence"]["attack_speed_cap_pct"] / 100) + uniques.UNIQUES["the_rowers_count"]["effect"]["seconds_off"]
        self.assertLess(gone, min(a["cd"] for a in acts) / 1.4)

    def test_door_stores_three_blows(self):
        for n, stored in ((5, 3), (1, 0.27 * 6)):
            with_, without = (self.duel("the_door_of_dunkeel", "Gatekeeper", 30, n, worn) for worn in (True, False))
            with_.bashed = -100
            self.assertAlmostEqual(with_.amounts("shield_bash")[0] - without.amounts("shield_bash")[0], 20 * stored)
        self.assertEqual(self.duel("the_door_of_dunkeel", "Gatekeeper", 30, 5).reach("shield_bash"), 2, "the target and half of two others")

    def test_marks_add_to_what_the_enemy_takes(self):
        for name, build, n, more in (("garvans_borrowed_steps", "in_and_out", 1, 25 * 0.28), ("garvans_borrowed_steps", "in_and_out", 5, 25 * 0.20),
                                     ("the_netmenders_hauberk", "Reaper", 5, 10 * 0.25), ("the_netmenders_hauberk", "Reaper", 1, 0)):
            with_, without = (self.duel(name, build, 34, n, worn) for worn in (True, False))
            with_.targets[0].shock = without.targets[0].shock = 2
            with_.targets[0].shock_end = without.targets[0].shock_end = 99
            bare = without.victim(without.targets[0], "basic", "physical")
            other = bare - 1
            self.assertAlmostEqual(with_.victim(with_.targets[0], "basic", "physical"), 1 + other + more / 100)

    def test_hauberk_s_numbers(self):
        """The simulation has no single attacks to break off, so the limit is held here."""
        self.assertEqual(uniques.UNIQUES["the_netmenders_hauberk"]["effect"],
                         {"id": "drawn_in", "radius_m": 4, "to_m": 1.5, "bonus_taken_pct": 10, "seconds": 2, "breaks_attack_every_s": 6})

    def test_second_hits(self):
        for name, build, skill, times in (("brother_colls_cowl", "icebreaker", "hoar_ring", 2.0),
                                          ("the_glassblowers_wraps", "stormglass", "ball_of_starlight", 2.0),
                                          ("keelins_way_home", "in_and_out", "cutthroat_step", 1.7)):
            with_, without = (self.duel(name, build, 54, 1, worn) for worn in (True, False))
            self.assertAlmostEqual(with_.amounts(skill)[0] / without.amounts(skill)[0], times)

    def test_torc_takes_fifteen_percent_off_while_the_dodge_is_kept(self):
        hero, t = sim.Hero("warrior"), {"weapon": 50, "armor": 200, "crit": 5}
        hero.level = 54
        effect = uniques.UNIQUES["the_torc_of_rathsolas"]["effect"]
        for fight in ("boss", "pack"):
            self.assertAlmostEqual(uniques.endures(hero, t, fight, [effect]) / uniques.endures(hero, t, fight), 1 / (1 - 0.6 * 0.15))

    def test_an_effect_counts_only_with_its_skill_on_the_bar(self):
        toll, tally = uniques.UNIQUES["corleys_paid_toll"], uniques.UNIQUES["breedas_long_tally"]
        self.assertEqual([uniques.users(toll, "warrior", lv) for lv in (12, 40, 41, 60)], [1, 1, 0, 0])
        self.assertEqual([uniques.users(tally, "ranger", lv) for lv in (12, 37, 38, 60)], [1, 1, 0, 0])
        worth = uniques.worth_at({"corleys_paid_toll": {"effect": {"warrior": 1.1}}})["corleys_paid_toll"]["warrior"]
        self.assertAlmostEqual(worth[30], 1.1)
        self.assertEqual(worth[50], 1)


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
        for name, _, _, _, overall, all_, lines, niche, skilled, _ in rows:
            self.assertTrue(0.90 <= float(overall) <= 1.15, name)
            self.assertTrue(0.90 <= float(all_) <= 1.15, name)
            self.assertLessEqual(float(skilled or 1), 1.35, f"{name}: a player who never misses")
            self.assertTrue(0.90 <= float(lines) <= 1.05, f"{name}: its lines must not be better than a good rare's")
            self.assertLessEqual(float(niche.split()[0]), 1.35, name)

    def test_every_effect_is_written_out(self):
        text = uniques.SPEC.read_text()
        for u in ALL:
            self.assertTrue(uniques.words(u) in text, u["name"])


if __name__ == "__main__":
    unittest.main()
