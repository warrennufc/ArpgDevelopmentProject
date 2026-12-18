"""Build the Emberfall base character: game mesh, skeleton, UVs, baked normals.

python build_body.py OUT_DIR [voxel_mm]          (bpy 4.2+/5.x, numpy, scikit-image)

Writes to OUT_DIR:
  base_body_high.blend   sculpt-level source mesh (not committed, ~1-2M tris)
  base_body.blend        game mesh + skeleton + material (the rigging master)
  emberfall_base_body.glb
  base_body_normal.png   2048 tangent-space normal map baked from the source

The character faces -Y, Z up, 1.85 m tall, A-pose. Bone names follow Godot's
SkeletonProfileHumanoid so animations retarget without a bone map.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_body as sb  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/emberfall_blender"
VOXEL = float(sys.argv[2]) / 1000 if len(sys.argv) > 2 else 0.002
TARGET_QUADS = 11000  # ~22k triangles
TEX = 2048


def vec(a):
    return Vector(tuple(float(x) for x in a))


# ------------------------------------------------------------------ skeleton table
def bone_table():
    """name -> (head, tail, parent, roll_hint or None)."""
    T = {}

    def add(name, h, t, parent, roll=None):
        T[name] = (vec(h), vec(t), parent, roll)

    add("Root", (0, 0, 0), (0, -0.25, 0), None)
    add("Hips", (0, 0.0, 0.955), (0, 0.0, 1.08), "Root", (0, -1, 0))
    add("Spine", (0, 0.0, 1.08), (0, 0.005, 1.22), "Hips", (0, -1, 0))
    add("Chest", (0, 0.005, 1.22), (0, 0.01, 1.36), "Spine", (0, -1, 0))
    add("UpperChest", (0, 0.01, 1.36), (0, 0.012, 1.5), "Chest", (0, -1, 0))
    add("Neck", (0, 0.012, 1.5), (0, 0.006, 1.665), "UpperChest", (0, -1, 0))
    add("Head", (0, 0.006, 1.665), (0, 0.006, 1.9), "Neck", (0, -1, 0))
    add("Jaw", (0, 0.0, 1.705), (0, -0.075, 1.655), "Head", (0, 0, 1))
    for s, side in ((1, "Left"), (-1, "Right")):
        ex, ey, ez = sb.EYE_C
        add(side + "Eye", (ex * s, ey, ez), (ex * s, ey - 0.03, ez), "Head", (0, 0, 1))
        sh, el, wr, f, w, u = sb.arm_frame(s)
        add(side + "Shoulder", (0.03 * s, -0.012, 1.5), sh, "UpperChest", (0, -1, 0))
        add(side + "UpperArm", sh, el, side + "Shoulder", tuple(-w))
        add(side + "LowerArm", el, wr, side + "UpperArm", tuple(-w))
        J = sb.hand_joints(s)
        knuckles = sum((J[n][0] for n in ("Index", "Middle", "Ring", "Little")), np.zeros(3)) / 4
        add(side + "Hand", wr, knuckles, side + "LowerArm", tuple(u))
        t = J["Thumb"]
        add(side + "ThumbMetacarpal", t[0], t[1], side + "Hand", tuple(u))
        add(side + "ThumbProximal", t[1], t[2], side + "ThumbMetacarpal", tuple(u))
        add(side + "ThumbDistal", t[2], t[3], side + "ThumbProximal", tuple(u))
        for n in ("Index", "Middle", "Ring", "Little"):
            p = J[n]
            add(side + n + "Proximal", p[0], p[1], side + "Hand", tuple(u))
            add(side + n + "Intermediate", p[1], p[2], side + n + "Proximal", tuple(u))
            add(side + n + "Distal", p[2], p[3], side + n + "Intermediate", tuple(u))
        hip, kn, an, ball = sb.leg_frame(s)
        add(side + "UpperLeg", hip, kn, "Hips", (0, -1, 0))
        add(side + "LowerLeg", kn, an, side + "UpperLeg", (0, -1, 0))
        add(side + "Foot", an, ball, side + "LowerLeg", (0, 0, 1))
        add(side + "Toes", ball, ball + np.array([0, -0.07, 0]), side + "Foot", (0, 0, 1))
    return T


# ------------------------------------------------------------------ mesh helpers
def mesh_from_arrays(name, v, f):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", v.ravel())
    me.loops.add(f.size)
    me.loops.foreach_set("vertex_index", f.ravel())
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, f.size, 3, dtype=np.int32))
    me.update()
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def activate(*obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]


def apply_mods(ob):
    activate(ob)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def recalc_outward(ob):
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


# ------------------------------------------------------------------ steps
def build_high():
    v, f = sb.build(VOXEL)
    hi = mesh_from_arrays("Body_high", v, f)
    recalc_outward(hi)
    hi.data.shade_smooth()
    print("HIGH_TRIS", len(f))
    return hi


def build_low(hi):
    lo = hi.copy()
    lo.data = hi.data.copy()
    lo.name = "Body"
    lo.data.name = "Body"
    bpy.context.scene.collection.objects.link(lo)
    # QuadriFlow refuses to run headless, so the game mesh is a symmetric quadric
    # decimation; retopology into clean edge loops is a later artist pass.
    rm = lo.modifiers.new("even", "REMESH")  # even quads first: decimation folds fewer faces
    rm.mode = "VOXEL"
    rm.voxel_size = 0.0035
    apply_mods(lo)
    dec = lo.modifiers.new("dec", "DECIMATE")
    dec.ratio = min(1.0, 2 * TARGET_QUADS / max(tri_count(lo), 1))
    apply_mods(lo)
    sm = lo.modifiers.new("relax", "CORRECTIVE_SMOOTH")  # untangle slivers, keep the shape
    sm.iterations = 3
    sm.use_only_smooth = False
    apply_mods(lo)
    recalc_outward(lo)  # remesh can wind faces inward
    lo.data.shade_smooth()
    print("LOW_TRIS", tri_count(lo))
    return lo


def build_eyes():
    eyes = []
    for s, side in ((1, "Left"), (-1, "Right")):
        ex, ey, ez = sb.EYE_C
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=sb.EYE_R,
                                             location=(ex * s, ey, ez), rotation=(math.pi / 2, 0, 0))
        e = bpy.context.object
        e.name = side + "Eye"
        bpy.ops.object.transform_apply(rotation=True)
        e.data.shade_smooth()
        eyes.append(e)
    return eyes


def build_armature():
    arm = bpy.data.armatures.new("Skeleton")
    ob = bpy.data.objects.new("Skeleton", arm)
    bpy.context.scene.collection.objects.link(ob)
    activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    T = bone_table()
    eb = {}
    for name, (h, t, _, roll) in T.items():
        b = arm.edit_bones.new(name)
        b.head, b.tail = h, t
        if roll is not None:
            b.align_roll(Vector(roll))
        eb[name] = b
    for name, (_, _, parent, _) in T.items():
        if parent:
            eb[name].parent = eb[parent]
            eb[name].use_connect = (eb[name].head - eb[parent].tail).length < 1e-5
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in ("Root", "LeftEye", "RightEye"):
        arm.bones[n].use_deform = False
    print("BONES", len(arm.bones))
    return ob


def visibility_weights(verts, arm, reach=0.3, power=4.0, samples=10):
    """Bone weights by inverse distance, counting only bones a vertex can 'see'
    through the body volume (the SDF), so fingers, legs and arms never bleed into
    each other. Same idea as Blender's bone heat, but deterministic and robust."""
    bones = [b for b in arm.data.bones if b.use_deform]
    heads = np.array([b.head_local for b in bones])
    tails = np.array([b.tail_local for b in bones])
    n, m = len(verts), len(bones)
    seg = tails - heads
    t = np.einsum("nmk,mk->nm", verts[:, None, :] - heads[None], seg) / np.einsum("mk,mk->m", seg, seg)
    t = np.clip(t, 0, 1)
    closest = heads[None] + t[..., None] * seg[None]
    dist = np.linalg.norm(verts[:, None, :] - closest, axis=2)
    cand = np.argwhere(dist < reach)
    vis = np.ones(len(cand), dtype=bool)
    p0 = verts[cand[:, 0]]
    p1 = closest[cand[:, 0], cand[:, 1]]
    for i in range(1, samples):
        q = p0 + (p1 - p0) * (i / samples)
        vis &= sb.field(q) < 0.003
    W = np.zeros((n, m))
    d = np.maximum(dist[cand[vis, 0], cand[vis, 1]], 0.006)
    W[cand[vis, 0], cand[vis, 1]] = 1.0 / d ** power
    # vertices that see no bone (rare) fall back to the nearest one
    lost = W.sum(1) == 0
    W[lost, dist[lost].argmin(1)] = 1.0
    top = np.argsort(-W, axis=1)[:, 4:]  # glTF / Godot: 4 influences
    np.put_along_axis(W, top, 0.0, axis=1)
    W /= W.sum(1, keepdims=True)
    return [b.name for b in bones], W, int(lost.sum())


