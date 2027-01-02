#!/usr/bin/env python3
"""Writes data/world/levels/act3/thorn_abbey.json (World & Levels tool, not shipped).

The Thorn Abbess's abbey is hand-laid here: every wall, tomb, pack and light is a
placed number. A script only so the comments stay beside the numbers and every
solid thing also becomes a navmesh hole ("obstacles") without being typed twice.
Run it, then zone_plan.py and build_zone.gd (docs/world/levels/README.md).

References: the concept view docs/art/inspiration/2026-12-26-act3-thorn-abbey, the
Kilfarrow pack (the abbey seen from the town), Irish friary and Cistercian plans
(church, cloister on its north side, warming house, physic garden, stew ponds),
the round towers of Irish monasteries, and the Act 3 bestiary (PR 50).

The fixed camera looks north-west and shows only the south and east faces of a
wall. So the way runs north and west: doors stand in south faces, and any wall
the hero can walk behind is built in the stone that opens before the hero.
"""

import json
import math
import sys

# Three places laid out in files of their own: what stands there, and the holes it leaves.
import abbey_almonry
import abbey_briar_way
import abbey_ponds

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/world/levels/act3/thorn_abbey.json"

# Walls: id, x0, y0, x1, y1, height, style, openings. Styles: "ruin" (a broken
# top), "whole" (a coped top), "slate" (whole, with a strip of roof left on it).
# Openings: [metres from the first end, half width, sill, head, kind], where kind
# is a kilfarrow_buildings.gd opening or "arch" (a way through).
WALLS = [
    # The precinct wall beside the alms gate, and round the court.
    ("precinct_w", 118, 13, 156.4, 13, 4.2, "whole", []),
    ("precinct_e", 163.6, 13, 186, 13, 4.2, "whole", []),
    # The lych gate's wall parts the court from the graves.
    ("lych_n", 133.6, 58.8, 128, 70, 2.2, "ruin", []),
    ("lych_s", 134.8, 53.0, 138, 40, 2.0, "ruin", []),
    # The church. The door is in the west end of the south wall.
    ("nave_south", 93, 93.4, 137, 93.4, 6.4, "ruin", [
        [1.8, 1.6, 0.0, 3.5, "arch"], [9, 0.8, 2.6, 5.0, "violet"], [15.5, 0.8, 2.6, 5.0, "violet"],
        [22, 0.8, 2.6, 5.0, "violet"], [28.5, 0.8, 2.6, 5.0, "violet"], [36, 1.5, 2.2, 5.4, "violet"]]),
    ("nave_west", 93, 107, 93, 93.4, 7.0, "ruin", [[6.8, 1.7, 2.4, 6.0, "violet"]]),
    ("nave_north", 93, 106.7, 126, 106.7, 6.6, "ruin", [
        [5, 0.75, 2.8, 5.2, "violet"], [11, 0.75, 2.8, 5.2, "dark"], [17, 0.75, 2.8, 5.2, "violet"],
        [23, 0.75, 2.8, 5.2, "violet"], [29, 0.75, 2.8, 5.2, "dark"]]),
    ("chancel_east", 137, 93.4, 137, 106.7, 6.4, "ruin", []),
    ("chancel_north", 134.4, 106.7, 137, 106.7, 5.6, "ruin", []),
    ("transept_west", 125.8, 110, 125.8, 106.7, 5.4, "ruin", []),
    ("transept_east", 134.4, 106.7, 134.4, 110, 5.0, "ruin", []),
    ("transept_north", 125.8, 110, 134.4, 110, 5.2, "ruin", [[3.9, 2.1, 0.0, 3.3, "arch"]]),
    # The cloister's outer walls: chapter house to the west, dormitory stair to the north.
    ("cloister_west", 97.8, 138.4, 97.8, 112, 5.2, "slate", [
        [8, 1.0, 0.0, 2.6, "dark"], [13, 1.3, 0.0, 3.0, "violet"], [18, 1.0, 0.0, 2.6, "dark"]]),
    ("cloister_north", 106.4, 146.2, 134.2, 146.2, 5.0, "slate", [
        [5, 0.6, 1.8, 3.4, "dark"], [11, 0.9, 0.0, 2.4, "door"], [17, 0.6, 1.8, 3.4, "violet"], [23, 0.6, 1.8, 3.4, "dark"]]),
    ("cloister_east", 134.2, 112, 134.2, 146.2, 4.4, "ruin", []),
    # The warming house. The way in is at its south-east corner, the way out north-east.
    ("warm_south", 72.5, 145.8, 92.6, 145.8, 4.0, "ruin", [[6, 0.5, 1.8, 3.0, "loop"]]),
    ("warm_west", 72.5, 166.4, 72.5, 145.8, 5.0, "slate", [[7, 0.6, 1.8, 3.4, "dark"], [14, 0.6, 1.8, 3.4, "dark"]]),
    ("warm_north", 72.5, 166.4, 87.4, 166.4, 5.2, "slate", [[13, 0.6, 1.8, 3.4, "lit"]]),
    ("warm_east", 97.6, 150.6, 97.6, 160.4, 3.6, "ruin", []),
    # The physic garden's north and west walls.
    ("garden_north", 106, 189.6, 137, 189.6, 3.2, "whole", []),
    ("garden_west", 101.4, 189.6, 101.4, 177.4, 2.8, "ruin", []),
    # The north precinct wall behind the round tower, and the postern.
    ("postern_e", 63.9, 262, 84, 262, 4.0, "whole", []),
    ("postern_w", 42, 262, 58.1, 262, 4.0, "whole", []),
]

# The cloister arcade round the garth: [x0, y0, x1, y1, first broken bay or -1].
ARCADES = [
    [106, 120, 126, 120, 6], [126, 120, 126, 138, 2], [126, 138, 106, 138, 4], [106, 138, 106, 120, -1],
]

