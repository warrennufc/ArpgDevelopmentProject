"""Renders the bag's item pictures from the game's own models, one for each kind of gear.

    python3 docs/art/ui/build_items.py assets assets/ui/items [name ...]

Needs bpy (5.1.2 was used). Diablo 4's team found that a picture taken of the model itself
reads best at the size of a bag's cell; the same is done here with our own class kits. The
torc, the ring and the cloth belt's knot are modelled here, since no kit has them yet.
PLACEHOLDER: a kind has one picture for all its bands until Art has a model for each.
"""

import math
import sys

import bpy
from mathutils import Matrix, Vector

# picture: (kit, objects, turn about x / y / z in degrees, width to height of the cell)
TALL = (256, 384)
ITEMS = {
    "head_plate": ("models/gear/riveted_coif_soldier", [""], (0, 0, 28), TALL),
    "chest_plate": ("models/gear/riveted_hauberk_soldier", [""], (0, 0, 18), TALL),
    "gloves_plate": ("characters/warrior", ["Hands_Gloves"], "pair", TALL),
    "boots_plate": ("models/gear/riveted_greaves_soldier", [""], "boots", TALL),
    "head_leather": ("characters/ranger", ["Head_Hood"], (0, 0, 28), TALL),
    "chest_leather": ("characters/ranger", ["Chest_Jerkin", "Chest_Leine", "Belt"], (0, 0, 18), TALL),
    "gloves_leather": ("characters/ranger", ["Hands_Bracers"], "pair", TALL),
    "boots_leather": ("characters/ranger", ["Feet_Brogues"], "boots", TALL),
    "head_runecloth": ("characters/mage", ["Head_Cowl"], (0, 0, 28), TALL),
    "chest_runecloth": ("characters/mage", ["Chest_Robe", "Chest_Sleeve", "Belt"], (0, 0, 18), TALL),
    "gloves_runecloth": ("characters/mage", ["Hands"], "pair", TALL),
    "boots_runecloth": ("characters/mage", ["Feet_SoftBoots"], "boots", TALL),
    "two_hand_axe": ("characters/warrior", ["MainHand_Sparth"], "long", TALL),
    "one_hand_axe": ("characters/warrior_alt", ["MainHand_BeardedAxe"], "long", TALL),
    "shield": ("characters/warrior_alt", ["OffHand_Targe"], "disc", TALL),
    "bow": ("characters/ranger", ["MainHand_Longbow"], "long", TALL),
    "dagger": ("characters/ranger_alt", ["MainHand_Skean"], "long", TALL),
    "staff": ("characters/mage", ["MainHand_Staff"], "long", TALL),
    "wand": ("characters/mage_alt", ["MainHand_Wand"], "long", TALL),
    "focus": ("characters/mage_alt", ["OffHand_Focus"], (0, 0, 20), TALL),
    "belt": ("characters/warrior", ["Belt"], (35, 0, 20), TALL),
    "ring": (None, [], (0, 0, 0), TALL),
    "ring_blue": (None, [], (0, 0, 0), TALL),
    "ring_yellow": (None, [], (0, 0, 0), TALL),
    "ring_purple": (None, [], (0, 0, 0), TALL),
    "ring_white": (None, [], (0, 0, 0), TALL),
    "amulet": (None, [], (0, 0, 0), TALL),
}


# What the early class kits are made of. Their own paint is too dull to read in a cell:
# (colour in the hollows, colour on the ridges, metallic, roughness, size of the grain)
LEATHER = ((0.016, 0.007, 0.003), (0.125, 0.052, 0.018), 0.0, 0.5, 26)
HIDE = ((0.012, 0.010, 0.005), (0.075, 0.062, 0.032), 0.0, 0.6, 26)
LINEN = ((0.05, 0.04, 0.026), (0.24, 0.19, 0.125), 0.0, 0.85, 60)
WOOL = ((0.008, 0.011, 0.022), (0.05, 0.066, 0.115), 0.0, 0.9, 60)
STUFF = {
    "Hands_Gloves": LEATHER, "Hands_Bracers": LEATHER, "Feet_Brogues": LEATHER,
    "Belt": LEATHER, "Chest_Jerkin": LEATHER, "Head_Hood": HIDE, "Chest_Leine": LINEN,
    "Chest_Robe": WOOL, "Chest_Sleeve": WOOL, "Head_Cowl": WOOL, "Hands_Wraps": LINEN,
    "Feet_SoftBoots": HIDE, "Belt_RopeSash": LINEN,
}


