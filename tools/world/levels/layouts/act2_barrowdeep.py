#!/usr/bin/env python3
"""Writes data/world/levels/act2/barrowdeep.json (World & Levels tool, not shipped).

The Barrowdeep layout is hand-laid here: every path point, clearing, pack,
pillar and light below is a placed number. A script (not the JSON by hand) only
so the comments stay beside the numbers and the pillars, boulders and trees
become navmesh holes ("obstacles") without being typed twice. Run it, then
zone_plan.py and build_zone.gd (docs/world/levels/README.md), and review the diff.

References: the Barrowdeep concept pack (PR 129,
docs/art/inspiration/2026-12-21-act2-barrowdeep-the-barrow-mouth), its real
places (Loughcrew cairn T, Newgrange, Drumena souterrain, Dunmore Cave, the
Burren pavement) and the Act 2 bestiary (docs/design/creatures/bestiary.md, PR 50).
"""

import json
import math
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/world/levels/act2/barrowdeep.json"

# Pillar stones holding up the hold's roof: [x, y, radius, height]. Two rows
# make three lanes through the muster hall; the gallery has a broken row down
# its middle.
PILLARS = [
    [65, 160, 0.7, 3.4], [73, 157.5, 0.7, 3.2], [82, 158.5, 0.7, 3.4],
    [66, 171, 0.7, 3.0], [75, 172.5, 0.7, 3.6], [84, 168.5, 0.7, 2.2],
    [97, 180.5, 0.6, 2.8], [107, 184.5, 0.6, 1.4], [123, 185.5, 0.6, 3.0],
]

# Dripstone columns and stalagmite clumps on the cave floors: [x, y, radius, height].
DRIPSTONE = [
    [132, 236.5, 0.6, 2.6], [122, 233.5, 0.7, 3.2], [121, 256, 0.8, 3.0],
    [96, 230.5, 0.8, 2.6], [89, 256.5, 0.7, 2.4], [81, 240, 0.8, 3.0],
    [112, 228.5, 0.5, 1.5], [99, 259.5, 0.5, 1.6], [67.5, 283, 0.6, 2.2],
    [96, 293.5, 0.7, 2.6], [105, 311, 0.6, 2.0],
]

# Roof blocks fallen into the sinkhole, with the scree of the collapse: [x, y, r].
ROOF_FALL = [
    [152.5, 209, 1.8], [156, 218.5, 1.4], [163.5, 218.5, 1.8], [164, 202.5, 1.3],
    [147, 209, 1.0],
]

# Trees with a trunk to walk round: [x, y, kind]. Hazel and thorn scrub in the
# grikes (M: Act 2 needs more trees), and a few that seeded under the sinkhole.
STANDING_TREES = [
    [162, 21, "thorn"], [178, 12, "rowan"], [159, 39, "thorn"], [133, 54, "thorn"],
    [141, 66, "rowan"], [152, 65.5, "thorn"], [160, 57, "birch"], [139, 50, "birch"],
    [148, 49, "thorn"], [106, 86, "thorn"], [133, 92, "thorn"], [124, 98, "rowan"],
    [161, 222, "birch"], [166.5, 215, "rowan"], [123, 345, "thorn"], [145, 349, "rowan"],
    [124, 356, "birch"], [116, 364, "thorn"],
]

# Iron racks where the court's Lamplighters hang the lights they have taken:
# [x, y, plan yaw of the rack, cages, lit cages].
CAGE_RACKS = [
    [71, 307, 65, 5, 1], [80, 311.5, 90, 6, 0], [90, 311, 100, 5, 2], [69, 293, 20, 4, 0],
]


# The dead lanterns lying in the store, no two heaps alike: "wide" and "deep" are its
# half lengths, "yaw" turns it. "bank" leans on the wall behind it (`lean`), "ranks"
# stand in rows (PROPOSED for Story: somebody down here is counting the lights). The
# trodden one and the rows beside it lie across the store: the way round their south
# end is 4 m longer, so the short way always runs north of them (WALKED).
CAGE_HEAPS = [
    {"kind": "heap", "at": [66.5, 300.5], "count": 44, "wide": 1.55, "deep": 1.15,
     "tall": 1.15, "lean": 0.3, "yaw": 70, "strays": 5},
    {"kind": "bank", "at": [76.1, 310.7], "count": 42, "wide": 1.5, "deep": 1.15,
     "tall": 0.95, "lean": 1.0, "yaw": 194, "strays": 6},
    {"kind": "trodden", "at": [82, 294.4], "count": 40, "wide": 2.3, "deep": 1.3,
     "tall": 0.12, "crushed": 0.85, "yaw": 324, "strays": 7},
    {"kind": "rack", "at": [92.3, 296.8], "count": 26, "wide": 1.6, "deep": 1.05,
     "tall": 0.4, "yaw": 38, "strays": 3},
    {"kind": "ranks", "at": [85.6, 291.7], "rows": 5, "each": 4, "wide": 1.5, "deep": 1.5,
     "yaw": 324},
]


