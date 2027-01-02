"""Builds every weapon, bow, wand and dodge take in data/audio/combat_sfx.json.

    python tools/audio/build_weapons.py --source-dir /tmp/weapon_src --fetch   # first run: download (about 130 MB)
    python tools/audio/build_weapons.py --source-dir /tmp/weapon_src           # rebuild all takes
    python tools/audio/build_weapons.py --source-dir /tmp/weapon_src --only impact_axe

Needs numpy, scipy, ffmpeg and curl. Takes are the same on every run: each key
and take seeds its own random generator.

Every recording is CC0 from opengameart.org (licence read on each page,
2026-12-25). SOURCES lists the page and the download; the files used from a
download are named where they are used. Downloads are data only and are never
committed. Layers named "synthetic" are filtered noise made here.
"""

import argparse
import lzma
import pathlib
import struct
import subprocess
import zipfile

import numpy as np
from combat_dsp import MANIFEST, PEAK, RATE, band, momentary_lufs, write_take
from scipy import signal

FILES = "https://opengameart.org/sites/default/files/"
# Folder name = page name: https://opengameart.org/content/<folder>
SOURCES = {
    # Ben Jaszczak and Brian Nelson (Still North Media), submitted by MedicineStorm: real bows
    "medieval-sound-effects-weapon-textures": "medieval_sfx_textures_1_of_2.7z",
    # Iwan "qubodup" Gabovitch. The towel archive holds an old licence note; its page says to ignore it and use CC0
    "swish-bamboo-stick-weapon-swhoshes": "swoshes.7z",
    "40-wet-towel-clubpoundhitattack-sounds": "wet_towel_on_body.7z",
    "20-rustles-dry-leaves": "qubodup-rustle.7z",
    "flare-ignition": "ignition.flac",
    # Independent.nu ljudbank, submitted by qubodup
    "8-wet-squish-slurp-impacts": "independent_nu_ljudbank-wet_squish_slurp_impacts.7z",
    "5-break-crunch-impacts": "independent_nu_ljudbank-break_crunch_impact.7z",
    "37-hitspunches": "independent_nu_ljudbank-hits_and_punches.7z",
    # Zane Little Music
    "fleshy-bone-breaksnap-sfx": "wet_breaks.zip",
    "deep-bone-crackbreak-sfx": "deep_breaks.zip",
    # Jan Schupke ("vehicle")
    "fantasy-weapons-and-apparel-sfx-library": "weapons-apparel.zip",
    # Jordan Irwin (AntumDeluge): the wings are based on a chop by dave.des, the creak is by Department64
    "large-wings-flap": "wings_flap_large.zip",
    "fire-crackling": "fire-1.wav",
    "tree-creaking": "tree_creak.flac",
    # rubberduck
    "100-cc0-metal-and-wood-sfx": "100-CC0-wood-metal-SFX.zip",
    # Iochi Glaucus
    "fabric-rustling": "rustling.ogg",
    # artisticdude
    "rpg-sound-pack": "rpg_sound_pack.zip",
}
BOWS = "medieval-sound-effects-weapon-textures"
SWOSH = "swish-bamboo-stick-weapon-swhoshes/swosh-%02d.flac"
TOWEL = "40-wet-towel-clubpoundhitattack-sounds/wet_towel_on_body-%02d.flac"
# (file, seconds where the clean wet part starts). 04 and 05 are left out: they hold a rising squeak.
SPLATS = tuple((f"8-wet-squish-slurp-impacts/impactsplat{n:02d}.mp3.flac", at) for n, at in ((1, 0.09), (3, 0.17), (2, 0.24), (6, 0.06)))
CRUNCH = "5-break-crunch-impacts/impactcrunch%02d.mp3.flac"
PUNCH = "37-hitspunches/hit%02d.mp3.flac"
WETBREAK = "fleshy-bone-breaksnap-sfx/Wet Break %d.wav"
DEEPBREAK = "deep-bone-crackbreak-sfx/Deep Break %d.wav"
WOOD = "100-cc0-metal-and-wood-sfx/%s.ogg"
APPAREL = "fantasy-weapons-and-apparel-sfx-library/%s.wav"
LEAVES = "20-rustles-dry-leaves/rustle%02d.flac"
FLARE = "flare-ignition/ignition.flac"
FIRE = "fire-crackling/fire-1.wav"
WINGS = "large-wings-flap/wings_flap_large.flac"
CLOTH = "fabric-rustling/rustling.ogg"
CREAK = "tree-creaking/tree_creak.flac"

NOISY = (CLOTH, CREAK)

source_dir = pathlib.Path()
cache = {}


# --- Download -----------------------------------------------------------------


