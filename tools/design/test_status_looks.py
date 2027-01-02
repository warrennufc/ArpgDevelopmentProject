"""Keeps data/combat/status_looks.json whole, and writes its tables into spec 0009.

    python3 -m unittest tools/design/test_status_looks.py      checks the data, the spec's words and its tables
    python3 tools/design/test_status_looks.py --write          puts the tables into the spec

Colours are judged as the player sees them: after assets/shaders/painted_picture.gdshader, in every zone.
"""
import colorsys
import hashlib
import json
import math
import random
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = ROOT / "docs" / "design" / "specs" / "0009-status-effects.md"
MARK = ("<!-- looks:start -->", "<!-- looks:end -->")


def text(path):
    return (ROOT / path).read_text()


def read(path):
    return json.loads(text(path))


def found(pattern, path):
    return float(re.search(pattern, text(path)).group(1))


LOOKS, RULES = read("data/combat/status_looks.json"), read("data/combat/status_effects.json")
FEEDBACK, BANK = read("data/combat/hit_feedback.json"), read("data/audio/skill_sfx.json")["sounds"]
FUNDAMENTALS, ZONES = read("data/balance/fundamentals.json"), read("data/art/zone_pictures.json")
FX, ORDER = LOOKS["effects"], LOOKS["show_order"]
BODY, CROWD, LIGHTS, SOUNDS = (LOOKS[k] for k in ("on_one_body", "in_a_crowd", "lights", "sounds"))
CAMERA, SHADER, PICTURE = "scripts/camera/isometric_camera.gd", "assets/shaders/painted_picture.gdshader", "scripts/art/painted_picture.gd"
PX = 1080 / found(r"ortho_size: float = ([\d.]+)", CAMERA)  # pixels to a metre across the screen, at 1080p
TILT = math.cos(math.radians(found(r"pitch_degrees: float = ([\d.]+)", CAMERA)))  # what is left of a height
# Middle and brightest 5% of our zones, measured after the shader (docs/art/painted-picture.md).
DIM, LIT = (found(rf"\| {name} \|[^|]+\|[^|]+\| ([\d.]+) \|", "docs/art/painted-picture.md") for name in ("Middle brightness", "Brightest 5%"))
TELEGRAPH, HOSTILE = "#E0352B", "#B6FF3A"  # docs/art/art-direction.md
CONTRAST_MIN, APART_MIN = 3.0, 30.0
# The shader's sums that painted() repeats. If this fails, somebody changed them: port the change, then the number.
SHADER_SUMS = "62fa659c"


# --- The painted picture, in Python -------------------------------------------------------------
def rgb(color):
    color = FEEDBACK["colors"].get(color, color).lstrip("#")
    return tuple(int(color[i:i + 2], 16) / 255 for i in (0, 2, 4))


