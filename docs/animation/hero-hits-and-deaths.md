# Hero hit reactions and deaths

How the hero answers a hit: a **flinch** for a light one, a **stagger** for a heavy one, a **death** for the last one, each from four sides. Everything is built from captured motion on the castaway body and plays through one component, `HitReactions`. Hit-stop is 0 ms: no clip, tick or frame ever waits.

## What good looks like

| Reference | What we match |
| --- | --- |
| The approved mocap look (M, 2026-12-19), here UAL1 `Hit_Chest` and UAL2 `Idle_Shield_Break` played as captured | The chest goes first, the head and hands trail it, the recovery is slower than the blow |
| Spec 0002 and 0003 (0 ms hit-stop, a flinch never roots the hero, knockback of 0.5-1.0 m) | Displaced on the first frame, flinch peak on frame 4, legs untouched, a stagger that covers 0.55-0.75 m |
| How a shoved person keeps their balance (balance-recovery steps): the foot nearest the fall goes out first, lands ahead of the body, and the knee gives | One long catch-step, then the other foot, then a small one to square up; the pelvis dips as each foot lands |
| UAL1 `Death01` and UAL2 `LayToIdle` | Knees go before the trunk; a dead body lies with its back flat, head down and limbs resting on the ground |

## Clips

In `assets/animation/hero_hits.glb` (skeleton and clips, no body mesh), numbers in `assets/animation/hero_hits.clips.json`. The name says where the hit came **from**. 60 fps.

| Clip | Length | First frame | Head peak | Travel | Steps and markers (frame) |
| --- | --- | --- | --- | --- | --- |
| `flinch_front_a`, `flinch_back_a`, `flinch_left_a`, `flinch_right_a` | 0.40 s | 9-10 cm | 22-23 cm, frame 4 | none | `effort` 1 |
| `flinch_front_b`, `flinch_back_b`, `flinch_left_b`, `flinch_right_b` | 0.37 s | 11 cm | 25-27 cm, frame 4 | none | `effort` 1 |
| `stagger_front` | 0.95 s | 14 cm | 50 cm | 0.70 m backward | `foot:r` 11, `foot:l` 22, `foot:r` 34 |
| `stagger_back` | 0.95 s | 14 cm | 47 cm | 0.75 m forward | `foot:r` 14, `foot:l` 26 |
| `stagger_left` | 0.95 s | 13 cm | 40 cm | 0.55 m to the right | `foot:r` 11, `foot:l` 22, `foot:r` 33 |
| `stagger_right` | 0.95 s | 13 cm | 43 cm | 0.55 m to the left | `foot:l` 11, `foot:r` 22, `foot:l` 33 |
| `death_front` | 1.47 s | 13 cm | | falls backward | `land` 37, `body:fall` 50 |
| `death_back` | 1.30 s | 16 cm | | falls forward, face down | `land` (knees) 17, `body:fall` 40 |
| `death_left` | 1.47 s | 13 cm | | turns toward the hit, falls away to the right | `foot:r` 11, `foot:l` 21, `land` 37, `body:fall` 50 |
| `death_right` | 1.47 s | 14 cm | | turns toward the hit, falls away to the left | `foot:l` 11, `foot:r` 21, `land` 37, `body:fall` 44 |

"First frame" is how far the head, chest or a hand has moved on the first frame drawn after the hit. 1 cm is half a pixel at the game camera.

Measured on every clip, and tested: planted feet slide 0.0 cm in all staggers and deaths; every part of a dead body rests within 0.2 cm of the ground; no joint passes its limit; no joint turns more than 40 degrees in a frame.

### Reading hero_hits.clips.json

It has the same keys as `retarget.py`'s `clips.json` (`frames`, `fps`, `loop`, `native_speed`, always null here), plus:

- `kind`, `from`, `variant`, `source`, `duration`.
- `start_frame`: the frame to show first. Always 1, because frame 0 is the pose from before the hit.
- `additive`: a flinch's keys are `rest * turn`. Add the turn to the pose below; never play a flinch as a normal clip.
- `bones`: the only bones the clip owns. Blender and Godot both add a track for every bone to every clip, so play these and ignore the rest, or a stagger opens the hero's fingers.
- `root_travel`: `distance` in metres, `direction` in the hero's own space (-Z is forward, +X is right), and `by_frame`, the metres covered at each frame. The staggers are in place: whoever moves the hero must use this curve, or the feet slide.
- `planted_frames`: the frame ranges each foot is still on the ground.
- `sound_events`: markers named as in Audio's contract (`docs/audio/combat-sound-events.md`, issue #120).
- `rest_offset`: where a dead body's pelvis ends up, in the hero's space.

## How they are built

One command, about 20 seconds:

