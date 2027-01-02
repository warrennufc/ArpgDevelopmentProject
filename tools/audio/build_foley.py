"""Builds the hero's foley: footsteps, scuffs, lands, rag cloth and the body fall.

    python tools/audio/build_foley.py SOURCE_DIR --fetch   # download, convert, build
    python tools/audio/build_foley.py SOURCE_DIR           # build again from SOURCE_DIR

Needs numpy, scipy, curl and ffmpeg. Writes assets/audio/combat/<key>_<n>.wav
through combat_dsp.write_take. Same sources in, same files out (fixed seeds).

Every source is CC0, checked on its opengameart.org page on 2026-12-25 (wade1 and
wade2 on 2027-01-02). SOURCES
lists the page, the download and each file used; the files are only decoded by
ffmpeg, never run. Raw downloads stay out of the repository.

The hero is a castaway in torn leather boots and rags. How the surfaces differ:
  stone      dry knock (leather sole on rock) with a pinch of grit, shortest tail
  wet_stone  the same knock, softer, under a bright water slap and a few droplets
  sand       no knock: a smooth push of grains, middle band, soft edges
  mud        low squelch and a suck as the boot pulls out, almost no top
  grass      dull soil thud under a bright, crackling rustle of stalks
  wood       a hollow, low board under the sole and a short knock; it creaks only under a drag or a landing
  shingle    many small stones shifting and knocking together, coarse and dry
  snow       a soft press that crackles as it packs, no knock, the longest of all
  earth      a dull, dry soil thud with a little loose dirt: trodden roads, no rustle and no squelch
  wet_sand   a firm, damp press, duller and shorter than sand, no hiss; a small suck as the sole comes loose
  shallow_water  ankle deep: a low dip, a short slosh as the foot pushes through, a few dark drips at the lift
A walk step is a heel, then a toe roll 75 to 105 ms later. A run step is one
forefoot strike. A land is both feet 20 to 35 ms apart, a low thump and debris.
"""

import argparse
import pathlib
import subprocess
import zipfile

import numpy as np
from combat_dsp import MANIFEST, RATE, band, read_wav, write_take
from scipy import signal

PAGE = "https://opengameart.org/content/"
FILES = "https://opengameart.org/sites/default/files/"
# name: (author, page, download, files used; None = the download is the audio file)
SOURCES = {
    # Montage of 12 steps: six on grass/sand, then six on stone.
    "fantozzi": ("Fantozzi", "fantozzis-footsteps-grasssand-stone", "fallfantozi.ogg", None),
    "peludo": ("Peludo", "water-splash-and-sand-footsteps", "sand_footsteps_0.mp3", None),
    # Montage of 42 steps in crusty snow; low in the mix it is damp, packed sand.
    "snow": ("Corsica_S", "42-snow-and-gravel-footsteps", "montageAudio-20120408%40150929.mp3", None),
    "rustle": ("qubodup", "20-rustles-dry-leaves", "montageAudio-20120408%40143301.mp3", None),
    "mud": (
        "rubberduck",
        "25-cc0-mud-sfx",
        "25-CC0-mud-sfx.zip",
        [f"mud_{n:02d}.ogg" for n in (2, 3, 4, 5, 6, 8, 9, 12, 13, 14, 16, 17, 19, 20, 25)],
    ),
    "splash": (
        "rubberduck",
        "40-cc0-water-splash-slime-sfx",
        "water-splash-slime-sfx.zip",
        [f"splash_{n:02d}.ogg" for n in (1, 2, 3, 5, 6, 8, 9, 10, 11, 12, 13, 14, 15)],
    ),
    # Two small water splashes; only the swells after the splash are used (SLOSHES).
    "wade1": ("Peludo", "water-splash-and-sand-footsteps", "splash1_0.wav", None),
    "wade2": ("Peludo", "water-splash-and-sand-footsteps", "splash2_0.wav", None),
    "fall": (
        "rubberduck",
        "75-cc0-breaking-falling-hit-sfx",
        "sfx_breaking_and_falling.zip",
        ["bfh1_hit_02.ogg", "bfh1_hit_07.ogg"] + [f"bfh1_rock_falling_{n:02d}.ogg" for n in (1, 3, 5, 9)],
    ),
    "steps100": (
        "rubberduck",
        "100-cc0-sfx-2",
        "sfx_100_v2.zip",
        [f"sfx100v2_footstep_wet_{n:02d}.ogg" for n in (1, 2, 3)] + [f"sfx100v2_footstep_wood_{n:02d}.ogg" for n in (1, 2, 3, 4)],
    ),
    "rpg": (
        "Kenney",
        "50-rpg-sound-effects",
        "RPGsounds_Kenney.zip",
        [f"footstep{n:02d}.ogg" for n in range(10)] + [f"cloth{n}.ogg" for n in (1, 2, 3, 4)] + ["dropLeather.ogg"],
    ),
    "boots": (
        "Vehicle (Jan Schupke)",
        "fantasy-weapons-and-apparel-sfx-library",
        "weapons-apparel.zip",
        [f"boots-leather-step-{n:02d}.wav" for n in (1, 2, 3, 4)] + [f"boots-leather-jump-{n:02d}.wav" for n in (1, 2, 3)],
    ),
    "ground": (
        "Vehicle (Jan Schupke)",
        "fantasy-sound-effects-tinysized-sfx",
        "tinysized.zip",
        [f"mud-steps-{n:02d}.wav" for n in (2, 3, 4, 5)] + ["soil-steps-01.wav", "floor-creak-01.wav"],
    ),
    "steps8": (
        "TinyWorlds",
        "different-steps-on-wood-stone-leaves-gravel-and-mud",
        "%5Bkdd%5DDifferentSteps_0.zip",
        ["gravel.ogg", "wood03.ogg"],
    ),
    "crunch": ("IgnasD", "walking-on-snow-sound", "SnowWalk.zip", ["SnowWalk.ogg", "SnowWalk2.ogg"]),
    "cloth": ("OwlishMedia", "202-more-sound-effects", "MoreSounds.zip", [f"Cloth_{n:02d}.wav" for n in range(1, 8)]),
}
SURFACES = ["stone", "wet_stone", "sand", "mud", "grass"]
# Built last, new ones at the end: a key's place in the list is its random seed.
LATER_SURFACES = ["wood", "shingle", "snow", "earth", "wet_sand", "shallow_water"]

