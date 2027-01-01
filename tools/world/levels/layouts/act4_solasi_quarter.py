#!/usr/bin/env python3
"""Hand layout of the Solasi quarter (Act 4, the zone after the Hospice).

Run from the repo root: python3 tools/world/levels/layouts/act4_solasi_quarter.py
It writes data/world/levels/act4/solasi_quarter.json. Edit the numbers here, not
in the JSON, then redraw the plan and rebuild the scene (docs/world/levels/README.md).
Plan metres: x east, y north. Path points are [x, y, height, width].
"""
import json
import sys

OUT = "data/world/levels/act4/solasi_quarter.json"
LEAT_X = 118.0
COLD = [0.6, 0.74, 1.0]
FIRE = [1.0, 0.45, 0.18]


def leat(name, y0, y1):
    n = max(1, round((y1 - y0) / 2.6))
    ys = [y0 + (y1 - y0) * k / n for k in range(n + 1)]
    return {"name": name, "circles": [[LEAT_X, round(y, 2), 2.6] for y in ys]}


def pack(pid, x, y, roster, count, tier="normal", radius=3.0):
    return {"id": pid, "pos": [x, y], "roster": roster, "count": count, "tier": tier, "radius": radius}


def path(name, main, *points):
    return {"name": name, "main": main, "points": [list(p) for p in points]}


def clearing(name, x, y, rx, ry, h):
    return {"name": name, "center": [x, y], "radii": [rx, ry], "height": h}


def mark(lid, x, y, kind, note, **more):
    return {"id": lid, "pos": [x, y], "kind": kind, "note": note, **more}


def light(x, y, h, color, energy, reach, why):
    return {"pos": [x, y], "height": h, "color": color, "energy": energy, "range": reach, "why": why}


# Copper stills: two rows that split the yard into three lanes, all cover.
STILLS = [[130.0, 79.0], [136.5, 80.0], [143.0, 78.5], [131.0, 69.0], [137.5, 68.0], [143.5, 69.5]]
# Low glassblowers' gear on the yard floor: marver benches and a rack.
BENCHES = [[67.0, 77.0, 20.0], [77.0, 72.0, -25.0], [80.0, 80.0, 70.0]]
# Dead physic beds in the close, low cover.
BEDS = [[82.0, 211.0, 15.0], [73.5, 208.6, -20.0]]
# Dead emberlight lamps along the streets: [x, y, 1 if a cold spark still lives in it, or 2 if
# it does and the setts before it are dry: its image lay in the middle of a fight like a hole].
LAMPS = [
    [34.0, 33.7, 2], [45.2, 39.0, 1], [43.8, 50.5, 1], [54.6, 53.0, 0], [54.0, 65.0, 1],
    [94.0, 82.6, 0], [103.0, 73.2, 1], [109.0, 78.6, 1],
    [125.6, 82.0, 1], [150.6, 78.4, 1], [150.6, 91.0, 1], [161.8, 100.6, 1],
    [146.0, 108.5, 1], [170.0, 108.5, 1], [148.0, 121.5, 1],
    [133.0, 131.0, 1], [139.6, 138.5, 1], [133.6, 150.0, 1],
    [173.8, 131.5, 0], [182.8, 137.5, 0], [172.4, 153.6, 1],
    [141.6, 158.5, 1], [172.6, 172.5, 1], [138.6, 178.0, 0], [128.0, 172.6, 1], [108.0, 183.4, 1],
    [82.0, 168.0, 1], [85.4, 190.6, 2], [93.0, 191.0, 2], [80.0, 196.0, 1], [87.6, 204.0, 1],
    [66.6, 207.0, 0], [72.0, 223.5, 1], [68.6, 220.7, 1], [90.4, 224.4, 1], [104.0, 223.6, 0], [127.0, 222.2, 1], [109.6, 250.4, 1], [118.0, 247.0, 1],
    # Relit where the hero was lost between two fights, each up the street from him.
    [151.6, 105.0, 1], [153.7, 95.3, 1], [96.5, 230.4, 1], [103.8, 237.2, 1], [110.4, 244.6, 1],
    # And where the run over the whole way went dark under him (way_ground.gd).
    [48.5, 56.5, 2], [61.5, 71.0, 2],
]

