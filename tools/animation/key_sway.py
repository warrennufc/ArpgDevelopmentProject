"""A relaxed front-to-back standing sway layered on the captured idle, feet planted.

    python tools/animation/key_sway.py --blend hero.blend --out hero_sway.blend [--base idle]
        [--name idle_sway] [--seconds 10] [--sway 0.035] [--clips hero.clips.json]

M (20 Dec): an idle hero should drift gently back and front, as people do when they stand.
Quiet standing balances like an inverted pendulum about the ankles: the whole body tips
forward and back together by about a degree, slowly and never quite the same way twice.
So for every frame of the base idle (looped to fill `--seconds`):
- the body above the ankles turns about the midpoint of the two ankles, so the hips travel
  by motion_metrics.idle_sway(t) metres along the facing (-Y);
- both legs are solved back onto the captured foot transforms (2-bone IK), so the feet do
  not move;
- the knees give a little as the weight comes forward, and the pelvis settles rather than
  lift a foot when the back leg runs out of reach;
- the chest adds its own lean about half a second after the pelvis (the hips lead, the
  shoulders follow), the hanging arms trail the trunk, and the head turns back so the gaze
  stays level.
The loop length is a whole number of base loops, so the result loops seamlessly.
The new loop's foot-plant numbers (motion_metrics.loop_contacts, the same check retarget.py
runs) go on the action as extras and, with --clips, into retarget.py's clips.json.
"""
import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import motion_metrics as mm  # noqa: E402
from key_bow import turn_about, two_bone  # noqa: E402

AIM = Vector((0, -1, 0))  # the hero faces -Y
SIDE_AXIS = Vector((1, 0, 0))  # positive turn about +X tips the body forward (-Y)
CHEST_LAG = 0.45  # s the chest trails the pelvis, so the hips visibly lead
CHEST_SHARE = 0.6  # extra lean the chest adds on top of the pelvis, late
ARM_LAG = 0.5  # s the hanging arms trail the trunk
ARM_SHARE = 0.6  # hanging arms stay nearer vertical than the trunk
HEAD_SHARE = 0.7  # the head gives back most of the lean to keep the eyes level
KNEE_SOFT = 0.15  # m of pelvis drop per m of forward sway: the knees give a little as weight comes forward
REACH = 0.995  # two_bone's reach clamp


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--base", default="idle")
    p.add_argument("--name", default="idle_sway")
    p.add_argument("--seconds", type=float, default=10.0)
    p.add_argument("--sway", type=float, default=0.035, help="largest hip travel either way, metres")
    p.add_argument("--clips", help="retarget.py's <name>.clips.json to add this loop's metadata to")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def _overreach(pb, side, target, slack=REACH):
    """How far (m) the hips must drop for this leg to reach `target` before two_bone's clamp."""
    up, lo, ft = pb[side + "UpperLeg"], pb[side + "LowerLeg"], pb[side + "Foot"]
    limit = slack * ((lo.head - up.head).length + (ft.head - lo.head).length)
    d = up.head - target
    if d.length <= limit:
        return 0.0
    # drop dz along -Z so that |d - (0, 0, dz)| == limit
    horiz = d.x * d.x + d.y * d.y
    return d.z - math.sqrt(max(limit * limit - horiz, 0.0))


def contacts(rig, act, n, fps):
    """Plays the baked loop back and measures its feet, as retarget.py does for captured loops."""
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    rig.animation_data.action = act
    feet = {"LeftToes": [], "RightToes": []}
    for f in range(n + 1):
        sc.frame_set(f)
        vl.update()
        for name, track in feet.items():
            track.append(tuple(pb[name].head))
    floor = min(rig.data.bones[name].head_local.z for name in feet)
    speed, meta = mm.loop_contacts(feet["LeftToes"], feet["RightToes"], fps, floor=floor)
    meta = {"frames": n + 1, "fps": round(fps), "loop": True,
            "native_speed": None if speed is None else round(speed, 3), **meta}
    if speed is not None:
        act["native_speed"] = meta["native_speed"]
    act["plant_consistent"] = meta["plant_consistent"]
    return meta


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc = bpy.context.scene
    vl = bpy.context.view_layer
    fps = sc.render.fps / sc.render.fps_base
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    base = bpy.data.actions[a.base]
    b0, b1 = (int(x) for x in base.frame_range)
    loops = max(1, round(a.seconds * fps / (b1 - b0)))
    n = loops * (b1 - b0)
    period = n / fps

    def base_pose(f):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(b0 + f % (b1 - b0))
        vl.update()

    def lean(t, height):
        return math.atan2(mm.idle_sway(t, period, a.sway), height)

    def shape(t):
        feet = {s: pb[s + "Foot"].matrix.copy() for s in ("Left", "Right")}
        # the captured knee bend direction, so the IK keeps each knee where the idle pointed it
        bend = {}
        for s in feet:
            mid = (pb[s + "UpperLeg"].head + pb[s + "Foot"].head) / 2
            d = pb[s + "LowerLeg"].head - mid
            bend[s] = d.normalized() if d.length > 1e-4 else AIM
        pivot = (pb["LeftFoot"].head + pb["RightFoot"].head) / 2
        height = pb["Hips"].head.z - pivot.z
        th = lean(t, height)
        hips = pb["Hips"]
        hips.matrix = (Matrix.Translation(pivot) @ Matrix.Rotation(th, 4, SIDE_AXIS)
                       @ Matrix.Translation(-pivot) @ hips.matrix)
        vl.update()
        soft = KNEE_SOFT * max(0.0, mm.idle_sway(t, period, a.sway))
        drop = max([soft] + [_overreach(pb, side, m.translation) for side, m in feet.items()])
        if drop > 0:  # knees give as weight comes forward; a straight back leg never lifts its foot
            m = hips.matrix.copy()
            m.translation.z -= drop
            hips.matrix = m
            vl.update()
        for side, m in feet.items():  # put each foot back where the captured idle had it
            knee = pb[side + "LowerLeg"].head
            two_bone(pb, side, m.translation, knee + bend[side] * 0.5, ("UpperLeg", "LowerLeg", "Foot"))
            pb[side + "Foot"].matrix = m
            vl.update()
        chest = CHEST_SHARE * lean(t - CHEST_LAG, height)
        turn_about(pb, "Chest", chest, SIDE_AXIS)
        arm = ARM_SHARE * (lean(t - ARM_LAG, height) * (1 + CHEST_SHARE))
        for side in ("Left", "Right"):
            turn_about(pb, side + "UpperArm", -arm, SIDE_AXIS)
        turn_about(pb, "Head", -HEAD_SHARE * (th + chest), SIDE_AXIS)
        vl.update()

    poses = []
    for f in range(n + 1):
        base_pose(f)
        shape(f / fps)
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    act = bpy.data.actions.new(a.name)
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
    meta = contacts(rig, act, n, fps)
    rig.animation_data.action = None
    print(f"  {a.name}: {n} frames ({period:.2f} s, {loops} x {a.base}), sway {a.sway * 100:.1f} cm, {meta}")
    if a.clips:
        clips = {}
        if os.path.exists(a.clips):
            with open(a.clips) as fh:
                clips = json.load(fh)
        clips[a.name] = meta
        with open(a.clips, "w") as fh:
            json.dump(clips, fh, indent=1, sort_keys=True)
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
