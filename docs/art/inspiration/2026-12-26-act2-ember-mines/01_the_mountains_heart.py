"""Concept art: the mountain's heart, under Dunkeel (Emberfall Act 2, Inspiration).

A standalone Blender/Cycles illustration, not a game view. Run with the bpy wheel:
    python3 01_the_mountains_heart.py out.png [percent] [samples]

The end of the oath road: two files of gallowglass who knelt and never rose, and
past them the cavern of dead ember crystal where Lord Marshal Fergal the Unlit
sits and swallows the last of the light. Original work; every shape is built here.
"""

import math
import random
import sys

import bpy  # first: it brings bmesh and mathutils with it
import bmesh
from mathutils import Euler, Matrix, Vector, noise

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/heart.png"
PCT = int(sys.argv[2]) if len(sys.argv) > 2 else 100
SPP = int(sys.argv[3]) if len(sys.argv) > 3 else 40
random.seed(31)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


# --- materials ---------------------------------------------------------------


def material(name, base, rough=0.8, spec=0.3, metal=0.0, emit=None, power=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Specular IOR Level"].default_value = spec
    p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*emit, 1)
        p.inputs["Emission Strength"].default_value = power
    return m, p


def add_noise(m, scale, detail=8.0, rough=0.6, coord="Object"):
    nt = m.node_tree
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    nt.links.new(tc.outputs[coord], n.inputs["Vector"])
    return n


def ramp(m, src, stops):
    r = m.node_tree.nodes.new("ShaderNodeValToRGB")
    e = r.color_ramp.elements
    while len(e) < len(stops):
        e.new(0.5)
    for i, (at, c) in enumerate(stops):
        e[i].position = at
        e[i].color = (*c, 1)
    m.node_tree.links.new(src, r.inputs["Fac"])
    return r


def bump(m, p, src, strength, dist):
    b = m.node_tree.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = dist
    m.node_tree.links.new(src, b.inputs["Height"])
    m.node_tree.links.new(b.outputs["Normal"], p.inputs["Normal"])


def rock_material():
    m, p = material("rock", (0.1, 0.1, 0.11), 0.75, 0.35)
    big = add_noise(m, 0.35, 10)
    fine = add_noise(m, 5.0, 12, 0.7)
    r = ramp(m, big.outputs["Fac"], [
        (0.3, (0.035, 0.037, 0.045)), (0.5, (0.105, 0.1, 0.1)), (0.68, (0.17, 0.155, 0.14))])
    m.node_tree.links.new(r.outputs["Color"], p.inputs["Base Color"])
    wet = ramp(m, big.outputs["Fac"], [(0.42, (0.22,) * 3), (0.6, (0.85,) * 3)])
    m.node_tree.links.new(wet.outputs["Color"], p.inputs["Roughness"])
    bump(m, p, fine.outputs["Fac"], 0.7, 0.12)
    return m


def floor_material():
    """Trodden rock with black water lying in the hollows."""
    m, p = material("floor", (0.08, 0.075, 0.075), 0.8, 0.45)
    dips = add_noise(m, 0.33, 6)
    fine = add_noise(m, 9.0, 10, 0.7)
    r = ramp(m, dips.outputs["Fac"], [(0.47, (0.012, 0.013, 0.016)), (0.53, (0.034, 0.032, 0.032)), (0.75, (0.062, 0.056, 0.052))])
    m.node_tree.links.new(r.outputs["Color"], p.inputs["Base Color"])
    w = ramp(m, dips.outputs["Fac"], [(0.48, (0.035,) * 3), (0.54, (0.75,) * 3)])
    m.node_tree.links.new(w.outputs["Color"], p.inputs["Roughness"])
    nt = m.node_tree
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    nt.links.new(fine.outputs["Fac"], mul.inputs[0])
    nt.links.new(w.outputs["Color"], mul.inputs[1])
    bump(m, p, mul.outputs[0], 0.8, 0.06)
    return m


