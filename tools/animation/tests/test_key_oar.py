"""The chaser's oar: the maths of the hold, and the shipped strike and loops measured against spec 0007."""
import json
import math
import os
import sys

import numpy as np
import pytest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, TOOLS)
import check_locomotion as cl  # noqa: E402
import check_strike  # noqa: E402
import glb_clips  # noqa: E402
import key_oar  # noqa: E402
import make_oar  # noqa: E402
import oar_hold as oh  # noqa: E402

REPO = os.path.dirname(os.path.dirname(TOOLS))
LOOPS = os.path.join(REPO, "assets/animation/sluagh_locomotion.glb")
STRIKE = os.path.join(REPO, "assets/animation/sluagh_attacks.glb")
OAR = os.path.join(REPO, "assets/models/mobs/oar.glb")
BODY = os.path.join(REPO, "assets/characters/sluagh.glb")


@pytest.fixture(scope="module")
def rest():
    """Rest places of the body's joints, Z up and facing -Y."""
    doc, buffer = glb_clips.read_glb(LOOPS)
    clip = cl.Clip(doc, buffer, "sluagh_idle")
    return {name: clip.world(name, None)[1] for name in clip.nodes}


@pytest.fixture(scope="module")
def measured():
    return check_strike.measure(STRIKE)[0]


def test_a_curve_goes_through_its_keys_and_never_past_them():
    keys = [(0.0, 0.0), (0.2, 1.0), (0.5, 1.0), (0.6, -2.0, "hit"), (1.0, 0.0)]
    for key in keys:
        assert key_oar.curve(keys, np.array([key[0]]))[0] == pytest.approx(key[1])
    values = key_oar.curve(keys, np.linspace(0, 1, 500))
    assert values.max() <= 1.0 + 1e-9 and values.min() >= -2.0 - 1e-9


def test_a_hit_arrives_at_full_speed_and_stops():
    soft = [(0.0, 1.0), (0.6, -1.0), (1.0, -1.0)]
    hard = [(0.0, 1.0), (0.6, -1.0, "hit"), (1.0, -1.0)]
    last = np.array([0.59, 0.6])
    speed = {name: abs(np.diff(key_oar.curve(keys, last))[0]) for name, keys in (("soft", soft), ("hard", hard))}
    assert speed["hard"] > 10 * speed["soft"]
    assert np.ptp(key_oar.curve(hard, np.linspace(0.6, 1.0, 20))) < 1e-9


def test_both_fists_stay_on_a_shaft_that_moves(rest):
    n = 12
    sway = np.sin(np.arange(n) * 2 * math.pi / n)[:, None]
    chest = np.tile([1.0, 0.0, 0.0, 0.0], (n, 1))
    chest_at = np.tile(rest["UpperChest"], (n, 1))
    hold = oh.fru(0.35, 0.15, 1.05) + sway * 0.05
    shaft = oh.unit(oh.fru(-0.5, 0.8, -0.2) + sway * 0.1)
    grips = {side: oh.Grip(rest, side, 15) for side in oh.SIDES}
    turns, report = oh.hold_both(chest, chest_at, hold, shaft, rest, grips, 0.3, loop=True)
    for side in oh.SIDES:
        assert report[side]["gap"].max() < 1e-6, side
        assert report[side]["short"].max() < 1e-6, side
        # the bones are as long as they were: walk down the arm from the turns alone
        at = chest_at + oh.qrot(chest, np.subtract(rest[side + "Shoulder"], rest["UpperChest"]))
        for bone, child in (("Shoulder", "UpperArm"), ("UpperArm", "LowerArm"), ("LowerArm", "Hand")):
            at = at + oh.qrot(turns[side + bone], np.subtract(rest[side + child], rest[side + bone]))
        fist = at + oh.qrot(turns[side + "Hand"], grips[side].offset)
        goal = hold if side == "Right" else hold - shaft * 0.3
        assert np.abs(fist - goal).max() < 1e-6, side


