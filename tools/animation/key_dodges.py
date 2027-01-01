"""Builds the three class dodges (issue #92) from captured clips: leap, dash, blink_out and blink_in.

    python tools/animation/key_dodges.py --sources sources.glb --base idle.glb --jobs tools/animation/dodge_jobs.json \
        --out assets/animation/hero_dodges.glb

`tools/animation/build_dodges.sh` runs the whole thing: it retargets the captured clips in Blender, then calls this.
This file itself needs no Blender and no numpy, so CI can run the same checks on the finished glb.

How a dodge is made (every number is in dodge_jobs.json):
1. "layers": captured clips laid over each other in time. Each has a time warp (clip frame at each moment) and
   a weight curve, so the body always moves from one real pose to the next.
2. "travel": the metres the game moves the capsule, the way he faces, or with "backward" the way his back is.
   ("ahead", "at" and "add" always count toward his front.) "hips" places the hips around it: up and down, and how far
   they run ahead of or lag behind the capsule. In the air the height is a ballistic arc under "gravity" (m/s2):
   real gravity unless the recipe asks for more, which jumps higher in the same time.
3. "chest": {"keep", "spread"} calms the turning of the chest against the hips: it keeps that share of the
   captured twist and spreads each turn over that many frames to either side. The head keeps its own heading.
   "lean": extra trunk pitch in degrees, for the weight going into the start and the stop.
4. "arms": arm swings keyed as swing, out, twist and elbow angles, laid over the captured arms.
5. "plants": when each foot stands on the ground and where in the world. While planted, the ball of the foot does
   not move at all: leg IK solves the leg back to it as the hips go past, and the heel peels up.
6. An ankle never folds further than dodge_math.ANKLE_LIMIT: in a deep landing the heel comes up about the ball.
Travel is then taken out again, so the clip is in place and the game moves the hero along `travel`.
"""
import argparse
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dodge_math as dm  # noqa: E402

FPS = 60
SIDES = ("Left", "Right")
TRUNK = ("Spine", "Chest", "UpperChest")
SIDE_AXIS = (1.0, 0.0, 0.0)  # a positive turn about the hero's left leans him forward
LEG = ("UpperLeg", "LowerLeg", "Foot", "Toes")
HALF = {"ElbowHalf": "LowerArm", "WristHalf": "Hand", "KneeHalf": "LowerLeg"}  # helper: the bone it half follows
STILL_WINDOW = 6  # frames (0.1 s) in which the hands must keep moving
CLOTH_SPEED = 1.5  # metres per second of a hand against the chest that makes the sleeves swish
HEEL_BACK = 0.055  # metres from the ankle to the back of the heel, along the foot
CROUCHED = 0.1  # metres the hips are off their place in the idle when the knees are bent for the dodge alone
TOE_TIP = 0.085  # metres from the ball of the foot to the tip of the boot

# ---------------------------------------------------------------- glb


class Glb:
    """The parts of a glb a skeleton clip needs: nodes, the skin and the animations."""

    def __init__(self, path):
        with open(path, "rb") as fh:
            data = fh.read()
        size = struct.unpack("<I", data[12:16])[0]
        self.json = json.loads(data[20:20 + size])
        self.bin = data[28 + size:]
        self.nodes = self.json["nodes"]
        self.names = [n.get("name", str(i)) for i, n in enumerate(self.nodes)]
        self.parent = {c: i for i, n in enumerate(self.nodes) for c in n.get("children", [])}

    def floats(self, index):
        acc = self.json["accessors"][index]
        view = self.json["bufferViews"][acc["bufferView"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc["type"]]
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        flat = struct.unpack_from(f"<{acc['count'] * width}f", self.bin, start)
        return list(flat) if width == 1 else [flat[i:i + width] for i in range(0, len(flat), width)]


class Rig:
    """The skeleton's rest pose and its forward kinematics."""

    def __init__(self, glb):
        joints = glb.json["skins"][0]["joints"]
        self.order = []
        self.parent, self.offset, self.rest = {}, {}, {}
        todo = [j for j in joints if glb.parent.get(j) not in joints]
        while todo:
            j = todo.pop(0)
            node, name = glb.nodes[j], glb.names[j]
            self.order.append(name)
            up = glb.parent.get(j)
            self.parent[name] = glb.names[up] if up in joints else None
            self.offset[name] = tuple(node.get("translation", (0.0, 0.0, 0.0)))
            self.rest[name] = dm.qnorm(node.get("rotation", (0.0, 0.0, 0.0, 1.0)))
            todo += [c for c in node.get("children", []) if c in joints]

    def place(self, pose, hips):
        """World position and rotation of every bone."""
        out = {}
        for name in self.order:
            up = self.parent[name]
            pos, rot = out[up] if up else ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0, 1.0))
            offset = hips if name == "Hips" else self.offset[name]
            out[name] = (dm.add(pos, dm.rotate(rot, offset)), dm.qnorm(dm.qmul(rot, pose.get(name, self.rest[name]))))
        return out

    def set_world(self, pose, world, name, rot):
        pose[name] = dm.qnorm(dm.qmul(dm.qinv(world[self.parent[name]][1]), rot))


