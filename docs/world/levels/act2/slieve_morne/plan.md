# Slieve Morne (Act 2, zone 1): level plan

Status: PROPOSED, second build: re-laid as one way through (M, 2026-12-21) with a full look pass. Mob stand-ins, waypoint stone and slow ground are still PLACEHOLDER (see the end). Follows the shared zone contract in [../../README.md](../../README.md).

![Slieve Morne top-down plan](plan_layout.png)

The plan image is drawn by code from the layout (`python3 tools/world/levels/zone_plan.py data/world/levels/act2/slieve_morne.json docs/world/levels/act2/slieve_morne/plan_layout.png`). The layout itself is written by `tools/world/levels/layouts/act2_slieve_morne.py`: every number in it is placed by hand, the script only expands the repeated hags, erratics and standing trees into navmesh holes.

## References first

- **Concept packs (the target look; the pack folders arrive on `main` with their PRs 93 and 112):** [2026-12-20 the road to the Gap](../../../../art/inspiration/2026-12-20-act2-slieve-morne-the-gap/) (PR 93): the drove road up a glacial valley, road cairns, erratics, the booley hut with a peat fire, the gallowglass grave cairn with his sparth and ravens, the standing stone, the turf cutting with footed sods, clamp and slide-car. [2026-12-21 the cold beacon](../../../../art/inspiration/2026-12-21-act2-slieve-morne-cold-beacon/) (PR 112): the col as a maze of 1.2 m peat hags with snow lanes, the squat beacon tower with a cold cresset, the fuel crib never lit, the roofless watch hut with Sluagh eyes, the toll wall and broken gate, the birch grove under the west shoulder, pines, chest-high purple moor-grass, and the dead pony on the north lip above the way down to Barrowdeep.
- **Real places** ([reference file](../../../../art/inspiration/reference/act2-slieve-morne.md)): Hare's Gap and the Brandy Pad in the Mournes (a col between granite tops reached up a U-shaped valley floored with bog); the Wicklow Gap and St Kevin's Way (a medieval road over blanket bog); Moyry Castle in the Moyry Pass (one squat tower holds a pass, with a wall across the way); eroded peat hags on Mourne cols.
- **Story and bestiary:** project memory story.md (Act 2 is the Gallowglass homecoming; Fergal the Unlit's court holds the passes; the beacons are cold) and the Act 2 roster in `docs/design/creatures/bestiary.md` (PR 50): Grey Wolf (open passes), Cairn Kern (fixed perches), Lamplighter (barrow mouths, dark holds), Unlit Gallowglass, Barrow Péist (fixed burrow points, snow furrow), Wild Goat (cliff paths, sets off rockfalls), the Púca (valley arena, 20 m lane), Cailleach's Daughter (summit arena).
- **M's rules:** dangerous zones, neither too open nor too small; Act 2 denser, more trees, tall grass that slows the hero (2026-12-21 07:19); graphical ambience in every zone (water reflection, particles, grading and AO, every light from a visible source); orange only for fire; hostile green only for the hostile; telegraph red reserved.

- **M's zone layout rule (2026-12-21 14:16, wins over everything else):** one route, complexity in the detail, mobs spread along it, no backtracking and no sprawling areas.

Qualities matched: one long climb to a single goal (the cold beacon on the Gap); deep straw-gold and rust moor grass over dark peat, with a muddy, stony road through it; a round drystone tower; black cut peat faces under a torn turf lip; a col that is a maze, not a lawn; snow in the hollows and on the shoulders while the floor stays straw and brown; people's traces (turf cutters, herders) and the dead (the gallowglass).

## Size and flow

- Bounds 216 x 372 m. Walkable floor about 8,600 m² (11 % of the bounds, about 16 m² per metre of route); the rest is granite shoulders, moraine and heather banks with at least 20 m of land past every walkable edge so the camera never sees the void.
- One route, 546 m from the spawn to the exit (walking distance on the plan's floor), about seventeen screens at the fixed camera (one screen shows about 32 x 31 m).
- Climb: the road starts at 0 m, goes up through the valley to 6 m at the grove, up the goat path to the summit shoulder at 12 m, then down to the col at 9 m and up to the knoll at 10.6 m.

### Why this shape

The first build (PR 142) had one main road and four dead ends, the deepest 103 m, with 11 of its 22 packs off the route. Now every clearing is on the road: the hero walks **through** the turf cutting, the green, the erratic field, the grove and the summit arena to get to the col. `zone_plan.py` measures 0 dead ends, no ground more than 15 m off the route, no pack off the route, a widest gap of 39 m between packs and 20 mobs per 100 m. The variety is in the ground along the way: three chokepoints, lanes between hags and round boulders, birches to weave through, a climb and a drop, a peat pool, tall grass. The one thing beside the road is the watch hut's yard, an alcove 11 m deep that opens straight off the knoll.

| # | Space | Size | Height | What happens |
| --- | --- | --- | --- | --- |
| 1 | Entrance and road foot | 30 x 24 m | 0 m | Hero arrives on the drove road from the lowlands; two carved march stones with the court's toll pole thrown across them (PROPOSED for Story), the first road cairn and a boulder; the first wolf pack waits up the road. |
| 2 | Turf cutting | 34 x 24 m | 0.4 m | The road runs through the cutting: the black cut bank on the north rim with the sléan left in it, footed sods, the turf clamp, a peat pool, the slide-car. A Barrow Péist erupts by the pool; the pack leader wolf (rare) stands at the way out. |
| 3 | Booley green, waypoint and save | 40 x 30 m | 1.5 m | The booley hut with peat fire light in its door, the gallowglass grave cairn (sparth, madder strip, bascinet, ravens), the standing stone. Packs only at the green's north edge and far end. |
| 4 | Erratic field | 44 x 30 m | 2.2 m | Granite erratics as cover, goats (neutral), wolves, then the Púca (elite) with a clear 20 m lane for its charge along the hero's way on. |
| 5 | Moraine road and neck | road 5 to 7 m, neck **3 m** | 2.3 to 5.8 m | Cairn Kerns on the moraine, then the road squeezes between banks: three Unlit Gallowglass wait just past the neck. |
| 6 | Birch grove | 32 x 26 m | 6 m | Twelve standing birches and rowans to weave through, a Cairn Kern camp fire, wolves, a Péist burrow, purple moor-grass beds. |
| 7 | Goat path | 2.6 to 5 m (chokepoint **2.6 m**) | 6.2 to 11.7 m | A narrow climb between rock faces with goats on it and kerns at the top. |
| 8 | Summit shoulder | 28 x 22 m | 12 m | Cailleach's Daughter (elite) holds the way on beside her frozen standing stone (pale blue frost light). |
| 9 | The way down | 4.5 to 6 m | 12 to 9 m | A rocky descent to the col, wolves coming up it. |
| 10 | The col | 52 x 35 m | 9 m | Nine peat hags (1.3 m high) make lanes 4 to 8 m wide; snow drifts in their lee; low mist; a long bog pool on the south rim; wolves, kerns, a picket of Unlit Gallowglass and a Péist. |
| 11 | Beacon knoll and watch hut | 30 x 22 m + 14 x 12 m yard | 10.6 m | The round beacon tower (8.6 m walls, cold cresset, black pennon), the fuel crib never lit; a rare Lamplighter pack. Two Unlit Gallowglass wait in the dark in the hut's door (ambush). |
| 12 | Toll wall gate | **3.2 m** gate | 10.3 m | The toll wall runs from shoulder to shoulder; the only way through is the gate, its leaf thrown down on the road, a guttering lantern on the post. A gallowglass and kern pack holds the far side. |
| 13 | North lip and exit | 36 x 22 m | 10 m | The dead pony and spilled turf, a rare wolf pack (6), then the road goes down past a cairn to **Barrowdeep** (exit, `act2_barrowdeep`). |

### Chokepoints

1. Moraine neck, 3 m (plan 143, 146).
2. Goat path, 2.6 m (plan 54, 194).
3. Toll gate, 3.2 m (plan 160, 264), the only way off the knoll; tested in `tests/unit/test_zone_slieve_morne.gd`.

### Density (M: Act 2 denser, more trees, tall grass)

- 380 trees, 236 of them within 12 m of the walk: about 43 per 100 m of route. 30 stand on the floor itself with a trunk to walk round (`standing_trees` in the layout); 12 of those make the birch grove.
- 16 beds of chest-high purple moor grass (`tall_grass`, slow ground, #141), knee-high tussocks along every verge, shin-high grass on the fighting floor so a mob is never hidden by it.
- Trees stand on the far side and the flanks of the route: the builder drops any tree whose crown would cover walkable floor from the camera. Measured with Doirewood's cover tool (`foliage_cover.gd`, PR 144) at 50 points along the route: worst 14 % of the fight ellipse, 18 % of the bottom third and 16 % of the frame; medians 1 %, 3 % and 4 %. The PROPOSED limits there are 15, 50 and 35 %.

## Packs (27 packs, 108 mobs)

| # | Where | Roster | Count | Tier | Why here (bestiary habitat) |
| --- | --- | --- | --- | --- | --- |
| 1 | Road below the cutting | grey_wolf | 5 | normal | Wolves follow the road up from the lowlands (open passes). |
| 2 | Turf cutting, near end | cairn_kern + grey_wolf | 6 | normal | Kerns hold the near end of the cutting and throw down the road. |
| 3 | Turf cutting, by the pool | barrow_peist | 1 | ambusher | Fixed burrow point in the soft cut-over by the pool. |
| 4 | Turf cutting, by the slide-car | grey_wolf | 4 | rare | Pack leader (spiked collar) at the pony's load. |
| 5 | Road round to the green | cairn_kern | 4 | normal | Road perch below the green. |
| 6 | Green, north edge | grey_wolf + lamplighter | 4 | normal | First Lamplighter: the court's dead keep the herders' green dark. |
| 7 | Green, east end | cairn_kern + grey_wolf | 6 | normal | The gap between the green and the erratics. |
| 8 | Erratic field, near end | wild_goat | 3 | neutral | Goats on the rocks (set off placed rockfalls later). |
| 9 | Erratic field | grey_wolf | 6 | normal | Open bog between erratics. |
| 10 | Erratic field, far end | puca | 1 | elite | Valley arena: its 20 m charge lane lies across the hero's way on. |
| 11 | Moraine road | cairn_kern + grey_wolf | 5 | normal | Perched on the moraine as the road climbs. |
| 12 | Past the moraine neck | unlit_gallowglass | 3 | normal | Bruisers holding the neck. |
| 13 | Road into the grove | cairn_kern + grey_wolf | 5 | normal | The road into the birches. |
| 14 | Birch grove | grey_wolf | 6 | normal | Den under the birches. |
| 15 | Birch grove, west edge | barrow_peist | 1 | ambusher | Burrow at the grove's far edge. |
| 16 | Goat path | wild_goat | 2 | neutral | Cliff path. |
| 17 | Top of the goat path | cairn_kern | 3 | normal | Kerns above the narrowest stretch of the goat path. |
| 18 | Summit shoulder | cailleachs_daughter | 1 | elite | Summit arena (bestiary): she holds the only way on. |
| 19 | Way down to the col | grey_wolf | 5 | normal | Wolves on the way down, uphill of the hero's exit. |
| 20 | Col, west lanes | grey_wolf | 6 | normal | Flanking in the snow lanes. |
| 21 | Col, south lanes | grey_wolf + cairn_kern | 6 | normal | Kern on a hag throws while wolves flank. |
| 22 | Col, north lane | barrow_peist | 1 | ambusher | Snow furrow trail across the col. |
| 23 | Col, east lanes | unlit_gallowglass + cairn_kern | 6 | normal | The court's outer picket below the beacon. |
| 24 | Beacon knoll | lamplighter + unlit_gallowglass | 5 | rare | The court's watch at the cold beacon. |
| 25 | Watch hut door | unlit_gallowglass | 2 | ambusher | The green eyes in the doorway, 11 m off the road. |
| 26 | North of the toll gate | unlit_gallowglass + cairn_kern | 5 | normal | Holding the gate from the far side. |
| 27 | North lip | grey_wolf | 6 | rare | The pack that killed the pony; the last fight before the exit. |

Tunnel Bats and the Dunkeel Warden are left for Barrowdeep and Dunkeel (their habitats are tunnels and hold gates).

## Lighting and weather

Frost climate (`data/climate/frost.tres`, cold breath on). A late winter afternoon in a snow shower: cold blue-grey overcast, a weak low sun from the south-west, low cloud on the shoulders. Snowfall is one GPU emitter per 40 m chunk that holds floor. Every light has a visible source: the booley hut's peat fire (in its door), the kern camp fire, the kerns' watch fire at the head of the goat path (PROPOSED for Story), the guttering lantern on the toll gate post, the waypoint ember (PLACEHOLDER) and the pale blue frost light in the Cailleach's Daughter's frozen stone. The beacon is cold on purpose: relighting it is the act's goal. Orange appears only in fires; hostile green only in the watch hut's Sluagh eyes.

## Readable fights

The hero and the mobs are measured at every fight ([hero_contrast.json](hero_contrast.json), [mob_contrast.json](mob_contrast.json)) and the zone test holds both (#214). Only the turf cutting was under the limit for the hero. The crown of the drove road is now trodden grit between the ruts, and the cutting's floor is dry brown peat where people walk; the cut banks stay black.

He is also measured every 10 m between the fights, with his own light held out: 7 of 53 spots were under the limit, where the path leaves the road to cut a bend. A line of dry grit now crosses those bends, clear of stones and tufts. A boulder fills the pocket of ground that no path reached (#236).

![Before and after: finding the hero](found_before_after.jpg)

## Performance

Measured with `zone_load.gd`, shadows included ([draw_load.json](draw_load.json), held by the zone test): the heaviest view is the moraine neck at 1.16 million triangles and 250 draw calls, against limits of 1.4 million and 1,100 (PROPOSED). With the hero and 40 stand-ins fighting, the heaviest is the booley green waypoint at 2.14 million triangles (PLACEHOLDER limit 2.5 million, #363). The pictures below are from the pass that brought it down from 5.58 million; the look pass after it kept it there.

![Before and after the drawing-load pass: turf cutting, booley green, birch grove, toll gate](load_before_after.jpg)

Terrain in 40 m chunks; foliage and trees as one MultiMesh per kind, in 8 m patches for grass and other heavy plants, so the camera culls what it cannot see; tree crowns cast no shadows (trunks and limbs do); props are a few hundred triangles to a few thousand (the beacon tower is the largest: several hundred stone blocks in one mesh); one shadowed light per area. fps cannot be measured in the cloud renderer (lavapipe); a profiling pass on the minimum-spec PC is still needed (see gaps).

## The ground holds the hero (2026-12-27)

The rim of the col's bog pool stood at sea level, metres under the hero's feet, so he could walk into it at 62 of the spots tried (#262). The wall now stands on the shore itself. The zone test now walks a body the size of the hero to the exit and back, to every pack, and out at every half metre of the rim (`ZoneRoute.faults_underfoot`).

## The look: granite, turf and weather (2026-12-28)

The route, the packs and the walk mask are unchanged. `dress_slieve.gd` (on top of `dress_mountain.gd`, which Barrowdeep, Dunkeel and the Ember Mines share and which draws them as before) and `slieve_kit.gd` build the pieces; four shaders in `assets/shaders/world/` draw the surfaces. All of it is made in code.

| What | From the references | How |
| --- | --- | --- |
| Rock faces | Mournes granite: big blocks split along joints, a few open cracks, seeps, lichen, snow only on the level tops | `moor_ground.gdshader`: the rock parts into masses, blocks and shattered pieces in the plane of the screen, so no face squeezes them into strokes |
| Tors and boulders | Rounded, stacked granite blocks standing out of the steep ground, snow laid from above | `slieve_kit.gd` `crag`, `boulder`; `moor_rock.gdshader` |
| Ground | Matted dead grass, moss, bare peat, a gritty road with iced puddles in the ruts, snow lying in patches with a melted edge | `moor_ground.gdshader`; the mesh carries colour, wet, snow and tread |
| Trees | Wind-bent birches with black-scarred bark and fine hanging twigs, rowans, open-crowned Scots pines | `broadleaf`, `pine`; `birch_bark`, `pine_spray` shaders |
| Booley hut | The concept's shaggy thatch, roped down over a drystone wall | `_hut_mesh`, `thatch` |
| Toll wall | Drystone in level courses that step up the slope under a cope set on edge | `_toll_courses`, `_toll_post` |
| Peat hags | Undercut black faces, slumped feet, a torn turf crown | `hag` |

High on the mountain the trodden line, and the ground a pack has paced on, is grey with rime. That is how the hero stays easy to find there now that the snow no longer covers the path: his lowest step is 9.1 L* (the limit is 8; three spots fell under it before the rime).

![Before and after: goat path, way down, booley green, birch grove, toll gate](look_before_after.jpg)

## Second look pass: rock in blocks, soft snow (2026-12-28, evening)

QA and both Directors left notes on the last pass. The road, the packs and the walk mask are unchanged; the ground round three solid things is closed off and seven standing trees moved.

| Note | What was wrong | Now |
| --- | --- | --- |
| Snow slopes look like folded cloth | Wind ripples were drawn as long lines, and the relief was read from the screen in 2-pixel steps | Broad soft swells and a dry grain, with the slope worked out from the ground itself |
| Rock beside the goat path pulls into strokes | Blocks were cut along the world's axes; the camera sees that face nearly edge-on and squeezed them about three to one | Blocks are cut along the fixed camera's axes, so they look as wide as they are tall on every face; worn edges, and snow along the tops of the blocks that lean back |
| The hero is hard to find on the shaded goat path | Grey on grey | A kerns' watch fire lights the head of the path behind him |
| Birches stand in front of a fight | A birch stood on the camera's side of the grove's wolves, another by the north lip | Seven trees moved beside or behind; `test_no_tree_covers_a_pack` holds it |
| He could stand inside the waypoint stone and the hut's wall (#236, #273) | The navmesh ran on under them | Closed; `test_no_ground_runs_on_inside_a_solid` holds it. The hut's collider is now as round as its wall |
| The crag test checked nothing | Headless, Godot answers zeros for where a MultiMesh piece stands | It reads the buffer now |

The road's flat dark marks are small lit stones now. The ground shader takes its random numbers from a 256 x 256 table (`moor_grain.res`) instead of working eight hashes out per read, as the Technical Director asked. **That is not a proven saving:** on the cloud's software renderer the ground alone takes the same time as before (383 against 388 ms at the goat path, 326 against 291 ms in the grove, where the road's stones are new). Only a real card can tell (#242).

The hero was measured again at all 27 fights and 53 spots on the way, now at four facings each with the worst one kept (the tool of PR 307), his own light held out. All pass: the weakest is 8.6 L* at 410 m, by the col, against a limit of 8; the spot that measured 9.1 before (190 m) is 11.7.

![Before and after: goat path, way down, birch grove, summit shoulder](blocks_before_after.jpg)

## Third look pass: cliffs that broke, not cliffs that were laid (2026-12-31)

The Game Director's note on PR 321: some cliffs read as laid stone. The blocks were nearly all one size and sat in level rows, like courses in a wall. Only the ground shader changed; the ground's shape, the road, the packs and the pieces are the same.

- **From the references:** Mournes granite parts along a few big joints first. Between them one face stays a whole slab, the next is cut into blocks, and here and there a block has gone to small pieces.
- **Now:** each cliff parts into great masses. Every mass leans its own way and turns its own joints, so no row of blocks runs on past it. Some stay whole, some break into blocks, and some of those blocks are shattered, each to its own size of piece.
- **Joints** are mostly tight. A few between the masses gape, for part of their length, and none is drawn wider than a hand.
- **Water** has left dark streaks down the slabs, and snow lies along the tops of the masses as well as the blocks.

![Before and after: way down, goat path, summit shoulder](cliffs_before_after.jpg)

The hero and the packs were measured again, though nothing moved: his weakest spot is the turf cutting's kerns at 8.6 (8.3 before, limit 8), then the kerns on the road at 11.3 and the col, 410 m, at 11.4. At the turf cutting 61% of his outline shows, just over the limit of 60%. The weakest pack is 22.9. Triangles and draw calls are the same.

The shader's cost on a real graphics card is still unmeasured (#242). It reads one more layer of blocks where a block is shattered, and two fewer layers of noise everywhere on rock.

## The turf cutting, trodden pale (2027-01-01)

The hero's weakest spot in the zone was the fight in the turf cutting: dark peat under him, and dark footed sods half his height all round him.

- **From the references** (the pack's turf cutting): where people cut, turn and carry turf all summer, the ground between the rows is trodden dry and pale, and the sods are footed at the edges of it.
- **Now:** three patches of trodden ground lie under the fights (`worn_spots`), and the sods stand round them.

![Before and after: the turf cutting](turf_before_after.jpg)

Measured again: in that fight the hero went from 8.6 to 21.6 against the ground (limit 8) and from 61% to 91% of his outline showing (limit 60%). The zone's weakest spot is now the kerns on the road at 11.3, with 69% showing. The weakest pack is 25.0, and triangles are the same.

## The landmarks, rebuilt for the picture a player sees (2027-01-02)

The zone's landmarks were the oldest pieces in it: small, grey, and made before the painted picture. Each is now a shape you can name from the game camera, standing where it stood, so the road, the packs and the walk mask are unchanged. The pieces are in `slieve_arrival.gd`, `slieve_beacon.gd`, `slieve_beacon_laid.gd`, `slieve_camps.gd` and `slieve_camps_cold.gd`.

| Landmark | From the references | Now | Triangles |
| --- | --- | --- | --- |
| March stones (new, first screen) | West Highland grave slabs of gallowglass and galleys; march stones on drove roads | Two carved granite slabs bedded in a trodden bank, one cut with a gallowglass, one with his galley, madder rags and small cairns. The court's black toll pole lies thrown across them. The road also runs on out of the picture behind the hero; it used to stop at his heels | 11,823 |
| Gallowglass's grave | The concept's cairn with his sparth and ravens | A leaning sparth with a madder cloth, his bascinet and targe on the stones, two ravens | 7,032 |
| Beacon tower | Moyry Castle: squat, battered, drystone | Laid stone by stone, a dark door under one pale lintel, torn black cloth, the cold cresset | 19,435 |
| Fuel crib | Fuel stacks for hill beacons | A roped stack of split logs, cut ends to the camera, snow on its boards | 2,682 |
| Watch hut | Roofless mountain shielings | Walls of uneven height, fallen roof timbers, the green eyes level in the dark | 8,862 |
| Toll wall and gate | Mournes drystone walls | Courses that follow the slope, two hewn piers, the gate leaf broken off against the eastern one, the toll chain hanging by the western one | 23,082 |
| Frozen stone | Wind-laid rime on summit stones | A menhir burst from inside by ice, and a wave of ice dragged down the wind to the bank; a sparth and a spear are held in it | 10,646 |
| Dead pony | Shaggy Connemara and Highland ponies | One body on its side with its legs folded, creels flung, crows | 5,082 |
| Kern camps | Hide shelters and turf windbreaks | Two different camps: laced hides under the birches, a grown-over turf bank on the windy shoulder; a pot, spears and throwing stones at both | 10,454 and 9,754 |
| Slide-car and turf clamp | Irish slide-cars; thatched turf clamps | The car down on its runners at the end of its ruts, one creel fallen; the clamp under a roped hump of rushes | 1,864 and 3,689 |

A separate review found eight flaws, among them: the march stones stood on the grass like cards, the grave read as a church cross, the ice stood apart from its stone, the tower's door was three shapes, and the gate leaf lay in the road where he walks. All were worked on before the final build.

![Before and after: first screen, grave, frozen stone, dead pony](landmarks_before_after.jpg)

![Before and after: beacon knoll, watch hut, toll gate, turf cutting](beacon_before_after.jpg)

Measured again: the hero passes at all 80 spots in the worst of four facings, his own light held out. In a fight the weakest is 11.4, at the moraine neck (limit 8); on the way it is 7.1, at 410 m, which passes on colour. In the painted picture the kerns on the road had left him at 8.1; the ground there is trodden pale now (24.1). The weakest pack is 16.9 (limit 5). The heaviest view at rest is the moraine neck at 1.18 million triangles and 254 draw calls (limits 1.4 and 1,100), the heaviest fight the booley green at 2.15 million (limit 2.5). These are the first numbers read from the painted picture (#465), so they are not to be compared with the older ones.

## Shared systems still missing (PLACEHOLDER)

- Waypoint travel and saving, pack spawner, zone loading: issue #125 (World & Levels), same as every zone.
- Slow ground: purple moor-grass beds are `Area3D` nodes in group `zone_slow_ground` with `speed_scale = 0.7` and `hides_mobs = true`. Nothing reads them yet: the player controller and the mob AI need to (issue #141).

## Known gaps

- Mobs are capsule stand-ins and the hero is the placeholder capsule; the waypoint stone is the shared PLACEHOLDER (#125).
- Tall grass does not slow anyone yet (#141, Gameplay).
- 60 fps at 1080p on the minimum-spec PC is not measured (#141). The grass is the part to watch: about 40,000 tufts in the zone, culled per 40 m chunk.
- Ravens and crows do not move.
- PROPOSED for Story, not yet agreed: the march stones and the thrown toll pole, the toll chain, the black cloth on the tower, the arms held in the ice.
- The march stones face away from the low sun, so their carving reads by paint more than by light.
- The toll wall is the dearest new piece (23,082 triangles against the 12,000 planned for it).
- The goat path camp's shelter stands half in the crag, and its turf bank is only about a metre from the fire.
- The dead pony is still a little hard to read against the heather, and its snow drift is faint.
- The footed sods in the cutting are all one shape.
- Beside a peat hag at 410 m the hero stands before its black face for a step or two: he passes there on colour, not on lightness.
- There is no far view: the fixed camera never shows the valley, the Gap or the sky that the concept packs are built on.
- Trees do not fade when the hero walks behind them: the camera-side cutaway from PR 144 is not in this branch.
