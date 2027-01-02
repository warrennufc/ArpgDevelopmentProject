"""Tests for game_numbers.py, and that the calculators really read the game's files (#482).

    python3 -m unittest tools/design/test_game_numbers.py
"""
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_sim as sim
import skill_data
import smith_sim as smith
from game_numbers import ROOT, BadNumber, number

CHASER, PLAYER = "data/enemies/chaser.tres", "scripts/player/player.gd"
SCRIPT = '''extends Node
@export var speed: float = 6.0
@export_range(0, 9, 0.5) var push := 1_000
@export
var above := 2.5
@export var stamina: int = 10:
	set(value):
		stamina = value
const LATE := -900  # seconds
const TICK := 1.0 / 60.0
@export var painted := true
@export var bare: float
var plain := 3.0
class Inner:
	const DEEP := 4
'''
THING = '''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://thing.gd" id="1"]

[sub_resource type="Resource" id="part"]
only_here = 7.0

[resource]
script = ExtResource("1")
speed = 5.5
text = "two lines [
push = 3
"
table = {
"a": 1
}
twice = 1
twice = 2
plain = -0.25
name = &"thing"
'''
SCENE = '''[gd_scene format=3]

[ext_resource type="Script" path="res://thing.gd" id="1"]
[ext_resource type="PackedScene" path="res://other.tscn" id="2"]

[sub_resource type="CapsuleShape3D" id="body"]
radius = 0.4

[node name="Root" type="Node3D"]
script = ExtResource("1")
speed = 4.0

[node name="Arm" type="Node3D" parent="Left"]
script = ExtResource("1")

[node name="Arm" type="Node3D" parent="Right"]
length = 2.0

[node name="Other" parent="." instance=ExtResource("2")]
'''


