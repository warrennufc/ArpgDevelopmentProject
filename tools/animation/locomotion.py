"""Builds the hero locomotion library: captured loops, retargeted, then planted (plant_feet.py).

    python tools/animation/locomotion.py --body castaway.glb --idle-glb clips_with_idle_sway.glb \
        --out assets/animation/hero_locomotion.glb [--blend review.blend] [--only run_fast]

build_locomotion.sh runs it with everything it needs. Every loop starts at the left foot's
touch-down, faces -Y (Blender) and has no forward travel. The .clips.json next to the .glb is
described in docs/animation/README.md.
"""
import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collarbones  # noqa: E402
import glb_clips  # noqa: E402
import key_oar  # noqa: E402
import motion_metrics as mm  # noqa: E402
import plant_feet as pf  # noqa: E402
import retarget as rt  # noqa: E402
import split_breath  # noqa: E402

FPS = 60
SIDES = ("Left", "Right")
SEAM = 10  # frames over which a cycle's end is blended into what came before its start
BODY_BONES = list(rt.TRUNK) + [s + b for s in SIDES for b in (
    "Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes")]


def yaw_of(q):
    f = q @ Vector((0, -1, 0))
    return math.atan2(f.x, -f.y)


def mean_quat(quats):
    acc = None
    for q in quats:
        acc = q.copy() if acc is None else acc + (q if acc.dot(q) >= 0 else -q)
    return acc.normalized()


def foot_model(tb, side):
    """Sole points from the rest pose."""
    ankle, ball = tuple(tb[side + "Foot"].head_local), tuple(tb[side + "Toes"].head_local)
    return pf.Foot(ankle, ball, *pf.sole_ends(ankle, ball))


_idle_cache = {}


def idle_calibration(path, mapping, first=800, last=1400):
    """The actor's own standing pose: trunk posture, flat feet and ankle height."""
    if path in _idle_cache:
        return _idle_cache[path]
    arm = rt.import_bvh(path)
    s = rt.Source(arm, mapping, range(first, last, 20))
    ref = {n: [] for n in rt.TRUNK + ("LeftFoot", "RightFoot")}
    height = []
    for smp in s.samples:
        left, right = smp[mapping["LeftUpperLeg"]].translation, smp[mapping["RightUpperLeg"]].translation
        t = rt.face_minus_y((left - right).cross(Vector((0, 0, 1)))).to_quaternion()
        for n in rt.TRUNK:
            ref[n].append(t @ rt.qrot(smp[mapping[n]]))
        for n in ("LeftFoot", "RightFoot"):
            q = rt.qrot(smp[mapping[n]]) @ rt.qrot(s.rest[mapping[n]]).inverted()
            ref[n].append(Quaternion((0, 0, 1), -yaw_of(q)) @ q)
            height.append(smp[mapping[n]].translation.z)
    out = {n: mean_quat(q) for n, q in ref.items()}, sum(height) / len(height)
    bpy.data.objects.remove(arm)
    _idle_cache[path] = out
    return out


