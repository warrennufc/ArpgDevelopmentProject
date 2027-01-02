"""The two-handed axe (issue #57): the committed clips keep the limits of a strike, and they are what
the tables in key_axe.py and the committed holds give."""
import json
import os
import sys

import numpy as np
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import clip_checks as cc  # noqa: E402
import joint_metrics as jm  # noqa: E402
import key_axe as ka  # noqa: E402
from skeleton_math import Glb, Y, Z, inverse, length, mul, rotate  # noqa: E402

CLIPS = os.path.join(HERE, "..", "..", "..", "assets", "animation")
BODY = Glb(os.path.join(CLIPS, "hero_locomotion.glb"))
SHIPPED = Glb(os.path.join(CLIPS, "hero_axe.glb"))
HOLDS = Glb(ka.HOLDS)
with open(os.path.join(CLIPS, "hero_axe.clips.json")) as fh:
    INFO = json.load(fh)
CUT = SHIPPED.clip("axe_cut")
FRAMES = len(INFO["axe_cut"]["grip_right"])


@pytest.fixture(scope="module")
def hold():
    return ka.Hold(HOLDS, BODY)


@pytest.fixture(scope="module")
def poses():
    return [SHIPPED.pose(CUT, i / ka.FPS) for i in range(FRAMES)]


def axe_in(pose, frame):
    """Butt and turn of the axe in the right fist, as HeldAxe has it in the game."""
    info = INFO["axe"]
    turn = np.array(info["turn"])
    slide = INFO["axe_cut"]["grip_right"][frame] - info["grip_right"]
    place, q = pose["RightHand"]
    return place + rotate(q, np.array(info["place"]) - rotate(turn, Y) * slide), mul(q, turn)


def same_turns(a, b):
    return np.abs((np.asarray(a) * np.asarray(b)).sum(-1)) == pytest.approx(1.0, abs=1e-5)


def test_the_measured_strike_keeps_the_limits():
    got = INFO["axe_cut"]["measured"]
    assert got["tip_reach_at_contact_m"] >= 2.2
    assert abs(got["tip_turn_at_contact_deg"]) <= 5
    assert got["tip_speed_at_contact_m_s"] >= 0.85 * got["tip_speed_peak_m_s"]
    assert got["tip_height_over_arc_m"][0] >= 0.8 and got["tip_height_over_arc_m"][1] <= 1.8
    assert got["haft_room_m"] >= -0.01
    for side in ("left", "right"):
        assert got[side + "_wrist_bend_deg"] <= 60
        assert got[side + "_forearm_roll_deg"] <= 90
        assert got[side + "_fist_off_haft_m"] <= 0.02
        assert got[side + "_arm_room_m"] >= -0.01


def test_the_reported_wrist_bend_is_the_one_every_tool_measures():
    """Read back from the shipped file with joint_metrics.py, as clip_checks.py does (#130)."""
    rig = cc.Rig(os.path.join(CLIPS, "hero_axe.glb"))
    clip = cc.hc.Clip(rig.g, rig.g.animation("axe_cut"), ka.FPS)
    for side in ka.SIDES:
        elbow, _, wrist, hand = rig.arm(clip, side)
        bend = max(jm.wrist_bend(h @ rig.hands[side].line, e, w) for e, w, h in zip(elbow, wrist, hand))
        assert INFO["axe_cut"]["measured"][side.lower() + "_wrist_bend_deg"] == pytest.approx(bend, abs=0.01)


def test_the_clip_itself_lands_where_the_numbers_say(poses):
    frame = round(INFO["axe_cut"]["contact"] * ka.FPS)
    butt, turn = axe_in(poses[frame], frame)
    tip = butt + rotate(turn, Y) * 1.62 + rotate(turn, Z) * .12
    assert np.hypot(tip[0], tip[2]) == pytest.approx(INFO["axe_cut"]["measured"]["tip_reach_at_contact_m"], abs=.01)
    assert np.degrees(np.arctan2(tip[0], tip[2])) == pytest.approx(0, abs=5)


def test_the_left_fist_never_leaves_the_haft(hold, poses):
    place, _ = hold.grip["Left"]
    off_middle = np.hypot(place[0], place[2])
    for frame, pose in enumerate(poses):
        butt, turn = axe_in(pose, frame)
        wrist = rotate(inverse(turn), pose["LeftHand"][0] - butt)
        assert np.hypot(wrist[0], wrist[2]) == pytest.approx(off_middle, abs=.02), frame


def test_the_haft_stays_off_both_legs(poses):
    for frame, pose in enumerate(poses):
        butt, turn = axe_in(pose, frame)
        haft = butt + rotate(turn, Y) * np.linspace(0, 1.6, 81)[:, None]
        for side in ka.SIDES:
            joints = [pose[side + part][0] for part in ("UpperLeg", "LowerLeg", "Foot")]
            for top, end in zip(joints, joints[1:]):
                assert ka.capsule(haft, top, end).min() >= .12, (frame, side)


def test_the_clip_starts_and_ends_in_the_hold(hold, poses):
    for pose in (poses[0], poses[-1]):
        for bone in ("Hips", "UpperChest", "RightHand", "LeftHand", "LeftFoot", "RightFoot"):
            assert pose[bone][0] == pytest.approx(hold.pose[bone][0], abs=.01), bone


def test_the_committed_clip_is_the_one_in_the_tables(hold):
    """Without the solver: trunk, legs, plants and grip follow from the tables alone. When this
    fails, somebody changed a table and did not run key_axe.py."""
    swing = ka.Swing(hold, ka.TRUNK, ka.AXE, ka.END)
    assert swing.n == FRAMES
    assert swing.up["Right"] == pytest.approx(np.array(INFO["axe_cut"]["grip_right"]), abs=1e-4)
    tracks, plants = ka.swing_tracks(swing)
    assert plants == INFO["axe_cut"]["plants"]
    for (bone, path), values in tracks.items():
        if ka.is_arm(bone):
            continue
        shipped = CUT[bone, path][1]
        if path == "rotation":
            assert same_turns(values, shipped), bone
        else:
            assert values == pytest.approx(shipped, abs=1e-4), bone
    assert INFO["axe"]["place"] == pytest.approx(hold.axe_place, abs=1e-4)
    assert same_turns(INFO["axe"]["turn"], hold.axe_turn)


@pytest.mark.parametrize("name", ka.LOOPS)
def test_the_carries_are_the_approved_holds(name):
    source, ours, shift = ka.LOOPS[name]
    tracks = ka.arm_loop(HOLDS, BODY, source, ours, shift)
    shipped = SHIPPED.clip(name)
    assert set(tracks) == set(shipped)
    assert sorted(bone for bone, _ in tracks) == INFO[name]["bones"]
    assert all(ka.is_arm(bone) for bone, _ in tracks)
    for key, values in tracks.items():
        assert same_turns(values, shipped[key][1]), key
    if ours != "idle_sway":
        assert length(shipped) == pytest.approx(length(BODY.clip(ours)), abs=1 / ka.FPS)


def test_the_extract_holds_only_the_arms():
    assert {clip["name"] for clip in HOLDS.doc["animations"]} == {how[0] for how in ka.LOOPS.values()}
    assert "meshes" not in HOLDS.doc
    for clip in HOLDS.doc["animations"]:
        for bone, path in HOLDS.clip(clip["name"]):
            assert path == "rotation" and ka.is_arm(bone)
