#!/usr/bin/env python3
"""Writes data/world/levels/act2/slieve_morne.json (World & Levels tool, not shipped).

The Slieve Morne layout is hand-laid here: every path point, clearing, pack and
landmark below is a placed number. A script (not the JSON by hand) only so the
repeated pieces stay short and editable: peat hags are written as centre lines
and turned into navmesh-hole circles, erratics and road cairns become
"obstacles". Run it, then run zone_plan.py and build_zone.gd (see
docs/world/levels/README.md) and review the diff.

References: the Slieve Morne concept packs in docs/art/inspiration/
(2026-12-20-act2-slieve-morne-the-gap, 2026-12-21-act2-slieve-morne-cold-beacon),
docs/art/inspiration/reference/act2-slieve-morne.md and the Act 2 bestiary
(docs/design/creatures/bestiary.md, PR 50).
"""

import json
import math
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/world/levels/act2/slieve_morne.json"

# Peat hags on the col: [x0, y0, x1, y1, half-width]. Black-faced peat banks
# about 1.2 m high with a heather cap; the lanes between them hold the snow.
HAGS = [
    [95, 199.5, 101, 204.5, 1.4],
    [108.5, 191.6, 114, 193, 1.5],
    [108, 203, 113, 210, 1.6],
    # Into the bank: a strip of floor behind it, too narrow to walk, held a leaping hero.
    [105.7, 218.7, 112.7, 221.7, 1.4],
    [121, 196.5, 125, 203, 1.4],
    [122, 211, 130, 208.5, 1.5],
    [121, 221.5, 127, 218, 1.3],
    # Down to the rim of the bog pool, for the same reason: no floor is left between them.
    [131, 194.8, 138, 198.3, 1.5],
    [138, 206, 142, 213, 1.5],
]

# Glacial erratics in the erratic field (and one by the road): [x, y, r].
# The Puca's 20 m charge lane along y = 112 between x = 142 and 166 stays clear;
# the route crosses it on the way from the green to the moraine.
ERRATICS = [
    [128, 112, 1.2],
    [132, 104, 1.6],
    [135.2, 119.7, 2.0],
    [143, 102.5, 1.8],
    [153, 120, 2.2],
    [161.5, 102, 1.5],
    [147, 106, 0.9],
    [167, 118, 1.4],
    [120, 27, 1.4],
    # Closes the scrap of ground between the last hag and the bank (#236).
    [138.3, 196.6, 1.2],
]

# Solid things that stand on the walk without a landmark's "block" round them: the
# waypoint's pillar in its ring of kerb stones, 3.4 m north of its marker (build_zone.gd).
# Without it the navmesh ran on inside the stone.
SOLIDS = [
    [102, 96.4, 2.1],
    # The march stones by the spawn: the lower slab, the gap behind the two, the toll
    # pole's butt, and the broken slab across the road.
    [121.83, 9.63, 1.05],
    [122.7, 10.25, 0.9],
    [120.49, 9.06, 0.75],
    [132.76, 12.99, 1.1],
]


# Trees standing on the walkable floor, with a trunk to walk round: [x, y, kind].
# Bare winter crowns, and none between the camera (south-east) and a pack: they stand
# beside and behind a fight, so they frame it (test_no_standing_tree_covers_a_pack).
STANDING_TREES = [
    [81.5, 152.5, "birch"], [91, 149.5, "birch"], [97, 150.5, "rowan"], [87.5, 157.5, "birch"],
    [92, 165.5, "birch"], [99, 164, "birch"], [104, 161.5, "birch"], [90, 169.5, "rowan"],
    [79, 164, "birch"], [94, 170, "birch"], [77, 157, "birch"], [102.5, 166, "birch"],
    [116, 24, "rowan"], [138, 14, "birch"], [92, 88, "rowan"], [106, 110, "birch"],
    [131, 119.5, "rowan"], [155, 99.5, "birch"], [161, 119.5, "birch"], [67, 212, "thorn"],
    [57, 220.5, "thorn"], [41, 208, "thorn"], [112, 215.5, "thorn"], [140, 201, "thorn"],
    [138, 243.5, "thorn"], [157, 249, "thorn"], [167, 285.5, "birch"], [144, 294, "birch"],
    [169, 288, "rowan"], [149, 298, "rowan"],
]


