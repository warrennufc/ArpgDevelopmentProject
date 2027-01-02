"""Draws the skill pictures: one sheet a class, six across, in the order of data/skills/trees.json.

    python3 docs/art/ui/build_skills.py assets/ui/skills CHROMIUM

Each picture is put together from a few hand-written shapes on a 100 x 100 field: a lit figure on
dark ground, with the colour of its element behind it (physical steel, fire, frost, lightning,
chaos; bronze for what has none). Chromium draws the sheet. CHROMIUM is its program file.
After the 31 skills come the basic attack and the class dodge.
"""

import json
import math
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[3]
CELL, ACROSS = 128, 6
# element: (glow, deep ground, figure's light, figure's shade)
LOOK = {
    "physical": ("#6f8296", "#0b0e12", "#f0f3f6", "#77879a"),
    "fire": ("#d8541a", "#170603", "#ffe6b0", "#e8701c"),
    "frost": ("#3f86c9", "#040b15", "#eef9ff", "#63a9e0"),
    "lightning": ("#7a63d8", "#0a0716", "#f7f2ff", "#a793f2"),
    "chaos": ("#7a2a9c", "#0d0413", "#efd2f7", "#a04ec4"),
    "": ("#93703a", "#0f0b06", "#f4e2b8", "#b08a4a"),
}


def turn(a, body, x=50, y=50):
    return f'<g transform="rotate({a} {x} {y})">{body}</g>'


def move(x, y, body, k=1.0, kx=None):
    return f'<g transform="translate({x} {y}) scale({kx or k} {k})">{body}</g>'


def p(d, cls="f"):
    return f'<path class="{cls}" d="{d}"/>'


def ring(x, y, r, w=5, cls="l", dash=""):
    extra = f' stroke-dasharray="{dash}"' if dash else ""
    return f'<circle class="{cls}" cx="{x}" cy="{y}" r="{r}" stroke-width="{w}"{extra}/>'


def line(d, w=5, cls="l"):
    return f'<path class="{cls}" stroke-width="{w}" d="{d}"/>'


def star(x, y, r, n=8, inner=0.35, a0=-90):
    pts = []
    for i in range(2 * n):
        a = math.radians(a0 + 180 * i / n)
        q = r if i % 2 == 0 else r * inner
        pts.append(f"{x + q * math.cos(a):.1f},{y + q * math.sin(a):.1f}")
    return p("M" + "L".join(pts) + "Z")


# --- shapes, each around the middle of the field unless it says otherwise ---------------------------
AXE = p("M47 18 L53 18 L55 92 L46 92 Z", "w") + p("M53 22 C68 12 84 16 88 28 C90 42 86 52 74 60 C72 48 64 42 54 42 Z")
TWO_AXE = AXE
TARGE = p("M50 12 A38 38 0 1 0 50.1 12 Z") + ring(50, 50, 28, 3, "d") + ring(50, 50, 10, 0, "k") + "".join(
    f'<circle class="k" cx="{50 + 33 * math.cos(i * math.pi / 5):.1f}" cy="{50 + 33 * math.sin(i * math.pi / 5):.1f}" r="2.4"/>'
    for i in range(10))