def capture(job, tb):
    """Per frame: world rotation of every body bone (change from rest) and the hips, on our proportions.

    Returns (frames, hips, speed): frames[i][bone] is a quaternion, hips[i] a Vector; the lists hold
    SEAM frames before the cycle, the cycle, and its last frame.
    """
    mapping = {t: v for t, v in rt.MAPS[job["map"]]().items() if t in BODY_BONES}
    leg = (tb["LeftUpperLeg"].head_local - tb["LeftFoot"].head_local).length
    if job["kind"] == "bvh":
        arm = rt.import_bvh(os.path.expandvars(job["clip"]))
        first, period = job["cycle"]
        s = rt.Source(arm, mapping, range(first - SEAM, first + period + 1))
        bpy.data.objects.remove(arm)
        ref, ankle = idle_calibration(os.path.expandvars(job["idle"]), mapping)
    else:
        arm = rt.import_source_glb(os.path.expandvars(job["file"]))
        act = bpy.data.actions[job["action"]]
        arm.animation_data.action = act
        if act.slots and arm.animation_data.action_slot is None:
            arm.animation_data.action_slot = act.slots[0]
        a, b = act.frame_range
        period = round(b - a)
        s = rt.Source(arm, mapping, [a + (i % period) for i in range(-SEAM, period + 1)])
        ref, ankle = None, None
    ratio = leg / s.leg
    hips = [smp[mapping["Hips"]].translation.copy() for smp in s.samples]
    n0, n1 = SEAM, SEAM + period
    # straighten the path: remove the steady turn, then the steady travel
    turns = [Quaternion()] * len(hips)
    speed = None
    if ref:
        yaws = []
        for smp in s.samples:
            y = yaw_of(rt.qrot(smp[mapping["Hips"]]) @ ref["Hips"].inverted())
            yaws.append(y if not yaws else yaws[-1] + (y - yaws[-1] + math.pi) % (2 * math.pi) - math.pi)
        rate = (yaws[n1] - yaws[n0]) / period
        path = [Vector((0, 0, 0))]
        turns = [Quaternion((0, 0, 1), -rate * (i - n0)) for i in range(len(hips))]
        for i in range(1, len(hips)):
            path.append(path[-1] + turns[i] @ (hips[i] - hips[i - 1]))
        path = [p - path[n0] for p in path]
        step = path[n1] / period
        step.z = 0
        speed = step.length * FPS * ratio
        want = math.radians(job["direction"])
        t = Quaternion((0, 0, 1), math.atan2(-math.sin(want), math.cos(want)) - math.atan2(step.x, -step.y))
        turns = [t @ q for q in turns]
        hips = [t @ (p - step * (i - n0)) + Vector((0, 0, hips[n0].z)) for i, p in enumerate(path)]
        lean = sum((turns[i] @ (s.samples[i][mapping["Head"]].translation - s.samples[i][mapping["Hips"]].translation)
                    for i in range(n0, n1)), Vector())
        level = Quaternion((0, 1, 0), -math.atan2(lean.x, lean.z))
        print(f"  {job['name']}: speed {speed:.2f} m/s, facing off by {math.degrees(yaw_of(turns[n0]) + yaws[n0]):.0f}"
              f" deg, side lean removed {math.degrees(math.atan2(lean.x, lean.z)):.1f}")
    frames, out_hips = [], []
    rest_hips = s.rest[mapping["Hips"]].translation
    centre = sum(hips[n0:n1], Vector()) / period
    for i, smp in enumerate(s.samples):
        pose = {}
        for t, v in mapping.items():
            q = turns[i] @ rt.qrot(smp[v])
            if t in rt.TRUNK:
                q = level @ q @ ref[t].inverted() if ref else q @ rt.qrot(s.rest[v]).inverted()
            elif t[-4:] in ("Foot", "Toes"):
                q = q @ rt.qrot(s.rest[v]).inverted()
                if ref and t.endswith("Foot"):
                    q = q @ ref[t].inverted()
            elif t.endswith("Shoulder") and job["map"] in collarbones.SOURCES:
                q = q @ rt.qrot(s.rest[v]).inverted()
            else:
                q = q @ rt.qrot(s.rest[v]).inverted()
                ours = (tb[t].tail_local - tb[t].head_local).normalized()
                q = q @ ours.rotation_difference(s.dirs[v])
                if ref:
                    q = level @ q
            pose[t] = q
        frames.append(pose)
        p = hips[i] - Vector((centre.x, centre.y, 0))
        if ref:
            z = (p.z - ankle) * ratio + tb["LeftFoot"].head_local.z + tb["Hips"].head_local.z \
                - tb["LeftUpperLeg"].head_local.z
        else:
            z = tb["Hips"].head_local.z + (p.z - rest_hips.z) * ratio
        out_hips.append(Vector((p.x * ratio, p.y * ratio + tb["Hips"].head_local.y, z)))
    return frames, out_hips, speed


def close_cycle(frames, hips):
    """Blend the last frames of the cycle into the ones captured before its start, so the seam is smooth."""
    period = len(frames) - SEAM - 1
    out, out_h = [], []
    for i in range(period):
        w = pf.smoothstep((i - (period - SEAM)) / SEAM)
        a, b = frames[SEAM + i], frames[max(0, SEAM + i - period)]
        out.append({n: a[n].slerp(b[n] if a[n].dot(b[n]) >= 0 else -b[n], w) for n in a} if w > 0 else a)
        out_h.append(hips[SEAM + i].lerp(hips[max(0, SEAM + i - period)], w))
    return out, out_h


def smooth_step(frames, hips, step):
    """A loop captured on every `step`-th frame and joined by straight lines becomes one smooth curve."""
    n = len(frames)
    for i in range(n):
        if i % step == 0:
            continue
        u = (i % step) / step
        k = [(i - i % step + j * step) % n for j in (-1, 0, 1, 2)]
        w = (u * (-0.5 + u * (1 - 0.5 * u)), 1 + u * u * (-2.5 + 1.5 * u), u * (0.5 + u * (2 - 1.5 * u)),
             u * u * (-0.5 + 0.5 * u))  # Catmull-Rom
        pose = {}
        for bone in frames[i]:
            near = frames[k[1]][bone]
            q = Quaternion((0, 0, 0, 0))
            for x, j in zip(w, k):
                other = frames[j][bone]
                q += (other if other.dot(near) >= 0 else -other) * x
            pose[bone] = q.normalized()
        frames[i] = pose
        hips[i] = sum((hips[j] * x for x, j in zip(w, k)), Vector())
    return frames, hips


def calm_trunk(frames, hips, radius):
    """Blur the trunk and the hips round the loop (radius in frames): what is left is the sway, not the tremble."""
    n, r = len(frames), int(math.ceil(radius * 2.5))
    share = [math.exp(-0.5 * (k / radius) ** 2) for k in range(-r, r + 1)]
    share = [x / sum(share) for x in share]
    turns = {}
    for bone in rt.TRUNK:
        for i in range(n):
            q = Quaternion((0, 0, 0, 0))
            for k, x in enumerate(share):
                near = frames[(i + k - r) % n][bone]
                q += (near if near.dot(frames[i][bone]) >= 0 else -near) * x
            turns[bone, i] = q.normalized()
    for (bone, i), q in turns.items():
        frames[i][bone] = q
    return frames, [Vector(p) for p in zip(*(pf.smooth_periodic(axis, radius) for axis in zip(*hips)))]