# Nave piers: [x, y, height left standing, does an arch spring east from it].
PIERS = [
    [100.5, 103.1, 5.4, True], [105.7, 103.1, 5.4, True], [110.9, 103.1, 5.4, False], [116.1, 103.1, 2.3, False],
    [121.3, 103.1, 1.4, False], [126.2, 103.0, 4.6, False],
]

NONE, SMALL, ONE = [], [[0, 0, 0.5]], [[0, 0, 0.9]]
LONG = [[-0.8, 0, 0.7], [0, 0, 0.7], [0.8, 0, 0.7]]
# Props: kind, x, y, yaw (degrees anticlockwise, 0 = along x), size, holes [dx, dy, r].
PROPS = [
    # --- the alms court: the poor came for bread and were never let leave.
    ("alms_table", 166.5, 40, 80, 0, [[0, -1.2, 0.8], [0, 0, 0.8], [0, 1.2, 0.8]]),
    ("alms_bowls", 163.4, 36.4, 0, 0, NONE), ("alms_bowls", 160.6, 44.8, 60, 0, NONE),
    ("dead_heap", 149.2, 34.4, 20, 0, ONE), ("dead_heap", 163.6, 49.6, 100, 0, ONE),
    ("broken_cart", 146.4, 49.4, 24, 0, [[-0.8, 0, 1.1], [0.8, 0, 1.1]]),
    ("well", 155.4, 45.0, 0, 0, [[0, 0, 1.5]]),
    ("cold_brazier", 163.0, 29.6, 0, 0, SMALL), ("lantern_post", 163.6, 26.2, 180, 0, SMALL),
    ("sacks", 165.2, 44.6, 0, 0, SMALL), ("bench", 150.8, 52.0, 0, 0, [[-0.5, 0, 0.45], [0.5, 0, 0.45]]),
    ("straw", 158, 38, 0, 2.2, NONE), ("straw", 150.5, 42, 0, 1.8, NONE),
    ("handcart", 168.8, 46.8, 70, 0, ONE), ("fallen_merlon", 140.6, 37.4, 0, 0, ONE),
    ("candle_stand", 134.6, 60.0, 0, 0, SMALL), ("lych_gate", 134, 56, 111, 3.6, NONE),
    # --- the monks' graves: crosses and table tombs break the ground into lanes.
    ("high_cross", 104.2, 68.6, 6, 0, [[0, 0, 1.1]]), ("high_cross", 88.6, 74.8, -14, 0, [[0, 0, 0.9]]),
    ("table_tomb", 113.4, 72.6, 4, 0, LONG), ("table_tomb", 98.6, 62.6, -8, 0, LONG),
    ("table_tomb", 94.0, 69.4, 12, 0, LONG), ("table_tomb", 109.6, 61.0, 2, 0, LONG),
    ("open_grave", 118.6, 67.0, 5, 0, [[-0.7, 0, 0.9], [0.7, 0, 0.9]]),
    ("open_grave", 101.0, 75.6, -6, 0, [[-0.7, 0, 0.9], [0.7, 0, 0.9]]),
    ("lantern_post", 121.4, 62.6, 200, 0, SMALL), ("candle_stand", 91.2, 86.6, 0, 0, SMALL),
    ("candle_stand", 98.8, 88.2, 0, 0, SMALL), ("dead_heap", 99.6, 84.0, 40, 0, ONE),
    # --- the church.
    ("ledger_slabs", 104, 98.0, 0, 9.0, NONE), ("ledger_slabs", 118, 98.4, 0, 8.0, NONE),
    ("roof_fall", 112.4, 97.4, 28, 0, [[-1.6, -0.8, 0.7], [-0.5, -0.3, 0.8], [0.7, 0.3, 0.8], [1.7, 0.8, 0.7]]),
    ("roof_fall", 123.2, 100.4, -34, 0, [[-1.2, 0.8, 0.7], [0, 0, 0.8], [1.2, -0.8, 0.7]]),
    ("choir_stalls", 131.4, 95.4, 0, 0, [[-2, 0, 0.7], [-1, 0, 0.7], [0, 0, 0.7], [1, 0, 0.7], [2, 0, 0.7]]),
    ("lectern", 126.8, 96.4, 200, 0, SMALL), ("high_altar", 134.4, 100, 90, 0, [[0, -1.0, 0.8], [0, 0, 0.8], [0, 1.0, 0.8]]),
    ("candle_stand", 133.6, 103.4, 0, 0, SMALL), ("candle_stand", 101.4, 95.6, 0, 0, SMALL),
    ("candle_stand", 113.6, 105.2, 0, 0, SMALL), ("dead_heap", 107.4, 95.6, 0, 0, ONE),
    # --- the cloister.
    ("lavabo", 131.9, 127.4, 0, 0, ONE), ("candle_stand", 99.4, 126.6, 0, 0, SMALL),
    ("candle_stand", 122.6, 113.4, 0, 0, SMALL), ("candle_stand", 113.4, 144.6, 0, 0, SMALL),
    ("bench", 99.2, 118.0, 90, 0, [[0, -0.5, 0.45], [0, 0.5, 0.45]]), ("bench", 120.6, 144.9, 0, 0, [[-0.5, 0, 0.45], [0.5, 0, 0.45]]),
    ("dead_heap", 109.0, 113.8, 10, 0, ONE), ("book_drift", 99.8, 133.8, 0, 0, NONE),
    # --- the warming house, where the last living sisters' fire is kept.
    ("hearth", 80.4, 164.9, 0, 0, [[-1.4, 0, 0.9], [0, 0, 0.9], [1.4, 0, 0.9]]),
    ("bench", 74.0, 154.2, 90, 0, [[0, -0.5, 0.45], [0, 0.5, 0.45]]), ("bench", 84.8, 161.6, -30, 0, [[-0.4, 0.3, 0.45], [0.4, -0.3, 0.45]]),
    ("pallets", 75.4, 158.4, 90, 0, [[0, -1, 0.8], [0, 0.4, 0.8]]), ("casks", 74.4, 164.4, 0, 0, ONE),
    ("sacks", 88.4, 148.8, 0, 0, SMALL), ("wash_line", 76.6, 149.8, 45, 5.0, NONE), ("crates", 91.4, 152.4, 20, 0, ONE),
    ("turf_rick", 85.8, 147.6, 0, 0, [[-0.9, 0, 0.8], [0, 0, 0.8], [0.9, 0, 0.8]]), ("book_drift", 78.2, 156.4, 0, 0, NONE),
    # --- the physic garden.
    ("herb_beds", 113.6, 181.2, 0, 0, [[-1.2, 0, 1.0], [0, 0, 1.0], [1.2, 0, 1.0]]),
    ("herb_beds", 121.2, 172.4, 0, 0, [[-1.2, 0, 1.0], [0, 0, 1.0], [1.2, 0, 1.0]]),
    ("herb_beds", 129.4, 181.8, 0, 0, [[-1.2, 0, 1.0], [0, 0, 1.0], [1.2, 0, 1.0]]),
    ("skeps", 119.2, 188.2, 0, 0, NONE), ("physic_bench", 108.6, 184.2, 60, 0, ONE),
    ("wax_bench", 125.8, 187.0, 0, 0, [[-0.5, 0, 0.6], [0.5, 0, 0.6]]), ("wattle", 113.4, 168.6, 14, 6.0, NONE),
    ("wattle", 129.0, 168.2, -12, 6.0, NONE), ("candle_stand", 129.6, 186.0, 0, 0, SMALL),
    ("lantern_post", 102.9, 175.3, 0, 0, SMALL), ("dead_heap", 134.0, 176.4, 0, 0, ONE),
    # --- the stew ponds.
    ("sluice", 151.7, 191.4, 0, 0, [[-3.3, 0, 0.9], [3.3, 0, 0.9]]), ("eel_traps", 142.8, 187.6, 30, 0, ONE), ("eel_traps", 160.2, 209.8, 80, 0, ONE),
    ("drowned_cell", 139.4, 201.6, -12, 0, NONE), ("drowned_cell", 142.6, 193.6, 9, 0, NONE),
    ("currach_wreck", 158.8, 187.4, 40, 0, NONE), ("lantern_post", 145.2, 188.7, 0, 0, SMALL), ("candle_stand", 154.6, 211.0, 0, 0, SMALL),
    # --- the briar way and the round tower's garth.
    ("gone", 139.4, 230.0, 8, 0, NONE), ("candle_stand", 133.4, 228.8, 0, 0, SMALL),
    ("candle_stand", 108.6, 243.0, 0, 0, SMALL), ("candle_stand", 82.0, 241.0, 0, 0, SMALL),
    ("candle_stand", 87.0, 220.8, 0, 0, SMALL), ("candle_stand", 111.2, 221.0, 0, 0, SMALL), ("candle_stand", 80.6, 230.0, 0, 0, SMALL),
    ("table_tomb", 97.8, 217.2, 4, 0, LONG), ("table_tomb", 113.0, 226.6, 78, 0, LONG),
    ("beacon_wreck", 106.8, 240.0, 20, 0, [[-0.8, 0, 0.9], [0.8, 0, 0.9]]),
    ("table_tomb", 84.5, 221.3, 30, 0, LONG), ("table_tomb", 108.8, 219.2, -20, 0, LONG),
    ("lantern_post", 66.6, 259.0, 180, 0, SMALL), ("cart_on_side", 57.4, 256.6, 80, 0, NONE),
    # --- added since: at the end, so that no older piece changes its number.
    ("candle_stand", 74.6, 160.9, 0, 0, SMALL), ("dip_vat", 125.0, 184.75, 0, 0, [[0, 0, 0.5]]),
]

