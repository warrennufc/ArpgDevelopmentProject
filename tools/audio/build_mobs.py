"""Builds the enemies' sounds: Shellback Crab, Each-uisce and Drowned Oarsman.

    python tools/audio/build_mobs.py SOURCE_DIR --fetch   # download, convert, build
    python tools/audio/build_mobs.py SOURCE_DIR           # build again from SOURCE_DIR

Needs numpy, scipy, curl and ffmpeg. Writes assets/audio/combat/mob_<who>_<what>_<n>.wav
through combat_dsp.write_take. Same sources in, same files out (fixed seeds).
Every source is CC0, checked on its opengameart.org page on 2026-12-26; the
files are only decoded by ffmpeg, never run, and stay out of the repository.

What each creature is made of, so the ear can tell them apart without looking:
  crab   dry and high: chitin ticks, bone cracks, claws clacking, and the loose
         timber of the hatch it wears. It has no throat, so it never cries out.
  uisce  hollow and wet: hooves, an iron anchor chain, water in the lungs, and a
         whinny with two pitches at once, as real horses have.
  oarsman  low and choked: a man's throat full of sea, an oar, wet rags and bone.
         Lower than the hero, and never clean, so the two are not mistaken.

A tell follows the body through its wind-up and ends a little before the blow
(crab 0.90 s, uisce 1.00 s, oarsman 0.60 s): the short gap makes the blow land harder.
"""

import argparse
import pathlib

import build_foley as foley
import numpy as np
from build_foley import cut, grains, lay, mix, pick, soften, thump
from combat_dsp import MANIFEST, RATE, band, write_take

WINCH = [f"winch - Marker #{n}" for n in (5, 6, 7, 9)]
# name: (author, page, download, files used), as in build_foley.
SOURCES = {
    "creature": (
        "rubberduck",
        "80-cc0-creature-sfx",
        "80-CC0-creature-SFX_0.zip",
        ["bug_01.ogg", "bug_04.ogg", "scream_01.ogg", "scream_02.ogg", "breath.ogg", "cough_01.ogg", "cough_02.ogg"]
        + ["grunt_01.ogg", "grunt_03.ogg", "hurt_05.ogg", "misc_09.ogg", "monster_06.ogg", "grunt_05.ogg", "troll_02.ogg"]
        + ["burble_01.ogg", "burble_02.ogg", "hurt_01.ogg", "cough_03.ogg"],
    ),
    "mw": (
        "rubberduck",
        "100-cc0-metal-and-wood-sfx",
        "100-CC0-wood-metal-SFX.zip",
        [f"wood_hit_{n:02d}.ogg" for n in (1, 3, 4, 5, 6, 7, 8, 9)]
        + [f"wood_falling_{n:02d}.ogg" for n in (1, 2, 3, 4, 5)]
        + [f"wood_cracking_{n:02d}.ogg" for n in (1, 2, 3, 4)]
        + ["wood_squeak_01.ogg", "wood_squeak_02.ogg", "wood_misc_01.ogg"]
        + [f"wood_slam_{n:02d}.ogg" for n in (1, 2, 3, 4)],
    ),
    "rpg80": (
        "rubberduck",
        "80-cc0-rpg-sfx",
        "80-CC0-RPG-SFX_0.zip",
        [f"stones_{n:02d}.ogg" for n in (1, 3, 4)] + [f"chain_{n:02d}.ogg" for n in (1, 2, 3)] + ["creature_misc_02.ogg", "creature_misc_04.ogg"],
    ),
    "winch": ("bart", "chain-winch-sounds", "winch.zip", [f"{name}.wav" for name in WINCH]),
    "bones": ("Zane Little Music", "deep-bone-crackbreak-sfx", "deep_breaks.zip", [f"Deep Break {n}.wav" for n in (1, 5, 7, 9, 10)]),
    "fall": ("rubberduck", "75-cc0-breaking-falling-hit-sfx", "sfx_breaking_and_falling.zip", ["bfh1_hit_02.ogg", "bfh1_hit_06.ogg", "bfh1_hit_07.ogg"]),
    "splash": (
        "rubberduck",
        "40-cc0-water-splash-slime-sfx",
        "water-splash-slime-sfx.zip",
        [f"splash_{n:02d}.ogg" for n in (2, 5, 7, 11, 12, 13, 14)] + [f"slime_{n:02d}.ogg" for n in (1, 4, 8, 12)] + ["loop_bubbles_02.ogg", "loop_bubbles_1.ogg"],
    ),
}
TICKS = ["creature_bug_01", "rpg80_creature_misc_02", "rpg80_creature_misc_04", "creature_bug_04"]
CLACKS = [f"mw_wood_cracking_{n:02d}" for n in (3, 2, 4, 1)]
CRACKS = [f"bones_Deep Break {n}" for n in (9, 5, 7, 1, 10)]


def wood(kind, n, choices):
    return f"mw_wood_{kind}_{pick(choices, n):02d}"


