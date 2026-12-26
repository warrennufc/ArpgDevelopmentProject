"""Tests for hold_checks.py: maths helpers and an end-to-end run on a tiny synthetic rig."""
import json
import os
import struct
import sys

import numpy as np
import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import hold_checks as hc  # noqa: E402

SPEC = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "hold_spec.json")


def test_quat_matrix_round_trip():
    q = np.array([0.2, -0.4, 0.1, 0.9])
    q /= np.linalg.norm(q)
    back = hc.mat_to_quat(hc.quat_to_mat(q))
    assert np.allclose(np.abs(np.dot(q, back)), 1.0)


def test_sample_handles_quaternion_sign_flip():
    times = np.array([0.0, 1.0])
    a = np.array([0.0, 0.0, 0.0, 1.0])
    vals = np.stack([a, -a])  # same rotation, flipped sign
    q = hc.sample(times, vals, 0.5, "LINEAR", True)
    assert np.allclose(np.abs(q), a)


def test_out_by_and_widen():
    assert hc.out_by(np.array([5.0]), 0, 10)[0] == 0
    assert hc.out_by(np.array([12.0]), 0, 10)[0] == 2
    setup = {"stand": {"hands": {"left": {"height": [0.5, 0.6], "forward": [0.1, 0.2]}}},
             "walk": {"inherit": "stand", "widen_m": 0.037}}
    walk = hc.resolve(setup, "walk")
    assert walk["hands"]["left"]["forward"] == pytest.approx([0.063, 0.237])
    assert walk["hands"]["left"]["height"] == pytest.approx([0.48, 0.62])


def test_classify_by_suffix_and_prefix():
    spec = json.load(open(SPEC))
    assert hc.classify("walk_heavy_carry", spec) == ("axe2h", "walk")
    assert hc.classify("idle_shieldready", spec) == ("axe_targe", "stand")
    assert hc.classify("run_jog_100style_daggerready", spec) == ("skeans", "run")
    assert hc.classify("death", spec) == (None, None)


# --- synthetic rig: Hips at 0.99 m, straight legs, right arm hanging ------

BONES = [  # name, parent, translation (glTF: +Y up, hero faces +Z, right = -X)
    ("Hips", None, [0, 0.99, 0]),
    ("LeftUpperLeg", "Hips", [0.1, 0, 0]), ("LeftFoot", "LeftUpperLeg", [0, -0.91, 0]),
    ("LeftToes", "LeftFoot", [0, -0.07, 0.12]),
    ("RightUpperLeg", "Hips", [-0.1, 0, 0]), ("RightFoot", "RightUpperLeg", [0, -0.91, 0]),
    ("RightToes", "RightFoot", [0, -0.07, 0.12]),
    ("LeftUpperArm", "Hips", [0.18, 0.46, 0]), ("LeftLowerArm", "LeftUpperArm", [0, -0.28, 0]),
    ("LeftHand", "LeftLowerArm", [0, -0.26, 0]), ("LeftMiddleProximal", "LeftHand", [0, -0.08, 0]),
    ("RightUpperArm", "Hips", [-0.18, 0.46, 0]), ("RightLowerArm", "RightUpperArm", [0, -0.28, 0]),
    ("RightHand", "RightLowerArm", [0, -0.26, 0]), ("RightMiddleProximal", "RightHand", [0, -0.08, 0]),
]


def write_glb(path, elbow_quats):
    names = [b[0] for b in BONES]
    nodes = [{"name": n, "translation": t, "children": []} for n, _, t in BONES]
    for i, (_, parent, _) in enumerate(BONES):
        if parent:
            nodes[names.index(parent)]["children"].append(i)
    for n in nodes:
        if not n["children"]:
            del n["children"]
    times = np.linspace(0, 1, len(elbow_quats)).astype(np.float32)
    rots = np.array(elbow_quats, np.float32)
    blob = times.tobytes() + rots.tobytes()
    gltf = {
        "asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": nodes,
        "buffers": [{"byteLength": len(blob)}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": times.nbytes},
                        {"buffer": 0, "byteOffset": times.nbytes, "byteLength": rots.nbytes}],
        "accessors": [{"bufferView": 0, "componentType": 5126, "count": len(times), "type": "SCALAR",
                       "min": [0.0], "max": [1.0]},
                      {"bufferView": 1, "componentType": 5126, "count": len(rots), "type": "VEC4"}],
        "animations": [{"name": "idle_wandready", "samplers": [{"input": 0, "output": 1}],
                        "channels": [{"sampler": 0, "target": {"node": names.index("LeftLowerArm"),
                                                               "path": "rotation"}}]}],
    }
    js = json.dumps(gltf).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def test_end_to_end_elbow_and_height(tmp_path):
    s = np.sin(np.radians(45))
    bent = [-s, 0, 0, s]  # left forearm raised 90 deg forward (flex 90)
    glb = tmp_path / "rig.glb"
    write_glb(str(glb), [bent, bent])
    g = hc.Gltf(str(glb))
    hero = hc.Hero(g, hc.Clip(g, None, 30))
    assert hero.H == pytest.approx((0.99 - 0.01) / hc.HIP_FRACTION, abs=1e-3)
    assert np.allclose(hero.right, [-1, 0, 0])
    rows = hc.check_clip(g, hero, "idle_wandready", "wand_focus", "stand", json.load(open(SPEC)), 30)
    by = {r["item"]: r for r in rows}
    assert by["left elbow flex"]["value"].startswith("90-90")
    assert by["left elbow flex"]["pass"]
    assert not by["right elbow flex"]["pass"]  # hanging straight, spec wants 15-35
    assert "off-hand item centre" in by  # focus mesh missing is reported, not failed
    assert by["off-hand item centre"]["pass"]


def test_walk_widens_offhand_item_box():
    setup = {"stand": {"offhand_centre": {"right": [-0.1, 0.0]}}, "walk": {"inherit": "stand", "widen_m": 0.04}}
    assert hc.resolve(setup, "walk")["offhand_centre"]["right"] == pytest.approx([-0.14, 0.04])
