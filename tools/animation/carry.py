"""Weapon-ready carry for the upper body over captured locomotion: polearm across the front,
or bow up with the draw hand on the string.

    python tools/animation/carry.py --mode polearm --blend warrior_2h.blend --weapon MainHand_Sparth \
        --clips sword_idle,walk_heavy,run_heavy --out warrior_carry.blend
    python tools/animation/carry.py --mode bow --blend hero_keyed.blend \
        --clips idle,walk,run_jog_100style --out hero_bow_ready.blend

The legs, hips and trunk keep the captured motion; only the arms (and for the bow a part
of the trunk turn) are replaced, in the chest's frame, so the weapon still bobs and
twists with the stride. Writes "<clip>_carry" (polearm) or "<clip>_bowready" (bow).

- polearm: the main hand holds the shaft in front of the belly, the head points up and
  forward across to the main-hand side, the off hand holds lower toward the butt on the
  other side (the off-hand pose on the shaft comes from two_hand.py's grip target).
- bow: the bow arm holds the bow low in front, tipped forward; the draw hand rests on the
  string with the fingers hooked, ready to draw (M, 2026-12-20).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402
from key_bow import UP, curl, frame3, hand_axes, orient_hand, turn_about, two_bone  # noqa: E402

FWD = Vector((0, -1, 0))
RIGHT = FWD.cross(UP)  # -X


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=("polearm", "bow"), required=True)
    p.add_argument("--blend", required=True)
    p.add_argument("--clips", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def chest_frame(pb):
    """Chest position and a yaw-only frame (forward, right) that turns with the UpperChest."""
    m = pb["UpperChest"].matrix
    side = m.to_3x3() @ Vector((1, 0, 0))
    side.z = 0
    side.normalize()
    fwd = side.cross(UP)
    if fwd.dot(FWD) < 0:
        fwd, side = -fwd, -side
    return pb["UpperChest"].head.copy(), fwd, fwd.cross(UP)


def bake_clip(rig, base, name, pose_fn):
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    f0, f1 = (int(x) for x in base.frame_range)
    poses = []
    for f in range(f0, f1 + 1):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(f)
        vl.update()
        pose_fn()
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    act = base.copy()
    act.name = name
    act.use_fake_user = True
    rig.animation_data.action = act
    prev = {}
    for i, p in enumerate(poses):
        sc.frame_set(f0 + i)
        for b in pb:
            b.matrix_basis = p[b.name]
            q = b.rotation_quaternion
            if b.name in prev and q.dot(prev[b.name]) < 0:
                b.rotation_quaternion = -q
            prev[b.name] = b.rotation_quaternion.copy()
            b.keyframe_insert("rotation_quaternion", frame=f0 + i, group=b.name)
    print(f"  {name}: {len(poses)} frames")


def polearm(rig, a):
    vl, pb = bpy.context.view_layer, rig.pose.bones
    weapon = bpy.data.objects[a.weapon]
    target = bpy.data.objects["LeftGrip_" + a.weapon]
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    # weapon and off-hand pose relative to the main hand, from the rest pose
    hand_rest = pb["RightHand"].matrix.copy()
    w_in_hand = hand_rest.inverted() @ weapon.matrix_world
    left_in_w = weapon.matrix_world.inverted() @ target.matrix_world
    k, _, _ = hand_axes(pb, "Right")
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)  # a long weapon: its main axis is the shaft
    c = centroid + d * (k - centroid).dot(d)  # where the hand sits on it
    far = [p for p in verts if abs((p - c).dot(d)) > 0.25]
    spread = {s: max((((p - c) - d * (p - c).dot(d)).length for p in far if (p - c).dot(d) * s > 0), default=0)
              for s in (1, -1)}
    to_head = d if spread[1] > spread[-1] else -d
    blade_pts = [p for p in far if (p - c).dot(to_head) > 0.25]
    bc = sum(blade_pts, Vector()) / len(blade_pts)
    blade = (bc - c) - to_head * (bc - c).dot(to_head)
    blade.normalize()
    hr = hand_rest.to_3x3()
    head_l, blade_l, c_l = hr.inverted() @ to_head, hr.inverted() @ blade, hand_rest.inverted() @ c

    def pose():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()  # follow half the chest's twist: alive, but facing the way we go
        right = fwd.cross(UP)
        grip_pt = chest + fwd * 0.38 - right * 0.02 - UP * 0.24
        # shaft up across the body: head above the main-hand shoulder, both hands in front
        s_dir = (fwd * 0.25 + UP * 0.75 + right * 0.60).normalized()
        edge = (fwd - s_dir * fwd.dot(s_dir)).normalized()  # blade edge forward and down
        rot = frame3(s_dir, edge) @ frame3(head_l, blade_l).transposed()
        hand = rot.to_4x4()
        hand.translation = grip_pt - rot @ c_l
        sr = pb["RightUpperArm"].head.copy()
        two_bone(pb, "Right", hand.translation, sr + right * 0.35 - UP * 0.3 - fwd * 0.15)
        pb["RightHand"].matrix = hand
        vl.update()
        wm = pb["RightHand"].matrix @ w_in_hand
        lm = wm @ left_in_w
        sl = pb["LeftUpperArm"].head.copy()
        two_bone(pb, "Left", lm.translation, sl - right * 0.35 - UP * 0.35 - fwd * 0.1)
        pb["LeftHand"].matrix = lm
        vl.update()

    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_carry", pose)


def bow(rig, a):
    vl, pb = bpy.context.view_layer, rig.pose.bones
    bow_grip = {}

    def pose():
        chest, fwd, right = chest_frame(pb)
        for name, share in (("Spine", 0.3), ("Chest", 0.35), ("UpperChest", 0.35)):
            turn_about(pb, name, math.radians(-22) * share)
        turn_about(pb, "Head", math.radians(18))
        chest, fwd, right = chest_frame(pb)
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        aim = FWD
        bow_w = sl + aim * 0.36 - UP * 0.26 + RIGHT * 0.12
        two_bone(pb, "Left", bow_w, sl - RIGHT * 0.4 - UP * 0.5)
        stave = (UP + aim * 0.55).normalized()  # bow tipped forward, low ready
        orient_hand(pb, "Left", stave, RIGHT, 1.0)
        knuck, _, palm = hand_axes(pb, "Left")
        centre = knuck + palm * (0.016 + grip.PALM)
        back = (-aim - stave * (-aim).dot(stave)).normalized()
        string = centre + back * 0.15 + RIGHT * 0.01 - stave * 0.02
        wrist = string + back * 0.07 - aim * 0.0
        two_bone(pb, "Right", wrist, sr - aim * 0.5 - UP * 0.3 + RIGHT * 0.2)
        orient_hand(pb, "Right", stave, -RIGHT, 1.0)
        if bow_grip:
            for n, q in bow_grip.items():
                pb[n].rotation_quaternion = q
            vl.update()
        curl(pb, "Right", 25, 75, 40, 1.0,
             {"Proximal": Quaternion((1, 0, 0), math.radians(40)), "Distal": Quaternion((1, 0, 0), math.radians(30))})
        return centre, stave

    # fit the bow hand on the stave once
    base = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = base
    bpy.context.scene.frame_set(int(base.frame_range[0]))
    vl.update()
    centre, stave = pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    bow_grip.update(grip.close_hand(rig, "Left", ("cyl", centre, stave, 0.016)))
    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_bowready", pose)


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    (polearm if a.mode == "polearm" else bow)(rig, a)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
