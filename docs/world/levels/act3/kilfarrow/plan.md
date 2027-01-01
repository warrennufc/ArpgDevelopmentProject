# Kilfarrow (Act 3, the main town): level plan

Status: PROPOSED. Townsfolk (still and silent), services, the waypoint stone and parts of the look are PLACEHOLDER (see the end). Follows the shared zone contract and the "Towns" rules in [../../README.md](../../README.md), so it is a hub: nothing fights here, and the one-way rule for combat zones does not apply.

![Kilfarrow top-down plan](plan_layout.png)

The plan image is drawn by code (`python3 tools/world/levels/zone_plan.py data/world/levels/act3/kilfarrow.json docs/world/levels/act3/kilfarrow/plan_layout.png`). The layout is written by `tools/world/levels/layouts/act3_kilfarrow.py`; every house, stall, lamp and person in it is placed by hand.

## References first

- **Concept pack (the target look, PR 111):** `docs/art/inspiration/2026-12-21-act3-kilfarrow-abbey-town`: the gate from the Doirewood road, and the market street up to the abbey. M likes the market street most, so it gets the most room and the most detail.
- **Look bar:** the act's own Doirewood oakwood pass, and Ballywrack's and Dunkeel's town centres.
- **Story:** a walled abbey town at the head of the wood, holding out under the Thorn Abbess. Her briar already pours over the precinct wall.
- **Real places:** Fethard's town wall; Blossom's Gate and the King's Castle at Kilmallock; Ross Errilly friary (transept, slender crossing tower); Irish stepped battlements; stepped market crosses; the keening and waking of the dead.
- **M's rules:** eerie, swampy, very dusky; dense, placed detail; graphical ambience; every light from a source you can see; green only for the hostile.

## Size and flow

- Bounds 108 x 158 m. Walkable floor about 1,400 m².
- 96 m from the entrance to the abbey's alms gate (limit 150). The furthest service is 13 m from the waypoint in the plan check (limit 40).
- The street climbs 3 m from the gate to the abbey. Tall things stand west and north, at the top of the frame. East of the street there is only a burnt shell, yards and low walls, so nothing hides the market.

| # | Space | Size | What the player finds |
| --- | --- | --- | --- |
| 1 | Wood road (entrance) | 5 m road | Doirewood's last oaks and bracken, two way lanterns, a high cross older than the abbey. |
| 2 | Pasture | 30 x 19 m | Uncut grass, staked barriers, a cart nobody came back for, a gibbet, the pyre where the dead are burnt. |
| 3 | The bridge | 8.8 x 3.4 m | Planks on tarred trestles over the town ditch, one rail broken. |
| 4 | The gate | 3.9 m | A gate tower with a raised harrow, a cresset burning on a post before it. It opens as one level cut while the hero is behind or under it. |
| 5 | Market street | 9 to 10 m wide | Lamplit fronts on the west, a jettied chandler's house. On the east a burnt house and its dead under linen. **Wax bench** and **physic bench** (waiting). |
| 6 | Market place, waypoint and save | 33 x 18 m | The market cross with the **parish chest**, the **mercer** and two more stalls, the **forge**, the well, the **rag hawthorn**, refugees at a cooking fire. A cold **bread oven** (waiting). |
| 7 | Alms way | 8 to 10 m wide | Two tall gables, briar hanging off the roofs, the old **almoner**. A **cold brazier** (waiting). |
| 8 | The alms gate (exit) | 3.5 m arch | Barred, barricaded with carts, violet light in its cracks. Exit id `act3_thorn_abbey` (PROPOSED; Story names it). |

## Services

| Service | Who | Open on arrival? |
| --- | --- | --- |
| Story | The almoner, an old lay brother | Yes |
| Stash | The parish chest, chained to the market cross | Yes |
| Smith | The farrier | Yes |
| Vendor | The mercer | Yes |
| Respec | The keeper of the rag hawthorn, where a vow tied in rag may be untied | Yes |
| Food buffs | Bread oven | After the cook is rescued |
| Life regeneration | Physic bench | After the infirmarian is rescued |
| Light radius | Wax bench | After the chandler is rescued |
| Campfires in the abbey | Cold brazier | After the fire-keeper is rescued |

