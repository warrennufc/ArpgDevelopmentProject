"""Synthesise Emberfall's placeholder combat sounds (original, no samples).

python3 tools/audio/synth_sfx.py assets/audio/sfx

Every sound is built from the three-layer recipe in the combat-feel doc:
a short transient (the contact frame), a body (weight and material) and a
tail (damage type). Each event gets 3 variants so Godot's
AudioStreamRandomizer never plays the same file twice in a row. Placeholders
for Alpha only: a sound designer replaces them once combat feel is locked.

Every take is levelled to its row in data/audio/skill_sfx.json, not to its peak:
levelled by peak, a swing came out 5 dB louder than the hit it leads to (#405).
Needs numpy and scipy.
"""
import json
import os
import sys
import wave
import zlib

import numpy as np
from combat_dsp import PEAK, ROOT, momentary_lufs

SR = 44100
LEVELS = json.loads((ROOT / "data" / "audio" / "skill_sfx.json").read_text())["sounds"]
KNEE = 0.5  # samples above this are bent, so a short hit can be loud without clipping
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"


# ---------------------------------------------------------------- primitives
def t(dur):
    return np.arange(int(SR * dur)) / SR


def env(dur, attack=0.002, decay=0.2, curve=4.0):
    x = t(dur)
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.maximum(x - attack, 0) * curve / max(decay, 1e-4))
    return a * d


