"""Builds assets/animation/hero_axe.glb: how the hero holds and swings the two-handed axe.

    python tools/animation/key_axe.py                       # his
    python tools/animation/key_axe.py --hero shieldmaiden   # hers: shieldmaiden_axe.glb, from the same tables

- `axe_idle`, `axe_walk`, `axe_run`: arms and fingers only, copied from the holds M approved
  (2026-12-21) and shifted to the step phase of our own loops. The game lays them over every loop.
- `axe_cut`: the basic attack, whole body, keyed here. A few keys say where the trunk, the feet
  and the axe go; a solver then finds the arms that carry the axe there with both fists closed on
  the haft in the approved grip, wrists near straight and elbows off the ribs. It may move the
  axe a few centimetres off its keys where a real arm could not follow.

DRAFT for M: change TRUNK, AXE and FEET below, run again (15 s), and look.

The holds it reads are in holds/axe_holds.glb: only the arms and the axe's place in the fist. When
the approved holds change, take them out of the full file again with --extract FULL.glb.

The shieldmaiden has other bones, so his keys bend her wrists. Her arms point the way his do, seen from the
chest, and her left arm is then bent so its fist is on the haft; her swing is solved on her own arms, with
the places in the tables drawn in to her size. Run both after a change: every time in them must stay the same.

Needs numpy and scipy. Positions are metres and degrees in the hero's own frame: +X is his left,
+Y up, +Z ahead. Yaw + turns to his left, pitch + leans forward, roll + leans to his left.
"""
import argparse
import json
import os
import sys

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
from scipy.spatial.transform import Rotation, RotationSpline

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_clips import accessor_bytes, copy_animation, read_glb, write_glb  # noqa: E402
from skeleton_math import (Glb, X, Y, Z, inverse, length, mix, mul, rotate, sample, shortest,  # noqa: E402
                           unit)

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIPS = os.path.join(REPO, "assets", "animation")
HOLDS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "holds", "axe_holds.glb")
FPS = 60
SIDES = ("Right", "Left")
TRUNK_BONES = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
ARM_PARTS = ("Shoulder", "UpperArm", "LowerArm", "Hand", "Index", "Middle", "Ring", "Little", "Thumb")
# Joints the game turns itself (JointHelpers).
HELPERS = ("Half", "Unrolled", "Rolled", "Socket", "Palm")


class Build:
    """What of a hero's body the swing is made for."""

    def __init__(self, upper_arm, forearm, size, fist):
        self.upper_arm, self.forearm = upper_arm, forearm
        self.reach = upper_arm + forearm - .0009  # shoulder to wrist with the elbow just soft
        self.size = size  # of the places in the tables, and of trunk and head
        self.fist = fist  # from the wrist to the haft, against his


HEROES = {"hero": Build(0.268, 0.2764, 1.0, 1.0), "shieldmaiden": Build(0.2539, 0.2306, 0.90, 0.845)}
# The hold clips start at another point of the step than our loops: (hold, our loop, shift).
LOOPS = {"axe_idle": ("idle_carry", "idle_sway", 0.0),
         "axe_walk": ("walk_heavy_carry", "walk_heavy", 0.8333),
         "axe_run": ("run_heavy_carry", "run_heavy", 0.3333)}
# The sparth in the hold file: butt end and axes of its mesh (haft along +Z, edge along -X).
AXE_BUTT = np.array([-0.568, 1.08, -0.776])
AXE_LENGTH = 1.71

# Timed as the big two-handed blows of the best action RPGs are (docs/animation/heavy-blow-timing.md):
# he is in the wind-up almost at once and hangs in it, the strike itself is a few frames, and then he
# stays down in the blow long enough to be read before he comes back up.
END = 1.10
CONTACT = 0.25
# From here the axe is on its way up again, so a next swing may start.
FREE_FROM = 0.85
# Coil to the right over the back foot, step in, hips open first and the chest after them, then
# the shoulders carry on round, he holds the low lunge, and stands back up into the hold.
TRUNK = [
    dict(t=0),
    dict(t=.08, hips=(-.05, -.03, -.06), hip_yaw=-22, yaw=-50, pitch=-5, roll=-5, look=(-5, 0)),
    dict(t=.14, hips=(-.05, -.05, -.02), hip_yaw=-24, hip_pitch=2, yaw=-64, pitch=-5, roll=-8, look=(-7, 2)),
    dict(t=.20, hips=(0, -.12, .26), hip_yaw=8, hip_pitch=9, yaw=-22, pitch=15, roll=-2, look=(-3, 4)),
    dict(t=.25, hips=(.02, -.18, .46), hip_yaw=28, hip_pitch=15, yaw=26, pitch=30, roll=3, look=(4, 8)),
    dict(t=.32, hips=(.05, -.20, .52), hip_yaw=40, hip_pitch=16, yaw=64, pitch=33, roll=6, look=(12, 10)),
    dict(t=.44, hips=(.05, -.195, .52), hip_yaw=42, hip_pitch=15, yaw=74, pitch=30, roll=6, look=(16, 9)),
    dict(t=.60, hips=(.05, -.165, .46), hip_yaw=40, hip_pitch=12, yaw=70, pitch=24, roll=5, look=(14, 6)),
    dict(t=.76, hips=(.03, -.08, .27), hip_yaw=24, hip_pitch=6, yaw=42, pitch=11, roll=3, look=(8, 3)),
    dict(t=.92, hips=(.01, -.02, .08), hip_yaw=7, hip_pitch=2, yaw=10, pitch=3, roll=1, look=(2, 1)),
    dict(t=END),
]


