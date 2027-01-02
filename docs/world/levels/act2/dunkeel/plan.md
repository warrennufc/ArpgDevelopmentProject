# Dunkeel (Act 2, the town): level plan

Status: PROPOSED, rock and roofs pass (the gorge and the cliff built block by block, a roof of its own on every house). The townsfolk stand still and silent, and with the services, the waypoint stone and parts of the look they are PLACEHOLDER (see the end). Follows the shared zone contract and the "Towns" rules in [../../README.md](../../README.md), so it is a hub: nothing fights here, and the one-way rule for combat zones does not apply.

![Dunkeel top-down plan](plan_layout.png)

The plan image is drawn by code (`python3 tools/world/levels/zone_plan.py data/world/levels/act2/dunkeel.json docs/world/levels/act2/dunkeel/plan_layout.png`). The layout is written by `tools/world/levels/layouts/act2_dunkeel.py`; every number in it is placed by hand.

## References first

- **Concept view (the target look, PLACEHOLDER):** [the town in the crack](../../../../art/inspiration/2026-12-26-act2-dunkeel/notes.md). The bridge is the only way in; cliff behind, gorge in front; tall things at the back; amber only where something burns.
- **Story:** "a mining town that hoards lamp oil and trusts no one". The gallowglass garrison is dead or sealed in below. The miners dug into the empire's old ember mines, and something woke.
- **Real places** ([reference file](../../../../art/inspiration/reference/act2-slieve-morne.md)): Silvermines and Clonmines (mining towns of strong stone houses and towers), Agricola's woodcuts (launder, overshot wheel, windlass, hand sorting), Irish tower houses, Gaelic inauguration stones with footprints.
- **For the people** (looked at for dress, tools and how a job is held, never copied): the woodcuts of Agricola's *De re metallica* (Basel, 1556) for windlass hands, breaking, hand sorting, buddling and the miner's hood and leather seat; the illuminated title page of the Kutná Hora hymnal (about 1490) for a whole mining town at work, in pale hooded smocks; the concept view for the colours.
- **For the rock and the roofs** (known types, looked at for how they are built, never copied): the granite of the Mournes, which breaks along sheet joints that dip and long upright ones that wander; crow-stepped gables as on Irish tower houses and merchants' houses of the 16th century; roped thatch of the windy west coast; plain slate, hipped roofs and jettied timber storeys.
- **M's rules:** a town with the pace of Kilfarrow's market street; dense, placed detail; graphical ambience; every light from a source you can see.

## Size and flow

- Bounds 130 x 166 m, most of it cliff and gorge. Walkable floor about 1,330 m².
- 127 m from the entrance to the mine door (limit 150). The furthest service is 36 m from the waypoint (limit 40).
- The town lies along a ledge at 45 degrees to the map, so the lane runs straight across the screen: cliff and houses at the top of the frame, parapet and gorge at the bottom. Nothing taller than a cart stands between the camera and the lane, except the gate.

| # | Space | Size | What the player finds |
| --- | --- | --- | --- |
| 1 | Far bank (entrance) | 5 m road | Pines and thorn in deep snow, a cairn, one lantern. The bridge ahead. |
| 2 | The bridge | 19 x 3.4 m | Trestles over the gorge, planks trodden clear down the middle, a black river 9 m below. |
| 3 | The gate | 3.4 m | Two drums, one with its top fallen and never cleared; the portcullis hauled up; a watcher's slit over your head. |
| 4 | Gate yard | 13 m across | Two watchmen. The **cold kitchen** (waits for the cook). |
| 5 | Shutter lane | 7 m wide | Shut houses with one amber line each. A loaded cart. The **herb house** (waits for the herbalist). |
| 6 | The court, waypoint and save | 18 + 19 m | One caged fire for the whole town. The constable's tower with the **mine-reeve** at its door, the **strongbox**, the **forge**, the **chandlery** with its barred hatch, the **oath-stone**. |
| 7 | Wheel lane | 6.6 m wide | Under the frozen launder to a waterwheel hung with ice. The **lamp house** (waits for the lamp-maker). |
| 8 | Mine yard | 20 m across | Headframe and windlass, a railed ore road from the iron door to a stop by the heap, a loaded tub, a plank floor where ore is sorted by hand, a round washing pit frozen in its rings, dead ember crystal. A **cold cresset** (waits for the fire-keeper). |
| 9 | The iron door (exit) | 3.5 m | One leaf stands open on the dark. It bars from the town's side. Exit id `act2_ember_mines` (PROPOSED; Story names the next zone). |

