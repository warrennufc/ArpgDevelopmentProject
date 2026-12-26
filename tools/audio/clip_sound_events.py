#!/usr/bin/env python3
"""Measure the sound events of animation clips straight from a glb.

Writes data/audio/sound_events/<rig>.json, the table SoundEventTable installs
as animation markers. Marker names and meanings: docs/audio/combat-sound-events.md.

    python tools/audio/clip_sound_events.py hero.glb --rig castaway
    python tools/audio/clip_sound_events.py hero.glb --rig castaway --check
    python tools/audio/clip_sound_events.py --check          # files only, no glb

--check changes nothing: it validates the written tables and, when a glb is
given, measures it again and fails if the table is out of date. Needs numpy only.

How each event is measured (forward kinematics on the clip's own keys):

foot     Heel and toe height come from the skinned boot soles. A part is planted
         when it is within PLANT_BAND of its own lowest point in the next
         LOOKAHEAD keys, has stopped falling, and stands still relative to the
         ground. No fixed floor is used, because several clips hover or sink by a
         few centimetres. In a loop the ground moves at the clip's own speed.
scuff    As foot, but the foot never lifted: it slid along the ground.
land     Both feet plant within two keys after both were in the air, or a dash
         brakes.
whoosh   The weapon tip speeds up into the arc that brings it to its contact, at
         least LEAD before it.
contact  Animation's own rule (tools/animation/key_twohand.py, measured_contact):
         a sweep crosses the aim line, a chop comes down to CHOP_HEIGHT, a thrust
         reaches 85 % of its extension.

If a clip already carries `sound_events` (glTF animation extras, or --meta
JSON), those are used untouched: Animation owns them (issue #120).
"""

import argparse
import json
import struct
import sys
from pathlib import Path

import numpy as np

OUT_DIR = Path(__file__).resolve().parents[2] / "data" / "audio" / "sound_events"

AXE, TARGE, SKEAN_R, SKEAN_L, WAND, SPARTH = (
    "MainHand_BeardedAxe", "OffHand_Targe", "MainHand_Skean", "OffHand_Skean", "MainHand_Wand", "MainHand_Sparth")
READY = ("bowready", "daggerready", "shieldready", "wandready")
LOOPS = ["walk", "run_jog_100style", "walk_heavy", "run_heavy", "walk_heavy_carry", "run_heavy_carry"]
LOOPS += [f"{base}_{r}" for base in ("walk", "run_jog_100style") for r in READY]
# clip: (weapon node, how it strikes)
ATTACKS = {
    "sword_a_heavy": (AXE, "sweep"), "sword_b_heavy": (AXE, "sweep"), "sword_c_heavy": (AXE, "thrust"),
    "dash_sword": (AXE, "sweep"),
    "skean_slash": (SKEAN_R, "sweep"), "skean_jab": (SKEAN_L, "thrust"), "skean_thrust": (SKEAN_R, "thrust"),
    "shield_bash": (TARGE, "thrust"),
    "sword_combo": (AXE, "sweep"),
    "twohand_chop": (SPARTH, "chop"), "twohand_cut": (SPARTH, "sweep"),
    "twohand_jab": (SPARTH, "butt"), "twohand_rising": (SPARTH, "sweep"),
}
HEAVY = {"sword_a_heavy", "sword_b_heavy", "sword_c_heavy", "sword_combo",
         "twohand_chop", "twohand_cut", "twohand_rising"}
DODGES = {"leap_start", "roll", "dash_sword", "blink_out", "blink_in"}
OTHERS = ["leap_land", "bow_shot", "bow_draw", "bow_release", "spell_cast_wand", "death"]
CLIPS = LOOPS + list(ATTACKS) + sorted(DODGES - set(ATTACKS)) + OTHERS

EVENTS = {
    "foot:l", "foot:r", "scuff:l", "scuff:r", "land", "cloth", "breath", "effort", "whoosh", "contact", "grip",
    "dodge", "bow:draw", "bow:release", "cast:charge", "cast", "vocal", "body:fall"}