def crystal_material(name, life):
    """Dead ember crystal: smoke-black glass with internal veils. `life` is how
    much of the ember still shows, deep in the root end."""
    m, p = material(name, (0.02, 0.02, 0.026), 0.12, 0.6)
    veil = add_noise(m, 1.1, 9, 0.65)
    r = ramp(m, veil.outputs["Fac"], [
        (0.35, (0.008, 0.008, 0.012)), (0.55, (0.045, 0.043, 0.055)), (0.72, (0.16, 0.15, 0.17))])
    m.node_tree.links.new(r.outputs["Color"], p.inputs["Base Color"])
    g = ramp(m, veil.outputs["Fac"], [(0.45, (0.07,) * 3), (0.7, (0.5,) * 3)])
    m.node_tree.links.new(g.outputs["Color"], p.inputs["Roughness"])
    p.inputs["Coat Weight"].default_value = 0.6
    p.inputs["Coat Roughness"].default_value = 0.08
    bump(m, p, veil.outputs["Fac"], 0.25, 0.1)
    if life > 0.0:
        crack = add_noise(m, 2.6, 12, 0.75)
        e = ramp(m, crack.outputs["Fac"], [
            (0.485, (0, 0, 0)), (0.5, (1.0, 0.28, 0.05)), (0.515, (0, 0, 0))])
        m.node_tree.links.new(e.outputs["Color"], p.inputs["Emission Color"])
        p.inputs["Emission Strength"].default_value = life
    return m


ROCK = rock_material()
FLOOR = floor_material()
DEAD = crystal_material("dead_crystal", 0.0)
DYING = crystal_material("dying_crystal", 2.2)
IRON, _p = material("iron", (0.09, 0.09, 0.1), 0.42, 0.5, 0.85)
_n = add_noise(IRON, 14.0, 10, 0.7)
_r = ramp(IRON, _n.outputs["Fac"], [(0.4, (0.1, 0.1, 0.11)), (0.62, (0.13, 0.06, 0.035))])
IRON.node_tree.links.new(_r.outputs["Color"], _p.inputs["Base Color"])
bump(IRON, _p, _n.outputs["Fac"], 0.4, 0.01)
MAIL, _p = material("mail", (0.12, 0.12, 0.13), 0.5, 0.5, 0.7)
_n = add_noise(MAIL, 90.0, 2)
bump(MAIL, _p, _n.outputs["Fac"], 0.9, 0.015)
CLOTH, _p = material("cloth", (0.055, 0.03, 0.028), 0.95, 0.1)
_n = add_noise(CLOTH, 7.0, 10, 0.7)
_r = ramp(CLOTH, _n.outputs["Fac"], [(0.35, (0.02, 0.018, 0.02)), (0.65, (0.09, 0.045, 0.036))])
CLOTH.node_tree.links.new(_r.outputs["Color"], _p.inputs["Base Color"])
FROST, _ = material("frost", (0.17, 0.19, 0.22), 0.85, 0.2)
WOOD, _ = material("ash_wood", (0.12, 0.085, 0.055), 0.8, 0.2)
FIRE, _ = material("swallowed_fire", (1, 0.4, 0.1), 0.5, 0, 0, (1.0, 0.36, 0.08), 26.0)
THREAD, _ = material("light_thread", (1, 0.5, 0.2), 0.5, 0, 0, (1.0, 0.45, 0.14), 2.2)


# --- mesh helpers --------------------------------------------------------------


def obj(name, bm, mat, smooth=False, parent=None):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    for f in me.polygons:
        f.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    COL.objects.link(o)
    if parent:
        o.parent = parent
    return o


