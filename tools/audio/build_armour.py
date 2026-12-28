"""Builds what the hero's armour adds to his movements: gear_leather_* and gear_mail_*.

    python tools/audio/build_armour.py --source-dir /tmp/weapon_src --fetch   # first run
    python tools/audio/build_armour.py --source-dir /tmp/weapon_src           # rebuild

Shares its CC0 recordings, tools and seeding with build_weapons.py: same sources in,
same files out.

Each plays on top of cloth_rags_*, about three times a second at a run, so it must
never tire the ear: no bright jingle, no clear note, no hard start.
  leather  a hide coat that creases: creak and rub at 0.2 to 3 kHz, now and then a buckle
  mail     thousands of small dark rings that run over each other from 2 kHz up, and the
           quilted coat under them. It lags: a second, softer wave comes as it swings back
walk = slow and thin, run = short and fuller, burst = a dodge, a blow, a hard stop.
"""

import argparse
import pathlib

import build_weapons as weapons
import numpy as np
from build_weapons import APPAREL, envelope, fades, grain, load, mix, ms, pick, pitch, unit
from combat_dsp import MANIFEST, RATE, band

PACK = "rpg-sound-pack/%s.wav"
SQUEEZE = APPAREL % "quiver-leather-squeeze-%02d"
FOLDERS = {path.split("/")[0] for path in (PACK, SQUEEZE)}
# (squeeze, second) where the hide sticks and slips the most: that is what tells it from cloth.
CREAKS = ((10, 0.0), (6, 0.08), (12, 0.08), (5, 0.08), (15, 0.4), (13, 0.0), (11, 0.0), (7, 0.0))
# length ms, when the weight arrives ms, how long it moves ms, when it swings back ms and how much (dB)
MOVES = {"walk": (400, 75, 85, 190, -5), "run": (320, 40, 55, 135, -6), "burst": (620, 45, 120, 230, -5)}


def sway(kind, rng):
    """How fast the armour moves over time, 0 to 1: the push, then the swing back."""
    length, peak, wide, back, back_db = MOVES[kind]
    t = np.arange(ms(length)) / ms(1)
    peak, back = peak * rng.uniform(0.85, 1.15), back * rng.uniform(0.85, 1.25)
    level = 10 ** ((back_db + rng.uniform(-5, 2.5)) / 20)
    first = np.where(t < peak, np.exp(-(((t - peak) / (peak * 0.55)) ** 2)), np.exp(-(((t - peak) / wide) ** 2)))
    return np.maximum(first, level * np.exp(-(((t - back) / wide) ** 2)))


def rings(rng, shape, per_second, tone):
    """Small iron rings touching: short, dull ticks with unrelated partials, thickest where the mail moves fastest."""
    out = np.zeros(len(shape) + ms(60))
    count = int(per_second * shape.sum() / RATE)
    places = rng.choice(len(shape), count, p=shape / shape.sum())
    for at in places:
        tau = rng.uniform(1.2, 5.0)
        t = np.arange(ms(tau * 5)) / RATE
        low = tone * rng.uniform(0.65, 1.45)
        tick = sum(
            np.sin(2 * np.pi * low * ratio * t + rng.uniform(0, 6.3)) * np.exp(-t * 1000 * ratio / tau) / ratio
            for ratio in (1.0, rng.uniform(1.4, 1.7), rng.uniform(2.1, 2.7))
        )
        out[at : at + len(t)] += tick * shape[at] * rng.uniform(0.15, 1.0) ** 2.5
    return unit(band(fades(out[: len(shape)], 1, 30), 1700, 9000, order=1))


def piece(name, length, start, speed, low, high, even=60):
    """A stretch of a recording from `start` s on. Its own swells longer than `even` ms are
    levelled out, to be given ours; what is faster is the material and stays."""
    x = band(pitch(load(name), speed), low, high)[int(start / speed * RATE) :][: ms(length)]
    x = np.pad(x, (0, ms(length) - len(x)))
    level = envelope(x, even)
    return unit(x / (level + 0.15 * level.max()))


def mail(kind, take, rng):
    length = MOVES[kind][0]
    shape = sway(kind, rng)
    real = PACK % ("chainmail1", "chainmail2")[take % 2]
    # Takes differ in how tight the rings run, how many move and how much coat is under them.
    s = pick((0.92, 1.12, 0.78, 1.0, 0.86, 1.2), take)
    tone = pick((2900, 2300, 3500, 2050, 3150, 2600), take)
    many = pick((1.0, 0.6, 1.3, 0.75, 1.5, 0.9), take)
    quilt = grain(PACK % "cloth-heavy", 260, speed=rng.uniform(0.75, 0.95), low=110, high=900, decay=70, sharp=False)
    return mix(
        length,
        (0, 0, rings(rng, shape, {"walk": 260, "run": 380, "burst": 520}[kind] * many, tone)),
        (0, pick((-2, 1, -4, 0, -1, -5), take), unit(piece(real, length, rng.uniform(0.02, 0.12), s, 900, 6000) * shape**1.3)),
        (MOVES[kind][1] * 0.3, {"walk": -9, "run": -7, "burst": -3}[kind] + pick((0, 3, -2, 2, -3, 1), take), quilt),
    )


def leather(kind, take, rng):
    length = MOVES[kind][0]
    shape = sway(kind, rng)
    (first, at), (second, later) = (CREAKS[(take + i) % len(CREAKS)] for i in (0, 3))
    s = rng.uniform(0.72, 0.92)
    layers = [
        (0, 0, unit(piece(SQUEEZE % first, length, at, s, 180, 3600, 180) * shape)),
        (0, -6, unit(piece(SQUEEZE % second, length, later, s * 0.85, 150, 2200, 180) * shape**1.5)),
        (0, -11, grain(PACK % "armor-light", 240, speed=rng.uniform(0.7, 0.85), low=200, high=3000, decay=60, sharp=False)),
    ]
    if take % 2 or kind == "burst":  # not on every step: a buckle on each one is a metronome
        buckle = grain(APPAREL % "belt-buckle-05", 70, speed=rng.uniform(0.6, 0.8), low=1200, high=6000, decay=12)
        layers.append((rng.uniform(0.4, 0.7) * length, -17, buckle))
    return mix(length, *layers)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source-dir", type=pathlib.Path, required=True, help="folder that holds, or will hold, the downloads")
    parser.add_argument("--fetch", action="store_true", help="download and unpack the sources first")
    options = parser.parse_args()
    weapons.source_dir = options.source_dir.resolve()
    if options.fetch:
        weapons.fetch(FOLDERS)
    for name in MANIFEST:
        if name.startswith("gear_"):
            _, material, kind = name.split("_")
            maker = {"leather": leather, "mail": mail}[material]
            weapons.build(name, lambda take, rng, maker=maker, kind=kind: maker(kind, take, rng))
