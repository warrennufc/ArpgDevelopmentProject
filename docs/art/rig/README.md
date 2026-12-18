# Mock-up rig

Renders low-poly mock-ups with the game's fixed camera (orthographic, 45 degrees yaw, 35 degrees pitch) so art direction can be explored before assets exist in Godot.

```bash
cd docs/art/rig
npm install          # three.js and Playwright
mkdir -p out
node render.js '[{"q":"s=lineup&view=10&ty=1","out":"01_class_lineup.png","w":1920,"h":1080}]'
python3 palette.py   # palette sheet
python3 board.py     # contact sheet of the mock-ups in out/
```

Query parameters for `scene.html`: `s` scene (`wreck`, `saltgrave`, `ironteeth`, `glimmerwild`, `solmere`, `floor`, `lineup`), `view` world units across the screen, `tx`/`ty`/`tz` camera target, `exp` exposure, `lit=0` turns off warm lights, `sil=1` renders silhouettes.

The commands used for the current images are in the PR that added them. Everything here is original and made from primitive shapes.

`character.html` (v0.2): the universal character mock-up. One base body on a bone hierarchy, gear meshes parented to bones, bloom via three.js post-processing. Scenes: `base`, `slots`, `loadouts`, `combat`. `voxel.html` and `scene.html?clean=1` are the dropped style options.
