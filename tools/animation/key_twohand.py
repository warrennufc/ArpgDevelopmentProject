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
import numpy as np  # noqa: E402
from carry import (FWD, GRIP_DIAG, HandPlan, Push, chest_frame, hide_meshes, reach_clavicle,  # noqa: E402
                   rest_hands, rest_wrists, shaft_profile, shaft_spheres, use_body)
from key_bow import UP, set_world, turn_about  # noqa: E402
from key_bow import two_bone  # noqa: E402
from keyed_motion import TWOHAND, contact_time, sample_twohand_full  # noqa: E402

R = 0.019  # haft radius


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--base", default="sword_idle")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def step_and_lean(pb, step, step_max, lean):
    """Step into the blow and lean: the rear (right) foot stays planted, the lead (left)
    foot steps 1.6x as far with a small lift, the hips carry the body forward `step` m,
    and the trunk bends forward `lean` degrees with the head keeping the eyes up."""
    feet = {sd: pb[sd + "Foot"].matrix.copy() for sd in ("Left", "Right")}
    hips = pb["Hips"].matrix.copy()
    hips.translation += FWD * step
    set_world(pb, "Hips", hips)
    w = min(1.0, max(0.0, step / (step_max or 1.0)))
    for sd, k in (("Right", 0.0), ("Left", 1.6)):
        m = feet[sd].copy()
        m.translation += FWD * (step * k) + UP * (0.07 * 4 * w * (1 - w) if k else 0.0)
        two_bone(pb, sd, m.translation, m.translation + FWD * 0.6 + UP * 0.4, bones=("UpperLeg", "LowerLeg", "Foot"))
        set_world(pb, sd + "Foot", m)
    axis = UP.cross(FWD)  # + leans forward
    for bone, share in (("Spine", 0.4), ("Chest", 0.35), ("UpperChest", 0.25)):
        turn_about(pb, bone, math.radians(lean) * share, axis)
    turn_about(pb, "Head", -math.radians(lean) * 0.5, axis)


def far_vertex(rig, weapon):
    """Index of the weapon vertex farthest from its hand at rest: the point that hits."""
    pb, vl = rig.pose.bones, bpy.context.view_layer
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    hand = pb[weapon.parent_bone].head
    vs = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    return max(range(len(vs)), key=lambda i: (vs[i] - hand).length)


def measured_contact(rig, act, weapon, vert, kind, planned=None):
    """Contact frame read off the baked clip itself (spec 0004 section 5a rule 1), relative
    to where the root stood on the first frame: sweep = the point crosses the aim line,
    chop = the point comes down to 0.3 m, thrust = 85% of its full forward reach."""
    sc, vl = bpy.context.scene, bpy.context.view_layer
    rig.animation_data.action = act
    f0, f1 = (int(x) for x in act.frame_range)
    pts = []
    root = None
    for f in range(f0, f1 + 1):
        sc.frame_set(f)
        vl.update()
        tip = weapon.matrix_world @ weapon.data.vertices[vert].co
        if root is None:
            root = rig.pose.bones["Hips"].head.copy()
        d = tip - root
        pts.append((f, d.dot(FWD), d.dot(FWD.cross(UP)), tip.z))
    if kind == "sweep":  # the crossing nearest the planned contact
        cands = [b[0] for a, b in zip(pts, pts[1:])
                 if b[0] - f0 > 3 and a[1] > 0 and b[1] > 0 and (a[2] > 0) != (b[2] > 0) and b[3] < 2.0]
        if cands:
            return min(cands, key=lambda f: abs(f - (planned if planned is not None else f)))
    elif kind == "chop":
        for p in pts:
            if p[0] - f0 > 3 and p[1] > 0 and p[3] <= 0.3:
                return p[0]
    else:
        far = max(p[1] for p in pts)
        return next(p[0] for p in pts if p[1] >= 0.85 * far)
    return None


