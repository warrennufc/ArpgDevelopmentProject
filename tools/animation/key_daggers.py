"""Keyed paired-dagger strikes from the knife guard, on top of the captured combat idle.

    python tools/animation/key_daggers.py --blend hero_daggers.blend --out hero_dagger_attacks.blend

Run after `carry.py --mode daggers`, which seats both blades in the angled hammer grip
and writes their finger grips. The open libraries have only boxing punches and a throw,
whose hands point the blades at the sky, so the knife work is keyed (see
docs/animation/weapon-handling.md, "Skeans"): each strike is a few key poses per hand
in the chest's frame (handle position, blade direction, optional palm direction) plus a
trunk turn. Between keys the hands follow smooth curves and the trunk turn drives the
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
from carry import FWD, chest_frame, hold_dagger, rest_hands  # noqa: E402
from key_bow import UP, turn_about  # noqa: E402
from key_twohand import ease  # noqa: E402

R = 0.013
# guard: (fwd, right, up) from the chest; same as carry.py --mode daggers
GUARD_L = dict(p=(0.36, -0.06, 0.02), t=(0.85, 0.1, 0.45))
GUARD_R = dict(p=(0.24, 0.15, -0.08), t=(0.85, -0.1, 0.40))

STRIKES = {
    "skean_jab": [
        (0.00, GUARD_L, GUARD_R, 0),
        (0.10, dict(p=(0.28, -0.04, 0.00), t=(0.9, 0.05, 0.3)), GUARD_R, 8),
        (0.22, dict(p=(0.66, 0.02, 0.02), t=(1, 0.05, 0.05)), dict(p=(0.20, 0.16, -0.06), t=(0.85, -0.1, 0.4)), -24),
        (0.30, dict(p=(0.62, 0.02, 0.00), t=(1, 0.05, 0.05)), dict(p=(0.20, 0.16, -0.06), t=(0.85, -0.1, 0.4)), -22),
        (0.55, GUARD_L, GUARD_R, 0),
    ],
    "skean_slash": [
        (0.00, GUARD_L, GUARD_R, 0),
        (0.22, dict(p=(0.30, -0.10, 0.00), t=(0.85, 0.15, 0.4)),
         dict(p=(0.02, 0.26, 0.16), t=(0.1, 0.3, 0.95), n=(0, 1, 0)), -28),
        (0.34, dict(p=(0.26, -0.16, -0.04), t=(0.8, 0.2, 0.4)),
         dict(p=(0.50, 0.02, -0.02), t=(0.6, -0.8, 0.0), n=(0, 0, -1)), 18),
        (0.44, dict(p=(0.26, -0.16, -0.04), t=(0.8, 0.2, 0.4)),
         dict(p=(0.32, -0.26, -0.18), t=(0.2, -0.9, -0.3), n=(0, 0, -1)), 32),
        (0.80, GUARD_L, GUARD_R, 0),
    ],
    "skean_thrust": [
        (0.00, GUARD_L, GUARD_R, 0),
        (0.20, dict(p=(0.32, -0.10, 0.06), t=(0.85, 0.15, 0.45)), dict(p=(0.06, 0.20, -0.26), t=(0.9, -0.05, 0.3)), -15),
        (0.32, dict(p=(0.26, -0.16, 0.08), t=(0.8, 0.2, 0.5)), dict(p=(0.62, 0.02, -0.12), t=(1, 0, 0.15)), 26),
        (0.40, dict(p=(0.26, -0.16, 0.08), t=(0.8, 0.2, 0.5)), dict(p=(0.58, 0.02, -0.12), t=(1, 0, 0.15)), 24),
        (0.70, GUARD_L, GUARD_R, 0),
    ],
}


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapons", default="MainHand_Skean,OffHand_Skean")
    p.add_argument("--base", default="sword_idle")
    p.add_argument("--tilt", type=float, default=35.0)
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def curve(keys, i, u, field, idx):
    """Catmull-Rom through key positions of one hand."""
    def at(j):
        return Vector(keys[min(max(j, 0), len(keys) - 1)][idx][field])
    pm, p0, p1, pn = at(i - 1), at(i), at(i + 1), at(i + 2)
    m0, m1 = (p1 - pm) * 0.5, (pn - p0) * 0.5
    h = (2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u, -2 * u**3 + 3 * u**2, u**3 - u**2)
    return p0 * h[0] + m0 * h[1] + p1 * h[2] + m1 * h[3]


def sample(keys, t):
    for i in range(len(keys) - 1):
        if t <= keys[i + 1][0] or i == len(keys) - 2:
            u = min(1.0, max(0.0, (t - keys[i][0]) / (keys[i + 1][0] - keys[i][0])))
            w = ease(u)
            out = []
            for idx in (1, 2):
                k0, k1 = keys[i][idx], keys[i + 1][idx]
                tip = Vector(k0["t"]).normalized().slerp(Vector(k1["t"]).normalized(), w)
                n0, n1 = k0.get("n"), k1.get("n")
                if n0 or n1:
                    a, b = Vector(n0 or n1).normalized(), Vector(n1 or n0).normalized()
                    if not n0:
                        a = None
                    if not n1:
                        b = None
                    n = (a, b, w)
                else:
                    n = None
                out.append((curve(keys, i, u, "p", idx), tip, n))
            yaw = keys[i][3] + (keys[i + 1][3] - keys[i][3]) * w
            return out, yaw
    raise ValueError("empty keys")


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc, vl = bpy.context.scene, bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    rest = rest_hands(rig)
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

    for name, keys in STRIKES.items():
        n = int(round(keys[-1][0] * 60)) + 1
        poses = []
        for f in range(n):
            rig.animation_data.action = base
            for b in pb:
                b.matrix_basis = Matrix.Identity(4)
            sc.frame_set(b0 + f % (b1 - b0))
            vl.update()
            hands, yaw = sample(keys, f / 60)
            for bone, share in (("Spine", 0.35), ("Chest", 0.35), ("UpperChest", 0.30)):
                turn_about(pb, bone, math.radians(yaw) * share)
            turn_about(pb, "Head", -math.radians(yaw) * 0.6)
            chest, fwd, right = chest_frame(pb)
            fwd = (fwd + FWD).normalized()
            right = fwd.cross(UP)
            to_w = Matrix((fwd, right, UP)).transposed()
            sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
            for side, (p, tip, nb), pole in (("Left", hands[0], sl - right * 0.25 - UP * 0.40),
                                             ("Right", hands[1], sr + right * 0.25 - UP * 0.40 - fwd * 0.10)):
                inward = -right if side == "Right" else right
                palm = None
                if nb:
                    na, nbb, w = nb
                    na = to_w @ na if na else inward
                    nbb = to_w @ nbb if nbb else inward
                    palm = na.slerp(nbb, w) if na.dot(nbb) > -0.99 else (na.lerp(nbb, w)).normalized()
                hold_dagger(pb, rest, side, right, chest + to_w @ p, to_w @ tip, pole, R, a.tilt, palm)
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
