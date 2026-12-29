# The Drowned Strand: the living sea between the dunes

**PLACEHOLDER (#349):** QA found parts of these pictures that still read as fake against the real reference, and they were not redrawn, because Inspiration moved on to building the levels. The open flaws are listed in #349. Use the research and the brief with confidence, and the pictures with that list beside them.

For: issue #47 (living sea in the dune channels: tide, surf on both banks, rain rings, reeds, rain, fog). A photoreal follow-up to the canvas storyboard in `../2026-12-19-drowned-strand-dunes/`. Standalone concept art for World, Art and Design to translate into the game; not a game view.

Both images come from one Blender scene (`01_channels_flood_tide.py`); `02_low_at_the_weir.py` re-runs it with the crouched camera. Rendered with Cycles at 1600x900, 40 samples, denoised, then `tools/art/inspiration/blender/post.py` for rain, grade and grain.

## 01 The channels at flood tide
Brief: eye level from a marram-crowned dune shoulder on a Connacht *machair* coast at flood tide, looking down a sea channel that winds through the flooded *dune slacks* and is lost in sea fog within a few ridges; a second channel braids in from the left. The tide runs up the channel toward us: low chop, foam lines drifting with the current, lacy surf on both banks, rain ringing the water. Tall wet marram frames the near left and right; the near dune is matted with flattened tufts. Mid-ground: a half-drowned *fish weir* of leaning stakes and woven wattle crosses the channel, torn open in the middle; on the far bank the ribs, keel and high stem post of a wrecked Gaelic *galley* list into the sand. On the headland a broken *round tower* stands grey in the fog. The Stranger stands at the waterline in a soaked dark *brat*, hood up, the chest ember the only warm light; a pair of Sluagh eyes watches from the far reeds. Overcast, cold grey-blue, constant rain.
References: [Act 1 reference file](../reference/act1-drowned-strand.md): machair, dune slack, marram, fish weir (new sources added), galley/birlinn, round tower, brat.
Checks: orange only on the ember; hostile green only on the Sluagh eyes; the figure reads first through the warm light; distance dies to fog.

## 02 Low at the weir
Brief: the same channel from a crouched viewpoint standing in the shallows just below the weir, lens a hand's height above the water. The broken weir line runs across the frame, stakes doubled in the dark water; wattle rails sag where the tide has torn them; the galley's stem post and ribs rise on the far bank; the round tower is a ghost in the fog; Sluagh eyes in the dune grass on the left. Rain rings and wind chop on the surface, foam lines carried up-channel. Shows the wading depth and how stakes and wreckage break the current, for Design's water rules (#47).
References: as 01; Irish intertidal fish weirs are rows of posts with wattle panels set across tidal channels, mostly early medieval to post-medieval (see sources in the reference file).
Checks: no orange in frame; hostile green only on the Sluagh eyes; nothing floating.

## What this shows for #47
- Water rises into the dune hollows; the banks are wet dark sand with a foam lace line, dry pale sand above.
- Weirs and wrecks are the natural cover and choke points in a channel; a torn gap in a weir is a readable path.
- Fog closes the view at about three dune ridges, so the channel itself is the guide line.

## Known gaps (improve next)
- Foam lace along the banks reads well at distance but turns into flat slabs up close; it is dropped near the camera in 02. A proper shoreline foam (shader driven by distance to the bank) would fix it.
- Marram is single-colour blades with no seed heads or wet sheen variation; the near dune in 01 still reads a little smooth and green.
- The Stranger is a simple mantle silhouette; it only works at distance.
- Surf does not break: the channel water needs small breaking wavelets where the flood tide meets the weir.
