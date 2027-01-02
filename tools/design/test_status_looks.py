"""Keeps data/combat/status_looks.json whole, and writes its tables into spec 0009.

    python3 -m unittest tools/design/test_status_looks.py      checks the data and that the tables are up to date
    python3 tools/design/test_status_looks.py --write          puts the tables into the spec
"""
import colorsys
import json
import math
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = ROOT / "docs" / "design" / "specs" / "0009-status-effects.md"
MARK = ("<!-- looks:start -->", "<!-- looks:end -->")


def read(path):
    return json.loads((ROOT / path).read_text())


LOOKS, RULES = read("data/combat/status_looks.json"), read("data/combat/status_effects.json")
FEEDBACK, BANK = read("data/combat/hit_feedback.json"), read("data/audio/skill_sfx.json")["sounds"]
FUNDAMENTALS = read("data/balance/fundamentals.json")
FX, ORDER = LOOKS["effects"], LOOKS["show_order"]
VIEW_M = float(re.search(r"ortho_size: float = ([\d.]+)", (ROOT / "scripts/camera/isometric_camera.gd").read_text()).group(1))
PX = 1080 / VIEW_M  # pixels to a metre across the screen, at 1080p
GROUND = 0.21  # middle brightness of a zone after the painted picture (docs/art/painted-picture.md, PR 465), taken as a grey
TELEGRAPH, HOSTILE = "#E0352B", "#B6FF3A"  # docs/art/art-direction.md


def rgb(color):
    color = FEEDBACK["colors"].get(color, color)
    return tuple(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5))


def luminance(color):
    r, g, b = (c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (rgb(color) if isinstance(color, str) else color))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def colors(row):
    return [row[k] for k in ("color", "pale", "ring") if k in row]


def contrast(row):
    """Of its brightest colour against the ground of an average zone."""
    return (max(luminance(c) for c in colors(row)) + 0.05) / (luminance((GROUND,) * 3) + 0.05)


def is_orange(color):
    hue, strength, value = colorsys.rgb_to_hsv(*rgb(color))
    return 10 <= hue * 360 <= 45 and strength > 0.55 and value > 0.6


def body_speed(effect):
    chill = RULES["chill"]
    if effect == "chill":
        return " / ".join(f"{100 - chill['slow_pct_per_step'] * s:.0f}" for s in range(1, int(chill["max_steps"]) + 1)) + "%"
    return "still" if effect in ("freeze", "stun") else "normal"


def worst_crowd():
    """Most lasting pieces alive at once: the nearest bodies and the hero with the two heaviest effects, the rest with one."""
    crowd, body = LOOKS["in_a_crowd"], LOOKS["on_one_body"]
    heavy = sorted((FX[e]["pieces"] for e in ORDER), reverse=True)
    full = sum(heavy[:body["particle_effects"]])
    rest = sum(heavy[:crowd["rest_particle_effects"]]) * crowd["rest_piece_share"]
    return full * (crowd["full_bodies"] + 1) + rest * (crowd["planned_for_enemies"] - crowd["full_bodies"])


def sound_level(key):
    return BANK[key]["lufs"] if key in BANK else LOOKS["to_make"][key]["lufs"]


def sound_words(key, state):
    return "none" if key is None else f"`{key}`" + (" (**to make**)" if state == "to make" else "")


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)] + ["| " + " | ".join(r) + " |" for r in rows] + [""]


