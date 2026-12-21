# Rathsolas (Act 4, zone 1): level plan

The walled capital where the star fell. This zone runs from the old road outside the walls, in through the gate or the breach, up the burned High Street to the market square, and on through the quarters and the cathedral close to the star-glass crater. It is the Solasi (Mage) people's act, ruled by Iseult the Black Queen's court.

- Layout data: [`data/world/levels/act4/rathsolas.json`](../../../../../data/world/levels/act4/rathsolas.json) (hand-written)
- Scene: `scenes/zones/act4/rathsolas.tscn`, built by `tools/world/levels/build_zone.gd` with the city dresser `tools/world/levels/dress_city.gd` (+ `city_kit.gd`, `city_landmarks.gd`)
- Shared contract: [../../README.md](../../README.md)
- Smoke test: `tests/unit/test_zone_rathsolas.gd`
- PLACEHOLDER gaps: issue #134 (this zone), #125 (shared waypoint, spawner, zone loading, mob stand-ins)

![Rathsolas level plan](plan_layout.png)

## References

- **Concept packs** (the main references): [the road to the gate and the breach](../../../../art/inspiration/2026-12-20-act4-rathsolas-approach/notes.md) (PR #104) and [the High Street and the market cross](../../../../art/inspiration/2026-12-21-act4-rathsolas-high-street/notes.md) (PR #116). Finals are in project files `art/inspiration/act4/`.
- **Real places** (see [act4-rathsolas.md](../../../../art/inspiration/reference/act4-rathsolas.md)): the barbican at St Laurence's Gate, Drogheda; the curtain walls and mural towers at Athenry and Fethard; the Kilkenny slips (the Butter Slip); the market cross at Athenry; Lynch's Castle (urban tower house); the cagework houses of Drogheda; the round tower and roofless cathedral at St Canice's, Kilkenny.
- **Story and bestiary**: the star struck the city and the star-glass grew where it fell. The streets burned (Ash Wretches, Ash Hounds). Gutter Rats pour from rubble, the Dullahan's death coach runs the main avenue and plaza, the Bean Si keens from balconies, Glass Alchemists hold the alchemists' halls, the Bell-carrier holds the fallen bell tower, Shardbound holds the shard fields, and Lantern Moths gather at shards (project memory `story.md`, `creatures.md`, PR #50).
- **What we match**: from outside, a long wall line with one gate (east drum broken) and a breach to its right. Inside, a 9 m High Street climbing about 5% to a square of 26 x 28 m with the cross a little off-centre. Gable-fronted stone houses with lime render in ochre, bone, rose and grey. Madder, woad and saffron cloth, night-blue and gilt banners. Orange only where something burns, and the star-glass dark with cold veins.

## Size and flow

| | |
| --- | --- |
| Bounds | 310 x 310 m (x -10..300, y -20..290), so the void never shows at the camera |
| Entrance to exit | ~305 m on the main route, about 10 screens |
| Side branches | burned refugee camp (rare), the fosse bank and the breach, Tanners' Lane, the Butter Slip to the alchemists' yard (rare), Bell Lane to the bell yard (elite) |
| Packs | 21 packs, 109 mobs (incl. 6 neutral Lantern Moths): 3 elite, 2 rare, 4 ambusher |
| Waypoint + save | market square, by the brazier (about halfway) |
| Exit | the crater's north-east lip, to the Hospice of the Last Lantern (`act4_hospice_last_lantern`) |

One screen at the game camera shows about 32 x 31 m of ground. Streets are 6 to 9 m wide and the squares and yards are 20 to 36 m across, about one screen each. The chokepoints are where packs bunch up: the gate passage (3.2 m), the causeway (5 m), the breach rubble (6 m) and the Butter Slip (2.6 m).

## Areas, in order

1. **The road rise and the gallows field** (packs 1, 2). The old cobbled road comes down off a rise past a leaning high cross, then a cart dropped on its axle with its load burned to embers, the shrouded dead on a door used as a bier, and a gibbet with its cage. Winter grass, dead bracken and bare thorn trees. Side track west to the **burned camp** (pack 3, rare).
2. **The causeway and the gate** (packs 4, 5). The wet fosse runs in front of the whole south wall. The causeway (5 m) leads to the barbican: two drum towers (the east one broken), the portcullis jammed half up and a 3.2 m passage, with the Black Queen's banner on the west drum and the torn-off gate leaf lying on the causeway. Beyond the gate, the **fosse bank** runs east to the breach.
3. **The breach** (pack 6, Gutter Rats pour from the rubble). The curtain is broken through, and a mound of rubble and earth fills the ditch. This is the second way in: it leads by **Tanners' Lane** (pack 9) to the High Street without going back to the gate (the smoke test checks this).
4. **The gate yard and the High Street** (packs 7, 8, 10). Gable-fronted houses line both sides. On the far (north and west) side they stand to full height: roofed, burned with charred rafters, jettied timber fronts, the odd tower house. On the camera side they are cut down to gutted shells and stubs, so nothing hides the fight. Three houses burn, with glowing windows, flames and smoke. Stalls are still standing.
5. **The market square** (packs 11, 12; waypoint). The cross on its stepped base, covered in votive candles, gives cover against the **Dullahan**'s line charge (elite). Around it: the windlass well, the pillory, stalls (one smashed by the coach), the brazier and the waypoint. The tholsel stands on the north side, with a fire in its arcade and half its roof fallen in. The Bean Si's pack holds the arcade.
6. **The Butter Slip and the alchemists' yard** (packs 13, 14). A 2.6 m stepped slip west off the square (Gutter Rats ambush) opens into a dead-end yard in front of the burned Solasi alchemists' hall and its furnace stack. Crucibles, an alembic and star-glass vials lie in the yard (rare Glass Alchemists).
7. **Bell Lane and the bell yard** (packs 15, 16). Off the square to the east, a yard under the fallen bell tower with the cracked bell lying in it as cover (elite Bell-carrier).
8. **Abbey Street and the cathedral close** (packs 17, 18). The street climbs north-east to the close: grass and grave slabs, the roofless cathedral with lancets, buttresses and a crossing tower on the north side, and the round tower with its conical cap to the west. Star-glass splinters thicken toward the crater.
9. **The star-glass crater** (packs 19, 20, 21). A sunken, scorched bowl about 36 x 28 m with a shard field. Five cover crystals have colliders and navmesh holes, and the elite Shardbound fights here. The great star-glass mass rises behind it on the north side and is the act's landmark. The exit climbs out of the north-east lip.

## Camera rule

The fixed camera looks north-west from the south-east, so anything of height H hides ground for 1.41 H behind it. The dresser caps every wall, tower, house and crystal by its clearance to the nearest walkable floor along the view direction (`cap_at`). That is why the far side of every street stands tall and the camera side is ruined low, and why the tallest star-glass grows at the back of the crater.

## Lighting and weather

Cold, smoky dusk (climate `ruined_city`: fog, 7 °C). A low, cold sun comes from the west. Warm light only comes from fire: burning houses, the brazier, the tholsel arcade, the cart and camp embers, and the cross candles. Cold blue-white light comes from the star-glass mass, the shard field and the gate passage. Falling ash covers every street area, with smoke plumes lit red at the base, star-glass motes and lantern moths.

## Performance

City geometry is merged into one mesh per 40 m chunk (stone, fire, ember and glass materials), so a screen is a few draw calls and off-screen chunks are culled. Foliage is MultiMesh per chunk. Four omni lights cast shadows (the brazier, the two big house fires, the star-glass). Not yet measured on the minimum spec (issue #134).