## Services

| Service | Who | Open on arrival? |
| --- | --- | --- |
| Story | The mine-reeve | Yes |
| Stash | The strongbox, chained to the tower | Yes |
| Smith | The pick-smith | Yes |
| Vendor | The oil-chandler | Yes |
| Respec | The gallowglass oath-stone, where an oath may be unsworn | Yes |
| Food buffs | Cold kitchen | After the cook is rescued |
| Life regeneration | Herb house | After the herbalist is rescued |
| Light radius | Lamp bench | After the lamp-maker is rescued |
| Campfires in the mines | Cold cresset | After the fire-keeper is rescued |

Roles are PROPOSED: Story names them, Design sets the boons. Twenty-five townsfolk and four keepers are about the lanes, in 18 or more different trades, no more than three people to one.

![The townsfolk, close up, in plain light](people_close_up.jpg)

The figures come from `dunkeel_people.gd` (trades and hats) and `dunkeel_folk.gd` (who wears what), on top of the shared figure builder. The layout's `look` names the person.

## Look and light

- **Mood:** last light at the bottom of a crack. Navy shade, snow that still glows, steady snowfall, mist in the gorge.
- **Light:** 21 warm lamps, each at a lantern, a cresset, the forge or the caged fire. Three cast shadows. Shutter slits only glow; they light nothing, because the town wastes nothing.
- **Ground:** wherever people walk, crushed white spar from the mine's tips is trodden into the mud (PROPOSED for Story), so the hero stands out on it (#214). Worn flags, slush, snow and streaks of ore dust lie over it, each with its own edge (`hold_ground.gdshader`). Dark mud stays at the doors.
- **Climate:** `data/climate/frost.tres`, the act's cold.

## Self-review: what changed between passes

![First build and now](before_after.jpg)

![Concept and game](concept_vs_game.jpg)

1. **First build:** the gorge wall was missing (its faces were wound backwards), the drying house hid the mine door, the gate's roof hid the hero for 4.5 m, lanes were almost black, and ledges on the cliff were ruled rectangles. All fixed. Pines, thorns and rooms cut into the cliff were added.
2. **Second build:** the frozen wheel was buried in the rock, the mine yard was a flat black disc, and a new test showed the right-hand drum hid the hero for 8.4 m of the lane. The wheel moved out, the yard got rails, buckets and snow patches, and the drum lost its top. The test now allows 3 m.

3. **Readable hero (27 Dec):** measured with `mob_contrast.gd --hero` every 10 m of the way and before the five open keepers ([hero_contrast.json](hero_contrast.json)). He was under the PROPOSED limit (a lightness step of 8, 60 % of his outline showing) at 7 of 19 spots; now he passes at all 19 and the weakest was 12.3 (10.1 since his own light is held out of the measuring). In the gateway a pale floor was not enough, because the lantern lit him as brightly as the ground: it now hangs behind him, on the town side, over trampled snow.
4. **Same pass, look:** snow on the rock was cut along the triangles and now follows the stone; neighbouring stretches of cliff are lit as one; the ore road replaced loose rails that read as a ladder; the heaps are stones, not boxes; slates are split by hand; the waypoint is a pillar with the ember barred in a niche; the outer wall reaches the cliff and the road runs on out of the picture.

![Before and now](readable_before_after.jpg)

5. **Rim stones (27 Dec, later):** the boulders outside the parapet stood in an even row. They now lie in loose falls with bare snow between, a few big ones among small ones. The first try used stones so big that the snow slope cut them into shards; they are smaller now and sit on the snow. The mine door is iron worn grey now, because black iron swallowed the hero on the threshold.

![Before and now: the rim](rim_before_after.jpg)

