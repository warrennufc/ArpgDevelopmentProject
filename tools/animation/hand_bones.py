"""Add weapon-holding bones to each hand: a grip socket and a palm bone.

Usage (bpy venv):  python hand_bones.py -- IN.glb OUT.glb [--reparent]

  <Side>HandSocket  no skin weights. Sits at the palm centre with its Y axis along the
                  knuckle line (index to little finger), so a handle laid along Y lies in
                  the fist. A weapon attached here can be re-seated per pose by keying this
                  one bone, without touching the wrist.
  <Side>Palm      the little-finger side of the palm (fifth metacarpal). The little finger
                  hangs from it and it takes a share of the Hand's skin weights. It is
                  keyed from the little finger's curl, so the palm cups round a handle when
                  the fist closes and is flat when the hand is open.

The standard bones are untouched, so captured clips keep retargeting. Run it after Art's
half_joints.py: it is the last step before a glb goes to Godot. `--reparent` also moves
weapon objects from the Hand bone to the grip socket (their place in the world is kept).
"""

import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hand_bone_math as hm  # noqa: E402

SIDES = ("Left", "Right")
PALM_DEPTH = 0.025  # grip socket sits this far off the knuckle plane, inside the fist
PALM_ROOT = 0.30  # palm bone starts this far from the wrist toward the little knuckle


def rig_and_meshes():
    rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
    return rig, meshes


def hand_frame(bones, side):
    """Rest landmarks of one hand in armature space.

    glTF stores no bone tails, so everything is measured between joint heads.
    """
    def head(n):
        return bones[side + n].head_local.copy()

    wrist, index, middle, ring, little = (head(n) for n in ("Hand", "IndexProximal", "MiddleProximal",
                                                               "RingProximal", "LittleProximal"))
    knuckle = (little - index).normalized()
    length = (middle - wrist).normalized()
    # the palm faces the way the thumb sits off the plane of the knuckles
    normal = knuckle.cross(length).normalized()
    thumb = head("ThumbProximal") - (wrist + index) * 0.5
    if normal.dot(thumb) < 0:
        normal.negate()
    return dict(wrist=wrist, index=index, middle=middle, ring=ring, little=little,
                knuckle=knuckle, length=length, normal=normal)