def aimed(t, at, turn, rise, right, left, roll=0.0):
    """One key of the axe. at: the point of the haft in the right fist. turn and rise: where the
    head points, seen from the hero (turn 0 ahead, + left). roll 0: the edge leads a cut to the
    left; + lifts it. right, left: metres from the butt to each fist."""
    a, b, r = np.radians([turn, rise, roll])
    haft = np.array([np.sin(a) * np.cos(b), np.sin(b), np.cos(a) * np.cos(b)])
    edge = np.array([np.cos(a), 0, -np.sin(a)])
    edge = edge * np.cos(r) + np.cross(haft, edge) * np.sin(r)
    return dict(t=t, at=at, haft=haft, edge=edge, right=right, left=left)


# The head goes back over the right shoulder, drops to body height as he steps, sweeps right to
# left at full reach, and comes up and over again. The right fist slides down the haft into the
# blow and back up to lift the axe, as a woodcutter's does.
AXE = [
    None,  # the hold
    aimed(.08, (-.34, 1.41, .02), -130, 46, .98, .50, 22),
    aimed(.14, (-.37, 1.42, -.09), -150, 36, .86, .37, 25),
    aimed(.18, (-.34, 1.27, .20), -108, 22, .68, .25, 14),
    aimed(.215, (-.16, 1.11, .66), -56, 5, .50, .17, 4),
    aimed(.25, (.05, .97, 1.16), 0, -7, .35, .12, -2),
    aimed(.285, (.29, .90, 1.13), 54, -11, .36, .12, -12),
    aimed(.33, (.45, .88, .84), 96, -9, .39, .13, -32),
    aimed(.42, (.52, .90, .66), 120, -2, .45, .16, -56),
    aimed(.58, (.51, .97, .58), 126, 12, .55, .21, -80),
    dict(t=.82, at=(.16, 1.22, .50), haft=(.18, .97, .10), edge=(.45, 0, .9), right=.98, left=.54),
    None,
]
# Steps of each foot: when it leaves, when it lands, and where that is from the stance.
FEET = {"Left": [(.08, .22, (.04, .60), -6), (.72, .95, (0, 0), 0)], "Right": []}
FOOT_LIFT = 0.09
# Metres from the middle of the haft to the middle of a thigh or shin. The game plants his feet
# where he stands, so there a leg can be some 5 cm nearer.
LEG_ROOM = 0.15
# How far the back heel comes up as the hips go forward (seconds, degrees).
HEEL = {"Right": [(0, 0), (.13, 0), (.25, 40), (.56, 44), (.86, 6), (.96, 0), (END, 0)],
        "Left": [(0, 0), (END, 0)]}


def curve(times, values, at):
    return CubicSpline(np.asarray(times, float), np.asarray(values, float), bc_type="clamped")(at)


def along(q, v):
    return rotate(q, np.broadcast_to(v, q.shape[:-1] + (3,)))


def frame(haft, edge):
    """Turn of an axe with +Y along the haft and +Z along the edge."""
    haft = unit(np.asarray(haft, float))
    edge = np.asarray(edge, float)
    edge = unit(edge - haft * (edge * haft).sum(-1, keepdims=True))
    return Rotation.from_matrix(np.stack([np.cross(haft, edge), haft, edge], -1)).as_quat()


def wrap(angle):
    return (angle + np.pi) % (2 * np.pi) - np.pi


def capsule(p, a, b):
    ab = b - a
    t = np.clip(((p - a) * ab).sum(-1) / (ab * ab).sum(-1), 0, 1)[..., None]
    return np.linalg.norm(p - a - ab * t, axis=-1)


def is_arm(bone):
    side = bone.startswith(SIDES)
    return side and any(p in bone for p in ARM_PARTS) and not any(h in bone for h in HELPERS)


