#!/usr/bin/env python3
"""Writes data/world/levels/act3/kilfarrow.json (World & Levels tool, not shipped).

Kilfarrow is hand-laid here: every house, wall, stall, lamp and person is a placed
number. A script only so the town can be laid out from its own gate (0, 0), as in
the concept pack, and so solid things land in the navmesh's obstacle list too:

    x  metres east of the gate passage
    y  metres north of it: the road is at negative y, the abbey at positive y

Run it, then zone_plan.py and build_zone.gd (docs/world/levels/README.md).

References: docs/art/inspiration/2026-12-21-act3-kilfarrow-abbey-town (the gate,
the market street) and docs/art/inspiration/reference/act3-doirewood.md.
"""

import json
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/world/levels/act3/kilfarrow.json"
GATE = (70.0, 75.0)


def at(x, y):
    """A place in the town as a plan point (x east, y north)."""
    return [round(GATE[0] + x, 2), round(GATE[1] + y, 2)]


def line(points):
    """Path points [x, y, height, width] in plan metres."""
    return [at(x, y) + [h, w] for x, y, h, w in points]


# Houses: id, x, y of the floor's middle, the point the front looks at, [front, depth],
# eaves, front ("eaves" or "gable" to the street), roof, limewash, lit windows, smoke.
HOUSES = [
    # The street's west side: whole fronts, lamplit.
    ("gate_ward", -9.6, 9.4, (0, 9.4), 7.0, 6.6, 4.5, "eaves", "slate", "ochre", 3, True),
    ("chandlers_house", -9.8, 16.9, (0, 16.9), 6.8, 6.4, 4.9, "gable", "thatch", "rose", 3, True),
    # The market place, west and north.
    ("long_thatch", -21.6, 27.2, (-10, 27.2), 9.0, 6.6, 4.6, "eaves", "thatch", "white", 3, True),
    ("white_gable", -10.4, 44.0, (-10.4, 30), 6.8, 7.6, 4.8, "gable", "thatch", "ochre", 3, True),
    ("grey_gable", 10.0, 44.0, (10.0, 30), 7.0, 7.6, 5.0, "gable", "slate", "white", 2, True),
    ("corner_house", 19.4, 42.4, (14.0, 30), 7.4, 6.8, 4.4, "eaves", "thatch", "rubble", 1, False),
    # East of the market: seen over the yards, from behind.
    ("east_house", 28.0, 31.0, (40, 31.0), 8.4, 6.6, 3.7, "eaves", "slate", "grey", 1, True),
    ("tanners_house", 28.6, 20.0, (28.6, 8), 7.8, 6.6, 3.6, "eaves", "thatch", "ochre", 2, True),
    ("wall_house", 24.0, 8.0, (24.0, -4), 7.6, 6.0, 3.4, "eaves", "thatch", "rubble", 0, False),
    # Back plots, only their roofs in view.
    ("back_1", -22.0, 8.0, (-22.0, -4), 8.4, 6.2, 3.6, "eaves", "thatch", "grey", 1, True),
    ("back_2", -22.6, 17.0, (-10, 17.0), 7.6, 6.0, 3.6, "eaves", "slate", "rubble", 0, False),
    ("back_3", -33.0, 12.5, (-20, 12.5), 8.0, 6.2, 3.6, "eaves", "thatch", "ochre", 1, False),
    ("back_4", -35.0, 24.0, (-20, 24.0), 8.4, 6.4, 3.8, "eaves", "slate", "white", 0, False),
    ("back_5", 38.0, 11.0, (38.0, 0), 8.0, 6.2, 3.4, "eaves", "thatch", "white", 1, True),
]

