"""Keeps the hero's shoulders where a man's are (issue #252; plain Python).

    python tools/animation/collarbones.py clips.glb out.glb --clips idle_sway

Quaternius' skeletons carry their collarbones in front of the neck and sweep them 30 degrees back at rest;
ours start beside the neck and point straight out. Matching the bones' directions, which is right for the
other limbs, handed those 30 degrees to our hero as if the actor had pulled his shoulders up and back. A
collarbone therefore takes over only its change from rest, as the spine does. The arms keep their
directions in the world and hang from the shoulder where it now is.

locomotion.py, and retarget.py with --own-collarbones, build clips that way. Run on a finished .glb, this
file does the same to clips made before: the error is one fixed turn at the root of each arm, so it can be
taken out key by key. Do it once per clip; a clip that has already been seated is refused.
"""
import argparse
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb_clips  # noqa: E402
import plant_feet as pf  # noqa: E402

SIDES = {"Left": 1, "Right": -1}
SOURCES = ("ual1", "ual2")  # the retarget maps whose collarbones are swept back at rest
SWEPT = (0.862, 0.507, -0.001)  # the left collarbone's rest direction in both Quaternius libraries, facing -Y
MAX_TURN = 15.0  # degrees from rest, seen from the chest, in a loop without a style that the hero stands, walks or runs with
UNSEATED = 18.0  # degrees on average: no seated clip comes near it, every unseated one is past it


def from_gltf(q):
    """glTF's xyzw, Y up and facing +Z, as wxyz, Z up and facing -Y."""
    return (q[3], q[0], -q[2], q[1])


def to_gltf(q):
    return (q[1], q[3], -q[2], q[0])


def turns(clip, side, step=1):
    """Degrees between the collarbone and its rest pose on the chest, on every step-th frame of a Clip."""
    chest, bone = (clip.world(b, None)[0] for b in ("UpperChest", side + "Shoulder"))
    rest = pf.qmul(pf.qinv(chest), bone)
    out = []
    for f in range(0, clip.frames, step):
        now = pf.qmul(pf.qinv(clip.world("UpperChest", f)[0]), clip.world(side + "Shoulder", f)[0])
        out.append(math.degrees(pf.length(pf.rotation_vector(pf.qmul(now, pf.qinv(rest))))))
    return out


def sweep(rest, side):
    """The false turn in the collarbone's own axes; rest is that bone's rest rotation in the world."""
    ours = pf.qrotate(rest, (0.0, 0.0, 1.0))  # a glTF bone points along its own Y, which is Z here
    theirs = (SIDES[side] * SWEPT[0],) + SWEPT[1:]
    return pf.qmul(pf.qinv(rest), pf.qmul(pf.between(ours, theirs), rest))


def rewrite(doc, buffer, sampler, change):
    """Give a rotation track new keys. They go in a new accessor, because Blender lets clips share one."""
    raw = glb_clips.accessor_bytes(doc, buffer, sampler["output"])
    flat = struct.unpack(f"<{len(raw) // 4}f", raw)
    keys = [to_gltf(change(from_gltf(flat[i:i + 4]))) for i in range(0, len(flat), 4)]
    buffer.extend(b"\0" * (-len(buffer) % 4))
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(buffer), "byteLength": len(raw)})
    buffer.extend(struct.pack(f"<{len(flat)}f", *(x for q in keys for x in q)))
    old = doc["accessors"][sampler["output"]]
    doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": 5126,
                             "count": old["count"], "type": "VEC4"})
    sampler["output"] = len(doc["accessors"]) - 1


def seat(doc, buffer, name):
    """Take the false turn out of both collarbones of one clip; the arms keep their directions."""
    from check_locomotion import Clip  # it imports this file too

    clip = Clip(doc, buffer, name)
    data = next(a for a in doc["animations"] if a["name"] == name)
    tracks = {c["target"]["node"]: data["samplers"][c["sampler"]]
              for c in data["channels"] if c["target"]["path"] == "rotation"}
    for side in SIDES:
        now = turns(clip, side, 6)
        if sum(now) / len(now) < UNSEATED:
            raise ValueError(f"{name}: the {side.lower()} collarbone is already seated")
    for side in SIDES:
        wrong = sweep(clip.world(side + "Shoulder", None)[0], side)
        right = pf.qinv(wrong)
        rewrite(doc, buffer, tracks[clip.nodes[side + "Shoulder"]], lambda q, k=right: pf.qmul(q, k))
        rewrite(doc, buffer, tracks[clip.nodes[side + "UpperArm"]], lambda q, k=wrong: pf.qmul(k, q))


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n", maxsplit=1)[0])
    p.add_argument("source")
    p.add_argument("out")
    p.add_argument("--clips", required=True, help="comma-separated clips retargeted from a Quaternius library")
    a = p.parse_args()
    doc, buffer = glb_clips.read_glb(a.source)
    for name in a.clips.split(","):
        seat(doc, buffer, name)
    glb_clips.write_glb(a.out, doc, buffer)


if __name__ == "__main__":
    main()
