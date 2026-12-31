"""Finish a hero whose hair hangs in a long tail (Hair1..4): free the tail, tidy the nape under it.

  python finish_tail.py IN_merged.glb OUT_merged.glb

Three things only show once the tail swings, so the build at rest cannot see them:
- Its lower half was still held to 30% by the back and neck it lies on, so a swinging tail shrank and dragged.
  Now only its own bones hold it, and the hair that lies on the nape stays on the head instead of peeling off.
- The solid hair volume under the cards ended in brown flaps behind the ears, which the tail hides at rest. The
  cards cover the head without it, so it goes, and with it a second surface to draw.
- The cards ended in a straight cut line at the nape and left bare scalp behind the ears. Short fine hairs now
  grow there, sparser further out, and run up under the cards.
Run it once, after lay_tail.py and before drop_showing_skin.py. A hero without Hair bones comes out as they went in.
"""

import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../tools/art"))
from drop_showing_skin import SIZES, TYPES, Glb  # noqa: E402  (brings bpy, and mathutils with it)
from hair_math import let_go, root_chance, strand  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

STRANDS = 440
SEGMENTS = 3
LENGTH = (0.012, 0.024)  # metres
WIDTH = (0.0012, 0.0026)
LIFT = (0.0006, 0.0022)  # metres off the skin at root and tip: the cards lie higher
COLUMNS = 4  # of the strand picture
EARS = 0.028  # metres in front of the neck joint: further forward is ear and face
FROM = 0.3  # where on the strand picture they start: its roots are dark, and drew a row of dashes on the skin
NAPE = 0.03  # metres above the neck joint: nothing grows lower


def attributes(glb, primitive):
    return {k: glb.read(v) for k, v in primitive["attributes"].items()}


def head_surface(glb):
    """Skin and scalp of the head, as one set of points, normals, bones and triangles."""
    parts, first = [], 0
    for prefix in ("Skin", "Kit"):
        part = glb.part(prefix)
        near = part.at[:, 1] > part.heads["Neck"][1] + NAPE
        faces = part.faces[(part.faces[:, 0] != part.faces[:, 1]) & near[part.faces].all(axis=1)].astype(int)
        parts.append((part.at, part.normals, part.joints, part.weights, faces + first))
        first += len(part.at)
    return [np.concatenate(p) for p in zip(*parts)]


def grow(rng, surface, cards, strips, is_tail, tie, neck):
    """Short hairs round the edge of the cards at nape and ears."""
    at, normals, joints, weights, faces = surface
    solid = BVHTree.FromPolygons(at.tolist(), faces.tolist())
    lying = BVHTree.FromPolygons(cards.tolist(), strips[~is_tail[strips].any(axis=1)].tolist())
    corners = at[faces]
    size = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
    here = (corners[:, :, 2] < neck[2] + EARS).all(axis=1)
    size[~here] = 0.0
    out = []
    while len(out) < STRANDS:
        face = faces[rng.choice(len(faces), p=size / size.sum())]
        share = rng.dirichlet((1, 1, 1))
        root, normal = share @ at[face], share @ normals[face]
        normal /= np.linalg.norm(normal)
        gap = lying.find_nearest(Vector(root))[3]
        up = Vector(root + normal * 0.0005), Vector(normal), 0.02
        if solid.ray_cast(*up)[0] is not None or lying.ray_cast(*up)[0] is not None:
            continue
        if rng.random() > root_chance(gap) or root[1] > tie[1]:
            continue
        aim = tie + rng.normal(0, 0.012, 3)
        middle, side = strand(root, normal, aim, rng.uniform(*LENGTH), rng.uniform(*WIDTH), SEGMENTS, (0, 0))
        points, outward, bones, holds = [], [], [], []
        for step, p in enumerate(middle):  # lay it back on the skull, which curves away
            place, up, face, _ = solid.find_nearest(Vector(p))
            up = np.array(up) if np.array(up) @ normal > 0 else -np.array(up)
            lift = LIFT[0] + (LIFT[1] - LIFT[0]) * step / SEGMENTS
            closest = faces[face][np.linalg.norm(at[faces[face]] - p, axis=1).argmin()]
            for turn in (-1, 1):
                points.append(np.array(place) + up * lift + side * turn)
                outward.append(up)
                bones.append(joints[closest])
                holds.append(weights[closest])
        column = rng.integers(COLUMNS)
        uv = [((column + c) / COLUMNS, FROM + (1 - FROM) * s / SEGMENTS) for s in range(SEGMENTS + 1) for c in (0, 1)]
        out.append((points, outward, uv, bones, holds))
    print("%d short hairs at nape and ears" % len(out))
    return [np.concatenate([np.asarray(s[k]) for s in out]) for k in range(5)]


