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
    [99, 205, 106, 212, 1.6],
    [113, 185.5, 121, 189, 1.5],
    [117, 201, 119.5, 209, 1.5],
    [131, 199, 139, 203.5, 1.6],
    [133, 215, 141, 212.5, 1.5],
    [147, 199, 151, 207, 1.5],
    [103.5, 191, 104, 197.5, 1.4],
    [126, 192.5, 130, 186.5, 1.4],
    [111, 216, 118, 218.5, 1.4],
    [144, 186, 150, 189, 1.3],
]

# Glacial erratics in the erratic field (and one by the road): [x, y, r].
# The Puca's 20 m lane along y = 106 between x = 152 and 182 stays clear.
ERRATICS = [
    [140, 98, 1.6],
    [146, 113, 2.0],
    [156, 96.5, 1.8],
    [168, 115.5, 2.2],
    [176, 97, 1.5],
    [186, 114, 1.7],
    [150, 104, 1.1],
    [134, 108, 1.2],
    [124, 36, 1.4],
]


def hag_circles():
    out = []
    for x0, y0, x1, y1, r in HAGS:
        n = max(2, int(math.dist((x0, y0), (x1, y1)) / 1.6) + 1)
        for k in range(n):
            t = k / (n - 1)
            out.append([round(x0 + (x1 - x0) * t, 2), round(y0 + (y1 - y0) * t, 2), r])
    return out


