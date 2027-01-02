# Shellback Crab: motion sheet

Act 1, wildlife, bruiser. A shore crab with a wreck's hatch cover for a shell. Scene: `scenes/world/mobs/shellback_crab.tscn`. **The body is a PLACEHOLDER blockout; Art owns the final model.**

## Body plan

Low and wide: about 3 m from toe to toe, back at 0.8 m, less than half the hero's height. Eight walking legs of 1.63 m (merus 0.64, propodus 0.61, dactyl 0.38), fanned from 60° to 133° off the nose, knees above the hull. Two claws; the right one is the crusher, 30% thicker. The hatch is narrower than the shell so the knees rise beside it, and is only wedged on: it lags and rattles on its own bone, and rocks over its rim, so a tipping edge lifts instead of sinking into the legs.

## Gait

It travels sideways, nose to its prey (`travel_side_deg = 90`; ask `data.travel_yaw()`). Any other direction works too.

- Two groups of four legs alternate. Each pair trails the one in front by 5.5% of a stride and footfalls scatter by up to 4 cm, so it ripples instead of ticking.
- At least four feet stay down at a steady pace. Real shore crabs on land almost never have fewer than three down ([Martinez and others 1998](https://cob.silverchair.com/jeb/article/201/18/2609/7763/Underwater-punting-by-an-intertidal-crab-a-novel)).
- In real shore crabs the trailing legs drive with the muscles that straighten them and the leading legs with the ones that fold them ([Clarac, Libersat, Pflüger and Rathmayer 1987, abstract](https://ouci.dntb.gov.ua/works/40L3YMP4)). Here that falls out of the feet staying put while the hull passes over them.

| Speed | Stride | Strides per second | Time a foot stands | Feet down | Step height |
| --- | --- | --- | --- | --- | --- |
| 1.3 m/s | 0.79 m | 1.7 | 61% | 4 to 6 | 19 cm |
| 2.4 m/s | 1.14 m | 2.1 | 57% | 4 to 6 | 22 cm |
| 3.2 m/s | 1.27 m | 2.5 | 54% | 4 to 5 | 24 cm |

## References for rest, notice and slam

Principles only; nothing is traced or copied.

| Real crab | Quality matched |
| --- | --- |
| *Carcinus maenas* in fights ([Glasgow thesis, table 1](https://theses.gla.ac.uk/75893/1/13818629.pdf)): in the cheliped display it lifts its body high on fully stretched legs; in the lateral merus display the claws go out to the sides, held open | The notice: hull up on planted legs, both claws out to the sides and open. Kept lower than a real crab's so that it can't be read as the slam |
| The same animal ([Sneddon and others 2000](https://cob.silverchair.com/jeb/article-pdf/203/3/537/3288009/jexbio_203_3_537.pdf)): "the crabs stand high on the ambulatory legs and display their claws to an opponent" | The body rises with the claws, not after them |
| Eyes of *Carcinus* ([two-dimensional records of the eyecup](https://openresearch-repository.anu.edu.au/items/922a19ef-1d51-4ea6-ad7e-e478da84ec53)): they drift and flick in every direction, and do not roll | Stalks yaw and pitch, never roll, and drift a little at rest |
| Eyes of the rock crab *Pachygrapsus* ([eye movements](https://cob.silverchair.com/jeb/article/154/1/81/5956/Eye-Movements-in-the-Rock-Crab-Pachygrapsus)): the two mostly move together, and the eye that turns outward flicks faster | Both turn the same way, the outer eye further |
| A feeding hermit crab ([Schembri 1982](https://um.edu.mt/library/oar/bitstream/123456789/21171/1/Schembri%20%281982%29%20Zoomorphology%20101%20pp17-38.pdf)): the small claw plants its tip and scoops up pinches of sediment, the big one is for cracking | The left claw feeds, the crusher only turns the sand over. No source was found that describes this for *Carcinus*, so the meal's timing is our own |

## At rest

All of it follows from the gaze's clock, so 60 and 240 Hz draw the same, and fades in 0.2 s when it moves or strikes. All eight feet stay planted.

- **Eyes:** each stalk on its own bone. The eye on the side it looks to turns 1.15 times the gaze, the other 0.8, and each drifts 9° of its own. They stay on the hero while it walks.
- **Claws:** the keyed move `feed`. The left reaches out, pinches the sand twice, brings it to the mouth and nibbles; the crusher reaches, rakes and folds in. Clocks of 5.7 and 6.9 s, and each meal is 70 to 100% of full size, so it does not repeat. Each tip travels 60 to 85 cm.
- **Hull:** one breath in 3.9 s lifts it about 4 cm either way and tips it 2°; its weight goes from side to side in 10.7 s. The hatch follows 0.45 s later.
- **With the hero in sight** it stops eating and holds its claws ready with a small sway.

## Notice: threat display

Keyed move `notice`, 0.68 s, over whatever the feet do. Wide and low: the hull rises 7.5 cm and tips only 5.5°, both claws go out to about 0.9 to 1.0 m each side of the nose and 1.0 to 1.2 m high, held in front of the legs so they show against the ground. Both snap shut twice, at 0.12 and 0.24 s, and stay open after. Held to about 0.3 s, when the mob sets off, then it sinks 3 cm and melts into the scuttle.

It can't be taken for the slam: that one goes **down** behind the hatch first, rears by 24°, lifts **one** claw to 1.9 m and has a red ring.

## Attack: hatch guard, claw slam

| Time | Pose |
| --- | --- |
| 0 to 0.46 s | Drops its nose and turns the hatch into a shield, claws tucked behind |
| 0.46 to 0.80 s | Rears back, crusher claw high and open above the hatch |
| **0.90 s** | **Contact.** Whole body falls into the slam. Hatch jumps in its seat |
| 0.97 s | Hull sinks 6 cm further than at the blow; the hatch jumps 10 cm |
| 1.08 s | Hull rebounds once, by 10 cm. The claw stays dug in, within 3 cm |
| 1.2 to 1.35 s | It sinks once more, 5 cm, and heaves itself up by 7 cm to pull the claw free |
| 1.2 to 1.4 s | Claw drags back along the sand and comes free |
| to 1.75 s | Off claw, then hatch settle last |

Low, then tall, then down: the outline changes twice before the blow. All eight feet stay planted and the legs stay clear of the hatch by at least 10 cm. Red ring 1.2 m wide in radius, 1.55 m in front.

## Hits

- **Light:** the hatch clicks. It kicks 4.5° and rattles out in 0.3 s; the body does not move.
- **Heavy:** rocked back 20 cm over its feet, away from the blow, lifted and tipped 12°, hatch jumping 13°. Settled by 0.7 s. It does not stop an attack. A crab busy attacking takes only 40% of the rock, and the hatch and claws still jump in full, so no leg folds and no hip comes below 18 cm whatever side the hit comes from.

## Death

Jolts, then its right legs give way first. The hull lands at 0.54 s, the hatch clatters, the legs fold up beside the hull one after another, tips tucked in, and the green goes out of its eyes. Dead still at 2.3 s. The carcass stays until World removes it.

## Known gaps

- The crusher's forearm dips up to 2.5 cm into the hatch's front edge for a few frames around the slam. Legs do not: from skin to wood the least is 10 cm in the slam, 5 cm in a heavy flinch and 3 cm when one hits the other, from any of eight sides (`test_shellback_crab_rest.gd`).
- Not filmed from behind, where the hatch should hide most of the meal and the eyes.
- Crabs feel ahead with the first pair on rough ground. These legs all step alike.
- "Heavy hits splinter the hatch" and the tide flip are not made.
