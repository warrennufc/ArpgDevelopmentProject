"""Knees, ankles and elbows: joint_metrics.py on made-up limbs, and limb_checks.py on every shipped clip."""
import glob
import json
import math
import os
import sys

import numpy as np
import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import check_locomotion  # noqa: E402
import clip_checks as cc  # noqa: E402
import dodge_math as dm  # noqa: E402
import glb_clips  # noqa: E402
import joint_metrics as jm  # noqa: E402
import limb_checks as lc  # noqa: E402
import wrist_math as wm  # noqa: E402

LIBRARIES = sorted(glob.glob(os.path.join(lc.LIBRARY, "*.glb")))
SIDES = ("Left", "Right")
X, Y, Z = np.eye(3)
MIRROR = np.diag([-1.0, 1.0, 1.0])
ODD = wm.rotation([1.0, 2.0, 3.0], 50)  # bones have axes of their own; no measure may depend on them


def turn(axis, deg, flip):
    """A turn given for the left side, mirrored for the right one."""
    return flip @ wm.rotation(axis, deg) @ flip


class Limbs:
    """The left leg and arm of a body that faces +Z (Y up, left is +X). The right ones are mirrored.

    The knee is bent 6 degrees at rest and the elbow 45, as on our heroes; the foot slopes down to its ball.
    """

    def __init__(self, side):
        self.side, self.flip = side, np.eye(3) if side == "Left" else MIRROR
        self.hip, self.knee = self.flip @ [0.1, 1.0, 0.0], self.flip @ [0.1, 0.55, 0.0]
        self.shin = wm.rotation(X, 6) @ [0.0, -0.45, 0.0]
        self.foot = np.array([0.0, -0.07, 0.14])
        ankle = self.knee + self.shin
        self.rest_knee = jm.rest_knee(side, ODD, self.hip, self.knee, ankle, ankle + self.foot)
        self.rest_ankle = jm.rest_ankle(side, self.knee, ODD, ankle, ODD, ankle + self.foot)
        self.shoulder, self.elbow = self.flip @ [0.2, 1.4, 0.0], self.flip @ [0.2, 1.1, 0.0]
        self.fore = wm.rotation(X, -45) @ [0.0, -0.28, 0.0]
        self.rest_elbow = jm.rest_elbow(side, ODD, self.shoulder, self.elbow, self.elbow + self.fore)

    def bent_knee(self, bend, out=0.0, whole=np.eye(3)):
        """A knee bent from straight, its shin then swung `out` degrees away from the other leg."""
        shin = turn(Z, out, self.flip) @ [0.0, -0.45, 0.0]
        return jm.hinge_angles(self.rest_knee, whole @ ODD, whole @ self.knee,
                               whole @ (self.knee + wm.rotation(X, bend) @ shin))

    def bent_elbow(self, bend, roll=0.0):
        """An elbow bent from straight on an upper arm that is rolled about its length against the bend."""
        upper = turn(Y, roll, self.flip) @ ODD
        return jm.hinge_angles(self.rest_elbow, upper, self.elbow,
                               self.elbow + wm.rotation(X, -bend) @ [0.0, -0.28, 0.0])

    def moved_ankle(self, up=0.0, tilt=0.0, whole=np.eye(3)):
        """A foot folded up about the hinge and rolled about its own length, + with the sole to the other foot."""
        move = wm.rotation(X, -up) @ turn(self.foot, -tilt, self.flip)
        ankle = self.knee + self.shin
        return jm.ankle_angles(self.rest_ankle, whole @ self.knee, whole @ ODD, whole @ ankle,
                               whole @ move @ ODD, whole @ (ankle + move @ self.foot))


@pytest.mark.parametrize("side", SIDES)
def test_a_knee_counts_from_a_straight_leg_and_backward_is_negative(side):
    leg = Limbs(side)
    assert jm.hinge_angles(leg.rest_knee, ODD, leg.knee, leg.knee + leg.shin) == pytest.approx((6, 0), abs=1e-6)
    for bend in (-40, -1, 0, 6, 90, 150):
        assert leg.bent_knee(bend) == pytest.approx((bend, 0), abs=1e-6)
    whole = wm.rotation([3.0, -1.0, 2.0], 130)  # lying down changes nothing
    assert leg.bent_knee(-12, whole=whole) == pytest.approx((-12, 0), abs=1e-6)


