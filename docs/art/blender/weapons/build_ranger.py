"""The Ranger's band 2 weapons: the Ash Bow and the Bone Skean. python build_ranger.py OUT_DIR

Sizes, sockets and plain places: docs/design/gear/weapons.md. Both shapes come from the numbers below.
The bow carries two blend shapes, draw_half and draw_full. The string keeps its length in both, and the nocking
point runs straight back, so for a draw P from 0 to 1 a game sets
half = 1 - abs(2 P - 1), full = max(0, 2 P - 1), and the string hand is P * DRAW behind grip_off.
"""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import forge  # noqa: E402
from forge import smooth  # noqa: E402

noise = forge.mail_paint.noise

# The bow: the middle of the stave stands at MID, and the string lies on the +Y side.
MID, HALF = 0.74, 0.7385
STIFF = 0.065  # from the middle, the length that never bends
TIP_BACK = 0.1255  # how far behind the grip the middle of each tip lies when strung
STRING_Y, STRING_R = 0.1240, 0.0025
NOCK = 0.026  # from the tip down to the string's loop
DRAW = 0.48  # how far the nocking point comes back at full draw
WRAP = 0.06  # half the wrap's length
# One section of the stave, as parts of its width and depth: a broad flat back (-Y) and a narrower rounded belly.
SECTION = [(0.5, -0.1), (0.42, 0.24), (0.18, 0.5), (-0.18, 0.5), (-0.42, 0.24), (-0.5, -0.1), (-0.34, -0.5), (0.34, -0.5)]


def limb(bend):
    """The middle line of the upper half at 741 steps: how far behind the grip, how far up, and its lean."""
    s = np.linspace(0, 1, 741)
    lean = bend * np.clip(s - STIFF, 0, None) / (1 - STIFF)
    step = s[1]
    back = np.concatenate([[0], np.cumsum(np.sin((lean[1:] + lean[:-1]) / 2) * step)])
    up = np.concatenate([[0], np.cumsum(np.cos((lean[1:] + lean[:-1]) / 2) * step)])
    return s, back, up, lean


def strung():
    """The bend that puts the tip TIP_BACK behind the grip, and the limb's length that then reaches HALF."""
    low, high = 0.0, 1.5
    for _ in range(50):
        bend = (low + high) / 2
        _, back, up, _ = limb(bend)
        low, high = (bend, high) if back[-1] / up[-1] < TIP_BACK / HALF else (low, bend)
    return bend, HALF / up[-1]


REST, LENGTH = strung()


def along(bend, s):
    """(back, up, lean) of the middle line S metres from the middle."""
    steps, back, up, lean = limb(bend)
    s = np.asarray(s, float) / LENGTH
    return np.interp(s, steps, back) * LENGTH, np.interp(s, steps, up) * LENGTH, np.interp(s, steps, lean)


def on_limb(bend, s, out):
    """The point OUT metres to the string's side of the middle line, as (back, up)."""
    back, up, lean = along(bend, s)
    return back + out * np.cos(lean), up - out * np.sin(lean)


