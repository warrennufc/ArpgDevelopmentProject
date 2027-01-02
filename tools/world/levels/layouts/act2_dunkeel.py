#!/usr/bin/env python3
"""Writes data/world/levels/act2/dunkeel.json (World & Levels tool, not shipped).

Dunkeel is hand-laid here: every lane, house, pitch and lamp is a placed number.
A script only because the town runs along a mountain ledge at 45 degrees to the
map, so it is far easier to lay it out along the ledge and convert:

    u  metres along the ledge (screen right at the game camera, north-east)
    v  metres out from it (toward the camera, south-east): the cliff is at
       negative v, the gorge at positive v

Run it, then zone_plan.py and build_zone.gd (docs/world/levels/README.md).

References: docs/art/inspiration/2026-12-26-act2-dunkeel (the town in the
crack), docs/art/inspiration/reference/act2-slieve-morne.md ("Dunkeel").
"""

import json
import math
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/world/levels/act2/dunkeel.json"
ORIGIN = (45.0, 65.0)
K = math.sqrt(0.5)


def at(u, v):
    """Plan point (x east, y north) of a place on the ledge."""
    return [round(ORIGIN[0] + K * (u + v), 2), round(ORIGIN[1] + K * (u - v), 2)]


def line(points):
    """Path points [u, v, height, width] to [x, y, height, width]."""
    return [at(u, v) + [h, w] for u, v, h, w in points]


def turned(u, v, deg):
    """A point 6 m in front of (u, v), turned `deg` clockwise from facing the gorge."""
    a = math.radians(deg)
    return at(u - 6.0 * math.sin(a), v + 6.0 * math.cos(a))


# The gorge: the lip under the town, then the far bank, both as (u, v).
NEAR_LIP = [
    (-95, 8.5), (-4, 8.5), (3, 9.5), (5.5, 13), (16.5, 13), (19, 8.5), (24, 7.2), (33, 7.4),
    (37, 11), (44, 12.6), (55, 12.4), (61, 10.5), (65, 7.6), (74, 7.6), (78, 10), (86, 11.6),
    (94, 10.6), (102, 7), (175, 6),
]
FAR_LIP = [(175, 22), (60, 25), (30, 28), (14.5, 29.5), (6, 29.5), (-10, 27), (-95, 24)]

# Where the cliff meets the ledge.
CLIFF_FOOT = [
    (-50, 3), (-8, 2.5), (-3, -1), (0, -7), (8, -9.5), (18, -10.5), (27, -11.6), (36, -13),
    (39, -14.4), (45, -17), (58, -18.5), (64, -15.5), (68, -11.8), (76, -12), (81, -15.0),
    (90, -15.6), (98, -14), (106, -11), (116, -8.5), (140, -6),
]

# Houses: id, u, v of the floor's middle, turn, length, depth, eaves, lit slits, smoke, kind
# of roof (dunkeel_houses.gd): no two that stand together are the same.
HOUSES = [
    ("gate_ward", 2.6, -4.2, -24, 6.0, 4.6, 2.9, 1, True, "crow"),
    ("cold_kitchen", 11.4, -7.0, 17, 7.6, 4.6, 2.7, 0, False, "thatch"),
    ("mine_house", 20.4, -7.2, -18, 7.4, 5.0, 4.9, 2, True, "crow"),
    ("herb_house", 29.0, -7.6, 18, 6.8, 5.0, 3.0, 0, False, "hipped"),
    ("chandlery", 62.6, -11.6, 26, 7.6, 5.4, 4.6, 2, True, "jetty"),
    ("lamp_house", 70.6, -7.8, -18, 7.0, 4.8, 3.0, 0, False, "broken"),
    ("wheel_house", 77.6, -10.2, 20, 5.6, 4.6, 4.4, 1, True, "hoist"),
    ("drying_house", 102.4, -5.6, 24, 6.6, 4.6, 2.8, 1, True, "thatch"),
]

