"""Sample the Animation department's clips into a cache that animate.py retargets.

Usage: python sample_clips.py OUT.json CLIPS.glb clip [clip ...] [+ CLIPS2.glb clip ...]

For every frame of each clip (resampled to 60 fps) this stores the world-space
rotation of each humanoid bone and the Hips position, plus the rest pose, so
animate.py can lay the motion onto our kits (same Godot-humanoid bone names,
different body). The weapon holds in these clips (both hands on a two-handed
haft, wrists inside their real range) come from tools/animation/ (PR 54).
"""
import json
import sys

import bpy

FPS_OUT = 60


def _rows(m):
    return [list(r) for r in m.to_3x3()]


def sample(path, clips, out):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    bpy.ops.import_scene.gltf(filepath=path)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.animation_data_create()
    scene = bpy.context.scene
    fps = scene.render.fps / scene.render.fps_base
    names = [b.name for b in arm.data.bones if not b.name.startswith(("Skirt", "Cape"))]
    rest = {b.name: _rows(arm.matrix_world @ b.matrix_local) for b in arm.data.bones if b.name in names}
    rest_hips = list(arm.matrix_world @ arm.data.bones["Hips"].head_local)
    for clip in clips:
        act = bpy.data.actions[clip]
        arm.animation_data.action = act
        if act.slots:
            arm.animation_data.action_slot = act.slots[0]
        f0, f1 = act.frame_range
        length = (f1 - f0) / fps
        n = int(round(length * FPS_OUT)) + 1
        frames = []
        for i in range(n):
            src = f0 + i / FPS_OUT * fps
            scene.frame_set(int(src), subframe=src - int(src))
            pb = arm.pose.bones
            frames.append({
                "rot": {nm: _rows(arm.matrix_world @ pb[nm].matrix) for nm in names},
                "hips": list(arm.matrix_world @ pb["Hips"].head),
                "hand_r": list(arm.matrix_world @ pb["RightHand"].head),
            })
        out[clip] = {"rest": rest, "rest_hips": rest_hips, "frames": frames, "length": length}
        print("SAMPLED", clip, n, "frames", round(length, 3), "s")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    dest, groups, cur = args[0], [], []
    for a in args[1:]:
        if a == "+":
            groups.append(cur)
            cur = []
        else:
            cur.append(a)
    groups.append(cur)
    out = {}
    for g in groups:
        sample(g[0], g[1:], out)
    with open(dest, "w") as f:
        json.dump(out, f)


main()
