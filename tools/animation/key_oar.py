"""The chaser's oar on its captured body: the carry, the idle and the strike.

    python tools/animation/key_oar.py --body sluagh.glb --jobs tools/animation/sluagh_strike.json \
        --out assets/animation/sluagh_attacks.glb

build_sluagh.sh runs it. locomotion.py calls carry() and stand() for the loops. Trunk, hips and legs start
from captures (sluagh_strike.json names them); the blow itself is keyed on top of them, because no open
library swings a two-metre pole. The arms come last: oar_hold.py puts both hands on the shaft.

Only main() needs Blender. Positions in the key tables are (forward, right, up) in metres, times are seconds.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import oar_hold as oh  # noqa: E402
from make_oar import GRIP, LENGTH  # noqa: E402

FPS = 60
HIT = 1.25  # how much faster than its last stretch a curve runs into a "hit" key
TRUNK = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
TRUNK_SHARE = {"Hips": 0.25, "Spine": 0.5, "Chest": 0.75, "UpperChest": 1.0}  # of a turn of the chest
TO_TIP = LENGTH - GRIP  # metres from the middle of the right fist to the end of the blade
UP = np.array([0.0, 0.0, 1.0])
SIDE = np.array([1.0, 0.0, 0.0])  # a turn about it by a positive angle leans the body forward
AHEAD = np.array([0.0, -1.0, 0.0])


def curve(keys, t):
    """A smooth curve through [(time, value, "hit"?)], numbers or tuples.

    Between keys it never overshoots and it stops where it turns back, so a top is reached slowly and left
    slowly. A key marked "hit" is a corner: the value arrives there at full speed and is stopped.
    """
    times = np.array([k[0] for k in keys], float)
    v = np.array([np.atleast_1d(k[1]) for k in keys], float)
    hit = [len(k) > 2 and k[2] == "hit" for k in keys]
    step = np.diff(times)[:, None]
    slope = np.diff(v, axis=0) / step
    come, leave = np.zeros_like(v), np.zeros_like(v)
    for i in range(1, len(keys) - 1):
        a, b = slope[i - 1], slope[i]
        ha, hb = step[i - 1], step[i]
        w1, w2 = 2 * hb + ha, hb + 2 * ha
        with np.errstate(divide="ignore", invalid="ignore"):
            m = np.where(a * b > 0, (w1 + w2) / (w1 / a + w2 / b), 0.0)
        come[i] = leave[i] = m
        if hit[i]:
            come[i], leave[i] = HIT * a, 0.0
    t = np.asarray(t, float)
    i = np.clip(np.searchsorted(times, t, side="right") - 1, 0, len(keys) - 2)
    # the corner's own frame belongs to what comes before it, so that it is reached exactly
    h = step[i]
    u = np.clip((t[..., None] - times[i][..., None]) / h, 0, 1)
    out = ((2 * u ** 3 - 3 * u ** 2 + 1) * v[i] + (u ** 3 - 2 * u ** 2 + u) * h * leave[i]
           + (-2 * u ** 3 + 3 * u ** 2) * v[i + 1] + (u ** 3 - u ** 2) * h * come[i + 1])
    return out if np.ndim(keys[0][1]) else out[..., 0]


def joints(rest, turns, hips):
    """Places of the trunk's and the legs' first joints for turns of the trunk and a place of the hips."""
    at = {"Hips": np.asarray(hips, float)}
    for child, parent in (("Spine", "Hips"), ("Chest", "Spine"), ("UpperChest", "Chest"), ("Neck", "UpperChest"),
                          ("Head", "Neck"), ("LeftUpperLeg", "Hips"), ("RightUpperLeg", "Hips")):
        at[child] = at[parent] + oh.qrot(turns[parent], np.array(rest[child], float) - np.array(rest[parent], float))
    return at


def add_turn(turns, forward=0.0, left=0.0, tilt=0.0, hips=TRUNK_SHARE["Hips"]):
    """Lean the trunk forward, turn it to its left and tilt it to its right, in degrees at the chest."""
    for bone, share in {**TRUNK_SHARE, "Hips": hips}.items():
        q = oh.qmul(oh.about(UP, np.radians(left) * share), oh.qmul(
            oh.about(SIDE, np.radians(forward) * share), oh.about(-AHEAD, np.radians(tilt) * share)))
        turns[bone] = oh.qmul(q, turns[bone])


def grips_of(rest, spec):
    return {side: oh.Grip(rest, side, spec["lean"][side.lower()]) for side in oh.SIDES}


def shoulders_of(rest, turns, at):
    """The middle between both shoulder joints when the collarbones rest, per frame."""
    middle = (np.array(rest["LeftUpperArm"], float) + np.array(rest["RightUpperArm"], float)) / 2
    return at["UpperChest"] + oh.qrot(turns["UpperChest"], middle - np.array(rest["UpperChest"], float))


def direction(azimuth, droop):
    """The shaft's way to the blade: degrees clockwise from straight ahead seen from above, and down."""
    a, d = np.radians(azimuth), np.radians(droop)
    return np.stack([-np.sin(a) * np.cos(d), -np.cos(a) * np.cos(d), -np.sin(d)], -1)


