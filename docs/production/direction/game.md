# Game direction

Owner: Game Director ([charter](../../departments/game-director.md)). Updated 2026-12-30. Any idea here that M has not decided is marked PROPOSED. M's direction always wins.

## Current priority

**The holds are approved. Now one skill at a time, built on them.** M's order (2026-12-19): (1) character animation and motion, (2) character modelling that fits it, (3) better gear, (4) game fundamentals. On 2026-12-21 (07:10 UK) M started level generation: the four Act agents turn their inspiration packs into blockout zones. That runs beside the animation work, does not take priority over it, and never touches player, combat or animation code. Story content stays on hold.

How we got here:
1. 2026-12-20, 18:47 UK: M paused swings and skills. Every weapon first got a natural stand, walk and run hold, built to the hold rules M approved at 19:16.
2. 2026-12-21: M chose the two-handed axe carried across the chest, rising to the hero's right (10:58 UK card), in proportion to the hero (12:05), with wrists locked straight in line with the forearm and only the fingers angled (15:09).
3. 2026-12-26: M chose the one-handed axe beside the targe pointing forward with a closed fist (01:41 UK card), approved everything waiting on M including the holds (09:04), and kept the two-handed axe's edge forward (21:09). The holds landed on `main` with PR 54 (source clips and tools) and PR 32 (game kits, grip and timing tests).

Where it stands on 2026-12-30: the first swing exists. PR #312 puts the two-handed axe in both of the hero's hands and drafts its basic attack, and it is in the build on M's PC. **It waits for M's reaction.** Nobody else changes that swing, starts a second one or merges the draft before M has reacted. Open beside it: the shieldmaiden's own moves (#369), body (#375) and voice (#385), blows you can see as well as hear (#372), and the first piece of armour (#384).

