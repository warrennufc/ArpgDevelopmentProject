"""Keyed paired-dagger strikes from the knife guard, on top of the captured combat idle.

    python tools/animation/key_daggers.py --blend hero_daggers.blend --out hero_dagger_attacks.blend

Run after `carry.py --mode daggers`, which seats both blades in the angled hammer grip
and writes their finger grips. The open libraries have only boxing punches and a throw,
whose hands point the blades at the sky, so the knife work is keyed (see
docs/animation/weapon-handling.md, "Skeans"): each strike is a few key poses per hand
in the chest's frame (handle position, blade direction, palm direction) plus a trunk
turn; the tables and interpolation are in keyed_motion.py (no Blender, tested), which
keeps the blade's speed through the contact key (no built-in hit-stop). Between keys the hands follow smooth curves and the trunk turn drives the
blow from the hips: the lead (off) hand's thrust turns the off shoulder in, the main
hand's blows turn the main shoulder in.

Clips (60 fps):
- "skean_jab": lead-hand thrust straight at the target and back (0.55 s).
- "skean_slash": main-hand forehand slash, high right to low left, palm down (0.8 s).
- "skean_thrust": main-hand thrust from the hip under the guard (0.7 s).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
from carry import (FWD, Push, chest_frame, dagger_hold, dagger_plan, hide_meshes, reach_clavicle,  # noqa: E402
                   rest_hands, rest_wrists, shaft_profile, shaft_spheres, use_body)
from key_bow import UP, turn_about  # noqa: E402
from key_twohand import far_vertex, measured_contact, step_and_lean  # noqa: E402
from keyed_motion import DAGGERS, dagger_contact, sample_daggers_full  # noqa: E402

R = 0.013


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapons", default="MainHand_Skean,OffHand_Skean")
    p.add_argument("--base", default="sword_idle")
    p.add_argument("--tilt", type=float, default=35.0)
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc, vl = bpy.context.scene, bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    rest = rest_hands(rig)
    rest_wrists(rig)
    grips = {}
    for w in a.weapons.split(","):
        for layer in bpy.data.actions["grip_" + w].layers:
            for st in layer.strips:
                for bag in st.channelbags:
                    for fc in bag.fcurves:
                        bn = fc.data_path.split('"')[1]
                        grips.setdefault(bn, [1.0, 0.0, 0.0, 0.0])[fc.array_index] = fc.keyframe_points[0].co[1]
    base = bpy.data.actions[a.base]
    b0, b1 = (int(x) for x in base.frame_range)
    use_body(rig)
    wnames = a.weapons.split(",")
    prof = {side: shaft_profile(bpy.data.objects[w], rest[side][1], cap=0.02, step=0.03)
            for side, w in (("Right", wnames[0]), ("Left", wnames[1]))}

    for name, strike in DAGGERS.items():
        keys = strike["keys"]
        n = int(round(keys[-1][0] * 60)) + 1
        step_max = max(k[4] for k in keys)
        hidden = hide_meshes(True)
        plans = {"Left": dagger_plan("Left", a.tilt), "Right": dagger_plan("Right", a.tilt)}
        pushes = {"Left": Push(), "Right": Push()}
        for planning in (True, False):
            poses = []
            for f in range(n):
                rig.animation_data.action = base
                for b in pb:
                    b.matrix_basis = Matrix.Identity(4)
                sc.frame_set(b0 + f % (b1 - b0))
                vl.update()
                hands, yaw, step, lean = sample_daggers_full(keys, f / 60)
                step_and_lean(pb, step, step_max, lean)
                for bone, share in (("Spine", 0.35), ("Chest", 0.35), ("UpperChest", 0.30)):
                    turn_about(pb, bone, math.radians(yaw) * share)
                turn_about(pb, "Head", -math.radians(yaw) * 0.6)
                chest, fwd, right = chest_frame(pb)
                fwd = (fwd + FWD).normalized()
                right = fwd.cross(UP)
                to_w = Matrix((fwd, right, UP)).transposed()
                reach_clavicle(pb, "Left", chest + to_w @ Vector(hands[0][0]))
                reach_clavicle(pb, "Right", chest + to_w @ Vector(hands[1][0]))
                sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
                for side, (p, tip, palm), pole in (("Left", hands[0], sl - right * 0.25 - UP * 0.40),
                                                   ("Right", hands[1], sr + right * 0.25 - UP * 0.40 - fwd * 0.10)):
                    hp, axis = chest + to_w @ Vector(p), (to_w @ Vector(tip)).normalized()
                    hp = hp + pushes[side].shift(pb, lambda v, hp=hp, axis=axis, side=side: shaft_spheres(
                        np.array(hp) + v, np.array(axis), *prof[side], fists=(np.array(hp) + v,)))
                    dagger_hold(plans[side], pb, rest, side, hp, axis, to_w @ Vector(palm), pole, R)
                for bn, q in grips.items():
                    pb[bn].rotation_quaternion = Quaternion(q)
                vl.update()
                poses.append({b.name: b.matrix_basis.copy() for b in pb})
            if planning:
                print(f"  {name}: worst wrist cost", {k: round(v.solve()) for k, v in plans.items()},
                      "pushed off the body (cm)", {k: round(v.solve() * 100, 1) for k, v in pushes.items()})
        hide_meshes(False, hidden)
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
        planned = int(round(dagger_contact(name) * 60))
        w = bpy.data.objects[a.weapons.split(",")[1 - strike["hand"]]]
        got = measured_contact(rig, act, w, far_vertex(rig, w), strike["kind"], planned)
        mk = act.pose_markers.new("contact")
        mk.frame = got if got is not None else planned
        print(f"  {name}: {n} frames, contact frame {mk.frame} (planned {planned})")
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