def loft(bm, rings):
    """Joins rings of equal point counts into a skin and caps both ends."""
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(vs[0])
    for a, b in zip(vs, vs[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(list(reversed(vs[0])))
    bm.faces.new(vs[-1])


def tube(bm, pts, radii, sides=12, squash=1.0):
    pts = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
        s = d.cross(up).normalized()
        t = s.cross(d).normalized()
        rings.append([p + (s * math.cos(a) + t * math.sin(a) * squash) * radii[i]
                      for a in (math.tau * k / sides for k in range(sides))])
    loft(bm, rings)


def ball(bm, at, r, seg=16):
    m = Matrix.LocRotScale(Vector(at), None, Vector(r))
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2 + 2, radius=1.0, matrix=m)


def fbm(p, octaves=5):
    return noise.fractal(p, 1.0, 2.1, octaves)


# --- the cavern ------------------------------------------------------------------


def cavern():
    """An egg-shaped hall, 44 m across, open toward the oath road we stand in."""
    bm = bmesh.new()
    nu, nv = 260, 120
    grid = []
    for j in range(nv + 1):
        row = []
        el = -0.12 + (math.pi * 0.5 + 0.12) * j / nv
        for i in range(nu):
            az = math.tau * i / nu
            d = Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el)))
            r = Vector((23, 25, 21))
            p = Vector((d.x * r.x, 40 + d.y * r.y, d.z * r.z))
            n1 = fbm(p * 0.13, 6) * 3.4
            # Bedded, broken rock: ledges that follow the height.
            n2 = noise.noise(Vector((p.x * 0.12, p.y * 0.12, p.z * 0.9))) * 1.5
            n3 = abs(fbm(p * 0.5 + Vector((9, 1, 4)), 5)) * 1.3
            row.append(bm.verts.new(p + d * (n1 + n2 - n3)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            q = [grid[j][i], grid[j][(i + 1) % nu], grid[j + 1][(i + 1) % nu], grid[j + 1][i]]
            c = sum((v.co for v in q), Vector()) / 4
            if c.y < 27 and abs(c.x) < 13 and c.z < 13:
                continue  # the road's mouth
            if (c.x - 7) ** 2 * 0.09 + (c.y - 46) ** 2 * 0.02 < 1.0 and c.z > 10:
                continue  # the crack to the summit
            bm.faces.new(q)
    obj("cavern", bm, ROCK, True)
    # The road's own walls and roof, near the camera.
    bm = bmesh.new()
    rows = []
    for i in range(150):
        y = -6 + 32.0 * i / 149
        flare = 1.0 + 0.5 * max(0.0, (y - 19) / 7) ** 1.6
        row = []
        for k in range(64):
            a = -0.25 + (math.pi + 0.5) * k / 63
            p = Vector((math.cos(a) * 6.6 * flare, y, math.sin(a) * 6.4 * flare))
            d = Vector((math.cos(a), 0, math.sin(a)))
            row.append(bm.verts.new(p + d * (fbm(p * 0.3, 6) * 1.4 - abs(fbm(p * 0.9, 4)) * 0.7)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(63):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    obj("road_walls", bm, ROCK, True)


def ground_z(x, y):
    p = Vector((x, y, 0))
    z = fbm(p * 0.22, 5) * 0.32 + fbm(p * 1.3, 4) * 0.05
    # A low rise under the marshal's seat.
    return z * 0.7 + 1.5 * math.exp(-((x + 0.5) ** 2 + (y - 45) ** 2) / 40.0)


def ground():
    bm = bmesh.new()
    nx, ny = 230, 330
    vs = [[bm.verts.new((x, y, ground_z(x, y))) for x in (-27 + 54 * i / nx for i in range(nx + 1))]
          for y in (-8 + 78 * (j / ny) ** 1.35 for j in range(ny + 1))]
    for a, b in zip(vs, vs[1:]):
        for k in range(nx):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    obj("ground", bm, FLOOR, True)
    # Rubble: split blocks off the walls.
    for i in range(420):
        if i < 170:
            side = random.choice((-1, 1))
            x, y = side * random.uniform(4.2, 6.5), random.uniform(-3, 21)
        else:
            a, d = random.random() * math.tau, random.uniform(13, 23)
            x, y = math.cos(a) * d, 40 + math.sin(a) * d * 1.05
        if i >= 170 and abs(x) < 6.5 and y < 40:
            continue  # the way in stays clear
        s = random.uniform(0.12, 0.5) * (1.0 if i < 170 else 1.9)
        block(x, y, s, ROCK if random.random() < 0.7 else DEAD)


def block(x, y, s, mat):
    bm = bmesh.new()
    pts = [Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.7, 0.7))) * s
           for _ in range(14)]
    for p in pts:
        bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[g for g in r["geom_interior"] if isinstance(g, bmesh.types.BMVert)],
                     context="VERTS")
    o = obj("block", bm, mat)
    o.location = (x, y, ground_z(x, y) + s * 0.25)