def add_bones(rig):
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    frames = {s: hand_frame(rig.data.bones, s) for s in SIDES}
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    made = []
    for s in SIDES:
        f = frames[s]
        if s + "HandSocket" not in eb:
            b = eb.new(s + "HandSocket")
            b.head = (f["wrist"] + f["middle"]) * 0.5 + f["normal"] * PALM_DEPTH
            b.tail = b.head + f["knuckle"] * 0.05
            b.align_roll(f["normal"])
            b.parent = eb[s + "Hand"]
            b.use_connect = False
            b.use_deform = False
            made.append(b.name)
        if s + "Palm" not in eb:
            b = eb.new(s + "Palm")
            b.head = f["wrist"] + (f["little"] - f["wrist"]) * PALM_ROOT
            b.tail = f["little"]
            b.align_roll(f["normal"])
            b.parent = eb[s + "Hand"]
            b.use_connect = False
            b.use_deform = True
            eb[s + "LittleProximal"].parent = b
            eb[s + "LittleProximal"].use_connect = False
            made.append(b.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in made:
        rig.pose.bones[n].rotation_mode = "QUATERNION"
    return made, frames


def reweight(rig, meshes, frames):
    """Move a share of the Hand's weights to the palm bone and cap influences at four."""
    inv = rig.matrix_world.inverted()
    moved = 0
    for obj in meshes:
        names = [g.name for g in obj.vertex_groups]
        to_rig = inv @ obj.matrix_world
        for s in SIDES:
            if s + "Hand" not in names:
                continue
            f = frames[s]
            hand = obj.vertex_groups[s + "Hand"]
            palm = obj.vertex_groups.get(s + "Palm") or obj.vertex_groups.new(name=s + "Palm")
            span = (f["little"] - f["ring"]).dot(f["knuckle"])
            reach = (f["little"] - f["wrist"]).dot(f["length"])
            for v in obj.data.vertices:
                w = next((g.weight for g in v.groups if g.group == hand.index), 0.0)
                if w <= 1e-4:
                    continue
                p = to_rig @ v.co
                across = (p - f["ring"]).dot(f["knuckle"]) / span
                along = (p - f["wrist"]).dot(f["length"]) / reach
                share = float(hm.palm_share(across, along))
                if share <= 1e-3:
                    continue
                hand.add([v.index], w * (1.0 - share), "REPLACE")
                palm.add([v.index], w * share, "ADD")
                moved += 1
        for v in obj.data.vertices:
            if len(v.groups) > hm.MAX_INFLUENCES:
                ws = np.array([[g.weight for g in v.groups]])
                ids = [g.group for g in v.groups]
                for gi, w in zip(ids, hm.cap_influences(ws)[0]):
                    if w > 0:
                        obj.vertex_groups[gi].add([v.index], float(w), "REPLACE")
                    else:
                        obj.vertex_groups[gi].remove([v.index])
    return moved


def cup_axis(rig, frames):
    """Per side: the knuckle line in the palm bone's own rest frame, signed so that a
    positive turn about it carries the little knuckle toward the palm side."""
    out = {}
    for s in SIDES:
        f = frames[s]
        rest = rig.data.bones[s + "Palm"].matrix_local.to_3x3()
        axis = f["knuckle"].copy()
        arm = f["little"] - rig.data.bones[s + "Palm"].head_local
        if axis.cross(arm).dot(f["normal"]) < 0:
            axis.negate()
        out[s] = (rest.inverted() @ axis).normalized()
    return out


def bake(rig, axes):
    """Key each palm bone from the little finger's knuckle curl on every frame."""
    ad = rig.animation_data or rig.animation_data_create()
    for tr in ad.nla_tracks:
        tr.mute = True
    keep = ad.action
    scn = bpy.context.scene
    peak = 0.0
    for act in bpy.data.actions:
        ad.action = act
        f0, f1 = (int(round(x)) for x in act.frame_range)
        for fr in range(f0, f1 + 1):
            scn.frame_set(fr)
            for s in SIDES:
                curl = np.degrees(rig.pose.bones[s + "LittleProximal"].matrix_basis.to_quaternion().angle)
                cup = hm.cup_angle(curl)
                peak = max(peak, cup)
                pb = rig.pose.bones[s + "Palm"]
                pb.rotation_quaternion = Quaternion(axes[s], np.radians(cup))
                pb.keyframe_insert("rotation_quaternion", frame=fr, group=pb.name)
    ad.action = keep
    return peak


def reparent_weapons(rig):
    moved = []
    for o in bpy.data.objects:
        if o.parent is rig and o.parent_type == "BONE" and o.parent_bone in ("LeftHand", "RightHand"):
            world = o.matrix_world.copy()
            grip = o.parent_bone + "Socket"
            o.parent_bone = grip
            b = rig.pose.bones[grip]
            o.matrix_parent_inverse = Matrix.Identity(4)
            o.matrix_basis = (rig.matrix_world @ b.matrix @ Matrix.Translation(Vector((0, b.length, 0)))).inverted() @ world
            moved.append(o.name)
    return moved


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    src, dst = argv[0], argv[1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    rig, meshes = rig_and_meshes()
    ad = rig.animation_data
    if ad:
        ad.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    made, frames = add_bones(rig)
    moved = reweight(rig, meshes, frames)
    peak = bake(rig, cup_axis(rig, frames))
    print("ADDED", made)
    print("BONES", len(rig.data.bones), "PALM_VERTS", moved, "PEAK_CUP_DEG", round(peak, 1))
    if "--reparent" in argv:
        print("REPARENTED", reparent_weapons(rig))
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_animation_mode="ACTIONS",
                              export_anim_single_armature=True, export_force_sampling=True)


if __name__ == "__main__":
    main()
