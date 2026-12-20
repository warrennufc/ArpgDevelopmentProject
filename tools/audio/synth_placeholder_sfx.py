#!/usr/bin/env python3
"""Synthesises Emberfall's placeholder sound effects (Alpha only).

PLACEHOLDER (#74): these are stand-ins for the test floor, not final sounds.
Issue #74 tracks replacing the whole set.

Every sound is generated from noise, sine waves and simple filters, so it is
original and free to ship. Each key gets VARIANTS takes with a different
seed. Output: assets/audio/sfx/<key>_<n>.wav, 44.1 kHz, mono, 16-bit.
The key list must match SfxLibrary.KEYS in scripts/audio/sfx_library.gd.

Usage: python3 tools/audio/synth_placeholder_sfx.py  (needs numpy)
"""

import math
import pathlib
import wave

import numpy as np

RATE = 44100
VARIANTS = 3
PEAK = 0.89  # about -1 dBFS, leaves room for the Master limiter
# Loudness target per key: the loudest 100 ms window of the K-weighted
# signal (see momentary_lufs), in LUFS. Must match SfxLibrary.LOUDNESS_LUFS.
# Hits lead the mix (impact comes from sound, with 0 ms hit-stop), enemy
# tells sit right under them, efforts, swings and dodges under those, UI and
# breath lowest. See docs/audio/sfx-loudness.md.
LOUDNESS_LUFS = {
    "hit_light": -15.0, "hit_medium": -14.5, "hit_heavy": -14.0,
    "hit_crit": -15.0, "hit_kill": -14.0,
    "axe_swing": -18.0, "bow_release": -18.0, "staff_cast": -18.0,
    "dodge_leap": -17.0, "dodge_dash": -18.0, "dodge_blink": -18.0,
    "dummy_hit": -15.0, "chaser_spot": -17.0, "chaser_windup": -15.0,
    "chaser_hit": -15.0, "chaser_death": -17.0,
    "ui_click": -22.0, "ui_hover": -26.0,
    "hero_grunt": -18.0, "hero_pain": -17.0, "hero_breath": -24.0,
}  # fmt: skip
# Soft saturation (tanh drive) on the body of short transients, after a clean
# ATTACK_CLEAN_S attack: thickens the body so a hit reaches its loudness
# without clipping, while the first milliseconds keep their snap (with 0 ms
# hit-stop the attack is the impact).
DRIVE = {"hit_light": 2.0, "hit_medium": 2.0, "hit_heavy": 2.0, "hit_crit": 2.0,
         "dummy_hit": 2.0, "chaser_hit": 2.0, "hero_grunt": 1.5, "hero_pain": 1.5}  # fmt: skip
ATTACK_CLEAN_S = 0.006
OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio" / "sfx"


def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def env(seconds, attack, decay_rate):
    """Instant-ish attack, exponential decay. attack in seconds."""
    t = t_axis(seconds)
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    return a * np.exp(-t * decay_rate)


def biquad(x, kind, freq, q=0.707):
    """RBJ cookbook biquad: kind is 'lp', 'hp' or 'bp'."""
    w = 2.0 * math.pi * min(freq, RATE * 0.45) / RATE
    alpha = math.sin(w) / (2.0 * q)
    cw = math.cos(w)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]
    else:
        b = [alpha, 0.0, -alpha]
    a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    b0, b1, b2 = (c / a0 for c in b)
    a1, a2 = a1 / a0, a2 / a0
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i, xi in enumerate(x):
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, xi, y1, yi
        y[i] = yi
    return y


def tone(seconds, f_start, f_end, shape="sine"):
    """Pitch sweep from f_start to f_end (exponential)."""
    t = t_axis(seconds)
    freq = f_start * (f_end / f_start) ** (t / seconds)
    phase = 2 * math.pi * np.cumsum(freq) / RATE
    if shape == "saw":
        return 2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0
    return np.sin(phase)


def pad(x, length):
    """Zero-pads or trims x to length samples."""
    out = np.zeros(length)
    out[: min(len(x), len(out))] = x[: len(out)]
    return out


def whoosh(rng, seconds, low, high, peak_at=0.5):
    """Band-passed noise that swells and fades: swings, dashes, leaps."""
    t = t_axis(seconds)
    shape = np.sin(np.pi * np.clip(t / seconds, 0, 1) ** (peak_at * 2)) ** 2
    n = rng.standard_normal(len(t))
    centre = math.sqrt(low * high)
    return biquad(n, "bp", centre, q=centre / (high - low)) * shape


