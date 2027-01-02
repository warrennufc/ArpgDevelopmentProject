# Animation sources

Every captured clip in `assets/animation/` is listed here before it lands. Allowed libraries and rules are in [docs/departments/animation.md](../../docs/departments/animation.md).

| Clip | Library | URL | Licence | Credit |
| --- | --- | --- | --- | --- |
| Neutral forward run (`Neutral_FR.bvh`, frames 502 to 550) and standing idle (`Neutral_ID.bvh`, calibration only) | 100STYLE | https://www.ianxmason.com/100style/ (Zenodo record 8127870) | CC BY 4.0 | The 100STYLE Dataset - Ian Mason |
| Heavyset forward run (`Heavyset_FR.bvh`, cycle from frame 807) and forward walk (`Heavyset_FW.bvh`, cycle from frame 831) | 100STYLE | https://www.ianxmason.com/100style/ (Zenodo record 8127870) | CC BY 4.0 | The 100STYLE Dataset - Ian Mason |
| Universal Animation Library: Idle, Walk, Jog, Sprint, Roll, Sword idle/attack, Spell enter/idle/shoot/exit, Punch jab/cross, Hit chest/head, Death01 | Quaternius UAL 1 (Standard) | https://opengameart.org/content/universal-animation-library | CC0 | Quaternius (optional) |
| Universal Animation Library 2: Sword Regular A/B/C and combo, Sword block and dash, Shield idle/bash/dash, Ninja jump, Slide, Overhand throw, Melee hook, Hit knockback, Zombie walk/idle/scratch | Quaternius UAL 2 (Standard) | https://opengameart.org/content/universal-animation-library-2 | CC0 | Quaternius (optional) |
| `hero_hits.glb` flinches, staggers and deaths, trunk and arms: Hit_Chest, Hit_Head, Death01, Jump_Land, Swim_Fwd_Loop | Quaternius UAL 1 (Standard) | https://opengameart.org/content/universal-animation-library | CC0 | Quaternius (optional) |
| `hero_hits.glb` staggers, trunk and arms, and a lying arm: Idle_Shield_Break, LayToIdle | Quaternius UAL 2 (Standard) | https://opengameart.org/content/universal-animation-library-2 | CC0 | Quaternius (optional) |
| `hero_hits.glb` catch-steps: foot swings averaged over frames 300 to 3300 of Neutral backward, sideways and forward run (`Neutral_BR.bvh`, `Neutral_SR.bvh`, `Neutral_FR.bvh`) | 100STYLE | https://www.ianxmason.com/100style/ (Zenodo record 8127870) | CC BY 4.0 | The 100STYLE Dataset - Ian Mason |

## hero_locomotion.glb

Built by `tools/animation/build_locomotion.sh` from `tools/animation/locomotion_jobs.json`. Frames are source frames at 60 fps.

