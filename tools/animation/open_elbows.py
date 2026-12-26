"""Turn the elbows of the weapon holds outward, away from the ribs.

Usage (bpy venv):  python open_elbows.py -- --blend HOLDS.blend --out OUT.blend [--clips a,b]

M (2026-12-21): the elbows sat too close to the body. For every hold clip named in
hold_spec.OPEN each arm is turned about its own shoulder-to-wrist line, so the hand, the
fingers and the weapon stay exactly where the hold put them and only the elbow moves. The
turn is one angle per clip and arm: the smallest (in 5 degree steps, at most
hold_spec.OPEN_MAX) that brings the clip's mean elbow abduction up to the target. On a
frame where the elbow is already nearer straight out than that, it only goes straight out.

Run it after the carry modes and before regrip.py. It prints the abduction before and
after; check clip_clearance.py and clip_checks.py afterwards, because the forearm turns
against the hand and that is wrist bend.
"""

import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip_math  # noqa: E402
import hold_spec  # noqa: E402


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--clips", default="", help="only these clips (comma separated)")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def turn_for(shoulder, elbow, wrist, out, limit):
    """Signed angle (radians) and axis about the shoulder-to-wrist line that carries the
    elbow toward `out` (grip_math.turn_for)."""
    ang, axis = grip_math.turn_for(tuple(shoulder), tuple(elbow), tuple(wrist), tuple(out), limit)
    return ang, Vector(axis)


def abduction(shoulder, elbow, out):
    return grip_math.abduction(tuple(shoulder), tuple(elbow), tuple(out))


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    pb, vl, scn = rig.pose.bones, bpy.context.view_layer, bpy.context.scene
    only = set(x for x in a.clips.split(",") if x)
    for act in sorted(bpy.data.actions, key=lambda x: x.name):
        targets = next((v for k, v in hold_spec.OPEN.items() if act.name.endswith(k)), None)
        if targets is None or (only and act.name not in only):
            continue
        rig.animation_data.action = act
        f0, f1 = (int(round(x)) for x in act.frame_range)
        frames = []
        for f in range(f0, f1 + 1):
            scn.frame_set(f)
            vl.update()
            right = (pb["RightUpperArm"].head - pb["LeftUpperArm"].head).normalized()
            row = {"right": right}
            for side in ("Left", "Right"):
                row[side] = [pb[side + n].matrix.copy() for n in ("UpperArm", "LowerArm", "Hand")]
            frames.append(row)
        for side, target in zip(("Left", "Right"), targets):
            sign = 1.0 if side == "Right" else -1.0

            def mean_abduction(limit):
                tot = 0.0
                for row in frames:
                    up, lo, hand = row[side]
                    s, e, w, out = up.translation, lo.translation, hand.translation, row["right"] * sign
                    ang, axis = turn_for(s, e, w, out, limit)
                    tot += abduction(s, s + Matrix.Rotation(ang, 3, axis) @ (e - s), out)
                return tot / len(frames)

            before = mean_abduction(0.0)
            limit = grip_math.open_limit(lambda deg: mean_abduction(math.radians(deg)), target, hold_spec.OPEN_MAX)
            print(f"OPEN {act.name} {side}: abduction {before:.0f} -> {mean_abduction(math.radians(limit)):.0f} deg "
                  f"(turned up to {limit}, target {target})")
            if not limit:
                continue
            for f, row in zip(range(f0, f1 + 1), frames):
                scn.frame_set(f)
                up, lo, hand = row[side]
                s, out = up.translation, row["right"] * sign
                ang, axis = turn_for(s, lo.translation, hand.translation, out, math.radians(limit))
                turn = Matrix.Translation(s) @ Matrix.Rotation(ang, 4, axis) @ Matrix.Translation(-s)
                for name, m in (("UpperArm", turn @ up), ("LowerArm", turn @ lo), ("Hand", hand)):
                    pb[side + name].matrix = m
                    vl.update()
                    pb[side + name].keyframe_insert("rotation_quaternion", frame=f, group=side + name)
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