PLANT_BAND = 0.015  # m above the sole part's own lowest point
ACTION_BAND = 0.08  # the same in an attack or dodge: the hips sink and carry the planted foot down too
LOOKAHEAD = 6  # keys in which that lowest point is looked for
STILL_SPEED = 0.95  # m/s over the ground; more than this is still swinging
FALL_SPEED = 0.6  # m/s downward; more than this has not touched down yet
ACTION_FALL = 1.0  # the same in an attack or dodge
STRIDE_SPEED = 3.0  # m/s; a foot that got this fast took a step, however low it was carried
LIFT = 0.05  # m a foot must rise in its swing for the plant to be a step
MIN_SWING = 0.2  # m over the ground before a stop counts as an event at all
AIRBORNE = 0.12  # m above the landing height
STRIKE = 0.5  # share of the clip's top tip speed a crossing needs to be a strike, not a wind-up
LEAD = 0.05  # s a whoosh needs before its hit to be heard as a swing
ARC = 0.6  # share of a swing's top speed at which its fast arc starts
TUMBLE_HEIGHT = 0.18  # m, a hand or shoulder joint this low is on the ground
CHOP_HEIGHT = 0.3  # m, Animation's contact height for a chop

TYPES = {5120: "i1", 5121: "u1", 5122: "i2", 5123: "u2", 5125: "u4", 5126: "f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    """Just enough glTF: node tree, animation sampling, skinned vertices."""

    def __init__(self, path):
        data = Path(path).read_bytes()
        if data[:4] != b"glTF":
            sys.exit(f"{path} is not a glb (a Git LFS pointer?)")
        size = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20 + size])
        self.bin = data[28 + size:]
        self.nodes = self.doc["nodes"]
        self.parent = [-1] * len(self.nodes)
        for i, node in enumerate(self.nodes):
            for child in node.get("children", []):
                self.parent[child] = i
        self.index = {node.get("name"): i for i, node in enumerate(self.nodes)}
        self.order = [i for i, p in enumerate(self.parent) if p < 0]
        for i in self.order:  # grows while it runs: parents always come first
            self.order += self.nodes[i].get("children", [])
        self.clips = {a["name"]: a for a in self.doc.get("animations", [])}

    def accessor(self, i):
        acc = self.doc["accessors"][i]
        view = self.doc["bufferViews"][acc["bufferView"]]
        dtype, width = np.dtype("<" + TYPES[acc["componentType"]]), WIDTH[acc["type"]]
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        stride = view.get("byteStride", dtype.itemsize * width)
        out = np.ndarray((acc["count"], width), dtype, self.bin, start, (stride, dtype.itemsize)).astype(float)
        if acc.get("normalized"):
            out /= np.iinfo(dtype).max
        return out

    def key_times(self, clip):
        """The clip's densest key track, which is its frame grid."""
        tracks = [self.accessor(s["input"])[:, 0] for s in self.clips[clip]["samplers"]]
        return max(tracks, key=len)

    def pose(self, clip, times):
        """World matrices [node, time, 4, 4]; clip None is the rest pose."""
        n, steps = len(self.nodes), len(times)
        trs = {"translation": np.zeros((n, steps, 3)), "rotation": np.zeros((n, steps, 4)),
               "scale": np.ones((n, steps, 3))}
        trs["rotation"][..., 3] = 1.0
        for i, node in enumerate(self.nodes):
            for path, value in trs.items():
                if path in node:
                    value[i] = node[path]
        for channel in self.clips[clip]["channels"] if clip else []:
            sampler = self.clips[clip]["samplers"][channel["sampler"]]
            keys, values = self.accessor(sampler["input"])[:, 0], self.accessor(sampler["output"])
            path, node = channel["target"]["path"], channel["target"]["node"]
            if len(keys) == 1:
                trs[path][node] = values
                continue
            k = np.clip(np.searchsorted(keys, times, "right") - 1, 0, len(keys) - 2)
            f = np.clip((times - keys[k]) / (keys[k + 1] - keys[k]), 0, 1)[:, None]
            if sampler.get("interpolation") == "STEP":
                f = np.floor(f)
            a, b = values[k], values[k + 1]
            if path == "rotation":  # take the short way round: exporters may flip signs
                b = np.where((a * b).sum(1, keepdims=True) < 0, -b, b)
            trs[path][node] = a * (1 - f) + b * f
        q = trs["rotation"] / np.linalg.norm(trs["rotation"], axis=-1, keepdims=True)
        x, y, z, w = np.moveaxis(q, -1, 0)
        rot = np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
                        2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
                        2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)
        world = np.zeros((n, steps, 4, 4))
        world[..., :3, :3] = rot.reshape(n, steps, 3, 3) * trs["scale"][:, :, None, :]
        world[..., :3, 3] = trs["translation"]
        world[..., 3, 3] = 1.0
        for i in self.order:
            if self.parent[i] >= 0:
                world[i] = world[self.parent[i]] @ world[i]
        return world

    def vertices(self, node, attribute):
        prims = self.doc["meshes"][self.nodes[node]["mesh"]]["primitives"]
        return np.concatenate([self.accessor(p["attributes"][attribute]) for p in prims])


