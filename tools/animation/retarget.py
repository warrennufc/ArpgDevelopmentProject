"""Retarget open motion-capture clips onto the Emberfall 56-bone humanoid.

One run builds a whole clip set from a jobs file and writes a .blend (for
review renders) and a .glb with every action (for Godot).

    python tools/animation/retarget.py --body <body.glb> --jobs tools/animation/hero_jobs.json \
        --blend out.blend --glb out.glb [--only run,walk]

Sources (licences in assets/animation/SOURCES.md):
- kind "bvh": 100STYLE (CC BY 4.0, Xsens BVH). Finds the cleanest single cycle in
  a window, faces it to -Y, removes forward travel and constant lean. The trunk
  is calibrated against the actor's standing idle, because the Xsens rest
  skeleton has a straight neck the actor doesn't.
- kind "glb": Quaternius Universal Animation Library 1 and 2 (CC0), rest pose = T-pose.

Rotation transfer: each bone gets the source bone's world-space rotation change
from rest. Limbs and fingers first match their rest direction to the source's
(T-pose vs our A-pose); the trunk keeps its own rest. Hips height scales by
leg length. Bones the source lacks keep the body's rest or a grip pose.
"""
import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import motion_metrics as mm  # noqa: E402

FPS = 60  # every clip is keyed one source sample per frame at 60 fps
TRUNK = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
FINGERS = {"Index": ("Proximal", "Intermediate", "Distal"), "Middle": ("Proximal", "Intermediate", "Distal"),
           "Ring": ("Proximal", "Intermediate", "Distal"), "Little": ("Proximal", "Intermediate", "Distal"),
           "Thumb": ("Metacarpal", "Proximal", "Distal")}


def map_100style():
    m = {"Hips": "Hips", "Spine": "Chest", "Chest": "Chest2", "UpperChest": "Chest4", "Neck": "Neck", "Head": "Head"}
    for s in ("Left", "Right"):
        m.update({s + "Shoulder": s + "Collar", s + "UpperArm": s + "Shoulder", s + "LowerArm": s + "Elbow",
                  s + "Hand": s + "Wrist", s + "UpperLeg": s + "Hip", s + "LowerLeg": s + "Knee",
                  s + "Foot": s + "Ankle", s + "Toes": s + "Toe"})
    return m


def map_ual1():
    m = {"Hips": "DEF-hips", "Spine": "DEF-spine.001", "Chest": "DEF-spine.002", "UpperChest": "DEF-spine.003",
         "Neck": "DEF-neck", "Head": "DEF-head"}
    rig_f = {"Index": "f_index", "Middle": "f_middle", "Ring": "f_ring", "Little": "f_pinky", "Thumb": "thumb"}
    for s, x in (("Left", "L"), ("Right", "R")):
        m.update({s + "Shoulder": f"DEF-shoulder.{x}", s + "UpperArm": f"DEF-upper_arm.{x}",
                  s + "LowerArm": f"DEF-forearm.{x}", s + "Hand": f"DEF-hand.{x}", s + "UpperLeg": f"DEF-thigh.{x}",
                  s + "LowerLeg": f"DEF-shin.{x}", s + "Foot": f"DEF-foot.{x}", s + "Toes": f"DEF-toe.{x}"})
        for f, parts in FINGERS.items():
            for i, p in enumerate(parts):
                m[f"{s}{f}{p}"] = f"DEF-{rig_f[f]}.0{i + 1}.{x}"
    return m