class Hold:
    """The approved two-handed hold on our standing hero, and the grips it closes."""

    def __init__(self, holds, body, build=HEROES["hero"], his=None):
        """his: the soldier's Hold, for a body that is not his."""
        self.body, self.build = body, build
        arms = {k: v for k, v in holds.clip("idle_carry").items() if is_arm(k[0]) and k[1] == "rotation"}
        if his:
            fitted = Fit(his, self).arms(his.pose, body.pose(body.clip("idle_sway"), 0.0))
            arms = {(bone, "rotation"): ([0.0], [turn]) for bone, turn in fitted.items()}
        stand = {k: v for k, v in body.clip("idle_sway").items() if not is_arm(k[0])}
        self.pose = body.pose({**stand, **arms}, 0.0)
        self.offset = {b: body.rest(b)[0] for b in body.names}
        self.turn = {b: self.local(self.pose, b) for b in body.names}
        place, turn = holds.rest("MainHand_Sparth")
        mesh = Rotation.from_matrix(np.stack([np.cross(Z, -X), Z, -X], 1)).as_quat()
        # The axe in the right hand's space.
        self.axe_place, self.axe_turn = place + rotate(turn, AXE_BUTT), mul(turn, mesh)
        if his:
            self.axe_place, self.axe_turn = Fit(his, self).seat()
        hand_place, hand_turn = self.pose["RightHand"]
        self.butt = hand_place + rotate(hand_turn, self.axe_place)
        self.axe = mul(hand_turn, self.axe_turn)
        # Each hand in the axe's space; [1] is how far up the haft it sits.
        self.grip = {}
        for side in SIDES:
            p, q = self.pose[side + "Hand"]
            self.grip[side] = (rotate(inverse(self.axe), p - self.butt), mul(inverse(self.axe), q))
        self.knuckles = {s: unit(self.offset[s + "MiddleProximal"]) for s in SIDES}
        # Where each forearm's roll is at ease, and how the arm bones sit round the elbow's hinge:
        # as they are in the hold.
        self.ease, self.seat, self.bow = {}, {}, {}
        for side in SIDES:
            shoulder, elbow, wrist = (self.pose[side + b][0] for b in ("UpperArm", "LowerArm", "Hand"))
            upper, lower = unit(elbow - shoulder)[None], unit(wrist - elbow)[None]
            line = unit(wrist - shoulder)[None]
            rest = elbow_rest(side, line, self.pose["UpperChest"][1][None])
            out = elbow - shoulder - line * ((elbow - shoulder) * line).sum()
            self.bow[side] = np.arctan2((out * np.cross(line, rest)).sum(), (out * rest).sum())
            self.ease[side] = forearm_roll(upper, lower, self.pose[side + "Hand"][1][None])[0]
            for bone, line in (("UpperArm", upper), ("LowerArm", lower)):
                self.seat[side + bone] = mul(inverse(hinge_frame(upper, line, lower)), self.pose[side + bone][1])

    def local(self, pose, bone):
        above = self.body.parent(bone)
        return pose[bone][1] if above is None else mul(inverse(pose[above][1]), pose[bone][1])


class Fit:
    """Carries the soldier's hold over to another body (see fit_clip.py for the other bones)."""

    AIMED = {"UpperArm": "LowerArm", "LowerArm": "Hand", "Hand": "MiddleProximal"}

    def __init__(self, his, hers):
        self.his, self.body, self.build = his, hers.body, hers.build
        self.was, self.now = his.body.pose(), hers.body.pose()
        self.aim = {}
        for bone in self.body.names:
            turn = np.array([0, 0, 0, 1.0])
            side = next((s for s in SIDES if bone.startswith(s)), "")
            part = "Hand" if any(f in bone for f in ARM_PARTS[4:]) else bone[len(side):]
            if side and part in self.AIMED:
                here, there = side + part, side + self.AIMED[part]
                turn = shortest(self.now[there][0] - self.now[here][0], self.was[there][0] - self.was[here][0])
            self.aim[bone] = turn

    def turned(self, bone, pose):
        """A bone of hers, as his is turned in his pose."""
        from_rest = mul(pose[bone][1], inverse(self.was[bone][1]))
        return mul(from_rest, mul(self.aim[bone], self.now[bone][1]))

    def seat(self):
        """The axe in her right hand's space: in the fold of her smaller fist, as far up the haft as in his."""
        his = self.his
        hand, grip = self.turned("RightHand", his.pose), his.grip["Right"][0]
        to_butt = -rotate(his.axe, grip * [self.build.fist, 1, self.build.fist])
        return rotate(inverse(hand), to_butt), mul(inverse(hand), his.axe)

    def arms(self, his_pose, her_pose):
        """{bone: turn against its parent} of her arms for one pose of his. her_pose gives the trunk."""
        chest = mul(mul(her_pose["UpperChest"][1], inverse(self.now["UpperChest"][1])),
                    inverse(mul(his_pose["UpperChest"][1], inverse(self.was["UpperChest"][1]))))
        out, turns = {}, {"UpperChest": her_pose["UpperChest"]}
        bones = [b for b in self.body.names if is_arm(b)]
        while len(turns) <= len(bones):
            for bone in bones:
                above = self.body.parent(bone)
                if bone not in turns and above in turns:
                    turns[bone] = (turns[above][0] + rotate(turns[above][1], self.body.rest(bone)[0]),
                                   mul(chest, self.turned(bone, his_pose)))
        self._close_left_fist(turns)
        for bone in bones:
            out[bone] = mul(inverse(turns[self.body.parent(bone)][1]), turns[bone][1])
        return out

    def _close_left_fist(self, turns):
        """Bends the left arm, elbow pointing as it did, until its fist is on the haft."""
        his, build = self.his, self.build
        place, turn = self.seat()
        hand, hand_turn = turns["RightHand"]
        butt, axe = hand + rotate(hand_turn, place), mul(hand_turn, turn)
        grip, right = his.grip["Left"][0], his.grip["Right"][0][1]
        up = right - (right - grip[1]) * build.size  # her fists are closer together, as her shoulders are
        goal = butt + rotate(axe, np.array([grip[0] * build.fist, up, grip[2] * build.fist]))
        shoulder, upper = turns["LeftUpperArm"]
        elbow, lower = turns["LeftLowerArm"]
        wrist, palm = turns["LeftHand"]
        line = goal - shoulder
        far = min(np.linalg.norm(line), build.reach)
        line = unit(line)
        swing = shortest(wrist - shoulder, line)
        bow = rotate(swing, elbow - shoulder)
        bow = unit(bow - line * (bow @ line))
        cos = np.clip((build.upper_arm ** 2 + far ** 2 - build.forearm ** 2) / (2 * build.upper_arm * far), -1, 1)
        knee = shoulder + (line * cos + bow * np.sqrt(1 - cos ** 2)) * build.upper_arm
        new_upper = mul(shortest(elbow - shoulder, knee - shoulder), upper)
        new_lower = mul(shortest(wrist - elbow, shoulder + line * far - knee), lower)
        # His palm on the haft is hers: the same turn against the axe.
        new_palm = mul(mul(axe, inverse(his.axe)), self.turned("LeftHand", his.pose))
        moved = mul(new_palm, inverse(palm))
        for bone in [b for b in turns if b.startswith("Left")]:
            if any(finger in bone for finger in ARM_PARTS[4:]):
                turns[bone] = (turns[bone][0], mul(moved, turns[bone][1]))
        turns["LeftUpperArm"], turns["LeftLowerArm"] = (shoulder, new_upper), (knee, new_lower)
        turns["LeftHand"] = (shoulder + line * far, new_palm)


