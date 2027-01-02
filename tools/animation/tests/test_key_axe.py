"""The two-handed axe (issue #57): the committed clips keep the limits of a strike, and they are what
the tables in key_axe.py and the committed holds give. His first, then the shieldmaiden's (#249)."""
import json
import os
import sys

import numpy as np
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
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


HER_BODY = Glb(os.path.join(CLIPS, "shieldmaiden_locomotion.glb"))
HERS = Glb(os.path.join(CLIPS, "shieldmaiden_axe.glb"))
with open(os.path.join(CLIPS, "shieldmaiden_axe.clips.json")) as fh:
    HER_INFO = json.load(fh)


@pytest.fixture(scope="module")
def her_hold(hold):
    return ka.Hold(HOLDS, HER_BODY, ka.HEROES["shieldmaiden"], hold)


def test_her_strike_keeps_his_times_and_the_limits_of_a_body():
    his, hers = INFO["axe_cut"], HER_INFO["axe_cut"]
    for key in ("contact", "cancel_from", "plants", "fps", "loop", "grip_right"):
        assert hers[key] == his[key], key
    got = hers["measured"]
    assert got["tip_reach_at_contact_m"] >= 2.1  # shorter arms and legs; the rules reach as far for both
    assert abs(got["tip_turn_at_contact_deg"]) <= 5
    assert got["haft_room_m"] >= -0.01
    for side in ("left", "right"):
        assert got[side + "_wrist_bend_deg"] <= 60
        assert got[side + "_forearm_roll_deg"] <= 90
        assert got[side + "_fist_off_haft_m"] <= 0.02
        assert got[side + "_arm_room_m"] >= -0.01


def test_her_clip_is_the_one_in_the_tables(her_hold):
    tracks, _ = ka.swing_tracks(ka.Swing(her_hold, ka.TRUNK, ka.AXE, ka.END))
    shipped = HERS.clip("axe_cut")
    for (bone, path), values in tracks.items():
        if not ka.is_arm(bone) and path == "rotation":
            assert same_turns(values, shipped[bone, path][1]), bone
    assert HER_INFO["axe"]["place"] == pytest.approx(her_hold.axe_place, abs=1e-4)


@pytest.mark.parametrize("name", ka.LOOPS)
def test_her_carries_have_both_fists_on_the_haft(name, her_hold):
    source, ours, _ = ka.LOOPS[name]
    arms, trunk = HERS.clip(name), HER_BODY.clip(ours)
    assert sorted(bone for bone, _ in arms) == HER_INFO[name]["bones"] == INFO[name]["bones"]
    info, grip = HER_INFO["axe"], her_hold.grip["Left"][0]
    for share in np.linspace(0, 1, 9):
        frozen = {k: ([0.0], [ka.sample(v, share * length(trunk))]) for k, v in trunk.items()}
        frozen.update({k: ([0.0], [ka.sample(v, share * length(arms))]) for k, v in arms.items()})
        pose = HER_BODY.pose(frozen, 0.0)
        place, turn = pose["RightHand"]
        butt, axe = place + rotate(turn, np.array(info["place"])), mul(turn, np.array(info["turn"]))
        wrist = rotate(inverse(axe), pose["LeftHand"][0] - butt)
        assert np.hypot(wrist[0], wrist[2]) == pytest.approx(np.hypot(grip[0], grip[2]), abs=.02), share
