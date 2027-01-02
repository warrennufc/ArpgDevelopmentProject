"""The briar way and the thorn gate (World & Levels tool, not shipped): hand-placed numbers for
abbey_briar_way.gd, read by act3_thorn_abbey.py. Plan metres: x east, y north.
"""

# Three great arches, each bigger than the last, then the gate. An arch stands at `at`, square to
# the way, which it faces along `way`. half: metres from its middle to each foot (it steps back by
# itself if he could touch it); peak: how high it meets; meet: where between its feet, 0 left to
# 1 right as he sees it; lean: metres its head stands toward him; thick: half a trunk.
# blooms: [side, how far up that side, radius].
ARCHES = [
    {"at": [148.9, 214.8], "way": [-0.5, 0.865], "half": 4.3, "peak": 3.9, "meet": 0.66, "lean": 0.9,
     "thick": 0.25, "canes": 4, "seed": 11, "blooms": [[1, 0.46, 0.4], [-1, 0.66, 0.42], [-1, 0.48, 0.32]]},
    {"at": [142.6, 221.3], "way": [-0.8, 0.6], "half": 4.1, "peak": 4.7, "meet": 0.4, "lean": -0.7,
     "thick": 0.34, "canes": 5, "seed": 23, "blooms": [[1, 0.5, 0.46], [1, 0.7, 0.34], [-1, 0.56, 0.42]]},
    {"at": [135.3, 225.2], "way": [-0.94, 0.34], "half": 4.2, "peak": 5.6, "meet": 0.54, "lean": 0.5,
     "thick": 0.42, "canes": 5, "seed": 37, "blooms": [[1, 0.38, 0.44], [-1, 0.5, 0.48], [1, 0.64, 0.49]]},
]

# The keepers' yard gate, and what she has made of it. jamb: metres from its middle to the middle
# of each old stone jamb. open_turn: degrees each leaf is drawn back from shut.
GATE = {
    "at": [126.4, 227.4], "way": [-0.97, 0.243], "jamb": 2.35, "north": 3.9, "south": 2.9,
    "thick": 0.5, "open_turn": 86.0, "seed": 51,
}

# What pilgrims left: kind, x, y, yaw.
RELICS = [
    ["shoe", 152.0, 214.9, 200],
    ["beads", 145.6, 222.9, 20],
    ["lantern", 144.7, 223.8, 0],
    ["staff", 138.9, 219.3, 20],
]

# A wayside cross the last arch has swallowed: x, y, yaw, size.
CROSS = [138.2, 228.1, 38, 0.95]

# Petals swept along the verges: x0, y0, x1, y1, how many.
DRIFTS = [
    [152.6, 216.0, 150.4, 219.6, 34], [145.2, 212.9, 143.6, 216.2, 26], [145.0, 223.6, 141.8, 226.4, 40],
    [139.2, 220.0, 136.6, 221.8, 24], [136.0, 228.4, 131.2, 229.2, 40], [130.0, 224.6, 127.6, 225.2, 22],
]

# What stands here, read by the dresser as b.z["abbey"]["briar_way"].
PLACE = {"arches": ARCHES, "gate": GATE, "relics": RELICS, "cross": CROSS, "drifts": DRIFTS}

# Holes in the navmesh round everything solid: [x, y, radius]. None: every foot, jamb and leaf
# stands on the bank, off the floor, so the walking map is the one the fights were laid on.
HOLES = []