def shape(x, points):
    """Multiplies by a curve through (seconds, dB) points."""
    t = np.arange(len(x)) / RATE
    return x * 10 ** (np.interp(t, [p[0] for p in points], [p[1] for p in points]) / 20)


def rattle(rng, names, times, db, spread=4.0, pitch=1.0, low=None, high=None, tau=0.012):
    """One short grain per time; db is one level or a (first, last) ramp."""
    first, last = db if isinstance(db, tuple) else (db, db)
    out = [np.zeros(1)]
    for i, at in enumerate(times):
        level = np.interp(i, [0, max(len(times) - 1, 1)], [first, last]) + rng.uniform(-spread, 0)
        name = names[int(rng.integers(len(names)))]
        out.append(lay(cut(name), level, max(at, 0), low, high, pitch * rng.uniform(0.85, 1.18), 0.004, tau))
    return mix(*out)


def chain(rng, length, count, db=0.0, bunch=1.6, pitch=0.8):
    """Heavy links knocking: slices of a winch chain, thick with a trace of ring on top."""
    out = [np.zeros(1)]
    for link in range(count):
        at = length * rng.random() ** bunch if link else 0.0
        name = f"winch_{WINCH[int(rng.integers(len(WINCH)))]}"
        start = rng.uniform(0.15, 1.3)
        level = db + rng.uniform(-7, 0) - 6 * at / length
        out.append(lay(cut(name, (start, start + 0.3)), level, at, 260, 7000, pitch * rng.uniform(0.85, 1.15), 0.02, 0.045))
    ring = f"rpg80_chain_{int(rng.integers(1, 4)):02d}"
    out.append(lay(cut(ring), db - 21, 0.01, 1200, 6500, rng.uniform(0.36, 0.55), 0.015, 0.03))
    return mix(*out)


def gurgle(rng, length, db, pitch=0.8):
    """Air going up through water, from a random place in the bubble loops."""
    name = pick(["splash_loop_bubbles_02", "splash_loop_bubbles_1"], int(rng.integers(2)))
    start = rng.uniform(0.2, 2.8)
    return lay(cut(name, (start, start + length * pitch)), db, 0, 150, 3000, pitch, length, 0.1, 0.02)


def whinny(rng, length, pitches, levels, shake=0.05, breath=0.5):
    """A horse's cry with water in it. pitches and levels are (share of length, value).

    Two voices that are not in tune with each other, which is what makes a whinny
    sound like a whinny, shaken 11 to 14 times a second, then shaped by a long
    throat (four resonances) and roughened with breath.
    """
    t = np.arange(int(length * RATE)) / RATE
    share = t / length
    base = np.interp(share, [p[0] for p in pitches], [p[1] for p in pitches]) * rng.uniform(0.95, 1.06)
    wobble = np.sin(2 * np.pi * np.cumsum(rng.uniform(11, 14) * (1 + 0.15 * np.sin(5 * t))) / RATE)
    knots = np.arange(0, length + 0.02, 0.02)
    drift = np.interp(t, knots, rng.normal(0, 0.022, len(knots)))
    cracks = np.interp(t, knots, rng.random(len(knots)) ** 3)  # moments where the throat gives
    pitch = base * (1 + shake * wobble * np.clip(share * 3, 0, 1) + drift)
    voice = np.zeros(len(t))
    for ratio, gain in ((1.0, 1.0), (0.5, 0.9 * cracks), (rng.uniform(2.35, 2.75), 0.6)):
        phase = 2 * np.pi * np.cumsum(pitch * ratio) / RATE
        for h in range(1, 13):
            voice += gain * np.sin(h * phase) / h * (pitch * ratio * h < 9000)
    air = rng.standard_normal(len(t))
    voice = voice / voice.std() + breath * air / air.std() * (1 + 0.6 * wobble) * (0.7 + 1.5 * cracks)
    throat = sum(g * band(voice, f / 1.25, f * 1.25) for f, g in ((750, 1.0), (1500, 1.0), (2700, 0.8), (4200, 0.45)))
    throat *= 1 + 0.35 * wobble * np.clip(share * 3, 0, 1)
    return shape(throat / np.abs(throat).max(), [(p[0] * length, p[1]) for p in levels])


# Shellback Crab


def crab_step(soft, n, rng):
    p = rng.uniform(0.9, 1.15)
    if soft:
        return soften(
            mix(
                lay(cut(pick(TICKS, n)), -7, 0, 900, 4500, p * 0.8, 0.004, 0.012),
                lay(grains(rng, 22, 0.0, 0.07, 900, 5000), -3, 0, None, None, 1, 0.02, 0.025),
                lay(thump(rng, 210, 120, 0.014, 0.08), -5, 0, hold=0.02),
            ),
            4.5,
        )
    return soften(
        mix(
            lay(cut(pick(TICKS, n)), 0, 0, 1200, 9000, p, 0.004, 0.012),
            lay(cut(pick(CLACKS, n + 1)), -6, 0.002, 900, 7000, p * 0.9, 0.004, 0.01),
            lay(cut(wood("hit", n, [6, 3, 5, 7, 1])), -5, 0, 200, 2200, p * 1.2, 0.006, 0.016),
            lay(thump(rng, 170, 95, 0.016, 0.08), -5, 0, hold=0.02),
        ),
        4.5,
    )