SERVICES = [
    # id, service, u, v, face u, v, open, note, unlocked_by
    ("mine_reeve", "story", 51.4, -10.6, 49.5, -4, True,
     "the mine-reeve who holds the tower's keys and trusts no stranger; the act's story NPC", None),
    ("strongbox", "stash", 45.4, -10.8, 47, -5, True,
     "an iron-bound ore chest chained to the tower's wall: the shared stash", None),
    ("smith", "smith", 38.4, -8.2, 41.5, -4, True,
     "the pick-smith, forge open to the court: mends and sharpens", None),
    ("chandler", "vendor", 60.8, -6.8, 56, -4, True,
     "the oil-chandler behind a barred hatch: buys and sells, and counts every drop", None),
    ("oath_stone", "respec", 58.2, 4.4, 54.0, 5.0, True,
     "the gallowglass oath-stone, where an oath may be unsworn: the respec keeper", None),
    ("cook", "food_buffs", 13.6, -2.4, 12, 3, False,
     "the cold kitchen by the gate: food buffs", "a cook rescued from Barrowdeep"),
    ("herbalist", "life_regen", 27.8, -3.0, 30, 2, False,
     "a shut herb-house with bare drying racks: life regeneration",
     "the herbalist rescued from Slieve Morne"),
    ("lamp_maker", "light_radius", 69.6, -3.3, 67, 1, False,
     "a lamp-bench with no lamp on it: light radius", "the lamp-maker rescued from the old workings"),
    ("fire_keeper", "campfires", 82.6, -8.0, 85, -3, False,
     "a cold cresset by the mine door: campfires in the mines", "the fire-keeper rescued from the old workings"),
]

FOLK = [
    # id, u, v, face u, v, look (dunkeel_folk.gd), more keys. They face the camera (+v) or
    # stand side-on to it: from behind, a figure is only a cone of cloth.
    ("f01_gate_axe", 9.9, -0.8, 11.4, 5, "gate_axe"),
    ("f02_bow_watch", 15.2, -3.4, 12.4, 3, "bow_watch"),
    ("f03_shift_miner", 17.3, -3.0, 13, -0.4, "shift_miner"),
    ("f04_carter", 22.0, 2.9, 26, 3.6, "meal_carter"),
    ("f05_sweeper", 25.2, -3.7, 27.4, -1.4, "sweeper"),
    ("f06_off_shift", 33.4, 3.3, 37, 3.9, "off_shift", {"on_settle": True, "seat_top": 0.505}),
    ("f07_miner", 44.2, -4.5, 42.4, -2.4, "cold_miner"),
    ("f08_miner", 45.2, -2.9, 42.4, -2.2, "fire_miner", {"on_settle": True, "seat_top": 0.505}),
    ("f09_old_hewer", 39.55, -3.3, 42.4, -2.3, "old_hewer", {"on_settle": True, "seat_top": 0.505}),
    ("f10_child", 39.75, -2.5, 42.4, -2.0, "sitting_child", {"on_settle": True, "seat_top": 0.505, "role": "child"}),
    ("f11_oil_warden", 57.6, -8.8, 55, -3, "oil_warden"),
    ("f12_mourner", 56.6, 6.2, 59.0, 6.0, "widow"),
    ("f13_washer", 49.3, 5.7, 49.5, 9, "washer"),
    ("f14_wheelwright", 72.6, 4.5, 74.2, 5.2, "wheelwright"),
    ("f15_ore_breaker", 82.4, 4.2, 83.2, 4.9, "ore_breaker"),
    ("f16_ore_sorter", 84.3, 3.9, 83.7, 5.2, "ore_sorter"),
    ("f17_windlass_hand", 89.53, -7.61, 88.57, -7.87, "windlass_hand"),
    ("f18_adit_guard", 95.4, -8.8, 93, -2, "adit_guard"),
    ("f19_windlass_mate", 90.13, -9.83, 89.17, -10.09, "windlass_mate"),
    ("f20_buddler", 87.6, 0.1, 85.6, 0.5, "buddler"),
    ("f21_tub_pusher", 91.79, 1.47, 90.6, 2.1, "tub_pusher"),
    ("f22_ore_carrier", 80.4, 2.6, 82.6, 4.0, "ore_carrier"),
    ("f23_oil_buyer", 61.4, -3.4, 60.0, -3.0, "oil_buyer"),
    ("f24_water_carrier", 36.8, 4.4, 34.4, 5.6, "water_carrier"),
    ("f25_tub_boy", 94.2, 3.0, 92, 5.0, "tub_boy", {"role": "child"}),
]

SIT = ("off_shift", "fire_miner", "old_hewer", "sitting_child")
KNEEL = ("widow", "ore_breaker", "ore_sorter")

# Who keeps each open pitch (dunkeel_folk.gd). The strongbox keeps itself.
KEEPERS = {"mine_reeve": "mine_reeve", "smith": "pick_smith", "chandler": "oil_chandler",
           "oath_stone": "oath_keeper"}