# Where each clean step sits in the montages, in seconds.
STONE_STEPS = [(2.13, 2.48), (2.50, 2.81), (2.83, 3.14), (3.16, 3.50), (3.53, 3.83), (3.85, 4.17)]
GRASS_STEPS = [(0.0, 0.43), (0.445, 0.74), (0.76, 1.08), (1.1, 1.44), (1.46, 1.78), (1.8, 2.11)]
SAND_STEPS = [(0.18, 0.62), (0.80, 1.18), (1.38, 1.74), (1.96, 2.36), (2.58, 2.98), (3.18, 3.58), (3.78, 4.16)]
SAND_STEPS += [(5.02, 5.42), (6.78, 7.16), (7.34, 7.74)]
SNOW_STEPS = [(2.24, 2.9), (5.32, 5.9), (6.03, 6.6), (8.23, 8.78), (22.33, 22.9), (23.61, 24.2)]
RUSTLES = [(1.80, 2.6), (15.03, 15.6), (15.76, 16.15), (20.6, 21.3), (22.28, 22.7), (23.46, 23.85), (24.38, 24.75)]
RUSTLES += [(25.38, 25.75), (26.48, 26.95), (27.42, 28.1), (13.35, 14.0), (17.9, 18.25)]

# Swells of water that is pushed, without the slap that starts a splash.
SLOSHES = [("wade1", (0.54, 0.98)), ("splash_splash_02", (0.06, 0.5)), ("splash_splash_11", (0.42, 0.9))]
SLOSHES += [("wade2", (0.66, 1.05)), ("splash_splash_13", (0.1, 0.45)), ("splash_splash_05", (0.24, 0.62))]

# These mud takes hold two squelches; use one.
MUD_SPANS = {"mud_mud_02": (0.0, 0.3), "mud_mud_03": (0.13, 0.7), "mud_mud_04": (0.0, 0.32), "mud_mud_17": (0.0, 0.31)}

_cache = {}
source_dir = pathlib.Path()


def fetch(folder, sources=SOURCES):
    """Downloads each source into its own folder and decodes the used files to wav."""
    for name, (_author, _page, download, used) in sources.items():
        raw = folder / name
        raw.mkdir(parents=True, exist_ok=True)
        target = raw / ("a.zip" if used else "a.audio")
        if not target.exists():
            subprocess.run(["curl", "-sfL", "--max-time", "300", "-o", str(target), FILES + download], check=True)
        if used is None:
            _decode(target, folder / f"{name}.wav")
            continue
        with zipfile.ZipFile(target) as z:
            for item in used:
                # Skip the macOS resource forks that share the file names. An item may
                # name its folder too ("Type 3/jump1.wav") where a pack repeats names.
                hit = next(m for m in z.namelist() if f"/{m}".endswith(f"/{item}") and "__MACOSX" not in m)
                file = pathlib.Path(item)
                (raw / file.name).write_bytes(z.read(hit))
                _decode(raw / file.name, folder / f"{name}_{file.stem}.wav")


def _decode(source, wav):
    args = ["ffmpeg", "-v", "error", "-y", "-i", str(source), "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le", str(wav)]
    subprocess.run(args, check=True)


def load(name):
    if name not in _cache:
        x = band(read_wav(source_dir / f"{name}.wav"), low=60.0)
        # These three carry steady hiss between the steps.
        if name.startswith(("peludo", "steps100", "fantozzi")):
            x = denoise(x)
        if name.startswith(("mud", "ground", "fall")):
            x = detone(x)
        _cache[name] = x
    return _cache[name]


def denoise(x, strength=2.0, floor=0.06):
    """Spectral gate: the quietest 12 % of frames in each bin are taken as room tone."""
    _, _, spec = signal.stft(x, RATE, nperseg=1024, noverlap=768)
    mag = np.abs(spec)
    noise = np.percentile(mag, 12, axis=1, keepdims=True) * strength
    gain = np.clip(1 - (noise / np.maximum(mag, 1e-9)) ** 2, floor, 1)
    gain = signal.convolve2d(gain, np.ones((3, 3)) / 9, mode="same", boundary="symm")
    _, y = signal.istft(spec * gain, RATE, nperseg=1024, noverlap=768)
    return y[: len(x)]