def map_ual2():
    m = {"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03", "Neck": "neck_01",
         "Head": "Head"}
    ue_f = {"Index": "index", "Middle": "middle", "Ring": "ring", "Little": "pinky", "Thumb": "thumb"}
    for s, x in (("Left", "l"), ("Right", "r")):
        m.update({s + "Shoulder": f"clavicle_{x}", s + "UpperArm": f"upperarm_{x}", s + "LowerArm": f"lowerarm_{x}",
                  s + "Hand": f"hand_{x}", s + "UpperLeg": f"thigh_{x}", s + "LowerLeg": f"calf_{x}",
                  s + "Foot": f"foot_{x}", s + "Toes": f"ball_{x}"})
        for f, parts in FINGERS.items():
            for i, p in enumerate(parts):
                m[f"{s}{f}{p}"] = f"{ue_f[f]}_0{i + 1}_{x}"
    return m


MAPS = {"100style": map_100style, "ual1": map_ual1, "ual2": map_ual2}
LOOP_JOINTS = ("LeftAnkle", "RightAnkle", "LeftWrist", "RightWrist", "Head", "LeftKnee", "RightKnee")


def qrot(m):
    return m.to_quaternion().normalized()


def face_minus_y(fwd):
    return Matrix.Rotation(-math.pi / 2 - math.atan2(fwd.y, fwd.x), 4, "Z")


def fcurves(act):
    return [fc for layer in act.layers for strip in layer.strips for bag in strip.channelbags for fc in bag.fcurves]


def new_objects(fn):
    before = set(bpy.data.objects)
    fn()
    return [o for o in bpy.data.objects if o not in before]


def import_bvh(path):
    objs = new_objects(lambda: bpy.ops.import_anim.bvh(
        filepath=path, global_scale=0.01, frame_start=1, use_fps_scale=False, rotate_mode="NATIVE",
        axis_forward="-Z", axis_up="Y", update_scene_fps=False))
    return objs[0]


_glb_cache = {}


def import_source_glb(path):
    if path not in _glb_cache:
        objs = new_objects(lambda: bpy.ops.import_scene.gltf(filepath=path))
        arm = [o for o in objs if o.type == "ARMATURE"][0]
        for o in objs:
            o.hide_render = True
        _glb_cache[path] = arm
    return _glb_cache[path]


class Source:
    """Per-frame world matrices of source bones plus rest data, already turned to face -Y."""

    def __init__(self, arm, mapping, frames, turn=Matrix.Identity(4)):
        sc = bpy.context.scene
        sw = arm.matrix_world.copy()
        self.mapping = mapping
        names = set(mapping.values()) | ({n for n in LOOP_JOINTS} & set(arm.pose.bones.keys()))
        names &= set(arm.pose.bones.keys())
        self.samples = []
        for f in frames:
            sc.frame_set(int(f), subframe=f - int(f))
            self.samples.append({n: turn @ sw @ arm.pose.bones[n].matrix for n in names})
        self.rest = {n: turn @ sw @ arm.data.bones[n].matrix_local for n in names}
        self.dirs = {n: (self.rest[n].to_3x3() @ Vector((0, 1, 0))).normalized() for n in names}
        b = arm.data.bones
        hip, ank = mapping["LeftUpperLeg"], mapping["LeftFoot"]
        self.leg = (sw.to_3x3() @ (b[hip].head_local - b[ank].head_local)).length


