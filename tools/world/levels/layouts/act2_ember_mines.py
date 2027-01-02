#!/usr/bin/env python3
"""Writes data/world/levels/act2/ember_mines.json (World & Levels tool, not shipped).

The Ember Mines are hand-laid here: every path point, clearing, pack, prop and
light below is a placed number. A script (not the JSON by hand) only so the
comments stay beside the numbers and everything solid becomes a navmesh hole
("obstacles") without being typed twice. Run it, then zone_plan.py and
build_zone.gd (docs/world/levels/README.md), and review the diff.

References: the concept view docs/art/inspiration/2026-12-26-act2-ember-mines,
the story (Dunkeel's miners dug into the empire's old ember mines; Fergal the
Unlit eats light in the mountain's heart), Agricola's woodcuts of mine works,
the copper mines of Mount Gabriel and the Great Orme, and the Act 2 bestiary
(docs/design/creatures/bestiary.md, PR 50).
"""

import json
import math
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/world/levels/act2/ember_mines.json"

# Pit props: two posts and a cap across the way, [x, y, plan yaw of the way,
# clear width]. Only the posts stand on the floor.
SETS = [
    [151.5, 80, 172, 5.6], [154.2, 74, 165, 5.4], [156, 68, 165, 5.6],
    [150, 39.5, 236, 5.4], [145, 36, 236, 5.0], [138.5, 32.8, 250, 5.2],
    [62.5, 108.5, 320, 5.6], [57.5, 114.5, 320, 5.6], [54.4, 121.5, 344, 6.0],
]

# Leaning stulls wedged across the narrow stope: [x, y, plan yaw, width].
STULLS = [[95.5, 43, 321, 3.6], [88.3, 52.6, 324, 2.9], [83.8, 60.5, 335, 2.8]]

# The empire's harvest frames: a dead crystal clamped in iron over a stone
# trough, [x, y, plan yaw, height]. Two files make three lanes through the hall.
FRAMES = [
    [49.5, 139, 20, 3.4], [49, 146.5, 5, 3.0], [50.5, 153.5, 350, 3.6],
    [64, 137.5, 10, 3.2], [66, 145, 0, 3.6], [64.5, 152.5, 350, 2.8],
]

# Dead crystal breaking through the floor, solid: [x, y, radius, height].
CRYSTALS = [
    [150.5, 57, 0.9, 1.9], [171, 46, 1.0, 2.3], [101, 26.5, 1.0, 2.2], [122, 41, 1.0, 2.4],
    [66.5, 73.5, 0.9, 1.8], [84, 98, 1.1, 2.4], [62.5, 101.5, 0.9, 2.0],
    [50, 199, 1.0, 2.4], [90, 203.6, 0.8, 1.5], [104, 211, 0.8, 1.6],
    # Round the rim of the heart; nothing solid stands in the middle of the fight.
    [110.5, 239, 1.2, 2.4], [110.5, 248.5, 1.5, 3.8], [114.5, 254, 1.4, 3.4], [125.5, 259, 1.3, 3.6],
    [140.5, 253.5, 1.2, 2.6], [142.5, 245, 1.0, 1.8], [138, 234, 0.9, 1.3],
]

# The great prisms of the heart, rooted in the wall behind the floor and leaning
# over it: [x, y, plan yaw they lean toward, length, radius, degrees off upright].
GREAT_CRYSTALS = [
    [106, 241.5, 95, 9, 1.0, 42], [106.5, 249.5, 118, 11, 1.3, 34], [110.5, 256.5, 138, 12, 1.5, 28],
    [117.5, 261.5, 158, 11.5, 1.35, 22], [126.5, 262.5, 185, 9, 1.1, 32], [146, 252, 250, 5.5, 0.8, 24],
]

# The oath road: gallowglass who knelt in two files and froze there, [x, y, plan
# yaw they face]. One place is empty.
KNEELERS = [
    [73.5, 207.5, 150], [78.5, 210, 150], [83.5, 212.6, 155], [88.8, 215, 160], [94.2, 217, 165],
    [99.6, 219, 165], [77, 200.8, 330], [82.4, 203.4, 330], [87.6, 205.8, 335], [98.4, 209.6, 345],
]

