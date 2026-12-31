"""Builds the voices of hero and heroine: efforts and pain, never a word (M, 2026-12-18).

    python tools/audio/build_hero_voice.py SOURCE_DIR --fetch   # download, convert, build
    python tools/audio/build_hero_voice.py SOURCE_DIR           # build again from SOURCE_DIR

Needs numpy, scipy, curl and ffmpeg. Writes assets/audio/combat/hero_<man|woman>_<what>_<n>.wav
through combat_dsp.write_take. Same sources in, same files out.
Every source is CC0, checked on its opengameart.org page (his on 2026-12-26, hers
on 2026-12-30); the files are only decoded by ffmpeg, never run, and stay out of
the repository.

One man's throat for everything: every take is the third of the pack's four
singers, recorded close on one microphone, so the hero never changes person
between two grunts. He is slowed by 14 to 20 %, which makes the chest bigger and
the voice older, and his mid-range honk is turned down.

Hers comes from two women, because no CC0 singer has both the short efforts and the
long pains. All pain is one of them, every effort the other. The second is slowed by
6 % more, where her throat's resonances sit on the first one's (spectra match 0.75,
as close as two cries of the first woman match each other, 0.78).

  strike   a closed-mouth heave as the axe goes up; over before the blow lands
  dodge    air pushed out hard with the jump
  flinch   a short bark, at its loudest within a tenth of a second of the hit
  stagger  the same man hit harder: longer, rougher, sinking at the end
  death    a cry that loses its breath and drops as the body goes down
"""

import argparse
import pathlib

import build_foley as foley
import build_hero_breath as breathing
import numpy as np
from build_foley import cut, envelope, soften, tilt
from combat_dsp import MANIFEST, RATE, band, write_take
from scipy import signal

GRUNTS = [f"3grunt{n}" for n in range(1, 7)]
YELLS = [f"3yell{n}" for n in (2, 5, 7, 8, 10, 11, 12, 15, 16)]
# name: (author, page, download, files used), as in build_foley.
SOURCES = {
    **breathing.SOURCES,
    "man": ("HaelDB", "male-gruntyelling-sounds", "yelling%20sounds.zip", [f"{name}.wav" for name in GRUNTS + YELLS]),
    "groan": ("Nocturnal_Vanguard (AuraVoice)", "female-hurt-grunts-groans", "female_hurt_grunts_groans_1.ogg", None),
    "yell": ("Nocturnal_Vanguard (AuraVoice)", "female-exasperated-yell", "female_exasperated_yell.ogg", None),
    "effort": (
        "cicifyre",
        "female-rpg-voice-starter-pack",
        "RPG%20Voice%20Starter%20Pack.zip",
        [f"Type 3/{what}{n}.wav" for what in ("attack", "jump") for n in (1, 2, 3)],
    ),
}
# Per key, one row a take: recording, speed, then the seconds after which it
# fades and how fast, and how far the pitch sinks by the end (share of itself).
TAKES = {
    "hero_man_strike": [("man_3grunt6", 0.84, 0.24, 0.07, 0.0), ("man_3grunt4", 0.80, 0.22, 0.05, 0.0), ("man_3grunt5", 0.82, 0.27, 0.05, 0.06)],
    "hero_man_dodge": [("man_3grunt3", 0.84, 0.26, 0.06, 0.0), ("man_3grunt1", 0.80, 0.28, 0.06, 0.0), ("man_3grunt2", 0.80, 0.24, 0.06, 0.0)],
    "hero_man_flinch": [
        ("man_3yell8", 0.80, 0.20, 0.07, 0.05),
        ("man_3yell12", 0.84, 0.24, 0.07, 0.05),
        ("man_3yell5", 0.82, 0.22, 0.07, 0.08),
    ],
    "hero_man_stagger": [("man_3yell7", 0.82, 0.50, 0.12, 0.10), ("man_3yell15", 0.82, 0.42, 0.12, 0.12), ("man_3yell11", 0.84, 0.46, 0.12, 0.10)],
    "hero_man_death": [("man_3yell10", 0.82, 0.50, 0.17, 0.22), ("man_3yell2", 0.80, 0.56, 0.15, 0.22), ("man_3yell16", 0.84, 0.52, 0.17, 0.24)],
    "hero_woman_strike": [("effort_attack1", 0.85, 0.20, 0.05, 0.0), ("effort_attack2", 0.85, 0.24, 0.05, 0.0), ("effort_attack3", 0.83, 0.26, 0.05, 0.05)],
    "hero_woman_dodge": [("effort_jump1", 0.85, 0.24, 0.05, 0.0), ("effort_jump2", 0.83, 0.24, 0.05, 0.0), ("effort_jump3", 0.85, 0.28, 0.05, 0.0)],
    "hero_woman_flinch": [("groan:3", 0.90, 0.24, 0.07, 0.05), ("groan:4", 0.90, 0.17, 0.05, 0.05), ("yell:2", 0.90, 0.24, 0.07, 0.08)],
    "hero_woman_stagger": [("groan:2", 0.90, 0.50, 0.12, 0.10), ("groan:5", 0.90, 0.46, 0.12, 0.12), ("groan:7", 0.90, 0.62, 0.12, 0.10)],
    "hero_woman_death": [("groan:1", 0.88, 0.52, 0.17, 0.22), ("groan:6", 0.90, 0.56, 0.15, 0.22), ("groan:8", 0.88, 0.56, 0.17, 0.24)],
}
# Seconds into a recording where the wanted part begins, when it is not the start.
SPANS = {"man_3grunt2": (0.60, 1.0), "man_3grunt6": (0.58, 1.5), "man_3yell2": (0.70, 1.5)}
# Her recordings are montages: "groan:3" is the third cry in groan.wav.
SPANS |= {"groan:1": (0.44, 1.11), "groan:2": (2.10, 2.69), "groan:3": (3.72, 4.10), "groan:4": (4.95, 5.50)}
SPANS |= {"groan:5": (5.55, 6.20), "groan:6": (7.34, 8.08), "groan:7": (9.39, 10.27), "groan:8": (11.69, 12.53)}
SPANS |= {"yell:2": (0.66, 1.05)}
# dB taken off above 1.5 kHz where he is breathier than in his other grunts, and where
# her efforts were recorded closer and hissier than her pain.
DARKER = {"man_3grunt2": -6.0, "effort_attack1": -9.0, "effort_attack2": -8.0, "effort_attack3": -7.0}
DARKER |= {"effort_jump1": -10.0, "effort_jump3": -5.0}
# How a take answers its moment: dB under the top at which it is cut in, and the
# dB per second it loses from there. Pain is at its worst when the hit lands, so
# the slow swell a singer starts on is cut away; an effort may swell.
ATTACK = {"strike": (22.0, 0.0), "dodge": (18.0, 0.0), "flinch": (7.0, 36.0), "stagger": (8.0, 14.0), "death": (8.0, 9.0)}
ONSET = 0.012
# Honk in Hz, and the share of body added. Her keynote lies under 350 Hz: more would boom.
CHEST = {"man": (1100, 0.5), "woman": (1250, 0.1)}
# Most a take's peaks may stand over its loudest 100 ms.
CREST = 3.0


