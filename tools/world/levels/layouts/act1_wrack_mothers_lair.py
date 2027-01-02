#!/usr/bin/env python3
"""Writes data/world/levels/act1/wrack_mothers_lair.json (World & Levels tool).

The Wrack Mother's lair is hand-laid: every number here is chosen, nothing is
random. The script only saves repeating sums (a hull's nav circles, a pack's
footprint). Edit it, run it, then zone_plan.py, then build_zone.gd.

    python3 tools/world/levels/layouts/act1_wrack_mothers_lair.py

Plan metres, x east, y north. The coast runs south-west to north-east, so the
cliff fills the top of the screen and the open sea the bottom of it. The last leg
turns north-west, straight up the screen into the breach of the dead lighthouse.
"""
import json
import math
from pathlib import Path

OUT = Path(__file__).resolve().parents[4] / "data/world/levels/act1/wrack_mothers_lair.json"
LEVEL = 0.0  # the tide: the gully and the arena lie a hand below it
TOWER = (180, 194)


def capsule(x, y, yaw, half, r):
    """Nav circles [x, y, r] along a long prop; yaw is degrees anticlockwise from east."""
    n = max(1, math.ceil(half * 2 / r))
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    out = []
    for i in range(n + 1):
        t = -half + 2 * half * i / n
        out.append([round(x + c * t, 2), round(y + s * t, 2), r])
    return out


