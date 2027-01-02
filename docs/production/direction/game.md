# Game direction

Owner: Game Director ([charter](../../departments/game-director.md)). Updated 2027-01-02. Any idea here that M has not decided is marked PROPOSED. M's direction always wins.

## Current priority

**Keep moving the art and the animation towards Diablo 3, and lay the interface out around Diablo 4's.** M asked for the first on 2027-01-01 (19:18 UTC), saw the first step that evening, and answered at 22:24 UTC: keep it going, and design the UI around Diablo 4's. Both are newer than the style choices of 18 and 19 December. M's order has not changed (2026-12-19): (1) character animation and motion, (2) character modelling that fits it, (3) better gear, (4) game fundamentals. Level work runs beside it and never touches player, combat or animation code. Story content stays on hold.

How we read M's words, until M says otherwise:
- **Diablo 3 and 4 are style references for original work.** Study their pictures, footage and talks for principles. Never extract, trace or copy models, textures, animation data, characters, interface art or logos.
- **Two threads own the big steps.** "Game Design - Move art and animation towards Diablo 3" owns the painted picture, the two-handed axe's basic attack, and the look of hits, deaths and dodges. "Game Design - Design the UI around Diablo 4" owns the interface. Other departments work round them and do not retune the same things.
- **Where Diablo 3's style and an older choice of M's disagree, show M both.** Two are known: realistic body proportions (19 December) against Diablo 3's larger hands, heads and weapons, and the grim palette (18 December) against its much stronger colour. Nobody changes the heroes' proportions before M has chosen.

How we got here:
1. 2026-12-20, 18:47 UK: M paused swings and skills. Every weapon first got a natural stand, walk and run hold, built to the hold rules M approved at 19:16.
2. 2026-12-21: M chose the two-handed axe carried across the chest, rising to the hero's right (10:58 UK card), in proportion to the hero (12:05), with wrists locked straight in line with the forearm and only the fingers angled (15:09).
3. 2026-12-26: M chose the one-handed axe beside the targe pointing forward with a closed fist (01:41 UK card), approved everything waiting on M including the holds (09:04), and kept the two-handed axe's edge forward (21:09). The holds landed on `main` with PR 54 (source clips and tools) and PR 32 (game kits, grip and timing tests).

Where it stands on 2027-01-02: the painted picture and a new two-handed axe attack are on `main` (#465, merged on M's choice; it replaced #312). Each zone has its own colours, the hero is always lit, and the blow lands at 0.25 s instead of 0.40 s with the whole swing still 0.85 s. Both heroes have their own run, stop, turn, dodge, hit and death clips. Three pieces of the first armour are worn in the game and the fourth is in review (#472). **The axe attack is a draft until M has judged it in play.**

Next, in order:
1. **Finish the axe attack and the fight around it.** M wants to see a whole fight (#485: hits, deaths and dodges with weight). One fault of the swing is still open: on his right the blade reaches 1.1 to 1.9 m while the damage area is 2.5 m. What the player sees and what hits must be the same. Any change to the clip needs a fresh verdict from both directors.
2. **Then the other skills, one at a time,** each on its approved hold and in the style of the axe attack once M has approved that. Until then every other swing, shot and cast clip, and the dodge clips on the class kits, are PLACEHOLDER (#55, #195).
3. **Warnings and enemies you can trust.** The red circle on raised paving (#444, built in #468) and for players without Vulkan (#479), and enemies that stand still behind a post (#438). An unseen warning is the worst fault a fight can have.
4. **Weight that holds under a hit:** the boot that sinks into the floor when a heavy hit lands on a moving hero (#449), and the creature's trunk that drops as it gathers speed (#411).
5. **The shieldmaiden, ready to be chosen (#249).** Left to do: her weapon holds on her own body (her fist closes 6 cm short of the targe's bar, #487), and the choice of hero in the game. A person has to listen to her voice first (#103).
6. Known hold gaps: knife elbows and walking targe rows (#194), and the focus hand not yet straightened (#89).

Every skill passes the director animation review before M sees it.

## What "good" looks like

### In the Diablo 3 direction (M has seen the first step and said to keep it going; the details are PROPOSED)

- **The hero, the enemies and the warnings are the brightest and sharpest things on screen.** The ground is darker, calmer and mostly one colour per area. Landmarks, signs and lamps stay below the hero in brightness unless they are a warning or a fire. His own light and the picture are set together (#452).
- **The red attack circle never loses.** Check it on the brightest fire-lit street first (Rathsolas, lower High Street), where it is weakest today, and on the lamp-lit floor of the Ember Mines. No fight's ground goes towards strong red or orange.
- **A hit never hides the next warning.** Flashes and sprays may cover the enemy that was struck, for a few frames. They may not cover an enemy beside it that is winding up, nor the hero.
- **A swing is a clear wind-up, a strike of a few frames and a held end pose,** with a trail that shows the path. The trail stops where the damage stops (2.5 m for the two-handed axe). Since #465 the axe's blow lands at 0.25 s and the arc is still 150° (spec 0002, `docs/animation/heavy-blow-timing.md`).
- **Speed never costs weight or hands.** A fast strike still starts in the feet and hips, and every line of the director animation review still holds. Hit-stop stays 0 ms, and the next input answers on the next frame.
- **Judge it by pictures at the game camera.** The outline "step" number calls a lit hero hidden when he is plain to see (#452).

### In every clip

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
- **Quiet where nothing is happening (M, 2027-01-01):** no breathing sound at all. Footsteps are soft when he runs alone and barely there with an enemy near (#460, levels confirmed by M at 19:59 UTC). The fight is what you hear.

### Numbers, and where they live

- **Rules:** the hold rules doc M approved ([claude.ai doc](https://claude.ai/artifact/W7zHzrVJiJyGv1KAHpXGgK)) holds the prose and references. Its checkable ranges live in the repo in `tools/animation/hold_spec.json`, and that file is the copy agents and CI use. This note quotes no second set of numbers.
- **Scorer:** `tools/animation/hold_checks.py GLB` scores an exported glb against `hold_spec.json`. The last full source build, PR 54 at 3ecb56b on 26 Dec, scored 127 of 138 rows. The misses are tracked in #194 and #89.
- **Wrists and grips:** `tools/animation/clip_checks.py` is the one place for these limits:
  - `HOLD_WRIST_LIMIT` 10° for a hand holding a weapon in a hold clip;
  - `WRIST_LIMIT` 70° for any other wrist;
  - `GRIP_LIMIT` 2 cm from palm skin to the handle;
  - the handle no more than 25° off the knuckle line.
- **Kit hands in game:** `tests/unit/test_weapon_grips.gd` checks the knuckle angle ≤ 27°, the wrist ≤ 10° and the one-frame turn in the game kits.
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
- Waiting for M: how the new axe attack feels in play (#465 on `main`).
- Waiting for M: realistic proportions or Diablo 3's larger hands and weapons. Recommended: keep the realistic bodies, and make the weapons and armour shapes bolder.
- Still with M: switching the repo's default branch to `main`, so "Closes #N" closes issues.
- PROPOSED, M can reverse it: spell damage on Mage gear is halved (#370).
- Decided 2027-01-01: the town smith's design (#443), saving as you enter a zone (#430), and the quieter footsteps (#460).
- Decided 2026-12-28 (#259): a damage type needs 20% of a hit to trigger its effect; only heavy attacks freeze the hero, for 0.75 s; Blind means 20% less damage dealt.
- Decided 2026-12-20: minimum spec RTX 2060-class, 16 GB, 60 fps at 1080p with a screen full of mobs (#86).
