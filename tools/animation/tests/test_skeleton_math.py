"""The numpy helpers for whole tracks give what dodge_math gives for one quaternion at a time."""
import os
import sys

import numpy as np
import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import dodge_math as dm  # noqa: E402
import skeleton_math as sm  # noqa: E402

RNG = np.random.default_rng(57)
A, B = (sm.unit(RNG.normal(size=(40, 4))) for _ in range(2))
U, V = (sm.unit(RNG.normal(size=(40, 3))) for _ in range(2))


def each(function, *tracks):
    return np.array([function(*(tuple(row) for row in rows)) for rows in zip(*tracks)])


def same_turn(a, b):
    """q and -q are the same turn."""
    return np.abs((a * b).sum(-1)) == pytest.approx(1.0, abs=1e-9)


def test_products_and_inverses_agree():
    assert sm.mul(A, B) == pytest.approx(each(dm.qmul, A, B))
    assert sm.inverse(A) == pytest.approx(each(dm.qinv, A))


def test_turned_vectors_agree():
    assert sm.rotate(A, V) == pytest.approx(each(dm.rotate, A, V))


def test_shortest_turn_agrees():
    turns = sm.shortest(U, V)
    assert same_turn(turns, each(dm.from_to, U, V))
    assert sm.rotate(turns, U) == pytest.approx(V)


def test_halfway_between_two_turns_agrees():
    # mix goes straight, slerp round the arc: they meet at both ends and in the middle.
    for share in (0.0, 0.5, 1.0):
        assert same_turn(sm.mix(A, B, share), each(lambda a, b: dm.slerp(a, b, share), A, B))


def test_sample_keeps_to_its_keys_and_goes_straight_between_them():
    track = (np.array([0.0, 1.0, 3.0]), np.array([[0.0, 0, 0], [2, 0, 0], [2, 4, 0]]))
    for seconds, value in ((-1, (0, 0, 0)), (0.5, (1, 0, 0)), (1, (2, 0, 0)), (2, (2, 2, 0)), (9, (2, 4, 0))):
        assert sm.sample(track, seconds) == pytest.approx(value)