def crystal(at, direction, length, r, mat):
    """One prism: six uneven sides, a chisel tip, growth steps and a snapped end now and then."""
    bm = bmesh.new()
    angs = [math.tau * (k + random.uniform(-0.22, 0.22)) / 6 for k in range(6)]
    rad = [r * random.uniform(0.75, 1.15) for _ in range(6)]
    rings = []
    snapped = random.random() < 0.25
    for t, w in [(0, 1.0), (0.3, 1.02), (0.301, 0.96), (0.62, 0.95), (0.621, 0.9), (0.84, 0.87)]:
        rings.append([Vector((math.cos(a) * q * w, math.sin(a) * q * w, length * t))
                      for a, q in zip(angs, rad)])
    off = Vector((random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), 0)) * r
    tip = []
    for a, q in zip(angs, rad):
        if snapped:
            tip.append(Vector((math.cos(a) * q * 0.86, math.sin(a) * q * 0.86,
                               length * random.uniform(0.86, 0.97))))
        else:
            tip.append(Vector((math.cos(a) * q * 0.1, math.sin(a) * q * 0.22, length)) + off)
    rings.append(tip)
    loft(bm, rings)
    o = obj("crystal", bm, mat)
    b = o.modifiers.new("edge", "BEVEL")
    b.width = min(0.05, r * 0.08)
    b.segments = 2
    b.limit_method = "ANGLE"
    d = Vector(direction).normalized()
    o.matrix_world = Matrix.LocRotScale(Vector(at), d.to_track_quat("Z", "Y"), None)
    return o


def cluster(x, y, z, out, n, length, r, dying=0.0):
    """Prisms fanned round one root, the biggest in the middle."""
    out = Vector(out).normalized()
    for k in range(n):
        f = 1.0 if k == 0 else random.uniform(0.25, 0.75)
        spread = 0.0 if k == 0 else random.uniform(0.25, 0.75)
        d = out + Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.5, 1))) * spread
        root = Vector((x, y, z)) + Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)) * r * 1.6
        mat = DYING if random.random() < dying else DEAD
        crystal(root - d.normalized() * 0.8, d, length * f, r * (0.45 + 0.55 * f), mat)


def crystals():
    # The great ones: leaning in over the seat from the back and both sides.
    for q in [
        (-12.5, 52, -0.5, (0.55, -0.35, 0.85), 9, 17, 1.35, 0.1),
        (11.5, 55, -0.5, (-0.42, -0.4, 0.9), 9, 18, 1.5, 0.1),
        (-17.5, 41, -0.5, (0.8, -0.15, 0.65), 8, 14, 1.1, 0.15),
        (18, 43, -0.5, (-0.85, -0.2, 0.55), 8, 13, 1.15, 0.15),
        (-2, 60, 0, (0.05, -0.35, 1.0), 9, 15, 1.4, 0.0),
        (-15, 29, -0.3, (0.6, 0.15, 0.7), 7, 8, 0.7, 0.2),
        (15, 30, -0.3, (-0.6, 0.1, 0.75), 7, 9, 0.75, 0.2),
        (4, 58, 16, (-0.1, -0.35, -1.0), 7, 9, 0.9, 0.0),
        (-9, 47, 17, (0.25, -0.1, -1.0), 7, 8, 0.8, 0.0),
    ]:
        cluster(*q)
    # Small ones breaking through the floor and along the road's foot.
    for _ in range(46):
        a, d = random.random() * math.tau, random.uniform(11, 21)
        x, y = math.cos(a) * d, 40 + math.sin(a) * d
        if abs(x) < 6.5 and y < 40:
            continue
        cluster(x, y, ground_z(x, y), (-math.cos(a) * 0.5, -math.sin(a) * 0.5, 1), 5,
                random.uniform(0.8, 2.6), random.uniform(0.1, 0.24), 0.12)
    for _ in range(16):
        s = random.choice((-1, 1))
        x, y = s * random.uniform(4.8, 5.9), random.uniform(13, 21)
        cluster(x, y, ground_z(x, y), (-s * 0.5, 0, 1), 5, random.uniform(0.5, 1.2), 0.1, 0.25)


# --- the dead --------------------------------------------------------------------