class Clips:
    """Reads poses out of a glb's animations at any frame (60 per second), between keys too."""

    def __init__(self, glb):
        self.glb, self.tracks = glb, {}

    def _load(self, clip):
        anim = next(a for a in self.glb.json["animations"] if a["name"] == clip)
        out = {}
        for ch in anim["channels"]:
            path, node = ch["target"]["path"], self.glb.names[ch["target"]["node"]]
            if path == "rotation" or (path == "translation" and node == "Hips"):
                s = anim["samplers"][ch["sampler"]]
                out[(node, path)] = (self.glb.floats(s["input"]), self.glb.floats(s["output"]))
        self.tracks[clip] = out

    def last_frame(self, clip):
        if clip not in self.tracks:
            self._load(clip)
        return round(max(times[-1] for times, _ in self.tracks[clip].values()) * FPS)

    def pose(self, clip, frame):
        """({bone: rotation}, hips position)"""
        if clip not in self.tracks:
            self._load(clip)
        t = frame / FPS
        rots, hips = {}, None
        for (node, path), (times, values) in self.tracks[clip].items():
            i = _find(times, t)
            j = min(i + 1, len(times) - 1)
            w = 0.0 if j == i else min(1.0, max(0.0, (t - times[i]) / (times[j] - times[i])))
            if path == "rotation":
                rots[node] = dm.slerp(values[i], values[j], w)
            else:
                hips = dm.lerp(values[i], values[j], w)
        return rots, hips


def _find(times, t):
    lo, hi = 0, len(times) - 1
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if times[mid] <= t + 1e-9:
            lo = mid
        else:
            hi = mid - 1
    return lo


# ---------------------------------------------------------------- building a dodge


def keys(raw):
    return [tuple(tuple(v) if isinstance(v, list) else v for v in k) for k in raw]


def group_of(bone):
    if bone == "Hips":
        return "hips"
    if any(p in bone for p in ("UpperLeg", "LowerLeg", "Foot", "Toes", "KneeHalf")):
        return "legs"
    if any(bone.startswith(s) for s in SIDES) and not bone.endswith("Eye"):
        return "arms"
    return "trunk"


