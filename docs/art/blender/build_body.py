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
        e.name = "Body_Eye" + side  # not "LeftEye": that is a bone name (Godot renames clashes)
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
        bone_name = e.name.replace("Body_Eye", "") + "Eye"  # mesh Body_EyeLeft -> bone LeftEye
        e.parent_bone = bone_name
        b = arm.data.bones[bone_name]
        e.matrix_parent_inverse = (arm.matrix_world @ b.matrix_local
                                   @ Matrix.Translation((0, b.length, 0))).inverted()


def unwrap(body):
    activate(body)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def materials(body, eyes, normal_img, albedo_img=None, eye_img=None):
    m = bpy.data.materials.new("Skin")
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (0.5, 0.39, 0.33, 1)
    p.inputs["Roughness"].default_value = 0.55
    p.inputs["Subsurface Weight"].default_value = 0.12
    p.inputs["Subsurface Radius"].default_value = (0.03, 0.012, 0.008)
    if albedo_img is not None:
        at = nt.nodes.new("ShaderNodeTexImage")
        at.image = albedo_img
        nt.links.new(at.outputs["Color"], p.inputs["Base Color"])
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
    if eye_img is not None:
        et = em.node_tree.nodes.new("ShaderNodeTexImage")
        et.image = eye_img
        em.node_tree.links.new(et.outputs["Color"], ep.inputs["Base Color"])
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


