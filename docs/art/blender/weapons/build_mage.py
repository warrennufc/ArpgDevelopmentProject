"""The Mage's band 2 commons: Ash Staff, Ash Wand and Horn Lantern.

python build_mage.py OUT_DIR  ->  ash_staff.glb, ash_wand.glb, horn_lantern.glb
Sizes and sockets: docs/design/gear/weapons.md. What they are drawn after: a smith's wrought ring and a drawknifed
ash haft, a pole-turned spindle, and the pierced iron candle lantern of 1450 to 1500 in the Science Museum Group
(18.3 x 8.2 x 10 cm), with panes of flattened horn. Starglass is ours and never glows by itself.
"""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import forge  # noqa: E402
from forge import mail_paint, smooth  # noqa: E402

CM = 0.01
# The ring is turned this far round the haft, so that in the stand hold the hole is open to the game camera in six
# facings of eight and never edge-on in the four diagonal ones.
RING_TURN = math.radians(-40)
RING_AT = 189 - 9.2  # cm from the butt to the ring's centre, where the shard is
# the game's warm key light yellows wood, bronze and horn, so here they start greyer than forge.STUFF
TINTS = {"ash": (0.425, 0.405, 0.370), "starglass": (0.49, 0.550, 0.60), "bronze": (0.30, 0.275, 0.215), "horn": (0.50, 0.455, 0.345)}
FLAME = np.array([0, 0, 6.6]) * CM
GLOW = (0.56, 0.51, 0.375)  # the lit horn on a screen: tallow through dirt, a yellowish grey and never orange


def boxy(wide, deep, bevel):
    """The outline of a bar with its four corners cut, counter-clockwise."""
    w, d, b = wide / 2, deep / 2, bevel
    return np.array([(w, b - d), (w, d - b), (w - b, d), (b - w, d), (-w, d - b), (-w, b - d), (b - w, -d), (w - b, -d)])


def stack(shape, rows, stuff, caps=(True, True)):
    """Loft outlines up Z. ROWS: (height, outline), in centimetres."""
    return shape.loft([[(x * CM, y * CM, z * CM) for x, y in line] for z, line in rows], stuff, caps=caps)


def shard(shape, low, high, wide, deep, seed):
    """A broken length of starglass with six uneven sides, in centimetres, standing on Z."""
    rng = np.random.default_rng(seed)
    turns = np.arange(6) * math.pi / 3 + rng.uniform(-0.22, 0.22, 6)
    side = np.stack([np.cos(turns), np.sin(turns)], 1) * rng.uniform(0.9, 1.0, (6, 1))
    side = side / np.ptp(side, axis=0) * (wide, deep)
    tall = high - low
    rows = []
    for share, size, lean in ((0, 0.16, 0.05), (0.20, 0.70, 0.02), (0.56, 1.0, 0.0), (0.74, 0.84, 0.03), (1, 0.07, 0.10)):
        uneven = rng.uniform(-0.035, 0.035, 6) * tall * (0 < share < 1)
        rows.append([(x * size + lean * wide, y * size, low + share * tall + up) for (x, y), up in zip(side, uneven)])
    shape.loft(np.array(rows) * CM, "starglass", caps=(True, True))


def glassy(at, normal, middle, tall):
    """Starglass is clouded: each facet keeps its own flat tone, the root is milky and dark, the point pale."""
    facet = 0.5 + 0.5 * np.sin(normal @ [7.1, 4.3, 2.9] + 1.0)
    up = (at[:, 2] - middle) / tall + 0.5
    vein = smooth(0.62, 0.78, mail_paint.noise(at * [1, 1, 0.35], 0.012, 31))
    return (0.78 + 0.42 * facet) * (0.80 + 0.45 * smooth(0.1, 0.9, up)) * (1 - 0.22 * vein)