class Soles:
    """The heel and toe patch of each boot, skinned."""

    def __init__(self, glb, mesh="Feet_Boots"):
        node = glb.index[mesh]
        points = glb.vertices(node, "POSITION")
        joints = glb.vertices(node, "JOINTS_0").astype(int)
        weights = glb.vertices(node, "WEIGHTS_0")
        weights = weights / weights.sum(1, keepdims=True)
        skin = glb.doc["skins"][glb.nodes[node]["skin"]]
        self.joints = skin["joints"]
        self.inverse = glb.accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        self.patches = {}
        for side, sign in (("l", 1), ("r", -1)):
            foot = points[:, 0] * sign > 0
            sole = foot & (points[:, 1] < points[foot, 1].min() + 0.03)
            z = points[sole, 2]
            for part, near in (("heel", points[:, 2] < z.min() + 0.09), ("toe", points[:, 2] > z.max() - 0.12)):
                pick = sole & near
                self.patches[side, part] = (points[pick], joints[pick], weights[pick])

    def track(self, world, side, part):
        """(height of the lowest vertex, mean ground position [x, z]) per key."""
        points, joints, weights = self.patches[side, part]
        homogeneous = np.c_[points, np.ones(len(points))]
        skinned = np.zeros((world.shape[1], len(points), 3))
        for column in range(4):
            for j in np.unique(joints[:, column]):
                v = np.flatnonzero((joints[:, column] == j) & (weights[:, column] > 0))
                matrix = (world[self.joints[j]] @ self.inverse[j])[:, :3]
                skinned[:, v] += weights[v, column][None, :, None] * np.einsum("tab,vb->tva", matrix, homogeneous[v])
        return skinned[..., 1].min(1), skinned[..., [0, 2]].mean(1)


class Foot:
    """Per-key numbers of one foot, wrapped round for a loop."""

    def __init__(self, soles, world, side, dt, loop):
        self.height, self.velocity = {}, {}
        for part in ("heel", "toe"):
            height, ground = soles.track(world, side, part)
            velocity = np.diff(ground, axis=0) / dt
            if loop:  # the last key repeats the first
                height = height[:-1]
            else:
                velocity = np.vstack([velocity, np.zeros((1, 2))])
            self.height[part], self.velocity[part] = height, velocity
        self.low = np.minimum(self.height["heel"], self.height["toe"])

    def low_velocity(self):
        heel = self.height["heel"] < self.height["toe"]
        return np.where(heel[:, None], self.velocity["heel"], self.velocity["toe"])


def loop_velocity(feet):
    """How the ground moves under an in-place loop: the lower foot's median velocity.
    The half of the cycle in which a foot is lowest is its stance."""
    samples = []
    for foot in feet.values():
        stance = foot.low <= np.quantile(foot.low, 0.4)
        samples.append(foot.low_velocity()[stance])
    return np.median(np.concatenate(samples), axis=0)


