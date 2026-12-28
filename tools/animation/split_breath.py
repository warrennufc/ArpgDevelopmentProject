"""Takes the breathing out of the standing idle and keeps it as a layer of its own (issue #97; plain Python).

    python tools/animation/split_breath.py hero_locomotion.glb out.glb [--clips hero_locomotion.clips.json]

The captured idle breathes once every 1.25 s: 48 breaths a minute, the pace of a man who has just sprinted.
The game's breath, which you see in the cold and hear, leaves 14 times a minute at rest. A breath baked into
the idle can't follow it. So this tool splits the clip in two:

- idle_sway keeps everything slower than a breath (the sway M approved) and nothing else;
- breath is one captured breath, averaged over all the breaths in the clip. Every track holds the change it
  makes to a bone, turned before the bone's own rotation (in the frame of its parent), and to the place of the
  hips. It starts with empty lungs, and they are full half way. In clips.json, lags says how much later than the
  lungs a bone gets there (share of the clip, negative is earlier): the shoulders go first and the chest follows.
  That takes a quarter of a second, however slowly he breathes, so the game shortens it in a slow breath.

Played together at the old pace they give the old clip back. The legs are not in the breath: the game bends them
so that the feet stay where they stand. Do it once: a clip that no longer breathes is refused.
"""
import argparse
import cmath
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb_clips  # noqa: E402
import plant_feet as pf  # noqa: E402

IDLE, BREATH = "idle_sway", "breath"
PERIOD = 1.25  # seconds a breath lasts in the captured idle
LEG = ("UpperLeg", "LowerLeg", "Foot", "Toes")
LEAST = 0.5  # degrees the upper chest swings with the breath; less than this is no breath


def floats(doc, buffer, index):
    raw = glb_clips.accessor_bytes(doc, buffer, index)
    size = glb_clips.COMPONENTS[doc["accessors"][index]["type"]]
    flat = struct.unpack(f"<{len(raw) // 4}f", raw)
    return [flat[i:i + size] for i in range(0, len(flat), size)]


def add_floats(doc, buffer, rows, kind):
    """A new accessor. Clips may share the old ones, so those are never written to."""
    raw = struct.pack(f"<{len(rows) * len(rows[0])}f", *(x for row in rows for x in row))
    buffer.extend(b"\0" * (-len(buffer) % 4))
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(buffer), "byteLength": len(raw)})
    buffer.extend(raw)
    accessor = {"bufferView": len(doc["bufferViews"]) - 1, "componentType": 5126, "count": len(rows), "type": kind}
    if kind == "SCALAR":
        accessor.update(min=[rows[0][0]], max=[rows[-1][0]])
    doc["accessors"].append(accessor)
    return len(doc["accessors"]) - 1


def slow_part(rows, breath):
    """Mean of the loop over one whole breath round every key: the breath and its overtones cancel out."""
    n, half = len(rows), breath // 2
    out = []
    for i in range(n):
        total = [0.0] * len(rows[0])
        for k in range(-half, half + 1):
            row = rows[(i + k) % n]
            sign = -1.0 if len(row) == 4 and sum(a * b for a, b in zip(row, rows[i])) < 0.0 else 1.0
            weight = sign * (0.5 if abs(k) == half else 1.0) / breath
            total = [t + x * weight for t, x in zip(total, row)]
        out.append(tuple(total))
    return out


def one_breath(rows, breath):
    """The part of a track that comes back with every breath, as vectors for one breath (degrees of freedom: 3)."""
    slow = slow_part(rows, breath)
    if len(rows[0]) == 4:
        left = [pf.rotation_vector(pf.qmul(q, pf.qinv(pf.unit(s)))) for q, s in zip(rows, slow)]
    else:
        left = [pf.sub(p, s) for p, s in zip(rows, slow)]
    count = len(rows) // breath
    mean = [tuple(sum(left[k + c * breath][x] for c in range(count)) / count for x in range(3)) for k in range(breath)]
    middle = [sum(v[x] for v in mean) / breath for x in range(3)]
    return [pf.sub(v, middle) for v in mean]


def swing(values):
    """The first harmonic of one breath of numbers: its size, and where in the breath (0 to 1) it is highest."""
    n = len(values)
    wave = sum(v * cmath.exp(-2j * math.pi * k / n) for k, v in enumerate(values)) * 2.0 / n
    return abs(wave), (-cmath.phase(wave) / (2.0 * math.pi)) % 1.0


