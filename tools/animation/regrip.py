"""Close every weapon hand on the handle as it really lies in the finished hold.

Usage (bpy venv):  python regrip.py -- --blend HOLDS.blend --out OUT.blend [--report]

The carry modes seat a weapon and curl the fingers before the hold is posed, on an ideal
cylinder. This pass runs last: for each hold clip and each hand that holds a hafted
weapon it reads the real handle from the weapon mesh beside the palm, opens the hand,
closes it again with grip.close_hand (fingers wrapped on the skin, thumb locked over the
index finger) and keys that one fist through the whole clip. A weapon is rigid in its
hand, so one fist per clip is exact. It also prints how the handle sits in the palm.
"""

import argparse
import os
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clip_checks  # noqa: E402
import grip  # noqa: E402
import joint_metrics as jm  # noqa: E402

# clip suffix -> [(hand, weapon object)] of every fist, from hold_spec.json; shields are strapped
# and the focus orb is cupped, so those hands are left as the carry modes made them
HELD = clip_checks.source_fists()
NEAR = 0.10  # handle is read from weapon vertices this close to the palm (m)


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--clips", default="", help="only these clips (comma separated)")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def handle_near(weapon, palm):
    """(point on axis beside the palm, axis, radius) of the weapon's handle at the hand.

    Read from the mesh beside the hand where it has vertices there (a curved or wrapped
    handle is straight enough over a fist's width); a haft modelled with rings only at its
    ends is read as the whole haft's line instead."""
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    local = [v for v in verts if (v - palm).length < NEAR]
    if len(local) >= 12:
        centre, axis, lam, trace = grip.pca(local)
        if lam > 0.6 * trace:
            rad = sorted(((v - centre) - axis * (v - centre).dot(axis)).length for v in local)
            r = min(max(rad[len(rad) // 2], 0.008), 0.026)
            return centre + axis * (palm - centre).dot(axis), axis, r
    butt, axis, r = grip.haft_line(verts)
    return butt + axis * (palm - butt).dot(axis), axis, r


def palm_gap(rig, side, shape):
    """From the palm (joint_metrics.palm_point) to the handle surface, in metres (negative: the
    handle is pressed into the palm)."""
    bones, rw = rig.data.bones, rig.matrix_world
    lower, hand = bones[side + "LowerArm"], bones[side + "Hand"]
    rest = jm.rest_hand(side, lower.head_local, jm.unscaled(lower.matrix_local), hand.head_local,
                        jm.unscaled(hand.matrix_local), [bones[side + k].head_local for k in jm.KNUCKLES])
    now = rig.pose.bones[side + "Hand"]
    return grip.dist_to_shape(rw @ Vector(jm.palm_point(rest, now.head, jm.unscaled(now.matrix))), shape)


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    pb, vl, scn = rig.pose.bones, bpy.context.view_layer, bpy.context.scene
    only = set(x for x in a.clips.split(",") if x)
    for act in sorted(bpy.data.actions, key=lambda x: x.name):
        held = next((v for k, v in HELD.items() if act.name.endswith(k)), None)
        if held is None or (only and act.name not in only):
            continue
        rig.animation_data.action = act
        f0, f1 = (int(round(x)) for x in act.frame_range)
        scn.frame_set(f0)
        vl.update()
        for side, wname in held:
            weapon = bpy.data.objects.get(wname)
            if weapon is None:
                continue
            fingers = [b for b in pb if b.name.startswith(side) and any(x in b.name for x in grip.FINGERS)]
            palm = rig.matrix_world @ Vector(jm.palm_centre(pb[side + "Hand"].head, pb[side + "MiddleProximal"].head))
            shape = grip.recall_seat(rig, side, wname)  # the seat the carry built, if kept
            if shape is None:
                shape = ("cyl", *handle_near(weapon, palm))
            r = shape[3]
            for b in fingers:
                b.rotation_quaternion = Quaternion()
            vl.update()
            fist = grip.close_hand(rig, side, shape)
            gap = palm_gap(rig, side, shape)
            curl = np.degrees([Quaternion(fist[side + f + "Proximal"]).angle for f in ("Index", "Middle", "Ring", "Little")])
            print(f"REGRIP {act.name} {side} {wname}: handle r {r * 100:.1f} cm, palm gap {gap * 100:+.1f} cm, "
                  f"knuckle curl {' '.join(f'{c:.0f}' for c in curl)}")
            for f in range(f0, f1 + 1):
                for b in fingers:
                    b.rotation_quaternion = fist[b.name]
                    b.keyframe_insert("rotation_quaternion", frame=f, group=b.name)
            scn.frame_set(f0)
            vl.update()
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