class Dodge:
    def __init__(self, name, spec, rig, sources, base):
        self.name, self.spec, self.rig = name, spec, rig
        self.way = -1.0 if spec.get("backward") else 1.0
        self.libs = {"sources": sources, "base": base}
        self.idle, self.idle_hips = base.pose("idle_sway", 0)
        # crouches and swings are keyed for him; a smaller hero takes them in proportion, over the same ground
        self.size = dm.size(dm.length(rig.offset["LeftLowerLeg"]) + dm.length(rig.offset["LeftFoot"]))
        world = self.standing = rig.place(self.idle, self.idle_hips)
        self.flat = {s: (world[s + "Foot"][1], world[s + "Toes"][1]) for s in SIDES}
        self.stand = {s: world[s + "Toes"][0] for s in SIDES}
        self.frames = round(spec["seconds"] * FPS) + 1
        self.air = spec.get("air")
        self.gravity = self.air.get("gravity", dm.GRAVITY) if self.air else dm.GRAVITY
        self.flight = [(t, h * self.size) for t, h in (self.air["takeoff"], self.air["land"])] if self.air else None
        self.hips_y = self._height_keys()
        rest = self.rest = rig.place({}, rig.offset["Hips"])
        self.twists = []
        self.flat_ankle = {s: ankle_bend(rest, s) for s in SIDES}
        # which way each planted foot points in the idle, seen from above
        self.toe_yaw = {}
        for s in SIDES:
            d = dm.sub(world[s + "Toes"][0], world[s + "Foot"][0])
            self.toe_yaw[s] = math.degrees(math.atan2(d[0], d[2]))

    # -- the capsule and the hips

    def travel(self, t):
        tr = self.spec.get("travel")
        return dm.travel(t, tr["metres"], tr["seconds"], tr["rise"], tr["fall"], tr["start"]) if tr else 0.0

    def _height_keys(self):
        """Height keys; the take-off and landing keys get the speeds of the ballistic arc between them."""
        out = [(k[0], *(x * self.size for x in k[1:])) for k in keys(self.spec["hips"]["height"])]
        if self.air:
            (t0, h0), (t1, h1) = self.flight
            up = dm.launch_speed(t0, h0, t1, h1, self.gravity)
            down = up - self.gravity * (t1 - t0)
            out = [k for k in out if k[0] < t0] + [(t0, h0, up), (t1, h1, down)] + [k for k in out if k[0] > t1]
        return out

    def hips(self, t):
        if self.air and self.flight[0][0] <= t <= self.flight[1][0]:
            y = dm.ballistic(t, *self.flight[0], *self.flight[1], self.gravity)
        else:
            y = dm.hermite(self.hips_y, t)
        h = self.spec["hips"]
        side = dm.hermite(keys(h.get("side", [[0, 0]])), t) * self.size
        ahead = dm.hermite(keys(h["ahead"]), t) * self.size
        # heights and offsets in the jobs file are measured from the idle's own hips
        return (self.idle_hips[0] + side, self.idle_hips[1] + y, self.idle_hips[2] + ahead + self.way * self.travel(t))

    # -- the captured body

    def body(self, t):
        pose = dict(self.idle)
        for layer in self.spec["layers"]:
            w = dm.hermite(keys(layer["weight"]), t)
            if w <= 0:
                continue
            frame = dm.hermite(keys(layer["time"]), t)
            clips = self.libs[layer.get("lib", "sources")]
            if layer.get("loop"):
                frame %= clips.last_frame(layer["clip"])
            rots, _ = clips.pose(layer["clip"], frame)
            parts = layer.get("parts", {})
            for bone, q in rots.items():
                share = parts.get(group_of(bone), parts.get("rest", 1.0))
                if share and bone in pose:
                    pose[bone] = dm.slerp(pose[bone], q, min(1.0, w) * share)
        return pose

    def tilt(self, pose, hips, names, degrees, axis=SIDE_AXIS):
        for name in names:
            world = self.rig.place(pose, hips)
            turn = dm.axis_angle(axis, degrees / len(names))
            self.rig.set_world(pose, world, name, dm.qmul(turn, world[name][1]))

    def twist(self, t):
        """Degrees the captured chest is turned to the left of the captured hips."""
        world = self.rig.place(self.body(t), self.hips(t))
        return dm.wrapped(heading(world, self.rest, "UpperChest") - heading(world, self.rest, "Hips"))

    def calm_chest(self, pose, hips, t):
        spec = self.spec["chest"]
        if not self.twists:
            self.twists = [self.twist(i / FPS) for i in range(self.frames)]
        turn = dm.calmed(self.twists, spec["keep"], spec["spread"], round(t * FPS)) - self.twists[round(t * FPS)]
        self.tilt(pose, hips, TRUNK, turn, (0, 1, 0))
        self.tilt(pose, hips, ("Neck", "Head"), -turn, (0, 1, 0))

    def swing_arm(self, pose, hips, side, spec, t):
        """Lays a keyed arm over the captured one. All angles are 0 in the idle and ride on the chest.

        swing: forward and up; out: away from the body; twist: turns the elbow's hinge inwards; elbow: extra bend.
        """
        weight = dm.hermite(keys(spec.get("weight", [[0, 1]])), t)
        if weight <= 0:
            return
        sign = 1.0 if side == "Left" else -1.0
        swing, out, twist, elbow = (dm.hermite(keys(spec.get(k, [[0, 0]])), t)
                                    for k in ("swing", "out", "twist", "elbow"))
        upper, lower, hand = (side + n for n in ("UpperArm", "LowerArm", "Hand"))
        stand = self.standing
        along = dm.norm(dm.sub(stand[lower][0], stand[upper][0]))
        fore = dm.norm(dm.sub(stand[hand][0], stand[lower][0]))
        world = self.rig.place(pose, hips)
        chest = dm.qmul(world["UpperChest"][1], dm.qinv(stand["UpperChest"][1]))
        turn = dm.qmul(dm.axis_angle(SIDE_AXIS, -swing), dm.axis_angle((0, 0, 1), sign * out))
        turn = dm.qmul(chest, dm.qmul(turn, dm.axis_angle(along, sign * twist)))
        bend = dm.qmul(turn, dm.axis_angle(dm.cross(along, fore), elbow))
        goal = {}
        up_rot = dm.qmul(turn, stand[upper][1])
        goal[upper] = dm.qmul(dm.qinv(world[self.rig.parent[upper]][1]), up_rot)
        goal[lower] = dm.qmul(dm.qinv(up_rot), dm.qmul(bend, stand[lower][1]))
        for bone, q in goal.items():
            pose[bone] = dm.slerp(pose[bone], q, min(1.0, weight))

    # -- the feet

    def planted(self, side, plant, t):
        """World position of the ball, and the foot and toe rotations, of a standing foot."""
        ball = self.stand[side]
        ball = (ball[0] + plant.get("side", 0.0) * self.size, ball[1], ball[2] + plant["at"])
        foot, toes = self.flat[side]
        yaw = dm.axis_angle((0, 1, 0), plant["yaw"] - self.toe_yaw[side]) if "yaw" in plant else (0.0, 0.0, 0.0, 1.0)
        foot, toes = dm.qmul(yaw, foot), dm.qmul(yaw, toes)
        across = dm.rotate(dm.axis_angle((0, 1, 0), plant.get("yaw", self.toe_yaw[side])), SIDE_AXIS)
        heel = dm.hermite(keys(plant.get("heel", [[0, 0]])), t)  # degrees the heel is up, toes flat on the ground
        return ball, dm.qmul(dm.axis_angle(across, heel), foot), toes

    def foot_goal(self, side, t, hip, ankle, foot, toes):
        """Blend the captured foot onto its plants. Returns (ankle, foot and toe rotation, planted share).

        Away from the plant the ground runs past at up to 15 m/s, so a plant that is out of the leg's reach is
        first pulled back onto it. The blend then swings the leg (direction and length) from one pose to the other,
        and never snaps out of a stretched leg.
        """
        ball_of = self.rig.offset[side + "Toes"]
        reach = dm.length(self.rig.offset[side + "LowerLeg"]) + dm.length(self.rig.offset[side + "Foot"])
        leg, stands = dm.sub(ankle, hip), 0.0
        for key in self.spec.get("swing", {}).get(side, []):
            w = _bump(t, key["from"], key["peak"], key["to"])
            leg = dm.add(leg, dm.mul(tuple(key["add"]), w * self.size))
            foot = dm.slerp(foot, dm.qmul(dm.axis_angle(SIDE_AXIS, key.get("pitch", 0.0)), foot), w)
        for plant in self.spec["plants"][side]:
            t0, t1 = plant["from"], plant["to"]
            w = _ease(t, t0 - plant.get("in", 0.1), t0) * (1 - _ease(t, t1, t1 + plant.get("out", 0.1)))
            if w <= 0:
                continue
            ball, f, k = self.planted(side, plant, min(max(t, t0), t1))
            goal = dm.sub(dm.sub(ball, dm.rotate(f, ball_of)), hip)
            if w < 1:
                goal = dm.mul(dm.norm(goal), min(dm.length(goal), reach * plant.get("stretch", 0.97)))
                turn = dm.slerp((0.0, 0.0, 0.0, 1.0), dm.from_to(leg, goal), w)
                size = dm.length(leg) + (dm.length(goal) - dm.length(leg)) * w
                goal = dm.mul(dm.rotate(turn, dm.norm(leg)), size)
            leg, foot, toes = goal, dm.slerp(foot, f, w), dm.slerp(toes, k, w)
            stands = max(stands, w)
        # a swinging foot is eased up over the ground instead of through it
        ankle = dm.add(hip, leg)
        depth = self.stand[side][1] + 0.01 - min(self.sole(side, ankle, foot, toes))
        lift = (depth + math.sqrt(depth * depth + 0.03**2)) / 2
        return dm.add(ankle, (0.0, lift * (1 - stands**6), 0.0)), foot, toes, stands

    def sole(self, side, ankle, foot, toes):
        world = {side + "Foot": (ankle, foot),
                 side + "Toes": (dm.add(ankle, dm.rotate(foot, self.rig.offset[side + "Toes"])), toes)}
        return sole(world, self.standing, side)

    def solve_leg(self, pose, hips, side, t):
        rig = self.rig
        world = rig.place(pose, hips)
        names = [side + n for n in LEG]
        (hip, up_rot), (knee, low_rot), (ankle, foot_rot), (_, toe_rot) = (world[n] for n in names)
        goal, foot_rot, toe_rot, stands = self.foot_goal(side, t, hip, ankle, foot_rot, toe_rot)
        upper, lower = dm.length(rig.offset[names[1]]), dm.length(rig.offset[names[2]])
        straight = dm.sub(knee, dm.lerp(hip, ankle, 0.5))
        out = 0.25 if side == "Left" else -0.25
        sunk = dm.length(dm.sub(dm.sub(hips, (0.0, 0.0, self.way * self.travel(t))), self.idle_hips))
        crouch = dm.smooth(sunk / (CROUCHED * self.size))

        def bend_leg(target):
            # bend the knee the way the captured leg bends it, turned along with the leg, plus a little straight ahead
            # (not while he stands: there it stays the idle's own knee)
            turn = dm.from_to(dm.sub(ankle, hip), dm.sub(target, hip))
            forward = dm.mul((out, 0.0, 1.0), self.spec.get("knee_forward", 0.4) * crouch)
            pole = dm.add(dm.norm(dm.rotate(turn, straight)), forward)
            return dm.two_bone(hip, target, pole, upper, lower)

        # an ankle at its limit bends no further: the heel comes up about the ball, which stays where it is
        # (a foot in the air just points down a little, about the ankle)
        ahead = dm.rotate(foot_rot, rig.offset[names[3]])
        pivot = dm.add(goal, dm.mul(ahead, stands))
        # the foot's own left-right axis, so it holds however steeply the foot points
        across = dm.rotate(dm.axis_angle((0, 1, 0), self.toe_yaw[side]), SIDE_AXIS)
        across = dm.rotate(dm.qmul(foot_rot, dm.qinv(self.flat[side][0])), across)

        def raised(heel):
            turn = dm.axis_angle(across, heel)
            return dm.sub(pivot, dm.mul(dm.rotate(turn, ahead), stands)), dm.qmul(turn, foot_rot), turn

        def folded(heel):
            target, _, turn = raised(heel)
            knee_at, ankle_at = bend_leg(target)
            return dm.bend(knee_at, ankle_at, dm.add(ankle_at, dm.rotate(turn, ahead))) - self.flat_ankle[side]

        heel = dm.heel_for_ankle(folded, dm.ANKLE_SOFT, dm.ANKLE_LIMIT)
        if heel > 0:
            goal, foot_rot, turn = raised(heel)
            toe_rot = dm.slerp(dm.qmul(turn, toe_rot), toe_rot, stands)  # toes stay flat on the ground
        new_knee, new_ankle = bend_leg(goal)
        rig.set_world(pose, world, names[0], dm.qmul(dm.from_to(dm.sub(knee, hip), dm.sub(new_knee, hip)), up_rot))
        world = rig.place(pose, hips)
        knee, low_rot = world[names[1]]
        now = dm.sub(world[names[2]][0], knee)
        rig.set_world(pose, world, names[1], dm.qmul(dm.from_to(now, dm.sub(new_ankle, knee)), low_rot))
        world = rig.place(pose, hips)
        rig.set_world(pose, world, names[2], foot_rot)
        world = rig.place(pose, hips)
        rig.set_world(pose, world, names[3], toe_rot)

    # -- the whole thing

    def frame(self, t):
        pose, hips = self.body(t), self.hips(t)
        lean = self.spec.get("lean", {})
        if "chest" in self.spec:
            self.calm_chest(pose, hips, t)
        if "hips" in lean:
            self.tilt(pose, hips, ("Hips",), dm.hermite(keys(lean["hips"]), t))
        if "turn" in lean:
            self.tilt(pose, hips, ("Hips",), dm.hermite(keys(lean["turn"]), t), (0, 1, 0))
        if "chest" in lean:
            self.tilt(pose, hips, TRUNK, dm.hermite(keys(lean["chest"]), t))
        if "twist" in lean:
            self.tilt(pose, hips, TRUNK, dm.hermite(keys(lean["twist"]), t), (0, 1, 0))
        if "head" in lean:
            self.tilt(pose, hips, ("Neck", "Head"), dm.hermite(keys(lean["head"]), t))
        for side in SIDES:
            for name in ("UpperArm", "LowerArm"):
                for axis, curve in lean.get(side + name, {}).items():
                    way = {"swing": SIDE_AXIS, "out": (0, 0, 1), "turn": (0, 1, 0)}[axis]
                    self.tilt(pose, hips, (side + name,), dm.hermite(keys(curve), t), way)
        for side, spec in self.spec.get("arms", {}).items():
            self.swing_arm(pose, hips, side, spec, t)
        for side in SIDES:
            self.solve_leg(pose, hips, side, t)
        for side in SIDES:
            for helper, bone in HALF.items():
                pose[side + helper] = half_turn(self.rig, pose, side + helper, side + bone)
        return pose, hips

    def bake(self):
        poses, hips = [], []
        for i in range(self.frames):
            t = i / FPS
            p, h = self.frame(t)
            if poses:
                p = {b: q if sum(x * y for x, y in zip(q, poses[-1].get(b, q))) >= 0 else tuple(-c for c in q)
                     for b, q in p.items()}
            poses.append(p)
            hips.append((h[0], h[1], h[2] - self.way * self.travel(t)))
        return poses, hips

    def meta(self, poses, hips):
        out = {"frames": self.frames, "fps": FPS, "loop": False, "native_speed": None,
               "stand_frame": self.frames - 1 if self.spec.get("ends_standing", True) else 0}
        out["travel"] = [[round(i / FPS, 4), round(self.travel(i / FPS), 4)] for i in range(self.frames)]
        last = next((i for i, p in enumerate(out["travel"]) if p[1] >= out["travel"][-1][1]), 0)
        out["travel"] = out["travel"][:max(last, 1) + 1]
        out["plants"] = {s.lower(): [[p["from"], p["to"]] for p in self.spec["plants"][s]] for s in SIDES}
        for key in ("backward", "events", "cancel_from", "teleport"):
            if key in self.spec:
                out[key] = self.spec[key]
        out["sound_events"] = self.sounds(poses, hips)
        return out

    def sounds(self, poses, hips):
        """Moments for the sound team: the first moving frame, footfalls, the landing and the swish of the arms."""
        out = [(1 / FPS, "dodge")] if "appear" not in self.spec["events"] else []
        falls = {}
        for side in SIDES:
            for plant in self.spec["plants"][side]:
                if plant["from"] > 0 or "appear" in self.spec["events"]:
                    falls[side] = math.ceil(plant["from"] * FPS - 1e-6) / FPS
                    out.append((falls[side], "foot:" + side[0].lower()))
                    if plant.get("brake"):
                        out.append((falls[side], "scuff:" + side[0].lower()))
        if len(falls) == 2:
            out.append((max(falls.values()), "land"))
        worlds = [self.rig.place(p, h) for p, h in zip(poses, hips)]
        speed = [sum(v) for v in zip(*(hand_speeds(worlds, s) for s in SIDES))]
        out += [((i + 0.5) / FPS, "cloth") for i in dm.peaks(speed, 2 * CLOTH_SPEED, 0.15 * FPS)]
        return [{"t": round(t, 4), "event": e} for t, e in sorted(out)]


