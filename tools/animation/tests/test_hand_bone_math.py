import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import hand_bone_math as hm  # noqa: E402


def test_palm_share_leaves_wrist_and_thumb_side_alone():
    assert hm.palm_share(1.0, 0.0) == 0.0  # wrist ring
    assert hm.palm_share(0.0, 1.0) == 0.0  # ring-finger knuckle and everything thumb side
    assert hm.palm_share(-0.5, 1.0) == 0.0


def test_palm_share_is_full_at_the_little_knuckle_and_monotonic():
    assert hm.palm_share(1.0, 1.0) == 1.0
    across = hm.palm_share(np.linspace(0, 1, 11), 1.0)
    along = hm.palm_share(1.0, np.linspace(0, 1, 11))
    assert np.all(np.diff(across) >= 0) and np.all(np.diff(along) >= 0)


def test_cup_angle_range():
    assert hm.cup_angle(0.0) == 0.0
    assert hm.cup_angle(200.0) == hm.CUP_MAX_DEG
    assert 0.0 < hm.cup_angle(30.0) < hm.CUP_MAX_DEG


def test_cap_influences_keeps_four_largest_and_total():
    w = np.array([[0.4, 0.3, 0.15, 0.1, 0.05], [0.5, 0.5, 0.0, 0.0, 0.0]])
    out = hm.cap_influences(w)
    assert (out > 0).sum(axis=1).max() <= 4
    assert out[0, 4] == 0.0
    assert np.allclose(out.sum(axis=1), w.sum(axis=1))
    assert np.allclose(out[1], w[1])
