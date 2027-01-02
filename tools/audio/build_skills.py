"""Builds the sounds of the hero's skills in assets/audio/sfx/ from CC0 recordings (#74).

    python tools/audio/build_skills.py --source-dir /tmp/skill_src --fetch   # first run (about 200 MB)
    python tools/audio/build_skills.py --source-dir /tmp/skill_src           # rebuild all takes
    python tools/audio/build_skills.py --source-dir /tmp/skill_src --only slam

Shares its tools, its seeding and most recordings with build_weapons.py: same sources in,
same files out. The folder may be the one build_weapons.py already filled. Levels come from
data/audio/skill_sfx.json. Statuses and dodges in the same folder come from synth_sfx.py.

What sets the weight of a blow is how low it goes and how long the ground or the body
answers, never the level alone. From light to heavy:
  dagger_hit   nothing under 150 Hz, over in a tenth of a second, a blade dragged out
  arrow_hit    a wooden knock at 150 to 300 Hz, the shaft shivers
  bolt_hit     a small burst: crack, puff of fire, embers
  axe_hit      a chop with its weight at 80 to 120 Hz, then bone, then a wet tear
  blast_burst  powder: a hard crack, a short boom, splinters flying
  fire_impact  a wide low heave of fire that rolls on, embers coming down
  slam         the ground breaks: the lowest and longest, stones landing behind it
The three takes of a key use other recordings, lengths and times for the second event.
"""

import argparse
import json
import pathlib
import wave

import build_weapons as weapons
import combat_dsp
import numpy as np
from build_weapons import (
    APPAREL,
    CREAK,
    CRUNCH,
    DEEPBREAK,
    FIRE,
    PUNCH,
    SWOSH,
    TOWEL,
    WETBREAK,
    WOOD,
    click,
    crackle,
    envelope,
    fades,
    flame,
    grain,
    hits,
    load,
    mix,
    moving_air,
    ms,
    pick,
    splat,
    swing_speed,
    thump,
    unit,
)
from combat_dsp import MANIFEST, RATE, ROOT, band, momentary_lufs
from scipy import signal

# CC0 pages that only this script uses (licence read on each page, 2027-01-02).
weapons.SOURCES.update(
    {
        # rubberduck: real fireworks; real stones, boards and pots breaking and falling
        "25-cc0-bang-firework-sfx": "25-CC0-bang-sfx.zip",
        "75-cc0-breaking-falling-hit-sfx": "sfx_breaking_and_falling.zip",
        # StarNinjas: lentils poured into a pot, slowed down until they are rubble
        "cave-in": "cave_in_-_starninjas.ogg",
        # PagDev
        "fireplace-sound-loop": "fire.wav",
        # qubodup: a dough tin bursting open
        "dull-explosion": "explosion_dull.flac",
        # Julien Matthey, submitted by diligentcircle
        "fireball-1": "105016__julien-matthey__jm-fx-fireball-01.wav",
        # PWL
        "bell-dingschimes": "bell_ding1.wav",
    }
)
UNUSED = ("20-rustles-dry-leaves", "large-wings-flap", "fabric-rustling", "rpg-sound-pack")
BANG = "25-cc0-bang-firework-sfx/%s.ogg"
BREAK = "75-cc0-breaking-falling-hit-sfx/bfh1_%s.ogg"
RUBBLE = "cave-in/cave_in_-_starninjas.ogg"
HEARTH = "fireplace-sound-loop/fire.wav"
POP = "dull-explosion/explosion_dull.flac"
FIREBALL = "fireball-1/105016__julien-matthey__jm-fx-fireball-01.wav"
BELL = "bell-dingschimes/bell_ding1.wav"
CLASH = APPAREL % "sword-knife-clash-%02d"

LEVELS = json.loads((ROOT / "data" / "audio" / "skill_sfx.json").read_text())["sounds"]
TAKES = 3
SWELLS = ("swing_light", "swing_heavy", "bow_draw", "staff_hum")  # these rise; the rest start at once
LOOP_LENGTH = 22 * 5120  # samples: whole blocks of Godot's QOA format, 2.55 s