def test_an_arm_that_leads_turns_no_joint_further_than_its_ends(rest):
    n, side = 21, "Right"
    still = np.tile([1.0, 0.0, 0.0, 0.0], (n, 1))
    far = [oh.about(axis, np.radians(angle)) for axis, angle in zip(np.eye(3), (80, 50, 40))]
    arm, turn = {}, still
    for bone, q in zip(("UpperArm", "LowerArm", "Hand"), far):
        turn = oh.qmul(turn, np.tile(q, (n, 1)))
        arm[side + bone] = turn
    home = [np.array([1.0, 0.0, 0.0, 0.0])] * 3
    led, _ = oh.led(still, np.tile(rest["RightUpperArm"], (n, 1)), arm, {}, rest, side, [(0, n - 1)], home)
    joints = key_oar.arm_joints({**led, "RightShoulder": still}, side)
    for joint, angle in zip(joints, (80, 50, 40)):
        away = np.degrees(2 * np.arccos(np.clip(np.abs(joint[:, 0]), 0, 1)))
        assert away.max() < 1e-3, f"both ends are the carry, and {angle} degrees lie between"
    led, _ = oh.led(still, np.tile(rest["RightUpperArm"], (n, 1)), arm, {}, rest, side, [(0, n // 2)], home)
    for joint, angle in zip(key_oar.arm_joints({**led, "RightShoulder": still}, side), (80, 50, 40)):
        away = np.degrees(2 * np.arccos(np.clip(np.abs(joint[:n // 2 + 1, 0]), 0, 1)))
        assert away[0] < 1e-3 and away[-1] == pytest.approx(angle, abs=1e-3)
        assert np.all(np.diff(away) > -1e-6), "the short way, never back"


def test_a_planted_foot_stays_when_its_heel_lifts(rest):
    place = np.tile([-0.1, 0.2, 0.0], (5, 1))
    ankle, turns = key_oar.foot(rest, "Right", place, 30.0, np.linspace(0, 30, 5))
    ball = ankle + oh.qrot(turns["RightFoot"], np.subtract(rest["RightToes"], rest["RightFoot"]))
    assert np.abs(ball - ball[0]).max() < 1e-9
    assert np.all(np.diff(ankle[:, 2]) > 0)


def test_the_oar_hangs_in_the_hand_the_same_way_in_every_clip(rest):
    grip = key_oar.grip_of_bone(rest, key_oar.read_grip(), BODY)
    seen = []
    for path in (LOOPS, STRIKE):
        with open(os.path.splitext(path)[0] + ".clips.json") as fh:
            seen += [entry["weapon_grip"] for entry in json.load(fh).values()]
    assert len(seen) == 6
    for other in seen:
        assert other["bone"] == "RightHand"
        assert other["position"] == pytest.approx(grip["position"], abs=1e-4)
        assert other["quaternion"] == pytest.approx(grip["quaternion"], abs=1e-4)


def test_the_strike_keeps_the_numbers_of_spec_0007(measured):
    wrong = [f"{what}: {value:.3f} {unit}, needs {need}" for what, value, unit, need, fine in measured if not fine]
    assert not wrong, "\n".join(wrong)


def test_the_strike_starts_and_ends_in_the_idle():
    idle = cl.Clip(*glb_clips.read_glb(LOOPS), "sluagh_idle")
    strike = cl.Clip(*glb_clips.read_glb(STRIKE), check_strike.CLIP)
    for bone in ("Hips", "Head", "LeftHand", "RightHand", "LeftToes", "RightToes"):
        for frame in (0, strike.frames - 1):
            off = math.dist(strike.world(bone, frame)[1], idle.world(bone, 0)[1])
            assert off < 0.002, f"{bone} is {off * 100:.1f} cm off on frame {frame}"


def test_every_loop_carries_the_oar_and_keeps_its_legs_apart():
    rows = check_strike.carried(LOOPS)
    assert set(rows) == {"sluagh_idle", "sluagh_walk", "sluagh_chase", "sluagh_step_left", "sluagh_step_right"}
    for name, row in rows.items():
        assert row["ok"], f"{name}: {row}"


def test_the_idle_stands_on_the_floor():
    clip = cl.Clip(*glb_clips.read_glb(LOOPS), "sluagh_idle")
    for side in oh.SIDES:
        for track in clip.soles(side):
            assert max(abs(p[2]) for p in track) < 0.002
            assert max(math.dist(p, track[0]) for p in track) < 0.002
    head = [clip.world("Head", f)[1][2] for f in range(clip.frames)]
    assert 0.02 < max(head) - min(head) < 0.12, "it breathes"


def test_the_oar_is_small_and_what_the_tool_builds():
    doc, buffer = glb_clips.read_glb(OAR)
    made, data = make_oar.document()
    count = doc["accessors"][0]["count"]
    assert count // 3 < 1500
    assert doc["accessors"][0]["max"][1] - doc["accessors"][0]["min"][1] == pytest.approx(make_oar.LENGTH, abs=0.001)
    assert doc["accessors"] == made["accessors"]
    assert bytes(buffer[:len(data)]) == bytes(data)


def test_both_fists_stay_closed_round_the_shaft_in_every_clip():
    for path in (LOOPS, STRIKE):
        with open(os.path.splitext(path)[0] + ".clips.json") as fh:
            meta = json.load(fh)
        for name, entry in meta.items():
            clip = cl.Clip(*glb_clips.read_glb(path), name)
            for side, (finger, off) in check_strike.fingers(clip, entry["weapon_grip"]).items():
                assert off <= 0, f"{name}: {finger} stands {off * 100:.1f} cm too far off the shaft"
