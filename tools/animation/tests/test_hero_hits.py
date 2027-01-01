"""Rebuilds the hit reactions of both heroes from the stored captures and measures them (no Blender).

    python -m pytest tools/animation/tests

data/*_hits_capture.json.gz hold what hit_reactions.py read out of the CC0 and CC BY sources
(--save-capture writes it).
"""
import copy
import gzip
import json
import math
import os
import sys

import pytest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "..")
sys.path.insert(0, os.path.join(HERE, ".."))
import check_locomotion  # noqa: E402
import dodge_math as dm  # noqa: E402
import glb_clips  # noqa: E402
import hit_motion as hm  # noqa: E402
import hit_recipes as recipes  # noqa: E402

FLINCHES = [f"flinch_{s}_{v}" for s in recipes.FROM for v in "ab"]
STAGGERS = [f"stagger_{s}" for s in recipes.FROM]
DEATHS = [f"death_{s}" for s in recipes.FROM]
SEEN = 0.04  # m: 2 px at the game camera's 50 px per metre


@pytest.fixture(scope="module", params=["hero", "shieldmaiden"])
def kit(request):
    tune = {}
    if request.param == "shieldmaiden":
        with open(os.path.join(HERE, "..", "shieldmaiden.json")) as fh:
            tune = json.load(fh)
    with gzip.open(os.path.join(HERE, "data", request.param + "_hits_capture.json.gz")) as fh:
        made = recipes.Kit(json.load(fh), tune.get("falls"))
    made.shipped = os.path.join(ROOT, "assets", "animation", request.param + "_hits.clips.json")
    return made


@pytest.fixture(scope="module")
def built(kit):
    return recipes.build_all(kit)


def on_idle(kit, layer):
    return [recipes.with_flinch(kit.idle, p["q"]) for p in layer]


def world(kit, built, name):
    """Joint positions per frame with the stagger's travel put back."""
    frames, meta = built[0][name][0], built[1][name]
    side = meta["from"]
    out = []
    for f, p in enumerate(frames):
        go = hm.mul(hm.PUSH[side], meta["root_travel"]["by_frame"][f]) if "root_travel" in meta else (0, 0, 0)
        out.append({b: hm.add(v[0], go) for b, v in kit.sk.fk(p).items()})
    return out


def test_the_shipped_metadata_is_what_the_recipes_build(kit, built):
    with open(kit.shipped) as fh:
        shipped = json.load(fh)
    assert set(shipped) == set(FLINCHES + STAGGERS + DEATHS)
    for name, meta in shipped.items():
        now = built[1][name]
        assert set(meta) == set(now)
        for key, value in meta.items():
            if isinstance(value, float):
                assert value == pytest.approx(now[key], abs=2e-3), f"{name} {key}"
            elif key not in ("root_travel", "rest_offset"):
                assert value == now[key], f"{name} {key}"


def test_flinch_peaks_fast_and_is_over_soon(kit, built):
    for name in FLINCHES:
        frames = on_idle(kit, built[0][name][0])
        head = [math.dist(kit.sk.fk(p)["Head"][0], kit.sk.fk(frames[0])["Head"][0]) for p in frames]
        assert hm.displacement(kit.sk, frames[0], frames[1]) > SEEN, name
        assert 3 <= head.index(max(head)) <= 6, name
        assert max(head) > 0.15, name  # 7 px in the game
        assert 0.25 <= (len(frames) - 1) / 60 <= 0.40, name
        assert hm.displacement(kit.sk, frames[0], frames[-1]) < 0.002, f"{name} must end where it began"


def test_flinch_only_touches_trunk_and_arms(built):
    for name in FLINCHES:
        frames, bones, hips = built[0][name]
        assert not hips
        assert not {b for b in bones if any(x in b for x in ("Hips", "Leg", "Foot", "Toes", "Knee"))}, name


@pytest.mark.parametrize("side", recipes.FROM)
def test_every_kind_moves_the_body_away_from_the_blow(kit, built, side):
    push = hm.PUSH[side]
    for name in (f"flinch_{side}_a", f"flinch_{side}_b", f"stagger_{side}", f"death_{side}"):
        frames = built[0][name][0]
        if name.startswith("flinch"):
            frames = on_idle(kit, frames)
        a, b = (kit.sk.fk(frames[f])["Head"][0] for f in (0, 5))
        moved = hm.sub(b, a)
        away = hm.dot(moved, push)
        assert away > 0.1, name
        assert away > 1.4 * abs(hm.dot(moved, hm.cross(push, hm.UP))), f"{name} goes mostly sideways"


