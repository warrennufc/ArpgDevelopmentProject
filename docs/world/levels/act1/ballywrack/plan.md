# Ballywrack (Act 1 town): level plan

A small fishing town on the clifftop above the Drowned Strand, living off wrecks. The hero climbs out of the storm through a gate in the headland's wall and finds lit doors, a fire of wreck timber and the first friendly faces in the game. It is a hub, not a combat zone (README, "Towns").

- Layout data: [`data/world/levels/act1/ballywrack.json`](../../../../../data/world/levels/act1/ballywrack.json)
- Scene: `scenes/zones/act1/ballywrack.tscn`, built by `tools/world/levels/build_zone.gd` with `dress_ballywrack.gd` (+ `ballywrack_buildings.gd`, `ballywrack_yard.gd`, `ballywrack_tower.gd`, `ballywrack_goods.gd`, `ballywrack_stair.gd`, `beacon_gate.gd`, `ballywrack_light.gd`, `ballywrack_rock.gd`, `ballywrack_water.gd`, `ballywrack_folk.gd` and `ballywrack_people.gd`), on top of the Act 1 coast dresser
- Shared contract: [../../README.md](../../README.md)
- Smoke tests: `tests/unit/test_zone_ballywrack.gd`, `test_act1_laid_walls.gd`, `test_act1_tower_house.gd` and `test_act1_landmarks.gd`
- PLACEHOLDER gaps: issue #175 (this town), #125 (shared waypoint and zone loading)

![Ballywrack level plan](plan_layout.png)

## References

- **Concept pack**: Ballywrack, `docs/art/inspiration/2026-12-20-ballywrack` (PR 77): roped thatch, rubble walls, lit doors, fish racks, coloured washing, a puddled track, drystone walls, currachs, and the tower house with a fire on its roof.
- **M's direction (20 Dec)**: "a little town you enter after the beach area", set on the cliffside, and less bare than the concept.
- **Real places**: Rockfleet (a tower house standing in the tide), Dunbeg and the other promontory forts (a wall across the neck of a headland), clachan villages (cabins in a loose string along a lane, with lazy beds behind).

## Size and flow

| | |
| --- | --- |
| Bounds | 156 x 156 m; most of it is sea |
| Straight through | 124 m entrance to exit, about 4 screens |
| The green | 28 x 24 m, one screen: the fire, the waypoint, the smith, the stash, the stall, the well and the story NPC |
| Services | 5 open, 4 waiting for a rescue; the furthest is 31 m from the waypoint |
| People | 24, plus the 4 keepers of the open services |
| Packs | none |
| Exit | the stair gate, to `act1_wrack_mothers_lair` (PROPOSED id) |

## Areas, in order

