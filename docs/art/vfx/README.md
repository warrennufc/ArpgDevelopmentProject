# Skill animation, VFX, light and sound (Alpha)

Every attack, skill and dodge is played in three parts, and every part has
light and sound:

| Part | What you see | Light | Sound |
| --- | --- | --- | --- |
| **A. Use** | The character's keyed action (windup to the contact frame, then recovery); a glow gathers at the hand, staff head or axe head | Cast light grows on the socket | Swing whoosh, bow creak or fire hum, timed to peak on contact |
| **B. Motion** | Melee: an ember trail on the weapon head. Ranged: the arrow, bolt or fireball in flight with its own trail | The projectile carries a flickering light across the floor | Bow release or fire launch, then a crackle loop while the fireball flies |
| **C. Landing** | The hit, with no hit-stop (0 ms, M 18 Dec): white flash and squash, flinch or stagger, element burst plus black ichor, camera kick on heavy hits, damage number; then the splash ring and the lingering status on the enemy | Impact flash light, plus the status light (Ignite flicker, Shock strobe) | Three-layer impact (transient, body, tail), status loop, ash death on a kill |

## Alpha set

| Skill | A. Use | B. Motion | C. Landing and linger |
| --- | --- | --- | --- |
| Warrior axe swing | Diagonal chop, contact 0.25 s | White-hot crescent cooling to ember orange (`blade_trail.gdshader`) | Heavy hit, 1 m knockback, camera kick |
| Sundering Strike | Overhead windup with axe-head glow, slam at 0.43 s | Ember trail | 2 m shockwave ring, cracked floor, Stagger 1.5 s |
| Leap | Crouch, air, slam landing | 5 m arc | Dust ring, cracked floor, 5 px kick |
| Ranger bow shot | Nock, draw, loose at 0.35 s | Arrow, 28 m/s | Medium hit, thunk |
| Blast Shot | Long draw with a glint, loose at 0.55 s | Glowing arrow with light | 2 m burst, Bleed 3 s (black ichor drips) |
| Dash | Low sprint lean | 5 m, after-images and dust | None |
| Mage staff bolt | Staff thrust, release at 0.32 s | Ember bolt with light | Medium fire hit |
| Fireball | Gather fire in the left palm 0.52 s, standing still | Fireball with light and crackle loop, 14 m/s | 2.5 m fire burst, scorch, Ignite 3 s |
| Blink | Crouch, vanish | 6 m teleport | Cold flash and rune sparks at both ends |
| Warrior axe and targe chop | One-hand chop behind the raised targe, contact 0.30 s | Ember trail | Medium hit |
| Ranger skean slash | Fast cross slash, contact 0.18 s | Short trail | Light hit, Bleed 1.5 s |
| Blast Shot with skeans | Overhand throw, release at 0.45 s | Thrown skean with light | 2 m burst, Bleed 3 s |
| Mage wand spark | Wand flick, release at 0.20 s | Small ember spark | Light fire hit |

All 11 status effects (Stagger, Bleed, Ignite, Chill, Freeze, Shatter, Shock,
Stun, Blind, Wither, Overload) have an apply burst and a lasting look; see
`scripts/combat/fx/status_fx.gd` and the status clip.

## The dodges in the game (DRAFT for M)

`scripts/combat/fx/dodge_fx.gd` plays these on the hero, on the tick of the rule each one shows. Numbers come from `data/combat/hit_feedback.json`. All are at full size within three frames and gone within a third of a second, except the cracks.

| Dodge | What | How |
| --- | --- | --- |
| Leap | 8 dust where he pushes off (PROPOSED), then a front of dust that is 1.8 m out in 0.05 s and gone in 0.3 s, cracks to 1.3 m for 2 s, 24 dust, 5 px kick | `LandingRing` lies over slopes as the red warnings do. Its edge is the edge of the push, measured from where he is on the landing tick. Pale dust, never red: red rings are an enemy's. It takes the zone's light |
| Dash | A short streak (0.13 s long) behind his back while nothing can touch him, 4 dust at the start and 6 where he plants | `BladeTrail` with `dash_streak.gdshader`, turned to the camera so that no way is edge on. It stands for the after-image of spec 0008: copies of the whole body would cost a skinned mesh each |
| Blink | A cold flare that closes to an upright line where he was, and opens from one where he is; 30 sparks and a light at each end; his body flashes blue for 0.15 s as he comes | Nothing is drawn between the two ends |

