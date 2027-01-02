# Drowned Strand: look

How the zone's dressing, water, weather, light and grade are built. Layout, route, packs and markers are in [plan.md](plan.md); nothing here changes them.

## Who owns what

`dress_strand.gd` owns the ground colour, the plants and the tide's leavings, and calls the scripts below while `build_zone.gd` builds the zone. Each finds what it needs by landmark, pool name or a lamp's `why`, so a new layout only needs a rebuild.

| Script (`tools/world/levels/`) | Owns |
| --- | --- |
| `strand_wreck.gd` | The opening: the exile galley, her fallen mast and sail, the first camp and the cargo; and the second hulk |
| `strand_timber.gd` | Ship's carpentry for all of them: clinker planking that tears where the sea has had it, frames, spars, snapped ends, casks, crates, rope |
| `cloth_drape.gd` | Lets a sheet of cloth fall over spars and casks while the zone is built, and keeps where it comes to rest. Nothing is simulated in play |
| `strand_sail.gd` | Her striped sail over the yard and her carved stem with the beast's head (`strand_wreck.gd` extends it) |
| `strand_reeds.gd` | Reed beds and rotted stakes in the pools and channels (`strand.reed_beds`), and the big marram tussocks on the dunes |
| `strand_herald.gd` | The Wrack Herald's court: the fleet's banner, the sunk galley behind it, the ring of carved posts |
| `strand_marks.gd` | The castaways' fire-marks along the way (`strand.way_marks`); `_way_mark` in `coast_light.gd` lights them |
| `strand_works.gd` | Older ribs, round tower, booley huts, field walls, gate, cairns and waypoint stone, on the kit shared with Ballywrack and the lair; walls and gate piers are laid by `coast_walls.gd`, the tower and the huts by `coast_houses.gd` |
| `strand_rock.gd` | Basalt: the reef, the banks of the cliff path, rock-cut channel sides, fallen drums, on the uneven columns of `basalt_field.gd` |
| `strand_shore.gd` | What the sea and the shore people left: kelp heaps, the stranded whale's bones, the upturned currach, the sea chest and the clothes that fell out of it, the wrack cart |
| `shore_kit.gd` | Shapes any Act 1 zone can use: water-rounded stones, kelp straps, tapering tubes (bones, oars) |
| `strand_crossings.gd` | The two crossings: strakes on trestles at the weir, the fallen mast with its boards |
| `coast_water.gd` | Sea and channel surfaces, the swash film on the sand, the skirt and land apron past the bounds, mist sheets |
| `coast_weather.gd` | Rain, splashes on ground and water, spray, and the surf that bursts on the reef |
| `coast_light.gd` | Sky, fog, grade, lamps, flames, halos, embers, smoke, grass tint |
| `coast_contact.gd` | Soft shade under props |

Shaders are in `assets/shaders/world/`: `sea_water`, `coast_ground`, `coast_mist`, `coast_rain`, `coast_splash`, `fire_flame`, `fire_glow`, `contact_shade` and the shared `coast_common.gdshaderinc`.

