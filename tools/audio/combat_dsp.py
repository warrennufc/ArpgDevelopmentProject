"""Shared DSP for Emberfall's combat-sound builders (needs numpy and scipy).

Builders make a float array per take and hand it to write_take(), which trims,
fades, normalises to the key's target in data/audio/combat_sfx.json and writes
assets/audio/combat/<key>_<n>.wav (44.1 kHz, mono, 16-bit).
"""

import json
import math
import pathlib
import wave

import numpy as np
from scipy import signal

RATE = 44100
PEAK = 0.89  # about -1 dBFS, leaves room for the Master limiter
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "combat"
MANIFEST = json.loads((ROOT / "data" / "audio" / "combat_sfx.json").read_text())["sounds"]
ONSET_LEVEL = 10 ** (-30 / 20)  # onset = first sample within 30 dB of the peak


def k_weight(x):
    """ITU-R BS.1770 K-weighting at RATE (same maths as tests/support/wav_meter.gd)."""
    k = math.tan(math.pi * 1681.974450955533 / RATE)
    vh, q = 10 ** (3.999843853973347 / 20), 0.7071752369554196
    vb = vh**0.4996667741545416
    a0 = 1 + k / q + k * k
    b = [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0]
    a = [1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    x = signal.lfilter(b, a, x)
    k = math.tan(math.pi * 38.13547087602444 / RATE)
    q = 0.5003270373238773
    a0 = 1 + k / q + k * k
    return signal.lfilter([1.0, -2.0, 1.0], [1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0], x)


def momentary_lufs(x):
    """Loudest 100 ms window (25 ms hop) of the K-weighted signal, in LUFS."""
    win, hop = int(0.1 * RATE), int(0.025 * RATE)
    x = np.pad(x, (0, max(0, win - len(x))))
    sq = k_weight(x) ** 2
    best = max(np.mean(sq[i : i + win]) for i in range(0, len(sq) - win + 1, hop))
    return -0.691 + 10 * math.log10(max(best, 1e-12))


def onset_index(x):
    """Index of the first sample within 30 dB of the peak."""
    level = np.max(np.abs(x)) * ONSET_LEVEL
    return int(np.argmax(np.abs(x) >= level))


def band(x, low=None, high=None, order=2):
    """Butterworth band limit; leave low or high out for a one-sided filter."""
    if low and high:
        sos = signal.butter(order, [low, high], "bandpass", fs=RATE, output="sos")
    elif low:
        sos = signal.butter(order, low, "highpass", fs=RATE, output="sos")
    else:
        sos = signal.butter(order, high, "lowpass", fs=RATE, output="sos")
    return signal.sosfilt(sos, x)


def read_wav(path):
    """Any PCM wav as mono float at RATE (convert other formats with ffmpeg first)."""
    with wave.open(str(path), "rb") as f:
        assert f.getsampwidth() == 2, f"{path}: convert to 16-bit first"
        x = np.frombuffer(f.readframes(f.getnframes()), "<i2").astype(float) / 32768.0
        x = x.reshape(-1, f.getnchannels()).mean(axis=1)
        rate = f.getframerate()
    return signal.resample_poly(x, RATE, rate) if rate != RATE else x


def write_take(key, take, x):
    """Trims, fades, normalises and writes one take. Returns a row of its numbers."""
    spec = MANIFEST[key]
    x = band(np.asarray(x, dtype=float), low=30.0)
    if spec["instant"]:
        x = x[onset_index(x) :]
    x = x[: int(spec["max_seconds"] * RATE)].copy()
    fade = min(len(x) // 4, int(0.03 * RATE))
    x[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    if not spec["instant"]:
        rise = int(0.003 * RATE)
        x[:rise] *= np.linspace(0, 1, rise)
    x *= 10 ** ((spec["lufs"] - momentary_lufs(x)) / 20)
    peak = float(np.max(np.abs(x)))
    if peak > PEAK:
        raise ValueError(f"{key}_{take}: target {spec['lufs']} LUFS peaks at {peak:.2f}; shape the crest first")
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{key}_{take}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(np.round(x * 32767).astype("<i2").tobytes())
    return {"key": key, "take": take, "lufs": momentary_lufs(x), "peak_dbfs": 20 * math.log10(peak), "seconds": len(x) / RATE}