# Ore in heaps, solid: [x, y, radius, height].
ORE = [[112, 32.5, 4.0, 1.9], [99.5, 34.5, 1.5, 0.9], [168.5, 54, 1.5, 0.9], [63.5, 78, 1.3, 0.8]]

# Tubs on the rails: [x, y, plan yaw, "full" | "empty" | "tipped"].
TUBS = [[141.5, 36.2, 244, "full"], [122.5, 27.2, 262, "tipped"], [57.4, 123.2, 345, "empty"]]

# Rails (oak, strapped with iron): point lists, with a gap where they are torn up.
RAILS = [
    [[152.6, 86], [155.2, 72], [159, 60], [159, 50], [154, 42], [142, 34.4], [128, 30], [121, 27]],
    [[66, 104], [56.6, 116], [53, 130]],
]


# The working gear, all of it at the far walls: [kind, x, y, plan yaw]. A ladder, a rack
# of jars and the shelter face away from the wall their yaw points to; a stack's yaw is
# the way its props lie (tools/world/levels/mine_gear.gd).
GEAR = [
    ["timber_stack", 168.9, 56.3, 127], ["ladder", 152.1, 57.0, 320], ["kibbles", 163.6, 42.6, 20],
    ["ladder", 94.2, 36.3, 285], ["kibbles", 106.6, 43.4, 40], ["barrow", 100.4, 30.4, 280],
    ["kibbles", 87.4, 76.0, 100], ["timber_stack", 78.7, 103.0, 107], ["ladder", 73.6, 104.9, 0],
    ["jars", 41.75, 152.1, 306], ["jars", 67.9, 156.3, 29],
    ["shelter", 46.0, 192.6, 275], ["ladder", 47.5, 198.0, 305], ["candles", 48.6, 197.2, 20],
]

# A plank trough on trestles with a tub at its lower end: [x, y, x, y].
LAUNDERS = [[119.5, 43.5, 110.5, 44.9]]

# Boards laid for the barrows, flat on the floor: point lists.
RUNS = [
    [[107.0, 31.4], [101.6, 30.3], [96.4, 31.4]],
    [[155.8, 48.0], [159.2, 44.0]],
    [[83.4, 70.6], [80.9, 75.4], [79.0, 79.2]],
]

# Spoil banked against a wall: [x, y, metres along it, out from it, height, yaw to the wall].
SPOIL = [[93.0, 31.8, 6.0, 1.6, 1.5, 270], [173.2, 53.0, 5.0, 1.5, 1.3, 78]]

# Where no pier of squared stone may stand against the empire's walls: [x, y, radius].
NO_PIERS = [
    [55.5, 167, 9], [138, 298, 12], [126, 246, 28], [41.75, 152.1, 2.7], [67.9, 156.3, 2.7],
    [47.4, 156, 1.6], [46, 192.6, 2.9], [47.5, 198, 1.6], [139, 275, 14],
]


def yaw_vec(deg):
    """Plan unit vector of a plan yaw (0 north, 90 east)."""
    return math.sin(math.radians(deg)), math.cos(math.radians(deg))


def posts():
    """The two feet of every pit prop set."""
    out = []
    for x, y, yaw, w in SETS:
        ux, uy = yaw_vec(yaw + 90)
        for s in (-1, 1):
            out.append([round(x + ux * w * 0.5 * s, 2), round(y + uy * w * 0.5 * s, 2), 0.2])
    return out


def frame_circles():
    out = []
    for x, y, yaw, _ in FRAMES:
        ux, uy = yaw_vec(yaw + 90)
        for k in (-0.8, 0, 0.8):
            out.append([round(x + ux * k, 2), round(y + uy * k, 2), 0.95])
    return out