# --- Shared pieces --------------------------------------------------------------


def scatter(rng, length, count, files, speed, start=40.0, bunch=1.7, low=300):
    """Pieces landing one by one: thick at first, then a few late ones, each softer."""
    layers = []
    for _ in range(count):
        when = start + (length - start - 90) * rng.random() ** bunch
        piece = grain(files[rng.integers(len(files))], 85, speed=speed * rng.uniform(0.75, 1.45), low=low, decay=rng.uniform(8, 24))
        layers.append((when, rng.uniform(-13, 0) - 24 * when / length, piece))
    return unit(mix(length, *layers))


def rounded(x, top=2.0):
    """Bends the spikes of a sound that is not a hit, so its peak stays under a hit's too.
    top is the most a peak may be over the loudest 10 ms."""
    x = unit(x)
    return top * np.tanh(x / top)


def dying(x, power=1.5):
    """Lets a layer run out by its own end, so a take is over before it is cut."""
    return x * np.linspace(1, 0, len(x)) ** power


def rolling_fire(rng, length, speed, hold, decay, low=45, high=5000):
    """The fireball recording from its loudest moment on: fire that heaves and rolls away."""
    x = weapons.pitch(load(FIREBALL), speed)
    x = band(x, low, high)
    peak = int(np.argmax(envelope(x, 30)))
    x = x[peak - ms(8) :][: ms(length)]
    t = np.arange(len(x)) / RATE * 1000
    return unit(fades(x * np.exp(-np.maximum(0, t - hold) / decay), 3, 40))


# --- Hits -------------------------------------------------------------------------


def dagger_hit(take, rng):
    """A skean driven in to the hilt and dragged out: skin, a rib nicked, wet steel leaving."""
    s = rng.uniform(0.96, 1.05)
    out_at = pick((78, 58, 98), take)
    return mix(
        pick((230, 190, 270), take),
        (0, 0, click(rng, 1500, 8000, 1.2)),
        (0, 0, grain(TOWEL % pick((14, 21, 8), take), 130, speed=pick((1.3, 1.1, 1.5), take) * s, low=260, decay=pick((26, 20, 32), take))),
        (0, -1, thump(rng, pick((185, 210, 168), take) * s, 15)),
        (1, 0, grain(PUNCH % pick((14, 12, 16), take), 120, speed=1.3 * s, low=150, decay=pick((34, 24, 42), take))),
        (pick((10, 20, 6), take), -6, grain(WETBREAK % pick((3, 7, 9), take), 80, speed=1.3 * s, low=700, decay=18)),
        (out_at, -11, grain(APPAREL % pick(("knife-unsheathe-01", "seax-unsheathe-02", "knife-unsheathe-03"), take), 110, speed=1.1 * s, low=1200, high=8000, decay=45)),
        (out_at - 20, -8, splat(take, 170, speed=1.3 * s, low=300, high=5000, decay=55)),
    )


def arrow_hit(take, rng):
    """A war arrow stops dead in bone and mail: knock, punch, the shaft shivering."""
    s = rng.uniform(0.96, 1.05)
    knock = grain(BREAK % pick(("wood_hit_03", "wood_hit_01", "wood_hit_02"), take), 200, speed=pick((1.15, 1.3, 1.5), take) * s, low=110, decay=pick((32, 24, 40), take))
    shaft = grain(WOOD % pick(("wood_hit_07", "wood_misc_06", "wood_hammer_02"), take), 220, speed=pick((1.2, 1.45, 0.95), take) * s, low=300, decay=pick((48, 34, 62), take))
    shiver = shaft * (1 + 0.8 * np.sin(2 * np.pi * pick((31, 42, 25), take) * np.arange(len(shaft)) / RATE))
    return mix(
        pick((280, 230, 330), take),
        (0, 0, click(rng, 1400, 7000, 1.5)),
        (0, pick((2, 0, 1), take), knock),
        (pick((0, 6, 2), take), pick((0, 2, 1), take), shiver),
        (0, pick((0, 0, 1), take), thump(rng, pick((138, 160, 124), take) * s, pick((22, 18, 28), take))),
        (1, pick((-2, -4, 0), take), grain(PUNCH % pick((12, 18, 13), take), 150, speed=1.15 * s, low=100, decay=38)),
        (pick((9, 20, 34), take), pick((-7, -3, -1), take), grain(DEEPBREAK % pick((9, 2, 5), take), 110, speed=1.4 * s, low=700, decay=24)),
        (
            pick((62, 44, 98), take),
            pick((-9, -6, -4), take),
            grain(WOOD % pick(("wood_misc_07", "wood_hit_05", "wood_hit_09"), take), 90, speed=1.1 * s, low=250, decay=20),
        ),  # the nock end whips round
        (pick((28, 44, 18), take), pick((-10, -12, -7), take), splat(take, 230, speed=1.15 * s, low=300, high=4500, decay=70)),
    )