SERVICES = [
    # id, service, x, y, face x, y, open, note, unlocked_by
    ("almoner", "story", -4.2, 39.6, -1, 31, True,
     "the old lay brother who kept the abbey's alms gate and will not leave it; the act's story NPC", None),
    ("parish_chest", "stash", 7.6, 29.6, 3, 28, True,
     "the parish chest, iron-bound, chained to the market cross: the shared stash", None),
    ("smith", "smith", -12.2, 33.4, -7, 30, True,
     "a farrier's open forge at the corner of the market", None),
    ("mercer", "vendor", 6.0, 36.2, 1, 31, True,
     "a mercer under a woad awning: buys and sells", None),
    ("rag_wife", "respec", 12.6, 24.6, 5, 27, True,
     "the keeper of the old hawthorn, where a vow tied in rag may be untied: the respec keeper", None),
    ("cook", "food_buffs", -12.8, 30.9, -7, 28, False,
     "a cold bread oven and a scoured pot: food buffs", "a cook rescued from Doirewood"),
    ("herbalist", "life_regen", 9.4, 18.8, 4, 20, False,
     "a physic bench under bare drying lines: life regeneration", "the infirmarian rescued from Doirewood"),
    ("lamp_maker", "light_radius", -4.6, 13.2, 1, 14, False,
     "a wax chandler's bench with no candle on it: light radius", "the chandler rescued from the abbey"),
    ("fire_keeper", "campfires", 4.4, 40.8, 1, 36, False,
     "a cold brazier beside the barricade: campfires in the abbey", "the fire-keeper rescued from the abbey"),
]

# Who each open service's keeper is (kilfarrow_folk.gd). The parish chest keeps itself.
KEEPERS = {"almoner": "almoner", "smith": "farrier", "mercer": "mercer", "rag_wife": "rag_wife"}

FOLK = [
    # id, x, y, face x, y, pose, role, look (kilfarrow_folk.gd), then what is special:
    # another "mantle", or a bench they sit on ("on_settle", its top "seat_top").
    ("f01_kern", 4.2, -14.4, 0, -24, "stand", "gate_watch", "road_kern"),
    ("f02_gate_watch", -3.4, 6.0, 2, 3, "stand", "gate_watch", "gate_guard"),
    ("f03_pyre_keeper", 7.9, -24.7, 10.8, -23.2, "stand", "pyre_keeper", "pyre_keeper"),
    ("f04_carter", 3.4, 9.4, 1, 4, "stand", "carter", "turf_carrier"),
    ("f05_wife", -4.4, 17.6, 1, 15, "stand", "townsfolk", "sweeper"),
    ("f06_mourner", 6.8, 15.0, 7.6, 13.2, "kneel", "mourner", "widow"),
    ("f07_mourner", 8.4, 15.8, 8.0, 12.6, "stand", "mourner", "keener"),
    ("f08_well_girl", -6.2, 25.2, 0, 21, "stand", "townsfolk", "water_carrier"),
    ("f09_child", -6.2, 28.9, -9.6, 33.4, "stand", "child", "child"),
    ("f10_refugee", 13.6, 31.0, 15.4, 32.4, "sit", "refugee", "warmer"),
    ("f11_refugee", 15.7, 34.2, 15.4, 32.4, "sit", "refugee", "nurse"),
    ("f12_refugee", 13.2, 33.4, 16.0, 31.4, "sit", "refugee", "harper"),
    ("f13_refugee", 17.8, 31.3, 15.4, 32.4, "stand", "refugee", "supper"),
    ("f14_child", 14.4, 33.9, 15.4, 32.4, "sit", "child", "sitting_child"),
    ("f15_buyer", 3.4, 35.0, 6.0, 36.2, "stand", "townsfolk", "buyer"),
    ("f16_pilgrim", 3.0, 29.4, 5.6, 31.0, "kneel", "pilgrim", "pilgrim"),
    ("f17_kern", -2.8, 43.6, 0, 40, "stand", "gate_watch", "axeman"),
    ("f18_kern", 2.6, 43.2, 0, 47, "stand", "gate_watch", "alms_guard"),
    ("f19_old_man", -5.5, 10.0, 0, 8, "sit", "townsfolk", "bench_elder", {"on_settle": True, "seat_top": 0.485}),
    ("f20_stall_wife", -9.0, 36.7, -4, 32, "stand", "townsfolk", "greens_wife"),
    ("f21_gravedigger", 10.3, 15.3, 6, 10, "stand", "gravedigger", "gravedigger"),
    ("f22_mother", 3.4, 20.8, 2.6, 12, "stand", "townsfolk", "mother"),
    ("f23_child", 4.02, 20.75, 3.2, 12, "stand", "child", "led_child"),
    ("f24_gossip", -5.5, 9.1, -1, 9.6, "sit", "townsfolk", "gossip", {"on_settle": True, "seat_top": 0.485}),
    ("f25_pewterer", 9.6, 36.3, 7, 30, "stand", "townsfolk", "pewterer"),
]