def sparth(parent, at, rot, scale=1.0):
    bm = bmesh.new()
    tube(bm, [(0, 0, 0), (0.01, 0, 0.9), (0, 0, 1.85)], [0.021, 0.02, 0.018], 8)
    a = obj("haft", bm, WOOD, True, parent)
    bm = bmesh.new()
    # A broad crescent blade, thin at the edge.
    outer = [(0.02 + 0.2 * math.cos(t), 1.6 + 0.24 * math.sin(t))
             for t in (-1.3 + 2.6 * k / 12 for k in range(13))]
    inner = [(0.055, 1.72), (0.02, 1.67), (-0.03, 1.665), (-0.03, 1.535), (0.02, 1.53), (0.055, 1.48)]
    poly = outer + inner
    f, b = [], []
    for x, z in poly:
        th = 0.016 * (1 - min(1.0, x / 0.3)) + 0.002
        f.append(bm.verts.new((x, th, z)))
        b.append(bm.verts.new((x, -th, z)))
    bm.faces.new(f)
    bm.faces.new(list(reversed(b)))
    for k in range(len(f)):
        k2 = (k + 1) % len(f)
        bm.faces.new((f[k2], f[k], b[k], b[k2]))
    e = obj("blade", bm, IRON, False, parent)
    for o in (a, e):
        o.location = at
        o.rotation_euler = rot
        o.scale = (scale,) * 3


def kneeling(x, y, face, i):
    """A gallowglass on one knee, head bowed, both hands on his planted sparth."""
    root = bpy.data.objects.new("kneeler", None)
    COL.objects.link(root)
    root.location = (x, y, ground_z(x, y))
    root.rotation_euler = (random.uniform(-0.04, 0.04), 0, face)
    root.scale = (random.uniform(0.96, 1.06),) * 3
    # Local +x is the way he faces.
    bm = bmesh.new()
    skirt = []
    for t in range(9):
        z = 0.05 + 0.75 * t / 8
        w = 0.44 - 0.2 * (t / 8) ** 0.7
        skirt.append([Vector((math.cos(a) * w * 1.15 + 0.02,
                              math.sin(a) * w * (1 + 0.07 * math.sin(a * 7 + i)), z))
                      for a in (math.tau * k / 28 for k in range(28))])
    skirt.append([Vector((0.05 + math.cos(a) * 0.2, math.sin(a) * 0.27, 1.12))
                  for a in (math.tau * k / 28 for k in range(28))])
    skirt.append([Vector((0.1 + math.cos(a) * 0.13, math.sin(a) * 0.2, 1.24))
                  for a in (math.tau * k / 28 for k in range(28))])
    loft(bm, skirt)
    tube(bm, [(0.1, 0.24, 1.14), (0.3, 0.3, 0.98), (0.5, 0.05, 0.98)], [0.09, 0.08, 0.055])
    tube(bm, [(0.1, -0.24, 1.14), (0.32, -0.28, 0.92), (0.5, -0.03, 0.84)], [0.09, 0.08, 0.055])
    tube(bm, [(0.05, -0.14, 0.45), (0.45, -0.17, 0.5), (0.48, -0.17, 0.05)], [0.13, 0.11, 0.07])
    # Aventail over the shoulders.
    tube(bm, [(0.12, 0, 1.18), (0.17, 0, 1.28), (0.21, 0, 1.4)], [0.24, 0.17, 0.12], 20)
    obj("mail", bm, MAIL, True, root)
    bm = bmesh.new()
    tube(bm, [(0.27, 0, 1.33), (0.235, 0, 1.45), (0.17, 0, 1.56), (0.09, 0, 1.63), (0.05, 0, 1.66)],
         [0.135, 0.14, 0.11, 0.045, 0.006], 18)
    ball(bm, (0.07, 0.27, 1.17), (0.12, 0.09, 0.1))
    ball(bm, (0.07, -0.27, 1.17), (0.12, 0.09, 0.1))
    obj("iron", bm, IRON, True, root)
    # A torn cloak down the back, frost on the shoulders.
    bm = bmesh.new()
    rows = []
    for r in range(10):
        t = r / 9
        rows.append([bm.verts.new((
            -0.1 - 0.42 * t ** 0.8 + 0.035 * math.sin(k * 1.3 + i),
            (k / 12 - 0.5) * (0.5 + 0.6 * t),
            1.24 - 1.2 * t + (0.13 * noise.noise(Vector((k * 0.9, i, 0))) if r == 9 else 0)))
            for k in range(13)])
    for a, b in zip(rows, rows[1:]):
        for k in range(12):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    obj("cloak", bm, CLOTH, True, root)
    bm = bmesh.new()
    for s in (-1, 1):
        ball(bm, (0.045, s * 0.255, 1.215), (0.1, 0.075, 0.055))
    obj("frost", bm, FROST, True, root)
    sparth(root, (0.52, 0.0, -0.02), (random.uniform(-0.05, 0.05), 0.02, random.uniform(0.9, 2.2)))