def arm_joints(turns, side):
    """The turns of one arm's three joints under their parents."""
    chain = [turns[side + b] for b in ("Shoulder", "UpperArm", "LowerArm", "Hand")]
    return [oh.qmul(oh.qinv(a), b) for a, b in zip(chain, chain[1:])]


def near_to(turns, most, soft, sides=oh.SIDES):
    """What hold_both needs to keep these arms within `most` degrees of the first frame of these turns."""
    return {"most": most, "soft": soft, **{side: [q[0] for q in arm_joints(turns, side)] for side in sides}}


def carry(rest, turns, hips, grip_spec, spec, loop=True, idle=None):
    """The heavy low carry over a loop: returns the turns of both arms and a report.

    spec: "hold" (forward, right, up) of the right fist from the middle of the shoulders, "azimuth" and
    "droop" of the shaft, "lag" frames by which the oar follows the body, "heave" degrees the blade dips
    per centimetre the shoulders are ahead of it. The body's `turns` get "turn" degrees to the left first.
    idle: the turns of the idle; the right arm then stays near them, so that one loop blends into the next.
    """
    add_turn(turns, left=spec.get("turn", 0.0), hips=0.0)
    at = joints(rest, turns, hips)
    middle = shoulders_of(rest, turns, at)
    late = lambda x, by: np.roll(oh.smooth(x, spec.get("calm", 4), loop), by, 0) if loop else x  # noqa: E731
    lag = spec.get("lag", 3)
    hold = late(middle, lag) + oh.fru(*spec["hold"])
    dip = (middle[:, 2] - late(middle, 2 * lag)[:, 2]) * 100 * spec.get("heave", 1.5)
    aside = (middle[:, 0] - late(middle, 2 * lag)[:, 0]) * 100 * spec.get("swing", 1.0)
    shaft = direction(spec["azimuth"] - aside, spec["droop"] + dip)
    arms, report = oh.hold_both(turns["UpperChest"], at["UpperChest"], hold, shaft, rest, grips_of(rest, grip_spec),
                                spec.get("spacing", grip_spec["spacing"]), loop, grip_spec.get("taste"),
                                near=near_to(idle, 40, 8, ("Right",)) if idle else None)
    return arms, report