def gear_circles():
    """The solid gear as navmesh holes; each piece's shape is in mine_gear.gd."""
    # Per kind: [along its yaw, to the right of it, radius].
    shapes = {
        "timber_stack": [[-1.1, 0.25, 1.35], [0, 0.25, 1.35], [1.1, 0.25, 1.35]],
        "kibbles": [[0, 0, 0.95]],
        "barrow": [[-0.75, 0, 0.6], [0, 0, 0.6], [0.6, 0, 0.6]],
        "jars": [[0, -1.3, 0.85], [0, 0, 0.85], [0, 1.3, 0.85]],
        "shelter": [[0, -1.3, 1.1], [0, 0, 1.1], [0, 1.3, 1.1]],
        "candles": [[0, 0, 0.65]],
        "ladder": [],
    }
    out = []
    for kind, x, y, yaw in GEAR:
        fx, fy = yaw_vec(yaw)
        for along, right, r in shapes[kind]:
            out.append([round(x + fx * along + fy * right, 2),
                        round(y + fy * along - fx * right, 2), r])
    for x0, y0, x1, y1 in LAUNDERS:
        long = math.hypot(x1 - x0, y1 - y0)
        n = math.ceil(long / 0.9)
        for k in range(n + 2):  # past the end: the tub
            f = min(k / n, 1 + 0.55 / long)
            out.append([round(x0 + (x1 - x0) * f, 2), round(y0 + (y1 - y0) * f, 2), 0.8])
    for x, y, long, deep, _, yaw in SPOIL:
        nx, ny = yaw_vec(yaw)
        r = deep * 0.5
        steps = max(1, round((long - 1.2) / 1.2))
        for k in range(steps + 1):
            u = (k / steps - 0.5) * (long - 1.6)
            out.append([round(x - ny * u - nx * (r - 0.35), 2),
                        round(y + nx * u - ny * (r - 0.35), 2), round(r + 0.25, 2)])
    return out


# The line the hero really walks: the shortest way over the navmesh, which cuts every
# corner. The ground (and a cave wall beside it) is worn pale along it, so he is seen.
# Measured on the built zone; measure it again if the route or an obstacle moves.
WALKED = [
    [151, 84.5], [156.5, 61], [156.5, 59.3], [154.5, 51.5], [151, 43.8], [149.5, 41.4],
    [142.3, 34.5], [133.8, 33.5], [132, 33.5], [102.5, 40], [99.3, 42], [94, 46.8], [88.5, 54.3],
    [71, 93.3], [58.8, 115.5], [55.8, 122.5], [55.5, 123.8], [56.5, 173.8], [59, 181.3],
    [70, 196.5], [79.5, 205.8], [102.5, 216.5], [110.5, 222.3], [132, 262.3], [138, 274.5],
    [140, 281.3], [140, 284.8], [138.5, 300],
]


