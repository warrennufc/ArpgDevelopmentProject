# Hospice of the Last Lantern (Act 4 town): level plan

The act's town: pilgrims camped in the court of a ruined hospital inside the rath's broken inner gate, round a stone lantern whose light never went out. The hero climbs a candle-lit road out of the star-glass crater, comes in through the gate, and finds the first friendly faces in Rathsolas. It is a hub, not a combat zone (README, "Towns").

- Layout data: [`data/world/levels/act4/hospice_last_lantern.json`](../../../../../data/world/levels/act4/hospice_last_lantern.json)
- Scene: `scenes/zones/act4/hospice_last_lantern.tscn`, built by `tools/world/levels/build_zone.gd` with `dress_hospice.gd` (+ `hospice_buildings.gd`, `hospice_windows.gd`, `hospice_camp.gd`, `hospice_light.gd`, `hospice_folk.gd`, `hospice_people.gd`, `hospice_canvas.gd`, `hospice_stone.gd`, `hospice_yard.gd`), on top of the Act 4 city dresser
- Shared contract: [../../README.md](../../README.md)
- Smoke test: `tests/unit/test_zone_hospice_last_lantern.gd`
- PLACEHOLDER gaps: issue #171 (this town), #125 (shared waypoint and zone loading)

![Hospice level plan](plan_layout.png)

## References

- **Concept pack**: [the Last Lantern](../../../../art/inspiration/2026-12-25-act4-hospice-last-lantern/notes.md), made for this level because the Hospice had no reference views.
- **Real places** ([act4-rathsolas.md](../../../../art/inspiration/reference/act4-rathsolas.md)): the priory and hospital of St John at Newtown Trim (long infirmary, church with a three-light window, walled precinct), and the lanterns of the dead (small stone light towers at hospitals and graveyards).
- **Story**: "a camp of pilgrims inside the broken gate", and a town that grows as survivors are rescued.
- **What we match**: one tall warm light over everything; a gable with three glowing lancets behind it; a long limewashed hall with a mended slate roof and a pentice; ridge tents, staves, prayer rags and candles on worn setts; the city beyond the walls dark and cold.

## Size and flow

| | |
| --- | --- |
| Bounds | 164 x 140 m, so the dark city always fills the screen past the walls |
| Straight through | 111 m entrance to exit, about 3.5 screens |
| The court | 34 x 25 m, one screen: the Lantern, the waypoint, the hearths and the story NPC |
| Services | 5 open, 4 waiting for a rescue; the furthest is 28 m from the waypoint |
| People | see `town.folk` in the layout: pilgrims, children, a gate watch, a Gallowglass, an infirmarian |
| Packs | none |
| Exit | the Dusk Gate, to `act4_solasi_quarter` (PROPOSED) |

## Areas, in order

1. **The candle road.** Up from the crater between dead houses, past a leaning cross and a pilgrim's cart. Lantern posts and candles set on the setts lead the way. The second candle group stands on the far side of the road, behind the hero as the camera sees him: at his feet it lit him as brightly as the ground.
2. **The broken gate** (4.2 m). The north drum stands to its battlements with pilgrim cloth hung where the Queen's banner was. The south drum and the arch are down in a heap.
3. **The lantern court** (waypoint). The Last Lantern, 6.5 m tall on candle-covered steps, with kneeling pilgrims, staves and lines of prayer rags. Two camp hearths, the well, and tents pitched along the hall.
4. **The west side.** The alms chest (stash) and straw beds under a pentice against the rath wall; the smith's forge in the lee of the fallen drum.
5. **The chapel and the infirmary.** Along the north side: the chapel gable with its great window still glazed, the star-reader (skill reset) at a table on its steps, and the 30 m infirmary with lit windows, its ward door standing open on beds and a lamp, and a roof patched with roped sailcloth.
6. **The burial garth and physic beds.** South of the court: grave slabs, two fresh mounds, a ringed cross, herb beds gone to weed.
7. **The kitchen yard.** A cold bread oven and cauldron under a slate lean-to, set back from the way through with its low side to the north, so that its roof hides nobody who walks past; the unlit beacon pile, the camp's outer tents in the footings of an older ward.
8. **The Dusk Gate** (3.4 m). The barricade is pulled aside: a stake horse each side of the way, a cart wheel and planks leaning on the gate. Two watch lanterns, and cold star-glass light beyond.