def tables():
    def title(e):
        return f"**{e.capitalize()}**"
    lines = ["_Generated from `data/combat/status_looks.json` by `tools/design/test_status_looks.py`. Do not edit by hand._", "",
             "**On an enemy.** The first nine stand in the order in which they win the body. Shatter and Overload are moments, not states.", ""]
    lines += table(["Effect", "Its look", "Starts", "Holds", "Stacks", "Ends"],
                   [[title(e), r["look"], r["start"], r["hold"], r["stacks"], r["end"]] for e, r in FX.items()])
    lines += ["**On the hero, and its icon.**", ""]
    lines += table(["Effect", "On the hero", "Icon"], [[title(e), r["hero"] or "Never happens to him", r["icon"] or "none"] for e, r in FX.items()])
    lines += [f"**Colour and size.** One metre is {PX:.0f} px wide at 1080p. Contrast is the brightest colour of the look against the ground of an average zone; "
              "3 is the least we allow.", ""]
    lines += table(["Effect", "Colours", "Where", "Shape", "Smallest piece", "Pieces", "Contrast", "Tint", "Body moves"],
                   [[title(e), ", ".join(f"{c} `{FEEDBACK['colors'][c]}`" if c in FEEDBACK["colors"] else f"`{c}`" for c in colors(r)), r["place"],
                     f"{r['shape_m']} m, {r['shape_m'] * PX:.0f} px", f"{r['piece_m'] * PX:.0f} px", str(r["pieces"] or "spec 0008"), f"{contrast(r):.1f}",
                     " / ".join(f"{t:.2f}" for t in r["tint"]) or "none", body_speed(e)] for e, r in FX.items()])
    lines += ["**Sound.** First in rank wins when several want to start. Levels are from `data/audio/skill_sfx.json`, loudest 100 ms.", ""]
    lines += table(["Rank", "Effect", "Start", "Loop", "End", "Level of the start"],
                   [[str(r["voice_priority"]), title(e), sound_words(r["sound"]["start"], r["sound"]["start_state"]), sound_words(r["sound"]["loop"], ""),
                     sound_words(r["sound"]["end"], r["sound"]["end_state"]), f"{sound_level(r['sound']['start']):.0f} LUFS"]
                    for e, r in sorted(FX.items(), key=lambda x: x[1]["voice_priority"])])
    return "\n".join(lines).rstrip()


def updated():
    before, rest = SPEC.read_text().split(MARK[0])
    return before + MARK[0] + "\n" + tables() + "\n" + MARK[1] + rest.split(MARK[1])[1]


