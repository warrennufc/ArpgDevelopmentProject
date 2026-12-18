"""Fit the Warrior heavy kit (Gallowglass look) onto the universal body (script-only Blender).

python build_gear.py OUT_DIR    (reads OUT_DIR/base_body.blend)
Writes OUT_DIR/warrior_heavy.blend and OUT_DIR/emberfall_warrior.glb.

Every worn piece is derived from, or skinned to, the base body, so it deforms
with the same 17-bone skeleton. Weapons are bone-parented (Godot BoneAttachment3D).
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

import bmesh  # noqa: E402  (bpy must load first)

OUT = sys.argv[-1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_body as sb  # noqa: E402

bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "base_body.blend"))
BODY = bpy.data.objects["Body"]
ARM = bpy.data.objects["Skeleton"]


def arm_pts(side):
    sh, el, wr, f, _, _ = sb.arm_frame(side)
    return Vector(sh), Vector(el), Vector(wr), Vector(wr + f * 0.19)


FINGER_BONES = {side + d + seg for side in ("Left", "Right")
                for d, segs in (("Thumb", ("Metacarpal", "Proximal", "Distal")),
                                ("Index", ("Proximal", "Intermediate", "Distal")),
                                ("Middle", ("Proximal", "Intermediate", "Distal")),
                                ("Ring", ("Proximal", "Intermediate", "Distal")),
                                ("Little", ("Proximal", "Intermediate", "Distal")))
                for seg in segs}


# ---------------------------------------------------------------- materials
def mat(name, base, rough=0.6, metal=0.0, bump=None, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*emit[0], 1)
        p.inputs["Emission Strength"].default_value = emit[1]
    if bump:
        kind, scale, strength = bump
        tc = nt.nodes.new("ShaderNodeTexCoord")
        if kind == "mail":
            t = nt.nodes.new("ShaderNodeTexVoronoi")
            t.feature = "DISTANCE_TO_EDGE"
            out = t.outputs["Distance"]
        elif kind == "quilt":
            t = nt.nodes.new("ShaderNodeTexWave")
            t.wave_type = "BANDS"
            t.bands_direction = "X"
            out = t.outputs["Fac"]
        elif kind == "wood":
            t = nt.nodes.new("ShaderNodeTexWave")
            t.wave_type = "RINGS"
            t.inputs["Distortion"].default_value = 4
            out = t.outputs["Fac"]
        else:
            t = nt.nodes.new("ShaderNodeTexNoise")
            t.inputs["Detail"].default_value = 8
            out = t.outputs["Fac"]
        t.inputs["Scale"].default_value = scale
        nt.links.new(tc.outputs["Object"], t.inputs["Vector"])
        b = nt.nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = strength
        nt.links.new(out, b.inputs["Height"])
        nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
        if kind == "mail":  # darken ring gaps
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.inputs["A"].default_value = (0.08, 0.08, 0.09, 1)
            mix.inputs["B"].default_value = (*base, 1)
            ramp = nt.nodes.new("ShaderNodeMapRange")
            ramp.inputs["From Max"].default_value = 0.12
            nt.links.new(out, ramp.inputs["Value"])
            nt.links.new(ramp.outputs[0], mix.inputs["Factor"])
            nt.links.new(mix.outputs["Result"], p.inputs["Base Color"])
    return m


M = {
    "mail": mat("Mail", (0.2, 0.21, 0.23), 0.62, 1.0, ("mail", 170, 0.22)),
    "steel": mat("Steel", (0.50, 0.51, 0.53), 0.3, 1.0, ("noise", 60, 0.08)),
    "quilt": mat("Aketon", (0.20, 0.14, 0.075), 0.9, 0.0, ("quilt", 22, 0.35)),
    "leather": mat("Leather", (0.06, 0.045, 0.035), 0.6, 0.0, ("noise", 45, 0.25)),
    "wool": mat("Wool", (0.05, 0.06, 0.055), 0.95, 0.0, ("noise", 120, 0.2)),
    "oak": mat("Oak", (0.16, 0.10, 0.055), 0.7, 0.0, ("wood", 6, 0.15)),
    "bronze": mat("Bronze", (0.45, 0.30, 0.14), 0.35, 1.0),
    "ember": mat("Ember", (1.0, 0.45, 0.12), 0.3, 0.0, None, ((1.0, 0.42, 0.1), 40)),
}


# ---------------------------------------------------------------- helpers
def dominant(ob):
    names = [g.name for g in ob.vertex_groups]
    out = []
    for v in ob.data.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        out.append(names[best.group] if best else "")
    return out


def link(ob, coll=None):
    (coll or bpy.context.scene.collection).objects.link(ob)


def rig_by_transfer(ob):
    """Copy skin weights from the nearest body surface, then bind to the skeleton."""
    for g in BODY.vertex_groups:
        if g.name not in ob.vertex_groups:
            ob.vertex_groups.new(name=g.name)
    dt = ob.modifiers.new("wt", "DATA_TRANSFER")
    dt.object = BODY
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.datalayout_transfer(modifier="wt")
    bpy.ops.object.modifier_apply(modifier="wt")
    bind(ob)


def bind(ob):
    for m in list(ob.modifiers):
        if m.type == "ARMATURE":
            ob.modifiers.remove(m)
    am = ob.modifiers.new("Skeleton", "ARMATURE")
    am.object = ARM
    ob.parent = ARM


def finish(ob, material, smooth=True):
    ob.data.materials.clear()
    ob.data.materials.append(material)
    for p in ob.data.polygons:
        p.use_smooth = smooth


def apply_all(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def shell(name, keep_bones, cuts, offset, thick, material, sub=0, relax=0):
    """Clone the body surface for keep_bones, trim with planes, push out, thicken."""
    me = BODY.data.copy()
    ob = bpy.data.objects.new(name, me)
    link(ob)
    dom = dominant(BODY)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if dom[v.index] not in keep_bones], context="VERTS")
    for point, normal, region in cuts:
        geom = [f for f in bm.faces if all(region(v.co) for v in f.verts)]
        geom_all = list({e for f in geom for e in f.edges}) + geom + list({v for f in geom for v in f.verts})
        if not geom:
            continue
        bmesh.ops.bisect_plane(bm, geom=geom_all, plane_co=Vector(point), plane_no=Vector(normal),
                               clear_outer=True)
    # drop tiny islands left by trimming
    bm.to_mesh(me)
    bm.free()
    if sub:
        ob.modifiers.new("sub", "SUBSURF").levels = sub
    if relax:  # cloth and mail drape over muscles instead of shrink-wrapping them
        sm = ob.modifiers.new("relax", "SMOOTH")
        sm.factor = 1.0
        sm.iterations = relax
    d = ob.modifiers.new("push", "DISPLACE")
    d.mid_level = 0.0
    d.strength = offset
    s = ob.modifiers.new("thick", "SOLIDIFY")
    s.thickness = thick
    s.offset = 1.0
    s.use_rim = True
    apply_all(ob)
    finish(ob, material)
    bind(ob)
    return ob


ARM_L = lambda c: c.x > 0.27  # noqa: E731
ARM_R = lambda c: c.x < -0.27  # noqa: E731
LEG_L = lambda c: c.z < 0.9 and c.x > 0.0  # noqa: E731
LEG_R = lambda c: c.z < 0.9 and c.x < 0.0  # noqa: E731
ALL = lambda c: True  # noqa: E731


def arm_cut(t, keep_outer=False):
    """Planes across both arms at fraction t from shoulder (0) to wrist (1)."""
    cuts = []
    for side, region in ((1, ARM_L), (-1, ARM_R)):
        sh, el, wr, _ = arm_pts(side)
        path = [sh, el, wr]
        p = sh.lerp(el, t * 2) if t <= 0.5 else el.lerp(wr, (t - 0.5) * 2)
        n = (el - sh).normalized() if t <= 0.5 else (wr - el).normalized()
        if keep_outer:
            n = -n
        cuts.append((p, n, region))
        del path
    return cuts


def leg_cut(z, keep_lower=False):
    n = (0, 0, 1) if keep_lower else (0, 0, -1)
    return [((0, 0, z), n, LEG_L), ((0, 0, z), n, LEG_R)]


def lathe(name, rings, seg=40, sy=1.0, center=(0, 0)):
    """Surface of revolution; rings = [(z, r), ...] top to bottom (open tube)."""
    bm = bmesh.new()
    loops = []
    for z, r in rings:
        loop = [bm.verts.new((center[0] + math.cos(a) * r, center[1] + math.sin(a) * r * sy, z))
                for a in (2 * math.pi * i / seg for i in range(seg))]
        loops.append(loop)
    for a, b in zip(loops, loops[1:]):
        for i in range(seg):
            bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    link(ob)
    return ob


def thicken(ob, t, sub=1):
    if sub:
        ob.modifiers.new("sub", "SUBSURF").levels = sub
    s = ob.modifiers.new("thick", "SOLIDIFY")
    s.thickness = t
    s.offset = 0
    apply_all(ob)


# ---------------------------------------------------------------- kit pieces
TORSO = {"Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder",
         "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg"}
pieces = []

trews = shell("Legs_Trews", {"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Hips"},
              leg_cut(0.16),
              0.006, 0.004, M["wool"])
pieces.append(trews)

aketon = shell("Chest_Aketon", TORSO, arm_cut(0.72) + [((0, 0, 1.585), (0, 0, 1), ALL),
               ((0, 0, 0.7), (0, 0, -1), ALL)], 0.016, 0.01, M["quilt"], relax=20)
pieces.append(aketon)

hauberk = shell("Chest_Hauberk", TORSO,
                arm_cut(0.52) + [((0, 0, 1.56), (0, 0, 1), ALL), ((0, 0, 0.98), (0, 0, -1), ALL)],
                0.034, 0.006, M["mail"], relax=30)
pieces.append(hauberk)

# mail skirt flaring from the waist to the knee, split front and back for stride
skirt = lathe("Chest_HauberkSkirt", [(1.0, 0.205), (0.9, 0.225), (0.78, 0.25), (0.62, 0.285)],
              seg=48, sy=0.78)
bm = bmesh.new()
bm.from_mesh(skirt.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.calc_center_median().x) < 0.02
                           and f.calc_center_median().z < 0.82], context="FACES")
bm.to_mesh(skirt.data)
bm.free()
thicken(skirt, 0.007)
finish(skirt, M["mail"])
rig_by_transfer(skirt)
pieces.append(skirt)

gloves = shell("Hands_Gloves", {"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"} | FINGER_BONES,
               arm_cut(0.68, keep_outer=True), 0.009, 0.006, M["leather"])
pieces.append(gloves)

boots = shell("Feet_Boots", {"LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftToes", "RightToes"},
              leg_cut(0.36, keep_lower=True), 0.016, 0.008, M["leather"], relax=25)
pieces.append(boots)

# bascinet: tall pointed helm with an open face
helm = lathe("Head_Bascinet", [(1.935, 0.004), (1.91, 0.04), (1.87, 0.085), (1.82, 0.115),
                               (1.77, 0.128), (1.72, 0.128), (1.68, 0.122)], seg=48, sy=1.1,
             center=(0, 0.012))
bm = bmesh.new()
bm.from_mesh(helm.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -0.04
                           and f.calc_center_median().z < 1.79
                           and abs(f.calc_center_median().x) < 0.075], context="FACES")
bm.to_mesh(helm.data)
bm.free()
thicken(helm, 0.008)
finish(helm, M["steel"])
rig_by_transfer(helm)
pieces.append(helm)

# aventail: mail cape from the helm rim to the shoulders
avent = lathe("Head_Aventail", [(1.70, 0.124), (1.64, 0.13), (1.59, 0.16), (1.54, 0.21),
                                (1.495, 0.24)], seg=48, sy=0.85, center=(0, 0.012))
thicken(avent, 0.008)
finish(avent, M["mail"])
rig_by_transfer(avent)
pieces.append(avent)

# belt + buckle
bpy.ops.mesh.primitive_torus_add(major_radius=0.205, minor_radius=0.022, major_segments=48,
                                 minor_segments=8, location=(0, 0.005, 1.0))
belt = bpy.context.object
belt.name = "Belt_Leather"
belt.scale = (1.06, 0.83, 1.6)
apply_all(belt)
bpy.ops.object.transform_apply(scale=True)
finish(belt, M["leather"])
rig_by_transfer(belt)
pieces.append(belt)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.185, 1.0))
buckle = bpy.context.object
buckle.name = "Belt_Buckle"
buckle.scale = (0.05, 0.012, 0.055)
bpy.ops.object.transform_apply(scale=True)
bev = buckle.modifiers.new("bev", "BEVEL")
bev.width = 0.006
apply_all(buckle)
finish(buckle, M["bronze"], smooth=False)
rig_by_transfer(buckle)
pieces.append(buckle)

# spaulders: layered steel lames over the deltoids
for side, sx in ((1, "_l"), (-1, "_r")):
    sh = arm_pts(side)[0]
    for i, (dz, r) in enumerate(((0.05, 0.125), (-0.005, 0.12), (-0.055, 0.112))):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r,
                                             location=sh + Vector((0.035 * side + 0.012 * i * side, 0, dz)))
        sp = bpy.context.object
        sp.name = "Shoulders_Lame%d%s" % (i, sx)
        sp.scale = (1.05, 1.0, 0.5)
        bpy.ops.object.transform_apply(scale=True)
        bm = bmesh.new()
        bm.from_mesh(sp.data)
        c = sp.location.copy()
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01 or v.co.x * side < -0.07],
                         context="VERTS")
        bm.to_mesh(sp.data)
        bm.free()
        thicken(sp, 0.007, sub=0)
        finish(sp, M["steel"])
        rig_by_transfer(sp)
        pieces.append(sp)
        del c

# chest ember brooch (player identity: the only orange on the hero)
hit, loc, nrm, _ = hauberk.ray_cast(Vector((0, -1.0, 1.39)), Vector((0, 1, 0)))
loc = loc if hit else Vector((0, -0.2, 1.39))
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.022, location=loc + Vector((0, -0.004, 0)))
ember = bpy.context.object
ember.name = "Chest_Ember"
ember.scale = (1, 0.55, 1.3)
bpy.ops.object.transform_apply(scale=True)
finish(ember, M["ember"], smooth=False)
rig_by_transfer(ember)
pieces.append(ember)
bpy.ops.mesh.primitive_torus_add(major_radius=0.03, minor_radius=0.006, location=loc + Vector((0, -0.002, 0)),
                                 rotation=(math.pi / 2, 0, 0))
ring = bpy.context.object
ring.name = "Chest_EmberSetting"
bpy.ops.object.transform_apply(rotation=True)
finish(ring, M["bronze"])
rig_by_transfer(ring)
pieces.append(ring)


# ---------------------------------------------------------------- sparth axe
def sparth():
    """Gallowglass long axe: 1.75 m oak haft, crescent head. Built at origin, haft on +Z."""
    parts = []
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.017, depth=1.62, location=(0, 0, 0.81))
    haft = bpy.context.object
    finish(haft, M["oak"])
    parts.append(haft)
    for z in (1.05, 1.13):  # leather grip wraps
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.02, depth=0.05, location=(0, 0, z))
        finish(bpy.context.object, M["leather"])
        parts.append(bpy.context.object)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.02, radius2=0.004, depth=0.09, location=(0, 0, 1.665))
    finish(bpy.context.object, M["steel"])
    parts.append(bpy.context.object)
    # crescent blade outline in the XZ plane (blade faces -X)
    outer = [(-0.05 - 0.17 * math.sin(math.pi * t), 1.32 + 0.36 * t) for t in [i / 16 for i in range(17)]]
    inner = [(-0.03, 1.62), (-0.025, 1.52), (-0.03, 1.40), (-0.035, 1.32)]
    pts = outer + inner
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0, z)) for x, z in pts]
    bm.faces.new(vs)
    me = bpy.data.meshes.new("blade")
    bm.to_mesh(me)
    bm.free()
    blade = bpy.data.objects.new("blade", me)
    link(blade)
    s = blade.modifiers.new("t", "SOLIDIFY")
    s.thickness = 0.012
    s.offset = 0
    b = blade.modifiers.new("b", "BEVEL")
    b.width = 0.003
    apply_all(blade)
    finish(blade, M["steel"], smooth=False)
    parts.append(blade)
    # socket + langets
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.024, depth=0.3, location=(0, 0, 1.47))
    finish(bpy.context.object, M["steel"])
    parts.append(bpy.context.object)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = haft
    bpy.ops.object.join()
    axe = bpy.context.object
    axe.name = "MainHand_Sparth"
    return axe


axe = sparth()
GRIP = 1.09  # haft height held by the right hand
# rest pose: the haft runs through the right palm along -Y (see poses.GRIP_REST)
_, _, wr, ha = arm_pts(-1)
palm = wr + (ha - wr) * 0.45
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# grip point -> palm, haft +Z -> -Y
axe.data.transform(Matrix.Translation(palm) @ Matrix.Rotation(math.pi / 2, 4, "X")
                   @ Matrix.Translation((0, 0, -GRIP)))
# bone parent to RightHand (Blender bone parents sit at the bone tail)
hb = ARM.data.bones["RightHand"]
axe.parent = ARM
axe.parent_type = "BONE"
axe.parent_bone = "RightHand"
axe.matrix_parent_inverse = (ARM.matrix_world @ hb.matrix_local
                             @ Matrix.Translation((0, hb.length, 0))).inverted()
pieces.append(axe)

# ---------------------------------------------------------------- save + export
for p in pieces:
    tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("PIECE", p.name, tris)
total = sum(sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
print("TOTAL_TRIS", total)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "warrior_heavy.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_warrior.glb"), export_format="GLB",
                          use_selection=False, export_skins=True, export_apply=False)
print("EXPORTED")