def impact(rng, seconds, body_hz, decay, crack):
    """Thud (sine drop) + crunch (filtered noise burst) + optional crack."""
    thud = tone(seconds, body_hz * 1.8, body_hz) * env(seconds, 0.001, decay)
    crunch = biquad(rng.standard_normal(int(seconds * RATE)), "lp", 2500)
    crunch *= env(seconds, 0.0005, decay * 2.5)
    snap = biquad(rng.standard_normal(int(seconds * RATE)), "hp", 3000)
    snap *= env(seconds, 0.0002, 90.0) * crack
    return thud + 0.6 * crunch + snap


def voice(rng, seconds, pitch, formants, breathy, decay):
    """Wordless hero effort: buzzing source through vowel formants."""
    jitter = 1.0 + 0.04 * rng.standard_normal()
    src = tone(seconds, pitch * 1.15 * jitter, pitch * 0.8 * jitter, "saw")
    src = src + breathy * rng.standard_normal(len(src))
    out = sum(biquad(src, "bp", f, q=6.0) * g for f, g in formants)
    return out * env(seconds, 0.015, decay)


UH = [(620, 1.0), (1100, 0.6), (2500, 0.25)]
AH = [(760, 1.0), (1250, 0.5), (2600, 0.2)]


def make(key, rng):
    r = lambda lo, hi: lo + (hi - lo) * rng.random()  # noqa: E731
    if key == "hit_light":
        return impact(rng, r(0.16, 0.2), r(160, 220), r(24, 32), r(0.3, 0.6))
    if key == "hit_medium":
        return impact(rng, r(0.25, 0.3), r(100, 150), r(15, 21), r(0.4, 0.8))
    if key == "hit_heavy":
        return impact(rng, 0.45, r(60, 75), 10, 0.8)
    if key == "hit_crit":
        ring = tone(0.4, r(1700, 1900), r(1500, 1600)) * env(0.4, 0.001, 9)
        return impact(rng, 0.4, r(300, 340), 30, 1.0) * 0.6 + 0.5 * ring
    if key == "hit_kill":
        boom = tone(0.7, r(80, 110), r(32, 46)) * env(0.7, 0.002, r(5, 7.5))
        ash = biquad(rng.standard_normal(int(0.7 * RATE)), "bp", r(650, 1250), r(0.6, 1.2))
        return boom + 0.5 * ash * env(0.7, 0.05, 5)
    if key == "axe_swing":
        return whoosh(rng, 0.32, r(180, 240), r(1100, 1400), 0.55)
    if key == "bow_release":
        twang = tone(0.25, r(240, 280), r(200, 220), "saw") * env(0.25, 0.001, 22)
        return biquad(twang, "lp", 1800) + 0.5 * whoosh(rng, 0.25, 1500, 5000, 0.3)
    if key == "staff_cast":
        hum = tone(0.5, r(160, 190), r(420, 480)) * env(0.5, 0.06, 4)
        return hum + 0.4 * whoosh(rng, 0.5, 600, 2400, 0.7)
    if key == "dodge_leap":
        land = np.concatenate([np.zeros(int(0.32 * RATE)), impact(rng, 0.25, r(70, 85), 16, 0.2)])
        return 0.8 * pad(whoosh(rng, 0.35, 150, 900, 0.5), len(land)) + land
    if key == "dodge_dash":
        return whoosh(rng, 0.22, r(500, 700), r(3500, 4500), 0.35)
    if key == "dodge_blink":
        shimmer = tone(0.3, r(2200, 2500), r(700, 800)) * env(0.3, 0.002, 12)
        return shimmer + 0.4 * whoosh(rng, 0.3, 2500, 8000, 0.2)
    if key == "dummy_hit":
        knock = tone(0.2, r(240, 270), r(200, 220)) * env(0.2, 0.0005, 30)
        return knock + 0.3 * biquad(rng.standard_normal(len(knock)), "bp", 1200, 2.0) * env(0.2, 0.0005, 60)
    if key == "chaser_spot":
        return voice(rng, 0.45, r(70, 85), [(400, 1.0), (900, 0.4)], 0.6, 5)
    if key == "chaser_windup":
        growl = voice(rng, 0.55, r(55, 65), [(350, 1.0), (800, 0.5)], 0.9, 1.5)
        return growl * np.linspace(0.3, 1.0, len(growl))
    if key == "chaser_hit":
        return impact(rng, 0.25, r(130, 150), 20, 0.3) + 0.5 * whoosh(rng, 0.25, 300, 1500, 0.2)
    if key == "chaser_death":
        moan = voice(rng, 0.8, r(65, 75), [(380, 1.0), (850, 0.4)], 0.8, 3.5)
        return moan + 0.6 * biquad(rng.standard_normal(len(moan)), "lp", 600) * env(0.8, 0.2, 4)
    if key == "ui_click":
        return tone(0.06, r(1250, 1650), r(800, 1100)) * env(0.06, 0.0005, r(55, 85))
    if key == "ui_hover":
        return 0.5 * tone(0.05, r(2300, 2450), r(2300, 2450)) * env(0.05, 0.002, 90)
    if key == "hero_grunt":
        return voice(rng, 0.22, r(110, 130), UH, 0.3, 14)
    if key == "hero_pain":
        return voice(rng, 0.35, r(150, 170), AH, 0.4, 8)
    if key == "hero_breath":
        t = t_axis(0.7)
        n = biquad(rng.standard_normal(len(t)), "bp", r(1000, 1300), 1.5)
        return n * np.sin(np.pi * t / 0.7) ** 2
    raise KeyError(key)