def _bake(hi, lo, kind, name, float_buf=False, samples=1, hi_mat=None):
    img = bpy.data.images.new(name, TEX, TEX, alpha=False, float_buffer=float_buf)
    img.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("Bake_" + name)
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    m.node_tree.nodes.active = node
    lo.data.materials.clear()
    lo.data.materials.append(m)
    if hi_mat is not None:
        hi.data.materials.clear()
        hi.data.materials.append(hi_mat)
    sc = bpy.context.scene
    sc.cycles.samples = samples
    activate(hi, lo)
    bpy.ops.object.bake(type=kind)
    a = np.empty(TEX * TEX * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(TEX, TEX, 4)[..., :3]


def ell_mask(P, c, r, soft=0.6):
    """1 inside an ellipsoid, fading to 0 at (1 + soft) radii."""
    q = (P - np.array(c)) / np.array(r)
    d = np.linalg.norm(q, axis=-1)
    return np.clip((1 + soft - d) / soft, 0, 1)


def paint_skin(hi, lo):
    """Hand-painted-style skin albedo from baked AO + surface position masks."""
    ao = _bake(hi, lo, "AO", "ao", samples=32)[..., 0]
    pm = bpy.data.materials.new("PosEmit")
    pm.use_nodes = True
    nt = pm.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(geo.outputs["Position"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], nt.nodes["Material Output"].inputs["Surface"])
    P = _bake(hi, lo, "EMIT", "pos", float_buf=True, hi_mat=pm)
    covered = np.linalg.norm(P, axis=-1) > 1e-6
    srgb = lambda *c: np.array(c, dtype=np.float32) / 255.0  # noqa: E731
    base = np.broadcast_to(srgb(190, 140, 116), P.shape).copy()
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    # warmer, redder extremities and joints
    flush = np.zeros_like(z)
    for s_ in (1, -1):
        J = sb.hand_joints(s_)
        for n in ("Index", "Middle", "Ring", "Little"):
            for p in J[n][:3]:
                flush = np.maximum(flush, ell_mask(P, p, (0.012, 0.012, 0.012)))
        _, kn, _, _ = sb.leg_frame(s_)
        flush = np.maximum(flush, ell_mask(P, kn + np.array([0, -0.045, 0.01]), (0.04, 0.03, 0.045)))
        _, el, _, _, w, _ = sb.arm_frame(s_)
        flush = np.maximum(flush, ell_mask(P, el + w * 0.035, (0.025, 0.025, 0.025)))
        flush = np.maximum(flush, 0.6 * ell_mask(P, (0.05 * s_, -0.07, 1.725), (0.022, 0.02, 0.018)))  # cheeks
        flush = np.maximum(flush, 0.5 * ell_mask(P, (0.083 * s_, 0.018, 1.752), (0.014, 0.028, 0.036)))  # ears
    flush = np.maximum(flush, 0.7 * ell_mask(P, (0, -0.118, 1.728), (0.014, 0.014, 0.014)))  # nose tip
    base = base * (1 - 0.35 * flush[..., None]) + srgb(196, 112, 100) * 0.35 * flush[..., None]
    lips = ell_mask(P, (0, -0.101, 1.692), (0.024, 0.014, 0.0135), soft=0.35)
    base = base * (1 - 0.75 * lips[..., None]) + srgb(160, 88, 82) * 0.75 * lips[..., None]
    # stubble shadow on jaw and upper lip, cropped hair on the scalp
    jaw = np.clip((z - 1.625) / 0.025, 0, 1) * np.clip((1.712 - z) / 0.02, 0, 1)
    jaw *= np.clip((-y + 0.0) / 0.04, 0, 1) * (1 - lips)
    jaw *= 1 - ell_mask(P, (0, -0.12, 1.73), (0.02, 0.03, 0.02))  # not the nose
    scalp = np.clip((z - 1.775) / 0.02, 0, 1) * np.clip((y + 0.05) / 0.03, 0, 1)
    scalp *= 1 - np.clip((np.abs(x) - 0.075) / 0.01, 0, 1) * np.clip((1.80 - z) / 0.02, 0, 1)  # above ears
    hair = srgb(70, 60, 56)
    base = base * (1 - 0.35 * jaw[..., None]) + hair * 0.35 * jaw[..., None]
    base = base * (1 - 0.55 * scalp[..., None]) + hair * 0.55 * scalp[..., None]
    brows = np.zeros_like(z)
    for s_ in (1, -1):
        brows = np.maximum(brows, ell_mask(P, (0.032 * s_, -0.088, 1.791), (0.024, 0.014, 0.005), soft=0.6))
    base = base * (1 - 0.65 * brows[..., None]) + srgb(58, 46, 40) * 0.65 * brows[..., None]
    # mottling and cavities
    rng = np.random.default_rng(7)
    noise = rng.normal(0, 1, (TEX // 6, TEX // 6)).astype(np.float32)
    from PIL import Image

    noise = np.asarray(Image.fromarray(noise).resize((TEX, TEX), Image.BICUBIC))
    base *= (1 + 0.018 * noise)[..., None]
    from PIL import ImageFilter

    ao = np.asarray(Image.fromarray((np.clip(ao, 0, 1) * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(2))).astype(np.float32) / 255
    cav = ao ** 1.3
    base = base * (0.45 + 0.55 * cav[..., None]) + srgb(90, 40, 35) * 0.12 * (1 - cav[..., None])
    base[~covered] = srgb(190, 140, 116)
    out = (np.clip(base, 0, 1) * 255).astype(np.uint8)[::-1]  # Blender pixels start bottom-left
    path = os.path.join(OUT, "base_body_albedo.png")
    Image.fromarray(out).save(path)
    img = bpy.data.images.load(path)
    img.name = "base_body_albedo"
    return img


def eye_texture():
    """Iris and pupil around the +V pole of the UV sphere (which faces forward)."""
    from PIL import Image

    h, w = 256, 512
    v = (np.arange(h)[::-1] / (h - 1))[:, None] * np.ones((1, w))
    a = np.zeros((h, w, 3), dtype=np.float32)
    a[:] = (0.86, 0.83, 0.8)
    d = 1 - v
    a[d < 0.2] = (0.32, 0.38, 0.42)  # grey-blue iris
    a[(d > 0.16) & (d < 0.2)] = (0.16, 0.18, 0.2)  # limbal ring
    a[d < 0.075] = (0.02, 0.02, 0.02)  # pupil
    path = os.path.join(OUT, "eye_albedo.png")
    Image.fromarray((a * 255).astype(np.uint8)).save(path)
    img = bpy.data.images.load(path)
    img.name = "eye_albedo"
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hi = build_high()
    lo = build_low(hi)
    unwrap(lo)
    img = bake_normals(hi, lo)
    albedo = paint_skin(hi, lo)
    # keep the sculpt in its own file, then drop it from the master
    hi_path = os.path.join(OUT, "base_body_high.blend")
    lo.hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=hi_path, copy=True)
    lo.hide_render = False
    eyes = build_eyes()
    materials(lo, eyes, img, albedo, eye_texture())
    for im in bpy.data.images:
        if im.name in ("base_body_normal", "base_body_albedo", "eye_albedo"):
            im.pack()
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
