#!/usr/bin/env python3
"""Hand layout of the Queen's Rath (Act 4, the last zone, Iseult's boss zone).

Run from the repo root: python3 tools/world/levels/layouts/act4_queens_rath.py
It writes data/world/levels/act4/queens_rath.json. Edit the numbers here, not
in the JSON, then redraw the plan and rebuild the scene (docs/world/levels/README.md).

The rath is a ringfort: two walled rings round the hall on its crown. The way in
coils: in at the south, west round the outer ward, through the Kings' Gate, on
round the inner ward and up into the hall from the south-east. So most places are
given as at(angle, radius) round the crown: degrees anticlockwise from east.
Plan metres: x east, y north. Path points are [x, y, height, width].
"""
import json
import math
import sys

OUT = "data/world/levels/act4/queens_rath.json"
CX, CY = 125.0, 140.0
COLD = [0.6, 0.74, 1.0]
FIRE = [1.0, 0.45, 0.18]
EMBER = [1.0, 0.42, 0.14]


def at(deg, r):
    a = math.radians(deg)
    return round(CX + math.cos(a) * r, 1), round(CY + math.sin(a) * r, 1)


def arc(a0, a1, r, step=5.0):
    """Points along a circle round the crown."""
    n = max(1, round(abs(a1 - a0) / step))
    return [list(at(a0 + (a1 - a0) * k / n, r)) for k in range(n + 1)]


def lane(name, a0, a1, r, h0, h1, w):
    pts = arc(a0, a1, r, 9.0)
    n = len(pts) - 1
    return {"name": name, "main": True,
            "points": [[p[0], p[1], round(h0 + (h1 - h0) * k / n, 2), w] for k, p in enumerate(pts)]}


def path(name, *points):
    return {"name": name, "main": True, "points": [list(p) for p in points]}


def fosse(name, a0, a1):
    n = round(math.radians(abs(a1 - a0)) * 95 / 2.6)
    return {"name": name, "circles": [[*at(a0 + (a1 - a0) * k / n, 95), 2.6] for k in range(n + 1)]}


def pack(pid, pos, roster, count, tier="normal", radius=3.0):
    return {"id": pid, "pos": list(pos), "roster": roster, "count": count, "tier": tier, "radius": radius}


def clearing(name, pos, rx, ry, h):
    return {"name": name, "center": list(pos), "radii": [rx, ry], "height": h}


def mark(lid, pos, kind, note, **more):
    return {"id": lid, "pos": list(pos), "kind": kind, "note": note, **more}


def light(pos, h, color, energy, reach, why):
    return {"pos": list(pos), "height": h, "color": color, "energy": energy, "range": reach, "why": why}


GATE = (125.0, 54.0)
MOUND = at(174, 71)
BEACON = (at(136, 70)[0] + 1.5, at(136, 70)[1] + 11.0)
WAYPOINT = (at(136, 70)[0] - 2.0, at(136, 70)[1] - 4.0)
COACH = (at(213, 71)[0] - 3.0, at(213, 71)[1] + 5.0)
DAIS = (125.0, 153.0)
TERRACE = (90.0, 142.0)
# The throne stair's one flight, foot and head: the path climbs only here.
STAIR = [at(-58, 33), at(-66, 24)]
# Glass trees in the Queen's garden: cover, [x, y].
TREES = [[*at(104, 42)], [*at(97, 37.5)], [*at(94, 47)], [*at(87, 41.5)]]
# The court that stayed: kneeling groups that split the court into lanes, [x, y, yaw, people].
KNEELERS = [[*at(43, 38), 60, 4], [*at(40, 46), 60, 4], [*at(33.5, 47.5), 60, 5], [*at(26, 36.5), 60, 4], [*at(27, 47), 60, 3]]
# Lamps of the Lantern Walk and the wards: [x, y, 1 if a cold spark still lives in it].
LAMPS = [[121.0, 40.0, 1], [129.5, 47.0, 1]]
for k, (deg, r) in enumerate([
        (262, 81), (249, 65), (240, 75), (229, 65), (199, 76), (193, 65), (186, 76), (160, 65), (154, 75), (147, 65),
        (127, 60), (118, 71), (108, 72), (80, 47), (72, 36), (64, 47), (56, 36), (15, 47), (7, 36), (-2, 47), (-11, 36), (-20, 47),
        (-30, 31), (-46, 50)]):
    LAMPS.append([*at(deg, r), 1 if k == 0 or k % 3 == 1 or deg < 90 and k % 2 else 0])