def smooth_weights(body, W, iters=2, factor=0.5):
    e = np.array([ed.vertices[:] for ed in body.data.edges])
    for _ in range(iters):
        acc = np.zeros_like(W)
        cnt = np.zeros(len(W))
        np.add.at(acc, e[:, 0], W[e[:, 1]])
        np.add.at(acc, e[:, 1], W[e[:, 0]])
        np.add.at(cnt, e[:, 0], 1)
        np.add.at(cnt, e[:, 1], 1)
        W = W * (1 - factor) + factor * acc / np.maximum(cnt, 1)[:, None]
    top = np.argsort(-W, axis=1)[:, 4:]
    np.put_along_axis(W, top, 0.0, axis=1)
    W[W < 0.01] = 0.0
    return W / W.sum(1, keepdims=True)


def skin(body, eyes, arm):
    verts = np.array([v.co for v in body.data.vertices])
    names, W, lost = visibility_weights(verts, arm)
    W = smooth_weights(body, W)
    groups = {nm: body.vertex_groups.new(name=nm) for nm in names}
    for j, nm in enumerate(names):
        idx = np.nonzero(W[:, j] > 1e-4)[0]
        for i in idx:
            groups[nm].add([int(i)], float(W[i, j]), "REPLACE")
    am = body.modifiers.new("Skeleton", "ARMATURE")
    am.object = arm
    body.parent = arm
    print("WEIGHTS_FALLBACK_VERTS", lost)
    for e in eyes:
        e.parent = arm
        e.parent_type = "BONE"
        e.parent_bone = e.name
        b = arm.data.bones[e.name]
        e.matrix_parent_inverse = (arm.matrix_world @ b.matrix_local
                                   @ Matrix.Translation((0, b.length, 0))).inverted()