def dot(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def step(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def uniform(name):
    return found(rf"uniform float {name}[^=;]*= ([\d.]+)", SHADER)


FIRE_GROUND, STRENGTH = uniform("fire_ground"), uniform("strength")
PIVOT, BEND = (found(rf"const {name} := ([\d.]+)", PICTURE) for name in ("PIVOT", "CONTRAST"))


def shader_sums():
    code = re.sub(r"//.*", "", text(SHADER).split("float most = ")[1])
    return hashlib.sha256(re.sub(r"\s+", "", code).encode()).hexdigest()[:8]


def painted(c, zone):
    """What the shader makes of a colour beside the hero, where the fight is."""
    red, green, blue = c
    most, least = max(c), min(c)
    sat = (most - least) / most if most > 0.001 else 0.0
    warm = step(0.1, 0.34, (red - blue) / max(most, 0.001) - zone["warm_ground"]) * step(0.12, 0.4, most)
    own = max(step(0.32, 0.62, sat) * step(0.08, 0.25, most), warm * 0.75)
    yellow = (green - blue) / max(red - blue, 0.001)
    orange = step(0.07, 0.17, yellow) * (green <= red) * (blue <= green)
    flame = max(step(0.62, 0.78, sat) * step(0.65, 0.85, most), step(0.62, 0.76, yellow) * step(0.45, 0.6, sat) * step(0.65, 0.85, most))
    give = FIRE_GROUND * orange * own * (1 - flame)
    own -= give * own
    glow = own * step(0.45, 0.8, most)
    level = dot(c)
    deep = (min(1.0, level * (1 - 0.3 * give) * zone["exposure"]) / PIVOT) ** BEND * PIVOT
    deep /= 1 + max(deep - 0.55, 0) * 0.6
    deep = max(deep, level * 0.64)
    deep += (max(deep, level) - deep) * glow
    paint = mix(mix(rgb(zone["dark"]), rgb(zone["mid"]), step(0, 0.3, deep)), rgb(zone["light"]), step(0.26, 0.85, deep))
    scale = deep / max(dot(paint), 0.02)
    paint = tuple(max(0.0, x * scale + (y - level) * deep / max(level, 0.001) * zone["own_hue"] * (1 - give)) for x, y in zip(paint, c))
    kept = tuple(max(0.0, deep + (x * deep / max(level, 0.001) - deep) * STRENGTH) for x in c)
    return tuple(min(1.0, x) for x in mix(kept, paint, zone["paint"] * (1 - own)))


def ground(zone, level):
    """The zone's grey ground, as light on the screen as `level`."""
    low, high = 0.0, 1.0
    for _ in range(30):
        middle = (low + high) / 2
        low, high = (middle, high) if dot(painted((middle,) * 3, zone)) < level else (low, middle)
    return painted((low,) * 3, zone)


def linear(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def contrast(a, b):
    high, low = sorted((dot(linear(a)), dot(linear(b))), reverse=True)
    return (high + 0.05) / (low + 0.05)


def lab(c):
    r, g, b = linear(c)
    x, y, z = (v ** (1 / 3) if v > 0.008856 else 7.787 * v + 16 / 116 for v in (
        (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505, 0.2126 * r + 0.7152 * g + 0.0722 * b, (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089))
    return 116 * y - 16, 500 * (x - y), 200 * (y - z)


def apart(a, b):
    """Colour distance (CIE 1976). The warning circle keeps about 38 from its ground."""
    return math.dist(lab(a), lab(b))


def hue(c):
    return colorsys.rgb_to_hsv(*c)[0] * 360


def turned(a, b):
    return abs((a - b + 180) % 360 - 180)


def colors(row):
    return [row[k] for k in ("color", "pale", "dark", "ring") if k in row]


GROUNDS = {name: (ground(zone, DIM), ground(zone, LIT)) for name, zone in ZONES.items()}


def worst_zone(own):
    """(least contrast on dim ground, its zone, least colour distance on lit ground, its zone) of a look's best colour."""
    dim = min((max(contrast(painted(rgb(c), z), GROUNDS[n][0]) for c in own), n) for n, z in ZONES.items())
    lit = min((max(apart(painted(rgb(c), z), GROUNDS[n][1]) for c in own), n) for n, z in ZONES.items())
    return dim + lit


# --- The rules that share something out: reference code for Gameplay ---------------------------------
def crowd_pieces(bodies, hero=()):
    """Lasting pieces of each enemy, nearest first, and the hero's. `bodies` are lists of effects, in any order."""
    def shown(effects, count):
        return [FX[e]["pieces"] for e in ORDER if e in effects][:count]
    his = sum(shown(hero, BODY["particle_effects"]))
    left, out = CROWD["pieces_max"] - his, []
    for i, effects in enumerate(bodies):
        full = i < CROWD["full_bodies"]
        want = sum(shown(effects, BODY["particle_effects"])) if full else sum(shown(effects, CROWD["rest_particle_effects"])) * CROWD["rest_piece_share"]
        out.append(min(int(want), left))
        left -= out[-1]
    return his, out


def light_rises(asked):
    """Of (second, rises) in time order, which may light up. Nothing waits: what has no room plays without its light."""
    lit = []
    for at, rises in asked:
        if sum(n for t, n in lit if at - t < 1.0) + rises <= LIGHTS["rises_per_second_max"]:
            lit.append((at, rises))
    return lit


def heard(starts):
    """Of (second, effect), which sounds start: ranks decide within a tick, after that first come, first served."""
    out = []
    for at, effect in sorted(starts, key=lambda s: (s[0], FX[s[1]]["voice_priority"])):
        lately = {e for t, e in out if at - t < SOUNDS["different_within_seconds"]}
        if effect in lately or len(lately) < SOUNDS["different_max"]:
            out.append((at, effect))
    return out


# --- The spec's tables and numbers ----------------------------------------------------------------
def body_speed(effect):
    if effect == "chill":
        return " / ".join(f"{100 - RULES['chill']['slow_pct_per_step'] * s:.0f}" for s in range(1, int(RULES["chill"]["max_steps"]) + 1)) + "%"
    return "still" if effect in ("freeze", "stun") else "normal"


def size(row):
    """How large the whole shape is drawn."""
    if row["shape_is"] == "height":
        return f"{row['shape_m']} m high, {row['shape_m'] * PX * TILT:.0f} px"
    wide = row["shape_m"] * (2 if row["shape_is"] == "radius" else 1)
    return f"{wide} m wide, {wide * PX:.0f} px"


def sound_level(key):
    return BANK[key]["lufs"] if key in BANK else LOOKS["to_make"][key]["lufs"]


def sound_words(key, state):
    return "none" if key is None else f"`{key}`" + (" (**to make**)" if state == "to make" else "")


def title(effect):
    return f"**{effect.capitalize()}**"


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)] + ["| " + " | ".join(r) + " |" for r in rows] + [""]


def tables():
    lines = ["_Generated from `data/combat/status_looks.json` by `tools/design/test_status_looks.py`. Do not edit by hand._", "",
             "**On an enemy.** The first nine stand in the order in which they win the body. Shatter and Overload are moments, not states.", ""]
    lines += table(["Effect", "Its look", "Starts", "Holds", "Stacks", "Ends"],
                   [[title(e), r["look"], r["start"], r["hold"], r["stacks"], r["end"]] for e, r in FX.items()])
    lines += ["**On the hero, and its icon.**", ""]
    lines += table(["Effect", "On the hero", "Icon"], [[title(e), r["hero"] or "Never happens to him", r["icon"] or "none"] for e, r in FX.items()])
    lines += [f"**Colour and size,** at 1080p. Contrast: its best colour on ground of middle brightness ({DIM}), at least {CONTRAST_MIN:.0f}. Distance: the same on "
              f"lit ground ({LIT}), at least {APART_MIN:.0f}. Both after the painted picture, in the worst of {len(ZONES)} zones.", ""]
    rows = []
    for e, r in FX.items():
        dim, where, lit, there = worst_zone(colors(r))
        names = ", ".join(f"{c} `{FEEDBACK['colors'][c]}`" if c in FEEDBACK["colors"] else f"`{c}`" for c in colors(r))
        rows.append([title(e), names, r["place"], size(r), f"{r['piece_m'] * PX:.0f} px", str(r["pieces"] or "spec 0008"), f"{dim:.1f} ({where})",
                     f"{lit:.0f} ({there})", body_speed(e)])
    lines += table(["Effect", "Colours", "Where", "Whole shape", "Smallest piece", "Pieces", "Contrast", "Distance", "Body moves"], rows)
    lines += ["**Sound.** Levels are from `data/audio/skill_sfx.json`, loudest 100 ms.", ""]
    lines += table(["Rank", "Effect", "Start", "Loop", "End", "Level of the start"],
                   [[str(r["voice_priority"]), title(e), sound_words(r["sound"]["start"], r["sound"]["start_state"]), sound_words(r["sound"]["loop"], ""),
                     sound_words(r["sound"]["end"], r["sound"]["end_state"]), f"{sound_level(r['sound']['start']):.0f} LUFS"]
                    for e, r in sorted(FX.items(), key=lambda x: x[1]["voice_priority"])])
    return "\n".join(lines).rstrip()


WORDS = {1: "one", 2: "two", 3: "three", 4: "four"}


def sentences():
    """Every number the section says in words, as the data has it. Each must stand in the spec just so."""
    heavy = sorted(ORDER, key=lambda e: -FX[e]["pieces"])[:2]
    wanted = CROWD["tested_with_enemies"]
    full = sum(FX[e]["pieces"] for e in heavy) * (CROWD["full_bodies"] + 1)
    rest = FX[heavy[0]]["pieces"] * CROWD["rest_piece_share"] * (wanted - CROWD["full_bodies"])
    bare = crowd_pieces([heavy] * wanted, heavy)[1].count(0)
    icons = LOOKS["icons"]
    most = len(ORDER) - 2  # one hold at a time
    row = [most * icons[k] + (most - 1) * icons["gap_px"] for k in ("enemy_px", "hero_px")]
    lit = [e.capitalize() for e, r in FX.items() if r["light"]]

    def tint(e):
        return f"{e.capitalize()} " + ", ".join(f"{t:.2f}" for t in FX[e]["tint"])
    return ["; ".join(f"{e.capitalize()}: {FX[e]['place']}" for e in ORDER),
            f"there within {BODY['start_seconds_max']} s", f"gone {BODY['end_seconds']} s after",
            f"The first {WORDS[BODY['particle_effects']]} on rule 9's list show their pieces, and {WORDS[BODY['tints']]} tint",
            "; ".join(tint(e) for e in ORDER if FX[e]["tint"]),
            f"the {WORDS[CROWD['full_bodies']]} enemies nearest the hero", f"never more than {CROWD['pieces_max']} lasting pieces",
            f"a tint of {CROWD['tint_without_pieces']}", f"{wanted} enemies with {heavy[0].capitalize()} and {heavy[1].capitalize()} would ask for {full + rest:.0f}, so the {bare} farthest go without",
            f"At most {WORDS[LIGHTS['on_screen_max']]} status lights", f"at most {WORDS[LIGHTS['rises_per_second_max']]} times in any second",
            f"Only {' and '.join(lit)} have a light", f"{LIGHTS['flicker_radians_per_second_max']:.0f} radians a second and {100 * LIGHTS['flicker_share_max']:.0f}%",
            f"change shape at most {WORDS[BODY['changes_per_second_max']]} times a second",
            "the tint is half as strong" if BODY["hero_tint_share"] == 0.5 else "?", f"in its last {BODY['freeze_cracks_before_end_seconds']} s",
            f"{LOOKS['trail']['marks_max']} drops", f"{LOOKS['trail']['seconds']:.0f} s",
            f"{icons['enemy_px']} px each", f"{icons['hero_px']} px each", f"{row[0]} px of the plate's 560", f"{row[1]} px for him", f"{icons['number_px']} px",
            f"{WORDS[SOUNDS['per_blow']].capitalize()} blow, {WORDS[SOUNDS['per_blow']]} effect sound",
            f"At most {WORDS[SOUNDS['different_max']]} different effect sounds start within {SOUNDS['different_within_seconds']} s",
            f"{WORDS[SOUNDS['loops_at_once']].capitalize()} burning bodies", f"{-SOUNDS['loop_volume_db']:.0f} dB down", f"fades in {SOUNDS['loop_fade_seconds']} s",
            f"pieces of {BODY['piece_m_min'] * PX:.0f} px"]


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
        self.assertEqual(len({FX[e]["place"] for e in ORDER}), len(ORDER), "every state has its own place")

    def test_the_order_is_rule_9_s(self):
        said = re.search(r"the first ones on this list: ([\w, ]+)\.", SPEC.read_text()).group(1)
        self.assertEqual([e.lower() for e in said.split(", ")], ORDER)

    def test_the_spec_says_what_the_data_says(self):
        section = SPEC.read_text().split("## What each effect looks and sounds like")[1].split("\n## ")[0]
        section = section.split(MARK[0])[0] + section.split(MARK[1])[1]  # the tables have their own test
        for sentence in sentences():
            self.assertIn(sentence, section)

    def test_the_hero_has_what_the_rules_give_him(self):
        for e, row in FX.items():
            his = e in RULES["targets"]["hero"]["seconds"] or e in ORDER and e != "stagger"
            self.assertEqual(row["hero"] is not None, his, e)
            self.assertEqual(row["icon"] is not None, e in ORDER, e)
        signs = [r["icon"] for r in FX.values() if r["icon"]]
        self.assertEqual(len(set(signs)), len(signs), "no two icons show the same thing")

    def test_steps_stacks_and_reach(self):
        self.assertEqual(len(FX["chill"]["tint"]), RULES["chill"]["max_steps"])
        self.assertEqual(len(FX["wither"]["tint"]), FUNDAMENTALS["damage_over_time"]["wither"]["max_stacks"])
        for e, row in FX.items():
            self.assertEqual(row["tint"], sorted(row["tint"]))
            self.assertTrue(all(t <= FX["freeze"]["tint"][0] for t in row["tint"]), e)
        forks = FUNDAMENTALS["status"]["shock_max_stacks"]
        self.assertEqual(FX["shock"]["pieces"], forks * FX["shock"]["pieces_a_stack"])
        self.assertEqual(FX["shock"]["pieces"] * CROWD["rest_piece_share"], forks, "a fork never disappears in a crowd")
        for e, row in FX.items():
            burst = RULES["burst"].get(e)
            self.assertEqual(row["shape_is"] == "radius", burst is not None, e)
            if burst:
                self.assertEqual(row["shape_m"], burst["radius_m"], "it reaches as far as it hurts")
            self.assertIn(row["shape_is"], ("height", "diameter", "radius"))

    # --- Seen ---
    def test_the_port_of_the_shader_is_up_to_date(self):
        self.assertEqual(shader_sums(), SHADER_SUMS, "painted_picture.gdshader has new sums: port them to painted(), then look at the colours")

    def test_the_palette(self):
        def orange(c):
            angle, strength, value = colorsys.rgb_to_hsv(*c)
            return 10 <= angle * 360 <= 50 and strength > 0.55 and value > 0.6
        for e, row in FX.items():
            for color in colors(row):
                fire = e == "ignite" or color == row.get("ring")
                self.assertTrue(fire or not orange(rgb(color)), f"{e} {color}: orange is for fire only")
                for name, zone in ZONES.items():
                    seen = painted(rgb(color), zone)
                    # Dust and straw go with the ground: in the brown of the Ember Mines they turn brown too.
                    self.assertTrue(fire or row["type"] == "physical" or not orange(seen), f"{e} {color} turns orange in {name}")
                    # A ring on the ground could be taken for an attack's ring, so it keeps farther away.
                    for taken in (TELEGRAPH, HOSTILE):
                        self.assertGreater(apart(seen, painted(rgb(taken), zone)), 45 if color == row.get("ring") else 24, f"{e} {color} is too near {taken} in {name}")
        for e in ("freeze", "shatter", "overload"):
            self.assertEqual(FX[e]["pale"], FEEDBACK["events"][e]["flash_color"], "one colour with the flash of spec 0008")
        self.assertEqual(FX["ignite"]["color"], FEEDBACK["events"]["ignite_spread"]["flash_color"])

    def test_a_type_keeps_its_hue_in_every_zone(self):
        for name, zone in ZONES.items():
            for e, row in FX.items():
                if row["type"] == "physical":
                    continue  # dust and ichor have no hue to keep
                self.assertLessEqual(turned(hue(painted(rgb(row["color"]), zone)), hue(rgb(row["color"]))), 25, f"{e} in {name}")
            violet = hue(painted(rgb(FX["shock"]["color"]), zone))
            for e in ("wither", "blind"):
                for color in colors(FX[e]):
                    seen = hue(painted(rgb(color), zone))
                    self.assertTrue(270 <= seen <= 302, f"{e} {color} is purple in {name}, not {seen:.0f}")
                    self.assertGreaterEqual(turned(seen, violet), 15, f"{e} against Lightning in {name}")
        self.assertTrue(265 <= hue(rgb(FX["wither"]["color"])) <= 290 and max(rgb(FX["wither"]["color"])) <= 0.55, "Chaos is dark purple (M)")

    def test_it_can_be_seen_in_every_zone(self):
        sprays = {m["spray"] for m in FEEDBACK["materials"].values()}
        self.assertEqual(FX["bleed"]["color"], FEEDBACK["materials"]["sluagh"]["spray"])
        for e, row in FX.items():
            kinds = [[spray, row["pale"], row["dark"]] for spray in sprays] if e == "bleed" else [colors(row)]
            for own in kinds:
                dim, where, lit, there = worst_zone(own)
                self.assertGreaterEqual(dim, CONTRAST_MIN, f"{e} {own} on dim ground in {where}")
                self.assertGreaterEqual(lit, APART_MIN, f"{e} {own} on lit ground in {there}")
            self.assertGreaterEqual(row["piece_m"], BODY["piece_m_min"], e)
            drawn = row["shape_m"] * PX * {"height": TILT, "diameter": 1, "radius": 2}[row["shape_is"]]
            self.assertGreaterEqual(drawn, 30, e)

    # --- Shared out ---
    def test_two_packs_stay_inside_the_cap(self):
        heavy = sorted(ORDER, key=lambda e: -FX[e]["pieces"])[:2]
        self.assertGreaterEqual(CROWD["tested_with_enemies"], 24, "two packs (spec 0015)")
        his, each = crowd_pieces([heavy] * CROWD["tested_with_enemies"], heavy)
        self.assertLessEqual(his + sum(each), CROWD["pieces_max"])
        self.assertEqual(each, sorted(each, reverse=True), "the farthest lose first")
        self.assertEqual([his] + each[:CROWD["full_bodies"]], [sum(FX[e]["pieces"] for e in heavy)] * (CROWD["full_bodies"] + 1))
        self.assertEqual(each[-1], 0)
        self.assertGreater(CROWD["tint_without_pieces"], 0, "and still show something")
        self.assertEqual(CROWD["full_bodies"], FEEDBACK["limits"]["full_bursts_per_tick"], "the same four as spec 0008")
        self.assertLessEqual(CROWD["pieces_max"], FEEDBACK["limits"]["particles_max"])

    def test_the_screen_never_flashes_more_than_three_times_a_second(self):
        rng = random.Random(9)
        pulses = FEEDBACK["events"]["overload"]["pulses"]
        for _ in range(200):
            asked = sorted((rng.uniform(0, 5), rng.choice((1, pulses))) for _ in range(40))
            lit = light_rises(asked)
            for at, _n in lit:
                self.assertLessEqual(sum(n for t, n in lit if at <= t < at + 1), 3)
        self.assertEqual(light_rises([(0, 2), (0.1, 2), (0.2, 1), (0.9, 1), (1.0, 2)]), [(0, 2), (0.2, 1), (1.0, 2)])
        self.assertLess(LIGHTS["flicker_radians_per_second_max"] / (2 * math.pi), 3)
        self.assertLess(2 * LIGHTS["flicker_share_max"], 0.1, "under a tenth up and down is no flash (WCAG)")
        self.assertLessEqual(BODY["changes_per_second_max"], 3)
        self.assertEqual([e for e, r in FX.items() if r["light"]], ["ignite", "overload"])

    def test_the_trail_follows_the_gore_setting(self):
        gore = FEEDBACK["settings"]["gore"]
        self.assertEqual([k for k, v in gore.items() if v["marks"]], ["full"])
        self.assertEqual([k for k, v in gore.items() if v["spray"]], ["full", "reduced"])
        self.assertLessEqual(LOOKS["trail"]["seconds"], FEEDBACK["limits"]["mark_seconds"])

    # --- Heard ---
    def test_every_sound_is_in_the_bank_or_marked_to_make(self):
        asked = set()
        for e, row in FX.items():
            sound = row["sound"]
            for key, state in ((sound["start"], sound["start_state"]), (sound["loop"], "placeholder"), (sound["end"], sound["end_state"])):
                if key is None:
                    continue
                self.assertEqual(state, "placeholder" if key in BANK else "to make", f"{e}: {key}")
                takes = [*(ROOT / "assets/audio/sfx").glob(f"{key}_[0-9].wav"), *(ROOT / "assets/audio/sfx").glob(f"{key}.wav")]
                self.assertEqual(bool(takes), key in BANK, f"{e}: {key}")
                asked |= {key} - set(BANK)
        self.assertEqual(asked, set(LOOKS["to_make"]), "nothing is ordered that nobody plays")
        names = SOUNDS["names_in_0008"]
        self.assertEqual(set(names), {r["sound"] for r in FEEDBACK["events"].values() if r["sound"].startswith("status_")})
        for name, key in names.items():
            self.assertEqual(FX[name.removeprefix("status_")]["sound"]["start"], key)

    def test_who_is_heard(self):
        ranks = {e: r["voice_priority"] for e, r in FX.items()}
        self.assertEqual(sorted(ranks.values()), list(range(1, len(FX) + 1)))
        biggest = ["shatter", "overload", "stagger", "freeze", "ignite"]
        self.assertEqual(sorted(biggest, key=ranks.get), biggest, "the order of spec 0008, rule 5")
        for e, row in FX.items():
            if e not in RULES["burst"]:
                self.assertLess(sound_level(row["sound"]["start"]), -16.5, "under every enemy warning")
        together = heard([(0, e) for e in ("blind", "shock", "freeze", "chill", "ignite")])
        self.assertEqual([e for _, e in together], ["freeze", "ignite", "chill"])
        late = heard([(0, "blind"), (0, "shock"), (0, "chill"), (0.05, "freeze"), (0.05, "shock"), (0.11, "freeze")])
        self.assertEqual([e for t, e in late if t > 0], ["shock", "freeze"], "first come, first served after the tick")
        self.assertEqual(SOUNDS["freeze_end_skipped_by"], ["shatter", "death"])
        self.assertEqual(SOUNDS["loops_at_once"], found(r"const MAX_LOOPS := (\d+)", "scripts/combat/fx/sfx_bank.gd"))

    def test_the_tables_are_up_to_date(self):
        self.assertEqual(updated(), SPEC.read_text(), "run tools/design/test_status_looks.py --write")


if __name__ == "__main__":
    if "--write" in sys.argv:
        SPEC.write_text(updated())
    else:
        unittest.main()