def ladder(count):
    """Triangles of count strands, two points a step."""
    one = [t for s in range(SEGMENTS) for t in ((2 * s, 2 * s + 1, 2 * s + 3), (2 * s, 2 * s + 3, 2 * s + 2))]
    return (np.array(one)[None] + np.arange(count)[:, None, None] * 2 * (SEGMENTS + 1)).reshape(-1, 3)


def save(glb, replaced, path):
    """Write the model with some accessors' contents replaced and whatever nothing uses any more left out."""
    doc = glb.json
    used = set()
    for mesh in doc["meshes"]:
        for p in mesh["primitives"]:
            used |= {p["indices"], *p["attributes"].values()}
    used |= {s["inverseBindMatrices"] for s in doc["skins"]}
    if doc.get("animations"):
        raise SystemExit("a hero glb has no clips of its own")
    body, views, accessors, new = bytearray(), [], [], {}

    def add(data, old):
        view = {k: v for k, v in old.items() if k in ("target",)}
        views.append({"buffer": 0, "byteOffset": len(body), "byteLength": len(data), **view})
        body.extend(data + b"\0" * (-len(data) % 4))
        return len(views) - 1

    for i in sorted(used):
        a = dict(doc["accessors"][i])
        data = replaced.get(i, None)
        if data is None:
            data = glb.read(i)
        kind = TYPES[a["componentType"]]
        data = np.asarray(data, kind).reshape(-1, SIZES[a["type"]])
        a["bufferView"] = add(data.tobytes(), doc["bufferViews"][doc["accessors"][i]["bufferView"]])
        a["count"] = len(data)
        a.pop("byteOffset", None)
        if "min" in a:
            a["min"], a["max"] = data.min(axis=0).tolist(), data.max(axis=0).tolist()
        new[i] = len(accessors)
        accessors.append(a)
    for image in doc["images"]:
        old = doc["bufferViews"][image["bufferView"]]
        start = glb.start + old.get("byteOffset", 0)
        image["bufferView"] = add(bytes(glb.data[start : start + old["byteLength"]]), old)
    for mesh in doc["meshes"]:
        for p in mesh["primitives"]:
            p["indices"] = new[p["indices"]]
            p["attributes"] = {k: new[v] for k, v in p["attributes"].items()}
    for s in doc["skins"]:
        s["inverseBindMatrices"] = new[s["inverseBindMatrices"]]
    doc.update(bufferViews=views, accessors=accessors, buffers=[{"byteLength": len(body)}])
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(body)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text)
        f.write(struct.pack("<I4s", len(body), b"BIN\0") + body)


def main():
    source, target = sys.argv[1:]
    glb = Glb(source)
    heads = glb.part("Skin").heads
    if "Hair1" not in heads:
        with open(target, "wb") as f:
            f.write(glb.data)
        return
    node = next(n for n in glb.json["nodes"] if n.get("name") == "Head_Hair")
    mesh = glb.json["meshes"][node["mesh"]]
    names = {id(p): glb.json["materials"][p["material"]]["name"] for p in mesh["primitives"]}
    volume = [p for p in mesh["primitives"] if not names[id(p)].startswith("HairCards")]
    if not volume:
        raise SystemExit("this hero's tail is finished already")
    mesh["primitives"] = [p for p in mesh["primitives"] if p not in volume]
    cards = mesh["primitives"][0]
    a = attributes(glb, cards)
    bones = glb.part("Skin").names
    tie = heads["Hair1"]
    surface = head_surface(glb)
    skull = BVHTree.FromPolygons(surface[0].tolist(), surface[4].tolist())
    gaps = np.array([skull.find_nearest(Vector(p))[3] for p in a["POSITION"]])
    joints, weights = let_go(a["JOINTS_0"].astype(int), a["WEIGHTS_0"], bones, a["POSITION"][:, 1], gaps, tie[1])
    is_tail = (np.char.startswith(np.array(bones), "Hair")[joints] * weights).sum(axis=1) > 0.5
    strips = glb.read(cards["indices"]).reshape(-1, 3).astype(int)
    new = grow(np.random.default_rng(11), surface, a["POSITION"], strips, is_tail, tie.astype(float), heads["Neck"])
    order = ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")
    a["JOINTS_0"], a["WEIGHTS_0"] = joints, weights
    replaced = {cards["attributes"][k]: np.concatenate([a[k], n]) for k, n in zip(order, new)}
    first = len(a["POSITION"])
    more = ladder(len(new[0]) // (2 * (SEGMENTS + 1))) + first
    if more.max() > 65535:
        raise SystemExit("too many points for 16 bit triangles")
    replaced[cards["indices"]] = np.concatenate([strips, more])
    save(glb, replaced, target)


if __name__ == "__main__":
    main()