def crab_gear(n, rng):
    """The hatch shifting in its seat."""
    knock = lay(cut(wood("falling", n, [4, 2, 1, 3])), 0, 0, 250, 3500, rng.uniform(0.85, 1.05), 0.06, 0.06, 0.004)
    creak = lay(cut(wood("squeak", n, [2, 1])), -8, 0.05, 500, 4000, 0.8, 0.06, 0.06, 0.02)
    return soften(mix(knock, creak), 4.5)


def crab_tell(n, rng):
    """0 to 0.46 s down behind the hatch, to 0.80 s up with the claw open, then a held breath."""
    creak = pick([1, 2, 1], n)
    parts = [
        lay(cut(wood("falling", n, [4, 2, 1]), sharp=10.0), -9, 0, 200, 3000, 0.8, 0.05, 0.05),
        lay(cut(wood("squeak", creak, [2, 1])), -6, 0.06, 200, 3500, 0.55, 0.3, 0.08, 0.05),
        lay(cut("mw_wood_misc_01"), -7, 0.42, 250, 3500, 0.62 + 0.05 * n, 0.2, 0.08, 0.05),
        # Claws clattering, faster and louder as it rears.
        rattle(rng, TICKS, 0.05 + 0.4 * np.linspace(0, 1, 7) ** 0.9, (-14, -8), 3, 0.8, 700),
        rattle(rng, TICKS + CLACKS, 0.44 + 0.38 * np.linspace(0, 1, 17) ** 0.8, (-8, 1), 3, 0.95, 700, 8000, 0.014),
        lay(cut(pick(CRACKS, n)), 0, 0.77, 350, 5000, 1.15, 0.02, 0.025),
    ]
    return soften(mix(*parts), 4.2)


def crab_blow(n, rng):
    """The crusher claw comes down with the whole body behind it; the hatch jumps after."""
    p = rng.uniform(0.92, 1.05)
    parts = [
        lay(cut(wood("slam", n, [1, 4, 2, 3])), 0, 0, 70, 4000, p * 0.85, 0.05, 0.06),
        lay(cut("fall_bfh1_hit_06"), -1, 0, 60, 1500, p, 0.05, 0.07),
        lay(cut(pick(CRACKS, n)), 0, 0.0, 400, 7000, p, 0.03, 0.04),
        lay(cut(pick(CLACKS, n)), -2, 0, 1500, None, 0.9, 0.008, 0.015),
        lay(thump(rng, 120, 58, 0.09, 0.4), 0, 0, hold=0.3),
        lay(cut(f"rpg80_stones_{pick([4, 1, 3], n):02d}"), -8, 0.03, 700, 7000, p, 0.08, 0.1, 0.004),
        lay(cut(wood("falling", n, [1, 5, 2, 4])), -7, 0.09, 250, 4500, 0.9, 0.12, 0.09, 0.004),
        rattle(rng, TICKS, 0.12 + 0.3 * rng.random(6) ** 1.4, (-13, -18), 4),
    ]
    return soften(mix(*parts), 2.8)


def crab_hurt(n, rng):
    """The blade meets timber: a dry click on top of the weapon's own hit."""
    p = rng.uniform(0.95, 1.12)
    parts = [
        lay(cut(wood("hit", n, [4, 1, 6, 3])), 0, 0, 220, 6000, p, 0.02, 0.025),
        lay(cut(pick(CLACKS, n + 2)), -2, 0, 1200, 9000, p, 0.01, 0.018),
        rattle(rng, TICKS + CLACKS, 0.05 + 0.2 * np.sort(rng.random(5)), (-10, -18), 3, 1.0, 600),
    ]
    return soften(mix(*parts), 4.0)


def crab_flinch(n, rng):
    """Rocked back over its feet: timber knocks loose and shell gives."""
    p = rng.uniform(0.88, 1.0)
    parts = [
        lay(cut(wood("slam", n, [2, 3, 1])), 0, 0, 120, 5000, p, 0.04, 0.05),
        lay(cut(pick(CRACKS, n + 1)), -1, 0.004, 350, 7000, p * 1.05, 0.03, 0.04),
        lay(cut(wood("falling", n, [2, 1, 5])), -5, 0.1, 250, 5000, 0.95, 0.14, 0.1, 0.004),
        rattle(rng, TICKS, 0.08 + 0.45 * np.sort(rng.random(9)), (-7, -16), 3, 0.9, 600),
    ]
    return soften(mix(*parts), 3.8)