def elbow_rest(side, line, chest):
    """Where an elbow hangs of itself: down, out and a little back from the line shoulder to wrist."""
    out = -1.0 if side == "Right" else 1.0
    rest = -.8 * Y + .75 * out * along(chest, X) - .25 * along(chest, Z)
    return unit(rest - line * (rest * line).sum(1, keepdims=True))


def hinge_frame(upper, along_bone, lower):
    """Turn of an arm bone whose +X is the elbow's hinge."""
    x = unit(np.cross(upper, lower))
    return Rotation.from_matrix(np.stack([x, along_bone, np.cross(x, along_bone)], -1)).as_quat()


def forearm_roll(upper, lower, hand):
    """How far the hand is rolled about the forearm, from the elbow's hinge."""
    r = mul(inverse(hinge_frame(upper, lower, lower)), hand)
    return 2 * np.arctan2(r[..., 1], r[..., 3])


def trunk_path(hold, keys, at):
    times = [k["t"] for k in keys]

    def track(name, i=None):
        return curve(times, [k.get(name, 0) if i is None else k.get(name, (0, 0, 0))[i] for k in keys], at)

    def turn(yaw, pitch, roll):
        return Rotation.from_euler("YXZ", np.stack([yaw, pitch, -roll], 1), degrees=True).as_quat()

    none = np.zeros(len(at))
    hips = turn(track("hip_yaw"), track("hip_pitch"), none)
    chest = turn(track("yaw"), track("pitch"), track("roll"))
    head = turn(track("look", 0), track("look", 1), none)
    turned = {"Hips": hips, "Spine": mix(hips, chest, .33), "Chest": mix(hips, chest, .68),
              "UpperChest": chest, "Neck": mix(chest, head, .5), "Head": head}
    place = hold.pose["Hips"][0] + np.stack([track("hips", i) for i in range(3)], 1) * hold.build.size
    out = {}
    for bone, above in zip(TRUNK_BONES, (None,) + TRUNK_BONES):
        if above is not None:
            place = out[above][0] + along(out[above][1], hold.offset[bone])
        out[bone] = (place, mul(turned[bone], np.broadcast_to(hold.pose[bone][1], hips.shape)))
    return out


# What the solver may change in each frame, and about how much of each it may use freely:
# axe place (3), haft direction (2), edge roll, left fist's roll round the haft, right and left
# elbow's swing, right and left collarbone (forward, up).
FREE = np.array([.05, .05, .05, .12, .12, .3, 1.2, .7, .7, .25, .25, .25, .25])
SMOOTH = np.array([.004] * 3 + [.012] * 2 + [.02, .05, .03, .03] + [.012] * 4)
SCALE = np.array([.05] * 3 + [.1] * 3 + [.5, .3, .3] + [.1] * 4)