# Props: kind, x, y, yaw (degrees anticlockwise, 0 = along x), size, [x, y, r] holes
# the navmesh leaves round it, relative to the prop (empty: it stands off the floor).
ONE = [[0, 0, 0.9]]
POST = [[0, 0, 0.35]]
PROPS = [
    # The pasture: the wood's edge to the bridge.
    ("chevaux", -7.4, -17.6, 8, 4.6, [[-1.4, 0, 0.8], [0, 0, 0.8], [1.4, 0, 0.8]]),
    ("chevaux", 7.4, -15.1, -14, 4.2, [[-1.3, 0, 0.8], [0, 0, 0.8], [1.3, 0, 0.8]]),
    ("chevaux", -12.6, -21.0, 38, 4.0, [[-1, -0.8, 0.8], [0, 0, 0.8], [1, 0.8, 0.8]]),
    ("pyre", 10.8, -23.4, 0, 0, [[0, 0, 2.2]]),
    ("gibbet", -11.4, -15.6, 20, 0, [[0, 0, 0.6]]),
    ("high_cross", -9.6, -28.4, 24, 0, ONE),
    ("broken_cart", 5.6, -29.4, 152, 0, [[-0.8, 0, 1.1], [0.8, 0, 1.1]]),
    ("lantern_post", 2.8, -14.6, 0, 0, POST),
    ("sacks", 8.2, -28.0, 0, 0, [[0, 0, 0.8]]),
    ("lantern_post", -10.4, -36.4, 0, 0, POST),
    # Up-screen of the road and off it: a step from his feet its light made the ground as pale as he is.
    ("lantern_post", -9.4, -25.4, 0, 0, POST),
    ("fallen_merlon", -14.6, -14.0, 0, 0, []),
    ("fallen_merlon", 12.8, -14.6, 50, 0, []),
    # The street.
    ("turf_cart", 5.0, 7.4, 82, 0, [[0, -0.9, 0.9], [0, 0.6, 0.9]]),
    ("casks", -5.2, 5.0, 0, 0, ONE),
    ("casks", 6.4, 5.2, 40, 0, []),
    ("biers", 7.6, 13.0, 90, 0, [[0, -0.9, 1.1], [0, 0.9, 1.1]]),
    ("lantern_post", 4.7, 15.4, 180, 0, POST),
    ("lantern_post", -5.3, 21.6, 0, 0, POST),
    ("bench", -5.5, 9.6, 90, 0, [[0, -0.5, 0.45], [0, 0.5, 0.45]]),
    ("wax_bench", -5.4, 13.2, 90, 0, []),
    ("sign", -6.4, 16.9, 0, 0, []),
    ("physic_bench", 10.6, 18.0, -20, 0, [[0, 0, 1.2]]),
    ("herb_beds", 14.6, 17.6, 0, 0, []),
    # The market place.
    ("stall", 7.4, 38.0, 0, 0, [[-1.2, 0, 0.9], [0, 0, 0.9], [1.2, 0, 0.9]]),
    ("stall", 11.6, 37.6, 0, 3, [[-1.2, 0, 0.9], [0, 0, 0.9], [1.2, 0, 0.9]]),
    ("stall", -10.6, 38.6, 0, 1, [[-1.2, 0, 0.9], [0, 0, 0.9], [1.2, 0, 0.9]]),
    ("well", -8.6, 27.4, 20, 0, [[0, 0, 1.4]]),
    ("bench", -14.6, 25.4, 90, 0, [[0, -0.5, 0.45], [0, 0.5, 0.45]]),
    ("bread_oven", -15.2, 32.4, 0, 0, [[0, 0, 1.4]]),
    ("cook_fire", 15.4, 32.4, 0, 0, [[0, 0, 1.1]]),
    ("lean_to", 19.6, 34.4, 0, 0, []),
    # A body's width and more between it and the fire: a hero who leaps in can walk out.
    ("bench", 15.4, 29.3, 8, 0, [[-0.5, 0, 0.45], [0.5, 0, 0.45]]),
    # Behind the almoner and 6 m from the hero: nearer, its light and its image in the wet hid him.
    ("lantern_post", -6.95, 42.9, 0, 0, POST),
    ("lantern_post", 5.4, 23.6, 0, 0, POST),
    ("lantern_post", -14.6, 28.4, 0, 0, POST),
    # Waiting to be shod: it was a handcart here.
    ("pony", -9.4, 33.4, 100, 0, [[-0.8, 0, 0.8], [0, 0, 0.8], [0.8, 0, 0.8]]),
    # Hard against the stall: a body's width of floor behind them shut a leaping hero in.
    ("crates", 10.4, 35.8, 10, 0, ONE),
    ("casks", 13.8, 38.2, 0, 0, []),
    ("sacks", 5.0, 38.4, 30, 0, []),
    ("turf_rick", 18.8, 24.6, 80, 0, []),
    ("timber_stack", 19.6, 19.8, 14, 0, []),
    ("wash_line", 17.6, 28.4, -45, 6.0, []),
    ("wash_line", 17.0, 13.6, 45, 5.0, []),
    ("sheep", 20.4, 27.0, 30, 0, []),
    ("sheep", 21.6, 28.4, 100, 0, []),
    ("stocks", -11.4, 23.6, 30, 0, [[0, 0, 0.9]]),
    # Underfoot, and what a market leaves standing about.
    ("gutter", 2.4, 13.4, 0, 0, []),  # its line is GUTTER
    ("flags", -5.4, 9.4, 90, 6.6, []),
    ("flags", -5.6, 17.0, 90, 6.4, []),
    ("flags", -10.4, 39.3, 0, 6.4, []),
    ("flags", 10.2, 39.2, 0, 7.0, []),
    ("flags", -16.4, 27.6, 90, 8.6, []),
    ("straw", 4.0, 9.8, 20, 1.7, []),
    ("straw", -10.8, 21.6, 0, 2.0, []),
    ("straw", 12.2, 29.0, 30, 1.8, []),
    ("straw", -9.4, 34.4, 70, 1.6, []),
    ("hens", -12.0, 29.8, 0, 0, []),
    ("hens", 14.6, 22.2, 0, 0, []),
    ("trough", -10.8, 25.0, 20, 0, [[-0.5, 0, 0.6], [0.5, 0, 0.6]]),
    ("baskets", -7.6, 37.4, 0, 0, [[0, 0, 0.6]]),
    ("baskets", -10.6, 35.9, 40, 0, [[0, 0, 0.6]]),
    ("baskets", 4.4, 35.4, 80, 0, [[0, 0, 0.6]]),
    ("crates", -6.6, 32.8, -20, 0, ONE),
    ("timber_stack", -13.6, 21.4, 80, 0, []),
    ("stall", -3.8, 33.0, 32, 1, [[-1.0, -0.6, 0.9], [0, 0, 0.9], [1.0, 0.6, 0.9]]),
    # The alms gate and what holds it shut.
    ("cart_on_side", -4.0, 45.4, 8, 0, [[0, 0, 1.3]]),
    ("cart_on_side", 4.2, 45.2, 172, 0, [[0, 0, 1.3]]),
    ("casks", 5.6, 42.6, 0, 0, ONE),
    ("sacks", -2.6, 45.2, 0, 0, [[0, 0, 0.5]]),
    ("cold_brazier", 5.4, 40.2, 0, 0, [[0, 0, 0.6]]),
    # On the straw, out of the gap between the people at the fire (it closed a pocket).
    ("hound", 12.2, 29.2, 60, 0, [[0, 0, 0.5]]),
    # Fills a scrap of floor the fire and the stalls had closed in: no path led there.
    ("handcart", 13.5, 35.8, 14, 0, [[-0.7, 0, 0.9], [0.7, 0, 0.9]]),
]

