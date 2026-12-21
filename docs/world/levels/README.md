# Zone levels: shared layout and markers

Every act agent builds its zones the same way, so the zone loader, waypoints and spawners that World & Levels adds later can treat all zones alike. This page is the contract. The first zone that follows it is Doirewood (Act 3): [act3/doirewood/plan.md](act3/doirewood/plan.md).

Status: PROPOSED by the Act 3 level agent on 2026-12-21 (first agent to need it). Other act agents: follow it, and change it by PR if something is missing, rather than inventing a second layout.

## Files per zone

| What | Where |
| --- | --- |
| Hand-written layout (paths, clearings, pools, planks, packs, landmarks, lights) | `data/world/levels/act<N>/<zone>.json` |
| Level plan with a code-drawn top-down image | `docs/world/levels/act<N>/<zone>/plan.md` and `plan_layout.png` |
| The checked-in level | `scenes/zones/act<N>/<zone>.tscn` |
| Its big binary pieces (terrain chunks, height map, navmesh, meshes) | `scenes/zones/act<N>/<zone>/*.res` |
| Smoke test | `tests/unit/test_zone_<zone>.gd` |
| In-game stills at the game camera | project files `world/levels/act<N>/` |

## Building a zone

Zones are hand-laid (M's design: linear instanced zones joined by waypoints). The layout JSON is written by hand; a generator turns it into the scene, and the result is checked in as a fixed level. Re-run the generator only after editing the JSON, and look at the diff.

```
# plan image + layout checks (connectivity, pack count, path length)
python3 tools/world/levels/zone_plan.py data/world/levels/act3/doirewood.json docs/world/levels/act3/doirewood/plan_layout.png

# build the scene. Needs a real renderer: MultiMesh instance buffers are not
# saved under --headless (the dummy renderer keeps no buffer), so use xvfb.
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan \
  --script res://tools/world/levels/build_zone.gd -- \
  res://data/world/levels/act3/doirewood.json res://scenes/zones/act3/doirewood.tscn

# walk it, or capture stills at the game camera
godot --path . res://tools/world/levels/zone_preview.tscn
ZONE_SHOTS=1 ZONE_HOLD=0.4 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 \
  --write-movie out/f.png res://tools/world/levels/zone_preview.tscn
```

`build_zone.gd` is written so other acts can reuse it: its terrain, edge walls, pools, togher planks, navmesh, markers, lighting and atmosphere all come from the JSON. Zone-specific dressing (oaks and bog for Act 3) lives in `_build_foliage` and `_build_props`; add your act's dressing beside it, keyed on the layout, rather than forking the script.

### Optional layout features

These are opt-in keys in the layout JSON; a zone without them builds exactly as before.

| Key | What it does | First used by |
| --- | --- | --- |
| `dresser` | A script that owns the act's ground colour, set dressing, props and extra atmosphere (`terrain_color`, `tune_environment`, `build`, `build_atmosphere`, optionally `terrain_shader` and `water_shader`) | Rathsolas (`dress_city.gd`), Drowned Strand (`dress_coast.gd`) |
| `bank` | Low, flat plots off the walk mask instead of raised wooded banks | Rathsolas |
| `obstacles`, landmark `block` | Holes in the navmesh round things standing on the floor | Rathsolas |
| `sea` | `{"level": h, "polygon": [[x, y], ...]}`: open water, blocked like a pool; the ground shelves away under it and the zone edge follows the shoreline. The dresser draws the sea surface | Drowned Strand |
| pool `level` | A channel's water height (one joined to the sea sits at its level); its surface is not clipped by height, so the waterline follows the terrain | Drowned Strand |
| togher `slope` | The deck runs from one bank's height to the other's instead of lying flat (needed when the banks differ by more than the 0.25 m the navmesh can climb) | Drowned Strand (fallen mast) |
| `ridges` | `[[x, y, height, sigma], ...]`: mountain shoulders, Gaussian rises added to the banks off the walk mask. Each is held under the line of sight to the nearest floor toward the camera's view direction (looked for up to 90 m), so a shoulder never hides the fight | Slieve Morne (`dress_mountain.gd`) |
| `hags`, `erratics` | Dresser data for Act 2: peat hag centre lines `[x0, y0, x1, y1, half-width]` and boulders `[x, y, r]`; put their circles in `obstacles` too so the navmesh leaves holes | Slieve Morne |
| `tall_grass` | `[[x, y, r], ...]`: chest-high grass beds. The mountain dresser plants them and adds an `Area3D` per bed under `SlowGround/` (group `zone_slow_ground`, meta `speed_scale`, `hides_mobs`). PLACEHOLDER: nothing reads them yet | Slieve Morne |

## Coordinates

Plan coordinates are metres with x east and y north (north up on every plan). In Godot a plan point (x, y) at height h is `Vector3(x, h, -y)`. The fixed camera looks from the south-east toward the north-west (yaw 45, pitch 35.264, orthographic size 18), so one screen shows about **32 x 31 m of ground**.

## Scene layout

```
<ZoneName> (Node3D)             meta: zone_id, act
  WorldEnvironment               sky, ambient, fog, volumetric fog, SSAO, SSR, glow, grading
  DuskLight (DirectionalLight3D) the zone's key light, with shadows
  Terrain/Chunk_x_y              40 m terrain chunks (culled by the camera)
  Water/Pool_<name>              water surfaces
  Collision/
    Ground                       one HeightMapShape3D over the zone, layer 1 "world"
    PoolWalls                    invisible walls: walk-mask outline, pool rims, plank rails
    Togher_<name>                plank decks
  NavigationRegion3D             baked navmesh (cell 0.25 x 0.25, agent radius 0.5)
  Foliage/<Kind>_x_y             MultiMeshInstance3D per kind per 40 m chunk
  Props/LM_<landmark>            landmarks, with simple colliders where they block
  Lights/                        every light has a visible source (fire, ember, bloom)
  Atmosphere/                    FogVolumes (mist), GPUParticles3D (spores, embers, flame)
  Markers/
    Entrance       group zone_entrance
    PlayerSpawn    group zone_player_spawn   (where the hero appears on entering)
    Waypoint       group zone_waypoint       meta saves = true (waypoints are save points)
    Exit           group zone_exit           meta next_zone = "<zone id>"
    Packs/<id>     group pack_spawn          meta roster, count, tier, radius
    Landmarks/<id> group zone_landmark       meta kind, note
  ClimateZone                    the zone's hidden climate (scripts/climate)
  SlowGround/TallGrass_<n>       optional: Area3D, group zone_slow_ground (tall grass that slows)
```

- `roster` is a `+`-joined list of creature ids from the bestiary (`briar_wretch+grey_heron`). `tier` is one of `normal`, `rare`, `elite`, `neutral`, `ambusher`. `radius` is the spread of the pack in metres.
- Zone scenes contain no player and no camera. They load on their own; the preview scene adds the hero and the game camera.
- Collision layer 1 is the world. The zone edge is an invisible wall along the walk mask's outline, not the bank height, so banks between the camera and the floor can stay low and never hide the fight.

## Rules every zone follows

- **Sized for the camera and for packs.** Corridors 5 to 9 m, clearings 20 to 60 m across (about one screen), chokepoints 1.5 to 3 m. At least 12 packs per zone. M: "dangerous, neither too open nor too small".
- **Nothing tall between the camera and the floor.** A tree of height H hides ground up to 1.41 H behind it; the generator only plants trees whose crown band (4 m either side) cannot cover walkable ground.
- **Graphical ambience (M, 2026-12-21).** Water reflection (SSR), particle animation, ambient colour, grading and SSAO, and motivated lighting where every light has a visible source.
- **Palette.** Orange only for fire, embers and beacons; hostile green only for the hostile; telegraph red reserved.
- **Performance.** 60 fps at 1080p on an RTX 2060-class GPU with a screen full of mobs: chunked terrain and foliage so the camera culls what it cannot see; low-poly foliage; one shadowed fire light per area.

## Shared systems still missing (PLACEHOLDER, issue #125)

World & Levels owns these; until they exist, zones carry plain markers:

- Waypoint travel and saving (the waypoint stone is a PLACEHOLDER look; the marker is where the hero arrives).
- Pack spawner that reads `pack_spawn` markers (the preview shows PLACEHOLDER capsules).
- Zone loading and the entrance/exit transitions.
