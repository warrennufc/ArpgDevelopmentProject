# Linear-route audit of the first four zones (2026-12-21)

M asked (2026-12-21) for linear zones with complexity in the detail, enough mobs per area, and no backtracking. The rules are in [README.md](README.md#one-way-through-linear-routes-detailed-ground-m-2026-12-21). This page measures the four zones built so far against them, with `tools/world/levels/zone_plan.py` on each zone's layout as it stands in its open PR, and says what each act agent changes on its next run.

All four zones fail for the same reason: every one was laid out as a main road with dead-end side branches for the optional fights ("optional fights without breaking the linear story"). The main roads themselves are fine. The fix is the same everywhere: **thread the side clearings onto the route**, or turn a branch into a fork that rejoins, and move their packs with them. The set pieces and their fights stay; only the way to them changes.

Plan images with the dead ends painted red: project files `world/levels/linear_audit/`.

| Zone (PR) | Route | Dead ends (depth off the route) | Packs off the route | Widest pack gap | Mobs / 100 m |
| --- | --- | --- | --- | --- | --- |
| Act 1 Drowned Strand (#137) | 374 m | second hulk 48 m, Herald's inlet 43 m | 3 | 44 m | 19 |
| Act 2 Slieve Morne (#142) | 322 m | summit shoulder 103 m, erratic field 75 m, turf cutting 47 m, watch hut yard 37 m (plus the birch grove's packs) | 11 | 40 m | 20 |
| Act 3 Doirewood (#126) | 382 m | moss glade 84 m, elk arena 51 m (holy well and thorn thicket edges 16-18 m) | 4 | **77 m** (last stretch to the exit) | 19 |
| Act 4 Rathsolas (#135) | 382 m | bell yard 84 m, alchemists' yard 77 m, breach field 65 m, burned camp 53 m (plus the fosse bank and Tanners' Lane packs) | 8 | 36 m | 29 |

Route lengths are geodesic walking distance from the player spawn to the exit, so they are longer than the plans' 8-way step figures.

## What each zone changes

### Act 1, Drowned Strand
- **Second hulk**: put the hulk clearing on the route between the dune hollow and the fallen mast, so the Barnacle Hulk (elite) and the Wreck Octopus hold the way to the tower knoll.
- **Herald's inlet**: run the machair track past the channel head, so the Wrack Herald (elite) guards the foot of the cliff path; or shorten the inlet to an alcove of 15 m or less seen from the track.

### Act 2, Slieve Morne

**Done (2026-12-25):** re-laid as described below; 546 m route, 0 dead ends, 27 packs all on the route, widest gap 39 m, 20 mobs per 100 m. See [act2/slieve_morne/plan.md](act2/slieve_morne/plan.md). The original findings stay below for the record.

The zone with the most branching: three side pockets in the valley and a 103 m climb to the summit shoulder.
- Thread the valley as one climb: road foot, **turf cutting**, booley green (waypoint), **erratic field** (the Púca's 20 m charge lane lies along the route), **birch grove**, then the col.
- **Summit shoulder**: make the goat path the way on: up the shoulder to Cailleach's Daughter's arena, then down onto the col, so the elite fight is on the route. Or move her to the beacon knoll.
- **Watch hut yard**: bring the hut to the road's edge (an alcove of 15 m or less) beside the toll gate.
- The col's peat-hag maze is exactly the kind of complexity in the detail the rules ask for; keep it, with several lanes through that all lead to the knoll.

### Act 3, Doirewood
- **Moss glade**: put the glade on the route after the holy well (well, glade, thorn thicket), or fold it in as an alcove off the well road.
- **Elk arena**: make the Bog Elk's arena the bog exit, between the black pools and the Kern fire, so the elite holds the way out of the bog.
- **Last stretch**: add a pack on the onward road between the Kern fire and the exit (77 m with no fight now).
- The holy well and thorn thicket edges (16-18 m) clear once the glade sits on the route, or by trimming the clearings by a few metres.

### Act 4, Rathsolas
- **Burned camp**: move it onto the old road (the road passes through the camp) or cut it to an alcove.
- **Gate or breach**: keep both, as a fork that rejoins: the breach field must lead on into the gate yard or the High Street, not stop.
- **Fosse bank and Tanners' Lane**: fold their packs into the street fights, or make Tanners' Lane a parallel lane that rejoins the High Street.
- **Butter Slip and alchemists' yard**: turn them into a loop forward: square, Butter Slip, alchemists' yard, then a lane on to Abbey Street.
- **Bell Lane and bell yard**: put the bell yard on the route between the cathedral close and the crater, so its elite holds the way to the star-glass.

## Done when

Each zone's `zone_plan.py` run prints no `DEAD ENDS`, `PACK OFF ROUTE`, `PACK GAP` or `MOB DENSITY` line, its plan image has no red ground, and its plan.md "Why this shape" section says how it meets the rules. Then rebuild the scene, re-run the zone test and the foliage cover report, and retake the stills.