class Swing:
    def __init__(self, hold, trunk, axe, end):
        self.hold = hold
        self.n = int(round(end * FPS)) + 1
        self.at = np.arange(self.n) / FPS
        self.trunk = trunk_path(hold, trunk, self.at)
        self.legs = legs_path(hold, self.trunk["Hips"], self.at)
        up = {s: hold.grip[s][0][1] for s in SIDES}
        rest = dict(at=hold.butt + rotate(hold.axe, Y) * up["Right"], haft=rotate(hold.axe, Y),
                    edge=rotate(hold.axe, Z), right=up["Right"], left=up["Left"])
        keys = [dict(rest, t=0.0)] + axe[1:-1] + [dict(rest, t=end)]
        times = [k["t"] for k in keys]
        turn = Rotation.from_quat(np.array([frame(k["haft"], k["edge"]) for k in keys]))
        self.axe = RotationSpline(times, turn)(self.at).as_quat()
        size = [1.0] + [hold.build.size] * (len(keys) - 2) + [1.0]  # the hold itself is measured on the body
        self.point = curve(times, [np.array(k["at"]) * n for k, n in zip(keys, size)], self.at)
        self.up = {s: curve(times, [k[s.lower()] for k in keys], self.at) for s in SIDES}
        self.x = np.zeros(self.n * len(FREE))

    def hand(self, side, butt, axe, roll):
        """Wrist and turn of a fist closed on the haft, slid along it and rolled round it."""
        place, turn = self.hold.grip[side]
        none = np.zeros(self.n)
        round_haft = np.stack([none, np.sin(roll / 2), none, np.cos(roll / 2)], 1)
        off = rotate(round_haft, np.broadcast_to(place * [1, 0, 1], (self.n, 3)))
        off = off + self.up[side][:, None] * Y
        return butt + rotate(axe, off), mul(axe, mul(round_haft, np.broadcast_to(turn, axe.shape)))

    def arm(self, side, wrist, swing, collar):
        hold, (chest, turn) = self.hold, self.trunk["UpperChest"]
        out = -1.0 if side == "Right" else 1.0
        lift = Rotation.from_euler("YZ", np.stack([-out * collar[:, 0], out * collar[:, 1]], 1)).as_quat()
        collarbone = mul(mul(mul(turn, lift), inverse(turn)),
                         mul(turn, np.broadcast_to(hold.turn[side + "Shoulder"], turn.shape)))
        shoulder = (chest + along(turn, hold.offset[side + "Shoulder"])
                    + along(collarbone, hold.offset[side + "UpperArm"]))
        line = wrist - shoulder
        far = np.linalg.norm(line, axis=1)
        build = hold.build
        reach = np.clip(far, .12, build.reach)
        line = line / far[:, None]
        cos = np.clip((build.upper_arm ** 2 + reach ** 2 - build.forearm ** 2) / (2 * build.upper_arm * reach), -1, 1)
        rest, swing = elbow_rest(side, line, turn), swing + hold.bow[side]
        bow = rest * np.cos(swing)[:, None] + np.cross(line, rest) * np.sin(swing)[:, None]
        elbow = shoulder + (line * cos[:, None] + bow * np.sqrt(1 - cos ** 2)[:, None]) * build.upper_arm
        end = shoulder + line * reach[:, None]
        return dict(collarbone=collarbone, elbow=elbow, upper=unit(elbow - shoulder), wrist=end,
                    lower=unit(end - elbow), short=far - build.reach)

    def solve_pose(self, x):
        v = x.reshape(self.n, -1)
        haft, edge = along(self.axe, Y), along(self.axe, Z)
        haft = unit(haft + along(self.axe, X) * v[:, 3:4] + edge * v[:, 4:5])
        axe = frame(haft, edge)
        axe = mul(axe, Rotation.from_rotvec(v[:, 5:6] * Y).as_quat())
        butt = self.point + v[:, :3] - haft * self.up["Right"][:, None]
        out = dict(v=v, axe=axe, haft=haft, butt=butt)
        for side, roll, swing, collar in (("Right", 0 * v[:, 6], v[:, 7], v[:, 9:11]),
                                          ("Left", v[:, 6], v[:, 8], v[:, 11:13])):
            wrist, hand = self.hand(side, butt, axe, roll)
            out[side] = dict(self.arm(side, wrist, swing, collar), hand=hand)
        return out

    def measure(self, side, arm):
        """Wrist bend, forearm roll from ease (radians), and room to the trunk and head (m)."""
        forearm = rotate(inverse(arm["hand"]), arm["lower"])
        bend = np.arccos(np.clip(forearm @ self.hold.knuckles[side], -1, 1))
        roll = wrap(forearm_roll(arm["upper"], arm["lower"], arm["hand"]) - self.hold.ease[side])
        low, high = self.trunk["Hips"][0], self.trunk["UpperChest"][0] + along(self.trunk["UpperChest"][1], Y) * .16
        middle = (arm["elbow"] + arm["wrist"]) / 2
        skull = self.trunk["Head"][0] + [0, .08, 0]
        size = self.hold.build.size
        room = np.stack([capsule(arm["elbow"], low, high) - .205 * size, capsule(middle, low, high) - .185 * size,
                         capsule(arm["wrist"], low, high) - .17 * size,
                         np.linalg.norm(middle - skull, axis=1) - .16 * size], 1)
        return bend, roll, room

    def haft_room(self, pose):
        """Room between points of the haft and the trunk, the head, the floor and the legs (m)."""
        low, high = self.trunk["Hips"][0], self.trunk["UpperChest"][0] + along(self.trunk["UpperChest"][1], Y) * .18
        skull = self.trunk["Head"][0] + along(self.trunk["Head"][1], Y) * .09
        room, size = [], self.hold.build.size
        for up in np.linspace(.02, AXE_LENGTH - .03, 12):
            p = pose["butt"] + pose["haft"] * up
            room += [capsule(p, low, high) - .185 * size, np.linalg.norm(p - skull, axis=1) - .17 * size, p[:, 1] - .10]
        # Closer together, as a shin that crosses the haft would slip between those.
        for up in np.linspace(.02, 1.3, 20):
            p = pose["butt"] + pose["haft"] * up
            room += [capsule(p, top, end) - LEG_ROOM for top, end in self.legs]
        return np.stack(room, 1)

    def cost(self, x):
        pose = self.solve_pose(x)
        v = pose["v"]
        parts = [v / FREE * .6]

        def under(value, scale):
            return np.maximum(-value, 0) / scale

        def bends(path):
            return np.concatenate([path[2:] - 2 * path[1:-1] + path[:-2], np.zeros((2, path.shape[1]))])

        for side in SIDES:
            arm = pose[side]
            bend, roll, room = self.measure(side, arm)
            parts += [np.stack([bend / np.radians(22), under(np.radians(30) - bend, np.radians(5)),
                                under(-.018 - arm["short"], .006), roll / np.radians(70),
                                under(np.radians(80) - np.abs(roll), np.radians(8))], 1),
                      under(room, .012), bends(arm["elbow"]) / .006 * .35]
        parts += [under(self.haft_room(pose), .009), bends(v) / SMOOTH * .35]
        ends = np.zeros_like(v)
        ends[0], ends[-1] = v[0] * 50, v[-1] * 50  # starts and ends in the hold itself
        return np.concatenate(parts + [ends], 1).ravel()

    def solve(self, rounds):
        free, rows = len(FREE), self.cost(self.x).size // self.n
        touches = lil_matrix((self.n * rows, self.n * free), dtype=int)
        for i in range(self.n):
            touches[i * rows:(i + 1) * rows, i * free:min(self.n, i + 3) * free] = 1
        fit = least_squares(self.cost, self.x, jac_sparsity=touches, max_nfev=rounds,
                            x_scale=np.tile(SCALE, self.n))
        self.x = fit.x
        return self

    def report(self):
        """What the rules ask of a strike (spec 0004 5a, hold rules), for the log and the json."""
        pose = self.solve_pose(self.x)
        tip = pose["butt"] + pose["haft"] * 1.62 + along(pose["axe"], Z) * .12
        turn = np.degrees(np.arctan2(tip[:, 0], tip[:, 2]))
        speed = np.r_[0, np.linalg.norm(np.diff(tip, axis=0), axis=1) * FPS]
        c = int(round(CONTACT * FPS))
        arc = [i for i in range(c - 12, c + 13) if abs(turn[i]) <= 75]
        out = {"tip_turn_at_contact_deg": turn[c], "tip_reach_at_contact_m": np.hypot(tip[c, 0], tip[c, 2]),
               "tip_height_over_arc_m": [tip[arc, 1].min(), tip[arc, 1].max()],
               "tip_speed_at_contact_m_s": speed[c], "tip_speed_peak_m_s": speed.max(),
               "haft_room_m": self.haft_room(pose).min()}
        for side in SIDES:
            bend, roll, room = self.measure(side, pose[side])
            out[side.lower() + "_wrist_bend_deg"] = np.degrees(bend).max()
            out[side.lower() + "_forearm_roll_deg"] = np.degrees(np.abs(roll)).max()
            out[side.lower() + "_fist_off_haft_m"] = max(pose[side]["short"].max(), 0)
            out[side.lower() + "_arm_room_m"] = room.min()
        return {k: np.round(v, 3).tolist() for k, v in out.items()}


