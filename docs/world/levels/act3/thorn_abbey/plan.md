# The Thorn Abbess's abbey (Act 3, the boss zone): level plan

Status: PROPOSED, first build. The boss, the survivors, the waypoint stone and parts of the look are PLACEHOLDER (see the end). Follows the shared zone contract, "One way through" and "Boss zones" in [../../README.md](../../README.md).

![The abbey's top-down plan](plan_layout.png)

The plan image is drawn by code (`python3 tools/world/levels/zone_plan.py data/world/levels/act3/thorn_abbey.json docs/world/levels/act3/thorn_abbey/plan_layout.png`). The layout is written by `tools/world/levels/layouts/act3_thorn_abbey.py`.

## References first

- **Concept view (the target look):** `docs/art/inspiration/2026-12-26-act3-thorn-abbey`: the Abbess rooted round a dead round tower, bramble blossoms as big as shields, gravestones with candles.
- **Look bar:** Kilfarrow and the Doirewood oakwood pass.
- **Story:** Mother Órla, the Queen's confessor, was abbess of a convent on the hill above Kilfarrow. The ponds rose, the thorn came through the floors, and she took root round the third beacon.
- **Real places:** friary plans with cloister, slype and warming room ([Ross Errilly Friary](https://heritageireland.ie/unguided-sites/ross-errilly-friary), [its cloister](https://edepositireland.ie/handle/2262/13746)); free-standing [Irish round towers](https://en.wikipedia.org/wiki/Irish_round_tower) such as [Kilmacduagh](https://www.megalithicireland.com/Kilmacduagh%20Round%20Tower,%20Galway.html); [women's houses in medieval Ireland](https://cora.ucc.ie/handle/10468/2655). These were found by search and used for terms and general form; no plan was copied.
- **M's rules:** one way through; eerie, swampy, very dusky; dense, placed detail; every light from a source you can see; green only for the hostile.

## Size and flow

Bounds 166 x 312 m, walkable floor about 6,070 m². The route is 433 m from entrance to exit, with 26 packs and 108 mobs (25 per 100 m, band 18 to 40). The deepest ground off the route is 15 m (limit 15) and the widest gap between packs is 43 m (limit 45).

| # | Space | Size | What the player finds |
| --- | --- | --- | --- |
| 1 | Alms gate (entrance) | 4 m arch | The barred gate seen from Kilfarrow, now behind you. |
| 2 | Alms court | 33 x 26 m | A well, overturned carts, the almonry table still laid. The **Fear Gorta** (elite) serves it. |
| 3 | Lych gate | 3.2 m | A broken wall and a lantern: the first chokepoint. |
| 4 | Nuns' graves | 40 x 26 m | Leaning stones, table tombs and the founder's high cross in rank grass. An ambush lies in it. |
| 5 | Church | 44 x 13 m | In by the west end, past a **Briar Knight** (elite). Broken piers, a fallen roof, violet glass, the high altar. |
| 6 | Cloister | 36 x 34 m | A walk round four sides of a garth under black water. Her first thorn stands in it. Either way round rejoins. |
| 7 | Warming house, waypoint and save | 21 x 19 m | The one kept hearth, the **fire-keeper**, pallets and turf. No enemies. |
| 8 | Physic garden | 35 x 22 m | Herb beds, bee skeps, and the **chandler** at a wax bench. Boar have got in. |
| 9 | Stew ponds | 30 x 33 m | A 5 m causeway between two ponds, drowned cells, eel traps, a Dobhar-chú. |
| 10 | Briar way and thorn gate | 3 to 5 m | Arch after arch of black thorn, then the second Briar Knight. |
| 11 | Round tower's garth (boss) | 39 x 32 m | The dead beacon wrapped in thorn. Her roots run out across the ground, under foot height. The keepers' graves ring it. |
| 12 | Postern (exit) | 4 m arch | Opens after the Abbess falls. Exit id `act4_rathsolas` (PROPOSED). |

The chandler and the fire-keeper are the two people Kilfarrow's cold wax bench and brazier are waiting for.

## Look and light

- **Mood:** an hour later than Kilfarrow. Slate-violet dusk, drizzle, petals coming down in every room.
- **Light:** warm light is what the living left (prickets, lanterns, the hearth). Violet light is the Abbess (panes, blossoms). Every lamp stands at something you can see.
- **Walls:** a wall that could hide the hero opens above 1.15 m while it stands in front of them. Every other wall keeps its full height; the builder works out which is which (`_hides_floor` in `abbey_works.gd`).
- **Blossoms:** `abbess_petal.gdshader`: veined petals lit from the heart.

## Self-review: what changed between passes

![First build and now](before_after.jpg)

![Concept and game](concept_vs_game.jpg)

1. **First build:** every wall was cut to waist height, even behind the hero, so the abbey read as foundations; white discs burned on the walls; the great blossoms were flat pink stars; the thicket was red confetti; the ground was too dark. The first came from a fault in the shared cutaway shader, which cut on both sides of the hero. It is fixed for every zone that uses it, so Kilfarrow's gate and houses now stand behind the hero too. The discs were single wild pixels at the edge of thin faces, now dropped. Blossoms, thicket and light were redone.
2. **Second build:** the boss ground was a plain dark field, the tower stood out of frame, and rubble and dead lay in the path. The tower came 5 m nearer, with roots, a cobbled yard, a ring of graves and candles. The new zone test also caught a gravestone that sealed the way into the arena, and seven props the path ran through. All fixed.

## PLACEHOLDER and open points (issue #187)

- The Abbess is a grey hump in the preview; there is no fight, and the arena and the locked exit are markers only.
- The survivors are stand-in figures and cannot be rescued yet. The waypoint stone is the shared stand-in.
- Frame rate is not measured: there is no GPU in the cloud. The stills drew about 4 to 8.4 million triangles, shadows included, which is likely too heavy for 60 fps on an RTX 2060. The thicket needs a lower-detail version.
- The fixed camera shows the tower's foot and first floors, not its height.
- Look gaps against the concept: flat pond water, plain stone on the drowned cells, small thorn flowers that read as confetti in the thickest drifts.
- In Kilfarrow the painted abbey church stands 13 m behind the alms gate; here it is about 80 m in. World should move or fade Kilfarrow's backdrop.