@pytest.mark.parametrize("side", SIDES)
def test_a_shin_toward_the_other_leg_is_a_positive_sideways_bend(side):
    leg = Limbs(side)
    for bend in (0, 20, 90):
        for out in (-20, 20):
            assert leg.bent_knee(bend, out) == pytest.approx((bend, -out), abs=1e-6)


@pytest.mark.parametrize("side", SIDES)
def test_an_elbow_counts_from_a_straight_arm_and_backward_is_negative(side):
    arm = Limbs(side)
    for bend in (-30, 0, 45, 140):
        assert arm.bent_elbow(bend) == pytest.approx((bend, 0), abs=1e-6)


def test_an_upper_arm_rolled_off_its_elbow_reads_as_a_sideways_bend_on_both_sides():
    left, right = (Limbs(side).bent_elbow(90, roll=40) for side in SIDES)
    assert left == pytest.approx(right, abs=1e-6)
    assert abs(left[1]) == pytest.approx(40, abs=1e-6)
    for side in SIDES:
        bend, _ = Limbs(side).bent_elbow(60, roll=180)  # turned right round, it bends the wrong way
        assert bend == pytest.approx(-60, abs=1e-6)
        arm = Limbs(side)
        across = arm.elbow + arm.flip @ [-0.2, 0.0, 0.2]
        assert jm.hinge_angles(arm.rest_elbow, ODD, arm.elbow, across)[1] == pytest.approx(45, abs=1e-6)


def test_a_limb_that_is_straight_at_rest_shows_no_hinge():
    with pytest.raises(ValueError, match="too straight"):
        jm.rest_elbow("Left", np.eye(3), [0, 1.4, 0], [0, 1.1, 0], [0, 0.8, 0.01])


@pytest.mark.parametrize("side", SIDES)
def test_an_ankle_counts_from_rest_up_toward_the_shin_and_in_toward_the_other_foot(side):
    leg = Limbs(side)
    whole = wm.rotation([1.0, 1.0, -2.0], 75)
    for up in (-90, -50, 0, 39, 60):  # -90 is past the line of the shin
        assert leg.moved_ankle(up) == pytest.approx((up, 0), abs=1e-5)
        for tilt in (-30, 30):
            assert leg.moved_ankle(up, tilt, whole) == pytest.approx((up, tilt), abs=1e-5)
    # the sole of a foot tilted in does face the other foot
    sole = turn(leg.foot, -30, leg.flip) @ -Y
    assert sole @ (leg.flip @ X) < -0.3


def test_the_limits_are_the_ones_the_other_tools_use():
    assert (dm.ANKLE_LIMIT, dm.ANKLE_LIMIT_FALLING) == (39.0, 44.0)
    assert check_locomotion.MAX_ANKLE == lc.CHECKS["ankle up"] == dm.ANKLE_LIMIT
    assert lc.limit_of("ankle up", "death_left") == dm.ANKLE_LIMIT_FALLING
    assert lc.limit_of("ankle up", "stagger_left") == dm.ANKLE_LIMIT
    assert lc.CHECKS["knee back"] == 0.0  # as leg_problems: the knee never passes the line from hip to ankle


def test_check_locomotion_reads_the_same_ankle_and_the_same_straight_knee():
    """That file works on tuples with Z up; its angle has to be this one all the same."""
    path = os.path.join(lc.LIBRARY, "hero_hits.glb")
    rig, (doc, buffer) = cc.Rig(path), glb_clips.read_glb(path)
    for name in ("stagger_front", "death_left"):
        mine = [lc.angles(rig, cc.hc.Clip(rig.g, rig.g.animation(name), cc.FPS), side) for side in SIDES]
        theirs = check_locomotion.Clip(doc, buffer, name)
        assert max(a["ankle up"].max() for a in mine) == pytest.approx(theirs.ankle_fold(), abs=0.01)
        assert (max(a["knee back"].max() for a in mine) < 0) == (theirs.knee_ahead() > 0)