LAMPS[10] = [61.4, 176.1, 1]  # over the vigil lane, clear of the house front beside it
LAMPS[11][2] = 1  # (70.5, 175.4): dead, it left the hero dark at its own foot
LAMPS[[lamp[:2] for lamp in LAMPS].index([91.7, 202.7])][2] = 1  # up-screen of the beacon lane's end
# Four more that still burn, where a fight stood in the dark.
LAMPS += [[91.9, 83.2, 1], [48.0, 161.5, 1], [62.0, 198.5, 1], [168.5, 172.0, 1]]
# And where he was lost between two fights, each one up the way from him.
LAMPS += [[119.8, 52.0, 1], [112.6, 70.6, 1], [79.0, 91.6, 1], [60.7, 115.3, 1], [105.4, 193.9, 1], [160.0, 144.4, 1], [159.2, 134.4, 1], [74.4, 181.4, 1], [158.4, 153.4, 1]]
# The run from the farriers' row round the kings' mound: one dark patch there put his own
# light on, and it then hid him on the paler court for 35 m.
LAMPS += [[49.4, 132.1, 1], [54.5, 124.5, 2]]
# A dead lamp beside a burning one reads as a mistake.
LAMPS = [
    lamp for lamp in LAMPS
    if lamp[2] or not any(other[2] and math.dist(lamp[:2], other[:2]) < 4.0 for other in LAMPS)
]

PACKS = [
    pack("p01_causeway_hounds", (125, 47), "ash_hound", 3, radius=1.4),
    pack("p02_gate_court", at(265, 70), "ash_wretch+queens_lanternguard", 6, radius=3.5),
    pack("p03_household_lane", at(243, 70), "gutter_rats", 7, "ambusher", 2.4),
    pack("p04_stable_lane", at(229, 70), "ash_wretch", 5, radius=2.2),
    pack("p05_coach_yard", at(212, 71), "dullahan+ash_hound", 5, "elite", 4.5),
    pack("p06_farriers_row", at(197, 70), "ash_hound", 5, radius=2.2),
    pack("p07_kings_seat", at(177, 65), "bean_si+ash_wretch", 6, "rare", 2.6),
    pack("p08_kings_seat_far", at(168, 74), "shardbound", 3, radius=2.0),
    pack("p09_vigil_lane", at(153, 70), "ash_wretch", 5, radius=2.2),
    pack("p10_beacon_moths", (BEACON[0] - 7, BEACON[1] - 4), "lantern_moths", 5, "neutral", 2.0),
    pack("p11_beacon_lane", at(122, 68), "glass_alchemist+ash_wretch", 5, radius=2.4),
    pack("p12_kings_gate", at(110, 58), "queens_lanternguard", 2, radius=1.2),
    pack("p13_glass_garden", at(96, 42), "glass_alchemist+lantern_moths", 6, radius=4.0),
    pack("p14_pentice", at(76, 42), "gutter_rats", 7, "ambusher", 2.4),
    pack("p15_pentice_end", at(58, 42), "ash_wretch+bean_si", 5, radius=2.4),
    pack("p16_kneeling_court", at(35, 42), "shardbound+ash_wretch", 7, "elite", 4.0),
    pack("p17_lamplit_walk", at(12, 42), "ash_wretch", 5, radius=2.2),
    pack("p18_lamplit_walk_south", at(-8, 42), "glass_alchemist+ash_hound", 5, radius=2.2),
    pack("p19_guard_court", at(-34, 40), "queens_lanternguard+ash_wretch", 8, "rare", 3.8),
    pack("p20_throne_stair", at(-61, 31), "queens_lanternguard", 2, radius=1.2),
    pack("p21_iseult", (125, 145), "iseult_black_queen", 1, "boss", 0.5),
]

