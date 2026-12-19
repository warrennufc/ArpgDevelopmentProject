"""Hand-keyed Mage Blink on top of the captured spell idle: gather and vanish, then appear and rise.

    python tools/animation/key_blink.py --blend hero.blend --out hero_blink.blend [--base spell_idle]

The libraries have nothing like a teleport, so this keys one. Two clips, split where the
body disappears so Gameplay can move the hero and VFX can cover the gap:
- "blink_out" (10 frames at 60 fps, 0.17 s): a quick dip and gather (hips drop, chest
  folds forward, hands pull in to the chest and close), then a small upward pop on the
  last frames. Hide the mesh at the end.
- "blink_in" (24 frames, 0.4 s): appears low with the arms flung out and the hands open,
  then rises back into the spell idle with a slight stretch past it.
The first frame of blink_out already moves (no wind-up before the input shows).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from key_bow import UP, ramp, turn_about, two_bone  # noqa: E402

AIM = Vector((0, -1, 0))
SIDE_AXIS = Vector((1, 0, 0))  # positive turn about +X leans the chest forward (-Y)


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--base", default="spell_idle")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc = bpy.context.scene
    vl = bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    base = bpy.data.actions[a.base]
    b0, b1 = (int(x) for x in base.frame_range)

    def base_pose(f):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(b0 + f % (b1 - b0))
        vl.update()

    def drop_hips(dz):
        h = pb["Hips"]
        m = h.matrix.copy()
        m.translation.z -= dz
        h.matrix = m
        vl.update()

    def fingers(prox, mid, dist, w):
        for side in ("Left", "Right"):
            for f in ("Index", "Middle", "Ring", "Little"):
                for seg, ang in zip(("Proximal", "Intermediate", "Distal"), (prox, mid, dist)):
                    b = pb[side + f + seg]
                    b.rotation_quaternion = b.rotation_quaternion.slerp(Quaternion((1, 0, 0), math.radians(ang)), w)
        vl.update()

    def plant_feet(feet):  # keep each foot where the captured idle put it
        for side, m in feet.items():
            knee = pb[side + "LowerLeg"].head
            two_bone(pb, side, m.translation, knee + AIM * 0.5, ("UpperLeg", "LowerLeg", "Foot"))
            pb[side + "Foot"].matrix = m
            vl.update()

    def shape(crouch, lean, gather, fling, pop, open_hands, fist):
        feet = {s: pb[s + "Foot"].matrix.copy() for s in ("Left", "Right")}
        drop_hips(0.16 * crouch - 0.03 * pop)
        plant_feet(feet)
        for name, share in (("Spine", 0.4), ("Chest", 0.35), ("UpperChest", 0.25)):
            turn_about(pb, name, math.radians(22) * lean * share, SIDE_AXIS)
        turn_about(pb, "Head", -math.radians(8) * lean, SIDE_AXIS)
        chest = pb["UpperChest"].head.copy()
        for side, sx in (("Left", 1), ("Right", -1)):
            s = pb[side + "UpperArm"].head.copy()
            cur = pb[side + "Hand"].head.copy()
            tuck = chest + AIM * 0.18 + Vector((0.07 * sx, 0, -0.10))
            flung = s + Vector((0.42 * sx, 0, 0)) + AIM * 0.10 - UP * 0.28
            w = cur.lerp(tuck, gather).lerp(flung, fling)
            two_bone(pb, side, w, s + Vector((0.35 * sx, 0, 0)) - AIM * 0.25 - UP * 0.3)
        fingers(40, 70, 45, fist)
        fingers(-8, 0, 0, open_hands)

    def bake(name, n, curve):
        poses = []
        for f in range(n):
            base_pose(f)
            shape(**curve(f))
            poses.append({b.name: b.matrix_basis.copy() for b in pb})
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        rig.animation_data.action = act
        prev = {}
        for i, p in enumerate(poses):
            for b in pb:
                b.matrix_basis = p[b.name]
                q = b.rotation_quaternion
                if b.name in prev and q.dot(prev[b.name]) < 0:
                    b.rotation_quaternion = -q
                prev[b.name] = b.rotation_quaternion.copy()
                b.keyframe_insert("rotation_quaternion", frame=i, group=b.name)
                if b.name == "Hips":
                    b.keyframe_insert("location", frame=i, group=b.name)
        print(f"  {name}: {n} frames")

    def out_curve(f):
        dip = ramp(f, -1, 6)
        pop = ramp(f, 6, 9)
        return dict(crouch=dip * (1 - 0.6 * pop), lean=dip * (1 - 0.5 * pop), gather=dip * 0.85,
                    fling=0.0, pop=pop, open_hands=0.0, fist=dip * 0.8)

    def in_curve(f):
        rise = ramp(f, 2, 20)
        over = ramp(f, 10, 16) * (1 - ramp(f, 16, 24))  # stretch a little past standing
        return dict(crouch=1.0 - rise - 0.3 * over, lean=0.7 * (1 - rise), gather=0.0,
                    fling=0.9 * (1 - ramp(f, 4, 22)), pop=0.0, open_hands=1 - ramp(f, 8, 22), fist=0.0)

    bake("blink_out", 10, out_curve)
    bake("blink_in", 24, in_curve)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
