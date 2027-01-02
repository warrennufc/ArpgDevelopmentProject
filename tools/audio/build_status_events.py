"""Builds the bursts by damage type, the big status moments and the hero's Barrier:
burst_fire, burst_frost, burst_lightning, burst_chaos, status_stagger, status_freeze,
status_shatter, status_overload, status_ignite and hero_barrier (specs 0008 and 0009).

    python tools/audio/build_status_events.py --source-dir /tmp/weapon_src --fetch   # first run
    python tools/audio/build_status_events.py --source-dir /tmp/weapon_src           # rebuild

Shares its tools, seeding and most recordings with build_weapons.py: same sources in,
same files out. The folder may be the one build_weapons.py already filled. SOURCES adds
packs for ice, glass, sparks and blasts, each CC0 (licence read on its page, 2027-01-02).

All but the Barrier start on the tick of a weapon's hit. The hit owns the first 100 ms
and the middle of the spectrum, so each keeps a place of its own:
  burst_fire       a whump under 150 Hz that swells after the blow, then falling embers
  burst_frost      a dry crack, then ice from 2 kHz up that rains for most of a second
  burst_lightning  a snap from 2 kHz up and a short, rough buzz
  burst_chaos      a wet gulp, a dark breath drawn inwards, and flies that scatter
  status_stagger   a dull jolt of body and harness at 200 to 900 Hz, no edge
  status_freeze    ticks of ice that close up faster and faster and lock
  status_shatter   the biggest: a slab breaks, a sheet of ice bursts, the pieces rain
  status_overload  two claps 90 ms apart, as the two flashes, then a low roll
  status_ignite    a soft catch of flame, and the first crackles
  hero_barrier     thick glass struck through cloth: a short, dull ring
"""

import argparse
import pathlib

import build_weapons as weapons
import numpy as np
from build_weapons import (
    APPAREL,
    CRUNCH,
    FLARE,
    LEAVES,
    PUNCH,
    TOWEL,
    WETBREAK,
    WINGS,
    WOOD,
    band,
    click,
    crackle,
    fades,
    flame,
    grain,
    mix,
    ms,
    pick,
    splat,
    thump,
    unit,
)
from combat_dsp import RATE

# (folder = page name on opengameart.org, file)
SOURCES = (
    ("ice-breakingshattering", "IceShatters_0.zip"),  # IgnasD
    ("electricity-sound-effects-0", "spark.wav"),  # BMacZero (Brian MacIntosh): a real Tesla coil
    ("electricity-sound-effects-0", "continuousspark.wav"),
    ("75-cc0-breaking-falling-hit-sfx", "sfx_breaking_and_falling.zip"),  # rubberduck
    ("100-cc0-sfx", "100-CC0-SFX_0.zip"),  # rubberduck
    ("25-cc0-bang-firework-sfx", "25-CC0-bang-sfx.zip"),  # rubberduck: real fireworks
    ("4-dry-snow-steps", "qubodup-snow_steps_dry_0.7z"),  # Iwan "qubodup" Gabovitch
)
ICE = "ice-breakingshattering/LedasLuzta%s.ogg"
SPARK = "electricity-sound-effects-0/spark.wav"
BUZZ = "electricity-sound-effects-0/continuousspark.wav"
BREAK = "75-cc0-breaking-falling-hit-sfx/bfh1_%s.ogg"
OBJECT = "100-cc0-sfx/%s.ogg"
BANG = "25-cc0-bang-firework-sfx/%s.ogg"
SNOW = "4-dry-snow-steps/snow_step_dry-%02d.flac"
SHARED = (APPAREL, CRUNCH, FLARE, weapons.FIRE, LEAVES, PUNCH, TOWEL, WETBREAK, WINGS, WOOD, weapons.SPLATS[0][0])

# Ice is dry: pieces that ring like a bottle are left to Shatter, and only a few there.
CHIPS = (ICE % "", ICE % "2", ICE % "4", *(BREAK % f"rock_falling_{n:02d}" for n in (4, 5, 9)), BREAK % "hit_05", BREAK % "hit_09")
PANES = (*(BREAK % f"glass_{n}" for n in ("breaking_01", "breaking_03", "breaking_05", "falling_02", "falling_04")), OBJECT % "glass_03")