class Looks(unittest.TestCase):
    def test_every_effect_has_a_look(self):
        held = {e for target in RULES["targets"].values() for e in target["seconds"]}
        marks = {k for k in ("chill", "blind") if k in RULES} | {"shock"}
        bursts = {k for k, v in RULES["burst"].items() if isinstance(v, dict)}
        dots = {k for k, v in FUNDAMENTALS["damage_over_time"].items() if isinstance(v, dict)}
        self.assertEqual(held | marks | bursts | dots, set(FX))
        self.assertEqual(set(ORDER), set(FX) - bursts)
        self.assertEqual(ORDER, list(FX)[:len(ORDER)])
        for e, row in FX.items():
            for field in ("look", "place", "start", "hold", "stacks", "end"):
                self.assertTrue(row[field], f"{e} has no {field}")
        self.assertEqual(len({r["look"] for r in FX.values()}), len(FX), "every look has its own name")

    def test_the_order_is_rule_9_s(self):
        said = re.search(r"the first ones on this list: ([\w, ]+)\.", SPEC.read_text()).group(1)
        self.assertEqual([e.lower() for e in said.split(", ")], ORDER)

    def test_the_hero_has_what_the_rules_give_him(self):
        for e, row in FX.items():
            his = e in RULES["targets"]["hero"]["seconds"] or e in ORDER and e != "stagger"
            self.assertEqual(row["hero"] is not None, his, e)
            self.assertEqual(row["icon"] is not None, e in ORDER, e)
        signs = [r["icon"] for r in FX.values() if r["icon"]]
        self.assertEqual(len(set(signs)), len(signs), "no two icons show the same thing")

    def test_steps_and_stacks(self):
        self.assertEqual(len(FX["chill"]["tint"]), RULES["chill"]["max_steps"])
        self.assertEqual(len(FX["wither"]["tint"]), FUNDAMENTALS["damage_over_time"]["wither"]["max_stacks"])
        for e, row in FX.items():
            self.assertEqual(row["tint"], sorted(row["tint"]))
            self.assertTrue(all(t <= FX["freeze"]["tint"][0] for t in row["tint"]), e)
        for burst in ("shatter", "overload"):
            self.assertEqual(FX[burst]["shape_m"], RULES["burst"][burst]["radius_m"], "it reaches as far as it hurts")

    def test_every_sound_is_in_the_bank_or_marked_to_make(self):
        asked = set()
        for e, row in FX.items():
            sound = row["sound"]
            for key, state in ((sound["start"], sound["start_state"]), (sound["loop"], "placeholder"), (sound["end"], sound["end_state"])):
                if key is None:
                    continue
                self.assertEqual(state, "placeholder" if key in BANK else "to make", f"{e}: {key}")
                takes = list((ROOT / "assets/audio/sfx").glob(f"{key}_[0-9].wav")) + list((ROOT / "assets/audio/sfx").glob(f"{key}.wav"))
                self.assertEqual(bool(takes), key in BANK, f"{e}: {key}")
                asked |= {key} - set(BANK)
        self.assertEqual(asked, set(LOOKS["to_make"]), "nothing is ordered that nobody plays")

    def test_who_is_heard_first(self):
        ranks = {e: r["voice_priority"] for e, r in FX.items()}
        self.assertEqual(sorted(ranks.values()), list(range(1, len(FX) + 1)))
        biggest = [e for e in ("shatter", "overload", "stagger", "freeze", "ignite")]
        self.assertEqual(sorted(biggest, key=ranks.get), biggest, "the order of spec 0008, rule 5")
        for e, row in FX.items():
            if e not in ("shatter", "overload"):
                self.assertLess(sound_level(row["sound"]["start"]), -16.5, "under every enemy warning")

    def test_the_palette(self):
        for e, row in FX.items():
            for color in colors(row):
                self.assertEqual(is_orange(color), e == "ignite" or color == row.get("ring"), f"{e} {color}: orange is for fire only")
                for taken in (TELEGRAPH, HOSTILE):
                    # A ring on the ground could be taken for an attack's ring, so it keeps farther away.
                    apart = 0.4 if color == row.get("ring") else 0.25
                    self.assertGreater(math.dist(rgb(color), rgb(taken)), apart, f"{e} {color} is too near {taken}")
            hue, _, value = colorsys.rgb_to_hsv(*rgb(row["color"]))
            if row["type"] == "chaos":
                self.assertTrue(265 <= hue * 360 <= 290 and value <= 0.55, f"{e}: Chaos is dark purple")
                self.assertLess(max(luminance(c) for c in colors(row)), luminance(FX["shock"]["color"]) * 0.6, "never as light as Lightning")
        self.assertEqual(FX["bleed"]["color"], FEEDBACK["materials"]["sluagh"]["spray"], "the Sluagh bleed black ichor")
        for e in ("freeze", "shatter", "overload"):
            self.assertEqual(FX[e]["color"], FEEDBACK["events"][e]["flash_color"], "one colour with the flash of spec 0008")
        self.assertEqual(FX["ignite"]["color"], FEEDBACK["events"]["ignite_spread"]["flash_color"])

    def test_it_can_be_seen_from_the_game_camera(self):
        for e, row in FX.items():
            self.assertGreaterEqual(contrast(row), 3.0, e)
            self.assertGreaterEqual(row["piece_m"], LOOKS["on_one_body"]["piece_m_min"], e)
            self.assertGreaterEqual(row["shape_m"] * PX, 30, e)

    def test_a_crowd_stays_inside_the_limits(self):
        crowd = LOOKS["in_a_crowd"]
        self.assertLessEqual(worst_crowd(), crowd["pieces_max"])
        self.assertEqual(crowd["full_bodies"], FEEDBACK["limits"]["full_bursts_per_tick"], "the same four as spec 0008")
        loops = re.search(r"const MAX_LOOPS := (\d+)", (ROOT / "scripts/combat/fx/sfx_bank.gd").read_text()).group(1)
        self.assertEqual(LOOKS["sounds"]["loops_at_once"], int(loops))

    def test_the_spec_is_up_to_date(self):
        self.assertEqual(updated(), SPEC.read_text(), "run tools/design/test_status_looks.py --write")


if __name__ == "__main__":
    if "--write" in sys.argv:
        SPEC.write_text(updated())
    else:
        unittest.main()
