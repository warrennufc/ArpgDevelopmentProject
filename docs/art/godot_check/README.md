# Godot import check for the character glbs

Proves the Blender exports work in Godot 4.8 before Gameplay uses them.

```sh
mkdir -p /tmp/gcheck/models && cp ../blender/export/*.glb /tmp/gcheck/models/
cp check.gd shot.gd /tmp/gcheck/
printf 'config_version=5\n[application]\nconfig/name="gcheck"\n' > /tmp/gcheck/project.godot
cd /tmp/gcheck && godot --headless --import --path .
godot --headless --path . -s check.gd          # skeleton vs SkeletonProfileHumanoid, tris, materials
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1800x1000 -s shot.gd   # ingame.png
```

`check.gd` must print `missing=[] extra=[]` for every file: all 56 bones match
Godot's humanoid profile, so retargeting and BoneAttachment3D work by name.
Result 2026-12-18: base body 23k tris, Warrior 28.6k, Ranger 31.9k, Mage 31.6k
(dressed, with the hidden body removed), all skinned, one atlas material per kit.
`shot.gd` renders the kits under the game camera with one arm posed in-engine.

`bench.gd` is the performance benchmark (see ../performance-budget.md) and
`lineup.gd` renders the three kits with `style=pbr` or `style=painterly`
(copy `assets/shaders/painterly.gdshader` and the `_merged` glbs next to it).

`rags_check.gd` renders the castaway rags outfit (weapons hidden) through a run
cycle and the highest overhead swing in the mocap clips, from the game camera,
front and back, to look for skin poking through the rags. Sheet 2026-12-19:
project files `art/castaway_rags_run_overhead_check.png`. QA will replace the eye
check with an automated vertex test.

These scripts are tools: they live outside `scripts/` and `tests/`, so gdlint
and gdformat do not cover them, and game code must never preload them.