def feet_path(hold, at):
    """Ankle and turn of both feet in every frame, and the times each is planted."""
    out, plants = {}, {}
    for side in ("Left", "Right"):
        ankle, turn = hold.pose[side + "Foot"]
        ball = rotate(turn, hold.offset[side + "Toes"])
        spot, yaw = np.zeros((len(at), 3)), np.zeros(len(at))
        here, faced, down = np.zeros(2), 0.0, [[0.0, END]]
        for leaves, lands, there, facing in FEET[side]:
            there = np.array(there, float) * hold.build.size
            u = np.clip((at - leaves) / (lands - leaves), 0, 1)
            w = u * u * (3 - 2 * u)
            after = at >= leaves
            spot[after, 0] = (here[0] + (there[0] - here[0]) * w)[after]
            spot[after, 2] = (here[1] + (there[1] - here[1]) * w)[after]
            spot[:, 1] += FOOT_LIFT * np.sin(np.pi * u) ** 1.5
            yaw[after] = (faced + (facing - faced) * w)[after]
            here, faced = there, facing
            down[-1][1] = leaves
            down.append([lands, END])
        heel = curve(*zip(*HEEL[side]), at)
        q = Rotation.from_euler("YX", np.stack([yaw, np.maximum(heel, 0)], 1), degrees=True).as_quat()
        # He rolls over the ball of the foot, which stays where it is.
        place = ankle + ball + spot - rotate(q, np.broadcast_to(ball, (len(at), 3)))
        toes = Rotation.from_rotvec(np.radians(yaw)[:, None] * Y).as_quat()
        out[side] = (place, mul(q, np.broadcast_to(turn, q.shape)),
                     mul(toes, np.broadcast_to(hold.pose[side + "Toes"][1], q.shape)))
        plants[side.lower()] = down
    return out, plants


def leg_turns(hold, side, hips, ankle, foot, toes):
    """Bends a leg so the ankle gets there, the knee keeping the way it points in the stance."""
    place, turn = hips
    joint = place + along(turn, hold.offset[side + "UpperLeg"])
    thigh, shin = (np.linalg.norm(hold.offset[side + b]) for b in ("LowerLeg", "Foot"))
    line = ankle - joint
    far = np.clip(np.linalg.norm(line, axis=1), .3, (thigh + shin) * .995)
    line = unit(line)
    knee = hold.pose[side + "LowerLeg"][0] - hold.pose[side + "UpperLeg"][0]
    ahead = mul(turn, np.broadcast_to(inverse(hold.pose["Hips"][1]), turn.shape))
    stance = unit(hold.pose[side + "Foot"][0] - hold.pose[side + "UpperLeg"][0])
    way = along(ahead, unit(knee - stance * (knee @ stance)))
    way = unit(way - line * (way * line).sum(1, keepdims=True))
    cos = np.clip((thigh ** 2 + far ** 2 - shin ** 2) / (2 * thigh * far), -1, 1)[:, None]
    knee_at = joint + (line * cos + way * np.sqrt(1 - cos ** 2)) * thigh
    end = joint + line * far[:, None]
    carried = mul(ahead, np.broadcast_to(hold.pose[side + "UpperLeg"][1], turn.shape))
    upper = mul(shortest(along(carried, Y), knee_at - joint), carried)
    carried = mul(upper, np.broadcast_to(hold.turn[side + "LowerLeg"], turn.shape))
    lower = mul(shortest(along(carried, Y), end - knee_at), carried)
    return {side + "UpperLeg": mul(inverse(turn), upper), side + "LowerLeg": mul(inverse(upper), lower),
            side + "Foot": mul(inverse(lower), foot), side + "Toes": mul(inverse(foot), toes)}


