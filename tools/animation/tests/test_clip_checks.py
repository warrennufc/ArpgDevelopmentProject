"""clip_checks.py on a tiny made-up hero, and on the shipped kits."""
import json
import os
import struct
import sys

import numpy as np
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.join(HERE, "..", "..", "..")
sys.path.insert(0, os.path.dirname(HERE))
import clip_checks as cc  # noqa: E402
import collarbones  # noqa: E402
import glb_clips  # noqa: E402
import joint_metrics as jm  # noqa: E402
import limb_checks  # noqa: E402
from check_locomotion import Clip  # noqa: E402

KITS = ("warrior", "warrior_alt", "ranger", "ranger_alt", "mage", "mage_alt")
SPEC = cc.load_spec()


def about(axis, deg):
    """A glTF quaternion (x, y, z, w)."""
    half = np.radians(deg) / 2
    return [*(np.asarray(axis, float) * np.sin(half)), np.cos(half)]


X, Y, Z = np.eye(3)
# Y up, facing +Z, left is +X. The arms hang, palms to the thighs; every bone's own axes are the world's.
BONES = {"Hips": (None, [0, 1.0, 0]), "UpperChest": ("Hips", [0, 0.35, 0])}
for _s, _x in (("Left", 1), ("Right", -1)):
    BONES.update({
        _s + "UpperLeg": ("Hips", [0.1 * _x, 0, 0]), _s + "Foot": (_s + "UpperLeg", [0, -0.9, 0]),
        _s + "Toes": (_s + "Foot", [0, -0.07, 0.12]),
        _s + "Shoulder": ("UpperChest", [0.05 * _x, 0.1, 0]), _s + "UpperArm": (_s + "Shoulder", [0.15 * _x, 0, 0]),
        _s + "LowerArm": (_s + "UpperArm", [0, -0.28, 0]), _s + "Hand": (_s + "LowerArm", [0, -0.26, 0]),
    })
    for _n, _z in zip(jm.KNUCKLES, (0.03, 0.01, -0.01, -0.03)):
        BONES[_s + _n] = (_s + "Hand", [0, -0.09, _z])


def rod(radius=0.017, length=1.0, sides=32):
    """Triangles of a rod along Z, its butt at the origin."""
    a = np.arange(sides + 1) * 2 * np.pi / sides
    ring = np.stack([radius * np.cos(a), radius * np.sin(a), 0 * a], 1)
    out = []
    for p, q in zip(ring, ring[1:]):
        out += [p, q, p + Z * length, q, q + Z * length, p + Z * length]
    return np.array(out, np.float32)


def seated(side, off=0.0, butt=0.3):
    """Where a rod's butt goes in the Hand bone, so that it lies across the palm `off` metres from the skin."""
    inward = -1 if side == "Left" else 1
    return [inward * (0.024 + 0.017 + off), -0.09 + 0.022, -butt]


def hero(path, clips, items):
    """Write a glb. clips: {name: {bone: [quaternions]}}; items: {name: (bone, place)}, each of them a rod."""
    nodes, blob, views, accessors, meshes = [], b"", [], [], []
    names = list(BONES) + list(items)

    def add(data, kind):
        nonlocal blob
        data = np.asarray(data, np.float32)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes})
        blob += data.tobytes()
        accessors.append({"bufferView": len(views) - 1, "componentType": 5126, "count": len(data), "type": kind})
        if kind == "VEC3":
            accessors[-1].update(min=data.min(0).tolist(), max=data.max(0).tolist())
        return len(accessors) - 1

    for name in names:
        parent, place = BONES.get(name) or items[name]
        node = {"name": name, "translation": [float(v) for v in place]}
        if name in items:
            node["mesh"] = len(meshes)
            meshes.append({"primitives": [{"attributes": {"POSITION": add(rod(), "VEC3")}}]})
        nodes.append(node)
        if parent:
            nodes[names.index(parent)].setdefault("children", []).append(len(nodes) - 1)
    animations = []
    for clip, tracks in clips.items():
        samplers, channels = [], []
        for bone, keys in {"Hips": [about(X, 0)] * 2, **tracks}.items():
            times = np.linspace(0, 0.5, len(keys))[:, None]
            samplers.append({"input": add(times, "SCALAR"), "output": add(keys, "VEC4")})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": names.index(bone), "path": "rotation"}})
        animations.append({"name": clip, "samplers": samplers, "channels": channels})
    doc = {"asset": {"version": "2.0"}, "nodes": nodes, "meshes": meshes, "bufferViews": views,
           "accessors": accessors, "animations": animations}
    glb_clips.write_glb(path, doc, bytearray(blob))
    return cc.Rig(str(path))