def since(length, start=0.0):
    """Milliseconds of every sample, counted from `start` and never below 0."""
    return np.maximum(np.arange(ms(length)) / ms(1) - start, 0)


def swell(x, attack, hold, decay):
    """Gives a sound a rise of `attack` ms, `hold` ms at the top and a fall of `decay` ms."""
    t = np.arange(len(x)) / ms(1)
    return unit(fades(x * np.minimum(1, (t + 0.5) / attack) ** 1.5 * np.exp(-np.maximum(t - attack - hold, 0) / decay)))


def rain(rng, files, length, count, start, bunch, low, speeds, decays, drop=14.0):
    """Pieces landing one by one: `bunch` above 1 puts most of them early."""
    out = np.zeros(ms(length))
    for _ in range(count):
        part = rng.random() ** bunch
        piece = grain(str(rng.choice(files)), 90, speed=rng.uniform(*speeds), low=low, high=11000, decay=rng.uniform(*decays))
        i = ms(start + (length - start - 40) * part)
        piece = piece[: len(out) - i]
        out[i : i + len(piece)] += piece * 10 ** ((rng.uniform(-9, 0) - drop * part) / 20)
    return unit(out)


def dust(rng, length, low, decay):
    """Fine ice or ash in the air, so the gaps between the pieces are never a hole."""
    return unit(fades(band(rng.standard_normal(ms(length)), low, 9000) * np.exp(-since(length) / decay), 20, 60))


def trimmed(x):
    """Cuts the end that nobody hears, 50 dB under the loudest moment."""
    level = weapons.envelope(x, 10)
    return x[: np.flatnonzero(level > level.max() * 10 ** (-50 / 20))[-1] + ms(12)]


def blast(take, files, length, speed, high, decay):
    """The body of a real firework, slowed down until it is weight and not a bang."""
    return grain(BANG % pick(files, take), length, speed=speed, low=34, high=high, decay=decay)


# --- A body bursts ----------------------------------------------------------------


def burst_fire(take, rng):
    """The fire inside him lets go: a low whump that opens behind the blow, then embers fall."""
    s = rng.uniform(0.96, 1.05)
    length = pick((1080, 900, 1170, 980), take)
    attack = pick((34, 18, 52, 26), take)
    return mix(
        length,
        (0, -5, click(rng, 300, 2600, 3)),
        (0, 3, thump(rng, 52 * s, pick((105, 80, 120, 92), take))),
        (0, 6, swell(blast(take, ("cannon_01", "cannon_04", "bang_03", "bang_09"), 620, 0.5 * s, 420, 190), attack, 30, pick((150, 105, 180, 125), take))),
        (0, 0, flame(rng, length - 60, 0.34 * s, attack + 20, pick((190, 130, 230, 150), take), low=60, high=800)),
        (20, -8, flame(rng, 520, 0.8 * s, 45, 110, low=600, high=4200)),
        (0, -7, grain(CRUNCH % pick((4, 5, 5, 4), take), 220, speed=0.8 * s, low=120, high=2500, decay=55)),
        (40, -19, dust(rng, length - 50, 900, length * 0.45)),
        (60, -2, crackle(rng, length - 70, pick((46, 34, 58, 40), take), bunch=pick((1.3, 1.9, 1.0, 1.5), take))),
    )


def burst_frost(take, rng):
    """He breaks like river ice: one dry crack, then hard little pieces all over the stones."""
    s = rng.uniform(0.95, 1.05)
    length = pick((880, 1040, 760, 950), take)
    return mix(
        length,
        (0, 0, click(rng, 1800, 9000, 1.5)),
        (0, 2, grain(BREAK % pick(("rock_hit_01", "hit_04", "rock_breaking_03", "wood_breaking_03"), take), 130, speed=0.7 * s, low=300, decay=32)),
        (0, -1, grain(ICE % pick(("33", "4", "", "5"), take), 420, speed=pick((0.78, 0.7, 0.85, 0.74), take), low=900, decay=95)),
        (0, 2, thump(rng, 150 * s, 30)),
        (10, -17, dust(rng, length - 20, 2500, length * 0.4)),
        (4, -4, grain(BREAK % pick(("rock_breaking_01", "misc_07", "rock_breaking_01", "misc_06"), take), 240, speed=0.85 * s, low=350, decay=60)),
        (pick((70, 105, 55, 88), take), -3, grain(ICE % pick(("4", "33", "2", ""), take), 260, speed=0.9 * s, low=1500, decay=70)),
        (0, 1, rain(rng, CHIPS, length - 10, pick((54, 66, 44, 60), take), 40, pick((1.3, 1.0, 1.7, 1.15), take), 1600, (0.75, 1.35), (5, 16))),
    )