def legs_path(hold, hips, at):
    """Both ends of each thigh and shin in every frame."""
    out = []
    for side, (ankle, foot, toes) in feet_path(hold, at)[0].items():
        turns = leg_turns(hold, side, hips, ankle, foot, toes)
        joint = hips[0] + along(hips[1], hold.offset[side + "UpperLeg"])
        upper = mul(hips[1], turns[side + "UpperLeg"])
        knee = joint + along(upper, hold.offset[side + "LowerLeg"])
        end = knee + along(mul(upper, turns[side + "LowerLeg"]), hold.offset[side + "Foot"])
        out += [(joint, knee), (knee, end)]
    return out


def swing_tracks(swing):
    """{(bone, path): values} of the whole body for every frame, and the planted times."""
    hold, pose = swing.hold, swing.solve_pose(swing.x)
    trunk = swing.trunk
    turns = {"Hips": trunk["Hips"][1]}
    for above, bone in zip(TRUNK_BONES, TRUNK_BONES[1:]):
        turns[bone] = mul(inverse(trunk[above][1]), trunk[bone][1])
    for side in SIDES:
        arm = pose[side]
        chest = trunk["UpperChest"][1]
        upper = hinge_frame(arm["upper"], arm["upper"], arm["lower"])
        lower = hinge_frame(arm["upper"], arm["lower"], arm["lower"])
        # Forearm and wrist share whatever roll the hand has beyond the hold.
        more = wrap(forearm_roll(arm["upper"], arm["lower"], arm["hand"]) - hold.ease[side])
        upper = mul(upper, hold.seat[side + "UpperArm"])
        lower = mul(mul(lower, Rotation.from_rotvec(more[:, None] * .5 * Y).as_quat()), hold.seat[side + "LowerArm"])
        turns[side + "Shoulder"] = mul(inverse(chest), arm["collarbone"])
        turns[side + "UpperArm"] = mul(inverse(arm["collarbone"]), upper)
        turns[side + "LowerArm"] = mul(inverse(upper), lower)
        turns[side + "Hand"] = mul(inverse(lower), arm["hand"])
    feet, plants = feet_path(hold, swing.at)
    for side, (ankle, foot, toes) in feet.items():
        turns.update(leg_turns(hold, side, trunk["Hips"], ankle, foot, toes))
    tracks = {}
    for bone in hold.body.names:
        if is_arm(bone) and bone not in turns:
            turns[bone] = np.broadcast_to(hold.turn[bone], (swing.n, 4))  # the closed fingers
    for bone, turn in turns.items():
        flip = np.cumprod(np.r_[1, np.where((turn[1:] * turn[:-1]).sum(1) < 0, -1, 1)])
        tracks[bone, "rotation"] = turn * flip[:, None]
    root = hold.pose[hold.body.parent("Hips")]
    tracks["Hips", "translation"] = rotate(inverse(np.broadcast_to(root[1], (swing.n, 4))),
                                           trunk["Hips"][0] - root[0])
    tracks["Hips", "rotation"] = mul(np.broadcast_to(inverse(root[1]), (swing.n, 4)), tracks["Hips", "rotation"])
    return tracks, plants


def arm_loop(holds, body, source, ours, shift):
    clip, seconds = holds.clip(source), length(body.clip(ours))
    if ours == "idle_sway":
        seconds = length(clip)
    frames = int(round(seconds * FPS))
    own = max(t[-1] for (_, path), (t, _) in clip.items() if path == "rotation")
    tracks = {}
    for (bone, path), track in clip.items():
        if path == "rotation" and is_arm(bone) and bone in body.index:
            tracks[bone, path] = np.array([sample(track, own * ((i / frames + shift) % 1.0))
                                           for i in range(frames + 1)])
    return tracks


def her_arm_loop(his, hers, holds, source, ours, shift):
    """One of his arm loops on her: fitted frame by frame, each on its own trunk in its own loop."""
    arms, fit = arm_loop(holds, his.body, source, ours, shift), Fit(his, hers)
    count = len(next(iter(arms.values())))
    poses = []
    for i in range(count):
        trunks = []
        for body in (his.body, hers.body):
            clip = {k: v for k, v in body.clip(ours).items() if not is_arm(k[0])}
            trunks.append((body, clip, length(body.clip(ours)) * i / (count - 1)))
        body, clip, at = trunks[0]
        # arms and trunk run on different clocks in the standing hold: lay each at its own time
        frozen = {k: ([0.0], [sample(v, at)]) for k, v in clip.items()}
        frozen.update({k: ([0.0], [v[i]]) for k, v in arms.items()})
        poses.append(fit.arms(body.pose(frozen, 0.0), hers.body.pose(trunks[1][1], trunks[1][2])))
    tracks = {}
    for bone in poses[0]:
        turn = np.array([pose[bone] for pose in poses])
        flip = np.cumprod(np.r_[1, np.where((turn[1:] * turn[:-1]).sum(1) < 0, -1, 1)])
        tracks[bone, "rotation"] = turn * flip[:, None]
    return tracks


