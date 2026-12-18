# Skill animation, VFX, light and sound (Alpha)

Every attack, skill and dodge is played in three parts, and every part has
light and sound:

| Part | What you see | Light | Sound |
| --- | --- | --- | --- |
| **A. Use** | The character's keyed action (windup to the contact frame, then recovery); a glow gathers at the hand, staff head or axe head | Cast light grows on the socket | Swing whoosh, bow creak or fire hum, timed to peak on contact |
| **B. Motion** | Melee: an ember trail on the weapon head. Ranged: the arrow, bolt or fireball in flight with its own trail | The projectile carries a flickering light across the floor | Bow release or fire launch, then a crackle loop while the fireball flies |
| **C. Landing** | The six-layer hit: local hit-stop, white flash and squash, flinch or stagger, element burst plus black ichor, camera kick on heavy hits, damage number; then the splash ring and the lingering status on the enemy | Impact flash light, plus the status light (Ignite flicker, Shock strobe) | Three-layer impact (transient, body, tail), status loop, ash death on a kill |

## Alpha set

| Skill | A. Use | B. Motion | C. Landing and linger |
| --- | --- | --- | --- |
| Warrior axe swing | Diagonal chop, contact 0.40 s | Ember trail | Heavy hit, 1 m knockback, camera kick |
| Sundering Strike | Overhead windup with axe-head glow, slam at 0.55 s | Ember trail | 2 m shockwave ring, cracked floor, Stagger 1.5 s |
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

## Where things live

- `docs/art/blender/animate.py`: keys the actions on the base body (56-bone
  humanoid skeleton) and exports `assets/characters/*.glb`. Poses are aimed in
  armature space so they survive body and gear changes.
- `data/skills/*.tres`: one `SkillFx` per skill: timings, sockets, sounds,
  splash, linger status. Contact times must match `animate.py`.
- `scripts/combat/fx/`: `HitFeel` (approved hit-stop, knockback, kick, damage
  colours), `SkillFxPlayer` (the A, B, C timeline), `StatusFx`, `FxFactory`,
  `SfxBank`, `FxActor`.
- `tools/audio/synth_sfx.py`: makes the placeholder sounds in
  `assets/audio/sfx/` (3 variants per event). Original, no samples.
- `scenes/dev/skill_showcase.tscn` and `tools/vfx/render_clips.sh`: the test
  stage and the clip renderer (Godot Movie Maker, works headless with
  `xvfb-run`).

## Rebuild

```bash
# animations (needs bpy 5.3.1, numpy, scikit-image; see docs/art/blender/README.md)
python docs/art/blender/build_body.py /tmp/eb 2
for k in warrior ranger mage; do python docs/art/blender/build_gear.py /tmp/eb $k; done
python docs/art/blender/build_weapons.py /tmp/eb
python docs/art/blender/animate.py /tmp/eb assets/characters
# sounds
python3 tools/audio/synth_sfx.py assets/audio/sfx
# clips
GODOT=/path/to/godot tools/vfx/render_clips.sh build/clips warrior ranger mage warrior_alt ranger_alt mage_alt status
```

## Known limits

- Second weapon setups (`*_alt.glb`, from `build_weapons.py`) reuse the same
  skill timings; only their basic attacks differ (`warrior_basic_1h`,
  `ranger_basic_daggers`, `mage_basic_wand`) and Blast Shot with skeans is a
  thrown knife (`blast_shot_daggers`). Shield block and parry are not in yet.
- Sounds are synthesised placeholders for timing and mix; the Audio team
  replaces them. The hero's efforts and grunts are not in yet.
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
