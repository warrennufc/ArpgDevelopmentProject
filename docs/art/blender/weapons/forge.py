"""What every weapon script shares: shapes built from numbers, the painted pictures, sockets and the export.

Sizes, sockets and limits come from docs/design/gear/weapons.md. Nothing here comes from anywhere else.
Units are metres, Z up. A weapon stands on its butt at the origin with its handle along +Z and its edge, or
whatever leads, towards -Y; in Godot that is handle along +Y and edge along +Z, as the two-handed axe has it.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gear"))
import mail_paint  # noqa: E402

TRIANGLES = 2000  # the most for a held mesh
GRIME = np.array([0.07, 0.06, 0.05])
# colour (as a screen shows it), roughness, metal, how far its lumps stand out (metres), and its grain: how much
# longer than wide the streaks along Z are (1: none). Values are set against the worn gear: mail 0.40, hide 0.25.
STUFF = {
    "ash": ((0.52, 0.475, 0.40), 0.88, 0.0, 0.0006, 22.0),
    "dark_wood": ((0.235, 0.190, 0.155), 0.84, 0.0, 0.0006, 22.0),
    "board": ((0.33, 0.285, 0.235), 0.90, 0.0, 0.0008, 14.0),
    "iron": ((0.275, 0.280, 0.295), 0.74, 0.65, 0.0010, 1.0),
    "edge": ((0.60, 0.61, 0.63), 0.55, 0.55, 0.0003, 1.0),
    "bronze": ((0.36, 0.315, 0.215), 0.66, 0.60, 0.0006, 1.0),
    "leather": ((0.205, 0.160, 0.130), 0.80, 0.0, 0.0007, 1.0),
    "rawhide": ((0.50, 0.445, 0.36), 0.86, 0.0, 0.0012, 1.0),
    "fur": ((0.25, 0.215, 0.185), 1.0, 0.0, 0.0020, 1.0),
    "cord": ((0.40, 0.365, 0.30), 0.94, 0.0, 0.0008, 1.0),
    "bone": ((0.63, 0.585, 0.475), 0.70, 0.0, 0.0004, 10.0),
    "horn": ((0.53, 0.465, 0.325), 0.48, 0.0, 0.0004, 6.0),
    "starglass": ((0.50, 0.58, 0.66), 0.30, 0.0, 0.0002, 1.0),
    "feather": ((0.44, 0.42, 0.39), 0.95, 0.0, 0.0003, 1.0),
}


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def smooth(low, high, x):
    t = np.clip((np.asarray(x, float) - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


class Shape:
    """Points, faces and what each face is made of. Faces turn counter-clockwise seen from outside."""

    def __init__(self):
        self.at, self.faces, self.stuff = [], [], []

    def points(self, rows):
        first = len(self.at)
        self.at.extend(np.asarray(rows, float).reshape(-1, 3))
        return first

    def add(self, faces, stuff):
        self.faces += [tuple(int(i) for i in f) for f in faces]
        self.stuff += [stuff] * len(faces)

    def loft(self, rings, stuff, closed=True, caps=(False, False)):
        """Skin over RINGS, each the same number of points, counter-clockwise seen from the far end of the loft.
        STUFF is one name, or one for every gap between rings. CAPS closes the first and the last ring."""
        rings = np.asarray(rings, float)
        rows, n = rings.shape[:2]
        first = self.points(rings)
        for i in range(rows - 1):
            kind = stuff if isinstance(stuff, str) else stuff[i]
            self.add([[first + i * n + j, first + i * n + (j + 1) % n, first + (i + 1) * n + (j + 1) % n,
                       first + (i + 1) * n + j] for j in range(n if closed else n - 1)], kind)
        kinds = (stuff, stuff) if isinstance(stuff, str) else (stuff[0], stuff[-1])
        if caps[0]:
            self.add([[first + j for j in range(n)][::-1]], kinds[0])
        if caps[1]:
            self.add([[first + (rows - 1) * n + j for j in range(n)]], kinds[1])
        return first

    def turned(self, profile, stuff, sides=10, middle=(0.0, 0.0), caps=(True, True), oval=1.0, start=0.0):
        """A lathe-turned piece round a line along Z. PROFILE: (height, radius) upwards. OVAL: depth along Y against X."""
        turns = np.arange(sides) * 2 * math.pi / sides + start
        ring = np.stack([np.cos(turns), np.sin(turns) * oval], 1)
        return self.loft([[(middle[0] + x * r, middle[1] + y * r, z) for x, y in ring] for z, r in profile], stuff, caps=caps)

    def swept(self, path, radii, stuff, sides=8, closed=False, flat=1.0, across=(1.0, 0.0, 0.0), caps=(True, True)):
        """A bar along PATH. ACROSS: the direction its flat side keeps to; FLAT: thickness against width."""
        path = np.asarray(path, float)
        n = len(path)
        radii = np.broadcast_to(radii, n)
        rings = []
        for i in range(n):
            a = path[(i - 1) % n] if closed or i else path[0]
            b = path[(i + 1) % n] if closed or i < n - 1 else path[-1]
            ahead = unit(b - a)
            side = np.asarray(across, float)
            side = unit(side - ahead * (side @ ahead))
            other = np.cross(ahead, side)
            rings.append([path[i] + radii[i] * (side * math.cos(t) + other * math.sin(t) * flat)
                          for t in np.arange(sides) * 2 * math.pi / sides])
        if closed:
            rings.append(rings[0])
        return self.loft(rings, stuff, caps=(False, False) if closed else caps)

    def moved(self, start, turn=None, shift=(0.0, 0.0, 0.0)):
        """Turn (3 x 3) and shift every point added since START (a value of len(shape.at))."""
        turn = np.eye(3) if turn is None else np.asarray(turn, float)
        for i in range(start, len(self.at)):
            self.at[i] = turn @ self.at[i] + np.asarray(shift, float)


def _mesh(shape, name, sharp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in shape.at], [], shape.faces)
    assert not me.validate(), "a broken face"
    kinds = sorted(set(shape.stuff))
    me.attributes.new("stuff", "INT", "FACE").data.foreach_set("value", [kinds.index(s) for s in shape.stuff])
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(sharp))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-5)
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob, kinds


def _shade(ob, where, normal, used, reach):
    """How open to the sky of its own mesh each texel is, 0 to 1, looking up to REACH metres away."""
    me = ob.data
    tree = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    step = 8
    some = used[::step, ::step]
    spots, ways = where[::step, ::step][some], normal[::step, ::step][some]
    i = np.arange(20)
    z, a = 1 - (i + 0.5) / 20, i * 2.39996
    dome = np.stack([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z], 1)
    open_ = np.ones(len(spots))
    for k, (p, n) in enumerate(zip(spots, ways)):
        n = n / (np.linalg.norm(n) + 1e-9)
        side = unit(np.cross(n, (1, 0, 0) if abs(n[0]) < 0.8 else (0, 1, 0)))
        other = np.cross(n, side)
        start, shut = Vector(p + n * 0.0008), 0.0
        for x, y, h in dome:
            far = tree.ray_cast(start, Vector(side * x + other * y + n * h), reach)[3]
            if far is not None:
                shut += h * (1 - far / reach)
        open_[k] = 1 - min(1.0, shut / dome[:, 2].sum() * 1.6)
    small = np.ones(some.shape)
    small[some] = open_
    small = mail_paint.spread(small, some)
    big = ndimage.zoom(small, step, order=1, grid_mode=True, mode="nearest")
    return ndimage.gaussian_filter(big, 3)


def paint(ob, kinds, name, marks=None, colours=None, dirt=0.5, seed=0):
    """Colour, roughness with metal, and normal pictures from the mesh alone.

    MARKS(kind, at, normal) -> (tone, out): for the texels of KIND at points AT, how much lighter they are (a number
    or three, each) and how far they stand out in metres; or None for a kind it leaves alone. This is where bold
    shapes of light and dark belong: cheeks, bevels, bindings, grain that turns. COLOURS overrides a kind's colour."""
    size = mail_paint.SIZE
    face, where, normal, _, per_metre = mail_paint.rasterise(ob, None, None)
    used = face >= 0
    stuff = np.empty(len(ob.data.polygons), int)
    ob.data.attributes["stuff"].data.foreach_get("value", stuff)
    length = np.linalg.norm(normal, axis=2, keepdims=True)
    normal = normal / np.maximum(length, 1e-9)
    at = where[used].astype(float)
    colour, height = np.zeros((size, size, 3), np.float32), np.zeros((size, size))
    rough, metal = np.ones((size, size)), np.zeros((size, size))
    open_ = _shade(ob, where, normal, used, 0.05)
    dents, pits = np.zeros((size, size)), np.zeros((size, size))
    dents[used] = mail_paint.noise(at + 3.1, 0.05, 11 + seed)
    pits[used] = mail_paint.noise(at + 7.7, 0.007, 12 + seed)
    soil = np.zeros((size, size))
    soil[used] = mail_paint.noise(at + 1.3, 0.07, 13 + seed)
    light = {}
    for i, kind in enumerate(kinds):
        mine = used & (stuff[face] == i)
        assert mine.any(), "nothing in the picture for " + kind
        tint, gloss, shine, lumps, grain = STUFF[kind]
        tint = np.array((colours or {}).get(kind, tint))
        here = where[mine].astype(float)
        tone = 0.78 + 0.44 * dents[mine]
        out = lumps * dents[mine]
        if grain > 1:
            along = here * [1, 1, 1 / grain]
            streak = mail_paint.noise(along + 5, 0.006, 21 + seed)
            broad = mail_paint.noise(along + 9, 0.02, 22 + seed)
            tone = tone * (0.74 + 0.34 * streak + 0.18 * broad)
            out = out + lumps * (streak - 0.5)
        else:
            tone = tone * (1 - 0.35 * np.clip(pits[mine] * 3 - 1.95, 0, 1))
            out = out - 0.0005 * np.clip(pits[mine] * 3 - 1.95, 0, 1)
        paints = tint * tone[:, None]
        if shine > 0 and kind != "edge":  # rust in the lumps, dry and dull
            rust = np.clip(soil[mine] * 2.4 - 1.35, 0, 1)[:, None] * 0.6
            paints = paints * (1 - rust) + tint * [0.72, 0.52, 0.42] * rust
            metal[mine] = shine * (1 - 0.8 * rust[:, 0])
            rough[mine] = np.clip(gloss + 0.2 * rust[:, 0], 0, 1)
        else:
            metal[mine], rough[mine] = shine, np.clip(gloss + 0.12 * (dents[mine] - 0.5), 0, 1)
        found = marks(kind, here, normal[mine].astype(float)) if marks is not None else None
        if found is not None:
            tone, more = found
            tone = np.asarray(tone, float)
            paints = paints * (tone[:, None] if tone.ndim == 1 else tone)
            out = out + more
        colour[mine], height[mine] = paints, out
    # soot and grease settle in the corners, and hands and weather rub the high places bare
    shut = (1 - open_) * (0.55 + 0.9 * soil)
    low = np.clip(shut * 1.1 * dirt * 2, 0, 0.8)[..., None]
    colour = colour * (1 - low) + GRIME * low
    for i, kind in enumerate(kinds):
        mine = used & (stuff[face] == i)
        c = np.clip(colour[mine], 0, 1)
        light[kind] = (np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4) @ [0.2126, 0.7152, 0.0722]).mean()
    print("light, linear: " + ", ".join("%s %.3f" % k for k in light.items()))
    height = mail_paint.spread(height, used)
    dy, dx = np.gradient(ndimage.gaussian_filter(height, 0.8) * per_metre)
    bumps = np.dstack([-dx, -dy, np.ones_like(dx)])
    bumps /= np.linalg.norm(bumps, axis=2, keepdims=True)
    mail_paint.save(ob, name, mail_paint.spread(colour, used), np.dstack([np.ones_like(rough), mail_paint.spread(rough, used), mail_paint.spread(metal, used)]),
                    bumps * 0.5 + 0.5, mail_paint.SAVED)
    return light


def finish(shape, name, sockets, target, marks=None, colours=None, dirt=0.5, sharp=38.0, seed=0, limit=TRIANGLES):
    """Mesh, pictures, sockets and the glb. NAME as in the rig standard (MainHand_..., OffHand_...).
    SOCKETS: {"grip_main": (x, y, z), ...}, empty nodes beside the mesh. Returns (triangles, size)."""
    ob, kinds = _mesh(shape, name, sharp)
    paint(ob, kinds, name.split("_", 1)[1].lower(), marks, colours, dirt, seed)
    for socket, place in sockets.items():
        empty = bpy.data.objects.new(socket, None)
        empty.location = place
        bpy.context.collection.objects.link(empty)
        empty.parent = ob
    bpy.ops.export_scene.gltf(filepath=target, export_yup=True, export_animations=False, export_image_format="AUTO",
                              use_selection=False, export_extras=True)
    ob.data.calc_loop_triangles()
    count = len(ob.data.loop_triangles)
    size = np.array(ob.dimensions)
    print("%s: %d triangles, %s cm" % (os.path.basename(target), count, " x ".join("%.1f" % (100 * s) for s in size)))
    assert count <= limit, "over the budget for a held mesh"
    return count, size