def _ease(t, a, b):
    return dm.smooth((t - a) / (b - a)) if b > a else float(t >= a)


def _bump(t, a, peak, b):
    return dm.ramp(t, a, peak) if t <= peak else 1 - dm.ramp(t, peak, b)


def half_turn(rig, pose, helper, bone):
    """The skin helper on a joint turns half as far as the bone below it (Art's half-joint rule)."""
    turn = dm.qmul(dm.qinv(rig.rest[bone]), pose[bone])
    return dm.qnorm(dm.qmul(rig.rest[helper], dm.slerp((0.0, 0.0, 0.0, 1.0), turn, 0.5)))


# ---------------------------------------------------------------- writing the library


def write_glb(path, body, clips):
    """A glb with the skeleton, one tiny skinned triangle (so Godot makes a Skeleton3D) and the clips.

    clips: {name: ([{bone: rotation}], [hips position])}
    """
    joints = body.json["skins"][0]["joints"]
    order = sorted(joints)
    index = {old: new for new, old in enumerate(order)}
    nodes = []
    for old in order:
        n = {k: body.nodes[old][k] for k in ("name", "translation", "rotation") if k in body.nodes[old]}
        kids = [index[c] for c in body.nodes[old].get("children", []) if c in index]
        if kids:
            n["children"] = kids
        nodes.append(n)
    roots = [index[j] for j in order if body.parent.get(j) not in index]
    nodes.append({"name": "skin_marker", "mesh": 0, "skin": 0})
    nodes.append({"name": "hero_rig", "children": roots + [len(nodes) - 1]})
    blob, views, accs = bytearray(), [], []

    def put(values, kind, component="f", code=5126, bounds=False):
        flat = [c for v in values for c in (v if isinstance(v, (tuple, list)) else (v,))]
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(flat) * struct.calcsize(component)})
        blob.extend(struct.pack(f"<{len(flat)}{component}", *flat))
        acc = {"bufferView": len(views) - 1, "componentType": code, "count": len(values), "type": kind}
        if bounds:
            rows = [v if isinstance(v, (tuple, list)) else (v,) for v in values]
            # round-trip through 32 bits so the stated bounds match the stored numbers
            acc["min"] = [struct.unpack("<f", struct.pack("<f", min(c)))[0] for c in zip(*rows)]
            acc["max"] = [struct.unpack("<f", struct.pack("<f", max(c)))[0] for c in zip(*rows)]
        accs.append(acc)
        return len(accs) - 1

    skin = body.json["skins"][0]
    mesh = {"POSITION": put([(0.0, 0.0, 0.0), (0.001, 0.0, 0.0), (0.0, 0.001, 0.0)], "VEC3", bounds=True),
            "NORMAL": put([(0.0, 0.0, 1.0)] * 3, "VEC3"),
            "JOINTS_0": put([(0, 0, 0, 0)] * 3, "VEC4", "H", 5123),
            "WEIGHTS_0": put([(1.0, 0.0, 0.0, 0.0)] * 3, "VEC4")}
    binds = put(body.floats(skin["inverseBindMatrices"]), "MAT4")
    doc_skin = {"joints": [index[j] for j in joints], "inverseBindMatrices": binds, "skeleton": roots[0]}
    anims = []
    for name, (poses, hips) in clips.items():
        times = put([i / FPS for i in range(len(poses))], "SCALAR", bounds=True)
        anim = {"name": name, "samplers": [], "channels": []}

        def track(node, what, output):
            anim["samplers"].append({"input": times, "output": output, "interpolation": "LINEAR"})
            anim["channels"].append({"sampler": len(anim["samplers"]) - 1, "target": {"node": node, "path": what}})

        for i, node in enumerate(nodes):
            if node["name"] in poses[0]:
                track(i, "rotation", put([p[node["name"]] for p in poses], "VEC4"))
            if node["name"] == "Hips":
                track(i, "translation", put(hips, "VEC3"))
        anims.append(anim)
    doc = {"asset": {"version": "2.0", "generator": "Emberfall key_dodges.py"}, "scene": 0,
           "scenes": [{"nodes": [len(nodes) - 1]}], "nodes": nodes,
           "meshes": [{"name": "skin_marker", "primitives": [{"attributes": mesh}]}], "skins": [doc_skin],
           "animations": anims, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    head = json.dumps(doc, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    while len(blob) % 4:
        blob.append(0)
    total = 12 + 8 + len(head) + 8 + len(blob)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, total))
        fh.write(struct.pack("<II", len(head), 0x4E4F534A) + head)
        fh.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