def buzz(rng, length, rate, decay):
    """A real spark gap, chopped at an uneven rate so it spits and never hums a note."""
    x = np.tile(grain(BUZZ, 200, speed=0.6, low=400, sharp=False), int(length / 200) + 2)[: ms(length)]
    gate, at = np.zeros(ms(length)), 0.0
    while at < length:
        tooth = np.exp(-since(length, at) / rng.uniform(1.6, 3.4)) * (np.arange(ms(length)) >= ms(at))
        gate = np.maximum(gate, tooth * rng.uniform(0.35, 1.0))
        at += 1000 / (rate * rng.uniform(0.65, 1.5))
    return unit(fades(x * gate * np.exp(-since(length) / decay), 0.3, 30))


def burst_lightning(take, rng):
    """Thrown up in sparks: the snap of the arc, a hard clap behind it and a last dirty buzz."""
    s = rng.uniform(0.95, 1.06)
    length = pick((520, 640, 430, 570), take)
    return mix(
        length,
        (0, -2, click(rng, 2500, 14000, 1.8)),
        (0, 0, grain(SPARK, 150, speed=pick((0.7, 0.55, 0.85, 0.62), take), low=600, decay=32)),
        (0, 4, grain(BANG % pick(("shot_02", "shot_03", "shot_01", "cannon_05"), take), 320, speed=pick((0.9, 1.1, 0.8, 1.0), take), low=180, high=5000, decay=pick((62, 85, 48, 72), take))),
        (0, 0, thump(rng, 105 * s, 30)),
        (pick((34, 48, 26, 40), take), -2, grain(SPARK, 90, speed=1.15 * s, low=1800, decay=16)),
        (6, -1, buzz(rng, length - 20, pick((92, 74, 110, 83), take), pick((130, 175, 95, 150), take))),
        (40, -6, rain(rng, (SPARK, BUZZ), length - 50, pick((12, 17, 9, 14), take), 30, 1.4, 2500, (0.9, 1.6), (2, 6))),
    )


def flies(rng, length, count, peak):
    """A swarm: dry leaf grit beaten by wings. Every fly has its own drifting rate, so no note forms."""
    out, t = np.zeros(ms(length)), since(length)
    for _ in range(count):
        grid = np.arange(0, length + 40, 20)
        drift = np.cumsum(rng.standard_normal(len(grid))) * 0.045
        rate = rng.uniform(110, 290) * np.exp(np.interp(t, grid, np.clip(drift, -0.35, 0.35)))
        grid = np.arange(0, length + 5, 5)
        rate *= 1 + 0.25 * np.interp(t, grid, rng.standard_normal(len(grid)))  # no two beats alike
        phase = np.cumsum(rate) / RATE + rng.random()
        wing = np.exp(-(((phase % 1) - 0.3) ** 2) / 0.012) - 0.6 * np.exp(-(((phase % 1) - 0.7) ** 2) / 0.02)
        grit = grain(LEAVES % int(rng.choice((13, 15, 17, 18))), length, speed=0.5, low=300, high=5000, sharp=False)
        grit = np.pad(grit, (0, max(0, ms(length) - len(grit))))[: ms(length)]
        body = band(0.5 * wing * rng.uniform(0.6, 1.2) + 1.6 * np.abs(wing) * grit, 350, rng.uniform(3000, 7000))
        near, width = peak + (length - peak) * rng.random() ** 1.3 * 0.85, rng.uniform(60, 150)
        out += unit(body) * np.exp(-(((t - near) / width) ** 2)) * 10 ** ((rng.uniform(-8, 0) - 11 * near / length) / 20)
    return unit(fades(out, 20, 70))


