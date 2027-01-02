"""Tests for pack_fight.py: the model, the recipes and the warnings of spec 0015.

    python3 -m pytest -q tools/design/test_pack_fight.py
"""
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pack_fight as pf

LIMITS = pf.T["targets"]


def test_the_model_gives_doc_04_s_tables():
    """Same setting, other random numbers: two runs of 1,000 fights differ by 2 points (one sigma) near 50%."""
    off = [abs(doc - here) for *_, doc, here in pf.validate(trials=400)]
    assert len(off) == 96
    assert sum(off) / len(off) < 2
    assert max(off) < 11


def test_the_hero_is_doc_04_s():
    hero = pf.build_hero("warrior", 23)
    assert round(hero["life"]) == 303
    average = (hero["low"] + hero["high"]) / 2 * (1 + hero["crit"] * (hero["crit_damage"] - 1))
    assert round(average / hero["time"]) == 171
    assert round(pf.mob_life(60, "chaser")) == 2485 and round(pf.mob_hit(60, "bruiser")) == 298


def test_same_seed_same_fight():
    for _ in range(2):
        pf._trial.cache_clear()
        results = [pf.trial("mage", "3", "moves", pf.RECIPES["Shooters"]["3"], None, 20) for _ in range(2)]
        assert results[0] == results[1]


def test_room_round_the_hero():
    """Spec 0007 rule 5: eight chasers fit and a ninth waits."""
    for count, waits in ((8, 0), (9, 1)):
        mobs = pf.make_pack({"chaser": count}, 1, random.Random(1))
        pf.place(mobs, random.Random(1))
        assert sum(m["waits"] for m in mobs) == waits
    mobs = pf.make_pack({"swarmer": 6, "chaser": 5, "bruiser": 2}, 1, random.Random(1))
    pf.place(mobs, random.Random(1))
    assert all(m["role"] == "swarmer" for m in mobs if m["waits"])
    mobs = pf.make_pack({"swarmer": 6, "chaser": 3, "bruiser": 1}, 1, random.Random(1))  # spec 0015, criterion 4
    pf.place(mobs, random.Random(1))
    assert [m["role"] for m in mobs if m["waits"]] == ["swarmer"] * 3


def test_what_an_attack_reaches():
    mobs = pf.make_pack({"chaser": 8}, 1, random.Random(1))
    pf.place(mobs, random.Random(1))
    aim = mobs[0]
    for mob in mobs:  # one in front, the others 40 degrees apart: two on each side stand in the 150 degree arc
        mob["turn"] = abs((mob["angle"] - aim["angle"] + 180) % 360 - 180)
    hit = [m for m, _ in pf.reached("warrior", False, mobs, aim)]
    assert hit and all(m["turn"] < 75 + 15 for m in hit)
    assert len(pf.reached("ranger", False, mobs, aim)) == 1
    shares = [share for m, share in pf.reached("mage", False, mobs, aim) if m is not aim]
    assert shares and set(shares) == {pf.BASIC["mage"]["burst_damage_fraction"]}


def test_swarmers_for_chasers():
    """2.5 swarmers are one chaser, in life and in XP alike."""
    for what in ("life", "xp"):
        assert abs(pf.worth({"swarmer": 5}, what) - pf.worth({"chaser": 2}, what)) < 1e-9


def test_recipes_keep_the_budget():
    for act in pf.ACTS:
        today = pf.swapped(act)
        average = sum(pf.worth(p["roles"]) for p in today) / len(today)
        for kind in pf.ordinary(act):
            roles = pf.RECIPES[kind][act]
            assert abs(pf.worth(roles) / average - 1) < 0.08, (act, kind)
            assert roles.get("bruiser", 0) <= 2 and pf.bodies(roles) <= 12
        new = pf.mix(act)
        xp = sum(n * pf.worth(pf.RECIPES[k][act], "xp") for k, n in new.items())
        assert abs(xp / sum(pf.worth(p["roles"], "xp") for p in today) - 1) < 1e-9
        life = sum(n * pf.worth(pf.RECIPES[k][act]) for k, n in new.items())
        assert abs(life / sum(pf.worth(p["roles"]) for p in today) - 1) < 0.03