# ---------------------------------------------------------------- measuring the finished file


def travel_at(points, t):
    if t >= points[-1][0]:
        return points[-1][1]
    i = max(k for k in range(len(points)) if points[k][0] <= t + 1e-9)
    (t0, d0), (t1, d1) = points[i], points[min(i + 1, len(points) - 1)]
    return d0 if t1 == t0 else d0 + (d1 - d0) * (t - t0) / (t1 - t0)


def measure(glb, name, meta):
    """Numbers for one finished clip, read back from the glb with the travel applied."""
    rig, clips = Rig(glb), Clips(glb)
    way = -1.0 if meta.get("backward") else 1.0
    worlds, rots = [], []
    for i in range(meta["frames"]):
        pose, hips = clips.pose(name, i)
        rots.append(pose)
        worlds.append(rig.place(pose, dm.add(hips, (0.0, 0.0, way * travel_at(meta["travel"], i / FPS)))))
    end = worlds[meta["stand_frame"]]  # standing flat in the idle, which gives the level of the ground
    out = {"slide_mm": 0.0, "below_floor_mm": 0.0, "knee_deg": [180.0, 0.0], "elbow_deg": [180.0, 0.0],
           "ankle_deg": [0.0, 0.0], "ankle_from_idle_deg": 0.0}
    rest = rig.place({}, rig.offset["Hips"])
    for side in SIDES:
        ground = end[side + "Toes"][0][1]
        for t0, t1 in meta["plants"][side.lower()]:
            stance = [w for i, w in enumerate(worlds) if t0 - 1e-6 <= i / FPS <= t1 + 1e-6]
            slide = dm.max_slide([w[side + "Toes"][0] for w in stance])
            out["slide_mm"] = max(out["slide_mm"], slide * 1000)
        for w in worlds:
            for y in sole(w, end, side):
                out["below_floor_mm"] = max(out["below_floor_mm"], (ground - y) * 1000)
            for key, chain in (("knee_deg", LEG[:3]), ("elbow_deg", ("UpperArm", "LowerArm", "Hand"))):
                a = dm.bend(*(w[side + n][0] for n in chain))
                out[key] = [min(out[key][0], a), max(out[key][1], a)]
            fold = ankle_bend(w, side) - ankle_bend(rest, side)
            out["ankle_deg"] = [min(out["ankle_deg"][0], fold), max(out["ankle_deg"][1], fold)]
            fold = ankle_bend(w, side) - ankle_bend(end, side)
            out["ankle_from_idle_deg"] = max(out["ankle_from_idle_deg"], fold)
    if "takeoff" in meta["events"]:
        first, last = math.ceil(meta["events"]["takeoff"] * FPS), math.floor(meta["events"]["land"] * FPS)
    else:  # never off the ground for long: measure up to where the player may cancel
        first, last = 0, math.floor(meta["cancel_from"] * FPS)
    air = worlds[first:last + 1]
    paths = [dm.window_sums([v / FPS for v in hand_speeds(air, s)], STILL_WINDOW) for s in SIDES]
    out["hand_path_cm"] = [100 * min(map(max, zip(*paths))), 100 * min(map(min, zip(*paths)))]
    out["arm_out_deg"] = max(min(arm_out(w, s) for s in SIDES) for w in air)
    spins = {b: dm.spin_steps([r[b] for r in rots]) for b in rots[0]}
    out["spin_deg"] = max((v[0], b) for b, v in spins.items())
    out["spin_change_deg"] = max((v[1], b) for b, v in spins.items())
    out["chest_yaw_deg"] = dm.turn_steps([heading(w, rest, "UpperChest") for w in worlds])
    steps = dm.speed_steps([w["Hips"][0] for w in worlds], FPS)
    out["hips_speed_step"] = (max(steps), (steps.index(max(steps)) + 1) / FPS)
    return out


