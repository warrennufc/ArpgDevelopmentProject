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
| All | none | idle, walk, jog, run (sprint), hit_chest, hit_head, hit_knockback, death |
| Warrior | bearded axe + targe | sword_idle, sword_a/b/c (basic combo), shield_bash, dash_shield or leap_start/leap_land (Leap) |
| Ranger | twin skeans | idle, throw (Blast Shot skean throw), punch_jab and melee_hook (dagger stabs), slide_start/slide_exit (Dash) |
| Mage | wand + focus | spell_enter, spell_idle, spell_cast, spell_exit; Blink = crouch, vanish, appear (to key) |

Still missing: two-handed swings (the sparth uses the one-handed swings with a two-hand hold for now, see below).

## Keyed clips on the captured base

Where no open library has the move, it is keyed in code on top of a captured loop, so breathing and weight shift keep running underneath.

- **Bow shot** (`tools/animation/key_bow.py`, base `idle`): the trunk turns side-on and the head turns back to the target. An analytic two-bone IK places the bow arm straight out at shoulder height, and the draw hand goes from the string to the jaw with the elbow behind. The bow hand closes on a vertical stave, and the draw fingers hook, then open on release. Clips: `bow_draw` (0.55 s), `bow_hold` (loop), `bow_release`, and `bow_shot` (all of them in one).
- **Blink** (`tools/animation/key_blink.py`, base `spell_idle`): `blink_out` is 0.17 s: a dip and gather with the feet held planted by leg IK, then a small pop. Hide the mesh at its end. `blink_in` is 0.4 s: the hero appears low with the arms flung out, then rises past standing back into the idle. Gameplay moves the hero between the two clips, and VFX covers the gap.

```
python tools/animation/key_bow.py --blend /tmp/hero_grips.blend --out /tmp/hero_bow.blend
python tools/animation/key_blink.py --blend /tmp/hero_bow.blend --out /tmp/hero_keyed.blend
```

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

`tools/animation/carry.py` replaces only the arms over a captured idle, walk or run. It works in the chest's frame, so the weapon still bobs with the stride. M asked for both modes (2026-12-20):

- `--mode polearm` writes `<clip>_carry` in a low guard: the shaft points forward and up in front of the body, the main hand is forward on it, and the off hand is behind at the stomach. Both palms wrap the shaft from below, with the thumbs toward the head.
- `--mode bow` writes `<clip>_bowready`. The bow is held upright in front of the stomach, tipped forward, with the arrow pointing ahead and a little down. The draw hand hooks the string in front of the body, ready to draw.

```
python tools/animation/two_hand.py --blend /tmp/warrior_grips.blend --weapon MainHand_Sparth --slide 0.45 \
    --clips run_heavy,walk_heavy,sword_idle,sword_a_heavy,sword_b_heavy --out /tmp/warrior_2h.blend
python tools/animation/carry.py --mode polearm --blend /tmp/warrior_2h.blend --clips sword_idle,walk_heavy,run_heavy \
    --out /tmp/warrior_carry.blend
python tools/animation/carry.py --mode bow --blend /tmp/hero_keyed.blend --clips idle,walk,run_jog_100style \
    --out /tmp/hero_bow_ready.blend
```

## Heavy kit

M wants heavier weapons and armour to feel heavy (2026-12-19). Two layers:

- Locomotion: `run_heavy` and `walk_heavy` come from the 100STYLE Heavyset style (same actor as Neutral). The cycle is slower (59 frames per run stride against 48) and more planted.
- Attacks: a job with `"weight": 0..1` is time-warped. `retarget.py` finds the hit (the frame where the weapon hand moves fastest), slows the wind-up by 1 + 0.6 w and the recovery by 1 + 0.4 w, and keeps the few frames round the hit at full speed. So the hit still lands at once, but the body has to haul the weapon up and is carried past by it. `sword_a_heavy`, `sword_b_heavy`, `sword_c_heavy`, `sword_attack_heavy` and `shield_bash_heavy` use w = 1.

Gameplay picks the weight from gear later (two-handed weapon, mail and plate). Until then the heavy clips sit beside the light ones.