def test_the_two_variants_differ(kit, built):
    for side in recipes.FROM:
        a, b = (on_idle(kit, built[0][f"flinch_{side}_{v}"][0]) for v in "ab")
        assert max(hm.displacement(kit.sk, x, y) for x, y in zip(a, b)) > 0.05


def test_staggers_and_deaths_start_on_the_idle_and_move_on_frame_one(kit, built):
    for name in STAGGERS + DEATHS:
        frames = built[0][name][0]
        assert hm.displacement(kit.sk, kit.idle, frames[0]) < 0.001, name
        assert hm.displacement(kit.sk, frames[0], frames[1]) > SEEN, name


def test_staggers_recover_onto_the_idle(kit, built):
    joints = ("Hips", "Head", "LeftHand", "RightHand", "LeftToes", "RightToes")
    for name in STAGGERS:
        frames, meta = built[0][name][0], built[1][name]
        assert hm.displacement(kit.sk, kit.idle, frames[-1], joints) < 0.005, name
        assert 0.6 <= meta["duration"] <= 1.0
        assert 0.5 <= meta["root_travel"]["distance"] <= 1.0  # spec 0002


def test_travel_never_goes_backward_and_brakes(built):
    for name in STAGGERS:
        t = built[1][name]["root_travel"]["by_frame"]
        steps = [b - a for a, b in zip(t, t[1:])]
        assert min(steps) >= -1e-9
        assert max(steps) == steps[0], "fastest on the blow"


def test_planted_feet_do_not_slide(kit, built):
    for name in STAGGERS + DEATHS:
        w = world(kit, built, name)
        for side, stances in built[1][name]["planted_frames"].items():
            toes = {"l": "LeftToes", "r": "RightToes"}[side]
            for a, b in stances:
                for f in range(a, b + 1):
                    assert math.dist(w[f][toes][:2], w[a][toes][:2]) < 0.002, f"{name} {toes} frame {f}"


def test_one_foot_is_always_down_while_staggering(built):
    for name in STAGGERS:
        meta = built[1][name]
        for f in range(meta["frames"]):
            assert any(a <= f <= b for s in meta["planted_frames"].values() for a, b in s), f"{name} frame {f}"


def test_steps_lift_the_foot(kit, built):
    for name in STAGGERS:
        w = world(kit, built, name)
        for side, stances in built[1][name]["planted_frames"].items():
            ankle = {"l": "LeftFoot", "r": "RightFoot"}[side]
            for (_, a), (b, _) in zip(stances, stances[1:]):
                assert max(w[f][ankle][2] for f in range(a, b)) - w[0][ankle][2] > 0.02, f"{name} {side} {a}"


def test_he_stands_on_the_ground_and_sinks_into_it_nowhere(kit, built):
    """Boots half a centimetre at most (#417). Limp fingertips go 2 cm into the ground in death_back: a known gap."""
    boots = [s + b for s in hm.SIDES for b in ("Foot", "Toes")]
    for s in hm.SIDES:
        low = hm.lowest(kit.sk.fk(kit.idle), kit.skin, [s + "Foot", s + "Toes"])[0]
        assert abs(low) < 0.002, f"{s} boot {low * 100:.1f} cm"
    for name in STAGGERS + DEATHS:
        for f, p in enumerate(built[0][name][0]):
            w = kit.sk.fk(p)
            low = hm.lowest(w, kit.skin, boots)[0]
            assert low > -0.005, f"{name} frame {f}: a boot at {low * 100:.1f} cm"
            low, bone, _ = hm.lowest(w, kit.skin)
            assert low > (-0.025 if name == "death_back" else -0.005), f"{name} frame {f}: {bone} {low * 100:.1f} cm"


