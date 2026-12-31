# Doirewood (Act 3, zone 1): level plan

![Doirewood level plan](plan_layout.png)

The image is drawn by code from the layout data (`python3 tools/world/levels/zone_plan.py data/world/levels/act3/doirewood.json plan_layout.png`), so every size and position here is the one the game uses. North is up, the grid is 10 m, and the blue diamond shows one screen at the game camera (32 x 31 m of ground).

## What the zone is

Doirewood is the old Atlantic oakwood the pilgrim road drops into after the caves under Slieve Morne: crooked moss-furred sessile oaks over holly, bracken and bilberry, bogs and black pools in the hollows, and the Thorn Abbess's black thorn creeping through all of it. It is eerie, swampy and dusky (M, 2026-12-20 21:06 UK): the sun is down, the light is rose-grey and cold blue, mist lies knee-high on the pools, and the only warm light is fire. The road leads on toward Kilfarrow, the abbey town.

## References (named first)

1. **Concept pack `2026-12-20-act3-doirewood-arrival` (PR 96)**: `01_doirewood_from_the_cave` (cave mouth over the canopy, pilgrims' cairn), `02_the_pilgrim_road_at_the_plashing` (sunken road, rag tree and holy well, dead pilgrim, Kern plashing, violet thorn blooms), `03_the_black_pools` (bog clearing about 45 x 35 m ringed by wood, four hummock islands, plank togher chokepoints, black pools with knee-high mist, bleached snags, bog oak, drowned deer, heron, Bog Body, a far Kern fire as the way on).
2. **Bestiary (PR 50), Act 3 roster**: Briar Wretch (swarmer, pilgrim-road thickets), Wild Boar (chaser, root clearings and wallows, lane charges), Bog Body (bruiser, bogs, heals in bog water), Grey Heron (support, shallow bog edges), Dobhar-chú (ambusher, fixed black pools), Moss Stag (neutral, glades), Bog Elk (elite, its bog-edge arena, charges through fallen trees). Thorn Sister, Fear Gorta and Briar Knight belong to the abbey and Kilfarrow, so they are not here.
3. **Story (story.md)**: Act 3 Doirewood, Kilfarrow, Thorn Abbess; Kern act; the Beacon Road.
4. **Act 3 reference (docs/art/inspiration/reference/act3-doirewood.md)**: Atlantic oakwood, holly and yew understorey, bog cotton, charcoal burners' platforms, Kern plashing, holy well, ogham stone, high cross.
5. **M's rules**: dangerous zones, neither too open nor too small, room for a good number of packs (20 Dec); graphical ambience with visible light sources (21 Dec); linear hand-built zones joined by waypoints; death respawns at the zone start; fixed difficulty.

## Size

- Bounds 300 x 228 m; walkable ground 6,480 m² (9%), the rest is wood on raised banks.
- **One route, 490 m** from the player spawn to the exit (walking distance on the mask). Nothing walkable lies more than 14.7 m off it.
- **20 pack markers, 95 mobs** (19 per 100 m of route): 16 normal packs, 2 rare packs, 1 elite (Bog Elk), 1 neutral (Moss Stags), 1 ambusher (Dobhar-chú). The longest stretch with no pack is 41 m; the first pack is 42 m from the spawn.
- At 6 m/s that is about 80 seconds of running end to end.

## The route

| # | Space | Size | What happens | From the packs |
| --- | --- | --- | --- | --- |
| 1 | **Cave terrace** (entrance, player spawn) | 18 x 12 m at +6 m | The hero steps out of the cave; the crag closes the zone behind | pack 01: cave mouth, pilgrims' cairn with driftwood cross |
| 2 | **The descent** | 9-10 m wide, 6 m drop over ~35 m | Scree road down; ogham stone at the top | pack 01 |
| 3 | **Slope foot** | 18 x 14 m | First fight: 6 Briar Wretches (pack 1) | |
| 4 | **Hollow-way** | 5.5-8 m between banks | The sunken pilgrim road; 3 Wild Boar charge down the lane at the pilgrim's bank (pack 2) | pack 02: dead pilgrim against a boulder |
| 5 | **Plashing gap** | **2.6 m chokepoint** | Kern barricade of laid young oaks; 6 Briar Wretches wait just beyond (pack 3) | pack 02: the plashing |
| 6 | **Holy well clearing** | 30 x 24 m | A breather once pack 3 is down: holy well, rag tree, a votive rushlight on the bullaun stone | pack 02: rag tree and holy well |
| 7 | **Glade lane** | 5-8 m | Bends west and climbs 0.6 m to the glade; 3 Wild Boar (pack 4) | |
| 8 | **Moss glade** | 32 x 24 m | The route crosses it. A wallow in the middle splits it into a north and a south lane: Moss Stags (neutral, pack 5) by the way in, 7 Briar Wretches (pack 6) across the way out, the dead Kern's bundle (reward) on the far edge behind them | |
| 9 | **Thicket road** | 5.5-8 m | Drops south into thorn; 5 Briar Wretches (pack 7) | pack 02: thorn with violet blooms |
| 10 | **Thorn thicket** | 26 x 22 m | Rare pack of 8 Briar Wretches (pack 8). The Abbess's thorn stands in the middle, so there is a way round either side | |
| 11 | **South road** | 6-9 m | Mixed boar and wretches (pack 9) | |
| 12 | **Charcoal hollow** (WAYPOINT and save) | 22 x 18 m | A charcoal burners' platform still smouldering, and the waypoint stone beside it, 275 m in (56% of the route); 4 Wild Boar hold it (pack 10) | Act 3 reference: charcoal platforms |
| 13 | **The black pools** | 60 x 44 m | Four hummock islands split by black channels and a central pool, three ways across that all meet on the east island: the north togher pair (3 Bog Bodies, pack 12), the long central togher past the Dobhar-chú (pack 14), or the south togher pair (heron and wretches, pack 13). Pack 11 holds the west island, a rare Bog Body pack (15) the east one | pack 03 in full: togher, pools, snags, bog oak, cross slab, drowned deer, mist |
| 14 | **Elk road** | 5.5-7 m | The only way out of the bog; 5 Briar Wretches (pack 16) | |
| 15 | **Elk arena** | 30 x 24 m | The Bog Elk (elite, pack 17) holds the way on, among three windthrown oaks: one hollow, one it has smashed a lane through, one torn up by the roots; a wallow on the south side | bestiary: Bog Elk arena |
| 16 | **Fire road** | 5.5-8 m | Bends back north, the fire ahead; boar and wretches (pack 18), then 5 wretches (pack 19) | |
| 17 | **Kern fire** | 20 x 16 m | The far fire of the concept pack: the way onward | pack 03: the Kern's fire |
| 18 | **Onward road** (EXIT to Kilfarrow) | 6-7 m | One last fight (6 boar and wretches, pack 20), then east toward Kilfarrow | pack 01: Kilfarrow up the valley |

## Why this shape

M's rule (2026-12-21): linear zones, complexity in the detail, no backtracking ([../../README.md](../../README.md), "One way through"). The first layout had two dead-end branches, the moss glade (84 m deep) and the elk arena (51 m), and 77 m with no fight before the exit. Now:

- The road folds instead of branching: south-east, west through the glade, south through the thorn, east across the bog, then an S-bend through the elk arena to the fire. Danger comes round every bend and the hero never walks back over cleared ground.
- The choices are inside the spaces: two lanes round the glade wallow, two ways round the thorn, three ways across the bog. All of them lead forward.
- The elite and the reward are on the way: the Bog Elk stands between the bog and the fire, the Kern's bundle at the far side of the glade fight.
- The waypoint moved from the holy well to the charcoal hollow. On the longer route the well is only about a fifth of the way in, and the shared rule asks for a waypoint near the middle. The hollow is also the last quiet place before the bog, the zone's set piece.

`zone_plan.py` checks the layout and `test_zone_is_one_way_through` checks the same limits on the built navmesh in CI.

## Chokepoints and hazards

- Plashing gap: 2.6 m (blocked either side by laid oaks with colliders).
- Togher planks: NW 1.7 m, SW 1.6 m, NE 1.6 m, SE 1.7 m, central 1.5 m x 26 m. Rails stop the hero stepping off into the pools.
- Black pools are blocked (Bog Body heals in them; the Dobhar-chú drags from them).
- PROPOSED for Design: mist on the pools as a visibility hazard (darkness = more monsters, lower visibility, per M) and bog water slowing anything that wades. Not built: no shared hazard system yet.

## Mood and graphical ambience

- **Light**: dusk key light, low from the west, cold rose-grey; sky-blue ambient. Warm light only from fire: the Kern fire (shadowed omni), the charcoal platform, the waypoint ember. Violet light from the thorn blooms, blue-teal from Dusk fungus (the elk arena's logs, the dead Kern), a votive rushlight at the holy well, each with a visible source.
- **Atmosphere**: exponential and volumetric fog, a torn skin of mist on the bog's water, drifting teal spores over the bog, embers and flame particles at the fires.
- **Water**: black peat water with screen-space reflection, slow wind ripples and a dusk sheen.
- **Grading**: filmic tonemap, saturation 0.88, slight contrast, SSAO for contact shadow under the wood.
- **Climate**: `humid_heat` (the Act 3 profile in `data/climate/`), so no breath shows. Note for World: an Irish bog at dusk might rather be cool and damp; the profile is World's call.

## How it was built

`tools/world/levels/build_zone.gd` reads `data/world/levels/act3/doirewood.json` and writes `scenes/zones/act3/doirewood.tscn` (scene layout in [../../README.md](../../README.md)). Terrain heights come from smooth signed distances to the paths and clearings: the floor follows each path's heights, banks rise into the wood (low on the camera side so they never hide the fight), pools sink 1.3 m. Collision is one height map plus invisible walls along the walk mask, pool rims and plank rails. The navmesh is baked from the floor only, sampled every 0.5 m. Trees, undergrowth, ground, light and landmarks come from the Act 3 dresser (`dress_oakwood.gd`, see "Oakwood look pass" below).

## QA pass 1 (QA review on PR 126, 2026-12-21)

QA asked for three changes. What was done:

1. **Camera-side crowns covered the fight view.** Tall foliage and bark now use the camera-side cutaway (`assets/shaders/world/cutaway.gdshaderinc`, see the README rule): crowns and limbs between the camera and the hero dither to a 10% ghost inside a 15 x 10.5 m screen-plane ellipse; trunk feet and shadows stay, so the wood still reads as wood and its dapple still falls on the floor. Cover is measured at 50 samples (every pack, entrance, spawn, waypoint, exit and every 15 m of route) by `tools/world/levels/foliage_cover.gd`; the numbers are in [foliage_cover.json](foliage_cover.json):

   | Cover of the game view | Median before | Median after | Worst before | Worst after | PROPOSED limit |
   |---|---|---|---|---|---|
   | Fight ellipse round the hero | 30.6% | 4.3% | 78.7% | 14.8% (exit) | 15% |
   | Bottom third of the frame | 70.6% | 24.5% | 100% | 44.6% (exit) | 50% |
   | Whole frame | 49.7% | 16.3% | 76.9% | 29.3% (exit) | 35% |

   The limits are World & Levels' proposal and wait on Design. A full canopy left as the 10% ghost scores about 10% on its own, so the fight limit sits just above it. `test_foliage_cover_report_meets_its_limits` fails if a sample is over a limit or a pack is missing.
2. **The togher chokepoints did not read.** Planks are now silvered weathered oak, a clear value step above the black water, with two thin darker side logs; each crossing has a rushlight in a horn lantern on its first post (small warm omni, a visible source); and a negative-density fog box clears the pool mist over every deck. Before/after: `doirewood_qa1_09_togher_before_after.jpg` in project files `world/levels/act3/`.
3. **`gdlint tools/world` fails on `build_zone.gd` (max-file-lines).** Not split in this PR because #135 and #137 edit the same file; the README says why and issue #143 plans the split after the three zone PRs merge.

Known gaps after this pass: with the cutaway the bank below the hero reads as open ground with stippled trunk feet, so the wood feels thinner in that band than in the concept packs; the pale drowned snags and bare oak limbs that the crowns used to hide now show and need a look pass; fps on the minimum spec is still owed (#125, M's PC is back on 28 Dec). The look is still PLACEHOLDER as listed in #125.

## Linear re-lay (M's zone rule, QA review on PR 144)

Besides the new route, two look-and-fix passes at the game camera found and fixed:

1. **The togher planks had no tops.** Their top faces were wound the wrong way and culled, so only the plank edges drew. That is why QA saw a ladder. The deck is now solid weathered oak.
2. **A milky haze flattened every space** (QA: "very murky"). Volumetric fog is a third of what it was, and the dusk key light is higher and stronger, so banks throw long shadows and the floor has light and dark.
3. **Clearings were bare.** Drifts of low moss-grass, fern and small stones now break up the floor (knee height, no collision).
4. **The elk arena's oaks were lumps on sticks.** They now have trunks, broken limbs, moss and torn root plates.
5. **Crowns behind the exit covered 17.7% of the fight view** after the rebuild (limit 15%): the ground within 17 m of the exit is kept to low scrub.

Foliage cover over 53 samples, worst with the cutaway: fight 11.1% (was 14.8%), bottom third 44.2%, whole frame 29.3%. The report now stores the layout's hash and the zone test fails if the layout has changed since.

Known gaps: mob capsules, waypoint stone, landmarks and tree crowns are still PLACEHOLDER (#125). The Bog Elk's logs have no collision, because the charge that breaks them is not built. Foliage limits still wait on Design, and fps on the minimum spec is unmeasured until M's PC is back on 28 Dec.

## Oakwood look pass (2026-12-25)

The re-lay left one big gap: the banks read as bare slopes with blobs on them, not as an oakwood. This pass changes the look only. The route, the packs, the markers and the navmesh rules are the same.

**References, and what was matched.** Concept pack PR 96, view 02 (pilgrim road: crooked moss-furred oaks over rust bracken, a grey road between dark banks, violet blooms on black thorn) and view 03 (black pools: bleached snags, plank toghers, tufted hummocks, low mist). The Act 3 reference notes gave the understorey (holly, bilberry, fern) and the landmark shapes (plashing, bullaun, charcoal mound, ogham stone).

**What was built**

- `wood_kit.gd` / `wood_shapes.gd`: branching oaks with root flare, moss and leaf sprays; bleached snags, holly, saplings, bracken, bilberry, briar, rushes, fallen logs and boulders. Leaves are thin cards from a texture atlas drawn by our own code (`oakwood_textures.py`), so there are no blobs left.
- `wood_floor.gdshader`: leaf litter, moss, mud, sphagnum and puddles blended by height, with bedded rock on steep faces.
- `oakwood_landmarks.gd`: 14 landmarks rebuilt, including the plashing, holy well, rag tree, thorn heart, charcoal hollow, Kern bothy and elk logs.
- `dress_oakwood.gd`: planting (796 oaks, 778 hollies, 627 saplings), dusk light, leaves on the water, ground mist and falling leaves.

**Foliage cover.** The first dense planting failed the limits (fight 34.1%, bottom third 82.2%, frame 51.2%). The limits were kept and the wood was changed: each tree now knows the height above which it hides floor, the shaders cut only wood above that height, and a few camera-side stands are thinner. Worst of 53 samples now: fight 13.1% (limit 15%), bottom third 49.3% (50%), frame 33.9% (35%). The bottom third has almost no room left, so any extra planting on the camera side needs a new measurement.

**Flaws found and fixed over about six look-and-fix passes**: leaves too golden, neon moss, lanes too dark, sawn-off branch stubs, planks that read as round logs, white glints on wet mud, a flat bog, a bare cave mouth, the plashing buried in its bank, the holy well sunk in its pool, rock smeared on steep slopes, and the edge of the map showing at the entrance.

**Render load.** Whole frame, shadow passes included, from the preview's `LOAD` line: 1.4 to 2.6M triangles and 290 to 590 draw calls in most views. The last stretch is the heaviest: Kern fire 4.1M / 837, fire road 3.5M / 785, onward road 3.4M / 727. Going from four shadow splits to one took the Kern fire down from 5.0M / 1,002 with no visible change. **Frame rate is not measured**: there is no GPU in the cloud, and M's PC is back on 28 Dec. If the RTX 2060 target is missed, start with the undergrowth's shadows and simpler distant oaks around the Kern fire.

**Known gaps** (PLACEHOLDER, #125)

- Mob capsules, the waypoint pillar's look and the shared travel, spawn and loading systems.
- Seen from above, the wood reads more even and busier than the concept: less mist between the trees and fewer clear trunk shapes.
- The plashing sits low against its banks, so it reads as a hedge more than a barricade.
- The Bog Elk's logs have no collision. Foliage limits still wait on Design.

## Draw load, lamps and water (2026-12-26, after QA on PR 170)

![Before and after](load_before_after.jpg)

- **Rushlights:** brighter and wider, so each bog crossing has its warm pool on the bank again.
- **Kern fire:** its lamp sat down among the logs, which shaded it. It now stands in the flames and lights the whole clearing.
- **Bog water** mirrors the snags and toghers and carries duckweed (`still_water.gdshader`).
- **Weight:** the heaviest view, the Kern fire, went from 4.1 to 1.3 million triangles, shadows included. All 19 views are in [draw_load.json](draw_load.json).
- **Foliage cover**, measured again after the rebuild: worst fight 9.1% (limit 15%), bottom third 49.3% (50%), whole frame 30.9% (35%). No tree was moved.
- Rebuilt with the generator Kilfarrow and the abbey use, as QA asked.

## Readable fights and built things (2026-12-26, after QA on PR 199)

![Before and after](readable_before_after.jpg)

QA could not pick out mobs on the thicket road. It is now a number ([mob_contrast.json](mob_contrast.json), "Mobs must stand out" in the [README](../../README.md)), and the number showed four more fights that were worse still, two of them in the bog.

| Fight | Ground lighter than mobs by, before | After |
| --- | --- | --- |
| Bog west | 1.0 | 7.1 |
| Bog south | 1.3 | 7.4 |
| Pilgrim bank | 1.9 | 8.0 |
| Slope foot | 2.0 | 10.1 |
| Thicket road | 2.1 | 9.6 |
| Bog north | 3.2 | 9.6 |

The weakest of all 20 fights is now 7.1 (PROPOSED limit 5).

- **Ground:** the walkable floor is lighter, bog moss most of all; wet ground is less black; tree shade lets a fifth of the dusk light through. The wood off the road is as dark as before, so the route reads as the light way through it.
- **Toghers:** rebuilt as split oak boards of uneven width and length on stakes, as in concept view 03. Each rushlight hangs from its own post.
- **Holy well:** a higher ring, and a small corbelled well-house where the pilgrims' candles burn.
- **Charcoal clamp:** stacked turf over charred cordwood, one side fallen in and smouldering, with thin smoke. The flat purple disc under it is gone.
- **Bog bank:** the pool channel no longer runs on under the bank, which left a black hole in three views.
- **Navmesh:** mobs now path round the clamp and the well-house.
- **Foliage cover** after the rebuild: worst fight 8.4% (limit 15%), bottom third 45.0% (50%), whole frame 34.9% (35%, so almost no room left). Trees were thinned at three camera-side spots to keep the bottom third inside its limit.
- **Draw load:** the heaviest view (kern fire) is 1.33 million triangles (limit 1.4), and no view needs more than 988 draw calls (limit 1,100).

## Calm ground (2026-12-27, for #214)

![Before and after](clay_before_after.jpg)

The road and the clearings were bright leaf litter and pebbles: a pattern as busy as a small figure standing on it. The concept paintings show a plain, dark track between busy banks, so the trodden floor is now packed clay with a few leaves on it (`clay_color`, `clay_bog` and `worn` in `wood_floor.gdshader`), and the leaves pile up at its edges.

- **Tone.** A pale clay was tried first. It read as a beach and swallowed the hero's linen. A very dark one hid the mobs at 7 of 20 fights. The one kept lies between them.
- **Light.** The low sun is weaker (0.95, was 1.35) and the sky's fill stronger (1.5, was 1.3). The sun rakes the floor but misses the side of the hero the camera sees, so sunlit ground was as bright as he is.
- **Mobs** pass at all 20 fights ([mob_contrast.json](mob_contrast.json)). **The hero does not yet:** with the ground alone he is still close to its tone at most fights. Art lights the hero himself (#214).
- **Waypoint.** The stone is a holed ogham pillar in a kerb of flags, its ember burning in the hole. Kilfarrow and the Thorn Abbey use the same one. Still PLACEHOLDER (#125) until there is one shared waypoint for all acts.

## Walking the whole way (2026-12-27)

![Before and after](crossings_before_after.jpg)

A body the size of the hero now walks the whole route in the zone's test, as click to move does. It found faults that the navmesh alone cannot show:

- **Stuck on the route.** The shortest way ran into the thorn in the thicket (54, 61), and behind that into a crossing's rail (130, 47). Landmarks the hero can touch now leave a hole in the navmesh (`block`), and a crossing has a rail only beside water.
- **Walking into the pools.** At 78 of 909 places tried on the shore he could step through the rim and down into black water. Now at none. The rims are built in short pieces and close exactly at the crossings.
- **Ghost logs.** He walked through the fallen oaks in the elk's arena. Their trunks and root plates are solid now, and the group moved by 0.7 m so that it closes off no corner. *For Design:* the Bog Elk is meant to charge through these logs, so it will need logs that break.
- **The south-east crossing (2026-12-28).** At its two ends, (165, 51) and (158, 44), the shortest way cut the corner of the pool's edge so close that he stopped dead. Two small holes in the navmesh (`keep_off`) lead him round. The real player now completes all 16 walks tried over the bog, both ways, and the zone's test covers the whole floor.
- **Crossings.** The boards were built inside out, so the sky never lit their tops and they looked brown and flat. They are the weathered split oak of concept view 03 again.

### A paler road was tried and dropped (for #214)

![Dark road kept, left; pale road dropped, right](pale_road_tried.jpg)

With his own light off, the hero passes Design's PROPOSED limit at only 3 of the 57 spots measured here. So the road was painted as a worn, pale pilgrims' way, tuned until 65 of 68 spots passed with his light off. Then both roads were measured as the game shows them, with his light on, at the same 14 spots:

| Road | Spots that pass | Mean lightness step | Outline shown |
| --- | --- | --- | --- |
| Dark (kept) | 14 of 14 | 18.5 | 82% |
| Pale (dropped) | 13 of 14 | 12.8 | 76% |

His light lifts him clear of dark ground, and lifts him *into* pale ground. The pale road also cost the zone its dusk. So the zone keeps the dark road and is measured with his light on, at every fight and every 10 m of the way ([hero_contrast_lit.json](hero_contrast_lit.json)). **It does not meet the limit with his light off.** That is Design's rule 1 on #214, and Design should say whether it still stands for dark zones.

The mobs are still stand-in capsules and the waypoint stone is still a stand-in: PLACEHOLDER (#125).

## Mist, banks and barrier (2026-12-28)

![Before and after](mist_and_road_before_after.jpg)

This pass changes the look only. The route, the packs, the markers and the fights stay where they were.

**References, and what was matched.** Concept pack PR 96: view 02 (a sunken road between dark undercut banks, a woven Kern barrier with a lantern, old paving showing through the clay, thorn coming down the banks) and view 01 (blue mist lying between the trunks, so the wood has depth). `docs/art/inspiration/reference/act3-doirewood.md` for the plashing: living trunks cut half through, laid over and woven between stakes.

**What was wrong, and what was done**

- **The wood was flat.** The game camera is orthographic, so ordinary distance fog lies evenly over the whole picture and gives no depth. Each plant now carries how deep in the wood it stands (`INSTANCE_CUSTOM.y`), the ground carries the same in `UV2`, and `wood_haze.gdshaderinc` lays low, patchy mist by it. The road and the fights stay clear.
- **The road had no edge.** It is now cut into the ground: `oakwood_road.gd` follows the edge of the walkable floor and builds a dark, broken earth bank under a lip of turf. It wears the terrain's own material, because with its own it looked like a strip of cloth.
- **The plashing was two low heaps.** It is now stakes, laid trunks and hazel binding, with sharpened poles on the side the player comes from and the watch lantern of the Kern who built it.
- **The road was plain clay.** Broken old flags of many shapes now lie along it, and shallow puddles in the ruts.
- **The abbess was hardly there.** Her thorn climbs the banks in five places (`thorn_banks`) and thickens toward the thicket.
- **Smaller things.** Two pilgrims' stations stand by the holy well, one thrown down (PROPOSED for Story). Glowing discs of fungus became small clumps of mushrooms, and dimmer. Boulders lost their stripes, cut trunks are dark inside, and a rushlight at the cairn lights a dark entrance.

An independent reviewer looked at the first full set of stills and named eight faults. Seven were fixed. The eighth is still open: the three fallen oaks in the elk's arena look alike.

**Measured after the rebuild**

| | Before | Now | Limit |
| --- | --- | --- | --- |
| Heaviest view (kern fire), triangles | 1.33 million | 1.30 million | 1.4 million |
| Most draw calls | 988 | 1,003 | 1,100 |
| Trees over the worst fight | 8.4% | 8.4% | 15% |
| Trees over the bottom third | 45.0% | 44.8% | 50% |
| Trees over the whole frame | 34.9% | 31.3% | 35% |
| Weakest mob step, 20 fights | 7.2 | 7.1 | 5 |
| Weakest hero step, 68 spots, his light on | 13.4 | 13.1 | 8 |

**Tests.** The test that no trunk stands where the hero walks had been checking nothing: without a renderer Godot answers zero for every plant's position. It now reads the saved positions, and passes. Two tests are new: the mist stays off the road, and nothing built hides the hero on the way.

**Still open.** The mobs and the waypoint are stand-ins: PLACEHOLDER (#125). Frame rate is not measured, because there is no graphics card in the cloud. The three fallen oaks look alike.

## The elk's ground (2026-12-28)

![Before and after](elk_ground_before_after.jpg)

The three fallen oaks in the Bog Elk's arena were one log drawn three times, and nothing said that a beast lives there. The route, the packs and every other space stay as they were.

**References, and what was matched.** Concept pack PR 96: view 02 (moss-furred oaks, rust leaves still on) and view 03 (bleached timber beside black water). How wind really throws oaks: the roots lift a plate of soil three to four metres across and leave a wet pit; hollow boles snap and leave a torn stump. How deer mark ground: bark stripped by antlers, one line paced to mud, antlers cast.

**What was built** (`oakwood_elk.gd`)

- **The hollow oak** snapped off its stump. Its open end faces the player, dark inside, with Dusk fungus in its mouth. The elk has stripped its bark in long strips.
- **The smashed oak** lies in two halves with fresh, pale splinters. The lane between them is new and walkable, so there is one more way round the elk.
- **The uprooted oak** has its root plate on edge, clods and stones still in it, and its crown lying up the bank.
- **The elk itself** is told by hoof prints from the wallow round the arena, by mire where it paces most, and by one cast antler.

Each oak is now a body of its own. *For Design and Gameplay:* a charge can break one and leave the other two standing. Nothing breaks yet; that part of #125 is still open.

**The hero on the way.** The zone's hero numbers were older than his new light (#343), and nothing had noticed. Read again, he was hard to find wherever open ground is pale: 4.9 at the glade's stags and at 260 m, against a limit of 8. The trodden ground is now damper and darker at 36 such spots, nearly all outside the bog (`dim_ground`). The mobs lose a little by it and still pass in all 20 fights. The rushlight at the south-east crossing hung half a metre from the way and washed him out (3.0), so it now hangs on the other side of the planks (`lamp_side`), and all five rushlights are softer in the middle.

The hero was read in a window a quarter the size at the same scale, with four sides a spot. The 12 spots within reach of the five lamps were read again after the lamps changed; the others were read just before, and nothing they show has changed since. At 230 m he passes on colour (7.9 in lightness, 8.2 in colour).

**Flaws found and fixed over eight looks**: the hollow's mouth faced away from the camera; the root plate was wound inside out and looked like bare ground; hoof prints as black as ink; bark spotted like a leopard, then zigzag on the stump; burrs that looked like eyes; an antler as small as a twig. A test found that the lane through the smashed oak was only drawn and could not be walked, so it was widened.

**Measured after the rebuild**

| | Before | Now | Limit |
| --- | --- | --- | --- |
| Heaviest view (kern fire), triangles | 1.30 million | 1.30 million | 1.4 million |
| Most draw calls | 1,003 | 1,003 | 1,100 |
| Trees over the worst fight | 8.4% | 8.4% | 15% |
| Trees over the bottom third | 44.8% | 44.6% | 50% |
| Trees over the whole frame | 31.3% | 31.3% | 35% |
| Weakest mob step, 20 fights | 7.1 | 7.1 | 5 |
| Bog Elk's own step | 16.2 | 14.5 | 5 |
| Weakest hero step, 68 spots, his light on | 13.1 (one side) | 9.2 (worst of four sides) | 8 |

The hero's numbers now come from four sides per spot, the worst kept (#291), so they are stricter than the ones above. They were read in a 480 x 270 window at the same scale round him, to save time; the two weakest spots read again at full size gave 9.0 and 12.3 (9.2 and 10.6 in the small window).

**Still open.** The mobs, the elk and the waypoint are stand-ins: PLACEHOLDER (#125). Frame rate is not measured, because there is no graphics card in the cloud. The cast antler and the tracks are PROPOSED for Story.

## The black pools (2026-12-30)

![Before and after](black_pools_before_after.jpg)

The bog is the concept pack's own subject and was the weakest stretch of the zone: milky purple water with upright pale bands in it, grey banks like laid cloth, and flat bare ground. The route, the crossings, the packs and every marker stay as they were.

**References, and what was matched.** Concept pack PR 96, view 03 (black water that holds a rose sky, a skin of mist, pale curving drowned oaks, sedge to the brink of every pool, the drowned deer). Irish raised bogs: turf that ends in a cut, layered face of peat; lawns of red and green bog moss between heather humps; bog oak and tree stumps coming out of the peat; bog cotton in the wet hollows.

**What was built** (`oakwood_bog.gd`)

- **Water.** Black, with the last rose light lying in a few long calm lanes, less duckweed, no rain rings. New options in `still_water.gdshader`; the other zones keep the old look by default.
- **Banks.** A lip of turf over a dark, layered face of peat, round every pool and on along the channels into the wood.
- **Mist.** Two thin torn sheets that lie on the water and never on the planks. They replace the generator's fog boxes, which stood in the picture as the pale bands.
- **Ground.** Red and green moss lawns, bare wet peat where the way goes, sedge, heather and bog cotton. Fewer plants stand where a pack fights.
- **Drowned oaks.** Eleven large ones placed by hand (`drowned_oaks`), smaller ones, stumps and bog oak round them. All stand in the water.
- **The drowned stag** replaces the pale deer beside the central crossing, half sunk, with ravens on it (PROPOSED for Story).

**Flaws found and fixed over eight looks**: grey beaches of bare terrain past the banks; square slabs where two banks met on a narrow point; white glints on wet slopes; light lanes that ran up the picture instead of across; stumps drowned out of sight on the pool bed; mossy roots that read as starfish; duckweed with straight edges; grass blades that cost more than they showed.

**Measured after the rebuild**

| | Before | Now | Limit |
| --- | --- | --- | --- |
| Heaviest view (kern fire), triangles | 1.30 million | 1.32 million | 1.4 million |
| Heaviest view in the bog, triangles | 0.92 million | 1.22 million | 1.4 million |
| Most draw calls | 1,003 | 1,008 | 1,100 |
| Trees over the worst fight | 8.4% | 8.0% | 15% |
| Trees over the bottom third | 44.6% | 44.5% | 50% |
| Trees over the whole frame | 31.3% | 31.2% | 35% |
| Weakest mob step, 20 fights | 7.1 | 6.3 | 5 |
| Weakest mob step in the bog | 7.1 | 7.6 | 5 |
| Heaviest view in a full fight (hero and 40 moving mobs, #362), triangles | not measured | 2.14 million | 2.5 million |
| Weakest hero step, 68 spots, his light on | 4.9, read again before the change | 7.9 | 8, or 4 where his colour differs by 8 |

**Darker water (2026-12-31, the Game Director on PR 391).** The first version was black in name only: the pools were the palest large area in the picture. The sheen is less than half as strong, the mist a third as thick, and the rose light now begins only where the water is calmest, so it lies in fewer lanes with black between them (`gleam_from` in `still_water.gdshader`). Lightness (L*, 0 to 100) at the game camera, the middle value over all the water and all the ground in the picture:

| Looking at | Water before | Water now | Ground beside it |
| --- | --- | --- | --- |
| The south-west togher | 37 | 27 | 27 |
| The long togher | 33 | 23 | 29 |
| The north-west togher | 29 | 21 | 27 |
| The north-east togher | 30 | 20 | 28 |

The hero was read again at the 15 spots within 10 m of water, all four sides: every one passes (weakest 8.5), and beside the central pool he went from 10.7 to 14.3. The other 53 stand further from the water, where nothing changed, and keep their numbers from the build before. The mobs were read again at all 20 fights.

**Tests.** New: peat banks stand round the pools, and every drowned oak keeps off the floor. Changed: each crossing still has its rushlight, and the mist must be thin over the planks (it used to look for the fog boxes). Since 2026-12-31 the water may not shine brighter than the ground beside it, and a full fight must stay under the drawing limit.

**Still open.** The mobs, the elk and the waypoint are stand-ins: PLACEHOLDER (#125). Frame rate is not measured, because there is no graphics card in the cloud (#242). The bog's extra triangles are nearly all grass blades. In still water the mirror breaks thin branches into dots when seen close.