def fergal():
    """The Lord Marshal, 5.5 m if he stood, sunk in a seat of broken crystal, head
    thrown back and the mouth open wide with the beacon's fire inside."""
    S = 2.85
    root = bpy.data.objects.new("fergal", None)
    COL.objects.link(root)
    root.location = (-0.5, 45, ground_z(-0.5, 45) - 0.2)
    root.rotation_euler = (0, 0, -math.pi / 2)
    root.scale = (S,) * 3
    bm = bmesh.new()
    n = 32
    rings = []
    # Mail from the lap up to the collar, leaning back.
    for z, x, wx, wy in [(0.42, 0.12, 0.4, 0.44), (0.6, 0.02, 0.27, 0.33), (0.76, -0.01, 0.2, 0.27),
                         (1.0, -0.04, 0.25, 0.38), (1.16, -0.08, 0.24, 0.42), (1.28, -0.1, 0.16, 0.26),
                         (1.36, -0.11, 0.12, 0.14)]:
        rings.append([Vector((x + math.cos(a) * wx, math.sin(a) * wy, z))
                      for a in (math.tau * k / n for k in range(n))])
    loft(bm, rings)
    for s in (-1, 1):
        # Thighs forward, shins down, arms along the seat's arms.
        tube(bm, [(0.05, s * 0.2, 0.52), (0.62, s * 0.34, 0.56), (0.66, s * 0.36, 0.5)],
             [0.2, 0.16, 0.14], 16)
        tube(bm, [(-0.08, s * 0.44, 1.18), (0.06, s * 0.6, 0.86), (0.42, s * 0.56, 0.74)],
             [0.13, 0.115, 0.075], 16)
    obj("f_mail", bm, MAIL, True, root)
    bm = bmesh.new()
    for k in range(9):  # torn tabard strips from collar to lap
        y0 = (k - 4) * 0.055
        drop = random.uniform(0.35, 0.95)
        tube(bm, [(0.17 - abs(y0) * 0.3, y0, 1.2), (0.23 - abs(y0) * 0.3, y0 * 1.1, 1.0),
                  (0.215, y0 * 1.1, 0.76), (0.34, y0 * 1.3, 1.2 - drop - 0.1)],
             [0.03, 0.034, 0.03, 0.012], 8, 0.3)
    obj("f_tabard", bm, CLOTH, True, root)
    bm = bmesh.new()
    for s in (-1, 1):
        tube(bm, [(0.66, s * 0.36, 0.55), (0.68, s * 0.38, 0.3), (0.64, s * 0.38, 0.06),
                  (0.8, s * 0.4, 0.03)], [0.135, 0.12, 0.09, 0.05], 14)
        ball(bm, (0.68, s * 0.355, 0.56), (0.13, 0.12, 0.12))
        for k in range(3):  # lapped shoulder plates
            ball(bm, (-0.07 + k * 0.01, s * (0.44 + k * 0.045), 1.24 - k * 0.09),
                 (0.21 - k * 0.015, 0.15, 0.1))
        ball(bm, (0.46, s * 0.56, 0.75), (0.12, 0.085, 0.07))
        for k in range(4):
            tube(bm, [(0.52, s * 0.56 + (k - 1.5) * 0.04, 0.76), (0.6, s * 0.56 + (k - 1.5) * 0.045, 0.74),
                      (0.63, s * 0.56 + (k - 1.5) * 0.045, 0.66)], [0.022, 0.02, 0.014], 8)
    obj("f_plate", bm, IRON, True, root)
    # The head: an open iron skull-cap over a face stretched round the mouth.
    head = Matrix.Translation((-0.1, 0, 1.5)) @ Euler((0, -0.62, 0)).to_matrix().to_4x4()
    bm = bmesh.new()
    seg, rows = 34, 22
    vs = []
    for j in range(rows + 1):
        el = -math.pi / 2 + math.pi * j / rows
        row = []
        for i in range(seg):
            az = math.tau * i / seg
            p = Vector((math.cos(az) * math.cos(el) * 0.165, math.sin(az) * math.cos(el) * 0.14,
                        math.sin(el) * 0.2))
            row.append(bm.verts.new(head @ p))
        vs.append(row)
    for j in range(rows):
        for i in range(seg):
            q = [vs[j][i], vs[j][(i + 1) % seg], vs[j + 1][(i + 1) % seg], vs[j + 1][i]]
            c = head.inverted() @ (sum((v.co for v in q), Vector()) / 4)
            if c.x > 0.06 and (c.y / 0.075) ** 2 + ((c.z + 0.055) / 0.105) ** 2 < 1:
                continue
            bm.faces.new(q)
    sk = obj("f_head", bm, CLOTH, True, root)
    sk.modifiers.new("thick", "SOLIDIFY").thickness = 0.02
    bm = bmesh.new()
    cap = []
    for z, w in [(0.03, 0.18), (0.09, 0.178), (0.16, 0.14), (0.22, 0.08), (0.29, 0.01)]:
        cap.append([head @ Vector((math.cos(a) * w * 1.02 - 0.012, math.sin(a) * w * 0.9, z))
                    for a in (math.tau * k / 24 for k in range(24))])
    loft(bm, cap)
    for s in (-1, 1):
        tube(bm, [head @ Vector((-0.02, s * 0.155, 0.05)), head @ Vector((-0.01, s * 0.15, -0.09)),
                  head @ Vector((0.03, s * 0.11, -0.2))], [0.05, 0.048, 0.02], 10, 0.5)
    obj("f_helm", bm, IRON, True, root)
    bm = bmesh.new()
    ball(bm, head @ Vector((0.0, 0, -0.055)), (0.09, 0.06, 0.08))
    obj("f_fire", bm, FIRE, True, root)
    mouth = Matrix.LocRotScale(root.location, root.rotation_euler, root.scale) @ (
        head @ Vector((0.15, 0, -0.055)))
    # A tattered mantle poured over the seat.
    bm = bmesh.new()
    rows = []
    for r in range(18):
        t = r / 17
        rows.append([bm.verts.new((
            -0.2 - 0.3 * t + 0.05 * math.sin(k * 1.1) * t,
            (k / 24 - 0.5) * (0.95 + 1.3 * t),
            1.24 - 1.15 * t ** 0.8 + (0.2 * noise.noise(Vector((k * 0.8, 3.3, 0))) if r > 15 else 0)))
            for k in range(25)])
    for a, b in zip(rows, rows[1:]):
        for k in range(24):
            if random.random() < 0.04:
                continue
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    obj("f_mantle", bm, CLOTH, True, root)
    sparth(root, (0.55, 0.78, -0.02), (0.1, 0.05, 0.4), 1.05)
    # The seat: snapped prisms heaped behind and beside him.
    for k in range(26):
        a = random.uniform(0.15, math.pi - 0.15)
        d = random.uniform(1.6, 3.0)
        x, y = -0.5 + math.cos(a) * d, 45.4 + math.sin(a) * d * 0.7
        lean = (math.cos(a) * 0.45, math.sin(a) * 0.4, 1)
        crystal((x, y, ground_z(x, y) - 0.6), lean, random.uniform(2.2, 6.0),
                random.uniform(0.22, 0.5), DEAD)
    return mouth