SKEAN = p("M50 6 L57 22 L56 62 L44 62 L43 22 Z") + p("M34 62 L66 62 L66 68 L34 68 Z", "w") + p("M45 68 L55 68 L56 92 L44 92 Z", "w") + line("M50 16 L50 58", 1.6, "d")
ARROW = p("M47.5 22 L52.5 22 L52.5 88 L47.5 88 Z", "w") + p("M50 4 L61 28 L50 23 L39 28 Z") + p("M47 74 L36 84 L36 96 L47 88 Z M53 74 L64 84 L64 96 L53 88 Z")
BOW = line("M34 8 C78 24 78 76 34 92", 6.5) + line("M34 8 L34 92", 1.6)
FLAME = p("M50 6 C56 24 80 36 78 62 C76 82 62 94 50 94 C36 94 22 82 22 62 C22 48 32 42 34 28 C42 34 44 42 44 48 C52 40 54 22 50 6 Z") + p("M50 50 C54 60 64 64 62 76 C61 84 56 88 50 88 C43 88 38 83 38 75 C38 66 47 62 50 50 Z", "g")
DROP = p("M50 8 C60 30 76 46 76 64 A26 26 0 0 1 24 64 C24 46 40 30 50 8 Z") + line("M36 64 A15 15 0 0 0 48 79", 4, "g")
BOLT = p("M58 4 L24 54 L46 54 L36 96 L78 40 L54 40 Z")
SHARD = p("M50 4 L66 34 L58 92 L42 92 L34 34 Z") + p("M50 4 L53 40 L50 92 L42 92 L34 34 Z", "g")
HEART = p("M50 88 C14 60 12 42 16 30 C22 14 42 14 50 32 C58 14 78 14 84 30 C88 42 86 60 50 88 Z")
EYE = p("M6 50 C26 20 74 20 94 50 C74 80 26 80 6 50 Z") + '<circle class="k" cx="50" cy="50" r="16"/><circle class="g" cx="50" cy="50" r="6"/>'
BOOT = p("M30 10 L58 10 L58 56 C64 64 84 64 88 78 L88 88 L30 88 Z") + line("M30 24 L58 24 M30 80 L88 80", 2.5, "d")
TREE = p("M45 94 L47 60 L30 44 L33 41 L47 52 L48 34 L52 34 L53 50 L68 36 L71 40 L54 60 L57 94 Z", "w") + p("M50 4 C68 4 74 16 72 22 C86 24 88 42 76 46 C70 52 62 48 58 44 C54 50 44 50 40 44 C34 50 22 48 20 40 C14 28 26 20 30 22 C30 10 40 4 50 4 Z")
HORN = p("M12 30 C34 52 58 48 84 18 L94 46 C74 78 36 78 8 40 Z") + line("M30 48 L26 60 M48 52 L48 68", 4, "d")
MOUTH = p("M10 50 C26 30 38 34 50 40 C62 34 74 30 90 50 C74 78 26 78 10 50 Z") + p("M22 51 C38 46 62 46 78 51 C64 66 36 66 22 51 Z", "k")
WAVES = line("M62 30 A30 30 0 0 1 62 70", 5) + line("M74 20 A44 44 0 0 1 74 80", 5) + line("M86 10 A58 58 0 0 1 86 90", 4)
HAND = p("M30 94 L28 58 C20 48 14 42 18 38 C24 36 30 44 34 48 L32 18 C33 12 40 12 41 18 L44 42 L45 10 C46 4 54 4 54 10 L55 42 L60 14 C62 8 69 10 68 16 L65 46 L72 28 C75 23 81 26 79 32 L70 66 L68 94 Z")
OAK_LEAF = p("M48 96 L48 70 C34 74 26 66 30 58 C18 56 18 44 28 42 C20 32 30 24 38 28 C38 16 46 8 50 4 C54 8 62 16 62 28 C70 24 80 32 72 42 C82 44 82 56 70 58 C74 66 66 74 52 70 L52 96 Z") + line("M50 18 L50 70 M50 40 L38 34 M50 40 L62 34 M50 56 L38 50 M50 56 L62 50", 2, "d")
GATE = p("M14 94 L14 44 C14 20 32 8 50 8 C68 8 86 20 86 44 L86 94 L72 94 L72 46 C72 32 62 24 50 24 C38 24 28 32 28 46 L28 94 Z") + line("M38 30 L38 94 M50 26 L50 94 M62 30 L62 94 M28 54 L72 54 M28 74 L72 74", 3.5)
FEATHER = p("M78 6 C86 34 74 64 38 80 L30 94 L26 92 L34 76 C26 50 44 18 78 6 Z") + line("M74 14 C66 42 52 62 34 78", 2, "d")
HAWK = p("M50 40 C60 24 78 18 98 20 C90 30 84 44 66 50 L60 62 L66 82 L50 72 L34 82 L40 62 L34 50 C16 44 10 30 2 20 C22 18 40 24 50 40 Z")
SPIKE = p("M50 6 L57 46 L94 74 L54 62 L50 62 L46 62 L6 74 L43 46 Z")
KEG = p("M28 24 C22 42 22 70 28 90 L72 90 C78 70 78 42 72 24 Z", "w") + line("M26 38 L74 38 M24 76 L76 76", 5) + line("M52 24 C52 12 62 14 64 6", 3) + star(66, 6, 9, 6, 0.4)
BAND = p("M14 34 L72 14 L86 30 L86 48 L28 70 L14 52 Z") + line("M18 46 L82 24 M22 58 L84 38", 3, "d") + p("M62 46 L74 90 L62 82 L54 92 L50 52 Z")
SNARE = line("M22 92 C22 40 40 10 78 12", 6, "w") + line("M78 12 L78 46", 2.5) + ring(78, 62, 15, 4) + line("M12 93 L60 93", 5)
SUN = '<circle class="f" cx="50" cy="50" r="23"/>' + "".join(turn(a, p("M46 18 L50 2 L54 18 Z" if a % 60 == 0 else "M47 20 L50 10 L53 20 Z")) for a in range(0, 360, 30))
ORB = ring(50, 50, 33, 3) + '<circle class="f" cx="50" cy="50" r="23"/>' + star(50, 50, 20, 4, 0.22)
COALS = p("M10 84 L22 62 L38 66 L46 50 L60 52 L66 66 L80 62 L92 84 Z", "w") + p("M20 80 L28 68 L36 70 L32 80 Z M46 78 L50 58 L58 60 L60 78 Z M70 80 L74 68 L80 72 L82 80 Z", "g")
FLAKE = "".join(turn(a, line("M50 50 L50 8 M50 20 L40 11 M50 20 L60 11 M50 34 L42 27 M50 34 L58 27", 4)) for a in range(0, 360, 60))
CLOAK = p("M50 4 C66 4 72 18 70 32 C86 48 90 74 88 96 L62 88 L50 96 L38 88 L12 96 C10 74 14 48 30 32 C28 18 34 4 50 4 Z") + p("M50 14 C59 14 62 24 60 33 C57 40 43 40 40 33 C38 24 41 14 50 14 Z", "k")
GLASS = p("M50 4 L74 26 L68 74 L50 96 L32 74 L26 26 Z") + line("M26 26 L50 36 L74 26 M50 36 L50 96 M32 74 L50 36 L68 74", 2, "d")
FLINT = p("M12 66 L34 38 L60 44 L52 72 L24 84 Z", "w") + p("M58 30 L90 12 L94 26 L66 44 Z") + star(56, 46, 20, 8, 0.25)
BROKEN = p("M50 8 A42 42 0 1 0 90 62 L74 56 L82 40 L66 42 L66 22 L52 28 Z") + line("M52 28 L50 52 L30 60 M50 52 L62 72", 3, "d")
COIN = '<circle class="f" cx="50" cy="50" r="30"/>' + ring(50, 50, 23, 2.5, "d") + line("M50 34 L50 66 M38 50 L62 50", 5, "d")
RUN = lambda n=3: "".join(line(f"M{4 + 4 * i} {30 + 18 * i} L{34 - 4 * (i % 2)} {30 + 18 * i}", 4, "s") for i in range(n))