# Props: kind, u, v, turn, size, radius it blocks (0 = off the floor or flat).
PROPS = [
    ("fallen_drum", 15.8, 5.7, 0, 1.0, 2.3), ("cresset_post", 6.4, 4.8, 0, 1.0, 0.4), ("barrels", 6.6, -1.6, 0, 1.0, 0.9),
    ("sled", 17.4, 4.6, 70, 1.0, 1.0), ("timber_stack", 21.6, 5.2, 90, 1.0, 0.0),
    ("cart", 25.8, 2.6, 84, 1.0, 1.2), ("ore_heap", 29.4, 5.0, 0, 0.8, 0.0),
    ("bench", 33.4, 3.3, 260, 1.0, 0.9), ("dry_rack", 31.8, -3.8, 10, 1.0, 0.0),
    ("woodpile", 24.8, -5.6, 0, 1.0, 0.0), ("barrels", 16.4, -4.8, 0, 1.0, 0.0),
    ("lamp_post", 19.0, -2.6, 0, 1.0, 0.35), ("lamp_post", 34.8, 3.4, 0, 1.0, 0.35),
    ("anvil", 37.6, -6.4, 20, 1.0, 0.5), ("trough", 40.8, -9.4, 15, 1.0, 0.7),
    ("tool_rack", 33.6, -6.2, 0, 1.0, 0.9),
    ("bench", 45.2, -2.9, 76, 1.0, 0.9), ("bench", 39.6, -2.9, 282, 1.0, 0.9),
    ("crate_stack", 48.4, -11.6, 0, 1.0, 0.0), ("oil_jars", 57.0, -10.2, 0, 1.0, 1.0),
    ("oil_jars", 62.4, -6.4, 30, 0.8, 0.0), ("wash_line", 48.6, 8.2, 0, 1.0, 0.0),
    ("tub", 49.4, 6.6, 0, 1.0, 0.6), ("lamp_post", 52.6, 6.6, 0, 1.0, 0.35),
    ("well", 39.2, 5.0, 0, 1.0, 1.1), ("woodpile", 53.6, 8.6, 180, 1.0, 0.0),
    ("ore_heap", 45.0, 8.8, 0, 0.7, 0.0), ("grave_slabs", 60.8, 6.6, 0, 1.0, 0.0),
    ("lamp_bench", 69.8, -4.5, 0, 1.0, 0.0), ("lamp_post", 65.0, -3.8, 0, 1.0, 0.0),
    ("barrels", 74.4, -5.2, 0, 1.0, 0.0), ("cog_stack", 74.2, 4.8, 0, 1.0, 0.0),
    ("cold_cresset", 81.8, -9.2, 0, 1.0, 0.5), ("buffer_stop", 88.4, 3.5, 60, 1.0, 0.9), ("ore_cart", 90.6, 2.1, 62, 1.0, 1.0),
    ("ore_heap", 92.6, 5.4, 0, 1.3, 2.0), ("ore_heap", 79.0, 7.0, 0, 1.0, 0.0),
    ("ore_sorting", 83.2, 4.9, 0, 1.0, 0.8), ("dead_ember", 96.4, 0.6, 0, 1.0, 1.2),
    ("dead_ember", 88.6, 8.4, 40, 0.7, 0.8), ("timber_stack", 96.8, 3.6, 70, 1.0, 0.0),
    ("pit_props", 79.6, -8.2, 0, 1.0, 1.0), ("lamp_post", 77.4, 3.4, 0, 1.0, 0.35),
    ("lamp_post", 97.6, -3.2, 0, 1.0, 0.0), ("timber_stack", 3.4, 6.2, 20, 0.8, 0.0),
    ("road_cairn", 14.4, 37.0, 0, 1.0, 0.0), ("lamp_post", 13.4, 31.6, 0, 1.0, 0.0),
    ("tramway", 93.0, -5.6, 0, 1.0, 0.0), ("plank_floor", 83.2, 5.0, 8, 1.0, 0.0), ("buddle", 85.6, 0.6, 0, 1.0, 1.5),
    ("kibbles", 82.8, -4.9, 10, 1.0, 1.0),
    ("kibbles", 96.2, -5.0, 200, 1.0, 1.0), ("dead_ember", 98.4, -8.0, 80, 1.0, 0.0),
]

# Rooms cut in the cliff above the roofs: u, height above the ledge, lit.
DWELLINGS = [(15.6, 5.6, 1), (33.0, 6.2, 0), (44.4, 5.6, 1), (66.6, 6.6, 1), (84.0, 5.4, 1), (100.4, 5.6, 1)]