class Reader(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for name, text in (("thing.gd", SCRIPT), ("thing.tres", THING), ("thing.tscn", SCENE),
                           ("thing.json", '{"a": {"b": [1, 2.5, true]}, "twin": 1, "twin": 2}')):
            (self.root / name).write_text(text)

    def read(self, *what, **more):
        return number(*what, root=self.root, **more)

    def fails(self, file, name, because, **more):
        with self.assertRaises(BadNumber) as caught:
            self.read(file, name, **more)
        for word in (file, name, because):
            self.assertIn(word, str(caught.exception))

    def test_a_script(self):
        for name, value in (("speed", 6.0), ("push", 1000), ("above", 2.5), ("stamina", 10), ("LATE", -900)):
            self.assertEqual(self.read("thing.gd", name), value, name)
        for name in ("gone", "plain", "bare", "DEEP", "spee"):
            self.fails("thing.gd", name, "missing")
        for name in ("TICK", "painted"):
            self.fails("thing.gd", name, "not a plain number")
        (self.root / "thing.gd").write_text(SCRIPT + "const LATE := 1\n")
        self.fails("thing.gd", "LATE", "there 2 times")

    def test_a_resource(self):
        self.assertEqual(self.read("thing.tres", "speed"), 5.5)
        self.assertEqual(self.read("thing.tres", "plain"), -0.25)
        self.assertEqual(self.read("thing.tres", "only_here", node="part"), 7.0)
        self.fails("thing.tres", "twice", "there 2 times")
        self.fails("thing.tres", "name", "not a plain number")
        self.fails("thing.tres", "only_here", "no default")

    def test_a_default_godot_left_out_comes_from_the_script(self):
        self.assertEqual(self.read("thing.tres", "push"), 1000, "and not the line inside a text")
        self.assertEqual(self.read("thing.tscn", "speed", node="Left/Arm"), 6.0)

    def test_a_scene(self):
        self.assertEqual(self.read("thing.tscn", "speed", node="Root"), 4.0)
        self.assertEqual(self.read("thing.tscn", "radius", node="body"), 0.4)
        self.assertEqual(self.read("thing.tscn", "length", node="Right/Arm"), 2.0)
        self.fails("thing.tscn", "length", "there 2 times", node="Arm")
        self.fails("thing.tscn", "speed", "no script", node="Right/Arm")
        self.fails("thing.tscn", "speed", "no script", node="Other")
        self.fails("thing.tscn", "speed", "missing", node="Gone")
        self.fails("thing.tscn", "speed", "node=")

    def test_a_key_path(self):
        self.assertEqual(self.read("thing.json", "a.b.1"), 2.5)
        self.fails("thing.json", "a.c", "missing")
        self.fails("thing.json", "a.b.3", "missing")
        self.fails("thing.json", "a.b", "not a plain number")
        self.fails("thing.json", "a.b.2", "not a plain number")
        self.fails("thing.json", "twin", "twice")

    def test_a_missing_file(self):
        self.fails("gone.tres", "speed", "no such file")


class TheGame(unittest.TestCase):
    """The reader finds what the calculators need, by the names the game uses today."""

    def test_the_numbers_of_issue_482(self):
        for file, name, node in ((PLAYER, "move_speed", None), (PLAYER, "acceleration", None),
                                 (PLAYER, "acceleration_ease", None), (CHASER, "notice_range", None),
                                 ("data/skills/warrior_axe_basic.tres", "windup", None),
                                 ("scenes/player/player.tscn", "move_speed", "Player"),
                                 ("scenes/world/mobs/melee_chaser.tscn", "hit_radius", "MeleeChaser")):
            self.assertGreater(number(file, name, node), 0, name)


class Calculators(unittest.TestCase):
    """A changed number in a copy of the game changes what the calculator reads, and a renamed one stops it."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for part in ("tools/design", "tools/world/levels", "data", "docs/design/creatures"):
            shutil.copytree(ROOT / part, self.root / part, ignore=shutil.ignore_patterns("*.png", "__pycache__"))

    def edit(self, file, old, new):
        path = self.root / file
        text = path.read_text()
        self.assertEqual(len(re.findall(old, text, re.M)), 1, f"{old} in {file}")
        path.write_text(re.sub(old, new, text, flags=re.M))

    def ask(self, tool, what):
        return subprocess.run([sys.executable, "-c", f"import {tool} as tool; print({what})"], capture_output=True,
                              text=True, cwd=self.root / "tools" / "design")

    def test_the_notice_range(self):
        self.edit(CHASER, r"^notice_range = .*$", "notice_range = 17.5")
        self.assertEqual(self.ask("save_gaps", "tool.NOTICE").stdout.strip(), "17.5")

    def test_a_renamed_export(self):
        self.edit(CHASER, r"^notice_range = ", "sight_range = ")
        shutil.copytree(ROOT / "scripts/world/mobs", self.root / "scripts/world/mobs")
        self.assertEqual(self.ask("save_gaps", "tool.NOTICE").stdout.strip(), "12.0", "left out, so the script's default")
        self.edit("scripts/world/mobs/chaser_data.gd", "var notice_range", "var sight_range")
        ran = self.ask("save_gaps", "tool.NOTICE")
        self.assertNotEqual(ran.returncode, 0)
        self.assertIn(f"{CHASER}: notice_range is missing", ran.stderr)

    def test_the_acts_and_the_end_of_the_story(self):
        rules = "data/balance/fundamentals.json"
        self.edit(rules, r'"2": \{"levels": \[15, 30\]', '"2": {"levels": [15, 28]')
        self.edit(rules, r'"story_end_level": 60', '"story_end_level": 62')
        ran = self.ask("loot_pace", "tool.PARTS[2], tool.PARTS[-1]")
        self.assertEqual(ran.stdout.strip(), "('Act 2', 15, 28) ('Whole story', 1, 62)")


class Twins(unittest.TestCase):
    """Numbers still written down twice, because one side can't read the other yet. They must stay the same."""

    def test_basic_attacks_are_as_long_and_as_strong_as_the_game_s(self):
        for hero_class, file in (("warrior", "warrior_axe_basic"), ("ranger", "ranger_bow_basic"), ("mage", "mage_staff_basic")):
            copy, file = sim.RULES["basic_attacks"][hero_class], f"data/skills/{file}.tres"
            self.assertAlmostEqual(copy["windup_seconds"] + copy["recovery_seconds"],
                                   number(file, "windup") + number(file, "recovery"), msg=file)
            self.assertAlmostEqual(sum(copy["damage"]) / 2, number(file, "damage"), msg=file)

    def test_the_skill_simulator_s_weapons(self):
        """skill_data.WEAPON: the average hit of the bases of bands 1, 3, 6 and 10. SETUP: seconds of a basic attack."""
        slots = {"sparth": "two_hand_axe", "axe_targe": "one_hand_axe", "skeans": "dagger", "wand_focus": "wand"}
        for setup, hits in skill_data.WEAPON.items():
            bases = {b["band"]: b for b in sim.BASES if b["slot"] == slots.get(setup, setup)}
            self.assertEqual(hits, tuple(sum(bases[band]["damage"]) / 2 for band in (1, 3, 6, 10)), setup)
            file = bases[1]["attack_data"].removeprefix("res://")
            if (ROOT / file).exists():  # the last three weapons get theirs with #115
                self.assertAlmostEqual(skill_data.SETUP[setup][3], number(file, "windup") + number(file, "recovery"), msg=file)

    def test_a_skill_point_gives_the_same_everywhere(self):
        self.assertEqual(list(sim.POINT.values()), list(skill_data.POINT.values()))

    def test_chaos_counts_from_the_act_that_first_deals_it(self):
        """The bestiary brings Chaos in with act 3, and spec 0010 averages the resistances he needs."""
        hero, first = sim.Hero("warrior"), sim.RULES["acts"]["3"]["levels"][0]
        for level, counts in ((first - 1, False), (first, True)):
            hero.level = level
            self.assertEqual(hero.sheet({"weapon": 1, "crit": 5, "chaos_res": 40})["resistance_pct"] > 0, counts, level)

    def test_the_shares_of_added_damage_in_status_sim(self):
        text = (ROOT / "tools/design/status/status_sim.gd").read_text()
        row = re.search(r"for slot: Array in \[(\[.*\])\]:", text)[1]
        shares = {slot: float(share) for slot, share in re.findall(r'\["(\w+)", ([\d.]+)\]', row)}
        self.assertEqual(set(shares), {"two_hand_axe", "bow", "dagger"})
        for slot in set(shares) & set(sim.ADDED):
            self.assertEqual(shares[slot], sim.ADDED[slot], slot)

    def test_the_gold_in_a_pile(self):
        low, high = smith.PILE_ROLL
        for row in smith.GOLD["levels"]:
            self.assertEqual((row["pile_min"], row["pile_max"]),
                             (max(1, round(row["pile_avg"] * low)), round(row["pile_avg"] * high)), row["level"])

    def test_the_places_the_tables_name(self):
        """Doc 04's sentences say six and four; change them in loot_sim.tables() when this fails."""
        self.assertEqual((sim.places("life_regen_pct"), sim.places("life_on_hit_pct")), (6, 4))


if __name__ == "__main__":
    unittest.main()