def leg(rest, side, hip, ankle, knee_way):
    """Turns of thigh and shin that put the ankle there, the knee towards knee_way."""
    up0, low0, foot0 = (np.array(rest[side + b], float) for b in ("UpperLeg", "LowerLeg", "Foot"))
    thigh, shin = np.linalg.norm(low0 - up0), np.linalg.norm(foot0 - low0)
    line = ankle - hip
    far = np.linalg.norm(line, axis=-1)
    d = np.minimum(far, (thigh + shin) * 0.994)
    axis = oh.unit(line)
    x = (d * d + thigh ** 2 - shin ** 2) / (2 * d)
    h = np.sqrt(np.maximum(thigh ** 2 - x * x, 1e-10))
    way = oh.unit(knee_way - axis * np.sum(knee_way * axis, -1, keepdims=True))
    knee = hip + axis * x[:, None] + way * h[:, None]
    a0, f0 = oh.unit(low0 - up0), oh.unit(foot0 - low0)
    a, f = oh.unit(knee - hip), oh.unit(ankle - knee)
    side0 = np.cross(np.array([0.0, -1.0, 0.0]), UP)
    hinge = np.cross(way, -axis)
    out = {side + "UpperLeg": oh.frame_turn(a0, np.cross(a0, side0), a, np.cross(a, hinge)),
           side + "LowerLeg": oh.frame_turn(f0, np.cross(f0, side0), f, np.cross(f, hinge))}
    return out, far - d


def foot(rest, side, place, yaw, heel):
    """Ankle places and turns of foot and toes: the ball stands at `place`, the heel is lifted by degrees.

    place is (forward, right, up) of the ball from under the rest pose's hips, yaw degrees outward.
    """
    ankle0, ball0 = np.array(rest[side + "Foot"], float), np.array(rest[side + "Toes"], float)
    n = len(place)
    turn = oh.about(UP, np.radians(np.broadcast_to(yaw, n)) * oh.SIGN[side])
    ball = np.stack([-place[:, 1], -place[:, 0], place[:, 2] + ball0[2]], -1)
    lifted = oh.qmul(turn, oh.about(SIDE, np.radians(np.broadcast_to(heel, n))))
    return ball + oh.qrot(lifted, ankle0 - ball0), {side + "Foot": lifted, side + "Toes": turn}


def legs(rest, hips_turn, hip_at, feet, knees_out):
    """Both legs onto given feet; feet: {side: (ankles, {bone: turns})}. Returns (turns, metres out of reach)."""
    turns, short = {}, 0.0
    for side in oh.SIDES:
        ankle, own = feet[side]
        ahead = oh.qrot(own[side + "Toes"], AHEAD) + 0.6 * oh.qrot(hips_turn, AHEAD)
        ahead = oh.unit(ahead) + np.array([oh.SIGN[side], 0, 0]) * knees_out
        pair, off = leg(rest, side, hip_at[side + "UpperLeg"], ankle, ahead)
        turns.update(own)
        turns.update(pair)
        short = max(short, float(np.max(off)))
    return turns, short


def stand(rest, turns, hips, spec):
    """Plants both feet of a standing loop flat where spec says and solves the legs to them."""
    n = len(hips)
    hips = hips + oh.fru(*spec.get("hips", (0, 0, 0)))
    at = joints(rest, turns, hips)
    feet = {side: foot(rest, side, np.tile([*spec[side.lower()]["at"], 0.0], (n, 1)), spec[side.lower()]["yaw"], 0.0)
            for side in oh.SIDES}
    out, short = legs(rest, turns["Hips"], at, feet, spec.get("knees_out", 0.1))
    return out, hips, short


def resample(track, at, turn=False):
    """A loop's track read at fractional frames."""
    n = len(track)
    i = np.floor(at).astype(int)
    u = (at - i)[:, None]
    a, b = track[i % n], track[(i + 1) % n]
    if turn:
        b = np.where(np.sum(a * b, -1, keepdims=True) < 0, -b, b)
        return oh.unit(a * (1 - u) + b * u)
    return a * (1 - u) + b * u


def mix(a, b, w):
    b = np.where(np.sum(a * b, -1, keepdims=True) < 0, -b, b)
    return oh.unit(a * (1 - w[:, None]) + b * w[:, None])