def staff(target):
    shape = forge.Shape()
    eighth = math.pi / 8
    # eight drawknifed flats, 3.4 cm through on the average, worn round at the foot
    shape.turned([(0, 0.0125), (0.008, 0.0155), (0.05, 0.0172), (0.60, 0.0176), (1.07, 0.0172), (1.60, 0.0174), (1.672, 0.0170)],
                 "ash", sides=8, start=eighth)
    shape.turned([(1.186, 0.0165), (1.187, 0.0205), (1.191, 0.0222), (1.209, 0.0222), (1.213, 0.0205), (1.214, 0.0165)],
                 "bronze", sides=8, start=eighth)
    shape.turned([(1.662, 0.0165), (1.664, 0.0205), (1.680, 0.0210), (1.702, 0.0165), (1.716, 0.0120)], "iron", sides=8, start=eighth)
    first = len(shape.at)
    # a wrought ring: flat cheeks, cut corners, and a thicker foot where its ends are welded to the socket
    rings = []
    for turn in np.arange(25) / 24 * 2 * math.pi:
        foot = max(0.0, -math.sin(turn)) ** 6
        thick, deep = 2.05 + 0.40 * foot, 1.75 + 0.45 * foot
        out = np.array([math.cos(turn), 0, math.sin(turn)])
        line = boxy(thick, deep, 0.45)
        rings.append([(out * (9.2 - thick / 2 + x) + [0, -y, RING_AT]) * CM for x, y in line][::-1])
    shape.loft(rings, "iron")
    shard(shape, RING_AT - 5, RING_AT + 5, 4.4, 3.6, 5)
    # three prongs, kept to the top and the foot so that nothing crosses the hole beside the shard
    for turn, reach in ((-90, 3.7), (52, 2.5), (128, 2.5)):
        out = np.array([math.cos(math.radians(turn)), 0, math.sin(math.radians(turn))])
        end = np.array([1.0 * np.sign(out[0]) if abs(out[0]) > 0.1 else 0.0, 0, 0]) + [0, 0, reach * np.sign(out[2])]
        path = np.array([out * 7.6, out * 6.6, out * 5.6 * 0.5 + end * 0.5, end]) + [0, 0, RING_AT]
        shape.swept(path * CM, np.array([1.05, 0.80, 0.70, 0.45]) * CM, "bronze", sides=6, across=(0, 1, 0), flat=0.75)
    c, s = math.cos(RING_TURN), math.sin(RING_TURN)
    shape.moved(first, [[c, -s, 0], [s, c, 0], [0, 0, 1]])

    def marks(kind, at, normal):
        z = at[:, 2] / CM
        if kind == "ash":
            hands = np.maximum(smooth(94, 101, z) * smooth(117, 111, z), 0.7 * smooth(50, 57, z) * smooth(72, 65, z))
            mud = smooth(42, 8, z + 14 * mail_paint.noise(at, 0.03, 41))
            soot = smooth(160, 166, z)
            tone = 1.10 * (1 - 0.55 * hands) * (1 - 0.68 * mud) * (1 - 0.35 * soot)
            return tone, np.zeros(len(at))
        if kind == "iron":  # rubbed bright on the outer corners, black within
            away = np.hypot(np.hypot(at[:, 0], at[:, 1]), at[:, 2] - RING_AT * CM) / CM
            ring = z > 171.5
            rub = (smooth(7.5, 8.0, away) * (0.55 + 0.45 * smooth(8.6, 9.0, away)) + 0.35 * smooth(7.2, 6.9, away)) * ring
            hammer = mail_paint.noise(at, 0.022, 42)
            return (0.70 + 1.05 * rub) * (0.85 + 0.3 * hammer), 0.0012 * hammer
        if kind == "bronze":
            return 0.9 + 0.25 * (np.abs(z - 120) < 0.8), np.zeros(len(at))
        if kind == "starglass":
            return glassy(at, normal, RING_AT * CM, 0.10), np.zeros(len(at))
        return None

    forge.finish(shape, "MainHand_Staff", {"grip_main": (0, 0, 1.07), "grip_off": (0, 0, 0.62), "tip": (0, 0, RING_AT * CM)},
                 target, marks, TINTS, seed=1)