def test_level_feet_lays_both_soles_flat_and_keeps_the_sway(kit):
    """Two poses a sway apart, with tipped feet, come out standing; nothing above the legs moves."""
    first = hm.copy_pose(kit.idle)
    first["hips"] = hm.add(first["hips"], (0.0, 0.0, -0.03))
    second = hm.copy_pose(first)
    second["hips"] = hm.add(second["hips"], (0.02, 0.01, -0.004))
    for p in (first, second):
        for s in hm.SIDES:
            p["q"][s + "Foot"] = hm.qmul(p["q"][s + "Foot"], hm.axis_angle((1.0, 0.0, 0.0), -0.04))
    a, b = hm.level_feet(kit.sk, [first, second])
    for p, was in ((a, first), (b, second)):
        w, old = kit.sk.fk(p), kit.sk.fk(was)
        for s in hm.SIDES:
            assert w[s + "Toes"][0][2] == pytest.approx(kit.sk.rest[s + "Toes"][0][2], abs=1e-4)
            assert w[s + "Foot"][0][2] == pytest.approx(kit.sk.rest[s + "Foot"][0][2], abs=1e-4)
            assert w[s + "Toes"][0][:2] == pytest.approx(old[s + "Toes"][0][:2], abs=1e-4)
        assert p["hips"] == was["hips"] and w["Head"] == old["Head"]


def test_the_dead_lie_on_the_ground_and_keep_still(kit, built):
    for name in DEATHS:
        frames = built[0][name][0]
        for part, low in recipes.lying(kit, frames[-1]).items():
            assert -0.01 < low < 0.01, f"{name}: {part} {low * 100:.1f} cm"
        assert hm.displacement(kit.sk, frames[-6], frames[-1]) < 0.005, name
        assert hm.lowest(kit.sk.fk(frames[-1]), kit.skin, ("Head",))[0] < 0.06, name


def test_deaths_fall_the_way_they_were_pushed(kit, built):
    for side in recipes.FROM:
        frames = built[0][f"death_{side}"][0]
        w = kit.sk.fk(frames[-1])
        assert hm.dot(hm.sub(w["Head"][0], kit.idle["hips"]), hm.PUSH[side]) > 0.8, side
        # which way the chest faces: up after a fall backward, down after one forward
        front = hm.rot(hm.qmul(w["UpperChest"][1], hm.qinv(kit.sk.rest["UpperChest"][1])), (0, -1, 0))
        assert front[2] < -0.8 if side == "back" else front[2] > 0.8, side


def test_joints_stay_inside_their_limits(kit, built):
    for name in STAGGERS + DEATHS:
        for f, p in enumerate(built[0][name][0]):
            assert not hm.over_limit(p), f"{name} frame {f}"
    for name in FLINCHES:
        for f, p in enumerate(on_idle(kit, built[0][name][0])):
            assert not hm.over_limit(p), f"{name} frame {f}"


def ankle_limit(name):
    return dm.ANKLE_LIMIT if name in STAGGERS else dm.ANKLE_LIMIT_FALLING


def test_ankles_fold_no_further_than_in_a_gait(kit, built):
    """Every frame, standing or not, for both heroes (#388)."""
    for name in STAGGERS + DEATHS:
        for f, p in enumerate(built[0][name][0]):
            for side in hm.SIDES:
                fold = recipes.ankle_fold(kit.sk, kit.sk.fk(p), side)
                assert fold <= ankle_limit(name), f"{name} frame {f} {side}: {fold:.1f} degrees"


@pytest.fixture(scope="module", params=["hero", "shieldmaiden"])
def shipped_clips(request):
    """The file the game loads, so a forgotten rebuild is seen."""
    doc, buffer = glb_clips.read_glb(os.path.join(ROOT, "assets", "animation", request.param + "_hits.glb"))
    return {name: check_locomotion.Clip(doc, buffer, name) for name in STAGGERS + DEATHS}


def test_the_shipped_legs_bend_like_legs(shipped_clips):
    for name, clip in shipped_clips.items():
        assert not check_locomotion.leg_problems(clip, ankle_limit(name)), name


@pytest.mark.parametrize("bone,degrees,complaint",
                         [("Foot", -30, "ankle folds"), ("LowerLeg", -90, "knee locks"), ("LowerLeg", -120, "backwards")])
def test_a_broken_leg_is_reported(shipped_clips, bone, degrees, complaint):
    """Turn one joint of a good clip too far on one frame, deep in the catch-step: the check must say so."""
    clip = copy.copy(shipped_clips["stagger_front"])
    clip._cache, clip.tracks = {}, dict(clip.tracks)
    key = clip.nodes["Right" + bone], "rotation"
    times, values = clip.tracks[key]
    x, y, z, w = values[12]
    s, c = math.sin(math.radians(degrees) / 2), math.cos(math.radians(degrees) / 2)
    w, x, y, z = hm.qmul((w, x, y, z), (c, s, 0.0, 0.0))
    clip.tracks[key] = times, [*values[:12], (x, y, z, w), *values[13:]]
    problems = check_locomotion.leg_problems(clip)
    assert any(complaint in p for p in problems), problems