def strike(rest, idle, chop, grip_spec, stance, spec):
    """The blow. idle: (turns, hips) of the idle's first frame, arms too, and the report of its carry;
    chop: (turns, hips) of a captured chop's loop. Returns (turns, hips, report)."""
    t = np.arange(round(spec["seconds"] * FPS) + 1) / FPS
    n = len(t)
    still, hips0, held = idle
    chopped, _ = chop
    phase = curve(spec["chop"], t) * len(chopped["Hips"])
    weight = curve(spec["captured"], t)
    turns = {b: mix(np.tile(still[b][0], (n, 1)), resample(chopped[b], phase, True), weight) for b in TRUNK}
    lean, left, tilt = curve(spec["trunk"], t).T
    add_turn(turns, lean, left, tilt)
    # the head holds its own way to look; the neck stands between it and the chest
    pitch, yaw = curve(spec["look"], t).T
    look = oh.qmul(oh.about(UP, np.radians(yaw)), oh.about(SIDE, np.radians(pitch)))
    look = mix(np.tile(still["Head"][0], (n, 1)), look, np.minimum(1, np.minimum(t, t[-1] - t) / 0.2))
    turns["Head"] = look
    turns["Neck"] = mix(turns["UpperChest"], look, np.full(n, 0.5))
    for bone in ("Neck",):
        turns[bone] = mix(np.tile(still[bone][0], (n, 1)), turns[bone],
                          np.minimum(1, np.minimum(t, t[-1] - t) / 0.2))
    move = curve(spec["hips"], t)
    hips = hips0[0] + np.stack([-move[:, 1], -move[:, 0], move[:, 2]], -1)
    at = joints(rest, turns, hips)
    feet = {}
    for side in oh.SIDES:
        own = stance[side.lower()]
        step = curve(spec["feet"][side.lower()], t)
        place = np.tile([*own["at"], 0.0], (n, 1)) + step[:, :3]
        feet[side] = foot(rest, side, place, own["yaw"] + step[:, 3], step[:, 4])
    low, short = legs(rest, turns["Hips"], at, feet, stance.get("knees_out", 0.1))
    turns.update(low)
    first, way = held["hold"][0], held["shaft"][0]
    place = [(k[0], (-first[1], -first[0], first[2]) if k[1] == "carry" else k[1], *k[2:]) for k in spec["hold"]]
    place = curve(place, t)
    hold = np.stack([-place[:, 1], -place[:, 0], place[:, 2]], -1)
    # the shaft's angle from upright, forward positive, in a plane turned clockwise from straight ahead
    fall, round_to = math.degrees(math.acos(way[2])), math.degrees(math.atan2(-way[0], -way[1]))
    carried = {"carry": (-fall, round_to - 180), "carry again": (fall, round_to)}
    angle = np.radians(curve([(k[0], carried.get(str(k[1]), k[1]), *k[2:]) for k in spec["shaft"]], t))
    shaft = np.stack([-np.sin(angle[:, 0]) * np.sin(angle[:, 1]), -np.sin(angle[:, 0]) * np.cos(angle[:, 1]),
                      np.cos(angle[:, 0])], -1)
    spacing = curve(spec["spacing"], t)
    ends = {side: {"hand": held[side]["hand"][[0, 0]], "elbow": held[side]["elbow"][[0, 0]]} for side in oh.SIDES}
    # a flinch may break the blow off on any frame: no joint then has a long way back to the carry
    ends["Right"]["ends"] = 0
    windows = [tuple(round(x * FPS) for x in w) for w in spec["arm_leads"]]
    near = near_to(still, spec["most_away"], spec["soft"])
    arms, report = oh.hold_both(turns["UpperChest"], at["UpperChest"], hold, shaft, rest, grips_of(rest, grip_spec),
                                spacing, False, grip_spec.get("strike_taste"), ends, near=near, windows=windows)
    turns.update(arms)
    report.update(short_leg=short, tip=report["hold"] + report["shaft"] * TO_TIP, head=at["Head"], t=t)
    return turns, hips, report


def to_arrays(frames, hips):
    """locomotion.py's list of poses as one array per bone."""
    return ({b: np.array([tuple(p[b]) for p in frames]) for b in frames[0]}, np.array([tuple(h) for h in hips]))


def from_arrays(turns, hips):
    from mathutils import Quaternion, Vector
    n = len(hips)
    return ([{b: Quaternion(tuple(q[i])) for b, q in turns.items()} for i in range(n)], [Vector(tuple(h)) for h in hips])


def rest_of(bones):
    return {b.name: tuple(b.head_local) for b in bones}


