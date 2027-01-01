# The Thorn Abbess's abbey (Act 3, the boss zone): level plan

Status: PROPOSED, first build. The boss, the survivors' motion and rescue, the waypoint stone and parts of the look are PLACEHOLDER (see the end). Follows the shared zone contract, "One way through" and "Boss zones" in [../../README.md](../../README.md).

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

## Draw load and readability pass (2026-12-26, after QA on PR 188)

![Before and after](load_before_after.jpg)

QA's three notes were weight, dark mobs on dark ground, and a test that would miss an empty dead end.

| Whole frame, shadows included | Before | After |
| --- | --- | --- |
| Heaviest view, triangles | 8.4 million (warming house) | 0.92 million (thorn gate) |
| Lightest view, triangles | about 4 million | 0.56 million (alms gate) |
| Most draw calls | not limited | 524 |

- **Thicket:** three quarters of the load was thorn barbs a pixel wide, and heaps drawn off screen. The heaps are new (`thicket()` in `wood_kit.gd`): tall mother canes over a tangle of thin ones, a plainer kind deep in, and a bare copy that casts the shade.
- **Readable fights:** trodden earth and dead grass are paler, the yards less black with wet, the last light a little stronger. Mob stand-ins now read as dark shapes on lighter ground in every fight.
- **Water:** `still_water.gdshader` mirrors what stands over it (the drowned cells, the lit panes, the great blossoms), with duckweed and rain rings.
- **Small things:** falling petals are petals, not squares; thorn flowers are larger, fewer and violet, not white dots; the drowned cells are built of rubble.
- **Tests:** ground that is a dead end now fails even with no pack on it, and so does a view over the draw limits.

- **Mob contrast** (2026-12-26): measured at all 26 packs ([mob_contrast.json](mob_contrast.json)); the ground is at least 6.1 lighter than the mobs in every fight (PROPOSED limit 5). The abbey's walls now open along whole stone courses instead of a torn edge.

## Finding the hero (2026-12-27, issue #214)

![Before and after](worn_way_before_after.jpg)

The hero was the hardest thing on the screen to find: he failed the PROPOSED limit (a lightness step of 8, 60% of his outline showing) at 22 of 26 fights.