def detone(x, allowed=9.0):
    """Cuts up to four narrow resonances that stand more than `allowed` dB over their surroundings."""
    for _ in range(4):
        n = 32768
        mag = np.abs(np.fft.rfft(x * np.exp(-np.arange(len(x)) / RATE / 0.3), n))
        level = 20 * np.log10(np.convolve(mag, np.hanning(17) / 8, "same") + 1e-9)[::4]
        freq = np.fft.rfftfreq(n, 1 / RATE)[::4]
        over = np.where((freq > 180) & (freq < 9000), level - signal.medfilt(level, 151), -99)
        k = int(np.argmax(over))
        if over[k] < allowed:
            break
        w, gain = 2 * np.pi * freq[k] / RATE, 10 ** ((allowed - 3 - over[k]) / 40)
        alpha = np.sin(w) / 8  # Q of 4
        b = np.array([1 + alpha * gain, -2 * np.cos(w), 1 - alpha * gain])
        a = np.array([1 + alpha / gain, -2 * np.cos(w), 1 - alpha / gain])
        x = signal.lfilter(b / a[0], a / a[0], x)
    return x


def envelope(x, ms=5.0):
    n = int(ms * RATE / 1000)
    return np.sqrt(np.maximum(signal.oaconvolve(x * x, np.ones(n) / n, mode="same"), 1e-14))


def cut(name, span=None, sharp=14.0):
    """A slice that starts at its attack: 3 ms before it comes within `sharp` dB of the top."""
    x = load(name)
    span = span or MUD_SPANS.get(name)
    if span:
        x = x[int(span[0] * RATE) : int(span[1] * RATE)]
    env = envelope(x)
    start = int(np.argmax(env > env.max() * 10 ** (-sharp / 20)))
    return x[max(0, start - int(0.003 * RATE)) :].copy()