# Low yard walls, [x0, y0, x1, y1, height]: they part the yards from the street and
# never stand tall enough to hide it.
YARD_WALLS = [
    (13.4, 3.6, 13.4, 14.4, 1.1), (13.4, 14.8, 24.0, 14.8, 1.1), (13.4, 21.2, 23.4, 21.2, 1.0),
    (22.6, 21.4, 22.6, 37.6, 1.1), (-15.8, 4.0, -15.8, 13.4, 1.4), (-27.6, 3.4, -27.6, 21.4, 1.3),
    (-16.4, 21.8, -27.4, 21.8, 1.4),
    # Shuts the gap between the gate tower and the first house: the yards behind have no
    # way back to the street (#273). Too tall to see over.
    (-5.5, 1.0, -6.3, 5.95, 2.3),
]

# The Abbess's briar: x, y where a cane roots, the way it heaves (dx, dy), reach, blooms.
BRIAR = [
    (-15, 50.4, 0.6, -1, 8.5, 1), (-11.6, 51, -0.3, -1, 9.0, 1), (-7.6, 50.2, 0.4, -1, 8.0, 1),
    (-4.6, 50.6, 0.1, -1, 7.4, 1), (-2.0, 50.4, 0.9, -0.6, 6.6, 1), (2.4, 50.4, -0.8, -0.7, 6.6, 1),
    (4.8, 50.8, 0.0, -1, 7.6, 1), (7.8, 50.2, 0.5, -1, 8.6, 1), (12.0, 51.0, -0.2, -1, 9.4, 1),
    (16.6, 50.4, 0.4, -1, 9.0, 1), (21.0, 51.0, -0.5, -1, 8.4, 1), (-19.4, 50.8, 0.2, -1, 8.4, 1),
    (-24.0, 51.4, 0.4, -1, 9.2, 0), (26.0, 51.0, 0.2, -1, 8.0, 0),
    # Up the town wall from the wood.
    (-13.0, -4.6, 0.3, 1, 5.4, 1), (-19.0, -4.8, -0.4, 1, 6.0, 1), (12.4, -4.8, 0.5, 1, 5.8, 1),
    (18.6, -4.6, -0.2, 1, 5.2, 0), (24.8, -5.0, 0.4, 1, 6.2, 1), (-26.0, -5.0, 0.1, 1, 5.8, 0),
    # Crawling over the pasture.
    (-18.2, -19.6, 0.9, 0.5, 4.6, 1), (18.2, -18.0, -0.7, 0.8, 4.8, 1), (17.4, -26.0, -0.6, 0.9, 4.0, 0),
    (-17.6, -27.4, 0.5, 0.9, 4.4, 1),
]