z = {
    "_doc": (
        "The Ember Mines (Act 2, the last zone) layout, one way through (README, M 2026-12-21): "
        "in at Dunkeel's iron door, down the miners' level to the last landing, along the tub "
        "road to the sorting floor, down the narrow stope to the drowned sump and over it on the "
        "miners' bridge, past the drowned wheel into the empire's harvest hall, through the "
        "Oath Gate to the last lamp (waypoint), along the oath road between the kneeling dead "
        "to the mountain's heart (boss), and up the sky stair to the daylight and the second "
        "beacon. Every space is on the route. Plan coordinates in metres: x east, y north. In "
        "Godot a plan point (x, y) at height h is Vector3(x, h, -y). Path points are [x, y, "
        "height, width]. Written by tools/world/levels/layouts/act2_ember_mines.py; build_zone.gd "
        "with the mine dresser (tools/world/levels/dress_mine.gd) turns it into "
        "scenes/zones/act2/ember_mines.tscn."
    ),
    "id": "act2_ember_mines",
    "display_name": "The Ember Mines",
    "act": 2,
    "bounds": [10, -4, 204, 330],
    "cell": 1.0,
    "seed": 2204,
    "climate": "res://data/climate/cave.tres",
    "dresser": "res://tools/world/levels/dress_mine.gd",
    "mounds": [],
    "underground": {"wall": 5.6, "roof": 7.0, "climate": "res://data/climate/cave.tres",
                    "ambient_boxes": []},
    "paths": [
        {"name": "miners_level", "main": True, "under": True, "points": [
            [150, 94, 0.0, 6], [151, 84, 0.0, 6], [156, 69, -0.5, 6], [161, 57, -1.0, 7]]},
        {"name": "tub_road", "main": True, "under": True, "points": [
            [156, 44, -1.2, 7], [146, 36.5, -1.8, 5.6], [134, 31, -2.5, 6], [124, 31, -2.9, 8]]},
        {"name": "the_stope", "main": True, "under": True, "points": [
            [101, 37, -3.3, 7], [94, 45, -3.9, 3.6], [87.5, 54.5, -4.8, 2.8],
            [82, 66, -5.7, 3.6], [79, 73, -6.0, 7]]},
        {"name": "wheel_road", "main": True, "under": True, "points": [
            [67, 103, -6.3, 7], [57, 115, -7.0, 6.2], [53, 128, -7.8, 7]]},
        {"name": "oath_gate", "main": True, "under": True, "points": [
            [58, 156, -8.6, 7], [56, 165, -8.8, 3.4], [55, 172, -8.9, 3.4], [56, 181, -9.2, 7]]},
        {"name": "oath_road", "main": True, "under": True, "points": [
            [66, 199, -9.8, 9], [82, 208, -10.2, 9.5], [100, 214.5, -10.7, 9.5],
            [112, 220, -11.1, 6], [118, 232, -11.4, 6]]},
        {"name": "sky_stair", "main": True, "under": True, "points": [
            [133, 258, -11.4, 7], [139, 272, -10.4, 4.6], [142, 283, -8.8, 4.4],
            [139, 295, -7.2, 5.6]]},
    ],
    "clearings": [
        {"name": "last_landing", "center": [161, 50], "radii": [13, 10], "height": -1.1,
         "under": True},
        {"name": "sorting_floor", "center": [112, 32], "radii": [19, 13.5], "height": -3.0,
         "under": True},
        {"name": "the_sump", "center": [74.5, 87], "radii": [16.5, 18], "height": -6.1,
         "under": True},
        {"name": "harvest_hall", "center": [57.5, 145], "radii": [19, 15], "height": -8.4,
         "under": True},
        {"name": "last_lamp", "center": [58, 192], "radii": [13, 11], "height": -9.5,
         "under": True},
        {"name": "the_heart", "center": [126, 245], "radii": [18, 15.5], "height": -11.6,
         "under": True},
        {"name": "sky_landing", "center": [138, 298], "radii": [8.5, 7], "height": -7.0,
         "under": True},
    ],
    "pools": [
        {"name": "the_sump", "circles": [
            [46, 88, 6.5], [53, 87.5, 6.5], [60, 87, 6.2], [67, 87.3, 6.0], [74, 87.6, 6.0],
            [81, 88, 6.0], [88, 88.2, 6.2], [95, 88, 6.5], [101, 87.5, 6.5]]},
    ],
    "togher": [
        {"name": "miners_bridge", "from": [76.9, 79.5], "to": [70.8, 95.8], "width": 2.8,
         "slope": True, "clear_mist": False},
    ],
    "markers": {
        "entrance": [150, 91],
        "player_spawn": [151, 84.5],
        "waypoint": [58, 191],
        "exit": [138.5, 300],
        "exit_next_zone": "act3_doirewood",
        "exit_opens_after": "p20_fergal",
    },
    "boss_arena": {"pack": "p20_fergal", "clearing": "the_heart"},
    "chokepoints": [
        {"pos": [87.5, 54.5], "label": "the stope 2.8 m"},
        {"pos": [74.2, 87.7], "label": "miners' bridge 2.8 m"},
        {"pos": [55.5, 168.5], "label": "Oath Gate 3.4 m"},
        {"pos": [141.5, 281], "label": "sky stair 4.4 m"},
    ],
    "packs": [
        {"id": "p01_landing_bats", "pos": [160, 57], "roster": "tunnel_bats", "count": 7, "tier": "normal", "radius": 2.2},
        {"id": "p02_landing_dead", "pos": [157, 47], "roster": "unlit_gallowglass+cairn_kern", "count": 5, "tier": "normal", "radius": 2.8},
        {"id": "p03_tub_road", "pos": [139, 33], "roster": "lamplighter+unlit_gallowglass", "count": 4, "tier": "normal", "radius": 1.8},
        {"id": "p04_sorting_east", "pos": [119, 33], "roster": "cairn_kern+unlit_gallowglass", "count": 6, "tier": "normal", "radius": 2.8},
        {"id": "p05_sorting_north", "pos": [108, 40], "roster": "lamplighter+unlit_gallowglass", "count": 5, "tier": "rare", "radius": 2.4},
        {"id": "p06_ore_peist", "pos": [104.5, 27.5], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p07_stope_bats", "pos": [90.3, 50.2], "roster": "tunnel_bats", "count": 9, "tier": "normal", "radius": 1.4},
        {"id": "p08_sump_shore", "pos": [84, 76.5], "roster": "cairn_kern+unlit_gallowglass", "count": 5, "tier": "normal", "radius": 2.2},
        {"id": "p09_bridge_far_end", "pos": [68, 99.5], "roster": "unlit_gallowglass", "count": 4, "tier": "normal", "radius": 2.0},
        {"id": "p10_wheel_bats", "pos": [57.5, 114], "roster": "tunnel_bats", "count": 8, "tier": "normal", "radius": 1.8},
        {"id": "p11_wheel_lamps", "pos": [53, 127], "roster": "lamplighter+unlit_gallowglass", "count": 4, "tier": "normal", "radius": 2.0},
        {"id": "p12_hall_overseers", "pos": [57, 141], "roster": "unlit_gallowglass+lamplighter", "count": 6, "tier": "rare", "radius": 3.0},
        {"id": "p13_hall_west", "pos": [44, 146], "roster": "cairn_kern", "count": 4, "tier": "normal", "radius": 2.0},
        {"id": "p14_hall_east", "pos": [71, 147], "roster": "unlit_gallowglass+cairn_kern", "count": 5, "tier": "normal", "radius": 2.0},
        {"id": "p15_oath_warden", "pos": [57, 157.5], "roster": "dunkeel_warden", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p16_gate_far_side", "pos": [56, 181], "roster": "unlit_gallowglass", "count": 4, "tier": "normal", "radius": 2.0},
        {"id": "p17_oath_road_first", "pos": [80, 206.8], "roster": "unlit_gallowglass", "count": 5, "tier": "ambusher", "radius": 2.4},
        {"id": "p18_oath_road_lamps", "pos": [96, 213.2], "roster": "lamplighter+unlit_gallowglass", "count": 6, "tier": "rare", "radius": 2.4},
        {"id": "p19_heart_guard", "pos": [111.5, 219.5], "roster": "unlit_gallowglass", "count": 4, "tier": "normal", "radius": 1.6},
        {"id": "p20_fergal", "pos": [125, 250], "roster": "fergal_the_unlit", "count": 1, "tier": "boss", "radius": 1},
        {"id": "p21_stair_bats", "pos": [140.5, 278], "roster": "tunnel_bats", "count": 7, "tier": "normal", "radius": 1.6},
    ],
    "landmarks": [
        {"id": "iron_door", "pos": [150, 95.2], "kind": "iron_door",
         "note": "Dunkeel's iron door from the inside: one leaf barred, one open on the town's lantern light"},
        {"id": "level_lamp", "pos": [147.6, 87.4], "kind": "miner_lamp", "block": 0.25, "lit": True,
         "note": "the town's last lantern, on a peg by the door"},
        {"id": "level_seam", "pos": [152.4, 71], "kind": "living_seam",
         "note": "a seam that still holds a little ember, thin as a finger"},
        {"id": "landing_barricade", "pos": [152.5, 52.5], "kind": "barricade", "block": 1.3,
         "note": "tubs and stakes thrown up by the shift that did not come home; it faces down the mine"},
        {"id": "landing_bench", "pos": [165, 45], "kind": "miners_bench", "block": 1.2,
         "note": "coats, cans and picks left where the shift sat to eat"},
        {"id": "landing_lamp", "pos": [168.4, 49.4], "kind": "miner_lamp", "block": 0.25, "lit": True,
         "note": "a lamp left burning for the shift"},
        {"id": "windlass", "pos": [160.5, 42.3], "kind": "windlass", "block": 1.3,
         "note": "a two-man windlass over a choked shaft (Agricola)"},
        {"id": "road_seam", "pos": [135.5, 34.8], "kind": "living_seam",
         "note": "a living seam in the wall of the tub road"},
        {"id": "sorting_tables", "pos": [117.5, 40.5], "kind": "sorting_tables", "block": 1.6,
         "note": "flat stones where ore was broken and sorted by hand (Agricola)"},
        {"id": "sorting_fire", "pos": [103, 41.4], "kind": "fire_basket", "block": 0.6,
         "note": "the sorters' fire basket, burnt low"},
        {"id": "dead_lamps", "pos": [126.5, 37.6], "kind": "lamp_post", "block": 0.2, "lit": False,
         "note": "the Lamplighters' stake: from here down, the lights are out"},
        {"id": "stull_lamp", "pos": [84.0, 60.4], "kind": "hung_lamp", "lit": True,
         "note": "a miner's cage lamp still burning, hooked on a stull where the stope closes in"},
        {"id": "stope_lamp", "pos": [96.4, 47.2], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a stolen light in its cage at the stope's head"},
        {"id": "sump_lamp", "pos": [86.6, 79.4], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light at the bridge foot, doubled in the black water"},
        {"id": "sump_far_lamp", "pos": [63.4, 96.2], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light on the far shore"},
        {"id": "drowned_wheel", "pos": [62.5, 88.4], "kind": "drowned_wheel",
         "note": "the empire's drainage wheel, stopped with its foot under water; the sump rose when it stopped (Rio Tinto)"},
        {"id": "wheel_seam", "pos": [52.2, 118.5], "kind": "living_seam",
         "note": "the last living seam: below here the ember is dead"},
        {"id": "harvest_hall", "pos": [57.5, 146], "kind": "harvest_hall",
         "note": "where the empire harvested the star: crystals clamped in iron over troughs that ran with light"},
        {"id": "hall_brazier_w", "pos": [42.4, 139.5], "kind": "fire_basket", "block": 0.6,
         "note": "the overseers' fire basket"},
        {"id": "hall_brazier_e", "pos": [73.2, 139.6], "kind": "fire_basket", "block": 0.6,
         "note": "the overseers' fire basket"},
        {"id": "hall_banner", "pos": [47.4, 156], "kind": "banner", "block": 0.3,
         "note": "the legion's madder banner under a strip of the court's black"},
        {"id": "hall_brazier_n", "pos": [51.0, 157.0], "kind": "fire_basket", "block": 0.6,
         "note": "the third of the overseers' fires, by the way out of the hall"},
        {"id": "refuge_candles", "pos": [48.6, 197.2], "kind": "candles",
         "note": "tallow stubs run together on a stone: the trapped shift counted the days by them"},
        {"id": "gate_lamp", "pos": [54.7, 161.2], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "the warden's own lamp, left of the gate"},
        {"id": "oath_gate", "pos": [55.5, 168.5], "kind": "oath_gate",
         "note": "the legion's gate: squared stone, a raised portcullis, the oath cut in the lintel"},
        {"id": "last_lamp_fire", "pos": [51, 190], "kind": "fire_basket", "block": 0.6,
         "note": "the last fire of the mines, kept in by someone"},
        {"id": "refuge", "pos": [49.6, 194.5], "kind": "miners_bench", "block": 1.2,
         "note": "blankets, cans and a shut book: the trapped shift lived here"},
        {"id": "oath_road", "pos": [88, 210.5], "kind": "oath_road",
         "note": "the legion's guard, kneeling in two files on their planted sparths; they swore to hold the light and were never told what it was for"},
        {"id": "oath_lamp_1", "pos": [80.6, 205.2], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a Lamplighter's cage hung among the kneeling dead"},
        {"id": "oath_lamp_2", "pos": [102, 217.4], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "the last cage on the road; past it nothing burns"},
        {"id": "heart_seam_w", "pos": [108.6, 244], "kind": "living_seam",
         "note": "a seam not quite dead: its light leans toward the seat"},
        {"id": "heart_seam_n", "pos": [131.6, 259.6], "kind": "living_seam",
         "note": "the other seam he has not finished"},
        {"id": "empty_place", "pos": [93, 207.8], "kind": "empty_place", "block": 0.25,
         "note": "one place in the file is empty; a sparth lies where he knelt"},
        {"id": "marshals_seat", "pos": [119.5, 256.6], "kind": "marshals_seat", "block": 2.0,
         "note": "Fergal's seat of broken crystal, set where the seams meet"},
        {"id": "sky_shaft", "pos": [138, 299], "kind": "sky_shaft",
         "note": "the old smoke shaft: snow light from the summit and the stair up to the second beacon"},
    ],
    "sets": SETS,
    "stulls": STULLS,
    "frames": FRAMES,
    "crystals": CRYSTALS,
    "great_crystals": GREAT_CRYSTALS,
    "kneelers": KNEELERS,
    "ore": ORE,
    "tubs": TUBS,
    "rails": RAILS,
    "gear": GEAR,
    "launders": LAUNDERS,
    "runs": RUNS,
    "spoil": SPOIL,
    "no_piers": NO_PIERS,
    "flags": [[57.5, 146, 16, 12], [58, 172, 5, 10], [90, 210, 24, 9], [138, 298, 7, 6]],
    # Cold light through the roof: [x, y, height, cone degrees, energy, shape].
    "daylight": [
        [124, 249, 14, 48, 6.5, "crack"], [137.5, 298, 11, 46, 6.0, "open"],
        [74.4, 86.5, 11, 40, 4.8, "crack"], [57, 146, 11, 44, 4.5, "crack"],
        [112, 30, 11, 44, 4.5, "crack"],
    ],
    "lights": [],
    "plan_blocked_rgb": [40, 38, 42],
    "plan_legend": [
        [[126, 110, 84], "walkable ground: mine floors"],
        [[40, 38, 42], "rock (blocked)"],
        [[20, 26, 40], "the drowned sump (blocked)"],
    ],
    "walked": WALKED,
    # Ground ground finer and paler where he was hardest to find: [x, y, radius].
    "worn_spots": [[44, 146, 4.2], [53, 127, 3.4], [115.8, 232, 4], [133.4, 268.6, 6.5]],
    "preview_shots": [
        ["iron_door", 151.5, 85], ["miners_level", 156, 69], ["last_landing", 160, 49],
        ["tub_road", 143, 35], ["sorting_floor", 116, 34], ["sorting_west", 104, 34],
        ["stope", 89, 52.5], ["sump_shore", 79, 77], ["miners_bridge", 74.5, 87],
        ["wheel_road", 57, 115], ["harvest_hall", 57, 145], ["oath_gate", 55.8, 164],
        ["last_lamp_waypoint", 58, 190], ["oath_road", 84, 208.6], ["heart_mouth", 118, 231],
        ["the_heart", 123, 247], ["sky_stair", 140, 275], ["sky_shaft_exit", 138.5, 296],
    ],
}

FIRE = [1.0, 0.5, 0.2]
CAGED = [1.0, 0.62, 0.3]
SEAM = [1.0, 0.47, 0.18]
WARM = {
    "level_lamp": (1.75, CAGED, 4.2, 15, "the town's last lantern"),
    "landing_lamp": (1.75, CAGED, 4.2, 16, "a lamp left burning for the shift"),
    "level_seam": (1.3, SEAM, 1.9, 11, "a living seam in the wall"),
    "road_seam": (1.3, SEAM, 1.9, 11, "a living seam in the tub road"),
    "wheel_seam": (1.3, SEAM, 1.9, 11, "the last living seam"),
    "sorting_fire": (1.5, FIRE, 3.8, 17, "the sorters' fire basket"),
    "stope_lamp": (1.85, CAGED, 3.8, 15, "a stolen light at the stope's head"),
    "stull_lamp": (2.1, CAGED, 1.9, 13, "a cage lamp hooked on a stull in the stope"),
    "sump_lamp": (1.85, CAGED, 4.2, 16, "a caged light at the bridge foot"),
    "sump_far_lamp": (1.85, CAGED, 4.2, 16, "a caged light on the far shore"),
    "hall_brazier_w": (1.5, FIRE, 3.8, 17, "the overseers' fire, west"),
    "hall_brazier_e": (1.5, FIRE, 3.8, 17, "the overseers' fire, east"),
    "hall_brazier_n": (1.5, FIRE, 3.8, 12, "the overseers' fire, north"),
    "refuge_candles": (0.95, [1.0, 0.66, 0.34], 0.9, 8, "tallow candles in the refuge"),
    "gate_lamp": (1.85, CAGED, 4.6, 15, "the warden's lamp before the Oath Gate"),
    "oath_lamp_1": (1.85, CAGED, 4.0, 16, "a cage among the kneeling dead"),
    "oath_lamp_2": (1.85, CAGED, 4.0, 16, "the last cage on the oath road"),
    "heart_seam_w": (1.3, SEAM, 1.3, 11, "a dying seam, west of the heart"),
    "heart_seam_n": (1.3, SEAM, 1.3, 11, "a dying seam, north of the heart"),
    "marshals_seat": (3.4, [1.0, 0.62, 0.3], 1.9, 13, "the light Fergal drinks, gathered at his mouth"),
    "last_lamp_fire": (1.5, FIRE, 4.6, 18, "the last fire of the mines"),
}
for lm in z["landmarks"]:
    if lm["id"] in WARM:
        h, col, e, rng, why = WARM[lm["id"]]
        z["lights"].append({"pos": lm["pos"], "height": h, "color": col, "energy": e,
                            "range": rng, "why": why, "source": lm["id"]})
# Lamps the shifts left burning in workings below ours, seen over the floor's edge
# (cave_depths.gd). Only in the town's half: further down the marshal has drunk them all.
for k, (x, y, note) in enumerate([
    (165, 84, "a lamp in the old level under the iron door"),
    (151, 24, "a lamp at the foot of an ore chute below the tub road"),
    (102, 54, "a lamp on the stope's lowest bench"),
    (70, 117, "a lamp in the drain below the wheel road"),
]):
    z["landmarks"].append({"id": f"deep_lamp_{k + 1}", "pos": [x, y], "kind": "deep_lamp", "note": note})
    z["lights"].append({"pos": [x, y], "height": 2.1, "color": [1.0, 0.62, 0.3], "energy": 1.2,
                        "range": 6, "why": note, "source": f"deep_lamp_{k + 1}", "shadow": False})
z["lights"].append({"pos": [61, 193.6], "height": 1.6, "color": [1.0, 0.6, 0.3], "energy": 1.6,
                    "range": 7, "why": "waypoint ember (PLACEHOLDER)", "source": "waypoint"})
z["obstacles"] = (
    posts()
    + frame_circles()
    + [[x, y, r] for x, y, r, _ in CRYSTALS + ORE]
    + [[x, y, 0.55] for x, y, _ in KNEELERS]
    + [[x, y, 0.95] for x, y, _, _ in TUBS]
    + [[58, 194.4, 0.6]]
    + gear_circles()
    # Nobody paths through the shut iron door.
    + [[145.5 + 1.5 * k, 95.2, 0.9] for k in range(7)]
)

if __name__ == "__main__":
    with open(OUT, "w") as f:
        json.dump(z, f, indent=1)
        f.write("\n")
    print("wrote", OUT, "packs", len(z["packs"]), "obstacles", len(z["obstacles"]))