## Where things live

- `docs/art/blender/animate.py`: keys the actions on the base body (56-bone
  humanoid skeleton) and exports `assets/characters/*.glb`. Poses are aimed in
  armature space so they survive body and gear changes.
- `data/skills/*.tres`: one `SkillFx` per skill: timings, sockets, sounds,
  splash, linger status. Contact times must match `animate.py`.
- `scripts/combat/fx/`: `HitFeel` (hit-stop 0 ms, knockback, kick, damage
  colours), `SkillFxPlayer` (the A, B, C timeline), `StatusFx`, `FxFactory`,
  `SfxBank`, `FxActor`.
- `tools/audio/synth_sfx.py`: makes the placeholder sounds in
  `assets/audio/sfx/` (3 variants per event). Original, no samples.
- `scenes/dev/skill_showcase.tscn` and `tools/vfx/render_clips.sh`: the test
  stage and the clip renderer (Godot Movie Maker, works headless with
  `xvfb-run`).

## Smooth motion (no jitter or stutter)

M asked for player, enemy and combat movement that feels fluid. What causes
stutter and what fixes it here:

| Cause | Fix | Where |
|---|---|---|
| A pose held over two keys is a dead stop, then a sudden start | Moving holds: the second key drifts 22% toward the next pose; the strike overshoots 8% then settles (follow-through) | `animate.py` `_smooth_action` |
| Clamped Bezier eases to a stop at every key | Unclamped auto handles on pass-through keys; clamped only at holds and ends | `animate.py` |
| Quaternion sign flips make a bone spin the long way in one frame | Keys forced into one hemisphere | `animate.py` `_continuous_quats` |
| 30 fps samples are interpolated linearly, so speed steps every 33 ms | Sampled at 60 fps (import `animation/fps=60`) | `animate.py`, `*.glb.import` |
| Head moves rigidly with the chest | Head trails 66 ms, neck 33 ms (overlapping action; no effect on contact frames) | `animate.py` `LAG_FRAMES` |
| Switching clips pops to the new pose | Crossfades by clip: 0.05-0.06 s into hits, 0.08 s into attacks, 0.25 s back to idle; replays restart with a crossfade | `FxActor.BLEND` |
| Facing snaps to a target | 0.12 s eased turn | `FxActor.face` |
| Bodies move on 60 Hz physics ticks but frames render at the monitor rate | Physics interpolation on; the camera follows the interpolated transform | `project.godot`, `IsometricCamera.target_position` |
| Showcase teleports actors between steps | Eased walk back to marks | `skill_showcase.gd` `_reset_marks` |
| Leap moves at constant speed, then stops dead | Smoothstep glide under the arc; Dash eases out (cubic) | `SkillFxPlayer._dodge` |

`tests/unit/test_motion_smoothing.gd` guards these: no frame with every bone
still inside any combat clip, a replay never jumps more than 30 degrees in one
frame (a hard cut jumps 80), timed turns, and interpolation on.

Input must match output (M): crossfades never delay an attack. The new clip
starts on the press and its contact frame keeps its time; the blend only
smooths the first few frames of the windup. Facing turns run while the clip
plays. Physics interpolation draws bodies at most one physics tick (16.7 ms)
behind, the standard cost of tick-free smoothness. Keep gameplay input in
`_physics_process` or `_unhandled_input` so presses land on the next tick.

Rule for gameplay code: move bodies in `_physics_process` (or physics-mode
tweens) so interpolation smooths them; move presentation-only nodes (FX, UI
markers) every frame with interpolation off, like `SkillFxPlayer` does.

## Lifelike body mechanics (M, 19 Dec)

`docs/art/blender/mechanics.py` layers what makes the key poses in
`animate.py` move like a person:

