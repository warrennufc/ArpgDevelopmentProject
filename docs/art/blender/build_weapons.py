"""Second weapon setups, rigid on the base skeleton (Godot BoneAttachment3D).

python build_weapons.py OUT_DIR        (reads OUT_DIR/base_body.blend; run build_gear.py first for kits)
Writes OUT_DIR/weapons.blend and OUT_DIR/emberfall_weapons.glb, and for previews
OUT_DIR/<class>_alt.blend = the class kit with its second setup swapped in.

Warrior: 1H bearded axe (RightHand) + round targe (LeftLowerArm)
Ranger:  paired skeans (RightHand, LeftHand)
Mage:    wand (RightHand) + starglass focus (LeftHand)
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

import bmesh  # noqa: E402

OUT = sys.argv[1]
sys.argv = [sys.argv[0], OUT, "none"]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_body as sb  # noqa: E402
import build_gear as g  # noqa: E402  (opens base_body.blend; shares the gear helpers)

M = g.M


def blade_shape(name, pts, thick, mat_, bevel=0.002):
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0, z)) for x, z in pts]
    bm.faces.new(vs)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    s = ob.modifiers.new("t", "SOLIDIFY")
    s.thickness = thick
    s.offset = 0
    b = ob.modifiers.new("b", "BEVEL")
    b.width = bevel
    g.apply_all(ob)
    g.finish(ob, mat_, smooth=False)
    return ob


def bearded_axe():
    parts = [g.cyl(0.016, 0.72, (0, 0, 0.36), M["oak"], verts=10)]
    parts.append(g.cyl(0.019, 0.12, (0, 0, 0.18), M["leather"], verts=10))
    beard = [(-0.02, 0.72), (-0.06, 0.70), (-0.17, 0.74), (-0.19, 0.62), (-0.16, 0.5), (-0.1, 0.52),
             (-0.05, 0.6), (-0.02, 0.6)]
    parts.append(blade_shape("b", beard, 0.01, M["steel"]))
    parts.append(g.cyl(0.024, 0.13, (0, 0, 0.66), M["steel"], verts=10))
    return g.join("MainHand_BeardedAxe", parts)


def targe():
    """Round wooden targe, leather-faced, bronze boss and rim. Built facing +Z."""
    parts = [g.cyl(0.3, 0.025, (0, 0, 0), M["leather"], verts=40)]
    bpy.ops.mesh.primitive_torus_add(major_radius=0.3, minor_radius=0.012, major_segments=48, minor_segments=8)
    rim = bpy.context.object
    g.finish(rim, M["bronze"])
    parts.append(rim)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.07, location=(0, 0, 0.01))
    boss = bpy.context.object
    boss.scale = (1, 1, 0.55)
    g.finish(boss, M["bronze"])
    parts.append(boss)
    for i in range(16):  # studs
        a = 2 * math.pi * i / 16
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=0.011,
                                             location=(math.cos(a) * 0.21, math.sin(a) * 0.21, 0.013))
        g.finish(bpy.context.object, M["bronze"])
        parts.append(bpy.context.object)
    return g.join("OffHand_Targe", parts)


def skean(name):
    parts = [g.cyl(0.013, 0.11, (0, 0, 0.055), M["leather"], verts=8)]
    parts.append(g.cyl(0.03, 0.012, (0, 0, 0.115), M["bronze"], verts=8))
    parts.append(blade_shape("bl", [(-0.018, 0.12), (0.018, 0.12), (0.012, 0.3), (0.0, 0.34), (-0.006, 0.3)],
                             0.005, M["steel"], bevel=0.001))
    return g.join(name, parts)


def wand():
    parts = [g.cyl(0.011, 0.34, (0, 0, 0.17), M["oak"], verts=8, r2=None)]
    parts.append(g.cyl(0.015, 0.03, (0, 0, 0.33), M["bronze"], verts=8))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.018, location=(0, 0, 0.37))
    tip = bpy.context.object
    tip.scale = (0.7, 0.7, 1.4)
    g.finish(tip, M["crystal"], smooth=False)
    parts.append(tip)
    return g.join("MainHand_Wand", parts)


def focus():
    """Starglass shard in a bronze knotwork cage, resting on the left palm."""
    parts = []
    for a in (0, math.pi / 3, 2 * math.pi / 3):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.004, major_segments=32, minor_segments=6,
                                         rotation=(math.pi / 2, 0, a))
        g.finish(bpy.context.object, M["bronze"])
        parts.append(bpy.context.object)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.03)
    c = bpy.context.object
    c.scale = (0.8, 0.8, 1.3)
    g.finish(c, M["crystal"], smooth=False)
    parts.append(c)
    return g.join("OffHand_Focus", parts)


def on_palm(ob, side, bone, lift=0.06):
    sh, el, wr, f, w, u = sb.arm_frame(side)
    p = Vector(wr + f * 0.06 - u * lift)
    ob.data.transform(Matrix.Translation(p))
    g.rigid(ob, bone)
    return ob


def on_forearm(ob, side, bone):
    sh, el, wr, f, w, u = sb.arm_frame(side)
    centre = Vector(el + (wr - el) * 0.5 + u * 0.06)
    rot = Vector((0, 0, 1)).rotation_difference(Vector(u)).to_matrix().to_4x4()
    ob.data.transform(Matrix.Translation(centre) @ rot)
    g.rigid(ob, bone)
    return ob


W = {
    "warrior": [g.held(bearded_axe(), "RightHand", 0.12, -1), on_forearm(targe(), 1, "LeftLowerArm")],
    "ranger": [g.held(skean("MainHand_Skean"), "RightHand", 0.05, -1),
               g.held(skean("OffHand_Skean"), "LeftHand", 0.05, 1)],
    "mage": [g.held(wand(), "RightHand", 0.06, -1), on_palm(focus(), 1, "LeftHand")],
}
for k, obs in W.items():
    for o in obs:
        o["emberfall_class"] = k
        print("WEAPON", k, o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "weapons.blend"))
body = [o for o in bpy.data.objects if o.name in ("Body", "Body_EyeLeft", "Body_EyeRight")]
for o in body:
    o.select_set(False)
bpy.ops.object.select_all(action="DESELECT")
for obs in W.values():
    for o in obs:
        o.select_set(True)
bpy.data.objects["Skeleton"].select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_weapons.glb"), export_format="GLB",
                          use_selection=True, export_skins=True)
names = {k: [o.name for o in v] for k, v in W.items()}

# previews: swap the second setup into each class kit
MAIN_WEAPON = {"warrior": ["MainHand_Sparth"], "ranger": ["MainHand_Longbow", "Back_Quiver"],
               "mage": ["MainHand_Staff", "MainHand_StaffShard"]}
for k in W:
    kit = os.path.join(OUT, k + "_kit.blend")
    if not os.path.exists(kit):
        continue
    bpy.ops.wm.open_mainfile(filepath=kit)
    for n in MAIN_WEAPON[k]:
        if n in bpy.data.objects and n != "Back_Quiver":
            bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)
    with bpy.data.libraries.load(os.path.join(OUT, "weapons.blend")) as (src, dst):
        dst.objects = names[k]
    arm = bpy.data.objects["Skeleton"]
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        pinv = o.matrix_parent_inverse.copy()
        o.parent = arm
        o.matrix_parent_inverse = pinv
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, k + "_alt.blend"))
    print("ALT", k)