def crab_death(n, rng):
    """Shell splits, then the legs lose their beat until the hull lands at 0.54 s."""
    parts = [
        lay(cut(pick(CRACKS, n + 2)), 0, 0, 250, 6000, 0.85, 0.04, 0.06),
        lay(cut(pick(CRACKS, n)), -5, 0.13 + 0.03 * n, 500, 7000, 1.15, 0.02, 0.03),
        lay(cut("splash_splash_" + pick(["12", "14", "02"], n)), -9, 0.02, 400, 3500, 0.75, 0.1, 0.08, 0.004),
        rattle(rng, TICKS, 0.06 + 0.42 * np.linspace(0, 1, 13) ** 1.3, (-6, -14), 3, 0.8, 600),
    ]
    return soften(mix(*parts), 4.0)


def crab_fall(n, rng):
    """Hull down, hatch clatters off its seat, legs fold in one after another."""
    parts = [
        lay(cut(wood("slam", n, [4, 1, 3])), 0, 0, 70, 3500, 0.75, 0.06, 0.07),
        lay(cut("fall_bfh1_hit_07"), -2, 0, 60, 1200, 0.9, 0.06, 0.07),
        lay(thump(rng, 105, 55, 0.08, 0.4), -3, 0, hold=0.3),
        lay(cut(wood("falling", n, [5, 1, 3])), -4, 0.06, 200, 4500, 0.8, 0.3, 0.12, 0.004),
        lay(cut(wood("falling", n, [2, 4, 1])), -9, 0.3, 250, 4500, 0.9, 0.2, 0.1, 0.004),
        rattle(rng, TICKS, 0.25 + 0.6 * np.sort(rng.random(9)), (-10, -20), 4, 0.8, 500),
    ]
    return soften(mix(*parts), 3.6)


# Each-uisce


def uisce_step(soft, n, rng):
    """A hoof is a hollow cup of horn: one knock with a pitch, not a slap."""
    p = rng.uniform(0.9, 1.08)
    cup = wood("hit", n, [5, 7, 9, 3, 8])
    if soft:
        parts = [
            lay(cut(cup), -7, 0, 100, 700, p * 0.75, 0.015, 0.025),
            lay(thump(rng, 125, 68, 0.045), 0, 0, hold=0.1),
            lay(grains(rng, 45, 0.0, 0.14, 500, 4500), -8, 0, None, None, 1, 0.03, 0.05),
            lay(cut("splash_splash_" + pick(["14", "13", "12", "02", "05"], n)), -13, 0.01, 600, 4000, 0.9, 0.04, 0.04, 0.004),
        ]
        return soften(mix(*parts), 4.0)
    parts = [
        lay(cut(cup), 0, 0, 180, 2600, p * 0.95, 0.015, 0.028),
        lay(cut(wood("hit", n + 2, [5, 7, 9, 3, 8])), -5, 0.006, 300, 3500, p * 1.3, 0.01, 0.02),
        lay(cut(pick(CLACKS, n)), -7, 0, 1500, 7000, p * 0.8, 0.004, 0.01),
        lay(thump(rng, 130, 72, 0.03), -5, 0, hold=0.1),
        lay(cut("splash_splash_" + pick(["14", "13", "12", "02", "05"], n)), -15, 0.012, 1200, 7000, 0.9, 0.04, 0.04, 0.004),
    ]
    return soften(mix(*parts), 4.2)


def uisce_gear(n, rng):
    """The anchor chain swinging from the bit."""
    return soften(chain(rng, 0.3, 5 + n % 2, 0, 1.0, 0.85), 4.5)


def uisce_tell(n, rng):
    """Dips with a snort, rears, and screams at the top (0.62 to 0.86 s)."""
    top = pick([0.8, 0.7, 0.86], n)
    high = pick([780, 690, 860], n)
    cry = whinny(
        rng,
        0.84,
        [(0, high * 0.42), (0.25, high * pick([0.55, 0.7, 0.45], n)), (top - 0.2, high * 0.9), (top, high), (1, high * 0.62)],
        [(0, -26), (0.2, -14), (top - 0.25, -4), (top, 0), (0.93, -8), (1, -40)],
        pick([0.05, 0.07, 0.04], n),
    )
    rasp = f"creature_scream_{pick([1, 2, 1], n):02d}"
    parts = [
        lay(cut(f"creature_cough_{pick([2, 1, 2], n):02d}"), -9, 0, 250, 5000, 0.7, 0.08, 0.05, 0.004),
        lay(cry, 0, 0.09, hold=1.0),
        lay(cut(rasp), -10, 0.36, 500, 4500, 0.66 + 0.05 * n, 0.4, 0.05, 0.3),
        shape(gurgle(rng, 0.8, -7), [(0, -8), (0.6, 0), (0.8, -12)]),
        lay(chain(rng, 0.5, 6, 0, 0.8), -9, 0.22, hold=0.5),
    ]
    return soften(mix(*parts), 3.4)