# [kind, x, y, yaw, size]; kinds are the _p_ functions in lair_works.gd and
# ballywrack_yard.gd. size 0 means the piece has only one size.
PROPS = [
    # The stair down and the wreckers' landing: people from Ballywrack still work here.
    ["steps", 40.6, 41.7, 22, 11.0],
    ["lantern_post", 57.0, 54.2, 0, 0],
    ["salvage", 53.4, 56.8, 20, 0],
    ["timber_stack", 70.0, 62.7, 14, 0],
    ["casks", 57.6, 61.5, 0, 0],
    ["creels", 55.2, 58.8, 40, 0],
    ["net_heap", 62.5, 47.6, 0, 0],
    ["currach", 69.6, 48.0, 18, 0],
    ["anchor", 76.4, 55.0, 50, 0],
    ["wrack_heap", 81.5, 58.5, 30, 0],
    # The tide pools.
    ["crab_shell", 88.0, 67.4, 200, 1.0],
    ["wrack_heap", 92.0, 88.0, 10, 0],
    ["wreck_ribs", 86.4, 80.8, 60, 0],
    ["crab_shell", 106.8, 76.2, 40, 0.8],
    ["wrack_heap", 109.8, 82.6, 80, 0],
    # The broken ship: her cargo lies through the gap.
    ["casks", 113.6, 94.2, 0, 0],
    ["salvage", 126.6, 91.0, 200, 0],
    ["gun", 122.6, 100.8, 70, 0],
    ["oars", 111.4, 88.4, 0, 0],
    ["anchor", 131.4, 95.4, 110, 0],
    # The Muster: figureheads in two files, an admiral's fleet drawn up on dry rock.
    ["figure_post", 140.6, 121.6, 215, 3.4],
    ["figure_post", 146.0, 128.4, 235, 3.9],
    ["figure_post", 153.4, 132.4, 250, 3.5],
    ["figure_post", 161.4, 132.2, 262, 4.1],
    ["figure_post", 168.0, 129.0, 285, 3.4],
    ["figure_post", 148.2, 114.5, 60, 2.6],
    ["figure_post", 155.4, 109.8, 75, 2.3],
    ["figure_post", 164.0, 112.6, 100, 2.6],
    ["skulls", 150.2, 130.6, 0, 2.2],
    ["skulls", 165.0, 131.2, 0, 1.8],
    ["bell", 157.4, 131.0, 250, 0],
    ["casks", 142.4, 108.5, 0, 0],
    # The causeway and the monks' skerry: the last kept light.
    ["cross_slab", 212.4, 126.8, 300, 0],
    ["cross_slab", 209.6, 125.6, 315, 0.8],
    ["cross_slab", 224.6, 112.6, 290, 0.7],
    ["turf_rick", 221.6, 127.0, 215, 0],
    ["creels", 225.2, 121.6, 0, 0],
    ["currach", 219.4, 108.6, 15, 0],
    # Up the gully: the whale (lair_gully.gd)
    ["whale", 217.5, 136.0, 0, 0],
    ["whale_skull", 216.9, 143.7, 0, 0],
    ["rib_stubs", 227.5, 138.5, 0, 0],
    ["crab_shell", 219.2, 164.4, 160, 1.7],
    ["wreck_door", 209.6, 158.6, 0, 0],
    ["wreck_door_low", 216.6, 165.6, 0, 0],
    # Her ground: pieces low enough to fight round.
    ["crab_shell", 187.2, 164.4, 210, 2.2],
    ["masonry", 206.8, 183.0, 0, 2.2],
    ["masonry", 187.6, 173.2, 0, 1.7],
    ["masonry", 197.8, 189.2, 0, 1.6],
    ["anchor", 209.8, 173.6, 20, 0],
    ["gun", 200.6, 164.4, 10, 0],
    ["claw", 182.4, 176.4, 40, 1.25],
    ["beacon_cage", 203.5, 190.0, 20, 1.0],
    ["casks", 212.6, 179.8, 0, 0],
    # What the wreckers left standing when they ran (added last, so no piece is renumbered).
    ["shelter", 74.8, 61.0, 200, 0],
    ["saw_horse", 65.6, 60.0, 20, 0],
    ["sledge", 75.4, 51.4, 200, 0],
    # Her nest: the cases she has laid, bedded in wrack where the breach's wall shelters them.
    ["egg_cases", 185.1, 195.0, 30, 1.0],
    # The wreckers' slip (lair_landing.gd)
    ["slip_hull", 67.0, 67.3, 32, 0],
    ["slip_plunder", 72.3, 65.4, 40, 0],
    ["shelf_whale", 79.2, 72.6, 40, 0],
    # Round the arena: her nest wall (lair_arena.gd)
    ["nest_wall", 180.6, 175.0, 0, 1],
    ["nest_wall", 202.0, 192.0, 0, 2],
    ["nest_sail", 180.6, 174.9, 0, 1],
    ["nest_sail", 202.0, 191.9, 0, 2],
    ["nest_prow", 180.2, 181.3, 30, 1.0],
    ["nest_stern", 199.9, 190.9, 17, 1.0],
    ["nest_legs", 191.4, 192.7, 0, 2],
    ["nest_legs", 181.0, 172.4, 75, 2],
    ["nest_clutch", 193.6, 190.7, 15, 1.2],
    ["nest_clutch", 182.7, 181.2, 70, 1.15],
    # Where hulls are dragged up to the slip (lair_landing.gd); last, so nothing is renumbered.
    ["slip_drag", 62.0, 55.5, 0, 0],
]
# Round the arena: her nest wall (lair_arena.gd)
# Each wall runs toward the breach, the way she raked it: [x, y, height, half width].
NEST_WALLS = [
    [[185.0, 164.6, 1.3, 1.3], [182.5, 168.6, 1.7, 1.5], [180.8, 172.6, 2.1, 1.7],
     [180.1, 176.6, 2.4, 1.7], [180.1, 180.4, 2.3, 1.8], [180.7, 183.2, 2.9, 1.8],
     [179.9, 186.0, 3.5, 1.6]],
    [[214.6, 183.0, 1.2, 1.2], [212.8, 186.8, 1.6, 1.4], [209.6, 189.9, 2.0, 1.6],
     [205.4, 192.1, 2.3, 1.7], [201.0, 193.0, 2.6, 1.8], [196.8, 193.2, 3.0, 1.8],
     [193.0, 193.3, 3.5, 1.8], [190.6, 194.2, 3.6, 1.7], [189.3, 196.2, 3.4, 1.5]],
]
# The sail on each: [from, to (metres along the wall), top, foot (1 is the crest, 0 the foot)].
NEST_SAILS = [[3.6, 7.4, 1.15, 0.3], [21.8, 25.6, 1.15, 0.3]]
# Where along each wall something great is caught: the prow, the stern windows; how
# high (1 the crest) timbers may lie there; how far the tips at the breach reach out.
NEST_GAPS = [[16.8, 19.4, 0.35, 0.55], [17.3, 20.9, 0.08, 1.0]]
# Props the hero has to walk round, with a nav radius.
SOLID = {
    "lantern_post": 0.5, "salvage": 1.5, "timber_stack": 2.0, "casks": 1.0, "creels": 1.0,
    "currach": 0, "anchor": 1.4, "wreck_ribs": 0, "gun": 1.3, "figure_post": 0.6, "bell": 0.9,
    "cross_slab": 0.6, "turf_rick": 1.7, "beacon_cage": 1.6, "saw_horse": 0, "sledge": 0, "shelter": 0,
    "egg_cases": 0, "slip_hull": 0, "slip_plunder": 0, "shelf_whale": 0, "slip_drag": 0,
}