def unwrap(body):
    activate(body)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def materials(body, eyes, normal_img):
    m = bpy.data.materials.new("Skin")
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (0.5, 0.39, 0.33, 1)
    p.inputs["Roughness"].default_value = 0.55
    p.inputs["Subsurface Weight"].default_value = 0.12
    p.inputs["Subsurface Radius"].default_value = (0.03, 0.012, 0.008)
    if normal_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = normal_img
        tex.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    body.data.materials.clear()
    body.data.materials.append(m)
    em = bpy.data.materials.new("Eye")
    em.use_nodes = True
    ep = em.node_tree.nodes["Principled BSDF"]
    ep.inputs["Base Color"].default_value = (0.75, 0.72, 0.68, 1)
    ep.inputs["Roughness"].default_value = 0.08
    for e in eyes:
        e.data.materials.append(em)
    return m


def bake_normals(hi, lo):
    img = bpy.data.images.new("base_body_normal", TEX, TEX, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("BakeTarget")
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    m.node_tree.nodes.active = node
    lo.data.materials.clear()
    lo.data.materials.append(m)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.012
    sc.render.bake.max_ray_distance = 0.03
    sc.render.bake.margin = 8
    activate(hi, lo)
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
    img.filepath_raw = os.path.join(OUT, "base_body_normal.png")
    img.file_format = "PNG"
    img.save()
    # clean bake misses: steep outlier texels (from sliver triangles) -> neighbourhood median
    from PIL import Image, ImageFilter

    path = img.filepath_raw
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    med = np.asarray(Image.open(path).convert("RGB").filter(ImageFilter.MedianFilter(7))).astype(np.float32)
    bad = (a[..., 2] < 150) | (np.abs(a - med).max(axis=2) > 70)
    a[bad] = med[bad]
    Image.fromarray(a.astype(np.uint8)).save(path)
    img.reload()
    print("NORMAL_FIXED_TEXELS", int(bad.sum()))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hi = build_high()
    lo = build_low(hi)
    unwrap(lo)
    img = bake_normals(hi, lo)
    # keep the sculpt in its own file, then drop it from the master
    hi_path = os.path.join(OUT, "base_body_high.blend")
    lo.hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=hi_path, copy=True)
    lo.hide_render = False
    eyes = build_eyes()
    materials(lo, eyes, img)
    img.pack()
    arm = build_armature()
    bpy.data.objects.remove(hi, do_unlink=True)
    skin(lo, eyes, arm)
    print("BODY_TRIS", tri_count(lo), "GROUPS", len(lo.vertex_groups))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "base_body.blend"))
    activate(arm, lo, *eyes)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_base_body.glb"), export_format="GLB",
                              use_selection=False, export_skins=True)
    print("EXPORTED")


if __name__ == "__main__":
    main()