def small(body, x, y, k):
    return move(x - 50 * k, y - 50 * k, body, k)


def many(body, places):
    return "".join(small(turn(a, body), x, y, k) for x, y, k, a in places)


WARRIOR = {
    "sundering_strike": turn(-28, AXE) + line("M6 92 L34 82 L44 94 L62 80 L94 92", 4, "s"),
    "shield_rush": RUN() + small(TARGE, 62, 50, 0.84),
    "shield_bash": small(TARGE, 38, 54, 0.74) + star(78, 34, 22, 7, 0.35),
    "shoulder_first": small(turn(0, BOOT), 60, 50, 0.84) + RUN(),
    "hold_the_line": small(TARGE, 50, 50, 0.9) + line("M8 20 L8 80 M92 20 L92 80", 5),
    "answering_edge": small(TARGE, 36, 62, 0.64) + small(turn(32, AXE), 64, 42, 0.86),
    "paid_in_iron": small(TARGE, 50, 50, 0.94) + small(HEART, 50, 52, 0.36).replace('class="f"', 'class="r"'),
    "rooted_oak": OAK_LEAF,
    "iron_oath": small(HAND, 50, 50, 0.72) + "".join(turn(a, p("M50 22 L43 6 L57 6 Z")) for a in range(0, 360, 45)),
    "weight_of_the_targe": small(TARGE, 50, 36, 0.66) + line("M14 76 L86 76 M24 88 L76 88", 7),
    "the_last_gate": GATE,
    "cleave": line("M10 70 A46 46 0 0 1 90 62", 9, "s") + small(turn(58, AXE), 50, 46, 0.84),
    "headlong": RUN() + small(turn(74, AXE), 58, 48, 0.9) + small(DROP, 82, 82, 0.24).replace('class="f"', 'class="r"'),
    "blood_up": small(DROP, 50, 54, 0.82).replace('class="f"', 'class="r"') + p("M50 2 L62 18 L54 18 L54 28 L46 28 L46 18 L38 18 Z"),
    "reapers_spin": line("M50 10 A40 40 0 0 1 90 50", 7, "s") + line("M50 90 A40 40 0 0 1 10 50", 7, "s") + small(turn(40, AXE), 50, 50, 0.72),
    "open_veins": many(line("M30 8 C48 36 52 64 70 92", 7), [(30, 50, 0.9, 0), (50, 50, 0.9, 0), (70, 50, 0.9, 0)]),
    "red_wages": many(COIN, [(36, 66, 0.72, 0), (66, 74, 0.6, 0)]) + small(DROP, 62, 28, 0.44).replace('class="f"', 'class="r"'),
    "the_heavy_road": p("M34 96 L44 8 L56 8 L66 96 Z", "w") + many(AXE, [(50, 44, 0.74, 20)]),
    "bloodrush": small(HEART, 50, 50, 0.86).replace('class="f"', 'class="r"') + line("M4 52 L30 52 L40 30 L54 74 L62 52 L96 52", 4),
    "no_quarter": turn(180, small(SKEAN, 50, 46, 0.86)) + line("M14 90 L86 90", 6),
    "red_harvest": many(AXE, [(36, 50, 0.84, -24), (64, 50, 0.84, 24)]) + small(SUN, 50, 30, 0.34).replace('class="f"', 'class="r"'),
    "battle_shout": small(MOUTH, 34, 50, 0.62) + WAVES,
    "gallowglass_charge": RUN() + small(turn(-62, AXE), 62, 50, 0.84) + star(88, 30, 12, 6),
    "called_stroke": small(HORN, 40, 34, 0.66) + small(turn(40, AXE), 64, 62, 0.66),
    "keening": "".join(ring(50, 50, r, 4, "l", d) for r, d in ((12, ""), (24, "22 6"), (36, "30 9"), (46, "34 14"))),
    "deep_lungs": p("M46 10 L54 10 L54 40 C60 30 78 34 84 54 C90 76 86 88 74 88 C60 88 56 76 54 60 L50 54 L46 60 C44 76 40 88 26 88 C14 88 10 76 16 54 C22 34 40 30 46 40 Z"),
    "breath_between_blows": line("M8 34 C30 16 42 50 62 32 C74 22 84 30 92 24 M8 56 C30 38 42 72 62 54 C74 44 84 52 92 46 M8 78 C30 60 42 94 62 76 C74 66 84 74 92 68", 6),
    "fear_feeds": EYE,
    "defiant_roar": small(MOUTH, 50, 62, 0.86) + "".join(turn(a, p("M46 24 L50 2 L54 24 Z"), 50, 62) for a in (-50, -25, 0, 25, 50)),
    "two_voices": move(0, 0, small(HORN, 40, 32, 0.66)) + f'<g transform="translate(100 100) rotate(180)">{small(HORN, 40, 32, 0.66)}</g>',
    "song_of_the_fallen_legion": many(AXE, [(22, 58, 0.66, 0), (42, 48, 0.78, 0), (64, 58, 0.66, 0), (82, 66, 0.52, 0)]),
    "basic": small(turn(30, AXE), 50, 50, 1.0),
    "dodge": line("M8 86 C22 16 66 6 84 54", 6, "s") + p("M70 50 L98 44 L84 76 Z") + small(BOOT, 34, 62, 0.5),
}
RANGER = {
    "blast_shot": turn(45, small(ARROW, 50, 62, 0.72)) + star(74, 26, 24, 9, 0.45),
    "piercing_shot": turn(60, ARROW) + line("M30 36 L40 54 M52 24 L62 42", 4, "s"),
    "pinning_shot": turn(180, small(ARROW, 50, 52, 0.84)) + line("M12 90 L40 90 M60 90 L88 90", 6),
    "hawk_on_the_rath": small(HAWK, 50, 42, 0.92) + line("M14 90 C34 78 66 78 86 90", 6),
    "evasive_stance": small(CLOAK, 56, 50, 0.84) + line("M10 30 L10 90 M20 22 L20 84", 4, "s"),
    "herons_patience": p("M62 8 L92 16 L64 20 C58 32 70 40 62 56 C56 66 46 66 44 66 L44 94 L40 94 L38 66 C26 62 12 66 6 74 C10 52 28 42 44 44 C54 42 48 28 50 18 C52 10 58 8 62 8 Z"),
    "woodkerns_stride": small(BOOT, 58, 46, 0.78) + RUN() + line("M10 92 L90 92", 4),
    "fowlers_line": line("M6 18 C40 10 70 30 94 20", 3) + small(turn(120, ARROW), 42, 40, 0.66) + small(SPIKE, 70, 74, 0.44),
    "rain_of_shafts": many(ARROW, [(24, 36, 0.58, 180), (50, 46, 0.66, 180), (76, 32, 0.58, 180)]) + line("M14 90 C34 80 66 80 86 90", 5),
    "hobbled_quarry": ring(38, 62, 20, 5) + ring(68, 62, 20, 5) + small(turn(160, ARROW), 54, 32, 0.56),
    "beacon_arrow": small(FLAME, 50, 32, 0.6) + p("M47.5 50 L52.5 50 L52.5 96 L47.5 96 Z", "w") + line("M20 92 L80 92", 5),
    "twin_cut": many(SKEAN, [(38, 50, 0.92, 32), (62, 50, 0.92, -32)]),
    "cutthroat_step": small(turn(50, SKEAN), 58, 44, 0.84) + line("M10 86 C30 92 60 90 84 70", 5, "s"),
    "blind_side": small(EYE, 50, 50, 0.9) + line("M14 88 L86 12", 8),
    "envenom": small(turn(0, SKEAN), 42, 46, 0.88) + many(DROP, [(70, 64, 0.32, 0), (60, 86, 0.22, 0)]),
    "in_and_away": line("M14 34 L70 34 M56 20 L72 34 L56 48", 7) + line("M86 66 L30 66 M44 52 L28 66 L44 80", 7),
    "leave_them_to_it": many(DROP, [(28, 30, 0.4, 0), (50, 52, 0.48, 0), (74, 74, 0.4, 0)]),
    "parting_gift": small(KEG, 62, 60, 0.66) + line("M6 30 C20 12 40 12 50 24", 5, "s") + line("M40 24 L52 26 L54 14", 5),
    "smoke_and_shadow": p("M14 78 C4 60 20 50 28 54 C24 34 44 28 52 40 C60 24 84 34 78 54 C94 54 96 76 80 80 Z") + small(CLOAK, 50, 44, 0.44).replace('class="f"', 'class="k"'),
    "held_breath": ring(50, 50, 36, 5, "l", "8 10") + small(SKEAN, 50, 50, 0.6),
    "knife_in_the_dark": small(CLOAK, 50, 48, 0.94) + small(turn(180, SKEAN), 50, 64, 0.5),
    "caltrops": many(SPIKE, [(30, 30, 0.5, 0), (70, 40, 0.52, 30), (40, 74, 0.52, -20), (80, 80, 0.36, 10)]),
    "blackpowder_keg": small(KEG, 48, 54, 0.9),
    "patient_ground": small(SPIKE, 50, 34, 0.5) + line("M10 66 L90 66 M22 78 L78 78 M34 90 L66 90", 5),
    "field_dressing": BAND,
    "driven_game": p("M12 60 C20 44 44 46 58 46 C62 34 72 30 84 30 L94 42 L78 48 C74 60 72 62 70 64 L76 92 L70 92 L60 68 L34 68 L26 92 L20 92 L22 66 Z") + line("M78 30 L74 12 M84 30 L90 14", 3),
    "yew_dipped": p("M50 96 L50 20", "f") + line("M50 96 L50 12", 4, "w") + "".join(line(f"M50 {y} L{50 + s * 26} {y - 14}", 6) for y in range(30, 90, 12) for s in (-1, 1)) + many(DROP, [(78, 86, 0.24, 0)]),
    "fast_country": line("M4 80 L26 46 L40 62 L60 24 L96 80 Z", 5) + line("M20 92 C40 84 60 98 84 90", 4, "s"),
    "snare_trap": SNARE,
    "layered_ambush": many(SPIKE, [(50, 26, 0.5, 0), (50, 52, 0.5, 0), (50, 78, 0.5, 0)]),
    "wreckers_gambit": many('<g>' + star(50, 50, 46, 9, 0.5) + "</g>", [(28, 70, 0.5, 0), (52, 46, 0.6, 15), (78, 24, 0.5, 5)]),
    "basic": small(BOW, 56, 50, 0.96) + turn(90, small(ARROW, 50, 52, 0.84)),
    "dodge": RUN(4) + p("M42 26 L70 50 L42 74 L50 50 Z") + p("M66 26 L94 50 L66 74 L74 50 Z"),
}
MAGE = {
    "fireball": turn(48, small(FLAME, 50, 44, 0.92)) + '<circle class="g" cx="34" cy="68" r="13"/>',
    "ember_bolt": turn(50, p("M50 4 L60 44 L54 96 L46 96 L40 44 Z")) + star(80, 24, 14, 6),
    "pyre": many(FLAME, [(28, 54, 0.56, 0), (72, 54, 0.56, 0), (50, 42, 0.76, 0)]) + line("M10 92 L90 92", 6),
    "banked_coals": small(COALS, 50, 54, 1.0) + many(FLAME, [(50, 26, 0.3, 0)]),
    "cauterize": small(HAND, 46, 54, 0.84) + small(FLAME, 70, 34, 0.5),
    "whin_fire": star(50, 50, 44, 11, 0.55) + small(FLAME, 50, 48, 0.44).replace('class="f"', 'class="k"'),
    "struck_flint": FLINT,
    "wake_fire": small(FLAME, 50, 46, 0.9) + small(HEART, 50, 64, 0.34).replace('class="f"', 'class="r"'),
    "firebrand": p("M46 52 L56 52 L64 96 L54 96 Z", "w") + small(FLAME, 50, 34, 0.68),
    "deep_burn": "".join(ring(50, 54, r, 4, "l") for r in (40, 28)) + small(FLAME, 50, 52, 0.46),
    "second_sun": small(SUN, 50, 44, 0.9) + line("M12 92 L88 92", 5),
    "frost_shard": turn(40, SHARD),
    "hoar_ring": ring(50, 50, 24, 5) + "".join(turn(a, p("M44 20 L50 2 L56 20 Z")) for a in range(0, 360, 36)),
    "first_frost": small(FLAKE, 50, 50, 0.94),
    "rime_ward": p("M50 6 L86 20 L82 58 C78 76 64 88 50 96 C36 88 22 76 18 58 L14 20 Z") + small(FLAKE, 50, 48, 0.54).replace('class="l"', 'class="d"'),
    "brittle": BROKEN,
    "cold_patience": p("M26 8 L74 8 L74 16 L56 48 L56 52 L74 84 L74 92 L26 92 L26 84 L44 52 L44 48 L26 16 Z") + p("M36 20 L64 20 L50 44 Z M50 62 L64 84 L36 84 Z", "k"),
    "black_ice": small(GLASS, 50, 50, 0.96) + small(BOLT, 50, 52, 0.5).replace('class="f"', 'class="k"'),
    "glacier_shell": p("M50 4 L82 30 L90 74 L66 96 L34 96 L10 74 L18 30 Z") + p("M50 34 C58 34 60 44 57 50 C68 56 68 74 68 88 L32 88 C32 74 32 56 43 50 C40 44 42 34 50 34 Z", "k"),
    "cracked_rime": ring(50, 50, 38, 7) + line("M50 12 L44 34 L58 48 L46 64 L52 88", 4),
    "long_winter": small(FLAKE, 50, 50, 0.6) + "".join(turn(a, small(SHARD, 50, 14, 0.26)) for a in range(0, 360, 45)),
    "spark_lash": line("M6 28 L30 44 L24 58 L54 52 L46 70 L76 62 L70 80 L94 74", 6) + many(star(50, 50, 40, 6), [(30, 44, 0.24, 0), (54, 52, 0.24, 0), (76, 62, 0.24, 0)]),
    "ball_of_starlight": ORB,
    "restless_glass": small(GLASS, 46, 54, 0.84) + star(74, 24, 20, 4, 0.2),
    "storm_mantle": small(CLOAK, 50, 50, 0.96) + small(BOLT, 50, 66, 0.44).replace('class="f"', 'class="k"'),
    "struck_tinder": small(BOLT, 38, 40, 0.74) + small(FLAME, 68, 68, 0.56),
    "answering_thunder": small(BOLT, 32, 50, 0.72) + WAVES,
    "whole_glass": GLASS,
    "static_field": ring(50, 50, 40, 4, "l", "12 7") + "".join(turn(a, small(BOLT, 50, 30, 0.34)) for a in range(0, 360, 90)),
    "lone_tree": small(TREE, 46, 54, 0.88) + small(BOLT, 74, 26, 0.48),
    "starfall": star(64, 62, 30, 8, 0.4) + line("M8 6 L50 48 M30 4 L58 36 M4 30 L36 58", 6, "s"),
    "basic": turn(38, p("M47 30 L53 30 L54 98 L46 98 Z", "w") + ring(50, 20, 14, 4) + p("M50 10 L56 20 L50 31 L44 20 Z")),
    "dodge": ring(30, 50, 20, 5, "l", "6 6") + star(72, 50, 26, 4, 0.2) + line("M44 50 L56 50", 4, "s"),
}
FIGURES = {"warrior": WARRIOR, "ranger": RANGER, "mage": MAGE}
OF_CLASS = {"warrior": "physical", "ranger": "physical", "mage": "lightning"}
TREE_COLOUR = {"fire": "fire", "frost": "frost", "storm": "lightning"}