LANDMARKS = [
    mark("stair_head", (125, 30), "stair_head", "the head of the Queen's stair: two lamp pillars, the quarter's cold light behind"),
    mark("rath_gate", GATE, "rath_gate", "the outer gate, both drums thrown down by the fall; her banner still on one"),
    mark("household_forge", at(262, 84), "brazier", "the guards' watch-fires, still burning by the gate"),
    mark("death_coach", COACH, "death_coach", "the Dullahan's black coach, its lamps out and its pole on the ground", block=2.3),
    mark("kings_seat", MOUND, "kings_seat", "the old kings' mound, where they were named before there was a Queen: stone chair, ring of stones", block=4.4),
    mark("first_beacon", BEACON, "first_beacon",
         "the First Beacon: the Beacon Road starts here, its great iron basket cold, star-glass grown through the bars", block=3.6),
    mark("kings_gate", at(110, 56), "kings_gate", "the Kings' Gate into the inner ward: one drum whole, one fallen"),
    mark("pentice_walk", at(75, 52), "pentice", "covered walk along the inner wall, half its slates gone"),
    mark("throne_lamps", at(-61, 28), "throne_stair", "the way up to the hall: broad worn steps between four lamp pillars"),
    mark("great_hall", (125, 140), "great_hall",
         "the throne hall: two walls of tall windows still up, the other two and the roof gone the night the star broke"),
    mark("ember_heart", DAIS, "ember_heart",
         "the Ember Heart: the star's broken core hung over her chair in the cradle meant to bind it, one ember alive in it", block=4.3),
    mark("court_splinters", (153, 170), "splinters", "star-glass come up among the kneeling court"),
    mark("dawn_terrace", TERRACE, "dawn_terrace", "the west terrace over the city, where the first dawn is seen"),
]

LIGHTS = [
    light(at(262, 84), 1.4, FIRE, 3.4, 14, "brazier by the outer gate"),
    light(at(228, 79), 2.5, FIRE, 2.6, 15, "house fire, the stables"),
    light(at(158, 80), 2.5, FIRE, 2.4, 15, "house fire, the vigil lane"),
    light(BEACON, 6.6, COLD, 3.6, 17, "star-glass in the First Beacon"),
    light(MOUND, 3.4, COLD, 3.4, 14, "star-glass on the kings' mound"),
    light(at(-61, 28), 3.0, COLD, 3.8, 16, "lamp pillars on the throne stair"),
    light((136.4, 120.1), 3.0, COLD, 2.8, 13, "lamp pillars at the stair's head, before the dark mouth of the hall"),
    light(DAIS, 4.4, EMBER, 6.0, 28, "the Ember Heart"),
    light((112.5, 153.0), 2.0, COLD, 2.6, 12, "star-glass in the hall's west corner"),
    light((138.0, 156.0), 2.0, COLD, 2.6, 12, "star-glass in the hall's east corner"),
    light((154.5, 168.5), 2.4, COLD, 2.0, 12, "star-glass in the kneeling court"),
    light((63.4, 104.6), 2.2, COLD, 2.2, 10, "star-glass in the coach lamps"),
    light((120.7, 183.0), 2.3, COLD, 2.0, 11, "glass fruit in the Queen's garden"),
    light(WAYPOINT, 1.6, [1.0, 0.6, 0.3], 1.4, 7, "waypoint ember (PLACEHOLDER)"),
]