# Leaning grave markers: rows across the graveyard, [x, y, yaw]; those in the
# middle of a lane are left out, the rest stand clear of the walk or on its edge.
STONES = []
for row, y in enumerate((52.4, 57.6, 60.6, 79.4, 82.8)):
    for k in range(13):
        x = 84.5 + k * 3.1 + (row % 2) * 1.3
        if (row, k) not in {(3, 3), (3, 4), (4, 2), (4, 3), (4, 4), (4, 5), (1, 12), (2, 12), (2, 11)}:
            STONES.append([round(x, 1), round(y + ((k * 7) % 5) * 0.22, 1), (k * 37 + row * 23) % 26 - 13])

# The keepers of the beacon lie in a ring round it, at the rim of the tower's garth.
for k in range(26):
    a = math.radians(-168 + k * 9.4)
    if abs(a) < 0.5:
        continue  # the way in from the thorn gate
    STONES.append([round(97 + 18.6 * math.cos(a), 1), round(231 + 15.0 * math.sin(a), 1), (k * 29) % 30 - 15])

# Graves the chandler still lights a candle at, on the side the player sees (PROPOSED for
# Story): [x, y, how many candles]. The concept view has them burning in the dark grass.
GRAVE_LIGHTS = [
    [87.6, 61.0, 5], [96.9, 61.3, 3], [103.1, 61.0, 7], [92.0, 58.5, 3], [116.8, 57.6, 4], [113.7, 58.3, 5], [121.7, 53.3, 6],
    [92.0, 80.3, 4], [104.4, 79.8, 5], [113.7, 80.1, 4], [123.0, 80.3, 6],
    [84.9, 219.6, 5], [90.2, 217.1, 3], [96.1, 216.0, 7], [102.1, 216.6, 4], [110.0, 220.2, 5], [111.5, 240.4, 5], [104.3, 244.8, 6],
]