6. **The bridge can be crossed (27 Dec, evening):** the invisible wall along the gorge's lip ran across both ends of the bridge, so the real hero stopped at (74.5, 52.1) and could not get into town, in or out (#262). The bridge's own rails hung nine metres under the deck, so he could also have walked off its side. The lip is now open where the planks cross it and the rails stand at the deck. The zone test now walks a body the size of the hero to the exit and back, to every keeper, and out at every half metre of the rim (`ZoneRoute.faults_underfoot`).

7. **People at their trades (28 Dec):** every townsperson was a hooded cone. They are now people with a face, hands, a trade and a tool. The first set stood about with empty hands and the sorters floated over their floor; the benches faced away from the fire, two people sat inside theirs, and the pale smocks vanished against snow. All fixed, and each person was checked to be in view from the game camera.
8. **No ground inside a prop:** 27 spots of walkable ground lay inside the tool rack, the oil jars and two dead ember crystals, where a dodge could leave the hero stuck. There are none now, and `test_dunkeel_life.gd` fails if one comes back. Moving the rack also closed off a pocket at the forge that cut the smith off, which the same test now looks for.
9. **Same pass, look:** the launder was a flat pale strip and is now boards with dark ice between them; the fall on the wheel is ropes of ice; the pale blobs on the gorge wall turned out to be snow, which now mostly lies in broken lines along the ledges. The gate drum hid the hero for 3.2 m; the way there is moved off it, and he is hidden for about 2.5 m at most (limit 3). He passes the contrast check at all 19 spots, the weakest 9.2 on the bridge (limit 8).

![Before and now: the people](people_before_after.jpg)

