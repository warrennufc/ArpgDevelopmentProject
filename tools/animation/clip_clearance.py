"""Clipping check over baked clips (run in Blender's Python):

    python tools/animation/clip_clearance.py -- CLIPS.blend [--weapons A,B] [--shield OffHand_Targe]
        [--clips a,b] [--json out.json] [--frames out.json]

Per clip it reports the worst frame of:
  - weapon: how deep any weapon vert sinks into the trunk, head, legs or upper arms (cm);
  - arm L/R: how deep each arm's skin sinks into the trunk (cm), from clearance.Body;
  - shield: how deep body skin (Body + shirt + breeches verts) pushes into the shield.
Limits: CLIP_LIMIT cm for weapon and shield, ARM_LIMIT cm for arms (skin squashes a
little where the arm rests on the ribs). Exits non-zero past a limit. Asked for by M
(2026-12-20): no arm, weapon or body clipping."""
import json
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clearance  # noqa: E402

CLIP_LIMIT = 1.0  # cm
ARM_LIMIT = 1.5  # cm


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.open_mainfile(filepath=argv[0])
    opt = dict(zip(argv[1::2], argv[2::2]))
    rig = bpy.data.objects["mocap_rig"]
    body = clearance.Body(rig)
    weapons = [bpy.data.objects[n] for n in opt.get("--weapons", "").split(",") if n in bpy.data.objects]
    shield = bpy.data.objects.get(opt.get("--shield", ""))
    disc = clearance.Disc(shield) if shield else None
    wloc = {w.name: clearance.local_points(w) for w in weapons}
    skin = [bpy.data.objects[n] for n in body.meshes]
    # the shield arm's own skin lies against the back of the shield: not a clip
    arm_side = "Left" if shield is None or shield.parent_bone.startswith("Left") else "Right"
    masks = {o.name: np.logical_and.reduce([clearance.not_on_bones(o, arm_side + b)
                                            for b in ("Shoulder", "UpperArm", "LowerArm", "Hand", "Elbow", "Wrist",
                                                      "Thumb", "Index", "Middle", "Ring", "Little")])
             for o in skin} if shield else {}
    names = opt.get("--clips")
    clips = names.split(",") if names else [a.name for a in bpy.data.actions if not a.name.startswith("grip_")]
    report, frames, bad = {}, {}, []
    for name in clips:
        act = bpy.data.actions[name]
        rig.animation_data.action = act
        f0, f1 = (int(x) for x in act.frame_range)
        r = dict(weapon=0.0, armL=0.0, armR=0.0, shield=0.0)
        per = []
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            body.update(rig.pose.bones)
            row = dict(f=f, weapon=0.0, armL=body.arm_depth("Left") * 100, armR=body.arm_depth("Right") * 100, shield=0.0)
            for w in weapons:
                d = body.depth(clearance.world(w, wloc[w.name]))
                row["weapon"] = max(row["weapon"], float(d.max()) * 100)
            if disc is not None:
                pts = np.vstack([clearance.mesh_points(o, 2, masks[o.name]) for o in skin])
                row["shield"] = float(disc.body_through(pts).max()) * 100
                d = body.depth(clearance.world(shield, disc.samples()), limbs=clearance.LEGS)
                row["shield"] = max(row["shield"], float(d.max()) * 100)
            per.append({k: round(v, 1) if k != "f" else v for k, v in row.items()})
            for k in r:
                r[k] = max(r[k], row[k])
        report[name] = {k: round(v, 1) for k, v in r.items()}
        frames[name] = per
        if r["weapon"] > CLIP_LIMIT or r["shield"] > CLIP_LIMIT:
            bad.append(f"{name} weapon {r['weapon']:.1f} shield {r['shield']:.1f} cm")
        if max(r["armL"], r["armR"]) > ARM_LIMIT:
            bad.append(f"{name} arm L {r['armL']:.1f} R {r['armR']:.1f} cm")
        print(name, report[name], flush=True)
    if "--json" in opt:
        json.dump(report, open(opt["--json"], "w"), indent=1)
    if "--frames" in opt:
        json.dump(frames, open(opt["--frames"], "w"))
    print("CLIPPING:" if bad else "all clear", *bad, sep="\n  ")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