def test_no_hand_sinks_into_a_thigh(kit, built):
    """The thigh is about 8 cm from its middle line to the cloth. On the ground a hand may lie against it."""
    for name in STAGGERS + DEATHS:
        for f, p in enumerate(built[0][name][0][:24]):
            for side in hm.SIDES:
                gap, _ = hm.hand_to_thigh(kit.sk.fk(p), side)
                assert gap > 0.095, f"{name} frame {f} {side}: {gap * 100:.1f} cm"


def test_no_joint_snaps(built):
    """The fastest real move here is a knee whipping through a catch-step (36 degrees a frame)."""
    for name in STAGGERS + DEATHS:
        frames, bones, _ = built[0][name]
        for b in bones:
            for f, (p, q) in enumerate(zip(frames, frames[1:])):
                turn = hm.angle_of(hm.qmul(hm.qinv(p["q"].get(b, hm.IDENT)), q["q"].get(b, hm.IDENT)))
                assert math.degrees(turn) < 40, f"{name} {b} frame {f + 1}: {math.degrees(turn):.0f} degrees"


def test_half_joints_turn_half_as_far(built):
    p = built[0]["stagger_front"][0][8]["q"]
    for half, lower in hm.HALF.items():
        assert hm.angle_of(p[half]) == pytest.approx(hm.angle_of(p[lower]) / 2, abs=1e-6)


def test_markers_name_every_landing_in_order(built):
    for name in STAGGERS + DEATHS:
        events = built[1][name]["sound_events"]
        assert events[0] == {"marker": "effort", "frame": 1, "time": round(1 / 60, 4)}
        assert [e["frame"] for e in events] == sorted(e["frame"] for e in events)
        names = [e["marker"] for e in events]
        assert ("land" in names and "body:fall" in names) == name.startswith("death")
        steps = {"foot:l", "foot:r"} & set(names)
        assert len(steps) == (2 if name.startswith("stagger") else 1 if name[6:] in ("left", "right") else 0)


def heights(kit, built, name, *bones):
    w = [kit.sk.fk(p) for p in built[0][name][0]]
    return [[x[b][0][2] for x in w] for b in bones]


def marker(built, name, which):
    return next(e["frame"] for e in built[1][name]["sound_events"] if e["marker"] == which)


@pytest.mark.parametrize("name", DEATHS)
def test_a_falling_body_never_pauses(kit, built, name):
    """The hips of a dying hero gather speed like a dropped weight: no squat, no all fours."""
    (hips,) = heights(kit, built, name, "Hips")
    speed = [(a - b) * 60 for a, b in zip(hips, hips[1:])]
    land = marker(built, name, "land")
    knees = 3 if name == "death_back" else 1  # the knees touch a little before the shins do
    for f in range(8, land - knees):
        assert speed[f] > 0.6, f"{name} frame {f}: hips at {speed[f]:.2f} m/s"
        assert speed[f] > max(speed[: f + 1]) * 0.9, f"{name} frame {f}: the fall slows down"
    assert max(speed) > 2.5, "a drop from this height reaches about 3.5 m/s"
    if name == "death_back":  # over the knees: the hips are still going down when the chest is
        for f in range(land, marker(built, name, "body:fall") - 3):
            assert speed[f] > 1.0, f"{name} frame {f}: stalls on its knees at {speed[f]:.2f} m/s"


@pytest.mark.parametrize("name", DEATHS)
def test_a_falling_head_never_lifts(kit, built, name):
    for bone, track in zip(("Head", "UpperChest"), heights(kit, built, name, "Head", "UpperChest")):
        low = track[4]
        for f in range(5, len(track)):
            assert track[f] < low + 0.006, f"{name} {bone} rises {100 * (track[f] - low):.1f} cm by frame {f}"
            low = min(low, track[f])


@pytest.mark.parametrize("name", DEATHS)
def test_the_feet_of_the_dead_stay_low(kit, built, name):
    land, down = marker(built, name, "land"), marker(built, name, "body:fall")
    assert land < down <= 40, name
    for side, track in zip("lr", heights(kit, built, name, "LeftFoot", "RightFoot")):
        assert max(track[land:]) < 0.20, f"{name} {side}: {max(track[land:]) * 100:.0f} cm after landing"
        assert max(track[:land]) < 0.26, f"{name} {side}: {max(track[:land]) * 100:.0f} cm while falling"
        assert max(track[down + 6:]) < 0.12, f"{name} {side}: heel still up 6 frames after the back is down"