10. **Rock and roofs (29 Dec):** the gorge wall was one smeared sheet with cloudy white patches, the stones along its lip were eggs, and all eight houses had the same roof.
    - **Rock:** the gorge and the cliff are now separate blocks in ribs and beds that dip (`dunkeel_crag.gd`, `hold_crag.gdshader`), with real snow lying on the ledges that are deep enough to hold it, and ice where water ran over. Fallen stones are angular. Other zones can use the same tool.
    - **Roofs:** crow-stepped slate, roped thatch, a hipped roof, a jettied timber storey over the chandler's hatch, one roof fallen in, and one with a hoist (`dunkeel_houses.gd`, key `roof` in the layout). Snow is a modelled blanket: whole on the cold houses, melted back from the chimney on the lived-in ones.
    - **What looking again fixed:** the blocks first read as laid masonry, because the upright joints were ruled lines; they now jog from bed to bed. Thatch read as planks. Snow had smooth, drawn edges. Gaps between blocks showed black. A dark slit ran along the snow outside the parapet. A spike of rock stood through a dwelling. Stones at the cliff's foot seemed to float.
    - **Cheaper to draw:** the first build of the new rock took the court to 2.08 million triangles with the hero in it. Now one sun shadow map serves the whole picture instead of four, and the lamps leave the rock out of their shadows. The heaviest view went from 587,160 to 407,053 triangles without the hero, so the court has room for him (QA measured 1.41 million with him before).
    - **The hero:** still passes at all 19 spots, now in the worst of four facings (#307). The weakest is 9.2 on the bridge (limit 8).

![Before and now: rock and roofs](rock_and_roofs_before_after.jpg)

11. **Straw that reads as straw, and a sill at the mine door (31 Dec).** References: the concept view, roped thatch of the Irish west coast, and Agricola's woodcuts for a mine's mouth. Flaws found and fixed over three passes and one independent review:
    - **Thatch:** bare straw ran in ruled strips from ridge to eaves and read as boards. The straw now lies in leaning armfuls with cut ends, some of it gone to moss, and nothing runs in one line down the roof. The wind has scoured ragged patches bare in place of one straight slid strip. Ropes hold it down, tucked under the snow's lip, and loose wisps hang at the eaves (`dunkeel_houses.gd`, `hold_stone.gdshader`). The review saw seams between the armfuls and rope lying on top of snow; both are fixed, but for one hair-thin rope end at the hipped roof's eaves.
    - **Sill:** three rows of pale granite slabs, worn free of snow, lie before the mine door, so the threshold and the hero on it can be found (130 m along the way): his lightness step there went from 11.1 to 16.9 (limit 8). The first try had drifts that read as crumpled paper, the second a ruled front edge. The slabs are low, because he walks on the ground under them (tested: under 10 cm).
    - **Fights are counted here too now:** the hero and 40 stand-ins at every view. The heaviest is 1.50 million triangles at the west side of the court (PLACEHOLDER limit 2.5 million).
    - **The hero** still passes at all 19 spots in the worst of four facings; the weakest is 9.3 on the bridge.

![Before and now: straw and sill](straw_and_sill_before_after.jpg)

12. **Landmarks in real shapes (2 Jan 2027, #177):** the gate, the tower, the smithy, the mine door, the bridge, the far bank and everything that stands in the court were flat boxes with a drawn pattern. Judged in the new painted picture, aiming for big shapes, clear values and worn edges. References, from memory and not looked up: the gate drums of Trim and the town gate at Fethard; Clara Castle and Dunguaire for the tower; galloglass grave slabs at Clonca and Iona and the footprint stone on Dunadd; Agricola's woodcuts; snow-laden spruce at the High Tatras tree line; the Corlea trackway for the bridge's split logs.
    - **Gate and parapet** (`dunkeel_gate.gd`, `dunkeel_stone.gd`): every stone is a cut solid in broken courses. The right drum is thrown down on its outer side; the cresset is a squat iron basket on a flagged platform.
    - **Tower, smithy, mine door** (`dunkeel_tower.gd`, `dunkeel_buildings.gd`): battered foot, proud corner stones, a door of two arches behind an iron grille, worn steps; an open hearth under slates; one cracked lintel held up by a beam and prop.
    - **Far bank and bridge** (`dunkeel_bank.gd`, `dunkeel_pine.gd`, `dunkeel_bridge.gd`, `hold_growth.gdshader`): 52 trees where there were 14, tall grass and bracken in beds, drifts with form, a march stone. Nothing there is walked through, so no grass slows the hero. No pine hides the road (tested).
    - **Court** (`dunkeel_court.gd`, `dunkeel_court_goods.gd`): waypoint stone, caged fire, well, oath-stone, strongbox, washing, graves and seats.
    - **What the independent review found:** ten flaws, worst first: the oath-stone read as a skull, the washing as hanging people, the thrown-down drum as a rubble heap, the bridge as a stair, the pines as shards. All ten were worked on and looked at again by the builder, not by the reviewer.
    - **Cost:** the gate, the tower and the walls throw their shadow from a plain shape inside them instead of from every stone, and the lamps leave the walls and the tower out. The heaviest fight went from 1.50 to 1.76 million triangles (court, west side; PLACEHOLDER limit 2.5 million), the heaviest view at rest to 565,987 (shutter lane), which leaves the hero the room a test keeps for him.
    - **The hero** passes at all 19 spots in the worst of four facings. The weakest is 9.2 at 80 m (limit 8); the bridge went from 9.3 to 13.2, but 80 m was 12.7 before and the smith's and the oath-stone's spots fell from about 14 to 10.4. The tool measures the picture without the painted pass (#469).

![Before and now: landmarks](landmarks_before_after.jpg)

## PLACEHOLDER and open points (issue #177)

- People stand still and make no sound, their faces are plain, and services do nothing yet (Gameplay and Animation).
- The waypoint stone is Dunkeel's own lamp-stone, until World & Levels has one shared waypoint scene.
- Frame rate is not measured: there is no GPU in the cloud. Counted triangles and draw calls are in [draw_load.json](draw_load.json).
- Look gaps: the houses still have flat walls with a drawn stone pattern beside the laid tower and gate; the launder, the headframe, the carts and the boulders outside the parapet keep their razor edges; the left rail's shadow on the bridge has a saw-tooth edge; the carved post heads and the axe on the oath-stone are too faint to read at game size; the town's ground is paler and drier than in the concept (on purpose, so the hero reads); the mountains beyond the cliff are never seen.
- Service names, the exit id and the oath-stone respec need Story and Design.