KEYS = [
    "hit_light", "hit_medium", "hit_heavy", "hit_crit", "hit_kill",
    "axe_swing", "bow_release", "staff_cast",
    "dodge_leap", "dodge_dash", "dodge_blink",
    "dummy_hit", "chaser_spot", "chaser_windup", "chaser_hit", "chaser_death",
    "ui_click", "ui_hover",
    "hero_grunt", "hero_pain", "hero_breath",
]  # fmt: skip


def k_weight(x):
    """ITU-R BS.1770 K-weighting at RATE: high shelf then high pass."""
    k = math.tan(math.pi * 1681.974450955533 / RATE)
    vh, q = 10 ** (3.999843853973347 / 20), 0.7071752369554196
    vb = vh**0.4996667741545416
    a0 = 1 + k / q + k * k
    shelf_b = [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0]
    shelf_a = [2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    k = math.tan(math.pi * 38.13547087602444 / RATE)
    q = 0.5003270373238773
    a0 = 1 + k / q + k * k
    hp_b = [1.0, -2.0, 1.0]
    hp_a = [2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    return iir(iir(x, shelf_b, shelf_a), hp_b, hp_a)


def iir(x, b, a):
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i, xi in enumerate(x):
        yi = b[0] * xi + b[1] * x1 + b[2] * x2 - a[0] * y1 - a[1] * y2
        x2, x1, y2, y1 = x1, xi, y1, yi
        y[i] = yi
    return y


def momentary_lufs(samples):
    """Loudest 100 ms window (25 ms hop) of K-weighted signal, in LUFS.

    BS.1770 K-weighting with a 100 ms window instead of the 400 ms meter
    window: hearing integrates a short sound over roughly 100-200 ms, so a
    400 ms window would rate a 60 ms click about 8 dB quieter than it sounds.
    Sounds shorter than a window count as padded with silence."""
    win, hop = int(0.1 * RATE), int(0.025 * RATE)
    sq = k_weight(pad(samples, max(len(samples), win))) ** 2
    best = max(np.mean(sq[i : i + win]) for i in range(0, len(sq) - win + 1, hop))
    return -0.691 + 10 * math.log10(max(best, 1e-12))


def write_wav(path, samples, target_lufs, drive=0.0):
    samples = samples - np.mean(samples)
    if drive > 0.0:
        x = samples / np.max(np.abs(samples))
        blend = np.clip((np.arange(len(x)) / RATE - ATTACK_CLEAN_S) / ATTACK_CLEAN_S, 0.0, 1.0)
        samples = (1.0 - blend) * x + blend * np.tanh(drive * x) / math.tanh(drive)
    samples = samples / max(np.max(np.abs(samples)), 1e-9) * PEAK
    samples *= 10 ** ((target_lufs - momentary_lufs(samples)) / 20)
    if np.max(np.abs(samples)) > PEAK:
        raise ValueError(f"{path.name}: target {target_lufs} LUFS would clip")
    fade = min(len(samples), int(0.004 * RATE))
    samples[-fade:] *= np.linspace(1.0, 0.0, fade)
    data = (samples * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for k, key in enumerate(KEYS):
        for v in range(VARIANTS):
            rng = np.random.default_rng(1000 * k + v + 7)
            write_wav(OUT / f"{key}_{v + 1}.wav", make(key, rng), LOUDNESS_LUFS[key], DRIVE.get(key, 0.0))
    print(f"wrote {len(KEYS) * VARIANTS} files to {OUT}")


if __name__ == "__main__":
    main()
