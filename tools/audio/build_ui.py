"""Builds the interface sounds: ui_click and ui_hover.

    python tools/audio/build_ui.py --source-dir /tmp/weapon_src --fetch   # first run
    python tools/audio/build_ui.py --source-dir /tmp/weapon_src           # rebuild

Shares its CC0 recordings, tools and seeding with build_weapons.py: same sources in,
same files out. The folder may be the one build_weapons.py already filled. Recordings
only, no synthetic layers.

The menus are old things handled: worn wood, leather and iron fittings, close by and
dry. Both are heard hundreds of times an hour, so neither rings, hums or has a note.
  ui_click  a wooden catch goes home: a knock, and its iron tongue drops in just after
  ui_hover  a fingertip on a leather-bound board: one soft tap, no iron
"""

import argparse
import pathlib

import build_weapons as weapons
import numpy as np
from build_weapons import APPAREL, WOOD, grain, mix, pick, unit

BOOT = APPAREL % "boots-leather-step-%02d"
IRON = ("sheath-unbuckle-01", "belt-buckle-05", "sheath-unbuckle-02", "sheath-unbuckle-03")
HIDE = ("boots-leather-step-02", "boots-leather-step-03", "boots-leather-step-01", "quiver-leather-squeeze-05")
FOLDERS = {path.split("/")[0] for path in (APPAREL, WOOD)}


def worn(x, knee):
    """Rounds the first hard spike, as an edge that years of hands have rounded: it stays quick but never pricks."""
    return np.tanh(unit(x) / knee)


def ui_click(take, rng):
    """Wood first, then iron: two small contacts that the ear takes as one catch closing."""
    s = rng.uniform(0.97, 1.04)
    drop = pick((24, 31, 19, 27), take)
    x = mix(
        pick((120, 135, 110, 128), take),
        (0, 0, grain(WOOD % pick(("wood_hit_05", "wood_hit_07", "misc_15", "wood_misc_08"), take), 110, speed=1.1 * s, low=280, high=3800, decay=34)),
        (0, -4, grain(BOOT % pick((3, 1, 2, 3), take), 90, speed=1.2 * s, low=200, high=2500, decay=30)),
        (drop, pick((-13, -9, -19, -9), take), grain(APPAREL % pick(IRON, take), 80, speed=0.62 * s, low=900, high=5500, decay=16)),
        (drop, pick((-13, -13, -18, -13), take), grain(WOOD % pick(("wood_hit_06", "wood_hit_05", "wood_hit_06", "misc_15"), take), 60, speed=1.5 * s, low=500, high=5000, decay=9)),
    )
    return worn(x, 1.5)


def ui_hover(take, rng):
    """Skin and hide on wood. Short enough that running down a list stays a patter."""
    s = rng.uniform(0.96, 1.05)
    x = mix(
        pick((62, 74, 56, 68), take),
        (0, 0, grain(APPAREL % pick(HIDE, take), 70, speed=1.4 * s, low=280, high=pick((3000, 3000, 3000, 1300), take), decay=pick((26, 26, 26, 16), take))),
        (0, -4, grain(WOOD % pick(("wood_hit_07", "misc_15", "wood_hit_05", "wood_misc_08"), take), 60, speed=1.5 * s, low=400, high=3500, decay=18)),
    )
    return worn(x, 1.5)


BUILDERS = {f.__name__: f for f in (ui_click, ui_hover)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source-dir", type=pathlib.Path, required=True, help="folder that holds, or will hold, the downloads")
    parser.add_argument("--fetch", action="store_true", help="download and unpack the sources first")
    options = parser.parse_args()
    weapons.source_dir = options.source_dir.resolve()
    if options.fetch:
        weapons.fetch(FOLDERS)
    for name, make in BUILDERS.items():
        weapons.build(name, make)