def mirrored(frames, hips):
    """The same loop seen in a mirror: a step to the right becomes one to the left."""
    swap = {b: b.replace("Left", "Right") if b.startswith("Left") else b.replace("Right", "Left") for b in BODY_BONES}
    return ([{b: Quaternion((p[swap[b]].w, p[swap[b]].x, -p[swap[b]].y, -p[swap[b]].z)) for b in p} for p in frames],
            [Vector((-h.x, h.y, h.z)) for h in hips])


def even_out(frames, hips, share=1.0):
    """Average a loop with its own mirror image half a cycle later, so left and right steps match.

    A share under 1 keeps some of the capture's limp: 0 leaves it all.
    """
    n = len(frames)
    swap = {b: b.replace("Left", "Right") if b.startswith("Left") else b.replace("Right", "Left") for b in BODY_BONES}
    poses, places = [], []
    for i in range(n):
        x = (i + n / 2) % n
        k, u = int(x), x - int(x)
        far, next_far = frames[k], frames[(k + 1) % n]
        pose = {}
        for b in BODY_BONES:
            p, q = far[swap[b]], next_far[swap[b]]
            q = p.slerp(q if p.dot(q) >= 0 else -q, u)
            q = Quaternion((q.w, q.x, -q.y, -q.z))
            pose[b] = frames[i][b].slerp(q if frames[i][b].dot(q) >= 0 else -q, 0.5 * share)
        h = hips[k].lerp(hips[(k + 1) % n], u)
        poses.append(pose)
        places.append(hips[i].lerp(Vector((-h.x, h.y, h.z)), 0.5 * share))
    return poses, places


def resample(frames, hips, count):
    n = len(frames)
    if count == n:
        return frames, hips
    out, out_h = [], []
    for i in range(count):
        x = i * n / count
        k, u = int(x), x - int(x)
        a, b = frames[k], frames[(k + 1) % n]
        out.append({m: a[m].slerp(b[m] if a[m].dot(b[m]) >= 0 else -b[m], u) for m in a})
        out_h.append(hips[k].lerp(hips[(k + 1) % n], u))
    return out, out_h


def joints(tb, pose, hips):
    """World joint positions of a pose given as changes from rest."""
    at = {"Hips": hips}
    for b in BODY_BONES[1:]:
        parent = tb[b].parent
        at[b] = at[parent.name] + pose[parent.name] @ (tb[b].head_local - parent.head_local)
    return at


LEAN = {"Hips": 0.35, "Spine": 0.55, "Chest": 0.75, "UpperChest": 1.0, "Neck": 0.75, "Head": 0.45}


def lean_back(frames, degrees):
    """Bring the trunk more upright (positive) without touching the legs; the arms follow half way."""
    for pose in frames:
        for bone in pose:
            arm = any(k in bone for k in ("Shoulder", "Arm", "Hand"))
            share = LEAN.get(bone, 0.6 if arm else 0.0)
            pose[bone] = Quaternion((1, 0, 0), math.radians(-degrees * share)) @ pose[bone]


def turn_run(frames, hips, legs):
    """Turn a run to another travel direction the way people do it while they watch a target: the
    legs run `legs` degrees round (clockwise seen from above) under a pelvis and chest that keep
    facing forward. The game turns the whole body toward the travel for the rest."""
    turn = Quaternion((0, 0, 1), -math.radians(legs))
    centre = sum(hips, Vector()) / len(hips)
    for i, pose in enumerate(frames):
        for bone in pose:
            if is_leg(bone):
                pose[bone] = turn @ pose[bone]
        off = turn @ Vector((hips[i].x - centre.x, hips[i].y - centre.y, 0))
        hips[i] = Vector((centre.x + off.x, centre.y + off.y, hips[i].z))


def turn_yaw(q, angle):
    """q turned by `angle` radians about the vertical (positive to the hero's left)."""
    return Quaternion((0, 0, 1), angle) @ q


def is_leg(bone):
    return any(k in bone for k in ("Leg", "Foot", "Toes"))


def square_up(frames, touch_down, chest_swing=None, pelvis_swing=None, lead=0.07):
    """Pelvis, chest and head face straight ahead on average, whatever way the actor stood.

    chest_swing (degrees each way) resizes the swing of the shoulders; the arms go with the chest.
    pelvis_swing keys the pelvis turning after the swinging leg, for a source that keeps it still: the left
    hip is furthest forward `lead` of a cycle before the left foot lands on frame touch_down.
    """
    n = len(frames)
    yaw = {b: [yaw_of(p[b]) for p in frames] for b in rt.TRUNK}
    mean = {b: math.atan2(sum(map(math.sin, y)), sum(map(math.cos, y))) for b, y in yaw.items()}
    top = max(abs(y - mean["UpperChest"]) for y in yaw["UpperChest"])
    keep = math.radians(chest_swing) / top if chest_swing else 1.0
    for i, pose in enumerate(frames):
        turn = {}
        for b in rt.TRUNK:
            swing = yaw[b][i] - mean[b]
            goal = swing * keep if b not in ("Hips", "Neck", "Head") else swing
            if pelvis_swing:
                beat = -math.cos(2 * math.pi * ((i - touch_down) / n + lead)) * math.radians(pelvis_swing)
                goal += beat * {"Hips": 1.0, "Spine": 0.6, "Chest": 0.25}.get(b, 0.0)
            turn[b] = goal - yaw[b][i]
        for bone in pose:
            if not is_leg(bone):
                pose[bone] = turn_yaw(pose[bone], turn.get(bone, turn["UpperChest"]))


