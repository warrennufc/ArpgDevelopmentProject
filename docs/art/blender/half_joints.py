"""Add half-joint helper bones to the hero and bake them into every clip.

Usage (bpy venv):
  python -I half_joints.py -- IN.glb OUT.glb

IN.glb is the castaway body or an all-clips glb (castaway_mocap_clips.glb).
* Adds LeftElbowHalf, LeftWristHalf, LeftKneeHalf (and Right) unless the rig
  already has them: each sits on its joint, is parented to the upper bone and
  has the lower bone's rest orientation.
* Moves part of every skinned mesh's joint-ring weight onto the helper
  (tools/art/half_joint_math.split_weights), so body, shirt, breeches and boots
  all bend the same way.
* For every action, first shares any big roll of the hand or forearm with
  the bone above it (half_joint_math.spread_roll, hand and weapon unchanged),
  then keys each helper at half the lower bone's rotation on
  every frame (half_joint_math.half_rotation), so Godot plays them with no
  runtime code.
Run it after any clip retarget, last step before the glb goes to Godot.
"""

import os
import sys

import bpy
import numpy as np

_REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(_REPO, "tools", "art"))
import half_joint_math as hj  # noqa: E402


def find_rig():
    rigs = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if len(rigs) != 1:
        raise SystemExit("expected one armature, found %d" % len(rigs))
    return rigs[0]


def skinned_meshes(rig):
    return [
        o
        for o in bpy.data.objects
        if o.type == "MESH" and any(m.type == "ARMATURE" and m.object == rig for m in o.modifiers)
    ]


def add_bones(rig):
    """Create missing helpers; return the names that were added."""
    missing = [h for h in hj.HELPERS if h not in rig.data.bones]
    if not missing:
        return []
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = rig.data.edit_bones
    for name in missing:
        parent, child = hj.HELPERS[name]
        eb = ebs.new(name)
        eb.head, eb.tail, eb.roll = ebs[child].head, ebs[child].tail, ebs[child].roll
        eb.length = ebs[child].length * 0.5
        eb.parent = ebs[parent]
        eb.use_connect = False
        eb.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")
    for name in missing:
        rig.pose.bones[name].rotation_mode = "QUATERNION"
    return missing


def read_group(obj, name):
    w = np.zeros(len(obj.data.vertices))
    vg = obj.vertex_groups.get(name)
    if vg is None:
        return w
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group == vg.index:
                w[v.index] = g.weight
    return w


def write_group(obj, name, w):
    vg = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
    for i, x in enumerate(w):
        if x > 1e-4:
            vg.add([i], float(x), "REPLACE")
        else:
            vg.remove([i])


def reweight(rig, meshes, helpers):
    rest = rig.data
    mw = rig.matrix_world
    for obj in meshes:
        co = np.array([obj.matrix_world @ v.co for v in obj.data.vertices])
        for name in helpers:
            parent, child = hj.HELPERS[name]
            joint = np.array(mw @ rest.bones[child].head_local)
            radius = hj.reach(rest.bones[parent].length, rest.bones[child].length)
            dist = np.linalg.norm(co - joint, axis=1)
            wp, wc = read_group(obj, parent), read_group(obj, child)
            if not (wp + wc).any():
                continue
            wp, wc, wh = hj.split_weights(wp, wc, dist, radius)
            write_group(obj, parent, wp)
            write_group(obj, child, wc)
            write_group(obj, name, wh)


def bake(rig):
    ad = rig.animation_data or rig.animation_data_create()
    muted = [(t, t.mute) for t in ad.nla_tracks]
    for t, _ in muted:
        t.mute = True
    keep = ad.action
    scn = bpy.context.scene
    rest_rel = {}
    for parent, child, _ in hj.SPREAD:
        m = rig.data.bones[parent].matrix_local.to_3x3().inverted() @ rig.data.bones[child].matrix_local.to_3x3()
        rest_rel[child] = tuple(m.to_quaternion())
    for act in bpy.data.actions:
        ad.action = act
        f0, f1 = (int(round(x)) for x in act.frame_range)
        prev = {}  # (child, parent) roll on the last frame, so a roll past 180 deg stays continuous
        for f in range(f0, f1 + 1):
            scn.frame_set(f)
            for parent, child, limit in hj.SPREAD:
                pp, pc = rig.pose.bones[parent], rig.pose.bones[child]
                qp, qc = pp.matrix_basis.to_quaternion(), pc.matrix_basis.to_quaternion()
                np_, nc, prev[child] = hj.spread_roll(tuple(qp), tuple(qc), rest_rel[child], limit, prev.get(child))
                if not np.allclose(np_, tuple(qp)):
                    for pb, q in ((pp, np_), (pc, nc)):
                        pb.rotation_mode = "QUATERNION"
                        pb.rotation_quaternion = q
                        pb.keyframe_insert("rotation_quaternion", frame=f, group=pb.name)
            for name, (_, child) in hj.HELPERS.items():
                pb = rig.pose.bones[child]
                q = pb.matrix_basis.to_quaternion()
                helper = rig.pose.bones[name]
                helper.rotation_quaternion = hj.half_rotation(q.w, q.x, q.y, q.z)
                helper.keyframe_insert("rotation_quaternion", frame=f, group=name)
    ad.action = keep
    for t, m in muted:
        t.mute = m


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :]
    src, dst = argv[0], argv[1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    rig = find_rig()
    meshes = skinned_meshes(rig)
    added = add_bones(rig)
    if added:
        reweight(rig, meshes, added)
    bake(rig)
    print("half_joints: added %s, reweighted %d meshes, baked %d actions" % (added, len(meshes), len(bpy.data.actions)))
    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig] + [c for c in rig.children_recursive]:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=dst,
        export_format="GLB",
        use_selection=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
    )


if __name__ == "__main__":
    main()
