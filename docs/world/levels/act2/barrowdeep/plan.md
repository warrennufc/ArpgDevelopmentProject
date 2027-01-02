# Barrowdeep (Act 2, zone 2): level plan

Status: PROPOSED, fifth look pass: the cage store's heaps (2026-12-31). Mob stand-ins, the waypoint stone, slow ground and the interior look are PLACEHOLDER (see the end). Follows the shared zone contract in [../../README.md](../../README.md).

![Barrowdeep top-down plan](plan_layout.png)

The plan image is drawn by code from the layout (`python3 tools/world/levels/zone_plan.py data/world/levels/act2/barrowdeep.json docs/world/levels/act2/barrowdeep/plan_layout.png`). The layout itself is written by `tools/world/levels/layouts/act2_barrowdeep.py`: every number in it is placed by hand.

## References first

- **Concept pack (the target look; it arrives on `main` with PR 129):** view 1, the barrow mouth: the great cairn on its limestone spur, the kerb of long low slabs, clint pavement, the Lamplighter's stakes with cold cages, the court's oak posts and torn black cloth on the portal, one dying fire. View 2, the threshold (PLACEHOLDER, issue #128): the carved stone and the drystone passage.
- **No concept view shows the inside yet.** Everything past the passage is built from the pack's written brief and the real places below, so its look needs Art's eye most.
- **Real places** ([reference file](../../../../art/inspiration/reference/act2-slieve-morne.md)): Loughcrew cairn T (a robbed cairn in a kerb, cells off a small chamber); Newgrange (the carved stone across the way in, stone basins); Drumena souterrain (a dry-walled trench a person can just walk); Dunmore Cave (the dead in the dark, big flowstone); the Burren (clints, a doline with hazel and ferns).
- **Story and bestiary:** Fergal the Unlit's court took the tomb as the back door to Dunkeel, and its Lamplighters store stolen lights there. Roster from `docs/design/creatures/bestiary.md` (PR 50).
- **M's rules:** one way through with no backtracking; dangerous, neither too open nor too small; graphical ambience in every zone, every light from a visible source; orange only for fire; hostile green only for the hostile; telegraph red reserved.

## Size and flow

- Bounds 190 x 436 m. Walkable floor about 8,300 m² (10 % of the bounds).
- One route, 567 m from the entrance to the exit (walking distance on the plan's floor). About 125 m of it is under the open sky before the barrow and 45 m after the lower gate; the rest is underground.
- Heights: 0 m at the spur foot, 3.6 m at the barrow mouth, down to -10 m at the black water, back up to -3.8 m at the valley door.

### Why this shape

The zone goes down, across and out, and never returns. Tight places (2.4 to 3.2 m) and halls (26 to 54 m) take turns, so the hero is never in a corridor for longer than one screen and never in a hall without knowing where it ends. `zone_plan.py` measures 0 dead ends, no ground more than 14 m off the route (limit 15), a widest gap of 41 m between packs (limit 45) and 23 mobs per 100 m (band 18 to 40). The only side spaces are the tomb's two cells, both in view from its chamber. The lake splits the way into two shores that meet again.

Caves are open-topped for the fixed camera: the rock above them is painted black, walls stand only on the far side, and the camera side ends in low rubble.

| # | Space | Size | Height | What happens |
| --- | --- | --- | --- | --- |
| 1 | Spur foot (entrance) | 26 x 22 m | 0 m | The old track from Slieve Morne, a slanting stone, the first cold cage. Wolves wait up the track. |
| 2 | The pavement | 40 x 26 m | 1.8 m | Bare clints with thorn and rowan in the joints. Kerns and wolves, then a Péist from the grikes. |
| 3 | The Lamplighter's road | 6 to 8 m wide | 2.2 to 3.4 m | Cold cages on stakes, one torn down. The first Lamplighters. |
| 4 | Forecourt | 38 x 24 m | 3.6 m | The great cairn, the court's gate in its mouth, the carved threshold stone dragged aside, a dying fire. A rare guard. |
| 5 | Barrow passage | **2.8 m** | 3.6 to 3.0 m | Orthostats either side. Two pairs of eyes in the dark (ambush). |
| 6 | Robbed chamber | 17 x 15 m | 2.8 m | The roof is gone, so daylight falls in. Two cells: a stone basin, and the old dead swept aside. |
| 7 | Souterrain | **2.6 m** | 2.6 to -2.4 m | A dry-walled trench down through the hill, past a small round beehive chamber where the bats roost. The chamber stands open to the camera, so the fight is in view. |
| 8 | Muster hall | 34 x 27 m | -3 m | The hold's hall: pillars for cover, fire basket, thrown table, sparth rack, the constable's banner. Two packs. |
| 9 | Burial gallery | 8 to 9.5 m wide | -3.2 to -5 m | Dead gallowglass on biers, one bier empty. An ambush, then Lamplighters round a stolen light. |
| 10 | The squeeze | **2.4 m** | -5 to -7.5 m | The tightest place in the zone. Bats just before it. |
| 11 | Sinkhole, waypoint and save | 28 x 26 m | -8 m | The roof has fallen in: daylight, snow, hazel and ferns. The one calm place, about 310 m in, with wolves only at its far side. |
| 12 | Bat gallery | 6 to 8 m wide | -8 to -9.3 m | One caged light at the bend, ten bats. |
| 13 | The black water | 54 x 36 m | -10 m | A lake with a shore either side; both hold a pack and meet at the far end, where a Péist waits. |
| 14 | Flowstone stair | 4.5 to 7 m wide | -9.7 to -6.4 m | A climb past a caged light. Bats. |
| 15 | Cage store | 38 x 26 m | -6 m | Racks and heaps of taken lights, nearly all dead. A rare pack of keepers. |
| 16 | Gate ward | 32 x 24 m | -4.8 m | Two fire baskets, spiked barricades. The Dunkeel Warden (elite) holds the way out. |
| 17 | Lower gate | **3.2 m** | -4.4 m | A drystone wall across the cave mouth, its portcullis jammed half up. |
| 18 | Valley door and exit | 30 x 20 m | -4 to -3.8 m | Open sky again, a rare wolf pack, and the road down to **Dunkeel** (exit, `act2_dunkeel`). |

### Chokepoints

Barrow passage 2.8 m, souterrain 2.6 m, the squeeze 2.4 m, lower gate 3.2 m. All four are walked on the navmesh in `tests/unit/test_zone_barrowdeep.gd`.

## Packs (26 packs, 130 mobs)

| # | Where | Roster | Count | Tier | Why here |
| --- | --- | --- | --- | --- | --- |
| 1 | Track above the spur foot | grey_wolf | 5 | normal | Followed the hero down from the pass. |
| 2 | Pavement, near side | cairn_kern + grey_wolf | 6 | normal | Kerns throw across the open clints. |
| 3 | Pavement, far side | barrow_peist | 1 | ambusher | Fixed burrow in a grike. |
| 4 | Lamplighter's road | lamplighter + unlit_gallowglass | 4 | normal | They put these lights out. |
| 5 | Forecourt | unlit_gallowglass + cairn_kern | 6 | rare | The guard on the barrow mouth. |
| 6 | Barrow passage | unlit_gallowglass | 2 | ambusher | Eyes in the dark. |
| 7 | Robbed chamber | lamplighter + unlit_gallowglass | 5 | normal | Robbing what is left. |
| 8 | Souterrain, beehive chamber | tunnel_bats | 8 | normal | The roost, in the one place the trench widens. |
| 9 | Muster hall, west | unlit_gallowglass + cairn_kern | 6 | normal | Between the pillars. |
| 10 | Muster hall, east | unlit_gallowglass | 5 | rare | The constable's own guard. |
| 11 | Burial gallery | unlit_gallowglass | 3 | ambusher | They get up among the biers. |
| 12 | Burial gallery, far end | lamplighter + unlit_gallowglass | 5 | normal | Round the stolen light. |
| 13 | Before the squeeze | tunnel_bats | 8 | normal | Drives the hero into the gap. |
| 14 | Sinkhole, far side | grey_wolf + cairn_kern | 5 | normal | Came in by the fallen roof. |
| 15 | Bat gallery | tunnel_bats | 10 | normal | The roost. |
| 16 | South shore | unlit_gallowglass + cairn_kern | 6 | normal | Holds one way round the water. |
| 17 | North shore | lamplighter + unlit_gallowglass | 5 | normal | Holds the other. |
| 18 | Where the shores meet | barrow_peist | 1 | ambusher | Soft silt; no shore avoids it. |
| 19 | Flowstone stair | tunnel_bats | 8 | normal | Above the climb. |
| 20 | Cage store, near end | lamplighter | 4 | normal | Tending the racks. |
| 21 | Cage store, far end | lamplighter + unlit_gallowglass | 6 | rare | The store's keepers. |
| 22 | Gate road | unlit_gallowglass + cairn_kern | 5 | normal | Outer picket of the ward. |
| 23 | Gate ward | unlit_gallowglass | 4 | normal | The ward's watch. |
| 24 | Before the lower gate | dunkeel_warden | 1 | elite | Hold gates are the Warden's habitat. |
| 25 | Past the lower gate | cairn_kern + unlit_gallowglass | 5 | normal | Holding the gate from the far side. |
| 26 | Valley door | grey_wolf | 6 | rare | The last fight before the exit. |

## Lighting and weather

Outside it is later than on Slieve Morne: snow, dusk, no fire but one. Frost climate (`data/climate/frost.tres`) covers the zone; the caves have their own boxes at a higher priority (`data/climate/cave.tres`).

Underground there is no sky light. A shadow-only roof keeps the sun out, reflection probes give each cave a low, cold ambient colour, and daylight falls in five places: the robbed chamber and the sinkhole (open holes), and cracks over the muster hall, the north shore and the gate ward. Each shaft carries dust or drips. Every other light has a source on the spot: fire baskets, the Lamplighters' caged lights, the dying fire outside two hung lamps (muster hall, the squeeze) and the waypoint ember (PLACEHOLDER). The test fails if a light has no source near it. Orange appears only in flame.

## Look pass

What changed after QA's review and why, with the first build on the left:

![Before and after](before_after.jpg)

![Concept beside game](concept_vs_game.jpg)

- **Fights in view.** The souterrain bats stood behind the trench wall (67 % of each body hidden) and part of pack 6 behind the passage stones (26 %). Both moved, and the uprights on the camera side are now kerb height. `tests/support/zone_sight.gd` measures every pack: the worst is now 10 % (limit 15 %).
- **Cairn and pavement.** Rounded grey field stones and irregular limestone clints replace the pale sharp blocks and the square slabs.
- **Cave floors.** Drying, cracked mud, pebbles, puddles, rimstone pools, duckboards, bat roosts and the garrison's litter break up the wide floors.
- **Rock.** Flowstone on the walls, softer seepage, a proper brow where the hill meets the dark beside the souterrain, shore stones in clusters instead of a string.
- **Air.** Snow falls only under open sky.

- **Readable fights (2026-12-27).** The real hero was measured at every fight (#214): 18 of 26 were under the limit. The way through and the open middle of every hall are now trodden pale with limestone dust, the flagstones and duckboards are worn to match, the sinkhole has more lying snow, and the Lamplighter's road is dry grit. Corners, wall feet and shores stay dark. [mob_contrast.json](mob_contrast.json) and [hero_contrast.json](hero_contrast.json) hold every fight.

![Before and after: lamp road, muster hall, north shore, cage store](readable_before_after.jpg)

- **Finding the hero between the fights (2026-12-27).** Measured every 10 m of the way with his own light held out, 17 of 57 spots were under the limit: along the walls, in the squeeze and beside the black lake. The line he really walks is now worn pale, the wall beside it is rubbed to hand height, and pale limestone shows under the lake's edge. The first shelf was a white glare with torn edges, and the second showed the water's square cells as a sawtooth; now the ground draws the shoreline. A dark crust in the floor shader also lay across the trodden line; it is worn off there.

![Before and after: finding the hero](found_before_after.jpg)

The dressing is placed by hand in the layout's `cave` block (see the README table).

## The caves' rock (2026-12-29)

The walls were smooth curtains with a painted stone pattern, floors ended in a line of loose cubes, and the paving, rimstone and boat read as simple shapes. The rock is now modelled from what limestone does in the two real caves this zone is built on.

![Before and after: the caves' rock and floors](rock_before_after.jpg)

![Concept beside game](rock_concept_vs_game.jpg)

- **Walls** (`barrow_rock.gd`): beds of uneven thickness that step in and out, joints that break them, a dark overhang at the top, and flowstone poured down only where the wall leans out. `limestone.gdshader` draws grain, damp and the pale band rubbed at hand height.
- **The floor's near edge:** a low broken lip of the same rock instead of loose cubes. The zone test holds it low, so it never hides a fight.
- **Floors** (`barrow_floor.gd`): rimstone terraces that hold clear water, uneven worn flags in the muster hall, fallen beds and scree at wall feet, and a hewn oak boat by the lake.
- **The way out:** a spur of the hill threw its shadow across the exit road, where the hero showed only 58% of his outline (QA on PR 305). The spur is lower and further off, and the road lies in light.
- **References:** Dunmore Cave (bedded walls, flowstone sheets, rimstone), the Burren (clints and stepped beds), Drumena souterrain (rough paving), Irish logboats, and the concept's own limestone slabs.

## Lanterns, boulders and light fights (2026-12-30)

![Before and after: cage store, entrance boulders, bat gallery, the Dunkeel Warden, forecourt](lanterns_before_after.jpg)

- **The cage store's heaps** were wire tangles. They are now dead horn lanterns (`barrow_lantern.gd`): a turned base and cap, bars, and dull horn panes, some split or gone, thrown in low heaps with strays round them (each heap has its own shape since the next pass). The racks carry the same lanterns. References: medieval lanterns glazed with scraped cow horn, and the concept pack's caged lights.
- **Boulders above ground** wore their snow as a cut-on cap. They now use the mountain's own boulder and rock shader, where snow lies only on what faces up.
- **The heavy cave fights draw less than half as much.** A moving character makes every lamp near him draw its shadows again on each frame. Each lamp was drawing the unseen roof of the whole zone and every rimstone pool in it. Lamps now leave the roof out but keep its hanging sides, cut into 40 m pieces, so their light still ends at their own cave. Rimstone is one mesh per terrace and throws no shadow, and dripstone and rubble throw the shadow of a much lighter shape.
- **Finding the hero.** Five fights sat just over the limit of 8. Their floor is now trodden palest of all (`worn_spots` in the layout). Worst of four facings, his own light held out:

| Fight | Before | After |
| --- | --- | --- |
| Bat gallery | 8.4 | 14.5 |
| Dunkeel Warden | 8.4 | 15.1 |
| Forecourt | 8.6 | 24.5 |
| Burial gallery, far end | 9.3 | 15.2 |
| South shore | 9.3 | 11.0 |

The weakest spot in the zone is now 10.4, at 330 m on the way. The weakest enemy pack is 20.5, at the sinkhole.

## Five heaps, five stories (2026-12-31)

The Game Director's note on PR 386: the lantern heaps are all the same round size. Each heap in the cage store now shows a different moment of the Lamplighters' work (the reasons are PROPOSED, for Story to confirm):

| Heap | What it shows |
| --- | --- |
| By the store's west wall | An ordinary heap, tipped out and left |
| Under the far rack | A bank slid down against the rock, highest at the wall |
| By the near side | Trodden: crushed flat and scattered in a long smear by something heavy |
| Beside it | Five rows of four, still standing, one knocked over: the part that was counted |
| By the plank walk | A rack that broke under its load, one trestle still up |

![Before and after: the cage store](heaps_before_after.jpg)

The heaps moved a little. Each is solid under all of its lanterns, and the two on the near side now lie across the store, so there is one short way through and not two that are nearly equal. Route, packs and lights are the same. `test_barrowdeep_store` holds that no two heaps are alike, that each is solid, and that no path runs through one. The kinds are set in the layout (`cage_heaps`).

Measured again after the rebuild. The hero's weakest spot is 10.7, at 330 m (10.7 before, limit 8), and the weakest pack 20.5, at the sinkhole. The heaviest view is still the forecourt: 1.32 million triangles at rest and 2.20 million in a full fight. The cage store itself is 0.28 million at rest and 1.41 in a full fight.

## The ways below ours (2027-01-01)

Below the cage store, and along every cave, the picture went flat black past the floor's near edge. Now beds of limestone step down from it in broken ledges, each darker than the last, with thin dust over them, as in the Ember Mines (`cave_depths.gd`; the plan of the mines tells how). The pale broken lip stays the edge a player reads: no stone lies within 2.6 m of the floor or in front of it, and `test_act2_depths` holds that.

Four caged lamps burn on ways below ours, where no road goes: at the souterrain's foot, under the squeeze, below the bat gallery and under the flowstone stair. Their story is PROPOSED, for Story: the hold's dead still walk down there.

![Before and after: past the floor's edge](depths_before_after.jpg)

Measured again: the hero passes at all 83 spots, the weakest still 10.7, at 330 m (limit 8), and the weakest pack is still 20.5, at the sinkhole. The heaviest view is unchanged: the forecourt, 1.32 million triangles at rest and 2.20 in a full fight.

## Rock, not bricks (2027-01-01)

QA's note on the step above: the ledges read as rows of blocks, and the dust ended in a hard line at the souterrain's foot. References: limestone brinks in the Burren and the sea cliffs of Ailladie. Each ledge is now one unbroken rib, broken back stone by stone, with long beds and split stones fallen on it; the dust thins out before a wall or a hill covers it; each lamp below stands on a ledge of its own. The plan of the Ember Mines tells what the review found.

![Before and after: the ledges](ledges_before_after.jpg)

Measured again: the hero passes at all 83 spots in the worst of four facings, the weakest still 10.7, at 330 m (limit 8), and the weakest pack is still 20.5, at the sinkhole. The heaviest view is the forecourt as before: 1.32 million triangles at rest (limit 1.4) and 2.20 in a full fight (limit 2.5).

The hero was also run through the whole zone and read every 0.2 s (`way_run` of #442, with the new light of #447): he is under the limit of 8 in 44 of 458 looks. Most lie at 118 to 127 m and 172 to 200 m, where his own light stays on over middling ground and makes him as light as the floor (#452, for Art). With the light off he still falls short for a step or two at 36 m and 115 m (something stands before him), and at 355 to 371 m and 393 m (the floor is as dark as he is). Those are for the next pass here.

## Ledges that fall away into the dark (2027-01-02)

#458: a flat black shape with a sharp curved edge lay beside the drystone wall, near (74, 148). In the same pass, the ledges under the floor, lit evenly along their tops, looked like a row of full sacks, and a birch over the sinkhole ended in a bare pale pole.

- **The black shape** was the dark over a cave wall, which ran 5.5 m back and ended on paler rock. Toward its back edge it now takes on the colour of the hill behind (`BEHIND` in `barrow_rock.gd`).
- **The birches** are now Slieve Morne's, with twigs to the top.
- **The ledges** are uneven slabs with splits and bites out of them (`cave_ledge_lines.gd`), and much darker on top, so the eye stays on the floor. References: limestone pavement and its grikes in the Burren.
- They cost less: 81,918 triangles before, 70,928 now.

![Before and after: the black wedge, the squeeze](wedge_before_after.jpg)

Measured again: the hero passes at all 83 spots in the worst of four facings, the weakest 10.5, at 330 m (limit 8), and the weakest pack is 25.3, at the Dunkeel Warden (limit 5). The heaviest view is still the forecourt: 1.32 million triangles at rest (limit 1.4) and 2.20 in a full fight (limit 2.5). These are the first numbers read from the painted picture (#465), so they are not to be compared with the older ones.

## Performance

2026-12-30, full fight (the hero and 40 moving stand-ins of 10,000 triangles, limits 2.5 million triangles and 1,500 draw calls, PLACEHOLDER, #363), from `zone_load.gd` at its standard size:

| View | Before | After |
| --- | --- | --- |
| Bat gallery | 3.53 M | 1.44 M |
| South shore | 3.43 M | 1.33 M |
| North shore | 3.39 M | 1.37 M |
| Cage store | 3.08 M | 1.41 M |
| Flowstone stair | 2.53 M | 1.23 M |
| Heaviest in the zone | 3.53 M | 2.20 M (forecourt) |

At rest, the heaviest view fell from 1.73 million (north shore, which was over the 1.4 million limit) to 1.32 (forecourt). The zone test now holds the fight numbers too.


2026-12-29: the finer cave walls first took the north shore to 2.07 million triangles, because every lamp drew them again for its shadow. Lamps now cast a coarse stand-in set just inside the rock (`Shade_*`); that view is 0.95 million and the forecourt, at 1.35, is still the heaviest.

The pass before it, measured with `zone_load.gd`, shadows included ([draw_load.json](draw_load.json), held by the zone test): the pavement went from 6.35 to 1.26 million triangles, the entrance from 4.52 to 1.28, and the heaviest view is now the forecourt at 1.33. The limit is 1.4 million (PROPOSED). How: grass and heather in 8 m patches, two triangles a blade, nothing planted that the camera never sees, one sun shadow split, and cairn stones that cast the shadow of a much lighter mesh.

![Before and after: cairn, pavement, muster hall, north shore, gate ward](load_before_after.jpg)

The daylight shafts must cast shadows. Godot aims a light projector with the shadow pass, so three of the five shafts used to wander or go out depending on which way the hero came. A test now guards this.

Terrain in 40 m chunks, foliage as one MultiMesh per kind per patch, cave walls in one mesh per chunk, six reflection probes captured once, five shadowed or projected daylight spots. Frame rate cannot be measured in the cloud renderer; a profiling pass on the minimum-spec PC is still needed.

## The ground holds the hero (2026-12-27)

The invisible wall round the black water stood at sea level, ten metres over the hero's head, so he could walk into the lake at 319 of the spots tried round its shore (#262). The wall now stands on the shore itself. The zone test now walks a body the size of the hero to the exit and back, to every pack, and out at every half metre of the rim (`ZoneRoute.faults_underfoot`).

![Before and after: the shore of the black water](shore_before_after.jpg)

The path also ran on inside the waypoint stone (seven spots), where a dodge could have left him stuck. It now goes round, and the test looks for any walkable ground inside something solid (2026-12-28).

## Shared systems still missing (PLACEHOLDER)

- Waypoint travel and saving, pack spawner, zone loading: issue #125.
- Slow tall grass: beds are placed outside only, and nothing reads them yet: issue #141.

## Known gaps

Tracked in issue #165.

- No concept art of any interior, so the caves have no agreed target look.
- Mobs, hero and waypoint stone are the shared stand-ins.
- 60 fps at 1080p on the minimum-spec PC is not measured.
- Above ground the light is still flatter than the concept.
- The forecourt, at rest, is close to the 1.4 million triangle limit: measure again after any planting there.
- Beside the steep sides of the caves the dark is still nearly empty, with only dust in it. At the souterrain's foot the dust ends in a faint hard line behind the hill.
- The ledges below the floor are now very dark: on a dim screen they may not be seen at all.
- The small cairns are plainer than the great one.
- Bats fly in the bestiary; here they are capsules on the ground like every other stand-in.
