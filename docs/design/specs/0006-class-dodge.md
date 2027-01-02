# Spec 0006: The class dodge on Space (Leap, Dash, Blink)

Issue: #17 · Owner: Gameplay (rules), Animation (clips), Art and Audio (effects, sound), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M** below. The dodges are already playable (PR #191); this spec records the rules they follow and four changes they need.

**Decided by M:** one dodge per class on Space, 3 s cooldown (2026-12-18). Leap 5 m, half damage in the air, landing knocks small enemies back. Dash 5 m, untouchable for 0.25 s, passes through small enemies, keeps Steady Aim. Blink 6 m, untouchable during it, passes through enemies. A dodge cancels anything, wind-ups too (2026-12-19). Basic hits never shorten its cooldown (2026-12-21).

This is not the Dodge **stat**, which is a chance for a hit to miss. "Heavy" attacks ignore the stat. Nothing ignores the untouchable part of a Dash or Blink.

## Goal

Space always answers, on the next tick, and each class gets out of trouble its own way: the Warrior jumps **over** it, the Ranger slips **under** it, the Mage is simply **not there**.

**References and the qualities matched.** (1) M's rules above. (2) Spec 0003: never stuck, and what you see is what hits. (3) Genre principle: in the best isometric ARPGs a dodge is trusted because it never stops halfway, never drops you inside a monster and never eats a press. (4) The finished clips in `assets/animation/hero_dodges.glb`.

## How each one reads from the game camera (Animation, Art, Audio)

The camera shows 60 px per metre at 1080p, and a metre of height is 49 px. "Today" is measured on the hero's bones in the running game at 60 Hz.

| | Leap | Dash | Blink |
| --- | --- | --- | --- |
| In one look | A heavy man clears a body | A low streak | Gone, then there |
| Outline | Up, then a deep crouch | Low the whole way | Folds down, vanishes, unfolds |
| Must be true | Hips at least **0.40 m** above standing at the top (20 px); both feet at least 0.5 m up at the same moment | Head at least 0.35 m below standing by the middle, and it stays down until the feet plant | Head at least 0.30 m down before he vanishes. Never drawn between the two places |
| Today | Hips **+0.20 m (10 px): too flat**, reads as a long stride. Feet 0.55 m: passes | 0.42 m: passes | 0.39 m: passes |
| Ground cue | Shadow stays on the floor and leaves the feet; dust ring and cracks on landing | Scuff where the front foot plants; after-image only while untouchable | Rune sparks at both ends, none on the way |
| Sound | Grunt, whoosh, heavy thud | Cloth swish | Reversed whoosh, then a cold chime |
| Camera | 5 px kick down on landing | none | none |

A real jump that stays up 0.435 s rises about 0.23 m (g × t² ÷ 8), so today's clip is honest physics. At this camera it is too small to see, so the Leap needs a slightly heroic arc. The time in the air does not change.

## Rules