@pytest.mark.parametrize("bone,axis,degrees,check", [
    ("LowerLeg", "hinge", -130, "knee back"), ("LowerLeg", "hinge", 165, "knee fold"),
    ("LowerLeg", "across", 60, "knee side"), ("Foot", "hinge", -60, "ankle up"), ("Foot", "hinge", 90, "ankle down"),
    ("LowerArm", "hinge", 130, "elbow back"), ("LowerArm", "hinge", -165, "elbow fold"),
    ("LowerArm", "length", 170, "forearm roll")])
@pytest.mark.parametrize("side", SIDES)
def test_a_broken_joint_fails_a_good_clip(side, bone, axis, degrees, check):
    """Turn one joint of the run too far on one frame: that frame has to be named as a new fault."""
    rig = RUN
    clip = cc.hc.Clip(rig.g, rig.g.animation("run"), cc.FPS)
    assert lc.angles(rig, clip, side)[check].max() <= lc.CHECKS[check]
    above, below = {"LowerLeg": ("UpperLeg", "Foot"), "LowerArm": ("UpperArm", "Hand"),
                    "Foot": ("LowerLeg", "Toes")}[bone]
    start, joint, end = (rig.place(clip, side + b)[7] for b in (above, bone, below))
    length = jm.unit(end - joint)
    hinge = (rig.turn(clip, side + above)[7] @ rig.turn(rig.rest, side + above)[0].T) @ X
    if bone == "LowerArm":
        hinge = -np.cross(joint - start, end - joint)
    spin = {"hinge": hinge, "length": length, "across": np.cross(hinge, length)}[axis]
    if check.endswith("fold"):  # to there, not by that much: past 180 the limb has come round to its back
        degrees -= math.copysign(lc.angles(rig, clip, side)[check][7], degrees)
    move = np.eye(4)
    move[:3, :3] = wm.rotation(spin, degrees)
    move[:3, 3] = joint - move[:3, :3] @ joint
    for name in (bone, below):
        node = rig.g.index[side + name]
        clip.world[7, node] = move @ clip.world[7, node]
    track = lc.angles(rig, clip, side)[check]
    assert np.flatnonzero(track > lc.CHECKS[check]).tolist() == [7]


RUN = cc.Rig(os.path.join(lc.LIBRARY, "hero_locomotion.glb"))


def test_a_flinch_is_judged_on_the_standing_body_and_a_hold_by_its_arms_alone():
    path = os.path.join(lc.LIBRARY, "hero_hits.glb")
    rig, idle = cc.Rig(path), lc.standing(path)
    clip = cc.hc.Clip(rig.g, rig.g.animation("flinch_front_a"), cc.FPS)
    clip.keys = rig.g.animation("flinch_front_a")
    lc.lay_on(rig, clip, idle, before=False)
    stand = cc.hc.Clip(RUN.g, RUN.g.animation("idle_sway"), 0)
    for side in SIDES:  # the first frame is no change yet: he stands as in the idle
        for check, track in lc.angles(RUN, stand, side).items():
            assert lc.angles(rig, clip, side)[check][0] == pytest.approx(track[0], abs=0.05), check
    rows, *_ = lc.check_file(os.path.join(lc.LIBRARY, "hero_axe.glb"), ("axe_idle",))
    assert {r["check"].split()[0] for r in rows} == {"elbow", "forearm"}


@pytest.mark.parametrize("path", LIBRARIES, ids=lambda p: os.path.basename(p)[:-4])
def test_every_shipped_clip_keeps_its_limbs_within_a_bodys_reach(path):
    rows, new, old, spent = lc.check_file(path)
    assert not new, "\n".join(map(cc.line, new))
    assert not spent, f"these pass now, delete them from known_failures.json: {spent}"
    with open(path[:-4] + ".clips.json", encoding="utf-8") as fh:
        clips = {name for name in json.load(fh) if name != "axe"}  # that one says how the axe sits in the hand
    assert {r["clip"] for r in rows} == clips
    assert all(math.isfinite(r["value"]) for r in rows)
    kit = os.path.basename(path)[:-4]
    listed = [k for k in cc.load_known() if k["file"] == kit and k["check"] in lc.CHECKS]
    assert len(listed) == len(old), "an entry of known_failures.json names no clip"


def test_every_library_is_checked_and_named():
    assert len(LIBRARIES) >= 9
    names = {os.path.basename(p)[:-4] for p in LIBRARIES}
    assert all(k["file"] in names for k in cc.load_known() if k["check"] in lc.CHECKS)