PACKS = [
    pack("p01_lamp_row_hounds", 47, 49, "ash_hound", 4, radius=2.5),
    pack("p02_lamp_row_top", 57, 64, "ash_wretch", 5),
    pack("p03_glassblowers_yard", 72, 74, "glass_alchemist+ash_wretch", 7, "rare", 4.5),
    pack("p04_kiln_lane_rats", 97, 78, "gutter_rats", 6, "ambusher", 2.5),
    pack("p05_leat_bridge", 124, 73.5, "ash_wretch", 4, radius=1.8),
    pack("p06_still_yard", 137, 74, "glass_alchemist", 4, radius=3.0),
    pack("p07_still_yard_back", 147, 77, "ash_wretch", 4, radius=2.0),
    pack("p08_retort_row", 156, 95, "ash_wretch+ash_hound", 5, radius=2.5),
    pack("p09_mercury_lane", 136, 131, "gutter_rats", 5, "ambusher", 2.0),
    pack("p10_mercury_lane_top", 138, 148, "glass_alchemist+ash_wretch", 4, radius=2.2),
    pack("p11_chandlers_stair", 178, 132, "ash_wretch", 5, radius=2.2),
    pack("p12_chandlers_stair_top", 175, 151, "ash_hound", 4, radius=2.2),
    pack("p13_lens_court", 157, 166, "shardbound+ash_wretch", 6, "elite", 5.0),
    pack("p14_lens_moths", 148, 172, "lantern_moths", 5, "neutral", 2.5),
    pack("p15_scholars_walk", 132, 176, "ash_wretch", 5, radius=2.5),
    pack("p16_scholars_bridge", 111, 178, "bean_si+ash_wretch", 5, radius=2.5),
    pack("p17_college_garth", 92, 178, "queens_lanternguard+ash_wretch", 6, "elite", 4.5),
    pack("p18_bindery_lane", 84, 197, "gutter_rats", 5, "ambusher", 2.2),
    pack("p19_physic_close", 77, 213, "glass_alchemist+ash_wretch", 6, radius=3.5),
    pack("p20_quadrant_lane", 97, 224, "ash_hound", 4, radius=2.2),
    pack("p21_star_yard", 119, 230, "shardbound+glass_alchemist", 5, "rare", 4.0),
    pack("p22_queens_stair", 113, 247, "queens_lanternguard+ash_wretch", 4, radius=2.0),
]

LANDMARKS = [
    mark("dusk_postern", 38, 20, "postern", "the Dusk Gate's far side, the way back to the Hospice"),
    mark("glass_furnace", 62, 86, "glass_furnace",
         "beehive glass furnace that has burned for 300 years with nobody feeding it: the quarter's red heart"),
    mark("lehr", 82, 90.5, "lehr", "the long annealing oven, cold, with trays of finished lamps still in it"),
    mark("batch_store", 91, 72, "splinters", "star-glass come up through the spilled batch, moths at it"),
    mark("leat_bridge", LEAT_X, 73.5, "leat_bridge", "hump of dressed stone over the leat, 3.4 m between parapets"),
    mark("still_house", 131, 91, "still_house", "open-fronted still-house along the yard's north side, two hearths alight"),
    mark("armillary", 154.5, 117, "armillary", "bronze armillary sphere on a stepped plinth; its rings stopped the day the star cracked",
         block=2.3),
    mark("mercury_works", 128.5, 143, "retort_wall", "wall of clay retorts in a furnace bank, burned out"),
    mark("great_lens", 153, 182, "great_lens",
         "the Binding Lens: the eight-metre lens Queen Iseult's alchemists turned on the star, cracked across in its yoke"),
    mark("binding_floor", 157, 166, "binding_floor",
         "bronze meridian lines let into the court, all running to the lens: the truth of the fall drawn on the ground"),
    mark("leat_wheel", LEAT_X, 91, "leat_wheel", "broken undershot wheel that drove the still-house bellows"),
    mark("scholars_bridge", LEAT_X, 178, "leat_bridge", "second bridge over the leat"),
    mark("college", 74, 178, "college", "the Solasi college: tall traceried windows, embers behind them, the library still burning"),
    mark("book_pyre", 95, 183, "book_pyre", "books and star charts heaped up and burned in the garth", block=1.7),
    mark("physic_well", 73, 216, "well", "the close's windlass well", block=1.5),
    mark("physic_beds", 77, 214, "dead_beds", "raised physic beds, everything in them grey and dead"),
    mark("mural_quadrant", 98, 230.6, "mural_quadrant",
         "wall-high bronze quadrant the lane is named for; it still points at where the star was"),
    mark("star_dial", 117, 231, "star_dial", "bronze star let into the yard's setts, the sighting mark for the tower"),
    mark("star_tower", 136, 250, "star_tower", "round star tower, its sighting ring bent, star-glass grown out through the top"),
    mark("physic_splinters", 72, 220, "splinters", "star-glass come up through the physic beds, the only light in the close"),
    mark("tower_splinters", 126, 236, "splinters", "splinters round the tower's foot, lantern moths"),
    mark("queens_stair", 108, 263, "queens_stair", "the Queen's stair up to the palace, two dead lamp-pillars and her banners"),
]

