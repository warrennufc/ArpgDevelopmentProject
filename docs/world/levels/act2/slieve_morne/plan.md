# Slieve Morne (Act 2, zone 1): level plan

Status: PROPOSED, first playable build (look still PLACEHOLDER in places, see "Known gaps"). Follows the shared zone contract in [../../README.md](../../README.md).

![Slieve Morne top-down plan](plan_layout.png)

The plan image is drawn by code from the layout (`python3 tools/world/levels/zone_plan.py data/world/levels/act2/slieve_morne.json docs/world/levels/act2/slieve_morne/plan_layout.png`). The layout itself is written by `tools/world/levels/layouts/act2_slieve_morne.py`: every number in it is placed by hand, the script only expands the repeated hags and erratics.

## References first

- **Concept packs (the target look; the pack folders arrive on `main` with their PRs 93 and 112):** [2026-12-20 the road to the Gap](../../../../art/inspiration/2026-12-20-act2-slieve-morne-the-gap/) (PR 93): the drove road up a glacial valley, road cairns, erratics, the booley hut with a peat fire, the gallowglass grave cairn with his sparth and ravens, the standing stone, the turf cutting with footed sods, clamp and slide-car. [2026-12-21 the cold beacon](../../../../art/inspiration/2026-12-21-act2-slieve-morne-cold-beacon/) (PR 112): the col as a maze of 1.2 m peat hags with snow lanes, the squat beacon tower with a cold cresset, the fuel crib never lit, the roofless watch hut with Sluagh eyes, the toll wall and broken gate, the birch grove under the west shoulder, pines, chest-high purple moor-grass, and the dead pony on the north lip above the way down to Barrowdeep.
- **Real places** ([reference file](../../../../art/inspiration/reference/act2-slieve-morne.md)): Hare's Gap and the Brandy Pad in the Mournes (a col between granite tops reached up a U-shaped valley floored with bog); the Wicklow Gap and St Kevin's Way (a medieval road over blanket bog); Moyry Castle in the Moyry Pass (one squat tower holds a pass, with a wall across the way); eroded peat hags on Mourne cols.
- **Story and bestiary:** project memory story.md (Act 2 is the Gallowglass homecoming; Fergal the Unlit's court holds the passes; the beacons are cold) and the Act 2 roster in `docs/design/creatures/bestiary.md` (PR 50): Grey Wolf (open passes), Cairn Kern (fixed perches), Lamplighter (barrow mouths, dark holds), Unlit Gallowglass, Barrow Péist (fixed burrow points, snow furrow), Wild Goat (cliff paths, sets off rockfalls), the Púca (valley arena, 20 m lane), Cailleach's Daughter (summit arena).
- **M's rules:** dangerous zones, neither too open nor too small; Act 2 denser, more trees, tall grass that slows the hero (2026-12-21 07:19); graphical ambience in every zone (water reflection, particles, grading and AO, every light from a visible source); orange only for fire; hostile green only for the hostile; telegraph red reserved.

Qualities matched: one long climb to a single visible goal (the cold beacon on the Gap); a valley that opens into side pockets; a col that is a maze, not a lawn; snow in the hollows and on the shoulders while the floor stays straw and brown; people's traces (turf cutters, herders) and the dead (the gallowglass).

## Size and flow

- Bounds 240 x 340 m. Walkable floor about 9,400 m² (12 % of the bounds), the rest is granite shoulders, moraine and heather banks with at least 20 m of land past every walkable edge so the camera never sees the void.
- Walk from the entrance to the exit on the main path: about 294 m (8-way steps on the walk mask). One screen at the fixed camera shows about 32 x 31 m, so the main path is about nine screens, plus three side pockets.
- Climb: the road starts at 0 m at the foot of the valley and reaches the col at 9 to 10.6 m; the summit shoulder side branch climbs to 12 m.

| # | Space | Size | Height | What happens |
| --- | --- | --- | --- | --- |
| 1 | Entrance and road foot | 30 x 24 m clearing, road 8 to 10 m | 0 m | Hero arrives on the drove road from the lowlands; first road cairn; first wolf pack up the road. |
| 2 | Turf cutting (side, west) | 34 x 24 m | 0.4 m | Black cut bank on the north rim with the sléan left in it, footed sods, the turf clamp, the slide-car with a spilled creel, a cut-over peat pool. A Barrow Péist erupts from the cut-over; the pack leader wolf (rare) by the slide-car. |
| 3 | Booley green, waypoint and save | 40 x 30 m | 1.5 m | The booley hut with peat fire light in its door, the gallowglass grave cairn (sparth, madder strip, bascinet, ravens), the standing stone. Waypoint just in front of the hut; packs only on the green's north edge. |
| 4 | Erratic field (side, east) | 54 x 30 m | 2.2 m | Granite erratics as cover; goats (neutral) and a wolf pack at the mouth; the Púca (elite) at the far end with a clear 20 m lane for its charge. |
| 5 | Moraine road and neck | road 6 to 7 m, neck **3 m** | 2.6 to 4.4 m | Cairn Kerns on the moraine, then the road squeezes between moraine banks: two Unlit Gallowglass wait just past the neck. |
| 6 | Birch grove (side, west) | 32 x 26 m | 6 m | Birches and rowans at the foot of the west shoulder, a Cairn Kern camp fire, wolves, a Péist burrow, purple moor-grass beds. |
| 7 | Goat path to the summit shoulder (side) | path 2.6 to 3.2 m (chokepoint **2.6 m**), arena 28 x 22 m | 6.4 to 12 m | A narrow climb with goats on it, then the summit arena where Cailleach's Daughter plants her frozen standing stone (pale blue frost light). |
| 8 | The col | 60 x 40 m | 9 m | Ten peat hags (1.2 m, 6 to 10 m long) make lanes 4 to 8 m wide; snow drifts in their lee; low mist; two wolf packs and a Péist; purple moor-grass beds. |
| 9 | Beacon knoll and watch hut | 30 x 22 m + a 5.5 m spur and a 16 x 13 m hut yard | 10.6 m | The squat beacon tower (9.4 m walls, cold cresset, black pennon), the fuel crib never lit; a rare Lamplighter pack. The spur opens into a small yard (16 x 13 m) at the roofless watch hut's door, where two Unlit Gallowglass wait in the dark (ambush). |
| 10 | Toll wall gate | **3.2 m** gate | 10.3 m | The toll wall runs from shoulder to shoulder; the only way through is the gate, its leaf thrown down on the road, a guttering lantern on the post. A gallowglass and kern pack holds the far side. |
| 11 | North lip and exit | 36 x 22 m | 10 m | The dead pony and spilled turf, a rare wolf pack (5), then the road goes down past a cairn to **Barrowdeep** (exit, `act2_barrowdeep`). |

### Chokepoints

1. Moraine neck, 3 m (plan 98, 148).
2. Goat path, 2.6 m (plan 46, 200), the only way to the summit elite.
3. Toll gate, 3.2 m (plan 140, 257.5), the only way off the col; tested in `tests/unit/test_zone_slieve_morne.gd`.

## Packs (22 packs, 63 mobs)

| # | Where | Roster | Count | Tier | Why here (bestiary habitat) |
| --- | --- | --- | --- | --- | --- |
| 1 | Road below the turf spur | grey_wolf | 4 | normal | Wolves follow the road up from the lowlands (open passes). |
| 2 | Turf cut-over | barrow_peist | 1 | ambusher | Fixed burrow point in the soft cut-over. |
| 3 | Turf spur mouth | cairn_kern + grey_wolf | 4 | normal | Kerns on the bank top throw down into the cutting. |
| 4 | By the slide-car | grey_wolf | 3 | rare | Pack leader (spiked collar) at the pony's load. |
| 5 | Road below the green | cairn_kern | 3 | normal | Road perch before the waypoint. |
| 6 | North edge of the green | grey_wolf + lamplighter | 4 | normal | First Lamplighter: the court's dead keep the herders' green dark. |
| 7 | Erratic field mouth | wild_goat | 3 | neutral | Goats on the rocks (set off placed rockfalls later). |
| 8 | Erratic field | grey_wolf | 4 | normal | Open bog between erratics. |
| 9 | Erratic field, far end | puca | 1 | elite | Valley arena with a clear 20 m lane for its charge. |
| 10 | Moraine road | cairn_kern | 3 | normal | Perched on the moraine. |
| 11 | Past the moraine neck | unlit_gallowglass | 2 | normal | Bruisers holding the neck. |
| 12 | Birch grove | grey_wolf | 4 | normal | Den under the birches. |
| 13 | Birch grove | barrow_peist | 1 | ambusher | Burrow at the grove edge. |
| 14 | Goat path | wild_goat | 2 | neutral | Cliff path. |
| 15 | Summit shoulder | cailleachs_daughter | 1 | elite | Summit arena (bestiary). |
| 16 | Col, west lanes | grey_wolf | 5 | normal | Flanking in the snow lanes. |
| 17 | Col, east lanes | grey_wolf + cairn_kern | 4 | normal | Kern on a hag throws while wolves flank. |
| 18 | Col centre | barrow_peist | 1 | ambusher | Snow furrow trail across the col. |
| 19 | Beacon knoll | lamplighter + unlit_gallowglass | 3 | rare | The court's watch at the cold beacon. |
| 20 | Watch hut door | unlit_gallowglass | 2 | ambusher | The green eyes in the doorway. |
| 21 | North of the toll gate | unlit_gallowglass + cairn_kern | 3 | normal | Holding the gate from the far side. |
| 22 | North lip | grey_wolf | 5 | rare | The pack that killed the pony. |

Tunnel Bats and the Dunkeel Warden are left for Barrowdeep and Dunkeel (their habitats are tunnels and hold gates).

## Lighting and weather

Frost climate (`data/climate/frost.tres`, cold breath on). A late winter afternoon in a snow shower: cold blue-grey overcast, a weak low sun from the south-west, low cloud on the shoulders. Snowfall is one GPU emitter per 40 m chunk that holds floor. Every light has a visible source: the booley hut's peat fire (in its door), the kern camp fire, the guttering lantern on the toll gate post, the waypoint ember (PLACEHOLDER) and the pale blue frost light in the Cailleach's Daughter's frozen stone. The beacon is cold on purpose: relighting it is the act's goal. Orange appears only in fires; hostile green only in the watch hut's Sluagh eyes.

## Performance

Terrain in 40 m chunks; foliage and trees as one MultiMesh per kind per 40 m chunk so the camera culls what it cannot see; bare twig crowns cast no shadows (pine needles do); props are a few hundred triangles to a few thousand (the beacon tower is the largest: several hundred stone blocks in one mesh); one shadowed light per area. fps cannot be measured in the cloud renderer (lavapipe); a profiling pass on the minimum-spec PC is still needed (see gaps).

## Shared systems still missing (PLACEHOLDER)

- Waypoint travel and saving, pack spawner, zone loading: issue #125 (World & Levels), same as every zone.
- Slow ground: purple moor-grass beds are `Area3D` nodes in group `zone_slow_ground` with `speed_scale = 0.7` and `hides_mobs = true`. Nothing reads them yet: the player controller and the mob AI need to (issue #141).
