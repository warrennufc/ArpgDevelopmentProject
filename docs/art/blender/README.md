# Blender character pipeline (script-built)

Everything here is plain Python driving Blender, so any agent can rebuild the
character without opening the Blender UI.

```
python -m venv /tmp/bl && /tmp/bl/bin/pip install bpy==5.3.1 pillow numpy
/tmp/bl/bin/python build_body.py /tmp/eb          # base body + 17-bone skeleton -> base_body.blend
/tmp/bl/bin/python build_gear.py /tmp/eb          # Warrior heavy kit -> warrior_heavy.blend + emberfall_warrior.glb
/tmp/bl/bin/python render.py /tmp/eb/warrior_heavy.blend out.png three_q --pose hero
/tmp/bl/bin/python render.py /tmp/eb/warrior_heavy.blend game.png game --pose hero --floor dungeon --w 1600 --h 900
python3 board.py /tmp/eb board.png                 # expects the f_*.png renders
```

- `build_body.py`: sculpt-free base body (skin-modifier core + muscle volumes,
  voxel remesh, decimate to 11k tris), auto-weighted to the 17-bone skeleton
  used in the v0.2 mock-ups.
- `build_gear.py`: worn pieces are cut from the body surface (so they inherit
  its skin weights) or skinned by weight transfer from the nearest body face.
  Weapons are bone-parented to `hand_r` (Godot: `BoneAttachment3D`). Object
  names start with the slot: `Head_`, `Shoulders_`, `Chest_`, `Hands_`,
  `Belt_`, `Legs_`, `Feet_`, `MainHand_`.
- `poses.py`: armature-space pose library (`apose`, `hero`).
- `render.py`: Cycles CPU (works headless, no GPU), studio or in-game camera;
  bloom is added in post because the Blender 5 compositor needs a GPU.
- `export/emberfall_warrior.glb`: skinned glTF, 1 skeleton, 21 meshes. Kept
  under `docs/` (ignored by Godot) until the Gameplay team wants it in-engine.

Limits: procedural materials do not survive glTF export (base colours do).
This is a blockout; production needs a sculpted face, UVs and hand-painted
maps, and LODs to bring the dressed kit from ~70k to 25-30k tris.