def foot_stops(foot, ground, dt, loop, travels=False):
    """[(key, lifted, first moving key)] each time the foot comes to rest on the ground.
    In a loop a key may run past the end; callers wrap it. travels: the clip carries the
    whole body, so a fast foot is not yet a stride."""
    n = len(foot.low)
    still, sinking = np.zeros(n, bool), np.ones(n, bool)
    for part in ("heel", "toe"):
        height = foot.height[part]
        ahead = [height[(k + np.arange(LOOKAHEAD + 1)) % n] if loop else height[k:k + LOOKAHEAD + 1] for k in range(n)]
        above = np.array([height[k] - a.min() for k, a in enumerate(ahead)])
        fall = np.array([(a[0] - a[1]) / dt if len(a) > 1 else 0.0 for a in ahead])
        slow = np.linalg.norm(foot.velocity[part] - ground, axis=1) < STILL_SPEED
        still |= (above < PLANT_BAND) & (fall <= FALL_SPEED) & slow
        sinking &= (above < ACTION_BAND) & (fall <= ACTION_FALL) & slow
    speed = np.linalg.norm(foot.low_velocity() - ground, axis=1)
    keys = range(n) if not loop else range(int(np.argmax(still)), int(np.argmax(still)) + n + 1)
    stops, moving_from = [], None
    for k in keys:
        if not still[k % n]:
            moving_from = k if moving_from is None else moving_from
        elif moving_from is not None:
            swing = np.arange(moving_from, k)
            travel = speed[swing % n].sum() * dt
            # from the higher end, so a foot carried down by sinking hips was not lifted
            lift = foot.low[swing % n].max() - max(foot.low[k % n], foot.low[(moving_from - 1) % n] if loop or moving_from else -np.inf)
            hanging = foot.low[k % n] > foot.low.min() + AIRBORNE  # held still in the air
            fastest = int(speed[swing % n].argmax())
            stride = not loop and not travels and speed[swing[fastest]] > STRIDE_SPEED
            if stride:  # it landed when heel and toe came to rest, though the hips still sank
                k = next((int(j) for j in swing[fastest:] if sinking[j]), k)
            if not hanging and (travel > MIN_SWING or lift > LIFT):
                # every stride of a loop is a step, however low the foot is carried
                stops.append((k, loop or stride or lift > LIFT, moving_from))
            moving_from = None
    return stops


def feet_events(feet, ground, dt, loop, hips):
    stops = {side: foot_stops(foot, ground, dt, loop, hips is not None) for side, foot in feet.items()}
    events, both = [], []
    if not loop:
        for left in stops["l"]:
            for right in stops["r"]:
                first, last = sorted((left[0], right[0]))
                since = max(left[2], right[2])
                if last - first > 2 or first <= since:
                    continue
                height = np.minimum(feet["l"].low, feet["r"].low)
                if height[since:first].max(initial=-1.0) > height[last] + AIRBORNE:
                    events.append((first, "land"))
                    both += [("l", left[0]), ("r", right[0])]
    for side, found in stops.items():
        for key, lifted, since in found:
            if (side, key) in both:
                continue
            if lifted:
                events.append((key, f"foot:{side}"))
                continue
            # a slide: sound it where the foot is down again and past its fastest point
            swing = np.arange(since, key + 1) % len(feet[side].low)
            speed = np.linalg.norm(feet[side].low_velocity()[swing] - ground, axis=1)
            peak = int(speed.argmax())
            low = feet[side].low
            down = [k for k in swing[peak:] if abs(low[k] - low[key % len(low)]) < 0.025]
            events.append((int(down[0]) if down else key, f"scuff:{side}"))
    if hips is not None:
        speed = np.linalg.norm(np.diff(hips, axis=0), axis=1) / dt
        peak = int(speed.argmax())
        brake = peak + int(np.argmax(speed[peak:] < 0.4 * speed[peak]))
        events = [e for e in events if e[0] > brake + 4 or e[0] < peak and not e[1].startswith("scuff")]
        events.append((brake, "land"))
    return events


def crossing(times, values, level):
    """Time at which a value first comes up to a level, between keys."""
    k = int(np.argmax(values >= level))
    if k == 0:
        return float(times[0])
    f = (level - values[k - 1]) / (values[k] - values[k - 1])
    return float(times[k - 1] + f * (times[k] - times[k - 1]))


