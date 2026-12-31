"""Remove the bits of skin and of lining that come through a hero's clothes in the game's own poses.

  python drop_showing_skin.py IN_merged.glb OUT_merged.glb POSES.bin [MORE_POSES.bin ...]

POSES comes from ../godot_check/dump_poses.gd: every bone as the game draws it, through every clip.
Skin on the trunk, shoulders and thighs that nothing can see at rest has no business showing later. Where it does
in more than SHOWS of the poses, its triangles go; the cloth has an inside, so what shows instead is cloth.
Cloth is thick, with an outside and a lining 5 mm in, and where it folds the lining cuts out through the
outside as a thin dark slit. Lining on the trunk, shoulders and trouser legs that ever does so goes too; the outside behind it
closes the slit. Only triangle lists change (removed ones become empty), so textures and weights stay byte
for byte the same. Last step of a hero build, after half_joints.py. With OUT = "-" it only measures.
"""

import json
import struct
import sys

import bpy  # noqa: F401  (mathutils comes with it)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Heights are the soldier's; fit() brings them to a shorter hero.
LOW, HIGH, WIDE = 1.0, 1.62, 0.42  # metres: hips to neck, and out to the sleeve hems
LEG = (0.47, 0.95)  # metres: well inside the trouser legs' mouths, up to where the shirt's tail hangs
LEG_LINING = 0.54  # metres: lower down, a bent knee shows the lining in the leg's mouth, and a hole there too
COLLAR = 0.12  # metres either side of the middle: skin at the open collar may show, a hole there may not
CHEST = 1.36  # metres: below this nobody sees in at the collar, so the lining may go in the middle too
SLEEVE = 0.25  # metres out: further on the arm shows in the sleeve's mouth, where a hole would show too
MOUTH = 0.2  # metres out: further on, the sleeve's own lining shows in its mouth
SHOWS = 0.01  # share of the poses
SEEN = 0.08  # share of the directions out from the skin that must be open
PEEPS = 0.2  # skin at rest just inside a hem may be seen this much and still count as covered
FAR = 0.6  # metres: nothing hides him from further away than his own arms
LAYERS = 0.012  # metres: a lining that has cut through its own outside is this close in front of it
HIS = {"LeftLowerLeg": 0.532, "Hips": 0.992, "Head": 1.686}  # metres: the soldier's joints those heights go with
ROUNDS = 4
POSES = 160  # most poses looked at, spread evenly
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
LIMBS = [("Hips", "UpperChest"), ("UpperChest", "Neck")]  # the middle of the body, which a lining faces
for _s in ("Left", "Right"):
    LIMBS += [("UpperChest", _s + "UpperArm"), (_s + "UpperArm", _s + "LowerArm")]
    LIMBS += [(_s + "UpperLeg", _s + "LowerLeg"), (_s + "LowerLeg", _s + "Foot")]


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
                names = [self.json["nodes"][j]["name"] for j in joints]
                binds = self.read(self.json["skins"][node["skin"]]["inverseBindMatrices"]).reshape(-1, 4, 4)
                heads = {n: np.linalg.inv(b.T)[:3, 3] for n, b in zip(names, binds)}
                return Part(self, p, names, heads)
        raise SystemExit("no %s surface on Character" % prefix)


class Part:
    def __init__(self, glb, primitive, joints, heads):
        attributes = primitive["attributes"]
        self.at = glb.read(attributes["POSITION"])
        self.normals = glb.read(attributes["NORMAL"])
        self.uv = glb.read(attributes["TEXCOORD_0"])
        self.joints = glb.read(attributes["JOINTS_0"]).astype(int)
        weights = glb.read(attributes["WEIGHTS_0"])
        full = 1.0 if weights.dtype == np.float32 else float(np.iinfo(weights.dtype).max)
        self.weights = weights / full
        self.names = joints
        self.heads = heads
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


def lining_of(cloth, garment):
    """The triangles of shirt and trousers that face the middle of the body and hardly see out, at rest."""
    tree = BVHTree.FromPolygons(cloth.at.tolist(), cloth.faces.astype(int).tolist())
    middles, normals = middles_and_normals(cloth.at, cloth.faces)
    nearest, inward = np.full(len(middles), np.inf), np.zeros(middles.shape)
    for a, b in LIMBS:
        a, b = cloth.heads[a], cloth.heads[b]
        along = np.clip((middles - a) @ (b - a) / ((b - a) @ (b - a)), 0.0, 1.0)
        to = a + along[:, None] * (b - a) - middles
        away = np.linalg.norm(to, axis=1)
        closer = away < nearest
        nearest[closer], inward[closer] = away[closer], (to / np.maximum(away, 1e-9)[:, None])[closer]
    x, y = np.abs(middles[:, 0]), middles[:, 1]
    here = (y > LOW) & (y < HIGH) & ((x > COLLAR) | (y < CHEST)) & (x < MOUTH)
    here |= legs_of(cloth, garment) & (y > LEG_LINING) & (y < LEG[1])
    lining = np.flatnonzero(here & ((normals * inward).sum(axis=1) > 0.5))
    blind = []
    for i in lining:
        ways = ways_out(normals[i])
        sees = np.mean([tree.ray_cast(Vector(middles[i]) + d * 0.0005, d, FAR)[0] is None for d in ways])
        blind.append(sees <= PEEPS + 0.05)  # some has cut through at rest already
    return lining[blind]


