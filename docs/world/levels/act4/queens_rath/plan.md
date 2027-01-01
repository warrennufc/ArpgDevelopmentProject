# The Queen's Rath (Act 4, zone 4, boss zone): level plan

The last walk of the game. The hero climbs out of the Solasi quarter to the royal ringfort, goes once round its burning outer ward, crosses into an inner ward that star-glass has taken, and climbs to the throne hall where Iseult guards the cracked Ember Heart. Past it is a terrace that faces the first dawn.

- Layout: [`tools/world/levels/layouts/act4_queens_rath.py`](../../../../../tools/world/levels/layouts/act4_queens_rath.py) writes `data/world/levels/act4/queens_rath.json`. Edit the script, not the JSON.
- Scene: `scenes/zones/act4/queens_rath.tscn`, built by `build_zone.gd` with `dress_rath.gd` (+ `rath_landmarks.gd`, `rath_garden.gd`, `rath_hall.gd`, `rath_heart.gd`, `rath_light.gd`) on top of the Solasi and city dressers
- Shared contract: [../../README.md](../../README.md), "Boss zones"
- Smoke test: `tests/unit/test_zone_queens_rath.gd`
- PLACEHOLDER gaps: issue #189 (this zone), #125 (shared mobs and waypoint)

![Queen's Rath level plan](plan_layout.png)

## References

- **Concept pack**: [the Ember Heart](../../../../art/inspiration/2026-12-26-act4-queens-rath/notes.md), made for this level because the zone had no reference view.
- **Real things** ([act4-rathsolas.md](../../../../art/inspiration/reference/act4-rathsolas.md)): the ringed royal enclosure at Tara; the slab chair of the O'Neills at Tullaghoge, smashed in 1602; the great hall of Dublin Castle; the cóiste bodhar.
- **What we match**: one ember in a burst of dark glass over an empty chair; a court turned to glass on its knees; a broken bronze cradle on chains; tall windows with night-blue banners.

## Size and flow

| | |
| --- | --- |
| Bounds | 250 x 250 m |
| Route | 425 m entrance to exit, one way through, coiling inward |
| Deepest ground off the route | 15 m (limit 15) |
| Widest gap between packs | 34 m (limit 45) |
| Packs | 21 packs, 103 mobs with the boss, 24 per 100 m (band 18 to 40) |
| Rings | outer wall 86 m from the centre, inner wall 56 m |
| Boss arena | the throne hall, 33 x 38 m, flat, solid things only at its edge and the dais |
| Waypoint | Act 4's stone lantern pillar in the court of the First Beacon, just before the Kings' Gate |
| Exit | the dawn terrace, opens when Iseult dies, to `act4_hospice_last_lantern` (PROPOSED) |

## Areas, in order

1. **Stair head and causeway.** Two lamp pillars, then a kerbed causeway over the fosse.
2. **The broken outer gate and gate court.** One drum stands, one is a stump. First big pack.
3. **Household lane.** Servants' ranges, fires in the street.
4. **Coach yard** (elite). The Dullahan's black coach stands with its horses cut loose. It is the cover.
5. **Farriers' row to the kings' seat.** The mound where the old kings were named, its slab chair split by star-glass: a grass dome in a kerb of boulders, ringed by standing stones, with a trodden way up.
6. **Vigil lane, court of the First Beacon** (waypoint). The Beacon Road starts here. Its iron basket is cold.
7. **The Kings' Gate.** Fire ends here and cold light begins; setts give way to dressed flags.
8. **Glass garden.** Four bronze trees that bore emberlight for fruit. They are the cover. Dead rose beds lie along its north edge ([below](#the-lamp-trees-and-the-terrace)).
9. **Pentice walk, the kneeling court** (elite). Groups of courtiers turned to glass split the court into lanes. Each is a person in frosted star-glass (`glass_court.gd`): a veiled lady at prayer, a lord sat back on his heels, one with an arm thrown up against the light, one bowed to the floor.
10. **Lamplit walk, guard court** (rare). More of the court kneels beside the way, all facing the hall.
11. **The throne stair.** One flight of 14 broad low steps between sloped side walls, four lamp pillars, two guards. The terrain under it is a ramp, and each tread stands on the ground at its back edge, so his feet never sink more than 0.2 m (`test_the_throne_stair_carries_the_hero`).
12. **The throne hall** (boss). South and east walls are down to stumps, west and north still stand. The Heart hangs over the throne at the north end: a burst of long dark glass lit from its root by one ember, in a broken bronze ring on chains (`rath_heart.gd`).
13. **The west door and the dawn terrace.** A broken balustrade over the city, and in the middle of it the stone the Beacon Road was measured from. The road itself is drawn in bronze in the floor.

## Naming to confirm (Story)

Iseult, the Ember Heart, the cracking and the first dawn are confirmed story. The names of the wards, gates, lanes and the First Beacon, the glass court, and where the exit leads are PROPOSED.

## Lighting and weather

The darkest dusk of the act (climate `ruined_city`). Three steps: **red fire** in the outer ward, **cold star-light** in the inner ward, then **one warm ember**. The Heart is amber, not red, so red ground warnings stay readable on the hall floor. Off the walked line the paving is darker and broken, so the way reads at a glance, and the hero is measured every 10 m of it ([readable fights](../rathsolas/plan.md#readable-fights-rathsolas-the-solasi-quarter-the-queens-rath)). The wet flags mirror the Heart, the fires and the lamps ([wet streets](../rathsolas/plan.md#wet-streets-all-four-act-4-zones)). The dawn terrace stays dark on purpose: the first dawn is the ending, and it is Story's to stage. At most eight lamps cast shadows.

**No dark gap on the way.** `way_ground.json` reads the ground at every metre. Metres darker than lightness 42 went from 54 to 18 of 405: the dark ones at the farriers' row, round the kings' mound, in the coach yard and on the lamplit walk are worn paler, two more lamps burn by the farriers' row, and the throne stair is lit to its head. What is left is stone behind him: the gate's drum at 14 to 16 m, the fallen portcullis at 23 m and the mouth of the hall at 354 m.

## The two rings

Both ring walls, their six mural towers and the round drums at the gates are laid stone by stone by `city_walls.gd` ([walls and awnings](../rathsolas/plan.md#walls-and-awnings-rathsolas-and-the-queens-rath)). The outer wall steps down to the ground at the causeway gate, where it was thrown down. On the ring's south and east the camera rule keeps the walls low and broken; on the north and west they keep their wall-walk and battlements.

## The burning ward

The houses of the outer ward are the ones Rathsolas got ([fire in the houses](../rathsolas/plan.md)): their doors and windows are cut through walls 0.55 m deep, the fire stands inside, and it lights and soots the stone round each opening. The layout sets `city.own_seeds`, so an edit rebuilds only what is near it (a house fire moved by 1 m: 5 of 327 pieces). That dealt the ward once more; `city.alight` names four ranges that must burn, each up the screen from the way it lights: the gate court (two), the vigil lane and the lane from the beacon to the Kings' Gate.

## The lamp trees and the terrace

`rath_garden.gd` models both.

- **Trees.** Three bars of bronze twisted into a trunk, as in a torc, with roots over a stone kerb, beaten leaves and pear-shaped glass. Each met the night the star broke in its own way: one with star-glass grown up its trunk, one with a bough hanging, one whole, one half shorn. Outside the kerb nothing hangs lower than 1.85 m, so he walks under the boughs (`test_rath_garden.gd`). The two between the camera and the fight have thinner crowns.
- **Terrace.** Turned balusters and curved rail stones between eight piers, with two stretches thrown down outward. The road stone is an ogham pillar, older than the rath, its strokes gilded by the Queen.
- **Floor.** One line from the stone to the hall's own bronze ray, with a worn ring for each beacon. It is flush and dull, so it can't pass for an attack warning.

PROPOSED for Story: the pillar reads SLIGHE ("road"), the floor shows five beacons, and the night did a different harm to each tree.

## Camera rule

The camera looks north-west, so whatever is tall stands north or west of the fighting. The test checks that no more than 15% of any pack's ground or of the boss arena is hidden, and that the walking hero is never hidden for more than 3 m.

## Performance

Heaviest view measured: 0.72 M triangles (`first_beacon`) and 1.54 M in a fight with 40 mobs; most draw calls 338 and 360, shadow passes included ([draw_load.json](draw_load.json), written by `zone_load.gd`; held to 1.4 M and 1,100 at rest and 2.5 M and 1,500 in a fight by `test_act4_wet_streets.gd`). It was once 1.24 M: the kneeling court threw full-detail shadows into four shadow splits. Now a coarse stand-in throws the court's shadow (`CourtShade`, shadows only) and the zone uses one split over the 62 m the camera sees. Frame rate not yet measured on the minimum spec (issue #189).
