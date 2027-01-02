"""The almonry and alms court (World & Levels tool, not shipped): hand-placed numbers for
abbey_almonry.gd, read by act3_thorn_abbey.py. Plan metres: x east, y north.

The poor came here for bread and were never let leave. The almonry closes the court's north
side, its serving hatch open behind the laid table; its yard wall runs on to the west with
the dead sitting along its foot; the queue comes up the court's east edge to the hatch.
PROPOSED for Story: the alms bell, and the two who got as far as the barred gate.
"""

import math

# The house: its middle, and half its length and depth. The south face is the one you see.
HOUSE = [165.5, 47.3, 5.5, 2.9]
# The yard wall from the house's north-west corner.
YARD = [160.2, 49.9, 151.0, 51.3]
# The queue, from its tail to the hatch: the middle of a lane 1.9 m wide.
QUEUE = [[163.3, 32.5], [165.3, 34.9], [167.1, 37.4], [168.4, 40.0], [169.0, 42.3]]

# What stands here, read by the dresser as b.z["abbey"]["almonry"].
PLACE = {
    "house": HOUSE,
    "yard": YARD,
    "queue": QUEUE,
    # Sitting dead: [x, y, which way they look (degrees, 0 = south, 90 = east), lean, cloak].
    # Along the yard wall; cloak 0 is a shroud, 1 and 2 are the wool they came in.
    "wall_dead": [
        [158.3, 49.45, -8, -0.22, 1], [156.5, 49.75, 10, 0.05, 0], [155.55, 49.9, -8, -0.16, 0],
        [154.55, 50.05, 16, 0.24, 2], [152.9, 50.3, 2, -0.06, 0], [152.0, 50.4, 24, 0.14, 0],
    ],
    # In the queue, each looking at the back of the next.
    "queue_dead": [
        [163.2, 32.5, 134, 0.06, 2], [164.3, 33.7, 40, -0.1, 0], [165.2, 34.8, 142, 0.12, 1],
        [166.5, 36.5, 10, -0.05, 0], [167.1, 37.5, 62, 0.2, 0], [167.8, 38.7, 150, -0.1, 2],
        [168.5, 40.2, 30, 0.08, 0], [168.9, 41.4, 160, -0.2, 0],
    ],
    # Two who got as far as the well.
    "well_dead": [[156.9, 43.5, 38, 0.1, 0], [154.5, 43.1, -12, -0.14, 1]],
    # Let fall on the way to the hatch: x, y, what.
    "dropped": [
        [161.4, 30.9, "bowl"], [160.6, 33.0, "staff"], [162.0, 35.2, "bowl"], [161.3, 36.1, "rag"],
        [163.6, 38.5, "crutch"], [164.7, 39.5, "bowl"], [152.9, 38.6, "rag"], [151.6, 45.2, "staff"],
        [152.3, 45.9, "bowl"], [158.9, 29.4, "rag"],
    ],
    # What they slept under: kind, x, y, yaw.
    "shelters": [["cart", 144.4, 35.4, 24], ["slide_car", 147.6, 30.8, -38]],
    "gate": [160, 13],
}


def _along(x0, y0, x1, y1, r, step):
    n = max(1, math.ceil(math.hypot(x1 - x0, y1 - y0) / step))
    return [[round(x0 + (x1 - x0) * k / n, 2), round(y0 + (y1 - y0) * k / n, 2), r] for k in range(n + 1)]


_X, _Y, _A, _C = HOUSE

# Holes in the navmesh round everything solid: [x, y, radius].
HOLES = (
    # The house, and the strip of court shut off behind it and its yard wall.
    _along(_X - _A + 0.45, _Y - _C + 0.45, _X + _A, _Y - _C + 0.45, 0.6, 0.8)
    + [[round(_X - _A + 0.9 + i * 1.5, 2), round(_Y - _C + 1.6 + j * 1.5, 2), 1.1] for i in range(8) for j in range(6)]
    + _along(160.0, 49.7, 151.4, 51.0, 0.75, 0.8)
    + _along(159.4, 51.6, 151.9, 52.7, 1.1, 1.3)
    + _along(159.4, 53.4, 152.4, 54.3, 1.1, 1.3)
    # The queue, hurdles, ropes and dead: nobody walks into it.
    + [q for a, b in zip(QUEUE, QUEUE[1:]) for q in _along(*a, *b, 1.0, 0.8)]
    # And the strip of grass behind its hurdles, which nothing leads to.
    + [[round(x + 1.6, 2), round(y - 1.1, 2), 1.3] for a, b in zip(QUEUE, QUEUE[1:]) for x, y, _ in _along(*a, *b, 1.0, 1.2)]
    # The two at the well.
    + [[156.9, 43.4, 0.7], [154.5, 43.0, 0.7]]
    # Crates and sacks between the table and the queue.
    + [[169.3, 43.5, 0.8], [170.6, 43.4, 0.8]]
    # Shelters: a cart on its tail with a blanket pegged out, a slide-car on its side.
    + [[143.7, 35.1, 0.9], [144.6, 35.5, 0.9], [145.3, 35.0, 0.8], [147.2, 31.1, 0.7], [148.0, 30.5, 0.7]]
    # The barricade inside the gate.
    + _along(157.8, 14.9, 162.6, 14.9, 0.8, 0.9)
)
