"""Small numpy helpers for tools that pose the hero without Blender: read a .glb, sample its
clips, and add up bones. Quaternions are (x, y, z, w) in the last axis, as glTF stores them."""
import json
import struct

import numpy as np

FORMATS = {5126: ("f4", 4), 5123: ("u2", 2), 5125: ("u4", 4), 5121: ("u1", 1)}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
X, Y, Z = np.eye(3)


class Glb:
    def __init__(self, path):
        with open(path, "rb") as fh:
            data = fh.read()
        size = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20 + size])
        self.bin = data[28 + size:]
        self.nodes = self.doc["nodes"]
        self.index = {n.get("name"): i for i, n in enumerate(self.nodes)}
        self._parent = {c: i for i, n in enumerate(self.nodes) for c in n.get("children", [])}
        self.names = [n for n in self.index if n]

    def accessor(self, index):
        a = self.doc["accessors"][index]
        view = self.doc["bufferViews"][a["bufferView"]]
        kind, size = FORMATS[a["componentType"]]
        width = WIDTHS[a["type"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        if view.get("byteStride", size * width) != size * width:
            raise ValueError("interleaved data is not supported")
        return np.frombuffer(self.bin, kind, a["count"] * width, start).reshape(a["count"], width)

    def rest(self, name):
        """Place and turn of a node against its parent."""
        n = self.nodes[self.index[name]]
        return (np.array(n.get("translation", [0, 0, 0]), float),
                np.array(n.get("rotation", [0, 0, 0, 1]), float))

    def parent(self, name):
        i = self._parent.get(self.index[name])
        return None if i is None else self.nodes[i].get("name")

    def clip(self, name):
        """{(bone, "rotation" or "translation"): (seconds, values)}"""
        clip = next(a for a in self.doc["animations"] if a["name"] == name)
        out = {}
        for channel in clip["channels"]:
            bone, path = self.nodes[channel["target"]["node"]]["name"], channel["target"]["path"]
            if path == "scale":
                continue
            s = clip["samplers"][channel["sampler"]]
            out[bone, path] = (self.accessor(s["input"])[:, 0].astype(float),
                               self.accessor(s["output"]).astype(float))
        return out

    def pose(self, clip=None, seconds=0.0, turns=None):
        """{bone: (place, turn)} in the skeleton's space. turns replaces single local turns."""
        clip, turns, out = clip or {}, turns or {}, {}

        def solve(name):
            if name not in out:
                place, turn = self.rest(name)
                if (name, "rotation") in clip:
                    turn = sample(clip[name, "rotation"], seconds)
                if (name, "translation") in clip:
                    place = sample(clip[name, "translation"], seconds)
                turn = turns.get(name, turn)
                above = self.parent(name)
                if above is not None:
                    p, q = solve(above)
                    place, turn = p + rotate(q, place), mul(q, turn)
                out[name] = (place, turn)
            return out[name]

        for name in self.names:
            solve(name)
        return out


def length(clip):
    return max(times[-1] for times, _ in clip.values())


def sample(track, seconds):
    times, values = track
    if len(times) == 1:
        return values[0]
    i = int(np.clip(np.searchsorted(times, seconds, side="right") - 1, 0, len(times) - 2))
    w = np.clip((seconds - times[i]) / (times[i + 1] - times[i]), 0, 1)
    a, b = values[i], values[i + 1]
    if values.shape[1] == 4:
        return mix(a, b, w)
    return a * (1 - w) + b * w


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def mul(a, b):
    ax, ay, az, aw = np.moveaxis(a, -1, 0)
    bx, by, bz, bw = np.moveaxis(b, -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def inverse(a):
    return a * np.array([-1, -1, -1, 1.0])


def rotate(q, v):
    u, w = q[..., :3], q[..., 3:]
    t = 2 * np.cross(u, v)
    return v + w * t + np.cross(u, t)


def mix(a, b, w):
    """Between two turns, the short way round."""
    b = np.where((a * b).sum(-1, keepdims=True) < 0, -b, b)
    return unit(a * (1 - w) + b * w)


def shortest(a, b):
    """The smallest turn that takes direction a to direction b."""
    a, b = unit(a), unit(b)
    return unit(np.concatenate([np.cross(a, b), 1 + (a * b).sum(-1, keepdims=True)], -1))