def palm_of(tb, side):
    """The way the palm faces in the rest pose."""
    middle = tb[side + "MiddleProximal"]
    across = tb[side + "LittleProximal"].head_local - tb[side + "IndexProximal"].head_local
    out = across.cross(middle.tail_local - middle.head_local).normalized()
    return out if out.dot(tb[side + "ThumbDistal"].tail_local - middle.head_local) > 0 else -out


def shape_arms(frames, tb, swing=1.0, elbow=1.0, bend=0.0, tuck=0.0, forward=0.0, out=0.0, palms=0.0,
               pump=0.0, beat=0.0, lands=(0, 0)):
    """Resize the arm swing about its own average and move that average (degrees, seen from the chest).

    swing and elbow resize the fore-and-aft swing of the upper arm and the pumping of the forearm; bend
    closes the elbows (negative opens them), tuck brings them to the ribs, forward moves the whole swing
    to the front, out turns the forearms outward, palms (0 to 1) rolls the hands until the palms face in.
    pump closes the elbow by this much at the front of the swing and opens it as much at the back.
    beat keys the fore-and-aft swing, this many degrees each way, for a source that hardly swings its arms: a
    hand is furthest ahead when the other side's foot lands (lands: the frames of the left and right touch-down).
    """
    def grown(track, gain):
        """The average, and per frame the turn away from it (after the average, in the chest's axes)."""
        mean = mean_quat(track)
        turns = [pf.rotation_vector(tuple(q @ mean.inverted())) for q in track]
        return mean, [Quaternion(pf.from_rotation_vector((v[0] * gain, v[1], v[2]))) for v in turns]

    for side, sign in (("Left", 1), ("Right", -1)):
        up, low, hand = (side + b for b in ("UpperArm", "LowerArm", "Hand"))
        chest = [p["UpperChest"].copy() for p in frames]
        wrist = [p[low].inverted() @ p[hand] for p in frames]
        up_mean, up_swing = grown([c.inverted() @ p[up] for c, p in zip(chest, frames)], swing)
        low_mean, low_swing = grown([p[up].inverted() @ p[low] for p in frames], elbow)
        if beat:
            n, land = len(frames), lands[1 if side == "Left" else 0]
            for i, q in enumerate(up_swing):
                goal = -math.radians(beat) * math.cos(2 * math.pi * (i - land) / n)
                up_swing[i] = Quaternion(pf.from_rotation_vector((goal, *pf.rotation_vector(tuple(q))[1:])))
        upper_dir = (tb[low].head_local - tb[up].head_local).normalized()
        fore_dir = (tb[hand].head_local - tb[low].head_local).normalized()
        upper = Quaternion((0, 1, 0), math.radians(sign * tuck)) @ up_mean
        upper = Quaternion((1, 0, 0), math.radians(-forward)) @ upper
        a, f = upper @ upper_dir, upper @ low_mean @ fore_dir
        fore = turn_yaw(Quaternion(a.cross(f).normalized(), math.radians(bend)) @ upper @ low_mean,
                        math.radians(sign * out))
        # roll about the forearm until the palm looks at the body's middle: the forearm takes 0.6 of it
        axis = fore @ fore_dir
        palm = fore @ mean_quat(wrist) @ palm_of(tb, side)
        palm, inward = (v - axis * v.dot(axis) for v in (palm, Vector((-sign, 0, -0.35))))
        roll = math.atan2(axis.dot(palm.cross(inward)), palm.dot(inward)) * palms
        low_mean = upper.inverted() @ fore
        hinge = (upper.inverted() @ a.cross(f)).normalized()
        ahead = [-pf.rotation_vector(tuple(q))[0] for q in up_swing]
        most = max(map(abs, ahead)) or 1.0
        for i, pose in enumerate(frames):
            pose[up] = chest[i] @ up_swing[i] @ upper
            pumped = Quaternion(hinge, math.radians(pump) * ahead[i] / most)
            straight = pose[up] @ pumped @ low_swing[i] @ low_mean
            pose[low] = straight @ Quaternion(fore_dir, roll * 0.6)
            pose[hand] = straight @ Quaternion(fore_dir, roll) @ wrist[i]


def warp_steps(frames, hips, left, right):
    """Re-time a loop whose feet land on frames left and right: it starts on the left, right lands half way."""
    n = len(frames)
    out, out_h = [], []
    for i in range(n):
        x = left + n * pf.warp_phase(i / n, ((right - left) % n) / n)
        k, u = int(math.floor(x)), x - math.floor(x)
        a, b = frames[k % n], frames[(k + 1) % n]
        out.append({m: a[m].slerp(b[m] if a[m].dot(b[m]) >= 0 else -b[m], u) for m in a})
        out_h.append(hips[k % n].lerp(hips[(k + 1) % n], u))
    return out, out_h