def fit(heads):
    """Move the heights to this hero's own knees, hips and head. The shieldmaiden's knee lay below them."""
    global LOW, HIGH, CHEST, LEG, LEG_LINING
    knee, hips, head = (heads[n][1] / HIS[n] for n in ("LeftLowerLeg", "Hips", "Head"))
    LOW, HIGH, CHEST, LEG = LOW * hips, HIGH * head, CHEST * head, (LEG[0] * knee, LEG[1] * hips)
    LEG_LINING *= knee


def middles_and_normals(at, faces):
    corners = at[faces]
    normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    return corners.mean(axis=1), normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)


def garments(cloth):
    """A number for each triangle: the same for all that hang together."""
    _, place = np.unique(np.round(cloth.at, 5), axis=0, return_inverse=True)
    corners = place.ravel()[cloth.faces]
    mark = np.arange(corners.max() + 1)
    while True:
        low = mark[corners].min(axis=1)
        new = mark.copy()
        np.minimum.at(new, corners.ravel(), np.repeat(low, 3))
        if (new == mark).all():
            return mark[corners[:, 0]]
        mark = new


def legs_of(cloth, garment):
    """Which triangles are the trousers': the one garment that reaches from the hips to below the knees."""
    knee, hips = cloth.heads["LeftLowerLeg"][1], cloth.heads["Hips"][1]
    out = np.zeros(len(garment), bool)
    for k in np.unique(garment):
        y = cloth.at[cloth.faces[garment == k], 1]
        out[garment == k] = y.min() < knee and y.max() > hips
    return out


def cut_through(cloth, lining, garment, moves, bones):
    """Which of the lining's triangles have the outside of their own garment just behind them in this pose."""
    hidden = np.zeros(len(cloth.faces), bool)
    hidden[lining] = True
    at = cloth.posed(moves, bones)[0]
    tree = BVHTree.FromPolygons(at.tolist(), cloth.faces.astype(int).tolist())
    corners = at[cloth.faces[lining]]
    normals = middles_and_normals(at, cloth.faces[lining])[1]
    spots = np.einsum("sc,ncd->nsd", [[1 / 3] * 3, [0.8, 0.1, 0.1], [0.1, 0.8, 0.1], [0.1, 0.1, 0.8]], corners)
    through = np.zeros(len(lining), bool)
    for i, inward in enumerate(normals):
        d = Vector(inward)
        for spot in spots[i]:
            _, normal, face, _ = tree.ray_cast(Vector(spot) + d * 0.0001, d, LAYERS)
            own = face is not None and not hidden[face] and garment[face] == garment[lining[i]]
            if own and normal.dot(d) < -0.3:
                through[i] = True
                break
    return through


def main():
    source, target, *dumps = sys.argv[1:]
    glb = Glb(source)
    skin, cloth = glb.part("Skin"), glb.part("Kit")
    fit(skin.heads)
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
    trunk = (y > LOW) & (y < HIGH) & (x > COLLAR) & (x < WIDE)
    hands = np.array(["Arm" in n or "Hand" in n for n in skin.names])
    thighs = (y > LEG[0]) & (y < LEG[1]) & ((skin.weights * hands[skin.joints]).sum(axis=1) < 0.01)
    trunk = np.flatnonzero(trunk | thighs)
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
        may_go[hidden[x[hidden] < SLEEVE]] = True
        out = may_go[skin.faces].all(axis=1) & hot[skin.faces].any(axis=1) & (skin.faces[:, 0] != skin.faces[:, 1])
        if not out.any():
            break
        skin.faces[out] = skin.faces[out][:, :1]
        dropped += int(out.sum())
    garment = garments(cloth)
    lining = lining_of(cloth, garment)
    through = np.array([cut_through(cloth, lining, garment, moves[p], bones) for p in look])
    print("lining cutting through: mean %.1f of %d triangles a pose, worst %d (%s)" % (
        through.sum(axis=1).mean(), len(lining), through.sum(axis=1).max(), poses[look[through.sum(axis=1).argmax()]]))
    if target != "-":
        gone = lining[through.any(axis=0)]
        cloth.faces[gone] = cloth.faces[gone][:, :1]
        print("%d triangles of lining removed" % len(gone))
        with open(target, "wb") as f:
            f.write(glb.data)


if __name__ == "__main__":
    main()