def uisce_blow(n, rng):
    """Both fore hooves at once, half a tonne behind them, and the chain thrown forward."""
    p = rng.uniform(0.92, 1.04)
    parts = [
        lay(cut(wood("slam", n, [3, 1, 4, 2])), 0, 0, 60, 3500, p * 0.8, 0.05, 0.07),
        lay(cut(wood("hit", n, [5, 9, 7, 8])), -1, 0, 150, 2500, p * 0.8, 0.02, 0.03),
        lay(cut(wood("hit", n, [7, 5, 8, 9])), -3, 0.013, 150, 2500, p * 0.9, 0.02, 0.03),
        lay(cut("fall_bfh1_hit_07"), -2, 0, 55, 900, p, 0.06, 0.08),
        lay(thump(rng, 110, 50, 0.11, 0.45), 1, 0, hold=0.35),
        lay(chain(rng, 0.45, 11, 0), -5, 0.015, hold=0.4),
        lay(cut("splash_splash_" + pick(["05", "02", "13", "12"], n)), -8, 0.01, 500, 6000, 0.8, 0.1, 0.1, 0.003),
    ]
    return soften(mix(*parts), 2.8)


def uisce_hurt(n, rng):
    """It does not flinch, so only the breath jumps, and the chain."""
    parts = [
        lay(cut(f"creature_cough_{pick([1, 2], n):02d}"), 0, 0, 220, 4500, rng.uniform(0.62, 0.78), 0.06, 0.05),
        lay(chain(rng, 0.2, 4, 0), -5, 0.01, hold=0.3),
        lay(gurgle(rng, 0.25, 0), -10, 0.03, hold=0.15),
    ]
    return soften(mix(*parts), 4.0)


def uisce_stagger(n, rng):
    """Head flung up: the cry starts at its top and breaks, the chain whips."""
    cry = whinny(
        rng, 0.75, [(0, 900), (0.15, 960), (0.5, pick([640, 780, 540], n)), (1, pick([360, 300, 420], n))], [(0, -2), (0.1, 0), (0.5, -7), (0.85, -18), (1, -40)], 0.08, 0.7
    )
    parts = [
        lay(cry, 0, 0, hold=1.0),
        lay(cut(f"creature_scream_{pick([2, 1, 2], n):02d}"), -8, 0, 500, 5500, 0.7 + 0.06 * n, 0.2, 0.08),
        lay(chain(rng, 0.6, 12, 0), -5, 0.03, hold=0.6),
        lay(gurgle(rng, 0.5, 0), -9, 0.3, hold=0.4),
    ]
    return soften(mix(*parts), 3.6)


def uisce_death(n, rng):
    """The cry sinks and drowns before the body lands at 0.88 s."""
    cry = whinny(
        rng, 0.85, [(0, 700), (0.2, pick([640, 740, 560], n)), (0.6, pick([380, 460, 330], n)), (1, 210)], [(0, -3), (0.12, 0), (0.5, -5), (0.85, -14), (1, -30)], 0.1, 0.8
    )
    parts = [
        lay(cry, 0, 0, hold=1.0),
        lay(cut("creature_breath"), -8, 0.1, 300, 5000, 0.7, 0.3, 0.1, 0.02),
        shape(gurgle(rng, 0.85, 0, 0.65), [(0, -20), (0.35, -6), (0.6, -1), (0.85, -3)]),
        lay(chain(rng, 0.7, 7, 0, 1.0), -9, 0.08, hold=0.7),
    ]
    return soften(mix(*parts), 3.6)


def uisce_fall(n, rng):
    """A horse's weight on its side, then the chain comes down on the ground."""
    parts = [
        lay(cut(f"fall_bfh1_hit_{pick(['02', '07', '02'], n)}"), 0, 0, 55, 1800, rng.uniform(0.75, 0.85), 0.07, 0.09),
        lay(cut(wood("slam", n, [4, 3, 1])), -4, 0, 60, 2000, 0.7, 0.05, 0.07),
        lay(thump(rng, 100, 48, 0.12, 0.5), 0, 0, hold=0.4),
        lay(cut("splash_splash_" + pick(["05", "02", "13"], n)), -5, 0.0, 300, 5000, 0.7, 0.12, 0.12, 0.003),
        lay(chain(rng, 0.5, 13, 0, 1.2), -4, 0.07, hold=0.6),
    ]
    return soften(mix(*parts), 3.4)


def uisce_burst(n, rng):
    """The hide gives way to seawater: a sheet of water, its fall, then iron and drops."""
    parts = [
        lay(cut("splash_splash_" + pick(["07", "05", "11"], n)), 0, 0, 200, 7000, 0.72, 0.4, 0.25, 0.002),
        lay(cut("splash_splash_" + pick(["11", "07", "05"], n)), -2, 0.06, 150, 5000, 0.62, 0.4, 0.3, 0.01),
        lay(cut("splash_splash_02"), -1, 0, 100, 2500, 0.65, 0.1, 0.12),
        lay(thump(rng, 140, 60, 0.1, 0.4), -6, 0, hold=0.3),
        lay(chain(rng, 0.45, 9, 0, 1.0, 0.9), -9, 0.28, hold=0.5),
        lay(foley.droplets(rng, 14, 0.25, 1.4, 900, 2600), -24, hold=1.0, tau=0.3),
        lay(gurgle(rng, 1.1, 0), -11, 0.35, hold=0.7),
    ]
    return soften(mix(*parts), 4.0)


