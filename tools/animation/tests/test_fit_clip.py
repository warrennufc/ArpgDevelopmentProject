"""The shieldmaiden's clips are made for her own skeleton, and stand as the soldier's do (issue #249)."""
import json
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "..")
sys.path.insert(0, os.path.join(HERE, ".."))
import dodge_math as dm  # noqa: E402
import fit_clip as fc  # noqa: E402
import key_dodges as kd  # noqa: E402

SHIPPED = os.path.join(ROOT, "assets", "animation")
RESTS = {"hero": "skeleton_rest.json", "shieldmaiden": "skeleton_rest_female.json"}


def library(who, what="locomotion"):
    return kd.Glb(os.path.join(SHIPPED, f"{who}_{what}.glb"))


def standing(who, step=24):
    """(rig, [joints of the standing clip on every step-th key])."""
    glb = library(who)
    rig, clips = kd.Rig(glb), kd.Clips(glb)
    return rig, [rig.place(*clips.pose("idle_sway", i)) for i in range(0, 241, step)]


@pytest.mark.parametrize("who", RESTS)
@pytest.mark.parametrize("what", ["locomotion", "dodges", "hits"])
def test_every_library_is_on_the_skeleton_of_its_hero(who, what):
    with open(os.path.join(ROOT, "docs", "art", "blender", "heroes", RESTS[who])) as fh:
        rest = json.load(fh)
    rig = kd.Rig(library(who, what))
    world = rig.place({}, rig.offset["Hips"])
    for bone in rest.keys() & world.keys():
        x, y, z = rest[bone][0]  # Blender has z up
        assert dm.length(dm.sub(world[bone][0], (x, z, -y))) < 0.001, bone


def test_her_standing_feet_keep_as_still_as_his():
    for who in RESTS:
        _, worlds = standing(who)
        for foot in ("LeftToes", "RightToes"):
            assert dm.max_slide([w[foot][0] for w in worlds]) < 0.003, (who, foot)


def test_she_stands_as_he_does_in_proportion():
    (his_rig, his), (her_rig, hers) = standing("hero"), standing("shieldmaiden")
    size = fc.Fit(his_rig, her_rig).scale
    assert size == pytest.approx(0.901, abs=0.002)
    for he, she in zip(his, hers):
        assert she["Hips"][0][1] / he["Hips"][0][1] == pytest.approx(size, abs=0.02)
        for side in kd.SIDES:
            for bone, tip in (("UpperArm", "LowerArm"), ("LowerArm", "Hand")):
                ways = [dm.norm(dm.sub(w[side + tip][0], w[side + bone][0])) for w in (he, she)]
                assert dm.length(dm.sub(*ways)) < 0.01, side + bone  # the arms point the same way


def test_a_clip_fitted_to_its_own_skeleton_does_not_change():
    glb = library("hero")
    rig = kd.Rig(glb)
    rots, hips = kd.Clips(glb).pose("idle_sway", 60)
    pose, at = fc.Fit(rig, rig).pose(rots, hips, set(rots))
    assert dm.length(dm.sub(at, hips)) < 1e-6
    assert max(dm.angle_between(pose[b], rots[b]) for b in rots) < 0.1


def test_a_layer_turns_her_the_same_way_seen_from_outside():
    old, new = kd.Rig(library("hero")), kd.Rig(library("shieldmaiden"))
    fit = fc.Fit(old, new)
    tip = dm.axis_angle((1, 0, 0), 8)
    turns = []
    for rig, was, turn in ((old, fit.was, tip), (new, fit.now, fit.layer("UpperChest", tip))):
        world = rig.place({"UpperChest": dm.qmul(turn, rig.rest["UpperChest"])}, rig.offset["Hips"])
        turns.append(dm.qmul(world["UpperChest"][1], dm.qinv(was["UpperChest"][1])))
    assert dm.angle_between(*turns) < 0.1