def threads(mouth):
    """The last light of the seams, drawn through the air into the open mouth."""
    ends = []
    for q in [(-13, 34, 1.2), (-9, 30, 0.7), (13, 33, 1.4), (10, 38, 0.8), (-14, 45, 5.0),
              (14, 48, 6.0), (-5, 27, 0.4), (6, 28, 0.5), (3, 57, 13.0), (-9, 54, 9.0)]:
        ends.append(Vector(q))
    for i, e in enumerate(ends):
        for s in range(4):
            a = e + Vector([random.uniform(-0.5, 0.5) for _ in range(3)])
            mid = a.lerp(mouth, 0.5) + Vector((random.uniform(-1.5, 1.5), random.uniform(-1.5, 0.5),
                                              random.uniform(1.5, 4.0)))
            pre = mouth + (mid - mouth).normalized() * 0.9 + Vector((0, -0.5, 0.3))
            pts = []
            for k in range(41):
                t = k / 40
                p = (a * (1 - t) ** 3 + mid * 3 * t * (1 - t) ** 2 + pre * 3 * t * t * (1 - t)
                     + mouth * t ** 3)
                w = noise.noise_vector(Vector((t * 5, i * 3.1, s * 1.7))) * 0.35 * math.sin(math.pi * t)
                pts.append(p + w)
            bm = bmesh.new()
            tube(bm, pts, [0.0015 + 0.006 * (k / 40) ** 1.5 for k in range(41)], 5)
            obj("thread", bm, THREAD, True)
    # Sparks riding the threads.
    bm = bmesh.new()
    for _ in range(700):
        e = random.choice(ends)
        t = random.random() ** 0.6
        p = e.lerp(mouth, t) + Vector([random.gauss(0, 0.5 * (1.1 - t)) for _ in range(3)])
        p.z += math.sin(math.pi * t) * 1.6
        bmesh.ops.create_icosphere(bm, subdivisions=0, radius=random.uniform(0.006, 0.018),
                                   matrix=Matrix.Translation(p))
    obj("sparks", bm, THREAD)