class Bits:
    """Byte reader for the 7z header format."""

    def __init__(self, data):
        self.data, self.pos = data, 0

    def byte(self):
        self.pos += 1
        return self.data[self.pos - 1]

    def take(self, count):
        self.pos += count
        return self.data[self.pos - count : self.pos]

    def number(self):
        first, mask, value = self.byte(), 0x80, 0
        for i in range(8):
            if not first & mask:
                return value | ((first & (mask - 1)) << (8 * i))
            value |= self.byte() << (8 * i)
            mask >>= 1
        return value

    def flags(self, count):
        raw = self.take((count + 7) // 8)
        return [bool(raw[i // 8] >> (7 - i % 8) & 1) for i in range(count)]

    def skip_checksums(self, count):
        known = [True] * count if self.byte() else self.flags(count)
        self.take(4 * sum(known))
        return known


def _7z_streams(r):
    """Reads one streams block: where the packed data is and how to unpack it."""
    start, packed, coders, sizes, parts, known = 0, [], [], [], [], []
    while (tag := r.byte()) != 0:
        if tag == 6:  # packed streams
            start, count = r.number(), r.number()
            while (sub := r.byte()) != 0:
                if sub == 9:
                    packed = [r.number() for _ in range(count)]
                else:
                    r.skip_checksums(count)
        elif tag == 7:  # folders; only the plain one-coder kind is supported
            r.byte()
            count = r.number()
            r.byte()
            for _ in range(count):
                if r.number() != 1:
                    raise ValueError("7z: more than one coder")
                flag = r.byte()
                name = r.take(flag & 15).hex()
                coders.append((name, r.take(r.number()) if flag & 32 else b""))
            r.byte()
            sizes = [r.number() for _ in range(count)]
            parts, known = [[s] for s in sizes], [False] * count
            if r.byte() == 10:
                known = r.skip_checksums(count)
                r.byte()
        elif tag == 8:  # files inside each folder
            counts = [1] * len(sizes)
            sub = r.byte()
            if sub == 13:
                counts = [r.number() for _ in sizes]
                sub = r.byte()
            if sub == 9:
                parts = []
                for size, count in zip(sizes, counts, strict=True):
                    head = [r.number() for _ in range(count - 1)]
                    parts.append([*head, size - sum(head)])
                sub = r.byte()
            if sub == 10:
                r.skip_checksums(sum(n for n, k in zip(counts, known, strict=True) if not (n == 1 and k)))
                r.byte()
    return start, packed, coders, sizes, parts


def _7z_unpack(data, streams):
    start, packed, coders, sizes, _parts = streams
    pos, out = 32 + start, []
    for (name, props), size_in, size_out in zip(coders, packed, sizes, strict=True):
        if name == "030101":
            p = props[0]
            spec = {"id": lzma.FILTER_LZMA1, "lc": p % 9, "lp": p // 9 % 5, "pb": p // 45}
            spec["dict_size"] = struct.unpack("<I", props[1:5])[0]
        elif name == "21":
            spec = {"id": lzma.FILTER_LZMA2, "dict_size": (2 | props[0] & 1) << (props[0] // 2 + 11)}
        else:
            raise ValueError(f"7z: unknown coder {name}")
        out.append(lzma.LZMADecompressor(lzma.FORMAT_RAW, filters=[spec]).decompress(data[pos : pos + size_in], size_out))
        pos += size_in
    return out


def read_7z(path):
    """Small 7z reader (LZMA and LZMA2), so no 7z program is needed. Yields (name, bytes)."""
    data = path.read_bytes()
    offset, size = struct.unpack("<QQ", data[12:28])
    r = Bits(data[32 + offset : 32 + offset + size])
    while r.byte() == 0x17:  # packed header
        r = Bits(_7z_unpack(data, _7z_streams(r))[0])
    streams, names, empty = None, [], []
    while (tag := r.byte()) != 0:
        if tag == 4:
            streams = _7z_streams(r)
        elif tag == 5:
            count = r.number()
            while (prop := r.byte()) != 0:
                body = Bits(r.take(r.number()))
                if prop == 0x11:
                    names = body.data[1:].decode("utf-16-le").split("\0")[:count]
                elif prop == 0x0E:
                    empty = body.flags(count)
    if empty:
        names = [n for n, e in zip(names, empty, strict=True) if not e]
    blobs = []
    for block, part_sizes in zip(_7z_unpack(data, streams), streams[4], strict=True):
        pos = 0
        for part in part_sizes:
            blobs.append(block[pos : pos + part])
            pos += part
    return zip(names, blobs, strict=True)


def fetch(folders=tuple(SOURCES)):
    """Downloads each source into its own folder and unpacks it flat (audio files only)."""
    for folder, name in ((f, SOURCES[f]) for f in SOURCES if f in folders):
        target = source_dir / folder
        target.mkdir(parents=True, exist_ok=True)
        path = target / name
        if not path.exists():
            part = target / (name + ".part")
            print("fetching", FILES + name)
            command = ["curl", "-fsSL", "-C", "-", "--retry", "8", "--retry-all-errors", "-o", str(part), FILES + name]
            subprocess.run(command, check=True)
            part.rename(path)
        if path.suffix == ".7z":
            entries = read_7z(path)
        elif path.suffix == ".zip":
            archive = zipfile.ZipFile(path)
            entries = ((n, archive.read(n)) for n in archive.namelist())
        else:
            continue
        for entry, blob in entries:
            flat = pathlib.PurePosixPath(entry.replace("\\", "/")).name
            if flat.lower().endswith((".wav", ".flac", ".ogg", ".mp3")):
                (target / flat).write_bytes(blob)


# --- Grains -------------------------------------------------------------------


def load(name):
    """A source file as mono float at RATE."""
    if name not in cache:
        command = ["ffmpeg", "-v", "error", "-i", f"file:{source_dir / name}", "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"]
        raw = subprocess.run(command, capture_output=True, check=True).stdout
        x = np.frombuffer(raw, "<f4").astype(float)
        cache[name] = denoise(x) if name in NOISY or name.startswith(BOWS) else x
    return cache[name]


def denoise(x):
    """Spectral gate: takes the steady room hiss (each bin's quiet level) out of a recording."""
    size, hop = 1024, 256
    spec = signal.stft(x, RATE, nperseg=size, noverlap=size - hop)[2]
    level = signal.convolve2d(np.abs(spec), np.ones((3, 5)) / 15, "same", "symm")
    floor = np.quantile(level, 0.25, axis=1, keepdims=True)
    gain = np.clip((level / (floor + 1e-12) - 2.5) / 5, 0.02, 1)
    return signal.istft(spec * gain, RATE, nperseg=size, noverlap=size - hop)[1][: len(x)]


def ms(value):
    return int(value * RATE / 1000)


def envelope(x, window_ms):
    n = max(1, ms(window_ms))
    return np.sqrt(np.maximum(signal.oaconvolve(x * x, np.ones(n) / n, "same"), 0))


def fades(x, start_ms=0.3, end_ms=15.0):
    x = x.copy()
    a, b = min(len(x), ms(start_ms)), min(len(x), ms(end_ms))
    if a:
        x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def unit(x):
    """Scales so the loudest 10 ms has an RMS of 1, which makes layer gains comparable."""
    return x / (np.max(envelope(x, 10)) + 1e-12)


def pitch(x, speed):
    """Tape-style speed change: 0.8 is lower and longer."""
    return signal.resample_poly(x, 100, round(100 * speed)) if speed != 1 else x


def hits(name, low, gap_ms=60.0, level=0.15):
    """Start of every separate event in a file, on the high-passed signal."""
    env = envelope(band(load(name), low=low, order=4), 2)
    on = np.flatnonzero(env > env.max() * level)
    return on[np.flatnonzero(np.diff(on, prepend=-RATE) > ms(gap_ms))]


def grain(name, length, at=None, speed=1.0, low=None, high=None, decay=None, sharp=True):
    """Cuts one event out of a recording.

    at: seconds to start looking from (default: around the loudest point).
    sharp: start exactly on the attack. decay: extra exponential decay in ms,
    which hides room tone and any second hit.
    """
    x = load(name)
    if at is not None:
        x = x[int(at * RATE) :][: ms(length * speed + 250)]
    x = pitch(x, speed)
    if low or high:
        x = band(x, low, high)
    if sharp:
        env = envelope(x, 1)
        peak = int(np.argmax(env[: ms(250)] if at is not None else env))
        start = max(0, peak - ms(40))
        start += int(np.argmax(env[start : peak + 1] > 0.3 * env[peak]))
        x = x[max(0, start - ms(0.5)) :]
    x = x[: ms(length)]
    if decay:
        x = x * np.exp(-np.arange(len(x)) / ms(decay))
    return unit(fades(x))


def mix(length, *layers):
    """Sums (start ms, gain dB, signal) layers."""
    out = np.zeros(ms(length))
    for start, gain, x in layers:
        i = ms(start)
        x = x[: len(out) - i]
        out[i : i + len(x)] += x * 10 ** (gain / 20)
    return out


def thump(rng, centre, decay, spread=0.5):
    """Synthetic body weight: a noise knock through a few damped, unrelated low modes.

    Many short modes instead of one sine, so it reads as mass and not as a drum note.
    """
    t = np.arange(ms(decay * 6)) / RATE
    out = np.zeros(len(t))
    for ratio in (0.72, 1.0, 1.31, 1.73, 2.2):
        freq = centre * ratio * rng.uniform(1 - 0.08 * spread, 1 + 0.08 * spread)
        tau = decay / 1000 / ratio * rng.uniform(0.85, 1.15)
        out += np.sin(2 * np.pi * freq * t + rng.uniform(0, 0.6)) * np.exp(-t / tau) / ratio
    return unit(fades(out, 0.4, 20))


def click(rng, low, high, decay=1.5):
    """Synthetic contact edge, only a few ms long, so every impact starts instantly."""
    n = ms(decay * 5)
    return unit(fades(band(rng.standard_normal(n), low, high) * np.exp(-np.arange(n) / ms(decay)), 0.1, 2))


def moving_air(rng, shape, centre, width, tilt=3.0):
    """Synthetic air: noise whose pitch and level follow blade speed.

    shape is speed over time (0 to 1). Vortex noise rises in pitch with speed and
    in level with about speed cubed; centre is its pitch in Hz at full speed.
    """
    hop, size = 128, 1024
    freqs = np.fft.rfftfreq(size, 1 / RATE)
    noise = signal.stft(rng.standard_normal(len(shape) + size), RATE, nperseg=size, noverlap=size - hop)[2]
    frames = noise.shape[1]
    speed = np.interp(np.arange(frames) * hop, np.arange(len(shape)), shape)
    octaves = np.log2(np.maximum(freqs, 20)[:, None] / (centre * np.maximum(speed, 0.15)[None, :]))
    side = np.where(octaves < 0, width * 0.7, width)
    gain = np.exp(-0.5 * (octaves / side) ** 2) * speed[None, :] ** tilt
    return signal.istft(noise * gain, RATE, nperseg=size, noverlap=size - hop)[1][: len(shape)]


def swing_speed(length, peak, rise=2.2, fall=2.6):
    """Blade speed over one swing: slow start, top speed at `peak` ms, then follow-through."""
    t = np.arange(ms(length)) / RATE * 1000
    up = np.sin(np.pi / 2 * np.clip(t / peak, 0, 1)) ** rise
    down = np.cos(np.pi / 2 * np.clip((t - peak) / (length - peak), 0, 1)) ** fall
    return np.where(t < peak, up, down)


def finish(key, take, x):
    """Rounds off peaks until the take fits its loudness target, then writes it."""
    spec = MANIFEST[key]
    x = band(x, low=32.0)
    dry_peak = None
    for _ in range(60):
        x = x * 10 ** ((spec["lufs"] - momentary_lufs(x)) / 20)
        peak = np.max(np.abs(band(x, low=30.0)))  # as write_take will see it
        dry_peak = dry_peak or peak
        if peak < PEAK * 0.93:
            break
        knee = 0.45
        over = np.maximum(np.abs(x) - knee, 0)
        x = np.sign(x) * (np.minimum(np.abs(x), knee) + 0.33 * np.tanh(over / 0.33))
    row = write_take(key, take, x)
    row["clip_db"] = max(0.0, 20 * np.log10(dry_peak / PEAK))
    return row


# --- Whooshes -----------------------------------------------------------------

# The clips give an axe or shield swing only 50 to 70 ms from the start of its fast
# arc to the hit, so those peak early and the rest of the sound is follow-through.
# length ms, peak ms, pitch of the edge Hz, pitch of the head and haft Hz, swosh files, their speed
WHOOSH = {
    "skean": (180, 50, 1900, 900, (15, 16, 17, 12), 1.75),
    "targe": (225, 32, 620, 330, (7, 10, 18, 21), 0.95),
    "axe": (250, 32, 1050, 520, (15, 16, 17, 20), 1.15),
    "staff": (300, 45, 560, 300, (7, 10, 22, 18), 0.8),
}


def whoosh(weapon, take, rng):
    length, peak, edge, head, files, speed = WHOOSH[weapon]
    wobble = rng.uniform(0.93, 1.07)
    peak *= rng.uniform(0.95, 1.05)
    shape = swing_speed(length, peak, rng.uniform(1.8, 2.7), rng.uniform(2.1, 3.2))
    # Air tears off the edge in gusts, so the level is never a smooth swell. They
    # stay clear of the top-speed moment, which must keep its timing.
    away = 1 - np.exp(-(((np.arange(len(shape)) / ms(1) - peak) / 45) ** 2))
    gusts = band(rng.standard_normal(len(shape) + RATE), 8, 45)[RATE:]
    gusts = np.clip(1 + 0.35 * away * gusts / gusts.std(), 0.4, 1.7)
    air = moving_air(rng, shape, edge * wobble, 0.75, 3.2)
    mass = moving_air(rng, shape, head * wobble, 0.55, 2.4)
    # A real stick swing under the synthetic air, lined up on the same peak.
    real = pitch(load(SWOSH % files[take]), speed * wobble)
    real = band(real, low=140 * speed)
    offset = int(np.argmax(envelope(real, 12))) - ms(peak)
    real = np.pad(real, (max(0, -offset), ms(length)))[max(0, offset) :][: ms(length)]
    real = real * shape**2
    out = mix(length, (0, 0, unit(air * gusts)), (0, -5, unit(mass)), (0, -1, unit(real)))
    late = int(np.argmax(envelope(out, 20))) - ms(peak)
    return out[late:] if late > 0 else np.pad(out, (-late, 0))


# The basic blow (docs/animation/heavy-blow-timing.md): the strike takes 0.11 s and is at top
# speed as it lands, 70 ms after the marker. So the swell tops out some 20 ms before that and is
# nearly gone under the hit; what is left is the low air a long haft drags behind it.
# length ms, peak ms, rise, fall, pitch of the edge Hz, of the head and haft Hz, swosh file,
# level of the low air dB, and ms from the peak to a second, smaller gust (0 for none)
SPARTH_SWINGS = (
    (235, 51, 2.0, 5.5, 640, 250, 17, -3, 0),
    (300, 47, 1.5, 7.5, 520, 205, 20, -1, 88),
    (190, 54, 2.6, 3.6, 760, 280, 22, -5, 0),
    (265, 45, 1.9, 4.6, 560, 225, 16, -2, 62),
)


def whoosh_sparth(take, rng):
    """The two-handed axe: one short, deep heave of air that runs into the hit."""
    length, peak, rise, fall, edge, head, file, low_db, second = SPARTH_SWINGS[take]
    shape = swing_speed(length, peak, rise, fall)
    if second:
        t = np.arange(len(shape)) / ms(1) - peak - second
        shape = np.maximum(shape, 0.68 * np.exp(-((t / 20) ** 2)))
    air = moving_air(rng, shape, edge, 0.75, 2.6)
    mass = moving_air(rng, shape, head, 0.5, 2.0)
    push = moving_air(rng, shape, 130, 0.45, 1.6)
    bite = moving_air(rng, shape, edge * 4, 0.5, 4.5)
    real = band(pitch(load(SWOSH % file), 0.8), low=130)
    offset = int(np.argmax(envelope(real, 12))) - ms(peak)
    real = np.pad(real, (max(0, -offset), ms(length)))[max(0, offset) :][: ms(length)] * shape**1.5
    out = mix(length, (0, -1, unit(air)), (0, low_db, unit(mass)), (0, low_db - 3, unit(push)), (0, -2, unit(real)), (0, -13, unit(bite)))
    # Noise swells where it likes; the blow does not. Put the loudest moment on the peak.
    late = int(np.argmax(envelope(out, 12))) - ms(peak)
    out = out[late:] if late > 0 else np.pad(out, (-late, 0))
    return fades(out, 6, 40)


# --- Handling -------------------------------------------------------------------


def grip_sparth(take, rng):
    """The right fist slides down the ash haft as he takes the axe back: a dry leather rub and a
    knuckle's knock where it closes. The clip's fist is fastest 50 ms in and slow again at 100."""
    length, top, shut, squeeze, tone = ((150, 48, 104, "01", 620), (120, 42, 88, "06", 820), (185, 56, 118, "10", 520), (135, 38, 0, "14", 720))[take]
    slide = swing_speed(length, top, 1.1, 1.7)
    rub = moving_air(rng, slide, tone * 1.9, 0.6, 1.3)
    # Skin on wood sticks and slips, so the rub is grained.
    slips = band(rng.standard_normal(len(slide) + RATE), 60, 220)[RATE:]
    rub = rub * np.clip(1 + 0.6 * slips / slips.std(), 0.1, 2.4)
    leather = grain(APPAREL % f"quiver-leather-squeeze-{squeeze}", length, speed=0.9, low=300, high=4200, sharp=False)
    wood = moving_air(rng, slide, tone * 0.6, 0.3, 1.5)
    layers = [(0, 0, unit(rub)), (0, -3, unit(leather * slide[: len(leather)] ** 0.7)), (0, -6, unit(wood))]
    if shut:
        layers.append((shut, -5, grain(WOOD % pick(("wood_hit_05", "wood_hammer_02", "wood_hit_07"), take), 60, speed=0.9, low=180, high=2600, decay=10)))
    return fades(mix(length + 30, *layers), 4, 30)


# --- Impacts on the dead: iron or wood, wet flesh, bone -------------------------


def pick(items, take):
    return items[take % len(items)]


def splat(take, length, **shape):
    name, at = pick(SPLATS, take)
    return grain(name, length, at=at, **shape)


def impact_skean(take, rng):
    """A short blade punched in: bright skin slap, small wet body, one bone tick."""
    s = rng.uniform(0.95, 1.06)
    return mix(
        230,
        (0, 0, click(rng, 1500, 7000)),
        (0, -1, grain(TOWEL % pick((14, 28, 18, 21), take), 120, speed=1.25 * s, low=300, decay=28)),
        (0, -2, thump(rng, 165 * s, 17)),
        (2, -2, grain(PUNCH % pick((14, 13, 16, 12), take), 110, speed=1.45 * s, low=130, decay=30)),
        (9, -9, grain(WETBREAK % pick((3, 4, 7, 2), take), 70, speed=1.3 * s, low=700, decay=22)),
        (26, -11, splat(take, 180, speed=1.4 * s, low=350, high=5000, decay=60)),
    )


def impact_axe(take, rng):
    """One-handed bearded axe: a chop into meat, haft knock, rib crack."""
    s = rng.uniform(0.95, 1.05)
    return mix(
        380,
        (0, -1, click(rng, 900, 5500, 2)),
        (0, -1, grain(WOOD % pick(("wood_hammer_01", "wood_hit_08", "wood_close_02", "wood_hammer_02"), take), 130, speed=0.95 * s, decay=32)),
        (0, 0, grain(TOWEL % pick((12, 29, 25, 37), take), 200, speed=0.95 * s, low=150, decay=48)),
        (0, 0, thump(rng, 112 * s, 32)),
        (1, 0, grain(PUNCH % pick((23, 31, 30, 13), take), 220, speed=1.05 * s, low=90, decay=60)),
        (12, -6, grain(WETBREAK % pick((2, 7, 4, 1), take), 130, speed=0.95 * s, low=400, decay=45)),
        (40, -10, splat(take, 300, speed=1.0 * s, low=200, high=4500, decay=90)),
    )


# What leads in each take of the two-handed hit: length ms; ms and dB of the bone crack; dB of
# the armour; where the body's pitch falls to in Hz, how long it rings in ms and its dB; ms, dB
# and ring of the flesh tearing after it.
SPARTH_HITS = (
    dict(length=380, bone=(16, 0), iron=-5, body=(60, 72, 3), tear=(62, -10, 60)),
    dict(length=440, bone=(30, 2), iron=-13, body=(66, 52, 4), tear=(84, -7, 85)),
    dict(length=340, bone=(9, -4), iron=-1, body=(55, 92, 5), tear=(110, -16, 45)),
    dict(length=410, bone=(22, 1), iron=-8, body=(68, 64, 5), tear=(48, -5, 105)),
)


def drop(rng, top, bottom, decay):
    """Synthetic weight: a low knock whose pitch falls from top to bottom Hz as the mass stops.
    It swells in over 5 ms, so the edge that lands first is heard on its own."""
    t = np.arange(ms(decay * 5)) / RATE
    freq = bottom + (top - bottom) * np.exp(-t / 0.022)
    rough = band(rng.standard_normal(len(t) + RATE), bottom * 0.8, top)[RATE:]
    x = np.sin(2 * np.pi * np.cumsum(freq) / RATE) + 0.45 * rough / rough.std()
    return unit(fades(x * np.minimum(t / 0.005, 1) * np.exp(-t / (decay / 1000)), 0.3, 25))


def impact_sparth(take, rng):
    """The two-handed axe: one blow that is over at once. An edge, a deep body with its weight
    at 55 to 110 Hz and again at 120 to 300 for small speakers, bone and armour splitting."""
    s = rng.uniform(0.97, 1.04)
    hit = SPARTH_HITS[take]
    crack, crack_db = hit["bone"]
    low, rings, body_db = hit["body"]
    tear, tear_db, tear_decay = hit["tear"]
    return mix(
        hit["length"],
        (0, 4, click(rng, 1200, 7000, 1.8)),
        (0, 1, grain(WOOD % pick(("wood_hammer_01", "wood_hit_08", "wood_slam_04", "wood_hammer_02"), take), 70, speed=0.72 * s, low=250, decay=9)),
        (0, hit["iron"], grain(WOOD % pick(("metal_hit_03", "metal_hit_01", "metal_slam_01", "metal_hit_03"), take), 90, speed=0.55 * s, low=400, high=6000, decay=15)),
        (1, body_db, drop(rng, 118 * s, low * s, rings)),
        (1, 4.5, band(thump(rng, 172 * s, 56), 120, 320)),
        (0, -1, grain(TOWEL % pick((35, 39, 34, 38), take), 180, speed=0.7 * s, low=110, high=2500, decay=24)),
        (1, 1, grain(PUNCH % pick((35, 33, 22, 27), take), 260, speed=0.75 * s, low=55, high=450, decay=55)),
        (crack, crack_db, grain(DEEPBREAK % pick((8, 6, 9, 4), take), 120, speed=0.95 * s, low=900, decay=13)),
        (crack + 4, crack_db - 2, grain(CRUNCH % pick((4, 5, 4, 5), take), 120, speed=pick((1.0, 0.9, 1.1, 1.0), take), low=1200, high=8000, decay=20)),
        (tear, tear_db - 2, splat(take, 300, speed=0.72 * s, low=150, high=3500, decay=tear_decay)),
    )


def impact_targe(take, rng):
    """Shield bash: hollow board and dull iron boss into a body. No cut, little wet."""
    s = rng.uniform(0.95, 1.06)
    return mix(
        330,
        (0, 0, click(rng, 900, 4500, 2)),
        (0, 1, grain(WOOD % pick(("wood_close_01", "wood_hit_07", "wood_misc_04", "wood_hammer_02"), take), 200, speed=0.85 * s, decay=42)),
        (0, -1, grain(WOOD % pick(("wood_slam_01", "wood_slam_04", "wood_slam_02", "wood_slam_01"), take), 200, speed=0.9 * s, low=130, decay=45)),
        (1, -8, grain(WOOD % pick(("metal_hit_01", "metal_hit_03", "metal_slam_01", "metal_hit_01"), take), 90, speed=0.6 * s, high=3200, decay=22)),
        (0, 0, thump(rng, 118 * s, 30)),
        (2, -1, grain(PUNCH % pick((20, 28, 25, 7), take), 220, speed=1.1 * s, high=2500, decay=60)),
        (16, -11, grain(DEEPBREAK % pick((9, 3, 2, 7), take), 90, speed=1.1 * s, decay=35)),
    )


def impact_arrow(take, rng):
    """Arrow into a carcass: wooden thock, puncture, the shaft shivering to a stop."""
    s = rng.uniform(0.94, 1.07)
    shaft = grain(WOOD % pick(("wood_hit_07", "wood_hit_05", "wood_hammer_02", "wood_misc_06"), take), 150, speed=1.35 * s, decay=26)
    shiver = shaft * (1 + 0.7 * np.sin(2 * np.pi * 34 * s * np.arange(len(shaft)) / RATE))
    return mix(
        260,
        (0, 0, click(rng, 1200, 6000)),
        (0, 3, shiver),
        (0, -1, thump(rng, 190 * s, 15)),
        (1, -5, grain(TOWEL % pick((13, 25, 29, 32), take), 130, speed=1.0 * s, low=250, high=5000, decay=26)),
        (3, -4, grain(PUNCH % pick((12, 14, 16, 18), take), 120, speed=1.35 * s, low=120, decay=35)),
        (10, -11, grain(WETBREAK % pick((9, 3, 2, 7), take), 60, speed=1.4 * s, low=800, decay=18)),
        (30, -14, splat(take, 200, speed=1.3 * s, low=350, high=4500, decay=60)),
    )


# --- Bow ------------------------------------------------------------------------

DRAWS = (("English Longbow Draw.wav", 11.62, 1.0), ("English Longbow Draw.wav", 14.02, 0.95), ("English Longbow Draw.wav", 10.68, 1.0))
SHOTS = (
    ("English Longbow Shoot.wav", 0.10),
    ("Scythian Recurve Shoot.wav", 3.40),
    ("English Longbow Shoot.wav", 1.25),
    ("English Longbow Shoot.wav", 3.20),
)


def bow_draw(take, rng):
    """A real longbow being drawn, with yew and leather creaking harder as it bends."""
    name, at, speed = DRAWS[take]
    length = 680
    t = np.linspace(0, 1, ms(length))
    real = grain(f"{BOWS}/{name}", length, at=at, speed=speed, low=220)
    leather = grain(APPAREL % pick(("quiver-leather-squeeze-05", "quiver-leather-squeeze-13", "quiver-leather-squeeze-08"), take), 360, speed=0.8, low=250, high=5000, sharp=False)
    layers = [(0, 0, unit(real * (0.6 + 0.4 * t))), (150 + 40 * take, -5, leather)]
    # Single ticks of a creaking tree, closer together as the limbs load.
    ticks = hits(CREAK, 600, gap_ms=8, level=0.2)
    when = 60.0
    while when < length - 90:
        tick = ticks[rng.integers(len(ticks))] / RATE
        layers.append((when, -13 + 7 * when / length + rng.uniform(-2, 2), grain(CREAK, 40, at=tick, speed=rng.uniform(0.62, 0.8), low=300, decay=12)))
        when += (95 - 60 * when / length) * rng.uniform(0.7, 1.3)
    out = mix(length, *layers)
    return fades(out, 30, 110)


def bow_release(take, rng):
    """A real bow shot: string slap, limb thud, then the arrow's hiss leaving."""
    s = rng.uniform(0.96, 1.04)
    name, at = SHOTS[take]
    return mix(
        300,
        (0, 0, grain(f"{BOWS}/{name}", 130, at=at, speed=0.9 * s, low=120, decay=55)),
        (0, -3, click(rng, 700, 4500, 1.5)),
        (0, -3, thump(rng, 165 * s, 11)),
        (1, -4, grain(WOOD % pick(("wood_hit_05", "wood_hit_07", "wood_misc_07", "wood_hammer_02"), take), 110, speed=1.1 * s, decay=24)),
        (5, -10, grain(f"{BOWS}/Scythian Recurve Arrow Pass.wav", 240, at=pick((2.18, 0.53, 1.12, 2.18), take), speed=0.8 * s, low=900, high=7500, decay=70)),
    )


# --- Wand: dark fire, embers and ash ---------------------------------------------


def crackle(rng, length, count, start=0.0, bunch=2.0):
    """Ember pops cut one by one from a real fire, thinning out over time."""
    pops = hits(FIRE, 1500, gap_ms=12, level=0.12)
    layers = []
    for _ in range(count):
        at = pops[rng.integers(len(pops))] / RATE
        when = start + (length - start - 30) * rng.random() ** bunch
        fall = -12 * when / length
        layers.append((when, fall + rng.uniform(-8, 0), grain(FIRE, 26, at=at, speed=rng.uniform(0.7, 1.35), low=700, decay=rng.uniform(3, 9))))
    return mix(length, *layers)


def flame(rng, length, speed, attack, decay, low=90, high=2600):
    """Fire body: a recorded flare slowed down, with a turbulent flutter."""
    x = grain(FLARE, length, at=rng.uniform(0.3, 0.55), speed=speed, low=low, high=high, sharp=False)
    t = np.arange(len(x)) / RATE * 1000
    flutter = band(rng.standard_normal(len(x) + RATE), 9, 38)[RATE:]
    flutter = np.clip(1 + 0.5 * flutter / flutter.std(), 0.15, 2.5)
    return unit(fades(x * flutter * np.minimum(1, (t + 0.5) / attack) * np.exp(-np.maximum(0, t - attack) / decay)))


def cast_wand(take, rng):
    """Ember cracks off the wand tip, a low gasp of dark fire, embers falling."""
    s = rng.uniform(0.94, 1.06)
    return mix(
        470,
        (0, -2, grain(WOOD % pick(("wood_cracking_04", "wood_hit_04", "wood_cracking_02", "wood_misc_05"), take), 70, speed=0.75 * s, low=300, high=5500, decay=14)),
        (0, -2, click(rng, 500, 3500, 2)),
        (0, -1, thump(rng, 125 * s, 26)),
        (0, 0, flame(rng, 440, 0.5 * s, 28, 110)),
        (4, -5, flame(rng, 300, 0.95 * s, 18, 55, low=500, high=4500)),
        (15, -5, crackle(rng, 430, 16)),
    )


def impact_wand_bolt(take, rng):
    """The bolt bursts on a body: crack, low burst, scorched flesh, ember rain."""
    s = rng.uniform(0.95, 1.05)
    return mix(
        540,
        (0, 0, click(rng, 600, 4500, 2.5)),
        (0, -2, grain(WOOD % pick(("wood_hit_04", "wood_cracking_04", "wood_slam_01", "wood_slam_03"), take), 110, speed=0.7 * s, low=150, high=5000, decay=25)),
        (0, 0, thump(rng, 92 * s, 42)),
        (0, 0, grain(PUNCH % pick((24, 19, 37, 31), take), 260, speed=0.95 * s, low=65, high=3500, decay=75)),
        (0, 0, flame(rng, 500, 0.42 * s, 10, 110)),
        (3, -6, grain(TOWEL % pick((5, 6, 26, 39), take), 180, speed=0.85 * s, decay=50)),
        (20, -3, crackle(rng, 500, 24)),
    )


# --- Staff: the same dark fire with more wood and weight -------------------------


def staff_hum(take, rng):
    """The staff gathers fire: a low, rough hum in the wood that swells until the bolt leaves."""
    length = 480
    t = np.arange(ms(length)) / RATE
    base = rng.uniform(92, 104)
    # Partials of a wooden shaft, each beating with a near twin, rising a little.
    glide = base * (1 + 0.12 * t / t[-1])
    phase = 2 * np.pi * np.cumsum(glide) / RATE
    hum = np.zeros(len(t))
    for ratio, level in ((1, 1.0), (2.02, 0.6), (3.05, 0.38), (4.9, 0.16)):
        beat = rng.uniform(5, 9) * 2 * np.pi * t
        hum += level * (np.sin(ratio * phase + rng.uniform(0, 6)) + 0.6 * np.sin(ratio * phase + beat))
    swell = np.minimum(1, (t / 0.32 + 0.12) ** 1.4) * np.exp(-np.maximum(0, t - 0.33) / 0.05)
    air = grain(FLARE, length, at=0.3 + 0.08 * take, speed=0.4, low=150, high=2200, sharp=False)
    return fades(mix(length, (0, 0, unit(hum * swell)), (0, -5, unit(air * swell[: len(air)])), (120, -12, crackle(rng, 300, 8, bunch=0.6))), 12, 90)


def cast_staff(take, rng):
    """The bolt is launched: a deep woody knock, a heave of fire, embers trailing."""
    s = rng.uniform(0.94, 1.06)
    return mix(
        600,
        (0, -1, click(rng, 400, 3000, 2.5)),
        (0, -1, grain(WOOD % pick(("wood_slam_04", "wood_hit_08", "wood_slam_02", "wood_hit_09"), take), 160, speed=0.62 * s, low=120, high=4000, decay=36)),
        (0, 0, thump(rng, 84 * s, 44)),
        (0, 0, flame(rng, 560, 0.4 * s, 22, 130)),
        (6, -6, flame(rng, 380, 0.8 * s, 16, 70, low=450, high=4000)),
        (25, -6, crackle(rng, 540, 18)),
    )


def impact_staff_bolt(take, rng):
    """The bolt bursts: a body blow under a wide roll of fire that takes the ones beside it."""
    s = rng.uniform(0.95, 1.05)
    return mix(
        650,
        (0, 0, click(rng, 500, 4000, 3)),
        (0, -2, grain(WOOD % pick(("wood_slam_01", "wood_slam_03", "wood_cracking_04", "wood_hit_04"), take), 140, speed=0.58 * s, low=120, high=4500, decay=32)),
        (0, 1, thump(rng, 68 * s, 62)),
        (0, 0, grain(PUNCH % pick((33, 29, 35, 22), take), 340, speed=0.8 * s, low=58, high=3000, decay=95)),
        (0, 0, flame(rng, 620, 0.34 * s, 8, 150)),
        (18, -5, flame(rng, 420, 0.7 * s, 25, 90, low=400, high=3500)),
        (25, -4, crackle(rng, 600, 30)),
    )


# --- Dodges ---------------------------------------------------------------------

CLOTH_AT = (16.70, 19.20, 25.27, 18.52, 21.00)


def cloth(rng, take, length, attack, decay, speed=1.0, low=260):
    """A real cloth sweep, high-passed to remove the recording's rumble."""
    x = grain(CLOTH, length, at=CLOTH_AT[take % len(CLOTH_AT)], speed=speed, low=low, high=4500, sharp=False)
    x = band(x, low=low, order=4)
    t = np.arange(len(x)) / RATE * 1000
    return unit(fades(x * np.minimum(1, (t + 1) / attack) * np.exp(-np.maximum(0, t - attack) / decay), 0.3, 80))


def wing_air(length, peak, speed):
    """Air pushed by something big: a real wing beat, starting close to its peak."""
    x = band(pitch(load(WINGS)[: int(0.45 * RATE)], speed), low=70)
    top = int(np.argmax(envelope(x, 15)))
    x = x[max(0, top - ms(peak)) :][: ms(length)]
    return unit(fades(x, 6, 120))


def dodge_leap_push(take, rng):
    """Warrior shoves off: boot drives and grinds, big body of air, heavy cloth."""
    s = rng.uniform(0.94, 1.06)
    return mix(
        360,
        (0, -3, click(rng, 400, 2500, 2.5)),
        (0, 1, grain(APPAREL % pick(("boots-leather-jump-01", "boots-leather-jump-03", "boots-leather-step-02"), take), 200, speed=0.78 * s, decay=55)),
        (0, 0, thump(rng, 82 * s, 34)),
        (6, -9, grain(LEAVES % pick((9, 15, 17), take), 120, speed=0.45, low=500, high=4000, decay=40)),
        (0, -2, wing_air(330, 60, 0.85 * s)),
        (10, -4, cloth(rng, take, 260, 45, 70, 0.85)),
    )


def dodge_leap_land(take, rng):
    """Warrior comes down: two boots a moment apart, deep ground thud, gear settling."""
    s = rng.uniform(0.95, 1.05)
    second = rng.uniform(26, 38)
    return mix(
        560,
        (0, -1, click(rng, 400, 3000, 3)),
        (0, 1, grain(APPAREL % pick(("boots-leather-step-01", "boots-leather-step-04", "boots-leather-step-03"), take), 240, speed=0.66 * s, decay=60)),
        (0, 0, thump(rng, 74 * s, 46)),
        (0, 0, grain(PUNCH % pick((35, 33, 29), take), 380, speed=0.72 * s, low=65, high=1800, decay=100)),
        (second, -5, grain(APPAREL % pick(("boots-leather-step-04", "boots-leather-step-02", "boots-leather-step-01"), take), 200, speed=0.74 * s, decay=50)),
        (4, -10, grain(LEAVES % pick((15, 17, 9), take), 220, speed=0.4, low=400, high=3500, decay=75)),
        (30, -10, cloth(rng, take + 2, 300, 40, 90, 0.8)),
        (95, -13, grain(APPAREL % pick(("seax-sheathe-02", "seax-sheathe-05", "seax-unsheathe-02"), take), 180, speed=0.8 * s, low=150, decay=50)),
    )


def dodge_dash_rush(take, rng):
    """Ranger darts low: a light toe push, then cloth and air past the ear."""
    s = rng.uniform(0.94, 1.07)
    shape = swing_speed(300, 48, rise=0.8, fall=2.4)
    return mix(
        310,
        (0, -3, grain(APPAREL % pick(("boots-leather-step-03", "boots-leather-step-02", "boots-leather-step-01"), take), 90, speed=1.25 * s, low=120, decay=22)),
        (0, -8, click(rng, 500, 3000, 2)),
        (0, -1, wing_air(260, 40, 1.45 * s)),
        (0, 0, cloth(rng, take, 260, 30, 65, 1.05 * s)),
        (0, -4, unit(moving_air(rng, shape, 800 * s, 0.7, 2.0))),
    )


def dodge_dash_settle(take, rng):
    """Ranger catches the ground: soft step, cloth swinging back."""
    s = rng.uniform(0.94, 1.07)
    return mix(
        260,
        (0, 0, grain(APPAREL % pick(("boots-leather-step-02", "boots-leather-step-01", "boots-leather-step-03"), take), 130, speed=1.05 * s, low=90, decay=32)),
        (0, -9, click(rng, 400, 2500, 2)),
        (4, -9, grain(LEAVES % pick((17, 9, 15), take), 90, speed=0.55, low=600, high=4500, decay=25)),
        (12, -8, cloth(rng, take + 1, 220, 35, 50, 0.95 * s)),
    )


def dodge_blink_out(take, rng):
    """Mage burns away: one hard ember crack, dark fire gulping air, ash left hanging."""
    s = rng.uniform(0.94, 1.06)
    return mix(
        420,
        (0, 0, grain(WOOD % pick(("wood_cracking_04", "wood_misc_05", "wood_hit_04"), take), 80, speed=0.62 * s, low=250, high=5000, decay=18)),
        (0, -2, click(rng, 600, 4000, 2)),
        (0, 0, thump(rng, 105 * s, 28)),
        (0, 0, flame(rng, 380, 0.45 * s, 40, 85)),
        (30, -7, grain(LEAVES % pick((14, 16, 18), take), 330, speed=0.5, low=500, high=4500, decay=70)),
        (10, -4, crackle(rng, 380, 14)),
    )


def dodge_blink_in(take, rng):
    """Mage reforms: a low burst of dark fire, boots taking weight, cinders pattering."""
    s = rng.uniform(0.94, 1.06)
    return mix(
        460,
        (0, -2, click(rng, 400, 3000, 2.5)),
        (0, 0, thump(rng, 88 * s, 40)),
        (0, 0, flame(rng, 420, 0.36 * s, 8, 105, high=2000)),
        (0, -4, grain(APPAREL % pick(("boots-leather-step-01", "boots-leather-step-04", "boots-leather-step-02"), take), 160, speed=0.85 * s, decay=40)),
        (45, -8, grain(LEAVES % pick((18, 13, 15), take), 350, speed=0.45, low=500, high=4000, decay=80)),
        (20, -5, crackle(rng, 430, 18, bunch=1.4)),
    )


BUILDERS = {f"whoosh_{w}": (lambda take, rng, w=w: whoosh(w, take, rng)) for w in WHOOSH}
BUILDERS |= {
    f.__name__: f
    for f in (
        impact_skean,
        impact_axe,
        whoosh_sparth,
        grip_sparth,
        impact_sparth,
        impact_targe,
        impact_arrow,
        bow_draw,
        bow_release,
        cast_wand,
        impact_wand_bolt,
        staff_hum,
        cast_staff,
        impact_staff_bolt,
        dodge_leap_push,
        dodge_leap_land,
        dodge_dash_rush,
        dodge_dash_settle,
        dodge_blink_out,
        dodge_blink_in,
    )
}


def build(key, make):
    """Makes and writes every take of one key, and prints their numbers."""
    for take in range(MANIFEST[key]["variants"]):
        rng = np.random.default_rng([ord(c) for c in key] + [take])
        row = finish(key, take + 1, make(take, rng))
        print("{key:18s} {take} {lufs:6.1f} LUFS {peak_dbfs:5.1f} dBFS {seconds:.2f} s, peaks rounded {clip_db:.1f} dB".format(**row))


def main():
    global source_dir
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source-dir", type=pathlib.Path, required=True, help="folder that holds, or will hold, the downloads")
    parser.add_argument("--fetch", action="store_true", help="download and unpack the sources first")
    parser.add_argument("--only", nargs="*", choices=sorted(BUILDERS), help="build only these keys")
    args = parser.parse_args()
    source_dir = args.source_dir.resolve()
    if args.fetch:
        fetch()
    for key in args.only or BUILDERS:
        build(key, BUILDERS[key])


if __name__ == "__main__":
    main()
