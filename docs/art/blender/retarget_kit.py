"""Move a class kit built on the v1 body onto base body v2 (script-only Blender).

python retarget_kit.py V1_DIR V2_DIR warrior|ranger|mage
  reads  V1_DIR/<kit>_kit.blend   (straight from build_gear.py, before game_ready.py)
         V2_DIR/base_body.blend   (build_body_mh.py output)
  writes V2_DIR/<kit>_kit.blend   (then run game_ready.py, bake_kit.py, cloth_bones.py on V2_DIR)

The kit pieces were modelled around the v1 body. Instead of re-tuning every hand-set height
and radius in build_gear.py, the kit rides the v1 skeleton into v2's proportions: each v1
bone is posed to span the matching v2 bone (stretched along it, scaled across it by the
local body-width ratio), the deformation is applied, and the pieces are then re-skinned
from the v2 body and pushed clear of its skin. Rigid pieces (weapons, shields, trinkets)
follow their bone and are re-parented to the v2 skeleton.
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import autorig  # noqa: E402

V1, V2, KIT = sys.argv[1], sys.argv[2], sys.argv[3]
CLEAR = 0.004  # minimum gap between a worn piece and the v2 skin (m)


def body_width(ob, arm, bone):
    """Mean distance of the verts that a bone dominates from the bone's axis."""
    b = arm.data.bones[bone]
    h, t = Vector(b.head_local), Vector(b.tail_local)
    g = ob.vertex_groups.get(bone)
    if g is None:
        return None
    d = []
    for v in ob.data.vertices:
        for vg in v.groups:
            if vg.group == g.index and vg.weight > 0.6:
                p = v.co
                u = (t - h)
                k = max(0.0, min(1.0, (p - h).dot(u) / u.length_squared))
                d.append((p - (h + u * k)).length)
    return float(np.median(d)) if len(d) > 10 else None


# hard pieces keep their shape: mapped box-to-box from their body region on v1 to v2
HARD = {"Head_Bascinet": ("Head",), "Head_Aventail": ("Head", "Neck"), "Belt_": ("Hips", "Spine"),
        "Shoulders_": ("Shoulder", "UpperArm")}


def region_box(body, keys, xz_only_side=None):
    names = [g.name for g in body.vertex_groups]
    P = []
    for v in body.data.vertices:
        if v.groups:
            g = max(v.groups, key=lambda g: g.weight)
            if any(k in names[g.group] for k in keys):
                P.append(body.matrix_world @ v.co)
    P = np.array(P)
    return P.min(0), P.max(0)


def hard_keys(name):
    return next((v for k, v in HARD.items() if name.startswith(k)), None)


def fit_hard(o, rest, box1, box2, bvh):
    """Map a hard piece box-to-box (its body region on v1 -> on v2), then grow it a little
    about its centre if it still touches the skin."""
    (lo1, hi1), (lo2, hi2) = box1, box2
    k = (hi2 - lo2) / np.maximum(hi1 - lo1, 1e-6)
    if o.name.startswith("Head_"):
        # helmets sit on the crown: one scale from the head's width/depth, anchored at the top
        k[:] = (k[0] + k[1]) / 2
        top1 = np.array([(lo1[0] + hi1[0]) / 2, (lo1[1] + hi1[1]) / 2, hi1[2]])
        top2 = np.array([(lo2[0] + hi2[0]) / 2, (lo2[1] + hi2[1]) / 2, hi2[2]])
        P = top2 + (rest - top1) * k
    else:
        P = lo2 + (rest - lo1) * k
    c = P.mean(0)
    for k in range(13):
        s = 1 + 0.01 * k
        Q = c + (P - c) * s
        worst = 1.0
        for q in Q[::3]:
            loc, nrm, _, _ = bvh.find_nearest(Vector(q))
            if loc is not None:
                worst = min(worst, (Vector(q) - loc).dot(nrm))
        if worst >= CLEAR:
            break
    for v, q in zip(o.data.vertices, Q):
        v.co = Vector(q)