# Where a convent's feet, and then the sick, have worn the ground pale: chains of
# [x, y, half width, and how pale, 1 by default]. Limestone chippings trodden into the earth, rubbed flags where
# there is paving. Every fight and the whole way through stands on it (#214).
WORN = [
    # Alms lane and court, with the almonry and the queue on it, to the lych gate.
    [[160, 15, 1.4, 1.1], [160, 23, 2.4, 1.2], [158.4, 28, 3.4, 1.5], [157, 34, 4.2, 1.2], [150, 42.5, 4.6, 1.2], [143, 49, 3.4], [134, 56, 3.0, 1.8]],
    [[158.4, 28, 3.4, 1.5], [155.2, 32, 3.4, 1.45], [151.6, 36.4, 3.6, 1.35], [148, 42, 3.6, 1.35], [143.4, 47, 3.4, 1.4], [138, 52.4, 3.2, 1.5]],
    [[157, 36, 4.0], [162.5, 41.5, 3.4]],
    # Through the graves to the church door.
    [[134, 56, 3.0, 1.8], [125.5, 61, 3.4, 1.25], [115, 69, 4.4, 1.2], [103.5, 71.5, 4.6], [97, 77, 4.0], [95.4, 86, 3.4], [95, 93, 3.0, 2.9], [95, 97, 3.4, 2.6]],
    [[121, 67, 3.0], [114, 74, 3.2, 1.3], [104, 77, 3.4], [97, 80, 3.0]],
    [[125.5, 63, 3.0, 1.25], [121.5, 66.5, 3.0, 1.5], [117, 71, 3.0, 1.35], [113, 75, 3.0, 1.35]],
    [[103.5, 71.5, 4.0], [90.5, 65.5, 3.6]],
    # Nave, transept and all four walks of the cloister.
    [[95, 97, 3.4, 2.4], [101, 99.5, 4.6], [118, 99.5, 4.6], [127.5, 99.5, 4.8, 1.2], [130, 99.5, 4.6, 1.2], [130, 108, 3.4, 2.2], [130, 116, 3.0, 1.2]],
    [[110.5, 101.5, 3.0, 1.3], [116.5, 103.8, 3.2, 1.9], [121, 104.6, 3.2, 1.9], [125, 105.4, 3.2, 2.0], [129.5, 107.5, 3.0, 2.4]],
    [[130, 116, 3.0, 1.2], [118, 116, 3.0, 1.35], [102, 116, 3.2, 1.35], [104, 121, 3.8, 2.3], [102, 125, 3.4, 1.6], [102, 131, 3.4, 2.0], [102, 137, 3.2, 1.3], [102, 142, 3.4, 1.25], [129, 142, 3.4], [128.6, 133, 3.8, 1.1], [128, 128, 3.6, 1.55], [129, 116, 3.4, 1.2]],
    # Where the cloister's corner cut lies in the west range's shade.
    [[102, 131, 3.4, 2.2], [101.3, 135, 3.4, 2.2], [100.4, 139, 3.4, 2.0], [99, 143, 3.0, 2.0], [97.6, 146.5, 2.4, 1.8], [95.5, 150.5, 2.6, 1.5]],
    # The slype, the warming house, out by the garden gate.
    [[101, 143, 2.6], [98, 148, 1.6], [94, 151.4, 2.2], [87, 155.4, 6.2], [92, 159.4, 4.4, 1.2], [95, 166.4, 2.0, 1.25]],
    [[94.4, 151.6, 2.4, 1.5], [94.2, 156, 2.6, 1.6], [94, 160.4, 2.6, 1.3]],
    # Garden, pond lane and the causeway.
    [[95, 166.4, 2.2, 1.6], [99, 168, 3.0, 1.75], [103, 169.6, 3.2, 1.75]],
    [[126, 178.8, 3.4, 1.4], [130.4, 179.7, 3.4, 1.75], [135, 180, 3.4, 1.4]],
    [[143, 185.2, 4.2, 1.8], [148.4, 189, 3.2, 1.8], [150.6, 191, 3.4, 1.7]],
    # The causeway's foot: wet banks left it dark in the middle of pale ground.
    [[140.6, 184.6, 2.4, 1.9], [143.6, 186, 2.6, 2.3], [146.4, 187.6, 2.4, 1.9], [148.6, 189.1, 2.4, 1.9], [150, 190.4, 2.2, 1.9]],
    [[151, 192.6, 2.2, 2.1], [151, 195.4, 2.2, 2.1]],
    [[106, 171, 3.0], [109.5, 176.5, 4.0], [121.5, 178, 4.4, 1.15]],
    [[95, 166.4, 2.0, 1.25], [101, 169, 3.0, 1.6], [106, 171, 3.2, 1.7], [112, 173.8, 3.4, 1.6], [121.5, 178, 4.4, 1.15], [135, 180, 4.0, 1.15], [143, 185.2, 4.2, 1.8],
     [151, 187, 4.0, 1.3], [150.6, 191, 3.4, 1.6], [151.7, 195, 2.8, 1.6], [151, 202.5, 3.8, 1.5], [150, 208.5, 3.8, 1.6],
     [145.5, 215, 3.6, 1.6], [142.5, 220, 3.6, 1.8], [137.5, 222.6, 3.6, 1.7], [133, 225, 2.8, 1.8], [126.4, 227.4, 1.6, 1.2]],
    # The round tower's garth, trodden by those who kneel to her, and the way out.
    [[126.4, 227.4, 1.6], [119, 229, 3.2], [109, 231, 5.6], [98, 232, 8.0, 1.2], [88, 234, 6.0, 1.1], [79, 239, 3.8, 1.2], [72, 244, 3.4, 1.35],
     [63.4, 252, 3.8, 1.3], [61, 260, 2.4, 2.2], [61, 264, 2.2, 2.3], [60.6, 273, 2.2, 1.9]],
]

