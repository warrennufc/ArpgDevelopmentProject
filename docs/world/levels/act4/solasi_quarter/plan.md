# The Solasi quarter (Act 4, zone 3): level plan

The alchemists' streets behind the Hospice, where "the truth of the fall" is kept. The hero leaves the last friendly fire by the Dusk Gate, crosses the quarter that made Rathsolas's light, and learns from the ground itself what the Queen did: she tried to bind the star through a lens her alchemists built, and it cracked. It ends at her stair.

- Layout: [`tools/world/levels/layouts/act4_solasi_quarter.py`](../../../../../tools/world/levels/layouts/act4_solasi_quarter.py) writes `data/world/levels/act4/solasi_quarter.json`. Edit the script, not the JSON.
- Scene: `scenes/zones/act4/solasi_quarter.tscn`, built by `build_zone.gd` with `dress_solasi.gd` (+ `solasi_landmarks.gd`, `solasi_works.gd`, `solasi_light.gd`, `solasi_yards.gd`, `solasi_goods.gd`) on top of the Act 4 city dresser
- Shared contract: [../../README.md](../../README.md)
- Tests: `tests/unit/test_zone_solasi_quarter.gd`, `tests/unit/test_solasi_yards.gd`
- PLACEHOLDER gaps: issue #181 (this zone), #125 (shared mobs and waypoint)

![Solasi quarter level plan](plan_layout.png)

## References

- **Concept pack**: [the Binding Lens](../../../../art/inspiration/2026-12-26-act4-solasi-quarter/notes.md), made for this level because the quarter had no reference view.
- **Real things** ([act4-rathsolas.md](../../../../art/inspiration/reference/act4-rathsolas.md)): the wood-fired glass furnace near Shinrone, Co. Offaly; 15th to 16th century alembics; the great armillaries and wall quadrant of Tycho Brahe's observatory.
- **What we match**: one bright cold disc in a bronze ring against red embers in tall windows; bronze lines in wet setts that all run to it; star-glass climbing out of the steps; dead street lamps with one or two still lit.

## Size and flow

| | |
| --- | --- |
| Bounds | 215 x 295 m |
| Route | 388 m entrance to exit, one way through |
| Deepest ground off the route | 15 m (limit 15) |
| Widest gap between packs | 36 m (limit 45) |
| Packs | 22 packs, 108 mobs, 28 per 100 m (band 18 to 40): 2 elite, 2 rare, 1 neutral |
| Fork | Mercury Lane (west) or Chandlers' Stair (east), 40 m apart, rejoin at the lens |
| Chokepoints | leat bridge 3.4 m, scholars' bridge 3.6 m, Queen's stair 4.2 m |
| Waypoint | the armillary court, 44% of the way in |
| Exit | the Queen's stair, to `act4_queens_rath` (PROPOSED) |

## Areas, in order

1. **Dusk foot.** Outside the Dusk Gate. One tended lantern; past it the streets are cold.
2. **Lamp Row.** Lampmakers' houses, racks of unsold globes, the first hounds.
3. **Glassblowers' yard** (30 x 22 m, rare). A beehive furnace still roaring with nobody to feed it. Marver benches are the cover.
4. **Kiln Lane and the leat bridge.** Rats from the doorways, then a 3.4 m bridge over the walled stream.
5. **Still yard** (28 x 22 m). Six copper stills split the yard into three lanes. The open still-house burns along its north side and a broken wheel stands in the leat.
6. **Retort Row to the armillary court** (waypoint). A bronze armillary with star-glass grown in its heart: the first cold light.
7. **The fork.** Mercury Lane is tight and full of rats, past a wall of clay retorts. Chandlers' Stair is wider, with two shops and the lane between them on fire behind the first fight, and hounds. Same length, same end.
8. **The lens court** (28 x 23 m, elite). The Binding Lens, eight metres of cracked glass in a bronze yoke. Lines in the floor run to it from the whole court.
9. **Scholars' Walk and bridge.** Back over the leat, a bean sí on the far side.
10. **College garth** (28 x 24 m, elite). The library still smoulders behind five tall windows; books and charts were heaped up and burned in the open.
11. **Bindery Lane, physic close.** Rats, then a dead herb garden and its well.
12. **Quadrant Lane, star yard** (25 x 19 m, rare). A wall-high bronze quadrant still points at where the star was. A bronze star in the setts marks the sighting tower.
13. **The Queen's stair.** Her lamps are dead, her banners are not. Cold light through the arch.

## The ground beside the way

Nobody walks here, and nothing here is in the layout: `solasi_yards.gd` finds the room left between the houses, the landmarks and the street, and `solasi_goods.gd` holds the pieces.