def main():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(V1, KIT + "_kit.blend"))
    body1, arm1 = bpy.data.objects["Body"], bpy.data.objects["Skeleton"]
    with bpy.data.libraries.load(os.path.join(V2, "base_body.blend"), link=False) as (src, dst):
        dst.objects = list(src.objects)
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
    arm2 = next(o for o in dst.objects if o.type == "ARMATURE")
    body2 = next(o for o in dst.objects if o.type == "MESH" and o.name.startswith("Body") and "Eye" not in o.name)
    # the v2 data came in with ".001" names; rename after the v1 originals are gone
    N = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in arm2.data.bones}
    girth = {}
    for b in arm1.data.bones:
        if b.name in N:
            w1, w2 = body_width(body1, arm1, b.name), body_width(body2, arm2, b.name)
            if w1 and w2:
                girth[b.name] = 1.0 if "Hand" in b.name else min(1.4, max(0.7, w2 / w1))
    EYES = ("Body_EyeLeft", "Body_EyeRight", "LeftEye", "RightEye")
    scale0 = {o.name: o.matrix_world.to_scale() for o in bpy.data.objects}
    # pose the v1 skeleton onto the v2 joints; girth defaults to the stretch for unlisted bones
    # how far each worn vertex sits off the v1 skin (rest pose), to keep layers in order
    dg = bpy.context.evaluated_depsgraph_get()
    bvh1 = BVHTree.FromObject(body1, dg)
    off1, rest1, box1 = {}, {}, {}
    for o in bpy.data.objects:
        if o.type == "MESH" and o is not body1 and o.parent_type != "BONE" and o.name not in EYES:
            me = o.evaluated_get(dg).to_mesh()
            d = []
            for v in me.vertices:
                p = o.matrix_world @ v.co
                loc, nrm, _, _ = bvh1.find_nearest(p)
                d.append((p - loc).dot(nrm) if loc is not None else 1.0)
            off1[o.name] = np.array(d)
            rest1[o.name] = np.array([o.matrix_world @ v.co for v in me.vertices])
            if hard_keys(o.name):
                box1[o.name] = region_box(body1, hard_keys(o.name))
            o.evaluated_get(dg).to_mesh_clear()
    autorig.pose_proxy(arm1, {k: v for k, v in N.items() if k in arm1.data.bones}, girth, uniform=("Head",),
                        no_rotate=("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "Jaw", "LeftEye", "RightEye"))
    dg = bpy.context.evaluated_depsgraph_get()
    pieces = [o for o in bpy.data.objects if o.type == "MESH" and o not in (body1, body2)
              and o.name not in EYES and o.users_collection]
    pieces = [o for o in pieces if o.parent is arm1 or o.find_armature() is arm1]
    worn, rigid = [], []
    for o in pieces:
        mw = o.matrix_world.copy()
        if o.parent_type == "BONE":
            loc, rot, _ = mw.decompose()  # follow the bone but drop its stretch
            mw = Matrix.LocRotScale(loc, rot, scale0[o.name])
            rigid.append((o, o.parent_bone, mw))
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        o.modifiers.clear()
        old = o.data
        o.data = me
        bpy.data.meshes.remove(old)
        o.parent = None
        o.matrix_world = Matrix()
        worn.append(o)
    # swap in the v2 body and skeleton
    for o in [o for o in bpy.data.objects if o.name in EYES and o not in dst.objects]:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.objects.remove(body1, do_unlink=True)
    bpy.data.objects.remove(arm1, do_unlink=True)
    for o in dst.objects:
        if o.name.endswith(".001"):
            o.name = o.name[:-4]
        if o.data is not None and o.type in ("MESH", "ARMATURE"):
            o.data.name = o.name
    body2, arm2 = bpy.data.objects["Body"], bpy.data.objects["Skeleton"]
    for m in bpy.data.materials:  # v2's Skin/Eye came in as .001 beside the v1 ones
        if m.name.endswith(".001") and m.name[:-4] in ("Skin", "Eye"):
            old = bpy.data.materials.get(m.name[:-4])
            if old is not None and old.users == 0:
                bpy.data.materials.remove(old)
            m.name = m.name[:-4]
    bvh = BVHTree.FromObject(body2, bpy.context.evaluated_depsgraph_get())
    pushed = 0
    for o in worn:
        if o.name in box1 and len(rest1[o.name]) == len(o.data.vertices):
            fit_hard(o, rest1[o.name], box1[o.name], region_box(body2, hard_keys(o.name)), bvh)
            d1 = None
            verts_to_push = []
        else:
            d1 = off1.get(o.name)
            verts_to_push = o.data.vertices
        for v in verts_to_push:
            loc, nrm, _, _ = bvh.find_nearest(v.co)
            if loc is None:
                continue
            want = CLEAR
            if d1 is not None and v.index < len(d1) and 0 < d1[v.index] < 0.05:
                want = max(CLEAR, d1[v.index])  # close-fitting layer: keep its v1 gap
            d = (v.co - loc).dot(nrm)
            if d < want:  # only ever push out, along the skin normal, so shapes survive
                v.co = v.co + nrm * (want - d)
                pushed += 1
        o.vertex_groups.clear()
        autorig.transfer_weights(body2, o)
        o.parent = arm2
        m = o.modifiers.new("Skeleton", "ARMATURE")
        m.object = arm2
    for o, bone, mw in rigid:
        # the bone moved with the pose, so mw is already in v2 space: keep it, re-parent
        o.parent = arm2
        o.parent_type = "BONE"
        o.parent_bone = bone
        bb = arm2.data.bones[bone]
        o.matrix_parent_inverse = (arm2.matrix_world @ bb.matrix_local
                                   @ Matrix.Translation((0, bb.length, 0))).inverted()
        o.matrix_world = mw
    print("RETARGET", KIT, "worn", len(worn), "rigid", len(rigid), "pushed", pushed,
          "girth", {k: round(v, 2) for k, v in girth.items() if "Thumb" not in k and "Index" not in k
                    and "Middle" not in k and "Ring" not in k and "Little" not in k})
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(V2, KIT + "_kit.blend"))


if __name__ == "__main__":
    main()