| Clip | Source | Changes besides retargeting and foot planting |
| --- | --- | --- |
| `walk` | 100STYLE `Neutral_FW.bvh`, 579 to 660 | none |
| `run` | 100STYLE `Neutral_FR.bvh`, 499 to 547 | cycle 9% faster, stride lengthened from 1.96 to 2.7 m/s, left and right steps averaged, arm swing 2.2 times larger and moved 18 degrees back so the hands pass the hips, elbows 8 degrees more open and pumping with the swing, forearms turned out 25 degrees, palms turned in |
| `run_fast` | Quaternius UAL 1 `Sprint_Loop` | set to 6 m/s, trunk 12 degrees more upright, bob 20% smaller, left and right steps averaged, foot roll keyed, chest swing cut to 20 degrees each way, pelvis swing of 7 degrees keyed, arm swing 1.9 times larger and moved 9 degrees back so the hands pass the hips, elbows closer to the ribs and pumping with the swing |
| `walk_back` | 100STYLE `Neutral_BW.bvh`, 6117 to 6187 | none |
| `run_back` | 100STYLE `Neutral_BR.bvh`, 2472 to 2510 | stride lengthened from 1.18 to 3.5 m/s, left and right steps averaged, arm swing 5 times larger and moved 10 degrees back, elbows 22 degrees more open and pumping with the swing, forearms turned out 40 degrees, palms turned in |
| `run_back_left`, `run_back_right` | made from `run_back` | legs turned 45 degrees under the pelvis |
| `run_back_fast` | Quaternius UAL 1 `Sprint_Loop`, played backward in time | as `run_fast`, but trunk 34 degrees more upright, bob 60% smaller, chest swing 14 degrees, arm swing 1.2 times larger and moved 12 degrees back, and the foot roll keyed to land on the ball of the foot |
| `run_back_fast_left`, `run_back_fast_right` | made from `run_back_fast` | legs turned 45 degrees under the pelvis |
| `run_left45`, `run_right45` | made from `run_fast` | legs turned 45 degrees under the pelvis, chest swing 13 degrees, pelvis swing 5, elbows slightly wider |
| `strafe_walk_left` | 100STYLE `Neutral_SR.bvh`, 1518 to 1558 | re-timed so the right foot lands half way, 36 frames, 1.25 m/s, bob 40% smaller, feet set further apart |
| `strafe_walk_right` | 100STYLE `Neutral_SR.bvh`, 2720 to 2758 | re-timed so the right foot lands half way, 36 frames, 1.25 m/s, bob 70% smaller, feet set slightly further apart |
| `walk_heavy`, `run_heavy` | 100STYLE `Heavyset_FW.bvh` 831 to 908, `Heavyset_FR.bvh` 807 to 866 | none |
| `idle_sway` | Quaternius UAL 1 `Idle_Loop` with keyed sway | the clip M approved, with its breathing taken out into `breath` (#97) and its feet put on the ground (#417), copied key for key |
| `breath` | Quaternius UAL 1 `Idle_Loop` | one breath, averaged over the clip; holds the change to a pose, not a pose |

Every loop also has its pelvis, chest and head facing straight ahead on average, lifts the swinging foot clear of the floor, has half the captured wrist swing, and has loose half-curled fingers (keyed).
100STYLE is by Ian Mason, CC BY 4.0, and these clips are changed from the original.

## sluagh_locomotion.glb

Built by `tools/animation/build_sluagh.sh` from `tools/animation/sluagh_jobs.json`.

| Clip | Source | Changes besides retargeting and foot planting |
| --- | --- | --- |
| `sluagh_walk` | Quaternius UAL 2 `Zombie_Walk_Fwd_Loop` (CC0) | set to 1.1 m/s, feet 21 cm closer together, hips 3.5 cm further over the standing foot, bob 20% smaller, trunk smoothed, face hanging, elbows 22 degrees more open and pumping, arms further forward, the right heel lifts before the foot leaves and its toes hang after it |
| `sluagh_chase` | 100STYLE `BentForward_FR.bvh`, 3515 to 3566 (CC BY 4.0, The 100STYLE Dataset - Ian Mason) | stride lengthened from 1.6 to 3.5 m/s, a third more steps a second, left and right steps partly averaged, trunk smoothed and 4 degrees lower, bob 1.8 times larger, foot roll, arm swing and pelvis swing keyed, arms further forward and out, feet set further apart |

| `sluagh_idle` | Quaternius UAL 2 `Zombie_Idle_Loop` (CC0) | feet set apart and planted, trunk smoothed |
| `sluagh_step_right`, `sluagh_step_left` | 100STYLE `Rushed_SR.bvh`, 1522 to 1558 (CC BY 4.0, The 100STYLE Dataset - Ian Mason) | set to 3.5 m/s, bent lower, foot roll keyed; the left one is the right one mirrored |

In every loop the arms are keyed: both hands carry an oar.

## sluagh_attacks.glb

`sluagh_strike`: body from Quaternius UAL 2 `TreeChopping_Loop` (CC0), with the blow and its timing keyed on top by `tools/animation/key_oar.py` from `sluagh_strike.json`.

`assets/models/mobs/oar.glb` is our own, made by `tools/animation/make_oar.py`. PLACEHOLDER for Art (#12).

## hero_dodges.glb

Built by `tools/animation/build_dodges.sh` from `tools/animation/dodge_jobs.json` (Warrior `leap` and `leap_back`, Ranger `dash` and `dash_back`, Mage `blink_out` and `blink_in`). The two backward clips are made the same way: `dash_back` runs the sprint backward in time and keeps 45% of its chest turn.

| Part | Source | Licence |
| --- | --- | --- |
| `leap`, `dash`, `leap_back`, `dash_back`, `blink_out`, `blink_in` | Quaternius UAL 1 `Sprint_Loop` and `Jump_Loop` | CC0 |
| `leap`, `dash`, `leap_back`, `dash_back`, `blink_out`, `blink_in` | Quaternius UAL 2 `NinjaJump_Start`, `NinjaJump_Idle_Loop` and `NinjaJump_Land` | CC0 |
| `dash` and `dash_back`, arms only | our bow-ready carry (`run_jog_100style_bowready`), keyed over the 100STYLE Neutral run | CC BY 4.0, The 100STYLE Dataset - Ian Mason |

The four clips draw on that shared pool of captures. Timing, travel, arm swings, foot plants and landings are keyed on top, and the chest turn of `dash` is cut to 60% and smoothed, so they are changed from the originals.

## hero_axe.glb

Built by `tools/animation/key_axe.py` from the approved holds in `tools/animation/holds/axe_holds.glb` (arm tracks only; same sources and licences as the first row below).

| Clip | Source | Licence |
| --- | --- | --- |
| `axe_idle`, `axe_walk`, `axe_run` (arms and fingers) | our own two-handed hold, keyed over Quaternius UAL 1 `Idle_Loop` and the 100STYLE Heavyset walk and run | CC0; CC BY 4.0, The 100STYLE Dataset - Ian Mason |
| `axe_cut` | keyed by the Animation department, no capture; starts and ends in `idle_sway` and the hold | made for this project |

## shieldmaiden_locomotion.glb, shieldmaiden_dodges.glb and shieldmaiden_hits.glb

Built by `tools/animation/build_shieldmaiden.sh` for the shieldmaiden's skeleton. Every clip comes from the same source frames as the soldier's clip of that name above, with the same licence and credit, and has the same changes, fitted to her size (`tools/animation/shieldmaiden.json`).

`tools/animation/sources/dash_arms.glb` is a build input: the arm keys of our bow-ready carry (`run_jog_100style_bowready`), keyed over the 100STYLE Neutral run (`Neutral_FR.bvh`). CC BY 4.0, The 100STYLE Dataset - Ian Mason, changed from the original.