# The shortest way hugs the ponds' west shore, and there he is seen against black water.
# Holes in the navmesh, nothing standing in them: [x, y, radius].
KEEP_OFF = [[147.1, 190.2, 0.9], [147.9, 191.5, 0.9], [148.6, 192.9, 0.9]] + [[149.1, y, 1.4] for y in (194.4, 196, 197.6, 199.2, 200.8, 202.4, 204, 205.6)] + [
    [148.5, 207.2, 0.9], [147.6, 208.8, 0.9], [146.6, 210.4, 0.9],
]

# Where her thickest canes stand in the garth: solid, so nobody stands inside them.
# [x, y, radius]. Under the crown bloom, then the flowers on the north rim,
# then two canes beside the tower, and the thicket behind the bloom.
THORN_FEET = [
    [93.6, 236.3, 0.9], [95.4, 236.9, 0.8], [97.2, 237.2, 0.85],
    [100.1, 245.8, 1.1], [101.6, 245.6, 0.8], [102.9, 245.1, 0.8],
    [98.1, 238.8, 0.7], [86.8, 243.7, 0.7], [95.6, 238.4, 0.9],
]

# The Abbess's thorn. Canes: x, y where one roots, the way it heaves (dx, dy), reach,
# height, blooms. They spring from walls and corners, off the fighting ground.
BRIAR = [
    (140, 30, 1, 0.5, 6, 2.6, 1), (171.6, 33, -1, 0.4, 5, 2.6, 1), (172, 47, -1, 0.1, 5, 2.4, 1), (152, 56.4, 0.3, -1, 5, 2.4, 1),
    (131, 63.4, -0.5, -1, 5, 3.0, 1), (126, 54.4, 0.8, 0.6, 5, 2.4, 1),
    (83, 66, 1, 0.2, 5, 2.6, 1), (86, 80, 0.7, -0.5, 6, 3.0, 1), (112, 84, -0.3, -1, 6, 3.0, 1), (106, 92.6, -0.4, -1, 5, 4.4, 1),
    (90.6, 92.2, 0.2, -1, 4, 4.6, 1), (117, 92.6, 0.4, -1, 6, 5.0, 1), (125, 92.6, -0.2, -1, 5, 5.0, 1),
    (97, 106.2, 0.6, -1, 4, 5.4, 1), (109, 106.2, 0.2, -1, 4, 5.0, 1), (120, 106.2, -0.5, -1, 5, 5.2, 1), (135.6, 104.6, -1, -0.5, 5, 4.6, 1),
    (110, 124, 1, 0.6, 7, 4.2, 1), (122, 124, -1, 0.7, 7, 4.4, 1), (111, 134, 0.8, -0.8, 7, 4.0, 1), (122, 135, -0.9, -0.6, 7, 4.6, 1),
    (98.6, 113.4, 0.9, 0.5, 4, 3.8, 1), (98.4, 136, 1, 0.2, 3, 4.0, 1), (131, 145.6, -0.6, -1, 4, 3.8, 1),
    (102.4, 185.6, 1, -0.4, 5, 3.0, 1), (136, 188.6, -0.6, -1, 6, 3.4, 1), (111, 188.8, 0.4, -1, 5, 3.0, 1),
    (164.6, 188, -1, 0.5, 4, 2.4, 1), (137, 210, 1, 0.2, 5, 2.6, 1), (164, 212, -1, 0.1, 5, 2.4, 1),
    # The briar way: low heaps between the great arches (layouts/abbey_briar_way.py).
    (155, 217.6, -1, 0.5, 2.6, 1.8, 1), (140, 215, 0.3, 1, 2.6, 1.6, 1), (149.4, 226.6, -0.6, -1, 3, 2.0, 1), (134.4, 219.4, 0.4, 1, 2.0, 1.4, 0),
    (139, 230.6, -0.4, -1, 2.4, 1.8, 0), (127.6, 221.4, 0.2, 1, 2.4, 1.6, 0), (127.4, 233.4, -0.4, -1, 2.6, 2.2, 0), (119.6, 220.4, 0.5, 1, 3, 2.0, 1),
    # Round the rim of the tower garth.
    (117.6, 236, -0.6, 0.7, 5, 3.2, 1), (112, 243.4, -0.9, 0.3, 6, 3.6, 1), (103, 248.6, -0.4, -0.3, 5, 4.0, 1), (76.2, 229.8, 0.3, -0.6, 5, 2.6, 1),
    (82, 217.6, 0.5, -0.6, 4, 2.0, 1), (97, 212.6, 0.8, -0.5, 4, 2.0, 0), (112, 217, 0.5, -0.8, 4, 2.0, 0),
    (74.6, 249, -0.3, -1, 4, 3.0, 1), (57.6, 247, 0.6, 0.6, 5, 2.8, 1), (70, 259.6, -0.8, 0.1, 4, 3.2, 1),
]

TOWER = {"pos": [93.5, 242.4], "r": 3.4, "height": 17.0}