def heap_circles():
    """The ground each heap covers, as circles along its length."""
    out = []
    for h in CAGE_HEAPS:
        x, y = h["at"]
        a = math.radians(h["yaw"])
        run = h["wide"] - h["deep"]
        for s in [-1, 0, 1] if run > 0 else [0]:
            out.append([round(x + math.cos(a) * run * s, 2),
                        round(y + math.sin(a) * run * s, 2), h["deep"]])
    return out


# What fills the cave floors (dress: tools/world/levels/barrow_look.gd).
# Rimstone pools a hand high: [x, y, spread].
GOURS = [
    [110, 259.3, 2.9], [84, 255.5, 2.4], [125.5, 247.5, 2.6], [93, 228.8, 2.2],
    [88, 232.5, 1.9], [98, 291, 2.2],
]
# Black heaps under the bats: [x, y, radius].
ROOSTS = [[142, 183.5, 1.6], [133.2, 236.6, 1.7], [66, 273, 1.4], [79.5, 134.5, 1.3]]
# Duckboards over the wet ground, along the route: [x0, y0, x1, y1].
BOARDS = [
    [148.5, 221, 140, 230.5], [133, 234.2, 122.5, 235], [115, 233.2, 101, 230.8],
    [121, 250.8, 116.6, 252.1], [101, 254.6, 90, 253.8], [83, 251, 74, 259.5],
    [89, 303.6, 100, 306.2],
]
# Heaps of fallen beds over a corner of rock too thin to stand: [x, y, reach, height].
SCREE = [[137.2, 330.0, 1.7, 2.7]]
# Things left lying: [kind, x, y, plan yaw]. Casks, jars and crates are solid.
LITTER = [
    ["pallet", 61.5, 160.5, 30], ["pallet", 60.3, 163.6, 15], ["pallet", 63, 173.5, 320],
    ["pallet", 66, 175.8, 300], ["pot", 63.5, 168.5, 40], ["targes", 73.5, 175.8, 80],
    ["targes", 79, 156, 10], ["cask", 88.5, 171.5, 0], ["cask", 89.4, 170, 40],
    ["crates", 87, 173.6, 25], ["jars", 122, 189.5, 60], ["pallet", 104, 187.6, 280],
    ["cask", 64.4, 295.6, 0], ["cask", 63.9, 297, 60], ["jars", 95.2, 307.4, 20],
    ["jars", 93.6, 309.2, 110], ["crates", 97, 303.8, 330], ["crates", 71, 290, 60],
    ["chain", 77.5, 305, 200], ["chain", 86.5, 296, 40], ["chain", 73, 301, 300],
    ["cask", 127, 323, 0], ["cask", 125.9, 321.8, 30], ["targes", 128, 319.5, 0],
    ["crates", 129.8, 308.8, 20], ["pallet", 131.6, 326.4, 280], ["pot", 147.5, 309.5, 90],
]
# Navmesh hole round each solid kind (the same radii as SOLID in barrow_look.gd).
SOLID = {"cask": 0.42, "jars": 0.55, "crates": 0.75}


def rack_circles():
    """Navmesh holes along each cage rack (0.75 m of beam per cage)."""
    out = []
    for x, y, yaw, n, _ in CAGE_RACKS:
        half = n * 0.375
        ux, uy = math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
        for k in (-1, 0, 1):
            out.append([round(x + ux * half * k, 2), round(y + uy * half * k, 2), 0.6])
    return out


