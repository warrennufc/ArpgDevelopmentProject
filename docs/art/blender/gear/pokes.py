"""Does anything come through a worn piece in the game's own poses?

  python pokes.py HERO.glb PIECE.glb POSES.bin [POSES ...]

POSES comes from ../../godot_check/dump_poses.gd, with drape=1 for a piece marked heavy_skirt. Counts, pose by pose, the points of skin and clothes that the
piece covers at rest (it lies within REACH outside them) and that in the pose have nothing of it outside them
but have it more than PROUD, up to FAR, behind them.
Points near an open edge don't count: there the piece ends, and cloth may slide past it.
If the piece has a covers picture (covers.py), what it presses flat in the game is pressed flat here too.
"""
import json
import os
import sys

import bpy  # noqa: F401  (mathutils comes with it)
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from covers import gone, pressed  # noqa: E402
from drop_showing_skin import Glb, Part  # noqa: E402

REACH, PROUD, EDGE = 0.10, 0.001, 0.02
FAR = 0.25  # a raised thigh can stand this far out in front of a skirt it came through
POSES = 60


def piece_of(path):
    glb = Glb(path)
    node = next(n for n in glb.json["nodes"] if "mesh" in n and "skin" in n)
    skin = glb.json["skins"][node["skin"]]
    binds = glb.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4)
    names = [glb.json["nodes"][j]["name"] for j in skin["joints"]]
    heads = {n: np.linalg.inv(b.T)[:3, 3] for n, b in zip(names, binds)}
    return Part(glb, glb.json["meshes"][node["mesh"]]["primitives"][0], names, heads)


def tree_of(part, at):
    return BVHTree.FromPolygons(at.tolist(), part.faces.astype(int).tolist())


def covered_by(piece, tree, part, edge):
    """The points of PART that lie under the piece at rest, at least EDGE away from where it ends."""
    near = np.flatnonzero((part.at > piece.at.min(0) - 0.02).all(1) & (part.at < piece.at.max(0) + 0.02).all(1))
    near = near[np.isin(near, part.faces[part.faces[:, 0] != part.faces[:, 1]])]
    covered = []
    for i in near:
        n = Vector(part.normals[i])
        hit = tree.ray_cast(Vector(part.at[i]) + n * 0.0003, n, REACH)
        ways = [hit[1] is not None and hit[1].dot(n) > 0.2]
        side = n.orthogonal().normalized()
        for turn in (side, -side, n.cross(side), -n.cross(side)):  # well inside, not at an edge
            ways.append(tree.ray_cast(Vector(part.at[i]) + turn * edge + n * 0.0003, n, REACH + edge)[0] is not None)
        if all(ways):
            covered.append(i)
    return covered


def main():
    hero, piece = Glb(sys.argv[1]), piece_of(sys.argv[2])
    tree = tree_of(piece, piece.at)
    moves, poses = [], []
    for path in sys.argv[3:]:
        with open(path + ".json") as f:
            about = json.load(f)
        bones = about["bones"]
        moves.append(np.fromfile(path, np.float32).reshape(-1, len(bones), 4, 3))
        poses += about["poses"]
    moves = np.concatenate(moves)
    look = np.unique(np.linspace(0, len(moves) - 1, POSES).astype(int))
    for kind in ("Skin", "Kit"):
        part = hero.part(kind)
        left_out = gone(sys.argv[2], part, kind)
        covered = [i for i in covered_by(piece, tree, part, EDGE) if not left_out[i]]
        flat = pressed(sys.argv[2], part, kind)
        out = []
        for p in look:
            at, normals = part.posed(moves[p], bones)
            at = at - normals * flat[:, None]
            worn = tree_of(piece, piece.posed(moves[p], bones)[0])
            deep = []
            for i in covered:
                n, spot = Vector(normals[i]), Vector(at[i])
                under = worn.ray_cast(spot, n, FAR)[0] is not None
                back = worn.ray_cast(spot, -n, FAR)
                through = not under and back[0] is not None and back[1].dot(n) > 0.2
                deep.append(back[3] if through else 0.0)
            out.append(deep)
        out = np.array(out)
        count = (out > PROUD).sum(1)
        worst = int(count.argmax())
        print("%s: %d points covered; through it %.1f a pose, worst %d (%s), furthest %.1f mm" % (
            kind, len(covered), count.mean(), count[worst], poses[look[worst]], 1000 * out.max()))
        often = (out > PROUD).mean(0)
        for k in np.argsort(-often)[:6]:
            if often[k] > 0.02:
                print("   at", part.at[covered[k]].round(3), "in %.0f%% of poses" % (100 * often[k]))
    hem(hero, piece, moves, poses, look, bones)


def hem(hero, piece, moves, poses, look, bones):
    """How far the lower edge lifts off what it lies on, against how it lies at rest."""
    y = piece.at[:, 1]
    corners = np.unique(np.round(piece.at, 5), axis=0, return_inverse=True)[1].ravel()[piece.faces]
    pairs = np.sort(np.vstack([corners[:, [0, 1]], corners[:, [1, 2]], corners[:, [2, 0]]]), axis=1)
    found, count = np.unique(pairs, axis=0, return_counts=True)
    open_edge = np.isin(np.unique(np.round(piece.at, 5), axis=0, return_inverse=True)[1].ravel(), found[count == 1])
    edge = np.flatnonzero(open_edge & (y < piece.heads["Neck"][1]))
    parts = [hero.part("Skin"), hero.part("Kit")]

    def off(pose):
        first, at, faces = 0, [], []
        for part in parts:
            at.append(part.at if pose is None else part.posed(pose, bones)[0])
            solid = part.faces[part.faces[:, 0] != part.faces[:, 1]].astype(int)
            faces.append(solid + first)
            first += len(at[-1])
        tree = BVHTree.FromPolygons(np.vstack(at).tolist(), np.vstack(faces).tolist())
        worn = piece.at if pose is None else piece.posed(pose, bones)[0]
        return np.array([tree.find_nearest(Vector(worn[i]))[3] for i in edge])

    lifted = np.array([off(moves[p]) for p in look[::3]]) - off(None)
    worst = int(lifted.max(1).argmax())
    print("Hem: lifts %.1f mm on average, worst %.0f mm (%s)" % (
        1000 * np.clip(lifted, 0, None).mean(), 1000 * lifted.max(), poses[look[::3][worst]]))


if __name__ == "__main__":
    main()