# Drowned Oarsman


def slide(x, first, last):
    """Bends pitch from first to last (1 = as recorded) over the length of x."""
    speed = np.geomspace(first, last, int(len(x) * 2 / (first + last)))
    return np.interp(np.cumsum(speed), np.arange(len(x)), x, right=0.0)


def drowned(rng, name, first, last, water=0.7, drive=2.5):
    """A man's voice with the sea in it: lowered, choked by bubbles, roughened.

    The roughness also puts weight above 400 Hz, where a small speaker can play it.
    """
    x = slide(cut(f"creature_{name}"), first, last)
    start = rng.uniform(0.2, 2.0)
    bubbles = foley.envelope(cut("splash_loop_bubbles_02", (start, start + len(x) / RATE + 0.1)), 12.0)[: len(x)]
    bubbles = np.pad(bubbles, (0, len(x) - len(bubbles)), mode="edge")
    x = x * (1 - water + water * np.clip(bubbles / np.percentile(bubbles, 75), 0, 1.6))
    x = np.tanh(drive * x / np.percentile(np.abs(x), 99))
    x = band(x, low=110)  # deeper than this only muddies a pack
    return x + 1.4 * band(x, 500, 2600, 1)


def sweep(rng, start, length, f0, f1):
    """The oar's blade through the air: noise that rises to its end."""
    n = int(length * RATE)
    noise = rng.standard_normal(n)
    share = np.linspace(0, 1, n)
    out = sum(np.clip(1 - np.abs(share * 3 - k), 0, 1) * band(noise, f / 1.5, f * 1.5) for k, f in enumerate(np.geomspace(f0, f1, 4)))
    return np.concatenate([np.zeros(int(start * RATE)), out * share**1.5])


def oar_knock(n):
    return cut(wood("hit", n, [6, 3, 7, 4]))


def oarsman_spot(n, rng):
    """It smells the ember: water drains from the throat, then a long low groan."""
    name = pick(["grunt_01", "monster_06", "troll_02"], n)
    pitch = pick([0.85, 0.66, 0.68], n)
    parts = [
        lay(cut(f"creature_burble_{pick([2, 1, 2], n):02d}"), -7, 0, 200, 3500, 0.8, 0.12, 0.1),
        lay(drowned(rng, name, pitch * 0.9, pitch), 0, 0.1, 90, 4500, hold=0.45, tau=0.1, rise=0.08),
        lay(cut("creature_breath"), -12, 0.05, 400, 5000, 0.7, 0.4, 0.1, 0.05),
    ]
    return soften(mix(*parts), 3.4)


def oarsman_tell(n, rng):
    """Oar up with a creak and a filling growl to 0.42 s, then the blade comes round."""
    name = pick(["misc_09", "grunt_01", "troll_02", "monster_06"], n)
    pitch = pick([0.68, 0.78, 0.6, 0.62], n)
    growl = drowned(rng, name, pitch * 0.85, pitch * 1.2, 0.5, 3.5)
    parts = [
        lay(oar_knock(n), -12, 0, 300, 3500, 0.8, 0.02, 0.03),
        lay(cut(wood("squeak", n, [2, 1])), -13, 0.02, 250, 3500, 0.6 + 0.05 * n, 0.25, 0.06, 0.02),
        shape(lay(growl, 0, 0.01, 90, 5000, hold=0.4, tau=0.03, rise=0.01), [(0, -10), (0.15, -8), (0.3, -3), (0.4, 0), (0.47, -4)]),
        lay(sweep(rng, 0.0, 0.17, 500, 2200), -4, 0.4, hold=0.5),
    ]
    return soften(mix(*parts)[: int(0.57 * RATE)], 3.6)


def oarsman_blow(n, rng):
    """An oar's flat on a body: wet timber, a dull slap, no ring."""
    p = rng.uniform(0.93, 1.06)
    parts = [
        lay(cut(wood("slam", n, [2, 3, 1, 4])), 0, 0, 90, 4500, p, 0.03, 0.045),
        lay(oar_knock(n), -1, 0, 250, 5000, p, 0.015, 0.025),
        lay(cut(f"splash_slime_{pick([1, 8, 4, 12], n):02d}"), -4, 0, 300, 5000, p, 0.04, 0.05),
        lay(thump(rng, 135, 66, 0.06, 0.3), -1, 0, hold=0.15),
        lay(cut("splash_splash_" + pick(["14", "12", "13", "02"], n)), -11, 0.03, 600, 5000, 0.9, 0.08, 0.08, 0.004),
    ]
    return soften(mix(*parts), 3.2)


def oarsman_miss(n, rng):
    """The blade digs into the ground beside him: earth and a tired creak."""
    p = rng.uniform(0.9, 1.08)
    parts = [
        lay(oar_knock(n + 1), -3, 0, 150, 2200, p * 0.8, 0.012, 0.02),
        lay(thump(rng, 150, 80, 0.03, 0.15), 0, 0, hold=0.08),
        lay(grains(rng, 40, 0.0, 0.14, 500, 4000), -7, 0, None, None, 1, 0.03, 0.05),
        lay(cut(wood("squeak", n, [1, 2])), -13, 0.05, 300, 3000, 0.7, 0.06, 0.05, 0.02),
    ]
    return soften(mix(*parts), 4.0)