def save(template, clips, out):
    """Writes a skeleton-only .glb like the other hero clip files, holding only these clips."""
    doc, buffer = read_glb(template)
    doc.pop("extras", None)
    old = (dict(doc), buffer)
    doc = dict(doc, animations=[], accessors=[], bufferViews=[])
    buffer = bytearray()

    def add(raw, accessor):
        buffer.extend(b"\0" * (-len(buffer) % 4))
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(buffer), "byteLength": len(raw)})
        buffer.extend(raw)
        doc["accessors"].append(dict(accessor, bufferView=len(doc["bufferViews"]) - 1))
        return len(doc["accessors"]) - 1

    def keep(index):
        accessor = {k: v for k, v in old[0]["accessors"][index].items() if k not in ("bufferView", "byteOffset")}
        view = old[0]["bufferViews"][old[0]["accessors"][index]["bufferView"]]
        if accessor["componentType"] == 5126 and accessor["type"] != "MAT4":
            return add(accessor_bytes(old[0], old[1], index), accessor)
        start = view.get("byteOffset", 0) + old[0]["accessors"][index].get("byteOffset", 0)
        width = {"SCALAR": 1, "VEC4": 4, "MAT4": 16}[accessor["type"]]
        size = {5121: 1, 5123: 2, 5125: 4, 5126: 4}[accessor["componentType"]]
        return add(bytes(old[1][start:start + accessor["count"] * width * size]), accessor)

    for mesh in doc["meshes"]:
        for part in mesh["primitives"]:
            part["attributes"] = {k: keep(v) for k, v in part["attributes"].items()}
            if "indices" in part:
                part["indices"] = keep(part["indices"])
    for skin in doc["skins"]:
        if "inverseBindMatrices" in skin:
            skin["inverseBindMatrices"] = keep(skin["inverseBindMatrices"])
    nodes = {n.get("name"): i for i, n in enumerate(doc["nodes"])}
    for name, tracks in clips.items():
        count = len(next(iter(tracks.values())))
        times = np.arange(count, dtype="<f4") / FPS
        clock = add(times.tobytes(), dict(componentType=5126, count=count, type="SCALAR",
                                          min=[0.0], max=[float(times[-1])]))
        channels, samplers = [], []
        for (bone, path), values in sorted(tracks.items()):
            kind = "VEC4" if path == "rotation" else "VEC3"
            values = add(np.asarray(values, "<f4").tobytes(), dict(componentType=5126, count=count, type=kind))
            samplers.append(dict(input=clock, output=values, interpolation="LINEAR"))
            channels.append(dict(sampler=len(samplers) - 1, target=dict(node=nodes[bone], path=path)))
        doc["animations"].append(dict(name=name, channels=channels, samplers=samplers))
    write_glb(out, doc, buffer)


def extract(full, out):
    """Copies what this tool reads from the full holds file: 65 MB of body and gear stay behind."""
    source = read_glb(full)
    nodes = [{k: v for k, v in node.items() if k not in ("mesh", "skin")} for node in source[0]["nodes"]]
    doc = {k: source[0][k] for k in ("asset", "scene", "scenes")}
    target = (dict(doc, nodes=nodes, animations=[], accessors=[], bufferViews=[]), bytearray())
    for name, _, _ in LOOPS.values():
        copy_animation(source, target, name, lambda bone, path: path == "rotation" and is_arm(bone))
    write_glb(out, *target)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--holds", default=HOLDS, help="the approved holds (default: the extract next to this tool)")
    p.add_argument("--extract", metavar="FULL", help="first take that extract from the full holds file")
    p.add_argument("--hero", choices=HEROES, default="hero")
    p.add_argument("--out", help="default: <hero>_axe.glb among the game's clips")
    p.add_argument("--rounds", type=int, default=30)
    a = p.parse_args()
    if a.extract:
        extract(a.extract, a.holds)
    a.out = a.out or os.path.join(CLIPS, a.hero + "_axe.glb")
    holds, body = Glb(a.holds), Glb(os.path.join(CLIPS, "hero_locomotion.glb"))
    template = os.path.join(CLIPS, a.hero + "_locomotion.glb")
    hold = Hold(holds, body)
    if a.hero == "hero":
        clips = {name: arm_loop(holds, body, *how) for name, how in LOOPS.items()}
    else:
        his, hold = hold, Hold(holds, Glb(template), HEROES[a.hero], hold)
        clips = {name: her_arm_loop(his, hold, holds, *how) for name, how in LOOPS.items()}
    # Named, because Godot's import gives every other bone a track that holds its rest pose.
    info = {name: dict(loop=True, fps=FPS, bones=sorted(bone for bone, _ in clips[name]))
            for name in LOOPS}
    swing = Swing(hold, TRUNK, AXE, END).solve(a.rounds)
    clips["axe_cut"], plants = swing_tracks(swing)
    measured = swing.report()
    info["axe_cut"] = dict(loop=False, contact=CONTACT, cancel_from=FREE_FROM, plants=plants, fps=FPS, measured=measured,
                           grip_right=np.round(swing.up["Right"], 4).tolist())
    info["axe"] = dict(place=np.round(hold.axe_place, 5).tolist(), turn=np.round(hold.axe_turn, 6).tolist(),
                       grip_right=round(float(hold.grip["Right"][0][1]), 4), length=AXE_LENGTH)
    save(template, clips, a.out)
    with open(os.path.splitext(a.out)[0] + ".clips.json", "w") as fh:
        json.dump(info, fh, indent=1)
        fh.write("\n")
    print(json.dumps(measured, indent=1))


if __name__ == "__main__":
    main()