def faults(rig, clip, setup=""):
    return {(r["hand"], r["check"]) for r in cc.check_clip(rig, clip, SPEC, setup) if r["bad"]}


def values(rig, clip, check, setup=""):
    return {r["hand"]: r["value"] for r in cc.check_clip(rig, clip, SPEC, setup) if r["check"] == check}


def test_a_straight_closed_hold_passes(tmp_path):
    rig = hero(tmp_path / "a.glb", {"idle_bowready": {}}, {"OffHand_Bow": ("LeftHand", seated("Left"))})
    assert faults(rig, "idle_bowready") == set()
    assert {r["check"] for r in cc.check_clip(rig, "idle_bowready", SPEC)} == {"wrist", "grip", "angle"}


@pytest.mark.parametrize("off, bad", ((0.019, False), (0.021, True), (0.5, True)))
def test_a_palm_over_two_centimetres_off_fails(tmp_path, off, bad):
    """0.5 m is the old warrior idle of #89, whose hand hung 49 to 58 cm off the haft."""
    rig = hero(tmp_path / "a.glb", {"walk_bowready": {}}, {"OffHand_Bow": ("LeftHand", seated("Left", off))})
    assert faults(rig, "walk_bowready") == ({("Left", "grip")} if bad else set())
    assert values(rig, "walk_bowready", "grip") == {"Left": pytest.approx(off * 100, abs=0.02)}  # only the bow hand


def test_one_bad_frame_is_enough(tmp_path):
    """The bow swings out of the fist and back in the middle of the clip."""
    for deg, bad in ((2, False), (12, True)):
        loose = {"OffHand_Bow": [about(Y, 0), about(Y, 0), about(Y, deg), about(Y, 0), about(Y, 0)]}
        rig = hero(tmp_path / "a.glb", {"run_bowready": loose}, {"OffHand_Bow": ("LeftHand", seated("Left"))})
        assert (("Left", "grip") in faults(rig, "run_bowready")) == bad


def test_both_hands_count_on_the_two_handed_axe(tmp_path):
    rig = hero(tmp_path / "a.glb", {"idle_carry": {}, "twohand_cut": {}},
               {"MainHand_Sparth": ("RightHand", seated("Right"))})
    assert faults(rig, "idle_carry") == faults(rig, "twohand_cut") == {("Left", "grip")}  # it hangs 30 cm away


@pytest.mark.parametrize("deg, hold, strike", (
    (9.5, False, False), (12, True, False), (69, True, False), (72, True, True)))
def test_a_hold_keeps_its_wrist_straight_and_a_strike_may_bend_it(tmp_path, deg, hold, strike):
    for axis in (X, Z):  # deviation, flexion
        bent = {"LeftHand": [about(axis, 0), about(axis, deg)]}
        rig = hero(tmp_path / "a.glb", {"idle_bowready": bent, "bow_shot": bent},
                   {"OffHand_Bow": ("LeftHand", seated("Left"))})
        assert (("Left", "wrist") in faults(rig, "idle_bowready")) == hold
        assert (("Left", "wrist") in faults(rig, "bow_shot", "bow")) == strike


