"""Grow short hairs over the bare scalp at the front of a tied hairstyle.

  python finish_hairline.py IN.glb OUT.glb

The long cards start a little behind the edge of the scalp and their roots are thin, so at the middle of the
forehead the pale scalp and its cut rim showed between them once the head went back. Short hairs now start just in
front of the rim, unevenly, and run back under the cards. They cover the bare places first, then thicken the rim until
the hero reaches her triangle ceiling. Run it once, after finish_tail.py. A hero without Hair bones comes out as
they went in.
"""

import io
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../tools/art"))
from drop_showing_skin import Glb  # noqa: E402  (brings bpy, and mathutils with it)
from finish_tail import SEGMENTS, attributes, head_surface, ladder, save  # noqa: E402
from hair_math import strand, under  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from PIL import Image  # noqa: E402

CEILING = 110_000  # triangles a hero
MARK = "FrontHairs"  # left on the mesh, so a second run stops
WIDE = 0.05  # metres either side of the middle
FRONT = 0.09  # metres in front of the head joint
SPOTS = 6000  # places looked at on the scalp
LENGTH = (0.016, 0.028)  # metres
WIDTH = (0.0022, 0.0042)
TAPER = (0.15, 0.75, 1.0, 0.9)  # share of the width at each step: a full-width root ends like a picket fence
AHEAD = (0.002, 0.008)  # metres the root lies in front of the bare spot
RIM = 0.005  # metres: a bare spot this close to the scalp's front edge gets a second coat
LIFT = (0.0008, 0.002)  # metres off the skin at root and tip
COLUMNS = 4  # of the strand picture
FROM = 0.3  # where on the strand picture they start: its roots are dark
SOLID = 0.4  # the strand picture's alpha cut


def alpha_of(glb, material):
    texture = glb.json["materials"][material]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    image = glb.json["images"][glb.json["textures"][texture]["source"]]
    view = glb.json["bufferViews"][image["bufferView"]]
    start = glb.start + view.get("byteOffset", 0)
    return np.asarray(Image.open(io.BytesIO(glb.data[start : start + view["byteLength"]])).convert("RGBA"))[:, :, 3]


def hidden(spot, normal, tree, at, uv, strips, alpha):
    """Whether a card covers this spot where its picture is solid."""
    origin, way = Vector(spot + normal * 0.0003), Vector(normal)
    for _ in range(12):
        place, _, face, _ = tree.ray_cast(origin, way, 0.05)
        if place is None:
            return False
        a, b, c = at[strips[face]].astype(float)
        share = np.linalg.lstsq(np.stack([b - a, c - a], axis=1), np.array(place) - a, rcond=None)[0]
        u, v = (1 - share.sum()) * uv[strips[face][0]] + share @ uv[strips[face][1:]]
        height, width = alpha.shape
        if alpha[int(v % 1 * height) % height, int(u % 1 * width) % width] / 255 > SOLID:
            return True
        origin = place + way * 0.0001
    return True


def bare_spots(rng, scalp, head, card, alpha):
    """Places and normals at the front of the scalp that show between the cards."""
    at, uv, strips = card
    corners = scalp.at[scalp.faces].astype(float)
    here = (np.abs(corners[:, :, 0]) < WIDE).all(axis=1) & (corners[:, :, 2] > head[2] + FRONT).all(axis=1)
    here &= (corners[:, :, 1] > head[1]).all(axis=1)
    faces, corners = scalp.faces[here].astype(int), corners[here]
    cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    size = np.linalg.norm(cross, axis=1)
    pick = rng.choice(len(faces), SPOTS, p=size / size.sum())
    share = rng.dirichlet((1, 1, 1), SPOTS)
    spots = np.einsum("ns,nsd->nd", share, corners[pick])
    normals = np.einsum("ns,nsd->nd", share, scalp.normals[faces[pick]].astype(float))
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    tree = BVHTree.FromPolygons(at.tolist(), strips.tolist())
    bare = np.array([not hidden(s, n, tree, at, uv, strips, alpha) for s, n in zip(spots, normals)])
    print("%d of %d places on the front scalp are bare" % (bare.sum(), SPOTS))
    return spots[bare], normals[bare]