def lag(values, full):
    """How much later than full a track is at its furthest, whichever way it goes: -0.25 to 0.25 of a breath."""
    waves = [swing([v[x] for v in values]) for x in range(3)]
    return (max(waves)[1] - full + 0.25) % 0.5 - 0.25


def wxyz(q):
    return (q[3], q[0], q[1], q[2])


def xyzw(q):
    return (q[1], q[2], q[3], q[0])


def split(doc, buffer):
    """Splits the idle of a library in place. Returns the clips.json entry of the breath."""
    clip = next(a for a in doc["animations"] if a["name"] == IDLE)
    busiest = max(clip["samplers"], key=lambda s: doc["accessors"][s["input"]]["count"])
    times = [t[0] for t in floats(doc, buffer, busiest["input"])]
    step = (times[-1] - times[0]) / (len(times) - 1)
    keys, breath = len(times) - 1, round(PERIOD / step)
    if keys % breath or breath % 2:
        raise ValueError(f"{IDLE} is not a whole number of breaths long")
    parts = {}
    for channel in clip["channels"]:
        name, path = doc["nodes"][channel["target"]["node"]]["name"], channel["target"]["path"]
        rows = floats(doc, buffer, clip["samplers"][channel["sampler"]]["output"])
        if len(rows) != keys + 1:
            continue  # a bone that never moves
        rows = [wxyz(q) for q in rows[:-1]] if path == "rotation" else rows[:-1]
        parts[name, path] = channel, rows, one_breath(rows, breath)
    size, lifted = swing([-v[0] for v in parts["UpperChest", "rotation"][2]])  # the chest tips back as it fills
    if math.degrees(size) < LEAST:
        raise ValueError(f"{IDLE} does not breathe: it has been split already")
    shrugged = swing([v[2] for v in parts["LeftShoulder", "rotation"][2]])[1]
    apart = (shrugged - lifted + 0.5) % 1.0 - 0.5
    empty = round((lifted + apart / 2.0 + 0.5) * breath) % breath
    full, lags = (empty / breath + 0.5) % 1.0, {}
    layer = {"name": BREATH, "channels": [], "samplers": []}
    clock = add_floats(doc, buffer, [(i * step,) for i in range(breath + 1)], "SCALAR")
    for (name, path), (channel, rows, change) in parts.items():
        turns = path == "rotation"
        if turns:
            still = [xyzw(pf.qmul(pf.from_rotation_vector(pf.mul(change[i % breath], -1.0)), q)) for i, q in enumerate(rows)]
        else:
            still = [pf.sub(p, change[i % breath]) for i, p in enumerate(rows)]
        kind = "VEC4" if turns else "VEC3"
        old = clip["samplers"][channel["sampler"]]
        clip["samplers"].append(dict(old, output=add_floats(doc, buffer, still + still[:1], kind)))
        channel["sampler"] = len(clip["samplers"]) - 1
        if name.endswith(LEG):
            continue
        lags[name if turns else f"{name}:position"] = round(lag(change, full), 3)
        again = [change[(empty + i) % breath] for i in range(breath + 1)]
        if turns:
            again = [xyzw(pf.from_rotation_vector(v)) for v in again]
        layer["samplers"].append({"input": clock, "output": add_floats(doc, buffer, again, kind),
                                  "interpolation": "LINEAR"})
        layer["channels"].append({"sampler": len(layer["samplers"]) - 1, "target": dict(channel["target"])})
    doc["animations"].append(layer)
    return {"frames": breath + 1, "fps": round(1.0 / step, 3), "loop": True, "native_speed": 0.0, "additive": True,
            "lags": lags, "sound_events": []}


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n", maxsplit=1)[0])
    p.add_argument("source")
    p.add_argument("out")
    p.add_argument("--clips", help="clips.json of the library, to add the breath to")
    a = p.parse_args()
    doc, buffer = glb_clips.read_glb(a.source)
    entry = split(doc, buffer)
    glb_clips.write_glb(a.out, doc, buffer)
    if a.clips:
        with open(a.clips) as fh:
            info = json.load(fh)
        info[BREATH] = entry
        with open(a.clips, "w") as fh:
            json.dump(info, fh, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
