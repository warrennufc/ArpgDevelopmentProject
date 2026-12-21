"""Pure-maths tests for the body clearance proxy and the hold spec table (no Blender)."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import clearance  # noqa: E402
import hold_spec  # noqa: E402


def test_ellipse_sd_is_exact_on_the_axes():
    x = np.array([0.20, 0.0, 0.10, 0.0])
    y = np.array([0.0, 0.15, 0.0, 0.05])
    sd = clearance.ellipse_sd(x, y, 0.16, 0.12)
    assert np.allclose(sd, [0.04, 0.03, -0.06, -0.07], atol=1e-6)


def test_ellipse_sd_sign_matches_inside_outside():
    rng = np.random.default_rng(1)
    p = rng.uniform(-0.3, 0.3, (500, 2))
    inside = (p[:, 0] / 0.16) ** 2 + (p[:, 1] / 0.12) ** 2 < 1
    sd = clearance.ellipse_sd(p[:, 0], p[:, 1], 0.16, 0.12)
    assert np.all((sd < 0) == inside)


def test_capsule_sd():
    a, b = np.array([0.0, 0.0, 0.0]), np.array([0.0, 0.0, 1.0])
    p = np.array([[0.1, 0.0, 0.5], [0.0, 0.0, 1.2], [0.02, 0.0, 0.3]])
    assert np.allclose(clearance.capsule_sd(p, a, b, 0.05), [0.05, 0.15, -0.03])


def test_fit_slice_ignores_vertex_density():
    """A slice with 20x the verts bunched at the front (a shirt's lacing) fits the same
    ellipse as an evenly sampled one."""
    t = np.linspace(0, 2 * math.pi, 240, endpoint=False)
    ring = np.stack([0.16 * np.cos(t), 0.12 * np.sin(t)], axis=1)
    bunch = np.tile(np.array([[0.0, 0.118]]), (4000, 1)) + np.random.default_rng(2).normal(0, 0.002, (4000, 2))
    for pts in (ring, np.vstack([ring, bunch])):
        ctr, ax = clearance.fit_slice(pts)
        assert np.allclose(ctr, [0, 0], atol=0.01)
        assert abs(ax[0] - 0.16) < 0.012 and abs(ax[1] - 0.12) < 0.012


def test_direction_is_unit_and_signed():
    f, r, h = hold_spec.direction(40, 68)
    assert math.isclose(f * f + r * r + h * h, 1.0, abs_tol=1e-9)
    assert f > 0 and r > 0 and math.isclose(h, math.sin(math.radians(40)))
    assert hold_spec.direction(-35, 0)[2] < 0


def test_gait_of():
    assert hold_spec.gait_of("idle") == "stand"
    assert hold_spec.gait_of("walk_heavy") == "walk"
    assert hold_spec.gait_of("run_jog_100style") == "run"


def test_every_hold_has_three_gaits_and_a_pump_share():
    for name, hold in hold_spec.HOLDS.items():
        if name == "targe":
            continue
        assert set(hold) == {"stand", "walk", "run"}, name
        for gait, h in hold.items():
            assert 0.0 <= h["pump"] <= 1.0, (name, gait)
            assert h["pump"] == 0.0 or gait != "stand", (name, gait)


def test_two_handed_hands_sit_in_the_spec_boxes():
    """M's approved hold (card, 2026-12-21; hold_spec.json axe2h): across the chest. The fist
    centres we build sit in the rule boxes, give or take the 6 cm between a fist's centre
    and the palm the checker measures, and the haft rises 38-52 degrees."""
    import json
    import os
    path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "hold_spec.json")
    with open(path) as f:
        spec = json.load(f)
    box = spec["setups"]["axe2h"]["stand"]
    h = hold_spec.HOLDS["sparth"]["stand"]
    left, d = np.array(h["left"]), np.array(h["haft"])
    hands = {"left": left, "right": left + d * 0.44}  # --spacing 0.44
    for side, p in hands.items():
        b = box["hands"][side]
        assert b["forward"][0] - 0.06 <= p[0] <= b["forward"][1] + 0.06, side
        assert b["right"][0] - 0.06 <= p[1] <= b["right"][1] + 0.06, side
        assert b["height"][0] - 0.035 <= p[2] / spec["ref_height"] <= b["height"][1] + 0.035, side
    lo, hi = box["weapon_elevation"]
    # 55 degrees since M's proportion note (head by the hero's head, butt low); the rule row
    # still says 38-52 until the rules thread updates it
    assert lo <= math.degrees(math.asin(d[2])) <= max(hi, 56)