GAP_OUT, GAP_IN = 3.4, 4.2  # degrees left open for each gate
ZONE = {
    "_doc": "The Queen's Rath (Act 4, last zone): the ringfort palace of Iseult the Black Queen, one way through "
            "(README 'One way through'), boss zone (README 'Boss zones'). Generated by "
            "tools/world/levels/layouts/act4_queens_rath.py: edit that, not this. "
            "docs/world/levels/act4/queens_rath/plan.md explains every feature.",
    "id": "act4_queens_rath",
    "display_name": "The Queen's Rath",
    "act": 4,
    "bounds": [0, 0, 250, 250],
    "cell": 1.0,
    "seed": 4412,
    "climate": "res://data/climate/ruined_city.tres",
    "dresser": "res://tools/world/levels/dress_rath.gd",
    "bank": {"rise": 0.4, "max": 0.9},
    "paths": [
        path("causeway", (125, 32, 1.0, 6), (125, 41, 1.2, 4.6), (125, 52, 1.6, 4.4), (124, 63, 1.9, 7)),
        lane("household_lane", 258, 222, 70, 2.0, 2.4, 7),
        lane("farriers_row", 204, 183, 70, 2.5, 2.7, 6.5),
        lane("vigil_lane", 164, 146, 70, 2.8, 3.0, 6.5),
        path("kings_gate", (*at(126, 69), 3.1, 7), (*at(114, 67), 3.3, 6.5), (*at(110, 60), 3.5, 4.2), (*at(109, 52), 3.8, 4.0),
             (*at(105, 46), 4.1, 6)),
        lane("pentice_walk", 86, 48, 42, 4.3, 4.6, 6.5),
        lane("lamplit_walk", 22, -22, 42, 4.7, 5.0, 6.5),
        path("throne_stair", (*at(-46, 37), 5.05, 6), (*STAIR[0], 5.1, 5), (*STAIR[1], 6.6, 5), (*at(-70, 17), 6.6, 6)),
        path("hall_floor", (125, 133, 6.6, 26), (125, 145, 6.6, 26)),
        path("west_door", (113, 146, 6.6, 5), (104, 145, 6.5, 4.4), (96, 143, 6.4, 6)),
    ],
    "clearings": [
        clearing("gate_court", at(266, 70), 13, 9.5, 2.0),
        clearing("coach_yard", at(213, 71), 15, 12, 2.45),
        clearing("kings_seat", MOUND, 13, 13, 2.75),
        clearing("beacon_court", at(136, 70), 12, 12, 3.05),
        clearing("glass_garden", at(96, 42), 13, 9.5, 4.2),
        clearing("kneeling_court", at(35, 41.5), 11.5, 11.5, 4.65),
        clearing("guard_court", at(-35, 40), 11, 10, 5.05),
        clearing("throne_hall", (125, 139), 14.5, 16, 6.6),
        clearing("dawn_terrace", TERRACE, 8, 8, 6.4),
    ],
    "pools": [fosse("fosse_west", 238, 265.4), fosse("fosse_east", 274.6, 302)],
    "togher": [],
    "markers": {"entrance": [125, 34], "player_spawn": [125, 38], "waypoint": [round(v, 1) for v in WAYPOINT],
                "exit": [86.5, 142], "exit_next_zone": "act4_hospice_last_lantern", "exit_opens_after": "p21_iseult"},
    "boss_arena": {"pack": "p21_iseult", "clearing": "throne_hall"},
    "chokepoints": [
        {"pos": list(GATE), "label": "outer gate 4.4 m"},
        {"pos": list(at(109.5, 56)), "label": "Kings' Gate 4 m"},
        {"pos": list(at(-65, 25)), "label": "throne stair 4.4 m"},
    ],
    "packs": PACKS,
    "landmarks": LANDMARKS,
    "lights": LIGHTS,
    "obstacles": [[x, y, 0.8] for x, y in TREES] + [[x, y, 1.5] for x, y, _, _ in KNEELERS]
    + [[round(WAYPOINT[0], 1), round(WAYPOINT[1] + 3.4, 1), 0.8]],
    "city": {
        # Every house, lamp and stone rolls dice of its own, so an edit rebuilds what is near it (#346).
        "own_seeds": True,
        "kennels": ["household_lane", "farriers_row", "vigil_lane"],
        # The outer ward burns: ranges that must be alight, each up the screen from the way it lights.
        "alight": [[131.6, 76.5], [107.0, 77.1], [61.5, 177.7], [96.0, 205.0]],
        # How pale the paving is worn: along the way, in a fight, and in the fights where
        # that much would read as snow (mob_contrast.gd --hero measures it).
        # Where the feet go, corner to corner: worn pale even hard by a wall.
        "walked": [
            [[125.0, 38.0], [123.0, 54.2], [121.2, 61.0], [83.8, 87.0], [77.0, 93.5], [63.9, 112.4], [59.7, 123.3], [58.5, 133.0],
             [60.5, 159.5], [63.5, 167.8], [68.5, 176.8], [85.1, 192.3], [88.2, 194.5], [96.8, 198.0], [103.0, 195.5], [112.1, 188.2],
             [128.2, 183.0], [146.8, 173.0], [154.2, 168.0], [163.0, 150.2], [164.0, 145.2], [164.0, 134.8], [161.8, 126.5], [145.8, 114.5],
             [142.2, 114.0], [111.0, 143.2], [104.2, 143.5], [86.5, 142.0]],
        ],
        # Cleared behind the hero, where a block or a beam stood against his back.
        "cleared": [[161.4, 151.8, 2.4], [120.6, 59.4, 3.0], [163.0, 141.6, 2.0], [160.2, 153.2, 2.6]],
        "pale_spots": [[62.6, 171.8, 5.0, 2.0, 1.1], [123.8, 47.9, 5.0, 2.0, 0.75], [115.8, 64.8, 5.0, 2.5, 1.2], [64.7, 111.3, 5.0, 2.0, 1.1], [69.5, 177.7, 5.0, 2.0, 1.1], [101.8, 196.1, 5.0, 1.5, 0.5], [109.5, 189.8, 5.0, 2.0, 1.1], [118.6, 186.1, 5.0, 1.5, 0.5], [164.0, 140.4, 5.0, 2.4, 1.4], [163.2, 130.4, 5.0, 2.0, 1.1], [118.7, 135.8, 5.0, 1.5, 0.85], [64.8, 102.4, 5.0, 1.5, 0.5], [158.9, 159.4, 5.0, 2.0, 0.9], [58.8, 130.1, 5.0, 2.6, 1.7], [59.8, 150.0, 5.0, 2.0, 1.1], [84.0, 191.4, 5.0, 2.0, 1.1], [92.6, 196.3, 5.0, 2.5, 1.6], [163.0, 150.2, 6.0, 3.2, 2.4], [111.5, 142.7, 5.0, 2.0, 1.1], [89.0, 197.7, 5.0, 2.0, 1.1], [121.6, 58.2, 5.5, 2.6, 1.2], [76.4, 184.9, 5, 2.4, 1.45], [125.6, 129.3, 5, 2.2, 1.1], [60.2, 120.8, 5, 2.2, 1.1], [82.6, 88.2, 5, 2.4, 1.2], [70.0, 103.6, 5, 2.2, 1.1], [148.6, 117.6, 5, 2, 1.1], [135.2, 180.8, 5, 2, 0.9], [60.6, 160.6, 5, 2.6, 1.6], [81.4, 187.0, 4, 2.0, 1.0]]
        # Between those: every dark metre the run over the whole way found (way_ground.gd).
        + [[124.4, 42.9, 4.5, 2.2, 0.95], [123.4, 50.9, 4.5, 2.2, 1.15], [97.7, 77.3, 4.5, 2.4, 1.3], [88.7, 83.5, 4.5, 2.2, 0.95], [85.4, 85.8, 4.5, 2.4, 1.3], [68.1, 106.3, 4.5, 2.2, 1.15], [59.5, 124.1, 4.5, 2.2, 1.15], [58.5, 134, 4.5, 2.2, 1.15], [58.7, 138, 4.5, 2.2, 1.15], [59.3, 144, 4.5, 2.2, 1.15], [60.1, 154, 4.5, 2.2, 1.15], [73.1, 181.1, 4.5, 2.2, 0.95], [156.6, 163.8, 4.5, 2.2, 0.95], [158.5, 160.2, 4.5, 2.2, 0.95], [164, 136.4, 4.5, 2.2, 0.95], [161.8, 126.7, 4.5, 2.2, 1.15], [158.7, 124.2, 4.5, 2.2, 0.95], [145.9, 114.8, 4.5, 2.2, 1.15], [132.3, 123.1, 4.5, 2.2, 0.95], [129.4, 125.8, 4.5, 2.2, 1.15], [122.9, 132, 4.5, 2.2, 1.15], [118.5, 136.1, 4.5, 2.2, 0.95], [115.6, 138.9, 4.5, 2.2, 0.95], [108.4, 143.5, 4.5, 2.2, 0.95], [88.4, 142.2, 4.5, 2.2, 0.95], [123, 53.9, 4.5, 2.2, 1.15]],
        "trodden": {
            "way": 0.8,
            "fights": 1.0,
            "p02_gate_court": 0.8,
            "p04_stable_lane": 0.8,
            "p05_coach_yard": 0.85,
            "p06_farriers_row": 1.0,
            "p07_kings_seat": 0.9,
            "p11_beacon_lane": 0.65,
            "p12_kings_gate": 0.45,
            "p13_glass_garden": 0.55,
            "p14_pentice": 0.6,
            "p15_pentice_end": 0.35,
            "p16_kneeling_court": 0.45,
            "p17_lamplit_walk": 0.35,
            "p18_lamplit_walk_south": 0.7,
            "p19_guard_court": 0.35,
            "p20_throne_stair": 0.6,
            "p21_iseult": 0.5,
        },
        # Pale ash under the fights that stood dark on dark (dress_city.ash_at).
        "ash_fall": {
            "p01_causeway_hounds": 0.5,
            "p02_gate_court": 0.75,
            "p03_household_lane": 0.8,
            "p07_kings_seat": 0.8,
        },
        "town": [1, 1, 249, 249],
        "walls": [
            {"name": "outer_wall", "points": arc(270 + GAP_OUT, 630 - GAP_OUT, 86), "height": 8.0, "thickness": 2.4,
             "broken_ends": [True, True]},
            {"name": "inner_wall", "points": arc(110 + GAP_IN, 470 - GAP_IN, 56), "height": 9.0, "thickness": 2.2},
        ],
        "towers": [list(at(d, 87)) for d in (30, 62, 96, 150, 188, 222)],
        "street_fires": [[*at(252, 77), 0.9], [*at(221, 61.5), 0.9], [*at(203, 79), 1.0], [*at(190, 62.5), 0.9],
                         [*at(161, 62.5), 0.9], [*at(147, 78), 0.9], [*at(124, 77), 1.0]],
        "keep_clear": [[125, 28, 8], [125, 54, 9], [*at(262, 84), 5], [COACH[0] - 2, COACH[1] + 3, 5],
                       [BEACON[0], BEACON[1] + 1, 7], [*at(110, 56), 8], [TERRACE[0], TERRACE[1], 12]],
        "paved_paths": [],
    },
    "solasi": {"lamps": LAMPS},
    "rath": {"center": [CX, CY], "inner_wall": 56, "outer_wall": 86, "trees": TREES, "kneelers": KNEELERS, "stair": STAIR,
             "hall": [108.5, 121.5, 141.5, 159.5]},
    "plan_px": 5,
    "plan_blocked_rgb": [46, 40, 38],
    "plan_legend": [
        [[126, 110, 84], "walkable ground (wards, courts, hall)"],
        [[46, 40, 38], "ranges, gardens, plots (blocked)"],
        [[20, 26, 40], "the fosse (blocked)"],
        [[150, 146, 140], "ring walls and towers"],
    ],
    "plan_shapes": [
        {"kind": "line", "points": [[108.5, 121.5], [108.5, 159.5], [141.5, 159.5]], "width": 1.6, "label": ""},
    ],
    "preview_shots": [
        ["causeway", 125, 43], ["gate_court", *at(266, 68)], ["household_lane", *at(243, 70)], ["coach_yard", *at(212, 70)],
        ["kings_seat", *at(178, 63)], ["vigil_lane", *at(154, 70)], ["first_beacon", *at(135, 70)], ["kings_gate", *at(111, 61)],
        ["glass_garden", *at(96, 41)], ["pentice", *at(72, 42)], ["kneeling_court", *at(33, 39)], ["lamplit_walk", *at(3, 42)],
        ["guard_court", *at(-36, 39)], ["throne_stair", *at(-62, 30)], ["throne_hall", 125, 141], ["ember_heart", 122, 146],
        ["dawn_terrace", 91, 142],
    ],
}


def main():
    lines = ["{"]
    items = list(ZONE.items())
    for i, (key, value) in enumerate(items):
        comma = "," if i < len(items) - 1 else ""
        if isinstance(value, list) and value and isinstance(value[0], (dict, list)):
            # One entry per line reads better in a diff than one number per line.
            lines.append(f" {json.dumps(key)}: [")
            lines += [f"  {json.dumps(v)}{',' if j < len(value) - 1 else ''}" for j, v in enumerate(value)]
            lines.append(f" ]{comma}")
        else:
            lines.append(f" {json.dumps(key)}: {json.dumps(value)}{comma}")
    lines.append("}")
    assert json.loads("\n".join(lines)) == json.loads(json.dumps(ZONE))
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