def weapon_points(glb, node, hand, world, rest):
    """(edge, butt, lowest height) of the weapon per key: the points farthest from and
    nearest to the hand's end of it, and the height of whatever part hangs lowest."""
    points = np.c_[glb.vertices(node, "POSITION"), np.ones(len(glb.vertices(node, "POSITION")))]
    if "Targe" in glb.nodes[node]["name"]:
        centre = points.mean(0)
        return (world[node] @ centre)[:, :3], None, None
    placed = (rest[node, 0] @ points.T).T[:, :3]
    far = np.linalg.norm(placed - rest[hand, 0, :3, 3], axis=1).argmax()
    butt = np.linalg.norm(placed - placed[far], axis=1).argmax()
    lowest = (world[node] @ points.T)[:, 1].min(1)
    return (world[node] @ points[far])[:, :3], (world[node] @ points[butt])[:, :3], lowest


def contacts(times, speed, tip, root, kind, lowest):
    """Every moment the weapon reaches its hit point."""
    ahead, side = tip[:, 2] - root[2], tip[:, 0] - root[0]
    if kind == "sweep":
        # as in Animation's rule, the first 0.1 s cannot be a hit yet
        crossed = np.flatnonzero((np.sign(side[1:]) != np.sign(side[:-1])) & (times[1:] > 0.1))
        found = []
        for k in crossed:
            f = side[k] / (side[k] - side[k + 1])
            if ahead[k] + f * (ahead[k + 1] - ahead[k]) > 0 and speed[k] >= STRIKE * speed.max():
                found.append(float(times[k] + f * (times[k + 1] - times[k])))
        return found
    if kind == "chop":
        head_down = np.where(ahead > 0, -lowest, -np.inf)
        return [crossing(times, head_down, -CHOP_HEIGHT)]
    return [crossing(times, ahead, 0.85 * ahead.max())]


def swing_events(times, tip, root, kind, lowest):
    """A whoosh and a contact for each strike in the clip."""
    dt = times[1] - times[0]
    speed = np.linalg.norm(np.diff(tip, axis=0), axis=1) / dt
    events = []
    for contact in contacts(times, speed, tip, root, kind, lowest):
        near = np.flatnonzero((times[:-1] > contact - 0.1 - dt) & (times[:-1] <= contact))
        k = int(near[speed[near].argmax()])
        arc = ARC * speed[k]
        while k > 0 and speed[k - 1] >= arc:
            k -= 1
        start = max(0.0, min(float(times[k]), contact - LEAD))
        events += [(start, "whoosh"), (contact, "contact")]
    return events


