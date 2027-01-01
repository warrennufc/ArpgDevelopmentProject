"""Models and renders the metal and wood of the interface: frames, rings, bars and studs.

    python3 docs/art/ui/build_frames.py OUT [name ...]

Needs bpy (5.1.2 was used). Every piece is modelled here from plain shapes and knotwork
curves, lit from the upper left and seen from straight above, 1 Blender unit = 100 pixels
of the finished picture. Sizes are about twice what a 1080p screen shows, so 1440p and 4K
stay sharp.
"""

import math
import sys

import bpy

PX = 100.0


def material(name, dark, light, metallic, rough, scale=6.0, bump=0.25):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    noise = n.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 9
    noise.inputs["Roughness"].default_value = 0.65
    l.new(geo.outputs["Position"], noise.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[1].position = 0.68
    ramp.color_ramp.elements[0].color = (*dark, 1)
    ramp.color_ramp.elements[1].color = (*light, 1)
    l.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    # Hollows keep their dirt: what other shapes crowd is darker.
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.14
    mul = n.new("ShaderNodeMixRGB")
    mul.blend_type = "MULTIPLY"
    mul.inputs["Fac"].default_value = 0.85
    l.new(ramp.outputs["Color"], mul.inputs["Color1"])
    l.new(ao.outputs["Color"], mul.inputs["Color2"])
    l.new(mul.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = rough
    bm = n.new("ShaderNodeBump")
    bm.inputs["Strength"].default_value = bump
    bm.inputs["Distance"].default_value = 0.03
    l.new(noise.outputs["Fac"], bm.inputs["Height"])
    l.new(bm.outputs["Normal"], b.inputs["Normal"])
    return m


def start(w, h):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 48
    s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = w, h
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.10, 0.12, 0.16, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    s.world = world
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = max(w, h) / PX
    ob = bpy.data.objects.new("c", cam)
    ob.location = (0, 0, 20)
    s.collection.objects.link(ob)
    s.camera = ob
    for loc, energy, size, colour in (
        ((-7, 8, 9), 1500, 5, (1.0, 0.93, 0.82)),
        ((8, -3, 5), 260, 4, (0.45, 0.6, 1.0)),
        ((0, 9, 3), 420, 3, (1.0, 0.95, 0.9)),
    ):
        la = bpy.data.lights.new("l", "AREA")
        la.energy, la.size, la.color = energy, size, colour
        lo = bpy.data.objects.new("l", la)
        lo.location = loc
        lo.rotation_euler = (-lo.location).to_track_quat("-Z", "Y").to_euler()
        s.collection.objects.link(lo)
    return {
        "bronze": material("bronze", (0.09, 0.055, 0.025), (0.50, 0.33, 0.15), 1.0, 0.42),
        "iron": material("iron", (0.018, 0.018, 0.02), (0.11, 0.11, 0.12), 0.9, 0.48),
        "oak": material("oak", (0.004, 0.004, 0.004), (0.012, 0.009, 0.008), 0.0, 0.75, 5.0, 0.5),
        "pale": material("pale", (0.20, 0.17, 0.13), (0.62, 0.56, 0.46), 1.0, 0.38),
    }


def link(ob, mat):
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    return ob


def tube(points, r, mat, closed=False, flat=1.0):
    """A rod through points; flat < 1 squashes it to a band."""
    cu = bpy.data.curves.new("t", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 5
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for p, q in zip(sp.points, points):
        p.co = (*q, 1)
    sp.use_cyclic_u = closed
    sp.use_smooth = True
    ob = link(bpy.data.objects.new("t", cu), mat)
    ob.scale.z = flat
    return ob


def torus(R, r, mat, z=0.0, flat=1.0, at=(0, 0)):
    pts = [(at[0] + R * math.cos(a), at[1] + R * math.sin(a), z / flat)
           for a in (2 * math.pi * i / 180 for i in range(180))]
    return tube(pts, r, mat, True, flat)


def plate(outline, height, mat, bevel=0.04, holes=(), z=0.0):
    """A flat piece cut to an outline, with rounded edges."""
    cu = bpy.data.curves.new("p", "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    cu.extrude = height / 2
    cu.bevel_depth = bevel
    cu.bevel_resolution = 3
    for line in (outline, *holes):
        sp = cu.splines.new("POLY")
        sp.points.add(len(line) - 1)
        for p, q in zip(sp.points, line):
            p.co = (q[0], q[1], 0, 1)
        sp.use_cyclic_u = True
    ob = link(bpy.data.objects.new("p", cu), mat)
    ob.location.z = z
    return ob


def dome(x, y, r, mat, z=0.0, flat=0.6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=(x, y, z))
    ob = bpy.context.object
    ob.scale.z = flat
    bpy.ops.object.shade_smooth()
    ob.data.materials.append(mat)
    return ob


def rect(w, h, cut=0.0):
    a, b = w / 2, h / 2
    if cut <= 0:
        return [(-a, -b), (a, -b), (a, b), (-a, b)]
    c = cut
    return [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c),
            (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]


def circle(r, n=160, at=(0, 0)):
    return [(at[0] + r * math.cos(2 * math.pi * i / n), at[1] + r * math.sin(2 * math.pi * i / n))
            for i in range(n)]


def braid_ring(R, width, waves, r, mat, strands=3, a0=0.0, a1=2 * math.pi, z=0.0, lift=0.045):
    """Plaited strands laid along an arc: they really pass over and under each other."""
    closed = abs(a1 - a0 - 2 * math.pi) < 1e-6
    steps = int(900 * (a1 - a0) / (2 * math.pi))
    for s in range(strands):
        ph = 2 * math.pi * s / strands
        pts = []
        for i in range(steps + (0 if closed else 1)):
            a = a0 + (a1 - a0) * i / steps
            t = waves * (a - a0) + ph
            rr = R + width * math.sin(t)
            pts.append((rr * math.cos(a), rr * math.sin(a), z + lift * math.sin(2 * t)))
        tube(pts, r, mat, closed)


def braid_line(x0, x1, y, width, waves, r, mat, strands=3, z=0.0, lift=0.045, upright=False):
    steps = 400
    for s in range(strands):
        ph = 2 * math.pi * s / strands
        pts = []
        for i in range(steps + 1):
            u = i / steps
            t = 2 * math.pi * waves * u + ph
            fade = min(1.0, min(u, 1 - u) * waves * 2.5)
            a = x0 + (x1 - x0) * u
            b = y + width * math.sin(t) * fade
            p = (b, a) if upright else (a, b)
            pts.append((*p, z + lift * math.sin(2 * t) * fade))
        tube(pts, r, mat)


def corner_knot(x, y, size, r, mat, z=0.0):
    """One endless strand that crosses itself: a four-looped knot, set square in a corner."""
    pts = []
    for i in range(360):
        t = 2 * math.pi * i / 360
        px = size * (0.62 * math.cos(t) + 0.45 * math.cos(3 * t))
        py = size * (0.62 * math.sin(t) - 0.45 * math.sin(3 * t))
        pts.append((x + px, y + py, z + 0.05 * math.sin(4 * t + 0.4)))
    tube(pts, r, mat, True)


def lozenge(x, y, w, h, mat, z=0.0, bevel=0.03):
    return plate([(x - w, y), (x, y - h), (x + w, y), (x, y + h)], 0.06, mat, bevel, z=z)


# --- the pieces ---------------------------------------------------------------------------------


def vessel():
    """The life vessel's ring: a penannular brooch, its two ends biting a dark stud below."""
    m = start(640, 640)
    R = 2.72
    plate(circle(R + 0.34), 0.10, m["iron"], 0.05, [circle(R - 0.34)])
    torus(R + 0.33, 0.055, m["bronze"], 0.10)
    torus(R - 0.33, 0.065, m["bronze"], 0.10)
    gap = math.radians(17)
    down = -math.pi / 2
    braid_ring(R, 0.17, 21, 0.055, m["bronze"], 3, down + gap, down + 2 * math.pi - gap, 0.13)
    for side in (-1, 1):
        a = down + side * gap * 0.86
        x, y = R * math.cos(a), R * math.sin(a)
        dome(x, y, 0.36, m["bronze"], 0.1, 0.55)
        torus(0.24, 0.035, m["pale"], 0.27, at=(x, y))
        dome(x, y, 0.15, m["iron"], 0.27, 0.7)
    dome(0, -R - 0.02, 0.25, m["iron"], 0.15, 0.8)
    for k in range(3):
        a = math.pi / 2 + math.radians(120) * k + math.radians(0)
        if k == 0:
            lozenge(R * math.cos(a), R * math.sin(a), 0.22, 0.30, m["pale"], 0.24)
            dome(R * math.cos(a), R * math.sin(a), 0.10, m["iron"], 0.32, 0.7)


def slot():
    """A square place for a skill: iron plate, bronze lip, a stud in each corner."""
    m = start(192, 192)
    plate(rect(1.84, 1.84, 0.14), 0.10, m["iron"], 0.03, [rect(1.42, 1.42)])
    w = 0.74
    tube([(-w, -w, 0.1), (w, -w, 0.1), (w, w, 0.1), (-w, w, 0.1)], 0.035, m["bronze"], True)
    for x in (-1, 1):
        for y in (-1, 1):
            lozenge(0.80 * x, 0.80 * y, 0.11, 0.11, m["bronze"], 0.08, 0.02)


def slot_round():
    m = start(192, 192)
    plate(circle(0.90), 0.10, m["iron"], 0.03, [circle(0.70)])
    torus(0.70, 0.035, m["bronze"], 0.08)
    torus(0.88, 0.022, m["bronze"], 0.06)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        dome(0.80 * math.cos(a), 0.80 * math.sin(a), 0.055, m["bronze"], 0.07)


def slot_capstone():
    m = start(256, 256)
    plate(circle(1.12), 0.10, m["iron"], 0.03, [circle(0.82)])
    torus(0.82, 0.04, m["bronze"], 0.09)
    torus(1.12, 0.03, m["bronze"], 0.06)
    braid_ring(0.97, 0.085, 13, 0.026, m["bronze"], 2, z=0.10, lift=0.025)
    for k in range(4):
        a = k * math.pi / 2
        lozenge(1.10 * math.cos(a), 1.10 * math.sin(a), 0.13, 0.13, m["pale"], 0.10, 0.02)


def bar():
    """The beam the skills stand on."""
    m = start(1560, 232)
    plate(rect(15.1, 1.86, 0.3), 0.16, m["oak"], 0.05)
    for y in (-0.93, 0.93):
        tube([(-7.3, y, 0.1), (7.3, y, 0.1)], 0.045, m["bronze"])
    for x in (-1, 1):
        plate([(x * 7.68, -0.62), (x * 7.38, -0.97), (x * 6.95, -0.97), (x * 6.95, 0.97),
               (x * 7.38, 0.97), (x * 7.68, 0.62)][:: x], 0.12, m["iron"], 0.04, z=0.08)
        braid_line(-0.72, 0.72, x * 7.27, 0.13, 2.5, 0.042, m["bronze"], 3, 0.2, 0.035, True)


def panel():
    """The frame of every window, stretched in nine parts: corners 96 pixels."""
    m = start(512, 512)
    e = 2.44
    plate(rect(5.04, 5.04, 0.20), 0.08, m["iron"], 0.02, [rect(4.66, 4.66)])
    for k, r, name in ((e, 0.030, "bronze"), (2.335, 0.020, "bronze")):
        tube([(-k, -k, 0.07), (k, -k, 0.07), (k, k, 0.07), (-k, k, 0.07)], r, m[name], True)
    for x in (-1, 1):
        for y in (-1, 1):
            cx, cy = 2.13 * x, 2.13 * y
            plate([(cx + px, cy + py) for px, py in rect(0.78, 0.78, 0.16)], 0.08, m["iron"], 0.03, z=0.03)
            corner_knot(cx, cy, 0.30, 0.036, m["bronze"], 0.14)


def map_frame():
    """The small map's frame: thinner than a window's, nothing in the corners but studs."""
    m = start(256, 256)
    plate(rect(2.50, 2.50, 0.12), 0.06, m["iron"], 0.02, [rect(2.24, 2.24)])
    k = 1.14
    tube([(-k, -k, 0.06), (k, -k, 0.06), (k, k, 0.06), (-k, k, 0.06)], 0.022, m["bronze"], True)
    for x in (-1, 1):
        for y in (-1, 1):
            lozenge(1.16 * x, 1.16 * y, 0.11, 0.11, m["bronze"], 0.07, 0.02)


def cell():
    """A place in the bag, stretched in nine parts."""
    m = start(128, 128)
    plate(rect(1.24, 1.24), 0.06, m["iron"], 0.015, [rect(1.10, 1.10)])
    k = 0.57
    tube([(-k, -k, 0.04), (k, -k, 0.04), (k, k, 0.04), (-k, k, 0.04)], 0.014, m["pale"], True)


def button():
    m = start(320, 112)
    plate(rect(3.06, 0.98, 0.16), 0.08, m["oak"], 0.03)
    plate(rect(3.12, 1.04, 0.18), 0.10, m["iron"], 0.02, [rect(2.92, 0.84, 0.12)])
    line = [(x, y, 0.09) for x, y in rect(2.92, 0.84, 0.12)]
    tube(line, 0.022, m["bronze"], True)


def rule():
    """A dividing line with a small knot in its middle."""
    m = start(800, 64)
    for x in (-1, 1):
        cu = tube([(x * 0.42, 0, 0), (x * 3.9, 0, 0)], 0.022, m["bronze"])
        cu.data.splines[0].points[1].radius = 0.1
    lozenge(0, 0, 0.17, 0.17, m["bronze"], 0.02, 0.02)
    for x in (-1, 1):
        lozenge(x * 0.33, 0, 0.07, 0.07, m["bronze"], 0.0, 0.01)


def foe_plate():
    """The enemy's life at the top of the screen: a long trough between two bronze ends."""
    m = start(1040, 96)
    plate(rect(9.7, 0.56), 0.08, m["iron"], 0.02, [rect(9.46, 0.34)])
    tube([(-4.72, -0.17, 0.06), (4.72, -0.17, 0.06)], 0.016, m["bronze"])
    tube([(-4.72, 0.17, 0.06), (4.72, 0.17, 0.06)], 0.016, m["bronze"])
    for x in (-1, 1):
        lozenge(x * 4.84, 0, 0.26, 0.38, m["bronze"], 0.08, 0.03)
        lozenge(x * 4.84, 0, 0.12, 0.18, m["iron"], 0.16, 0.02)


PIECES = [vessel, slot, slot_round, slot_capstone, bar, panel, map_frame, cell, button, rule, foe_plate]


def main():
    out, names = sys.argv[1], sys.argv[2:]
    for piece in PIECES:
        if names and piece.__name__ not in names:
            continue
        piece()
        bpy.context.scene.render.filepath = f"{out}/{piece.__name__}.png"
        bpy.ops.render.render(write_still=True)
        print("wrote", piece.__name__)


if __name__ == "__main__":
    main()