def indraw(take, rng, length, speed):
    """A dark breath drawn in: fire and wings played backwards, closing on nothing."""
    fire = flame(rng, length, speed, 12, length * 0.3, low=80, high=900)[::-1]
    wing = band(grain(WINGS, length, at=pick((0.0, 1.0, 2.0, 1.0), take), speed=0.9, low=50, decay=length * 0.35), high=700)[::-1]
    return fades(mix(length, (0, 0, fire), (0, 0, wing[: ms(length)])), 4, 6)


def burst_chaos(take, rng):
    """He comes apart into flies: a wet gulp, the air pulled in where he stood, the swarm let go."""
    s = rng.uniform(0.95, 1.05)
    length = pick((1080, 920, 1200, 1000), take)
    drawn = pick((210, 160, 260, 185), take)
    return mix(
        length,
        (0, -3, click(rng, 250, 1800, 3)),
        (0, 3, grain(TOWEL % pick((35, 39, 34, 38), take), 200, speed=0.6 * s, low=90, high=1600, decay=45)),
        (0, -2, splat(take, 260, speed=0.55 * s, low=120, high=2200, decay=70)),
        (10, 2, indraw(take, rng, drawn, pick((0.45, 0.55, 0.38, 0.5), take))),
        (10 + drawn, 1, thump(rng, 62 * s, pick((60, 48, 75, 54), take))),
        (10 + drawn, -4, splat(take + 1, 240, speed=0.5 * s, low=90, high=1500, decay=70)),
        (drawn * 0.5, -5, flies(rng, length - drawn * 0.5 - 10, pick((34, 28, 44, 24), take), drawn * pick((0.6, 0.9, 0.5, 1.5), take))),
    )


# --- The big status moments ---------------------------------------------------------


def status_stagger(take, rng):
    """His weight goes the wrong way: a dull blow through the body and everything strapped to it."""
    s = rng.uniform(0.95, 1.05)
    shake = pick((60, 98, 42, 128), take)
    harness = ("metal_sheet_05", "metal_sheet_03", "metal_slam_01", "metal_sheet_06")
    return mix(
        pick((400, 470, 340, 435), take),
        (0, -4, click(rng, 350, 2200, 3)),
        (0, 0, thump(rng, 205 * s, 32)),
        (0, 1, grain(PUNCH % pick((25, 20, 28, 7), take), 240, speed=1.05 * s, low=220, high=1800, decay=55)),
        (0, 1, grain(WOOD % pick(("wood_misc_04", "wood_close_01", "wood_misc_03", "wood_slam_02"), take), 200, speed=0.85 * s, low=300, high=2200, decay=46)),
        (5, -2, grain(APPAREL % f"quiver-leather-squeeze-{pick((5, 13, 8, 3), take):02d}", 260, speed=0.7, low=300, high=2600, decay=90)),
        # He catches himself: everything he wears comes after, when the weapon's hit has gone by.
        (shake, pick((1, 2, -1, 0), take), grain(WOOD % pick(harness, take), 260, speed=0.75 * s, low=300, high=2600, decay=pick((70, 90, 50, 62), take))),
        (shake, -2, grain(PUNCH % pick((7, 25, 20, 28), take), 200, speed=0.85 * s, low=180, high=1200, decay=50)),
        (shake + 8, -9, grain(APPAREL % f"belt-buckle-{pick((5, 3, 5, 1), take):02d}", 160, speed=0.45 * s, low=900, high=4000, decay=40)),
        (shake * pick((2.3, 2.0, 2.6, 1.5), take), pick((-7, -9, -10, -2), take), grain(WOOD % pick(harness, take + 1), 200, speed=0.9 * s, low=350, high=2800, decay=45)),
    )