def ankle_bend(world, side):
    """Degrees between shin and foot, growing as the shin tips forward over the foot."""
    return dm.bend(*(world[side + n][0] for n in LEG[1:]))


def heading(world, rest, bone):
    """Degrees a bone faces to the left of straight ahead, seen from above."""
    way = dm.rotate(dm.qmul(world[bone][1], dm.qinv(rest[bone][1])), (0.0, 0.0, 1.0))
    return math.degrees(math.atan2(way[0], way[2]))


def hand_speeds(worlds, side):
    """Speed of a hand as seen from the chest, frame to frame, in metres per second."""
    at = [dm.rotate(dm.qinv(w["UpperChest"][1]), dm.sub(w[side + "Hand"][0], w["UpperChest"][0])) for w in worlds]
    return [dm.length(dm.sub(b, a)) * FPS for a, b in zip(at, at[1:])]


def arm_out(world, side):
    """Degrees a whole arm (shoulder to hand) points out to the side: 90 is a scarecrow."""
    reach = dm.norm(dm.sub(world[side + "Hand"][0], world[side + "UpperArm"][0]))
    other = "RightUpperArm" if side == "Left" else "LeftUpperArm"
    side_way = dm.norm(dm.sub(world[side + "UpperArm"][0], world[other][0]))
    return math.degrees(math.asin(max(-1.0, min(1.0, dm.dot(reach, side_way)))))


