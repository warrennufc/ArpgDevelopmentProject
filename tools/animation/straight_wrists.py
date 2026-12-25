"""Lock the wrist of every weapon hand in line with its forearm.

Usage (bpy venv):  python straight_wrists.py -- --blend HOLDS.blend --out OUT.blend [--clips a,b]

M (2026-12-21): "the wrist should be straight when holding a weapon... The only thing
that should be at an angle is the fingers themselves. The wrist angle should be locked in
line with the arm." The arm positions were approved, so this pass moves them as little as
it can. For each hold clip and each hand in regrip.HELD:

1. One roll of the hand round the handle and one swing of the elbow round the
   shoulder-to-wrist line are chosen for the whole clip (a grid search, the same two
   freedoms carry.HandPlan uses), so the forearm comes as near the hand's own line as the
   hold allows; a swing that would tuck the elbow in toward the ribs is not taken. A weapon is rigid in the hand that carries it, so that hand's roll turns
   the blade about its own haft and is priced ten times a second hand's.
2. What bend is left is taken out exactly, frame by frame. The hand that carries the
   weapon turns about its wrist and the weapon turns with it. A second hand on the same
   haft turns about the middle of its fist instead, so it stays on the haft and the haft
   lies a little differently across the fingers.

Run it after open_elbows.py and before regrip.py (the fists are closed again on the
handle as it lies afterwards). It prints the bend before, after step 1 and how far the
weapon turned; check clip_clearance.py afterwards.
"""

import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402
import regrip  # noqa: E402
import wrist_math  # noqa: E402

ROLLS = range(-90, 91, 10)  # deg, hand round the handle
SWINGS = range(-30, 31, 10)  # deg, elbow round the shoulder-wrist line
ROLL_PRICE = 0.05  # deg of wrist bend one deg of roll is worth, for a second hand on a haft
CARRIER_ROLL_PRICE = 0.5  # the weapon is its carrying hand's child: rolling that hand turns the blade
ROUND = ("MainHand_Wand", "MainHand_Staff")  # rods: a roll round their own line does not show
SWING_PRICE = 0.25  # the arms were approved: an elbow swing has to buy four times its size
STRETCH = wrist_math.STRETCH
TUCK = 0.01  # m an elbow swing may bring the elbow nearer the spine; the arms were posed clear of the ribs
# The hand that cups the focus orb is not in here: palm up under the orb, its wrist can only
# be straightened by re-posing that arm in carry.py's wand mode (turning the hand round the
# orb tips the cup over). Open item.
HELD = regrip.HELD


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--clips", default="", help="only these clips (comma separated)")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def about(point, axis, deg):
    return Matrix.Translation(point) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-point)


def elbow_for(s, e, w, l1, l2, swing):
    e, w = wrist_math.elbow_for(s, e, w, l1, l2, swing)
    return Vector(e), Vector(w)


def bend(hand, line, elbow):
    """Degrees between the forearm and the hand's own straight line (0 = wrist locked)."""
    return wrist_math.bend(hand.to_3x3() @ line, elbow, hand.translation)


