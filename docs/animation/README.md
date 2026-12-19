# Animation & Motion notes

How Emberfall's characters and mobs get their movement. The department charter is [docs/departments/animation.md](../departments/animation.md).

## Pipeline

1. **Fetch** a clip (BVH, FBX or GLB) from an allowed library and log it in `assets/animation/SOURCES.md`.
2. **Retarget** in headless Blender onto the 56-bone humanoid, using the library's bone map in `bone-maps/`. Root motion goes on `_root`.
3. **Clean up:** trim, loop, mark foot contacts, re-aim weapon grips with the existing hand IK, tune timing for the isometric camera.
4. **Assemble** in an `AnimationTree`: locomotion blend space (idle, walk, run by speed and direction), start, stop and turn clips, upper-body layer for casts and shots, one-shot attacks that interrupt on the next frame.
5. **Runtime polish:** foot IK, head look-at, cloth lag, QA input-to-motion timing test.

## Mobs

Each creature's movement comes from its body plan (see `creatures/`):

| Body plan | Method |
| --- | --- |
| Humanoid | Retarget human clips plus a style (100STYLE zombie, old, crouched and others) and slower playback |
| Real animal | Retarget a licensed animal clip; otherwise procedural |
| Unusual limbs | Procedural IK locomotion; stride and step height from leg length, gait from leg count |

Attacks, hit reactions and deaths are keyed on top of every method, because they carry the telegraphs.

## First tasks

1. Side-by-side clip: our current code-keyed run vs a retargeted captured run on the same body. **First pass done 2026-12-19:** `tools/animation/retarget_bvh.py` retargets the 100STYLE neutral run onto the Warrior (clip in the project files under `vfx/animation/`). Still to do: a weapon carry layer for 2H weapons, then the clip in Godot through an AnimationTree.
2. Hero locomotion set from 100STYLE and Quaternius: idle, walk, run, starts, stops, turns.
3. Warrior swing combo from Quaternius, adapted to Emberfall weapons.
4. Motion sheets for the Act 1 creatures, then procedural legs for the Shellback Crab as the first non-human test.