def picture(body, element, passive, key):
    glow, deep, light, shade = LOOK[element]
    strength = 0.55 if passive else 0.95
    return f"""<svg viewBox="0 0 128 128"><defs>
<radialGradient id="b{key}" cx=".42" cy=".38" r=".78"><stop offset="0" stop-color="{glow}" stop-opacity="{strength}"/>
<stop offset=".55" stop-color="{glow}" stop-opacity="{strength * 0.34}"/><stop offset="1" stop-color="{deep}" stop-opacity="0"/></radialGradient>
<linearGradient id="f{key}" x1="0" y1="0" x2=".75" y2="1"><stop offset="0" stop-color="{light}"/><stop offset="1" stop-color="{shade}"/></linearGradient>
<linearGradient id="w{key}" x1="0" y1="0" x2="1" y2=".4"><stop offset="0" stop-color="#b98d5a"/><stop offset="1" stop-color="#4a3019"/></linearGradient>
<style>#g{key} .f{{fill:url(#f{key})}} #g{key} .w{{fill:url(#w{key});stroke:none}} #g{key} path.w[stroke-width]{{fill:none;stroke:#8a6238}}
#g{key} .g{{fill:{light};stroke:none}} #g{key} path.g[stroke-width]{{fill:none;stroke:{light}}} #g{key} .k{{fill:{deep};opacity:.86}} #g{key} .r{{fill:#b3201a}}
#g{key} .l{{fill:none;stroke:{light};stroke-linecap:round;stroke-linejoin:round}}
#g{key} .s{{fill:none;stroke:{shade};stroke-linecap:round;opacity:.8}} #g{key} .d{{fill:none;stroke:{deep};opacity:.6;stroke-linecap:round}}</style></defs>
<rect width="128" height="128" fill="{deep}"/><rect width="128" height="128" fill="url(#b{key})"/>
<rect width="128" height="128" filter="url(#grain)" opacity=".5"/>
<g id="g{key}" filter="url(#brush)" transform="translate(16 16) scale(.96)">{body}</g></svg>"""