def test_a_free_hand_may_bend_in_a_hold(tmp_path):
    bent = {"RightHand": [about(X, 0), about(X, 40)]}
    rig = hero(tmp_path / "a.glb", {"idle_bowready": bent}, {"OffHand_Bow": ("LeftHand", seated("Left"))})
    assert faults(rig, "idle_bowready") == set()


@pytest.mark.parametrize("turn, bad", ((0, True), (4.5, True), (5.5, False)))
def test_a_raised_hand_needs_a_posed_collarbone(tmp_path, turn, bad):
    raised = {"RightUpperArm": [about(X, 0), about(X, -150)], "RightShoulder": [about(Z, 0), about(Z, -turn)]}
    rig = hero(tmp_path / "a.glb", {"chop": raised, "low": {"RightUpperArm": [about(X, 0), about(X, -60)]}}, {})
    assert faults(rig, "chop") == ({("Right", "collarbone")} if bad else set())
    assert values(rig, "chop", "collarbone") == {"Right": pytest.approx(turn, abs=0.01)}
    assert values(rig, "low", "collarbone") == {}


def test_the_hand_axe_is_held_where_design_says(tmp_path):
    """The middle of the made-up hand is half a centimetre ahead of its wrist, toward the head."""
    for butt, hold, strike in ((0.185, False, True), (0.07, True, False), (0.23, True, True)):
        place = seated("Right", butt=butt - 0.005)
        rig = hero(tmp_path / "a.glb", {"idle_shieldready": {}, "sword_a_targe": {}},
                   {"MainHand_BeardedAxe": ("RightHand", place), "OffHand_Targe": ("LeftLowerArm", [0.05, -0.1, 0])})
        assert (("Right", "butt") in faults(rig, "idle_shieldready")) == hold
        assert (("Right", "butt") in faults(rig, "sword_a_targe")) == strike


def test_the_staffs_second_hand_counts_only_from_the_swing_forward_to_the_release(tmp_path):
    back, ahead = about(X, 40), about(X, -40)
    cast = {"RightHand": [about(X, 0), back, ahead, ahead, ahead]}
    rig = hero(tmp_path / "mage.glb", {"idle": {}, "dodge": {}, "attack_basic": cast},
               {"MainHand_Staff": ("RightHand", seated("Right", butt=0.5))})
    assert set(values(rig, "idle", "grip")) == set(values(rig, "dodge", "grip")) == {"Right"}
    assert ("Left", "grip") in faults(rig, "attack_basic")
    clip = cc.hc.Clip(rig.g, rig.g.animation("attack_basic"), cc.FPS)
    left = next(g for g in SPEC["setups"]["staff"]["grips"] if g.get("when") == "cast")
    window = cc.cast_window(rig, clip, "attack_basic", left, SPEC["setups"]["staff"])
    contact = round(cc.contact_time("mage", "attack_basic") * cc.FPS)
    assert contact < len(clip.times) - 1 and window[-1] == contact
    assert 0 < window[0] < contact


def test_a_weapon_that_is_not_in_the_file_fails(tmp_path):
    assert ("Left", "grip") in faults(hero(tmp_path / "a.glb", {"idle_bowready": {}}, {}), "idle_bowready")


def test_known_failures_hide_nothing_worse():
    known = [dict(file="ranger", clip="walk", hand="Left", check="grip", worst=2.1, issue=89),
             dict(file="*", clip="*_wandready", hand="Left", check="wrist", worst=53.0, issue=89),
             dict(file="ranger", clip="shot", hand="Left", check="collarbone", worst=3.0, issue=195)]

    def sort(clip, check, value, bad=True, kit="ranger"):
        row = dict(clip=clip, hand="Left", check=check, value=value, bad=bad)
        return [len(x) for x in cc.sort_out([row], known, kit)]

    assert sort("walk", "grip", 2.1) == [0, 1, 0]
    assert sort("walk", "grip", 2.2) == [1, 0, 0]
    assert sort("run", "grip", 2.1) == sort("walk", "wrist", 2.1) == sort("walk", "grip", 2.1, kit="mage") == [1, 0, 0]
    assert sort("walk", "grip", 1.9, bad=False) == [0, 0, 1]  # mended: the entry has to go
    assert sort("idle_wandready", "wrist", 53.0) == [0, 1, 0]
    assert sort("idle_wandready", "wrist", 0.0, bad=False) == [0, 0, 0]
    assert sort("shot", "collarbone", 3.0) == [0, 1, 0]
    assert sort("shot", "collarbone", 2.9) == [1, 0, 0]  # a collarbone is worse when it turns less