# Winter trees on the far bank: kind, u, v. They stand in groups, big over small, and none
# hides the road: one H metres tall covers 1.41 H of ground up-screen of it (toward lower v).
TREES = [
    # Left of the road, by the gorge.
    ("pine", 1.6, 36.5), ("pine_mid", -1.2, 33.8), ("pine_young", 4.0, 38.4), ("pine", -3.2, 40.5),
    ("pine_young", -0.8, 42.4), ("pine_mid", -6.8, 36.4), ("pine_mid", -7.8, 42.6), ("birch", 3.8, 42.6),
    ("birch", 2.6, 44.2), ("thorn", 6.2, 33.4), ("thorn", 4.9, 34.8), ("thorn", -7.0, 32.2),
    ("birch", -9.4, 37.0), ("pine", -11.6, 33.8), ("pine", -12.0, 41.0),
    # Left, toward the camera.
    ("pine", 5.2, 49.0), ("pine_young", 2.5, 50.2), ("pine_young", 7.6, 50.6), ("pine_mid", 0.6, 52.4),
    ("thorn", 7.2, 45.0), ("birch", -5.2, 46.6), ("pine", -4.0, 51.6), ("pine_mid", 7.8, 60.2),
    ("pine", 3.2, 61.5), ("pine", -2.6, 59.4), ("birch", 5.8, 56.2), ("thorn", 12.6, 59.8),
    ("pine_young", 10.4, 62.0),
    # Right of the road, by the gorge.
    ("thorn", 19.4, 33.0), ("thorn", 18.2, 34.4), ("pine_mid", 22.6, 32.4), ("birch", 22.4, 37.4),
    ("birch", 20.8, 38.6), ("pine", 27.6, 36.0), ("pine_young", 25.2, 34.4), ("pine_young", 25.4, 38.2),
    ("pine_mid", 30.4, 34.0), ("rowan", 31.6, 32.4), ("pine", 33.0, 41.0), ("pine", 36.6, 35.2),
    # Right, toward the camera.
    ("pine", 24.8, 44.0), ("pine_young", 22.4, 45.4), ("pine_young", 27.2, 46.0), ("pine_mid", 28.8, 42.6),
    ("thorn", 21.0, 44.6), ("thorn", 20.2, 46.0), ("birch", 29.6, 49.4), ("birch", 31.4, 50.6),
    ("pine", 33.6, 55.0), ("pine_mid", 30.2, 57.6), ("pine_young", 27.6, 55.4), ("thorn", 25.4, 51.6),
    ("pine", 37.6, 47.6), ("thorn", 17.8, 38.8), ("pine_young", 19.8, 42.2),
    ("pine", 29.0, 62.0), ("thorn", 26.0, 60.0),
]

# Parapet along the lip: u0, v0, u1, v1, height.
WALLS = [
    (-10.0, 2.6, -4, 7.4, 2.2), (-4, 7.4, 3.0, 8.4, 2.2), (18.4, 7.4, 25, 6.0, 1.0), (25, 6.0, 33, 6.2, 1.0),
    (33, 6.2, 37, 9.7, 1.0), (37, 9.7, 44, 11.2, 1.0), (44, 11.2, 55, 11.0, 1.0),
    (55, 11.0, 61, 9.3, 1.0), (61, 9.3, 65, 6.4, 1.0), (65, 6.4, 67.0, 6.3, 1.0),
    (74.4, 6.3, 78, 8.6, 1.0), (78, 8.6, 86, 10.2, 1.0), (86, 10.2, 94, 9.2, 1.0),
    (94, 9.2, 101, 6.0, 1.0),
]

LANDMARKS = [
    ("gatehouse", 11.0, 10.4, "crack_gate", "the gate at the bridge's end: two drums, a raised portcullis"),
    ("oil_fire", 42.4, -2.4, "guarded_fire", "the one open fire the reeve allows, caged and watched", 1.0),
    ("tower_house", 51.4, -17.0, "tower_house", "the constable's tower house; the reeve keeps its keys now"),
    ("forge", 36.2, -9.4, "forge", "the pick-smith's open forge under a slate lean-to"),
    ("oath_stone_rock", 59.6, 6.0, "oath_stone", "the gallowglass oath-stone with its two footprints", 0.8),
    ("chest_strongbox", 45.4, -12.0, "strongbox", "the stash: an ore chest on chains"),
    ("frozen_wheel", 70.4, 11.3, "water_wheel", "the ore-stamp's wheel, frozen since the beacon went out"),
    ("launder", 66.8, -11.0, "launder", "the timber launder over the lane, hung with ice"),
    ("windlass", 86.6, -9.6, "headframe", "the old shaft's headframe and windlass", 1.7),
    ("adit", 93.2, -14.6, "adit", "the ember mine's iron door: the way on, guarded from this side"),
]