LIGHTS = [
    light(62, 86, 1.6, FIRE, 5.2, 19, "glass furnace mouth"),
    light(127, 88, 0.6, FIRE, 2.6, 11, "still hearth west"),
    light(136, 88, 0.6, FIRE, 2.6, 11, "still hearth east"),
    # Up the screen from the fight: down-screen of it, the mobs stood orange on orange.
    light(172.5, 141.5, 2.5, FIRE, 2.4, 15, "house fire, Chandlers' Stair"),
    light(130, 121, 2.5, FIRE, 2.2, 15, "house fire, Mercury Lane"),
    light(80, 178, 2.6, FIRE, 4.2, 18, "college library, embers in the windows"),
    light(95, 183, 0.6, FIRE, 1.6, 12, "book pyre embers"),
    light(153, 182, 5.0, COLD, 5.4, 26, "star-light caught in the Binding Lens"),
    light(154.5, 117, 2.9, COLD, 2.4, 10, "star-glass in the armillary's heart"),
    light(136, 250, 15.0, COLD, 2.6, 26, "star-glass at the star tower's head"),
    light(73.5, 218, 2.4, COLD, 3.0, 13, "star-glass in the physic beds"),
    light(108, 263, 2.6, COLD, 3.4, 13, "cold light through the Queen's arch"),
    light(36.2, 27.5, 2.1, [1.0, 0.6, 0.28], 2.2, 9, "watch lantern by the postern"),
    light(80, 80, 1.5, COLD, 1.5, 10, "caught spark left burning on a glassblower's bench"),
    light(163, 112.4, 1.6, [1.0, 0.6, 0.3], 1.4, 7, "waypoint ember (PLACEHOLDER)"),
]

