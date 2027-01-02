"""The stew ponds, their causeway and the drowned cells (World & Levels tool, not shipped): hand-placed numbers for
abbey_ponds.gd, read by act3_thorn_abbey.py. Plan metres: x east, y north.
"""

# What stands here, read by the dresser as b.z["abbey"]["ponds"].
PLACE = {
    "west": "west_stew", "east": "east_stew", "level": 0.1,
    # The nuns' row, south to north: one street of cells, each gone down in its own way.
    # yaw turns the ridge (degrees from east), sink is metres under water, heave lifts the
    # ridge's near end and roll tips it sideways (radians).
    "cells": [
        {"id": "sill", "pos": [141.6, 192.3], "yaw": -6, "sink": 0.95, "heave": 0.09, "roll": 0.08, "kind": "whole"},
        {"id": "open", "pos": [139.9, 199.0], "yaw": -18, "sink": 0.7, "heave": -0.04, "roll": -0.04, "kind": "open"},
        {"id": "bow", "pos": [140.6, 206.5], "yaw": 6, "sink": 1.8, "heave": 0.5, "roll": 0.1, "kind": "bow"},
        {"id": "ridge", "pos": [145.3, 201.9], "yaw": 24, "sink": 3.2, "heave": 0.1, "roll": -0.14, "kind": "ridge"},
    ],
    "chimney": [145.4, 208.0],
    # The row's garden wall between the cells: [x0, y0, x1, y1].
    "row_wall": [[139.6, 194.2, 138.6, 196.6]],
    # Stones of the causeway's two edges: from y to y, and where they have slid into the water.
    "revetment": [189.2, 209.0],
    "slips": {"west": [[195.6, 196.9], [200.6, 201.2], [205.4, 206.4]], "east": [[193.2, 194.4], [198.6, 200.4], [203.4, 204.2], [206.8, 207.8]]},
    "rail": [195.0, 205.6],
    "sluice": 191.4,
    # Stakes: pond side, y, metres out, height over the water.
    "stakes": [["east", 197.6, 0.7, 0.9], ["east", 198.1, 1.0, 0.6], ["east", 204.6, 0.9, 1.0], ["west", 194.6, 0.8, 0.5],
               ["west", 200.4, 0.9, 0.65], ["west", 200.9, 1.2, 0.45]],
    "stage": {"pos": [161.2, 203.4], "yaw": -8},
    "boat": {"pos": [157.9, 196.6], "yaw": 62},
    # Dead alders standing in the water: [x, y, height, the way they lean].
    "alders": [[137.2, 195.4, 5.6, 20], [137.9, 203.0, 6.4, 200], [142.4, 209.0, 4.6, 90], [165.4, 199.6, 4.6, 130],
               [163.0, 191.4, 3.6, 300], [165.2, 206.8, 5.6, 60]],
    # Reed beds: [x, y, half x, half y, tufts, height].
    "reeds": [[137.6, 199.4, 1.2, 2.6, 34, 1.5], [139.2, 189.9, 1.6, 0.9, 20, 1.2], [146.6, 190.4, 0.8, 0.6, 8, 0.7],
              [139.8, 208.0, 2.0, 1.4, 30, 1.5], [148.4, 200.6, 0.3, 0.7, 5, 0.6], [138.0, 195.6, 1.0, 1.0, 16, 1.2],
              [163.6, 194.6, 1.8, 1.6, 34, 1.3], [166.4, 201.6, 1.3, 2.2, 34, 1.5], [160.6, 189.6, 1.6, 0.6, 18, 0.9],
              [157.6, 208.0, 1.2, 0.9, 16, 1.0], [155.9, 202.6, 0.4, 0.8, 7, 0.55], [164.0, 208.4, 1.2, 0.9, 16, 1.3]],
    # Drifts of lily pads: [x, y, half x, half y, pads].
    "lilies": [[145.6, 192.2, 1.2, 0.8, 16], [147.9, 199.4, 0.5, 1.0, 14], [141.9, 202.8, 0.9, 0.6, 12], [158.6, 200.6, 1.6, 1.1, 26],
               [160.8, 193.6, 1.6, 1.0, 24], [156.6, 205.8, 0.9, 1.3, 16], [163.4, 197.4, 1.2, 1.4, 20]],
    # Her light under the water: [x, y, half long, half wide, turn, strength].
    "light_below": [[140.7, 197.9, 2.9, 1.8, -18, 0.34], [140.9, 189.7, 1.7, 0.9, -6, 0.26]],
    # What the cells gave up: [kind, x, y, turn].
    "floating": [["door", 146.3, 195.6, 35], ["stool", 144.6, 196.0, -60], ["veil", 145.5, 197.9, 15], ["door", 158.2, 192.6, 165]],
}

# Holes in the navmesh round everything solid: [x, y, radius]. The sluice's two ends;
# everything else here stands in the water, where no path goes.
HOLES = [[148.4, 191.4, 0.9], [155.0, 191.4, 0.9]]
