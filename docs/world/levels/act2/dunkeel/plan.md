# Dunkeel (Act 2, the town): level plan

Status: PROPOSED, first build. Townsfolk, services, the waypoint stone and parts of the look are PLACEHOLDER (see the end). Follows the shared zone contract and the "Towns" rules in [../../README.md](../../README.md), so it is a hub: nothing fights here, and the one-way rule for combat zones does not apply.

![Dunkeel top-down plan](plan_layout.png)

The plan image is drawn by code (`python3 tools/world/levels/zone_plan.py data/world/levels/act2/dunkeel.json docs/world/levels/act2/dunkeel/plan_layout.png`). The layout is written by `tools/world/levels/layouts/act2_dunkeel.py`; every number in it is placed by hand.

## References first

- **Concept view (the target look, PLACEHOLDER):** [the town in the crack](../../../../art/inspiration/2026-12-26-act2-dunkeel/notes.md). The bridge is the only way in; cliff behind, gorge in front; tall things at the back; amber only where something burns.
- **Story:** "a mining town that hoards lamp oil and trusts no one". The gallowglass garrison is dead or sealed in below. The miners dug into the empire's old ember mines, and something woke.
- **Real places** ([reference file](../../../../art/inspiration/reference/act2-slieve-morne.md)): Silvermines and Clonmines (mining towns of strong stone houses and towers), Agricola's woodcuts (launder, overshot wheel, windlass, hand sorting), Irish tower houses, Gaelic inauguration stones with footprints.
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
| 8 | Mine yard | 20 m across | Headframe and windlass, ore sorted by hand, dead ember crystal, a cart on rails. A **cold cresset** (waits for the fire-keeper). |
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

Roles are PROPOSED: Story names them, Design sets the boons. Eighteen townsfolk stand, sit and kneel about the lanes.

## Look and light

- **Mood:** last light at the bottom of a crack. Navy shade, snow that still glows, steady snowfall, mist in the gorge.
- **Light:** 21 warm lamps, each at a lantern, a cresset, the forge or the caged fire. Three cast shadows. Shutter slits only glow; they light nothing, because the town wastes nothing.
- **Ground:** snow, slush, frozen mud, worn flags and ore dust, each with its own edge (`hold_ground.gdshader`).
- **Climate:** `data/climate/frost.tres`, the act's cold.

## Self-review: what changed between passes

![First build and now](before_after.jpg)

![Concept and game](concept_vs_game.jpg)

1. **First build:** the gorge wall was missing (its faces were wound backwards), the drying house hid the mine door, the gate's roof hid the hero for 4.5 m, lanes were almost black, and ledges on the cliff were ruled rectangles. All fixed. Pines, thorns and rooms cut into the cliff were added.
2. **Second build:** the frozen wheel was buried in the rock, the mine yard was a flat black disc, and a new test showed the right-hand drum hid the hero for 8.4 m of the lane. The wheel moved out, the yard got rails, buckets and snow patches, and the drum lost its top. The test now allows 3 m.

## PLACEHOLDER and open points (issue #177)

- People are stand-in figures, and services do nothing yet (Gameplay and Animation).
- The waypoint stone is the shared stand-in.
- Frame rate is not measured: there is no GPU in the cloud. The whole zone is about 295,000 triangles, 21 lamps, 3 of them casting shadows.
- Look gaps against the concept: the mine yard floor is plain, snow on the cliff ledges is flat, folk are dark against the lane, and houses share one shape.
- Service names, the exit id and the oath-stone respec need Story and Design.
