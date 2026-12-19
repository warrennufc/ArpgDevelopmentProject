"""Retarget a captured BVH locomotion clip onto the Emberfall 56-bone humanoid.

Built for 100STYLE (CC BY 4.0, Xsens 28-bone BVH). Finds the cleanest single
cycle in a frame window, turns it to face -Y like our body, removes forward
travel (in-place loop, sway and bob kept), and writes a looping action.

Run with Blender as a Python module (bpy 5.3.1):

    python tools/animation/retarget_bvh.py --body assets/characters/warrior.glb \
        --clip Neutral_FR.bvh --idle Neutral_ID.bvh --window 460 620 \
        --action run_mocap --blend out.blend [--glb out.glb] [--carry RightUpperArm,...]

How each bone is retargeted:
- Trunk, neck and head: the source's standing idle (averaged) is treated as our
  body's rest pose, so the actor's natural posture maps onto ours.
- Limbs: the source's T-pose is matched to our bones by direction, then the
  captured rotation change is applied in world space.
- Hips height scales by leg length. A constant sideways lean (the actor runs
  on a curve in a small capture volume) is removed.
- --carry keeps the listed bones from the body's own hand-made "run" (for
  weapon carry layers). Fingers and other unmapped bones keep that run's grip.
"""
import argparse
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

# Emberfall (Godot SkeletonProfileHumanoid) bone <- 100STYLE bone.
MAP = {"Hips": "Hips", "Spine": "Chest", "Chest": "Chest2", "UpperChest": "Chest4", "Neck": "Neck", "Head": "Head"}
for _s in ("Left", "Right"):
    MAP.update({
        _s + "Shoulder": _s + "Collar", _s + "UpperArm": _s + "Shoulder", _s + "LowerArm": _s + "Elbow",
        _s + "Hand": _s + "Wrist", _s + "UpperLeg": _s + "Hip", _s + "LowerLeg": _s + "Knee",
        _s + "Foot": _s + "Ankle", _s + "Toes": _s + "Toe",
    })
CALIBRATED = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
LOOP_JOINTS = ("LeftAnkle", "RightAnkle", "LeftWrist", "RightWrist", "Head", "LeftKnee", "RightKnee")


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--body", required=True)
    p.add_argument("--clip", required=True)
    p.add_argument("--idle", required=True)
    p.add_argument("--window", nargs=2, type=int, required=True)
    p.add_argument("--period", nargs=2, type=int, default=(30, 56), help="cycle length range in 60 fps frames")
    p.add_argument("--idle-window", nargs=2, type=int, default=(800, 1400))
    p.add_argument("--action", default="run_mocap")
    p.add_argument("--base-action", default="run", help="body action that gives grips and the carry layer")
    p.add_argument("--carry", default="")
    p.add_argument("--blend", required=True)
    p.add_argument("--glb")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    return p.parse_args(argv)


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before and o.type == "ARMATURE"][0]


def import_bvh(path):
    before = set(bpy.data.objects)
    bpy.ops.import_anim.bvh(filepath=path, global_scale=0.01, frame_start=1, use_fps_scale=False,
                            rotate_mode="NATIVE", axis_forward="-Z", axis_up="Y", update_scene_fps=False)
    return [o for o in bpy.data.objects if o not in before][0]


def qrot(m):
    return m.to_quaternion().normalized()


def face_minus_y(fwd):
    """Rotation about Z that turns a forward vector to -Y (our body's facing)."""
    return Matrix.Rotation(-math.pi / 2 - math.atan2(fwd.y, fwd.x), 4, "Z")


def fcurves(act):
    return [fc for layer in act.layers for strip in layer.strips for bag in strip.channelbags for fc in bag.fcurves]


def find_cycle(samples, pmin, pmax):
    hips = [s["Hips"].translation for s in samples]

    def feat(i):
        return [samples[i][j].translation - hips[i] for j in LOOP_JOINTS]

    best = None
    for a in range(0, min(150, len(samples) - pmax - 1)):
        fa = feat(a)
        for period in range(pmin, pmax):
            err = sum((x - y).length_squared for x, y in zip(fa, feat(a + period)))
            if best is None or err < best[0]:
                best = (err, a, period)
    return best


def idle_reference(idle, first, last):
    sc = bpy.context.scene
    iw = idle.matrix_world.copy()
    acc = {}
    for f in range(first, last, 10):
        sc.frame_set(f)
        left, right = iw @ idle.pose.bones["LeftHip"].head, iw @ idle.pose.bones["RightHip"].head
        turn = face_minus_y((left - right).cross(Vector((0, 0, 1)))).to_quaternion()
        for t in CALIBRATED:
            q = turn @ qrot(iw @ idle.pose.bones[MAP[t]].matrix)
            if t in acc:
                acc[t] = acc[t] + (q if acc[t].dot(q) >= 0 else -q)
            else:
                acc[t] = q.copy()
    return {t: q.normalized() for t, q in acc.items()}


def close_loop(act):
    groups = {}
    for fc in fcurves(act):
        groups.setdefault(fc.data_path, {})[fc.array_index] = fc
    for path, comps in groups.items():  # quaternion sign continuity
        if path.endswith("rotation_quaternion"):
            kps = [comps[k].keyframe_points for k in range(4)]
            prev = None
            for i in range(len(kps[0])):
                q = Quaternion([kps[k][i].co[1] for k in range(4)])
                if prev is not None and q.dot(prev) < 0:
                    q = -q
                    for k in range(4):
                        kps[k][i].co[1] = q[k]
                prev = q
    for fc in fcurves(act):  # spread the end-to-start error across the cycle
        kp = fc.keyframe_points
        m = len(kp) - 1
        err = kp[0].co[1] - kp[m].co[1]
        for i in range(m + 1):
            kp[i].co[1] += err * i / m
            kp[i].interpolation = "LINEAR"
        fc.modifiers.new("CYCLES")
        fc.update()


