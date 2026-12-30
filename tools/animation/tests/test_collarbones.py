"""Tests for collarbones.py: the hero's shoulders sit where a man's do, in every clip we ship (#252)."""
import math
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import check_locomotion  # noqa: E402
import collarbones as cb  # noqa: E402
import glb_clips  # noqa: E402
import plant_feet as pf  # noqa: E402
import split_breath  # noqa: E402

SHIPPED = os.path.join(HERE, "..", "..", "..", "assets", "animation")
HEROES = ["hero", "shieldmaiden"]
# Furthest mean turn from rest. A dodge, a stagger or a fall may shrug for a moment, but no clip may live there.
MOST_ON_AVERAGE = 15.0


def library(name):
    return glb_clips.read_glb(os.path.join(SHIPPED, name))


def hunch(doc, buffer, name):
    """Put the old error back into both arms of a seated clip."""
    clip = check_locomotion.Clip(doc, buffer, name)
    data = next(a for a in doc["animations"] if a["name"] == name)
    tracks = {c["target"]["node"]: data["samplers"][c["sampler"]]
              for c in data["channels"] if c["target"]["path"] == "rotation"}
    for side in cb.SIDES:
        wrong = cb.sweep(clip.world(side + "Shoulder", None)[0], side)
        cb.rewrite(doc, buffer, tracks[clip.nodes[side + "Shoulder"]], lambda q, k=wrong: pf.qmul(q, k))
        cb.rewrite(doc, buffer, tracks[clip.nodes[side + "UpperArm"]], lambda q, k=pf.qinv(wrong): pf.qmul(k, q))


def angle(a, b):
    return math.degrees(pf.length(pf.rotation_vector(pf.qmul(a, pf.qinv(b)))))


@pytest.mark.parametrize("name", [f"{who}_{what}.glb" for who in HEROES for what in ("locomotion", "dodges", "hits")])
def test_no_shipped_clip_holds_the_shoulders_hunched(name):
    doc, buffer = library(name)
    for animation in doc["animations"]:
        if animation["name"] == split_breath.BREATH:
            continue  # not a pose: what a breath changes on one
        clip = check_locomotion.Clip(doc, buffer, animation["name"])
        for side in cb.SIDES:
            turned = cb.turns(clip, side, 3)
            assert sum(turned) / len(turned) <= MOST_ON_AVERAGE, (animation["name"], side)


@pytest.mark.parametrize("who", HEROES)
def test_the_standing_loop_and_the_runs_stay_near_rest_on_every_frame(who):
    path = os.path.join(SHIPPED, who + "_locomotion.glb")
    assert check_locomotion.measure_standing(path) <= cb.MAX_TURN
    for name, row in check_locomotion.measure(path).items():
        assert row["style"] or row["collarbone"] <= cb.MAX_TURN, name  # a styled walk may carry them its own way


def test_seating_takes_out_the_sweep_and_leaves_the_arms_pointing_the_same_way():
    seated = library("hero_locomotion.glb")
    doc, buffer = library("hero_locomotion.glb")
    hunch(doc, buffer, "idle_sway")
    before = check_locomotion.Clip(doc, buffer, "idle_sway")
    assert min(cb.turns(before, "Left", 30)) > cb.UNSEATED
    cb.seat(doc, buffer, "idle_sway")
    after = check_locomotion.Clip(doc, buffer, "idle_sway")
    want = check_locomotion.Clip(*seated, "idle_sway")
    for frame in (0, 97, 300):
        for side in cb.SIDES:
            assert angle(after.world(side + "Shoulder", frame)[0], want.world(side + "Shoulder", frame)[0]) < 0.01
            for bone in ("UpperArm", "LowerArm", "Hand"):
                assert angle(after.world(side + bone, frame)[0], before.world(side + bone, frame)[0]) < 0.01


def test_seating_one_clip_leaves_clips_that_share_its_keys_alone():
    doc, buffer = library("hero_locomotion.glb")
    hunch(doc, buffer, "idle_sway")
    twin = next(a for a in doc["animations"] if a["name"] == "idle_sway")
    doc["animations"].append({"name": "twin", "channels": twin["channels"],
                              "samplers": [dict(s) for s in twin["samplers"]]})
    cb.seat(doc, buffer, "idle_sway")
    assert min(cb.turns(check_locomotion.Clip(doc, buffer, "twin"), "Left", 60)) > cb.UNSEATED


def test_a_seated_clip_is_refused():
    with pytest.raises(ValueError, match="already seated"):
        cb.seat(*library("hero_locomotion.glb"), "idle_sway")
