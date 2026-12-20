"""Keyed two-handed long-axe strikes from the guard, on top of the captured combat idle.

    python tools/animation/key_twohand.py --blend warrior_carry.blend --weapon MainHand_Sparth \
        --out warrior_2h_attacks.blend

Run after `carry.py --mode polearm` (which re-seats the weapon and writes the two-hand
grip). Each strike is a few key poses of the haft in the chest's frame: rear-hand
position, haft direction toward the head, edge direction and trunk turn. Between keys the
rear hand follows a smooth curve, the haft and edge turn smoothly, and both hands are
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

R = 0.019  # haft radius
SPACING = 0.38
GUARD = dict(p=(0.20, 0.17, -0.42), s=(0.55, -0.52, 0.65), e=(1, 0, 0), yaw=0)

# key poses: time (s), rear hand (fwd, right, up) from the chest, haft dir, edge dir, trunk yaw (deg, + = left)
STRIKES = {
    "twohand_cut": [
        (0.00, GUARD),
        (0.40, dict(p=(-0.02, 0.22, 0.02), s=(-0.30, 0.40, 0.86), e=(0.6, 0, 0.4), yaw=-30)),
        (0.55, dict(p=(0.32, -0.02, -0.38), s=(0.78, -0.40, -0.48), e=(0.1, -0.4, -0.9), yaw=30)),
        (0.70, dict(p=(0.16, -0.24, -0.50), s=(0.35, -0.82, -0.45), e=(0, -0.5, -0.8), yaw=42)),
        (1.10, GUARD),
    ],
    "twohand_rising": [
        (0.00, GUARD),
        (0.35, dict(p=(0.10, -0.20, -0.52), s=(0.30, -0.70, -0.65), e=(0.3, 0, -0.9), yaw=35)),
        (0.50, dict(p=(0.30, 0.05, -0.20), s=(0.70, 0.55, 0.45), e=(0.2, 0.3, 0.9), yaw=-20)),
        (0.65, dict(p=(0.15, 0.25, 0.00), s=(0.20, 0.70, 0.70), e=(0, 0.3, 0.9), yaw=-35)),
        (1.00, GUARD),
    ],
    "twohand_jab": [
        (0.00, GUARD),
        (0.20, dict(p=(0.05, 0.22, -0.30), s=(0.62, -0.45, 0.65), e=(1, 0, 0), yaw=-15)),
        (0.32, dict(p=(0.50, 0.08, -0.22), s=(0.30, -0.35, 0.89), e=(1, 0, 0), yaw=15)),
        (0.70, GUARD),
    ],
}


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--base", default="sword_idle")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def ease(t):
    return t * t * (3 - 2 * t)


def sample(keys, t):
    """Pose at time t: rear hand on a Catmull-Rom curve, directions and yaw eased."""
    for i in range(len(keys) - 1):
        t0, k0 = keys[i]
        t1, k1 = keys[i + 1]
        if t <= t1 or i == len(keys) - 2:
            u = min(1.0, max(0.0, (t - t0) / (t1 - t0)))
            pm = Vector(keys[max(i - 1, 0)][1]["p"])
            p0, p1 = Vector(k0["p"]), Vector(k1["p"])
            pn = Vector(keys[min(i + 2, len(keys) - 1)][1]["p"])
            m0, m1 = (p1 - pm) * 0.5, (pn - p0) * 0.5
            h = (2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u, -2 * u**3 + 3 * u**2, u**3 - u**2)
            p = p0 * h[0] + m0 * h[1] + p1 * h[2] + m1 * h[3]
            w = ease(u)
            s = Vector(k0["s"]).normalized().slerp(Vector(k1["s"]).normalized(), w)
            e = Vector(k0["e"]).normalized().lerp(Vector(k1["e"]).normalized(), w)
            yaw = k0["yaw"] + (k1["yaw"] - k0["yaw"]) * w
            return p, s, e, yaw
    return Vector(keys[-1][1]["p"]), Vector(keys[-1][1]["s"]), Vector(keys[-1][1]["e"]), keys[-1][1]["yaw"]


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

    for name, keys in STRIKES.items():
        n = int(round(keys[-1][0] * 60)) + 1
        poses = []
        for f in range(n):
            rig.animation_data.action = base
            for b in pb:
                b.matrix_basis = Matrix.Identity(4)
            sc.frame_set(b0 + f % (b1 - b0))
            vl.update()
            p, s, e, yaw = sample(keys, f / 60)
            for bone, share in (("Spine", 0.35), ("Chest", 0.35), ("UpperChest", 0.30)):
                turn_about(pb, bone, math.radians(yaw) * share)
            turn_about(pb, "Head", -math.radians(yaw) * 0.6)  # eyes stay on the target
            chest, fwd, right = chest_frame(pb)
            fwd = (fwd + FWD).normalized()
            right = fwd.cross(UP)
            to_w = Matrix((fwd, right, UP)).transposed()
            p_r = chest + to_w @ p
            s_dir = (to_w @ s).normalized()
            edge = to_w @ e
            edge = (edge - s_dir * edge.dot(s_dir)).normalized()
            palm_r = s_dir.cross(edge).normalized()
            p_l = p_r + s_dir * SPACING
            sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
            place_hand(pb, "Right", rest, s_dir, palm_r, knuckles_for("Right", s_dir, palm_r, p_r, R),
                       sr + right * 0.3 - UP * 0.3 - fwd * 0.25)
            place_hand(pb, "Left", rest, s_dir, -palm_r, knuckles_for("Left", s_dir, -palm_r, p_l, R),
                       sl - right * 0.35 - UP * 0.35)
            for bn, q in grips.items():
                pb[bn].rotation_quaternion = Quaternion(q)
            vl.update()
            poses.append({b.name: b.matrix_basis.copy() for b in pb})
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