```
eval "$(tools/animation/fetch_sources.sh /tmp/mocap)"
python tools/animation/hit_reactions.py --body emberfall_castaway.glb
```

`hit_reactions.py` runs `retarget.py` for the captures, reads the poses out of Blender, hands them to `hit_recipes.py` and exports the result. The recipes and their maths (`hit_motion.py`) are plain Python, so `python -m pytest tools/animation/tests` rebuilds every clip from stored captures and measures it. After changing which captures are read, refresh those with `--save-capture tools/animation/tests/data/hero_hits_capture.json.gz`.

- **Flinch.** The change from the actor's normal stance to the hit is taken bone by bone, its axis is turned about the vertical to face the attacker, and it is stored as an additive layer for the trunk and arms. The captures begin at their peak, so the first four frames ramp into it; the neck, head and hands run 1-2.5 frames behind the chest. Variation a is `Hit_Chest`; b is `Hit_Head` over a smaller `Hit_Chest`.
- **Stagger.** Trunk, pelvis and arms are `Idle_Shield_Break`, re-aimed the same way (a hit from behind takes its flung arms from `Jump_Land`). The capture stands still, so the feet are planned: each step's path, lift and foot roll is the average of about 60 swings per foot from 100STYLE Neutral backward, sideways and forward runs. A planted foot never moves; when the leg can't reach it the heel comes up over the toes, and only then does the pelvis drop.
- **Death, front.** `Death01` with a flinch over its start. The actor waits in a squat before falling; that wait is cut.
- **Death, sides.** The same collapse, while two catch-steps turn the hero 72 degrees toward the hit, so the body falls away from the attacker. The right side is mirrored.
- **Death, back.** `Jump_Land`'s collapse, down onto both knees, then a lying pose from `Swim_Fwd_Loop` (straight body, one arm ahead) and `LayToIdle` (other arm).
- **On the ground.** Real skin points of the body, 26 directions per bone, are kept above the floor on every falling frame, and the last pose is laid down until pelvis, ribs, head and all four limbs touch.

## Using it in the game (for #57)

`scripts/animation/hit_reactions.gd` is a `SkeletonModifier3D`. It changes the pose after the `AnimationPlayer` or `AnimationTree` has set it, so the tree needs no hit states and no extra layer.

1. Add a `HitReactions` node as a child of the hero's `Skeleton3D`, **above** `ClothRig` in the tree, so cloth reacts to the hit too. The body model faces +Z and the hero faces -Z, so the model needs its usual 180 degree turn under the player.
2. On the tick a hit lands: `reactions.react(player.global_transform, attacker.global_position, HitReactions.Weight.HEAVY)`. LIGHT, HEAVY and KILL give a flinch, a stagger and a death. The moved pose is in the next frame drawn. It returns the clip name, or `&""` when a stagger or death already has the body.
3. Every physics tick: `player.move_and_collide(reactions.take_travel())`. This is the stagger's whole knockback; don't add another one on top.
4. While `is_full_body()` is true, don't also move the hero by its walk or run. A flinch never makes it true, so a flinch never slows, roots or locks the hero.
5. Spec 0003 lets only stuns and freezes take control away. When the player dodges, attacks or moves during a stagger, call `cancel_stagger()`: the body goes back to the tree over 0.15 s.
6. Set `hold_arms` while both hands are on one weapon. The arms then keep the weapon pose and ride the chest.
7. `marker_reached` fires `effort`, `foot:l`, `foot:r`, `land` and `body:fall` for Audio.
8. `revive()` clears a death.

Rules it keeps: a new hit restarts at once from the pose on screen, without snapping back first; a flinch never interrupts a stagger; nothing interrupts a death. Flinches alternate a and b.

## Known gaps

- **The face-down landing is part solved, not captured.** No allowed library has a fall forward. The kneeling legs and the blend from knees to floor (frames 10-40 of `death_back`) are calculated between captured poses.
- **The idle stands about 4 cm in the ground.** The captured `idle` sinks the rear boot that far, so every stagger starts and ends there too. Fix it in the idle clip, then rebuild these.
- **Only four directions.** A hit from a diagonal picks the nearest side, up to 45 degrees off.
- **Two-handed staggers are untested on a real weapon.** `hold_arms` keeps both hands with the chest, but no clip here was checked with an axe or bow in hand.
- **Flat ground only.** On a slope or stairs the feet and the lying body need runtime foot IK.
- **Which hits are heavy is not decided here.** Gameplay and Design pick the weight for each mob attack.
- **Art bug found on the way:** in `emberfall_castaway.glb` the mesh `Head_HairTie` sits at the world origin and is skinned to both feet, so it shows as a dark stick between the ankles. It is hidden in the review clips. Art needs to fix it.