def sound_events(tb, frames, hips, contacts):
    """Footfalls on the first planted frame, cloth when a hand turns round at the front of its swing."""
    n = len(frames)
    at = [joints(tb, p, h) for p, h in zip(frames, hips)]
    events = [(contacts["left"][0][0] % 1 * n, "foot:l"), (contacts["right"][0][0] % 1 * n, "foot:r")]
    for side in SIDES:
        reach = [a[side + "Hand"].y - a["Hips"].y for a in at]
        events.append((reach.index(min(reach)), "cloth"))
    return [{"t": round(round(f) / FPS, 4), "event": name} for f, name in sorted(events)]


def open_arms(frames, degrees):
    """Turn the forearms outward so that the hands run in front of the shoulders, not across the belly."""
    for pose in frames:
        for side, sign in (("Left", 1), ("Right", -1)):
            for bone in (side + "LowerArm", side + "Hand"):
                pose[bone] = Quaternion((0, 0, 1), math.radians(sign * degrees)) @ pose[bone]


def level_head(frames, pitch=-4.0):
    """Look ahead on average: the actor watched the floor and the edge of the capture room."""
    look = sum((p["Head"] @ Vector((0, -1, 0)) for p in frames), Vector()).normalized()
    yaw = math.atan2(look.x, -look.y)
    side = Vector((math.cos(yaw), math.sin(yaw), 0))
    fix = Quaternion((0, 0, 1), -yaw) @ Quaternion(side, math.asin(look.z) - math.radians(pitch))
    for pose in frames:
        pose["Head"] = fix @ pose["Head"]
        pose["Neck"] = Quaternion().slerp(fix, 0.5) @ pose["Neck"]


def plant(job, tb, frames, hips, speed, captured=None):
    """The foot pass. Changes the leg bones and the hips; returns the stances and a log line."""
    n = len(frames)
    want = math.radians(job["direction"])
    back = (math.sin(want) * speed / FPS, math.cos(want) * speed / FPS, 0.0)
    natural = pf.mul(back, (captured or speed) / speed)
    at = [joints(tb, p, h) for p, h in zip(frames, hips)]
    stances, planted, feet = {}, {}, {}
    for side in SIDES:
        foot = feet[side] = foot_model(tb, side)
        ankles = [tuple(a[side + "Foot"]) for a in at]
        turns = [tuple(p[side + "Foot"]) for p in frames]
        points = [pf.sole(foot, a, t, foot.toe_bend(pf.pitch_yaw(t)[0])) for a, t in zip(ankles, turns)]
        given = job.get("stance", {}).get(side.lower())
        stance = tuple(given) if given else pf.detect_stance(points, natural)
        stances[side] = stance
        roll = job.get("roll")
        if roll and "strike" not in roll:
            roll = roll.get(side.lower())  # one for each foot, or for one of them
        if roll:
            roll = (math.radians(roll["strike"]), math.radians(roll["off"]), roll["flat"])
        # footprints: `trail` metres back from under the hips, `width` metres further apart (or one for each foot)
        width = job.get("width", 0)
        width = width[side.lower()] if isinstance(width, dict) else width
        outward = Quaternion((0, 0, 1), -math.radians(job.get("legs", 0))) @ Vector((1 if side == "Left" else -1, 0, 0))
        place = pf.add(pf.mul(pf.unit(back), job.get("trail", 0)), pf.mul(tuple(outward), width))
        planted[side] = pf.plant_foot(foot, ankles, turns, stance, back, clearance=job.get("clearance", 0.056),
                                      fall=job.get("fall", 0.42), place=place, roll=roll,
                                      rise=job.get("rise", 0.3), land=job.get("land", 0.4),
                                      hang=math.radians(job.get("hang", {}).get(side.lower(), 0)))
    thigh = (tb["LeftUpperLeg"].head_local - tb["LeftLowerLeg"].head_local).length
    shin = (tb["LeftLowerLeg"].head_local - tb["LeftFoot"].head_local).length
    reach = (thigh + shin) * job.get("reach", 0.988)
    need = [0.0] * n
    for side in SIDES:
        first, last = stances[side]
        each = pf.hip_drop([tuple(a[side + "UpperLeg"]) for a in at], planted[side][0], reach)
        for i in range(first, last + 1):
            need[i % n] = max(need[i % n], each[i % n])
    drop = pf.smooth_cover(need, job.get("hip_smooth", 3))
    for side in SIDES:  # a swinging leg is shortened instead: the hips only sink for a foot on the ground
        first, last = stances[side]
        span = n - (last - first)

        def hip_at(i):
            return tuple(at[i % n][side + "UpperLeg"] - Vector((0, 0, drop[i % n])))

        ends = [pf.length(pf.sub(planted[side][0][i % n], hip_at(i))) for i in (last, first)]
        for k in range(1, span):
            # the pull starts from the stretch the leg has at toe-off and touch-down, so nothing jumps there
            start = pf.mix(ends[0], ends[1], pf.smoothstep(k / span))
            start = min(max(start, (thigh + shin) * 0.95), reach - 0.002)
            i = (last + k) % n
            planted[side][0][i] = pf.soft_reach(hip_at(i), planted[side][0][i], start, reach)
    for i in range(n):
        shift = Vector((0, 0, -drop[i]))
        hips[i] = hips[i] + shift
        for side in SIDES:
            up, low, ft, toe = (side + b for b in ("UpperLeg", "LowerLeg", "Foot", "Toes"))
            hip = at[i][up] + shift
            ankle = planted[side][0][i]
            knee = Vector(pf.solve_knee(tuple(hip), ankle, tuple(at[i][low]), tuple(at[i][up]), tuple(at[i][ft]),
                                        thigh, shin))
            frames[i][up] = (at[i][low] - at[i][up]).rotation_difference(knee - hip) @ frames[i][up]
            frames[i][low] = (at[i][ft] - at[i][low]).rotation_difference(Vector(ankle) - knee) @ frames[i][low]
            frames[i][ft] = Quaternion(planted[side][1][i])
            frames[i][toe] = frames[i][ft] @ Quaternion(pf.pitch_quat(planted[side][2][i]))
    print(f"  {job['name']}: stance L {stances['Left']} R {stances['Right']} of {n}, hips down"
          f" {max(drop) * 100:.1f} cm at most, {sum(drop) / n * 100:.1f} on average")
    return stances