def swing_peaks(world, glb, loop_keys):
    """Two keys per cycle where the arms and legs swing fastest against the body."""
    hips = world[glb.index["Hips"], :, :3, 3]
    total = np.zeros(loop_keys)
    for name in ("LeftHand", "RightHand", "LeftLowerLeg", "RightLowerLeg"):
        total += np.linalg.norm(np.diff(world[glb.index[name], :, :3, 3] - hips, axis=0), axis=1)
    smooth = sum(np.roll(total, s) for s in (-2, -1, 0, 1, 2))
    half = loop_keys // 2
    pair = smooth[:half] + smooth[half:2 * half]  # best pair half a cycle apart, then each on its own
    first = int(pair.argmax())
    keys = []
    for centre in (first, first + half):
        near = np.arange(centre - half // 4, centre + half // 4 + 1) % loop_keys
        keys.append(int(near[smooth[near].argmax()]))
    return keys


def measure(glb, soles, rest, clip):
    times = glb.key_times(clip)
    dt = float(np.median(np.diff(times)))
    world = glb.pose(clip, times)
    loop = clip in LOOPS
    feet = {side: Foot(soles, world, side, dt, loop) for side in "lr"}
    hips = world[glb.index["Hips"], :, :3, 3]
    ground = loop_velocity(feet) if loop else np.zeros(2)
    keyed = feet_events(feet, ground, dt, loop, hips if clip.startswith("dash") else None)
    events = []
    hips_speed = np.linalg.norm(np.diff(hips, axis=0), axis=1) / dt

    if loop:
        keyed += [(k, "cloth") for k in swing_peaks(world, glb, len(times) - 1)]
    elif clip in DODGES | HEAVY or clip == "leap_land":
        keyed.append((int(hips_speed.argmax()), "cloth"))
    if clip in DODGES:
        moving = np.zeros(len(times) - 1)
        for name in ("Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot"):
            path = world[glb.index[name], :, :3, 3]
            moving = np.maximum(moving, np.linalg.norm(np.diff(path, axis=0), axis=1) / dt)
        # blink_in starts with the hero appearing, which is the event itself
        keyed.append((0 if clip == "blink_in" else int(np.argmax(moving > 0.5)), "dodge"))
    if clip in HEAVY or clip in DODGES - {"blink_in"}:
        keyed.append((0, "effort"))
    if clip in ATTACKS:
        name, kind = ATTACKS[clip]
        hand = glb.index["LeftHand" if name.startswith("OffHand") else "RightHand"]
        far, butt, lowest = weapon_points(glb, glb.index[name], hand, world, rest)
        events += swing_events(times, butt if kind == "butt" else far, hips[0], kind, lowest)
    if clip == "roll":
        # hands and shoulders meet the ground well before the feet come round
        upper = np.min([world[glb.index[n], :, 1, 3] for n in ("Head", "UpperChest", "LeftHand", "RightHand")], 0)
        down = int(np.argmax(upper < TUMBLE_HEIGHT))
        keyed = [e for e in keyed if e[1] != "cloth"] + [(down, "cloth"), (down, "scuff:r")]
    if clip == "leap_land":
        keyed += [(k, "effort") for k, e in keyed if e == "land"]
    if clip == "death":
        height = hips[:, 1]
        down = int(np.argmax(height < height.min() + 0.04))
        keyed = [e for e in keyed if e[0] <= down] + [(down, "body:fall")]
    if clip in ("bow_shot", "bow_draw", "bow_release"):
        left, right = (world[glb.index[n], :, :3, 3] for n in ("LeftHand", "RightHand"))
        gap = np.linalg.norm(left - right, axis=1)
        string = np.linalg.norm(np.diff(right, axis=0), axis=1) / dt
        nocked = int(gap[:len(gap) // 2].argmin())
        full = nocked + int(gap[nocked:].argmax())
        if clip != "bow_release":
            slack = gap[nocked] + 0.15 * (gap[full] - gap[nocked])  # the fingers settle on the string
            bending = np.flatnonzero(gap[nocked:full + 1] < slack)[-1]
            keyed.append((nocked + int(bending), "bow:draw"))
        if clip != "bow_draw":
            held = full if clip == "bow_shot" else 0
            keyed.append((held + int(np.argmax(string[held:] > 0.5)), "bow:release"))
    if clip == "spell_cast_wand":
        hand = np.linalg.norm(np.diff(world[glb.index["RightHand"], :, :3, 3], axis=0), axis=1)
        keyed.append((int(hand.argmax()), "cast"))

    # a loop's last key is its first
    events += [(float(times[k % (len(times) - 1) if loop else k]), e) for k, e in keyed]
    info = {"length": round(float(times[-1]), 4), "loop": loop}
    if loop:
        info["speed"] = round(float(np.linalg.norm(ground)), 3)
    info["source"] = "measured"
    info["events"] = [{"t": round(t, 4), "event": e} for t, e in sorted(set(events))]
    return info


def owned_events(glb, clip, meta):
    """`sound_events` that Animation already put in the clip, or None."""
    found = (meta.get(clip) or {}).get("sound_events")
    if found is None:
        found = glb.clips[clip].get("extras", {}).get("sound_events")
    if isinstance(found, str):
        found = json.loads(found)
    if not found:
        return None
    return [{"t": round(float(e["t"]), 4), "event": e["event"]} for e in sorted(found, key=lambda e: e["t"])]


def build(path, rig, meta):
    glb = Glb(path)
    soles, rest = Soles(glb), glb.pose(None, np.zeros(1))
    clips = {}
    for clip in CLIPS:
        needs = ATTACKS.get(clip, (None,))[0]
        if clip not in glb.clips or needs and needs not in glb.index:
            continue
        clips[clip] = measure(glb, soles, rest, clip)
        owned = owned_events(glb, clip, meta)
        if owned:
            clips[clip].update(source="clip", events=owned)
    return {"comment": "Written by tools/audio/clip_sound_events.py; do not edit by hand.", "rig": rig, "glb": Path(path).name, "clips": clips}


def problems(table):
    """What is wrong with a table, as readable lines."""
    out = []
    for name, clip in table["clips"].items():
        times = [e["t"] for e in clip["events"]]
        if times != sorted(times) or any(t < 0 or t > clip["length"] for t in times):
            out.append(f"{name}: times out of order or outside the clip")
        if clip["loop"] and any(t >= clip["length"] for t in times):
            out.append(f"{name}: a loop event on the last key would play twice")
        out += [f"{name}: unknown event {e['event']}" for e in clip["events"] if e["event"] not in EVENTS]
        steps = [(e["t"], e["event"]) for e in clip["events"] if e["event"].startswith("foot:")]
        if clip["loop"]:
            if [e for _, e in steps] not in (["foot:l", "foot:r"], ["foot:r", "foot:l"]):
                out.append(f"{name}: expected one plant per foot, found {steps}")
            elif abs((steps[1][0] - steps[0][0]) / clip["length"] - 0.5) > 0.12:
                out.append(f"{name}: steps are not half a cycle apart: {steps}")
        hits = [e["event"] for e in clip["events"] if e["event"] in ("whoosh", "contact")]
        if name in ATTACKS and not hits:
            out.append(f"{name}: no strike found")
        if hits != ["whoosh", "contact"] * (len(hits) // 2):
            out.append(f"{name}: every whoosh needs its contact after it, found {hits}")
    return out


def dump(table):
    """JSON with one clip header and one event per line."""
    clips = []
    for name, clip in table["clips"].items():
        head = ", ".join(f"{json.dumps(k)}: {json.dumps(v)}" for k, v in clip.items() if k != "events")
        events = ",\n".join("   " + json.dumps(e) for e in clip["events"])
        clips.append(f'  {json.dumps(name)}: {{{head}, "events": [\n{events}\n  ]}}')
    top = "".join(f" {json.dumps(k)}: {json.dumps(v)},\n" for k, v in table.items() if k != "clips")
    return "{\n" + top + ' "clips": {\n' + ",\n".join(clips) + "\n }\n}\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("glb", nargs="?")
    parser.add_argument("--rig", help="table name, for example castaway")
    parser.add_argument("--meta", help="clip metadata JSON that may hold sound_events per clip")
    parser.add_argument("--check", action="store_true", help="write nothing, fail on a bad or stale table")
    args = parser.parse_args()
    if not args.glb:
        if not args.check:
            parser.error("give a glb, or --check")
        found = {p: json.loads(p.read_text()) for p in sorted(OUT_DIR.glob("*.json"))}
        bad = [f"{p.name}: {line}" for p, table in found.items() for line in problems(table)]
        print("\n".join(bad) or f"{len(found)} tables ok")
        sys.exit(1 if bad or not found else 0)
    if not args.rig:
        parser.error("--rig is needed with a glb")
    meta = json.loads(Path(args.meta).read_text()) if args.meta else {}
    table = build(args.glb, args.rig, meta)
    bad = problems(table)
    path = OUT_DIR / f"{args.rig}.json"
    if args.check:
        if not path.exists() or path.read_text() != dump(table):
            bad.append(f"{path.name} is out of date: run again without --check")
    elif not bad:
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        path.write_text(dump(table))
    for name, clip in table["clips"].items():
        print(f"{name:28s}" + "  ".join(f"{e['event']}@{e['t']:.3f}" for e in clip["events"]))
    print("\n".join(bad) or f"{args.rig}: {len(table['clips'])} clips ok")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
