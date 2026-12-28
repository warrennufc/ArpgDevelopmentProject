"""Remove the bits of skin that come through a hero's shirt in the game's own poses.

  python drop_showing_skin.py IN_merged.glb OUT_merged.glb POSES.bin [MORE_POSES.bin ...]

POSES comes from ../godot_check/dump_poses.gd: every bone as the game draws it, through every clip.
Skin on the trunk and shoulders that nothing can see at rest has no business showing later. Where it does
in more than SHOWS of the poses, its triangles go; the cloth has an inside, so what shows instead is cloth.
Only the skin's triangle list changes (removed ones become empty), so textures, weights and cloth stay
byte for byte the same. Last step of a hero build, after half_joints.py. With OUT = "-" it only measures.
"""

import json
import struct
import sys

import bpy  # noqa: F401  (mathutils comes with it)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

LOW, HIGH, WIDE = 1.0, 1.62, 0.42  # metres: hips to neck, and out to the sleeve hems
COLLAR = 0.12  # metres either side of the middle: skin at the open collar may show, a hole there may not
SHOWS = 0.01  # share of the poses
SEEN = 0.08  # share of the directions out from the skin that must be open
PEEPS = 0.2  # skin at rest just inside a hem may be seen this much and still count as covered
FAR = 0.6  # metres: nothing hides him from further away than his own arms
ROUNDS = 4
POSES = 160  # most poses looked at, spread evenly
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class Glb:
    def __init__(self, path):
        with open(path, "rb") as f:
            self.data = bytearray(f.read())
        length = struct.unpack("<I", self.data[12:16])[0]
        self.json = json.loads(self.data[20 : 20 + length])
        self.start = 20 + length + 8

    def read(self, index):
        """The accessor as an array that writes through to the file's bytes."""
        a = self.json["accessors"][index]
        view = self.json["bufferViews"][a["bufferView"]]
        kind, width = TYPES[a["componentType"]], SIZES[a["type"]]
        if view.get("byteStride", kind().nbytes * width) != kind().nbytes * width:
            raise SystemExit("interleaved glb: not supported")
        at = self.start + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(self.data, kind, a["count"] * width, at).reshape(a["count"], width)

    def part(self, prefix):
        """The surface of the Character mesh whose material name starts with prefix."""
        node = next(n for n in self.json["nodes"] if n.get("name") == "Character")
        joints = self.json["skins"][node["skin"]]["joints"]
        for p in self.json["meshes"][node["mesh"]]["primitives"]:
            if self.json["materials"][p["material"]]["name"].startswith(prefix):
                return Part(self, p, [self.json["nodes"][j]["name"] for j in joints])
        raise SystemExit("no %s surface on Character" % prefix)


class Part:
    def __init__(self, glb, primitive, joints):
        attributes = primitive["attributes"]
        self.at = glb.read(attributes["POSITION"])
        self.normals = glb.read(attributes["NORMAL"])
        self.joints = glb.read(attributes["JOINTS_0"]).astype(int)
        weights = glb.read(attributes["WEIGHTS_0"])
        full = 1.0 if weights.dtype == np.float32 else float(np.iinfo(weights.dtype).max)
        self.weights = weights / full
        self.names = joints
        self.faces = glb.read(primitive["indices"]).reshape(-1, 3)

    def posed(self, moves, bones):
        order = np.array([bones.index(n) for n in self.names])
        m = (moves[order[self.joints]] * self.weights[:, :, None, None]).sum(axis=1)
        at = np.einsum("nij,ni->nj", m[:, :3], self.at) + m[:, 3]
        normals = np.einsum("nij,ni->nj", m[:, :3], self.normals)
        return at, normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)


def ways_out(n):
    """The normal and 12 directions round it, up to 57 degrees off."""
    side = np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0])
    side /= np.linalg.norm(side)
    up = np.cross(n, side)
    found = [n]
    for tilt, count in ((0.5, 4), (1.0, 8)):
        for turn in 2 * np.pi * np.arange(count) / count + tilt:
            found.append(np.cos(tilt) * n + np.sin(tilt) * (np.cos(turn) * side + np.sin(turn) * up))
    return [Vector(d) for d in found]


def openness(skin, cloth, which, moves=None, bones=None):
    """For each vertex in which, the share of the ways out that neither body nor cloth blocks."""
    at, normals = (skin.at, skin.normals) if moves is None else skin.posed(moves, bones)
    cloth_at = cloth.at if moves is None else cloth.posed(moves, bones)[0]
    solid = skin.faces[skin.faces[:, 0] != skin.faces[:, 1]].astype(int)
    faces = np.vstack([solid, cloth.faces.astype(int) + len(at)])
    tree = BVHTree.FromPolygons(np.vstack([at, cloth_at]).tolist(), faces.tolist())
    out = []
    for i in which:
        ways = ways_out(normals[i])
        out.append(np.mean([tree.ray_cast(Vector(at[i]) + d * 0.0015, d, FAR)[0] is None for d in ways]))
    return np.array(out)


def main():
    source, target, *dumps = sys.argv[1:]
    glb = Glb(source)
    skin, cloth = glb.part("Skin"), glb.part("Kit")
    moves, poses = [], []
    for path in dumps:
        with open(path + ".json") as f:
            about = json.load(f)
        bones = about["bones"]
        moves.append(np.fromfile(path, np.float32).reshape(-1, len(bones), 4, 3))
        poses += about["poses"]
    moves = np.concatenate(moves)
    look = np.unique(np.linspace(0, len(moves) - 1, POSES).astype(int))
    x, y = np.abs(skin.at[:, 0]), skin.at[:, 1]
    trunk = np.flatnonzero((y > LOW) & (y < HIGH) & (x > COLLAR) & (x < WIDE))
    hidden = trunk[openness(skin, cloth, trunk) <= PEEPS]
    dropped = 0
    for turn in range(ROUNDS + 1):
        used = hidden[np.isin(hidden, skin.faces[skin.faces[:, 0] != skin.faces[:, 1]])]
        shows = np.array([openness(skin, cloth, used, moves[p], bones) > SEEN for p in look])
        count = shows.sum(axis=1)
        worst = int(count.argmax())
        print("skin showing: mean %.2f, worst %d points (%s); %d triangles removed" % (
            count.mean(), count[worst], poses[look[worst]], dropped), flush=True)
        hot = np.zeros(len(skin.at), bool)
        hot[used[shows.mean(axis=0) > SHOWS]] = True
        if turn == ROUNDS or target == "-" or not hot.any():
            break
        may_go = np.zeros(len(skin.at), bool)
        may_go[hidden] = True
        out = may_go[skin.faces].all(axis=1) & hot[skin.faces].any(axis=1) & (skin.faces[:, 0] != skin.faces[:, 1])
        if not out.any():
            break
        skin.faces[out] = skin.faces[out][:, :1]
        dropped += int(out.sum())
    if target != "-":
        with open(target, "wb") as f:
            f.write(glb.data)


if __name__ == "__main__":
    main()