# The line the hero really walks: the shortest way over the navmesh, which cuts every
# corner. The ground (and a cave wall beside it) is worn pale along it, so he is seen.
# Measured on the built zone; measure it again if the route or an obstacle moves.
WALKED = [
    [171, 8], [160, 39.8], [134.5, 64.5], [109.5, 99.3], [81.6, 129.9], [80.5, 132],
    [77.2, 135.5], [74, 140.3], [73.5, 142.8], [73.5, 151.8], [75.3, 156.5], [85.8, 175],
    [96.3, 182], [114.3, 183.1], [138.3, 183.5], [145.3, 184.5], [147.5, 186.8], [150, 190.3],
    [150.5, 192.5], [150.5, 199.8], [148.3, 210.5], [145.5, 220.5], [137.8, 229.5], [136.3, 231],
    [122.8, 235], [104, 235], [89.3, 237], [87.5, 237.5], [84.5, 240.3], [71.2, 266.8],
    [68, 274.3], [68, 276.3], [72.8, 288.5], [80.4, 296.9], [96, 305.3], [121.8, 316],
    [139.5, 327.8], [139, 332.3], [121.5, 371],
]


# What people made, by the file that builds it. Each list holds landmarks, each OBSTACLES
# the navmesh holes [x, y, r] of those that stand solid.
# The tomb and the gallery (barrow_tomb.gd).
TOMB_WORKS = []
TOMB_OBSTACLES = []
# The muster hall (barrow_hold.gd).
HOLD_WORKS = []
HOLD_OBSTACLES = []
# The barrow mouth, the gate ward and the lower gate (barrow_gates.gd).
GATE_WORKS = []
GATE_OBSTACLES = []
# The cage store and the camps along the way (barrow_store.gd).
STORE_WORKS = []
STORE_OBSTACLES = []