Next, in order:
1. **Finish the two-handed axe's basic attack** the way M steers it (#312). Two points are known: the wind-up is small for an axe of this weight, and on his right the axe reaches 1.3 to 1.9 m while the damage area is 2.5 m. What the player sees and what hits must be the same. The same PR makes him face his enemy as the blow lands (#294). The finished clip needs a fresh verdict from both directors.
2. **Then the other skills, one at a time,** each on its approved hold. Until then every other swing, shot and cast clip, and the dodge clips on the class kits, are PLACEHOLDER (#55, #195).
3. **The shieldmaiden, ready to be chosen (#249).** Left to do: her weapon holds checked on her own body, and the choice of hero in the game. A person has to listen to her voice first (#103).
4. **Moves that hold at every speed:** the knee snap at 3 and 9 m/s (#380), and creatures that ease into a run instead of being at full speed in one tick.
5. Known hold gaps: knife elbows, walking targe rows, standing one-handed axe overlap and targe-arm counter-roll (#194), and the focus hand not yet straightened (#89).

Every skill passes the director animation review before M sees it.

## What "good" looks like

A clip is good when someone who has never played sees a person using a real weapon of that weight, at the game camera and close up. Concretely:

- **M's approved look (2026-12-19):** the 100STYLE mocap retarget is the standard for all motion, with realistic body proportions and the castaway rags.
- **M's approved idle:** `idle_sway` (PR 84; M called it "perfect"). The sway pivots at the ankles, the hips lead, the chest lags, and the feet don't move. Every stance should feel this alive.
- **M's approved holds (2026-12-26):** the six weapon setups in stand, walk and run, as built on `main` (`tools/animation/hold_spec.py` and the kits). Skills start from these poses and come back to them.
- **The two-handed axe:** across the chest, rising to the hero's right at about 45°. The head sits above and outside the right shoulder, level with the top of the hero's head. The butt is near the ground and the edge faces forward. It is two-handed on every frame.
- **The staff is a one-handed carry.** It takes two hands only when casting (M, 2026-12-26). When moving it is held upright in the main hand by the side (`docs/animation/weapon-handling.md`). It is not one of the two-handed weapons that director-animation-review line 3 covers. If a skill uses the two-handed quarterstaff guard, that skill must keep both hands on the staff for its whole guard.
- **M's grip rule (2026-12-21, 08:20 and 15:09 UK):** the handle sits in the palm, the fingers wrap round it, and the thumb closes over the fingers. The wrist stays locked in line with the forearm, and the weapon turns with the hand.
- **Real-world motion:** a person carrying a long axe or a polearm keeps both hands on it and lets the hips and shoulders counter-rotate when walking. Nobody carries a long pole flat through their own hip.
- **Shipped-game principle, described in words:** in the best ARPGs the stance alone tells you the weapon and the class from across the screen, at a tiny size and from above. So the silhouette at the game camera matters more than close-up detail (charter principle 2: players react to what they see).
- **Both control schemes (M, 2026-12-21, 08:22 UK):** WASD with mouse aim and point-and-click are built separately, each to full quality. Holds, turns and stops must look right under both.
- **Sound follows the motion (M, 2026-12-21, 07:15 UK):** footsteps, cloth, weapon whooshes and mob voices fire from markers in the clips (#120, #121), so every new clip carries its sound markers.

### Numbers, and where they live

- **Rules:** the hold rules doc M approved ([claude.ai doc](https://claude.ai/artifact/W7zHzrVJiJyGv1KAHpXGgK)) holds the prose and references. Its checkable ranges live in the repo in `tools/animation/hold_spec.json`, and that file is the copy agents and CI use. This note quotes no second set of numbers.
- **Scorer:** `tools/animation/hold_checks.py GLB` scores an exported glb against `hold_spec.json`. The last full source build, PR 54 at 3ecb56b on 26 Dec, scored 127 of 138 rows. The misses are tracked in #194 and #89.
- **Wrists and grips:** `tools/animation/joint_limits.json` is the one place for these limits, and `tools/animation/clip_checks.py GLB` (plain Python) fails a clip past any of them:
  - 10° of flexion or deviation for a hand holding a weapon, shield or focus in a hold clip;
  - 70° for any other wrist;
  - 2 cm from the palm's skin to what the hand holds, for every hand that holds it at that moment;
  - a collarbone that turns at least 5° in a clip where its hand rises above it.

  A fist's handle also lies no more than 25° (plus 3° of measuring error) off the knuckle line (`grip_math.py`). The shipped clips that miss a limit are named in `tools/animation/known_failures.json`, each with its issue, and may not get worse.
- **Kit hands in game:** `tests/unit/test_weapon_grips.gd` checks the palm gap, the knuckle angle ≤ 27°, the wrist ≤ 10° and the one-frame turn in the game kits.
- **Clipping:** `tools/animation/clip_clearance.py` checks that no weapon or arm goes through the body.

## What we've seen go wrong (don't repeat)

- A two-handed weapon in one hand, with the free hand raised in front (M, 20 Dec).
- A haft running through the hip, belt or shin. A weapon hanging from the fingertips. Open palms beside a weapon.
- Fighting crouches used as a "stand".
- A strike's hit landing while the weapon is still behind the shoulder.
- A two-handed axe held high like a hoe, out of proportion to the hero (M, 21 Dec).
- Straightening a wrist by flattening the weapon. The weapon must keep its angle by turning in the fist, and the fist must stay closed.
- Two PRs building different versions of the same hold.
- Judging by eye alone. Measure first, then look at the game camera with the hero turned 90°.
- Testing hair, cloth or gear on a body in its rest pose. The hero's head and hips move with every step, so test it with the run playing, in every direction, at 60 Hz and faster (#375).
- Polishing what already works while the main gap stays open.
- Gear pictures that show the two-handed axe in one hand. Use the approved hold in every render, also when the picture is about something else.

## Open questions for M

- PROPOSED, not decided: bosses tuned so a new player wins in about three tries.
- Waiting for M: how the axe swing feels (#312).
- Still with M: switching the repo's default branch to `main`, so "Closes #N" closes issues.
- PROPOSED, M can reverse it: spell damage on Mage gear is halved (#370).
- Decided 2026-12-28 (#259): a damage type needs 20% of a hit to trigger its effect; only heavy attacks freeze the hero, for 0.75 s; Blind means 20% less damage dealt.
- Decided 2026-12-20: minimum spec RTX 2060-class, 16 GB, 60 fps at 1080p with a screen full of mobs (#86).