LANDMARKS = [
    ("town_gate", 0, 0, "town_gate", "the gate tower: ditch before it, town behind it"),
    ("market_cross", 5.6, 31.0, "market_cross", "the stepped market cross; the parish chest is chained to it", 2.0),
    ("chest_parish", 8.0, 30.4, "parish_chest", "the stash: the parish chest", 0.8),
    ("farriers_forge", -14.4, 35.8, "forge", "the farrier's forge under a slate lean-to", 2.0),
    ("rag_hawthorn", 14.0, 25.4, "rag_hawthorn", "the old hawthorn hung with vows tied in rag", 0.7),
    ("burnt_house", 10.0, 9.6, "burnt_house", "burnt out in the first week; its dead lie outside"),
    ("kings_tower", -20.4, 38.0, "urban_tower", "the townsmen's tower house on the market, their last hold"),
    ("alms_gate", 0, 47.4, "alms_gate", "the abbey's alms gate, barred and barricaded: the way on"),
    ("abbey_church", 0, 60.0, "abbey_church", "the abbey church, choked with thorn and lit from within"),
]


def lit(energy, reach, why, x, y, height, colour=(1.0, 0.6, 0.27)):
    return {"pos": at(x, y), "height": height, "color": list(colour), "energy": energy, "range": reach, "why": why}