def axe_hit(take, rng):
    """The great axe bites through meat into bone: a thick chop, a crack, a wet tear."""
    s = rng.uniform(0.96, 1.04)
    bone = pick((16, 30, 9), take)
    return mix(
        pick((520, 440, 610), take),
        (0, 1, click(rng, 800, 6000, 2.2)),
        (0, 0, grain(WOOD % pick(("wood_hammer_01", "wood_close_02", "wood_hit_08"), take), 180, speed=pick((0.82, 0.9, 0.74), take) * s, decay=40)),
        (0, 1, grain(TOWEL % pick((29, 12, 35), take), 280, speed=pick((0.8, 0.92, 0.72), take) * s, low=120, decay=pick((62, 46, 78), take))),
        (0, pick((4, 5, 4), take), thump(rng, pick((84, 92, 76), take) * s, pick((50, 44, 60), take))),
        (1, 1, grain(PUNCH % pick((31, 23, 33), take), 320, speed=pick((0.88, 1.0, 0.8), take) * s, low=55, decay=pick((85, 60, 105), take))),
        (bone, -2, grain(CRUNCH % pick((4, 5, 4), take), 220, speed=pick((0.95, 0.85, 0.78), take), low=250, high=7000, decay=46)),
        (bone + 8, -3, grain(DEEPBREAK % pick((7, 4, 2), take), 200, speed=0.9 * s, low=350, decay=50)),
        (pick((70, 52, 95), take), -7, splat(take, 420, speed=0.8 * s, low=160, high=4500, decay=pick((120, 85, 150), take))),
    )


def bolt_hit(take, rng):
    """An ember bolt bursts on a body: a snap, a small gasp of fire, embers."""
    s = rng.uniform(0.96, 1.05)
    return mix(
        pick((430, 360, 510), take),
        (0, -5, click(rng, 900, 6000, 2)),
        (0, -1, grain(BANG % pick(("bang_08", "shot_01", "bang_10"), take), 200, speed=pick((1.15, 0.9, 1.3), take) * s, low=110, decay=pick((42, 30, 55), take))),
        (0, -1, grain(POP, 140, speed=pick((1.0, 1.25, 0.85), take) * s, low=70, decay=38)),
        (0, 1, thump(rng, pick((118, 132, 104), take) * s, 32)),
        (4, 1, flame(rng, 400, pick((0.6, 0.75, 0.5), take) * s, pick((14, 8, 24), take), pick((75, 55, 100), take), high=4500)),
        (0, pick((-5, -6, -4), take), flame(rng, 200, s, 5, pick((32, 24, 42), take), low=2500, high=13000)),
        (18, -6, dying(crackle(rng, pick((400, 330, 480), take), pick((20, 12, 28), take), bunch=pick((1.6, 2.2, 1.2), take)))),
    )