def off_limb(back, up):
    """The other way, for the strung bow: how far along the limb a point lies, and how far to the string's side."""
    s = np.linspace(0, LENGTH, 1481)
    b, u, lean = along(REST, s)
    best = np.concatenate([np.argmin((p[:, None] - b) ** 2 + (q[:, None] - u) ** 2, 1)
                           for p, q in zip(np.array_split(back, len(back) // 4000 + 1), np.array_split(up, len(up) // 4000 + 1))])
    t, (db, du) = lean[best], (back - b[best], up - u[best])
    return s[best] + db * np.sin(t) + du * np.cos(t), db * np.cos(t) - du * np.sin(t)


def girth(s):
    """Width and depth of the stave, S metres from its middle."""
    part = np.clip(np.asarray(s, float) / LENGTH, 0, 1)
    width = 0.032 - 0.016 * smooth(0.0, 1.0, part * 0.5) * 2
    hidden = 1 - smooth(WRAP - 0.003, WRAP + 0.002, s)  # thinner under the wrap, which then stands barely proud
    return width - 0.008 * hidden, 0.027 - 0.013 * part - 0.007 * hidden


def bow_shape():
    shape = forge.Shape()
    some = [0.056, 0.0625, 0.13, 0.20, 0.27, 0.34, 0.41, 0.48, 0.55, 0.62, LENGTH - 0.036]
    rings = []
    for sign in (-1, 1):
        half = []
        for s in some + [LENGTH - 0.030, LENGTH - 0.021, LENGTH - 0.015, LENGTH]:
            width, depth = girth(s)
            if abs(s - LENGTH + NOCK) < 0.006:  # the groove the loop sits in
                width, depth = width * 0.80, depth * 0.88
            if s == LENGTH:
                width, depth = width * 0.62, depth * 0.62
            row = []
            for x, out in SECTION:
                back, up = on_limb(REST, s, out * depth)
                row.append((x * width, back, MID + sign * up))
            half.append(row)
        rings += half[::-1] if sign < 0 else half
    shape.loft(rings, "ash", caps=(True, True))
    # the wrap: one thong wound six times, each turn lying over the one below it
    turns, sides = 6, 10
    spots = np.arange(sides) * 2 * math.pi / sides
    rows = []
    for i in range(turns):
        for part, r in ((0.0, 0.0165), (0.86, 0.0152)):
            z = -WRAP + 0.003 + (i + part) * (2 * WRAP - 0.006) / turns
            rows.append([(r * math.cos(t), r * 0.9 * math.sin(t), MID + z + 0.0020 * math.cos(t)) for t in spots])
    rows.append([(0.0162 * math.cos(t), 0.0146 * math.sin(t), MID + WRAP - 0.003 + 0.0020 * math.cos(t)) for t in spots])
    shape.loft(rows, "leather", caps=(True, True))
    # the string, and its loop round each tip
    reach = loop_height(REST)[1]
    shape.swept([(0, STRING_Y, MID + reach * k) for k in (-1, 0, 1)], STRING_R, "cord", sides=5)
    for sign in (-1, 1):
        width, depth = girth(LENGTH - NOCK)
        ring = []
        for t in np.arange(8) * 2 * math.pi / 8:
            out = math.sin(t) * (depth / 2 + 0.0012)
            back, up = on_limb(REST, LENGTH - NOCK - 0.004 * math.sin(t), out)
            ring.append((math.cos(t) * (width / 2 + 0.0008), back, MID + sign * up))
        shape.swept(ring, 0.0024, "cord", sides=4, closed=True, across=(0, 0, 1))
    return shape


def loop_height(bend):
    """Where the string leaves its loop, as (back, up)."""
    _, depth = girth(LENGTH - NOCK)
    return on_limb(bend, LENGTH - NOCK - 0.003, depth / 2 + 0.002)


def bow_marks(kind, at, normal):
    back, up = at[:, 1], np.abs(at[:, 2] - MID)
    low = at[:, 2] < MID
    if kind == "ash":
        s, out = off_limb(back, up)
        width, depth = girth(s)
        x, y = at[:, 0] / width, out / depth
        tone = np.where(y < -0.42, 1.38, np.where(y > 0.2, 0.98, 1.2))  # bright back, darker belly
        tone = tone + 0.22 * np.exp(-((np.abs(x) - 0.35) / 0.045) ** 2) * (y < -0.25)  # its two edges, rubbed
        # dark pores in long broken lines, as ash has
        pores = noise(at * [1, 1, 0.03] + 2, 0.0035, 41)
        tone = tone * (1 - 0.38 * smooth(0.60, 0.80, pores))
        height = -0.0005 * smooth(0.60, 0.80, pores)
        # years of hands beside the wrap, and ground dirt on the tips
        patch = noise(at + 4, 0.045, 42)
        hands = 1 - smooth(0.07, 0.15, s + 0.06 * (patch - 0.5))
        ends = smooth(LENGTH - 0.14, LENGTH - 0.01, s + 0.07 * (patch - 0.5))
        blots = smooth(0.66, 0.86, noise(at * [1, 1, 0.4] + 8, 0.03, 43))
        dirt = np.clip(0.62 * hands + 0.25 * ends + 0.24 * blots, 0, 0.8)[:, None]
        rows = tone[:, None] * (1 - dirt) + tone[:, None] * dirt * [0.42, 0.37, 0.31]
        for spot, side, large in ((0.235, 0.004, 0.0060), (0.415, -0.006, 0.0075), (0.56, 0.002, 0.0045)):  # knots, lower limb
            far = np.hypot((at[:, 0] - side) / large, (s - spot) / (large * 1.9))
            here = low & (y < 0.1)
            rows = rows * np.where(here, 1 - 0.68 * np.exp(-far ** 2), 1)[:, None]
            rows = rows * np.where(here, 1 - 0.12 * np.exp(-((far - 1.9) / 0.5) ** 2), 1)[:, None]
            height = height + np.where(here, 0.0009 * np.exp(-far ** 2), 0)
        return rows, height
    if kind == "leather":
        turn = (2 * WRAP - 0.006) / 6
        part = ((at[:, 2] - 0.0020 * at[:, 0] / 0.016 - MID + WRAP - 0.003) / turn) % 1
        tone = 1.0 + 0.4 * part + 0.75 * smooth(0.14, 0.0, np.abs(part - 0.10))  # a rubbed lip on each turn
        return tone, 0.0003 * smooth(0.3, 0.0, np.abs(part - 0.3))
    if kind == "cord":
        twist = 0.5 + 0.5 * np.sin(at[:, 2] * 2 * math.pi / 0.012 + np.arctan2(at[:, 1] - STRING_Y, at[:, 0]))
        return 1.1 + 0.16 * twist, 0.0004 * twist
    return None


def bends(share):
    """The bend of the limbs with the nocking point SHARE of the way back: the string may not stretch."""
    back, up = loop_height(REST)
    long = math.hypot(back - STRING_Y, up)
    nock = STRING_Y + share * DRAW
    low, high = REST, 2.2
    for _ in range(50):
        bend = (low + high) / 2
        back, up = loop_height(bend)
        low, high = (bend, high) if math.hypot(nock - back, up) > long else (low, bend)
    return bend, nock


def drawn(at, string, share):
    """Every point of the strung bow AT, with the nocking point SHARE of the way back."""
    bend, nock = bends(share)
    sign, up = np.where(at[:, 2] < MID, -1, 1), np.abs(at[:, 2] - MID)
    s, out = off_limb(at[:, 1], up)
    new = at.copy()
    back, high = on_limb(bend, s, out)
    new[:, 1], new[:, 2] = back, MID + sign * high
    top, end = loop_height(REST)[1], loop_height(bend)
    part = up / top
    line = np.stack([at[:, 0], nock + (end[0] - nock) * part + at[:, 1] - STRING_Y, MID + sign * end[1] * part], 1)
    return np.where(string[:, None], line, new)


def add_draw(name, target):
    """forge.finish writes no blend shapes, so they are added to what it left in the scene and written again."""
    ob = bpy.data.objects[name]
    me = ob.data
    at = np.array([v.co for v in me.vertices], float)
    string = (np.abs(at[:, 1] - STRING_Y) < 0.004) & (np.abs(at[:, 2] - MID) < loop_height(REST)[1] + 1e-4)
    ropes = np.zeros(len(at), bool)
    edges = np.array([e.vertices[:] for e in me.edges])
    ropes[np.argmin(np.hypot(at[:, 1] - STRING_Y, at[:, 2] - MID))] = True
    for _ in range(40):  # everything joined to the middle of the string
        ropes[edges[ropes[edges].any(1)]] = True
    assert (ropes & ~string).sum() == 0, "the string is joined to the stave"
    ob.shape_key_add(name="strung", from_mix=False)
    for key, share in (("draw_half", 0.5), ("draw_full", 1.0)):
        new = drawn(at, ropes, share)
        block = ob.shape_key_add(name=key, from_mix=False)
        block.data.foreach_set("co", new.ravel())
        block.value = 0.0
        print("%s: limbs lean %.0f degrees at the tip, bow %.1f cm tall" % (key, math.degrees(bends(share)[0]), 100 * np.ptp(new[:, 2])))
    bpy.ops.export_scene.gltf(filepath=target, export_yup=True, export_animations=False, export_image_format="AUTO",
                              use_selection=False, export_extras=True, export_morph=True, export_morph_normal=True)


# The skean: pommel hoop to 1 cm, bone to 12 cm, hoop to 13 cm, blade to 34 cm.
BLADE, POINT = 0.130, 0.340
SPINE = 0.0155  # the blade's back, on the +Y side


def width_at(z):
    """From the back to the edge: a long straight wedge, drawn in faster over the last few centimetres."""
    k = (np.asarray(z, float) - BLADE) / (POINT - BLADE)
    return 0.036 * (1 - 0.36 * k) * (1 - smooth(0.70, 1.25, k) * 1.66)


def skean_shape():
    shape = forge.Shape()
    # eight flats, whittled rather than turned, and a little waist for the fist
    shape.turned([(0.008, 0.0125), (0.020, 0.0130), (0.050, 0.0122), (0.085, 0.0122), (0.108, 0.0130), (0.122, 0.0128)],
                 "bone", sides=8, oval=1.0, start=math.pi / 8)
    shape.turned([(0.0, 0.0115), (0.0022, 0.0155), (0.0080, 0.0160), (0.0098, 0.0142)], "iron", sides=12)
    shape.turned([(0.1200, 0.0142), (0.1215, 0.0165), (0.1280, 0.0165), (0.1302, 0.0135)], "iron", sides=12)
    # the blade: back, flat cheek, then one broad bevel down to the edge
    rows = []
    for z in (0.126, 0.160, 0.200, 0.240, 0.277, 0.300, 0.320, 0.333, 0.3385):
        wide = float(width_at(z))
        thick = 0.0032 * (1 - 0.62 * (z - BLADE) / (POINT - BLADE))
        drop = 0.0030 * float(smooth(0.285, 0.340, z))
        top, line = SPINE - drop, SPINE - drop - wide * 0.52
        rows.append([(thick, top - 0.0012, z), (thick * 0.55, top, z), (-thick * 0.55, top, z), (-thick, top - 0.0012, z),
                     (-thick * 0.92, line, z), (-0.00025, top - wide, z), (0.00025, top - wide, z), (thick * 0.92, line, z)])
    first = shape.points(rows)
    for i in range(len(rows) - 1):
        for j in range(8):
            a, b = first + i * 8, first + (i + 1) * 8
            k = (j + 1) % 8
            shape.add([[a + j, a + k, b + k, b + j]], "edge" if j in (4, 5, 6) else "iron")
    shape.add([[first + j for j in range(8)][::-1]], "iron")
    last = first + (len(rows) - 1) * 8
    tip = shape.points([(0, rows[-1][0][1] - 0.003, POINT)])
    shape.add([[last + j, last + (j + 1) % 8, tip] for j in range(8)], "edge")
    return shape


def skean_marks(kind, at, normal):
    z = at[:, 2]
    if kind == "bone":
        flat = np.abs(((np.arctan2(at[:, 1], at[:, 0]) / (math.pi / 4)) % 1) - 0.5) * 2  # 1 in the middle of a flat's edge
        tone = 1.02 + 0.20 * smooth(0.80, 1.0, flat)
        cracks = noise(at * [1, 1, 0.12] + 6, 0.0040, 51)
        crack = smooth(0.80, 0.93, cracks)
        ends = smooth(0.030, 0.011, z) + smooth(0.098, 0.119, z)  # old grease against the iron
        rows = (tone * (1 - 0.45 * crack) * (0.84 + 0.3 * noise(at + 9, 0.03, 53)))[:, None] * [0.92, 0.93, 0.98] * (1 - np.clip(0.60 * ends, 0, 0.7)[:, None] * [0.75, 0.85, 1.0])
        return rows, -0.0006 * crack
    if kind == "iron":
        blade = z > 0.1303
        tone = np.where(blade, 0.92, 1.0)
        wide = width_at(z)
        down = (SPINE - 0.0030 * smooth(0.285, 0.340, z) - at[:, 1]) / np.maximum(wide, 1e-4)
        tone = np.where(blade, tone + 0.9 * smooth(0.10, 0.02, down) - 0.30 * smooth(0.38, 0.52, down), tone)
        ring = np.hypot(at[:, 0], at[:, 1])
        tone = np.where(~blade, tone + 0.8 * smooth(0.0150, 0.0162, ring), tone)
        return tone, np.zeros(len(at))
    if kind == "edge":
        wide = np.maximum(width_at(z), 1e-4)
        down = (SPINE - 0.0030 * smooth(0.285, 0.340, z) - at[:, 1]) / wide
        strokes = noise(at * [1, 0.15, 1] + 3, 0.004, 52)  # drawn across a stone, heel to point
        tone = 0.92 + 0.22 * strokes + 0.35 * smooth(0.86, 0.97, down)
        return tone * (1 - 0.25 * smooth(0.150, 0.130, z)), -0.0002 * strokes
    return None


def main(out):
    target = os.path.join(out, "ash_bow.glb")
    forge.finish(bow_shape(), "OffHand_Bow", {"grip_main": (0, 0, MID), "grip_off": (0, STRING_Y, MID), "tip": (0, 0, MID + 0.05)},
                 target, bow_marks, dirt=0.35, limit=900)
    add_draw("OffHand_Bow", target)
    forge.finish(skean_shape(), "MainHand_Skean", {"grip_main": (0, 0, 0.06), "tip": (0, SPINE - 0.006, POINT)},
                 os.path.join(out, "bone_skean.glb"), skean_marks, dirt=0.4, limit=500)


if __name__ == "__main__":
    main(sys.argv[1])