LANDMARKS = [
    ("alms_gate", 160, 13, "the alms gate from inside: the barred way back to Kilfarrow"),
    ("fear_gorta_table", 166.5, 40, "the almonry table, still laid; the Fear Gorta serves it"),
    ("lych_gate", 134, 56, "the lych gate, where the town handed over its dead"),
    ("old_cross", 104.2, 68.6, "the founder's high cross, older than the abbey"),
    ("church_door", 94.8, 93.4, "the church's south door; the roof came down when she flowered"),
    ("high_altar", 134.4, 100, "the altar where Mother Orla blessed the binding of the star"),
    ("drowned_garth", 116, 129, "the cloister garth, under black water, her first thorn risen out of it"),
    ("chapter_house", 97.8, 125.4, "the chapter house, violet through its doorway: the sisters' last vow"),
    ("fire_keeper", 78.4, 161.4, "the fire-keeper, alive, feeding the last hearth: rescued here (Kilfarrow's campfires)"),
    ("chandler", 125.8, 185.4, "the chandler, hidden in the wax house: rescued here (Kilfarrow's light radius)"),
    ("drowned_cells", 140.6, 198, "the nuns' cells, drowned when the ponds rose"),
    ("round_tower", 93.5, 242.4, "the third beacon: a dead round tower, the Abbess rooted about it"),
    ("postern", 61, 262, "the north postern: the road to Rathsolas"),
]

VIOLET, HORN = [0.52, 0.3, 1.0], [1.0, 0.57, 0.24]


def pool(name, circles, level=None):
    out = {"name": name, "circles": circles}
    if level is not None:
        out["level"] = level
    return out