def bvh_source(job, mapping):
    sc = bpy.context.scene
    src = import_bvh(job["clip"])
    raw = Source(src, mapping, range(job["window"][0], job["window"][1] + 1))
    hips = [s["Hips"].translation for s in raw.samples]

    def feat(i):
        return [raw.samples[i][j].translation - hips[i] for j in LOOP_JOINTS]

    pmin, pmax = job.get("period", (30, 56))
    feats = [[tuple(v) for v in feat(i)] for i in range(len(hips))]
    err, start, period = mm.best_cycle(feats, pmin, pmax)
    first = job["window"][0] + start
    turn = face_minus_y(hips[start + period] - hips[start])
    s = Source(src, mapping, range(first, first + period + 1), turn)
    print(f"  {job['name']}: cycle {period} frames at source frame {first} (error {err:.4f})")
    # idle calibration for the trunk
    idle = import_bvh(job["idle"])
    iw = idle.matrix_world.copy()
    acc = {}
    for f in range(*job.get("idle_window", (800, 1400)), 10):
        sc.frame_set(f)
        left, right = iw @ idle.pose.bones["LeftHip"].head, iw @ idle.pose.bones["RightHip"].head
        t = face_minus_y((left - right).cross(Vector((0, 0, 1)))).to_quaternion()
        for name in TRUNK:
            q = t @ qrot(iw @ idle.pose.bones[mapping[name]].matrix)
            acc[name] = q.copy() if name not in acc else acc[name] + (q if acc[name].dot(q) >= 0 else -q)
    s.trunk_ref = {n: q.normalized() for n, q in acc.items()}
    # in place: drop the straight-line travel, keep sway and bob; remove constant lean
    h0, h1 = s.samples[0]["Hips"].translation.copy(), s.samples[-1]["Hips"].translation.copy()
    n = len(s.samples)
    s.native_speed = mm.travel_speed(tuple(h0), tuple(h1), n - 1, FPS)
    lean = sum((x["Head"].translation - x["Hips"].translation for x in s.samples), Vector())
    roll = Matrix.Rotation(-math.atan2(lean.x, lean.z), 4, "Y")
    for i, smp in enumerate(s.samples):
        drift = (h1 - h0) * (i / (n - 1))
        drift.z = 0
        for k in smp:
            m = smp[k].copy()
            m.translation -= drift + Vector((h0.x, h0.y, 0))
            smp[k] = roll @ m
    s.hip_floor = 0.0  # BVH hips heights are absolute above the floor
    for src_o in (src, idle):
        bpy.data.objects.remove(src_o)
    return s


def find_impact(arm, mapping, start, end, hand):
    """The frame where the weapon hand moves fastest: the moment of the hit."""
    sc = bpy.context.scene
    bone = arm.pose.bones[mapping[hand]]
    pos = []
    for f in range(int(start), int(end) + 1):
        sc.frame_set(f)
        pos.append((f, arm.matrix_world @ bone.head))
    speeds = [((pos[i + 1][1] - pos[i - 1][1]).length, pos[i][0]) for i in range(1, len(pos) - 1)]
    return max(speeds)[1] if speeds else start


def heft(f, impact, weight):
    """Playback rate for a heavy weapon or heavy armour at source frame f.

    The wind-up slows by (1 + 0.6 w) and the recovery by (1 + 0.4 w), so the body has
    to haul the weight up and then is carried past by it; the few frames around the
    hit stay at full speed, so the impact still lands on the next frame of input.
    weight 0 = rags and a dagger, 1 = a two-handed maul in mail.
    """
    if not weight or impact is None:
        return 1.0
    if f < impact - 3:
        return 1.0 / (1.0 + 0.6 * weight)
    if f <= impact + 2:
        return 1.0
    return 1.0 / (1.0 + 0.4 * weight)


def glb_source(job, mapping):
    arm = import_source_glb(job["file"])
    act = bpy.data.actions[job["action"]]
    arm.animation_data.action = act
    if act.slots and arm.animation_data.action_slot is None:
        arm.animation_data.action_slot = act.slots[0]
    start, end = act.frame_range
    if job.get("trim"):
        start, end = start + job["trim"][0], start + job["trim"][1]
    speed = job.get("speed", 1.0)
    weight = job.get("weight", 0.0)
    impact = find_impact(arm, mapping, start, end, job.get("hand", "RightHand")) if weight else None
    frames = []
    f = start
    while f <= end + 1e-6:
        frames.append(f)
        f += speed * heft(f, impact, weight)
    s = Source(arm, mapping, frames)
    s.trunk_ref = None
    s.hip_floor = None  # relative to source rest hips
    s.native_speed = None  # read from the planted feet after retargeting
    print(f"  {job['name']}: {job['action']} {len(frames)} keys" + (f", weight {weight} (hit at {impact})" if weight else ""))
    return s