def noise(dur, rng):
    return rng.uniform(-1, 1, int(SR * dur))


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be a scalar or a per-sample array (Hz)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1 - np.exp(-2 * np.pi * c / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
    return lowpass(highpass(x, lo), hi)


def sweep(dur, f0, f1, shape="exp"):
    x = t(dur)
    if shape == "exp":
        f = f0 * (f1 / f0) ** (x / dur)
    else:
        f = f0 + (f1 - f0) * x / dur
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def pad(x, dur):
    n = int(SR * dur)
    return np.pad(x, (0, max(0, n - len(x))))[:n] if len(x) < n else x


def mix(*layers):
    n = max(len(layer) for layer in layers)
    out = np.zeros(n)
    for layer in layers:
        out[: len(layer)] += layer
    return out


def at(x, offset):
    return np.concatenate([np.zeros(int(SR * offset)), x])


def norm(x, peak=0.89, fade_out=True):
    m = np.max(np.abs(x)) or 1.0
    if not fade_out:  # a loop must run on into its own start
        return x / m * peak
    fade = np.ones_like(x)
    k = min(len(x), int(SR * 0.01))
    fade[-k:] = np.linspace(1, 0, k)
    return x / m * peak * fade


def level(x, target):
    """Gain to the loudness target. Only takes whose peak would pass PEAK are bent, the
    short hits; that takes 3 to 5 dB off their first peak (docs/audio/sfx-loudness.md)."""
    for _ in range(12):
        x = x * 10 ** ((target - momentary_lufs(x)) / 20)
        if np.max(np.abs(x)) <= PEAK:
            return x
        over = np.maximum(np.abs(x) - KNEE, 0) / (PEAK - KNEE)
        x = np.where(over > 0, np.sign(x) * (KNEE + (PEAK - KNEE) * np.tanh(over)), x)
    raise ValueError(f"cannot reach {target} LUFS under the peak limit")


def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ---------------------------------------------------------------- layers
def whoosh(rng, dur=0.35, lo=300, hi=1800, peak_at=0.6):
    x = t(dur)
    shape = np.sin(np.pi * np.clip(x / dur, 0, 1) ** (np.log(0.5) / np.log(peak_at))) ** 2
    cutoff = lo + (hi - lo) * shape
    return lowpass(noise(dur, rng), cutoff) * shape * 2.5


def thud(rng, f=55, dur=0.35, drop=0.5):
    return sweep(dur, f * 1.8, f * drop) * env(dur, 0.002, dur * 0.5, 5)


def crack(rng, dur=0.03, bright=4000):
    return highpass(noise(dur, rng), bright) * env(dur, 0.0005, dur, 6)


def debris(rng, dur=0.6, n=14, lo=1500, hi=5000):
    out = np.zeros(int(SR * dur))
    for _ in range(n):
        pos = int(rng.uniform(0.02, dur * 0.8) * SR)
        g = crack(rng, rng.uniform(0.006, 0.02), rng.uniform(lo, hi)) * rng.uniform(0.15, 0.6)
        out[pos: pos + len(g)] += g[: len(out) - pos]
    return out * env(dur, 0.001, dur * 0.6, 2)


def crackle(rng, dur=1.0, density=60):
    out = lowpass(noise(dur, rng), 900) * 0.25
    for _ in range(int(density * dur)):
        pos = int(rng.uniform(0, dur - 0.01) * SR)
        g = crack(rng, rng.uniform(0.002, 0.008), rng.uniform(2000, 6000)) * rng.uniform(0.2, 0.9)
        out[pos: pos + len(g)] += g[: len(out) - pos]
    return out


def whoomph(rng, dur=0.6):
    x = t(dur)
    body = lowpass(noise(dur, rng), 250 + 1400 * np.exp(-x * 7)) * env(dur, 0.02, 0.35, 3) * 3
    return body + thud(rng, 45, dur, 0.6) * 0.6


def chime(rng, f=1320, dur=0.8):
    x = t(dur)
    tone = sum(np.sin(2 * np.pi * f * k * x + rng.uniform(0, 6)) / k ** 1.4 for k in (1, 2.76, 5.4))
    return tone * env(dur, 0.003, dur * 0.7, 4)


# ---------------------------------------------------------------- events
def axe_hit(rng):  # transient snap, deep chop into bone, wet debris tail
    return mix(crack(rng, 0.025, 3500) * 1.2, thud(rng, 70, 0.3) * 1.1,
               at(bandpass(noise(0.18, rng), 300, 1600) * env(0.18, 0.001, 0.1, 4), 0.004),
               at(debris(rng, 0.45, 10, 800, 3000) * 0.5, 0.03))


def slam(rng):  # Sundering Strike: ground crack, boom, stone debris
    return mix(crack(rng, 0.04, 2500) * 1.3, thud(rng, 42, 0.8, 0.45) * 1.6,
               at(lowpass(noise(0.9, rng), 500) * env(0.9, 0.01, 0.5, 3) * 1.2, 0.01),
               at(debris(rng, 0.9, 26, 900, 4500) * 0.9, 0.05))


def arrow_hit(rng):  # dry thunk into flesh
    return mix(crack(rng, 0.012, 5000) * 0.8, thud(rng, 120, 0.12, 0.6) * 0.9,
               bandpass(noise(0.1, rng), 600, 2000) * env(0.1, 0.001, 0.05, 4) * 0.7)


def blast_burst(rng):  # Blast Shot burst: pop, shrapnel
    return mix(crack(rng, 0.03, 2000) * 1.2, thud(rng, 80, 0.4, 0.5) * 1.2,
               at(debris(rng, 0.6, 22, 1500, 6000) * 0.8, 0.02),
               lowpass(noise(0.5, rng), 700) * env(0.5, 0.002, 0.25, 3))


def fire_impact(rng):  # whoomph, boom, crackle tail
    return mix(whoomph(rng, 0.8) * 1.3, crack(rng, 0.02, 3000) * 0.6,
               at(crackle(rng, 0.9, 50) * env(0.9, 0.05, 0.6, 2) * 0.8, 0.05))


def bolt_hit(rng):  # staff basic: ember bolt splash
    return mix(crack(rng, 0.015, 3000) * 0.7, whoomph(rng, 0.3) * 0.8,
               at(crackle(rng, 0.3, 40) * env(0.3, 0.01, 0.2, 3) * 0.5, 0.02))


def dagger_hit(rng):  # quick wet stab
    return mix(crack(rng, 0.008, 5000) * 0.8, bandpass(noise(0.12, rng), 500, 2500) * env(0.12, 0.001, 0.06, 4),
               thud(rng, 140, 0.1, 0.6) * 0.5)


def wand_chime(rng):  # short chime and crackle
    return mix(chime(rng, 1760 * rng.uniform(0.97, 1.03), 0.3) * 0.5, crackle(rng, 0.25, 50) * env(0.25, 0.01, 0.15, 3) * 0.6)


def bow_draw(rng):  # string and limb creak rising
    dur = 0.4
    x = t(dur)
    creak = np.zeros_like(x)
    for k in range(int(dur * 70)):
        pos = int((k / 70 + rng.uniform(0, 0.005)) * SR)
        g = bandpass(noise(0.006, rng), 900, 2600) * rng.uniform(0.3, 1)
        creak[pos: pos + len(g)] += g[: len(creak) - pos]
    return creak * (0.3 + x / dur) * 1.5


def swing_heavy(rng):
    return whoosh(rng, rng.uniform(0.32, 0.4), 150, 1100, 0.65)


def swing_light(rng):
    return whoosh(rng, 0.2, 400, 2600, 0.55) * 0.7


def staff_hum(rng):  # fire charge: rising hum + breathy flame
    dur = 0.5
    x = t(dur)
    hum = sum(np.sin(2 * np.pi * np.cumsum(110 * k * (1 + 0.8 * x / dur)) / SR) / k for k in (1, 2, 3))
    return hum * (x / dur) ** 1.5 * 0.4 + lowpass(noise(dur, rng), 300 + 1500 * x / dur) * (x / dur) * 0.8


def fire_launch(rng):
    return mix(whoomph(rng, 0.45), whoosh(rng, 0.4, 300, 2400, 0.3) * 0.6)


def fire_loop(rng):  # projectile travel / Ignite, seamless 1 s loop
    dur = 1.0
    x = crackle(rng, dur, 45) + lowpass(noise(dur, rng), 400) * 0.4
    k = int(SR * 0.05)
    x[:k] = x[:k] * np.linspace(0, 1, k) + x[-k:] * np.linspace(1, 0, k)
    return x[:-k]


def leap_land(rng):
    return mix(thud(rng, 50, 0.6, 0.45) * 1.5, crack(rng, 0.03, 2000), at(debris(rng, 0.7, 18, 700, 3500) * 0.8, 0.03))


def leap_jump(rng):
    return whoosh(rng, 0.3, 200, 1400, 0.4) * 0.8


def dash(rng):  # cloth swish + boot scuff
    return mix(whoosh(rng, 0.22, 700, 3500, 0.3) * 0.8,
               at(bandpass(noise(0.12, rng), 1500, 5000) * env(0.12, 0.005, 0.08, 3) * 0.4, 0.03))


def blink_out(rng):  # reversed whoosh
    return whoosh(rng, 0.25, 500, 4000, 0.92) * 0.8 + chime(rng, 1760, 0.25)[::-1] * 0.3


def blink_in(rng):  # cold chime
    return mix(chime(rng, 1320 * rng.uniform(0.97, 1.03), 0.7) * 0.6, crack(rng, 0.01, 6000) * 0.4)


def stagger(rng):  # loose bones knock as the body reels; sits above the low hit that causes it
    out = bandpass(noise(0.5, rng), 500, 1800) * env(0.5, 0.05, 0.3, 4) * 0.35
    pos = 0.05
    while pos < 0.36:
        f = rng.uniform(420, 950)
        knock = sweep(0.07, f * 1.25, f) * env(0.07, 0.001, 0.035, 4) + crack(rng, 0.07, 1500) * 0.35
        i = int(pos * SR)
        out[i: i + len(knock)] += knock * rng.uniform(0.6, 1.0) * (1.15 - pos * 1.8)
        pos += rng.uniform(0.045, 0.085)
    return out


def bleed(rng):  # low wet drips
    out = np.zeros(int(SR * 0.6))
    for k in range(3):
        d = sweep(0.05, rng.uniform(500, 800), 200) * env(0.05, 0.001, 0.03, 4) * 0.5
        pos = int((0.05 + k * 0.17 + rng.uniform(0, 0.04)) * SR)
        out[pos: pos + len(d)] += d
    return out


def ash_death(rng):  # body crumbles to ash and bone
    return mix(thud(rng, 55, 0.5, 0.5), lowpass(noise(1.0, rng), 1200) * env(1.0, 0.05, 0.6, 2) * 0.8,
               at(debris(rng, 0.8, 30, 1200, 5000) * 0.9, 0.05))


def freeze(rng):
    return mix(crack(rng, 0.05, 5000) * 1.2, at(highpass(noise(0.5, rng), 4000) * env(0.5, 0.01, 0.3, 3) * 0.6, 0.02))


def shatter(rng):
    return mix(crack(rng, 0.05, 3000) * 1.5, thud(rng, 70, 0.4) * 0.8,
               at(debris(rng, 1.0, 50, 3000, 9000) * 1.2, 0.01), chime(rng, 2400, 0.6) * 0.3)


def chill(rng):
    return bandpass(noise(0.5, rng), 2000, 6000) * env(0.5, 0.15, 0.3, 3) * 0.8


def shock(rng):
    x = t(0.2)
    buzz = np.sign(np.sin(2 * np.pi * 95 * x)) * 0.3 + highpass(noise(0.2, rng), 3000) * 0.6
    return buzz * env(0.2, 0.001, 0.12, 4)


def stun(rng):
    return mix(crack(rng, 0.03, 2500) * 1.3, shock(rng) * 0.7)


def overload(rng):  # thunderclap
    return mix(crack(rng, 0.06, 1500) * 1.5, lowpass(noise(1.4, rng), 300) * env(1.4, 0.01, 0.9, 2.5) * 2,
               at(debris(rng, 1.0, 20, 2000, 7000) * 0.6, 0.02))


def blind(rng):
    return lowpass(noise(0.5, rng), 1500) * env(0.5, 0.05, 0.35, 3) * 0.6


def wither(rng):
    x = t(1.0)
    drone = sum(np.sin(2 * np.pi * f * x) for f in (58, 61.5, 116)) * 0.25
    return (drone + lowpass(noise(1.0, rng), 200) * 0.5) * env(1.0, 0.3, 0.6, 2)


# bow_release is made by synth_placeholder_sfx.py, which writes to the same folder.
EVENTS = {
    "axe_hit": axe_hit, "slam": slam, "arrow_hit": arrow_hit, "blast_burst": blast_burst,
    "fire_impact": fire_impact, "bolt_hit": bolt_hit, "dagger_hit": dagger_hit, "wand_chime": wand_chime, "bow_draw": bow_draw,
    "swing_heavy": swing_heavy, "swing_light": swing_light, "staff_hum": staff_hum, "fire_launch": fire_launch,
    "leap_jump": leap_jump, "leap_land": leap_land, "dash": dash, "blink_out": blink_out, "blink_in": blink_in,
    "stagger": stagger, "bleed": bleed, "ash_death": ash_death, "freeze": freeze, "shatter": shatter,
    "chill": chill, "shock": shock, "stun": stun, "overload": overload, "blind": blind, "wither": wither,
}
LOOPS = {"fire_loop": fire_loop}
VARIANTS = 3


def main():
    for name, fn in EVENTS.items():
        for v in range(1, VARIANTS + 1):
            rng = np.random.default_rng(zlib.crc32(name.encode()) * 10 + v)
            write("%s_%d" % (name, v), level(norm(fn(rng)), LEVELS[name]["lufs"]))
    for name, fn in LOOPS.items():
        write(name, level(norm(fn(np.random.default_rng(7)), fade_out=False), LEVELS[name]["lufs"]))
    print("wrote", len(EVENTS) * VARIANTS + len(LOOPS), "files to", OUT)


if __name__ == "__main__":
    main()