def test_the_hard_pack_stays_as_decided():
    for act, pack in pf.T["hard_pack"]["acts"].items():
        roles = pf.RECIPES["Hard"][act]
        assert (pf.bodies(roles), roles["hard bruiser"]) == (pack["attackers"], pack["bruisers"])


def test_hard_packs_hold_the_limits():
    """Doc 04's own yardstick, every swing hits all: standing loses, moving wins when each attack hits three. The axe
    has spec 0014's timing. Two points of luck."""
    for act in pf.ACTS:
        for cls in pf.CLASSES:
            roles = pf.RECIPES["Hard"][act]
            stands = pf.trial(cls, act, "stands", roles, pf.ALL, 400)["won"] * 100
            assert stands <= LIMITS["hard_pack_standing_win_pct_max"] + 2, (act, cls)
            moves = pf.trial(cls, act, "moves", roles, 3, 400)["won"] * 100
            assert moves >= LIMITS["hard_pack_moving_win_pct_min_by_mobs_hit"]["3"] - 2, (act, cls)
            clumsy = pf.trial(cls, act, "clumsy", roles, 3, 400)["won"] * 100
            assert clumsy >= LIMITS["hard_pack_clumsy_win_pct_min"] - 2, (act, cls)


def test_the_hard_pack_needs_its_lever():
    """Without the 10% more bruiser life the act 2 Warrior wins standing far too often. Fails once it is not needed."""
    before = next(n for n in pf.levers() if n.endswith("before**"))
    assert pf.lever_job((before, "2", "stands", pf.ALL, 1000))[1] > 14


def test_every_warning_leaves_time_to_walk_out():
    """An average player: reaction, then the walk out of the circle."""
    chaser = pf.walk_out(pf.CHASER["strike_ahead"] + pf.CHASER["strike_radius"] - 1.5)
    assert abs(chaser - 0.28) < 0.02  # measured in the game, spec 0007
    away = pf.walk_out(0.9 + 0.6 - pf.BODY["swarmer"][1])
    sideways = pf.walk_out((0.6 ** 2 - (pf.BODY["swarmer"][1] - 0.9) ** 2) ** 0.5)
    assert away < sideways < pf.TELL["swarmer"][0] - pf.REACTION["average"]
    assert pf.REACTION["average"] + chaser < pf.HEAVY_GAP


def test_blows_are_reserved_when_the_warning_starts():
    """Different warnings, one queue: no two light blows within the gap, and a shooter who started first keeps its
    moment although a chaser's shorter warning starts later."""
    def mob(role, start):
        return {"role": role, "start": start, "blow": None, "next": start, "heavy": role == "bruiser", "waits": False}
    shooter, chaser, swarmer = mob("ranged", 0.0), mob("chaser", 0.3), mob("swarmer", 0.3)
    last = {False: -9.0, True: -9.0}
    assert pf.take_turns([swarmer, chaser, shooter], last, 1.0, pf.HEAVY_GAP) is shooter
    assert abs(shooter["blow"] - 0.9) < 1e-6
    assert abs(chaser["blow"] - 1.05) < 1e-6 and abs(swarmer["blow"] - 1.2) < 1e-6


def test_two_slams_never_come_together():
    roles = pf.RECIPES["Hard"]["2"]
    assert pf.warnings(roles, 0.0, 20)["close_slams"] > 0.15
    assert pf.warnings(roles, pf.HEAVY_GAP, 20)["close_slams"] == 0


def test_every_creature_has_a_role():
    packs = pf.packs_today()
    assert {p["act"] for p in packs} == set(pf.ACTS)
    assert all(pf.worth(p["roles"]) > 0 for p in packs)