def status_freeze(take, rng):
    """Ice runs over him: ticks that close up faster and faster, a groan under load, and it locks."""
    s = rng.uniform(0.95, 1.05)
    length = pick((470, 560, 390, 510), take)
    locked = pick((250, 320, 185, 285), take)
    layers = [(0, 1, grain(ICE % pick(("2", "4", "", "33"), take), 110, speed=0.9 * s, low=1800, decay=18)), (0, -2, click(rng, 2500, 10000, 1))]
    at, gap = 16.0, locked / pick((7.0, 8.0, 6.0, 7.5), take)
    while at < locked:
        part = at / locked
        piece = grain(str(rng.choice(CHIPS)), 60, speed=rng.uniform(0.9, 1.1) * (0.85 + 0.55 * part), low=2200, high=12000, decay=rng.uniform(4, 9))
        layers.append((at, -8 + 7 * part + rng.uniform(-3, 2), piece))
        at += max(5.0, gap * (1 - 0.8 * part) * rng.uniform(0.75, 1.25))
    creak = grain(SNOW % pick((2, 1, 4, 3), take), locked, speed=2.1 * s, low=500, high=5000, sharp=False)
    creak = creak * np.linspace(0.25, 1, len(creak)) ** 1.5
    return mix(
        length,
        *layers,
        (0, -5, creak),
        (locked, 1, grain(BREAK % pick(("rock_hit_01", "hit_04", "rock_falling_08", "rock_hit_01"), take), 140, speed=0.72 * s, low=450, decay=24)),
        (locked, -1, thump(rng, 210 * s, 18)),
        (locked, -3, grain(ICE % pick(("", "33", "4", "2"), take), 200, speed=1.1 * s, low=2500, decay=45)),
    )


def status_shatter(take, rng):
    """The loudest blow in the game: a slab gives way, a sheet of ice bursts outwards and comes down."""
    s = rng.uniform(0.96, 1.05)
    length = pick((1300, 1150, 1450, 1220), take)
    second = pick((58, 36, 84, 110), take)
    return mix(
        length,
        (0, -4, click(rng, 1200, 9000, 3)),
        (0, 3, thump(rng, 58 * s, pick((95, 75, 115, 84), take))),
        (0, 5, blast(take, ("cannon_04", "cannon_01", "cannon_02", "bang_06"), 480, 0.62 * s, 2600, 105)),
        (0, 3, grain(BREAK % pick(("rock_breaking_01", "misc_07", "hit_01", "rock_breaking_01"), take), 340, speed=0.55 * s, low=180, decay=95)),
        (0, 1, grain(ICE % pick(("33", "4", "33", ""), take), 560, speed=pick((0.68, 0.62, 0.58, 0.72), take), low=700, decay=150)),
        (second, 0, grain(pick(PANES, take), 460, speed=0.62 * s, low=900, high=9000, decay=110)),
        (second + 24, -1, grain(ICE % pick(("5", "33", "4", "5"), take), 420, speed=0.75 * s, low=1200, decay=120)),
        (0, -1, rain(rng, CHIPS + PANES[:3], length - 10, pick((88, 70, 104, 78), take), 70, pick((1.25, 1.6, 1.05, 1.4), take), 1000, (0.5, 1.05), (8, 26), 16)),
        (20, -18, dust(rng, length - 30, 1800, length * 0.35)),
        (pick((250, 205, 310, 228), take), -2, thump(rng, 92 * s, 45)),
        (pick((250, 205, 310, 228), take), -3, grain(BREAK % pick(("rock_breaking_03", "misc_06", "rock_breaking_01", "misc_07"), take), 260, speed=0.6 * s, low=300, decay=55)),
    )


def status_overload(take, rng):
    """Thunder in one place: clap, clap, and the roll goes away over the ground."""
    s = rng.uniform(0.96, 1.05)
    length = pick((880, 740, 1020, 810), take)
    again = pick((90, 86, 94, 88), take)
    heavier = pick((1, 0, 2, 3), take)
    return mix(
        length,
        # The first clap is short, so the second is heard as another and not as its echo.
        (0, -6, click(rng, 1200, 9000, 3)),
        (0, -2, grain(SPARK, 120, speed=0.6 * s, low=600, decay=22)),
        (0, 2, grain(BANG % pick(("shot_01", "shot_03", "shot_02", "cannon_05"), take), 120, speed=0.8 * s, low=150, high=6000, decay=32)),
        (0, 0, thump(rng, 120 * s, 20)),
        (6, -9, blast(heavier + 1, ("bang_06", "bang_02", "cannon_04", "cannon_01"), 260, 0.45 * s, 900, 60)),
        (again, -9, click(rng, 900, 7000, 3)),
        (again, 5, blast(heavier, ("bang_06", "bang_02", "cannon_04", "cannon_01"), 700, 0.66 * s, 5000, pick((120, 80, 170, 100), take))),
        (again, 0, thump(rng, 64 * s, pick((85, 60, 120, 72), take))),
        (again, -5, grain(SPARK, 160, speed=0.5 * s, low=500, decay=35)),
        (again + 30, pick((-2, -6, 0, -3), take), flame(rng, length - again - 40, 0.36 * s, pick((40, 20, 90, 60), take), pick((170, 110, 240, 145), take), low=60, high=1400)),
        (again + 20, pick((-7, -5, -9, -4), take), buzz(rng, 260, 80, pick((80, 60, 110, 95), take))),
    )