# Hulls: [id, x, y, yaw, length, beam, depth, pose]; yaw anticlockwise from east.
HULLS = [
    # The Muster's fleet: small galleys drawn up keel-up, prows to the lighthouse.
    ["muster_a", 146.4, 120.6, 118, 8.0, 2.5, 1.35, "keel_up"],
    ["muster_b", 153.6, 117.8, 112, 8.6, 2.6, 1.4, "keel_up"],
    ["muster_c", 162.2, 121.4, 116, 8.0, 2.5, 1.35, "keel_up"],
]

SHELF = "rock"
paths = [
    {"name": "cliff_stair", "main": True, "points": [
        [26, 36, 6.6, 7], [36, 40, 5.6, 5], [46, 44, 3.2, 5], [55, 50, 1.5, 7]]},
    {"name": "shelf_way", "main": True, "points": [
        [76, 60, 1.2, 8], [82, 66, 1.05, 7], [88, 72, 0.95, 8]]},
    {"name": "ship_gap", "main": True, "points": [
        [106, 86, 0.95, 8], [113, 89, 0.95, 6.5], [119.5, 93, 0.95, 4.2], [126, 98, 1.0, 7],
        [131, 102, 1.0, 7]]},
    {"name": "gully_plank_way", "main": True, "points": [
        [131, 102, 1.0, 6], [138, 109, 1.0, 6], [143, 114, 1.05, 8]]},
    {"name": "causeway", "main": True, "points": [
        [168, 125, 1.1, 7], [176, 123.5, 1.0, 5], [186, 120.5, 0.9, 4.2], [196, 117.5, 0.9, 4.2],
        [206, 117, 1.2, 6]]},
    {"name": "gully", "main": True, "points": [
        [219, 126, 1.4, 6], [223, 136, 0.5, 6], [223, 147, 0.0, 7], [217, 158, -0.05, 7.5],
        [209, 166, -0.06, 9]]},
    {"name": "breach", "main": True, "points": [
        [192, 182, -0.06, 11], [186, 188, -0.04, 9], [181, 193, 0.02, 8]]},
]
clearings = [
    {"name": "wreckers_landing", "center": [66, 55], "radii": [14, 9.5], "height": 1.25},
    {"name": "tide_pools", "center": [98, 79], "radii": [14, 10.5], "height": 0.92},
    {"name": "the_muster", "center": [154, 121], "radii": [18, 13], "height": 1.1},
    {"name": "monks_skerry", "center": [216, 117], "radii": [11, 10], "height": 1.6},
    {"name": "breach_arena", "center": [199, 176], "radii": [18, 15], "height": -0.06},
    # A bar of shell where the gully runs out: he waded through its dark hollow before.
    {"name": "shell_bar", "center": [202.4, 172.0], "radii": [5.0, 4.0], "height": 0.05},
    {"name": "flooded_vault", "center": [180, 194], "radii": [6.4, 6.4], "height": 0.04},
]
pools = [
    {"name": "pool_near", "level": 0.62, "circles": [[93.6, 76.4, 2.0], [96.2, 77.6, 2.7], [98.8, 78.8, 2.2]]},
    {"name": "pool_far", "level": 0.62, "circles": [[103.0, 83.0, 1.6], [104.6, 81.2, 2.1], [105.6, 79.4, 1.5]]},
    {"name": "cave_gully", "level": 0.05, "circles": [
        [147, 92, 4.2], [143.5, 96.5, 4.0], [140, 101, 3.8], [136.5, 105.3, 3.6], [133, 109.6, 3.4],
        [129.5, 114, 3.2], [126.5, 118.5, 2.8]]},
]
# The deck starts at the water and beds into each bank: any longer and he meets its raised
# side on dry ground, and snags there.
togher = [{"name": "wreckers_plank", "from": [132.9, 102.2], "to": [140.0, 109.7], "width": 2.0,
           "kind": "weir_catwalk", "slope": True}]