- **The worn way:** pale limestone chippings trodden into the earth, with field stones, bare earth, cart ruts and moss creeping back, from the alms gate to the postern and under every fight, with the rank grass and dark leaf fall kept to both sides (`worn` in the layout, PROPOSED for Story: the way the sick were carried).
- **Flagstones:** every paved floor (church, cloister, warming house, the alms lane and the round tower's yard) is now big flat flags, rubbed pale down the middle. They were street cobbles before, a pattern as busy as the hero.
- **Props that swallowed him:** the stone basin, a sluice post, a briar arch, a table tomb and a heap of books stood on or over the walk. All moved clear. The path hugged the jambs of the church door and the cloister door, where he is lost against the stone: it now keeps off both, and the cloister door is 1.2 m wider.
- **Numbers:** all 26 fights and all 43 places between them, every 10 m, now pass ([hero_contrast.json](hero_contrast.json)): 8.9 or more at every fight, 9.5 or more on the way. The number moves by up to 10 with the way he happens to stand, so the weak spots were measured in more than one pose. The mobs stand further from the ground too ([mob_contrast.json](mob_contrast.json)). These are without his own light (#227), which landed afterwards.

## Closed ponds and lit graves (2026-12-27, issue #262)

![Before and after](grave_candles_before_after.jpg)

- **The ponds:** at 39 places on the shore of the stew ponds the hero could walk through the rim into the water, where no path leads out. The rims are closed. Tests push a body his size at every shore, and walk it to every fight, the waypoint and the postern.
- **The barred gate behind him:** the walking map ran up to its face, so a click there left him walking on the spot. It now stops short of it.
- **Candles at the graves:** the concept view has them burning in the dark grass, and the nuns' graves had none. Clusters now burn at 18 graves (`grave_lights` in the layout). PROPOSED for Story: the chandler from the physic garden still lights them.
- **The church door and the postern:** the ground there is a little paler, because in one pose he stood out by only 7.7 at the door and 7.6 at the way out. Measured again in the finished level: 9.9 or more at all 26 fights, 10.5 or more at all 43 places between them (PROPOSED limit 8), without his own light.
- **Draw load:** the heaviest view is 0.91 million triangles and 530 draw calls, inside the budget.

## Survivors, and ground that holds (2026-12-28, issues #187 and #262)

![Before and after](survivors_before_after.jpg)

- **The people:** the two hooded cones are now five modelled people, each at a job you can read from the game camera. A lay sister kneels at the hearth and feeds it a turf. The chandler dips a rod of wicks in a tallow vat beside his bench. An infirmarian spoons broth to a sick sister on a pallet, and an old sister sits by the warmth with her beads. Clothes follow Ireland about 1500: white wimples, dark veils, undyed wool. They share Kilfarrow's figure builder (`abbey_people.gd`, `abbey_folk.gd`).
- **The warming house:** the sick bed moved to the corner where the hearth and a new stand of candles light it, with an empty bed beside it, the blanket thrown back. The washing line now hangs across the view, where before it was seen edge on.
- **False lights:** a hot spot lay on bare flags in the middle of the floor, well away from the fire, because a wet floor mirrors a lamp from the wrong place under this camera. The hearth and the candle stands no longer shine that way.
- **The exit:** the navmesh ran on inside both piers of the postern, and the stack of turf had walkable ground in its heart. Both are gone. A new test looks at all the ground in the zone and fails if any of it lies inside something solid, or if a body his size catches on it.
- **Finding the hero:** he was measured from more sides than before, and two places were weak. At the lych gate, 40 m in, the way hugged the gate's low wall, and facing south he was lost against it (a step of 1.5 where the PROPOSED limit is 8). The way now keeps to the middle of the gate, and he steps out by 28 or more from the four sides tried. The ground at the Abbess, at the lych way and at the start is a little paler.
- **Look passes:** several of mine and one by an independent reviewer. Fixed: skirts through the blanket, a black corner at the sick bed, the nurse's back to the camera, her spoon short of the mouth, candles dipped over grass, the fire keeper out of reach of her fire, beads too small to see.
- **The lamp post in the garden (2026-12-28, QA on PR 298):** it stood about a metre from the line he walks at 230 m, and he was hard to pick out beside it. It now stands more than two metres off, and his weakest step measured there is 7.9, up from 5.8.
- **Read from four sides (2026-12-28, QA on PR 308, #291):** all 26 fights and 43 places between them, own light off, worst side kept. The weakest fight is 13.3 (limit 8), the weakest place between fights 9.7 at 140 m; the lamp post's spot reads 9.9. Nothing in the abbey was rebuilt for this.
- **The pond lane (2026-12-28):** turning him to eight sides at one spot showed an older weak place, 270 m along by the eel traps. Facing up the screen he was almost the tone of the ground (a step of 5.0, colour 8.0). The ground there and at 290 m is now worn paler, and his weakest step at the two, over the four sides that were worst, is 11.5. The report still looks at him from one side only, so a spot can pass by luck; #291 will measure four.
- PROPOSED for Story: three sisters who stay behind and are not rescued (sick, nurse, old), and the chandler as a man.

## Graves, ruin and the crown bloom (2026-12-29, issue #187)

![Before and after](graves_and_crown_before_after.jpg)

References: the concept view; the weepers under canopies on the tomb chests at Kilcooley Abbey; the high crosses and grave slabs of Clonmacnoise; roofless naves such as Ennis Friary, with their tops broken stone by stone. Only their qualities, no copies.

- **The graves:** the headstones were plain blocks. They are now cut slabs with rounded or pointed heads, broken stumps, ringed crosses and plain short ones, on sunken mounds. The table tombs are carved chests with small figures in niches along the sides and a lady or a cross on the lid. The high cross is a real one, with a pierced ring and a stepped foot.
- **The Abbess's place:** one bloom as wide as a cart now opens behind where she stands, held up on her thickest canes, so the eye lands on her the moment the garth opens. Her roots fork out from the tower and thin to ridges where the fight is. PROPOSED for Story: the bloom opened when she took root.
- **The church:** the piers stand drum on drum, and the broken ones end in loose stones. The high altar has worn steps and a torn linen hanging, the stalls have carved gables and tip-up seats, and the fallen roof beams are snapped and buried. Ruined walls end in broken stone, not in a clean cut.
- **The drowned cells:** whole gables, half the rotted thatch slid off the rafters into the pond, the violet light still in the window.
- **The ground:** the worn way frays into grass where it had a clean ruled edge. Fallen petals lie in drifts swept against the edges, few where people walk. The deep thicket fades into violet mist.
- **The garden:** the beds are sprung and gone to seed, and one hive lies on its side.
- **Look passes:** two of mine and one by an independent reviewer, who sent back eight notes. Seven are fixed: the cell roofs looked like torn plywood, the great flower glared behind the boss, roots lay thick across the fight, the roof beams looked like a pallet, too many headstones were alike, and the garden beds and hives were blocks.
- **Numbers:** heaviest view 1.01 million triangles and 534 draw calls, or 1.13 million in the frame where every shadow is drawn anew (limits 1.4 million and 1,100). The hero was measured at all 26 fights and 43 places between them, turned to four sides and without his own light: his weakest step is 10.2, at the Abbess (PROPOSED limit 8), with at least 69% of his outline showing (limit 60%). The ground is at least 23.6 lighter than the mobs in every fight (limit 5).
- **Tests:** the crown bloom may hide next to none of the fight, petals must lie thin on the way, and the worn edge must stay frayed.

## Walls that break stone by stone (2026-12-29, QA and Design on PR 345)

![Before and after](broken_walls_before_after.jpg)

References: roofless Irish friaries such as Ennis, whose walls end in stepped, toothed courses with the rubble core showing between two laid faces; the concept view's broken tower top.

- **The cut edge:** a wall that opens in front of the hero used to end in a stair of grey square columns, smeared where the eye looked into them. Now each face keeps or drops its stones whole, and between the faces stand blocks of core with real tops and struck sides that catch the lamps. Kilfarrow's town wall gets it too, without a rebuild. Its gate keeps the level cut it had.
- **Two lamps moved:** the one by the garden gate (230 m) stood a step and a half from him on the camera's side, so its glow lay over his body. It now stands on the far side of the lane, by the garden wall, and lights the ground he is seen against. The lamp at the pond had the same fault and moved the same way.
- **Her thickest canes are solid:** at the foot of the crown bloom and on the garth's north rim he could stand inside them. Nine round colliders and the same nine holes in the navmesh close those spots; the packs and the route are as they were. Her roots now go under in the middle of the garth: at 350 m the way crosses one, and on it he was lost (a step of 5.2).
- **No pockets:** a new test finds no floor here that a dodge can reach and he can leave only by a gap narrower than 1.1 m.
- **Look passes:** three of mine and one by an independent reviewer, who sent back eight notes. Fixed: stones cut through the middle, struck sides glowing like crystals, core blocks all of one size, glass that could stand above its cut frame, streaks on the back of facing stones, a lone spike of wall by the church door, a search that could run past the wall, and the missing test.
- **Numbers:** the hero passes at all 69 spots from four sides with his own light off. The weakest step is 11.0, at 140 m (it was 10.2, by the Abbess); 230 m went from 10.6 to 15.7 and 350 m now reads 11.1. All 26 packs pass (weakest step 23.6, least seen 0.89). The heaviest view draws 1,010,996 triangles in 534 calls, as before. The roots were sunk after the first full run, so the 12 spots around them (320 m to 390 m and the last four packs) were measured again and the other 57 kept; the dearer cut in the wall shader has no frame-time figure (issue #242).

## Mixed stones in a broken wall, and a whole church door (2026-12-30, QA and Game Director on PR 359)

![Before and after](mixed_core_before_after.jpg)

- **The core is mixed rubble:** it was a row of equal square blocks. Its courses now differ in depth, and each holds one long stone, two or four small ones, so the broken end reads as filled rubble. The struck sides no longer break up into dots of shadow. It is in the shared shader, so Kilfarrow's town wall has it too.
- **No loose ring at the church door:** when the wall opened, the inner ring of the door's far arch hung in the air as a thin band. The far stones no longer have a back or a top of their own, so the wall's core closes behind them. A new test looks for such a ring.
- **Numbers:** measured in one run this time. The hero passes at all 69 spots from four sides with his own light off; the weakest step is 10.3, at 320 m. All 26 packs pass (weakest step 23.6, least seen 0.89). The drawing load is as before (about 350 triangles fewer).

## No thorn through him (2026-12-31, QA on PR 359)

![Before and after](thorn_clear_before_after.jpg)

References: blackthorn and bramble over the walls of roofless Irish friaries, where long canes root behind the wall, climb over it and hang down its face; the concept view's nave, where they frame the way and leave it open.

- **What was wrong:** QA named seven spots where a thin cane ran through the hero. Counted in the built zone it was 183 bushes: anywhere he can stand, at shin to eye height, thorn wood crossed the middle of his body.
- **The rule now:** every cane is tried against the floor he can stand on before it is laid (`stand_ground.gd`, any zone can use it). One that would pass through him swings aside, hangs over his head from the wall, falls short or roots a step further back. Heaps of the thicket turn on the spot or shrink. Leaves and petals may still brush him.
- **Test:** `test_no_cane_passes_through_him` reads every cane and heap of the built zone (over 10,000 points at his height). On the old zone it names 183, now none.
- **Look passes:** three of mine and one by an independent reviewer, who sent back ten notes. The first fix made the thorn vanish from the church and cloister walls, so tall canes now hang over them, in flower, before they are cut short. Fixed from the notes: bare upright poles, one barb still in his way, a test that could have passed on nothing, and a cane that failed silently.
- **Numbers:** measured in one build. The hero passes at all 69 spots from four sides with his own light off; the weakest step is 11.8, at 140 m (it was 10.3). All 26 packs pass (weakest step 23.9, least seen 0.89). The drawing load is as before.

## Seen on the run (2027-01-01, after Kilfarrow's PR 442)

![Before and after](run_before_after.jpg)

References: the concept view's violet dusk, which stays; Design's rule for the way (a step of 8, or 4 with colour 8, #214); Kilfarrow's run.

- **What was wrong:** the numbers above stand him still, without his own light. Run through on the game's clock (`way_run.tscn`, a look every 0.4 s) he was lost (a step under 4) at 21 of 183 looks. The way is pale and he is the dark figure on it. Where it dipped dark for a second his light came on, and then he was as light as the pale ground after the dip.
- **The ground:** the dips are filled with the same chippings and rubbed flags as the rest of the way: the alms court, the lych way, the church's north door, the cloister's west corner, the slype, both garden gates, the pond lane, the briar way and the postern. The cold brazier and its soot moved off the line he walks.
- **The ponds:** the shortest way hugged the west shore, where half of what stands behind him is black water. `keep_off` now leaves that strip out of the navmesh. He can still be run along the edge by hand, and there he is as hard to see as before.
- **Stray sticks:** the thicket outside put single canes through the walls, which stood inside the rooms like sticks. Counted, 157 heaps did it. Heaps beside a wall now turn or shrink until none does, and a test holds it. Two more tests hold the way off the water and the thorn off the strip beside it.
- **Look passes:** three of mine and one by an independent reviewer, who sent back eight notes. Fixed: thorn that grew onto the pale path once the navmesh left it out, a way test that could have passed on nothing, a wall test that leaned on the builder's own sum, and sluice slabs that were too bright.
- **Numbers on the run, in the rags and with #447's light:** over 181 looks he is never lost (21 of 183 before). Two are short of Design's rule (34 before), both on the causeway between the ponds: steps of 6.0 and 6.9. The looks come from two builds; after the first, only the ground of the slype, the garden and its two gates was made paler, and those stretches were run again.
- **Numbers standing still:** measured in one build, four sides, own light off. The hero passes at all 69 spots, the weakest step 12.2 at 140 m (it was 11.8). All 26 packs pass (weakest 24.0, least seen 0.89). The heaviest view is 1.01 million triangles, 1.83 million in a fight (limit 2.5 million), as before.
- **Doirewood** was run too: 166 looks over about 295 m of its 490 m route, and he is never lost and never short of the rule there. His own light never went out there. Not yet run: 161 to 184 m, 281 to 294 m, 313 to 340 m and from 358 m to the exit.

## The causeway's foot (2027-01-01, QA, Design and the Game Director on PR 455)

![Before and after](causeway_foot_before_after.jpg)

Reference: the rest of the pale way, and Design's rule for it (#214).

- **What was wrong:** the wet bank painted a dark dip across the pale way where it turns onto the causeway, from 272 to 278 m, and another at 282 m. His own light came on there, and over the next pale metres he was as light as the ground: a step of 4.7 at 284 m on my run, 3.0 and 3.6 on the Game Director's and QA's.
- **What changed:** the same trodden chippings fill both dips. Nothing else: no prop, no lamp, and the walking map is the same file.
- **Look passes:** four. The first paint was too strong (the ground read 75 of 100, nearly white) and went down by a third. The second also moved the way a metre off the water; the third showed that the paint does it alone, so the way went back. The fourth carried the paint 3 m up the pond lane, because standing at 270 m had become the weakest spot (9.3, now 11.2).
- **Numbers on the run, in the rags:** 31 looks over 262 to 291 m. The weakest step is 19.5 (284 m), and his own light never comes on. Before: 20 looks over 270 to 291 m, with a 4.7 and a 7.5 among them. The looks past 278 m come from the build before the fourth pass, which only changed the ground west of there.
- **Numbers standing still:** measured in one build, four sides, own light off. The hero passes at all 69 spots; the weakest step is 11.2, at 270 m. It was 12.2 at 140 m, now 12.0. Most spots read 1 to 5 lower than in the last report, also far from the new paint, because the hero himself changed on `main` since then. All 26 packs pass (weakest 24.0, least seen 0.89). The heaviest view is 1.01 million triangles, 1.83 million in a fight (limit 2.5 million), as before.
- **Doirewood's south-east bridge** is the next weakest spot on the run (5.0 to 7.3). Darker ground at both ends of the planks lifts it to 7.7, with a colour step of 8.4. It is not in this build: it waits for the wood's next rebuild.

## PLACEHOLDER and open points (issue #187)

- The Abbess is a grey hump in the preview; there is no fight, and the arena and the locked exit are markers only.
- The survivors cannot be rescued yet. They stand still and silent, with simple faces, until Art's townsfolk and Animation's idles exist. A small white corner of the old sister's wimple shows through the back of her veil. The waypoint stone is the shared stand-in.
- A full fight is counted since 2026-12-31 (the hero and 40 moving mobs of 10k triangles, #362): 1.83 million triangles and 550 draw calls at the thorn gate, the heaviest of 22 views (limits 2.5 million and 1,500, PLACEHOLDER, #363).
- Frame rate is not measured: there is no GPU in the cloud. The triangle count is now inside the budget (see "Draw load and readability pass"), but only a run on real hardware proves 60 fps.
- The fixed camera shows the tower's foot and first floors, not its height.
- Look gaps against the concept: no evening sky or long mist in the fixed camera, so the abbey reads flatter than the painting; the thicket's small leaves are still speckled, and the floors are paler and more evenly lit than the painting (they stay pale so the hero and the mobs show).
- In Kilfarrow the painted abbey church stands 13 m behind the alms gate; here it is about 80 m in. World should move or fade Kilfarrow's backdrop.
