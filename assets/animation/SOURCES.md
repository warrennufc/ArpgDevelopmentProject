# Animation sources

Every captured clip in `assets/animation/` is listed here before it lands. Allowed libraries and rules are in [docs/departments/animation.md](../../docs/departments/animation.md).

| Clip | Library | URL | Licence | Credit |
| --- | --- | --- | --- | --- |
| Neutral forward run (`Neutral_FR.bvh`, frames 502 to 550) and standing idle (`Neutral_ID.bvh`, calibration only) | 100STYLE | https://www.ianxmason.com/100style/ (Zenodo record 8127870) | CC BY 4.0 | The 100STYLE Dataset - Ian Mason |
| Heavyset forward run (`Heavyset_FR.bvh`, cycle from frame 807) and forward walk (`Heavyset_FW.bvh`, cycle from frame 831) | 100STYLE | https://www.ianxmason.com/100style/ (Zenodo record 8127870) | CC BY 4.0 | The 100STYLE Dataset - Ian Mason |
| Universal Animation Library: Idle, Walk, Jog, Sprint, Roll, Sword idle/attack, Spell enter/idle/shoot/exit, Punch jab/cross, Hit chest/head, Death01 | Quaternius UAL 1 (Standard) | https://opengameart.org/content/universal-animation-library | CC0 | Quaternius (optional) |
| Universal Animation Library 2: Sword Regular A/B/C and combo, Sword block and dash, Shield idle/bash/dash, Ninja jump, Slide, Overhand throw, Melee hook, Hit knockback, Zombie walk/idle/scratch | Quaternius UAL 2 (Standard) | https://opengameart.org/content/universal-animation-library-2 | CC0 | Quaternius (optional) |

## hero_locomotion.glb

Built by `tools/animation/build_locomotion.sh` from `tools/animation/locomotion_jobs.json`. Frames are source frames at 60 fps.

| Clip | Source | Changes besides retargeting and foot planting |
| --- | --- | --- |
| `walk` | 100STYLE `Neutral_FW.bvh`, 579 to 660 | none |
| `run` | 100STYLE `Neutral_FR.bvh`, 499 to 547 | cycle 9% faster, stride lengthened from 1.96 to 2.7 m/s, forearms turned out 25 degrees |
| `run_fast` | Quaternius UAL 1 `Sprint_Loop` | set to 6 m/s, trunk 12 degrees more upright, bob 20% smaller, left and right steps averaged, foot roll keyed |
| `walk_back` | 100STYLE `Neutral_BW.bvh`, 6117 to 6187 | none |
| `run_back` | 100STYLE `Neutral_BR.bvh`, 2472 to 2510 | stride lengthened from 1.18 to 3.5 m/s, forearms turned out 38 degrees |
| `run_back_left`, `run_back_right` | made from `run_back` | legs turned 45 degrees, pelvis 30, spine twisted back |
| `strafe_left`, `strafe_right` | made from `run_fast` | legs turned 90 degrees, pelvis 60, spine twisted back |
| `strafe_walk_left` | 100STYLE `Neutral_SR.bvh`, 1518 to 1558 | bob 40% smaller, feet set further apart |
| `strafe_walk_right` | 100STYLE `Neutral_SR.bvh`, 2720 to 2758 | bob 40% smaller, feet set further apart |
| `walk_heavy`, `run_heavy` | 100STYLE `Heavyset_FW.bvh` 831 to 908, `Heavyset_FR.bvh` 807 to 866 | none |
| `idle_sway` | Quaternius UAL 1 `Idle_Loop` with keyed sway | the clip M approved, copied key for key |

Every loop also looks straight ahead on average, has half the captured wrist swing, and has loose half-curled fingers (keyed).
100STYLE is by Ian Mason, CC BY 4.0, and these clips are changed from the original.
