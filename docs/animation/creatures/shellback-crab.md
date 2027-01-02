# Shellback Crab: motion sheet

Act 1, wildlife, bruiser. A shore crab with a wreck's hatch cover for a shell. Scene: `scenes/world/mobs/shellback_crab.tscn`. **The body is a PLACEHOLDER blockout; Art owns the final model.**

## Body plan

Low and wide: about 3 m from toe to toe, back at 0.8 m, less than half the hero's height. Eight walking legs of 1.63 m (merus 0.64, propodus 0.61, dactyl 0.38), fanned from 60° to 133° off the nose, knees above the hull. Two claws; the right one is the crusher, 30% thicker. The hatch is narrower than the shell so the knees rise beside it, and is only wedged on: it lags and rattles on its own bone.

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

## Attack: hatch guard, claw slam

| Time | Pose |
| --- | --- |
| 0 to 0.46 s | Drops its nose and turns the hatch into a shield, claws tucked behind |
| 0.46 to 0.80 s | Rears back, crusher claw high and open above the hatch |
| **0.90 s** | **Contact.** Whole body falls into the slam. Hatch jumps in its seat |
| to 1.75 s | Claw drags back, settles |

Low, then tall, then down: the outline changes twice before the blow. All eight feet stay planted and the legs stay clear of the hatch: 1.1 cm at the closest, where the left front knee passes its edge. For that the hull swings 6 cm toward the crusher as it lands and the hatch leans 2.5° in the guard. Red ring 1.2 m wide in radius, 1.55 m in front.

## Hits

- **Light:** the hatch clicks. It kicks 4.5° and rattles out in 0.3 s; the body does not move.
- **Heavy:** rocked back 20 cm over its feet, away from the blow, in 4 frames, hatch jumping 13°. Settled by 0.7 s. It does not stop an attack. A crab busy attacking takes only 40% of the rock, and the hatch and claws still jump in full, so no leg folds and no hip comes below 18 cm whatever side the hit comes from.

## Death

Jolts, then its right legs give way first. The hull lands at 0.54 s, the hatch clatters, the legs fold up beside the hull one after another, tips tucked in, and the green goes out of its eyes. Dead still at 2.3 s. The carcass stays until World removes it.

## Known gaps

- In a heavy flinch the knees on the side it is knocked toward go up to 3.5 cm into the edge of the hatch, for up to 0.17 s.
- Crabs feel ahead with the first pair on rough ground. These legs all step alike.
- "Heavy hits splinter the hatch" and the tide flip are not made.