def blast_burst(take, rng):
    """A powder charge on the arrow goes off in the crowd: crack, short boom, splinters."""
    s = rng.uniform(0.97, 1.04)
    length = pick((700, 600, 820), take)
    splinters = [BREAK % f for f in ("wood_breaking_03", "wood_breaking_04", "rock_breaking_03", "rock_falling_08", "wood_falling_02", "rock_hit_01")]
    return mix(
        length,
        (0, -2, click(rng, 900, 7000, 2.5)),
        (0, 2, grain(BANG % pick(("cannon_04", "bang_06", "bang_07"), take), 420, speed=pick((0.9, 0.82, 0.75), take) * s, low=60, decay=pick((85, 65, 110), take))),
        (0, -2, grain(BANG % pick(("bang_01", "cannon_05", "bang_05"), take), 260, speed=1.05 * s, low=250, decay=45)),
        (0, pick((4, 6, 5), take), thump(rng, pick((70, 78, 63), take) * s, pick((62, 50, 76), take))),
        (pick((12, 22, 7), take), -4, grain(BREAK % pick(("breaking_02", "wood_breaking_03", "breaking_03"), take), 240, speed=0.9 * s, low=300, decay=60)),
        (0, -7, scatter(rng, length, pick((22, 16, 28), take), splinters, 1.0, start=45, bunch=pick((1.6, 2.1, 1.2), take), low=700)),
        (30, -10, dying(grain(RUBBLE, length - 40, at=pick((1.9, 2.3, 0.6), take), speed=1.5, low=300, high=5000, decay=170, sharp=False))),
    )


def fire_impact(take, rng):
    """The fireball bursts: a deep heave of air, fire rolling outward, embers coming down."""
    s = rng.uniform(0.97, 1.04)
    length = pick((1050, 900, 1220), take)
    return mix(
        length,
        (0, 0, click(rng, 600, 5000, 3)),
        (0, 1, grain(BANG % pick(("cannon_02", "bang_09", "cannon_01"), take), 480, speed=pick((0.68, 0.75, 0.6), take) * s, low=45, high=7000, decay=pick((100, 75, 125), take))),
        (0, 2, thump(rng, pick((56, 63, 50), take) * s, pick((85, 68, 100), take))),
        (0, 2, rolling_fire(rng, length - 60, pick((0.85, 1.0, 0.72), take) * s, pick((60, 35, 90), take), pick((190, 140, 240), take))),
        (pick((10, 24, 4), take), 0, flame(rng, length - 120, pick((0.5, 0.62, 0.42), take) * s, pick((20, 45, 12), take), pick((110, 85, 140), take), low=150, high=5000)),
        (0, pick((-1, 0, -2), take), flame(rng, 420, 0.9 * s, 6, pick((75, 55, 100), take), low=2500, high=13000)),  # the hiss that keeps it clear
        (30, -8, dying(crackle(rng, length - 60, pick((44, 30, 58), take), bunch=pick((1.5, 2.0, 1.3), take)))),
    )


