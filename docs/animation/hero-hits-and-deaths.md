# Hero hit reactions and deaths

How the hero answers a hit: a **flinch** for a light one, a **stagger** for a heavy one, a **death** for the last one, each from four sides. Everything is built from captured motion on the castaway body and plays through one component, `HitReactions`. Hit-stop is 0 ms: no clip, tick or frame ever waits.

## What good looks like

| Reference | What we match |
| --- | --- |
| The approved mocap look (M, 2026-12-19), here UAL1 `Hit_Chest` and UAL2 `Idle_Shield_Break` played as captured | The chest goes first, the head and hands trail it, the recovery is slower than the blow |
| Spec 0002 and 0003 (0 ms hit-stop, a flinch never roots the hero, knockback of 0.5-1.0 m) | Displaced on the first frame, flinch peak on frame 4, legs untouched, a stagger that covers 0.55-0.75 m |
| How a shoved person keeps their balance (balance-recovery steps): the foot nearest the fall goes out first, lands ahead of the body, and the knee gives | One long catch-step, then the other foot, then a small one to square up; the pelvis dips as each foot lands |
| UAL1 `Death01` and UAL2 `LayToIdle` | Knees go before the trunk; a dead body lies with its back flat, head down and limbs resting on the ground |
| A dropped weight (9.8 m/s²) | The hips of a dying hero gather speed all the way: 2.9-3.5 m/s when they hit the ground, no squat, no pause on all fours |

## Clips

In `assets/animation/hero_hits.glb` (skeleton and clips, no body mesh), numbers in `assets/animation/hero_hits.clips.json`. The name says where the hit came **from**. 60 fps.

| Clip | Length | First frame | Head peak | Travel | Steps and markers (frame) |
| --- | --- | --- | --- | --- | --- |
| `flinch_front_a`, `flinch_back_a`, `flinch_left_a`, `flinch_right_a` | 0.40 s | 9-10 cm | 22-23 cm, head tips 38 degrees, frame 4 | none | `effort` 1 |
| `flinch_front_b`, `flinch_back_b`, `flinch_left_b`, `flinch_right_b` | 0.37 s | 9-10 cm | 22-24 cm, head tips 51 degrees, frame 4 | none | `effort` 1 |
| `stagger_front` | 0.95 s | 14 cm | 49 cm | 0.70 m backward | `foot:r` 11, `foot:l` 22, `foot:r` 34 |
| `stagger_back` | 0.95 s | 14 cm | 47 cm | 0.75 m forward | `foot:r` 14, `foot:l` 26 |
| `stagger_left` | 0.95 s | 13 cm | 40 cm | 0.55 m to the right | `foot:r` 11, `foot:l` 22, `foot:r` 33 |
| `stagger_right` | 0.95 s | 13 cm | 43 cm | 0.55 m to the left | `foot:l` 11, `foot:r` 22, `foot:l` 33 |
| `death_front` | 1.20 s | 16 cm | | twists, falls backward | `land` (seat) 30, `body:fall` 37 |
| `death_back` | 1.10 s | 16 cm | | falls forward over the knees, face down | `land` (knees) 21, `body:fall` 31 |
| `death_left` | 1.23 s | 15 cm | | turns toward the hit, falls away to the right | `foot:r` 11, `land` 31, `body:fall` 38 |
| `death_right` | 1.23 s | 15 cm | | turns toward the hit, falls away to the left | `foot:l` 11, `land` 31, `body:fall` 38 |

"First frame" is how far the head, chest or a hand has moved on the first frame drawn after the hit. 1 cm is half a pixel at the game camera.

Measured on every clip, and tested: planted feet slide 0.0 cm in all staggers and deaths; every part of a dead body rests within 0.2 cm of the ground; no joint passes its limit; no joint turns more than 40 degrees in a frame. In the deaths, once the fall has begun, the hips gather speed until something lands (never losing a tenth of it), the head never rises by more than half a centimetre, and after the landing no ankle is higher than 11 cm (8 cm is a foot lying on the ground).

**The legs bend like legs**, for both heroes and on every frame, in the files the game loads (`leg_problems` in `check_locomotion.py`):

| Limit | Stagger | Death | Written in |
| --- | --- | --- | --- |
| A foot folds toward its shin, from the rest pose | 39 degrees, as in a gait | 44 degrees: he no longer stands on it | `ankle_up_deg`, `ankle_up_falling_deg` in `joint_limits.json` |
| Hip to ankle, share of the leg's length (1 is a locked knee) | 0.995 | 0.995 | `MAX_KNEE` in `check_locomotion.py` |
| The knee stays in front of the line from hip to ankle | always | always | `leg_problems` |