# The worn ways, town coordinates: chains of [x, y, half width, and how pale, 1 by
# default: more under the gate, where the vault's limewash has come down]. Limestone chippings
# on the road in, rubbed setts along the crown of the street and before each open
# keeper. Since his own light changed (#343) he is the paler one, so where he is hard to
# see (#214) the way is made darker, not paler. That light needs about a second to answer
# new ground, and he runs 6 m in it: so no stretch of the way is much paler than the one
# before it, least of all before the gate (tools/world/levels/way_run.gd).
WORN = [
    [[-13, -52, 1.32, 0.75], [-9, -40, 2.4, 0.4], [-4.6, -29, 3.2, 0.36], [-1.7, -20.5, 3.4, 0.3], [-0.3, -14, 2.5, 0.3], [0, -10, 2.2, 0.3]],
    [[0, -6, 2.0, 0.1], [0, 4, 2.6, 0.35], [0, 12, 3.2], [0, 17, 3.2], [0, 22, 3.2, 0.7], [0, 29, 5.4, 0.3], [0, 36, 3.6, 0.65], [0, 41, 2.8, 0.0]],
    [[-11.2, 32.8, 2.6], [-9, 31.5, 3.0], [-6, 29, 3.2], [-3.5, 29, 3.5, 0.35], [1.2, 29, 3.5, 0.35], [4.6, 29, 3.6], [9, 29, 4.2], [10.5, 26.5, 2.4]],
    [[1, 31, 4.0, 0.3], [3.4, 32.7, 3.4], [5.2, 34, 2.8, 1.1], [5.6, 35.6, 2.6, 1.1]],
    [[0, 36, 3.0, 0.7], [-2.8, 37.6, 2.2, 0.0]],
]

# The street's gutter, from the market down to the drain in the town wall.
GUTTER = [[3.3, 25.4], [2.3, 20.4], [2.95, 15.4], [2.3, 10.4], [3.0, 6.0], [4.95, 1.25]]
# Along it, in metres from the market end: where carts have crossed till nothing of it is
# left, where water stands in it, and what bridges it (before the physic bench and the
# burnt house).
GUTTER_GONE = [[-1.0, 1.2], [5.3, 7.3], [18.6, 19.9]]
GUTTER_WATER = [[2.4, 4.0], [9.6, 12.2], [14.9, 16.6], [21.2, 24.6]]
GUTTER_BRIDGES = [[8.6, "planks"], [13.6, "slab"]]

# Where rain stands: [x, y, reach]. Each lies where it has something to show, down the
# screen (+x, -y) from a lamp, a lit window or the abbess's gate, by 1.41 m of ground for
# each metre the light hangs above the street.
PUDDLES = [
    [2.6, 43.2, 2.3],  # the alms gate's violet
    [-7.4, 35.4, 1.6],  # the lantern on the alms stall
    [-3.2, 19.4, 1.9], [7.4, 21.3, 1.7],  # the street's middle posts
    [-12.4, 26.2, 1.6],  # the long thatch's door and post
    [-2.6, 5.4, 1.3],  # the first house by the gate, its upper window
    [10.0, 35.0, 1.5],  # the mercer's lantern
    [15.2, 30.7, 1.5],  # the refugees' fire
]

# Where none stands though the street would hold it: [x, y, reach], over the ground the
# camera sees behind a hero who stops there.
DRY = [
    [-3.4, 41.9, 3.4],  # before the almoner: the lamplit gable in the water hid the hero
    [-3.2, 37.4, 3.4],  # and where he stands to talk: it lay round his feet there
]

# Weeds that must stand there however the others fall: [x, y, size, kind]. Behind the head
# of a hero who talks to the almoner, dark leaves on the lamplit setts.
WEEDS = [[-5.0, 39.5, 1.1, "TownGrass"], [-5.1, 39.0, 1.05, "TownGrass"], [-5.1, 39.6, 1.05, "Weeds"]]

