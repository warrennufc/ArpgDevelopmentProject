# The Drowned Strand (Act 1, zone 1): level plan

![Drowned Strand level plan](plan_layout.png)

The image is drawn by code from the layout data (`python3 tools/world/levels/zone_plan.py data/world/levels/act1/drowned_strand.json plan_layout.png`), so every size and position here is the one the game uses. North is up, the grid is 10 m, and the blue diamond shows one screen at the game camera (32 x 31 m of ground).

## What the zone is

The Drowned Strand is where the game starts. The hero wakes beside the wreck of the exile galley they came ashore on, on a grey Connacht strand in the hour after a storm. The sea is on the west, steady rain falls, and sea fog closes the view within a few dune ridges. The way on leads north up the strand, then inland through the dune slacks, where the flooded hollows have become living sea channels. The hero crosses those on a torn fish weir and a fallen mast. Past the broken round tower on its knoll, the route crosses the machair and climbs a basalt cliff path to Ballywrack, the clachan on the clifftop. The zone answers M's brief for the starting area (20 Dec): show where you come from (the wreck and the sea) and where you are going (inland, toward the light).

## References (named first)

1. **Starting-wreck pack, `2026-12-20-starting-wreck` (PR 77)**. `01_wreck_on_the_strand` has the 17 m galley beached bow-up and heeled, its mast snapped, the madder-striped sail heaped on the fallen yard, the cargo trail to the surf, the basalt reef, the strandline wrack and the castaway's camp (fire, pot on a tripod, sail-cloth lean-to on two oars, sea chest). `02_the_way_inland` has the trodden gap through the marram, the rag tree, the beach-stone cairn and the lit window far off: the first objective.
2. **Living-sea pack, `2026-12-19-drowned-strand-living-sea` (PR 53, issue #47)**: channels braid through the dune slacks, with surf on both banks, rain rings and foam lines. A half-drowned stake-and-wattle fish weir is torn open in the middle, the ribs of an older galley list on the far bank, and the round tower stands grey in the fog. Weirs and wrecks are the natural chokepoints, and fog closes the view at about three ridges.
3. **Dunes pack, `2026-12-19-drowned-strand-dunes`**: sinuous dune ridges, tall reeds and marram, constant rain and fog. The player's warm light is the safe circle.
4. **Ballywrack pack, `2026-12-20-ballywrack`**, with M's note of 20 Dec 19:48 UK: Ballywrack is entered after the beach, on the clifftop above the strand. The gorse is yellow in winter.
5. **Act 1 reference** (`docs/art/inspiration/reference/act1-drowned-strand.md`): machair, marram, dune slacks, wrack, storm-beach cobbles, Irish intertidal fish weirs, round towers, booley huts, columnar basalt and dolerite cliffs.
6. **Bestiary, Act 1 (PR 50)**: Sluagh Wretch (swarmer, dune hollows and wreck debris), Drowned Oarsman (chaser, channel banks), Wreck Octopus (ranged, flooded hulls), Shellback Crab (bruiser, tidelines), Grey Seal (ambusher, fixed seal holes in the channels), Merrow (support, sandbars at reed edges), Carrion Gull (neutral), Barnacle Hulk (elite, hull clearings 8 m+), Wrack Herald (elite caster, channel heads). The Each-uisce (deep channels only) is held back for a later Act 1 zone.
7. **Story (project memory story.md)**: the hero is a nobody from a wrecked exile ship. Act 1 runs Drowned Strand, then Ballywrack, then the Wrack Mother.
8. **M's rules**: dangerous zones, neither too open nor too small, with room for a good number of packs (20 Dec). Graphical ambience with visible light sources (21 Dec). Linear hand-built zones joined by waypoints. Death respawns at the zone start. Difficulty is fixed per zone.

## Size

- Bounds are 260 x 292 m. Walkable ground is about 5,800 m² (8%); the rest is sea, channels, marram dunes and cliff.
- One route, **453 m** to walk from the player spawn to the exit. No ground lies more than 15 m off it.
- **26 pack markers, 102 mobs** (22 per 100 m of route, inside the 18 to 40 band): 18 normal packs, 3 rare, 2 elite (Barnacle Hulk, Wrack Herald), 1 neutral (gulls) and 2 ambushers (Grey Seals). The widest stretch with no pack is 29 m, after a 35 m calm start. This is the first zone of the game, so the opening fights are small (4 Wretches, then 2 Crabs) and it builds to the two elites and a rare pack on the clifftop.
- At 6 m/s the zone is about 75 seconds of running end to end. A first clear should take 8 to 10 minutes (an estimate; nobody has played it yet).

## The route

| # | Space | Size | What happens | From the packs |
| --- | --- | --- | --- | --- |
| 1 | **Wreck strand** (entrance, player spawn) | 32 x 26 m | The hero starts at the castaway's camp beside the galley; the sea is behind | starting-wreck 01: galley, camp, cargo trail, reef |
| 2 | **The strand** | 12-16 m wide | North along the surf; first fight: 4 Sluagh Wretches in the wreck debris (pack 1) | starting-wreck 01: basalt reef, strandline |
| 3 | **Strand bight** | 26 x 24 m | 2 Shellback Crabs on the tideline (pack 2), then Wretches and Oarsmen where the strand turns inland (pack 3) | wrack heaps (Ballywrack's name); the bones of a stranded whale lie at the dune foot (PROPOSED for Story) |
| 4 | **Slack way** | 6-8 m | Into the dunes; 3 Wretches hold the track to the weir (pack 4) | dunes pack |
| 5 | **Fish weir** | **1.8 m catwalk, 8.5 m long** | The only crossing of the weir channel; a Grey Seal waits in its seal hole beside it (pack 5); 6 Wretches wait just beyond (pack 6) | living-sea 01/02: torn weir, ribs on the far bank |
| 6 | **Dune hollow** | 26 x 20 m | Rare pack: Wretches and Oarsmen (pack 7). Half-buried boat ribs lie across the hollow as cover, and storm wrack chokes its mouth | dunes pack, living-sea ribs |
| 7 | **Hulk track** | 6 m, bending | 4 Wretches between the dunes (pack 8) | |
| 8 | **Second hulk's cove** | 23 x 19 m | The Barnacle Hulk (elite, pack 10) holds the way on to the tower. Wretches and Oarsmen lurk in the lee of the stove-in hull (pack 9), a Wreck Octopus sits at the flooded side (pack 11), spilled cargo lies between | bestiary: hull clearings 8 m+ |
| 9 | **Wreck way** | 6-7 m, rising 2 m | 3 Shellback Crabs beside a sunk boat's ribs (pack 12), 4 Oarsmen on the crest under the tower (pack 13) | living-sea: ribs on the bank |
| 10 | **Tower knoll** (WAYPOINT and save) | 26 x 22 m at +2.5 m | The broken round tower, with someone's fire glowing in its door; the rag tree and a cairn; gulls lift off (neutral, pack 14) | dunes 01, living-sea 01, starting-wreck 02 |
| 11 | **Fallen mast** | **2.0 m deck, 15.5 m long** | The only crossing of the knoll channel: a galley mast with hatch boards lashed beside it; a Grey Seal (pack 15) | living-sea: wrecks as crossings |
| 12 | **Machair** | 40 x 28 m, in two lanes | 7 Wretches at the mouth (pack 16). A reed pool splits the field: the **north lane** has the Merrow on her sandbar (rare, pack 17), the **south lane** has Oarsmen and Crabs among a booley ruin and field walls (pack 18). The lanes meet again at 5 Wretches (pack 19) | Act 1 reference: machair, booley huts |
| 13 | **Herald's inlet** | 22 x 18 m | The Wrack Herald (elite, pack 20) under the drowned fleet's great banner, in a half-ring of carved posts, lit by a green Sluagh corpse-light, holds the way to the cliff | bestiary: channel heads |
| 14 | **Storm wall** | **3 m gap** | A tumbled field wall across the headland; 4 Oarsmen hold the gap (pack 21) | Act 1 reference: drystone field walls |
| 15 | **Cliff path** | 5-7 m, climbing 12.4 m in three legs | 5 Wretches at the foot (pack 22), then Oarsmen, Wretches and a mixed pack on each leg (packs 23 to 25); basalt columns break through the bank behind the path | Act 1 geology: columnar basalt |
| 16 | **Clifftop** (EXIT to Ballywrack) | 24 x 18 m at +14 m | Rare pack (pack 26) before Ballywrack's bawn gate, with a lantern on the gate post and a cabin's lit window beyond | Ballywrack pack, M's clifftop note |

## Why this shape

The strand runs along the sea so the start shows where the hero comes from. The route then turns inland, so each step is a step toward Ballywrack.

It is **one way through** (M, 21 Dec; [../../README.md](../../README.md), "One way through"). The first build had the hulk and the Herald's inlet as dead-end side branches of 48 m and 43 m. Now the hulk's cove lies between the dune hollow and the tower knoll, the old direct dune track is gone, and the machair leads on through the inlet to the cliff. Both elites stand on the only way forward. `zone_plan.py` reports no dead end, no pack off the route, no long empty stretch, and mob density in the band. `tests/unit/test_zone_drowned_strand.gd` checks the same limits on the baked navmesh.

The detail is along the route: two channel crossings and a wall gap as chokepoints, ribs, cargo and walls as cover, and two lanes on the machair that rejoin. The waypoint sits at the round tower near the middle.

## Chokepoints and hazards

- Fish weir catwalk: 1.8 m. Fallen mast deck: 2.0 m. Rails stop the hero stepping off into the channels.
- Storm wall gap: 3 m.
- Cliff path: 5 m at its narrowest (the switchback ledge).
- The sea and the channels are blocked water. The shoreline is the zone edge, so the hero and the mobs stop at the surf.
- For whoever builds the Wrack Herald: this court's fixed banner (8 m, the zone's only hostile green light) stands 10 m from his pack. The banner he plants in the fight needs its own glow and ground mark, or players will strike the fixed one.
- PROPOSED for Design and World: the tide (issue #47). The channels and seal holes are fixed for now. The layout gives each channel its own water level, so a tide system can move them later.

## Mood and graphical ambience

- **Light**: a cold, diffuse overcast key light from the west and neutral grey ambient. Warm light comes only from fire: the castaway's fire (a shadowed omni), the fire in the round tower's door, the waypoint ember, nine fire-marks that lead along the way (two more have burnt out) and Ballywrack's gate lantern. Hostile green appears only on the Wrack Herald's witch-light.
- **Weather**: constant rain (one GPU emitter per 40 m chunk with walkable ground, so the camera draws only what it sees), sea spray puffs along the surf, exponential and volumetric fog, and mist lying on the channels.
- **Water**: a new `sea_water` shader for the sea and the channels. It has a slow swell, surf bands that travel shoreward and break into lace, rain rings, and a glassy finish with screen-space reflection.
- **Ground**: wet and dry sand, a ragged strandline of wrack, marram-grey dune crests, machair turf, and basalt on the steep cliff faces. The climb from +2 m to +12 m is worn to pale grit between the rock walls, so the hero and dark mobs show on it; the clifftop is grass again. Every fight is measured for the mobs and the hero (`mob_contrast.json`, `hero_contrast.json`). Steep wet banks are kept matt so they never mirror the pale sky.
- **Colour within the palette rules**: madder-red sail stripes, yellow gorse flowers, coloured rags on the rag tree. Orange is used only for fire.
- **Climate**: `cold_coast` (the Act 1 profile in `data/climate/`), so the hero's breath shows.

## How it was built

`tools/world/levels/build_zone.gd` reads `data/world/levels/act1/drowned_strand.json` and writes `scenes/zones/act1/drowned_strand.tscn`, following the shared layout in [../../README.md](../../README.md). The layout names the strand dresser, `tools/world/levels/dress_strand.gd` (see [look.md](look.md)), which owns the ground colour, the sea surface, the plants, the wrecks and props, the crossings, the rain and the spray. The shared builder gained two generic, opt-in features that leave other zones unchanged:

- **`sea`**: a shoreline polygon and a level. The polygon is blocked water, like a pool. The ground shelves away under it, and the zone-edge walls follow the shoreline. The dresser draws the sea itself, as a grid per 40 m chunk plus a skirt out to the horizon.
- **`level` on a pool**: a channel joined to the sea sits at a level you choose. Its surface is not clipped by height, so the waterline follows the terrain instead of 0.5 m steps.

A dresser may also supply `water_shader()`.

## Known gaps (honest, PLACEHOLDER, issues #125 and #136)

- **Shared systems** (World & Levels, issue #125): waypoint travel and saving, the pack spawner, zone loading and transitions. The markers are in place; the preview fills each pack with dark capsule stand-ins.
- **Look** is still short of the concept packs' photoreal finish. The galley, sail and camp are modelled in code without painted textures, and the galley's planks have no scarfs or caulking. Her carved head shows only from about 12 m north of the camp, and from the spawn itself she lies just past the top of the picture.
- **Machair** floor is kept short and quiet so fights read. It has daisies, silverweed and ragwort, but the plants are small and simple. Dark stand-in mobs merge with shadow until the real models arrive.
- **Whale bones** on the strand bight are PROPOSED: Story has not confirmed them. They sit off the way and nothing depends on them.
- **Surf bursts** on the reef keep the waves' beat but are not tied to the drawn crest, so some go up slightly early or late.
- **Basalt**: the sheer channel sides at the weir are rockier than the living-sea pack's sand banks.
- **Ballywrack** shows only as a bawn wall, a gate and one cabin roof past the exit. The town is the next zone.
- **No tide** yet (issue #47): the channels are fixed.
- **Performance** is not measured on the minimum spec; this cloud has no GPU. The budget choices: terrain and every plant, wrack and stone scatter are chunked by 40 m so the camera culls them. Plants are low-poly blade tufts with shadows off. There are 2 shadowed lamps in the zone, and 1,400 rain streaks per chunk.
