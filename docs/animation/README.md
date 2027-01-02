# Animation & Motion notes

How Emberfall's characters and mobs get their movement. The department charter is [docs/departments/animation.md](../departments/animation.md).

## Pipeline

1. **Fetch** a clip (BVH, FBX or GLB) from an allowed library and log it in `assets/animation/SOURCES.md`.
2. **Retarget** in headless Blender onto the 56-bone humanoid, using the library's bone map in `bone-maps/`. Root motion goes on `_root`.
3. **Clean up:** trim, loop, mark foot contacts, re-aim weapon grips with the existing hand IK, tune timing for the isometric camera.
4. **Assemble:** the hero's locomotion and dodges are blended in code by `scripts/animation/hero_animator.gd` (see [Hero locomotion library](#hero-locomotion-library)). An `AnimationTree` with a bone filter plays casts, shots, attacks and grips on top, and one-shot attacks interrupt on the next frame.
5. **Runtime polish:** foot IK, head look-at, cloth lag, QA input-to-motion timing test.

## Mobs

Each creature's movement comes from its body plan (see `creatures/`):

| Body plan | Method |
| --- | --- |
| Humanoid | Retarget human clips plus a style (100STYLE zombie, old, crouched and others) and slower playback |
| Real animal | Retarget a licensed animal clip; otherwise procedural |
| Unusual limbs | Procedural IK locomotion; stride and step height from leg length, gait from leg count |

Attacks, hit reactions and deaths are keyed on top of every method, because they carry the telegraphs.

How to add a creature, the rig's rules and the motion sheets: [creatures/README.md](creatures/README.md). First two: Shellback Crab (8 legs) and Each-uisce (4 legs), bodies PLACEHOLDER.

## First tasks

