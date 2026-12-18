"""Build the Emberfall universal base body + armature in Blender (script-only).

Run:  python build_body.py OUT_DIR      (needs the `bpy` module, Blender 4.2+)
Writes OUT_DIR/base_body.blend.  Character faces -Y, Z up, 1.85 m tall.
"""
import math
import sys

import bpy
from mathutils import Vector

OUT = sys.argv[-1] if len(sys.argv) > 1 else "/tmp/emberfall_blender"

S2 = math.sqrt(0.5)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- landmarks
# A-pose, arms 40 degrees below horizontal. Left side = +X.
def arm_pts(side):
    sh = Vector((0.22 * side, 0.0, 1.475))
    d = Vector((math.cos(math.radians(40)) * side, 0, -math.sin(math.radians(40))))
    el = sh + d * 0.30
    wr = el + d * 0.27
    ha = wr + d * 0.19
    return sh, el, wr, ha


def leg_pts(side):
    hip = Vector((0.095 * side, 0.0, 0.955))
    kn = Vector((0.115 * side, -0.01, 0.52))
    an = Vector((0.125 * side, 0.03, 0.095))
    toe = Vector((0.135 * side, -0.16, 0.035))
    return hip, kn, an, toe


SPINE = {
    "pelvis": (Vector((0, 0, 0.97)), Vector((0, 0, 1.10))),
    "spine": (Vector((0, 0, 1.10)), Vector((0, 0, 1.29))),
    "chest": (Vector((0, 0, 1.29)), Vector((0, 0, 1.53))),
    "neck": (Vector((0, 0, 1.53)), Vector((0, 0, 1.64))),
    "head": (Vector((0, 0, 1.64)), Vector((0, 0, 1.90))),
}


# ---------------------------------------------------------------- body mesh
def skin_core():
    """Torso + limbs from a Skin-modifier skeleton, smoothed."""
    verts, radii, edges = [], [], []

    def v(p, rx, ry=None):
        verts.append(Vector(p))
        radii.append((rx, ry if ry is not None else rx))
        return len(verts) - 1

    pel = v((0, 0.0, 0.97), 0.165, 0.12)
    wai = v((0, 0.005, 1.12), 0.15, 0.11)
    ribs = v((0, 0.0, 1.29), 0.175, 0.125)
    che = v((0, -0.005, 1.42), 0.195, 0.13)
    nk0 = v((0, 0.01, 1.555), 0.065, 0.065)
    nk1 = v((0, 0.0, 1.64), 0.055, 0.058)
    edges += [(pel, wai), (wai, ribs), (ribs, che), (che, nk0), (nk0, nk1)]
    for side in (1, -1):
        sh, el, wr, _ = arm_pts(side)
        a = v(sh, 0.075, 0.075)
        b = v(el, 0.05, 0.052)
        mid = v(el + (wr - el) * 0.35, 0.052, 0.048)
        c = v(wr, 0.04, 0.032)
        edges += [(che, a), (a, b), (b, mid), (mid, c)]
        hip, kn, an, toe = leg_pts(side)
        h = v(hip, 0.105, 0.1)
        th = v(hip + (kn - hip) * 0.45, 0.09, 0.09)
        k = v(kn, 0.056, 0.058)
        ca = v(kn + (an - kn) * 0.3, 0.06, 0.062)
        an_ = v(an, 0.038, 0.04)
        hl = v(an + Vector((0, 0.035, -0.05)), 0.035, 0.035)
        t = v(toe, 0.042, 0.03)
        edges += [(pel, h), (h, th), (th, k), (k, ca), (ca, an_), (an_, hl), (an_, t)]

    me = bpy.data.meshes.new("skin_core")
    me.from_pydata([tuple(p) for p in verts], edges, [])
    ob = bpy.data.objects.new("skin_core", me)
    bpy.context.collection.objects.link(ob)
    sk = ob.modifiers.new("skin", "SKIN")
    sk.use_smooth_shade = True
    for sv, r in zip(me.skin_vertices[0].data, radii):
        sv.radius = r
    me.skin_vertices[0].data[pel].use_root = True
    ob.modifiers.new("sub", "SUBSURF").levels = 2
    return ob