def oarsman_hurt(n, rng):
    """Breath and water knocked out of it: short, because it plays under every hit."""
    name = pick(["hurt_05", "grunt_03", "hurt_01", "grunt_05"], n)
    pitch = pick([0.86, 0.95, 0.66, 0.5], n)
    parts = [
        lay(drowned(rng, name, pitch * 1.15, pitch * 0.8, 0.4), 0, 0, 120, 4500, hold=0.1, tau=0.05),
        lay(cut(f"splash_slime_{pick([4, 12, 1, 8], n):02d}"), -5, 0, 400, 5000, 1.0, 0.03, 0.04),
        lay(cut(f"creature_cough_{pick([2, 1, 3, 2], n):02d}"), -9, 0.02, 400, 4000, 0.75, 0.08, 0.05),
    ]
    return soften(mix(*parts), 3.8)


def oarsman_death(n, rng):
    """The cry sinks and drowns, bones let go, and the sea runs out of him."""
    name = pick(["troll_02", "grunt_01", "monster_06", "misc_09"], n)
    pitch = pick([0.78, 0.98, 0.62, 0.85], n)
    parts = [
        lay(drowned(rng, name, pitch * 1.25, pitch * 0.55, 0.45, 3.0), 0, 0, 100, 5000, hold=0.2, tau=0.16, rise=0.002),
        lay(cut(pick(CRACKS, n)), -3, 0, 300, 6000, 0.95, 0.03, 0.05),
        lay(cut(f"creature_burble_{pick([1, 2], n):02d}"), -9, 0.3, 200, 3500, 0.7, 0.4, 0.15, 0.08),
        rattle(rng, CRACKS + CLACKS, 0.28 + 0.4 * np.sort(rng.random(7)), (-9, -18), 4, 1.1, 400, 6000, 0.02),
        lay(cut("splash_splash_" + pick(["07", "11", "05", "07"], n)), -9, 0.42, 200, 5000, 0.7 + 0.05 * n, 0.25, 0.2, 0.02),
        shape(gurgle(rng, 0.8, -13, 0.7), [(0, -30), (0.45, -30), (0.6, 0)]),
    ]
    return soften(mix(*parts), 3.4)


def oarsman_fall(n, rng):
    """A drowned man's weight in wet rags, flat on the ground; then his oar comes down and bounces."""
    p = rng.uniform(0.92, 1.06)
    drop = pick([0.09, 0.13, 0.1, 0.11], n)
    bounce = drop + pick([0.11, 0.09, 0.08, 0.12], n)
    parts = [
        lay(cut(f"fall_bfh1_hit_{pick(['07', '02', '06', '07'], n)}"), 0, 0, 60, 1400, p * 0.95, 0.05, 0.06),
        lay(thump(rng, 125, 62, 0.06, 0.3), -2, 0, hold=0.15),
        lay(cut(f"splash_slime_{pick([8, 1, 12, 4], n):02d}"), -4, 0, 250, 4000, p * 0.8, 0.05, 0.06),
        lay(cut("splash_splash_" + pick(["13", "12", "02", "14"], n)), -10, 0.02, 400, 4500, 0.75, 0.08, 0.08, 0.004),
        lay(oar_knock(n + 2), -6, drop, 180, 3500, p * 0.8, 0.02, 0.03),
        lay(oar_knock(n + 1), -12, bounce, 250, 3500, p * 0.9, 0.015, 0.025),
        lay(oar_knock(n), -18, bounce + 0.08, 300, 3500, p, 0.01, 0.02),
    ]
    return soften(mix(*parts), 3.6)


def oarsman_crumble(n, rng):
    """What held him together is gone: ash runs out for half a second, small bones drop through it."""
    length = 0.5
    run = band(rng.standard_normal(int(length * RATE)), 350, 2600, 1)
    run = foley.chatter(run / run.std(), rng, 38, 0.8)
    parts = [
        shape(lay(run, -6, 0, hold=1.0), [(0, -14), (0.12, 0), (0.3, -3), (length, -24)]),
        shape(grains(rng, 150, 0.0, length, 600, 3800), [(0, -8), (0.1, 0), (length, -12)]) * 0.5,
        rattle(rng, CRACKS + CLACKS, 0.02 + 0.45 * np.sort(rng.random(6 + n % 3)), (-3, -12), 5, 1.15, 500, 5000, 0.014),
        lay(thump(rng, 150, 80, 0.05, 0.2), -9, 0.05, hold=0.1),
    ]
    return soften(mix(*parts), 4.0)


# Noticing the hero. Short, and out of the way of the first step 0.3 s later. Each
# must not be taken for the same creature's tell: few sounds that stop, no rise.