packs = [
    ["p01_landing_wretches", 69, 57, "sluagh_wretch", 4, "normal", 3],
    ["p02_shelf_crabs", 82, 66, "shellback_crab", 2, "normal", 1.6],
    ["p03_pool_wretches", 92, 82, "sluagh_wretch+drowned_oarsman", 6, "normal", 2.6],
    ["p04_pool_merrow", 103, 74.6, "merrow+sluagh_wretch", 5, "rare", 2.2],
    ["p05_ship_gap", 116.4, 90.6, "drowned_oarsman", 4, "normal", 2],
    ["p06_ship_lee", 127, 98.6, "sluagh_wretch", 5, "normal", 2.4],
    ["p07_cave_seal", 138.6, 103.2, "grey_seal", 1, "ambusher", 0],
    ["p08_muster_guard", 142.6, 115.2, "drowned_oarsman", 5, "normal", 2.4],
    ["p09_barnacle_hulk", 153.6, 126.4, "barnacle_hulk+sluagh_wretch", 5, "elite", 3],
    ["p10_muster_crabs", 158.6, 113.4, "shellback_crab", 3, "normal", 2],
    ["p11_muster_rear", 168, 123.6, "sluagh_wretch+drowned_oarsman", 6, "normal", 2.6],
    ["p12_causeway_seal", 184.6, 124.6, "grey_seal", 1, "ambusher", 0],
    ["p13_causeway_head", 200, 117.4, "drowned_oarsman", 4, "normal", 1.8],
    ["p14_skerry_gulls", 222, 112, "carrion_gull", 5, "neutral", 2.6],
    ["p15_gully_head", 222.4, 133.4, "sluagh_wretch", 6, "normal", 2.2],
    ["p16_gully_crabs", 223, 146.6, "shellback_crab", 3, "normal", 2],
    ["p17_gully_mouth", 214.4, 161, "sluagh_wretch+drowned_oarsman", 7, "rare", 2.6],
    ["p18_wrack_mother", 194, 180.6, "wrack_mother", 1, "boss", 0],
]
landmarks = [
    {"id": "stair_gate", "pos": [27.5, 36.7], "kind": "lair_stair_gate", "note": "the barricade at the foot of Ballywrack's steps, two lanterns still lit: the way the hero came"},
    {"id": "wreckers_derrick", "pos": [60.6, 61.6], "kind": "derrick", "note": "Ballywrack's wreckers hoist salvage up the cliff here; they left in a hurry", "block": 1.9},
    {"id": "broken_ship", "pos": [119.5, 93], "kind": "broken_ship", "note": "a queen's ship snapped across the shelf; the road runs through the gap in her back", "yaw": 135},
    {"id": "sea_cave", "pos": [124.6, 121.2], "kind": "sea_cave", "note": "the cave mouth the gully drains, black under the cliff"},
    {"id": "muster_mast", "pos": [150.8, 130.6], "kind": "admiral_mast", "note": "the admiral's own mast, stepped among the figureheads with her torn banner: Lady Aoife still musters her fleet"},
    {"id": "monks_cell", "pos": [209.6, 122.6], "kind": "monks_cell", "note": "corbelled stone cell of the monks who kept the light, a rushlight inside", "block": 2.9},
    {"id": "monks_cresset", "pos": [221.8, 120.4], "kind": "cresset", "note": "an iron fire basket somebody still feeds: the last warm light before the lair", "block": 0.9},
    {"id": "dead_lighthouse", "pos": list(TOWER), "kind": "dead_lighthouse", "note": "the drowned lighthouse, its seaward foot torn open; the beacon above is out (lair pack 01 and 02)"},
    {"id": "moulted_hull", "pos": [181.9, 198.4], "kind": "moulted_hull", "note": "the ship she outgrew, cast off like a crab's shell (lair pack 03)", "yaw": 6},
    {"id": "hoard", "pos": [174.4, 192.8], "kind": "hoard", "note": "the admiral's plunder on a bank of wrack: chests, bronze, skulls set in rows (lair pack 03)"},
    {"id": "mural_stair", "pos": [175.4, 198.6], "kind": "mural_stair", "note": "the stair inside the wall, up to the beacon"},
]
witch_lights = [
    ["muster_west", 143.6, 126.0, "a drowned ship's stern lantern on a pole, west end of the Muster"],
    ["muster_east", 165.4, 128.4, "a drowned ship's stern lantern on a pole, east end of the Muster"],
    ["gully", 218.6, 145.6, "a drowned ship's stern lantern on a pole, in the gully"],
    ["arena_west", 184.2, 170.6, "a drowned ship's stern lantern on a pole, west of the breach"],
    ["vault_hoard", 177.4, 189.6, "her own lantern, set over the hoard"],
    ["arena_north", 205.8, 189.6, "a drowned ship's stern lantern on a pole, north of the breach"],
]
warm, corpse, cold = [1.0, 0.6, 0.3], [0.45, 0.9, 0.5], [0.62, 0.72, 0.9]
lights = [
    {"pos": [27.5, 36.7], "height": 2.4, "color": warm, "energy": 2.2, "range": 9, "why": "stair lantern, left"},
    {"pos": [27.5, 36.7], "height": 2.4, "color": warm, "energy": 2.2, "range": 9, "why": "stair lantern, right"},
    {"pos": [221.8, 120.4], "height": 2.0, "color": warm, "energy": 3.4, "range": 14, "why": "monks' cresset"},
    {"pos": [214, 121], "height": 1.6, "color": warm, "energy": 1.4, "range": 6, "why": "waypoint ember (PLACEHOLDER)"},
    {"pos": [180, 194], "height": 7, "color": cold, "energy": 1.6, "range": 10, "why": "dusk through the torn vault"},
] + [
    {"pos": [x, y], "height": 2.2, "color": corpse, "energy": 1.4, "range": 8, "why": f"corpse-light: {why}"}
    for _, x, y, why in witch_lights
]