def say(name, report):
    for side in oh.SIDES:
        r = report[side]
        print(f"   {name} {side:5}: wrist bends {r['bend'].mean():.0f} ({r['bend'].max():.0f} at most), twist "
              f"{r['twist'].min():.0f}..{r['twist'].max():.0f}, upper arm spin {r['spin'].min():.0f}.."
              f"{r['spin'].max():.0f}, {r['gap'].max() * 1000:.0f} mm off the shaft, {r['short'].max() * 100:.1f} cm short")


def fist(bones, spec):
    """Closed fingers round the shaft, as rotations of the finger bones."""
    from mathutils import Quaternion
    return {name: Quaternion(q) for name, q in spec["fingers"].items() if name in bones}


def main():
    import argparse

    import bpy
    import locomotion as loco
    import retarget as rt

    p = argparse.ArgumentParser()
    p.add_argument("--body", required=True)
    p.add_argument("--jobs", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "sluagh_strike.json"))
    p.add_argument("--loops", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "sluagh_jobs.json"))
    p.add_argument("--out", required=True)
    a = p.parse_args(sys.argv[1:])
    with open(a.jobs) as fh:
        spec = json.load(fh)
    with open(a.loops) as fh:
        idle_job = next(j for j in json.load(fh) if j["name"] == spec["starts_from"])
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.context.scene.render.fps = FPS
    body = rt.new_objects(lambda: bpy.ops.import_scene.gltf(filepath=a.body))
    rig = next(o for o in body if o.type == "ARMATURE")
    anchor = loco.skeleton_only(rig, body)
    if rig.animation_data is None:
        rig.animation_data_create()
    bones = rig.data.bones
    rest = rest_of(bones)
    grip_spec = read_grip()
    idle_frames, idle_hips, held, _ = loco.standing(idle_job, bones)
    idle = (*to_arrays(idle_frames, idle_hips), held)
    frames, hips, _ = loco.capture(spec["capture"], bones)
    frames, hips = loco.close_cycle(frames, hips)
    frames, hips = loco.calm_trunk(frames, hips, 1.5)
    turns, place, report = strike(rest, idle, to_arrays(frames, hips), grip_spec, idle_job["stand"], spec)
    say(spec["name"], report)
    act = loco.key(rig, spec["name"], *from_arrays(turns, place), fist(bones, grip_spec), loop=False)
    for arm in rt._glb_cache.values():
        for child in list(arm.children):
            bpy.data.objects.remove(child)
        bpy.data.objects.remove(arm)
    for other in list(bpy.data.actions):
        if other != act:
            bpy.data.actions.remove(other)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    anchor.select_set(True)
    loco.export(a.out)
    meta = {spec["name"]: {
        "frames": len(place), "fps": FPS, "loop": False, "native_speed": 0.0, "style": "sluagh",
        "events": spec["events"], "plants": spec["plants"], "sound_events": spec["sound_events"],
        "weapon_grip": grip_of_bone(rest, grip_spec, a.body)}}
    with open(os.path.splitext(a.out)[0] + ".clips.json", "w") as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
    print("wrote", a.out)


def read_grip():
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "oar_grip.json")) as fh:
        return json.load(fh)


def grip_of_bone(rest, grip_spec, body):
    """The `weapon_grip` entry of the clips: the oar under the body's RightHand bone, in glTF axes."""
    import glb_clips
    doc, _ = glb_clips.read_glb(body)
    nodes = {n.get("name"): i for i, n in enumerate(doc["nodes"])}
    parent = {c: i for i, n in enumerate(doc["nodes"]) for c in n.get("children", [])}
    turn, i = np.array([1.0, 0.0, 0.0, 0.0]), nodes["RightHand"]
    while i is not None:
        x, y, z, w = doc["nodes"][i].get("rotation", (0, 0, 0, 1))
        turn = oh.qmul((w, x, y, z), turn)
        i = parent.get(i)
    return oh.weapon_grip(grips_of(rest, grip_spec)["Right"], turn)


if __name__ == "__main__":
    main()
