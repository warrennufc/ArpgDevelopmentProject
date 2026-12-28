"""The breath is out of the standing clip, and in the clip that is laid on top (issue #97)."""
import json
import math
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import glb_clips  # noqa: E402
import plant_feet as pf  # noqa: E402
import split_breath as sb  # noqa: E402

SHIPPED = os.path.join(HERE, "..", "..", "..", "assets", "animation", "hero_locomotion")
FULL = 15  # key of the breath with full lungs


def tracks(doc, buffer, name):
    """{(bone, path): its keys}, rotations as wxyz."""
    clip = next(a for a in doc["animations"] if a["name"] == name)
    out = {}
    for channel in clip["channels"]:
        rows = sb.floats(doc, buffer, clip["samplers"][channel["sampler"]]["output"])
        path = channel["target"]["path"]
        rows = [sb.wxyz(q) for q in rows] if path == "rotation" else rows
        out[doc["nodes"][channel["target"]["node"]]["name"], path] = rows
    return out


def test_the_standing_clip_does_not_breathe_by_itself():
    for (bone, path), rows in tracks(*glb_clips.read_glb(SHIPPED + ".glb"), sb.IDLE).items():
        if len(rows) == 241 and path == "rotation":
            size = max(sb.swing([v[x] for v in sb.one_breath(rows[:-1], 30)])[0] for x in range(3))
            assert math.degrees(size) < 0.02, bone


def test_the_breath_fills_the_chest_half_way_and_ends_where_it_began():
    breath = tracks(*glb_clips.read_glb(SHIPPED + ".glb"), sb.BREATH)
    for rows in breath.values():
        assert pf.length(pf.sub(rows[0][-3:], rows[-1][-3:])) < 1e-6
    assert breath["UpperChest", "rotation"][FULL][1] < breath["UpperChest", "rotation"][0][1]  # tips back
    assert breath["LeftShoulder", "rotation"][FULL][3] > breath["LeftShoulder", "rotation"][0][3]  # both rise
    assert breath["RightShoulder", "rotation"][FULL][3] < breath["RightShoulder", "rotation"][0][3]
    assert not [bone for bone, _ in breath if bone.endswith(sb.LEG)]


def test_the_json_names_every_bone_of_the_breath():
    breath = tracks(*glb_clips.read_glb(SHIPPED + ".glb"), sb.BREATH)
    with open(SHIPPED + ".clips.json") as fh:
        lags = json.load(fh)[sb.BREATH]["lags"]
    assert set(lags) == {bone if path == "rotation" else bone + ":position" for bone, path in breath}
    assert all(abs(lag) <= 0.25 for lag in lags.values())


def test_a_breath_put_back_is_taken_out_again():
    doc, buffer = glb_clips.read_glb(SHIPPED + ".glb")
    still, breath = tracks(doc, buffer, sb.IDLE), tracks(doc, buffer, sb.BREATH)
    clip = next(a for a in doc["animations"] if a["name"] == sb.IDLE)
    for channel in clip["channels"]:
        key = doc["nodes"][channel["target"]["node"]]["name"], channel["target"]["path"]
        if key not in breath:
            continue
        both = [pf.qmul(breath[key][i % 30], q) if key[1] == "rotation" else pf.add(breath[key][i % 30], q)
                for i, q in enumerate(still[key])]
        both = [sb.xyzw(q) for q in both] if key[1] == "rotation" else both
        sampler = clip["samplers"][channel["sampler"]]
        sampler["output"] = sb.add_floats(doc, buffer, both, "VEC4" if key[1] == "rotation" else "VEC3")
    doc["animations"] = [a for a in doc["animations"] if a["name"] != sb.BREATH]
    sb.split(doc, buffer)
    for name, want in ((sb.IDLE, still), (sb.BREATH, breath)):
        for key, rows in tracks(doc, buffer, name).items():
            for now, before in zip(rows, want[key]):
                assert max(abs(a - b) for a, b in zip(now, before)) < 2e-4, (name, key)


def test_a_clip_without_a_breath_is_refused():
    with pytest.raises(ValueError, match="split already"):
        sb.split(*glb_clips.read_glb(SHIPPED + ".glb"))