- **Kerb and footway.** Long stones sunk almost level with the setts, only along paved streets, and worn flags between them and the houses.
- **Yards.** Low broken party walls, small brown flags trodden into the earth, a lean-to where there is height for one, goods along the walls. Corners too small for a yard get one lot of goods.
- **One trade to a street**, in the order the hero meets them: lamp globes and furnace wood (Lamp Row), sand, cullet and blowpipes (glassblowers), carboys, casks and straining cloths (still yard), crucibles and clay (Retort Row, the fork), lenses, books and charts (the scholars), herbs and beds (physic close).
- **Houses.** A trade sign where no glass already hangs, shutters on the upper windows, a hearth in the ones that lost their roof.
- **What has grown.** Ash-dulled weeds, tussock, dock and bramble off the walkable ground, ivy at the corners past the doors.

What the look passes taught, so that it stays fixed:

- Big coloured bottles read as potions to pick up: still-house glass is sooty brown and grey, and stands by walls.
- A bronze ring on edge reads as a portal: rings lie on the ground, at least 26 m apart.
- Large square flags read as a fallen roof: yard paving is small, brown and gappy.
- A proud kerb throws a dark line behind the hero and costs him contrast: it stands at most 13 cm high.

`test_solasi_yards.gd` holds that nothing stands on the way, that a sign leaves 2.2 m of head room, and that every fight has goods in view.

## Naming to confirm (Story)

The binding of the star by the Queen and the Solasi is confirmed story. The lens as the tool that did it, the college fire, the street names, "the Queen's stair", the next zone id, and which trade worked in which street are PROPOSED.

## Lighting and weather

Deeper dusk than Rathsolas, colder and bluer (climate `ruined_city`). Two families of light, each from a source on screen: **red fire** (furnace, still hearths, library, house and street fires) and **cold star-light** (the lens, the armillary, the star tower, the arch, and the street lamps that still hold a spark). The route runs from red to cold, and star-glass grows thicker toward the north. A few more street lamps hold a spark where the hero was lost between two fights ([hero_contrast.json](hero_contrast.json)). Mist lies on the leat, which runs with a current. Rain stands before each light and mirrors it, the lens and the armillary included ([wet streets](../rathsolas/plan.md#wet-streets-all-four-act-4-zones)). At most eight lamps cast shadows.

**Fires burn behind the fights.** A fire down the screen from a pack hangs its flames, halo and lit smoke in front of the mobs: at the Chandlers' Stair they stood orange on orange. The big one now burns up the screen from them, so they stand dark on lit stone. `city_fire.gd` holds down every halo and the lit smoke over all packs and over both arms of the fork (`city.walked` has a line for each), and `test_act4_hero_not_in_the_haze.gd` checks it. A lamp entry of `2` holds a spark but leaves the setts before it dry, where its image would lie in a fight like a hole.

**No dark gap on the way.** `way_ground.json` reads the ground at every metre: 14 of 370 are darker than lightness 42, from 60. Both bridges over the leat were the darkest ground in the quarter and have no room for a post, so the two piers of the far parapet carry a lamp each (`bridge_lamps()` in `dress_solasi.gd`). Lamps stand clear of the house fronts: three had their globes inside a jettied floor (`test_act4_lamps.gd`).

## Dice of its own for every house (#346)

The layout sets `city.own_seeds`: each house, yard, kerb stone, fallen stone and fire is dealt from the zone's seed and its own place, so an edit rebuilds what stands near it and nothing else. Moving the house fire at the Chandlers' Stair by 1 m rewrote 267 of 375 pieces before and rewrites 2 of 378 now (`tools/world/levels/rebuild_reach.py`; limit 10%). Switching it on dealt the whole quarter once more: 481 houses and 254 yards and corners (482 and 251 before), on other plots. One plot west of the way is kept clear (`keep_clear` at 52.5, 69), because a tall house there laid its dusk shadow over the hero at 50 m.

## Houses with real doors and windows

As in Rathsolas ([plan](../rathsolas/plan.md#houses-with-real-doors-and-windows-rathsolas-and-the-solasi-quarter)): openings are cut through the walls, and a burning room lights the stone round it. No house, yard or pack moved. The top of Lamp Row has paler, ash-strewn setts, and one more street lamp burns at the mouth of Bindery Lane (93, 191), because the hero with a two-handed axe in his hands (PR #312) was lost at both.

## Camera rule

The camera looks north-west, so the furnace, still-house, lens, college and stair stand north or west of their fights, and the south and east sides are ruins capped by height. Two tests hold this: no building hides more than 15% of a pack's ground, and the walking hero is never hidden for more than 3 m.

## Performance

Houses are merged per 20 m chunk, and so are the yards' goods, on render layer 2: the sun draws their shadows and the lamps leave them out (`shadow_caster_mask`), or every shadow lamp would draw them again. Heaviest view measured: 0.87 M triangles (`scholars_walk`; the lens court was 1.22 M) and 1.70 M in a fight with 40 mobs (2.16 M); most draw calls 481 and 505, shadow passes included ([draw_load.json](draw_load.json), written by `zone_load.gd`; held to 1.4 M and 1,100 at rest and 2.5 M and 1,500 in a fight by `test_act4_wet_streets.gd`). Frame rate not yet measured on the minimum spec (issue #181).
