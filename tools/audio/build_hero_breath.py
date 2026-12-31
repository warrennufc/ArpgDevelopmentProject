"""Builds the breath of hero and heroine: in and out, through the mouth when spent, the nose when calmer.

    python tools/audio/build_hero_breath.py SOURCE_DIR --fetch   # download, convert, build
    python tools/audio/build_hero_breath.py SOURCE_DIR           # build again from SOURCE_DIR

Needs numpy, scipy, curl and ffmpeg. Writes assets/audio/combat/hero_<man|woman>_breath_*_<n>.wav
through combat_dsp.write_take. Same sources in, same files out (fixed seeds).
The source is CC0, checked on its opengameart.org page on 2026-12-28; it is only
decoded by ffmpeg, never run, and stays out of the repository.

A breath is hiss shaped by a throat. The recording is a tired man, but it hums and
holds only a few breaths, so it gives the shape and not the sound: how loud each
part of the spectrum is, moment by moment, with the room's hum taken away. Fresh
noise is then sent through that shape, stretched to the length wanted. So every
take is a new breath of the same man, with no hiss or hum of the room.

Hers has the same shape in a smaller body: a woman's throat is about a sixth shorter,
so every resonance and edge lies that much higher, and there is less chest under it.

  breath_out        "hah": open throat, chest under it, fullest a third of the way in
  breath_in         thinner and brighter, pulled in, gone before the out-breath
  breath_nose_out   a soft dull stream down the nose
  breath_nose_in    the same nose, higher and shorter
"""

import argparse
import pathlib

import build_foley as foley
import numpy as np
from build_foley import envelope, soften
from combat_dsp import MANIFEST, RATE, band, read_wav, write_take
from scipy import ndimage, signal

SOURCES = {"tired": ("mikeask", "breathing-tired", "breathing%20tired.wav", None)}
# Seconds of the recording: three out-breaths, the in-breaths after two of them, and an empty room.
OUT_SPANS = [(0.13, 0.60), (1.28, 1.72), (2.44, 2.95)]
IN_SPANS = [(0.62, 1.02), (1.83, 2.20)]
ROOM_SPANS = [(0.0, 0.12), (1.05, 1.27), (2.22, 2.40)]
# Mains and fan tones that are not him, in Hz: bridged over from both sides.
HUM = (740.0, 1220.0)
FFT, HOP = 1024, 256
FREQ = np.fft.rfftfreq(FFT, 1 / RATE)

# Per kind: seconds long, where its fullest moment lies (share), low and high edge
# in Hz, throat size (above 1 = smaller), and dB of tilt above 1.5 kHz.
SHAPES = {
    "breath_out": (0.86, 0.32, 160, 6000, 0.90, -3.0),
    "breath_in": (0.74, 0.55, 420, 7000, 1.06, 1.0),
    "breath_nose_out": (0.95, 0.34, 260, 3600, 0.82, -5.0),
    "breath_nose_in": (0.80, 0.58, 700, 5000, 1.12, -2.0),
}
# Throat size on top of SHAPES (above 1 = smaller), and what a take's seed adds to its numbers.
VOICES = {"man": (1.0, []), "woman": (1.17, [1])}
CREST = 3.4


def spectrum(x):
    _, _, spec = signal.stft(x, RATE, nperseg=FFT, noverlap=FFT - HOP)
    return np.abs(spec)


def throat(x, span, room):
    """The breath's smooth spectrum over time in dB, room taken away, one row a frequency."""
    power = spectrum(x[int(span[0] * RATE) : int(span[1] * RATE)]) ** 2
    power = np.maximum(power - 1.5 * room[:, None], 0.0)
    hum = (FREQ > HUM[0]) & (FREQ < HUM[1])
    for frame in power.T:
        frame[hum] = np.interp(FREQ[hum], FREQ[~hum], frame[~hum])
    # Wide enough to keep the throat's resonances and lose the single hisses.
    smooth = ndimage.gaussian_filter(power, (3.0, 4.0), mode="nearest")
    return 10 * np.log10(smooth + smooth.max() * 1e-5)


def swell(count, top):
    """How a breath flows: up to its fullest at share `top`, then let go."""
    t = np.linspace(0.0, 1.0, count)
    return np.sin(np.pi * t ** (np.log(0.5) / np.log(top))) ** 1.4


def flutter(count, rng):
    """Air never flows evenly: slow uneven bumps of about 2 dB, some 14 a second."""
    knots = np.arange(0, count + RATE / 14, RATE / 14)
    return 10 ** (np.interp(np.arange(count), knots, rng.normal(0.0, 2.0, len(knots))) / 20)


def breath(kind, shape, rng, throat_size=1.0):
    seconds, top, low, high, size, bright = SHAPES[kind]
    size, low, high = size * throat_size, low * throat_size, high * throat_size
    count = int(seconds * rng.uniform(0.9, 1.08) * RATE)
    noise = signal.stft(rng.standard_normal(count), RATE, nperseg=FFT, noverlap=FFT - HOP)[2]
    # Stretch the recorded shape over the take, and its resonances to the throat's size.
    size *= rng.uniform(0.95, 1.05)
    rows = np.minimum(np.arange(len(FREQ)) / size, len(FREQ) - 1)
    columns = np.linspace(0, shape.shape[1] - 1, noise.shape[1])
    level = ndimage.map_coordinates(shape, np.meshgrid(rows, columns, indexing="ij"), order=1, mode="nearest")
    level -= level.max(axis=0)  # the flow below decides how loud each moment is
    x = signal.istft(noise * 10 ** (level / 20), RATE, nperseg=FFT, noverlap=FFT - HOP)[1][:count]
    x = band(x, low, high)
    x += band(x, low=1500, order=1) * (10 ** ((bright + rng.uniform(-1.0, 1.0)) / 20) - 1)
    x *= swell(len(x), top * rng.uniform(0.9, 1.1)) * flutter(len(x), rng)
    return soften(x / envelope(x, 30.0).max(), CREST)


def recorded(spans):
    """The throat shapes of these moments of the recording."""
    x = band(read_wav(foley.source_dir / "tired.wav"), low=60.0)
    room = np.mean([np.mean(spectrum(x[int(a * RATE) : int(b * RATE)]) ** 2, axis=1) for a, b in ROOM_SPANS], axis=0)
    return [throat(x, span, room) for span in spans]


def out_breath(rng, throat_size):
    """One more breath out, for a cry that ends in air (build_hero_voice)."""
    return breath("breath_out", recorded(OUT_SPANS)[0], rng, throat_size)


def build():
    outs, ins = recorded(OUT_SPANS), recorded(IN_SPANS)
    for voice, (throat_size, seed) in VOICES.items():
        for number, kind in enumerate(SHAPES):
            key = f"hero_{voice}_{kind}"
            shapes = ins if kind.endswith("in") else outs
            for n in range(MANIFEST[key]["variants"]):
                rng = np.random.default_rng([number, n, *seed])
                row = write_take(key, n + 1, breath(kind, shapes[n % len(shapes)], rng, throat_size))
                print("{key}_{take}  {lufs:.1f} LUFS  {peak_dbfs:.1f} dBFS  {seconds:.2f} s".format(**row))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source_dir", type=pathlib.Path, help="folder outside the repository for the CC0 download")
    parser.add_argument("--fetch", action="store_true", help="download and decode the source first")
    options = parser.parse_args()
    foley.source_dir = options.source_dir
    if options.fetch:
        foley.fetch(options.source_dir, SOURCES)
    build()