def blob(name, loc, scale, rot=(0, 0, 0), seg=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    return ob


def box(name, loc, scale, rot=(0, 0, 0), bevel=0.4):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    m = ob.modifiers.new("sub", "SUBSURF")
    m.levels = 2
    return ob


def hand(side):
    _, _, wr, ha = arm_pts(side)
    d = (ha - wr).normalized()
    ang = math.atan2(d.z, d.x)
    parts = []
    palm_c = wr + d * 0.055
    parts.append(box("palm", palm_c, (0.075, 0.04, 0.062), rot=(0, -ang, 0)))
    # fingers as a mitten block + thumb
    parts.append(box("fing", wr + d * 0.135, (0.07, 0.03, 0.055), rot=(0, -ang, 0)))
    parts.append(blob("thumb", palm_c + Vector((0, -0.03, 0)) - d * 0.01 + Vector((0, 0, 0.0)),
                      (0.05, 0.022, 0.022), rot=(0, -ang + 0.6 * side, -0.6 * side), seg=12))
    return parts


def head():
    parts = []
    parts.append(blob("cranium", (0, 0.01, 1.765), (0.098, 0.112, 0.118)))
    parts.append(blob("jaw", (0, -0.035, 1.68), (0.075, 0.07, 0.06)))
    parts.append(blob("nose", (0, -0.103, 1.735), (0.014, 0.022, 0.03), rot=(0.25, 0, 0), seg=12))
    parts.append(blob("brow", (0, -0.085, 1.775), (0.078, 0.03, 0.02), seg=16))
    for s in (1, -1):
        parts.append(blob("ear", (0.098 * s, 0.01, 1.74), (0.012, 0.03, 0.04), seg=12))
        parts.append(blob("cheek", (0.05 * s, -0.07, 1.715), (0.03, 0.03, 0.025), seg=12))
    return parts


def muscles():
    parts = []
    for s in (1, -1):
        parts.append(blob("delt", (0.23 * s, 0.0, 1.47), (0.09, 0.088, 0.085)))
        parts.append(blob("trap", (0.1 * s, 0.03, 1.535), (0.09, 0.055, 0.045), rot=(0, 0.35 * s, 0)))
        parts.append(blob("pec", (0.085 * s, -0.08, 1.4), (0.095, 0.05, 0.07)))
        parts.append(blob("lat", (0.125 * s, 0.03, 1.32), (0.055, 0.075, 0.11)))
        parts.append(blob("glute", (0.075 * s, 0.05, 0.93), (0.08, 0.06, 0.085)))
        _, el, _, _ = arm_pts(s)
        sh = arm_pts(s)[0]
        parts.append(blob("bicep", sh + (el - sh) * 0.5 + Vector((0, -0.02, 0.0)),
                          (0.065, 0.05, 0.05), rot=(0, math.radians(40) * s, 0)))
        hip, kn, an, _ = leg_pts(s)
        parts.append(blob("quad", hip + (kn - hip) * 0.55 + Vector((0, -0.03, 0)), (0.085, 0.085, 0.17)))
        parts.append(blob("calf", kn + (an - kn) * 0.28 + Vector((0, 0.03, 0)), (0.062, 0.062, 0.11)))
    parts.append(blob("abs", (0, -0.05, 1.19), (0.1, 0.05, 0.12)))
    return parts


def build_body():
    objs = [skin_core()] + head() + muscles() + hand(1) + hand(-1)
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "Body"
    rm = body.modifiers.new("remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.0075
    rm.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier="remesh")
    sm = body.modifiers.new("smooth", "CORRECTIVE_SMOOTH")
    sm.iterations = 6
    sm.use_only_smooth = True
    bpy.ops.object.modifier_apply(modifier="smooth")
    dec = body.modifiers.new("dec", "DECIMATE")
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    dec.ratio = min(1.0, 11000 / max(tris, 1))
    bpy.ops.object.modifier_apply(modifier="dec")
    bpy.ops.object.shade_smooth()
    return body


# ---------------------------------------------------------------- armature
def bone_table():
    t = dict(SPINE)
    for side, sx in ((1, "_l"), (-1, "_r")):
        sh, el, wr, ha = arm_pts(side)
        t["upperarm" + sx] = (sh, el)
        t["forearm" + sx] = (el, wr)
        t["hand" + sx] = (wr, ha)
        hip, kn, an, toe = leg_pts(side)
        t["thigh" + sx] = (hip, kn)
        t["shin" + sx] = (kn, an)
        t["foot" + sx] = (an, toe)
    return t


PARENT = {
    "spine": "pelvis", "chest": "spine", "neck": "chest", "head": "neck",
    "upperarm_l": "chest", "forearm_l": "upperarm_l", "hand_l": "forearm_l",
    "upperarm_r": "chest", "forearm_r": "upperarm_r", "hand_r": "forearm_r",
    "thigh_l": "pelvis", "shin_l": "thigh_l", "foot_l": "shin_l",
    "thigh_r": "pelvis", "shin_r": "thigh_r", "foot_r": "shin_r",
}


def build_armature():
    arm = bpy.data.armatures.new("Skeleton")
    ob = bpy.data.objects.new("Skeleton", arm)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for name, (h, t) in bone_table().items():
        b = arm.edit_bones.new(name)
        b.head, b.tail = h, t
        if name.startswith("foot") or name.startswith("hand"):
            b.roll = 0
        eb[name] = b
    for c, p in PARENT.items():
        eb[c].parent = eb[p]
        eb[c].use_connect = (eb[c].head - eb[p].tail).length < 1e-4
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def skin_to(mesh, arm):
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")


def body_material(ob):
    m = bpy.data.materials.new("Skin")
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (0.52, 0.40, 0.34, 1)
    p.inputs["Roughness"].default_value = 0.6
    p.inputs["Subsurface Weight"].default_value = 0.15
    p.inputs["Subsurface Radius"].default_value = (0.03, 0.012, 0.008)
    ob.data.materials.clear()
    ob.data.materials.append(m)


def main():
    import os
    os.makedirs(OUT, exist_ok=True)
    reset()
    body = build_body()
    body_material(body)
    arm = build_armature()
    skin_to(body, arm)
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    print("BODY_TRIS", tris, "GROUPS", len(body.vertex_groups))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "base_body.blend"))


if __name__ == "__main__":
    main()