def crab_spot(n, rng):
    """It halts under its hatch, then snaps its claws at you: one, two."""
    p = rng.uniform(0.9, 1.06)
    second = pick([0.15, 0.12, 0.18], n)
    parts = [
        lay(cut(wood("falling", n, [2, 4, 1])), -5, 0, 220, 3200, p * 0.85, 0.04, 0.045),
        lay(cut(pick(CLACKS, n)), -4, 0.03, 700, 8000, p * 0.85, 0.012, 0.02),
        lay(cut(wood("hit", n, [6, 3, 5])), -5, 0.03, 300, 3500, p * 1.2, 0.01, 0.018),
        lay(cut(pick(CLACKS, n + 1)), 0, second, 700, 8000, p * 0.95, 0.014, 0.024),
        lay(cut(wood("hit", n, [3, 5, 6])), -1, second, 300, 3500, p * 1.35, 0.01, 0.02),
        lay(cut(wood("squeak", n, [2, 1])), -14, second + 0.03, 400, 3500, 0.8, 0.05, 0.05, 0.02),
    ]
    return soften(mix(*parts), 4.2)


def uisce_spot(n, rng):
    """A horse's alarm snort: one hard breath that flaps the nostrils, wet, and the chain as the head comes up."""
    length = pick([0.5, 0.42, 0.56], n)
    t = np.arange(int(length * RATE)) / RATE
    knots = np.arange(0, length + 0.05, 0.05)
    uneven = 1 + np.interp(t, knots, rng.normal(0, 0.12, len(knots)))
    flaps = np.cumsum(np.geomspace(pick([34, 38, 30], n), 19, len(t)) * uneven) / RATE
    flap = np.clip(np.sin(2 * np.pi * flaps), 0, 1) ** 0.7
    air = rng.standard_normal(len(t))
    nose = sum(g * band(air, f / 1.3, f * 1.3) for f, g in ((420, 1.5), (1050, 1.0), (2300, 0.55)))
    nose *= 0.18 + flap * np.clip(t / 0.05, 0.4, 1)
    nose = np.tanh(nose / nose.std())  # no single flap may stand out over the breath
    parts = [
        lay(shape(nose, [(0, -3), (0.04, 0), (0.16, -3), (length, -26)]), 0, 0, hold=1.0, rise=0.004),
        lay(cut(f"creature_cough_{pick([1, 2, 1], n):02d}"), -13, 0, 200, 3500, 0.62 + 0.05 * n, 0.05, 0.05, 0.003),
        lay(gurgle(rng, 0.3, 0), -12, 0.06, hold=0.2),
        lay(chain(rng, 0.25, 5, 0, 1.0), -9, 0.1, hold=0.3),
    ]
    return soften(mix(*parts), 3.8)


MAKERS = {
    "mob_crab_step_hard": lambda n, r: crab_step(False, n, r),
    "mob_crab_step_soft": lambda n, r: crab_step(True, n, r),
    "mob_crab_gear": crab_gear,
    "mob_crab_tell": crab_tell,
    "mob_crab_blow": crab_blow,
    "mob_crab_hurt": crab_hurt,
    "mob_crab_flinch": crab_flinch,
    "mob_crab_death": crab_death,
    "mob_crab_fall": crab_fall,
    "mob_uisce_step_hard": lambda n, r: uisce_step(False, n, r),
    "mob_uisce_step_soft": lambda n, r: uisce_step(True, n, r),
    "mob_uisce_gear": uisce_gear,
    "mob_uisce_tell": uisce_tell,
    "mob_uisce_blow": uisce_blow,
    "mob_uisce_hurt": uisce_hurt,
    "mob_uisce_stagger": uisce_stagger,
    "mob_uisce_death": uisce_death,
    "mob_uisce_fall": uisce_fall,
    "mob_uisce_burst": uisce_burst,
    "mob_oarsman_spot": oarsman_spot,
    "mob_oarsman_tell": oarsman_tell,
    "mob_oarsman_blow": oarsman_blow,
    "mob_oarsman_miss": oarsman_miss,
    "mob_oarsman_hurt": oarsman_hurt,
    "mob_oarsman_death": oarsman_death,
    "mob_oarsman_fall": oarsman_fall,
    "mob_oarsman_crumble": oarsman_crumble,
    "mob_crab_spot": crab_spot,
    "mob_uisce_spot": uisce_spot,
}


def build():
    for index, (key, make) in enumerate(MAKERS.items()):
        for n in range(MANIFEST[key]["variants"]):
            row = write_take(key, n + 1, make(n, np.random.default_rng([157, index, n])))
            print("{key}_{take}  {lufs:.1f} LUFS  {peak_dbfs:.1f} dBFS  {seconds:.2f} s".format(**row))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source_dir", type=pathlib.Path, help="folder outside the repository for the CC0 downloads")
    parser.add_argument("--fetch", action="store_true", help="download and decode the sources first")
    options = parser.parse_args()
    foley.source_dir = options.source_dir
    if options.fetch:
        foley.fetch(options.source_dir, SOURCES)
    build()