ZONE = {
    "_doc": "The Solasi quarter (Act 4, zone 3): the alchemists' streets past the Hospice, one way through "
            "(README 'One way through'). Generated by tools/world/levels/layouts/act4_solasi_quarter.py: edit that, "
            "not this. docs/world/levels/act4/solasi_quarter/plan.md explains every feature.",
    "id": "act4_solasi_quarter",
    "display_name": "The Solasi Quarter",
    "act": 4,
    "bounds": [0, 0, 215, 295],
    "cell": 1.0,
    "seed": 4311,
    "climate": "res://data/climate/ruined_city.tres",
    "dresser": "res://tools/world/levels/dress_solasi.gd",
    "bank": {"rise": 0.4, "max": 1.0},
    "paths": [
        path("lamp_row", True, (38, 24, 1.0, 6), (40, 34, 1.0, 7), (47, 49, 1.1, 7), (58, 63, 1.3, 7), (65, 72, 1.4, 7)),
        path("kiln_lane", True, (84, 80, 1.5, 6), (98, 78, 1.5, 6), (111, 74, 1.5, 5)),
        path("leat_bridge", True, (111, 74, 1.5, 3.4), (124, 73.5, 1.5, 3.4)),
        path("retort_row", True, (146, 81, 1.6, 6), (155, 92, 1.8, 6), (158, 105, 2.0, 6)),
        path("mercury_lane", True, (148, 120, 2.1, 5), (137, 128, 2.2, 5), (136, 142, 2.4, 5), (144, 157, 2.6, 5)),
        path("chandlers_stair", False, (168, 121, 2.1, 5.5), (178, 130, 2.3, 5.5), (179, 144, 2.5, 5.5),
             (169, 157, 2.6, 5.5)),
        path("scholars_walk", True, (143, 172, 2.6, 7), (130, 177, 2.6, 7), (123, 178, 2.6, 5)),
        path("scholars_bridge", True, (123, 178, 2.6, 3.6), (113, 178, 2.6, 3.6), (106, 178, 2.6, 6)),
        path("bindery_lane", True, (86, 187, 2.7, 6), (84, 198, 2.8, 5.5), (80, 207, 2.9, 6)),
        path("quadrant_lane", True, (86, 218, 3.0, 6), (97, 224, 3.1, 5.5), (107, 228, 3.2, 6)),
        path("queens_stair", True, (119, 238, 3.3, 6), (113, 249, 3.5, 5), (108, 260, 3.7, 4.2)),
    ],
    "clearings": [
        clearing("dusk_foot", 39, 29, 8, 6, 1.0),
        clearing("glassblowers_yard", 72, 76, 15, 11, 1.4),
        clearing("still_yard", 137, 75, 14, 11, 1.5),
        clearing("armillary_court", 158, 114, 13, 11, 2.1),
        clearing("lens_court", 156, 165.5, 14.3, 11.3, 2.6),
        clearing("college_garth", 93, 178, 14, 12, 2.6),
        clearing("physic_close", 77, 214, 11, 9, 2.95),
        clearing("star_yard", 117, 231, 12.5, 9.5, 3.2),
    ],
    "pools": [leat("leat_south", 20, 69), leat("leat_stills", 78.4, 108), leat("leat_mid", 111, 141),
              leat("leat_scholars", 144, 173.4), leat("leat_head", 182.6, 204)],
    "togher": [],
    "markers": {"entrance": [38, 25], "player_spawn": [39, 31], "waypoint": [163, 109], "exit": [108, 258],
                "exit_next_zone": "act4_queens_rath"},
    "chokepoints": [
        {"pos": [118, 73.5], "label": "leat bridge 3.4 m"},
        {"pos": [118, 178], "label": "scholars' bridge 3.6 m"},
        {"pos": [108, 258], "label": "Queen's stair 4.2 m"},
    ],
    "packs": PACKS,
    "landmarks": LANDMARKS,
    "lights": LIGHTS,
    "keep_off": [[165.7, 157.0, 0.1]],
    "obstacles": [[x, y, 1.35] for x, y in STILLS] + [[x, y, 0.95] for x, y, _ in BENCHES] + [[x, y, 1.25] for x, y, _ in BEDS],
    "city": {
        # How pale the paving is worn: along the way, in a fight, and in the fights where
        # that much would read as snow (mob_contrast.gd --hero measures it).
        # Where the feet go, corner to corner: worn pale even hard by a wall.
        "walked": [
            [[39.0, 31.0], [49.5, 47.8], [62.0, 63.8], [64.5, 66.5], [75.5, 73.2], [88.8, 77.0], [112.8, 75.0], [121.2, 75.0],
             [141.8, 76.3], [145.0, 77.2], [153.5, 95.8], [155.0, 102.2], [153.9, 104.9], [146.0, 119.2], [139.0, 129.5], [138.0, 141.8],
             [144.0, 160.8], [142.5, 168.5], [138.1, 171.0], [127.2, 175.0], [106.2, 180.5], [88.2, 189.0], [83.5, 204.5], [83.5, 207.2],
             [87.8, 216.0], [103.8, 229.0], [113.8, 239.5], [111.6, 248.8], [108.0, 258.0]],
            # The other arm of the fork.
            [[159.0, 118.5], [168.0, 121.8], [176.8, 130.2], [177.6, 143.6], [168.4, 156.0], [159.0, 162.0]],
        ],
        "pale_spots": [[156, 95, 5.0, 1.5, 0.5], [61.9, 63.7, 5.0, 2.2, 1.0], [154.1, 98.0, 5.0, 2.5, 1.2], [152.7, 107.2, 5.0, 2.0, 1.1], [138.5, 143.2, 5.0, 1.5, 0.5], [141.7, 152.7, 5.0, 2.0, 1.1], [143.7, 162.3, 5.0, 2.0, 1.1], [100.5, 226.4, 5.0, 2.0, 1.1], [107.8, 233.2, 5.0, 2.0, 0.75], [114.5, 240.5, 5.0, 2.0, 1.1], [55.7, 55.8, 5.0, 1.5, 0.5], [86.6, 193.9, 5.0, 2.0, 1.1], [84.0, 197.0, 5.0, 2.0, 1.1], [178.0, 132.0, 5.0, 2.0, 1.1], [39, 31.6, 5.5, 2, 1.1], [69.8, 69.9, 5, 2, 1.1], [78.6, 74.6, 5.5, 2.6, 1.7], [98.1, 76.2, 5, 2.4, 1.5], [88.2, 77.2, 5, 2, 1.1], [118.1, 75.0, 5, 3.0, 1.6], [120.6, 176.9, 5, 2.2, 1.1], [86.2, 213, 5.5, 3, 1.3], [92.6, 187.2, 5, 2.8, 1.8], [90.8, 189.0, 4.5, 1.6, 1.0, 1.0], [147.8, 116, 5, 2, 1.1], [139.2, 171, 5, 2, 1.1], [113.8, 241.4, 4.5, 1.0, 1.1, 2.0], [107.2, 259, 4.5, 1.0, 1.1, 2.0], [86, 194.6, 4.5, 1.0, 1.1, 1.6], [91.2, 178.8, 4.5, 1.0, 1.1]]
        # Between those: every dark metre the run over the whole way found (way_ground.gd).
        + [[41.6, 35.2, 4.5, 2.2, 1.15], [43.8, 38.6, 4.5, 2.2, 0.95], [45.9, 42, 4.5, 2.2, 0.95], [49.6, 47.9, 4.5, 2.2, 0.95], [52, 51.1, 4.5, 2.2, 1.15], [54.5, 54.2, 4.5, 2.2, 1.15], [64.6, 66.6, 4.5, 2.2, 1.15], [93.2, 76.6, 4.5, 2.4, 1.3], [114.1, 75, 4.5, 2.2, 1.15], [122.1, 75.1, 4.5, 2.2, 1.15], [136, 76, 4.5, 2.2, 0.95], [140, 76.2, 4.5, 2.4, 1.3], [144, 76.5, 4.5, 2.4, 1.3], [142.9, 166.2, 4.5, 2.2, 1.15], [135.8, 171.9, 4.5, 2.2, 0.95], [116.8, 177.9, 4.5, 2.2, 1.15], [112.9, 178.8, 4.5, 2.2, 1.15], [103.5, 181.8, 4.5, 2.2, 0.95], [83.6, 207.4, 4.5, 2.4, 1.3], [88.1, 216.3, 4.5, 2.2, 0.95], [103.6, 228.9, 4.5, 2.2, 1.15], [111.2, 236.8, 4.5, 2.2, 0.95]],
        "trodden": {
            "way": 1.0,
            "fights": 1.0,
            "p02_lamp_row_top": 2.0,
            "p15_scholars_walk": 0.6,
            "p17_college_garth": 1.1,
            "p18_bindery_lane": 0.7,
            "p19_physic_close": 1.9,
        },
        # Pale ash under the fights that stood dark on dark (dress_city.ash_at).
        "ash_fall": {
            "p02_lamp_row_top": 1.0,
            "p03_glassblowers_yard": 0.9,
            "p08_retort_row": 0.6,
            "p05_leat_bridge": 0.6,
            "p06_still_yard": 0.8,
            "p07_still_yard_back": 0.9,
            "p16_scholars_bridge": 0.7,
            "p17_college_garth": 0.7,
            "p21_star_yard": 1.0,
            "p19_physic_close": 0.8,
        },
        "own_seeds": True,
        "kennels": ["lamp_row", "kiln_lane", "retort_row", "mercury_lane", "bindery_lane", "quadrant_lane"],
        "town": [1, 1, 214, 294],
        "walls": [
            {"name": "dusk_wall_w", "points": [[4, 17], [33, 17]], "height": 7.0, "thickness": 2.0},
            {"name": "dusk_wall_e", "points": [[43, 17], [96, 17]], "height": 7.0, "thickness": 2.0},
            {"name": "rath_wall_w", "points": [[4, 265], [102, 265]], "height": 10.0, "thickness": 2.8},
            {"name": "rath_wall_e", "points": [[114, 265], [210, 265]], "height": 10.0, "thickness": 2.8},
        ],
        "towers": [[70, 266], [152, 266], [190, 266]],
        "street_fires": [[60.5, 54.5, 0.9], [88.5, 87.0, 0.9], [150.5, 66.5, 1.0], [166.0, 90.0, 1.1],
                         [141.6, 132.5, 0.9], [183.6, 147.0, 1.0], [174.5, 178.5, 1.0], [134.5, 183.0, 1.0],
                         [92.0, 200.0, 1.0], [66.0, 222.0, 0.9], [103.5, 217.5, 0.9], [104.0, 251.0, 0.9]],
        "keep_clear": [[38, 19, 7], [62, 87, 7], [82, 92, 7], [131, 94, 9], [128, 143, 4.5], [154, 185, 9],
                       [70, 172, 9], [70, 184, 9], [136, 250, 7], [98, 231, 5], [108, 265, 8],
                       # A tall house here laid its dusk shadow over the way at 50 m.
                       [52.5, 69, 4.5]],
        "swept": [[111, 178, 4.5], [153.5, 98, 3]],
        # Cleared behind the hero, where a block or a beam stood against his back.
        "cleared": [[96.8, 77.6, 2.6], [37.6, 33.4, 3.0], [91.2, 189.0, 3.0], [85.2, 195.4, 2.6], [113.2, 242.2, 3.0], [106.6, 259.2, 2.4], [152.6, 99.6, 2.4]],
        "paved_paths": [],
    },
    "solasi": {"stills": STILLS, "benches": BENCHES, "beds": BEDS, "lamps": LAMPS, "leat_x": LEAT_X},
    "plan_px": 5,
    "plan_blocked_rgb": [46, 40, 38],
    "plan_legend": [
        [[126, 110, 84], "walkable ground (streets, yards, courts)"],
        [[46, 40, 38], "house plots and workshops (blocked)"],
        [[20, 26, 40], "the leat, a walled stream (blocked)"],
        [[150, 146, 140], "rath walls and towers"],
    ],
    "preview_shots": [
        ["entrance", 40, 33], ["lamp_row", 49, 53], ["glassblowers_yard", 69, 80], ["kiln_lane", 97, 78],
        ["leat_bridge", 118, 73.5], ["still_yard", 137, 75], ["retort_row", 155, 92], ["armillary_court", 158, 113],
        ["mercury_lane", 136, 138], ["chandlers_stair", 178, 135], ["lens_court", 147, 173],
        ["scholars_walk", 131, 176], ["scholars_bridge", 116, 178], ["college_garth", 85, 180],
        ["bindery_lane", 84, 199], ["physic_close", 78, 212], ["quadrant_lane", 97, 224],
        ["star_yard", 119, 231], ["queens_stair", 108, 257],
    ],
}


def main():
    text = json.dumps(ZONE, indent=1)
    # One entry per line reads better in a diff than one number per line.
    lines = ["{"]
    items = list(ZONE.items())
    for i, (key, value) in enumerate(items):
        comma = "," if i < len(items) - 1 else ""
        if isinstance(value, list) and value and isinstance(value[0], (dict, list)):
            lines.append(f' {json.dumps(key)}: [')
            lines += [f"  {json.dumps(v)}{',' if j < len(value) - 1 else ''}" for j, v in enumerate(value)]
            lines.append(f" ]{comma}")
        else:
            lines.append(f" {json.dumps(key)}: {json.dumps(value)}{comma}")
    lines.append("}")
    assert json.loads("\n".join(lines)) == json.loads(text)
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
