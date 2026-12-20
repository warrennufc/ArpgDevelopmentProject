"""Keyed two-handed long-axe strikes from the guard, on top of the captured combat idle.

    python tools/animation/key_twohand.py --blend warrior_carry.blend --weapon MainHand_Sparth \
        --out warrior_2h_attacks.blend

Run after `carry.py --mode polearm` (which re-seats the weapon and writes the two-hand
grip). Each strike is a few key poses of the haft in the chest's frame: lower (left) hand
position of the lower (left, butt) hand, haft direction toward the head, edge direction and trunk turn. Between keys the
lower hand follows a smooth curve, the haft and edge turn smoothly, and both hands are
placed on the haft with the bat grip (see docs/animation/weapon-handling.md). The trunk
coils away in the wind-up and unwinds into the strike, so the blow comes from the hips.

Clips (60 fps):
- "twohand_cut": diagonal forehand cut, high right to low left (1.1 s).
- "twohand_rising": back-handed rising cut, low left to high right (1.0 s).
- "twohand_jab": short jab with the rear end of the haft (0.7 s).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carry import FWD, chest_frame, knuckles_for, place_hand, rest_hands  # noqa: E402
from key_bow import UP, turn_about  # noqa: E402
from keyed_motion import SPACING, TWOHAND, sample_twohand  # noqa: E402

R = 0.019  # haft radius


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--base", default="sword_idle")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc, vl = bpy.context.scene, bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    rest = rest_hands(rig)
    grips = {}
    for layer in bpy.data.actions["grip_" + a.weapon + "_2h"].layers:
        for st in layer.strips:
            for bag in st.channelbags:
                for fc in bag.fcurves:
                    bn = fc.data_path.split('"')[1]
                    grips.setdefault(bn, [1.0, 0.0, 0.0, 0.0])[fc.array_index] = fc.keyframe_points[0].co[1]
    base = bpy.data.actions[a.base]
    b0, b1 = (int(x) for x in base.frame_range)

    for name, (_, keys) in TWOHAND.items():
        n = int(round(keys[-1][0] * 60)) + 1
        poses = []
        for f in range(n):
            rig.animation_data.action = base
            for b in pb:
                b.matrix_basis = Matrix.Identity(4)
            sc.frame_set(b0 + f % (b1 - b0))
            vl.update()
            p, s, e, yaw = (Vector(x) if isinstance(x, tuple) else x for x in sample_twohand(keys, f / 60))
            for bone, share in (("Spine", 0.35), ("Chest", 0.35), ("UpperChest", 0.30)):
                turn_about(pb, bone, math.radians(yaw) * share)
            turn_about(pb, "Head", -math.radians(yaw) * 0.6)  # eyes stay on the target
            chest, fwd, right = chest_frame(pb)
            fwd = (fwd + FWD).normalized()
            right = fwd.cross(UP)
            to_w = Matrix((fwd, right, UP)).transposed()
            p_l = chest + to_w @ p  # lower (butt) hand
            s_dir = (to_w @ s).normalized()
            edge = to_w @ e
            edge = (edge - s_dir * edge.dot(s_dir)).normalized()
            palm_r = s_dir.cross(edge).normalized()
            p_r = p_l + s_dir * SPACING  # upper hand, toward the head
            sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
            place_hand(pb, "Right", rest, s_dir, palm_r, knuckles_for("Right", s_dir, palm_r, p_r, R),
                       sr + right * 0.35 - UP * 0.35 - fwd * 0.10)
            place_hand(pb, "Left", rest, s_dir, -palm_r, knuckles_for("Left", s_dir, -palm_r, p_l, R),
                       sl - right * 0.35 - UP * 0.40 - fwd * 0.10)
            for bn, q in grips.items():
                pb[bn].rotation_quaternion = Quaternion(q)
            vl.update()
            poses.append({b.name: b.matrix_basis.copy() for b in pb})
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        rig.animation_data.action = act
        prev = {}
        for i, pose in enumerate(poses):
            for b in pb:
                b.matrix_basis = pose[b.name]
                q = b.rotation_quaternion
                if b.name in prev and q.dot(prev[b.name]) < 0:
                    b.rotation_quaternion = -q
                prev[b.name] = b.rotation_quaternion.copy()
                b.keyframe_insert("rotation_quaternion", frame=i, group=b.name)
                if b.name == "Hips":
                    b.keyframe_insert("location", frame=i, group=b.name)
        print(f"  {name}: {n} frames")
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