def grow(rng, spots, normals, surface, scalp, most):
    at, _, joints, weights, faces = surface
    solid = BVHTree.FromPolygons(at.tolist(), faces.tolist())
    tie = scalp.heads["Hair1"].astype(float)
    left = np.ones(len(spots), bool)
    backs = tie - spots
    backs -= normals * (backs * normals).sum(axis=1, keepdims=True)
    backs /= np.linalg.norm(backs, axis=1, keepdims=True)
    shell = BVHTree.FromPolygons(scalp.at.tolist(), scalp.faces.astype(int).tolist())
    rim = np.array([shell.find_nearest(Vector(p))[3] > RIM / 2 for p in spots - backs * RIM])
    out = []
    while len(out) < most:
        if not left.any():  # covered once: what the ceiling leaves goes on the scalp's cut edge
            left[:] = rim
        i = rng.choice(np.flatnonzero(left))
        aim = tie + rng.normal(0, 0.02, 3)
        back = aim - spots[i]
        back -= normals[i] * (back @ normals[i])
        root = spots[i] - back / np.linalg.norm(back) * rng.uniform(*AHEAD)
        length, width = rng.uniform(*LENGTH), rng.uniform(*WIDTH)
        middle, side = strand(root, normals[i], aim, length, width, SEGMENTS, (0, 0))
        points, outward, bones, holds = [], [], [], []
        for step, p in enumerate(middle):  # lay it on the skull, which curves away
            place, up, face, _ = solid.find_nearest(Vector(p))
            up = np.array(up) if np.array(up) @ normals[i] > 0 else -np.array(up)
            lift = LIFT[0] + (LIFT[1] - LIFT[0]) * step / SEGMENTS
            closest = faces[face][np.linalg.norm(at[faces[face]] - p, axis=1).argmin()]
            for turn in (-1, 1):
                points.append(np.array(place) + up * lift + side * TAPER[step] * turn)
                outward.append(up)
                bones.append(joints[closest])
                holds.append(weights[closest])
        left &= ~under(spots, middle, width * 0.3)
        left[i] = False
        column = rng.integers(COLUMNS)
        uv = [((column + c) / COLUMNS, FROM + (1 - FROM) * s / SEGMENTS) for s in range(SEGMENTS + 1) for c in (0, 1)]
        out.append((points, outward, uv, bones, holds))
    print("%d short hairs at the front" % len(out))
    return [np.concatenate([np.asarray(s[k]) for s in out]) for k in range(5)]


def main():
    source, target = sys.argv[1:]
    glb = Glb(source)
    scalp = glb.part("Kit")
    if "Hair1" not in scalp.heads:
        with open(target, "wb") as f:
            f.write(glb.data)
        return
    node = next(n for n in glb.json["nodes"] if n.get("name") == "Head_Hair")
    mesh = glb.json["meshes"][node["mesh"]]
    if mesh.get("extras", {}).get(MARK):
        raise SystemExit("this hero's hairline is finished already")
    mesh.setdefault("extras", {})[MARK] = True
    cards = mesh["primitives"][0]
    a = attributes(glb, cards)
    strips = glb.read(cards["indices"]).reshape(-1, 3).astype(int)
    have = sum(glb.json["accessors"][p["indices"]]["count"] // 3 for m in glb.json["meshes"] for p in m["primitives"])
    rng = np.random.default_rng(7)
    card = a["POSITION"], a["TEXCOORD_0"], strips
    spots, normals = bare_spots(rng, scalp, scalp.heads["Head"], card, alpha_of(glb, cards["material"]))
    most = (CEILING - have) // (2 * SEGMENTS)
    new = grow(rng, spots, normals, head_surface(glb), scalp, most)
    order = ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")
    replaced = {cards["attributes"][k]: np.concatenate([a[k], n]) for k, n in zip(order, new)}
    more = ladder(len(new[0]) // (2 * (SEGMENTS + 1))) + len(a["POSITION"])
    if more.max() > 65535:  # past what 16 bit triangle lists can count to
        glb.json["accessors"][cards["indices"]]["componentType"] = 5125
    replaced[cards["indices"]] = np.concatenate([strips, more])
    save(glb, replaced, target)


if __name__ == "__main__":
    main()