def wand(target):
    shape = forge.Shape()
    shape.turned([(0, 0.0075), (0.003, 0.0120), (0.011, 0.0138), (0.019, 0.0120), (0.023, 0.0088), (0.027, 0.0105), (0.031, 0.0110)],
                 "ash", sides=10)
    shape.turned([(0.030, 0.0105), (0.032, 0.0130), (0.178, 0.0130), (0.180, 0.0105)], "leather", sides=10)
    shape.turned([(0.179, 0.0110), (0.272, 0.0108), (0.281, 0.0082), (0.289, 0.0125), (0.297, 0.0125)], "ash", sides=10)
    shape.turned([(0.293, 0.0115), (0.294, 0.0160), (0.303, 0.0160), (0.306, 0.0090)], "iron", sides=8)
    shard(shape, 30.0, 39.5, 2.5, 2.2, 8)
    for turn in np.arange(3) * 2 * math.pi / 3 + math.pi / 2:
        out = np.array([math.cos(turn), math.sin(turn), 0])
        path = [out * r + [0, 0, z] for r, z in ((1.1, 29.9), (2.0, 31.3), (2.25, 33.6), (1.95, 36.4), (1.0, 38.4))]
        shape.swept(np.array(path) * CM, np.array([0.46, 0.44, 0.42, 0.42, 0.40]) * CM, "iron", sides=4,
                    across=np.cross(out, (0, 0, 1)))
    for wide, high, thick, around in ((2.15, 34.4, 0.42, 10), (1.0, 38.5, 0.42, 6)):  # a hoop at the waist, a collar at the top
        hoop = [(wide * math.cos(t) * CM, wide * math.sin(t) * CM, high * CM) for t in np.arange(around) * 2 * math.pi / around]
        shape.swept(hoop, thick * CM, "iron", sides=4, closed=True, across=(0, 0, 1), flat=0.8)

    def marks(kind, at, normal):
        z = at[:, 2] / CM
        if kind == "leather":  # one strap wound up the grip, its laps a hair proud
            lap = (z / 1.7 + np.arctan2(at[:, 1], at[:, 0]) / (2 * math.pi)) % 1
            return 0.72 + 0.5 * smooth(0.0, 0.25, lap) + 0.35 * smooth(0.85, 1.0, lap), 0.0006 * lap
        if kind == "ash":
            dark = np.maximum(0.50 * smooth(27.3, 28.2, z), 0.45 * smooth(3.5, 2.2, z))  # soot at the head, hands at the butt
            return 1.10 * (1 - dark), np.zeros(len(at))
        if kind == "iron":
            return 0.75 + 0.85 * smooth(2.1, 2.6, np.hypot(at[:, 0], at[:, 1]) / CM), np.zeros(len(at))
        if kind == "starglass":
            return 1.3 * glassy(at, normal, 0.3475, 0.095), np.zeros(len(at))
        return None

    forge.finish(shape, "MainHand_Wand", {"grip_main": (0, 0, 0.12), "tip": (0, 0, 0.395)}, target, marks, TINTS, seed=2)


def shine(at):
    """How much of the flame comes through the horn at a point, 0 to 1."""
    flat = np.hypot(at[:, 0], at[:, 1])
    off = np.minimum(np.abs(at[:, 0]), np.abs(at[:, 1])) / CM  # from the middle of a pane towards a post
    up = (at[:, 2] - FLAME[2]) / CM
    pool = np.exp(-(off / 2.7) ** 2 - (up / np.where(up > 0, 5.2, 3.8)) ** 2)
    dirt = mail_paint.noise(at, 0.022, 51)
    return pool * (0.55 + 0.6 * dirt) * smooth(0.02, 0.03, flat)