1. **The bawn gate.** Two stone drums across the headland's neck, a galley's carved stem built into the gate, one lantern and two watchmen.
2. **The wet lane.** Cabins on the left with light under their doors, fish racks, a woman gutting the catch and a net-mender; a drystone wall and upturned currachs on the cliff side.
3. **The green** (waypoint). The waypoint stone stands north-west of the way through, so it never covers the hero. The town sits on settles round a fire of wreck timber: two drinkers, a nurse and a child, an old man telling a story, and a dog. The smithy is an upturned galley hull on rubble walls. The wrack-wife (story) stands at the long house door, the stash is a sea chest under a propped currach, the salvor sells wreck goods from a striped stall, and the holy well and rag tree give the skill reset.
4. **The beacon yard.** A working yard on the cliff edge: a derrick made from a galley's yard with two men on its rope, sawn wreck ribs, stacked timber. The cold smokehouse, lamp bench and beacon pile wait here for their keepers.
5. **The tower house.** The sea lord's tower stands on its own rock below the cliff, so the hero looks down on its slates, its stepped battlements and the watch fire in the corner turret. Its bridge is barred.
6. **The way down.** Stone steps past a burnt cabin and grazing sheep, falling from 12 m to 6 m above the sea.
7. **The stair gate.** The stem and the sternpost of a wrecked galley, reared either side of the way and bound together over it, so one walks out as into a pair of jaws. Her bow planking is the barricade; a bell hangs in the arch, a lantern on each post. The foot of the same stair in the lair has the same gate (`beacon_gate.gd`). Before it, three empty graves with oars stood in them for those who did not come back (the gate's bell and the graves are PROPOSED for Story). Beyond it is the dead lighthouse.

## Town growth

Four pitches are built cold and dark: the smokehouse (food buffs), the lamp bench (light radius), the herb cabin (life regeneration) and the beacon pile (campfires). Each `Markers/Services` marker carries `open = false` and `unlocked_by`. How a rescue happens and how the pitch lights up is for Story and Design (issue #175).

## People

PLACEHOLDER until Art's townsfolk and Animation's idles exist (issue #175): each is a still, modelled figure at a job that reads from the game camera, on Act 4's shared body kit (`hospice_people.gd`). `ballywrack_people.gd` adds this town's trades (net, gutting knife, creel, derrick rope, balance, mether, tongs) and `ballywrack_folk.gd` says who wears what. A layout entry's `look` names the figure, `mantle` recolours it, `on_settle` seats it on a fireside bench and `rope_to` `[x, y, height]` says what its rope is made fast to. Only their mantles move: `folk_cloth.gdshader` lets the storm lift the loose cloth.

## Lighting and weather

The strand's storm (climate `cold_coast`), later in the same dusk. Every lamp names its source: the town fire, the forge, hearths through open doors and windows, lanterns, candles at the well and the watch fire. Three lamps cast shadows. The lit side of town leads the hero in; the yard is dim on purpose, because its keepers are missing.

Lamp posts stand on the up-screen side of the lanes, never down-screen of them: a post is 2.4 m tall and covers the hero from 3.2 m away. `test_nobody_works_in_front_of_the_way` checks posts, figureheads and people alike.

## Ground

The shader is `clachan_ground`. A shore town paves with what it throws away: crushed cockle and limpet shell trodden into the mud (PROPOSED for Story), with flat beach cobbles set in a causeway down the lanes, round the salvage fire and at every door. The turf stays dark, so the paved way leads the eye through town and the hero reads against it. `hero_contrast.json` measures him every 10 m and before each open keeper, and `test_the_hero_stands_out_all_over_town` holds it.

## Thatch

`clachan`'s thatch is one thick coat of straw combed down the slope: rain runs, moss, and only broken traces of the coats beneath. Even rows of laps read as slates from the game camera. `_rope_net` ties it down with crossing ropes that girdle the whole roof and run down each hip to weight stones, as in the concept pack.

## Stone and timber

`ballywrack_goods.gd` remakes the town's older, boxier pieces in the Drowned Strand's way of building. Yard walls are in `coast_walls.gd` and the cabins, the smithy and its hearth in `coast_houses.gd`, both shared with the strand: each stone is dropped into the lowest gap left by the ones under it (`drystone.gd`), so no level course runs along a wall, over a dark core, with gathered stones on edge along its top. Where the winter has thrown some down, they lie at its foot. The tower house (`ballywrack_tower.gd`) is laid the same way from 7.4 m up, with long and short corner stones, split slates and a box over its door; nobody in town can see it lower down, so the wall there is plain, and `test_act1_tower_house.gd` holds that. The holy well is a beehive of field stones round a dressed mouth. The way down to the stair is broad beach slabs, worn pale in the middle, drawn no more than 7 cm above the ramp the hero really walks on. The outcrops and the walling stones are cut by `split_stone.gd`, which finds every face of a rock from the planes that cut it: true corners, no holes, few triangles. An outcrop is lifted in tilted beds, opened by wedge-shaped joints, pale with lichen on top and broken off sheer on the side the camera sees, with what came off lying at its foot (never on the way). `shore_kit.gd` makes the round stones the sea has had. Currachs, casks, carts and crates are the strand's own, and the currachs here show their laths and a boarded stern. The bonfire waiting for the stair gate, the wreck's ribs, the timber stacks and the lamp posts are drawn again too. Gulls work both middens.

## Camera rule

The camera looks north-west, so cabins stand on the north-west side and only low things stand on the cliff side. The one tall building is on the sea rock, 14 m lower. The cliff is standing basalt in broken tiers with slipped blocks (`ballywrack_rock.gd`), and never rises above the turf. Its columns are of very different widths and break off in knots, with grass on the ledges between, so the brink does not read as a palisade. The turf ends in a sheer edge, so the columns along it stand just over its highest corner, and thin ones fill the slivers where three big ones do not meet: otherwise both show as black slots. `test_no_basalt_stands_on_the_walkable_floor` keeps them out of the lanes. Six sea stacks (`skerries` in the layout) stand off the headland where the camera sees water, by the gate and by the stair gate, and the swell breaks white on them. `test_the_hero_stays_in_view_on_the_way_through` walks the whole route. `test_nobody_works_in_front_of_the_way` keeps people and washing off the ground just south-east of the lanes, where they would cover the hero in the middle three metres. `test_nothing_hides_the_people` casts rays from every service, the waypoint, the spawn and the exit toward the camera.

## Performance

About 1.07 million triangles on the green, the heaviest view (shadow passes included), and at most 314 draw calls. With a full fight on the green it is 2.21 million of the 2.5 million allowed, and at most 504 draw calls. Laid stones cast no shadow of their own; the dark heart of each wall does. The furze is cut into 12 m chunks, because a chunk is drawn whole when any of it is in view. Every view is in `draw_load.json`, and the zone test holds the limits (PROPOSED: 1.4 million, 1,100). Frame rate is not measured on the minimum spec (issue #175).