def slam(take, rng):
    """Sundering Strike: the axe head goes into the ground and the ground gives way."""
    s = rng.uniform(0.97, 1.03)
    length = pick((1150, 980, 1320), take)
    stones = [BREAK % f for f in ("rock_falling_01", "rock_falling_02", "rock_falling_04", "rock_falling_08", "rock_breaking_03", "rock_hit_01")]
    second = pick((95, 62, 130), take)  # the cracked slab drops back
    x = mix(
        length,
        (0, -4, click(rng, 700, 6000, 3)),
        (
            0,
            pick((-1, 1, 1), take),
            rounded(grain(BREAK % pick(("rock_breaking_01", "misc_03", "rock_falling_02"), take), 420, speed=pick((0.72, 0.6, 0.66), take) * s, low=150, decay=pick((75, 60, 90), take)), 1.5),
        ),
        (0, 2, rounded(grain(BANG % pick(("cannon_01", "cannon_04", "cannon_02"), take), 620, speed=pick((0.62, 0.55, 0.5), take) * s, low=38, decay=pick((130, 100, 155), take)), 1.5)),
        (0, pick((7, 6, 7), take), thump(rng, pick((52, 57, 47), take) * s, pick((105, 85, 125), take))),
        (0, 0, grain(BREAK % pick(("hit_07", "metal_hit_05", "hit_02"), take), 300, speed=0.8 * s, low=45, high=900, decay=90)),
        (pick((8, 14, 5), take), -1, grain(DEEPBREAK % pick((8, 6, 4), take), 320, speed=0.55 * s, low=200, decay=60)),
        (second, -4, thump(rng, pick((62, 70, 57), take) * s, 55)),
        (second, -4, grain(BREAK % pick(("rock_falling_01", "rock_breaking_01", "rock_falling_03"), take), 260, speed=0.62 * s, low=120, decay=75)),
        (0, -7, scatter(rng, length, pick((26, 18, 34), take), stones, 0.7, start=70, bunch=pick((1.5, 1.9, 1.2), take), low=250)),
        (40, -8, dying(grain(RUBBLE, length - 50, at=pick((1.9, 0.5, 2.4), take), speed=0.7, low=90, high=1600, decay=pick((220, 170, 280), take), sharp=False))),
    )
    # Stagger knocks at 500 to 1800 Hz on the same tick: after its first crack the ground leaves that open.
    open_up = np.clip((np.arange(len(x)) / ms(1) - 35) / 30, 0, 1) * np.clip((500 - np.arange(len(x)) / ms(1)) / 150, 0, 1)
    return x - 0.75 * open_up * signal.sosfiltfilt(signal.butter(2, [450, 1900], "bandpass", fs=RATE, output="sos"), x)


# --- Swings -----------------------------------------------------------------------


def swing(rng, length, peak, edge, head, file, speed, mass_gain, hiss_gain, rise, fall):
    """Synthetic air that follows the blade's speed over a real stick swing, both at their
    loudest at `peak` ms, where the old takes had theirs."""
    shape = swing_speed(length, peak, rise, fall)
    gusts = band(rng.standard_normal(len(shape) + RATE), 8, 40)[RATE:]
    away = 1 - np.exp(-(((np.arange(len(shape)) / ms(1) - peak) / 40) ** 2))
    gusts = np.clip(1 + 0.4 * away * gusts / gusts.std(), 0.4, 1.7)
    real = band(weapons.pitch(load(SWOSH % file), speed), low=130 * speed)
    offset = int(np.argmax(envelope(real, 12))) - ms(peak)
    real = np.pad(real, (max(0, -offset), ms(length)))[max(0, offset) :][: ms(length)]
    x = mix(
        length,
        (0, -1, unit(moving_air(rng, shape, edge, 0.75, 3.0) * gusts)),
        (0, mass_gain, unit(moving_air(rng, shape, head, 0.55, 2.2))),
        (0, hiss_gain, unit(moving_air(rng, shape, 4.5 * edge, 1.1, 4.5))),
        (0, -2, unit(real * shape)),
    )
    x = rounded(x)
    late = int(np.argmax(envelope(x, 20))) - ms(peak)
    return x[late:] if late > 0 else np.pad(x, (-late, 0))


def swing_light(take, rng):
    """A hatchet or a skean: quick and thin, gone before the hit."""
    return swing(rng, *pick(((215, 104, 1700, 700, 15, 1.6, -4, -4, 2.0, 2.6), (180, 96, 2500, 1150, 10, 1.9, -9, -3, 3.4, 1.4), (260, 110, 1250, 560, 21, 1.2, -2, -3, 1.3, 3.6)), take))


def swing_heavy(take, rng):
    """The great axe swung with the whole back: a low, wide heave of air."""
    return swing(rng, *pick(((420, 240, 520, 140, 17, 0.62, 2, -7, 2.0, 2.4), (360, 222, 640, 170, 20, 0.72, 0, -6, 3.2, 1.7), (490, 246, 360, 112, 7, 0.5, 4, -9, 1.3, 3.6)), take))


# --- Bow --------------------------------------------------------------------------