z = {
    "_doc": (
        "Barrowdeep (Act 2, zone 2) layout, one way through (README, M 2026-12-21): the old "
        "track climbs a limestone spur past the Lamplighter's cold cages to the great cairn, "
        "in at the barrow mouth, through the robbed chamber and down the souterrain into the "
        "Gallowglass hold (muster hall, burial gallery), through the squeeze to the sinkhole "
        "(waypoint, daylight), along the bat gallery to the black water (two shores round a "
        "lake that meet again), up the flowstone stair to the cage store, and past the Dunkeel "
        "Warden through the lower gate to the valley door and Dunkeel. Every space is on the "
        "route; the only pockets are the chamber's two side cells. Plan coordinates in metres: "
        "x east, y north. In Godot a plan point (x, y) at height h is Vector3(x, h, -y). Path "
        "points are [x, y, height, width]; \"under\": true marks ground below the roof. Written "
        "by tools/world/levels/layouts/act2_barrowdeep.py; build_zone.gd with the barrow dresser "
        "(tools/world/levels/dress_barrowdeep.gd) turns it into scenes/zones/act2/barrowdeep.tscn."
    ),
    "id": "act2_barrowdeep",
    "display_name": "Barrowdeep",
    "act": 2,
    "bounds": [36, -28, 226, 408],
    "cell": 1.0,
    "seed": 2202,
    "climate": "res://data/climate/frost.tres",
    "dresser": "res://tools/world/levels/dress_barrowdeep.gd",
    # Opt-in (README): the great cairn, [x, y, radius, height], and how far round
    # it the open hilltop reaches before the rock closes over the way down.
    "mounds": [[96, 113, 20, 6.0]],
    "underground": {
        "shelf": True,  # the black water has a pale limestone shelf under its rim
        "wall": 5.2,
        "roof": 6.5,
        "open_hill": [96, 113, 32],
        "climate": "res://data/climate/cave.tres",
        # Boxes [x0, y0, x1, y1] that swap the sky's ambient light for the cave's.
        "ambient_boxes": [
            [48, 130, 95, 184], [95, 166, 158, 202], [134, 198, 178, 230],
            [68, 224, 146, 266], [54, 262, 106, 318], [104, 298, 162, 339],
        ],
    },
    "ridges": [
        [206, 30, 9, 24], [206, 96, 12, 28], [160, 112, 9, 22], [60, 44, 8, 26],
        [96, 40, 7, 22], [176, 356, 12, 24], [84, 384, 8, 20], [150, 392, 12, 24],
    ],
    "paths": [
        {"name": "spur_road", "main": True, "points": [
            [172, 0, 0.0, 9], [170, 16, 0.0, 9], [163, 32, 0.7, 6.5], [155, 45, 1.3, 7]]},
        {"name": "lamp_road", "main": True, "points": [
            [134, 64, 2.2, 6.5], [128, 73, 2.8, 6], [126, 82, 3.4, 8]]},
        {"name": "barrow_passage", "main": True, "under": True, "points": [
            [113, 97, 3.6, 3.4], [103, 107, 3.3, 2.8], [97, 113, 3.0, 3.2]]},
        {"name": "east_cell", "main": False, "under": True, "points": [
            [96, 122, 2.8, 4.4], [101, 127, 2.8, 4.0]]},
        {"name": "west_cell", "main": False, "under": True, "points": [
            [87, 114, 2.8, 4.4], [81, 110, 2.8, 4.0]]},
        {"name": "souterrain", "main": True, "under": True, "points": [
            [87, 123, 2.6, 3.2], [79, 131, 1.2, 2.6], [73, 141, -0.8, 2.6],
            [72, 151, -2.4, 3.6]]},
        {"name": "burial_gallery", "main": True, "under": True, "points": [
            [88, 174, -3.2, 7], [100, 182, -3.8, 9], [116, 186, -4.4, 9.5],
            [130, 184, -5.0, 8]]},
        {"name": "the_squeeze", "main": True, "under": True, "points": [
            [130, 184, -5.0, 8], [139, 182, -5.3, 5], [146, 184, -5.8, 2.4],
            [151, 191, -6.6, 2.4], [153, 201, -7.5, 5]]},
        {"name": "bat_gallery", "main": True, "under": True, "points": [
            [148, 222, -8.0, 7], [138, 233, -8.7, 6], [125, 237, -9.3, 8]]},
        {"name": "flowstone_stair", "main": True, "under": True, "points": [
            [81, 253, -9.7, 7], [71, 263, -8.8, 5], [66, 275, -7.6, 4.5],
            [70, 288, -6.4, 6]]},
        {"name": "gate_road", "main": True, "under": True, "points": [
            [97, 305, -5.8, 8], [111, 311, -5.4, 6], [125, 314, -5.0, 7]]},
        {"name": "lower_gate", "main": True, "under": True, "points": [
            [143, 325, -4.6, 6], [140, 332, -4.4, 3.2], [138, 337, -4.3, 3.2],
            [135, 343, -4.1, 7]]},
        {"name": "dunkeel_road", "main": True, "points": [
            [128, 357, -3.9, 8], [120, 374, -3.8, 8]]},
    ],
    "clearings": [
        {"name": "spur_foot", "center": [170, 16], "radii": [13, 11], "height": 0.0},
        {"name": "the_pavement", "center": [146, 57], "radii": [20, 13], "height": 1.8},
        {"name": "forecourt", "center": [120, 88], "radii": [19, 12], "height": 3.6},
        {"name": "beehive_chamber", "center": [79, 132], "radii": [4.2, 3.8], "height": 1.0,
         "under": True},
        {"name": "robbed_chamber", "center": [91, 118], "radii": [8.5, 7.5], "height": 2.8,
         "under": True},
        {"name": "muster_hall", "center": [75, 165], "radii": [17, 13.5], "height": -3.0,
         "under": True},
        {"name": "sinkhole", "center": [156, 211], "radii": [14, 13], "height": -8.0,
         "under": True},
        {"name": "black_water", "center": [102, 244], "radii": [27, 18], "height": -10.0,
         "under": True},
        {"name": "cage_store", "center": [81, 300], "radii": [19, 13], "height": -6.0,
         "under": True},
        {"name": "gate_ward", "center": [138, 316], "radii": [16, 12], "height": -4.8,
         "under": True},
        {"name": "valley_door", "center": [133, 350], "radii": [15, 10], "height": -4.0},
    ],
    "pools": [
        {"name": "black_water", "overlap": 0.4, "circles": [
            [90, 243, 5], [96, 244, 6.5], [103, 243.5, 7.5], [110, 244.5, 6.5],
            [116, 243.5, 4.5]]},
    ],
    "togher": [],
    "markers": {
        "entrance": [172, 0],
        "player_spawn": [171, 8],
        "waypoint": [162, 207],
        "exit": [121.5, 371],
        "exit_next_zone": "act2_dunkeel",
    },
    "chokepoints": [
        {"pos": [107, 103], "label": "barrow passage 2.8 m"},
        {"pos": [73, 142], "label": "souterrain 2.6 m", "dx": -140},
        {"pos": [148.5, 187.5], "label": "the squeeze 2.4 m"},
        {"pos": [139, 334.5], "label": "lower gate 3.2 m"},
    ],
    "packs": [
        {"id": "p01_spur_wolves", "pos": [164, 31], "roster": "grey_wolf", "count": 5, "tier": "normal", "radius": 2.5},
        {"id": "p02_pavement_kerns", "pos": [151, 53], "roster": "cairn_kern+grey_wolf", "count": 6, "tier": "normal", "radius": 3.5},
        {"id": "p03_pavement_peist", "pos": [137, 59], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p04_lamp_road", "pos": [128, 75], "roster": "lamplighter+unlit_gallowglass", "count": 4, "tier": "normal", "radius": 2},
        {"id": "p05_forecourt", "pos": [114, 88], "roster": "unlit_gallowglass+cairn_kern", "count": 6, "tier": "rare", "radius": 3.5},
        {"id": "p06_passage_eyes", "pos": [99.5, 110.5], "roster": "unlit_gallowglass", "count": 2, "tier": "ambusher", "radius": 0.8},
        {"id": "p07_chamber", "pos": [91, 119], "roster": "lamplighter+unlit_gallowglass", "count": 5, "tier": "normal", "radius": 3},
        {"id": "p08_souterrain_bats", "pos": [78.5, 132.5], "roster": "tunnel_bats", "count": 8, "tier": "normal", "radius": 2.2},
        {"id": "p09_hall_south", "pos": [70, 164], "roster": "unlit_gallowglass+cairn_kern", "count": 6, "tier": "normal", "radius": 3.5},
        {"id": "p10_constables_guard", "pos": [80, 164], "roster": "unlit_gallowglass", "count": 5, "tier": "rare", "radius": 3},
        {"id": "p11_gallery_dead", "pos": [102, 182], "roster": "unlit_gallowglass", "count": 3, "tier": "ambusher", "radius": 2.5},
        {"id": "p12_gallery_lamps", "pos": [117, 186], "roster": "lamplighter+unlit_gallowglass", "count": 5, "tier": "normal", "radius": 3},
        {"id": "p13_squeeze_bats", "pos": [142, 182.5], "roster": "tunnel_bats", "count": 8, "tier": "normal", "radius": 1.6},
        {"id": "p14_sinkhole_wolves", "pos": [150, 217], "roster": "grey_wolf+cairn_kern", "count": 5, "tier": "normal", "radius": 2},
        {"id": "p15_bat_gallery", "pos": [135, 234], "roster": "tunnel_bats", "count": 10, "tier": "normal", "radius": 2.2},
        {"id": "p16_south_shore", "pos": [104, 231], "roster": "unlit_gallowglass+cairn_kern", "count": 6, "tier": "normal", "radius": 2.5},
        {"id": "p17_north_shore", "pos": [106, 256], "roster": "lamplighter+unlit_gallowglass", "count": 5, "tier": "normal", "radius": 2.5},
        {"id": "p18_shore_peist", "pos": [80, 247], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p19_stair_bats", "pos": [67, 271], "roster": "tunnel_bats", "count": 8, "tier": "normal", "radius": 1.6},
        {"id": "p20_store_door", "pos": [74, 297], "roster": "lamplighter", "count": 4, "tier": "normal", "radius": 2.5},
        {"id": "p21_store_keepers", "pos": [88, 303], "roster": "lamplighter+unlit_gallowglass", "count": 6, "tier": "rare", "radius": 3},
        {"id": "p22_gate_road", "pos": [111, 311], "roster": "unlit_gallowglass+cairn_kern", "count": 5, "tier": "normal", "radius": 2},
        {"id": "p23_ward_guard", "pos": [131, 315], "roster": "unlit_gallowglass", "count": 4, "tier": "normal", "radius": 2.5},
        {"id": "p24_dunkeel_warden", "pos": [142, 322], "roster": "dunkeel_warden", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p25_gate_far_side", "pos": [135, 343], "roster": "cairn_kern+unlit_gallowglass", "count": 5, "tier": "normal", "radius": 2.2},
        {"id": "p26_valley_wolves", "pos": [130, 353], "roster": "grey_wolf", "count": 6, "tier": "rare", "radius": 3},
    ],
    "landmarks": [
        {"id": "spur_stone", "pos": [177, 24], "kind": "standing_stone", "block": 0.5,
         "note": "the tall slanting stone where the spur begins (pack 01)"},
        {"id": "lamp_1", "pos": [159.5, 30], "kind": "lamp_post", "block": 0.2, "lit": False,
         "note": "first stake of the Lamplighter's road, its cage hanging cold (pack 01)"},
        {"id": "lamp_2", "pos": [150, 44.5], "kind": "lamp_post", "block": 0.2, "lit": False,
         "note": "a cold cage at the pavement's edge (pack 01)"},
        {"id": "lamp_3", "pos": [131, 62], "kind": "lamp_post", "block": 0.2, "lit": False,
         "note": "a cold cage where the track leaves the pavement (pack 01)"},
        {"id": "lamp_down", "pos": [130.5, 71], "kind": "lamp_down",
         "note": "a stake and cage torn down into the mud (pack 01)"},
        {"id": "lamp_4", "pos": [123, 78.5], "kind": "lamp_post", "block": 0.2, "lit": False,
         "note": "the last cold cage before the forecourt (pack 01)"},
        {"id": "dying_fire", "pos": [130, 84], "kind": "kern_camp", "block": 0.8,
         "note": "someone's fire dying by the road, the only warm light outside (pack 01)"},
        {"id": "small_cairn_1", "pos": [148, 96], "kind": "small_cairn", "radius": 6.0,
         "note": "the next cairn along the spur, robbed and slumped (pack 01, Loughcrew)"},
        {"id": "small_cairn_2", "pos": [92, 72], "kind": "small_cairn", "radius": 5.0,
         "note": "a lesser cairn on the spur's west side (pack 01, Loughcrew)"},
        {"id": "great_cairn", "pos": [96, 113], "kind": "great_cairn",
         "note": "the great cairn: a steep heap of grey limestone in a kerb of long low slabs, its roof robbed out (pack 01, Loughcrew cairn T)"},
        {"id": "barrow_mouth", "pos": [110.5, 99.5], "kind": "barrow_mouth",
         "note": "the court's gate in the tomb's mouth: oak posts and beam on the portal stones, torn black cloth, the door thrown down (packs 01, 02)"},
        {"id": "threshold", "pos": [117, 97.5], "kind": "threshold", "block": 1.2,
         "note": "the carved threshold stone, dragged off the way in: cups and rings (pack 02, Newgrange K1)"},
        {"id": "barricade", "pos": [105, 92], "kind": "barricade", "block": 1.3,
         "note": "spiked barricades dragged aside in the forecourt (pack 01)"},
        {"id": "basin_stone", "pos": [101, 127], "kind": "basin_stone", "block": 0.9,
         "note": "the stone basin of the tomb's first dead, in the east cell (Newgrange)"},
        {"id": "chamber_bones", "pos": [82, 111], "kind": "bones",
         "note": "the old dead swept into the west cell to make room (Dunmore Cave)"},
        {"id": "hall_brazier", "pos": [60.5, 167], "kind": "fire_basket", "block": 0.6,
         "note": "an iron fire basket of the hold, burnt low"},
        {"id": "hall_table", "pos": [77, 155], "kind": "trestle", "block": 1.4,
         "note": "the muster table, thrown over"},
        {"id": "sparth_rack", "pos": [70, 176], "kind": "sparth_rack", "block": 1.0,
         "note": "a rack of sparths, half of them taken"},
        {"id": "constable_banner", "pos": [83, 176], "kind": "banner", "block": 0.3,
         "note": "the constable's madder banner under a strip of the court's black"},
        {"id": "hall_lamp", "pos": [88, 166.5], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light the constable's guard keep by them"},
        {"id": "squeeze_lamp", "pos": [137.6, 184.6], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "the last caged light before the squeeze"},
        {"id": "gallery_bier_1", "pos": [98, 185.5], "kind": "bier", "block": 1.3,
         "note": "a dead gallowglass laid out in his mail, never buried"},
        {"id": "gallery_bier_2", "pos": [113, 190], "kind": "bier", "block": 1.3,
         "note": "an empty bier, the shroud thrown off"},
        {"id": "gallery_lamp", "pos": [111, 182], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a stolen light kept in its cage among the biers"},
        {"id": "sinkhole", "pos": [156, 212], "kind": "sinkhole",
         "note": "the cave roof fallen in: daylight, snow, ferns and hazel on the scree (Burren doline)"},
        {"id": "bat_lamp", "pos": [141, 233.5], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light at the bend of the bat gallery"},
        {"id": "shore_lamp", "pos": [118, 236], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light on the south shore, doubled in the black water"},
        {"id": "north_shore_lamp", "pos": [94, 253], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light on the north shore, doubled in the black water"},
        {"id": "dugout", "pos": [113, 251], "kind": "dugout", "block": 1.1,
         "note": "a dugout oak boat drawn up on the north shore"},
        {"id": "stair_lamp", "pos": [66.8, 268.5], "kind": "lamp_post", "block": 0.2, "lit": True,
         "note": "a caged light on the flowstone stair"},
        {"id": "cage_store", "pos": [81, 303], "kind": "cage_store",
         "note": "the Lamplighters' store: racks and heaps of taken lights, nearly all dead"},
        {"id": "ward_brazier_1", "pos": [130, 324], "kind": "fire_basket", "block": 0.6,
         "note": "the ward's fire basket"},
        {"id": "ward_brazier_2", "pos": [151, 312], "kind": "fire_basket", "block": 0.6,
         "note": "the fire basket beside the gate road"},
        {"id": "ward_barricade", "pos": [137, 308], "kind": "barricade", "block": 1.3,
         "note": "spiked barricades set toward the hold"},
        {"id": "lower_gate", "pos": [139, 334.5], "kind": "lower_gate",
         "note": "the lower gate: a drystone wall across the cave mouth, the portcullis jammed half up"},
        {"id": "valley_stone", "pos": [141, 355], "kind": "standing_stone", "block": 0.5,
         "note": "a standing stone at the valley door, on the road to Dunkeel"},
    ],
    "tall_grass": [
        [178, 18, 4], [161, 12, 3.5], [158, 48, 3.5], [134, 60, 4], [154, 62, 4],
        [143, 47, 3.5], [105, 82, 4], [134, 87, 3.5], [122, 350, 4], [144, 352, 3.5],
        [129, 365, 3],
    ],
    "pavement": [[146, 57, 19, 12], [128, 90, 9, 6], [168, 24, 7, 5]],
    # Laid flagstones of the hold, worn and patchy: [x, y, radius x, radius y].
    "flags": [[75, 165, 15, 11.5], [91, 118, 7, 6], [110, 185, 17, 4], [139, 316, 13, 10]],
    "pillars": PILLARS,
    "dripstone": DRIPSTONE,
    "roof_fall": ROOF_FALL,
    "cage_racks": CAGE_RACKS,
    "cage_heaps": CAGE_HEAPS,
    "cave": {"gours": GOURS, "roosts": ROOSTS, "boards": BOARDS, "litter": LITTER,
             "scree": SCREE},
    # Spot lights of cold daylight under each hole in the roof:
    # [x, y, height above floor, cone degrees, energy, shape] ("open" is a fallen
    # roof, "crack" a split in it).
    "daylight": [
        [90, 116, 9, 42, 5.5, "open"], [157, 211, 13, 48, 4.8, "open"],
        [70, 166, 9, 42, 7.5, "crack"], [104, 249, 12, 44, 5.0, "crack"],
        [139, 317, 9, 42, 5.0, "crack"],
    ],
    "lights": [
        {"pos": [130, 84], "height": 0.6, "color": [1.0, 0.5, 0.2], "energy": 2.2, "range": 10,
         "why": "the dying fire by the road"},
        {"pos": [60.5, 167], "height": 1.5, "color": [1.0, 0.5, 0.2], "energy": 3.4, "range": 16,
         "why": "the hold's fire basket in the muster hall"},
        {"pos": [88.4, 166.1], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 3.8, "range": 15,
         "why": "a caged light by the constable's guard"},
        {"pos": [138, 184.2], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 4.8, "range": 18,
         "why": "the last caged light before the squeeze"},
        {"pos": [111.4, 181.6], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 4.4, "range": 17,
         "why": "a stolen light caged among the biers"},
        {"pos": [162, 210.4], "height": 1.6, "color": [1.0, 0.6, 0.3], "energy": 1.6, "range": 7,
         "why": "waypoint ember (PLACEHOLDER)"},
        {"pos": [141.4, 233.1], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 4.8, "range": 16,
         "why": "a caged light at the bend of the bat gallery"},
        {"pos": [118.4, 235.6], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 4.4, "range": 17,
         "why": "a caged light on the south shore"},
        {"pos": [94.4, 252.6], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 4.4, "range": 17,
         "why": "a caged light on the north shore"},
        {"pos": [67.2, 268.1], "height": 1.85, "color": [1.0, 0.62, 0.3], "energy": 2.4, "range": 16,
         "why": "a caged light on the flowstone stair"},
        {"pos": [72, 306], "height": 1.6, "color": [1.0, 0.62, 0.3], "energy": 3.6, "range": 15,
         "why": "the last live cage on the west rack"},
        {"pos": [90, 310], "height": 1.6, "color": [1.0, 0.62, 0.3], "energy": 4.8, "range": 18,
         "why": "two live cages on the north rack"},
        {"pos": [130, 324], "height": 1.5, "color": [1.0, 0.5, 0.2], "energy": 3.2, "range": 15,
         "why": "the ward's fire basket"},
        {"pos": [151, 312], "height": 1.5, "color": [1.0, 0.5, 0.2], "energy": 3.0, "range": 14,
         "why": "the fire basket beside the gate road"},
    ],
    "standing_trees": STANDING_TREES,
    "walked": WALKED,
    # Trodden palest, where he was hardest to find: the forecourt, the far end of the
    # burial gallery, the south shore, the bats' bend and the Warden's stand.
    "worn_spots": [
        [114, 88, 3.5], [117, 186, 4], [104, 231, 4], [135, 234, 4.5], [142, 322, 5],
    ],
    "obstacles": (
        [[x, y, r] for x, y, r, _ in PILLARS + DRIPSTONE]
        + ROOF_FALL
        + rack_circles()
        + heap_circles()
        + [[x, y, 0.35] for x, y, _ in STANDING_TREES]
        + [[x, y, SOLID[k]] for k, x, y, _ in LITTER if k in SOLID]
        + [[162, 210.4, 0.6]]  # the waypoint stone
        + TOMB_OBSTACLES + HOLD_OBSTACLES + GATE_OBSTACLES + STORE_OBSTACLES
    ),
    "plan_blocked_rgb": [46, 44, 46],
    "plan_legend": [
        [[126, 110, 84], "walkable ground: spur, hold and cave floors"],
        [[46, 44, 46], "limestone, cairn and moor banks (blocked)"],
        [[20, 26, 40], "the black water (blocked)"],
    ],
    "preview_shots": [
        ["entrance", 171, 10], ["pavement", 147, 56], ["lamp_road", 128, 75],
        ["forecourt", 116, 91], ["barrow_passage", 104, 106], ["robbed_chamber", 91, 117],
        ["souterrain", 81, 129.5], ["souterrain_foot", 72, 149], ["muster_hall", 73, 164], ["burial_gallery", 108, 185],
        ["squeeze", 148, 187], ["sinkhole_waypoint", 159, 210], ["bat_gallery", 137, 233],
        ["south_shore", 106, 231], ["north_shore", 103, 255], ["flowstone_stair", 69, 270],
        ["cage_store", 82, 301], ["gate_ward", 140, 316], ["lower_gate", 141, 330],
        ["valley_door", 134, 349], ["exit", 122.5, 369],
    ],
}

z["landmarks"] += TOMB_WORKS + HOLD_WORKS + GATE_WORKS + STORE_WORKS

# Caged lights on the ways below ours, where the hold's dead still walk: seen over the
# floor's edge, never reached (cave_depths.gd).
for k, (x, y, note) in enumerate([
    (63, 146, "a caged light on a way below the souterrain's foot"),
    (159, 178, "a caged light far under the squeeze"),
    (147, 239, "a caged light below the bat gallery"),
    (81, 270, "a caged light under the flowstone stair"),
]):
    z["landmarks"].append({"id": f"deep_lamp_{k + 1}", "pos": [x, y], "kind": "deep_lamp", "note": note})
    z["lights"].append({"pos": [x, y], "height": 2.1, "color": [1.0, 0.62, 0.3], "energy": 1.2,
                        "range": 6, "why": note, "shadow": False})

with open(OUT, "w") as f:
    json.dump(z, f, indent=1)
    f.write("\n")
print("wrote", OUT, "packs", len(z["packs"]), "obstacles", len(z["obstacles"]))