**After a layout change or a merge conflict in `scenes/zones/act1/drowned_strand*`:** do not merge the scene by hand. Take either side and rebuild with the command in [the levels README](../../README.md#building-a-zone).

## Things worth knowing

- **Reflections.** Engine SSR finds almost nothing under the orthographic game camera, so it is off here. The water shader walks its own short mirrored ray (9 depth reads, and 7 more where it meets something). `VIEW` also fans out from the camera's centre when orthographic; use `eye_dir()`. A ray that passes well behind a thing fades out instead of counting as a hit, or it leaves dark dots in the water along the thing's rim. A thin post was still hit by one pixel in three and missed by the next, so each hit is also weighed with its two neighbours: a lone one fades.
- **Every lamp has a visible source.** `coast_light.gd` moves each layout lamp onto the flame, ember or lantern its `why` names, and warns at build time if none matches. The one exception is `SkyFill`, a weak shadowless sky light that keeps form on characters.
- **Highlights on water.** The stock light function takes `VIEW` too, which burnt one corner of the screen white over the channels. `sea_water` has its own `light()` with the true eye direction.
- **Puddles** on pale sand need the sky to win over the dark, or they read as holes; a mud lane (Ballywrack) must not have that, so `coast_ground` keys it on how pale the ground is.
- **Dunes** are thickets and blow-outs, not a carpet: `_bound()` in `dress_strand.gd` decides both where the marram grows and where the ground shows bare sand.
- **Turf ends in a torn edge.** Vertex colours are 1 m apart, so grass used to fade into sand like a stain. `coast_ground`'s `sod_edge` cuts it into ragged sods with a small dark step. It is off (0) by default, on banks steeper than a sod could hold, and on the climb, which is rotten rock and must stay pale (`terrain_uv2`). Cutting the climb too put the hero below the contrast limit there.
- **The edge changes along its length.** One jagged line everywhere read as cut paper. In broad stretches (`blown`) the wind has carried sand in over the grass, so the edge there is a wide, broken thinning with no lip; between them the sod still ends in a small shaded step. Keep the noise in `blown` low in frequency: long fine streaks look like a smeared brush.
- **The grazed floor is grown, not painted** (`_lawn`): two short lawn tufts under the ankle, and `SodLip` tufts leaning over the sand where the worn way ends. They read the way from `_way`, the same one-metre values the ground's vertices hold, so the tufts stand on the edge that is drawn. The shader adds moss, straw and thin patches under them. The middle of the way stays bare (`test_the_machair_is_grass_and_its_way_is_bare`), because the hero is read against that sand.
- **Shore stone is round.** `SHORE.stone()` with vertex alpha `SHORE.WORN` (0.035) is one worn, lichened stone. Do not use alpha 0.25 (one bare block) near the ground: that pattern darkens below about 2.6 m and turns a boulder into a black shard.
- **Rain falls in gusts, in drops of all sizes.** `rain_on_water()` in `coast_common.gdshaderinc` draws it on the sea, the pools and the puddles of all three Act 1 zones: small broken rings, dense in one place and nearly none a few metres on. One even ring to every square, as before, reads as bubbles from above. Act 3's pools still use the older `rain_ring()`.
- **Inland pools are still.** A pool with `reeds` sets `sea_water`'s `still`, so it has rain rings but no surf foam on its rim.
- **Small things are sown with their own seed** (`_small_things`: shells, single kelp straps, shingle, silverweed, daisies, ragwort), after all other planting, so changing them never moves a bush or a tuft. None are on the worn way.
- **Rock never hides the floor.** Each column is held under the line of sight from the camera to the walkable ground behind it.
- **The way is pale on purpose.** The hero is dark, so the worn way (layout key `strand.worn`) and the shell bars in the channel (`strand.shoals`) keep light ground behind him between fights. `hero_contrast.json` checks it every 10 m, with the hero's own light off.
- **Blown shell lifts the hero in the cliff's shade** (layout key `strand.blown_shell`). At the cliff turn and 360 m along, the rock shades the way and he had almost no margin. Pale shell sand blown onto the path there lightens the ground, not the light, so the shade stays. The effect is strongest in the middle of each round and gone at its rim.
- **The surf bursts where a wave can reach rock** (`strand.bursts`). The dresser walks in from the sea until the first column that stands clear of the water, so a rebuilt reef keeps its bursts. Each goes up once per wave (7.2 s), and each is out of step with the next. The emitters do not read the water shader's clock, so a burst can go up a little before or after the crest gets there.
- **Sea mist keeps out of the galley** (`_clear_of_hulls` in `coast_water.gd`). The mist sheets lie lower than her gunwale, so the planks cut them off and the mist read as milk standing in the boat.
- **Shadows are crisp at the foot and fade with height.** The sun's `light_angular_distance` is 0.8: a mast's or a man's shadow starts sharp, and the shade of a cliff ends in a fade a metre wide instead of a line across the pale sand. Above about 1, thin timbers throw a sieve of dots. The lair keeps 0.4 (`lair_light.gd`), as its stronger sun grains a wide soft shadow. Also, the contact shade here is weaker and tighter than the shared default, so things stand on the sand and not on a grey blot.
- **Timber has a grain direction.** On the clachan shader's timber, a vertex `UV` other than 0 is the way the fibres run (world x and z); `grain()` and `no_grain()` in `strand_timber.gd` set it. Without it the grain follows the world's axes, which is right for flat decks and wrong for anything bent or leaning.
- **Things under 0.12 m are drawn over by the contact shade.** Cloth, oars and boards on the sand must lie a little higher (`cloth_drape.gd`'s `lift`), or they come out as dark smudges.
- **What the hero can walk over is flat, broken or sunk.** `_cargo` scatters only such things, and none where a pack waits. Anything knee high has a collider and an `obstacles` circle in the layout, so the way goes round it.
- **The weir spills white** (layout: a pool's `weir` names its crossing). It is also what the hero's dark head and shoulders stand out against on the deck: over plain channel water he measured 7.5 of the 8 he needs.
- **No red light on the ground.** Attacks are announced by red circles, so the way-marks' pools are amber: in the picture green must stay above blue on lit sand. A lit mark throws no sun shadow: in that shadow only its own lamp was left and filled it with red. `test_strand_marks.gd` holds the lamp's colour.
- **Reeds need few, wide stems.** Many thin blades with a seed head each merge into a scaly haystack at the game camera. Every clump is held under the line of sight to the floor behind it, as `turf_blade` has no cutaway.
- **The lost yard at the fallen mast is a rail** (prop `lost_yard`). A click across the channel walks him straight at the water; he slides along the yard onto the boards. Before, 15 of 60 clicks pinned him behind a round rock there. Keep a rock out of the corner between rail and deck.
- **Worn stone lays its pattern along the camera** (`clachan.gdshader`, vertex alpha about 0.035). Axes taken from a stone's bent normals swing the pattern by metres far from the world's middle, and the lichen broke into flickering dots.
- **Contact shade.** SSAO is faint at this camera, so small shade quads ground the props.
- **Flicker** is one looping animation, not a script.
- **Colour.** Orange is only fire and ember, the one green is the Herald's witch-light, shadows are navy and never pure black.

## Budget

Estimated from the code, NOT measured on a GPU (the cloud has none): about 3 to 4 ms at 1080p on an RTX 2060. The water's reflection march and the overlapping mist sheets cost most. Limits kept by `tests/unit/test_drowned_strand_look.gd`: two shadowed lamps in the zone, 1,500 particles per emitter, every emitter culled by its 40 m chunk.