def lit(energy, reach, why, u, v, height, colour=(1.0, 0.6, 0.27)):
    return {"pos": at(u, v), "height": height, "color": list(colour), "energy": energy, "range": reach, "why": why}


LAMP_POSTS = [p for p in PROPS if p[0] == "lamp_post"]

z = {
    "_doc": "Dunkeel (Act 2 hold and town) layout. A town hub, not a combat zone: no packs, exempt from the linear "
            "rule (README 'Towns'). A mining town on a ledge in a mountain crack, river gorge in front and cliff "
            "behind: the bridge and gate, a lane of shuttered houses, the court under the constable's tower house "
            "(waypoint), the lane past the frozen wheel, the mine yard, and the iron door into the ember mines. "
            "Plan coordinates in metres: x east, y north; Godot is Vector3(x, h, -y). Path points are "
            "[x, y, height, width]. Generated by tools/world/levels/layouts/act2_dunkeel.py: edit that, not this. "
            "docs/world/levels/act2/dunkeel/plan.md explains every feature.",
    "id": "act2_dunkeel",
    "display_name": "Dunkeel",
    "act": 2,
    "bounds": [6, 6, 136, 172],
    "cell": 1.0,
    "plan_px": 8,
    "seed": 2314,
    "climate": "res://data/climate/frost.tres",
    "dresser": "res://tools/world/levels/dress_dunkeel.gd",
    "bank": {"rise": 0.3, "max": 0.8},
    "sea": {"level": 0.0, "polygon": [at(u, v) for u, v in NEAR_LIP + FAR_LIP]},
    "paths": [
        {"name": "bridge_road", "main": True, "points": line(
            [(17, 52, 8.6, 5), (12.5, 42, 8.6, 4.6), (11, 34, 8.7, 4.2), (11, 30.5, 8.7, 3.6)])},
        {"name": "bridge_and_gate", "main": True, "points": line(
            [(11, 30.5, 8.7, 3.4), (11, 13.5, 10.0, 3.4), (11, 6, 10.0, 3.6)])},
        {"name": "shutter_lane", "main": True, "points": line(
            [(14, 1.8, 10.0, 7.0), (24, 0.6, 10.2, 6.8), (34, 0.2, 10.5, 7.0), (40, -1.0, 10.6, 8)])},
        {"name": "wheel_lane", "main": True, "points": line(
            [(58, -1.0, 10.8, 8), (66, 0.6, 11.0, 6.6), (75, 0.4, 11.2, 6.8), (82, -1, 11.4, 8)])},
        {"name": "mine_door", "main": True, "points": line(
            [(91, -5, 11.4, 6), (93, -10, 11.4, 4.6), (93.2, -15.4, 11.4, 3.6)])},
    ],
    "clearings": [
        {"name": "gate_yard", "center": at(11, 2.6), "radii": [6.4, 6.4], "height": 10.0},
        {"name": "court_west", "center": at(43, -2), "radii": [9, 9], "height": 10.6},
        {"name": "court_east", "center": at(53.6, -1.6), "radii": [9.6, 9.6], "height": 10.7},
        {"name": "mine_yard", "center": at(86.4, -1.4), "radii": [10, 10], "height": 11.4},
    ],
    "pools": [],
    "togher": [{"name": "gate_bridge", "from": at(11, 31), "to": at(11, 12), "width": 3.4, "slope": True, "clear_mist": False}],
    "markers": {
        "entrance": at(12.8, 43), "player_spawn": at(11.8, 38.5), "waypoint": at(49, -2.2),
        "exit": at(93.2, -13.2), "exit_next_zone": "act2_ember_mines",
    },
    "chokepoints": [],
    "packs": [],
    "town": {
        "_doc": "open = there on first arrival; false = a cold, dark pitch that lights up when that survivor is "
                "rescued (story: 'the town grows as you help it'). PROPOSED roles; Story names them, Design sets the boons.",
        "services": [
            dict({"id": i, "service": s, "pos": at(u, v), "face": at(fu, fv), "open": o, "note": n},
                 **({"unlocked_by": by} if by else {}),
                 **({"look": KEEPERS[i]} if i in KEEPERS else {}))
            for i, s, u, v, fu, fv, o, n, by in SERVICES
        ],
        "folk": [
            dict({"id": i, "pos": at(u, v), "face": at(fu, fv), "look": look, "role": look,
                  "pose": "sit" if look in SIT else "kneel" if look in KNEEL else "stand"}, **(more[0] if more else {}))
            for i, u, v, fu, fv, look, *more in FOLK
        ],
    },
    "dunkeel": {
        "_doc": "Dresser data (dress_dunkeel.gd). cabins: pos is the middle of the floor, face a point the door looks "
                "at, size [length, depth], eaves height, slits = how many amber slits show (0 = a dark, shut house), "
                "roof = its kind (dunkeel_houses.gd). "
                "cliff: the line where the mountain meets the ledge. "
                "lip, far_lip: the two edges of the gorge. props: kind, pos, face, size. walls: the "
                "parapet on the gorge's lip, [x0, y0, x1, y1, height]. "
                "dwellings: rooms cut in the cliff, [metres along the ledge, metres up, lit]. trees: [kind, x, y].",
        "frame": {"origin": list(ORIGIN), "along_deg": 45},
        "cliff": [at(u, v) for u, v in CLIFF_FOOT],
        "lip": [at(u, v) for u, v in NEAR_LIP],
        "far_lip": [at(u, v) for u, v in reversed(FAR_LIP)],
        "cabins": [
            {"id": i, "pos": at(u, v), "face": turned(u, v, t), "size": [l, w], "eaves": e, "slits": n,
             "lit": n > 0, "smoke": sm, "roof": roof}
            for i, u, v, t, l, w, e, n, sm, roof in HOUSES
        ],
        "dwellings": [list(q) for q in DWELLINGS],
        "trees": [[k] + at(u, v) for k, u, v in TREES],
        "walls": [at(a, b_) + at(c, d) + [h] for a, b_, c, d, h in WALLS],
        "props": [{"kind": k, "pos": at(u, v), "face": turned(u, v, t), "size": s} for k, u, v, t, s, _ in PROPS],
    },
    "landmarks": [
        dict({"id": q[0], "pos": at(q[1], q[2]), "kind": q[3], "note": q[4]}, **({"block": q[5]} if len(q) > 5 else {}))
        for q in LANDMARKS
    ],
    "lights": [
        lit(3.4, 13, "the caged oil fire", 42.4, -2.4, 1.6),
        lit(2.6, 9, "the forge", 36.2, -7.8, 1.4),
        lit(2.2, 9, "gate cresset", 7.0, 12.0, 6.0),
        lit(1.4, 6, "waypoint ember (PLACEHOLDER)", 49, -2.2, 1.6),
        lit(2.2, 9, "the adit's door lamps", 93.2, -12.2, 2.6),
    ],
    "plan_blocked_rgb": [78, 82, 92],
    "plan_legend": [
        [[126, 110, 84], "walkable lane, court and yard"],
        [[78, 82, 92], "rock, snow, house plots (blocked)"],
        [[20, 26, 40], "the gorge, river 9 to 11 m below"],
    ],
    "preview_shots": [
        ["entrance", *at(12, 40)], ["bridge", *at(11, 24)], ["gate", *at(11, 9)],
        ["gate_yard", *at(12, 2)], ["shutter_lane", *at(26, 0.4)], ["court_west", *at(41, -5.4)],
        ["court", *at(50, -4)], ["court_east", *at(56, 0)], ["wheel_lane", *at(69, 0.6)],
        ["mine_yard", *at(84, -1)], ["ore_floor", *at(86, 2.6)], ["mine_door", *at(93, -8)],
    ],
}

# The navmesh keeps clear of everything solid that stands on the floor.
wx, wy = z["markers"]["waypoint"]
z["obstacles"] = [[wx, round(wy + 3.4, 2), 0.5]] + [at(u, v) + [r] for _, u, v, _, _, r in PROPS if r > 0]

# The shortest way hugs the gate's right-hand drum, whose top would hide him: off its corner.
z["keep_off"] = [at(12.9, 7.6) + [0.45]]

with open(OUT, "w") as f:
    json.dump(z, f, indent=1)
    f.write("\n")
print("wrote", OUT, "services", len(SERVICES), "folk", len(FOLK), "props", len(PROPS))
