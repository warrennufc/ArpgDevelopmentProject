# The Ember Mines (Act 2, boss zone): level plan

Status: PROPOSED, first build. The boss, mobs, waypoint stone and arena logic are PLACEHOLDER (issue #185). Follows the shared contract in [../../README.md](../../README.md), including "Boss zones".

![The Ember Mines top-down plan](plan_layout.png)

The image is drawn from the layout by `tools/world/levels/zone_plan.py`. The layout is written by `tools/world/levels/layouts/act2_ember_mines.py`: every number in it is placed by hand.

## References first

- **Story:** Dunkeel's miners dug into the empire's old ember mines and something woke. Fergal the Unlit, a gallowglass giant who eats light, sits in the mountain's heart; the second beacon burns on the summit.
- **Concept view (the target look, PLACEHOLDER):** [the mountain's heart](../../../../art/inspiration/2026-12-26-act2-ember-mines/notes.md).
- **Real places and pictures** ([reference file](../../../../art/inspiration/reference/act2-slieve-morne.md)): Agricola's woodcuts (pit sets, windlass, sorting tables, wheel); the Great Orme (narrow stopes); the Naica crystal cave (leaning prisms bigger than people); the gallowglass on the tomb at Roscommon (the kneeling dead).
- **Bestiary:** `docs/design/creatures/bestiary.md` (PR 50).

## The idea: the ember dies as you go down

The crystal by the door still burns. It fades with depth, and below the wheel road it is black glass: Fergal has eaten it. Two seams at the edge of his hall are the last he has not finished. The living crystal therefore tells the player how close the boss is, without a word.

## Size and flow

- Bounds 194 x 334 m, walkable floor about 5,700 m². One route of 428 m, from 0 m down to -11.6 m and up to -7 m.
- `zone_plan.py`: no dead ends, deepest ground 14 m off the route (limit 15), widest pack gap 35 m (limit 45), 24 mobs per 100 m (band 18 to 40).

| # | Space | Size | Height | What happens |
| --- | --- | --- | --- | --- |
| 1 | Iron door (entrance) | 6 m wide | 0 m | Dunkeel's door shuts behind the hero. One lamp, rails, pit sets. |
| 2 | Last landing | 26 x 20 m | -1.1 m | The miners' bench, windlass and barricade: where they stopped going down. |
| 3 | Tub road | 5.6 to 8 m wide | -1.2 to -2.9 m | Rails, tipped tubs, a living seam. |
| 4 | Sorting floor | 38 x 27 m | -3 m | A great ore heap splits the fight into two ways round. |
| 5 | The stope | **2.8 m** | -3.3 to -6 m | A worked-out vein under stull timbers. Bats. |
| 6 | The sump | 33 x 36 m | -6.1 m | Black water across the whole cave, a drowned wheel, one bridge (**2.8 m**). |
| 7 | Wheel road | 6 to 7 m wide | -6.3 to -7.8 m | The last living crystal. |
| 8 | Harvest hall | 38 x 30 m | -8.4 m | The empire's work: flagstones, six harvest frames, light channels in the floor. |
| 9 | Oath Gate | **3.4 m** | -8.8 m | Squared stone, the Dunkeel Warden (elite) before it. |
| 10 | Last lamp, waypoint and save | 26 x 22 m | -9.5 m | The only calm place, about two thirds in, right before the boss. |
| 11 | Oath road | 6 to 9.5 m wide | -9.8 to -11.4 m | Gallowglass kneeling in two files, and one empty place. |
| 12 | The heart (boss) | 36 x 31 m | -11.6 m | Flat ash over black glass, great dead prisms round the far rim, one shaft of daylight. Nothing solid in the middle. |
| 13 | Sky stair | **4.4 m** | -11.4 to -7.2 m | Up, with bats coming down. |
| 14 | Sky landing (exit) | 17 x 14 m | -7 m | Snow and daylight. Exit to `act3_doirewood`; opens after `p20_fergal`. |

## Packs (21 packs, 101 mobs)

| # | Where | Roster | Count | Tier | Why here |
| --- | --- | --- | --- | --- | --- |
| 1 | Top of the last landing | tunnel_bats | 7 | normal | Roost over the first open floor. |
| 2 | Last landing | unlit_gallowglass + cairn_kern | 5 | normal | The first dead guard. |
| 3 | Tub road | lamplighter + unlit_gallowglass | 4 | normal | They put the road's lights out. |
| 4 | Sorting floor, east | cairn_kern + unlit_gallowglass | 6 | normal | Among the ore. |
| 5 | Sorting floor, north | lamplighter + unlit_gallowglass | 5 | rare | Between the hero and the stope. |
| 6 | Below the ore heap | barrow_peist | 1 | ambusher | Burrowed in the soft spoil. |
| 7 | Mouth of the stope | tunnel_bats | 9 | normal | Tight place, nowhere to sidestep. Lit by a lamp hung on the stull timbers. |
| 8 | Sump, near shore | cairn_kern + unlit_gallowglass | 5 | normal | Holds the bridge foot. |
| 9 | Bridge, far end | unlit_gallowglass | 4 | normal | Waits where the planks end. |
| 10 | Wheel road | tunnel_bats | 8 | normal | The roost by the last living seam. |
| 11 | Wheel road, top | lamplighter + unlit_gallowglass | 4 | normal | Picket for the hall. |
| 12 | Harvest hall, middle | unlit_gallowglass + lamplighter | 6 | rare | Still minding the frames. |
| 13 | Harvest hall, west | cairn_kern | 4 | normal | Throws across the floor. |
| 14 | Harvest hall, east | unlit_gallowglass + cairn_kern | 5 | normal | Closes the other side. |
| 15 | Before the Oath Gate | dunkeel_warden | 1 | elite | Hold gates are the Warden's habitat. |
| 16 | Past the gate | unlit_gallowglass | 4 | normal | Last pack before the waypoint. |
| 17 | Oath road, start | unlit_gallowglass | 5 | ambusher | They get up from among the kneelers. |
| 18 | Oath road, middle | lamplighter + unlit_gallowglass | 6 | rare | Lights going down to be eaten. |
| 19 | Mouth of the heart | unlit_gallowglass | 4 | normal | The marshal's door guard. |
| 20 | The heart | fergal_the_unlit | 1 | boss | The boss. |
| 21 | Sky stair | tunnel_bats | 7 | normal | The way out has a fight too. |

## Lighting

No sun. Every lamp in the layout names the landmark it comes from, and the test fails if it is more than 4 m from it. Fires and cages are warm, living crystal is amber, and daylight falls cold through five cracks with dust or snow in it. Orange stays with fire and ember; nothing burns green; the heart's floor seams are kept dim so they are not mistaken for a red attack telegraph.

## Look-and-fix passes

![Before and after](before_after.jpg)

1. **First stills:** too dark to see the fight; the heart was an empty camouflage-patterned floor; living crystal read as lava; the wheel was off screen; the stair read as a ladder. Raised the ambient light, brought the prisms to the arena's rim, moved the wheel, overlapped the treads, hung two cages on the oath road.
2. **Second stills:** prisms read as brown logs, the floor was blotchy, the gate was lost in the dark. Gave each crystal face its own tone, wrote a mine floor shader (chips, grit, combed ash), laid the seams as flush glass ribbons (replaced in pass 8), lit the gate.
3. **Third stills:** the seams glowed close to telegraph red and chips showed through the snow. Dimmed and warmed them; snow now covers the chips.

4. **Readable fights (2026-12-27).** The real hero was measured at every fight for the first time (#214): 19 of 21 were under the limit, because the floor was as dark as his clothes. The haul roads and halls now carry pale crushed spar, worn into the rock by the shifts, and the heart has dry pale ash. The first try read as snow, so the tint went warm; the daylight shafts then burned white, so they are weaker. In the narrow stope a pile of dark rock lay under the pack, a timber crossed it and the lamp lit the hero as brightly as the floor. The middle of the road is now clear of rock, one pair of timbers is gone and the lamp hangs further on, so he is dark against the light ahead.
5. **The heart and the oath road (2026-12-27).** Threads of light now stream from the last crystal round the heart into the marshal's seat, as in the concept view. The first try crossed in front of the fight, so only the far rim gives light. The kneeling dead are rebuilt as gallowglass: long mail, pointed helm, cloak, broad axe. Their first blades stood edge-on beside the helms and read as rabbit ears, so the blades now lie out to the side.

![Before and after: last landing, wheel road, oath road, the heart](readable_before_after.jpg)

6. **Finding the hero between the fights (2026-12-27).** He was measured every 10 m of the way with his own light held out: 17 of 42 spots were under the limit, and the Oath Gate hid him completely. The path hugs walls and cuts corners, so the pale spar now follows the line he really walks, and the rock beside it is rubbed pale to hand height. The gate opens before him and closes behind him. In the stope the near wall stood up in front of him; it is a kerb now. The daylight patches in the heart, hall and sump have soft edges. First tries that failed: the opened gate pier read as an empty box, and shadow at the wall's foot ate his legs, and with less daylight Fergal's arena got too dark until its ash was made paler.

![Before and after: finding the hero](found_before_after.jpg)

7. **The bridge and the sump (2026-12-27).** The rim of the sump and the rails of the bridge stood at sea level, six metres over the hero, so he could walk into the water at 219 of the spots tried (#262). They now stand at the shore and the deck. On the bridge he was two-toned: pale shirt on a pale deck, black legs on black water. The spar of the haul road is now trodden into the boards along the line he walks. The first try laid pale tiles on the planks and read as piano keys, so the dust now fades across each board; the second read as snow, so it is warmer.

![Before and after: the miners' bridge](bridge_before_after.jpg)

8. **Rock, crystal and the boss's floor (2026-12-28).** References: the concept view, Agricola's timbered levels, the Great Orme's stopes, Naica's prisms and the granite of the Mournes. Flaws found and fixed over three passes:
   - The cave walls were one smooth sheet with stains painted on it. They are now blocks (`mine_rock.gd`, `mine_rock.gdshader`). The first try was laid in courses all through and read as brickwork, so in the town's workings the rock now splits on two sets of slanting joints. Below the harvest hall the squared courses stay, because that is the empire's work. The walls now say whose tunnel you are in.
   - In the stope, seen end-on, the lowest blocks overhung the floor and looked like scraps of paper. The foot of the wall is worn back to one line and follows the slope.
   - Crystal had stripes across it and read as painted wood. It now has pale worn edges, lines running its length and veils inside.
   - Fergal's floor had seven black ribbons laid on it like tar. Now the glass under the ash has split: long broken cracks, and bare sheets toward the rim. No split opens under the line the hero walks in on, because he was lost against it.
   - Daylight fell as a white blob. It is a long soft band now, and over Fergal's floor the shaft hangs in the ash as in the concept view.
   - The timbers in the stope hung in the air on the camera's side, and the pit sets looked like telegraph poles. They now stand on props, with braces and roof boards. The rails run on with fewer gaps, half sunk in the spoil.
   - The kneeling dead wore cloaks that faded smoothly from white to red. The dust now lies only on the folds.

![Before and after: tub road, sorting floor, stope, miners' bridge, oath road, the heart](rock_before_after.jpg)

9. **Gear, floor edges and the sky stair (2026-12-29).** References: Agricola's woodcuts (launders, kibbles, barrow runs, ladders), the timbered levels of the Great Orme, tower-house stairs. Flaws found and fixed over four passes and one review:
   - Each cave was a bare floor in a bare wall. The shifts' own gear now stands at the far walls (`mine_gear.gd`): barrow runs, a wheelbarrow, a launder that still drips into its tub, kibbles, timber stacks, ladders to the old workings, banked spoil. The empire's halls have squared piers with cage rings and benches of the jars the light was carried off in. At the last lamp there is a canvas shelter and a candle for each day.
   - Floors ended against the dark like cut paper. The rock is now broken off there, in lumps in the town's workings and as a dressed kerb in the empire's halls (`mine_edge.gd`). It stays under 0.75 m on the camera's side, so it hides no fight.
   - The sky stair was a ramp of paving. It is now a real flight, each step with a pale worn edge and a dark riser (`mine_stair.gd`). The first try stood in the ramp in places and left stones out at the sides. The second had steps a metre deep, and QA saw his boots sink up to 19 cm into them, because he walks on the ramp underneath. The steps are now low and short enough that the stone covers 8 cm at most (tested: under 10).
   - Timber was one flat brown. It has grain, splits, knots and dust along its length (`mine_timber.gdshader`), and worn edges that catch the lamps.
   - The spoil was one even speckle. The spread spar has worn thin in places and the old floor shows, with grit in it. The first try had sharp rims and read as puddles.
   - A third fire stands at the hall's north wall, and the flags under the walked line are cleaner. The hero at 220 m, the weakest spot, has gone from 8.9 to 11.4 (limit 8).

![Before and after: last landing, sorting floor, wheel road, harvest hall, last lamp, sky stair](gear_before_after.jpg)

10. **Broken brinks, lighter lamps, the foot of the stair (2026-12-30).** References: the concept view, the Great Orme's stopes, Agricola's cut-away woodcuts, where the hill always ends in broken rock. Flaws found and fixed over four passes:
   - Where high rock stood between the camera and a floor, the picture ended in one ruler-straight black wedge (wheel road, west of the harvest hall, stope, last lamp, Oath Gate). The hill falls away there almost along the line of sight. The builder now finds each such brink the way the camera sees it and sets five rows of broken rock along it, each lower and darker, so floor goes over into dark through stone (`mine_edge.gd`). The first try put blocks on top of the walls and they read as crates; the second left the deepest row standing as black boxes at the Oath Gate, and QA still found one there after the fix. A dark stone that stands as high in the picture as the lit floor, or past a brink's end, now takes the light of the first row.
   - A white glowing ball showed by one crystal frame from some camera places (#376): one pixel of rock seen edge-on blended its colour far out of range and glow spread it. The rock, limestone, timber and gate shaders now keep their colour in range.
   - In a fight every lamp drew all the rock and gear again (#362). Coarse sheets cast for the walls now, cones for the ore heaps, and rails, boards and low rubble cast nothing. A fight with the hero and 40 mobs in the harvest hall went from 2.22 to 1.21 million triangles, the wheel road from 1.73 to 0.93, and the zone alone from 1.05 to 0.46 at its heaviest view.
   - The hero was close to lost at the foot of the stair (370 m) and at the hall's west pack. The wall behind him was the fault, not the floor. It is rubbed paler there and the flags are cleaner. Measured without his own light: 8.7 to 16.4 at 370 m, 8.5 to 15.1 at the west pack, 9.0 to 13.9 at the wheel road; the same once that light has settled. In the lower left picture his light happened to be on; on the new wall it stays off, so he is a dark shape on pale stone, not a bright one. The weakest spot in the zone is now 9.3 (limit 8), at the first bats.

![Before and after: wheel road, harvest hall, Oath Gate, foot of the sky stair](brinks_before_after.jpg)

11. **Edges that broke, not kerbs (2026-12-31).** References: the concept view, the Great Orme's stopes, Agricola's cut-away woodcuts. The Game Director saw the brink stones standing all one size in an even row, like a kerb. Flaws found and fixed over three passes and one independent review:
   - The stones now come in very different widths: a few big slabs, then small stuff, with bites taken out of the edge between them. Big ones tip outward and their ends narrow, so no two make a straight joint (`mine_edge.gd`). The first try left black gaps where the stones were narrower than the steps the edge was walked in; it is now walked along its own length.
   - The review found black boxes still standing past the end of a brink, and stacked cubes at the Oath Gate's corner. Only the first, lit row runs past the end now, and the lower rows are softer and sink deeper.
   - Fergal's floor had dark glass along its whole rim. It keeps to patches now, and the cracks are finer, though there are more of them.
   - The ground takes its noise from the shared picture (`grain_table.gd`), as Barrowdeep's does, instead of working it out at every pixel. What that saves on a real graphics card is not measured (#242).
   - Measured again on this build: the hero passes at all 63 spots in the worst of four facings, the weakest 9.1 of 8 among the dead of the landing (p02), and every pack is at least 29 lighter behind than the mobs (limit 5). The heaviest fight is 1.21 million triangles, as before.

![Before and after: broken edges](uneven_edges_before_after.jpg)

12. **A drop, not a black cut-out (2027-01-01).** References: the concept view, the Great Orme's stopes, Agricola's cut-away woodcuts, where a hill goes on below the working. The Game Director's note: past the floor's edge the picture goes flat black, up to half of it. Flaws found and fixed over seven rounds and one independent review:
   - The rock now steps down from the floor's edge in broken ledges, each darker than the last, with thin dust drifting over them (`cave_depths.gd`). It is built on the black that was there: the camera never tilts, so a stone on the black looks just like the brink of a ledge further down. Floors, walls and the walking map did not change.
   - Four small lamps still burn in old workings below ours, at the iron door, the tub road, the stope and the wheel road. There are none further down, where the ember dies (the lamps' story is PROPOSED, for Story).
   - Ledges painted by a shader looked like cracked hide, and the first stones lay about like rubble. They now lie along their own ledge, and none is left alone or in a pair.
   - The review found stones close enough and light enough to be taken for floor, loose bricks over the tops of walls, and lamps and dust that were too bright. The stones now keep clear of the pale rim, which shows again; nothing drops away behind a wall; lamps are smaller and half as strong.
   - Measured again: the hero passes at all 63 spots in the worst of four facings, the weakest 9.1 of 8 (p02, as before), and every pack is at least 29 lighter behind than the mobs. The heaviest fight, in the harvest hall, went from 1.21 to 1.22 million triangles (limit 2.5).

![Before and after: past the floor's edge](depths_before_after.jpg)

13. **Rock, not bricks (2027-01-01).** References: the Great Orme's stopes, limestone brinks in the Burren, Agricola's cut-away woodcuts. QA's note on the step above: the ledges read as rows of blocks. Flaws found and fixed over eight rounds and one separate review:
   - Each ledge is now one unbroken rib that follows its own brink, broken back stone by stone, with beds, joints and a few split stones fallen on it (`cave_depths.gd`). In the mines the beds are rougher and shorter than in Barrowdeep.
   - Each lamp below stands on a small ledge of its own. Before, it hung beside one.
   - The dust ended in a hard straight line where a wall or a hill covers it. It now thins out before it gets there.
   - The review found torn strips at the back of the first ledge, a hard black corner on lit turf, and cut-outs in the dust. All are gone, and `test_act2_depths` now holds the ledges 6 m clear of the lit hill.
   - Measured again: the hero passes at all 63 spots in the worst of four facings, the weakest 9.1 of 8 (p02, as before), and every pack is at least 29 lighter behind than the mobs. The heaviest view at rest is 0.49 million triangles and the heaviest fight 1.23 million, in the harvest hall (limits 1.4 and 2.5).

![Before and after: the ledges](ledges_before_after.jpg)

14. **The hero on the run.** He was run through the whole zone and read every 0.2 s (`way_run` of #442, with the new hero light of #447). He is under the limit of 8 in 35 of 378 looks, in three stretches: 64 to 70 m, 155 to 167 m and 246 to 263 m. The cause is his own light, which stays on over middling ground and makes him as light as the floor (#452, for Art). Standing, with the light off, he passes at every spot, so the floors were not repainted.

15. **Ledges that fall away into the dark (2027-01-02, #458).** Four pale stones hung in the black above the wheel pit's wall, near (67, 101): the ring of stones round the pool ran on over the top of the wall. Stones more than 1.2 m above the water are left out now, and a test holds it. The ledges past the floor's edge were lit evenly along their tops and looked like a row of full sacks. They are now uneven slabs with splits and bites out of them (`cave_ledge_lines.gd`), and much darker on top, so the eye stays on the floor. They cost less: 123,590 triangles before, 108,437 now. The small shelves that hold the lamps below still look like pale wedges.
   - In the painted picture (#465) the hero had sunk into his surroundings at two spots on the way. On the miners' bridge he walked along its edge, half of him against black water (a step of 1.3, limit 8); the bridge now lies half a metre further over, so the planks are behind him (14.2). At the mouth of the heart he stood before a dark hollow (7.5); the floor there is trodden paler (19.2).
   - Measured again: the hero passes at all 63 spots in the worst of four facings, the weakest 9.7, at the east of the sorting floor (limit 8), and the weakest pack is 14.9, on the tub road (limit 5). The heaviest view is the harvest hall: 0.47 million triangles at rest and 1.21 in a full fight (limits 1.4 and 2.5). These are the first numbers read from the painted picture (#465), so they are not to be compared with the older ones.

![Before and after: the iron door, the miners' bridge](dark_ledges_before_after.jpg)

![Concept beside game](concept_vs_game.jpg)

## Performance

Every fight is measured for the mobs ([mob_contrast.json](mob_contrast.json)) and for the hero ([hero_contrast.json](hero_contrast.json)), every view for draw load ([draw_load.json](draw_load.json)), and the zone test holds all three. Terrain, foliage and cave walls are in 40 m chunks, and at most five shadowed lamps stand near any fight (tested). Frame rate cannot be measured in the cloud; a pass on the minimum-spec PC is still needed.

## Known gaps

Tracked in issue #185. The main ones: Fergal is a grey shape and nothing runs the fight or locks the exit yet; the second beacon is not visible; frame rate is unmeasured. The threads of light run to the seat, not to Fergal himself: they are one mesh in group `zone_light_threads` with a `strength` setting, so Gameplay can put them out when he stands up. The kneeling dead share three bodies and are plain close up. The splits in Fergal's floor are darker and flatter than the glossy sheets in the concept view, the squared masonry of the halls is very regular, the same miners' bench stands in two places. Beside the steep sides of the tunnels the dark is still nearly empty, with only dust in it. The fight count uses plain stand-ins; its limits are PLACEHOLDER until #363 and a real graphics card (#242).