def standing(job, tb):
    """A mob's standing loop from a capture: the feet stand still and the arms carry its weapon.

    Returns (frames, hips, report of the hold, the jobs "oar" fingers and grip).
    """
    frames, hips, _ = capture(job, tb)
    frames, hips = close_cycle(frames, hips)
    frames, hips = calm_trunk(frames, hips, job.get("calm", 2))
    lean_back(frames, job.get("upright", 0))
    square_up(frames, 0)
    level_head(frames, job.get("gaze", -4.0))
    middle = sum(hips, Vector()) / len(hips)
    hips = [middle + (h - middle) * job.get("bob", 1.0) for h in hips]
    for h in hips:
        h.x, h.y = h.x - middle.x, h.y - middle.y
    frames, hips = resample(frames, hips, job.get("frames", len(frames)))
    rest = key_oar.rest_of(tb)
    turns, place = key_oar.to_arrays(frames, hips)
    legs, place, short = key_oar.stand(rest, turns, place, job["stand"])
    turns.update(legs)
    grip = key_oar.read_grip()
    arms, report = key_oar.carry(rest, turns, place, grip, job["oar"])
    turns.update(arms)
    key_oar.say(job["name"], report)
    print(f"  {job['name']}: legs {short * 100:.1f} cm short")
    return (*key_oar.from_arrays(turns, place), report, grip)


def key(tgt, name, frames, hips, grip, loop=True):
    """Write a clip as an action; the last key of a loop repeats the first."""
    tb, pb = tgt.data.bones, tgt.pose.bones
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    tgt.animation_data.action = act
    n = len(frames)
    last = n if loop else n - 1
    for i in range(last + 1):
        pose = frames[i % n]
        for bn in BODY_BONES:
            parent = tb[bn].parent
            q = pose[bn] @ rt.qrot(tb[bn].matrix_local)
            if parent.name in pose:
                pq = pose[parent.name] @ rt.qrot(parent.matrix_local)
            else:
                pq = rt.qrot(parent.matrix_local)
            local = rt.qrot(parent.matrix_local).inverted() @ rt.qrot(tb[bn].matrix_local)
            pb[bn].rotation_mode = "QUATERNION"
            pb[bn].rotation_quaternion = local.inverted() @ pq.inverted() @ q
            pb[bn].keyframe_insert("rotation_quaternion", frame=i, group=bn)
        d = hips[i % n] - tb["Hips"].head_local
        pb["Hips"].location = rt.qrot(tb["Hips"].matrix_local).inverted() @ d
        pb["Hips"].keyframe_insert("location", frame=i, group="Hips")
    for bn, q in grip.items():
        pb[bn].rotation_mode = "QUATERNION"
        pb[bn].rotation_quaternion = q
        for i in (0, last):
            pb[bn].keyframe_insert("rotation_quaternion", frame=i, group=bn)
    rt.fix_quats(act)
    return act


def sole_tracks(tb, frames, hips):
    """Heel, ball and toe-tip paths of both feet, measured on the finished pose; the last sample repeats the first."""
    out = {}
    for side in SIDES:
        foot = foot_model(tb, side)
        points = [[], [], []]
        for pose, h in zip(frames + frames[:1], hips + hips[:1]):
            at = joints(tb, pose, h)
            ankle, turn = at[side + "Foot"], pose[side + "Foot"]
            ball = at[side + "Toes"]
            points[0].append(tuple(ankle + turn @ Vector(pf.sub(foot.heel, foot.ankle))))
            points[1].append(tuple(ball - Vector((0, 0, foot.ball[2]))))
            points[2].append(tuple(ball + pose[side + "Toes"] @ Vector(pf.sub(foot.tip, foot.ball))))
        out[side.lower()] = points
    return out


def skeleton_only(tgt, body_objs):
    """Drop the body meshes; a tiny skinned triangle keeps the skeleton a Skeleton3D in Godot."""
    for o in body_objs:
        if o != tgt:
            bpy.data.objects.remove(o)
    mesh = bpy.data.meshes.new("SkeletonAnchor")
    mesh.from_pydata([(0, 0, 0), (0.001, 0, 0), (0, 0.001, 0)], [], [(0, 1, 2)])
    o = bpy.data.objects.new("SkeletonAnchor", mesh)
    bpy.context.scene.collection.objects.link(o)
    o.parent = tgt
    o.vertex_groups.new(name="Hips").add([0, 1, 2], 1.0, "REPLACE")
    o.modifiers.new("Armature", "ARMATURE").object = tgt
    return o