def lit(save):
    """mail_paint.save, with one more picture: the light in the horn."""
    def saved(ob, name, *pictures):
        save(ob, name, *pictures)
        face, where, _, _, _ = mail_paint.rasterise(ob, None, None)
        kind = np.empty(len(ob.data.polygons), int)
        ob.data.attributes["stuff"].data.foreach_get("value", kind)
        horn = (face >= 0) & (kind[face] == sorted(("horn", "iron")).index("horn"))
        light = np.zeros(face.shape)
        light[horn] = shine(where[horn].astype(float))
        side = 512
        step = mail_paint.SIZE // side
        light = light.reshape(side, step, side, step).mean(axis=(1, 3))
        image = bpy.data.images.new("glow", side, side, alpha=False)
        image.pixels.foreach_set(np.dstack([light[..., None] * GLOW, np.ones((side, side))]).astype(np.float32).ravel())
        image.pack()
        tree = ob.data.materials[0].node_tree
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        tree.links.new(node.outputs[0], shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value = 1.0
    return saved


def lantern(target):
    shape = forge.Shape()
    stack(shape, [(0, boxy(7.4, 7.4, 0.9)), (0.35, boxy(8.0, 8.0, 0.9)), (1.0, boxy(8.0, 8.0, 0.9)), (1.35, boxy(7.5, 7.5, 0.9))], "iron")
    # one body of horn behind the posts, each pane sprung outward as flattened horn is
    rows = []
    for z, spring in ((1.1, 0.0), (3.5, 0.30), (7.5, 0.45), (11.5, 0.30), (14.1, 0.0)):
        line = []
        for quarter in range(4):
            c, s = [(1, 0), (0, 1), (-1, 0), (0, -1)][quarter]
            for along in (-3.2, -1.6, 0.0, 1.6):
                out = 3.3 + spring * (1 - (along / 3.2) ** 2)
                line.append((c * out - s * along, s * out + c * along))
        rows.append((z, line))
    stack(shape, rows, "horn")
    for x in (-3.4, 3.4):
        for y in (-3.4, 3.4):
            stack(shape, [(z, boxy(1.15, 1.15, 0.3) + (x, y)) for z in (1.1, 14.2)], "iron")
    first = len(shape.at)
    stack(shape, [(13.95, boxy(8.6, 8.6, 1.0)), (14.1, boxy(10, 10, 1.1)), (14.6, boxy(10, 10, 1.1)), (16.25, boxy(4.4, 4.4, 0.9)),
                  (16.35, boxy(3.0, 3.0, 0.8)), (16.95, boxy(3.0, 3.0, 0.8)), (17.25, boxy(2.0, 2.0, 0.5))], "iron")
    stack(shape, [(z, boxy(1.5, 0.7, 0.15)) for z in (17.15, 18.0)], "iron")
    down = np.array([0, 0.87, -0.50])  # the carrying ring, folded back along the cap
    hoop = [np.array([0, 0.25, 17.8]) + down * 2.6 * (1 - math.cos(t)) + np.array([2.6, 0, 0]) * math.sin(t)
            for t in np.arange(14) * math.pi / 7]
    shape.swept(np.array(hoop) * CM, 0.33 * CM, "iron", sides=5, closed=True, across=np.cross(down, (1, 0, 0)))
    c, s = math.cos(math.radians(3)), math.sin(math.radians(3))  # the cap has been knocked and sits a little askew
    shape.moved(first, [[c, -s, 0], [s, c, 0], [0, 0, 1]])

    def marks(kind, at, normal):
        z = at[:, 2] / CM
        if kind == "horn":
            edge = smooth(1.6, 2.9, np.minimum(np.abs(at[:, 0]), np.abs(at[:, 1])) / CM)
            soot = smooth(9.5, 14, z + 3 * mail_paint.noise(at, 0.02, 52))
            smear = mail_paint.noise(at * [1, 1, 0.5], 0.03, 53)
            return (0.78 + 0.45 * smear) * (1 - 0.45 * edge) * (1 - 0.6 * soot), np.zeros(len(at))
        if kind == "iron":  # corners and eaves rubbed, the chimney black
            rub = smooth(4.6, 5.0, np.maximum(np.abs(at[:, 0]), np.abs(at[:, 1])) / CM)
            return (0.85 + 0.55 * rub) * (1 - 0.35 * smooth(15.8, 16.6, z)), np.zeros(len(at))
        return None

    plain = mail_paint.save
    mail_paint.save = lit(plain)
    try:
        forge.finish(shape, "OffHand_Lantern", {"grip_off": (0, 0, 0), "tip": tuple(FLAME)}, target, marks, TINTS, seed=3)
    finally:
        mail_paint.save = plain


if __name__ == "__main__":
    where = sys.argv[1]
    os.makedirs(where, exist_ok=True)
    for name, make in (("ash_staff", staff), ("ash_wand", wand), ("horn_lantern", lantern)):
        make(os.path.join(where, name + ".glb"))