# Where she feeds: beds of crushed shell and bone [x, y, r], pale under the water, so
# the boss, her mobs and the hero all stand out on the last leg.
shell_beds = [
    [222.5, 134.5, 4.5], [221.6, 140.2, 3.4], [222, 146, 5.0], [204.0, 171.0, 3.6], [220, 152, 5.0], [216, 158, 5.5], [209, 166, 5.0],
    [200, 174, 8.5], [194, 180, 8.5], [206, 178, 7.0], [190, 175, 6.0],
    [189, 186, 5.0], [218.5, 129.5, 4.0],
    # Trodden on through the breach to her nest: a trail, not a floor.
    [185.6, 188.6, 2.8], [182.4, 190.6, 2.0], [181.0, 193.2, 1.9], [178.8, 194.9, 1.7],
    [176.9, 197.0, 1.9],
    # Before the broken ship and by the monks' cell: he was lost there on the run.
    [115.2, 93.6, 2.0], [112.8, 92.0, 1.9], [109.6, 90.8, 1.7], [206.0, 120.6, 1.6], [207.6, 121.0, 1.4],
    # What she drops coming and going over the causeway: he was lost in its weed.
    [173.8, 124.6, 1.8], [176.6, 122.9, 1.6], [179.4, 123.1, 2.0], [182.4, 121.4, 1.7],
    [185.2, 121.5, 2.1], [188.2, 119.6, 1.7], [191.0, 119.5, 1.9], [193.8, 118.0, 1.7],
    [196.8, 118.0, 2.0], [199.8, 117.6, 1.7],
    [202.6, 117.8, 2.1], [205.2, 118.4, 2.1], [208.3, 119.6, 1.6],
    # The monks' own path over the skerry, worn through the turf: he was lost in it.
    [209.4, 118.4, 1.5], [211.4, 117.9, 1.4], [213.4, 118.3, 1.5], [215.2, 119.7, 1.4],
    [216.5, 121.6, 1.5], [217.6, 123.8, 1.5], [218.3, 126.4, 1.7],
    # A ship's ballast is beach shingle from wherever she last lay: hers spilled through the
    # break in her back, pale in the shade of the stern.
    [118.6, 91.6, 2.7], [120.8, 93.8, 2.8], [123.2, 95.6, 2.2],
    # Off the whales' carcasses and below the broken ship: weed and ribs' shade lay on the way.
    [86.6, 72.4, 1.1], [88.0, 73.5, 1.5], [89.6, 75.2, 1.3], [220.3, 138.2, 3.0], [105.8, 87.6, 1.7],
]