def status_ignite(take, rng):
    """It catches: a soft puff, the flame climbs, the first crackles."""
    s = rng.uniform(0.95, 1.06)
    length = pick((560, 470, 640, 515), take)
    attack = pick((48, 20, 84, 30), take)
    return mix(
        length,
        (0, -1, grain(FLARE, 60, at=0.3, speed=1.3 * s, low=500, high=6000, decay=12)),
        (0, -5, click(rng, 700, 5000, 2)),
        (0, 1, flame(rng, length - 10, 0.72 * s, attack, pick((110, 75, 130, 60), take), low=550, high=7000)),
        (0, -6, flame(rng, 380, 0.45 * s, attack * 0.7, 80, low=110, high=900)),
        (pick((210, 150, 260, 120), take), pick((-9, -12, -6, 0), take), flame(rng, 300, 0.9 * s, 40, 90, low=700, high=7000)),
        (30, 1, crackle(rng, length - 40, pick((18, 12, 24, 15), take), bunch=pick((1.2, 1.7, 0.95, 1.4), take))),
    )


# --- The hero's side ------------------------------------------------------------------


def hero_barrier(take, rng):
    """The ward takes it: thick glass hit through cloth, heard from behind it. It holds."""
    s = rng.uniform(0.96, 1.04)
    ring = pick((66, 100, 50, 58), take)
    second = pick((46, 72, 34, 118), take)
    x = mix(
        pick((360, 430, 300, 390), take),
        (0, -3, click(rng, 900, 4000, 2)),
        (0, 1, grain(OBJECT % pick(("glass_02", "dishes_02", "glass_03", "dishes_03"), take), 300, speed=pick((0.55, 0.5, 0.42, 0.6), take) * s, low=500, high=3200, decay=ring)),
        (0, 0, grain(OBJECT % pick(("glass_04", "glass_01", "dishes_01", "glass_05"), take), 300, speed=pick((0.4, 0.45, 0.5, 0.36), take) * s, low=600, high=2800, decay=ring * 0.9)),
        (0, 0, thump(rng, 260 * s, 24)),
        (0, 0, grain(TOWEL % pick((12, 29, 25, 37), take), 160, speed=0.75 * s, low=180, high=1400, decay=36)),
        # The ward gives and comes back: a softer answer from inside the glass.
        (second, pick((-5, -3, -7, -2), take), grain(OBJECT % pick(("dishes_03", "glass_02", "glass_04", "dishes_02"), take), 260, speed=0.44 * s, low=500, high=2200, decay=ring * 1.1)),
        (second * 0.8, -11, grain(ICE % pick(("", "4", "2", "33"), take), 160, speed=0.6 * s, low=900, high=3800, decay=30)),
    )
    return band(x, high=3000)  # the cloth: no edge reaches him


BUILDERS = {
    f.__name__: f
    for f in (
        burst_fire,
        burst_frost,
        burst_lightning,
        burst_chaos,
        status_stagger,
        status_freeze,
        status_shatter,
        status_overload,
        status_ignite,
        hero_barrier,
    )
}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source-dir", type=pathlib.Path, required=True, help="folder that holds, or will hold, the downloads")
    parser.add_argument("--fetch", action="store_true", help="download and unpack the sources first")
    parser.add_argument("--only", nargs="*", choices=sorted(BUILDERS), help="build only these keys")
    options = parser.parse_args()
    weapons.source_dir = options.source_dir.resolve()
    if options.fetch:
        weapons.fetch({path.split("/")[0] for path in SHARED})
        for folder, name in SOURCES:
            weapons.SOURCES[folder] = name
            weapons.fetch({folder})
    for name in options.only or BUILDERS:
        weapons.build(name, lambda take, rng, make=BUILDERS[name]: trimmed(make(take, rng)))
