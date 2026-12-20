# Generated-model pipeline (TRELLIS.2 -> game)

M decided 2026-12-18: no freelance artist. Mobs, props and gear start as AI-generated
3D bases (TRELLIS.2, free, MIT, run on M's PC), made from 2D concept sheets Art draws.
Everything after the generator runs in the cloud with no GPU, so a TRELLIS run is one step:

```
docs/art/pipeline/import.sh RAW.glb KIND NAME [flags]
  KIND  mob | prop | gear:<Slot>   (Slot = Head Shoulders Chest Hands Belt Legs Feet Back MainHand OffHand)
  env   BLENDER_PY=python with bpy 5.x   GODOT=Godot 4.8 binary   OUT=output folder
```

| Step | Script | What it does |
| --- | --- | --- |
| 1 Clean | `blender/import_asset.py` | join parts, weld, drop floaters, fill holes, fix normals |
| 2 Orient + size | same | Z up, face -Y (mobs: auto from the toes), `--height`, feet on z=0 |
| 3 Fit (gear) | same | stretch over the slot's body region, push 6 mm clear of the skin |
| 4 Budget | same | decimate: mob 20k, prop 6k, gear by slot |
| 5 Painterly pass | same | flatten generator speckle, navy not black, saturation lift, reserved-colour audit |
| 6 Rig | `blender/autorig.py` | find joints, map the 56-bone skeleton, copy the base body's weights |
| 7 Check | `godot_check/check_one.gd` | loads in Godot 4.8: tris, skin, all humanoid bones |

Every run writes `NAME_report.json` (floaters, holes, yaw, scale, tris, rig fit in cm,
reserved-colour use). Rig fit over ~3 cm mean or a non-empty `warn` list = look at it.

## Auto-rig accuracy (tests, 2026-12-18)

On a reshaped, re-posed test body (2.28 m, arms A-pose or raised 34 degrees, turned 90
degrees, with floaters and a hole, 160k tris in): joints 2 cm mean / 6 cm worst, surface fit
1.1 cm mean, Godot check ok; arms, legs, armpits and seams deform cleanly in a fist/knee test.
A cylinder "tunic" fitted to the Chest slot follows the posed body.

## Inputs the generator must get (concept sheet rules)

- One character or object per sheet, plain flat background, even light, no cast shadows.
- Humanoid mobs in A-pose (arms 30-45 degrees down), legs apart, facing the viewer, whole body
  in frame. Hands open. No weapon in hand (weapons are separate MainHand assets).
- Gear: the item alone, front view, roughly its worn shape.
- Colours per art direction: grim grey-blue world; orange only for player ember/fire;
  hostile green reserved for enemy eyes/hazards; no telegraph red on assets.

Limits today: non-humanoid mobs (no legs, wings, many arms) need their own skeleton; the
auto-rig assumes a humanoid. Faces/eyes on generated mobs are part of the texture.