def sole(world, end, side):
    """Heights, measured at ball level, of the heel, the ball and the tip of the boot."""
    ankle, rot = world[side + "Foot"]
    ball, toe_rot = world[side + "Toes"]
    flat_ankle, flat_rot = end[side + "Foot"]
    flat_ball, flat_toe = end[side + "Toes"]
    way = dm.sub(flat_ball, flat_ankle)
    way = dm.norm((way[0], 0.0, way[2]))
    heel = dm.sub(dm.sub((flat_ankle[0], flat_ball[1], flat_ankle[2]), dm.mul(way, HEEL_BACK)), flat_ankle)
    heel = dm.add(ankle, dm.rotate(dm.qmul(rot, dm.qinv(flat_rot)), heel))
    tip = dm.add(ball, dm.rotate(dm.qmul(toe_rot, dm.qinv(flat_toe)), dm.mul(way, TOE_TIP)))
    return heel[1], ball[1], tip[1]


def report(glb_path):
    with open(os.path.splitext(glb_path)[0] + ".clips.json") as fh:
        meta = json.load(fh)
    glb = Glb(glb_path)
    for name, m in meta.items():
        r = measure(glb, name, m)
        spin, change = r["spin_deg"], r["spin_change_deg"]
        print(f"{name}: slide {r['slide_mm']:.1f} mm, below floor {r['below_floor_mm']:.1f} mm, "
              f"spin {spin[0]:.1f} deg/frame ({spin[1]}), change {change[0]:.1f} ({change[1]}), "
              f"knee {r['knee_deg'][0]:.0f} to {r['knee_deg'][1]:.0f}, elbow {r['elbow_deg'][0]:.0f} to "
              f"{r['elbow_deg'][1]:.0f}, ankle {r['ankle_deg'][0]:.0f} to "
              f"{r['ankle_deg'][1]:.0f} ({r['ankle_from_idle_deg']:.0f} from idle), slowest 0.1 s of the hands "
              f"{r['hand_path_cm'][0]:.1f} / {r['hand_path_cm'][1]:.1f} cm, both arms out {r['arm_out_deg']:.0f}, "
              f"chest yaw {r['chest_yaw_deg']:.1f} deg/frame, hips speed step {r['hips_speed_step'][0]:.2f} m/s "
              f"at {r['hips_speed_step'][1]:.3f} s")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--sources", help="retargeted captured clips (retarget.py with dodge_jobs.json's sources)")
    p.add_argument("--base", help="glb with the approved idle_sway")
    p.add_argument("--jobs", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "dodge_jobs.json"))
    p.add_argument("--tune", help="changes for this body, such as shieldmaiden.json")
    p.add_argument("--out", required=True)
    p.add_argument("--check", action="store_true", help="only measure --out")
    a = p.parse_args()
    if not a.check:
        with open(a.jobs) as fh:
            jobs = json.load(fh)
        sources, base = Glb(a.sources), Glb(a.base)
        rig = Rig(sources)
        lib = Clips(sources), Clips(base)
        made, meta = {}, {}
        tune = json.load(open(a.tune))["dodges"] if a.tune else {}
        for name, spec in jobs["dodges"].items():
            spec = dm.merged(spec, tune.get(name, {}))
            d = Dodge(name, spec, rig, *lib)
            made[name] = d.bake()
            meta[name] = d.meta(*made[name])
        write_glb(a.out, sources, made)
        with open(os.path.splitext(a.out)[0] + ".clips.json", "w") as fh:
            json.dump(meta, fh, indent=1)
            fh.write("\n")
    report(a.out)


if __name__ == "__main__":
    main()