def bow_draw(take, rng):
    """A heavy bow bent in one pull: yew creaking faster and louder up to full draw."""
    length = pick((405, 380, 435), take)
    top = pick((345, 330, 352), take)  # full draw: the arrow leaves here or just after
    t = np.arange(ms(length)) / ms(1)
    bend = (0.12 + 0.88 * np.clip(t / top, 0, 1) ** pick((1.6, 1.1, 2.2), take)) * np.exp(-np.maximum(0, t - top) / 22)
    name, at, speed = weapons.DRAWS[take]
    real = grain(f"{weapons.BOWS}/{name}", length, at=at, speed=speed * 1.1, low=200, sharp=False)
    leather = grain(APPAREL % pick(("quiver-leather-squeeze-02", "quiver-leather-squeeze-11", "quiver-leather-squeeze-07"), take), length, speed=0.7, low=200, high=5000, sharp=False)
    ticks = hits(CREAK, 600, gap_ms=8, level=0.2)
    creaks, when = [], 12.0
    while when < top:
        tick = ticks[rng.integers(len(ticks))] / RATE
        creaks.append((when, rng.uniform(-5, 0), grain(CREAK, 45, at=tick, speed=rng.uniform(0.55, 0.75), low=250, decay=14)))
        when += (52 - 34 * when / top) * rng.uniform(0.7, 1.3)
    return mix(length, (0, 0, real * bend[: len(real)]), (0, -4, leather * bend[: len(leather)]), (0, 0, unit(mix(length, *creaks) * bend)))


def bow_release(take, rng):
    """The string comes home: a slap, the limbs' thud, the arrow already hissing away."""
    s = rng.uniform(0.97, 1.04)
    name, at = pick((weapons.SHOTS[0], weapons.SHOTS[1], weapons.SHOTS[2]), take)
    twang = pick((98, 112, 88), take) * s
    t = np.arange(ms(170)) / RATE
    string = sum(np.sin(2 * np.pi * twang * n * t * (1 + 0.02 * np.exp(-t / 0.02)) + n) / n**0.8 * np.exp(-t * n / 0.06) for n in range(2, 9))
    x = mix(
        pick((300, 255, 350), take),
        (0, 1, grain(f"{weapons.BOWS}/{name}", 170, at=at, speed=pick((0.85, 0.95, 0.78), take) * s, low=100, decay=pick((70, 50, 90), take))),
        (0, -9, click(rng, 900, 6000, 1.5)),
        (0, -3, thump(rng, pick((128, 145, 116), take) * s, 20)),
        (0, pick((-1, -5, 3), take), unit(fades(string, 0.5, 30))),
        (1, pick((-6, -3, -8), take), grain(WOOD % pick(("wood_hit_05", "wood_misc_07", "wood_hit_09"), take), 120, speed=0.95 * s, decay=28)),
        (
            pick((8, 5, 22), take),
            pick((-2, 1, -5), take),
            grain(f"{weapons.BOWS}/Scythian Recurve Arrow Pass.wav", 300, at=pick((2.18, 0.53, 1.12), take), speed=0.85 * s, low=900, high=8000, decay=pick((80, 60, 100), take)),
        ),
    )
    return rounded(x)


# --- Fire and wand ------------------------------------------------------------------


def wand_chime(take, rng):
    """A spark jumps off the wand: a small bronze note, a snap, embers."""
    note = pick((1.0, 1.13, 0.88), take)
    x = mix(
        pick((330, 280, 390), take),
        (0, -9, click(rng, 1500, 8000, 1.2)),
        (0, 2, grain(BELL, 320, speed=1.25 * note, low=500, decay=pick((70, 48, 95), take))),
        (0, -5, grain(CLASH % pick((9, 6, 5), take), 320, speed=0.62 * note, low=1200, high=7500, decay=pick((60, 85, 45), take))),
        (0, -8, grain(WOOD % pick(("wood_cracking_04", "wood_cracking_02", "wood_misc_05"), take), 70, speed=0.9, low=400, high=6000, decay=14)),
        (2, -2, flame(rng, 260, pick((1.0, 1.2, 0.8), take), pick((20, 12, 32), take), pick((55, 40, 75), take), low=300, high=6000)),
        (10, -9, dying(crackle(rng, pick((310, 260, 370), take), pick((14, 9, 19), take), bunch=pick((1.4, 2.0, 1.1), take)))),
    )
    return rounded(x)


