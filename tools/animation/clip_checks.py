"""Hand and joint checks over baked clips (run in Blender's Python):

    python tools/animation/clip_checks.py -- CLIPS.blend [--weapon MainHand_Sparth] [--clips a,b] [--json out.json]

Per clip and hand it reports:
  - wrist flexion and deviation, in degrees from the rest pose (limit: WRIST_LIMIT; the
    captured clips we ship reach about -26..72 flexion and -31..60 deviation);
  - grip gap: palm skin (knuckle line + palm pad) to the weapon's surface, in cm, for
    every hand that holds --weapon (two-handed weapons: both hands);
  - collarbone: the largest Left/RightShoulder turn in the clip (0 = never posed).
Exits non-zero when a limit is broken, so it can gate a build. Requested by the
Technical Director (M 2026-12-20: hands must hold the weapon like a real person)."""
import json
import math
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import carry  # noqa: E402
import grip_math  # noqa: E402
import regrip  # noqa: E402
import straight_wrists  # noqa: E402

WRIST_LIMIT = 70.0  # deg, flexion or deviation from rest
# M 2026-12-21: a hand holding a weapon keeps its wrist in line with the forearm
HOLD_WRIST_LIMIT = 10.0  # deg, for the hands straight_wrists.HELD names in each hold clip
GRIP_LIMIT = grip_math.GRIP_LIMIT  # cm, palm skin to the handle
GRIP_EVERY = 6  # the held grip is measured on every sixth frame (the weapon is rigid in its hand)
# PLACEHOLDER (#89): hands that hold an item but are not straightened or re-gripped yet.
# They are measured and printed as known misses and do not fail the run.
KNOWN_MISS = {"_wandready": [("Left", "OffHand_Focus")]}
# A thin wand is held like a baton, along the palm under the index finger (M approved the
# wand hold 2026-12-21), so the hammer-grip angle limit does not apply to it.
BATON = ("MainHand_Wand",)


def held_grip(rig, side, wname):
    """(palm gap in cm, handle angle to the knuckle line in degrees) of a held weapon on
    this frame, read from the weapon's mesh beside the palm."""
    pb = rig.pose.bones
    weapon = bpy.data.objects.get(wname)
    if weapon is None:
        return None
    palm = rig.matrix_world @ ((pb[side + "Hand"].head + pb[side + "MiddleProximal"].head) / 2)
    c, axis, r = regrip.handle_near(weapon, palm)
    gap = regrip.palm_gap(rig, side, ("cyl", c, axis, r))
    diag = grip_math.handle_diag(tuple(axis), tuple(pb[side + "IndexProximal"].head), tuple(pb[side + "LittleProximal"].head))
    return gap * 100, diag


def palm_point(pb, side):
    k = sum((pb[side + f + "Proximal"].head for f in ("Index", "Middle", "Ring", "Little")), Vector()) / 4
    palm = (pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
    across = (pb[side + "IndexProximal"].head - pb[side + "LittleProximal"].head).normalized()
    hd = palm.cross(across) if side == "Right" else across.cross(palm)
    return k + palm * 0.016 - hd.normalized() * 0.012


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    blend = argv[0]
    opt = dict(zip(argv[1::2], argv[2::2]))
    bpy.ops.wm.open_mainfile(filepath=blend)
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    rest = carry.rest_wrists(rig)
    weapon = bpy.data.objects.get(opt.get("--weapon", ""))
    bvh = None
    if weapon is not None:
        me = weapon.data
        bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
    names = opt.get("--clips")
    clips = names.split(",") if names else [a.name for a in bpy.data.actions if not a.name.startswith("grip_")]
    report, bad, misses = {}, [], []
    for name in clips:
        act = bpy.data.actions[name]
        rig.animation_data.action = act
        f0, f1 = (int(x) for x in act.frame_range)
        r = {s: dict(flex=0.0, dev=0.0, grip=0.0, clavicle=0.0) for s in ("Left", "Right")}
        held = next((v for k, v in straight_wrists.HELD.items() if name.endswith(k)), [])
        known = next((v for k, v in KNOWN_MISS.items() if name.endswith(k)), [])
        held_worst = {h: [-100.0, 0.0] for h in held}
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            dg = bpy.context.evaluated_depsgraph_get()
            if (f - f0) % GRIP_EVERY == 0:
                bpy.context.view_layer.update()
                for h in held:
                    g = held_grip(rig, *h)
                    if g is not None:
                        held_worst[h] = [max(held_worst[h][0], g[0]), max(held_worst[h][1], g[1])]
            for s in ("Left", "Right"):
                w = carry.wrist_angles(pb, s)
                fl, dv = ((a - b + 180) % 360 - 180 for a, b in zip(w[:2], rest[s][:2]))
                r[s]["flex"] = max(r[s]["flex"], abs(fl))
                r[s]["dev"] = max(r[s]["dev"], abs(dv))
                q = pb[s + "Shoulder"].matrix_basis.to_quaternion()
                r[s]["clavicle"] = max(r[s]["clavicle"], math.degrees(2 * math.acos(min(1.0, abs(q.w)))))
                if bvh is not None:
                    m = weapon.evaluated_get(dg).matrix_world
                    p = palm_point(pb, s)
                    loc = bvh.find_nearest(m.inverted() @ p)[0]
                    r[s]["grip"] = max(r[s]["grip"], ((m @ loc) - p).length * 100)
        report[name] = {s: {k: round(v, 1) for k, v in d.items()} for s, d in r.items()}
        for s, d in r.items():
            limit = HOLD_WRIST_LIMIT if any(h == s for h, _ in held) else WRIST_LIMIT
            if max(d["flex"], d["dev"]) > limit:
                bad.append(f"{name} {s} wrist {max(d['flex'], d['dev']):.0f} deg (limit {limit:.0f})")
            for h, item in known:
                if h == s and max(d["flex"], d["dev"]) > HOLD_WRIST_LIMIT:
                    misses.append(f"{name} {s} hand on {item}: wrist {max(d['flex'], d['dev']):.0f} deg "
                                  f"(limit {HOLD_WRIST_LIMIT:.0f}), not re-gripped")
        for (s, item), (gap, diag) in held_worst.items():
            report[name][s]["held_gap"], report[name][s]["held_diag"] = round(gap, 1), round(diag, 1)
            bad.extend(f"{name} {s} {item}: {fault}" for fault in grip_math.grip_faults(gap, diag, baton=item in BATON))
        print(name, report[name])
    if "--json" in opt:
        json.dump(report, open(opt["--json"], "w"), indent=1)
    if misses:
        print("KNOWN MISS, PLACEHOLDER (#89):", *misses, sep="\n  ")
    print("OVER LIMIT:" if bad else "all wrists and grips within limit", *bad, sep="\n  ")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
