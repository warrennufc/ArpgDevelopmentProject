"""Builds what a hit adds when it is more than a hit: hit_crit, burst_physical,
hero_dodged and hero_blocked (spec 0008).

    python tools/audio/build_hit_events.py --source-dir /tmp/weapon_src --fetch   # first run
    python tools/audio/build_hit_events.py --source-dir /tmp/weapon_src           # rebuild

Shares its CC0 recordings, tools and seeding with build_weapons.py: same sources in,
same files out. The folder may be the one build_weapons.py already filled.

Each is heard on the same tick as other sounds, so each keeps to its own place:
  hit_crit        a thin steel ring from 2 kHz up, over the weapon's own thud
  burst_physical  long and dry: the body cracks open, bone rains down, ash settles
  hero_dodged     air and nothing else, the shortest and softest of the four
  hero_blocked    board and iron at 0.5 to 2 kHz, lower and duller than the crit's ring
"""

import argparse
import pathlib

import build_weapons as weapons
import numpy as np
from build_weapons import APPAREL, CRUNCH, DEEPBREAK, LEAVES, SWOSH, WOOD, click, grain, mix, moving_air, ms, pick, splat, swing_speed, thump, unit
from combat_dsp import MANIFEST, RATE, band

CLASH = APPAREL % "sword-knife-clash-%02d"
FOLDERS = {path.split("/")[0] for path in (APPAREL, CRUNCH, DEEPBREAK, LEAVES, SWOSH, WOOD, weapons.SPLATS[0][0])}


def hit_crit(take, rng):
    """Steel sings for a moment. It has no weight of its own: the weapon's hit brings that."""
    s = rng.uniform(0.97, 1.04)
    return mix(
        pick((400, 340, 430, 370), take),
        (0, -3, click(rng, 2500, 9000, 1.2)),
        (0, 0, grain(CLASH % pick((6, 9, 5, 10), take), 420, speed=0.5 * s, low=1500, high=7000, decay=pick((150, 115, 170, 130), take))),
        (0, -7, grain(CLASH % pick((28, 34, 13, 37), take), 200, speed=0.68 * s, low=2200, high=8000, decay=30)),
        (0, -5, grain(DEEPBREAK % pick((9, 5, 2, 7), take), 90, speed=1.35 * s, low=700, decay=22)),
    )


def shards(rng, length, count, start):
    """Bone pieces landing: many close together at first, then a few late ones."""
    out = np.zeros(ms(length))
    for _ in range(count):
        at = start + (length - start - 90) * rng.random() ** 1.6
        name = DEEPBREAK % int(rng.choice((2, 5, 7, 9)))
        piece = grain(name, 60, speed=rng.uniform(1.1, 2.1), low=600, high=7500, decay=rng.uniform(6, 16))
        i = ms(at)
        out[i : i + len(piece)] += piece * 10 ** (rng.uniform(-14, 0) / 20) * (1 - 0.6 * at / length)
    return unit(out)


def ash(rng, length, peak):
    """What is left of him hangs in the air and comes down: a soft, dry breath of dust."""
    t = np.arange(ms(length)) / ms(1)
    puff = np.minimum(t / peak, 1) * np.exp(-np.maximum(t - peak, 0) / (length * 0.32)) * np.clip(2 * (1 - t / length), 0, 1)
    grit = 1 + 0.5 * np.interp(t, np.arange(0, length + 9, 9), rng.standard_normal(len(np.arange(0, length + 9, 9))))
    return unit(band(rng.standard_normal(len(t)), 300, 2600) * puff * np.clip(grit, 0.1, 2.2))


def burst_physical(take, rng):
    """The body gives way at once, then bone and ash rain down behind the blow."""
    s = rng.uniform(0.95, 1.05)
    length = pick((940, 820, 980, 880), take)
    return mix(
        length,
        (0, -1, click(rng, 900, 5500, 2)),
        (0, 2, thump(rng, 74 * s, 85)),
        (0, 1, grain(CRUNCH % pick((4, 5, 4, 5), take), 300, speed=pick((0.8, 0.86, 0.95, 0.72), take), low=90, high=6000, decay=80)),
        (4, 0, grain(DEEPBREAK % pick((7, 5, 2, 9), take), 260, speed=0.8 * s, low=150, decay=60)),
        (26, -6, grain(DEEPBREAK % pick((4, 1, 8, 3), take), 260, speed=0.95 * s, low=200, decay=60)),
        (8, -7, splat(take, 260, speed=0.8 * s, low=200, high=3500, decay=70)),
        (0, 0, shards(rng, length - 120, 44, 45)),
        (pick((210, 180, 240, 195), take), -5, thump(rng, 98 * s, 45)),  # the largest piece comes down
        (pick((210, 180, 240, 195), take), -5, grain(DEEPBREAK % pick((1, 6, 8, 3), take), 200, speed=0.7 * s, low=120, decay=60)),
        (30, -2, ash(rng, length - 40, 70)),
        (110, -13, grain(LEAVES % pick((18, 13, 15, 17), take), 500, speed=0.6, low=500, high=4000, decay=120)),
    )


def hero_dodged(take, rng):
    """The blow goes past his ear. Quick and thin, so it is never taken for a swing."""
    length = pick((150, 175, 135, 160), take)
    peak = length * 0.22
    shape = swing_speed(length, peak, 1.6, 1.9)
    air = moving_air(rng, shape, pick((2300, 1900, 2700, 2100), take), 0.6, 2.2)
    real = grain(SWOSH % pick((15, 17, 12, 16), take), length, speed=2.2, low=900, sharp=False)
    x = mix(length, (0, 0, unit(air)), (0, -5, real * shape[: len(real)]))
    # Drop the swell that nobody hears, or the answer comes a tick late.
    return x[int(np.argmax(np.abs(x) > 0.12 * np.abs(x).max())) :]


def hero_blocked(take, rng):
    """An oar on the targe: the board takes it, the iron boss answers, the arm holds."""
    s = rng.uniform(0.96, 1.05)
    return mix(
        pick((400, 440, 360, 420), take),
        (0, -1, click(rng, 1200, 6000, 1.5)),
        (0, 1, grain(WOOD % pick(("wood_hit_07", "wood_slam_04", "wood_hit_08", "wood_slam_02"), take), 200, speed=0.95 * s, low=160, high=4500, decay=40)),
        (0, 1, grain(WOOD % pick(("metal_hit_01", "metal_hit_03", "metal_sheet_01", "metal_hit_01"), take), 300, speed=0.7 * s, low=350, high=4000, decay=pick((85, 100, 75, 95), take))),
        (0, -3, grain(CLASH % pick((9, 6, 10, 17), take), 420, speed=0.26 * s, low=500, high=2200, decay=110)),
        (0, -2, thump(rng, 125 * s, 28)),
    )


BUILDERS = {f.__name__: f for f in (hit_crit, burst_physical, hero_dodged, hero_blocked)}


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
