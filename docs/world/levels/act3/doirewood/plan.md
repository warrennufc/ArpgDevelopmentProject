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

- Bounds 300 x 224 m; walkable ground 6,526 m² (10%), the rest is wood on raised banks.
- Main road 259 m as drawn; about **337 m** to walk entrance to exit on the walk mask. With the two side branches (glade, elk arena) about **460 m** of walking.
- **18 pack markers, 72 mobs**: 13 normal packs, 2 rare packs, 1 elite (Bog Elk), 1 neutral (Moss Stags), 1 ambusher (Dobhar-chú).
- At 6 m/s that is about a minute of running end to end; with fighting, a first clear of 6 to 9 minutes, in line with one zone of a 7-to-10-zone act.

## The route

| # | Space | Size | What happens | From the packs |
| --- | --- | --- | --- | --- |
| 1 | **Cave terrace** (entrance, player spawn) | 18 x 12 m at +6 m | The hero steps out of the cave; the crag closes the zone behind | pack 01: cave mouth, pilgrims' cairn with driftwood cross |
| 2 | **The descent** | 9-10 m wide, 6 m drop over ~35 m | Scree road down; ogham stone at the top | pack 01 |
| 3 | **Slope foot** | 18 x 14 m | First fight: 6 Briar Wretches (pack 1) | |
| 4 | **Hollow-way** | 5.5-8 m between banks | The sunken pilgrim road; a widening at the pilgrim's bank where 2 Wild Boar charge down the lane (pack 2) | pack 02: dead pilgrim against a boulder |
| 5 | **Plashing gap** | **2.6 m chokepoint** | Kern barricade of laid young oaks; 5 Briar Wretches wait just beyond (pack 3) | pack 02: the plashing |
| 6 | **Holy well clearing** (WAYPOINT and save) | 30 x 24 m | Safe once pack 3 is down. Holy well, bullaun stone, rag tree; the waypoint stone with an ember | pack 02: rag tree and holy well |
| 7 | Side branch NE: **Moss glade** | 34 x 28 m | Boar on the way in (pack 4), Moss Stags (neutral, pack 6) at a wallow, 5 Briar Wretches (pack 5) guarding a dead Kern's bundle (reward) | |
| 8 | **Thicket road** | 6-9 m | Heads south-west into thorn; 5 Briar Wretches (pack 7) | pack 02: thorn with violet blooms |
| 9 | **Thorn thicket** | 26 x 22 m | Rare pack of 7 Briar Wretches (pack 8) around a mass of the Abbess's thorn lit by violet blooms | |
| 10 | **South road** | 6-9 m | Mixed boar and wretches (pack 9) | |
| 11 | **Charcoal hollow** | 22 x 18 m | A charcoal burners' platform still smouldering (orange is fire); 3 Wild Boar (pack 10) | Act 3 reference: charcoal platforms |
| 12 | **The black pools** | 60 x 44 m | Four hummock islands split by black channels and a central pool; togher planks 1.5-1.7 m wide are the only crossings (5 chokepoints). Packs 11-15: heron with wretches on the west and south islands, 2 Bog Bodies on the north island, a rare Bog Body pack on the east island, and the Dobhar-chú in the central pool beside the long central togher | pack 03 in full: togher, pools, snags, bog oak, cross slab, drowned deer, mist |
| 13 | Side branch S: **Elk arena** | 28 x 24 m dead end | Bog Elk (elite, pack 17) among uprooted oaks it charges through; a wallow | bestiary: Bog Elk arena |
| 14 | **Bog exit road** | 6-9 m | Boar and wretches (pack 16), then 5 wretches before the fire (pack 18) | |
| 15 | **Kern fire** | 22 x 16 m | The far fire seen from the bog: the way onward | pack 03: the Kern's fire |
| 16 | **Onward road** (EXIT to Kilfarrow) | 6-7 m | Leaves east toward Kilfarrow | pack 01: Kilfarrow up the valley |

Why this shape: the road bends back on itself (north-west to south-west to east), so the wood fills the bounds and the player never sees far down a straight line; danger comes round every bend. The two dead-end branches give optional fights and a reward without breaking the linear story. The bog is the zone's set piece, its planks are where packs get pulled across one at a time, and the waypoint sits in the middle of the zone at the holy well, so a death respawns at the cave and the waypoint saves the long walk back.

## Chokepoints and hazards

- Plashing gap: 2.6 m (blocked either side by laid oaks with colliders).
- Togher planks: NW 1.7 m, SW 1.6 m, NE 1.6 m, SE 1.7 m, central 1.5 m x 26 m. Rails stop the hero stepping off into the pools.
- Black pools are blocked (Bog Body heals in them; the Dobhar-chú drags from them).
- PROPOSED for Design: mist on the pools as a visibility hazard (darkness = more monsters, lower visibility, per M) and bog water slowing anything that wades. Not built: no shared hazard system yet.

## Mood and graphical ambience

- **Light**: dusk key light, low from the west, cold rose-grey; sky-blue ambient. Warm light only from fire: the Kern fire (shadowed omni), the charcoal platform, the waypoint ember. Violet light from the thorn blooms, teal from Dusk fungus, both small, each with a visible source.
- **Atmosphere**: exponential and volumetric fog, knee-high mist volumes on every pool, drifting teal spores over the bog, embers and flame particles at the fires.
- **Water**: black peat water with screen-space reflection, slow wind ripples and a dusk sheen.
- **Grading**: filmic tonemap, saturation 0.88, slight contrast, SSAO for contact shadow under the wood.
- **Climate**: `humid_heat` (the Act 3 profile in `data/climate/`), so no breath shows. Note for World: an Irish bog at dusk might rather be cool and damp; the profile is World's call.

## How it was built

`tools/world/levels/build_zone.gd` reads `data/world/levels/act3/doirewood.json` and writes `scenes/zones/act3/doirewood.tscn` (scene layout in [../../README.md](../../README.md)). Terrain heights come from smooth signed distances to the paths and clearings: the floor follows each path's heights, banks rise into the wood (low on the camera side so they never hide the fight), pools sink 1.3 m. Collision is one height map plus invisible walls along the walk mask, pool rims and plank rails. The navmesh is baked from the floor only, sampled every 0.5 m. Foliage is procedural low-poly oak, holly, scrub, bracken, rushes, moor-grass, snags and bog oak in 40 m MultiMesh chunks, placed so nothing tall stands between the camera and the floor.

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
