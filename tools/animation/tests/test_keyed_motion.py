"""#35 rules for the hand-keyed strikes: the blade moves on the first frame and keeps its
speed through the contact frame (no built-in hit-stop; M: hit-stop 0 ms)."""
import os
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import keyed_motion as km  # noqa: E402

STRIKES = list(km.TWOHAND) + list(km.DAGGERS)


@pytest.mark.parametrize("name", STRIKES)
def test_blade_moves_on_first_frame(name):
    pts, _ = km.blade_track(name)
    assert km.speeds(pts)[1] > 0.3


@pytest.mark.parametrize("name", STRIKES)
def test_no_hit_stop_at_contact(name):
    pts, contact = km.blade_track(name)
    v = km.speeds(pts)
    strike = v[1:contact + 3]
    peak = max(strike)
    # the frame into contact and the one after it keep at least half the strike speed
    for f in (contact, contact + 1):
        assert v[f] >= 0.5 * peak, f"{name} frame {f}: {v[f]:.2f} m/s vs peak {peak:.2f}"


@pytest.mark.parametrize("name", STRIKES)
def test_ends_in_the_guard(name):
    keys = km.TWOHAND[name][1] if name in km.TWOHAND else km.DAGGERS[name][2]
    assert keys[0][1:] == keys[-1][1:]


def test_hermite_passes_through_keys():
    times, vals = [0.0, 0.3, 1.0], [(0.0,), (1.0,), (0.0,)]
    for t, v in zip(times, vals):
        assert km.hermite(times, vals, t)[0] == pytest.approx(v[0])