@pytest.mark.parametrize("name", DEATHS)
def test_dead_knees_stay_hinges(kit, built, name):
    """A leg that flops sideways turns at the hip; its knee must not bend sideways."""
    sk = kit.sk
    for f, p in enumerate(built[0][name][0]):
        if f < marker(built, name, "land"):
            continue
        for s in hm.SIDES:
            q = p["q"].get(s + "LowerLeg", hm.IDENT)
            if math.degrees(hm.angle_of(q)) < 25:
                continue
            axis = hm.rot(sk.rest[s + "LowerLeg"][1], hm.unit(q[1:] if q[0] >= 0 else hm.mul(q[1:], -1)))
            assert abs(axis[0]) > 0.85, f"{name} {s} frame {f}: knee turns about {axis}"


@pytest.mark.parametrize("name,high", [("stagger_front", "Left"), ("stagger_left", "Left"), ("stagger_right", "Right")])
def test_flung_arms_are_thrown_not_held_out(kit, built, name, high):
    w = [kit.sk.fk(p) for p in built[0][name][0]]

    def raised(s):
        return [x[s + "Hand"][0][2] - x[s + "UpperArm"][0][2] for x in w]

    up, other = raised(high), raised(hm.swap_side(high))
    peak = up.index(max(up))
    assert 5 <= peak <= 9
    assert other.index(max(other)) != peak, "both arms move as one"
    assert up[peak] - up[20] > 0.15, f"{name}: the arm only dropped {100 * (up[peak] - up[20]):.0f} cm by frame 20"
    a, b, c = (w[peak][high + x][0] for x in ("UpperArm", "LowerArm", "Hand"))
    bent = math.degrees(math.acos(hm.dot(hm.unit(hm.sub(a, b)), hm.unit(hm.sub(c, b)))))
    assert bent < 100, f"{name}: elbow at {bent:.0f} degrees, 180 is straight"


# --- the maths on its own ----------------------------------------------------------------------
def test_swing_profile_reads_a_step_back():
    ankle, toe = [], []
    for f in range(200):
        c = f % 40
        u = min(1.0, c / 20)
        x = (f // 40 + u) * 0.6
        lift = 0.1 * math.sin(math.pi * u)
        toe.append((x, 0.0, 0.02 + lift))
        ankle.append((x - 0.12, 0.0, 0.10 + lift))
    profile, count = hm.swing_profile(ankle, toe)
    assert count >= 3
    assert profile[0][0] == pytest.approx(0, abs=0.01) and profile[-1][0] == pytest.approx(1, abs=0.01)
    assert max(p[1] for p in profile) == pytest.approx(0.1, abs=0.01)
    assert profile[0][1] == profile[-1][1] == 0


def test_solve_leg_reaches_its_target_and_keeps_bone_lengths(kit):
    w = kit.sk.fk(kit.idle)
    target = hm.add(w["LeftFoot"][0], (0.05, -0.1, 0.12))
    now = kit.sk.fk(hm.solve_leg(kit.sk, kit.idle, "Left", target, w["LeftFoot"][1]))
    assert math.dist(now["LeftFoot"][0], target) < 1e-4
    assert now["LeftFoot"][1] == pytest.approx(w["LeftFoot"][1], abs=1e-4)


def test_heel_roll_keeps_the_toe_where_it_is():
    toe = (0.0, -0.13, -0.08)
    ankle, q, turn = hm.heel_roll((0, 0, 0.1), hm.IDENT, toe, (0, -0.6, 0.8), 0.88)
    assert turn > 0
    assert hm.add(ankle, hm.rot(q, toe)) == pytest.approx((0, -0.13, 0.02), abs=1e-6)
    assert ankle[2] > 0.1


def test_mirror_twice_is_the_same_pose(kit):
    p = kit.clips["hit_stagger"][8]
    twice = kit.sk.mirror(kit.sk.mirror(p))
    assert hm.displacement(kit.sk, p, twice) < 1e-6
    a, b = kit.sk.fk(p)["LeftHand"][0], kit.sk.fk(kit.sk.mirror(p))["RightHand"][0]
    assert (-a[0], a[1], a[2]) == pytest.approx(b, abs=2e-3)


def test_cover_never_dips_below_what_is_needed():
    need = [0, 0, 0, 0.05, 0.1, 0.02, 0, 0, 0]
    assert all(c >= n - 1e-12 for c, n in zip(hm.cover(need, 2), need))