def hag_circles():
    out = []
    for x0, y0, x1, y1, r in HAGS:
        n = max(2, int(math.dist((x0, y0), (x1, y1)) / 1.6) + 1)
        for k in range(n):
            t = k / (n - 1)
            out.append([round(x0 + (x1 - x0) * t, 2), round(y0 + (y1 - y0) * t, 2), r])
    return out


# The line the hero really walks: the shortest way over the navmesh, which cuts every
# corner. The ground (and a cave wall beside it) is worn pale along it, so he is seen.
# Measured on the built zone; measure it again if the route or an obstacle moves.
WALKED = [
    [129, 8], [122, 28], [118, 33.8], [110.5, 42], [108.8, 43.5], [77.3, 67.5], [76.5, 68.8],
    [75, 72.8], [75, 76.3], [76.5, 81.3], [77.3, 82.5], [83.5, 88], [84.3, 88.5], [85.8, 88.5],
    [91.5, 87], [93, 87.3], [154, 126.3], [154, 130], [153.5, 133.3], [150.5, 137.3],
    [144.3, 144], [141.8, 145.5], [83.9, 164.3], [82.8, 165], [58, 190.3], [55, 193.8], [53, 200],
    [53.3, 203], [62.5, 218], [63.3, 219], [67.5, 221], [72.3, 221], [78.8, 220], [96, 215],
    [99.3, 214.5], [111, 216.3], [128.3, 216], [140.3, 220], [143, 223.8], [159, 261.8],
    [159, 263.8], [156.5, 283.9], [153, 308.5], [154, 310],
]


