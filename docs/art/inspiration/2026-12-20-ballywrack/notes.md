# Ballywrack: the Act 1 town at dusk

**PLACEHOLDER (#349):** QA found parts of these pictures that still read as fake against the real reference, and they were not redrawn, because Inspiration moved on to building the levels. The open flaws are listed in #349. Use the research and the brief with confidence, and the pictures with that list beside them.

For: M's direction, 2026-12-20 18:15 UK. M asked for inspiration for every zone named in the writing, photoreal enough to feel like you are actually there, because it can all be turned into the game. Ballywrack is the first after the Drowned Strand: the Act 1 town of wreckers and wrack-gatherers where the castaway first finds people. These are standalone concept art, not a game view. World, Art and Design can read the place from them; the game's isometric layout comes later.

Both images come from `01_ballywrack_at_dusk.py`. `02_the_harbour_and_the_tower.py` re-runs it with the harbour camera. The shared helpers (materials, wood, casks, cloth, grass clumps) now live in `tools/art/inspiration/blender/scene_kit.py`, pulled out of the starting-wreck scene so the per-act agents can reuse them. Rendered with Cycles at 1600x900, 48 samples, denoised, then `RAIN=0.35 SAT=1.0 tools/art/inspiration/blender/post.py`. Each frame takes about 4 minutes on 4 CPU cores.

## References first
Full notes and sources are in the [Act 1 reference file](../reference/act1-drowned-strand.md), section "Ballywrack, the Act 1 town".
- **Clachan**: an unplanned cluster of cabins worked as a group, with lazy-bed strips and small dry-stone enclosures. Matched: eight cabins set at odd angles along a track, field walls in a tangle, lazy-bed ridges.
- **West-coast cabins**: rubble walls about 2 m high with rounded corners, one door, a tiny window, hipped thatch held down by a net of *súgán* ropes with hanging stones. Matched: rounded-corner walls, rope nets lying on the thatch, weight stones at the eaves, smoke seeping out at the ridge.
- **Rockfleet (Carrickahowley), Co. Mayo**: Gráinne Ní Mháille's tower house on a rock in a sea inlet, with boats moored below. Matched: a battered-base tower on a knoll over the water, loop windows, machicolation, corner bartizan, stepped crenellations, a steep stone-slated roof with chimneys inside the wall-walk, and a bawn wall.
- **Shore life**: currachs stored upside down on stones, fish split and dried on racks, wrack drying on walls for the fields, turf ricks by each door.
- **Colour the land really has**: winter grass stays green in the west of Ireland; gorse flowers yellow through the winter; cloth was saffron, madder red, woad blue, or undyed.
- M's palette rules: orange only for fire and beacons. Here that is the beacon on the tower roof, the hearths showing through doors and windows, and two lit loops in the tower. No hostile green.

## 01 Ballywrack at dusk, from the track
Brief: eye level on the wet, sunken track into town at dusk, after rain. Puddles in the ruts reflect the sky. A dry-stone wall of gathered field stones runs close on the right. Rough green winter grass and rushes, with a few gorse bushes, cover the slope on the left down to a pebble shore and the grey inlet. Ahead, eight low cabins with rubble walls and old roped thatch sit at odd angles. Hearth light shows in their doors and tiny windows, and smoke seeps through the ridges. In front of the nearest cabin, split fish hang drying on a rack; past it, a line of washing hangs (a saffron léine, a madder brat, undyed and woad-blue cloth). There is a churn, a cask, salvaged ship timber and turf ricks. Above the roofs, the tower house stands on its knoll over the inlet, with two loops lit and the beacon burning in its iron basket on the roof.
Checks: orange only in fire and beacon light; the madder and saffron cloth are dull natural dyes, not signal colours; no hostile green; every object grounded (shadows checked).

## 02 The harbour and the tower
Brief: from the shingle shore south of the town, looking north up the inlet. Boulders and weed run along the waterline. Currachs lie upside down on stones above the tide, and others ride at their moorings. The tower house rises on its rocky knoll out of the mist, its bawn wall round its foot and the beacon lit on its roof. The cabins step up the slope on the right with hearth light in a doorway.
Checks: as for 01.

## Look-and-fix passes (before/after in `00_before_after.jpg`)
1. **Pass 1, first build.** Problems: the walls were a voronoi displacement and looked like crazy paving; the cabin walls were buried under the thatch; the fish racks read as bunting. The scene took over 10 minutes just to build, because about 800 turf sods were made with `bpy.ops` next to about 12,000 wall stones. **Fixes:** walls are now built from instanced fieldstones in courses with a cope row; cabin bases follow the ground; sods are linked duplicates (build plus render now 75 s at half size).
2. **Pass 2.** Problems: the wall stones were smooth egg shapes overlapping into "sausages" with painted joint lines; the ground was grey and shiny like wet plaster; the fish racks were pale bleached poles that looked like football goals; the whole frame was grey monowash. **Fixes:** fieldstones are angular convex-hull slabs, jumbled, with real gaps and no painted joints; the turf is green and matte; racks are dark weathered wood; fish are bigger and darker.
3. **Pass 3.** Problems: the tower was a smooth concrete box; its top was cut off by the frame; doors and hearths didn't show; there was nothing for the eye to find but grey. **Fixes:** coursed-rubble tower material (wandering courses, lime mortar, rain streaks, damp green foot), a stone-slated roof with chimney stacks, the camera tilted up so the tower and beacon sit in the sky, taller cabin walls with lit doors and windows, and a washing line in real period dyes. Gorse added along the walls.
4. **Pass 4, full-size check.** Problems: the thatch ropes stood above the roofs like hooks; the fish read as pale teeth in a row; the washing was flat boards; gorse was outside the frame. **Fixes:** ropes lie on the thatch; fish are split, tail-hung, irregular and darker; the washing has deep folds and a sagging hem; gorse moved into the foreground fields with brighter flowers.
5. **Harbour view, 3 tests.** Problems: the first camera sat against a cabin, with overturned currachs as giant black beans in front of the lens; the tower was cropped. The currachs were too round and glossy. **Fixes:** the camera moved back along the shore with a wider lens; currachs rebuilt with a pointed bow, square transom, flat floor, gunwale rail and dull tarred skin.

## Known gaps (honest)
- **The tower's stonework is faint at this distance.** It reads as dark stone with streaks rather than clear courses; close-ups would need real geometry or a displacement pass.
- **No people or animals.** A town at dusk would have a figure in a doorway, a dog, a cow or hens. Hard to make lifelike in Blender without a figure kit; the castaway body could be reused.
- **The windows are flat glowing panels** on the wall rather than openings with depth.
- **Thatch is one smooth form with a straw texture**: no fringe of straw at the eaves, no sagging patches or repairs. At the hipped ends the rope net still lifts off the thatch (visible in 02).
- **The currachs are simple**: no ribs, oars or thole pins visible.
- **Gorse flowers barely read** at dusk; the bushes look like dark lumps from a distance.
- **Lazy beds don't read** from this eye level, and the turf ricks are hidden behind cabins.
- **Sky is a painted noise gradient**, and the rain is a 2D overlay.
- **The beacon flame lights its smoke into a vertical streak** that reads a little like a lamp beam.