Where a catch-step sinks too deep for the ankle, he lands on the ball of the foot and the heel comes down as the knee gives back (#388). The front stagger folds the soldier's right foot 37 degrees (was 46) and the shieldmaiden's 38 (was 50).

**He stands on his boots (#417).** Every stagger and death starts from the captured idle with both soles laid flat (`level_feet` in `hit_motion.py`), and the recipes put the ground under the boots' soles, 2 cm below the barefoot rest pose (`Kit.sole`, measured on the body). The clips are written without those 2 cm; the game adds them by lifting the body (`boot_sole`, see [README.md](README.md)). Measured on the skin of both heroes, no boot goes more than 0.5 cm into the ground on any frame (4.6 cm before).

**The boots stay out of the floor when he was moving (#449).** The clips stand on the floor, and so does the run, but halfway between the two each joint is halfway, and that put one boot up to 16 cm into the ground for five ticks. `StaggerFeet` (`scripts/animation/stagger_feet.gd`) bends that leg, after the blend, until the sole lies on the floor; hips, trunk, arms and the angle of the foot keep what the blend gave them. It works from the first frame on with nothing eased in, so the hit still shows at once, and it also watches a cancelled stagger on its way out. A foot with more than 25 cm to go steps into the stance, up to 2 cm higher, instead of being dragged there (`step_from`, `step_lift`, `step_lift_most` on `HitReactions`). Deaths and flinches are left as they were. `test_stagger_out_of_a_run.gd` measures the drawn skin of both heroes in 60 hits each, out of a run, a stop, a turn and another stagger, at 60 and 144 frames a second:

| Worst of 60 hits, either hero | Before | After | Limit |
| --- | --- | --- | --- |
| Boot under the floor | 16.2 cm | 0.1 cm | 1 cm |
| Foot dragged with its boot down, as the run melts away | 1.18 m | 0.38 m, and 0.28 m since #493 | 0.3 m |
| Knee on the first frame (the blow) | 37 degrees | 37 degrees | 37 degrees |
| Knee after that | 1,400 degrees a second | 2,310 | 2,400 |

The last row is the price: a knee that has to lift a boot out of the ground bends faster than one that lets it sink, though at 60 frames a second no faster than on the first frame.

**He keeps his heading while he staggers (#493).** The push and the catch-steps belong to the way he faced at the blow. He used to go on turning to the cursor, and that swung the planted feet over the floor. Now `holds_facing()` is true from the blow until the clip has run out, and the player leaves his heading alone as long as it is. The cursor is read all the time: the tick he walks, swings or dodges ends the stagger, and he turns on that same tick. A second heavy blow starts a new stagger on the same heading; a flinch holds nothing.

- **To the very end, not to the start of the release.** The last 0.15 s hand the body back, but half of it is still the clip, which turns with him as one stiff piece. Given back at the start of the release, the hips whipped round at up to 2,690 degrees a second and a planted sole slid up to 1.32 m in the release. Given back at the end, he turns as on any other day, with real steps.
- **A cancelled stagger fades out facing the old way.** A swing turns him by up to half a turn in one tick. The old pose used to go round with him; now it keeps its heading over the ground as it melts, and only the animation below turns.
- **A dodge looks at the cursor first** (`look_up_from_stagger` on `HeroModel`), or he would take the cursor to be behind him and leap at it backward.

Measured on the drawn soles of both heroes in the real player at 60 ticks a second, 36 blows with the cursor jumping up to 180 degrees away, a whole stagger each:

| Worst of 36, soldier / shieldmaiden | Before | After | An unhurt hero, same turn |
| --- | --- | --- | --- |
| Slide of a foot while the clip has it planted | 1.19 / 1.12 m | 0.06 / 0.05 m | |
| Slide of soles on the floor in the 0.15 s release | 0.50 / 0.45 m | 0.18 / 0.26 m | |
| Hips, degrees a second as he gets his body back | 915 / 843 | 248 / 249 | 245 / 246 |

**Import settings matter**, see [the clip libraries' import settings](README.md#import-settings-of-a-clip-library). With Godot's own a planted foot slid by up to 7 mm for the soldier and 25 mm for the shieldmaiden in the staggers, although it stands still in the file. `test_hit_clip_import.gd` holds both to 0.5 mm.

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
python tools/animation/hit_reactions.py --body docs/art/blender/export/emberfall_soldier_merged.glb
```

`hit_reactions.py` runs `retarget.py` for the captures, reads the poses out of Blender, hands them to `hit_recipes.py` and exports the result. The recipes and their maths (`hit_motion.py`) are plain Python, so `python -m pytest tools/animation/tests` rebuilds every clip from stored captures and measures it. After changing which captures are read, refresh those with `--save-capture tools/animation/tests/data/hero_hits_capture.json.gz`.

- **Hands.** After the body is posed, `clear_thighs` swings an arm about its shoulder wherever the hand would come within 11 cm of a thigh's middle line, and spreads the push over the frames around it so the hand does not jump. In a death it lets go before he lies down.
- **Flinch.** The change from the actor's normal stance to the hit is taken bone by bone, its axis is turned about the vertical to face the attacker, and it is stored as an additive layer for the trunk and arms. The captures begin at their peak, so the first four frames ramp into it; the neck, head and hands run 1-2.5 frames behind the chest. Variation a is `Hit_Chest`; b is `Hit_Head` over a smaller `Hit_Chest`.
- **Stagger.** Trunk, pelvis and arms are `Idle_Shield_Break`, re-aimed the same way (a hit from behind takes its flung arms from `Jump_Land`). The capture stands still, so the feet are planned: each step's path, lift and foot roll is the average of about 60 swings per foot from 100STYLE Neutral backward, sideways and forward runs. A planted foot never moves; when the leg can't reach it the heel comes up over the toes, and only then does the pelvis drop. The arms are thrown up by the blow with bent elbows, one a few frames before the other, start to drop by frame 10 and then swing on a little each time a foot catches.
- **Deaths, in general.** The actor of `Death01` lowers himself: he squats, waits, sits down and rolls back with his legs in the air. So the clips take his poses, but the path is a falling body's. The hips drop along a free-fall curve (`FALL` in `hit_recipes.py` holds the frame each part lands), the trunk topples over them, the head hangs onto the chest and one shoulder until the floor takes it, and the arms arrive last. The feet stay planted for the first 11-12 frames. After that the legs are limp: both knees tip over to one side as hinges, and the feet trail along the ground.
- **Death, front.** `Death01` poses with a flinch over their start. The blow also twists the hero 18 degrees, so he goes down over one hip.
- **Death, sides.** The same fall, while the blow turns the hero 72 degrees toward the hit and one catch-step fails to stop him, so the body falls away from the attacker. The right side is mirrored.
- **Death, back.** `Jump_Land`'s collapse. The knees hit the ground at frame 20-22 and the trunk goes on over them at about 2 m/s without a stop, into a lying pose from `Swim_Fwd_Loop` (straight body, one arm ahead) and `LayToIdle` (other arm). Shins and feet stay on the ground.
- **On the ground.** Real skin points of the body, 26 directions per bone, are kept above the floor on every falling frame, and the last pose is laid down until pelvis, ribs, head and all four limbs touch.

## Using it in the game (for #57)

`scripts/animation/hit_reactions.gd` is a `SkeletonModifier3D`. It changes the pose after the `AnimationPlayer` or `AnimationTree` has set it, so the tree needs no hit states and no extra layer.

1. Add a `HitReactions` node as a child of the hero's `Skeleton3D`, **above** `ClothRig` in the tree, so cloth reacts to the hit too. The body model faces +Z and the hero faces -Z, so the model needs its usual 180 degree turn under the player.
2. On the tick a hit lands: `reactions.react(player.global_transform, attacker.global_position, HitReactions.Weight.HEAVY)`. LIGHT, HEAVY and KILL give a flinch, a stagger and a death. The moved pose is in the next frame drawn. It returns the clip name, or `&""` when a stagger or death already has the body.
3. Every physics tick: `player.move_and_collide(reactions.take_travel(delta))`. This is the stagger's whole knockback; don't add another one on top. The travel follows the ticks alone, never the drawn frames, so a fight plays the same on every machine (#333); the drawn body makes up the difference, up to 12 cm ahead of him or behind, and planted feet slide no more than 0.5 cm at 30, 60 and 144 fps. If a wall stops the hero, the feet do slide.
4. While `is_full_body()` is true, don't also move the hero by its walk or run. A flinch never makes it true, so a flinch never slows, roots or locks the hero.
5. Spec 0003 lets only stuns and freezes take control away. When the player dodges, attacks or moves during a stagger, call `cancel_stagger()`. From that call on `is_full_body()` is false, `take_travel()` is zero and no more markers fire; only the look of the pose melts into the tree's, over 0.15 s. Whoever turns the player asks `holds_facing()` first and leaves his heading alone while it is true.
6. Set `hold_arms` while both hands are on one weapon. The arms then keep the weapon pose and ride the chest.
7. Set `flinch_head_only` from the start of every attack's wind-up to its contact, and clear it after. A light hit then shows on the neck and head alone. Without it, a flinch throws a point 1.9 m ahead of the chest (about where a long axe's head is at contact) up to 0.76 m off the arc that deals the damage; with it, that point doesn't move. It is read every frame: a flinch already playing leaves the body within 0.05 s, so a hit just before the wind-up is covered too. It then stays on the head to its end, so the chest never bends late, after the blow. The next hit after the blow bends the whole body from its first frame, exactly as if that head-only flinch had not come first (tested from all four sides). A heavy hit is not held back: it staggers the whole body.
8. `marker_reached` fires `effort`, `foot:l`, `foot:r`, `land` and `body:fall` for Audio.
9. `revive()` clears a death.
10. Every `reaction_started` is answered once: by `reaction_finished` when the clip ran out, or by `reaction_interrupted` when a new hit, `cancel_stagger()` or `revive()` cut it short. Don't wait for `reaction_finished` alone.

### A hit during the hero's own swing

Measured on the long axe's `twohand_chop` and `twohand_cut` with `hold_arms` on, at the middle of the axe head:

| Hit | Axe head off its path, without `flinch_head_only` | With it |
| --- | --- | --- |
| Chop, hit from the front 6 frames before contact | 0.38 m at worst, 0.20 m at contact | 0.00 m |
| Cut, hit from behind 6 frames before contact | 0.28 m at worst, 0.21 m at contact | 0.00 m |

The top of the head then moves 10-16 cm instead of 32-37 cm, 2-5 cm of it on the first frame.

### Which hits show what (PROPOSED by Design)

From Design's spec check on PR 158. The component doesn't enforce these; whoever hooks it up does, and [spec 0008](../design/specs/0008-hit-feedback-and-deaths.md) has since taken them over: where the two differ, the spec wins.

- **Heavy** hits are the ones that ignore Dodge in the fundamentals (PR 149): bruiser slams and boss heavies. Everything else is light. Damage over time and dodged hits play nothing.
- **A stagger never takes control** (spec 0003 section 3). Play it only when the hero is idle: no attack, skill or dodge running, and no move or attack key held. Otherwise a heavy hit plays the flinch. Any press during a stagger calls `cancel_stagger()` on that tick.
- **At least 0.8 s between light flinches.** Otherwise three or four chasers keep the hero flinching 57-68% of the time; with the gap it is 29-41%. Hits in between still get their flash and sound.

The rules for mobs are in [creatures/README.md](creatures/README.md).

Rules it keeps: a new hit restarts at once from the pose on screen, without snapping back first; a flinch never interrupts a stagger; nothing interrupts a death. Flinches alternate a and b. Flinches in quick succession never bend a bone, or the whole trunk, further than 1.15 times one flinch from that side: 20 hits, 2 to 12 frames apart, tip the head 50-60 degrees at most (one hit: 38 or 51). When two hits land on one tick, the second starts from what is on screen, never from an older pose.

## Known gaps

- **A hit during a swing is a small movement.** At the game camera the head moves 5 to 8 pixels, so the flash and the sound (#24) have to carry most of it.

- **The falls are calculated, not captured.** No allowed library has a body that drops dead. The poses at the start and the end are captured; the path between them (hips, topple, legs) is computed. There is no bounce or roll after the landing.
- **A death or stagger while running stops the hero dead.** The run's feet step into the clip's stance over 0.12 s (in a death they still blend, and may pass through the floor on the way), and the body does not carry the run's speed into the fall.
- **Fingertips in the ground.** In `death_back` the right hand's fingertips end 2 cm under the floor: the hand is laid down as one piece and its fingers keep their curl.
- **Only four directions.** A hit from a diagonal picks the nearest side, up to 45 degrees off.
- **Two-handed: only the long axe was looked at.** With `hold_arms` both hands stay on the haft through `flinch_front` and `stagger_front`, standing and running. The arms then show nothing of the blow, and the axe head can cover the face. Bow, staff and the other sides were not checked, and a death lets go of the weapon: nothing drops it.
- **The feet drag a little as the body is handed back.** In the last 0.15 s of a stagger the clip's stance blends into the idle's, and a sole on the floor is drawn across by up to 26 cm, 6 to 8 cm as a rule. When he dodges, swings or walks out of a stagger the same happens at his own speed, by up to 1.6 m in a dodge (0.9 m before #493, which gives the legs further to turn).
- **Flat ground only.** The floor is taken at the hero's own height. On a slope or stairs the feet and the lying body need runtime foot IK.
- **Which hits are heavy is only PROPOSED**, see above.
- **Art bug found on the way:** in `emberfall_castaway.glb` the mesh `Head_HairTie` sits at the world origin and is skinned to both feet, so it shows as a dark stick between the ankles. It is hidden in the review clips. Art needs to fix it.