z = {
    "_doc": (
        "Slieve Morne (Act 2, zone 1) layout, one way through (README, M 2026-12-21): the "
        "old drove road climbs a glacial valley from the lowlands, straight through the "
        "turf cutting, round to the booley green (gallowglass grave cairn, waypoint), "
        "across the erratic field and the Puca's lane, through the moraine neck and the "
        "birch grove, up the goat path to the summit shoulder where Cailleach's Daughter "
        "holds the way on, down into the col of peat hags and snow lanes, over the cold "
        "beacon knoll past the court's watch hut (a roadside alcove), through the toll "
        "gate and out over the north lip toward Barrowdeep. Every clearing is on the "
        "route; there are no side branches. Plan coordinates in metres: x east, y north. "
        "In Godot a plan point (x, y) at height h is Vector3(x, h, -y). Path points are "
        "[x, y, height, width]. Written by tools/world/levels/layouts/act2_slieve_morne.py; "
        "build_zone.gd with the mountain dresser (tools/world/levels/dress_slieve.gd) "
        "turns it into scenes/zones/act2/slieve_morne.tscn."
    ),
    "id": "act2_slieve_morne",
    "display_name": "Slieve Morne",
    "act": 2,
    "bounds": [0, -28, 216, 344],
    "cell": 1.0,
    "seed": 2101,
    "climate": "res://data/climate/frost.tres",
    "dresser": "res://tools/world/levels/dress_slieve.gd",
    # Opt-in (README): granite shoulders rising off the walk mask, [x, y, height, sigma].
    "ridges": [
        [10, 236, 30, 32],
        [34, 262, 26, 26],
        [16, 176, 18, 28],
        [28, 116, 14, 28],
        [30, 40, 9, 26],
        [98, 262, 22, 24],
        [110, 306, 22, 28],
        [200, 300, 16, 24],
        [204, 216, 20, 30],
        [204, 130, 14, 26],
        [190, 40, 9, 26],
    ],
    "paths": [
        {"name": "drove_road", "main": True, "points": [
            [130, 0, 0.0, 9], [128, 18, 0.0, 10], [122, 34, 0.2, 8],
            [112, 45, 0.3, 7.5], [100, 52, 0.4, 7]]},
        {"name": "cutting_road", "main": True, "points": [
            [100, 52, 0.4, 7], [86, 57, 0.4, 6], [76, 64, 0.5, 6], [72, 74, 0.8, 6],
            [75, 84, 1.2, 6], [85, 93, 1.4, 7]]},
        {"name": "green_road", "main": True, "points": [
            [85, 93, 1.4, 7], [102, 97, 1.5, 6], [118, 102, 1.7, 7], [126, 107, 2.0, 7]]},
        {"name": "moraine_road", "main": True, "points": [
            [158, 122, 2.3, 7], [156, 134, 2.8, 6], [149, 142, 3.6, 5],
            [143, 146, 4.0, 3.0], [136, 149, 4.4, 5], [125, 152, 4.9, 7],
            [112, 154, 5.4, 7], [102, 157, 5.8, 7]]},
        {"name": "goat_path", "main": True, "points": [
            [81, 168, 6.2, 5], [71, 178, 7.4, 3.2], [61, 186, 9.0, 2.8],
            [54, 194, 10.6, 2.6], [51, 203, 11.7, 3.6]]},
        {"name": "shoulder_road", "main": True, "points": [
            [58, 219, 12.0, 6], [68, 223, 11.6, 4.5], [79, 222, 10.8, 5],
            [90, 215, 9.8, 6], [97, 211, 9.2, 8]]},
        {"name": "col_to_knoll", "main": True, "points": [
            [140, 214, 9.3, 7], [146, 224, 9.8, 6.5], [148, 234, 10.4, 7]]},
        {"name": "toll_road", "main": True, "points": [
            [154, 248, 10.6, 7], [158, 256, 10.4, 6], [160, 261.5, 10.3, 3.2],
            [160, 266.5, 10.3, 3.2], [160, 273, 10.2, 6], [157, 284, 10.0, 8],
            [154, 312, 9.6, 8]]},
    ],
    "clearings": [
        {"name": "road_foot", "center": [128, 18], "radii": [15, 12], "height": 0.0},
        {"name": "turf_cutting", "center": [84, 56], "radii": [17, 12], "height": 0.4},
        {"name": "booley_green", "center": [100, 98], "radii": [20, 15], "height": 1.5},
        {"name": "erratic_field", "center": [147, 112], "radii": [22, 15], "height": 2.2},
        {"name": "birch_grove", "center": [90, 160], "radii": [16, 13], "height": 6.0},
        {"name": "summit_shoulder", "center": [50, 213], "radii": [14, 11], "height": 12.0},
        {"name": "the_col", "center": [122, 207], "radii": [26, 17.5], "height": 9.0},
        {"name": "beacon_knoll", "center": [150, 242], "radii": [15, 11], "height": 10.6},
        {"name": "watch_hut_yard", "center": [167, 243], "radii": [7, 6], "height": 10.6},
        {"name": "north_lip", "center": [156, 290], "radii": [18, 11], "height": 10.0},
    ],
    "pools": [
        {"name": "turf_cut_pool", "circles": [[74, 50, 3.2], [78.5, 48.5, 2.6], [76.2, 47.4, 2.2]]},
        {"name": "col_bog_pool", "circles": [[126.5, 188.5, 2.6], [132, 189.7, 3.6], [137, 191.7, 3.8], [142.5, 194.5, 3.4], [148, 198.5, 3]]},
    ],
    "togher": [],
    "markers": {
        "entrance": [130, 0],
        "player_spawn": [129, 8],
        "waypoint": [102, 93],
        "exit": [154, 310],
        "exit_next_zone": "act2_barrowdeep",
    },
    "chokepoints": [
        {"pos": [143, 146], "label": "moraine neck 3 m"},
        {"pos": [54, 194], "label": "goat path 2.6 m", "dx": 14},
        {"pos": [160, 264], "label": "toll gate 3.2 m"},
    ],
    "packs": [
        {"id": "p01_road_wolves", "pos": [120, 37], "roster": "grey_wolf", "count": 5, "tier": "normal", "radius": 3},
        {"id": "p02_turf_kerns", "pos": [98, 57], "roster": "cairn_kern+grey_wolf", "count": 6, "tier": "normal", "radius": 3},
        {"id": "p03_turf_peist", "pos": [85, 48], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p04_slide_car_leader", "pos": [76, 60], "roster": "grey_wolf", "count": 4, "tier": "rare", "radius": 3},
        {"id": "p05_road_kerns", "pos": [73, 79], "roster": "cairn_kern", "count": 4, "tier": "normal", "radius": 2.5},
        {"id": "p06_booley_north", "pos": [97, 108], "roster": "grey_wolf+lamplighter", "count": 4, "tier": "normal", "radius": 2.5},
        {"id": "p07_green_east", "pos": [120, 104], "roster": "cairn_kern+grey_wolf", "count": 6, "tier": "normal", "radius": 3},
        {"id": "p08_erratic_goats", "pos": [134, 111], "roster": "wild_goat", "count": 3, "tier": "neutral", "radius": 3},
        {"id": "p09_erratic_wolves", "pos": [148, 116], "roster": "grey_wolf", "count": 6, "tier": "normal", "radius": 3},
        {"id": "p10_puca", "pos": [163, 111], "roster": "puca", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p11_moraine_kerns", "pos": [155, 136], "roster": "cairn_kern+grey_wolf", "count": 5, "tier": "normal", "radius": 2.5},
        {"id": "p12_moraine_neck", "pos": [133, 150], "roster": "unlit_gallowglass", "count": 3, "tier": "normal", "radius": 2},
        {"id": "p13_grove_road", "pos": [113, 154], "roster": "cairn_kern+grey_wolf", "count": 5, "tier": "normal", "radius": 2.5},
        {"id": "p14_grove_wolves", "pos": [96, 160], "roster": "grey_wolf", "count": 6, "tier": "normal", "radius": 4},
        {"id": "p15_grove_peist", "pos": [80, 160], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p16_goat_path", "pos": [66, 182], "roster": "wild_goat", "count": 2, "tier": "neutral", "radius": 1.2},
        {"id": "p17_shoulder_kerns", "pos": [52, 201], "roster": "cairn_kern", "count": 3, "tier": "normal", "radius": 1.5},
        {"id": "p18_cailleachs_daughter", "pos": [50, 214], "roster": "cailleachs_daughter", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p19_way_down", "pos": [78, 222], "roster": "grey_wolf", "count": 5, "tier": "normal", "radius": 2},
        {"id": "p20_hags_west", "pos": [103, 212], "roster": "grey_wolf", "count": 6, "tier": "normal", "radius": 3},
        {"id": "p21_hags_south", "pos": [116, 203], "roster": "grey_wolf+cairn_kern", "count": 6, "tier": "normal", "radius": 3},
        {"id": "p22_hags_peist", "pos": [118, 215], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p23_hags_east", "pos": [132, 203], "roster": "unlit_gallowglass+cairn_kern", "count": 6, "tier": "normal", "radius": 3},
        {"id": "p24_beacon_knoll", "pos": [149, 240], "roster": "lamplighter+unlit_gallowglass", "count": 5, "tier": "rare", "radius": 3.5},
        {"id": "p25_watch_hut", "pos": [164, 243], "roster": "unlit_gallowglass", "count": 2, "tier": "ambusher", "radius": 1.2},
        {"id": "p26_toll_gate", "pos": [160, 274], "roster": "unlit_gallowglass+cairn_kern", "count": 5, "tier": "normal", "radius": 2.5},
        {"id": "p27_north_lip", "pos": [153, 291], "roster": "grey_wolf", "count": 6, "tier": "rare", "radius": 4},
    ],
    "landmarks": [
        {"id": "march_stones", "pos": [123.6, 10.9], "kind": "march_stones", "block": 1.15,
         "note": "two granite march slabs where the drove road enters the gallowglass country, one cut with a gallowglass, one with his galley, madder rags and votive cairns, the court's toll pole thrown across them (PROPOSED for Story)"},
        {"id": "road_cairn_1", "pos": [139, 23], "kind": "road_cairn", "block": 0.9,
         "note": "a road cairn on the drove road's edge (road-to-the-Gap pack 01)"},
        {"id": "road_erratic", "pos": [120, 27], "kind": "erratic",
         "note": "a snow-capped granite erratic beside the road (pack 01)"},
        {"id": "turf_bank", "pos": [82, 67], "kind": "turf_bank",
         "note": "the cut turf bank: black peat face under the light scraw, slean slices, a slean left standing in it (pack 01)"},
        {"id": "footed_sods", "pos": [86, 53], "kind": "footed_sods",
         "note": "sods footed on end in little pyramids to dry on the cut-over (pack 01)"},
        {"id": "turf_clamp", "pos": [94, 49], "kind": "turf_clamp", "block": 1.4,
         "note": "the season's turf clamp by the spur (pack 01)"},
        {"id": "slide_car", "pos": [70, 57], "kind": "slide_car", "block": 1.2,
         "note": "a pony's slide-car, one creel of turf on, the other knocked off and spilled (pack 01)"},
        {"id": "booley_hut", "pos": [88, 103], "kind": "booley_hut", "block": 3.3,
         "note": "oval drystone-and-sod booley hut, lintelled door lit by a peat fire inside, smoke torn from the roof (pack 01)"},
        {"id": "grave_cairn", "pos": [110, 104], "kind": "grave_cairn", "block": 1.3,
         "note": "the gallowglass grave cairn: his sparth planted in the stones, a faded madder strip under the head, bascinet on the stones, ravens (packs 01, 02)"},
        {"id": "standing_stone", "pos": [116, 109], "kind": "standing_stone", "block": 0.5,
         "note": "standing stone by the road beyond the cairn (pack 01)"},
        {"id": "road_cairn_2", "pos": [152, 131], "kind": "road_cairn", "block": 0.9,
         "note": "road cairn up the valley (pack 01)"},
        {"id": "erratic_field", "pos": [148, 112], "kind": "erratics",
         "note": "glacial erratics strewn on the bog, the Puca's 20 m lane between them (pack 01, bestiary)"},
        {"id": "moraine_neck", "pos": [143, 146], "kind": "moraine",
         "note": "the road squeezes between two moraine banks at the foot of the col"},
        {"id": "kern_camp", "pos": [84, 166], "kind": "kern_camp", "block": 0.8,
         "note": "a Cairn Kern's fire under the birches, the stones they throw heaped beside it"},
        {"id": "goat_path_fire", "pos": [48.2, 206.4], "kind": "kern_camp", "block": 0.8,
         "note": "the kerns' watch fire at the head of the goat path; it warms the shaded climb and shows the hero against it (PROPOSED for Story)"},
        {"id": "frost_stone", "pos": [45, 219], "kind": "frost_stone", "block": 0.7,
         "note": "the summit's frozen standing stone, the Cailleach's Daughter's storm centre (bestiary)"},
        {"id": "peat_hags", "pos": [122, 206], "kind": "peat_hags",
         "note": "the col's maze of black-faced peat hags 1.2 m high with snow lanes between (cold-beacon pack 01)"},
        {"id": "road_cairn_3", "pos": [135, 216], "kind": "road_cairn", "block": 0.9,
         "note": "road cairn on the col"},
        {"id": "beacon_tower", "pos": [141, 249], "kind": "beacon_tower", "block": 3.3,
         "note": "the court's beacon tower: squat drystone, battered foot, cold iron cresset, black pennon, a parapet gap with its stones in the drift (cold-beacon pack 01, Moyry Castle)"},
        {"id": "fuel_crib", "pos": [148, 250], "kind": "fuel_crib", "block": 1.1,
         "note": "a crib of split bog-deal stacked for the beacon and never lit (cold-beacon pack 01)"},
        {"id": "watch_hut", "pos": [170, 244], "kind": "watch_hut", "block": 3.0,
         "note": "the court's roofless watch hut, charred ridge beam, two hostile-green eyes in the door (cold-beacon pack 01)"},
        {"id": "toll_wall", "pos": [160, 264], "kind": "toll_wall",
         "note": "the toll wall across the Gap; the broken gate lies thrown down on the road (cold-beacon pack 01)"},
        {"id": "dead_pony", "pos": [147, 289], "kind": "dead_pony", "block": 1.0,
         "note": "a dead pony by the road where the wolves had it, its turf spilled on the snow (cold-beacon pack 02)"},
        {"id": "road_cairn_4", "pos": [163, 299], "kind": "road_cairn", "block": 0.9,
         "note": "the first road cairn of the way down to Barrowdeep (cold-beacon pack 02)"},
    ],
    "tall_grass": [
        [91, 65, 3.5], [70, 86, 4], [86, 88, 4], [112, 92, 5], [139, 98, 4],
        [158, 117, 3.5], [148, 135, 4], [118, 149, 4], [99, 168, 5], [78, 152, 4.5],
        [102, 196, 3.5], [121, 192, 3.5], [116, 224, 4], [139, 236, 3.5], [146, 281, 4.5],
        [168, 292, 5],
    ],
    "hags": HAGS,
    "erratics": ERRATICS,
    "lights": [
        {"pos": [90.6, 101.1], "height": 0.8, "color": [1.0, 0.5, 0.22], "energy": 2.6, "range": 11,
         "why": "peat fire in the booley hut's door"},
        {"pos": [102, 96.6], "height": 1.6, "color": [1.0, 0.6, 0.3], "energy": 1.6, "range": 7,
         "why": "waypoint ember (PLACEHOLDER)"},
        {"pos": [84, 166], "height": 0.6, "color": [1.0, 0.5, 0.2], "energy": 2.4, "range": 12,
         "why": "the kern camp's fire"},
        {"pos": [48.2, 206.4], "height": 0.9, "color": [1.0, 0.56, 0.27], "energy": 2.1, "range": 14,
         "why": "the kerns' watch fire above the goat path"},
        {"pos": [157.2, 263.9], "height": 2.3, "color": [1.0, 0.55, 0.25], "energy": 1.4, "range": 8,
         "why": "a guttering lantern on the toll gate post"},
        {"pos": [45, 219], "height": 1.6, "color": [0.62, 0.76, 1.0], "energy": 1.8, "range": 10,
         "why": "frost light in the summit's frozen stone"},
    ],
    "standing_trees": STANDING_TREES,
    "walked": WALKED,
    # The turf cutting's spread ground: where he fights the kerns, the peist and the wolves.
    "worn_spots": [
        [84, 57, 7.5], [98, 57, 5.5], [85, 48, 4.5], [73, 79, 6],
    ],
    "obstacles": hag_circles() + ERRATICS + SOLIDS + [[x, y, 0.35] for x, y, _ in STANDING_TREES],
    "plan_blocked_rgb": [62, 58, 52],
    "plan_legend": [
        [[126, 110, 84], "walkable moor, road and snow lanes"],
        [[62, 58, 52], "granite shoulders, moraine and heather banks (blocked)"],
        [[26, 22, 20], "peat pools (blocked)"],
    ],
    "preview_shots": [
        ["entrance", 129, 10], ["road_foot", 121, 34], ["turf_cutting", 84, 57],
        ["cutting_road", 73, 78], ["booley_green_waypoint", 100, 98],
        ["erratic_field", 148, 111], ["moraine_neck", 141, 147], ["birch_grove", 92, 160],
        ["goat_path", 59, 188], ["summit_shoulder", 50, 212], ["way_down", 80, 221],
        ["col_hags_west", 106, 207], ["col_hags_east", 134, 208], ["beacon_knoll", 148, 241],
        ["watch_hut", 160, 244], ["toll_gate", 160, 268], ["north_lip", 156, 291], ["exit", 154, 308],
    ],
}

with open(OUT, "w") as f:
    json.dump(z, f, indent=1)
    f.write("\n")
print("wrote", OUT, "packs", len(z["packs"]), "obstacles", len(z["obstacles"]))
