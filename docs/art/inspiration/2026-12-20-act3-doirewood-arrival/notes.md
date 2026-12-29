# Doirewood, arrival: first sight from the cave, and the pilgrim road inside

**PLACEHOLDER (#349):** QA found parts of these pictures that still read as fake against the real reference, and they were not redrawn, because Inspiration moved on to building the levels. The open flaws are listed in #349. Use the research and the brief with confidence, and the pictures with that list beside them.

For: M's direction, 2026-12-20 18:15 UK: inspiration for every zone named in the writing, photoreal enough to feel like you are standing there. This is the first Act 3 pack. Doirewood is the Act 3 oak forest (the Kern act), reached from Slieve Morne through caves (bestiary: "caves into a steaming thorn jungle of old oak, bogs, black pools and an abbey"). These are standalone concept art, not a game view. World, Art and Design can read the place from them; the game's isometric layout comes later.

01 and 02 come from `01_doirewood_from_the_cave.py`; 03 from `03_the_black_pools.py`, which reuses 01's materials and builders by executing those sections of it. `02_the_pilgrim_road_at_the_plashing.py` re-runs it with the road camera. Shared helpers come from `tools/art/inspiration/blender/scene_kit.py` (copied unchanged from PR 77 so this PR stands alone on `main`; the same is true of the `RAIN`/`SAT` options in `post.py`). Rendered with Cycles at 1600x900, 40 samples, denoised, then `RAIN=0 SAT=1.0 tools/art/inspiration/blender/post.py` (grade and grain only, no rain: the wood is dripping, not raining). Each frame takes about 4.5 minutes on 4 CPU cores, including about 1 minute to build the scene.

## References first
Full notes and links are in the [Act 3 reference file](../reference/act3-doirewood.md), section "Doirewood: the Atlantic oakwood".
- **Western Irish oakwoods as temperate rainforest** (Uragh Wood and Derrycunnihy in Killarney, Glengarriff): short, crooked **sessile oaks**, every limb furred with moss and lined with **polypody ferns**, a **holly** understorey, **mossy boulders** underfoot, woodrush and bilberry carpets, last year's **bracken** gone russet. Matched: procedurally grown crooked oaks with root flare, moss mask on the upper and lower trunk, polypody fronds on the big limbs, ivy on some trunks, holly, boulders under moss, ferns, bracken, bilberry, woodrush and bramble scattered by noise-driven density.
- **Kern plashing** (1590s passes through woods): young trees cut part-way and laid over, interwoven into a living barricade. Matched: young oaks laid across the road from both sides with their crowns and dead leaves on, pale fresh cut faces on the stumps, a gap left for one man, sharpened stakes leaning toward the approach.
- **Holy well and rag tree**: a stone-ringed pool, a hawthorn hung with rags in period dyes (saffron, madder, woad, undyed), a bullaun stone holding rainwater, a cross-slab. Matched in the road scene, left of the road before the plashing.
- **Ogham stone** at the top of the road and a **pilgrims' cairn** with a driftwood cross at the cave mouth.
- **Irish friary towers** (Kilconnell, Quin): a squat battered tower with stepped battlements over the crossing. Matched in Kilfarrow on its rise far up the valley, with one lit window (fire light, so orange is allowed).
- **Art direction** (docs/art/art-direction.md, Act 3 row): black-green moss and canopy, spore teal and bloom violet glowing without a sun. Matched: small teal fungus on rotting logs, violet blooms on the thorn. Kept off hostile green (#B6FF3A): the teal is blue-teal. No telegraph red anywhere (holly has no berries on purpose).
- **M's palette rules**: orange only for fire and beacons: here the Kilfarrow window and a Kern campfire in the wood. Colour variety within that: russet oak leaves and bracken, wine-brown bramble canes, yellow-green moss, dark glossy holly, faded woad brat, saffron and madder rags.

## 01 Doirewood from the cave
Brief: standing just inside the mouth of the cave the pilgrim road comes out of, at eye level. Wet dark rock frames the view on both sides, hart's-tongue ferns and drips of moss hang from the lip, scree and grit on the cave floor, a burnt-out iron rushlight holder left by the last traveller, a pilgrims' cairn with a small driftwood cross on the right. Outside, the road drops steeply down a fern-and-boulder slope into a valley full of russet oak crowns standing out of low mist. Far up the valley, Kilfarrow's friary tower stands on its rise with one window lit; behind it, the far hills close the valley. Dusk light from low in the sky.
Shows the Art and World teams: where you come from (the dark of Slieve Morne's caves) and where you are going (down into the wood, Kilfarrow on the horizon as the goal), the scale of the wood, the colour of its canopy against the cold sky.
Checks: orange only on the lit window and campfire; teal and violet glows small; no hostile green or telegraph red; every object grounded.

## 02 The pilgrim road at the plashing
Brief: eye level, standing in the sunken pilgrim road (a hollow-way worn below its banks) deep in the wood. Moss-furred crooked oaks lean in from both banks, russet bracken and brambles on the left, a hawthorn hung with rags over a holy well, and on the right bank a dead pilgrim sits slumped against a mossy boulder, hood up under a faded woad brat, staff fallen, a scallop token in the moss and an older skull beside him, briar growing through. Black thorn cables as thick as a wrist, spotted with violet blooms, lace along the banks and up the oak trunks (the Long Dusk's thorn: the Thorn Abbess's growth). Ahead, the road is blocked by a Kern plashing of laid young oaks with stakes. Through a gap in the canopy, Kilfarrow's tower.
Shows: the road as a level space (banks, a barricade, wayside shrine, a body as a story beat), how dense the wood is at eye level, how the thorn sits on top of a real oakwood.
Checks: as for 01.

## 03 The black pools (added after M's feedback, 2026-12-20 21:06 UK)
M asked for more detail, a really eerie, swampy, very dusky place, "like you just stepped into the middle of a field in Ireland", and zone spaces that feel dangerous but are neither too open nor too small: room for a good number of packs.

Brief: last light, the sun long down, a rose-grey glow low in the sky and deep blue overhead. You step out of the oaks onto a root bank at the edge of a bog clearing deep in Doirewood. An old trackway (a *togher*) of split oak planks on sunken runners runs out across the bog, broken and sagging in places, with leaning marker posts. Black peat pools mirror the sky; mist lies on them knee-high and thins over the hummocks. The hummocks are sphagnum in rust-red, ochre and yellow-green with heather, purple moor-grass tussocks gone to straw, rushes thick at the pool edges and drifts of bog cotton. Bleached, barkless snags of trees the bog drowned lean out of it, ravens on them; black bog-oak stumps rise from the water, a few with teal Dusk fungus. A drowned red deer lies at an island edge, ribs through the hide, ravens at it; a cross-slab sinks into the peat beside the track; a pilgrim's satchel and staff lie dropped on the planks. A grey heron stands in the shallows on the left. In the middle of the pool ahead a Bog Body stands waist-deep, peat-black, a bog-oak post lashed across its back with hazel withies, head down, two small hostile green eyes. Far off through a gap in the wood, a Kern's fire: the way onward.

References: **Corlea trackway**, Co. Longford (Heritage Ireland; an Iron Age oak-plank road laid across the bog on runners, 148 BC): plank togher on runners. Irish raised bog surface (red and green Sphagnum hummocks, pools, bog cotton, heather, purple moor-grass). **Bog bodies** in the National Museum of Ireland (Old Croghan Man), and the bestiary's Bog Body (bog body + bog-oak post lashed with withies; heals in bog water). The bestiary's Grey Heron (support, bog edges). Bog oak: black preserved trunks surfacing from cut-away bog.

**Sized as a fighting space (M's direction):** the clearing is about 45 x 35 m, closed in on every side by oak and holly (dense enough to read as walls, with one gap for the way on). Inside, the pools break it into **four hummock islands of about 10-13 m across**, each big enough for one pack to stand on and be fought on, plus two small ones. The togher links them through **plank chokepoints** where the pools squeeze you onto 1.5 m of planks. Pools are obstacles and hazards (the Bog Body heals in them), so a pack can be pulled across a chokepoint, or caught on an island. The layout is a pattern for World, not a final map: in game terms about 4-6 packs plus the elite in the far pool.

Checks: hostile green only in the Bog Body's eyes; orange only in the far fire; teal fungus and violet thorn blooms small; no telegraph red; every object grounded (stumps sunk, planks on the peat, the deer half in the water).

## Look-and-fix passes for 03 (before/after in `00_before_after_black_pools.jpg`)
1. **Pass 1.** Too dark to read; the sunken runners under the planks were glossy and read as **railway rails**. **Fix:** matte runners sunk lower; sky and exposure lifted.
2. **Pass 2.** The mist was so thick the bog vanished into a flat grey band, and close trees blocked the view. **Fix:** mist thinned and made patchy (knee-high wisps on the pools); camera moved onto a root bank at the wood's edge, looking down over the bog; trees cleared round the camera.
3. **Pass 3.** The bog read, but the bog cotton was a sugar-speck scatter and the snags were one repeated shape. **Fix:** cotton in drifts at a third of the count; more snag shapes, more lean and size spread.
4. **Pass 4, first full size.** The bog-oak stumps were hexagonal blocks with flat tops; bracken in the lens drew diamond-chain patterns; the Bog Body was hidden behind a snag. **Fix:** stumps rounded and rotted; no bracken or brambles within 4 m of the camera; the Bog Body placed by a camera ray-cast test in open, unblocked water.
5. **Pass 5.** The new splintered stumps looked like glossy sea mines, and the Bog Body was a speck at 27 m. **Fix:** matte bog oak, rounded tops, smaller; the Bog Body brought to 18 m, near the centre.

## Known gaps for 03 (honest)
- **The snags are smooth, pale tubes** with tentacle-like curving limbs; no cracks, splits or bark remnants.
- **The Bog Body and heron are simple shapes** (blobs and tubes). They read as silhouettes in the mist, not up close.
- **The planks are clean and regular**; no moss, sag between runners or rot holes.
- **The sky is a flat gradient** with very faint cloud.
- **The far wood is a dark band**; at this light it reads as a wall (as intended), but has no depth.
- **Bracken at the bottom right still shows as flat frond cards.**

## Look-and-fix passes for 01 and 02 (before/after in `00_before_after.jpg`)
Eight half-size test passes, then four full-size passes, each looked at before the next. The sheet shows each view at pass 1, mid-way, the full-size render before the last fix, and the final.
1. **Pass 1, first build.** Problems: long dark bars floated in the air all over the cave view (the rags, whose positions were computed from a stale `matrix_world`, ended up round the scene origin, which is the cave mouth); oak trunks pale grey like beech (the moss mask almost never fired, and lichen covered everything); leaves a sparse black confetti; thorn cables read as thin black wires; heavy grey fog (monowash). **Fixes:** rags placed from a hand-built matrix; moss mask rewritten so moss covers the upper and lower trunk broken by noise; lichen reduced; leaves doubled, lighter bronze and olive with translucency; thorn cables thicker, lower, fewer; fog cut by half.
2. **Pass 2.** Problems: ferns, twigs and grass stood sideways or on end (particle hair instances align the object's local X with the hair, not Z); the cave walls were out of shot so there was no cave; the pilgrim was a grey blob. **Fixes:** every clump mesh is rotated so its Z becomes X before scattering; a tighter tunnel that frames the view; the pilgrim rebuilt as a woad brat cloth-simulated over a seated body proxy against a boulder.
3. **Pass 3.** Problems: the crag face round the mouth had a jagged boxy hole; cave rock read as white plaster with a crazed bark pattern; the cave floor was moss. **Fixes:** the tunnel horns out into the crag itself; a dedicated dark wet-rock material with seep streaks; the land drops under the tunnel so the floor is grit and scree.
4. **Pass 4.** Problems: the plashing was laid along the road, so it was invisible end-on; bright white specks (fungus glow clipping); thorn not thorny. **Fixes:** whole young oaks laid across the road from both sides with their crowns; fungus glow halved; bigger thorns.
5. **Pass 5.** Problems: from the cave you looked into the first trunks, not over the wood; rock still too shiny; a huge black puddle. **Fixes:** a deeper valley (19 m drop) and the slope below the cave cleared, so you see over the canopy; rock specular cut; puddle shrunk.
6. **Pass 6.** Problems: the whole valley vanished into fog; Kilfarrow's tower read as a factory chimney; the horizon read as sea. **Fixes:** the mist moved down into the valley bottom so the crowns stand out of it; a squat battered tower with stepped battlements and loops; far hills close the valley.
7. **Pass 7.** Problems: the tunnel floor made a flat shelf over the slope outside; scree stood up like teeth; the pilgrim was hidden by an oak. **Fixes:** the floor follows the slope, scree lies flat, sightlines to the pilgrim, the well and the camera kept clear of trees.
8. **Pass 8.** Problem: the pilgrim's cloth came from a cache made before the valley was deepened, so it hung 8 m in the air. **Fix:** cache cleared and re-simulated.
9. **Pass 9, first full-size renders.** Problems: the cave floor was a bare flat grey plane over 40% of the frame (empty ground); in 02, jagged bramble canes and diamond leaves filled the lens, holly leaves sparkled white, and the older skull read as a white ball on the road. **Fixes:** an uneven floor running down to the mouth, 700 scree stones with rockfall against the walls, and blown-in oak leaves; no brambles within 4 m of the road camera; holly less glossy; the skull darker and half-sunk in the moss.
10. **Pass 10.** Problem: the blown-in leaves stood up as orange tents. **Fix:** flatter leaves in a darker wet-litter material.
11. **Pass 11.** Problem: the wet leaves turned into white flakes (sky specular). **Fix:** specular cut and colour warmed.
12. **Pass 12.** Problem: a regimented row of identical sprouts stood across the cave mouth against the sky. It was the lower hart's-tongue ferns, all placed on one ring at the lip. **Fix:** they now grow at the foot of the walls; ferns and bracken also kept off the lip.

## Known gaps (honest)
- **The left wall of the cave is close to black.** It faces away from the opening; real photos would be dark too, but it is a large dark area.
- **The cave floor is a smooth grit surface with flat scree.** No puddles (the one tried read as a black hole), no footprints, no drip pools.
- **Oak leaves are flat cards.** Fine at a distance; close up (02 top right) they read as cut-out shapes. The moss pelt is a shader and bump, not geometry, so it has no fuzzy silhouette.
- **Thorn cables are smooth tubes** with small thorns; at full size they still read partly as dark cables or roots rather than briar.
- **The rags on the rag tree are small** and read as pale specks from the road.
- **The pilgrim is a shape under a cloak.** No hands, feet or face; the scallop token and skull are simple meshes.
- **No living animals** (no deer, heron or ravens) and no Kern figure at the plashing.
- **Kilfarrow is blocky** close up: boxes with loops, no tracery, no houses visible at this distance.
- **The campfire and its smoke** are hidden by the canopy in both frames.
- **A mossy fallen log at the right of the cave mouth reads like a bent green pipe**, and the edge where the cave floor meets the slope is a smooth ridge.
- **Holly leaves in 02 still catch small white highlights** on the left.
- **No ground fog in the road itself** and no light shafts; the low sun is too weak to cut rays through the canopy without washing the valley out.