def staff_hum(take, rng):
    """Fire drawn into the staff. The hum is the recorded fire ringing the wood: each mode is
    a narrow filter on it, so it flutters as the flame does."""
    length = pick((510, 480, 535), take)
    top = pick((478, 455, 488), take)
    t = np.arange(ms(length)) / ms(1)
    swell = (0.04 + 0.96 * np.clip(t / top, 0, 1) ** pick((1.7, 1.2, 2.4), take)) * np.exp(-np.maximum(0, t - top) / 14)
    fire = load(HEARTH)[int(pick((4.0, 11.0, 19.0), take) * RATE) :][: ms(length) + RATE]
    fire = fire / fire.std() + 0.4 * rng.standard_normal(len(fire))
    base = pick((98, 110, 87), take)
    hum = np.zeros(ms(length))
    for ratio, gain in ((1, 1.0), (2.02, 0.8), (3.05, 0.55), (4.9, 0.3), (6.8, 0.15)):
        b, a = signal.iirpeak(base * ratio, 16, fs=RATE)
        mode = signal.lfilter(b, a, fire)[RATE:]
        hum += gain * mode / mode.std()
    x = weapons.pitch(load(FIREBALL), pick((1.0, 1.15, 0.88), take))
    peak = int(np.argmax(envelope(x, 30)))
    gather = band(x[peak - ms(top) :][: ms(length)], 180, 5000)
    return mix(
        length,
        (0, 0, unit(hum * swell)),
        (0, -1, unit(gather * (0.3 + 0.7 * swell))),
        (40, -6, unit(crackle(rng, length - 50, pick((14, 10, 18), take), bunch=0.55))),
    )


def fire_launch(take, rng):
    """The fire leaves the staff: a knock in the wood, a hard gasp, air dragged after it."""
    s = rng.uniform(0.97, 1.04)
    length = pick((520, 450, 600), take)
    return mix(
        length,
        (0, -2, click(rng, 500, 4500, 2.5)),
        (0, -2, grain(WOOD % pick(("wood_slam_04", "wood_slam_02", "wood_hit_09"), take), 160, speed=0.7 * s, low=110, high=5000, decay=34)),
        (0, pick((3, 0, 1), take), thump(rng, pick((88, 104, 82), take) * s, 38)),
        (0, 1, rolling_fire(rng, length - 30, pick((1.15, 1.35, 1.0), take) * s, pick((30, 15, 50), take), pick((100, 75, 130), take), low=70)),
        (2, 0, flame(rng, length - 60, pick((0.7, 0.9, 0.58), take) * s, pick((16, 24, 10), take), pick((95, 70, 125), take), low=250, high=6000)),
        (0, pick((-3, -1, -3), take), flame(rng, 320, 0.95 * s, 12, pick((55, 40, 75), take), low=2500, high=13000)),
        (20, -8, dying(crackle(rng, length - 40, pick((16, 10, 22), take)))),
    )


def steadiest(x, length, step_ms=50):
    """Start of the part of x whose level moves least, in samples."""
    env = np.log(envelope(x, 120) + 1e-9)
    starts = range(0, len(x) - length, ms(step_ms))
    return min(starts, key=lambda i: env[i : i + length : ms(10)].std())


def ring_around(x, seam):
    """Closes a bed into a ring: its last `seam` samples fade into its first (equal power)."""
    turn = np.linspace(0, np.pi / 2, seam)
    out = x[:-seam].copy()
    out[:seam] = out[:seam] * np.sin(turn) + x[-seam:] * np.cos(turn)
    return out