DITCH = [at(x, -9.0 + 0.5 * ((x // 9) % 3 - 1)) + [3.5] for x in range(-60, 61, 3)]

z = {
    "_doc": "Kilfarrow (Act 3 main town) layout. A town hub, not a combat zone: no packs, exempt from the linear rule "
            "(README 'Towns'). A walled abbey town at the head of Doirewood: the pasture and the bridge, the gate tower, "
            "the market street, the market place (waypoint), and the barricaded alms gate under the Thorn Abbess's abbey. "
            "Plan coordinates in metres: x east, y north; Godot is Vector3(x, h, -y). Path points are "
            "[x, y, height, width]. Generated by tools/world/levels/layouts/act3_kilfarrow.py: edit that, not this. "
            "docs/world/levels/act3/kilfarrow/plan.md explains every feature.",
    "id": "act3_kilfarrow",
    "display_name": "Kilfarrow",
    "act": 3,
    "bounds": [18, 0, 126, 158],
    "cell": 1.0,
    "plan_px": 8,
    "seed": 1321,
    "climate": "res://data/climate/humid_heat.tres",
    "dresser": "res://tools/world/levels/dress_kilfarrow.gd",
    "bank": {"rise": 0.25, "max": 0.6},
    "paths": [
        {"name": "wood_road", "main": True, "points": line(
            [(-13, -52, 1.2, 5), (-9, -40, 1.3, 5), (-3, -28, 1.5, 5.4), (0, -14, 1.9, 4.4)])},
        {"name": "bridge_and_gate", "main": True, "points": line(
            [(0, -14, 1.9, 3.4), (0, -4, 2.1, 3.4), (0, 4, 2.2, 3.6)])},
        {"name": "market_street", "main": True, "points": line(
            [(0, 4, 2.2, 9), (0, 13, 3.0, 9.4), (0, 22, 3.9, 10)])},
        {"name": "market_place", "main": True, "points": line([(-6.6, 29, 4.4, 18), (9.0, 29, 4.4, 18)])},
        {"name": "alms_way", "main": True, "points": line([(0, 36, 4.7, 10), (0, 41, 5.1, 8), (0, 44.0, 5.35, 4)])},
    ],
    "clearings": [
        {"name": "pasture", "center": at(-0.5, -22), "radii": [15, 9.5], "height": 1.6},
    ],
    "pools": [{"name": "town_ditch", "level": 0.75, "circles": DITCH}],
    "togher": [{"name": "gate_bridge", "from": at(0, -13.4), "to": at(0, -4.6), "width": 3.4, "slope": True}],
    "markers": {
        "entrance": at(-11, -46), "player_spawn": at(-8.5, -39), "waypoint": at(-1.4, 27.6),
        "exit": at(0, 45.0), "exit_next_zone": "act3_thorn_abbey",
    },
    "chokepoints": [
        {"pos": at(0, -9), "label": "bridge 3.4 m"}, {"pos": at(0, 0), "label": "gate 3.6 m"},
    ],
    "packs": [],
    "town": {
        "_doc": "open = there on first arrival; false = a cold, dark pitch that lights up when that survivor is "
                "rescued (story: 'the town grows as you help it'). PROPOSED roles; Story names them, Design sets the boons.",
        "services": [
            dict({"id": i, "service": s, "pos": at(x, y), "face": at(fx, fy), "open": o, "note": n},
                 **({"unlocked_by": by} if by else {}), **({"look": KEEPERS[i]} if i in KEEPERS else {}))
            for i, s, x, y, fx, fy, o, n, by in SERVICES
        ],
        "folk": [
            dict({"id": i, "pos": at(x, y), "face": at(fx, fy), "pose": pose, "role": role, "look": look},
                 **(more[0] if more else {}))
            for i, x, y, fx, fy, pose, role, look, *more in FOLK
        ],
    },
    "kilfarrow": {
        "_doc": "Dresser data (dress_kilfarrow.gd). gate: the middle of the gate passage. cabins: pos is the middle of "
                "the floor, face a point its front looks at, size [front, depth], eaves height, front eaves | gable to "
                "the street, roof thatch | slate, wash limewash colour, panes = lit windows. town_wall and "
                "precinct_wall: [x0, y0, x1, y1, height]. walls: low yard walls. weeds: [x, y, size, kind]. briar: [x, y, dx, dy, reach, blooms].",
        "gate": at(0, 0),
        "weeds": [at(x, y) + [s, kind] for x, y, s, kind in WEEDS],
        "cabins": [
            {"id": i, "pos": at(x, y), "face": at(*f), "size": [a, c], "eaves": e, "front": fr, "roof": r,
             "wash": w, "panes": n, "lit": n > 0, "smoke": sm, "jetty": i == "chandlers_house"}
            for i, x, y, f, a, c, e, fr, r, w, n, sm in HOUSES
        ],
        "open_doors": ["gate_ward", "grey_gable", "long_thatch"],
        # Flush with the gate tower's sides (4.2 m out): a wall that ran on inside it
        # stood there as a lone stub when the tower opened.
        "town_wall": [at(-52, 0) + at(-4.22, 0) + [5.6], at(4.22, 0) + at(56, 0) + [5.6]],
        "wall_towers": [at(-30, 0), at(31, 0)],
        "precinct_wall": [at(-52, 48) + at(-2.6, 48) + [4.6], at(2.6, 48) + at(56, 48) + [4.6]],
        "walls": [at(a, b) + at(c, d) + [h] for a, b, c, d, h in YARD_WALLS],
        "props": [[k] + at(x, y) + [yaw, size] for k, x, y, yaw, size, _ in PROPS],
        "gutter": [at(*q) for q in GUTTER],
        "gutter_gone": GUTTER_GONE,
        "gutter_water": GUTTER_WATER,
        "gutter_bridges": GUTTER_BRIDGES,
        "puddles": [at(q[0], q[1]) + q[2:] for q in PUDDLES],
        "dry": [at(q[0], q[1]) + q[2:] for q in DRY],
        "worn": [[at(q[0], q[1]) + q[2:] for q in chain] for chain in WORN],
        "briar": [at(x, y) + [dx, dy, reach, blooms] for x, y, dx, dy, reach, blooms in BRIAR],
    },
    "landmarks": [
        dict({"id": q[0], "pos": at(q[1], q[2]), "kind": q[3], "note": q[4]}, **({"block": q[5]} if len(q) > 5 else {}))
        for q in LANDMARKS
    ],
    "lights": [
        lit(1.4, 6, "waypoint ember (PLACEHOLDER)", -1.4, 31.0, 1.6),
    ],
    "plan_blocked_rgb": [62, 66, 58],
    "plan_legend": [
        [[126, 110, 84], "walkable road, street and market"],
        [[62, 66, 58], "pasture, plots and houses (blocked)"],
        [[20, 26, 40], "the town ditch"],
    ],
    "preview_shots": [
        ["wood_edge", *at(-7, -36)], ["pasture", *at(-1, -22)], ["bridge", *at(0, -10)], ["gate_passage", *at(0, 0)],
        ["street_foot", *at(0, 9)], ["market_street", *at(0, 17)], ["market_west", *at(-7, 28)],
        ["market_place", *at(1, 28.5)], ["market_east", *at(10, 28)], ["cross", *at(3, 34)],
        ["alms_way", *at(0, 39.5)], ["alms_gate", *at(0, 44)],
    ],
}

# The gate tower's piers stand in the street's round end: without these the navmesh ran
# on inside the stone, and a path could lead a hero into it (#273).
z["keep_off"] = [at(s * x, y) + [r] for s in (-1, 1) for x, y, r in ((2.75, 2.5, 1.05), (3.9, 2.8, 0.9), (4.3, 1.6, 0.9), (3.3, 1.2, 1.3), (2.75, -2.6, 1.0), (3.9, -2.8, 0.9), (3.3, -1.2, 1.3))]

# The navmesh keeps clear of everything solid that stands on the floor.
wx, wy = z["markers"]["waypoint"]
z["obstacles"] = [[wx, round(wy + 3.4, 2), 0.5]] + [
    at(p[1] + ox, p[2] + oy) + [r] for p in PROPS for ox, oy, r in p[5]
]

with open(OUT, "w") as f:
    json.dump(z, f, indent=1)
    f.write("\n")
print("wrote", OUT, "houses", len(HOUSES), "services", len(SERVICES), "folk", len(FOLK), "props", len(PROPS))
