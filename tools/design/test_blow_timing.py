"""Checks for spec 0013's timing tables. Run: python3 -m pytest tools/design/test_blow_timing.py"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blow_timing as blow  # noqa: E402
import gen_gear_tables  # noqa: E402
from skill_data import SETUP  # noqa: E402

SETUPS = {"Two-handed axe": "sparth", "Hand axe + targe": "axe_targe", "Paired skeans": "skeans",
          "Wand + focus": "wand_focus", "Bow, PROPOSED": "bow", "Staff": "staff"}
NEW = ("Hand axe + targe", "Paired skeans", "Wand + focus")
SPEED_CAP = 1.75


def stepped(seconds: float, hz: int) -> int:
    """The tick basic_attack.gd ends a phase on: it adds one delta a tick, with its EPSILON."""
    elapsed, tick = 0.0, 0
    while elapsed + 0.0001 < seconds:
        elapsed += 1.0 / hz
        tick += 1
    return tick


class BlowTiming(unittest.TestCase):
    def setUp(self):
        self.rows = blow.weapons()

    def test_the_parts_add_up_to_the_unchanged_total(self):
        for name, d in self.rows.items():
            s = d["shape"]
            self.assertAlmostEqual(s["pose"] + s["hold"] + s["strike"], s["contact"], msg=name)
            self.assertAlmostEqual(s["contact"] + s["held"] + s["rise"], s["total"], msg=name)
            self.assertAlmostEqual(s["total"], d["windup"] + d["recovery"], msg=name)

    def test_contact_follows_the_rule(self):
        for name, d in self.rows.items():
            s = d["shape"]
            if d["projectile_speed"]:
                self.assertEqual(s["contact"], blow.earliest_shot(s["total"]), name)
            else:
                self.assertAlmostEqual(s["contact"], max(0.14, 0.30 * s["total"]), delta=0.006, msg=name)
            self.assertGreaterEqual(s["hold"], 0.04 - 1e-9, name)
            self.assertLessEqual(s["strike"], 0.11, name)

    def test_a_chaser_catches_a_retreating_shooter(self):
        for name, d in self.rows.items():
            if d["projectile_speed"]:
                s = d["shape"]
                self.assertLessEqual(blow.caught_after(s["contact"], s["total"], 0.25), 15.0, name)
        # Worked by hand, at 120 Hz: the bow at 0.20 s gains more than the chaser's 3.5 x 0.65 m with fast boots.
        self.assertGreater(blow.retreat(0.20, 0.65, 0.25), 3.5 * 0.65)
        self.assertEqual(blow.caught_after(0.20, 0.65, 0.25), float("inf"))
        # A hero who never shoots just runs: 6 m/s, so 0.65 s is nearly 3.9 m.
        self.assertAlmostEqual(blow.retreat(0.0, 0.65), 3.9, delta=0.05)

    def test_gain_shrinks_with_the_blows_a_kill_takes(self):
        gain = [blow.kills_a_minute(n, 0.25, 0.85, 4.0) / blow.kills_a_minute(n, 0.40, 0.85, 4.0) for n in (1, 2, 5)]
        for got, want in zip(gain, (1.164, 1.085, 1.035)):
            self.assertAlmostEqual(got, want, places=3)

    def test_heavier_blows_are_held_longer(self):
        held = {w: [d["shape"]["held"] for d in self.rows.values() if d["weight"] == w] for w in (0, 1, 2)}
        self.assertLess(max(held[blow.LIGHT]), min(held[blow.MEDIUM]))
        self.assertLess(max(held[blow.MEDIUM]), min(held[blow.HEAVY]))

    def test_files_hold_the_old_timing_or_the_new_one(self):
        for name, d in self.rows.items():
            allowed = [d["shape"]["contact"]] if name in NEW else [d["before"], d["shape"]["contact"]]
            self.assertTrue(any(abs(d["windup"] - t) < 1e-6 for t in allowed), f"{name}: {d['windup']}")

    def test_ticks_match_the_phase_machine(self):
        for name, d in self.rows.items():
            for hz in (60, 120):
                for speed in (1.0, SPEED_CAP):
                    for seconds in (d["shape"]["contact"] / speed, d["shape"]["total"] / speed):
                        self.assertEqual(blow.ticks(seconds, hz), stepped(seconds, hz), f"{name} at {hz} Hz")

    def test_axe_worked_examples(self):
        axe = self.rows["Two-handed axe"]["shape"]
        self.assertAlmostEqual(blow.time_to_kill(18, axe["contact"], axe["total"]), 3.65)
        self.assertEqual((blow.ticks(0.25, 60), blow.ticks(0.25, 120)), (15, 30))
        # He may start a blow on ticks 1 to 8 of the 72 tick warning and still walk out.
        self.assertAlmostEqual(blow.answer_share(0.25, blow.WALK_TICKS), 8 / 72)
        self.assertEqual(blow.answer_share(0.40, blow.WALK_TICKS), 0)

    def test_standing_kill_rate_does_not_depend_on_the_shape(self):
        for d in self.rows.values():
            total, blows = d["shape"]["total"], blow.blows_to_kill(d["damage"])
            self.assertAlmostEqual(blow.kills_a_minute(blows, d["before"], total),
                                   blow.kills_a_minute(blows, d["shape"]["contact"], total))

    def test_files_agree_with_the_gear_and_skill_tools(self):
        bases = json.loads((blow.ROOT / "data" / "items" / "gear_bases.json").read_text())["bases"]
        for name, d in self.rows.items():
            file = blow.WEAPONS[name][0]
            self.assertAlmostEqual(d["shape"]["total"], SETUP[SETUPS[name]][3], msg=name)
            gear = [w for w in gen_gear_tables.WEAPONS.values() if w.get("attack_data") == file]
            self.assertEqual([w["avg"] for w in gear], [d["damage"]], name)
            first = [b for b in bases if b.get("attack_data", "").endswith(f"/{file}.tres") and b["band"] == 1]
            self.assertEqual([sum(b["damage"]) / 2 for b in first], [d["damage"]], name)

    def test_the_spec_shows_these_tables(self):
        text = blow.SPEC.read_text()
        self.assertEqual(blow.fill(text), text, "run tools/design/blow_timing.py --write")


if __name__ == "__main__":
    unittest.main()