def fire_loop(rng):
    """Fire that burns on, in flight and on a body. Everything is laid on a ring, so the end
    runs into the start: three beds closed by a cross-fade, and embers that wrap around."""
    seam = ms(350)
    beds = np.zeros(LOOP_LENGTH)
    for name, speed, low, high, gain in ((HEARTH, 1.0, 450, 9000, 0), (HEARTH, 0.7, 110, 700, -3), (FIRE, 0.8, 350, 8000, -2)):
        x = band(weapons.pitch(load(name), speed), low, high, order=2)[ms(60) :]
        x = np.tile(x, 1 + (LOOP_LENGTH + seam) // len(x)) if len(x) < LOOP_LENGTH + seam + RATE // 4 else x
        x = x[steadiest(x, LOOP_LENGTH + seam) :][: LOOP_LENGTH + seam]
        x = x / np.maximum(envelope(x, 250), 1e-6) ** 0.9  # evens out the slow swell, keeps the flicker
        beds += ring_around(x / x.std(), seam) * 10 ** (gain / 20)
    embers = np.zeros(LOOP_LENGTH)
    pops = hits(FIRE, 1500, gap_ms=12, level=0.12)
    for slot in range(34):  # one in each slot, so they never bunch into a pulse
        at = pops[rng.integers(len(pops))] / RATE
        piece = grain(FIRE, 30, at=at, speed=rng.uniform(0.7, 1.35), low=700, decay=rng.uniform(3, 9)) * 10 ** (rng.uniform(-14, 0) / 20)
        start = int((slot + rng.random()) * LOOP_LENGTH / 34)
        np.add.at(embers, (start + np.arange(len(piece))) % LOOP_LENGTH, piece)
    return beds / beds.std() + 1.6 * embers


def write_loop(key, x):
    """Levels and writes a ring as it is: no trim and no fades, they would open it."""
    target = LEVELS[key]["lufs"]
    for _ in range(8):  # measured over the join too
        x = x * 10 ** ((target - momentary_lufs(np.concatenate([x, x]))) / 20)
        x = np.where(np.abs(x) > 0.3, np.sign(x) * (0.3 + 0.2 * np.tanh((np.abs(x) - 0.3) / 0.2)), x)
    with wave.open(str(combat_dsp.OUT / f"{key}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(np.round(x * 32767).astype("<i2").tobytes())
    print(f"{key:18s}   {momentary_lufs(x):6.1f} LUFS {20 * np.log10(np.abs(x).max()):5.1f} dBFS {len(x) / RATE:.2f} s, loop")


BUILDERS = {
    f.__name__: f
    for f in (
        dagger_hit,
        arrow_hit,
        bolt_hit,
        axe_hit,
        blast_burst,
        fire_impact,
        slam,
        swing_light,
        swing_heavy,
        bow_draw,
        bow_release,
        wand_chime,
        staff_hum,
        fire_launch,
    )
}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source-dir", type=pathlib.Path, required=True, help="folder that holds, or will hold, the downloads")
    parser.add_argument("--fetch", action="store_true", help="download and unpack the sources first")
    parser.add_argument("--only", nargs="*", choices=sorted([*BUILDERS, "fire_loop"]), help="build only these keys")
    parser.add_argument("--out", type=pathlib.Path, default=ROOT / "assets" / "audio" / "sfx", help="folder to write to")
    args = parser.parse_args()
    weapons.source_dir = args.source_dir.resolve()
    if args.fetch:
        weapons.fetch([folder for folder in weapons.SOURCES if folder not in UNUSED])
    # The shared writer takes its targets and its folder from these; some keys of the
    # combat set have the same names, so they are replaced for this run only.
    combat_dsp.OUT = args.out
    args.out.mkdir(parents=True, exist_ok=True)
    for key in BUILDERS:
        MANIFEST[key] = {"lufs": LEVELS[key]["lufs"], "variants": TAKES, "instant": key not in SWELLS, "max_seconds": 1.5}
    for key in args.only or [*BUILDERS, "fire_loop"]:
        if key == "fire_loop":
            write_loop(key, fire_loop(np.random.default_rng([ord(c) for c in key])))
        else:
            weapons.build(key, BUILDERS[key])


if __name__ == "__main__":
    main()