def test_every_known_failure_names_its_issue_and_is_past_a_limit():
    seen = set()
    for k in cc.load_known():
        limb = k["check"] in limb_checks.CHECKS
        assert k["issue"] and k["why"] and (limb or k["file"] in KITS or "*" in k["clip"])
        key = (k["file"], k["clip"], k["hand"], k["check"])
        assert key not in seen
        seen.add(key)
        if limb:  # test_limb_checks.py holds these to the clips
            assert k["worst"] > limb_checks.limit_of(k["check"], k["clip"])
            continue
        limit = {"grip": cc.GRIP_LIMIT, "wrist": cc.HOLD_WRIST_LIMIT, "collarbone": cc.COLLARBONE_MIN, "butt": 0.0}
        assert cc.over(k["check"], k["worst"], limit[k["check"]])


def test_regrip_and_straight_wrists_still_work_on_the_same_hands():
    assert cc.source_fists() == {
        "_carry": [("Right", "MainHand_Sparth"), ("Left", "MainHand_Sparth")],
        "_shieldready": [("Right", "MainHand_BeardedAxe")],
        "_bowready": [("Left", "OffHand_Bow")],
        "_daggerready": [("Right", "MainHand_Skean"), ("Left", "OffHand_Skean")],
        "_wandready": [("Right", "MainHand_Wand")],
        "_staffready": [("Right", "MainHand_Staff")],
        "_staff": [("Right", "MainHand_Staff")],
    }


def test_collarbones_py_reads_the_same_turn():
    """That file works without numpy, on tuples with Z up; the angle has to be this one all the same."""
    path = os.path.join(REPO, "assets", "animation", "hero_hits.glb")
    rig = cc.Rig(path)
    doc, buffer = glb_clips.read_glb(path)
    for name in ("stagger_front", "death_left"):
        clip = cc.hc.Clip(rig.g, rig.g.animation(name), cc.FPS)
        for side in cc.SIDES:
            rest = (rig.turn(rig.rest, "UpperChest")[0].T @ rig.turn(rig.rest, side + "Shoulder")[0])
            mine = [jm.turn_from_rest(rest, c.T @ s)
                    for c, s in zip(rig.turn(clip, "UpperChest"), rig.turn(clip, side + "Shoulder"))]
            assert mine == pytest.approx(collarbones.turns(Clip(doc, buffer, name), side), abs=0.01)


def downloaded(kit):
    with open(os.path.join(REPO, "assets", "characters", kit + ".glb"), "rb") as fh:
        return fh.read(4) == struct.pack("<4s", b"glTF")


@pytest.mark.parametrize("kit", KITS)
def test_the_shipped_kits_have_no_new_fault(kit, tmp_path, capsys):
    if not downloaded(kit):
        pytest.skip("the kit is a Git LFS pointer here; tests/unit/test_weapon_grips.gd measures its holds in Godot")
    out = tmp_path / "rows.json"
    status = cc.main([os.path.join(REPO, "assets", "characters", kit + ".glb"), "--json", str(out)])
    assert status == 0, capsys.readouterr().out
    rows = json.loads(out.read_text())
    assert {r["clip"] for r in rows if r["check"] == "grip"} >= {"idle", "walk", "run", "attack_basic", "dodge"}