def lay(x, db, at=0.0, low=None, high=None, pitch=1.0, hold=0.02, tau=0.05, rise=0.001):
    """One layer: pitch, band, a hold-then-decay envelope, then level by its loudest 30 ms."""
    if pitch != 1.0:
        x = signal.resample_poly(x, 200, int(round(200 * pitch)))
    if low or high:
        x = band(x, low, high)
    t = np.arange(len(x)) / RATE
    x = x * np.exp(-np.maximum(t - hold, 0) / tau) * np.minimum(t / rise, 1)
    end = min(len(x) // 3, int(0.08 * RATE))  # no recording may stop on a cliff
    x[-end:] *= np.cos(np.linspace(0, np.pi / 2, end)) ** 2
    x = x / max(envelope(x, 30.0).max(), 1e-9) * 10 ** (db / 20)
    return np.concatenate([np.zeros(int(at * RATE)), x])


def mix(*layers):
    out = np.zeros(max(len(x) for x in layers))
    for x in layers:
        out[: len(x)] += x
    return out


def soften(x, crest):
    """Rounds the peaks so that they sit at most `crest` times the loudest 100 ms level."""
    top = envelope(x, 100.0).max() * crest
    x = np.tanh(x / top) * top
    env = envelope(x)
    return x[: int(np.flatnonzero(env > env.max() * 10 ** (-55 / 20))[-1])]  # drop the silent end


def tilt(x, db):
    """Makes a take darker or brighter above about 1.5 kHz, so that takes differ in tone."""
    return x + band(x, low=1500, order=1) * (10 ** (db / 20) - 1)


def dull(x):
    """6 dB less above about 5 kHz: spray and leaves otherwise read as hiss at a run."""
    return x + band(x, low=5000, order=1) * (10 ** (-6 / 20) - 1)


DULLED = {"foot_wet_stone_walk", "foot_wet_stone_run", "foot_grass_walk", "foot_grass_run", "land_grass", "scuff_grass"}


def chatter(x, rng, rate, depth):
    """Uneven stick and slip: random level bumps, about `rate` per second."""
    knots = np.arange(0, len(x) + RATE / rate, RATE / rate)
    return x * np.interp(np.arange(len(x)), knots, 1 - depth * rng.random(len(knots)))


def thump(rng, f0, f1, tau, seconds=0.25):
    """Body weight: a falling sine roughened with low noise, too short to ring."""
    t = np.arange(int(seconds * RATE)) / RATE
    shift = rng.uniform(0.88, 1.14)
    freq = shift * (f1 + (f0 - f1) * np.exp(-t / 0.02))
    noise = band(rng.standard_normal(len(t)), f1, f0 * 2.2)
    x = np.sin(2 * np.pi * np.cumsum(freq) / RATE) + 1.2 * noise / noise.std()
    return x * np.exp(-t / tau) * np.minimum(t / 0.002, 1)


def droplets(rng, count, first, last, low=1500, high=4200):
    """Small water drops: short chirps that rise in pitch as the bubble closes."""
    out = np.zeros(int((last + 0.05) * RATE))
    for _ in range(count):
        t = np.arange(int(0.022 * RATE)) / RATE
        f = rng.uniform(low, high)
        wet = np.sin(2 * np.pi * (f * t + f * 9 * t * t)) + 0.7 * rng.standard_normal(len(t))
        drop = wet * np.exp(-t / rng.uniform(0.002, 0.004)) * np.minimum(t / 0.002, 1)
        i = int(rng.uniform(first, last) * RATE)
        out[i : i + len(drop)] += drop * rng.uniform(0.25, 1.0)
    return band(out, 1000, 6000)


def grains(rng, count, first, last, low, high):
    """Loose grit: noise ticks of 1 to 4 ms, thinning out with time."""
    out = np.zeros(int((last + 0.03) * RATE))
    for _ in range(count):
        n = int(rng.uniform(0.001, 0.004) * RATE)
        i = int((first + (last - first) * rng.random() ** 1.8) * RATE)
        out[i : i + n] += rng.standard_normal(n) * np.hanning(n) * rng.uniform(0.2, 1.0) ** 2
    return band(out, low, high)


def stones(rng, count, first, last):
    """Pebbles knocking together: short, dull rings of 1 to 4 kHz, thinning out with time."""
    out = np.zeros(int((last + 0.05) * RATE))
    for _ in range(count):
        t = np.arange(int(0.02 * RATE)) / RATE
        f = rng.uniform(900, 3800)
        knock = np.sin(2 * np.pi * f * t) + 0.6 * np.sin(2 * np.pi * f * 1.73 * t) + 1.2 * rng.standard_normal(len(t))
        i = int((first + (last - first) * rng.random() ** 1.5) * RATE)
        out[i : i + len(t)] += knock * np.exp(-t / rng.uniform(0.0012, 0.003)) * rng.uniform(0.15, 1.0) ** 2
    return band(out, 600, 7000)


def press(n):
    """One press out of two long crunches in snow: each take starts at another place in them."""
    return cut(f"crunch_SnowWalk{pick(['', '2'], n)}")[int(0.05 * (n % 4) * RATE) :]


def pick(items, n):
    return items[n % len(items)]


def suck(n):
    """The pull of a wet sole: a squelch backwards, so that it swells and then lets go."""
    pull = cut(f"mud_mud_{pick(['08', '14', '09', '16', '20'], n)}")[: int(0.06 * RATE)][::-1].copy()
    pull[-int(0.015 * RATE) :] *= np.cos(np.linspace(0, np.pi / 2, int(0.015 * RATE))) ** 2
    return np.concatenate([pull, np.zeros(int(0.03 * RATE))])  # the silence takes lay()'s closing fade


def drips(rng, count, first, last, low, high):
    """Darker droplets() that fall late; the silence after them takes lay()'s closing fade."""
    return np.concatenate([droplets(rng, count, first, last, low, high), np.zeros(int(0.08 * RATE))])


def slosh(n):
    """Water shoved aside, not struck: each take another swell from another recording."""
    name, span = pick(SLOSHES, n)
    return cut(name, span, sharp=12)


def strike(surface, n, rng, at=0.0, db=0.0, weight=1.0, tail=1.0, part="full"):
    """One foot contact. weight scales the low end, tail the length.

    part: full (run, land), heel (dull, heavy) or toe (light, brighter, more scrub).
    """
    p = rng.uniform(0.92, 1.09)
    tail *= rng.uniform(0.85, 1.2)
    low_db = db + 20 * np.log10(weight) + {"full": 0, "heel": 1, "toe": -7}[part] + rng.uniform(-2, 1.5)
    top_db = db + {"full": 0, "heel": -2, "toe": 0}[part] + rng.uniform(-1, 1)
    knock = f"rpg_footstep{pick([8, 7, 5, 2, 0, 1, 6, 4], n):02d}"
    boot = f"boots_boots-leather-step-{pick([2, 1, 3, 4], n):02d}"
    hold = 0.0
    if surface in ("wet_sand", "shallow_water"):
        hold = rng.uniform(0.01, 0.035)
        tail *= 0.75 + 0.13 * (2 * n % 5)  # no two takes of one set die away alike
    if surface == "stone":
        return mix(
            lay(cut(boot), low_db - 4, at, high=1500, pitch=p, hold=0.012, tau=0.02 * tail),
            lay(cut(knock), low_db - 3, at, low=450, pitch=p * 1.15, hold=0.012, tau=0.016 * tail),
            lay(cut("fantozzi", pick(STONE_STEPS, n)), top_db - 1, at, 1100, 5500, p, 0.014, 0.03 * tail),
        )
    if surface == "wet_stone":
        slap = f"steps100_sfx100v2_footstep_wet_{pick([3, 1, 2], n):02d}"
        spray = f"splash_splash_{pick([6, 14, 15, 3, 8], n):02d}"
        return mix(
            lay(cut(knock), low_db - 7, at, low=150, high=1800, pitch=p, hold=0.012, tau=0.018 * tail),
            lay(cut(slap, sharp=8), top_db - 1, at, low=900, pitch=p, hold=0.025, tau=0.04 * tail),
            lay(cut(spray), top_db - 1, at + 0.004, low=2800, pitch=p, hold=0.035, tau=0.05 * tail),
            lay(droplets(rng, 5, 0.03, 0.09 + 0.05 * tail), top_db - 17, at, hold=0.2),
        )
    if surface == "sand":
        return mix(
            lay(cut("peludo", pick(SAND_STEPS, n), sharp=9), top_db, at, 600, 6500, p, 0.05, 0.05 * tail, 0.006),
            lay(cut("snow", pick(SNOW_STEPS, n)), top_db - 7, at, 350, 3000, p, 0.03, 0.05 * tail, 0.004),
            lay(thump(rng, 120, 75, 0.03), low_db - 9, at, hold=0.1),
        )
    if surface == "mud":
        squelch = f"mud_mud_{pick([5, 13, 25, 12, 20, 6, 8], n):02d}"
        step = f"ground_mud-steps-{pick([4, 2, 3, 5], n):02d}"
        return mix(
            lay(cut(squelch, sharp=10), top_db, at, 150, 2600, p * 0.92, 0.03, 0.045 * tail, 0.002),
            lay(cut(step, (0.0, 0.6), sharp=10), top_db - 4, at, 120, 3200, p * 0.95, 0.03, 0.05 * tail, 0.002),
            lay(thump(rng, 130, 70, 0.035), low_db - 5, at, hold=0.1),
        )
    if surface == "wood":
        boards = [f"steps100_sfx100v2_footstep_wood_{i:02d}" for i in (3, 4, 1, 2)] + ["steps8_wood03"]
        board = pick(boards, n)
        return mix(
            lay(cut(board), low_db, at, 70, 2200, p, 0.03, 0.045 * tail),
            lay(cut(knock), low_db - 7, at, 180, 2500, p * 0.9, 0.012, 0.02 * tail),
            lay(cut(boot), top_db - 8, at, 1200, 5000, p, 0.012, 0.02 * tail),
        )
    if surface == "shingle":
        fall = f"fall_bfh1_rock_falling_{pick([9, 3, 1], n):02d}"
        return mix(
            lay(cut("steps8_gravel"), top_db - 2, at, 900, 9000, p * (0.9 + 0.08 * (n % 4)), 0.03, 0.05 * tail),
            lay(stones(rng, 9, 0.0, 0.08 + 0.1 * tail), top_db, at, hold=0.08, tau=0.08 * tail),
            lay(cut(fall), top_db - 7, at + 0.01, 700, 6000, p * 0.85, 0.03, 0.05 * tail, 0.003),
            lay(thump(rng, 130, 80, 0.025), low_db - 4, at, hold=0.1),
        )
    if surface == "snow":
        return mix(
            lay(press(n), top_db - 2, at, 400, 3000, p * 0.8, 0.07, 0.06 * tail, 0.003),
            lay(cut("snow", pick(SNOW_STEPS, n + 1)), top_db - 1, at, 250, 1800, p * 0.9, 0.05, 0.06 * tail, 0.002),
            lay(thump(rng, 105, 65, 0.03), low_db - 6, at, hold=0.1),
        )
    if surface == "earth":
        soil = (0.0, 0.6) if n % 2 else (0.6, 1.2)
        grass = pick(GRASS_STEPS, [3, 0, 5, 1, 4, 2][n % 6])
        return mix(
            lay(cut("ground_soil-steps-01", soil), low_db + 1, at, None, 1200, p * (1.12 - 0.07 * (n % 4)), 0.02, 0.035 * tail),
            lay(cut("fantozzi", grass), top_db - 7, at, 300, 1900, p * (0.72 + 0.07 * (n % 5)), 0.025, 0.035 * tail, 0.002),
            lay(cut(knock), low_db - 9, at, 120, 900, p * 0.9, 0.012, 0.02 * tail),
            lay(thump(rng, 120, 70, 0.03), low_db - (8 if n % 2 == 0 else 3), at, hold=0.1),
            lay(grains(rng, 18, 0.0, 0.1 * tail, 1200, 4500), top_db - 13, at, hold=0.05, tau=0.05),
        )
    if surface == "wet_sand":
        parts = [
            lay(cut("peludo", pick(SAND_STEPS, n + 4), sharp=9), top_db, at, 500, 2600, p * 0.85, hold, 0.028 * tail, 0.002),
            lay(cut("snow", pick(SNOW_STEPS, n + 2)), top_db - 4, at, 350, 2200, p * 0.9, hold, 0.028 * tail, 0.002),
            lay(thump(rng, 150, 95, 0.02), low_db - 8, at, hold=0.1),
        ]
        if part != "heel":  # the sole comes loose at the lift
            parts.append(lay(suck(n), top_db - 13, at + 0.045 + 0.014 * (2 * n % 5), 500, 1900, p, 0.06, 0.01, 0.02))
        return mix(*parts)
    if surface == "shallow_water":
        dip = f"splash_splash_{pick([9, 10], n):02d}"
        parts = [
            lay(cut(dip), low_db - 5, at, 200, 1800, p * (0.9 + 0.07 * (n % 4)), 0.012, 0.025 * tail),
            lay(slosh(n), top_db, at + rng.uniform(0.004, 0.02), 700, 3600, p, hold + 0.03, 0.05 * tail, 0.008),
            lay(thump(rng, 140, 85, 0.022), low_db - 10, at, hold=0.1),
        ]
        if part != "heel":
            first = 0.085 + 0.02 * (2 * n % 5)
            parts.append(lay(drips(rng, 2 + n % 3, first, first + 0.09 * tail, 900, 2600), top_db - 13, at, hold=0.4))
        return mix(*parts)
    return mix(  # grass
        lay(cut("rustle", pick(RUSTLES, n), sharp=8), top_db - 1, at, 2500, 9000, p * 0.9, 0.03, 0.035 * tail, 0.003),
        lay(cut("fantozzi", pick(GRASS_STEPS, n)), top_db - 2, at, 1500, 9000, p, 0.04, 0.045 * tail, 0.002),
        lay(cut("ground_soil-steps-01", (0.0, 0.6) if n % 2 else (0.6, 1.2)), low_db - 5, at, None, 900, p, 0.02, 0.03),
    )


def walk(surface, n, rng):
    gap = rng.uniform(0.075, 0.105)
    toe_db = rng.uniform(-6.5, -4.0)  # the heel leads: it is the frame of the marker
    heel = strike(surface, n, rng, part="heel", tail=0.8)
    toe = strike(surface, n + 2, rng, at=gap, db=toe_db, part="toe", tail=1.1)
    lead = envelope(heel, 30.0).max() / envelope(toe, 30.0).max()
    toe *= min(1.0, lead * 10 ** ((-5 if surface == "mud" else -3) / 20))
    return soften(tilt(mix(heel, toe), rng.uniform(-1.5, 1.5)), 5.0)


def run(surface, n, rng):
    return soften(tilt(strike(surface, n + 1, rng, weight=1.15, tail=0.75), rng.uniform(-1.5, 1.5)), 4.5)


def scuff(surface, n, rng):
    """A drag of about 0.3 s: starts with the pivot, slides and thins out."""
    slide, fade = rng.uniform(0.07, 0.12), rng.uniform(0.07, 0.1)
    if surface == "stone":
        drag = f"fall_bfh1_rock_falling_{pick([1, 3, 5], n):02d}"
        parts = [
            lay(cut("fantozzi", pick(STONE_STEPS, 2 * n + 1)), 0, 0, 900, 6500, 0.8 + 0.05 * n, slide, fade, 0.015),
            lay(cut("fantozzi", pick(STONE_STEPS, 2 * n + 2)), -3, 0.07, 700, 7000, 0.85, slide, fade, 0.015),
            lay(cut(drag), -9, 0.05, 2000, 7000, 1.0, slide, fade, 0.01),
        ]
        return soften(chatter(mix(*parts), rng, 55, 0.85), 5.0)
    if surface == "wet_stone":
        slap = f"steps100_sfx100v2_footstep_wet_{pick([3, 1, 2], n):02d}"
        parts = [
            lay(cut("splash_splash_" + pick(["12", "01", "05"], n), sharp=7), 0, 0, 1800, None, 0.9, slide, fade, 0.015),
            lay(cut(slap, sharp=7), -1, 0, 700, None, 0.85, slide, fade, 0.015),
            lay(cut("fantozzi", pick(STONE_STEPS, 2 * n)), -5, 0, 400, 2500, 0.8, slide, fade, 0.015),
            lay(droplets(rng, 7, 0.1, 0.3), -18, hold=0.4),
        ]
    elif surface == "sand":
        parts = [
            lay(cut("peludo", pick(SAND_STEPS, 3 * n + 2), sharp=7), 0, 0, 400, 3800, 0.72, slide, fade, 0.025),
            lay(cut("peludo", pick(SAND_STEPS, 3 * n + 3), sharp=9), -5, 0.08, 500, 4500, 0.85, slide, fade, 0.04),
        ]
    elif surface == "mud":
        parts = [
            lay(cut("mud_mud_" + pick(["04", "16", "02"], n), sharp=5), 0, 0, 130, 2400, 0.8, slide, fade, 0.015),
            lay(cut("mud_mud_" + pick(["08", "14", "17"], n), sharp=7), -5, 0.06, 120, 1800, 0.85, slide, fade, 0.02),
        ]
    elif surface == "wood":
        board = f"steps100_sfx100v2_footstep_wood_{pick([4, 3, 2], n):02d}"
        parts = [
            lay(cut("fantozzi", pick(STONE_STEPS, 2 * n + 1)), 0, 0, 300, 2600, 0.7 + 0.05 * n, slide, fade, 0.015),
            lay(cut(board), -2, 0, 90, 1500, 0.9, slide, fade, 0.01),
            lay(cut("ground_floor-creak-01"), -9, 0.03, 300, 3000, 0.7 + 0.1 * n, slide, fade, 0.02),
        ]
    elif surface == "shingle":
        parts = [
            lay(cut("steps8_gravel"), 0, 0, 300, 6500, 0.75 + 0.08 * n, 0.14, fade, 0.02),
            lay(stones(rng, 34, 0.0, 0.3), -2, 0, hold=0.15, tau=fade, rise=0.02),
            lay(cut(f"fall_bfh1_rock_falling_{pick([9, 3, 1], n):02d}"), -6, 0.05, 700, 6000, 0.8, slide, fade, 0.02),
        ]
    elif surface == "snow":
        parts = [
            lay(press(n + 1), 0, 0, 350, 2800, 0.75, 0.14, fade, 0.03),
            lay(cut("snow", pick(SNOW_STEPS, 2 * n)), -5, 0.03, 250, 2200, 0.8, slide, fade, 0.02),
        ]
    elif surface == "earth":
        parts = [
            lay(cut("fantozzi", pick(GRASS_STEPS, 2 * n)), 0, 0, 350, 3000, 0.8, slide, fade, 0.02),
            lay(cut("peludo", pick(SAND_STEPS, 2 * n + 1), sharp=7), -5, 0.03, 300, 2600, 0.7, slide, fade, 0.02),
            lay(grains(rng, 60, 0.0, 0.3, 1200, 5000), -12, hold=0.15, tau=fade),
        ]
    elif surface == "wet_sand":
        parts = [
            lay(
                cut("peludo", pick(SAND_STEPS, 3 * n + 4), sharp=7), 0, 0, 450, 2600, 0.72, slide, fade * (0.55 + 0.13 * n), 0.008
            ),
            lay(cut("snow", pick(SNOW_STEPS, n + 3)), -4, 0.02, 300, 1800, 0.8, slide, fade * (0.55 + 0.13 * n), 0.02),
            lay(suck(n), -10, 0.18 + 0.03 * n, 500, 2000, 0.85, 0.06, 0.01, 0.03),
        ]
    elif surface == "shallow_water":
        parts = [
            lay(slosh(2 * n), 0, 0, 500, 3400, 0.9, slide, fade * (0.55 + 0.13 * n), 0.02),
            lay(slosh(2 * n + 1), -3, rng.uniform(0.06, 0.1), 500, 3600, 1.0, slide * 0.7, fade * (0.5 + 0.1 * n), 0.04),
            lay(drips(rng, 5, 0.2, 0.34, 900, 2600), -15, hold=0.4),
        ]
    else:
        parts = [
            lay(cut("rustle", pick(RUSTLES, 3 * n), sharp=4), -1, 0, 2500, 9500, 0.85, slide, fade, 0.02),
            lay(cut("fantozzi", pick(GRASS_STEPS, 2 * n + 1)), 0, 0, 1200, 8000, 0.85, slide, fade, 0.015),
            lay(cut("rustle", pick(RUSTLES, 3 * n + 1), sharp=6), -11, 0.1, 3000, 9500, 1.0, slide, fade, 0.03),
        ]
    return soften(mix(*parts), 5.0)


def land(surface, n, rng):
    gap = rng.uniform(0.02, 0.035)
    jump = f"boots_boots-leather-jump-{pick([1, 3, 2], n):02d}"
    hard = surface in ("stone", "wet_stone")
    parts = [
        strike(surface, n, rng, weight=1.5, tail=1.8),
        strike(surface, n + 3, rng, at=gap, db=-2, weight=1.3, tail=1.8),
        lay(cut(jump), 1 if hard else -4, 0, None, 2500 if hard else 500, rng.uniform(0.86, 0.96), 0.03, 0.05),
        lay(thump(rng, 125, 66, 0.05, 0.3), -4, 0, hold=0.3),
    ]
    if surface == "stone":
        fall = f"fall_bfh1_rock_falling_{pick([3, 1, 5], n):02d}"
        parts.append(lay(cut(fall), -8, 0.05, 1200, 8000, 0.95, 0.15, 0.1, 0.01))
        parts.append(lay(grains(rng, 26, 0.05, 0.4, 1800, 7000), -11, hold=0.2, tau=0.15))
    elif surface == "wet_stone":
        parts.append(lay(cut("splash_splash_" + pick(["01", "05", "08"], n)), 4, 0.004, 1200, None, 0.8, 0.12, 0.13, 0.002))
        parts.append(lay(droplets(rng, 14, 0.08, 0.5, 1200, 3800), -19, hold=0.3, tau=0.2))
    elif surface == "sand":
        parts.append(lay(cut("peludo", pick(SAND_STEPS, n + 6)), -1, 0.02, 600, 6000, 0.75, 0.1, 0.09, 0.01))
        parts.append(lay(grains(rng, 160, 0.08, 0.5, 2500, 7500), -13, hold=0.2, tau=0.15))
    elif surface == "mud":
        parts.append(lay(cut(f"mud_mud_{pick(['19', '03', '17'], n)}"), 0, 0.01, 90, 2600, 0.8, 0.15, 0.1, 0.003))
        parts.append(lay(cut(f"mud_mud_{pick(['09', '16', '02'], n)}"), -8, 0.12, 300, 3500, 0.8, 0.15, 0.08, 0.02))
    elif surface == "wood":
        parts.append(lay(cut("ground_floor-creak-01"), -9, 0.06, 300, 3000, 0.8 + 0.1 * n, 0.12, 0.1, 0.02))
        parts.append(lay(cut("steps100_sfx100v2_footstep_wood_01"), 2, 0, 50, 900, 0.8, 0.06, 0.09))
    elif surface == "shingle":
        parts.append(lay(stones(rng, 50, 0.04, 0.45), -2, 0.02, hold=0.2, tau=0.15, rise=0.01))
        parts.append(lay(cut("steps8_gravel"), 0, 0.01, 300, 6000, 0.72 + 0.06 * n, 0.15, 0.12, 0.004))
    elif surface == "snow":
        parts.append(lay(press(n), 1, 0.01, 300, 3000, 0.72, 0.16, 0.12, 0.006))
    elif surface == "earth":
        parts.append(lay(cut("fantozzi", pick(GRASS_STEPS, n + 1)), -2, 0.02, 300, 2800, 0.75, 0.06, 0.08, 0.004))
        parts.append(lay(grains(rng, 90, 0.05, 0.45, 1000, 4500), -13, hold=0.2, tau=0.15))
    elif surface == "wet_sand":
        parts.append(lay(cut("snow", pick(SNOW_STEPS, n + 4)), 4, 0.01, 450, 2400, 0.8, 0.03 + 0.02 * n, 0.05, 0.004))
        parts.append(lay(suck(n + 1), -11, 0.14 + 0.03 * n, 500, 2000, 0.8, 0.06, 0.01, 0.03))
    elif surface == "shallow_water":
        parts.append(lay(slosh(n + 2), 5, 0.02, 400, 3200, 0.9, 0.1, 0.08, 0.02))
        parts.append(lay(drips(rng, 9, 0.2, 0.36 + 0.05 * n, 800, 2400), -11, hold=0.5))
    else:
        parts.append(lay(cut("rustle", pick(RUSTLES, 4 * n + 3)), 0, 0.015, 2200, 10000, 0.8, 0.12, 0.1, 0.006))
        parts.append(lay(cut("rustle", pick(RUSTLES, 4 * n + 9)), -7, 0.12, 2500, 10000, 0.9, 0.12, 0.1, 0.03))
    return soften(tilt(mix(*parts), rng.uniform(-1, 1)), 3.6)


def cloth(kind, n, rng):
    """Torn linen and wool: a low flap with a dry, hoarse edge. No zips, no nylon."""
    p = rng.uniform(0.9, 1.08)
    flap = f"cloth_Cloth_{pick([4, 7, 5, 1, 6], n):02d}"
    hoarse = f"rpg_cloth{pick([2, 4, 1, 3], n)}"
    hold, tau, rise = {"walk": (0.09, 0.055, 0.03), "run": (0.05, 0.04, 0.012), "burst": (0.1, 0.09, 0.008)}[kind]
    parts = [
        lay(cut(hoarse), 0, 0, 350, 5500, p, hold, tau, rise),
        lay(cut(flap), -3, 0, 220, 3000, p, hold, tau, rise),
        lay(cut(f"rpg_cloth{pick([4, 1, 2, 4, 2], n)}"), -5, 0.03, 900, 7000, p * 1.1, hold, tau, rise),
    ]
    if kind == "burst":
        parts.append(lay(cut(f"rpg_cloth{pick([1, 2, 4], n)}"), -2, 0.07, 400, 6000, 0.88, 0.1, 0.08, 0.01))
        parts.append(lay(cut(f"cloth_Cloth_{pick([7, 4, 1], n):02d}"), 0, 0.0, 150, 1500, 0.85, 0.08, 0.07, 0.004))
    return soften(mix(*parts), 4.5)


def body_fall(n, rng):
    """Hip and shoulder, then the head or arm, then the rags settle."""
    second = rng.uniform(0.13, 0.19)
    hit = ["fall_bfh1_hit_02", "fall_bfh1_hit_07", "rpg_dropLeather"]
    parts = [
        lay(cut(pick(hit, n)), 0, 0, 90, 2500, rng.uniform(0.85, 0.95), 0.05, 0.07),
        lay(cut("boots_boots-leather-jump-" + pick(["03", "01", "02"], n)), -2, 0, 120, 1600, 0.8, 0.04, 0.05),
        lay(cut("rpg_dropLeather"), -4, 0, 300, 3500, rng.uniform(0.75, 1.0), 0.05, 0.05),
        lay(thump(rng, 125, 62, 0.06, 0.35), -4, 0, hold=0.3),
        lay(cut(pick(hit, n + 1)), -5, second, 100, 2500, 1.1, 0.03, 0.05),
        lay(thump(rng, 130, 75, 0.04), -11, second, hold=0.2),
        lay(cut(f"rpg_cloth{pick([1, 2, 4], n)}"), -4, 0.004, 350, 5000, 0.85, 0.1, 0.09, 0.002),
        lay(cut(f"rpg_cloth{pick([2, 4, 1], n)}"), -11, second + 0.05, 400, 5000, 0.9, 0.12, 0.1, 0.03),
    ]
    return soften(mix(*parts), 3.4)


def build():
    makers = {}

    def add_ground(s):
        makers[f"foot_{s}_walk"] = lambda n, r, s=s: walk(s, n, r)
        makers[f"foot_{s}_run"] = lambda n, r, s=s: run(s, n, r)
        makers[f"scuff_{s}"] = lambda n, r, s=s: scuff(s, n, r)
        makers[f"land_{s}"] = lambda n, r, s=s: land(s, n, r)

    for s in SURFACES:
        add_ground(s)
    for kind in ("walk", "run", "burst"):
        makers[f"cloth_rags_{kind}"] = lambda n, r, kind=kind: cloth(kind, n, r)
    makers["body_fall"] = body_fall
    for s in LATER_SURFACES:
        add_ground(s)
    for index, (key, make) in enumerate(makers.items()):
        for n in range(MANIFEST[key]["variants"]):
            x = make(n, np.random.default_rng([58, index, n]))
            row = write_take(key, n + 1, dull(x) if key in DULLED else x)
            print("{key}_{take}  {lufs:.1f} LUFS  {peak_dbfs:.1f} dBFS  {seconds:.2f} s".format(**row))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source_dir", type=pathlib.Path, help="folder outside the repository for the CC0 downloads")
    parser.add_argument("--fetch", action="store_true", help="download and decode the sources first")
    options = parser.parse_args()
    source_dir = options.source_dir
    if options.fetch:
        fetch(source_dir)
    build()