## People and camp

- **People** (`hospice_people.gd`): each one is a posed body with a face, hands, layered late-medieval Irish dress (léine, brat, cotte, hood, coif, veil, aketon) and something to do. `look` in the layout picks the dress from the `LOOKS` table in `hospice_folk.gd`; `mantle` overrides its cloth. They cast their shadow from a coarse copy, which keeps the court inside its draw load. PLACEHOLDER: they are still, they do not move or speak (issue #171).
- **Camp** (`hospice_canvas.gd`, `hospice_yard.gd`): sagging ridge tents and round pavilions, a pack pony, a hound, washing, firewood, casks, a trestle table and sleepers.
- **Stone** (`hospice_stone.gd`): the Lantern's worn steps and clustered shaft with candle wax on them, and the waypoint, a gabled pillar with an ember behind bars (PLACEHOLDER, issue #125).
- **Lamplit walls** (`hospice_windows.gd`): the infirmary's front and the chapel's gable are cut open with the city's own wall tool (`city_facade.gd`). Small leaded panes on iron bars stand deep in the wall, some dark, some boarded; the jambs are long and short dressed stones under a hood mould. Lamplight lies on the stone round each opening at 0.58 of a house fire's strength, steady and with no soot, so a lit window here never reads as a burning one.
- Everything solid has a hole in the walking map, so a click behind a tent walks round it. Keep props off the line between the Lantern keeper, the well and the hearth: a cask there sends the way through round the wrong side of the Lantern.

## Town growth

Four pitches are built cold and dark: the kitchen (cook, food buffs), the lamp bench (lamp-maker, light radius), the physic beds (herbalist, life regeneration) and the beacon pile (fire-keeper, campfires). Each `Markers/Services` marker carries `open = false` and `unlocked_by`. How a rescue happens and how the pitch lights up is for Story and Design (issue #171).

## Naming to confirm (Story)

Rathsolas now ends in the star-glass crater inside the city, so "the broken gate" is read here as the **rath's inner gate**, not the town gate the hero came in by. "Dusk Gate", "star-reader" and "Solasi quarter" are proposals.

## Lighting and weather

Last blue dusk with thin fog (climate `ruined_city`). Every lamp names its source: the Lantern (one large shadowed light at 5.4 m), the candles on its steps, the hall and chapel windows, the forge, the lantern under the west pentice, two hearths, eleven lantern posts, two watch lanterns. At most six cast shadows. The court is drained, so only small pools lie before the posts and hearths, and they mirror them ([wet streets](../rathsolas/plan.md#wet-streets-all-four-act-4-zones)). The way through and the way to each keeper are worn pale, and the hero is measured every 10 m of them and before each open keeper ([hero_contrast.json](hero_contrast.json), issue #214). Outside the precinct nothing burns, so the court is the one warm place on screen. Cold light comes only from star-glass.

**No dark gap on the way.** `way_ground.json` reads the ground at every metre: 4 of 103 are darker than lightness 42, from 26. Two more lantern posts stand on the lane, and the infirmary's east windows light more of the street.

## Camera rule

The camera looks north-west, so the chapel, the infirmary, the gate drum and the rath wall stand on the north and west sides, and the south and east sides hold only tents, footings and capped walls. `test_nothing_hides_the_people` casts rays from every service, the waypoint and both ends of the road toward the camera, and `test_nothing_hides_the_hero_on_the_way_through` does the same every half metre of the way through and of the walk to each keeper (at most 1.5 m out of sight).

## Performance

Off-screen chunks and lamps are culled, foliage is MultiMesh. Heaviest view measured: 0.92 M triangles (`lantern_court`) and 1.76 M with 40 moving figures added; most draw calls 540 and 578, shadow passes included ([draw_load.json](draw_load.json), written by `zone_load.gd`; held to 1.4 M and 1,100 at rest and 2.5 M and 1,500 in a fight by `test_act4_wet_streets.gd`). Frame rate not yet measured on the minimum spec (issue #171).