# A cry that needs more air at its end: where the breath starts (share of the cry),
# how long it lasts in seconds, and its level under the cry's top in dB.
SIGH = {"hero_woman_death": (0.42, 0.85, -15.0)}


def sink(x, share, over):
    """Lets the pitch fall by `share` within `over` seconds, slowly at first: breath running out."""
    speed = 1.0 - share * np.minimum(np.arange(len(x)) / (over * RATE), 1.0) ** 1.5
    place = np.cumsum(speed) - speed[0]
    return np.interp(place, np.arange(len(x)), x)


def chest(x, honk, body):
    """Less honk around `honk` Hz, more body under 350 Hz, no hiss of the microphone."""
    x = band(x, 75, 7500)
    b, a = signal.iirpeak(honk, 1.2, fs=RATE)
    low = band(x, None, 350)
    return x - 0.35 * signal.lfilter(b, a, x) + body * low


def sigh(x, key, n):
    """Lets the last air out under the end of a cry, for a singer whose cries stop short."""
    after, seconds, db = SIGH[key]
    air = breathing.out_breath(np.random.default_rng([9, n]), breathing.VOICES["woman"][0])
    air = signal.resample_poly(air, int(100 * seconds), int(100 * len(air) / RATE))
    start = int(after * len(x))
    out = np.pad(x, (0, max(0, start + len(air) - len(x))))
    out[start : start + len(air)] += air / envelope(air, 30.0).max() * 10 ** (db / 20)
    return out


def make(voice, what, recording, speed, hold, tau, falling):
    sharp, fall = ATTACK[what]
    name = recording.split(":")[0]
    x = cut(name, SPANS.get(recording), sharp)
    x = signal.resample_poly(x, 200, int(round(200 * speed)))
    x = x[: int((hold + 6 * tau) * RATE)]
    x = chest(sink(x, falling, hold + 2 * tau), *CHEST[voice])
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
            x = make(*key.split("_")[1:], *take)
            if key in SIGH:
                x = sigh(x, key, n)
            row = write_take(key, n + 1, x)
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