def retarget(tgt, s, name, loop, grip=None, inplace=False):
    tb = tgt.data.bones
    mapping = {t: v for t, v in s.mapping.items() if t in tb and v in s.rest}
    align = {}
    for t, v in mapping.items():
        if t in TRUNK:
            align[t] = Quaternion()
        else:
            tdir = (tb[t].tail_local - tb[t].head_local).normalized()
            align[t] = tdir.rotation_difference(s.dirs[v])
    leg_t = (tb["LeftUpperLeg"].head_local - tb["LeftFoot"].head_local).length
    ratio = leg_t / s.leg
    act = bpy.data.actions.new(name)
    tgt.animation_data.action = act
    pb = tgt.pose.bones
    hips_src = mapping["Hips"]
    rest_hips_src = s.rest[hips_src].translation
    h0 = s.samples[0][hips_src].translation
    feet = {"LeftToes": [], "RightToes": []}
    for i, smp in enumerate(s.samples):
        posed = {}
        for bone in tb:
            bn = bone.name
            if bone.parent is None:
                mp, local_rest = Matrix.Identity(4), bone.matrix_local
            else:
                mp, local_rest = posed[bone.parent.name], bone.parent.matrix_local.inverted() @ bone.matrix_local
            if bn in mapping:
                v = mapping[bn]
                if s.trunk_ref is not None and bn in TRUNK:
                    q = qrot(smp[v]) @ s.trunk_ref[bn].inverted() @ qrot(bone.matrix_local)
                else:
                    q = qrot(smp[v]) @ qrot(s.rest[v]).inverted() @ align[bn] @ qrot(bone.matrix_local)
                if bn == "Hips":
                    p = smp[v].translation
                    if s.hip_floor is not None:
                        loc = p * ratio
                    else:
                        d = p - rest_hips_src
                        if inplace:
                            d = d - Vector((h0.x - rest_hips_src.x, h0.y - rest_hips_src.y, 0)) - \
                                Vector(((p.x - h0.x), (p.y - h0.y), 0))
                        loc = bone.head_local + d * ratio
                else:
                    loc = (mp @ local_rest).translation
                world = Matrix.LocRotScale(loc, q, None)
                basis = (mp @ local_rest).inverted() @ world
            else:
                basis = grip[bn] if grip and bn in grip else Matrix.Identity(4)
                world = mp @ local_rest @ basis
            posed[bn] = world
            p_b = pb[bn]
            p_b.rotation_mode = "QUATERNION"
            p_b.matrix_basis = basis
            p_b.keyframe_insert("rotation_quaternion", frame=i, group=bn)
            if bn == "Hips":
                p_b.keyframe_insert("location", frame=i, group=bn)
        for foot, track in feet.items():
            track.append(tuple(posed[foot].translation))
    fix_quats(act)
    if loop:
        close_loop(act)
    # native ground speed on OUR body, so Godot can play the loop at velocity / native_speed
    contacts = None
    if not loop:
        speed = None
    elif s.native_speed is not None:
        speed = s.native_speed * ratio
    else:
        # the ground is the rest-pose toe height, so a clip that hovers reads as unplanted
        floor = min(tgt.data.bones[f].head_local.z for f in feet)
        lt, rt = feet["LeftToes"], feet["RightToes"]
        speed, planted = mm.inplace_speed(lt, rt, FPS, floor=floor)
        stride = mm.contact_slide_speed(lt, rt, FPS, floor=floor, loop=True)
        jump = mm.max_planted_jump(lt, rt, FPS, floor=floor, loop=True)
        drift = mm.max_planted_drift(lt, rt, floor=floor, loop=True)
        contacts = {"planted_foot_frames": planted, "max_planted_jump": round(jump, 4),
                    "max_planted_drift": round(drift, 4),
                    "plant_consistent": mm.plant_consistent(speed, planted, len(lt) + len(rt) - 2, stride,
                                                            max_jump=jump, max_drift=drift)}
    return act, speed, contacts


