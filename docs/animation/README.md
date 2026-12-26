# Animation & Motion notes

How Emberfall's characters and mobs get their movement. The department charter is [docs/departments/animation.md](../departments/animation.md).

## Pipeline

1. **Fetch** a clip (BVH, FBX or GLB) from an allowed library and log it in `assets/animation/SOURCES.md`.
2. **Retarget** in headless Blender onto the 56-bone humanoid, using the library's bone map in `bone-maps/`. Root motion goes on `_root`.
3. **Clean up:** trim, loop, mark foot contacts, re-aim weapon grips with the existing hand IK, tune timing for the isometric camera.
4. **Assemble** in an `AnimationTree`: locomotion blend space (idle, walk, run by speed and direction), start, stop and turn clips, upper-body layer for casts and shots, one-shot attacks that interrupt on the next frame.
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
2. Hero locomotion set from 100STYLE and Quaternius: idle, walk, run, starts, stops, turns.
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
| All | none | idle, walk, jog and run (sprint) (both PLACEHOLDER, #83: their feet slide; hero locomotion uses walk + the 100STYLE runs), hit_chest, hit_head, hit_knockback, death |
| Warrior | bearded axe + targe | sword_idle, sword_a/b/c (basic combo), shield_bash, dash_shield or leap_start/leap_land (Leap) |
| Ranger | twin skeans | idle, throw (Blast Shot skean throw), punch_jab and melee_hook (dagger stabs), slide_start/slide_exit (Dash) |
| Mage | wand + focus | spell_enter, spell_idle, spell_cast, spell_exit; Blink = crouch, vanish, appear (to key) |

Next to the `.glb`, `retarget.py` writes `<name>.clips.json`: frames, fps and, for every loop, `native_speed` (metres per second on our body; also stored as the action's `native_speed` extra in the glb). In-place loops lose their forward travel, so the AnimationTree plays each loop at `velocity / native_speed` to keep feet planted, and QA's no-slide test checks stride against player speed. For 100STYLE clips the speed is the actor's capture travel scaled by leg length; for Quaternius in-place loops it is read from how fast the planted foot slides back (`tools/animation/motion_metrics.py`).

Reading `clips.json`:

- `frames` counts keys, and the last key of a loop repeats the first. A loop lasts `(frames - 1) / fps` seconds; using `frames / fps` makes the cycle one frame too long, so it drifts and shows a seam at the loop point.
- `placeholder` (only on clips that must not ship as they are) names the tracking issue. Never wire a clip with this key into the game as finished.
- `native_speed` is `null` for a loop whose feet never touch the ground (a sprint with no planted frames). Never divide a velocity by it; don't use the clip for locomotion.
- `planted_foot_frames` and `plant_consistent` (in-place loops only). A foot is planted when the toe is within 3 cm of the ground, measured from the body's rest-pose toe height, so a clip that hovers reads as unplanted. `plant_consistent` is `false` when fewer than 25% of foot-frames are planted, or when the frame-to-frame slide speed is more than 35% away from the whole-stance speed (stride over stance time, `contact_slide_speed`). An idle (slide under 0.05 m/s) is also `false` when a planted foot moves more than 1 cm within 0.1 s (`max_planted_jump`), because one pop in a long idle is diluted in the averages, or when it drifts more than 1 cm over a whole stance (`max_planted_drift`), which catches a slow creep. Both distances are 3D, so a toe that rises inside the contact band counts, and both are stored next to the flag in `clips.json`. Real captured idles on the castaway measure 0.02-0.13 cm jump and 0.13-0.53 cm drift. Gameplay and QA's foot-slide test must refuse clips with `plant_consistent: false` instead of trusting their `native_speed`. The same flag is stored as the action's `plant_consistent` extra in the glb.
- `idle_sway` and other loops keyed on top of a captured base get the same numbers: `key_sway.py --clips <name>.clips.json` measures the baked loop with the shared `motion_metrics.loop_contacts` and adds its entry.
- 100STYLE loops (`run_jog_100style`, `run_heavy`, `walk_heavy`) take `native_speed` from the actor's capture travel, so they have no `plant_consistent` yet (#73 tracks their 3-4 cm hover, which the in-place check would read as unplanted).
- Read the numbers from `clips.json` in the game, not from the glb. Godot 4.8's glTF import drops animation extras (checked 20 Dec: `Animation.get_meta_list()` is empty after import) and imports every clip with `loop_mode` off, so set `loop_mode` from the `loop` key too. The glb extras are for Blender and other tools.

The retarget maths (cycle search, loop closing, quaternion continuity, ground speed, plant consistency) lives in `motion_metrics.py` with no Blender dependency, tested by `python -m pytest tools/animation/tests` in CI.

Still missing: two-handed swings (the sparth uses the one-handed swings with a two-hand hold for now, see below).

## Keyed clips on the captured base

Where no open library has the move, it is keyed in code on top of a captured loop, so breathing and weight shift keep running underneath.

- **Bow shot** (`tools/animation/key_bow.py`, base `idle`): the trunk turns side-on and the head turns back to the target. An analytic two-bone IK places the bow arm straight out at shoulder height, and the draw hand goes from the string to the jaw with the elbow behind. The bow hand closes on a vertical stave, and the draw fingers hook, then open on release. Clips: `bow_draw` (0.55 s), `bow_hold` (loop), `bow_release`, and `bow_shot` (all of them in one).
- **Blink** (`tools/animation/key_blink.py`, base `spell_idle`): `blink_out` is 0.17 s: a dip and gather with the feet held planted by leg IK, then a small pop. Hide the mesh at its end. `blink_in` is 0.4 s: the hero appears low with the arms flung out, then rises past standing back into the idle. Gameplay moves the hero between the two clips, and VFX covers the gap.

- **Standing sway** (`tools/animation/key_sway.py`, base `idle`, M's ask on 20 Dec): `idle_sway` is a 10 s loop (four idle cycles) where the whole body above the ankles tips gently forward and back, like a person balancing while they stand. The hips travel up to 3.5 cm each way and the head about 7 cm (`--sway`; less is under 2 px at the real game zoom of 50 px per metre), on a roughly 5 s rhythm where each of the four leans in a loop has its own size and timing (`motion_metrics.idle_sway`). Both feet are solved back onto the captured idle (0.0 mm drift) with the knees kept on their captured bend, the knees give a little as the weight comes forward, the chest adds its own lean 0.45 s after the pelvis so the hips lead, the hanging arms trail, and the head gives back most of the lean so the eyes stay level. Use it as the hero's standing idle in place of `idle`.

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

## Two-handed hold

`tools/animation/two_hand.py` puts the off hand on a long weapon's shaft (the sparth) after `grip.py` has seated it in the main hand. It finds the shaft and the head, places the off hand 30 cm down the shaft with the same thumb direction, pins it there with a two-bone IK while each clip plays, and bakes the arm into `<clip>_2h`. Both hands' fingers are saved as `grip_<weapon>_2h`.

```
python tools/animation/two_hand.py --blend /tmp/warrior_grips.blend --weapon MainHand_Sparth \
    --clips run_heavy,walk_heavy,sword_idle,sword_a_heavy,sword_b_heavy --out /tmp/warrior_2h.blend
```

`--slide 0.45` first moves the sparth through the main hand toward its head, so both hands hold the lower half of the shaft.

## Weapon-ready carry over locomotion

`tools/animation/carry.py` replaces only the arms over a captured idle, walk or run. It works in the chest's frame, so the weapon still bobs with the stride. The rules each mode follows, with sources, are in [weapon-handling.md](weapon-handling.md) (reset 2026-12-20 after M's review).

- `--mode polearm`: `<clip>_carry`, the barbarian hold (left hand low at the butt, right hand higher, head above the right shoulder). Writes `grip_<weapon>_2h`.
- `--mode bow`: `<clip>_bowready`, the bow carried low at the side (`--bow-style ready` gives the archery low ready instead).
- `--mode axeshield`: `<clip>_shieldready` for locomotion and `<clip>_targe` (targe guard only) for the sword combo. Re-seats the axe and rewrites `grip_<weapon>`.
- `--mode daggers`: `<clip>_daggerready`, the knife guard. Re-seats both skeans and rewrites their grips.
- `--mode wand`: `<clip>_wandready` and mirrored casts `<clip>_wand`. Re-seats the wand.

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

Godot: play the stance clip for the equipped weapon set and lay `grip_<weapon>` (fingers only) on top. The old `<clip>_2h` sparth attacks are gone; use `twohand_*`.

## Heavy kit

M wants heavier weapons and armour to feel heavy (2026-12-19). Two layers:

- Locomotion: `run_heavy` and `walk_heavy` come from the 100STYLE Heavyset style (same actor as Neutral). The cycle is slower (59 frames per run stride against 48) and more planted.
- Attacks: a job with `"weight": 0..1` is time-warped. `retarget.py` finds the hit (the frame where the weapon hand moves fastest), slows the wind-up by 1 + 0.6 w and the recovery by 1 + 0.4 w, and keeps the few frames round the hit at full speed. So the hit still lands at once, but the body has to haul the weapon up and is carried past by it. `sword_a_heavy`, `sword_b_heavy`, `sword_c_heavy`, `sword_attack_heavy` and `shield_bash_heavy` use w = 1.

Gameplay picks the weight from gear later (two-handed weapon, mail and plate). Until then the heavy clips sit beside the light ones.