| What | How |
| --- | --- |
| Hips and core turn the arms | Kinetic chain: legs and hips start each move 6 frames early, spine 4, chest 3, shoulders 1; arms keep their timing so contact frames do not move; neck and head settle 2-4 frames after |
| Stress on the body when swinging | Warrior swings coil the hips back past the shoulders with the weight on the rear leg (`W_COIL`), arch at the top of the slam (`W_STRAIN`), and follow through past the contact (`W_THROUGH`) |
| Hands really hold the weapon | Two-handed grip: the left hand is pinned to the haft with arm IK every frame (lets go smoothly in the Leap) |
| Feet do not slide | Planted feet locked with leg IK; moving feet step on a lifted, eased arc |
| A real bow draw | The string is rebuilt with a `Draw` shape key keyed every frame from where the draw hand is (limbs flex), released with a short shiver; a nocked arrow sits between the hands from `nock_time` to the loose; the draw hand flicks back past the ear on release |
| Holding weapons, stand/walk/run | Retargeted from the Animation department's clips (PR 54: grip planner, both hands on a two-handed haft, wrists inside the measured range): `sample_clips.py` caches them, `animate.py` `MOCAP` maps them per setup and `retarget()` lays each bone's direction onto our kits. The Warrior's basic attack and Sundering Strike are its `twohand_cut` and `twohand_chop` (contact 0.50 s and 0.43 s) |

Review in slow motion with `-- --speed=0.5` on the showcase.

## Rebuild

```bash
# animations on body v2 (needs bpy 5.3.1, numpy, scikit-image, mpfb2 src/mpfb/data; see docs/art/blender/README.md)
# V1 = v1 body + raw kits, V2 = v2 body; scripts in docs/art/blender
python build_body_mh.py V2 MPFB_DATA
for k in warrior ranger mage; do
  python build_gear.py V1 $k; python retarget_kit.py V1 V2 $k; python game_ready.py V2 $k
done
python build_weapons.py V1                     # second setups, still built on v1 ...
for k in warrior ranger mage; do               # ... then moved onto v2 like the kits
  cp V1/${k}_alt.blend V1/${k}_alt_kit.blend
  python retarget_kit.py V1 V2 ${k}_alt; python game_ready.py V2 ${k}_alt
  mv V2/${k}_alt_kit.blend V2/${k}_alt.blend
done
for k in warrior ranger mage; do python bake_kit.py V2 $k; python bake_kit.py V2 $k --alt; done
for k in warrior ranger mage warrior_alt ranger_alt mage_alt; do python cloth_bones.py V2 $k; done
# weapon holds: the Animation dept's clip glbs (project files vfx/animation/) -> V2/clipcache.json
python docs/art/blender/sample_clips.py V2/clipcache.json warrior_heavy_clips.glb sword_idle_carry walk_heavy_carry run_heavy_carry twohand_cut twohand_chop + castaway_mocap_clips.glb idle_shieldready walk_shieldready run_jog_100style_shieldready idle_bowready walk_bowready run_jog_100style_bowready idle_daggerready walk_daggerready run_jog_100style_daggerready idle_wandready walk_wandready run_jog_100style_wandready
python docs/art/blender/animate.py V2 assets/characters
# sounds (needs numpy and scipy; levels come from data/audio/skill_sfx.json)
python3 tools/audio/synth_sfx.py assets/audio/sfx
# clips
FPS=60 GODOT=/path/to/godot tools/vfx/render_clips.sh build/clips warrior ranger mage warrior_alt ranger_alt mage_alt status
```

## Known limits

- Second weapon setups (`*_alt.glb`, from `build_weapons.py`) reuse the same
  skill timings; only their basic attacks differ (`warrior_basic_1h`,
  `ranger_basic_daggers`, `mage_basic_wand`) and Blast Shot with skeans is a
  thrown knife (`blast_shot_daggers`). Shield block and parry are not in yet.
- Sounds are synthesised placeholders for timing and mix; the Audio team
  replaces them. The hero's efforts and grunts are not in yet.
- Grip angles are still the v1 aims, so the 2H axe and staff sit low in
  idle.
- Walk and run clips exist, but the game's player does not play them yet:
  locomotion (an AnimationTree blend of idle, walk and run driven by speed)
  is Gameplay's wiring task. The Sluagh has no walk yet.
- The showcase camera is zoomed in (ortho size 4.6 instead of 18) so the
  animation reads in clips; the game camera is unchanged.

## Stills (from the clips)

![Warrior](warrior_sundering_strike.jpg)
![Ranger](ranger_blast_shot.jpg)
![Mage](mage_fireball.jpg)
![Warrior, axe and targe](warrior_axe_targe.jpg)
![Ranger, skeans](ranger_skeans.jpg)
![Mage, wand and focus](mage_wand.jpg)
![Status effects](status_effects.jpg)