HELPERS = ("Skirt", "Cape", "Half", "Eye", "Jaw")  # cloth and helper bones that the game drives itself


def add_idle(path, src, name="idle_sway"):
    """The approved standing idle from src (a read_glb pair), key for key; returns its clips.json entry."""
    dst = glb_clips.read_glb(path)
    glb_clips.copy_animation(src, dst, name, lambda bone, track: not any(h in bone for h in HELPERS) and (
        track == "rotation" or (track == "translation" and bone == "Hips")))
    glb_clips.write_glb(path, *dst)
    doc = dst[0]
    clip = next(a for a in doc["animations"] if a["name"] == name)
    # a bone that never moves has only its first and last key: the busiest track tells the frame rate
    times = max((doc["accessors"][x["input"]] for x in clip["samplers"]), key=lambda x: x["count"])
    keys, seconds = times["count"], times["max"][0] - times["min"][0]
    return {"frames": keys, "fps": round((keys - 1) / seconds, 3), "loop": True, "native_speed": 0.0,
            "plant_consistent": True, "sound_events": []}


CURL = {"Proximal": 24, "Intermediate": 30, "Distal": 16}


def relaxed_hands(tgt):
    """A loose half-curled hand for every loop: the captures have no fingers, and flat ones look stiff."""
    tb, out = tgt.data.bones, {}
    for side in SIDES:
        middle = tb[side + "MiddleProximal"]
        knuckles = (middle.tail_local - middle.head_local).cross(palm_of(tb, side)).normalized()
        for finger, parts in rt.FINGERS.items():
            for part in parts:
                bone = tb[f"{side}{finger}{part}"]
                axis = rt.qrot(bone.matrix_local).inverted() @ knuckles
                bend = 0 if finger == "Thumb" else CURL[part] * (1.15 if finger in ("Ring", "Little") else 1.0)
                out[bone.name] = Quaternion(axis, math.radians(bend))
    return out


def calm_hands(frames, keep=0.5):
    """Halve the swing of the wrists round their average: a marker suit makes them flap."""
    for side in SIDES:
        arm, hand = side + "LowerArm", side + "Hand"
        local = [p[arm].inverted() @ p[hand] for p in frames]
        mean = mean_quat(local)
        for p, q in zip(frames, local):
            p[hand] = p[arm] @ mean.slerp(q if mean.dot(q) >= 0 else -q, keep)


def spelled_out(job, named):
    """A job with everything filled in that it takes over from the one it is `like` (which may be like another)."""
    return {**spelled_out(named[job["like"]], named), **job} if "like" in job else dict(job)


def export(path):
    """Write the selected skeleton with all its actions."""
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_optimize_animation_size=True,
                              export_optimize_animation_keep_anim_armature=False)