z = {
    "_doc": "The Thorn Abbey (Act 3 boss zone) layout: one way through (README, 'One way through' and 'Boss zones'). From "
            "Kilfarrow's alms gate through the alms court, the monks' graves, the roofless church, the drowned cloister (a fork "
            "round the garth that rejoins), the warming house (waypoint), the physic garden, the stew ponds and the briar way to "
            "the round tower's garth, where the Thorn Abbess is rooted, and out by the north postern. Plan coordinates in metres: "
            "x east, y north; Godot is Vector3(x, h, -y). Path points are [x, y, height, width]. Generated by "
            "tools/world/levels/layouts/act3_thorn_abbey.py: edit that, not this.",
    "id": "act3_thorn_abbey",
    "display_name": "The Thorn Abbey",
    "act": 3,
    "bounds": [30, -14, 196, 298],
    "cell": 1.0,
    "seed": 1337,
    "climate": "res://data/climate/humid_heat.tres",
    "dresser": "res://tools/world/levels/dress_abbey.gd",
    "bank": {"rise": 0.3, "max": 0.7},
    "paths": [
        {"name": "alms_lane", "main": True, "points": [[160, 15.5, 0.0, 4], [160, 22, 0.0, 6], [158, 34, 0.1, 9]]},
        {"name": "lych_way", "main": True, "points": [[142, 50, 0.3, 8], [134, 56, 0.5, 3.2], [126, 61, 0.6, 7], [118, 64, 0.7, 8]]},
        {"name": "church_path", "main": True, "points": [[97, 78, 0.8, 9], [95.4, 88, 1.0, 7], [94.9, 91.4, 1.15, 3.2], [95.2, 96.6, 1.2, 3.2]]},
        {"name": "nave", "main": True, "points": [[99, 100, 1.2, 12], [131, 100, 1.2, 12]]},
        {"name": "transept", "main": True, "points": [[130, 102, 1.2, 7.6], [130, 106, 1.2, 7.6]]},
        {"name": "cloister_door", "main": True, "points": [[130, 107, 1.2, 3], [130, 114, 1.1, 3]]},
        {"name": "south_walk", "main": True, "points": [[130, 116, 1.1, 7], [102, 116, 1.1, 7]]},
        {"name": "west_walk", "main": True, "points": [[102, 116, 1.1, 7], [102, 142, 1.1, 7]]},
        {"name": "east_walk", "main": True, "points": [[130, 116, 1.1, 7], [130, 142, 1.1, 7]]},
        {"name": "north_walk", "main": True, "points": [[130, 142, 1.1, 7], [102, 142, 1.1, 7]]},
        {"name": "slype", "main": True, "points": [[101, 143, 1.1, 5], [98, 148, 1.15, 3], [94, 151.4, 1.2, 4]]},
        {"name": "garden_gate", "main": True, "points": [[90, 161, 1.2, 6], [95, 166.4, 1.1, 3], [101, 171, 1.0, 5], [108, 174, 0.9, 8]]},
        {"name": "pond_lane", "main": True, "points": [[134, 180, 0.8, 8], [143, 183.6, 0.6, 7], [150, 186, 0.5, 9]]},
        {"name": "briar_way", "main": True, "points": [
            [151, 211, 0.6, 8], [146, 219.6, 1.0, 6.4], [136, 225, 1.5, 6], [126.4, 227.4, 2.0, 3], [118, 229.4, 2.6, 7]]},
        {"name": "postern_way", "main": True, "points": [
            [80, 236.6, 3.0, 7], [70.5, 242.6, 3.1, 6], [63, 252, 3.3, 7], [61, 260, 3.4, 4], [61, 266, 3.4, 3.4], [60, 274, 3.4, 5]]},
    ],
    "clearings": [
        {"name": "alms_court", "center": [155, 41], "radii": [16.5, 13], "height": 0.2},
        {"name": "nuns_graves", "center": [103, 68], "radii": [20, 13], "height": 0.7},
        {"name": "warming_house", "center": [85.4, 156], "radii": [10.4, 9.4], "height": 1.2},
        {"name": "physic_garden", "center": [121, 178], "radii": [17.5, 11], "height": 0.8},
        {"name": "stew_ponds", "center": [151.5, 197], "radii": [15, 16.5], "height": 0.5},
        {"name": "tower_garth", "center": [97, 231], "radii": [19.5, 16], "height": 3.0},
    ],
    "pools": [
        pool("drowned_garth", [[111, 124.4, 3.9], [121, 124.4, 3.9], [111, 133.6, 3.9], [121, 133.6, 3.9], [116, 129, 7.2]], 0.72),
        pool("west_stew", [[143, 193.4, 5.2], [142.4, 199, 6.6], [143.4, 205, 5.0]], 0.1),
        pool("east_stew", [[160.4, 194, 5.4], [161, 199.6, 7.0], [160.2, 205, 5.0]], 0.1),
    ],
    "togher": [],
    "markers": {
        "entrance": [160, 18.5], "player_spawn": [160, 23], "waypoint": [84.6, 154.4],
        "exit": [60, 273], "exit_next_zone": "act4_rathsolas", "exit_opens_after": "p25_thorn_abbess",
    },
    "boss_arena": {"pack": "p25_thorn_abbess", "clearing": "tower_garth"},
    "chokepoints": [
        {"pos": [134, 56], "label": "lych gate 3.2 m"}, {"pos": [94.9, 93], "label": "church door 3.2 m"},
        {"pos": [130, 110], "label": "cloister door 3 m"}, {"pos": [98, 148], "label": "slype 3 m"},
        {"pos": [95, 166.4], "label": "garden gate 3 m"}, {"pos": [151.7, 199], "label": "stew causeway 5 m"},
        {"pos": [126.4, 227.4], "label": "thorn gate 3 m"},
    ],
    "packs": [
        {"id": "p01_alms_queue", "pos": [157, 36], "roster": "briar_wretch", "count": 6, "tier": "normal", "radius": 2.6},
        {"id": "p02_almonry", "pos": [162.5, 41.5], "roster": "fear_gorta", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p03_court_west", "pos": [147, 44], "roster": "briar_wretch", "count": 5, "tier": "normal", "radius": 2.4},
        {"id": "p04_lych_way", "pos": [125.5, 61], "roster": "thorn_sister+briar_wretch", "count": 5, "tier": "normal", "radius": 2.0},
        {"id": "p05_graves_east", "pos": [115, 68], "roster": "briar_wretch", "count": 6, "tier": "ambusher", "radius": 2.6},
        {"id": "p06_graves_middle", "pos": [103.5, 72.5], "roster": "thorn_sister+briar_wretch", "count": 5, "tier": "rare", "radius": 2.2},
        {"id": "p07_graves_west", "pos": [90.5, 65.5], "roster": "briar_wretch", "count": 5, "tier": "normal", "radius": 2.0},
        {"id": "p08_church_door", "pos": [95.4, 85.5], "roster": "briar_knight", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p09_nave_west", "pos": [105.5, 99], "roster": "briar_wretch", "count": 7, "tier": "normal", "radius": 2.4},
        {"id": "p10_choir", "pos": [127.5, 99.5], "roster": "thorn_sister", "count": 5, "tier": "rare", "radius": 2.0},
        {"id": "p11_south_walk", "pos": [114, 116], "roster": "briar_wretch", "count": 5, "tier": "normal", "radius": 1.8},
        {"id": "p12_east_walk", "pos": [130, 133], "roster": "thorn_sister+briar_wretch", "count": 5, "tier": "normal", "radius": 1.8},
        {"id": "p13_west_walk", "pos": [102, 131], "roster": "briar_wretch", "count": 4, "tier": "normal", "radius": 1.8},
        {"id": "p14_north_walk", "pos": [116, 142], "roster": "thorn_sister", "count": 3, "tier": "normal", "radius": 1.6},
        {"id": "p15_slype", "pos": [100.6, 143.6], "roster": "briar_wretch", "count": 4, "tier": "normal", "radius": 1.6},
        {"id": "p16_garden_boar", "pos": [109.5, 176.5], "roster": "wild_boar", "count": 3, "tier": "normal", "radius": 1.8},
        {"id": "p17_garden_middle", "pos": [121.5, 178], "roster": "thorn_sister+briar_wretch", "count": 6, "tier": "rare", "radius": 2.4},
        {"id": "p18_garden_east", "pos": [135, 180], "roster": "briar_wretch", "count": 5, "tier": "normal", "radius": 2.0},
        {"id": "p19_pond_shore", "pos": [151, 186.5], "roster": "grey_heron+bog_body", "count": 4, "tier": "normal", "radius": 2.0},
        {"id": "p20_pond_hound", "pos": [152, 199], "roster": "dobhar_chu", "count": 1, "tier": "ambusher", "radius": 1},
        {"id": "p21_far_shore", "pos": [151, 209.5], "roster": "bog_body+briar_wretch", "count": 5, "tier": "normal", "radius": 2.0},
        {"id": "p22_briar_way", "pos": [143.5, 221], "roster": "briar_wretch", "count": 7, "tier": "ambusher", "radius": 1.8},
        {"id": "p23_thorn_gate", "pos": [132.5, 226], "roster": "briar_knight", "count": 1, "tier": "elite", "radius": 1},
        {"id": "p24_last_choir", "pos": [120, 229], "roster": "thorn_sister", "count": 3, "tier": "normal", "radius": 1.4},
        {"id": "p25_thorn_abbess", "pos": [98.2, 234.4], "roster": "thorn_abbess", "count": 1, "tier": "boss", "radius": 1},
        {"id": "p26_postern", "pos": [63.4, 252], "roster": "briar_wretch", "count": 5, "tier": "normal", "radius": 1.8},
    ],
    "landmarks": [{"id": i, "pos": [x, y], "kind": i, "note": n} for i, x, y, n in LANDMARKS],
    "abbey": {
        "_doc": "Dresser data (dress_abbey.gd), written and explained in layouts/act3_thorn_abbey.py. walls: id, line, height, "
                "style, cuts. arcades: [x0, y0, x1, y1, broken bay]. piers: [x, y, height, arch]. props: [kind, x, y, yaw, size]. "
                "stones: [x, y, yaw]. briar: [x, y, dx, dy, reach, height, blooms]. survivors: people to rescue (role survivor) and the sisters who stay; look: abbey_folk.gd.",
        "walls": [{"id": i, "line": [a, b, c, d], "height": h, "style": s, "cuts": q} for i, a, b, c, d, h, s, q in WALLS],
        "arcades": ARCADES,
        "piers": PIERS,
        "props": [[k, x, y, yaw, size] for k, x, y, yaw, size, _ in PROPS],
        "stones": STONES,
        "grave_lights": GRAVE_LIGHTS,
        "briar": [list(q) for q in BRIAR],
        "worn": WORN,
        "tower": TOWER,
        # The bloom that opened behind her (PROPOSED for Story): where, how high its heart
        # hangs, how wide it is, and which way it faces [east, up, north].
        "seat": {"pos": [96.0, 238.0], "height": 2.55, "r": 2.7, "face": [0.75, 0.62, -0.95]},
        "thorn_feet": THORN_FEET,
        "almonry": abbey_almonry.PLACE,
        "briar_way": abbey_briar_way.PLACE,
        "ponds": abbey_ponds.PLACE,
        "survivors": [
            {"id": "fire_keeper", "pos": [79.1, 163.0], "face": [80.4, 164.3], "pose": "kneel", "role": "survivor", "look": "fire_keeper"},
            {"id": "chandler", "pos": [125.45, 185.35], "face": [125.0, 184.75], "pose": "stand", "role": "survivor", "look": "chandler"},
            # The last living sisters, who stay by the fire (PROPOSED for Story).
            {"id": "sick_sister", "pos": [75.95, 157.55], "face": [75.95, 155], "pose": "lie", "role": "sister", "look": "sick_sister"},
            {"id": "infirmarian", "pos": [76.4, 159.75], "face": [75.95, 158.95], "pose": "kneel", "role": "sister", "look": "infirmarian"},
            {"id": "old_sister", "pos": [84.7, 161.55], "face": [84.0, 160.0], "pose": "sit", "role": "sister", "look": "old_sister",
             "on_settle": True, "seat_top": 0.485},
        ],
    },
    "lights": [
        {"pos": [84.6, 157.8], "height": 1.6, "color": [1.0, 0.6, 0.3], "energy": 1.4, "range": 6, "why": "waypoint ember (PLACEHOLDER)"},
    ],
    "plan_blocked_rgb": [58, 60, 58],
    "plan_legend": [
        [[126, 110, 84], "walkable ground"], [[58, 60, 58], "thorn, ruins and walls (blocked)"],
        [[20, 26, 40], "black water (blocked)"],
    ],
    "plan_shapes": [{"kind": "line", "points": [w[1:3], w[3:5]], "width": 0.9} for w in WALLS]
    + [{"kind": "line", "points": [a[0:2], a[2:4]], "width": 0.5} for a in ARCADES]
    + [{"kind": "ring", "pos": TOWER["pos"], "r": TOWER["r"], "width": 1.0, "label": "round tower"}],
    "preview_shots": [
        ["alms_gate", 160, 21], ["alms_court", 156, 39], ["lych_gate", 133, 57], ["graves_east", 114, 66],
        ["graves_middle", 100, 71], ["church_door", 95.4, 87], ["nave_west", 101, 99], ["choir", 122, 99],
        ["cloister_south", 118, 116], ["cloister_west", 102, 128], ["cloister_north", 117, 142], ["cloister_east", 130, 130],
        ["warming_house", 82, 156], ["garden_west", 110, 176], ["garden_east", 126, 180], ["pond_shore", 149, 187],
        ["causeway", 151.7, 200], ["briar_way", 143, 221], ["thorn_gate", 128, 227], ["tower_garth", 97, 231],
        ["the_abbess", 101.4, 231.6], ["postern", 62, 257],
    ],
}


def wall_holes():
    """Circles along every wall, left open where an arch lets the way through."""
    out = []
    for _, x0, y0, x1, y1, _, _, cuts in WALLS:
        long = math.hypot(x1 - x0, y1 - y0)
        n = int(long / 0.7) + 1
        for k in range(n + 1):
            at = long * k / n
            if any(kind == "arch" and abs(at - mid) < half + 0.35 for mid, half, _, _, kind in cuts):
                continue
            out.append([round(x0 + (x1 - x0) * k / n, 2), round(y0 + (y1 - y0) * k / n, 2), 0.55])
    return out


wx, wy = z["markers"]["waypoint"]
z["keep_off"] = [list(q) for q in KEEP_OFF]
z["obstacles"] = (
    [[wx, round(wy + 3.4, 2), 0.5], TOWER["pos"] + [TOWER["r"] + 1.6]]
    + [[x, y, 0.65] for x, y, _, _ in PIERS]
    + [[x, y, 0.4] for x, y, _ in STONES]
    + [[s["pos"][0], s["pos"][1], 0.4] for s in z["abbey"]["survivors"]]
    + [[round(p[1] + ox, 2), round(p[2] + oy, 2), r] for p in PROPS for ox, oy, r in p[5]]
    + wall_holes()
    + THORN_FEET
    # The barred gate behind him: a path up to its face would leave him walking on the spot.
    + [[x, 13.4, 1.0] for x in (157.5, 159, 160, 161, 162.5)]
    # The postern's two piers: paths ran on inside the stone.
    + [[61 + s * 2.35, y, 0.75] for s in (-1, 1) for y in (261.2, 262, 262.8)]
    # Round three jambs (lych gate, church, cloister) with room to spare: he is lost against them.
    + abbey_almonry.HOLES
    + abbey_briar_way.HOLES
    + abbey_ponds.HOLES
    + [[134.84, 54.62, 0.4], [96.5, 94.2, 0.8], [127.9, 109.5, 1.2]]
)

with open(OUT, "w") as f:
    json.dump(z, f, indent=1)
    f.write("\n")
print("wrote", OUT, "packs", len(z["packs"]), "props", len(PROPS), "stones", len(STONES), "obstacles", len(z["obstacles"]))