# --- light and camera ---------------------------------------------------------------


def lamp(kind, at, energy, color, size, target=None, **kw):
    d = bpy.data.lights.new(kind, kind)
    d.energy = energy
    d.color = color
    if kind == "AREA":
        d.size = size
    else:
        d.shadow_soft_size = size
    for k, v in kw.items():
        setattr(d, k, v)
    o = bpy.data.objects.new("lamp", d)
    COL.objects.link(o)
    o.location = at
    if target:
        o.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    o.visible_camera = False
    return o


def lighting(mouth):
    # Daylight down the crack from the summit: the only cold light.
    lamp("SPOT", (7.5, 47, 40), 1100000, (0.62, 0.76, 1.0), 1.2, (4.5, 42, 0),
         spot_size=0.5, spot_blend=0.7)
    # What the snow light leaves in the hall and on the road behind us.
    lamp("AREA", (6, 44, 17), 3400, (0.42, 0.55, 0.85), 12, (0, 42, 0))
    lamp("AREA", (0, 9, 5.0), 420, (0.45, 0.55, 0.8), 5, (0, 24, 1.0))
    # The swallowed beacon.
    lamp("POINT", mouth + Vector((0, -0.7, 0.35)), 1700, (1.0, 0.42, 0.12), 0.18)
    for q in [(-13, 34, 1.6), (13, 33, 1.8), (-9, 30, 1.0)]:
        lamp("POINT", q, 150, (1.0, 0.4, 0.12), 0.3)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.03, 0.05, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.25
    # Breath-cold air: thin haze so the shaft shows.
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1, matrix=Matrix.LocRotScale((0, 34, 14), None, (60, 84, 32)))
    m = bpy.data.materials.new("air")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    v = nt.nodes.new("ShaderNodeVolumeScatter")
    v.inputs["Density"].default_value = 0.0075
    v.inputs["Anisotropy"].default_value = 0.35
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(v.outputs[0], o.inputs["Volume"])
    obj("air", bm, m)


def camera():
    c = bpy.data.cameras.new("cam")
    c.lens = 24
    c.dof.use_dof = True
    c.dof.focus_distance = 26
    c.dof.aperture_fstop = 4.0
    o = bpy.data.objects.new("cam", c)
    COL.objects.link(o)
    o.location = (1.1, 11.5, 2.15)
    o.rotation_euler = (Vector((0.2, 45, 6.4)) - o.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = o


cavern()
ground()
crystals()
for i in range(9):
    for s in (-1, 1):
        if (i, s) in ((3, 1),):
            continue  # one place is empty
        y = 15.2 + i * 2.05 + random.uniform(-0.15, 0.15)
        kneeling(s * (random.uniform(2.9, 3.2) + 0.17 * i), y, math.pi / 2 + s * random.uniform(0.15, 0.5), i)
mouth_at = fergal()
threads(mouth_at)
lighting(mouth_at)
camera()

r = sc.render
r.engine = "CYCLES"
sc.cycles.samples = SPP
sc.cycles.use_denoising = True
sc.cycles.volume_bounces = 0
sc.cycles.max_bounces = 5
sc.cycles.volume_step_rate = 4
r.resolution_x, r.resolution_y, r.resolution_percentage = 1600, 900, PCT
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = 0.35
r.filepath = OUT
bpy.ops.render.render(write_still=True)