z = {
    "_doc": (
        "Slieve Morne (Act 2, zone 1) layout: the old drove road up a glacial valley "
        "from the lowlands (road cairns, erratics), the turf cutting (side branch), the "
        "booley green with the gallowglass grave cairn and the waypoint, the erratic "
        "field (side branch, the Puca's lane), the moraine neck, the birch grove at the "
        "foot of the west shoulder and the goat path up to the summit shoulder (side "
        "branch, Cailleach's Daughter), the col of peat hags and snow lanes, the cold "
        "beacon knoll and the court's watch hut, the toll wall gate, and the north lip "
        "where the road goes down to Barrowdeep. Plan coordinates in metres: x east, y "
        "north. In Godot a plan point (x, y) at height h is Vector3(x, h, -y). Path "
        "points are [x, y, height, width]. Written by "
        "tools/world/levels/layouts/act2_slieve_morne.py; build_zone.gd with the "
        "mountain dresser (tools/world/levels/dress_mountain.gd) turns it into "
        "scenes/zones/act2/slieve_morne.tscn."
    ),
    "id": "act2_slieve_morne",
    "display_name": "Slieve Morne",
    "act": 2,
    "bounds": [0, -16, 240, 324],
    "cell": 1.0,
    "seed": 2101,
    "climate": "res://data/climate/frost.tres",
    "dresser": "res://tools/world/levels/dress_mountain.gd",
    # Opt-in (README): granite shoulders rising off the walk mask, [x, y, height, sigma].
    "ridges": [
        [6, 236, 30, 34],
        [30, 300, 24, 30],
        [236, 232, 26, 34],
        [226, 300, 22, 28],
        [10, 110, 16, 32],
        [232, 120, 14, 30],
        [214, 40, 9, 26],
        [26, 30, 9, 26],
        [140, 336, 10, 22],
    ],
    "paths": [
        {"name": "drove_road", "main": True, "points": [
            [120, 0, 0.0, 9], [118, 20, 0.0, 10], [113, 44, 0.3, 8],
            [108, 66, 0.6, 8], [106, 84, 1.2, 8]]},
        {"name": "moraine_road", "main": True, "points": [
            [104, 104, 1.6, 7], [100, 124, 2.6, 7], [98, 140, 3.6, 6],
            [98, 148, 4.0, 3.0], [99, 156, 4.4, 6], [102, 170, 5.6, 7]]},
        {"name": "onto_col", "main": True, "points": [
            [102, 170, 5.6, 7], [107, 180, 7.2, 8], [112, 186, 8.4, 8]]},
        {"name": "col_to_knoll", "main": True, "points": [
            [138, 216, 9.4, 7], [145, 228, 10.2, 7]]},
        {"name": "toll_road", "main": True, "points": [
            [146, 244, 10.4, 7], [141, 251, 10.3, 6], [140, 255, 10.3, 3.2],
            [140, 260, 10.3, 3.2], [139, 266, 10.2, 6], [138, 280, 10.0, 8],
            [138, 306, 9.6, 8]]},
        {"name": "turf_spur", "main": False, "points": [
            [110, 56, 0.4, 6], [96, 62, 0.4, 6], [88, 64, 0.4, 6]]},
        {"name": "erratic_spur", "main": False, "points": [
            [110, 98, 1.6, 6], [124, 101, 1.9, 6], [136, 104, 2.2, 7]]},
        {"name": "grove_spur", "main": False, "points": [
            [100, 160, 4.6, 6], [88, 164, 5.2, 6], [78, 168, 5.8, 6]]},
        {"name": "goat_path", "main": False, "points": [
            [58, 180, 6.4, 3.2], [51, 191, 8.2, 2.8], [46, 200, 10.0, 2.6],
            [42, 208, 11.6, 3.2]]},
        {"name": "hut_spur", "main": False, "points": [
            [162, 236, 10.6, 6], [176, 235, 10.6, 5.5]]},
    ],
    "clearings": [
        {"name": "road_foot", "center": [118, 20], "radii": [15, 12], "height": 0.0},
        {"name": "turf_cutting", "center": [76, 66], "radii": [17, 12], "height": 0.4},
        {"name": "booley_green", "center": [104, 96], "radii": [20, 15], "height": 1.5},
        {"name": "erratic_field", "center": [162, 106], "radii": [27, 15], "height": 2.2},
        {"name": "birch_grove", "center": [64, 170], "radii": [16, 13], "height": 6.0},
        {"name": "summit_shoulder", "center": [40, 219], "radii": [14, 11], "height": 12.0},
        {"name": "the_col", "center": [126, 201], "radii": [30, 20], "height": 9.0},
        {"name": "beacon_knoll", "center": [152, 236], "radii": [15, 11], "height": 10.6},
        {"name": "north_lip", "center": [138, 285], "radii": [18, 11], "height": 10.0},
        {"name": "watch_hut_yard", "center": [181, 236], "radii": [8, 6.5], "height": 10.6},
    ],
    "pools": [
        {"name": "turf_cut_pool", "circles": [[66, 60, 3.2], [70.5, 58.5, 2.6]]},
        {"name": "col_bog_pool", "circles": [[154, 214, 2.8], [157, 211, 2.2]]},
    ],
    "togher": [],
    "markers": {
        "entrance": [120, 2],
        "player_spawn": [119, 10],
        "waypoint": [106, 91],
        "exit": [138, 304],
        "exit_next_zone": "act2_barrowdeep",
    },
    "chokepoints": [
        {"pos": [98, 148], "label": "moraine neck 3 m"},
        {"pos": [46, 200], "label": "goat path 2.6 m", "dx": 12},
        {"pos": [140, 257.5], "label": "toll gate 3.2 m"},
    ],
    "packs": [
        {"id": "p01_road_wolves", "pos": [113, 40], "roster": "grey_wolf", "count": 4, "tier": "normal", "radius": 4},
        {"id": "p02_turf_peist", "pos": [70, 66], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p03_turf_kerns", "pos": [84, 70], "roster": "cairn_kern+grey_wolf", "count": 4, "tier": "normal", "radius": 3},
        {"id": "p04_slide_car_leader", "pos": [64, 70], "roster": "grey_wolf", "count": 3, "tier": "rare", "radius": 3},
        {"id": "p05_road_kerns", "pos": [107, 74], "roster": "cairn_kern", "count": 3, "tier": "normal", "radius": 3},
        {"id": "p06_booley_north", "pos": [98, 107], "roster": "grey_wolf+lamplighter", "count": 4, "tier": "normal", "radius": 3},
        {"id": "p07_erratic_goats", "pos": [142, 105], "roster": "wild_goat", "count": 3, "tier": "neutral", "radius": 3},
        {"id": "p08_erratic_wolves", "pos": [160, 112], "roster": "grey_wolf", "count": 4, "tier": "normal", "radius": 3},
        {"id": "p09_puca", "pos": [180, 106], "roster": "puca", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p10_moraine_kerns", "pos": [101, 130], "roster": "cairn_kern", "count": 3, "tier": "normal", "radius": 3},
        {"id": "p11_moraine_neck", "pos": [99, 157], "roster": "unlit_gallowglass", "count": 2, "tier": "normal", "radius": 2},
        {"id": "p12_grove_wolves", "pos": [66, 166], "roster": "grey_wolf", "count": 4, "tier": "normal", "radius": 4},
        {"id": "p13_grove_peist", "pos": [54, 174], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p14_goat_path", "pos": [52, 189], "roster": "wild_goat", "count": 2, "tier": "neutral", "radius": 2},
        {"id": "p15_cailleachs_daughter", "pos": [38, 221], "roster": "cailleachs_daughter", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p16_hags_west", "pos": [110, 198], "roster": "grey_wolf", "count": 5, "tier": "normal", "radius": 4},
        {"id": "p17_hags_east", "pos": [141, 193], "roster": "grey_wolf+cairn_kern", "count": 4, "tier": "normal", "radius": 3},
        {"id": "p18_hags_peist", "pos": [126, 211], "roster": "barrow_peist", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p19_beacon_knoll", "pos": [150, 233], "roster": "lamplighter+unlit_gallowglass", "count": 3, "tier": "rare", "radius": 3},
        {"id": "p20_watch_hut", "pos": [177.5, 235], "roster": "unlit_gallowglass", "count": 2, "tier": "ambusher", "radius": 1.5},
        {"id": "p21_toll_gate", "pos": [139, 268], "roster": "unlit_gallowglass+cairn_kern", "count": 3, "tier": "normal", "radius": 3},
        {"id": "p22_north_lip", "pos": [134, 287], "roster": "grey_wolf", "count": 5, "tier": "rare", "radius": 4},
    ],
    "landmarks": [
        {"id": "road_cairn_1", "pos": [126, 25], "kind": "road_cairn", "block": 0.9,
         "note": "a road cairn on the drove road's edge (road-to-the-Gap pack 01)"},
        {"id": "road_erratic", "pos": [124, 36], "kind": "erratic",
         "note": "a snow-capped granite erratic beside the road (pack 01)"},
        {"id": "turf_bank", "pos": [74, 77], "kind": "turf_bank",
         "note": "the cut turf bank: black peat face under the light scraw, slean slices, a slean left standing in it (pack 01)"},
        {"id": "footed_sods", "pos": [78, 64], "kind": "footed_sods",
         "note": "sods footed on end in little pyramids to dry on the cut-over (pack 01)"},
        {"id": "turf_clamp", "pos": [88, 60], "kind": "turf_clamp", "block": 1.4,
         "note": "the season's turf clamp by the spur (pack 01)"},
        {"id": "slide_car", "pos": [62, 64], "kind": "slide_car", "block": 1.2,
         "note": "a pony's slide-car, one creel of turf on, the other knocked off and spilled (pack 01)"},
        {"id": "booley_hut", "pos": [92, 101], "kind": "booley_hut", "block": 3.0,
         "note": "oval drystone-and-sod booley hut, lintelled door lit by a peat fire inside, smoke torn from the roof (pack 01)"},
        {"id": "grave_cairn", "pos": [114, 99], "kind": "grave_cairn", "block": 1.3,
         "note": "the gallowglass grave cairn: his sparth planted in the stones, a faded madder strip under the head, bascinet on the stones, ravens (packs 01, 02)"},
        {"id": "standing_stone", "pos": [121, 106], "kind": "standing_stone", "block": 0.5,
         "note": "standing stone by the road beyond the cairn (pack 01)"},
        {"id": "road_cairn_2", "pos": [106, 121], "kind": "road_cairn", "block": 0.9,
         "note": "road cairn up the valley (pack 01)"},
        {"id": "erratic_field", "pos": [162, 106], "kind": "erratics",
         "note": "glacial erratics strewn on the bog, the Puca's 20 m lane between them (pack 01, bestiary)"},
        {"id": "moraine_neck", "pos": [98, 148], "kind": "moraine",
         "note": "the road squeezes between two moraine banks at the foot of the col"},
        {"id": "kern_camp", "pos": [58, 176], "kind": "kern_camp", "block": 0.8,
         "note": "a Cairn Kern's fire under the birches, the stones they throw heaped beside it"},
        {"id": "frost_stone", "pos": [36, 224], "kind": "frost_stone", "block": 0.7,
         "note": "the summit's frozen standing stone, the Cailleach's Daughter's storm centre (bestiary)"},
        {"id": "peat_hags", "pos": [126, 201], "kind": "peat_hags",
         "note": "the col's maze of black-faced peat hags 1.2 m high with snow lanes between (cold-beacon pack 01)"},
        {"id": "road_cairn_3", "pos": [132, 214], "kind": "road_cairn", "block": 0.9,
         "note": "road cairn on the col"},
        {"id": "beacon_tower", "pos": [160, 244], "kind": "beacon_tower", "block": 3.3,
         "note": "the court's beacon tower: squat drystone, battered foot, cold iron cresset, black pennon, a parapet gap with its stones in the drift (cold-beacon pack 01, Moyry Castle)"},
        {"id": "fuel_crib", "pos": [153, 243], "kind": "fuel_crib", "block": 1.1,
         "note": "a crib of split bog-deal stacked for the beacon and never lit (cold-beacon pack 01)"},
        {"id": "watch_hut", "pos": [184, 236.5], "kind": "watch_hut", "block": 3.0,
         "note": "the court's roofless watch hut, charred ridge beam, two hostile-green eyes in the door (cold-beacon pack 01)"},
        {"id": "toll_wall", "pos": [140, 257.5], "kind": "toll_wall",
         "note": "the toll wall across the Gap; the broken gate lies thrown down on the road (cold-beacon pack 01)"},
        {"id": "dead_pony", "pos": [130, 284], "kind": "dead_pony", "block": 1.0,
         "note": "a dead pony by the road where the wolves had it, its turf spilled on the snow (cold-beacon pack 02)"},
        {"id": "road_cairn_4", "pos": [147, 296], "kind": "road_cairn", "block": 0.9,
         "note": "the first road cairn of the way down to Barrowdeep (cold-beacon pack 02)"},
    ],
    "tall_grass": [
        [86, 116, 6], [118, 132, 5], [78, 160, 6], [108, 207, 4], [150, 194, 4],
        [124, 197, 3], [176, 101, 4], [72, 178, 5], [128, 276, 5],
    ],
    "hags": HAGS,
    "erratics": ERRATICS,
    "lights": [
        {"pos": [94.6, 99.1], "height": 0.8, "color": [1.0, 0.5, 0.22], "energy": 2.6, "range": 11,
         "why": "peat fire in the booley hut's door"},
        {"pos": [106, 94.6], "height": 1.6, "color": [1.0, 0.6, 0.3], "energy": 1.6, "range": 7,
         "why": "waypoint ember (PLACEHOLDER)"},
        {"pos": [58, 176], "height": 0.6, "color": [1.0, 0.5, 0.2], "energy": 2.4, "range": 12,
         "why": "the kern camp's fire"},
        {"pos": [137.2, 257.4], "height": 2.3, "color": [1.0, 0.55, 0.25], "energy": 1.4, "range": 8,
         "why": "a guttering lantern on the toll gate post"},
        {"pos": [36, 224], "height": 1.6, "color": [0.62, 0.76, 1.0], "energy": 1.8, "range": 10,
         "why": "frost light in the summit's frozen stone"},
    ],
    "obstacles": hag_circles() + ERRATICS,
    "plan_blocked_rgb": [62, 58, 52],
    "plan_legend": [
        [[118, 104, 72], "walkable moor, road and snow lanes"],
        [[62, 58, 52], "granite shoulders, moraine and heather banks (blocked)"],
        [[26, 22, 20], "peat pools (blocked)"],
    ],
    "preview_shots": [
        ["entrance", 119, 10], ["road_foot", 116, 30], ["turf_cutting", 74, 66],
        ["road_kerns", 108, 76], ["booley_green_waypoint", 104, 96],
        ["erratic_field", 160, 106], ["moraine_neck", 98, 146], ["birch_grove", 66, 170],
        ["goat_path", 50, 194], ["summit_shoulder", 40, 218], ["col_hags_west", 112, 196],
        ["col_hags_east", 138, 202], ["beacon_knoll", 150, 234], ["watch_hut", 172, 235],
        ["toll_gate", 140, 262], ["north_lip_exit", 137, 290],
    ],
}

with open(OUT, "w") as f:
    json.dump(z, f, indent=1)
    f.write("\n")
print("wrote", OUT, "packs", len(z["packs"]), "obstacles", len(z["obstacles"]))