Roles are PROPOSED: Story names them, Design sets the boons. Twenty-five townsfolk and four keepers are at work about the town (`FOLK` and `KEEPERS` in the layout script): a cooking fire with a harper and a nurse, a keening at the bier, a pyre keeper with his rake, a water carrier at the well, a farrier with a horseshoe and a pony waiting.

## Look and light

- **Mood:** dusk after sundown. Blue-violet shade that never goes black, drizzle, leaf fall, mist on the ditch and the road.
- **Light:** warm light is people (horn lanterns, windows, candles, forge, pyre, cooking fire). Violet light is the Abbess (briar blooms, the alms gate, the church windows). Every lamp stands at something you can see.
- **Ground:** pasture, mud, leaf litter and cobbles blend by weight (`town_street.gdshader`). A winding gutter of loose setts runs down the street to a barred drain in the town wall, and flagstones lie before the doors. Rain stands where it has something to show (`puddles` in the layout): a second pass over the ground (`town_mirror.gdshader`) mirrors the lamps, lit windows, awnings, people and the abbess's gate in it.
- **Stone:** coursed limestone, limewash flaking off it, stone slate and thatch share one shader (`town_stone.gdshaderinc`). `town_stone_open.gdshader` is the same stone for buildings that open before the hero.
- **Climate:** `data/climate/humid_heat.tres`, the act's own.

## Self-review: what changed between passes

![First build and now](before_after.jpg)

![Concept and game](concept_vs_game.jpg)

1. **First build:** violet light and a violet grade washed over everything; thatch read as wavy tiles; the rain was a downpour of white lines; lit panes hung in the air where the gate had been cut away; the market floor was one bare field of cobbles. All fixed. Gutter, flags, straw, leaf drifts, a third stall, hens, baskets and a trough were added.
2. **Second build:** flags read as planks, the pasture was one even fern-like mat, a window lamp burnt a white hole in a roof, the ditch glinted white, and the wood road was too dark to read. All fixed. A new test then showed the forge and its smith were hidden behind the chandler's house, and that baskets closed off the cook's pitch. The forge moved to the north-west corner of the market, in full view.

