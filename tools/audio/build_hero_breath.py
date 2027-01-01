"""One breath out, for a cry that ends in air (build_hero_voice).

The hero's own breathing was taken out of the game (M, 2027-01-01); its takes and how
they were built are in the history of this file. Her death cry still ends in a breath.

A breath is hiss shaped by a throat. The recording (CC0, checked on its opengameart.org
page on 2026-12-28) is a tired man, but it hums and holds only a few breaths, so it gives
the shape and not the sound: how loud each part of the spectrum is, moment by moment, with
the room's hum taken away. Fresh noise is then sent through that shape.
"""

import build_foley as foley
import numpy as np
from build_foley import envelope, soften
from combat_dsp import RATE, band, read_wav
from scipy import ndimage, signal

SOURCES = {"tired": ("mikeask", "breathing-tired", "breathing%20tired.wav", None)}
# Seconds of the recording: three out-breaths and an empty room.
OUT_SPANS = [(0.13, 0.60), (1.28, 1.72), (2.44, 2.95)]
ROOM_SPANS = [(0.0, 0.12), (1.05, 1.27), (2.22, 2.40)]
# Mains and fan tones that are not him, in Hz: bridged over from both sides.
HUM = (740.0, 1220.0)
FFT, HOP = 1024, 256
FREQ = np.fft.rfftfreq(FFT, 1 / RATE)

# Per kind: seconds long, where its fullest moment lies (share), low and high edge
# in Hz, throat size (above 1 = smaller), and dB of tilt above 1.5 kHz.
SHAPES = {
    "breath_out": (0.86, 0.32, 160, 6000, 0.90, -3.0),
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