def stuff(name, hollow, ridge, metallic, rough, grain):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    at = n.new("ShaderNodeTexCoord")
    wide, fine = n.new("ShaderNodeTexNoise"), n.new("ShaderNodeTexNoise")
    wide.inputs["Scale"].default_value, wide.inputs["Detail"].default_value = 7, 8
    fine.inputs["Scale"].default_value, fine.inputs["Detail"].default_value = grain, 6
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.32, 0.68
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = (*hollow, 1), (*ridge, 1)
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.6, 0.006
    for t in (wide, fine):
        l.new(at.outputs["Object"], t.inputs["Vector"])
    l.new(wide.outputs["Fac"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], b.inputs["Base Color"])
    l.new(fine.outputs["Fac"], bump.inputs["Height"])
    l.new(bump.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metallic, rough
    return m


def richer(mat, colour=1.9, light=1.7):
    """The kit's own paint, with more colour and light than the game's picture needs."""
    t = mat.node_tree
    b = next((n for n in t.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if b is None or not b.inputs["Base Color"].links:
        return
    hsv = t.nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Saturation"].default_value, hsv.inputs["Value"].default_value = colour, light
    t.links.new(b.inputs["Base Color"].links[0].from_socket, hsv.inputs["Color"])
    t.links.new(hsv.outputs["Color"], b.inputs["Base Color"])
    if b.inputs["Emission Color"].links:
        glow = t.nodes.new("ShaderNodeMixRGB")
        glow.blend_type = "MULTIPLY"
        glow.inputs["Fac"].default_value = 1
        glow.inputs["Color2"].default_value = (0.25, 0.45, 1.0, 1)
        t.links.new(b.inputs["Emission Color"].links[0].from_socket, glow.inputs["Color1"])
        t.links.new(glow.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 0.5


def metal(name, colour, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*colour, 1)
    b.inputs["Metallic"].default_value = 1
    b.inputs["Roughness"].default_value = rough
    return m


def rod(points, r, mat, closed=False):
    cu = bpy.data.curves.new("rod", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 6
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for p, q in zip(sp.points, points):
        p.co = (*q, 1)
    sp.use_cyclic_u = closed
    sp.use_smooth = True
    ob = bpy.data.objects.new("rod", cu)
    ob.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def ball(at, r, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=at)
    bpy.ops.object.shade_smooth()
    bpy.context.object.data.materials.append(mat)
    return bpy.context.object


def twisted(a0, a1, R, strands, turns, off, r, mat, squash=1.0):
    """Wires wound round each other along an arc in the picture's plane."""
    made = []
    for s in range(strands):
        pts = []
        for i in range(401):
            u = i / 400
            a = a0 + (a1 - a0) * u
            t = 2 * math.pi * (turns * u + s / strands)
            rr = R + off * math.cos(t)
            pts.append((rr * math.cos(a), off * math.sin(t), rr * math.sin(a) * squash))
        made.append(rod(pts, r, mat))
    return made


def torc():
    gold, dark = metal("gold", (0.36, 0.21, 0.07), 0.36), metal("dark", (0.06, 0.05, 0.05), 0.4)
    gap = math.radians(20)
    made = twisted(-math.pi / 2 + gap, 1.5 * math.pi - gap, 1.0, 3, 14, 0.055, 0.058, gold, 1.12)
    for side in (-1, 1):
        a = -math.pi / 2 + side * gap
        at = (math.cos(a), 0, math.sin(a) * 1.12)
        made += [ball(at, 0.19, gold), ball((at[0], -0.15, at[2]), 0.08, dark)]
    return made


# The ring's stone for each element, as its name in data/items/gear_bases.json says.
GEMS = {
    "ring": (0.10, 0.004, 0.006),
    "ring_blue": (0.006, 0.035, 0.22),
    "ring_yellow": (0.34, 0.17, 0.01),
    "ring_purple": (0.10, 0.012, 0.19),
    "ring_white": (0.62, 0.66, 0.70),
}


def ring(gem):
    silver, dark = metal("silver", (0.22, 0.22, 0.24), 0.34), metal("gem", gem, 0.12)
    made = twisted(0, 2 * math.pi, 1.0, 2, 11, 0.07, 0.085, silver)
    made += [ball((0, 0, 1.12), 0.30, silver), ball((0, -0.16, 1.18), 0.21, dark)]
    for ob in made:
        ob.matrix_world = Matrix.Rotation(math.radians(38), 4, "Z") @ ob.matrix_world
    return made


def scene(size):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 40
    s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = size
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.42, 0.55, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    s.world = w


def light(at, energy, size, colour):
    la = bpy.data.lights.new("l", "AREA")
    la.energy, la.size, la.color = energy, size, colour
    ob = bpy.data.objects.new("l", la)
    ob.location = at
    ob.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)


def points_of(obs):
    deps = bpy.context.evaluated_depsgraph_get()
    found = []
    for ob in obs:
        e = ob.evaluated_get(deps)
        me = e.to_mesh()
        found += [e.matrix_world @ v.co for v in me.vertices]
    return found


def only_side(ob, sign):
    """Keeps one of a pair that is a single mesh."""
    me = ob.data
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(me)
    gone = [v for v in bm.verts if (ob.matrix_world @ v.co).x * sign < 0]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(me)
    bm.free()


def long_way(obs, point_up=False, most=2.4):
    """Lays a weapon along the picture's diagonal, its flat to the viewer."""
    import numpy as np

    pts = np.array([tuple(p) for p in points_of(obs)])
    mid = pts.mean(0)
    _, _, axes = np.linalg.svd(pts - mid, full_matrices=False)
    along, flat = Vector(axes[0]), Vector(axes[1])
    if (pts @ axes[0]).std() and along.z < 0:
        along = -along
    ends = (pts - mid) @ np.array(along)
    wide = np.abs((pts - mid) @ np.array(flat))
    if wide[ends > 0].max() < wide[ends < 0].max():
        along = -along  # the head goes up
    if point_up:
        along = -along
    face = along.cross(flat)
    to = Matrix((flat, face, along)).to_4x4() @ Matrix.Translation(-Vector(mid))
    # A haft as thin as the real one is a hair in a cell: it is drawn up to 2.4 times as thick.
    thick = min(most, max(1.0, 0.27 * (ends.max() - ends.min()) / (2 * wide.max())))
    to = Matrix.Diagonal((thick, thick, 1, 1)) @ to
    return Matrix.Rotation(math.radians(28), 4, "Y") @ to


def build(name, assets):
    kit, parts, turn, size = ITEMS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene(size)
    if kit is None:
        obs = torc() if name == "amulet" else ring(GEMS[name])
    else:
        bpy.ops.import_scene.gltf(filepath=f"{assets}/{kit}.glb")
        obs = []
        for ob in list(bpy.data.objects):
            if ob.type == "MESH" and ob.data.materials and any(ob.name.startswith(p) for p in parts):
                obs.append(ob)
        for ob in list(bpy.data.objects):
            if ob.type == "MESH" and ob not in obs:
                bpy.data.objects.remove(ob)
        for ob in obs:
            world = ob.matrix_world.copy()
            ob.modifiers.clear()
            ob.parent = None
            ob.matrix_world = world
            for p in ob.data.polygons:
                p.use_smooth = True
            made_of = max((k for k in STUFF if ob.name.startswith(k)), key=len, default="")
            if made_of:
                ob.data.materials.clear()
                ob.data.materials.append(stuff(made_of, *STUFF[made_of]))
        for mat in {m for ob in obs for m in ob.data.materials if m.name.split(".")[0] not in STUFF}:
            if kit.startswith("characters"):
                richer(mat)
    bpy.context.view_layer.update()
    if turn == "pair":
        # One glove, upright with its fingers up, the back of the hand to the viewer.
        for ob in obs:
            only_side(ob, 1)
        obs = [ob for ob in obs if len(ob.data.vertices)]
        m = Matrix.Rotation(math.radians(-132), 4, "Y") @ Matrix.Rotation(math.radians(80), 4, "X")
    elif turn == "boots":
        # One boot twice, the second a step behind, so the pair fills the cell.
        for ob in obs:
            only_side(ob, 1)
        for ob in list(obs):
            other = ob.copy()
            other.data = ob.data.copy()
            bpy.context.scene.collection.objects.link(other)
            other.matrix_world = Matrix.Translation((-0.09, 0.13, 0.035)) @ other.matrix_world
            obs.append(other)
        m = Matrix.Rotation(math.radians(18), 4, "X") @ Matrix.Rotation(math.radians(62), 4, "Z")
    elif turn == "long":
        m = long_way(obs, name == "dagger", 1.5 if name == "wand" else 2.4)
    elif turn == "disc":
        import numpy as np

        pts = np.array([tuple(p) for p in points_of(obs)])
        mid = pts.mean(0)
        _, _, axes = np.linalg.svd(pts - mid, full_matrices=False)
        face = Vector(axes[2])
        bulge = (pts - mid) @ axes[2]
        if bulge.max() < -bulge.min():
            face = -face
        m = Matrix.Rotation(math.radians(24), 4, "Z") @ face.rotation_difference(Vector((0, -1, 0))).to_matrix().to_4x4()
    else:
        m = Matrix.Rotation(math.radians(turn[0]), 4, "X") @ Matrix.Rotation(math.radians(turn[2]), 4, "Z")
    for ob in obs:
        ob.matrix_world = m @ ob.matrix_world
    bpy.context.view_layer.update()
    pts = points_of(obs)
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid, span = (lo + hi) / 2, hi - lo
    # the same size in the picture whatever the size in the world
    k = 3.0 / max(span.z * 1.0, span.x * size[1] / size[0])
    fit = Matrix.Scale(k, 4) @ Matrix.Translation(-mid)
    for ob in obs:
        ob.matrix_world = fit @ ob.matrix_world
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = 3.28
    co = bpy.data.objects.new("c", cam)
    co.location = (0, -12, 0)
    co.rotation_euler = (math.radians(90), 0, 0)
    bpy.context.scene.collection.objects.link(co)
    bpy.context.scene.camera = co
    light((-4, -5, 5), 900, 2.5, (1.0, 0.92, 0.8))
    light((5, 2, 3), 700, 2.0, (0.5, 0.68, 1.0))
    light((-5, 3, -1), 200, 2.0, (0.6, 0.7, 1.0))


def main():
    assets, out, names = sys.argv[1], sys.argv[2], sys.argv[3:] or list(ITEMS)
    for name in names:
        build(name, assets)
        bpy.context.scene.render.filepath = f"{out}/{name}.png"
        bpy.ops.render.render(write_still=True)
        print("wrote", name)


if __name__ == "__main__":
    main()