def main():
    p = argparse.ArgumentParser()
    here = os.path.dirname(os.path.abspath(__file__))
    p.add_argument("--body", required=True)
    p.add_argument("--jobs", default=os.path.join(here, "locomotion_jobs.json"))
    p.add_argument("--idle-glb", help="glb that holds the approved idle_sway; leave it out for a mob's library")
    p.add_argument("--out", required=True)
    p.add_argument("--blend")
    p.add_argument("--tune", help="changes for this body, such as shieldmaiden.json")
    p.add_argument("--only", default="")
    a = p.parse_args(sys.argv[1:])
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.context.scene.render.fps = FPS
    if a.idle_glb:
        idle = glb_clips.read_glb(a.idle_glb)  # before the export: it may be the very file being replaced
        if not any(x["name"] == "idle_sway" for x in idle[0]["animations"]):
            sys.exit(f"no idle_sway in {a.idle_glb}")
        with open(os.path.splitext(a.idle_glb)[0] + ".clips.json") as fh:
            breath = json.load(fh)[split_breath.BREATH]  # what it says about the bones is not in the glb
    body_objs = rt.new_objects(lambda: bpy.ops.import_scene.gltf(filepath=a.body))
    tgt = next(o for o in body_objs if o.type == "ARMATURE")
    anchor = skeleton_only(tgt, body_objs)
    if tgt.animation_data is None:
        tgt.animation_data_create()
    grip = relaxed_hands(tgt)
    tb = tgt.data.bones
    meta, made, idle_arms = {}, [], None
    only = set(filter(None, a.only.split(",")))
    jobs = json.load(open(a.jobs))
    if a.tune:
        with open(a.tune) as fh:
            tune = json.load(fh)["loops"]
        for job in jobs:
            job.update(tune.get(job["name"], {}))
    named = {job["name"]: job for job in jobs}
    for job in jobs:
        job = spelled_out(job, named)
        if only and job["name"] not in only:
            continue
        if "stand" in job:
            frames, hips, _, hold = standing(job, tb)
            made.append(key(tgt, job["name"], frames, hips, key_oar.fist(tb, hold)))
            meta[job["name"]] = {"frames": len(frames) + 1, "fps": FPS, "loop": True, "native_speed": 0.0,
                                 "style": job["style"], "contacts": {"left": [[0.0, 1.0]], "right": [[0.0, 1.0]]},
                                 "plant_consistent": True, "sound_events": [],
                                 "weapon_grip": key_oar.grip_of_bone(key_oar.rest_of(tb), hold, a.body)}
            continue
        frames, hips, captured = capture(job, tb)
        frames, hips = close_cycle(frames, hips)
        frames, hips = smooth_step(frames, hips, job.get("key_step", 1))
        if job.get("reverse"):
            frames, hips = frames[::-1], hips[::-1]
        calm_hands(frames)
        if "calm" in job:
            frames, hips = calm_trunk(frames, hips, job["calm"])
        if job.get("even"):
            frames, hips = even_out(frames, hips, float(job["even"]))
        if job.get("mirror"):  # "direction" is the captured way until here
            frames, hips = mirrored(frames, hips)
            job["direction"] = (360 - job["direction"]) % 360
        if "steps" in job:
            frames, hips = warp_steps(frames, hips, *job["steps"])
        lean_back(frames, job.get("upright", 0))
        open_arms(frames, job.get("open_arms", 0))
        square_up(frames, job.get("stance", {}).get("left", [0])[0], job.get("chest_swing"), job.get("pelvis_swing"))
        if "arms" in job:
            scale = len(frames) / job.get("frames", len(frames))
            lands = [job["stance"][side.lower()][0] * scale for side in SIDES] if "beat" in job["arms"] else (0, 0)
            shape_arms(frames, tb, **job["arms"], lands=lands)
        level_head(frames, job.get("gaze", -4.0))
        bob = sum(h.z for h in hips) / len(hips)
        for h in hips:
            h.z = bob + (h.z - bob) * job.get("bob", 1.0)
        if "sway" in job:  # metres further over the foot that stands
            middle = sum(job["stance"]["left"]) / 2
            for i, h in enumerate(hips):
                h.x += job["sway"] * math.cos(2 * math.pi * (i - middle) / len(hips))
        if "travel" in job:
            job["legs"] = (job["travel"] - job["direction"] + 180) % 360 - 180
            turn_run(frames, hips, job["legs"])
            job["direction"] = job["travel"]
        frames, hips = resample(frames, hips, job.get("frames", len(frames)))
        speed = job.get("speed", captured)
        stances = plant(job, tb, frames, hips, speed, captured)
        n, start = len(frames), stances["Left"][0] % len(frames)
        frames, hips = frames[start:] + frames[:start], hips[start:] + hips[:start]
        contacts = {}
        for side in SIDES:
            first, last = stances[side]
            at = (first - start) % n
            contacts[side.lower()] = [[round(at / n, 4), round((at + last - first) / n, 4)]]
        fingers, rest = grip, key_oar.rest_of(tb)
        if job.get("oar"):
            hold = key_oar.read_grip()
            fingers = key_oar.fist(tb, hold)
            turns, place = key_oar.to_arrays(frames, hips)
            if idle_arms is None:
                still = standing(spelled_out(named[job["oar"]["as"]], named), tb)
                idle_arms = key_oar.to_arrays(*still[:2])[0]
            arms, report = key_oar.carry(rest, turns, place, hold, job["oar"], idle=idle_arms)
            key_oar.say(job["name"], report)
            frames, hips = key_oar.from_arrays({**turns, **arms}, place)
        made.append(key(tgt, job["name"], frames, hips, fingers))
        meta[job["name"]] = {"frames": n + 1, "fps": FPS, "loop": True, "native_speed": round(speed, 3),
                             "direction": job["direction"], "contacts": contacts}
        meta[job["name"]]["sound_events"] = sound_events(tb, frames, hips, contacts)
        if "style" in job:
            meta[job["name"]]["style"] = job["style"]
        if job.get("oar"):
            meta[job["name"]]["weapon_grip"] = key_oar.grip_of_bone(rest, hold, a.body)
        tracks = sole_tracks(tb, frames, hips)
        meta[job["name"]].update(mm.moving_contacts(tracks["left"], tracks["right"], FPS, speed,
                                                    job["direction"], contacts))
        print("  ", {k: v for k, v in meta[job["name"]].items() if k not in ("contacts", "sound_events")})
    for arm in rt._glb_cache.values():
        for c in list(arm.children):
            bpy.data.objects.remove(c)
        bpy.data.objects.remove(arm)
    ours = {x.name for x in made}
    for act in list(bpy.data.actions):
        if act.name not in ours:
            bpy.data.actions.remove(act)
    if a.blend:
        bpy.ops.wm.save_as_mainfile(filepath=a.blend)
    bpy.ops.object.select_all(action="DESELECT")
    tgt.select_set(True)
    anchor.select_set(True)
    part = a.out + ".part.glb"
    export(part)
    if a.idle_glb:
        meta["idle_sway"] = add_idle(part, idle)
        add_idle(part, idle, split_breath.BREATH)
        meta[split_breath.BREATH] = breath
    os.replace(part, a.out)
    with open(os.path.splitext(a.out)[0] + ".clips.json", "w") as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    print("wrote", a.out, sorted(meta))


if __name__ == "__main__":
    main()