1. **Starting.** The dodge starts on the tick that reads the press, tick 1, and cancels what the hero is doing (spec 0003 §3). Only being stunned, frozen or dead prevents it.
2. **Direction.** WASD: the held movement keys, or the cursor when none is held. Click to move: the cursor. The full distance, except where rules 4 to 6 change it, and never "as far as the cursor", so the same press gives the same move.
   - **Which way he faces (PROPOSED, built in #322).** With mouse aim, a Leap or Dash more than **105 degrees** off the way he faces at the press goes **backward**: he pushes himself away and keeps his face to the enemy, turning with the cursor on the way. It is the same line as for running backward. Up to 105 degrees he turns into the dodge. In click to move he always goes toward the cursor, so never backward. Blink always turns, because nobody sees it. A backward dodge has the distance, protection, landing and ticks of the forward one, so no other rule here asks which one it was.
3. **Being hit.** Dash and Blink: a hit in the untouchable time does nothing at all. Leap: hits between take-off and landing do half damage; in the 0.115 s before take-off they do full damage. A hit never stops a dodge; only death does. A Bleed or Ignite already on the hero keeps ticking unchanged through all three.
4. **Passing through.** Dash and Leap pass enemies whose body radius is at most 1.0 m (chaser 0.4, Each-uisce 0.55, Shellback Crab 0.9) and stop at the edge of anything bigger, such as a boss. Blink passes everything. **No enemy is pushed, carried or lifted because a hero went through it.** It may still turn to face him. (**M**: Dash passes small enemies, Blink passes enemies. That Leap passes them too, and the 1.0 m line, are PROPOSED, so that a crab never boxes a hero in.)
5. **Walls** stop all three. A Dash or Leap that meets one at an angle slides along it. A Blink stops where it meets the wall. Past a ledge, a Blink lands on the lower ground if a walk that steep could lead there; otherwise it goes its full distance level with the ledge, and the hero falls.
6. **Never ends inside an enemy.** If the end point would overlap a body, the dodge is made longer or shorter, whichever is the smaller change (longer if equal), until the two just touch. A spot counts only if it is clear of every body and wall and no wall stands on the way. If neither spot counts, use the nearest clear spot back along the path, or the start. Only the distance changes, never the time. Blink decides on the tick it jumps, Dash and Leap on the press. If a wall slide or a moving enemy still leaves him overlapping, he steps out the shortest way at 6 m/s once control is back, and the enemy is not moved. The same goes without a dodge: an enemy that a spawn, a push or a fall puts more than 0.1 m inside him is passed and he steps out, and **nothing ever throws him** (PROPOSED, built in #354).
7. **Leap's landing.** On the landing tick, every normal mob whose edge is within 1.8 m of the hero is pushed 1.0 m straight away from him and **breaks off its attack**, wind-up included. A mob exactly under him is pushed along the Leap. The hero is 4.8 m into a 5 m Leap at that moment. The mob flinches for its normal flinch time. This is the one exception to "a wind-up holds its ground" (spec 0002). No damage, no Stagger points. Bruisers (the crab), elites (the Each-uisce) and bosses stand firm. Exception: the Netmender's Hauberk pulls instead ([0017](0017-unique-items.md), PROPOSED).
8. **Afterwards.** Control returns on the tick in the table. Held keys move the hero from that tick, starting from zero speed. An attack or skill pressed in the last 0.3 s of the dodge fires then (spec 0003 §2).
9. **Cooldown.** 3 s from the press. A press in its last 0.3 s is kept and fires on the tick the dodge is ready, in the direction held **on that tick**. An earlier press is dropped, and the cooldown icon flashes with a dull click, so the press still gets an answer. A kept dodge has its own slot: attacks still start meanwhile, and the dodge cancels them when it fires. Death clears it.
10. **Leap keeps up with fast heroes.** Leap plays `speed ÷ 6 m/s` times faster, between 1× and 1.5×, its half-damage time included. The speed is read on the press. Dash and Blink are far faster than any run and never change.

## Numbers

Distances and cooldowns live in `data/dodges/*.tres`, moments in `hero_dodges.clips.json`. A moment falls on tick `ceil(seconds × rate − 0.001)`, worked out from the exact time: Blink's are 1/6 s and 4/15 s, and the rounded 0.167 and 0.267 would come a tick late.

| | Leap | Dash | Blink |
| --- | --- | --- | --- |
| Distance | 5 m (**M**) | 5 m (**M**) | 6 m (**M**) |
| Protection | Half damage, 0.115 to 0.55 s | Untouchable, 0 to 0.25 s | Untouchable, 0 to 1/6 s (0.167) |
| Same, first unprotected tick at 60 / 120 Hz | 33 / 66 (protected from 7 / 14) | 15 / 30 | 10 / 20 |
| Moves | From the press | From the press | All at once on tick 9 / 18 |
| Control returns | 0.63 s, tick 38 / 76 | 0.34 s, tick 21 / 41 | 4/15 s (0.267), tick 16 / 32 |
| Ready again | tick 181 / 361 | same | same |
| Landing | 1.8 m to the edge, 1.0 m push | none | none |

New values for `data/`: `pass_radius_max` 1.0 m, `cooldown_buffer` 0.3 s (the same value as `input_buffer_time`), `speed_scale_max` 1.5 (Leap only).

**Worked examples.**

- *Blink onto a crab* (hero 0.4 + crab 0.9 = 1.3 m apart). Crab's middle 5.6 m away: 0.9 m longer or 1.7 m shorter, so the Blink goes 6.9 m. Crab's middle 6.4 m away: 1.7 m longer or 0.9 m shorter, so 5.1 m. With one crab and both spots clear, the change is never more than 1.3 m.
- *Kept press* at 60 Hz: ready on tick 181. A press on tick 163 (18 ticks early) fires on 181. A press on tick 162 is dropped.
- *Leap and speed.* Without rule 10, a hero running faster than 5 ÷ 0.63 = 7.9 m/s (+32%) is slower when he Leaps.

| Move speed | Leap takes | Control tick 60 / 120 Hz | Average speed |
| --- | --- | --- | --- |
| 6.0 m/s (base) | 0.63 s | 38 / 76 | 7.9 m/s |
| 7.5 m/s (best boots, +25%) | 0.504 s | 31 / 61 | 9.9 m/s |
| 9.0 m/s (the cap, +50%) | 0.42 s | 26 / 51 | 11.9 m/s |

## Can you always get out?

Measured in the game (`main` at c60b833, 27 Dec 2026; scripts in the project files, `design/dodge_probe/`). A mob winds up on a standing hero, who presses as late as possible. Each cell is the **latest press that takes no damage**, in ticks before the blow at 60 / 120 Hz, then in seconds. "Same tick" means that a press read on the blow's own tick still saves him, because the hero's input runs before the mobs.

| Attack (warning, distance between middles) | Walk away | Walk sideways | Leap away | Leap sideways | Leap over it | Dash or Blink, any way |
| --- | --- | --- | --- | --- | --- | --- |
| Chaser swing (0.6 s, 1.5 m) | 17 / 34, 0.28 s | 18 / 36, 0.30 s | 9 / 17, 0.15 s | 9 / 18, 0.15 s | 9 / 19, 0.16 s | Same tick |
| Each-uisce ring (1.0 s, 2.0 m) | 9 / 18, 0.15 s | 16 / 31, 0.26 s | 4 / 7, 0.06 s | 8 / 15, 0.13 s | 16 / 32, 0.27 s | Same tick |
| Crab ring (0.9 s, 1.9 m) | 15 / 30, 0.25 s | 17 / 34, 0.28 s | 7 / 14, 0.12 s | 8 / 16, 0.13 s | 12 / 23, 0.20 s | Same tick |

Leaping over a mob costs half damage when pressed between 0.10 s before the blow and the number shown. The Leap and Dash over a chaser were measured with rule 4 fixed; today both are hit. The chaser's row is spec 0007's, for the circle it locks (#12).

- **Spec 0003's promise holds.** With its shortest allowed warning, 0.5 s, a Leap away or sideways may be pressed 0.13 s before the blow, which leaves 0.37 s to react. A typical reaction to something you see is about 0.25 s.
- **Leaping over is a choice, not an escape:** at up to 0.27 s it leaves too little time against the shortest warnings, so no attack may leave "over the mob" as the only way out.
- **Dash and Blink forgive a late press, Leap does not.** In return the Warrior gets the shove, half damage in the air and the best Armor.

## What must change in the game

Tracked in #217 (Gameplay) and #218 (Animation, the Leap's height).

| # | Today, measured | Rule | Fix |
| --- | --- | --- | --- |
| 1 | A Dash or Leap through a chaser **carries it along 4.4 m**, still winding up, and its blow lands on the hero. Only the hero ignores the mob; the mob still collides with the hero | 4 | Neither may collide with the other during a dodge |
| 2 | A Blink that ends on a mob's middle **lifts the mob 1.8 m, onto the hero's head**. Standing in a crab's middle, he took 0 blows in 6 s | 6 | Choose the end point |
| 3 | 12 Leaps into a pack of five: 60 chasers near the landings, **60 winding up, 0 shoved**. So the landing M asked for never happens | 7 | Break the wind-up, then push |
| 4 | A press one tick before the cooldown ends is lost without a sign | 9 | Keep it for 0.3 s |

**Why rule 7 is safe.** With it, the same 12 Leaps shove 60 of 60, and the pack lands 41 blows in the second after landing instead of 58 (−29%). It does not make standing still safe, since the Leap always moves him 5 m once every 3 s. In 30 s among six chasers, a Warrior who keeps leaping across them takes 33 blows without the rule and 38 to 40 with it: no gain from repeating it. In these tests rule 4 was already fixed, and nobody could die.

## Out of scope

Tempo (#67), tree upgrades to the dodge, Steady Aim's own rules (`docs/design/skills/ranger.md`), gap-closer skills (spec 0004), jumping gaps, a second charge.

## How to test

Automatic, at 60 and 120 Hz, in both control schemes. `test_player_dodge.gd` already covers distance, control ticks, protection, cancelling and Blink's drawing.

- **Pass through (new):** each dodge through a chaser 1.5 m away that is winding up. The chaser's position changes by less than 0.01 m, the hero covers his full distance within 0.02 m, and he takes no damage when he presses on the wind-up's first tick. Leap, Dash and Blink through a crab: the same.
- **Too big (new):** a body of radius 1.1 m stops a Dash and a Leap at its edge (± 0.05 m). Blink passes it.
- **Clear end (new):** each dodge aimed at a chaser, an Each-uisce and a crab, with the middle at the full distance and 0.5 m and 1.0 m nearer, farther and to the side. The mobs have move speed 0 and do not attack. On the tick control returns, the two bodies do not overlap (0.01 m) and the mob has not moved, up included (after a Leap, a chaser may have been pushed by rule 7). The two crab examples above end at 6.9 and 5.1 m (± 0.02 m).
- **Landing (new):** a chaser 1.2 m from the landing point, winding up, is pushed 1.0 m (± 0.05 m) and that wind-up's blow never lands. A bruiser there neither moves nor stops. This replaces `test_leap_rocks_but_does_not_shove_a_chaser_that_is_winding_up`, whose rule changes here.
- **Backward (#322):** with mouse aim, a Leap and a Dash at 100 degrees off his facing go forward and at 110 go backward; click to move and Blink never do. Forward and backward give the same place on every tick, the same protected ticks and the same control tick. On the way back his chest stays toward the aim.
- **Overlap (#354):** a dummy, a chaser and a crab each inside a standing hero for one tick: 1 s later he is less than 1 m away and was never faster than he runs. All three left inside him for 1 s: less than 3 m away and on the floor.
- **Kept press (new):** a press 18 / 36 ticks before ready fires on tick 181 / 361, along the keys held on that tick. One 19 / 37 ticks before never fires, and it emits the "not ready" signal once.
- **Fast Leap (new):** at +25% and +50% speed control returns on the ticks in the table, and at −50% it is still 38 / 76.
- **Late press (new):** for every cell in "Can you always get out?", from the stated distance: pressed 2 ticks earlier than the number, no damage; for the Walk and Leap cells, pressed 2 ticks later, he is hit. Dash and Blink pressed on the blow's own tick take nothing.
- **Clip check (Animation, new):** the "Must be true" row, measured on the bones in the game. Leap fails it today.

**Playtest (two minutes a class):** dodge out of a chaser's swing ten times, then into a pack of five ten times. Nothing is dragged, nobody ends up inside a monster, and no press feels ignored. With the sound off and the screen at arm's length, a person who has not seen the game can tell the three dodges apart.