obstacles = []
for kind, x, y, yaw, size in PROPS:
    if kind == "currach":
        obstacles += capsule(x, y, yaw, 1.8, 1.0)
    elif kind == "wreck_ribs":
        obstacles += capsule(x, y, yaw, 1.8, 1.4)
    elif kind == "claw":
        obstacles += capsule(x, y, yaw, 2.0 * size, round(1.1 * size, 2))
    elif kind == "saw_horse":
        obstacles += capsule(x, y, yaw, 1.4, 0.7)
    elif kind == "oars":
        obstacles += capsule(x, y, yaw, 1.1, 0.6)
    elif kind == "sledge":
        obstacles += capsule(x, y, yaw, 1.2, 0.85)
    elif kind == "shelter":
        # The tilt lies along its local z; the cold fire is out in front of it.
        obstacles += capsule(x, y, yaw + 90, 1.6, 1.2)
        c, sn = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        obstacles.append([round(x + 2.2 * c, 2), round(y + 2.2 * sn, 2), 0.7])
    elif kind == "egg_cases":
        obstacles += capsule(x, y, yaw, 0.9 * size, round(1.35 * size, 2))
    elif kind in ("crab_shell", "masonry"):
        obstacles.append([x, y, round(1.05 * size, 2)])
    elif kind in SOLID:
        obstacles.append([x, y, SOLID[kind]])
# Round the arena: her nest wall (lair_arena.gd)
nest_beds = []
for line in NEST_WALLS:
    for (x0, y0, _, w0), (x1, y1, _, w1) in zip(line, line[1:]):
        for k in range(3):
            t = k / 3
            nest_beds.append([round(x0 + (x1 - x0) * t, 2), round(y0 + (y1 - y0) * t, 2),
                              round(w0 + (w1 - w0) * t, 2)])
obstacles += nest_beds
obstacles += capsule(193.6, 190.7, 15, 0.75, 1.0) + capsule(182.7, 181.2, 70, 0.75, 1.0)  # the two clutches
obstacles += [[189.9, 190.9, 0.35]] + capsule(199.9, 190.9, 17, 1.7, 0.7)  # a leg's foot, the stern
for _, x, y, yaw, length, beam, _, _ in HULLS:
    obstacles += capsule(x, y, yaw, length / 2 - 0.9, round(beam / 2 + 0.25, 2))
# The broken ship's two halves lie either side of the gap, the stern slewed round
# so its planking shows to the game camera.
ship_stern = capsule(110.7, 97.8, 157, 5.4, 3.0)
ship_bow = capsule(126.3, 86.2, 135, 4.4, 2.5)
obstacles += ship_stern + ship_bow
obstacles += capsule(120.0, 100.7, 55, 2.9, 0.8)  # her mast, where it hangs below his head
obstacles += [[x, y, 0.45] for _, x, y, _ in witch_lights]
obstacles += [[212.8, 121.4, 0.7]]  # the waypoint stone, 3.4 m north of its marker
# In the vault: the moult along the north wall and the hoard on the west, where the torn
# wall leaves both in view.
obstacles += capsule(181.9, 198.4, 6, 2.0, 1.45) + [[174.6, 192.8, 1.9]]