3. **The gate (2026-12-26, QA on PR 180):** it opened along a torn oval that showed its hollow inside, with the roof fire hanging in the air. The whole tower now sinks to one level cut as the hero comes near. The near side drops to knee height; the passage wall behind the hero stays. The cut shows a bed of core stone, and the town wall steps down to it course by course. The fire moved to a post before the gate.
4. **The stub at the gate (2026-12-27, QA on PR 203):** the end of the town wall ran 0.1 m into the tower, so it stood there alone, with a loop from the tower's own wall in it, once the tower opened. Both walls now stop at the tower's side and that hidden loop is gone, as are most of the pale lines the corner stones drew on the cut. [Before and after](gate_stub_before_after.jpg).
5. **Finding the hero (2026-12-27, issue #214):** he was lost at 12 of 15 places in town: dark clothes on dark wet cobbles. A worn way now runs through the town, chippings on the road in, rubbed setts up the street, over the market and before each open keeper (`worn` in the layout, PROPOSED for Story). QA found the first version too pale and dry for the street M likes, so it is now only a little lighter than the rest and just as wet, and the hero's own light (#227) does the rest: all 15 places pass with it on ([hero_contrast.json](hero_contrast.json)). Ground close to the lightness where his light switches makes his number jump, so the gate and the alms gate are darker, not paler. The bridge's planks are silvered, the lantern under the gate is dimmer, and the lantern beside the almoner stands behind him. No scrap of floor is closed in any more. [Before and after](worn_way_before_after.jpg).
6. **A whole cut and a closed ditch (2026-12-27, QA on PR 238, issue #262):** taking the pale lines off the cut had torn a hole through the west pier: grass and barrels showed where solid stone stands. The stones behind the cut are now painted as the cut itself, so it is whole at every step of the opening, with no lines left. It shows how such a tower is built: two skins of laid stone with rubble and lime between. A loop in the west wall that nobody sees, and that showed as a slot while the tower sank, is gone. The ditch's rim has no gaps, and he no longer walks on the spot beside the gate on the way to the watchman. The road in is a little darker, because it lay where his own light switches on and off: he now steps out by 10.7 or more at all 15 places. [Before and after](gate_whole_before_after.jpg).

7. **People, and the gate trap (2026-12-28, issues #179 and #273):** the hooded cones are now modelled people whose job reads from the game camera. A handcart made way for a pony at the farrier's, and a hound lies by the fire. Three look passes, one by an independent reviewer, moved the pyre keeper out from behind his flames, the elders from behind a roof to the bench by the lit door, and the supper woman clear of an awning; turned the nurse to the camera; darkened pale tunics so the hero stays the palest figure; and threw the keener's arms up. The trap: the navmesh ran on inside the gate tower's west pier, so a hero put on that ground stood inside stone and could dodge out behind the houses. That ground is gone and a yard wall closes the gap behind it: 6 of 60 dodges escaped before for each class, none do now. `tests/unit/test_kilfarrow_life.gd` holds all this. The hero now steps out by 12.0 or more at all 15 places. [Before and after](people_before_after.jpg).

8. **Room at the fire (2026-12-28, QA on PR 281):** a hero dodging round the cooking fire could end up in a pocket between the bench, the refugees and the wall. The bench and the refugee behind it moved half a metre, so the way round the fire is open. Of 24 leaps at the fire, 7 went over the bench and all 7 came back out.

9. **A wet street, straw roofs and a lighter town to draw (2026-12-29, issue #179):** the puddles were flat dark blots with orange spots where no lamp was. They now mirror what stands behind them, and ten of them lie down the screen from a light (`test_puddles_lie_down_the_screen_from_a_light`). The ruler-straight gutter winds and ends in a drain. The thatch is combed straw with moss and rain streaks instead of wavy boards, limewash shows its brush strokes and hairlines, yard walls are coped with slabs on edge, and the gate tower has a flagged watch deck. Pale steps and chimney caps no longer break up in dots of shadow. An independent look review of the second pass found seven flaws, all fixed: the hero's long torn reflection, sparkling lamp images, a pale pool at the alms gate, doubled highlights, milky water, blotchy straw, and a gutter like a painted dashed line. People and small things now throw their shadows as one mesh for each patch of town, and the ground no longer does: the market place went from 913 to 680 draw calls, with the same number of triangles. [Before and after](wet_street_before_after.jpg).

10. **A darker street that shows the hero (2026-12-30, issues #179 and #214):** the hero's own light changed (#343), so all 15 spots were measured again as he looks in play. He was lost on the bridge, at the waypoint, before the almoner and at the alms gate, where the ground was as bright as he is. The answer was the concept picture's: dark wet cobbles, and light in pools. The setts, the chippings on the road, the bridge planks and the flags round the waypoint are darker. The lanterns on the market stalls burn lower than the street lamps. The post by the almoner stands further off, and the street drains where he is spoken to, so the lamplit gable is no longer mirrored round the hero's feet (the layout's `dry` circles). The refugees' fire now shows in its puddle, drawn from the same flame as the fire itself. All 15 spots pass in one run with his light on ([hero_contrast.json](hero_contrast.json)). [Before and after](dark_street_before_after.jpg).

11. **Before the almoner, and the road in (2026-12-31, both Directors on PR 378):** he stood in a puddle that mirrored the lamplit gable, dark on bright orange, and his own light flickered on and off there because the ground was as bright as he is. From one side he was 6 lighter than the ground, from the others 12 to 20 darker. That puddle is gone, the setts under him are no longer the pale trodden ones, and one lantern behind the almoner took the place of two. (The old one at the wall stood inside the gable, so its lamp hung in the air.) He is now the lighter one from all four sides, by 8.0 to 14.8. The road at 10 m is darker trodden earth (5.6 before, 9.1 now). A new puddle lies under the lit upper window of the first house by the gate. All 15 places pass. Five of them, at 0, 20, 40, 70 and 90 m, fall just short of 8 in lightness from their worst side (7.2 to 7.9) and pass on colour, as Design's rule for the way allows. The five places nearest the lantern were read again after it moved; the other ten were read just before that. A full fight in the market place draws 1.80 million triangles (limit 2.5 million, #362). [Before and after](almoner_before_after.jpg).

12. **The road, the gate and the alms way (2026-12-31, margins left by item 11):** of the five places that passed on colour only, four now pass on lightness from every side: 0 m 7.6 to 8.1, 20 m 7.7 to 11.1, 40 m 7.2 to 10.5, 90 m 7.9 to 8.0. 70 m stays at 7.5 and passes on colour, because darkening the market place there did nothing for him. The trodden middle of the road, the gate passage and the alms way is darker. Between two of the ten metre places, in the gate's mouth, he was lost (a step of 1.5): the lantern under the vault burned like a street lamp right behind him. It is a small one now, and he reads 8.1 and 12.2 from the two sides read there. The almoner went from 8.0 to 8.8. Three tufts of grass and weed behind the hero's head hold him clear there, so the layout now names them (`weeds`); left to chance they moved with every change of the road and he fell to 7.1. Two briars in the pasture stood where he can walk and moved about 1.5 m. All 15 places pass in one build, and the drawing load is as before. In the pictures he is paler on the right because his own light has come on. [Before and after](gate_lantern_before_after.jpg).

![The gate before and after](gate_before_after.jpg)

13. **Seen on the run (2027-01-01, Game Director on PR 423):** the check stands him still, but a player arrives at 6 m a second. Run from the wood to the alms gate in the castaway rags (`way_run.tscn`, a look every 0.2 s), he was fine inside the gate (10 to 18) but lost on the way to it: 11 looks of 70 under a step of 4, five in a row on the road beside a lantern and six on the bridge. That lantern now stands up the screen and off the road, the road is one even dark tone up to the bridge, the planks are wetter and darker, and the cresset and the lantern under the vault burn lower. An independent look at the first version found the planks so dark that his own light went out on them and he ran into the lamplit gate without it, so they are paler again. Now 4 looks of 70 fall under 4, two of them in a row (0.4 s, in the middle of the bridge); 22 fall short of the whole rule for the way (26 before), most of them by little. What is left comes from his own light, which misjudges him from behind (#440, for Art). In the riveted coif and hauberk no look of 70 falls short. All 15 standing places pass, 14 of them on lightness: 70 m, which passed on colour only, is 9.4, and 10 m is 9.4. The mercer's (7.8) passes on colour. A metre beside the almoner he reads 9.8. [Before and after](run_in_before_after.jpg).

![The road in, the bridge and the market place, before and after](run_in_before_after.jpg)

## PLACEHOLDER and open points (issue #179)

- People stand still and silent, with simple faces, until Art's townsfolk and Animation's idles exist. The peat carrier's creel looks leafy. Services do nothing yet (Gameplay and Animation).
- The waypoint stone is the shared stand-in.
- Frame rate is not measured: there is no GPU in the cloud. The heaviest view (the market place) draws 0.98 million triangles, shadows included, in 674 draw calls ([draw_load.json](draw_load.json)); the pasture was 2.5 million before its oaks were split into smaller patches. The 60 fps target needs a run on real hardware.
- Look gaps against the concept: a lamp off the top of the screen drops out of its puddle, and the violet church windows are only half in frame at the alms gate.
- Service names, the exit id and the rag-tree respec need Story and Design.