def fix_quats(act):
    groups = {}
    for fc in fcurves(act):
        groups.setdefault(fc.data_path, {})[fc.array_index] = fc
    for path, comps in groups.items():
        if path.endswith("rotation_quaternion"):
            kps = [comps[k].keyframe_points for k in range(4)]
            quats = [tuple(kps[k][i].co[1] for k in range(4)) for i in range(len(kps[0]))]
            for i, q in enumerate(mm.continuous_quats(quats)):
                for k in range(4):
                    kps[k][i].co[1] = q[k]


def close_loop(act):
    for fc in fcurves(act):
        kp = fc.keyframe_points
        for k, v in zip(kp, mm.close_loop_values([k.co[1] for k in kp])):
            k.co[1] = v
        fc.modifiers.new("CYCLES")
        fc.update()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--body", required=True)
    p.add_argument("--jobs", required=True)
    p.add_argument("--blend", required=True)
    p.add_argument("--glb")
    p.add_argument("--only", default="")
    p.add_argument("--keep-old", action="store_true", help="also import the body again as old_rig with its own actions")
    a = p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    sc = bpy.context.scene
    sc.render.fps = 60
    base_dir = os.path.dirname(os.path.abspath(a.jobs))
    jobs = json.load(open(a.jobs))
    only = set(filter(None, a.only.split(",")))
    if a.keep_old:
        old = [o for o in new_objects(lambda: bpy.ops.import_scene.gltf(filepath=a.body)) if o.type == "ARMATURE"][0]
        old.name = "old_rig"
    body_objs = new_objects(lambda: bpy.ops.import_scene.gltf(filepath=a.body))
    tgt = [o for o in body_objs if o.type == "ARMATURE"][0]
    tgt.name = "mocap_rig"
    if tgt.animation_data is None:
        tgt.animation_data_create()
    grip = None
    made = []
    meta = {}
    for job in jobs:
        if only and job["name"] not in only:
            continue
        for k in ("clip", "idle", "file"):
            if k in job:
                job[k] = os.path.expandvars(job[k])
        mapping = MAPS[job["map"]]()
        s = bvh_source(job, mapping) if job["kind"] == "bvh" else glb_source(job, mapping)
        act, speed, contacts = retarget(tgt, s, job["name"], job.get("loop", False), grip, job.get("inplace", False))
        act.use_fake_user = True
        if speed is not None:
            act["native_speed"] = round(speed, 3)
        made.append(act)
        meta[act.name] = {"frames": int(act.frame_range[1] - act.frame_range[0]) + 1, "fps": FPS,
                          "loop": job.get("loop", False),
                          "native_speed": None if speed is None else round(speed, 3)}
        if contacts is not None:
            meta[act.name].update(contacts)
            act["plant_consistent"] = contacts["plant_consistent"]
        if job.get("placeholder"):
            meta[act.name]["placeholder"] = job["placeholder"]
            act["placeholder"] = job["placeholder"]
    for arm in _glb_cache.values():
        for c in list(arm.children):
            bpy.data.objects.remove(c)
        bpy.data.objects.remove(arm)
    tgt.animation_data.action = made[0] if made else None
    bpy.ops.wm.save_as_mainfile(filepath=a.blend)
    if a.glb:
        bpy.ops.object.select_all(action="DESELECT")
        for o in body_objs:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=a.glb, export_format="GLB", use_selection=True,
                                  export_animation_mode="ACTIONS", export_force_sampling=True, export_extras=True)
    clips_path = os.path.splitext(a.glb or a.blend)[0] + ".clips.json"
    with open(clips_path, "w") as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    print("clip metadata:", clips_path)
    print("made:", ", ".join(f"{x.name} ({x.frame_range[1] - x.frame_range[0]:.0f}f)" for x in made))


main()
