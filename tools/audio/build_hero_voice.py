"""Builds the hero's voice: efforts and pain, never a word (M, 2026-12-18).

    python tools/audio/build_hero_voice.py SOURCE_DIR --fetch   # download, convert, build
    python tools/audio/build_hero_voice.py SOURCE_DIR           # build again from SOURCE_DIR

Needs numpy, scipy, curl and ffmpeg. Writes assets/audio/combat/hero_man_<what>_<n>.wav
through combat_dsp.write_take. Same sources in, same files out.
The source is CC0, checked on its opengameart.org page on 2026-12-26; the files
are only decoded by ffmpeg, never run, and stay out of the repository.

One man's throat for everything: every take is the third of the pack's four
singers, recorded close on one microphone, so the hero never changes person
between two grunts. He is slowed by 14 to 20 %, which makes the chest bigger and
the voice older, and his mid-range honk is turned down.

  strike   a closed-mouth heave as the axe goes up; over before the blow lands
  dodge    air pushed out hard with the jump
  flinch   a short bark, at its loudest within a tenth of a second of the hit
  stagger  the same man hit harder: longer, rougher, sinking at the end
  death    a cry that loses its breath and drops as the body goes down
"""

import argparse
import pathlib

import build_foley as foley
import numpy as np
from build_foley import cut, envelope, soften, tilt
from combat_dsp import MANIFEST, RATE, band, write_take
from scipy import signal

GRUNTS = [f"3grunt{n}" for n in range(1, 7)]
YELLS = [f"3yell{n}" for n in (2, 5, 7, 8, 10, 11, 12, 15, 16)]
# name: (author, page, download, files used), as in build_foley.
SOURCES = {
    "man": ("HaelDB", "male-gruntyelling-sounds", "yelling%20sounds.zip", [f"{name}.wav" for name in GRUNTS + YELLS]),
}
# Per key, one row a take: recording, speed, then the seconds after which it
# fades and how fast, and how far the pitch sinks by the end (share of itself).
TAKES = {
    "hero_man_strike": [("3grunt6", 0.84, 0.24, 0.07, 0.0), ("3grunt4", 0.80, 0.22, 0.05, 0.0), ("3grunt5", 0.82, 0.27, 0.05, 0.06)],
    "hero_man_dodge": [("3grunt3", 0.84, 0.26, 0.06, 0.0), ("3grunt1", 0.80, 0.28, 0.06, 0.0), ("3grunt2", 0.80, 0.24, 0.06, 0.0)],
    "hero_man_flinch": [
        ("3yell8", 0.80, 0.20, 0.07, 0.05),
        ("3yell12", 0.84, 0.24, 0.07, 0.05),
        ("3yell5", 0.82, 0.22, 0.07, 0.08),
    ],
    "hero_man_stagger": [("3yell7", 0.82, 0.50, 0.12, 0.10), ("3yell15", 0.82, 0.42, 0.12, 0.12), ("3yell11", 0.84, 0.46, 0.12, 0.10)],
    "hero_man_death": [("3yell10", 0.82, 0.50, 0.17, 0.22), ("3yell2", 0.80, 0.56, 0.15, 0.22), ("3yell16", 0.84, 0.52, 0.17, 0.24)],
}
# Seconds into a recording where the wanted part begins, when it is not the start.
SPANS = {"3grunt2": (0.60, 1.0), "3grunt6": (0.58, 1.5), "3yell2": (0.70, 1.5)}
# dB taken off above 1.5 kHz where he is breathier than in his other grunts.
DARKER = {"3grunt2": -6.0}
# How a take answers its moment: dB under the top at which it is cut in, and the
# dB per second it loses from there. Pain is at its worst when the hit lands, so
# the slow swell a singer starts on is cut away; an effort may swell.
ATTACK = {"strike": (22.0, 0.0), "dodge": (18.0, 0.0), "flinch": (7.0, 36.0), "stagger": (8.0, 14.0), "death": (8.0, 9.0)}
ONSET = 0.012
# Most a take's peaks may stand over its loudest 100 ms.
CREST = 3.0


def sink(x, share, over):
    """Lets the pitch fall by `share` within `over` seconds, slowly at first: breath running out."""
    speed = 1.0 - share * np.minimum(np.arange(len(x)) / (over * RATE), 1.0) ** 1.5
    place = np.cumsum(speed) - speed[0]
    return np.interp(place, np.arange(len(x)), x)


def chest(x):
    """Less honk around 1.1 kHz, more body under 350 Hz, no hiss of the microphone."""
    x = band(x, 75, 7500)
    b, a = signal.iirpeak(1100, 1.2, fs=RATE)
    low = band(x, None, 350)
    return x - 0.35 * signal.lfilter(b, a, x) + 0.5 * low


def make(what, recording, speed, hold, tau, falling):
    sharp, fall = ATTACK[what]
    x = cut(f"man_{recording}", SPANS.get(recording), sharp)
    x = signal.resample_poly(x, 200, int(round(200 * speed)))
    x = x[: int((hold + 6 * tau) * RATE)]
    x = chest(sink(x, falling, hold + 2 * tau))
    x = tilt(x, DARKER.get(recording, 0.0))
    t = np.arange(len(x)) / RATE
    x = x * np.exp(-np.maximum(t - hold, 0.0) / tau) * 10 ** (-fall * t / 20)
    rise = int(ONSET * RATE)  # a voice opens, it never switches on
    x[:rise] *= np.sin(np.linspace(0, np.pi / 2, rise)) ** 2
    return soften(x / envelope(x, 30.0).max(), CREST)


def build():
    for key, takes in TAKES.items():
        assert len(takes) == MANIFEST[key]["variants"], key
        for n, take in enumerate(takes):
            row = write_take(key, n + 1, make(key.split("_")[-1], *take))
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