def turned(m, a, b, at):
    """World matrix m turned by the smallest rotation that carries direction a onto b, and moved to `at`."""
    out = (a.rotation_difference(b).to_matrix() @ m.to_3x3()).to_4x4()
    out.translation = at
    return out


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    pb, vl, scn = rig.pose.bones, bpy.context.view_layer, bpy.context.scene
    bones = rig.data.bones
    only = set(x for x in a.clips.split(",") if x)
    for act in sorted(bpy.data.actions, key=lambda x: x.name):
        held = next((v for k, v in HELD.items() if act.name.endswith(k)), None)
        if held is None or (only and act.name not in only):
            continue
        rig.animation_data.action = act
        f0, f1 = (int(round(x)) for x in act.frame_range)
        span = range(f0, f1 + 1)
        moved = {}  # weapon -> per-frame world turn its carrying hand gave it
        for side, wname in held:
            weapon = bpy.data.objects.get(wname)
            if weapon is None:
                continue
            carrier = weapon.parent_bone == side + "Hand"
            up_b, lo_b, hand_b = (bones[side + n] for n in ("UpperArm", "LowerArm", "Hand"))
            l1, l2 = (lo_b.head_local - up_b.head_local).length, (hand_b.head_local - lo_b.head_local).length
            # the forearm's direction in the hand's frame when the wrist is straight (rest pose)
            line = hand_b.matrix_local.to_3x3().inverted() @ (hand_b.head_local - lo_b.head_local).normalized()
            rows, slid = [], 0.0
            for f in span:
                scn.frame_set(f)
                vl.update()
                up, lo, hand = (pb[side + n].matrix.copy() for n in ("UpperArm", "LowerArm", "Hand"))
                fore0 = hand.translation - lo.translation  # the forearm as keyed, before any move
                if not carrier and wname in moved:  # the haft turned with the other hand: stay on it
                    hand = moved[wname][f - f0] @ hand
                    pb[side + "Hand"].matrix = hand
                    pb[side + "Hand"].location = (0.0, 0.0, 0.0)  # connected to the forearm; never keyed
                    vl.update()
                shape = grip.recall_seat(rig, side, wname)
                if shape is None:
                    palm = (hand.translation + pb[side + "MiddleProximal"].head) / 2
                    shape = ("cyl", *regrip.handle_near(weapon, rig.matrix_world @ palm))
                c, d = shape[1].copy(), shape[2].copy()
                if not carrier:  # the haft may have turned out of this arm's reach: slide along it
                    s, far = up.translation, (l1 + l2) * STRETCH
                    step = 0.005 if (hand.translation + d * 0.005 - s).length < (hand.translation - s).length else -0.005
                    n = 0
                    while (hand.translation + d * step * n - s).length > far and n < 40:
                        n += 1
                    slid = max(slid, abs(step * n))
                    hand.translation = hand.translation + d * step * n
                    c = c + d * step * n
                trunk = (pb["Hips"].head.copy(), (pb["LeftUpperArm"].head + pb["RightUpperArm"].head) / 2)
                rows.append(dict(up=up, lo=lo, hand=hand, c=c, d=d, fore=fore0, trunk=trunk))

            def posed(row, roll, swing):
                hand = about(row["c"], row["d"], roll) @ row["hand"]
                s = row["up"].translation
                e, w = elbow_for(s, row["lo"].translation, hand.translation, l1, l2, swing)
                hand = hand.copy()
                hand.translation = w
                return s, e, hand

            def off_trunk(row, e):
                a, b = row["trunk"]
                t = max(0.0, min(1.0, (e - a).dot(b - a) / (b - a).length_squared))
                return (e - (a + (b - a) * t)).length

            def worst(roll, swing):
                out = 0.0
                for row in rows:
                    _, e, h = posed(row, roll, swing)
                    if swing and off_trunk(row, e) < off_trunk(row, row["lo"].translation) - TUCK:
                        return 1e6  # the elbow would come in toward the ribs
                    out = max(out, bend(h, line, e))
                return out

            before = worst(0, 0)
            price = CARRIER_ROLL_PRICE if carrier and wname not in ROUND else ROLL_PRICE
            roll, swing = wrist_math.cheapest(ROLLS, SWINGS, worst, price, SWING_PRICE)
            left = worst(roll, swing)
            turn_max, turns = 0.0, []
            for f, row in zip(span, rows):
                scn.frame_set(f)
                s, e, hand = posed(row, roll, swing)
                old = hand.copy()
                for _ in range(1 if carrier else 6):
                    fore = (hand.translation - e).normalized()
                    if carrier:  # turn about the wrist; the weapon is this hand's child
                        hand = turned(hand, hand.to_3x3() @ line, fore, hand.translation)
                    else:  # turn about the fist's middle, so the hand stays on the haft
                        c = row["c"]
                        rot = (hand.to_3x3() @ line).rotation_difference(fore).to_matrix().to_4x4()
                        hand = Matrix.Translation(c) @ rot @ Matrix.Translation(-c) @ hand
                        e, w = elbow_for(s, e, hand.translation, l1, l2, 0)
                        hand.translation = w
                turn_max = max(turn_max, math.degrees((old.to_3x3().inverted() @ hand.to_3x3()).to_quaternion().angle))
                turns.append(hand @ row["hand"].inverted())
                up = turned(row["up"], row["lo"].translation - s, e - s, s)
                lo = turned(row["lo"], row["fore"], hand.translation - e, e)
                for name, m in (("UpperArm", up), ("LowerArm", lo), ("Hand", hand)):
                    pb[side + name].matrix = m
                    pb[side + name].location = (0.0, 0.0, 0.0)
                    vl.update()
                    pb[side + name].keyframe_insert("rotation_quaternion", frame=f, group=side + name)
            if carrier:
                moved[wname] = turns
            scn.frame_set(f0)
            vl.update()
            if not carrier and rig.get(f"seat_{side}_{wname}") is not None:
                r0 = rows[0]
                grip.remember_seat(rig, side, wname, ("cyl", r0["c"], r0["d"], rig[f"seat_{side}_{wname}"][6]))
            print(f"STRAIGHT {act.name} {side} {wname}: wrist bend {before:.0f} -> {left:.0f} deg with roll {roll}, "
                  f"elbow swing {swing}; rest taken by turning the {'weapon' if carrier else 'hand on the haft'} "
                  f"up to {turn_max:.0f} deg" + (f", slid {slid * 100:.1f} cm along the haft to stay in reach" if slid else ""))
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