ROLL_WEIGHT = float(os.environ.get("ROLL_WEIGHT", "0.5"))  # cost per deg^2 of edge turn
SOFT_REACH = float(os.environ.get("SOFT_REACH", "0.50"))  # shoulder to fist centre, m


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc, vl = bpy.context.scene, bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    rest = rest_hands(rig)
    rest_wrists(rig)
    grips = {}
    for layer in bpy.data.actions["grip_" + a.weapon + "_2h"].layers:
        for st in layer.strips:
            for bag in st.channelbags:
                for fc in bag.fcurves:
                    bn = fc.data_path.split('"')[1]
                    grips.setdefault(bn, [1.0, 0.0, 0.0, 0.0])[fc.array_index] = fc.keyframe_points[0].co[1]
    base = bpy.data.actions[a.base]
    b0, b1 = (int(x) for x in base.frame_range)
    weapon = bpy.data.objects[a.weapon]
    vert = far_vertex(rig, weapon)
    use_body(rig)
    haft_t, haft_r = shaft_profile(weapon, rest["Right"][1])

    only = os.environ.get("CLIPS")
    for name, strike in TWOHAND.items():
        if only and name not in only.split(","):
            continue
        keys = strike["keys"]
        n = int(round(keys[-1][0] * 60)) + 1
        step_max = max(k[1].get("step", 0.0) for k in keys) or 1.0
        hidden = hide_meshes(True)
        # The upper hand's roll sets the blade, so it may only give a little; the butt hand
        # slides round the haft freely and takes whatever roll keeps its wrist human.
        plans = (HandPlan(roll_span=120, roll_weight=ROLL_WEIGHT, diag=GRIP_DIAG), HandPlan(diag=GRIP_DIAG))
        push = Push()
        for planning in (True, False):
            poses = []
            for f in range(n):
                rig.animation_data.action = base
                for b in pb:
                    b.matrix_basis = Matrix.Identity(4)
                sc.frame_set(b0 + f % (b1 - b0))
                vl.update()
                p, s, e, yaw, step, sp, lean = sample_twohand_full(keys, f / 60)
                p, s, e = Vector(p), Vector(s), Vector(e)
                step_and_lean(pb, step, step_max, lean)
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
                p_r = p_l + s_dir * sp  # upper hand, toward the head
                reach_clavicle(pb, "Right", p_r)
                reach_clavicle(pb, "Left", p_l)
                sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
                # The motion model's shoulders are an estimate; on the rig, slide the weapon
                # (both hands together, haft direction kept) back until each fist is inside a
                # soft-elbow reach, so neither arm locks straight and breaks its wrist.
                for _ in range(3):
                    for sh, pt in ((sr, p_r), (sl, p_l)):
                        d = pt - sh
                        if d.length > SOFT_REACH:
                            back = d * (1 - SOFT_REACH / d.length)
                            p_l, p_r = p_l - back, p_r - back
                # ...and off the body: the haft and both fists clear the chest, chin and thighs
                pv = push.shift(pb, lambda v: shaft_spheres(
                    np.array(p_r) + v, np.array(s_dir), haft_t, haft_r,
                    fists=(np.array(p_l) + v, np.array(p_r) + v)))
                p_l, p_r = p_l + pv, p_r + pv
                plans[0].hold(pb, "Right", rest, s_dir, palm_r, p_r, R,
                              sr + right * 0.35 - UP * 0.35 - fwd * 0.10)
                plans[1].hold(pb, "Left", rest, s_dir, -palm_r, p_l, R,
                              sl - right * 0.35 - UP * 0.40 - fwd * 0.10)
                for bn, q in grips.items():
                    pb[bn].rotation_quaternion = Quaternion(q)
                vl.update()
                poses.append({b.name: b.matrix_basis.copy() for b in pb})
            if planning:
                worst = [round(pl.solve()) for pl in plans]
                print(f"  {name}: worst wrist cost right {worst[0]}, left {worst[1]};"
                      f" pushed off the body by up to {push.solve() * 100:.1f} cm")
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
        planned = int(round(contact_time(name) * 60))
        kind = {"butt": "thrust"}.get(strike["kind"], strike["kind"])
        got = measured_contact(rig, act, weapon, vert, kind, planned) if kind != "thrust" else planned
        mk = act.pose_markers.new("contact")
        mk.frame = got if got is not None else planned
        print(f"  {name}: {n} frames, contact frame {mk.frame} (planned {planned})")
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
