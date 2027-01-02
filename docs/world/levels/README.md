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

Zones are hand-laid (M's design: linear instanced zones joined by waypoints, one way through each; see "One way through" below). The layout JSON is written by hand; a generator turns it into the scene, and the result is checked in as a fixed level. Re-run the generator only after editing the JSON, and look at the diff.

```
# plan image + layout checks (connectivity, path length, and the linear-route
# checks in "One way through" below: dead ends, packs off the route, pack gaps,
# mob density). It exits non-zero when a check fails.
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

In a running game or a Windows build, F1 opens the test menu (`scripts/dev/test_menu.gd`): it walks any zone, F2 takes the painted picture off and on, F3 shows the frame rate, and "Measure every zone" writes `user://frame_rates.txt` (the game shows the full path), timed on a real graphics card. Those numbers are not a pass of spec 0003, which is judged in the 40-mob fight. A new zone needs a line in `TestMenu.ZONES`; a test checks that none is missing.

For quick looks, `ZONE_SCALE=0.6 ZONE_HOLD=0.1` renders drafts much faster, and `ZONE_SHOTS` takes a comma list of shot names or any spot as `name@x@y`. Each shot also prints a `LOAD` line with its triangles and draw calls.

After any edit, check how far it reached. `rebuild_reach.py` builds a zone twice into a scratch folder, as it is and with one house fire (or the light named by `--light`) moved by 1 m, and fails when more than 10% of the pieces differ (PROPOSED limit, #346):

```
GODOT=godot VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json python3 tools/world/levels/rebuild_reach.py \
    data/world/levels/act4/solasi_quarter.json
```

Pieces hold the paths of the materials they use, so two builds can only be compared when both were written to the same folder. `build_zone.gd` also gives every node of the scene an id made from its path, so the `.tscn` of a zone that did not change is the same file after a rebuild; the first rebuild of a zone built before this rewrites every id once. Delete a zone's folder of pieces before a rebuild that may drop some (a chunk that lost its last house keeps its old file otherwise).

`build_zone.gd` is written so other acts can reuse it: its terrain, edge walls, pools, togher planks, navmesh, markers, lighting and atmosphere all come from the JSON. Zone-specific dressing (oaks and bog for Act 3) lives in `_build_foliage` and `_build_props`; add your act's dressing beside it, keyed on the layout, rather than forking the script.

### Optional layout features

These are opt-in keys in the layout JSON; a zone without them builds exactly as before.

| Key | What it does | First used by |
| --- | --- | --- |
| `dresser` | A script that owns the act's ground colour, set dressing, props and extra atmosphere (`terrain_color`, `tune_environment`, `build`, `build_atmosphere`, optionally `terrain_shader`, `water_shader`, `terrain_uv2`, `terrain_custom` (four numbers a ground vertex, as `CUSTOM0`), `tune_terrain_material`, `build_landmark`, `build_toghers`, `chunk_size` and `waypoint_mesh`) | Doirewood (`dress_oakwood.gd`), Rathsolas (`dress_city.gd`), Drowned Strand (`dress_strand.gd`, on the shared coast pieces in `dress_coast.gd`) |
| `bank` | Low, flat plots off the walk mask instead of raised wooded banks | Rathsolas |
| `obstacles`, landmark `block` | Holes in the navmesh round things standing on the floor | Rathsolas |
| `keep_off` | `[[x, y, r], ...]`: a hole in the navmesh with nothing standing in it, for a sharp corner of the invisible edge wall that the shortest way cuts too close, or a nook no hero fits into. Unlike `obstacles`, no dresser builds a prop there. It takes out the 0.5 m squares whose middle lies within `r` + 0.25 m, so check that the way really moved; 0.1 at a good spot moves it about 0.4 m. He can still walk there by hand, so a dresser that keeps thorn off the navmesh must be told of it (`hold` in `stand_ground.gd`) | Rathsolas, Hospice, Solasi quarter, Kilfarrow, Doirewood, Thorn Abbey, Wrack Mother's lair |
| `sea` | `{"level": h, "polygon": [[x, y], ...]}`: open water, blocked like a pool; the ground shelves away under it and the zone edge follows the shoreline. The dresser draws the sea surface | Drowned Strand |
| pool `level` | A channel's water height (one joined to the sea sits at its level); its surface is not clipped by height, so the waterline follows the terrain | Drowned Strand |
| togher `lamp_side` | `-1` hangs the crossing's rushlight on the other side of its first plank, for a way that would brush past the lamp | Doirewood |
| togher `slope` | The deck runs from one bank's height to the other's instead of lying flat (needed when the banks differ by more than the 0.25 m the navmesh can climb) | Drowned Strand (fallen mast) |
| `ridges` | `[[x, y, height, sigma], ...]`: mountain shoulders, Gaussian rises added to the banks off the walk mask. Each is held under the line of sight to the nearest floor toward the camera's view direction (looked for up to 90 m), so a shoulder never hides the fight, and within 60 m of the floor on the camera side under 12.5 m, or it pokes through the camera's near plane and leaves a hole in the frame | Slieve Morne (`dress_mountain.gd`) |
| `standing_trees` | `[[x, y, kind], ...]`: bare winter trees on the walkable floor, each with a trunk collider; put `[x, y, 0.35]` in `obstacles` too | Slieve Morne |
| `hags`, `erratics` | Dresser data for Act 2: peat hag centre lines `[x0, y0, x1, y1, half-width]` and boulders `[x, y, r]`; put their circles in `obstacles` too so the navmesh leaves holes | Slieve Morne |
| `tall_grass` | `[[x, y, r], ...]`: chest-high grass beds. The mountain dresser plants them and adds an `Area3D` per bed under `SlowGround/` (group `zone_slow_ground`, meta `speed_scale`, `hides_mobs`). PLACEHOLDER: nothing reads them yet | Slieve Morne |
| path or clearing `under` | `true` marks floor that lies inside a hill. The rock beside it rises as a steep bank to the `underground.wall` height instead of an open slope | Barrowdeep (`dress_barrow.gd`) |
| `mounds` | `[[x, y, radius, height], ...]`: a round heap raised over the `under` floor inside it (a cairn over its chamber) | Barrowdeep |
| `underground` | Cave settings: `wall` (bank height), `roof` (height of the shadow-only roof that keeps the sun out), `open_hill` `[x, y, r]` (where the hill over the `under` floor stays turf and stone, not black rock), `climate` and `ambient_boxes` `[[x0, y0, x1, y1], ...]` (one reflection probe and one climate box each) | Barrowdeep |
| `daylight` | `[[x, y, height, half-angle, energy, "open" or "crack"], ...]`: shafts of daylight through the roof, with haze and dust | Barrowdeep |
| `walked` | `[[x, y], ...]`: the line people really walk, from the entrance to the exit. The ground about 1.5 m to each side is worn pale and kept clear of stones, and a cave wall beside it is rubbed pale to hand height. Copy it from the navmesh path, not from the middle of the road: the path cuts corners and runs along walls. The zone test fails when the two part (`ZoneWay.strays`) | Slieve Morne, Barrowdeep, Ember Mines |
| `underground.shelf` | `true`: pale limestone under the first metres of water, so the hero is not black on black at the shore | Barrowdeep |
| pool `overlap` | How far, in metres of height, the water runs on under its banks (0.05 if left out). At 0.4 the ground draws a smooth shoreline instead of the water's 0.5 m cells | Barrowdeep |
| `cave` | Hand-placed cave dressing: `gours` `[x, y, r]` (rimstone pools), `roosts` `[x, y, r]` (bat droppings), `boards` `[x0, y0, x1, y1]` (duckboards), `litter` `[kind, x, y, yaw]` (`cask`, `jars`, `crates`, `pallet`, `targes`, `pot`, `chain`), `scree` `[x, y, r, height]` (a heap of fallen stone at a wall foot, kept off the walk line) | Barrowdeep (`barrow_look.gd`, `barrow_floor.gd`) |
| `pavement`, `flags`, `pillars`, `dripstone`, `roof_fall`, `cage_racks`, `cage_heaps` | Dresser data for Barrowdeep. The layout script puts the solid ones in `obstacles` too. A cage heap is `{"kind", "at", "wide", "deep", "yaw", ...}`; `kind` is `heap`, `bank` (against a wall), `trodden`, `rack` (under a fallen rack) or `ranks` (set out in rows) | Barrowdeep |
| `town` | Makes the zone a town: services and folk instead of packs (see "Towns" below) | Hospice of the Last Lantern |
| `hospice` | Dresser data for the Hospice (`dress_hospice.gd`): the `precinct` people live in, `tents` `[x, y, yaw, cloth]` (a fifth entry `"round"` pitches a pavilion on one pole), `hearths` `[x, y, r]`, `lantern_posts` `[x, y]` (add `"dry"` where its image in the puddle would read as a thing in the road), `yard` `[kind, x, y, yaw, solid radius]` (trestle, washing, firewood, casks, sleeper, pony, hound; `hospice_yard.gd`), `candles` `[x, y, r, count]`. Put anything that stands on the floor in `obstacles` too, or click-to-move walks him into it (`test_paths_go_round_everything_solid`) | Hospice of the Last Lantern |
| `plan_px` | Pixels per metre on the plan image (default 5; a small, dense zone reads better at 10) | Hospice of the Last Lantern |
| `ballywrack` | Dresser data for Ballywrack (`dress_ballywrack.gd`): `cabins` (pos, face, size, roof `whole`/`patched`/`burnt`, lit, smoke), `walls` `[x0, y0, x1, y1, height]` (`wrack_walls`: which carry drying wrack), `props` `[kind, x, y, yaw, size]` (kinds are the `_p_` functions in `ballywrack_yard.gd` and `ballywrack_goods.gd`), `skerries` `[x, y, radius, height]` (basalt stacks standing in the sea; surf and spray gather round them by themselves), `lazy_beds` `[x0, y0, x1, y1, yaw]`, `puddles` `[x, y, r]` (hollows that hold rain; keep them off the lanes, or the hero sinks into the dark water). Put anything solid near the walkable ground in `obstacles` too; the zone test fails if the path runs into it | Ballywrack |
| `dunkeel` | Dresser data for Dunkeel (`dress_dunkeel.gd`): `frame` (the ledge's own axes: origin and heading), `cliff`, `lip`, `far_lip` (the lines the rock is lofted along), `cabins` (pos, face, size, eaves, `slits` = how many shutter slits show light, smoke, `roof` = `crow`, `thatch`, `hipped`, `jetty`, `broken` or `hoist`, see `dunkeel_houses.gd`), `dwellings` (rooms cut in the cliff), `walls` (the parapet), `props` (kinds are the `_` functions in `dunkeel_yard.gd` and `dunkeel_mine.gd`), `trees`. Put anything solid near the walkable ground in `obstacles` too; the zone test fails if the path runs into it. A gorge is a `sea` polygon with a sloping `togher` for its bridge | Dunkeel |
| `kilfarrow` | Dresser data for Kilfarrow (`dress_kilfarrow.gd`): `worn` (chains of `[x, y, half width, how pale]`: the trodden way, pale chippings on earth and rubbed stone on paving, which shows the hero; the last number is 1 if left out), `gate` (the middle of the gate passage, the town's own zero), `cabins` (pos, face, size, eaves, front `eaves`/`gable`, roof `thatch`/`slate`, wash, `panes` = lit windows, `jetty`), `open_doors` (houses with a lit, open door), `town_wall`, `wall_towers`, `precinct_wall`, `walls` (low yard walls), `props` `[kind, x, y, yaw, size]` (kinds are the `_p_` functions in `kilfarrow_yard.gd`), `briar` `[x, y, dx, dy, reach, blooms]`, `puddles` `[x, y, reach]` (where rain gathers, down the screen from a light it can show), `dry` `[x, y, reach]` (where none stands, so no lit wall is mirrored round a hero who stops there), `weeds` `[x, y, size, TownGrass | Weeds]` (tufts that must stand there; the others are dealt again with every change). A building the road runs through uses the stone that opens before the hero (`opens = true` in `kilfarrow_works.gd`). Put anything solid near the walkable ground in `obstacles` too; the zone test fails if the path runs into it | Kilfarrow |
| `abbey` | Dresser data for the Thorn Abbess's abbey (`dress_abbey.gd`): `worn` (as for `kilfarrow`), `walls` (`id`, `line` [x0, y0, x1, y1], `height`, `style` `ruin`/`slate`/`whole`, `cuts` = openings [metres along, half width, sill, head, kind]), `arcades` `[x0, y0, x1, y1, first broken bay or -1]`, `piers`, `props` `[kind, x, y, yaw, size]`, `stones` (grave markers), `grave_lights` `[x, y, candles]` (clusters burning at some of them, each with a small lamp), `briar` `[x, y, dx, dy, reach, height, blooms]`, `tower`, `survivors`. Walls that could hide the hero open by themselves | Thorn Abbey |
| `cliff` | `{"height": h, "ramp": m, "polygon": [[x, y], ...]}`: off the walk mask, the ground inside the polygon stands at `h`; the dresser covers the ramp with rock | Wrack Mother's lair (`dress_lair.gd`) |
| `boss_arena`, pack tier `boss`, `markers.exit_opens_after` | See "Boss zones" below | Wrack Mother's lair |
| `plan_shapes` | Extra outlines on the plan image: `{"kind": "ring", "pos", "r", "width", "gap_deg"}` or `{"kind": "line", "points", "width"}`, each with a `label`. Drawing only | Wrack Mother's lair |
| `lair` | Dresser data for the lair: `shell_beds` `[x, y, r]` (pale beds of crushed shell under the last fights), `props` `[kind, x, y, yaw, size]` (kinds are the `_l_` functions in `lair_works.gd` and `lair_nest.gd`, and `_p_` in `ballywrack_yard.gd`), `hulls`, `wreck_beds`, `witch_lights`, `tower` | Wrack Mother's lair |
| `city.own_seeds` | `true`: every house, yard, kerb stone, fallen stone, landmark and fire of a city zone rolls dice of its own, seeded from the zone's seed and its own place (`deal` in `city_houses.gd`). An edit then rebuilds the pieces near it and nothing else; without it one stream deals the whole town in turn, and a house fire moved by 1 m rebuilt 267 of the Solasi quarter's 375 pieces (#346). Switching it on deals the whole town once more, so do it together with a planned rebuild and measure the zone again. | All four Act 4 zones |
| `city.alight` | `[x, y]` spots: the street house whose front stands within 4 m of each burns, whatever its dice say, so a street keeps the firelight its fights need when the town is dealt again | Rathsolas, Queen's Rath |
| `city.kennels` | Names of `paths`: the streets with an open gutter down the middle and cart ruts beside it (`city_streets.gd`). Drawn only, the floor stays flat | All four Act 4 zones |
| `city.drains` | `[[[x, y], ...], ...]`: gutters with a line of their own, where one must not follow a whole path (through a court where people gather). Drawn like `city.kennels` | Hospice of the Last Lantern |
| light `source` | What gives the lamp off. `rushlight` or `fungus` also builds that small source (Doirewood). Any other value is the id of the landmark it comes from (`"waypoint"` for the waypoint stone), and the zone test measures the distance | Doirewood, The Ember Mines |
| togher `clear_mist` | `false` leaves out the fog box that clears bog mist over a crossing, for a bridge with no mist under it. A togher with its own `kind` of deck has none unless this is `true` | Dunkeel, The Ember Mines |
| `sets`, `stulls`, `frames`, `crystals`, `great_crystals`, `kneelers`, `ore`, `tubs`, `rails` | Dresser data for the Ember Mines (`dress_mine.gd`, `mine_works.gd`), written and explained in `layouts/act2_ember_mines.py`, which also puts the solid ones in `obstacles` | The Ember Mines |
| `worn_spots` | `[x, y, radius]`: a dark corner beside the way in the Ember Mines where the flags and the rock wall behind the hero are rubbed paler, because `walked` alone left him lost there. In Barrowdeep: the floor of a fight, trodden palest of all. On Slieve Morne: ground in the turf cutting trodden dry and pale; the cut sods are footed round it, not on it | Ember Mines (`dress_mine.gd`), Barrowdeep (`dress_barrow.gd`), Slieve Morne (`dress_slieve.gd`) |
| landmark `deep_lamp` | A small caged lamp on a shelf past the near edge of a cave's floor, off the walk mask, so the dark there has depth. `cave_depths.gd` builds it with the broken rock ledges that step down from the floor, and a small ledge of its own; no collider. Give it a light at the same `pos` with `energy` under 2 and `"shadow": false`. Keep it 9 to 14 m down the screen from the way, or the floor's edge covers it | Ember Mines, Barrowdeep |
| `gear`, `launders`, `runs`, `spoil`, `no_piers` | More dresser data for the Ember Mines (`mine_gear.gd`): `gear` `[kind, x, y, yaw]`, `launders` `[x, y, x, y]`, `runs` lines of boards `[[x, y], ...]`, `spoil` `[x, y, along, out, height, yaw to the wall]`, `no_piers` `[x, y, radius]` kept clear of wall piers | The Ember Mines |
| `strand` | Dresser data for the Drowned Strand (`dress_strand.gd`): `props` `[kind, x, y, yaw, size]` (kinds as for `lair`), `cabins` (as for `ballywrack`), `footprints` (trails of points, printed in the sand), `worn` (chains of `[x, y, half width, how pale]`: the trodden way over turf, bare shell sand that shows the hero; the last number is 1 if left out), `shoals` (`[x, y, half length, half width, heading]`: bars of shell left bare in a channel, out of reach, that break dark water behind a crossing), `blown_shell` (chains of `[x, y, radius]`: pale shell sand blown over the way where rock shades it), `bursts` (the y of each place where surf bursts on the reef), `way_marks` (`[name, kind, x, y, turn, height, 1 burning or 0 cold]`: the castaways' fire-marks of `strand_marks.gd`; kinds `jaw`, `oars`, `stem`, `tripod`; a burning one needs a lamp in `lights` whose `why` is `way-mark ember: <name>`, and every one a circle in `obstacles`). Put anything solid near the walkable ground in `obstacles` too; the zone test fails if the path runs into it | Drowned Strand |
| `strand.reed_beds` | Reeds in the water of the Drowned Strand's pools and channels (`strand_reeds.gd`): `stands` `[x, y, half length, bend, heading, height, "reed" or "bulrush"]` (a crescent of 2 to 7 clumps, thick at its start and thinning along the heading, in degrees from east, anticlockwise; `bend` swings its ends to the left, in metres) and `stakes` `[x, y, heading]` (a row of five rotted stakes). Each clump is held low enough not to hide walkable ground from the camera, and left out within 0.85 m of it or where rock stands clear of the water; the build prints any bed where fewer than half its clumps fit | Drowned Strand |
| `field_walls` | `[[x0, y0, x1, y1], ...]`: waist-high drystone walls with a collider, built by the strand dresser, to split a fight into lanes or narrow a track. Put matching circles in `obstacles` so the navmesh leaves a hole | Drowned Strand |
| pool `weir` | Names the crossing whose stakes the tide pours through: white water on the left of the way over it (`from` to `to`) | Drowned Strand |
| pool `reeds`, path `turf`, `galley_ribs` landmark `solid` | Coast dresser flags: reeds in a pool's margin; grazed turf instead of beach sand along a track; wreck ribs with a collider, for cover | Drowned Strand |
| `thin_wood` | `[[x, y, r, share], ...]`: keeps only that share of the oaks inside the circle, for spots where camera-side crowns cover the fight. Chosen by position, so changing one circle does not move any other tree | Doirewood |
| `thorn_banks` | `[[x, y, r], ...]`: the abbess's black thorn climbs the banks inside the circle, never the walkable floor, and thins toward its edge | Doirewood |
| `drowned_oaks` | `[[x, y, size], ...]`: great dead oaks standing in the pools round `black_pools`, placed by hand; smaller ones and stumps are dealt round them. Keep them in the water and up-screen (north-west) of the planks | Doirewood (`oakwood_bog.gd`) |
| `dim_ground` | `[[x, y, r, share], ...]`: the trodden ground inside the circle keeps only that share of its light (the darkest circle counts, 40 at most). For spots where the ground reads as pale as the hero in `mob_contrast.gd --hero --lit`; below about 0.6 at a pack, dark mobs start to sink into it | Doirewood |
| landmark `windthrow` | A fallen oak from `pos` (its root end) to `to`, `girth` = its radius. `how`: `snapped` (hollow, off its stump), `smashed` (in two halves with a lane of `gap` metres between them) or `uprooted` (root plate on edge, crown still on). Each is a body of its own. Solid, so put circles along it in `obstacles` | Doirewood (`oakwood_elk.gd`) |
| landmark `elk_signs` | `tracks` (chains of plan points: hoof prints along them) and `antler` `[x, y, yaw]`. Nothing solid | Doirewood |
| `churned` | `[[x, y, r, how much], ...]`: ground a big beast has paced to mire: darker, no leaves, and at 0.8 or more standing water. Keep it off the middle of a pack, or dark mobs sink into it | Doirewood |
| landmark `station` | A pilgrims' station: a low cairn with a small cross-marked stone. `"ruined": true` throws it down. Give it `"block"`, it is solid | Doirewood |
| `city.ash_fall` | `{pack id: 0 to 1}`: pale ash trodden into the ground round a pack that stood dark on dark, and no puddles there | Act 4 (`dress_city.gd`) |
| `city.trodden` | `{"way": 0 to 1, "fights": 0 to 1, "<pack id>": 0 to 2}`: how pale and dry the paving is worn down the middle of the path and round each pack, so the hero reads against it. A pack id overrides `fights` and `way` on its own ground; above 1 adds paler grit, on bare earth only | Act 4 (`dress_city.gd`) |
| `city.walked` | Lines of feet `[[x, y], ...]`: the shortest way through and from the waypoint to each open keeper. They cut every corner and run hard by the walls, where the middle of the street says nothing, so the worn ground follows them too (as pale as `trodden.way`) | Act 4 (`dress_city.gd`) |
| `city.pale_spots` | `[x, y, radius, worn, ash, spill]`: one dark place off the fights that the walking hero sank into, given its own wear (as `trodden`) and ash (as `ash_fall`). The optional last number lets it run that many metres out over the verge, where feet cut the corner and no grass grows | Act 4 (`dress_city.gd`) |
| `city.cleared` | `[[x, y, r], ...]`: stones in this circle are left out and nothing else in the city moves (`swept` keeps litter from being placed, which shifts what comes after it) | Act 4 (`dress_city.gd`) |
| `city.swept` | `[[x, y, r], ...]`: ground kept free of fallen stone and street litter, for a fight on a narrow deck or litter that stood between the camera and the hero (lamp racks too, in the Solasi quarter) | Act 4 (`dress_city.gd`) |
| `city.walls` | Ring walls: `name`, `points` `[[x, y], ...]`, `height`, `thickness`, and `broken_ends` `[at the first point, at the last]`: true steps the wall down course by course where it was thrown down (a breach, a stump beside a lost gate). Built as one mitred run by `city_walls.gd`, with `city.towers` `[x, y]` on them; the camera rule still caps every height | Act 4 (`dress_city.gd`) |
| `city.approach` | Dresser data for the country before Rathsolas's gate (`dress_rathsolas.gd`): `walls` (field walls, lists of plan points), `cabins` `[x, y, yaw, length, depth]`, `dropped` `[x, y, reach]` (baggage), `pollards` `[x, y]`, `kerbs` (kerbstones, lists of points), `lined` (how far the stone lining of the ditch stands over its bank, in metres). None of it is solid, so all of it stays off the floor; `test_rathsolas_approach.gd` checks that | Rathsolas |
| `pool_bed` | The highest the bed of any pool may lie. A long ditch stays wet to its end where the floor beside it climbs | Rathsolas |
| light `shadow` | `true` or `false` overrides the rule that a lamp of energy 2 or more casts shadows; a zone may have at most 8 that do | Rathsolas |
| `solasi` | Dresser data for the Solasi quarter (`dress_solasi.gd`): `stills` `[x, y]`, `benches` and `beds` `[x, y, yaw]` (solid cover, listed in `obstacles` in the same order), `lamps` `[x, y, lit]` (moved to the kerb by the builder; `lit` 2 is lit with no puddle before it), `leat_x` | The Solasi quarter |
| `rath` | Dresser data for the Queen's Rath (`dress_rath.gd`): `center`, `inner_wall` and `outer_wall` radii, `hall` `[x0, y0, x1, y1]`, `stair` `[foot, head]` of the throne stair, `trees` `[x, y]` and `kneelers` `[x, y, yaw, people]` (solid cover, listed in `obstacles` in the same order). Street lamps go in `solasi.lamps` | The Queen's Rath |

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
    LightThreads   group zone_light_threads  Ember Mines only: meta pack = the boss that drinks them
  Markers/
    Entrance       group zone_entrance
    PlayerSpawn    group zone_player_spawn   (where the hero appears on entering)
    Waypoint       group zone_waypoint       meta saves = true (waypoints are save points)
    Exit           group zone_exit           meta next_zone = "<zone id>"
    Packs/<id>     group pack_spawn          meta roster, count, tier, radius
    Landmarks/<id> group zone_landmark       meta kind, note
    BossArena      group zone_boss_arena     boss zones only: meta pack, radii
    Services/<id>  group town_service        towns only: meta service, open, unlocked_by, note
    Folk/<id>      group town_folk           towns only: meta role, pose
  ClimateZone                    the zone's hidden climate (scripts/climate)
  SlowGround/TallGrass_<n>       optional: Area3D, group zone_slow_ground (tall grass that slows)
```

- `roster` is a `+`-joined list of creature ids from the bestiary (`briar_wretch+grey_heron`). `tier` is one of `normal`, `rare`, `elite`, `neutral`, `ambusher`. `radius` is the spread of the pack in metres.
- Zone scenes contain no player and no camera. They load on their own; the preview scene adds the hero and the game camera.
- Collision layer 1 is the world. The zone edge is an invisible wall along the walk mask's outline, not the bank height, so banks between the camera and the floor can stay low and never hide the fight.

## Rules every zone follows

- **One way through.** One route from the entrance to the exit, no dead-end branches, detail along the route, packs spread along it (rules and limits in "One way through" below; `zone_plan.py` checks them).
- **Sized for the camera and for packs.** Corridors 5 to 9 m, clearings 20 to 60 m across (about one screen), chokepoints 1.5 to 3 m. At least 12 packs per zone. M: "dangerous, neither too open nor too small".
- **Nothing tall between the camera and the floor.** A tree of height H hides ground up to 1.41 H behind it; the generator only plants trees whose crown band (4 m either side) cannot cover walkable ground. Trees on the camera side still fill the band below the hero, so every tall foliage and bark material uses the **camera-side cutaway** (`assets/shaders/world/cutaway.gdshaderinc`, used by `foliage.gdshader` and `bark.gdshader`): leaves and limbs nearer the camera than the hero, inside a 15 x 10.5 m screen-plane ellipse, dither away to a 10% ghost; trunk feet below 1.4 m and all shadows stay. The generator copies the camera distance into each material (`camera_distance()`), and a zone test keeps the two equal.
- **Cut only what hides floor.** Act 3's trees also carry a height in `INSTANCE_CUSTOM.x`: above it, that tree would cover walkable ground. `leaf_card.gdshader` and `wood_solid.gdshader` drop whole branches above that height, not a dither of pixels, plus everything tall on the camera side inside a smaller ellipse (`fight_radius`, 9.5 x 6.2 m). A value of 0 means never cut, because that is what an instance with no custom data reads.
- **Foliage cover is measured, not eyeballed.** `tools/world/levels/foliage_cover.gd` renders only tall foliage at the game camera over every marker and every 15 m of route, with the cutaway on and off, and writes `docs/world/levels/actN/<zone>/foliage_cover.json`. PROPOSED limits (World & Levels, waiting on Design): fight ellipse (about 9.6 x 6.3 m round the hero) <= 15%, bottom third of the frame <= 50%, whole frame <= 35%. The zone test fails if a sample is over a limit or a pack was not measured, so re-run the tool after every rebuild (it counts nodes named for oaks, holly, scrub, snags and saplings; name new tall foliage the same way):

  ```
  VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan \
    --script res://tools/world/levels/foliage_cover.gd -- \
    res://scenes/zones/act3/doirewood.tscn res://data/world/levels/act3/doirewood.json \
    docs/world/levels/act3/doirewood/foliage_cover.json
  ```
- **Walkable lines over water must read.** Togher decks are lighter than the water by a clear value step, carry a rushlight at one end and a negative-density fog box that clears the pool mist over the deck.
- **Graphical ambience (M, 2026-12-21).** Water reflection (SSR), particle animation, ambient colour, grading and SSAO, and motivated lighting where every light has a visible source.
- **Palette.** Orange only for fire, embers and beacons; hostile green only for the hostile; telegraph red reserved.
- **Performance.** 60 fps at 1080p on an RTX 2060-class GPU with a screen full of mobs: chunked terrain and foliage so the camera culls what it cannot see; low-poly foliage; one shadowed fire light per area.
- **Draw load is measured too.** There is no graphics card in the cloud, so `tools/world/levels/zone_load.gd` counts the triangles and draw calls at every preview shot, shadows included, and writes `docs/world/levels/actN/<zone>/draw_load.json`. PROPOSED limits for the zone alone, before any mobs (waiting on Technical Direction): 1.4 million triangles and 1,100 draw calls in the heaviest view, because the graphics budget allows 1.5 to 2 million for the whole screen. `ZoneLoadReport` (`tests/support/`) holds a zone to them in its smoke test. Each view also has a `fight` count (#362): the hero and 40 moving stand-ins of 10k triangles round him. A lamp keeps its shadow picture only while nothing near it moves, so in a fight every lamp draws everything it lights again; this was two to three times the resting number. PLACEHOLDER limits (#363, until timed on a real graphics card, #242): 2.5 million triangles and 1,500 draw calls, held by `ZoneLoadReport.fight_problems`. Every zone of all four acts is held to it. The tool waits at every view until the count holds still, and a view that never does is written down as `unsettled`, which fails the zone test. The stand-ins are left out of the lamps' shadows, as real mobs should be. Where a lamp draws its shadows again every other frame, the heavier frame is counted (`takes_turns`). Name a few shots to also get the heaviest groups of nodes:

  ```
  VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
      --rendering-driver vulkan --resolution 320x180 res://tools/world/levels/zone_load.tscn -- \
      res://scenes/zones/act3/thorn_abbey.tscn docs/world/levels/act3/thorn_abbey/draw_load.json
  ```

  What paid off in Act 3, biggest first: heavy plants in 14 m patches instead of 40 m (a patch is drawn whole if any of it is in view); no geometry thinner than a pixel, which is 1.7 cm on screen; a separate, barer mesh to cast the shadow (`_scatter_shaded`); sun shadows no further than the frame (57 m); fire lamps that leave the planting out of their shadows (`shadow_caster_mask`); nothing planted where the camera can never look. In Act 2: grass in 8 m patches (a dresser's optional `chunk_size(mesh, count)` sets the patch for `_scatter`), and grass blades of two triangles, pinched at the root. In a cave: the fine rock and the edge stones cast nothing, and a coarse sheet one metre to a square stands behind the rock and casts for it (`_shade` in `mine_rock.gd`); heaps cast as cones; rails, boards and low rubble cast nothing. That took a fight in the harvest hall from 2.2 to 1.2 million triangles with no visible change.

- **Mobs must stand out, and that is measured.** `tools/world/levels/mob_contrast.gd` looks at every pack from the game camera and compares lightness (0 black to 100 white) just inside and just outside the mobs' outlines, with the preview's dark stand-ins as the worst case. PROPOSED limits, waiting on Art and Design (`MobContrastReport` in `tests/support/`): the ground is at least 5 lighter than the mobs, and at least 45% of their outline shows. Fights QA could not read stepped by 1 to 2. To fix a dark fight, lighten the ground under it first; more lamp or sky lights the mobs too, so it helps less.

  ```
  VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
      --rendering-driver vulkan --fixed-fps 60 --resolution 960x540 res://tools/world/levels/mob_contrast.tscn -- \
      res://scenes/zones/act3/doirewood.tscn docs/world/levels/act3/doirewood/mob_contrast.json
  ```

  It takes about 5 seconds a pack, and 20 for the hero (`--hero`; `--lit` waits only until his light has come to rest): he is read facing four ways and the worst is kept, because his lit and his dark side differ by up to 8 (#291). Keep `--fixed-fps 60`, or his pose depends on how busy the machine is. Two runs agree within about 0.5, and within 1 beside a fire. Reports without `facings` are from before this and saw one side only. Add a comma list of ids to measure only those, or a share like `2/4` to split a run over four processes and merge the parts.
- **So must the hero (#214).** Add `--hero` to the same command, with `hero_contrast.json` as the output, and it measures the real player model standing alone at every pack (at the nearest bank, for an ambusher in the water). PROPOSED limits, waiting on Art and Design: a step of at least 8 and 60% of his outline (`MobContrastReport.hero_problems`). His clothes sit at lightness 17 to 35, so ground at 35 or lighter shows him and ground near 25 swallows him. The light he carries (#227) is kept out, so the numbers are for the ground alone. A busy floor hides him even when the numbers pass, so check the still too.
- **And between the fights.** `--hero` also stands him every 10 m along the way through and before every open keeper, stored under `way`; hold a zone to it with `MobContrastReport.way_problems`. A town has no packs, so this is its only check (10 of 18 spots failed in Ballywrack before it), and it found three dark spots in the Wrack Mother's lair that no pack stood on. It is what gave the Drowned Strand its shell-sand way. Those two zones, Dunkeel, Slieve Morne, Barrowdeep, the Ember Mines and all four of Act 4 are held to it. The hero's own light (#227) is held out, so the number is the ground's work alone, as Design's PROPOSED limit for fights asks. Add `--lit` to let his light look, settle and stay on, as in play; Kilfarrow is held to that. Act 4's tests ask for an unlit report (`way_problems(path, spots, true)`, the same on `hero_problems`) and fail a lit one; a zone that does not ask takes either. Lit, keep the ground clear of the lightness where his light switches (about 34 to 38 under a pale shirt): there the number jumps with his pose. The numbers cannot see a rock in front of him: call `ZoneWay.metres_behind_rock` for a cave.
- **And while he runs.** Standing still, his own light has come to rest; a player arrives at a run, 6 m a second, and that light needs about a second to answer new ground. `tools/world/levels/way_run.tscn` runs the real player along the way on the game's clock, stops it every 0.2 s and reads him with the same measure: `-- <zone.tscn> <out.json> <from m> <to m> [--mail] [--back]`, otherwise the same command line as above at `--resolution 400x540`. About a minute for 20 m. Split a long way over several processes and let the parts overlap by 8 m, because each starts with a settled light. No limit is set for it yet, and no report is kept: it is for finding places the ten metre steps miss. In Kilfarrow all 15 standing places passed while he was lost on the road in and on the bridge at a run. Keep neighbouring stretches of the way close in lightness, and darken the one before a lit gate. The Thorn Abbey passed everywhere standing, unlit, and lost him at 21 looks of 183: on a pale way one dark second brings his light on, and then he is as pale as the ground after it. Fill the dip rather than lifting the whole way.
- **In mail too.** `--mail` puts the riveted coif and hauberk on him in both tools. Any place can be read with `name@x@y` in the list, in the layout's coordinates.
- **And no dark gap between two spots.** Ten metres is a long step: one dark patch between two spots wakes the hero's own light, which stays on over the paler ground behind it and hides him there (#452). In the Queen's Rath three dark metres at the farriers' row cost him 35. `way_ground.gd` reads the ground beside and behind him at every metre of the way, without the hero, in about a minute a zone, so run it first and mend what it finds before the long measuring:

  ```
  VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
      --rendering-driver vulkan --fixed-fps 60 --resolution 400x540 res://tools/world/levels/way_ground.tscn -- \
      res://scenes/zones/act4/queens_rath.tscn docs/world/levels/act4/queens_rath/way_ground.json
  ```

  PROPOSED limits, held in all four Act 4 zones (`test_act4_lamps.gd`): never more than 2 m in a row under lightness 38, and at most 5% of the way under 42. Wear the ground paler first (`pale_spots`). Paint has a ceiling, where the setts are as worn as they get; past it only a lamp up the screen from him helps. Lift the whole stretch or none of it: a half-mended one still wakes his light and then hides him on the paler part. One or two dark metres beside a gate's jamb or a fallen wall are the wall behind him, and stay.
- **Between the fights hue may help (PROPOSED by Design on #214).** `colour` in the reports is the CIELAB distance across his outline. On the way, but not at a fight, a step of at least 4 passes when `colour` is at least 8. A warm hero on cold blue setts reads well at a small lightness step. Lay the pale line where he really walks (`city.walked`): the shortest way hugs the walls. Keep pale stone warm, or it reads as snow. Where paint is not enough, light a lamp up the screen from him: it lights the ground behind him, not his front.
- **Keep the pattern on the banks, not on the floor.** The hero and the fight need a calm, paler floor between darker sides. In the Wrack Mother's lair the same columnar rock covers both, and it was unreadable until the floor's tiles were evened out, the column tops went a step darker, and lichen and moss were drawn in patches many columns wide instead of a few spots on each.
- **The ground must hold him.** Call `await ZoneRoute.faults_underfoot(zone, map, layout)` in every zone's test (Act 4: `test_act4_underfoot.gd`). It walks a body his size to the exit, back, and to every pack and keeper, and pushes at every shore and edge. `ZoneRoute.tight_pockets(zone, layout)` finds floor behind props that a dodge can reach and he can leave only through a gap narrower than 1.1 m (or not at all). Thick canes, roots or posts that come down on walkable ground need a collider and an `obstacles` circle, or he stands inside them (`thorn_feet` in the Thorn Abbey). What only arches over the walk must stay out of his body too: `stand_ground.gd` tells a dresser which points of a cane would be inside a hero standing anywhere on the navmesh, so it can throw the cane another way, and `test_no_cane_passes_through_him` checks the built zone. And use `ZoneSight.longest_loss` along the way: the ten metre steps of `hero_contrast.json` stepped over a roof that hid him for 4 m.
- **No pocket behind a prop.** Walking, he never gets behind a boat drawn up near the rocks; a Leap or a Blink can put him there, and he may need many tries to find the gap. `ZoneRoute.tight_pockets(zone, layout)` lists floor that has no way out at least 1.1 m wide (2 to 30 s a zone). Every zone of every act is held to it: `tests/unit/test_act<N>_pockets.gd`, through `tests/support/zone_pockets.gd`; add a new zone to its act's list. Push the prop hard against the rock or move it well clear. The zone's edge and the rim of a pool close a pocket as well as a prop does: Slieve Morne had a peat hag a step from each.
- **Reports go stale on a rebuild.** The draw load and mob contrast reports store one hash of the built scene and its pieces. After any rebuild that changes them, run both tools again or the zone test fails.
- **Walls that open leave clean masonry.** Stone built with `opens = true` uses `section.gdshaderinc`: in front of the hero a wall drops to 1.15 m, and past the opening it climbs back broken stone by stone: a laid face keeps or drops each stone whole, and between the faces stand stepped blocks of core (`broken_core`; dressed jambs and lit panes stop at the same blocks). It is all in the shader, so no zone needs a rebuild for it. A gate the road runs through opens as one piece with a level cut; call `open_as_gate()` on it (`kilfarrow_works.gd`). Never hang a lamp or fire on a part that opens: stand it on its own foot. Act 4 has the same for its city stone: `opens = true` in a `city_landmarks.gd` piece builds it with `city_stone_gate.gdshader`; give each wall a rubble core just under the cut, or the grass inside it shows.
Under the mountain the Oath Gate does the same with `cave_rock_open.gdshader`; iron and cloth hung on it need `section_plain.gdshader`, or they float in the air.
- **Rebuild after changing a shader's default values.** A built zone's `terrain_material.res` keeps its own copy of them, so an edited default does nothing in game until the zone is built again.
- **A light with a projector must cast shadows.** Godot aims the projector with the shadow pass; without one the picture drifts or vanishes depending on what was drawn before.
- **Feet wear a floor pale.** Under a roof there is little light to lift the hero off the floor, and more lamp lifts him too. In Barrowdeep and the Ember Mines `_trodden()` (`dress_barrow.gd`) marks the way through and the open middle of every hall; there the ground goes pale, dry and calm (`UV2` in the ground shader), while wall feet, corners and shores stay dark and patterned. Keep the tint warm: the same lightness in grey reads as snow. A pale floor also needs weaker daylight shafts, or they burn white.
- **No lamp right over a fight.** A lamp a metre from the hero lights him as much as the floor behind him, and he vanishes into it.
- **Cut rock comes from `mine_rock.gd`.** It builds a cave wall out of single blocks along the walk mask's edge, about 30 triangles a block: split on slanting joints for natural rock, or laid in squared courses for masonry. Paint it with `mine_rock.gdshader`. The Ember Mines use it.
- **Drystone walls come from `coast_walls.gd`.** `wall()` lays one along a line with `drystone.gd`, which drops every stone into the lowest gap left by the ones under it, so there are no level courses. House walls, towers and ruins come from `coast_houses.gd`: `_lay_along()` lays the same stones along any outline, straight or round, bedded flat (`upright`), and leaves doors, windows and lintels open (`holes`). Only stones and sides the fixed camera can see are kept, in a `Stones` mesh that casts no shadow; a dark heart behind it casts it, so a laid house costs the lamps less than a flat one did. Check a zone with `LaidStone.faults()` (`tests/support/laid_stone.gd`). The strand and Ballywrack use both, the lair has older walls of its own; Kilfarrow still uses the older `wall()` in `ballywrack_buildings.gd`.
- **Basalt columns come from `basalt_field.gd`.** It cracks the ground into uneven cells that fit each other, so no two columns are alike and a bank never reads as honeycomb, and merges them into one mesh per 16 m. Its second argument, `unevenness`, spreads the widths: 0 for a pavement, 1.2 for a cliff or a brink, where columns of one width read as a palisade. Set `merged` on the `basalt_column` material. All three Act 1 zones use it, through the shared steps in `lair_rock.gd` (`_stand`, `_raise`). `_pave` hands the field to the lair's floor shader, so the paving and the standing rock are the same columns.
- **Rock counts in the view test.** Rock drawn with MultiMesh has no collider, so use `RockSight` (`tests/support/rock_sight.gd`) to test that it does not hide a fight.

## One way through: linear routes, detailed ground (M, 2026-12-21)

M's direction for every combat zone in every act: "some linearity towards the layout, and then having complexity in the detail, and allowing enough mobs per area to make sense, rather than having these sprawling areas that make you backtrack. So I'd like to avoid backtracking for starters."

So a zone is **one route from the entrance to the exit**, and the richness goes into the ground along it, not into side branches.

1. **One route, always forward.** Every clearing, set piece and landmark sits on the way from the entrance to the exit. The hero never walks back over cleared ground to make progress or to reach optional content. The route may bend and fold to fill the bounds, but each step takes the hero further along it.
2. **No dead-end branches.** Optional fights (rares, elites, a reward cache) go on the route instead:
   - a set-piece clearing the route passes through (the elite holds the way on, like a gate fight);
   - an **alcove** off the route no deeper than **15 m** (half a screen), so it is seen and cleared in passing;
   - a **fork that rejoins** further on (gate or breach, ford or bridge). Both arms lead forward, neither dead-ends, and the longer arm is at most about a third longer than the shorter.
3. **Complexity in the detail.** A linear route is not a plain corridor. Vary the width (5 to 9 m lanes, 20 to 60 m clearings, 1.5 to 3 m chokepoints), the height (climbs, drops, steps, banks), the cover (stones, carts, crystals, hags), the crossings (planks, fords, masts), the lanes inside a clearing (islands, ruins and pools that split it into two or three ways across) and the dressing. Every screen of route (about 32 m) has at least one thing to notice: a pack, a landmark, a crossing or a change of ground.
4. **Enough mobs, spread along the route.** A pack every 15 to 30 m of route on average, never more than **45 m** of route without one (up to **60 m** from the player spawn, for a calm start), and **18 to 40 mobs per 100 m** of route. Pack size fits the space: 2 to 4 in a lane, 4 to 8 in a clearing, the big fights in the set-piece clearings. The last stretch before the exit has a fight too.
5. **Elites and rewards guard the route.** An elite stands in a set-piece clearing the hero must cross, never in a side room. A reward sits in an alcove or at the far side of a fight on the route.
6. **The waypoint stays near the middle.** A death respawns the hero at the zone entrance and killed mobs stay dead, so on a linear route the run back to the fight is short, over cleared ground, and the waypoint saves the rest.
7. **Towns are not combat zones.** The act towns are hubs and do not follow these rules.

### The check

`zone_plan.py` measures this from the layout and fails the layout if it breaks a limit. Every limit is PROPOSED until Design signs it off (#211):

| Check | How it is measured | Limit |
| --- | --- | --- |
| Dead ends | For each walkable metre, the extra walking to visit it on the way from the spawn to the exit, halved (a dead end of depth k costs 2k): `(d_spawn + d_exit - route) / 2`. The plan image paints any ground past the limit red | 15 m |
| Packs off the route | The same measure at each pack | 15 m |
| Pack gaps | Each pack's distance along the route; the longest stretch with no pack | 45 m (60 m from the spawn) |
| Mob density | All mobs per 100 m of route | 18 to 40 |
| Sprawl | The largest clear circle that fits on the walkable ground, after pools and field edges are taken out | 36 m across, just over one screen (built zones: 21 to 34 m) |

A zone may set a different limit with a `"linear"` object in its layout (same keys as `LINEAR` in `zone_plan.py`) only with the reason in its `_doc` and Design's sign-off in the PR. The audit of the first four zones against these rules is in [linear-audit.md](linear-audit.md).

`tests/support/zone_route.gd` measures the same on the baked navmesh, where props can close off a pocket that the plan does not know about, and `tests/support/zone_sight.gd` checks that no prop hides a pack (15 % at most) or the hero (4 m of the way at most). Every combat zone's smoke test should call both; Barrowdeep, Slieve Morne and Ember Mines do.

A navmesh only knows what it was told, so walk the zone too. `ZoneRoute.faults_underfoot` does it with a body the size of the hero and says in words what is wrong:

- **He sticks** on the shortest way through or back, or to a pack, the waypoint or a keeper (`where_he_sticks`): a solid prop with no `block` or `obstacles` circle, a rail across a bank, a wall across a bridge.
- **He walks into a pool** from the shore (`holes_in_the_rims`).
- **He leaves the ground** anywhere else round its rim (`ways_off_the_ground`): off a bridge, over a cliff, up a bank.

`ZoneRoute.ground_inside_solids` finds navmesh that runs on inside a solid prop, which can let a dodge carry him out the far side.

Every zone's tests call the first; the three Act 3 zones, Dunkeel, the Drowned Strand and the Wrack Mother's lair call both. PROPOSED for every zone. The invisible walls that hold him are measured from the ground beside them, never from zero: a zone may lie ten metres up or down.

## Linting the level tools

CI lints `scripts` and `tests` only. `tools/world/levels/build_zone.gd` is over gdlint's 1,000-line `max-file-lines` limit (about 1,940 lines with the Act 3 dressing, more on the Act 4 and Act 1 branches), so `gdlint tools/world` fails on it. It is a level tool, not shipped game code, but the studio keeps it, so the plan is to split it by stage (terrain, water, collision and nav, foliage, props, lights and atmosphere, markers) into files under 1,000 lines once the three open zone PRs (126, 135, 137) have merged; splitting it now would make all three conflict. Tracked in issue #143. Everything else in `tools/world` passes `gdlint` and `gdformat --check`.

## Towns

Status: PROPOSED by the Act 4 level agent on 2026-12-25 (the Hospice of the Last Lantern is the first town to be built). Ballywrack, Dunkeel and Kilfarrow can use the same contract; change it by PR.

A town is a hub: no packs, nothing hostile, and exempt from "One way through". A layout with a `town` object is checked as a town instead:

```json
"town": {
  "services": [{"id": "smith", "service": "smith", "pos": [67.2, 49], "face": [73, 51], "open": true, "note": "..."}],
  "folk": [{"id": "f03_pilgrim", "pos": [78.6, 60.4], "face": [81, 66], "pose": "kneel", "role": "pilgrim", "look": "praying_man"}]
}
```

- **Services** are the people and things the hero comes to use: `stash`, `smith`, `vendor`, `respec` and `story` are open on arrival, beside the waypoint. Each marker looks (-Z) at the point in `face`.
- **A town grows as the hero helps it** (story). A service with `"open": false` names who opens it in `unlocked_by`. Its pitch is already built, but cold and dark, so the player sees what is missing.
- **Folk** are the people who make it a place. `pose` is `stand`, `sit` or `kneel`. `cloak` names a wool colour. Where the act has its own people script (Ballywrack: `ballywrack_folk.gd`; Kilfarrow: `kilfarrow_folk.gd`, which adds its own trades to it), `look` picks who it is and what is in their hands, `mantle` changes the colour of their mantle, `"on_settle": true` lifts a seated figure on to a bench (`seat_top` gives another height), and `rope_to` is where a hauled rope ends. Folk, and the keeper of each open service, stand in a hole in the navmesh.
- **One centre.** The waypoint, the story NPC and the brightest light share one court of about one screen (32 x 31 m), so the hero sees most of the town on arriving.
- **Tall buildings stand north and west** of the court, where they hide nothing.

`zone_plan.py` fails a town that breaks one of these:

| Check | Limit |
| --- | --- |
| Packs | none |
| Walk from the waypoint to every service, open or not | 40 m |
| Walk straight through, entrance to exit | 150 m |

A town may set its own with `"limits"` inside `town` (same keys as `TOWN` in `zone_plan.py`), with the reason in its `_doc`.

## Boss zones

Status: PROPOSED by the Act 1 level agent on 2026-12-26 (the Wrack Mother's lair is the first). Change it by PR.

A boss zone is a combat zone, so "One way through" applies. It adds:

- **The arena is a clearing on the route**, named by `"boss_arena": {"pack": id, "clearing": name}`. The builder writes `Markers/BossArena` (group `zone_boss_arena`, meta `pack` and `radii`).
- **The boss is a pack of one with tier `boss`.** No other pack stands inside the arena's radii.
- **The way out opens when the boss dies**: `"exit_opens_after": id` in `markers` becomes the meta `opens_after` on `Markers/Exit`.
- **At least 28 m across**, flat, with solid things only at the edge.
- **The waypoint stands before the arena**, so a death costs a short walk over cleared ground.

## Shared systems still missing (PLACEHOLDER, issue #125)

World & Levels owns these; until they exist, zones carry plain markers:

- Waypoint travel and saving (the waypoint stone is a PLACEHOLDER look; the marker is where the hero arrives).
- Pack spawner that reads `pack_spawn` markers (the preview shows PLACEHOLDER capsules).
- Town services and townsfolk that read `town_service` and `town_folk` markers (the Hospice shows PLACEHOLDER figures, issue #171).
- Boss arenas and locked exits that read `zone_boss_arena` and `opens_after`.
- Zone loading and the entrance/exit transitions.