# The gate at the stair's foot: its two footings and the wreckage heaped beside them.
obstacles += [[27.25, 39.49, 0.55], [27.63, 40.45, 0.55], [27.8, 41.48, 0.6], [27.95, 33.94, 0.55]]
obstacles += [[27.87, 33.02, 0.5], [27.6, 31.97, 0.5], [27.13, 30.91, 0.5]]

# The wreckers' slip (lair_landing.gd): the ship on it, the ends of its three balks where
# they come down to the floor, the sorted plunder, and the whale on the shelf way's bank.
slip_ship = capsule(67.2, 67.4, 32, 4.4, 2.2)
slip_whale = capsule(79.2, 72.6, 40, 4.6, 1.5)
slip_heap = capsule(72.3, 65.4, 40, 1.4, 1.2)
obstacles += slip_ship + slip_whale + slip_heap
obstacles += [[65.2, 63.7, 0.9], [69.2, 64.5, 0.6]]
# Up the gully: the whale (lair_gully.gd)
obstacles += [[217.3, 140.6, 1.0], [217.6, 138.2, 1.0], [217.4, 135.6, 1.0], [216.4, 133.2, 1.0]]
obstacles += capsule(216.8, 145.3, 92, 1.9, 1.2)
obstacles += capsule(207.7, 156.7, 45, 2.0, 0.7) + capsule(218.1, 167.1, 45, 1.6, 0.7)

# Scraps of floor between a piece and the rock that no path joins: walkable on paper only.
keep_off = [[72.2, 62.4, 1.0], [55.6, 60.2, 0.9], [57.8, 61.8, 1.0], [74.4, 48.7, 1.5]]
# Round the slip's foot, behind the saw horse (lair_landing.gd).
keep_off += [[67.1, 62.7, 1.1], [64.1, 61.9, 1.1]]
# The way hugged the foot of the bank here, and he was lost against the dark columns.
keep_off += [[216.2, 130.0, 1.7]]
# And under the whale's ribs, on the loose stones at the foot of her bank.
keep_off += [[219.5, 136.8, 1.3], [219.5, 138.8, 1.3], [219.4, 140.8, 1.3]]

