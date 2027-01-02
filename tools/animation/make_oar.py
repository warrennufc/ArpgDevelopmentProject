"""Builds the chaser's weapon, a long broken oar (plain Python, no Blender).

    python tools/animation/make_oar.py assets/models/mobs/oar.glb

PLACEHOLDER for Art: a simple original mesh with vertex colours. The blade points along +Y, its flat
faces look along Z, and the origin is in the middle of the shaft where the right hand holds it, so
the `weapon_grip` of the clips is the whole transform under the hand bone.
"""
import math
import random
import struct
import sys

import glb_clips

GRIP = 0.40  # metres from the butt to the middle of the right hand
LENGTH = 1.92
SIDES = 10
# Distance from the butt, half width, half thickness, and a shade for the wood.
SHAFT = [(0.0, 0.021, 0.021), (0.012, 0.026, 0.026), (0.06, 0.026, 0.026), (0.075, 0.019, 0.019),
         (0.33, 0.0185, 0.0185), (0.60, 0.0195, 0.0195), (0.64, 0.024, 0.024), (0.67, 0.0235, 0.0235),
         (0.80, 0.024, 0.024), (0.83, 0.0205, 0.0205), (1.12, 0.022, 0.021)]
BLADE = [(1.20, 0.034, 0.021), (1.28, 0.066, 0.017), (1.38, 0.078, 0.014), (1.50, 0.081, 0.012), (1.60, 0.082, 0.011)]
# The broken end: across the blade from -1 to 1, how far each splinter reaches from the butt.
BREAK = [(-1.0, 1.62), (-0.65, 1.66), (-0.45, 1.64), (-0.1, 1.72), (0.12, 1.70), (0.45, LENGTH), (0.66, 1.81),
         (0.85, 1.84), (1.0, 1.76)]
WOOD, DARK, PALE, WEED = (0.52, 0.44, 0.33), (0.36, 0.31, 0.25), (0.66, 0.57, 0.43), (0.12, 0.17, 0.11)


def ring(y, wide, thick, sides=SIDES):
    """An oval round the shaft; a wide one flattens into the blade."""
    return [(wide * math.cos(a), y - GRIP, thick * math.sin(a))
            for a in (2 * math.pi * k / sides for k in range(sides))]


def shade(rng, y, edge=0.0):
    """The wood at this distance from the butt: dark where hands and water were, with a grain."""
    wet = min(1.0, max(0.0, (y - 1.05) / 0.5))
    rag = 0.63 < y < 0.81
    base = WEED if rag else [w + (d - w) * (0.55 * wet) for w, d in zip(WOOD, DARK)]
    grain = rng.uniform(0.93, 1.07) * (1.0 + edge)
    return tuple(min(1.0, c * grain) for c in base)


def triangles():
    """[(three points, three colours)] of the whole oar."""
    rng = random.Random(7)
    out = []
    rings = [(y, ring(y, w, t)) for y, w, t in SHAFT + BLADE]
    colours = [[shade(rng, y) for _ in points] for y, points in rings]

    def quad(a, b, c, d, ca, cb, cc, cd):
        out.append(((a, b, c), (ca, cb, cc)))
        out.append(((a, c, d), (ca, cc, cd)))

    for (_, low), (_, high), cl, ch in zip(rings, rings[1:], colours, colours[1:]):
        for k in range(SIDES):
            j = (k + 1) % SIDES
            quad(low[k], high[k], high[j], low[j], cl[k], ch[k], ch[j], cl[j])
    butt, middle = rings[0][1], (0.0, -GRIP, 0.0)
    for k in range(SIDES):
        out.append(((middle, butt[k], butt[(k + 1) % SIDES]), (DARK,) * 3))
    # the splintered end: a front and a back sheet that meet in the jagged edge
    y, wide, thick = BLADE[-1]
    for face in (1, -1):
        foot = [(x * wide, y - GRIP, face * thick * math.sqrt(max(0.0, 1 - x * x))) for x, _ in BREAK]
        tips = [(x * wide * 0.97, top - GRIP, 0.0) for x, top in BREAK]
        for k in range(len(BREAK) - 1):
            a, b, c, d = foot[k], tips[k], tips[k + 1], foot[k + 1]
            worn = shade(rng, y)
            tri = [((a, b, c), (worn, PALE, PALE)), ((a, c, d), (worn, PALE, worn))]
            out.extend(t if face < 0 else ((t[0][0], t[0][2], t[0][1]), (t[1][0], t[1][2], t[1][1])) for t in tri)
    return out


def normal(a, b, c):
    u, v = [q - p for p, q in zip(a, b)], [q - p for p, q in zip(a, c)]
    n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
    size = math.sqrt(sum(x * x for x in n))
    return tuple(x / size for x in n) if size > 1e-12 else None


def document():
    """(glTF document, buffer) of the oar, flat shaded."""
    places, normals, colours = [], [], []
    for points, paint in triangles():
        n = normal(*points)
        if n is None:
            continue
        for p, c in zip(points, paint):
            places.append(p)
            normals.append(n)
            colours.append(c + (1.0,))
    buffer, views, accessors = bytearray(), [], []
    for rows, kind in ((places, "VEC3"), (normals, "VEC3"), (colours, "VEC4")):
        raw = b"".join(struct.pack(f"<{len(r)}f", *r) for r in rows)
        views.append({"buffer": 0, "byteOffset": len(buffer), "byteLength": len(raw), "target": 34962})
        accessors.append({"bufferView": len(views) - 1, "componentType": 5126, "count": len(rows), "type": kind})
        buffer.extend(raw)
    accessors[0].update(min=[min(p[i] for p in places) for i in range(3)],
                        max=[max(p[i] for p in places) for i in range(3)])
    doc = {
        "asset": {"version": "2.0", "generator": "Emberfall make_oar.py"}, "scene": 0,
        "scenes": [{"nodes": [0]}], "nodes": [{"name": "Oar", "mesh": 0}],
        "meshes": [{"name": "Oar", "primitives": [
            {"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "material": 0}]}],
        "materials": [{"name": "WetWood", "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.75}}],
        "accessors": accessors, "bufferViews": views}
    return doc, buffer


if __name__ == "__main__":
    made, data = document()
    glb_clips.write_glb(sys.argv[1], made, data)
    print("wrote", sys.argv[1], made["accessors"][0]["count"] // 3, "triangles")