def main():
    out, chromium = pathlib.Path(sys.argv[1]).resolve(), sys.argv[2]
    classes = json.loads((ROOT / "data/skills/trees.json").read_text())["classes"]
    for klass, figures in FIGURES.items():
        skills = classes[klass]["skills"]
        if [s["id"] for s in skills] + ["basic", "dodge"] != list(figures):
            sys.exit(f"{klass}: pictures and skills differ: {[s['id'] for s in skills if s['id'] not in figures]}")
        cells = []
        for i, (key, body) in enumerate(figures.items()):
            skill = skills[i] if i < len(skills) else {"kind": "core", "element": OF_CLASS[klass], "tree": ""}
            element = skill.get("element") or TREE_COLOUR.get(skill["tree"], "" if skill["kind"] != "passive" else "")
            cells.append(picture(body, element, skill["kind"] == "passive", f"{klass[0]}{i}"))
        rows = math.ceil(len(cells) / ACROSS)
        page = f"""<!DOCTYPE html><style>body{{margin:0;background:#000;display:grid;grid-template-columns:repeat({ACROSS},{CELL}px)}}
svg{{width:{CELL}px;height:{CELL}px;display:block}}</style><svg style="position:absolute;width:0;height:0"><defs>
<filter id="brush" x="-20%" y="-20%" width="140%" height="140%"><feTurbulence type="fractalNoise" baseFrequency=".09" numOctaves="3" seed="3" result="n"/>
<feDisplacementMap in="SourceGraphic" in2="n" scale="3.2" result="a"/>
<feTurbulence type="fractalNoise" baseFrequency=".03 .22" numOctaves="3" seed="8" result="m"/>
<feColorMatrix in="m" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 2.0 -.92" result="dark"/>
<feComposite in="dark" in2="a" operator="in" result="strokes"/>
<feMorphology in="a" operator="dilate" radius="1.3" result="fat"/><feGaussianBlur in="fat" stdDeviation="2.2" result="soft"/>
<feColorMatrix in="soft" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1.5 0" result="shadow"/><feOffset in="shadow" dx="1.5" dy="2.5" result="under"/>
<feMerge><feMergeNode in="under"/><feMergeNode in="a"/><feMergeNode in="strokes"/></feMerge></filter>
<filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".035 .05" numOctaves="4" seed="5"/>
<feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 2.2 -.9"/></filter></defs></svg>{''.join(cells)}"""
        with tempfile.TemporaryDirectory() as tmp:
            html = pathlib.Path(tmp) / "sheet.html"
            html.write_text(page)
            subprocess.run([chromium, "--headless", "--no-sandbox", "--hide-scrollbars", f"--window-size={CELL * ACROSS},{CELL * rows}",
                            f"--screenshot={out / klass}.png", str(html)], check=True, capture_output=True)
        print("wrote", klass, len(cells))


if __name__ == "__main__":
    main()