1. Side-by-side clip: our current code-keyed run vs a retargeted captured run on the same body. **First pass done 2026-12-19:** `tools/animation/retarget_bvh.py` retargets the 100STYLE neutral run onto the Warrior (clip in the project files under `vfx/animation/`). Still to do: a weapon carry layer for 2H weapons, then the clip in Godot through an AnimationTree.
2. Hero locomotion set from 100STYLE and Quaternius. **Loops done 2026-12-25**, see [Hero locomotion library](#hero-locomotion-library). Starts, stops and turns are made at run time from the same loops, not from clips.
3. Warrior swing combo from Quaternius, adapted to Emberfall weapons.
4. Motion sheets for the Act 1 creatures, then procedural legs for the Shellback Crab as the first non-human test.

## Clip set (2026-12-19)

M approved the captured look as the standard for every animation, weapon skills included, on the rags base outfit (`emberfall_castaway.glb`, gear appearance parked). One command rebuilds every clip:

```
eval "$(tools/animation/fetch_sources.sh /tmp/mocap)"
python tools/animation/retarget.py --body emberfall_castaway.glb --jobs tools/animation/hero_jobs.json \
    --blend /tmp/hero.blend --glb /tmp/castaway_mocap.glb
```

| Class | Kit | Clips (first pick) |
| --- | --- | --- |
| All | none | idle, walk, jog and run (sprint) (both PLACEHOLDER, #83: their feet slide; the game's hero locomotion uses `hero_locomotion.glb` instead), hit_chest, hit_head, hit_knockback, death |
| Warrior | bearded axe + targe | sword_idle, sword_a/b/c (basic combo), shield_bash, dash_shield or leap_start/leap_land (Leap) |
| Ranger | twin skeans | idle, throw (Blast Shot skean throw), punch_jab and melee_hook (dagger stabs), slide_start/slide_exit (Dash) |
| Mage | wand + focus | spell_enter, spell_idle, spell_cast, spell_exit; Blink = crouch, vanish, appear (to key) |

Next to the `.glb`, `retarget.py` writes `<name>.clips.json`: frames, fps and, for every loop, `native_speed` (metres per second on our body; also stored as the action's `native_speed` extra in the glb). In-place loops lose their forward travel, so a loop plays at `velocity / native_speed` to keep feet planted, and QA's no-slide test checks stride against player speed. For 100STYLE clips the speed is the actor's capture travel scaled by leg length; for Quaternius in-place loops it is read from how fast the planted foot slides back (`tools/animation/motion_metrics.py`).

Reading `clips.json`:

- `frames` counts keys, and the last key of a loop repeats the first. A loop lasts `(frames - 1) / fps` seconds; using `frames / fps` makes the cycle one frame too long, so it drifts and shows a seam at the loop point.
- `placeholder` (only on clips that must not ship as they are) names the tracking issue. Never wire a clip with this key into the game as finished.
- `native_speed` is `null` for a loop whose feet never touch the ground (a sprint with no planted frames). Never divide a velocity by it; don't use the clip for locomotion.
- `planted_foot_frames` and `plant_consistent` (in-place loops only). A foot is planted when the toe is within 3 cm of the ground, measured from the body's rest-pose toe height, so a clip that hovers reads as unplanted. `plant_consistent` is `false` when fewer than 25% of foot-frames are planted, or when the frame-to-frame slide speed is more than 35% away from the whole-stance speed (stride over stance time, `contact_slide_speed`). An idle (slide under 0.05 m/s) is also `false` when a planted foot moves more than 1 cm within 0.1 s (`max_planted_jump`), because one pop in a long idle is diluted in the averages, or when it drifts more than 1 cm over a whole stance (`max_planted_drift`), which catches a slow creep. Both distances are 3D, so a toe that rises inside the contact band counts, and both are stored next to the flag in `clips.json`. They only mean something for idles: on a walk or run the planted foot is supposed to slide back under the body, so ignore them there. Real captured idles on the castaway measure 0.02-0.13 cm jump and 0.13-0.53 cm drift. Gameplay and QA's foot-slide test must refuse clips with `plant_consistent: false` instead of trusting their `native_speed`. The same flag is stored as the action's `plant_consistent` extra in the glb.
- `idle_sway` and other loops keyed on top of a captured base get the same numbers: `key_sway.py --clips <name>.clips.json` measures the baked loop with the shared `motion_metrics.loop_contacts` and adds its entry.
- 100STYLE loops made by `retarget.py` (`run_jog_100style`, and its own `run_heavy` and `walk_heavy`) take `native_speed` from the actor's capture travel, so they have no `plant_consistent` (#73: they hover 3-4 cm). The loops in `hero_locomotion.glb` are planted and do have it.
- Read the numbers from `clips.json` in the game, not from the glb. Godot 4.8's glTF import drops animation extras (checked 20 Dec: `Animation.get_meta_list()` is empty after import) and imports every clip with `loop_mode` off, so set `loop_mode` from the `loop` key too. The glb extras are for Blender and other tools.

The retarget maths (cycle search, loop closing, quaternion continuity, ground speed, plant consistency) lives in `motion_metrics.py` with no Blender dependency, tested by `python -m pytest tools/animation/tests` in CI.

Still missing: two-handed swings (the sparth uses the one-handed swings with a two-hand hold for now, see below).

## Import settings of a clip library

Godot does not play a new `.glb` as it is in the file: it reads it at 30 frames a second and drops keys it thinks nobody will miss. Our clips are made at 60, and a dash moves a foot by up to 39 cm in one frame, so the feet left their paths (#416). Every library in `assets/animation/` therefore needs two settings in its `.glb.import` file:

- `animation/fps=60`
- `"optimizer/enabled": false` for `"PATH:AnimationPlayer"`, under `_subresources` and `"nodes"` (copy it from `hero_dodges.glb.import`; the same setting per clip, under `"animations"`, does nothing).

`tests/unit/test_clip_import.gd` compares every joint in every frame of every library with its file and allows 0.5 mm, so a new library cannot come in with Godot's own settings. The furthest a joint was off before, in the clips and in play at 6 m/s (`HeroAnimator` driving the body):

| | In the clip, soldier | In the clip, shieldmaiden | Toes in play, soldier | Toes in play, shieldmaiden |
| --- | --- | --- | --- | --- |
| `dash` | 78 mm | 112 mm | 77 mm | 102 mm |
| `dash_back` | 9 mm | 115 mm | 3 mm | 142 mm |
| `leap` | 7 mm | 49 mm | 8 mm | 55 mm |
| `run_back_fast_left`, `_right` | 90 mm | 42 mm | 71 mm | 32 mm |
| `run_left45`, `_right45` | 7 mm | 90 mm | 19 mm | 57 mm |

The two-legged Sluagh's chase was 28 mm off.

## Hero locomotion library

`assets/animation/hero_locomotion.glb` and the `.clips.json` beside it hold every loop the hero walks and runs with. One command rebuilds both and then checks them:

```
PYTHON=/path/to/python-with-bpy tools/animation/build_locomotion.sh [body.glb] [out.glb]
```

`tools/animation/locomotion_jobs.json` lists the source, cycle and settings of each loop, `locomotion.py` does the work in Blender, and `plant_feet.py` holds the foot maths. The approved `idle_sway` is copied key for key and never rebuilt; only its shoulders were corrected (#252), its feet put on the ground (#417) and its breathing taken out (#97, see **The breath** below).

| Loops | Speed (m/s) | Direction (degrees) |
| --- | --- | --- |
| `walk`, `run`, `run_fast` | 0.96, 2.7, 6.0 | 0 |
| `run_right45`, `run_left45` | 6.0 | 45, 315 |
| `strafe_walk_right`, `strafe_walk_left` | 1.25 | 90, 270 |
| `run_back_right`, `run_back_left` | 3.5 | 135, 225 |
| `run_back_fast_right`, `run_back_fast_left` | 6.0 | 135, 225 |
| `walk_back`, `run_back`, `run_back_fast` | 0.69, 3.5, 6.0 | 180 |
| `walk_heavy`, `run_heavy` (style `heavy`) | 1.01, 1.66 | 0 |

**The contract.** Code and other tools may rely on this:

- Loops play in place. They hold rotations plus the position of `Hips`, keyed at 60 fps (`idle_sway` keeps its own 24 fps), and the last key repeats the first.
- Phase 0 is the left foot's touch-down in every loop, and the right foot lands near phase 0.5. Loops therefore blend in step at equal phase.
- `direction` is where the legs carry the body, in degrees clockwise seen from above, measured from the pelvis: 0 forward, 90 the hero's right, 180 back.
- The pelvis faces straight ahead on average in every loop, so no loop hides a turn. It swings a few degrees with each stride.
- `contacts` gives the phases at which each foot is on the ground, such as `{"left": [[0.0, 0.225]]}`. An end above 1 wraps into the next cycle.
- `style` marks a loop for a special look. The normal walk and run ignore styled loops.
- `sound_events` lists `{"t": seconds, "event": name}`: `foot:l` and `foot:r` on the first planted frame, and `cloth` when a hand reaches the front of its swing.

**How the runtime uses it.** `clip_library.gd` reads the json. `hero_animator.gd` picks loops by speed and direction, plays them on one shared phase, and adjusts the playback rate and stride so that the ground share fits the capsule's real speed. When the hero moves sideways to the aim, the runtime turns the pelvis part of the way toward the travel, the legs do the rest, and the spine turns the chest back to the aim. It also pins planted feet with leg IK. The capsule always leads: animation never changes how the hero moves.

Who does what in `scripts/animation/` (#328):

| File | Job |
| --- | --- |
| `hero_animator.gd` | Decides what he is doing (standing, moving, a skill), picks and samples the clips, and runs the rest in order |
| `hero_hips.gd` | Place, aim and turn of the hips, and the chest over them |
| `hero_feet.gd` | Both feet: the stance, steps on the spot, the stop, and the feet of a run |
| `hero_foot.gd` | One foot: planted, free or stepping |
| `hero_skill.gd` | What every skill answers: its clip and phase, the goals of the hips, and a plan for each foot |
| `hero_dodge.gd`, `hero_swing.gd` | The skills there are |
| `hero_body.gd` | Joins pose, twist, lean and legs into the finished pose |

A new skill is a new file that extends `HeroSkill`, plus a state and a `play_...()` in the animator that starts and ends it. Hips and feet need no branch for it.

**Changing direction in a run.** The feet and the hips share the turn, as a real runner's do, so a foot never spins under him while he stands on it (`tests/unit/test_hero_turns.gd`):

- A foot in the air turns ahead of the hips, to where it will have to point in the middle of its next stance (`foot_lead_halflife`, at most `most_foot_lead`).
- The hips turn up to `stance_turn_limit` (45 degrees) away from a foot on the floor, wait there, and come the rest of the way once it leaves. When the whole body turns, as in click to move, the chest goes ahead of them meanwhile (`chest_lead`).
- While only the bend of the path slows him down, he keeps the loops and the step rate of a run (`corner_halflife`). Sliding along a wall does not count (`corner_push`).
- A foot that steps on the spot points at most `step_off_hips` (75 degrees) outward and `step_inward` (50 degrees) inward from the hips, as well as `widest_step_turn` from the other foot. Without the limits against the hips a stop in the middle of a turn-round could put a foot down pointing backward under him, and the knee flipped over in one tick. Both feet go the way round that is shorter for the hips; when each chose by the other foot, the hips swung to and fro.
- Between two gaits the faster loop comes in evenly with the speed. Eased in and out, its longer stride came in quicker than the speed did, and the legs had to slow down as he sped up (#393).

**Running backward at full speed.** No open capture does it: the fastest moment in all 100 backward runs of 100STYLE is 2.4 m/s. `run_back_fast` is therefore the captured sprint of `run_fast` played backward in time (`"reverse": true` in the jobs file), which carries the hero backward with a real sprint's leg swing, then planted again: he lands on the ball of the foot, rolls onto the heel and pushes off flat. The trunk is more upright than in the sprint and the chest swings less. With it every direction has a 6 m/s loop, so up to the 9 m/s speed cap no loop plays faster than 1.35 times (`tests/unit/test_locomotion_playback_window.gd`).

**The planted-foot check.** `python tools/animation/check_locomotion.py assets/animation/hero_locomotion.glb` measures the finished file (plain Python, no Blender), and CI runs the same checks through pytest. A loop fails when:

- a planted sole point slides over the ground, sinks into it or hovers above it by more than the limits in `motion_metrics.py`;
- a knee locks (leg over 99.5% of its length) or a joint jerks (turning speed changes by more than 15 degrees per frame from one frame to the next);
- the swinging foot's lowest sole point is under 4 cm (walk) or 8 cm (from 1.6 m/s) in the middle half of the swing, or under 2 cm anywhere from 15% to 85% of it;
- in a run without a `style`, a hand does not get back level with the pelvis, swings less than 30 cm fore and aft, or comes within 8 cm of the body's middle line;
- the chest twists more than 50 degrees against the pelvis, the pelvis is off straight ahead by more than 1 degree on average, or the right foot lands outside phase 0.44 to 0.56;
- a foot folds more than 39 degrees up toward its shin from the rest pose (the same limit as in the dodges);
- a collarbone turns more than 15 degrees from rest in a loop without a `style`, `idle_sway` included.

**Knees, ankles and elbows, in every library.** `python tools/animation/limb_checks.py assets/animation/*.glb` fails a clip with a joint bent past what a body can do, on any frame, and CI runs it through pytest. The limits, their sources and today's misses are in [joint-limits.md](joint-limits.md).

**The two-legged Sluagh (#113).** `assets/animation/sluagh_locomotion.glb` holds `sluagh_walk` (1.1 m/s) and `sluagh_chase` (3.5 m/s, the chaser's `move_speed`), under the same contract and the same check as the hero's loops. `tools/animation/build_sluagh.sh` rebuilds it from `sluagh_jobs.json`.

- They carry `"style": "sluagh"`. A mob asks for them with `library.loops(&"sluagh")`, and no hero ever blends one in.
- Both start on the left foot's landing with the right one near half way, so they blend in step. Start every mob of a pack at a phase of its own, or they march.
- They are made on `assets/characters/sluagh.glb` (PLACEHOLDER for Art, #12), which every chaser wears: `SluaghBody` plays them, see [creatures/sluagh-oarsman.md](creatures/sluagh-oarsman.md). With them come `sluagh_idle` and the side steps `sluagh_step_left` and `sluagh_step_right` (3.5 m/s), and `sluagh_attacks.glb` holds the blow, `sluagh_strike`.
- All of them carry a two-handed oar. `build_sluagh.sh` rebuilds and checks everything. Keys in the jobs file: `stand` plants a standing loop, `oar` adds the carry (`as` names the idle whose arm pose it stays near), `mirror` makes the opposite side step. `sluagh_strike.json` keys the blow; in its `arm_leads` windows the right arm blends joint by joint and the oar follows. After changing the body or the grip's `lean`, run `fit_oar_fist.py` first.
- The old `zombie_walk` is gone from `hero_jobs.json`. Its source drags one leg on a tall pelvis, and `retarget.py` copies the hip height without looking at the feet, so on our body one sole stood 3 to 4 cm and the other 7 to 9 cm above the floor.
- Settings that only these loops use: `calm` (blurs the trunk and hips round the loop, in frames), `sway` (metres over the standing foot), `gaze` (pitch of the face), `width` and `roll` for each foot, `hang` (degrees the toes of a foot drop further after they leave the ground, as on a leg that is dragged: without it the walk's right foot stayed cocked up behind it, folded 44 degrees; even a few degrees also end the small hop that a foot made before it landed), `even` under 1 (keeps some limp), and `beat` under `arms` (keys the arm swing against the legs, for a source that hardly moves its arms: made larger, its small swing turned out to be mostly bounce, and both hands went forward together).

**The breath (#97).** The captured idle breathed 48 times a minute, whatever the hero's breath in the air and in the sound did (14 times at rest). `split_breath.py` took that breathing out of `idle_sway` and made it a clip of its own, `breath`. `BreathLayer` lays it on every pose, by the same `BreathCycle` that the cold breath follows: chest and shoulders are up when the out-breath starts and sink while it leaves.

- `breath` is not a pose. Its tracks hold a change, put before each bone's own rotation. `additive` in the json marks it, and `lags` names the bones it moves. Read the bones from there: Godot's import gives every other bone a track with its rest pose.
- How deep: `breath_rested` and `breath_spent` in `LocomotionSettings`, by exertion. The shoulders travel 2.4 cm at rest, 4.5 cm after a long run and 6.6 cm when he is spent. Walking and running show 60% of it, without the lift of the hips, and it fades out during a dodge.
- The shoulders go before the chest by a time, not by a share of the breath, so in a slow breath that lead is shortened (`lags`).
- A clock that is set, as when a cry empties the lungs, moves the chest quickly but never in one frame (`breath_jump_halflife`).
- For the weapon holds: it moves both arms a little. A two-handed grip has to be put back on the haft after it, by IK.

**The boots (#417).** The body's rest pose, and every clip with it, has the bare foot on the floor, and the boots' soles are 2 cm thick under that. Clips stay that way; whoever shows the body lifts it by `boot_sole` in `LocomotionSettings`, as `HeroModel` does, and everything stands on its soles. The captured idle also held its feet 2 to 3 cm lower than the rest pose, toes first. `level_idle.py` bent the legs of `idle_sway` until the soles lay flat on the floor, as the game already did on the way; hips, trunk, head, arms and the sway itself kept every key. `test_hero_on_the_ground.gd` measures the drawn skin.

- `python tools/animation/level_idle.py hero_locomotion.glb out.glb` does it to a library. The shipped one is done; doing it again changes nothing.
- New boots with thicker soles need their own `boot_sole`.

**The shoulders (#252).** Quaternius' skeletons have collarbones that start in front of the neck and sweep 30 degrees back at rest; ours start beside the neck and point straight out. A retarget that matches bone directions gives our hero those 30 degrees, and he goes about with his shoulders 9 cm too far back and 5 cm too high. So a collarbone takes over only its change from rest, as the spine does, and the arm keeps its direction and hangs from the shoulder where it now is. `locomotion.py` always does this, and `retarget.py` does it with `--own-collarbones`, which `build_dodges.sh` and `hit_reactions.py` pass. 100STYLE's collarbones already point like ours and are left alone.

- `python tools/animation/collarbones.py old.glb new.glb --clips idle_sway` corrects a finished clip key by key. The shipped `idle_sway` was corrected this way, once; the tool refuses a clip that has been done.
- The weapon clips from `hero_jobs.json` still have the old shoulders, because their grips were tuned on them. They need the flag, and a new look at the hands, when they are next built.

**The Leap's height (#218).** A real jump that lasts 0.435 s lifts the hips 0.2 m, which is 10 pixels at the game camera. So the Leap's recipe in `dodge_jobs.json` sets `"gravity": 20.0` (m/s2, about twice the real pull): he rises 0.44 m and comes down harder in the same time, over the same 5 m. To change the height, change that number and rebuild with `build_dodges.sh`. `test_dodge_math.py` holds the hips, feet and head to spec 0006.

**Turning into and out of a dodge (#275).** A dodge aside or back used to whip the hips round at up to 1735 degrees a second. Now they ease into the turn and stay under a limit in `LocomotionSettings`: `dodge_turn_speed` for Leap and Blink (570 degrees a second, about a real jump with half a turn in it), `dash_turn_speed` for Dash (800), and `dodge_exit_turn_speed` (400) for `dodge_exit_seconds` after any dodge. The chest turns at most one and a half times as fast (`dodge_chest_share`) and leads the hips by up to `chest_lead`, so he looks where he goes at once, and the hips wait for a foot that is still on the ground. The path, the timing and the tick control returns on are the same as before. While he is still more than 45 degrees from the way of a Dash or Leap, no foot comes down before the landing: the stride in the middle of a Dash would push off sideways.

**Dodging backward (#275).** With the mouse aiming, a Leap or Dash more than `backward_enter` (105 degrees) off the aim plays `leap_back` or `dash_back`: he pushes himself away and keeps his face to the enemy, the same rule as for running backward. Before, he spun half round into the dodge and half round out of it. In click to move he dodges toward the cursor, so nothing changes there, and Blink still turns while nobody can see him. The path, the events and the tick control returns on are those of the forward clips, so no combat rule has to know which one played. A recipe with `"backward": true` in `dodge_jobs.json` moves him the way his back is; the feet still count toward his front.

**Dodge timing for Gameplay (#57).** Where the hero is, when it can be hit, when Leap lands its hit and when control comes back are rules, so they run on physics ticks. Keep a tick count of your own from the press, and read the `HeroDodge` that `play_dodge()` returns with it:

- Move the capsule by `travel(now) - travel(before)` each tick. `now` is ticks since the press times the tick length, never `dodge.seconds`: once `advance` runs from `_process`, that clock follows drawn frames.
- `events()` gives each named moment in seconds from the press. `invulnerable_start` and `invulnerable_end` are 0 to 0.25 for Dash and 0 to 0.167 for Blink (its end is the `appear` moment). Leap has none.
- A moment falls on tick `ceil(seconds x tick rate - 0.001)`, counting the tick that reads the press as tick 1. A plain `>=` on the seconds makes Blink one tick late, because its times are sixths of a second. At 60 / 120 Hz Blink vanishes on tick 9 / 18, appears on 10 / 20 and can move again on 16 / 32; the full list is on issue #17. `HeroDodge` allows 0.0001 s for the same reason, so the drawn hero keeps the same ticks.
- From `cancel_from()` on, a held move key ends the dodge. The hero then builds up its run from zero speed (spec 0001).
- On the tick Blink moves the capsule, call `reset_physics_interpolation()` on it, after setting the new position (PROPOSED by Design). With physics interpolation on (#107), Godot otherwise draws the hero, and a camera that follows him, sliding across the whole jump for one tick. Calling it before the move changes nothing: measured in Godot 4.8 with a 6 m jump at 60 Hz, the body was still drawn at 1.5, 3 and 4.5 m.
- Use the `dodge_event` signal and `can_cancel()` for looks and sound only.
- Start Blink's sound and effects from `dodge_event`, never by watching `is_hidden()` (PROPOSED by Design). He is hidden for only 1/60 s, so many Blinks never draw a hidden frame, while the signal comes once every time.

## The axe in his hands

`tools/animation/key_axe.py` builds `assets/animation/hero_axe.glb`:

- `axe_idle`, `axe_walk`, `axe_run`: the arms of the holds M approved (2026-12-21), shifted to the step of our own loops. `HeroModel._hold_axe()` lays them over every loop and dodge. A clip that holds a change to a pose, such as `breath`, must be left out: the hold in it threw the axe across his back.
- `axe_cut`: the basic attack (#57), a DRAFT. Three short tables at the top of the file say where the trunk, the axe and the feet go; a solver finds the arms. Change a table, run it (15 s), import, look. It prints the numbers of spec 0004 5a: now 2.26 m of reach at contact, 0.8 degrees off the aim, 99% of its top speed, wrists bent 40 degrees at most (from rest, as `joint_metrics.py` counts it). Its timing (strike at once, then hold) is explained in [heavy-blow-timing.md](heavy-blow-timing.md).

```
python tools/animation/key_axe.py   # needs numpy and scipy; reads the holds M approved from tools/animation/holds/axe_holds.glb
```

The clips json names the bones each arms clip moves. Godot's import gives every other bone a track with its rest pose, and laid on too those froze his legs in every run and dodge.

`HeldAxe` runs on the skeleton after the hit reactions. The right hand carries the axe and slides along the haft as `grip_right` in the clips json says; the left arm is then bent so its fist is on the haft. Outside a swing the right arm gives back what the chest leans, but only as far as the left elbow stays bent, so the axe stays about 51 degrees up in the run (56 in the stand) and its butt never swings between his legs, and a knee that comes up high pushes it ahead; low in a crouch he lays it flatter to keep the butt off the ground. When the haft moves out of reach, or faster than an elbow can follow, the left fist slides along it. `test_hero_axe.gd` measures both palms while he stands, runs, dodges, is hit and swings: 2 cm at most. It also holds the left elbow to at least 25 degrees of bend and at most 6 degrees of change a tick (120 Hz), and the haft clear of both legs, in the swing too.

## The shieldmaiden's clips (#249)

She has her own skeleton: the same bones, but legs 0.901 as long, another slope of the trunk, and toes rolled 81 degrees about their own length. His keys on her fold the toes of her boots up and hang her 6 to 10 cm over the floor. So she has libraries of her own, `shieldmaiden_locomotion`, `shieldmaiden_dodges` and `shieldmaiden_hits`, from the same captures and recipes. Names, frame counts, events, cancel moments and travel are his, so the choice of hero changes no rule.

```
PYTHON=/path/to/python-with-bpy tools/animation/build_shieldmaiden.sh [body.glb] [out dir]
```

- Run it again (about two minutes) after a change to `locomotion_jobs.json`, `dodge_jobs.json`, `hit_recipes.py`, his `idle_sway` or her body. A new clip of his needs one of hers.
- Crouches, swings and falls go with the length of the legs (`size` in `dodge_math.py`, exactly 1 for him, so his files do not change). Distances over the ground do not.
- `tools/animation/shieldmaiden.json` holds what she needs beyond that. Whatever it names replaces his value. Her Dash covers the same 5 m on shorter legs, so its strides were searched anew within the same limits for knees and feet.
- `idle_sway` and `breath` cannot be captured again: M approved the one key by key, and the other was taken out of it. `fit_clip.py` gives her the same pose seen from outside, with her feet solved onto the floor.
- Load `data/animation/shieldmaiden_locomotion.tres` with her clips. It keeps her knees a little further from straight (`max_reach` 0.97 instead of 0.992): with his value a knee snapped by up to 107 rad/s going into a dodge, now by 82 at most. His limit is 80, and at the same speed over the ground a leg this much shorter turns 11% faster.
- Her walks have a lower `native_speed` (0.86 m/s for his 0.96), and the animator plays them that much faster.
- PLACEHOLDER (#249): nobody can choose her in the game yet, and there are no weapon clips for her.

## Keyed clips on the captured base

Where no open library has the move, it is keyed in code on top of a captured loop, so breathing and weight shift keep running underneath.

- **Bow shot** (`tools/animation/key_bow.py`, base `idle`): the trunk turns side-on and the head turns back to the target. An analytic two-bone IK places the bow arm straight out at shoulder height, and the draw hand goes from the string to the jaw with the elbow behind. The bow hand closes on a vertical stave, and the draw fingers hook, then open on release. Clips: `bow_draw` (0.55 s), `bow_hold` (loop), `bow_release`, and `bow_shot` (all of them in one).
- **Blink, first version** (`tools/animation/key_blink.py`, base `spell_idle`; the game now uses `blink_out` and `blink_in` from `hero_dodges.glb`, made by `tools/animation/build_dodges.sh`): `blink_out` is 0.17 s: a dip and gather with the feet held planted by leg IK, then a small pop. Hide the mesh at its end. `blink_in` is 0.4 s: the hero appears low with the arms flung out, then rises past standing back into the idle. Gameplay moves the hero between the two clips, and VFX covers the gap.

- **Standing sway** (`tools/animation/key_sway.py`, base `idle`, M's ask on 20 Dec): `idle_sway` is a 10 s loop (four idle cycles) where the whole body above the ankles tips gently forward and back, like a person balancing while they stand. The hips travel up to 3.5 cm each way and the head about 7 cm (`--sway`; less is under 2 px at the real game zoom: at 1080p, 60 px per metre across the screen and 49 for upright lengths), on a roughly 5 s rhythm where each of the four leans in a loop has its own size and timing (`motion_metrics.idle_sway`). Both feet are solved back onto the captured idle (0.0 mm drift) with the knees kept on their captured bend, the knees give a little as the weight comes forward, the chest adds its own lean 0.45 s after the pelvis so the hips lead, the hanging arms trail, and the head gives back most of the lean so the eyes stay level. It is the hero's standing idle in place of `idle`, and `hero_locomotion.glb` holds an exact copy of its keys.

```
python tools/animation/key_bow.py --blend /tmp/hero_grips.blend --out /tmp/hero_bow.blend
python tools/animation/key_blink.py --blend /tmp/hero_bow.blend --out /tmp/hero_keyed.blend
python tools/animation/key_sway.py --blend /tmp/hero_keyed.blend --out /tmp/hero_keyed.blend --clips /tmp/castaway_mocap.clips.json
```

**Hit reactions and deaths:** flinches, staggers and deaths from four sides, and the component that plays them, are in [hero-hits-and-deaths.md](hero-hits-and-deaths.md).

## Hand grips

`tools/animation/grip.py` closes each hand round the weapon it holds. It finds the handle near the knuckles, lays it along the knuckle line in the palm, then curls each finger (one curl value shared by the three joints, then each later joint closes on its own) until it touches the handle without going through. The thumb tries each way of crossing the palm and keeps the one that ends on the handle. A round weapon (the focus) is cupped as a ball, and a targe on the forearm gets a loose fist round its strap.

```
python tools/animation/grip.py --blend /tmp/hero.blend --weapons emberfall_weapons.glb \
    --fit MainHand_BeardedAxe,OffHand_Targe,MainHand_Skean,OffHand_Skean,MainHand_Wand,OffHand_Focus \
    --out /tmp/hero_grips.blend
```

Each weapon gets a `grip_<weapon>` action holding only that hand's finger bones. In Godot, layer it over every clip with a finger-bone filter, so a sword swing and a run both keep the grip. Weapons are moved to their fitted place in the hand; re-export the kit from that file.

## Hand bones for holding weapons

`tools/animation/hand_bones.py -- IN.glb OUT.glb` adds four bones (98 in all on the
castaway) and is the last step, after Art's `half_joints.py`:

- `LeftHandSocket` / `RightHandSocket`: a socket at the palm centre, no skin weights, Y along
  the knuckle line. A weapon attached here can be re-seated per pose by keying the socket
  alone. `--reparent` moves weapon objects from the Hand bone onto it.
- `LeftPalm` / `RightPalm`: the little-finger side of the palm. The little finger hangs
  from it and it is keyed from that finger's curl (up to 16 degrees), so the palm cups
  round a haft when the fist closes and stays flat when the hand is open.

The standard bones and their keys are untouched, so `hold_checks.py` gives the same table
before and after. Skin influences stay at four per vertex. The maths is in
`hand_bone_math.py` with tests in `tools/animation/tests`.

## Two-handed hold

`tools/animation/two_hand.py` puts the off hand on a long weapon's shaft (the sparth) after `grip.py` has seated it in the main hand. It finds the shaft and the head, places the off hand 30 cm down the shaft with the same thumb direction, pins it there with a two-bone IK while each clip plays, and bakes the arm into `<clip>_2h`. Both hands' fingers are saved as `grip_<weapon>_2h`.

```
python tools/animation/two_hand.py --blend /tmp/warrior_grips.blend --weapon MainHand_Sparth \
    --clips run_heavy,walk_heavy,sword_idle,sword_a_heavy,sword_b_heavy --out /tmp/warrior_2h.blend
```

`--slide 0.45` first moves the sparth through the main hand toward its head, so both hands hold the lower half of the shaft.

## Weapon-ready carry over locomotion

`tools/animation/carry.py` replaces only the arms over a captured idle, walk or run, so the legs, hips and trunk keep the captured motion. Since M's redirection (2026-12-20: holds first, swings later, one skill at a time) every mode builds its hold from numbers:

- **The rules**: the hold rules doc (section 5), written by the skill animations thread. Its ranges live in `hold_spec.json`; `hold_checks.py GLB` scores an exported glb against them (plain Python, no Blender).
- **What we build**: `hold_spec.py`, the hand positions and weapon angles the rig can actually reach inside those ranges, per weapon and per gait. Each number that leaves a range says why in a comment.
- **No clipping**: `clearance.py` fits a proxy of the body (trunk slices, head, limb capsules). The planners price any arm or weapon inside it, and `Push` walks a hold out until it clears by 3 cm. `clip_clearance.py -- BLEND --weapons A,B [--shield X] --clips ...` reports what is left, in cm.
- **Human wrists**: `HandPlan` picks the hand's roll about the haft and the elbow's swing per frame so the wrist stays in its band; `clip_checks.py` reports them.

Modes (each writes `<clip>_<suffix>` for every clip in `--clips`):

- `--mode polearm`: `_carry`, both hands on the sparth, haft rising to the right. Rides the chest fully, so the arms do not pump. Writes `grip_<weapon>_2h`.
- `--mode axeshield`: `_shieldready`, the axe in a closed fist beside the hip pointing forward and a little down (M's pick 2026-12-26: point it forward, fist closed; the hanging carry is dropped), the targe in front of the belly. The guard hangs in an upright frame measured from the pelvis (from the shoulder in the run). `--guard` clips get the shield arm only (`_targe`).
- `--mode bow`: `_bowready`, the bow upright in the left hand on a near-level forearm, the string arm free. The bow is a PLACEHOLDER mesh.
- `--mode daggers`: `_daggerready`, two knives loose in front of the belly; in the run the arms keep their captured pump.
- `--mode wand`: `_wandready`, wand low by the right hip, focus cupped before the stomach (in the run the orb rides the damped captured arm). Also the mirrored casts `<clip>_wand`.
- `--mode staff`: `_staff`, a walking staff upright in the right hand. PLACEHOLDER mesh (issue #78).
- `--mode append --source BLEND --weapon NAME`: brings a weapon from another clips blend onto this rig.

### How a handle sits in the hand

M's rule (2026-12-21): the handle sits within the palm, the fingers wrap round it, the thumb lies over the fingers. Measured on the castaway hand, that needs four things, all in `grip.py`:

- **Depth**: the palm skin is 2.6 cm from the knuckle line, so the handle's axis sits `r + PALM` (2.4 cm) off it. Closer and the handle is inside the flesh and blocks the finger bases.
- **Place**: `seat_back(r)`, 2.2 cm behind the knuckle line toward the wrist, in the hollow of the palm. At 1.2 cm the handle rests on the base of the index finger, which then cannot close. A thin wand (under 1.25 cm radius) stays at 1.2 cm.
- **Angle**: at most `WRAP_MAX_DIAG` (25 degrees) oblique across the palm. Steeper and the handle runs along the index finger; no fist closes on that.
- **The real handle**: `haft_line` finds the haft from the mesh's own rings (the mesh's main axis is pulled 2-3 cm off by an axe head), and `handle_span` finds a knife's handle between guard and pommel so the fist is centred on it.

`close_hand` curls each finger until its skin (not its bone line, which runs along the back of the finger) presses 2 mm into the handle, with joint limits `JOINT_MAX`, then brings the thumb over the index finger's middle segment, or onto its fingertip when it cannot reach.

`regrip.py -- --blend HOLDS.blend --out OUT.blend` is the last Blender step before export. For every hold clip it closes each weapon hand again on the seat the carry mode remembered (`grip.remember_seat`), or on the handle read from the mesh beside the palm (the off hand of a two-handed hold), and keys that fist through the clip. It prints the handle radius, palm gap and knuckle curl per hand.

`open_elbows.py -- --blend HOLDS.blend --out OUT.blend` runs before `regrip.py`. M (2026-12-21): elbows sat too close to the body. It turns each elbow outward round its own shoulder-to-wrist line, so the hand and weapon stay put, until the clip's mean abduction reaches the target in `hold_spec.OPEN` (at most `OPEN_MAX` degrees of turn). The targe arm is left alone: the shield is strapped to the forearm and would swing into the belly. The two-handed hold opens its elbows in the pose itself (`elbow_out` in `hold_spec.py`).

The two-handed hold is M's approved one (card, 2026-12-21): haft across the chest rising to the hero's right at 45 degrees, and, after M's note the same day about proportion, gripped 80 cm up the 1.71 m haft so the head sits by the top of the hero's head and the butt at knee height: `--mode polearm --butt 0.80 --spacing 0.44`. Since 2026-12-25 it carries the hand positions of the game kits M saw when he said the arms were fine: both hands 12 cm lower, haft 52 degrees, right elbow further out. The haft lies 15 degrees off the knuckle line toward the fingers in the right palm and 20 the other way in the left (`hold_spec.SPARTH_DIAG`); with a swing's power grip in the right hand the carry needs a bent wrist.

`straight_wrists.py -- --blend HOLDS.blend --out OUT.blend` runs after `open_elbows.py` and before `regrip.py`. M (2026-12-21): the wrist of a weapon hand is locked in line with the forearm, only the fingers angle round the handle, and the arm positions stay as approved. For each hold clip and weapon hand it picks one roll of the hand round the handle for the whole clip (plus an elbow swing for the two-handed hold only, never tucking the elbow toward the ribs) that brings the forearm nearest the hand's line, then removes the bend that is left exactly: the carrying hand turns about its wrist and the weapon turns with it; a second hand on a haft turns about its fist. A carrying arm's hand path, elbow swing, upper-arm roll and hand twist are smoothed round the loop, which takes out the builder's grid steps and the jump where a hold did not close its loop. The forearm bone then carries a steady half of the hand's roll about the arm's length (`wrist_math.forearm_share`): left wholly on the hand, a roll that crosses 60 degrees makes `half_joints.py` move it up the arm in a single frame, which showed as an 11 to 12 degree forearm step in the axe-and-shield holds. It prints the bend before and how far each weapon turned. The geometry is in `wrist_math.py` (unit tested). `clip_checks.py` fails any weapon hand in a hold clip that bends more than 10 degrees. It also fails a hold clip whose weapon hand is not a closed grip: the palm more than 2 cm off the handle, or the handle more than 25 degrees off the knuckle line, past which the fingers cannot wrap it (`grip_math.grip_faults`; the wand is exempt as a baton grip). The focus-orb hand is printed as `KNOWN MISS, PLACEHOLDER (#89)` and does not fail the run.

`grip_math.py` holds the geometry of `grip.py`, `regrip.py`, `open_elbows.py` and that grip check with no Blender in it (haft line, knife handle span, distance to a handle, elbow turn and abduction), and `tests/test_grip_math.py` tests it. Known misses of the 18 holds are labelled PLACEHOLDER in `weapon-handling.md` under #194 (knife elbows, walking targe arm, standing axe 1.6 cm into the body) and #89 (focus hand).

What that means per weapon. Two-handed axe and wand: the hold itself is posed nearly straight (`hold_spec.SPARTH_DIAG` lays the haft across the palms so the carry needs no wrist bend), so the weapon turns 2 to 12 degrees and stays on its approved line. Bow, staff, one-handed axe and knives: the arms stay where M approved them, so in these source clips the weapon turns with the straightened hand by up to 55 degrees (the axe points forward, the staff and bow lean) and can touch the body. The game kits (PR 32, `mechanics.straight_wrists`) turn each weapon back to its approved angle inside the fist, per gait; the source rig carries one rigid seat per weapon for all clips and the kit sampler reads that seat once, so the turn cannot be keyed here. Judge those four weapons' angle and clearance on the kits, not on this glb. The hand cupping the focus orb is not straightened in the source clips.

A rebuild replaces a clip of the same name. Run `open_elbows.py`, `straight_wrists.py`, then `regrip.py` on the finished blend, then finish every exported glb with Art's `half_joints.py -- IN OUT` and `hand_bones.py`.

Keyed attacks that start and end in those stances: `key_twohand.py` (sparth), `key_daggers.py` (skeans), `key_bow.py --base idle_bowready` (bow shot).

```
B=/tmp/anim_set
python tools/animation/carry.py --mode polearm --blend $B/warrior_2h.blend --clips sword_idle,walk_heavy,run_heavy --out $B/warrior_carry.blend
python tools/animation/key_twohand.py --blend $B/warrior_carry.blend --out $B/warrior_2h_attacks.blend
python tools/animation/carry.py --mode bow --blend $B/keyed.blend --clips idle,walk,run_jog_100style --out $B/bowready.blend
python tools/animation/carry.py --mode axeshield --blend $B/bowready.blend --weapon MainHand_BeardedAxe --butt 0.07 \
    --clips idle,walk,run_jog_100style --guard sword_a,sword_b,sword_c,sword_a_heavy,sword_b_heavy,sword_c_heavy --out $B/axeshield.blend
python tools/animation/carry.py --mode daggers --blend $B/axeshield.blend --weapon MainHand_Skean --shield OffHand_Skean \
    --clips idle,walk,run_jog_100style --out $B/daggers.blend
python tools/animation/key_bow.py --blend $B/daggers.blend --base idle_bowready --out $B/weapons_v3.blend
python tools/animation/key_daggers.py --blend $B/weapons_v3.blend --out $B/weapons_v3b.blend
python tools/animation/carry.py --mode wand --blend $B/weapons_v3b.blend --weapon MainHand_Wand --shield OffHand_Focus --tilt 60 \
    --clips idle,walk,run_jog_100style --casts spell_enter,spell_idle,spell_cast,spell_exit --out $B/weapons_v3c.blend
```

The holds alone (all six setups on the castaway hero, about 17 minutes), then the checks:

```
C=idle,walk,run_jog_100style
python tools/animation/carry.py --mode bow --blend $B/keyed.blend --clips $C --out $B/h1.blend
python tools/animation/carry.py --mode axeshield --blend $B/h1.blend --weapon MainHand_BeardedAxe --butt 0.07 --clips $C --out $B/h2.blend
python tools/animation/carry.py --mode daggers --blend $B/h2.blend --weapon MainHand_Skean --shield OffHand_Skean --clips $C --out $B/h3.blend
python tools/animation/carry.py --mode wand --blend $B/h3.blend --weapon MainHand_Wand --shield OffHand_Focus --tilt 60 --clips $C --out $B/h4.blend
python tools/animation/carry.py --mode staff --blend $B/h4.blend --clips $C --out $B/h5.blend
python tools/animation/carry.py --mode append --blend $B/h5.blend --weapon MainHand_Sparth --source $B/warrior_2h.blend --out $B/h6.blend
python tools/animation/carry.py --mode polearm --blend $B/h6.blend --weapon MainHand_Sparth --clips idle,walk_heavy,run_heavy --out $B/holds.blend
python tools/animation/clip_clearance.py -- $B/holds.blend --weapons MainHand_Sparth --clips idle_carry,walk_heavy_carry,run_heavy_carry
python tools/animation/clip_checks.py holds.glb   # plain Python, after the glb export; known misses are in known_failures.json
python tools/animation/hold_checks.py holds.glb   # after the glb export
```

Godot: play the stance clip for the equipped weapon set and lay `grip_<weapon>` (fingers only) on top. The old `<clip>_2h` sparth attacks are gone; use `twohand_*`.

## Heavy kit

M wants heavier weapons and armour to feel heavy (2026-12-19). Two layers:

- Locomotion: `run_heavy` and `walk_heavy` (planted versions in `hero_locomotion.glb`, tagged `"style": "heavy"`) come from the 100STYLE Heavyset style (same actor as Neutral). The cycle is slower (59 frames per run stride against 48) and more planted.
- Attacks: a job with `"weight": 0..1` is time-warped. `retarget.py` finds the hit (the frame where the weapon hand moves fastest), slows the wind-up by 1 + 0.6 w and the recovery by 1 + 0.4 w, and keeps the few frames round the hit at full speed. So the hit still lands at once, but the body has to haul the weapon up and is carried past by it. `sword_a_heavy`, `sword_b_heavy`, `sword_c_heavy`, `sword_attack_heavy` and `shield_bash_heavy` use w = 1.

The warp only changes how the weight is spread inside a clip, never how long the attack takes. `AttackData` owns the timing (spec 0002), and the game retimes every clip to it. The retime rates must stay between 0.75 and 1.5 (spec 0004 section 5a, rule 5), or the clip is re-keyed.

Gameplay picks which clip plays from gear later (two-handed weapon, mail and plate); gear never changes the timing. Until then the heavy clips sit beside the light ones.