z = {
    "_doc": (
        "The Wrack Mother's lair (Act 1, zone 3, the act's boss), one way through (M 2026-12-21): "
        "down Ballywrack's cliff stair, along the basalt shelf under the cliff, through the back of a "
        "broken ship, past the Muster, over the drowned causeway to the monks' skerry (waypoint), up "
        "the flooded gully and into the breach of the dead lighthouse. Written by "
        "tools/world/levels/layouts/act1_wrack_mothers_lair.py; edit that, not this. Built by "
        "tools/world/levels/build_zone.gd with dress_lair.gd. "
        "See docs/world/levels/act1/wrack_mothers_lair/plan.md."
    ),
    "id": "act1_wrack_mothers_lair",
    "display_name": "Wrack Mothers Lair",
    "act": 1,
    "bounds": [-14, -8, 262, 236],
    "cell": 1.0,
    "seed": 1303,
    "climate": "res://data/climate/cold_coast.tres",
    "dresser": "res://tools/world/levels/dress_lair.gd",
    "sea": {"level": LEVEL, "polygon": [
        [4, -90], [8, 0], [22, 14], [38, 24], [54, 32], [68, 40], [84, 49], [100, 60], [114, 71],
        [128, 83], [142, 94], [156, 101], [170, 111], [184, 115], [197, 111.5], [205, 107],
        [210, 102], [220, 101], [230, 106], [235, 117], [233, 128], [234, 140], [232, 153],
        [225, 164], [222, 174], [220, 184], [212, 194], [204, 200], [197, 209], [186, 216],
        [172, 214], [161, 205], [159, 192], [165, 182], [174, 177], [177, 167], [187, 157],
        [200, 154], [211, 149], [215, 139], [210, 131], [202, 125], [195, 122.5], [184, 126],
        [177, 133], [173, 142], [165, 150], [160, 160], [158, 176], [154, 196], [152, 260],
        [152, 330], [330, 330], [330, -90]]},
    "cliff": {"height": 15.0, "ramp": 2.6, "polygon": [
        [-60, 47], [10, 45], [24, 46], [38, 53], [48, 63], [62, 73], [78, 83], [90, 96], [104, 103],
        [114, 113], [122, 122], [132, 129], [140, 137], [150, 145], [156, 155], [151, 176],
        [147, 200], [146, 330], [-60, 330]]},
    "bank": {"max": 0.9, "rise": 0.75},
    "paths": paths,
    "clearings": clearings,
    "pools": pools,
    "togher": togher,
    "markers": {
        "entrance": [27, 36.4], "player_spawn": [31, 38], "waypoint": [212.8, 118.0],
        "exit": [176.6, 197.2], "exit_next_zone": "act2_slieve_morne",
        "exit_opens_after": "p18_wrack_mother"},
    "boss_arena": {"pack": "p18_wrack_mother", "clearing": "breach_arena"},
    "chokepoints": [
        {"pos": [119.5, 93], "label": "ship's broken back 4.2 m", "dx": -170},
        {"pos": [136.4, 106], "label": "wreckers' plank 2.0 m", "dx": 18},
        {"pos": [188, 120], "label": "drowned causeway 4.2 m", "dx": -60},
        {"pos": [223, 141], "label": "gully 6 m", "dx": 18}],
    "packs": [
        {"id": i, "pos": [x, y], "roster": r, "count": n, "tier": t, "radius": rad}
        for i, x, y, r, n, t, rad in packs],
    "landmarks": landmarks,
    "lights": lights,
    "obstacles": obstacles,
    "keep_off": keep_off,
    "lair": {
        "props": PROPS,
        "hulls": HULLS,
        "shell_beds": shell_beds,
        "wreck_beds": ship_stern + ship_bow + slip_ship + slip_whale + slip_heap + nest_beds,
        "nest_walls": NEST_WALLS,
        "nest_sails": NEST_SAILS,
        "nest_gaps": NEST_GAPS,
        "witch_lights": [[i, x, y] for i, x, y, _ in witch_lights],
        "tower": {"outer": 10.5, "inner": 7.2, "height": 21.0, "gash_top": 14.0, "gash_half_angle": 62}},
    "plan_blocked_rgb": [58, 62, 66],
    "plan_legend": [
        [[126, 110, 84], "walkable shelf, causeway, gully (ankle-deep)"],
        [[58, 62, 66], "broken columns and cliff (blocked)"],
        [[20, 26, 40], "sea and tide pools (blocked)"],
        [[150, 112, 70], "crossing: wreckers' plank"]],
    "plan_shapes": [
        {"kind": "ring", "pos": list(TOWER), "r": 10.5, "width": 3.3, "gap_deg": [-107, 17], "label": "dead lighthouse"},
        {"kind": "line", "points": [[24, 46], [38, 53], [48, 63], [62, 73], [78, 83], [90, 96], [104, 103], [114, 113], [122, 122], [132, 129], [140, 137], [150, 145], [156, 155], [151, 176]], "width": 1.2, "label": "basalt cliff 15 m"},
        {"kind": "line", "points": [[108.5, 104], [117.6, 94.9]], "width": 5, "label": ""},
        {"kind": "line", "points": [[121.6, 90.9], [129.6, 82.9]], "width": 4, "label": ""}],
    "preview_shots": [
        ["stair", 38, 40], ["wreckers_landing", 65, 55], ["shelf_way", 83, 67], ["tide_pools", 98, 72],
        ["broken_ship", 119, 92], ["plank", 134, 103.6], ["muster_west", 146, 115], ["muster", 155, 124],
        ["causeway", 184, 121], ["skerry_waypoint", 215, 117], ["gully_head", 222, 132],
        ["gully", 221, 150], ["arena_mouth", 207, 168], ["arena", 199, 176], ["breach", 189, 185],
        ["vault", 180, 193]],
}


def main():
    text = json.dumps(z, indent=1)
    OUT.write_text(text + "\n")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