def main():
    a = args()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    sc = bpy.context.scene
    sc.render.fps = 60

    old = import_glb(a.body)
    old.name = "old_rig"
    tgt = import_glb(a.body)
    tgt.name = "mocap_rig"
    base = bpy.data.actions[a.base_action]
    tgt.animation_data.action = base

    src = import_bvh(a.clip)
    sw = src.matrix_world.copy()
    names = set(MAP.values())
    samples = []
    for f in range(a.window[0], a.window[1] + 1):
        sc.frame_set(f)
        samples.append({n: (sw @ src.pose.bones[n].matrix).copy() for n in names})
    err, start, period = find_cycle(samples, *a.period)
    print(f"cycle: {period} frames from window frame {start} (error {err:.4f})")
    samples = samples[start:start + period + 1]
    n = len(samples)
    hip = [s["Hips"].translation.copy() for s in samples]
    turn = face_minus_y(hip[-1] - hip[0])
    turn_q, turn3 = turn.to_quaternion(), turn.to_3x3()

    idle_ref = idle_reference(import_bvh(a.idle), *a.idle_window)
    tb = tgt.data.bones
    rest_src = {nm: sw @ src.data.bones[nm].matrix_local for nm in names}

    def sdir(nm):
        b = src.data.bones[nm]
        return (turn3 @ (sw.to_3x3() @ (b.tail_local - b.head_local))).normalized()

    align = {t: (tb[t].tail_local - tb[t].head_local).normalized().rotation_difference(sdir(s))
             for t, s in MAP.items()}
    leg_t = (tb["LeftUpperLeg"].head_local - tb["LeftFoot"].head_local).length
    leg_s = (sw.to_3x3() @ (src.data.bones["LeftHip"].head_local - src.data.bones["LeftAnkle"].head_local)).length
    ratio = leg_t / leg_s
    lean = sum((turn3 @ (s["Head"].translation - s["Hips"].translation) for s in samples), Vector())
    roll = Matrix.Rotation(-math.atan2(lean.x, lean.z), 4, "Y")
    roll_q, roll3 = roll.to_quaternion(), roll.to_3x3()
    print(f"leg ratio {ratio:.3f}, lean removed {math.degrees(math.atan2(lean.x, lean.z)):.1f} deg")

    carry_bones = set(filter(None, a.carry.split(",")))
    act = bpy.data.actions.new(a.action)
    pb = tgt.pose.bones
    span = base.frame_range[1] - base.frame_range[0]
    for i, s in enumerate(samples):
        tgt.animation_data.action = base
        sc.frame_set(1)
        grip = {p.name: p.matrix_basis.copy() for p in pb}
        ph = base.frame_range[0] + span * i / (n - 1)
        sc.frame_set(int(ph), subframe=ph - int(ph))
        carry = {p.name: p.matrix_basis.copy() for p in pb}
        tgt.animation_data.action = act
        lin = hip[0].to_2d() + (hip[-1].to_2d() - hip[0].to_2d()) * (i / (n - 1))
        posed = {}
        for bone in tb:  # parents come before children
            name = bone.name
            if bone.parent is None:
                mp, local_rest = Matrix.Identity(4), bone.matrix_local
            else:
                mp, local_rest = posed[bone.parent.name], bone.parent.matrix_local.inverted() @ bone.matrix_local
            if name in MAP and name not in carry_bones:
                sn = MAP[name]
                if name in CALIBRATED:
                    q = turn_q @ qrot(s[sn]) @ idle_ref[name].inverted() @ qrot(bone.matrix_local)
                else:
                    q = (turn_q @ qrot(s[sn])) @ (turn_q @ qrot(rest_src[sn])).inverted() @ align[name] \
                        @ qrot(bone.matrix_local)
                q = roll_q @ q
                if name == "Hips":
                    off = s["Hips"].translation.copy()
                    off.x -= lin.x
                    off.y -= lin.y
                    loc = roll3 @ ((turn3 @ off) * ratio)
                else:
                    loc = (mp @ local_rest).translation
                world = Matrix.LocRotScale(loc, q, None)
                basis = (mp @ local_rest).inverted() @ world
            else:
                basis = carry[name] if name in carry_bones else grip[name]
                world = mp @ local_rest @ basis
            posed[name] = world
            p = pb[name]
            p.rotation_mode = "QUATERNION"
            p.matrix_basis = basis
            p.keyframe_insert("rotation_quaternion", frame=i, group=name)
            if name == "Hips":
                p.keyframe_insert("location", frame=i, group=name)
    close_loop(act)
    for fc in fcurves(base):
        if not any(md.type == "CYCLES" for md in fc.modifiers):
            fc.modifiers.new("CYCLES")
    for o in [o for o in bpy.data.objects if o.type == "ARMATURE" and o not in (old, tgt)]:
        bpy.data.objects.remove(o)
    bpy.ops.wm.save_as_mainfile(filepath=a.blend)
    if a.glb:
        bpy.ops.object.select_all(action="DESELECT")
        tgt.select_set(True)
        for c in tgt.children_recursive:
            c.select_set(True)
        tgt.animation_data.action = act
        bpy.ops.export_scene.gltf(filepath=a.glb, export_format="GLB", use_selection=True,
                                  export_animation_mode="ACTIONS", export_force_sampling=True)
    print(f"wrote {a.action}: {n} keys, {period / 60:.3f} s cycle")


main()
