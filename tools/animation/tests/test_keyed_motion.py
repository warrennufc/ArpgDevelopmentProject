"""Checks on the hand-keyed strikes (keyed_motion.py), from QA's #35 review and spec 0004
section 5a: no built-in hit-stop, contact on the real point of contact, hits inside the
body band, real reach, hands a real body can reach, nothing through the chest."""
import math
import os
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import keyed_motion as km  # noqa: E402

STRIKES = list(km.TWOHAND) + list(km.DAGGERS)
SPARTH = list(km.TWOHAND)
HITS = [n for n in km.TWOHAND if km.TWOHAND[n]["kind"] in ("sweep", "chop")]
AXE_RANGE = 2.5  # M approved 2026-12-20 (spec 0002 change on PR 49)


@pytest.mark.parametrize("name", STRIKES)
def test_blade_moves_on_first_frame(name):
    pts, _ = km.blade_track(name)
    assert km.speeds(pts)[1] > 0.3


@pytest.mark.parametrize("name", STRIKES)
def test_no_hit_stop_at_contact(name):
    pts, contact = km.blade_track(name)
    v = km.speeds(pts)
    peak = max(v[1:contact + 3])
    # a chop meets the floor right after its contact height, so only its contact frame counts
    chop = name in km.TWOHAND and km.TWOHAND[name]["kind"] == "chop"
    for f in (contact,) if chop else (contact, contact + 1):
        assert v[f] >= 0.5 * peak, f"{name} frame {f}: {v[f]:.2f} m/s vs peak {peak:.2f}"


@pytest.mark.parametrize("name", SPARTH)
def test_strike_ends_in_the_guard(name):
    first, last = km.TWOHAND[name]["keys"][0][1], km.TWOHAND[name]["keys"][-1][1]
    for k in ("s", "e", "yaw"):
        assert first[k] == last[k]
    assert last.get("lean", 0) == 0 and last.get("step", 0) == 0


@pytest.mark.parametrize("name", list(km.DAGGERS))
def test_dagger_strike_ends_in_the_guard(name):
    keys = km.DAGGERS[name]["keys"]
    assert keys[0][1:3] == keys[-1][1:3]


def _crossing(name, fps):
    tr = km.twohand_world(name, fps)
    for a, b in zip(tr, tr[1:]):
        if a["t"] > 0.1 and a["tip"][0] > 0 and b["tip"][0] > 0 and (a["tip"][1] > 0) != (b["tip"][1] > 0):
            return b["t"]
    return None


@pytest.mark.parametrize("name", [n for n in SPARTH if km.TWOHAND[n]["kind"] == "sweep"])
def test_sweep_contact_is_the_aim_crossing(name):
    assert abs(km.contact_time(name) - _crossing(name, 240)) <= 1 / 120 + 1e-9


def test_chop_contact_is_the_head_at_floor_height():
    tr = km.twohand_world("twohand_chop")
    c = km.contact_time("twohand_chop")
    at = min(tr, key=lambda x: abs(x["t"] - c))
    assert at["tip"][2] <= km.CHOP_HEIGHT + 0.01
    assert min(x["tip"][2] for x in tr) >= 0.0, "the head goes through the floor"


@pytest.mark.parametrize("name", [n for n in SPARTH if km.TWOHAND[n]["kind"] == "sweep"])
def test_sweep_stays_in_the_body_band(name):
    tr = km.twohand_world(name, 240)
    c = km.contact_time(name)
    i = min(range(len(tr)), key=lambda k: abs(tr[k]["t"] - c))
    a = b = i
    while a > 0 and tr[a - 1]["tip"][0] > 0 and abs(km.angle_of(tr[a - 1]["tip"])) <= 75:
        a -= 1
    while b < len(tr) - 1 and tr[b + 1]["tip"][0] > 0 and abs(km.angle_of(tr[b + 1]["tip"])) <= 75:
        b += 1
    arc = tr[a:b + 1]
    assert abs(km.angle_of(arc[0]["tip"])) > 70 and abs(km.angle_of(arc[-1]["tip"])) > 70, "covers the 150 deg arc"
    for x in arc:
        assert 0.25 <= x["tip"][2] <= 2.05, f"{name} t={x['t']:.3f} tip {x['tip'][2]:.2f} m high"


@pytest.mark.parametrize("name", HITS)
def test_reach_at_contact(name):
    tr = km.twohand_world(name)
    c = km.contact_time(name)
    at = min(tr, key=lambda x: abs(x["t"] - c))
    assert math.hypot(at["tip"][0], at["tip"][1]) >= AXE_RANGE - 0.3


@pytest.mark.parametrize("name", HITS)
def test_retime_rates(name):
    c = km.contact_time(name)
    total = km.TWOHAND[name]["keys"][-1][0]
    windup, recovery = km.AXE_TIMING
    assert 0.75 <= c / windup <= 1.5
    assert 0.75 <= (total - c) / recovery <= 1.5


@pytest.mark.parametrize("name", SPARTH)
def test_hands_within_arm_reach(name):
    for x in km.twohand_world(name):
        assert x["arm_l"] <= km.ARM + 0.06 and x["arm_r"] <= km.ARM + 0.06, f"{name} t={x['t']:.2f}"


def _in_torso(v):
    f, r, u = v
    return abs(f) < 0.13 and abs(r) < 0.19 and -0.55 < u < 0.25


@pytest.mark.parametrize("name", SPARTH + ["guard"])
def test_haft_and_hands_clear_the_chest(name):
    if name == "guard":
        g = km.GUARD
        frames = [dict(lower=g["p"], upper=km.add(g["p"], km.mul(km.norm(g["s"]), km.SPACING)),
                       butt=km.add(g["p"], km.mul(km.norm(g["s"]), km.SPACING - km.UPPER_TO_END)), t=0)]
    else:
        frames = km.twohand_world(name)
    for x in frames:
        for k in ("lower", "upper", "butt"):
            assert not _in_torso(x[k]), f"{name} t={x['t']:.2f}: {k} inside the chest"


def test_hermite_passes_through_keys():
    times, vals = [0.0, 0.3, 1.0], [(0.0,), (1.0,), (0.0,)]
    for t, v in zip(times, vals):
        assert km.hermite(times, vals, t)[0] == pytest.approx(v[0])


DAGGER_REACH = {"skean_jab": 1.0, "skean_thrust": 1.0, "skean_slash": 0.8}  # tip from the start root, m


@pytest.mark.parametrize("name", list(km.DAGGERS))
def test_dagger_reach_and_aim_at_contact(name):
    tr = km.dagger_world(name)
    c = km.dagger_contact(name)
    at = min(tr, key=lambda x: abs(x["t"] - c))
    assert math.hypot(at["tip"][0], at["tip"][1]) >= DAGGER_REACH[name]
    assert 0.3 <= at["tip"][2] <= 2.0
    if km.DAGGERS[name]["kind"] == "thrust":
        assert abs(math.degrees(math.atan2(at["dir"][1], at["dir"][0]))) <= 15, "thrust points at the target"


@pytest.mark.parametrize("name", list(km.DAGGERS))
def test_dagger_hands_within_arm_reach(name):
    for x in km.dagger_world(name):
        assert x["arm_l"] <= km.ARM + 0.06 and x["arm_r"] <= km.ARM + 0.06, f"{name} t={x['t']:.2f}"


@pytest.mark.parametrize("name", list(km.DAGGERS))
def test_dagger_strike_steps_back_to_the_guard(name):
    last = km.DAGGERS[name]["keys"][-1]
    assert last[3] == 0 and last[4] == 0 and last[5] == 0
