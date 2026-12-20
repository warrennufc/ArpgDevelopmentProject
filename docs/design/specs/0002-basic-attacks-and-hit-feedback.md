# Spec 0002: Basic attacks and hit feedback

Issue: #4 · Owner: Gameplay (attack logic), Art and Audio (presentation) · Status: PROPOSED by Design, waiting on M's review. Input buffer and dodge cancel follow spec 0003 (#48). Axe range 2.5 m DECIDED by M, 2026-12-20 (spec 0004 §5a, #49). Timings are PLACEHOLDER until the tempo pass (M, 2026-12-18; #67). Phase machine built in Gameplay PR #44

## Goal

Each class's basic attack for its Alpha weapon (Warrior two-handed axe, Ranger bow, Mage staff) answers the button on the next frame, lands with a clear contact moment, and makes the target react. Hitting a mob on the white test floor should feel good with no skills, no loot and no world.

## Feel

- **Responsive:** the windup starts on the physics tick that reads the input, or the next one (#35). The hero turns to the cursor on that same tick.
- **Readable contact:** one contact tick per attack. Damage, `hit_landed`, impact sound, VFX and damage number all happen on that tick. (The Alpha axe keeps this single tick. Spec 0004 §3 spreads sweeps over a short window once the 3-hit combos are built; then this contact tick is the window's start, and each enemy's damage and feedback fire on the tick the blade reaches it.)
- **Never frozen:** hit-stop is 0 ms on every hit (M, 2026-12-18). Impact comes from the five-layer recipe: white flash and squash, flinch and knockback, particles, camera kick (heavy only), sound.
- **Fluid chains:** holding the attack button repeats the attack with no gap. A dodge cancels the attack at once, in windup or recovery (M, 2026-12-19). Moving cuts recovery short; during windup it waits for contact.
- **Weight per class:** the axe is slow and heavy and hits everything in front; the bow is steady and precise; the staff bolt is lighter with a small burst.

## Rules

**Phases.** Every attack has a windup (from input to contact), one contact tick, and a recovery (from contact to the end). There is no multi-tick active window in the Alpha: melee damage is applied once, on the contact tick, to every target inside the shape at that moment. Projectiles spawn on the contact tick and deal damage on the tick they touch a target. A phase ends on the first physics tick whose elapsed time reaches it, counting the input tick as tick 1 (so a 0.32 s windup at 120 Hz is 38.4 ticks, contact on tick 39).

**Input.**

- Attack is a named InputMap action (`attack_primary`, #21). In WASD + mouse aim it fires toward the cursor's ground point; in click to move, clicking an enemy walks into range first (spec 0001).
- Holding the action repeats: the next windup starts on the tick recovery ends.
- One press during windup or recovery is buffered and fires on the first legal tick. It never fires twice, and a later press replaces an earlier buffered one. Spec 0003 sets the buffer window to 0.3 s (`input_buffer_time`): a press that can't fire inside it is dropped. The value has one home, spec 0003's `CombatFeel` resource; until `CombatFeel` exists it sits on each `AttackData` (as in PR #44), and the PR that creates `CombatFeel` moves it there.
- **Dodge** (#17) cancels the attack at once, in windup or recovery (M, 2026-12-19; spec 0003 cancel matrix). A dodge that cancels a windup throws the attack away: no damage, no `hit_landed`, no cooldown reduction.
- **Movement input** during recovery cancels the rest of it and the hero starts walking (animation blends out over `recovery_blend_out`, 0.08 s, in the spec 0003 `CombatFeel` resource). During windup the hero is rooted and movement input waits. The one exception is spec 0004 §2's melee magnetism, which carries the Warrior up to 2.0 m toward its target inside the windup, without changing the windup time.
- **A new move press clears a buffered attack** (spec 0003 §2, one slot, last press wins). A move key pressed after the buffered attack press cancels recovery, as above, and throws the buffered press away, so the hero walks instead of swinging again. A move key that was already held when the attack was pressed (attacking while strafing) is not a new intent: the buffered attack still fires. When the attack press and a new move press land on the same tick, the attack press stays buffered.
- A skill (#5) pressed during recovery cancels it like a dodge.

**Hits.**

- Damage type is Physical for all three Alpha basics (Fire for the staff waits for the Mage trees). Damage then goes through Armor and Dodge (#22).
- Crit: base 5% chance, 150% damage, larger yellow number. Crit and secondary stats come from #7 and #18 later.
- Each attack that lands at least one hit takes 0.25 s off every skill cooldown, once per attack however many targets it hits.
- Knockback pushes the target directly away from the hero; it never pulls and never pushes through walls. A dead target is not knocked back; it plays its death reaction (#24).

**Projectiles.** Fly straight and level at chest height (1.2 m) from the weapon socket toward the aim point, continuing past it to max range. An arrow stops on the first enemy it touches and disappears at max range. A staff bolt bursts on the first enemy or at max range; the burst hits every enemy in its radius, and the struck enemy takes only the full hit, not both.

**Player hit.** When a mob hits the hero: red screen-edge flash for 0.15 s, the hero flinches, no damage number.

## Numbers

Values live in one `AttackData` resource per attack in `data/skills/` (the `SkillFx` resources from PR #32 hold presentation; their `contact_time` and `total_time` must equal these). Attack speed bonuses later scale all phases together.

| Value | Warrior axe | Ranger bow | Mage staff | Notes |
| --- | --- | --- | --- | --- |
| Windup (contact time) | 0.40 s | 0.35 s | 0.32 s | PLACEHOLDER (#67). Clips are retimed to these (spec 0004 §5a rule 5) |
| Recovery | 0.45 s | 0.30 s | 0.38 s | PLACEHOLDER (#67) |
| Total (one attack) | 0.85 s | 0.65 s | 0.70 s | PLACEHOLDER (#67) |
| Contact tick at 60 / 120 Hz | 24 / 48 | 21 / 42 | 20 / 39 | Input tick = 1 |
| End tick at 60 / 120 Hz | 51 / 102 | 39 / 78 | 42 / 84 | Next attack can start here |
| Damage | 18 | 13 | 12 | Per target |
| Single-target DPS | 21.2 | 20.0 | 17.1 | Damage / total |
| Shape | 150° arc, 2.5 m (M, 2026-12-20) | Arrow, 12 m | Bolt, 10 m, burst 1.5 m | Range to the target's edge |
| Projectile speed | n/a | 28 m/s | 18 m/s | |
| Burst damage | n/a | n/a | 50% (6) | Light weight |
| Weight | Heavy | Medium | Medium | Picks the #24 feedback row |
| Knockback | 1.0 m | 0.5 m | 0.5 m (burst 0.2 m) | Over 0.12 s, eased out; crit ×1.5 |
| Camera kick | 4 px | none | none | Heavy only |
| Hit flash | 60 ms white | 60 ms white | 60 ms white | Plus squash |
| Windup sound | heavy swing | bow draw | staff hum (new; release plays fire launch) | Starts with windup |
| Impact sound | axe hit | arrow hit | bolt hit | Transient, body and tail layers, 3 variants each |

Why these numbers: range does not enter DPS, so cutting the axe from 3.0 m to 2.5 m leaves every DPS figure unchanged; the Warrior makes up the 0.5 m with melee magnetism (reach + 2.0 m, spec 0004 §2). The Warrior trades a slower swing for the highest single-target DPS and hits everything in its arc, because it must stand in melee. The Ranger's DPS is close behind at a safe range. The Mage hits the hardest groups (the burst) and has the lowest single-target DPS. Balance is tuned against the test mobs in #6; a standard test mob should take about 4 s of basic attacks to kill alone.

Exact particle counts, flash curves and death reactions are in the hit feedback table (#24); this spec only picks the row.

## Out of scope

The second weapon sets (one-hand + shield, daggers, wand + focus), skills (#5), dodges (#17), damage types other than Physical and status effects (#22), attack speed and crit gear (#18), mob attacks (#6), animation and sound assets (Art, Audio).

## How to test

**Unit tests (Gameplay, `tests/unit/test_basic_attack.gd`):**

- For each class, at both 60 and 120 Hz: windup starts on the input tick or the next; contact lands on the contact tick in the table ± 1 physics tick; the next attack can start on the end tick ± 1 physics tick. Tests read the windup and recovery from the `AttackData` files, not from literals, so a tempo change does not need a test edit. Exactly one data-match test (PR #44's `test_data_matches_spec_table`) asserts that every `AttackData` value equals this table, so a file that drifts from the spec fails CI in one place.
- Damage, `hit_landed`, the impact sound request, VFX spawn and damage number all happen on the same physics tick.
- The axe hits every target inside 150° and 2.5 m and none outside, once each (measured from the hero's centre to the nearest point of the target's collision shape, and from the aim line to that point: a target whose near edge is at 2.45 m and 74° is hit; at 2.55 m or 76° it is not).
- Holding the action gives back-to-back attacks with no idle ticks; a press during recovery fires once, on the first legal tick.
- Dodge and movement cancel recovery. Dodge also cancels windup on the press tick and the attack deals no damage, emits no `hit_landed` and takes nothing off cooldowns; movement during windup waits for contact.
- A new move press after a buffered attack press clears it; a move held from before the press keeps it; press and new move on the same tick keep the press.
- An arrow stops at the first enemy; a bolt bursts at max range when it hits nothing; the struck enemy is not hit twice by its own burst.
- One landed attack takes exactly 0.25 s off a skill cooldown, also when it hits five targets; a miss takes nothing.
- No tick pauses on hit (`Engine.time_scale` stays 1.0, physics ticks keep advancing).

**Which issue covers each test line.** Gameplay PR #44 (first slice of #11) covers phases and tick timing, holding, the buffered press, the 0.3 s buffer (#68), dodge and move cancels, the new-move rule and `Engine.time_scale`. Still open, so QA checks them in later PRs:

| Test line | Owner |
| --- | --- |
| Damage, `hit_landed`, sound, VFX and number on one tick | #11 (next slice: hits and `HitFeedback`), with the feedback rows from #24 |
| Axe arc in and out at 2.5 m and 150° | #11 (hits slice) |
| Arrow stops at first enemy; bolt burst rules | #11 (projectiles slice) |
| 0.25 s off skill cooldowns per landed attack | #5 (starter skills bring the first cooldowns) |

**Playtest check (QA, 2 minutes per class):** hold attack on one test mob, then on a group of five; tap attack and dodge during recovery; check every hit flashes, flinches, sounds and shows a number on the same rendered frame (a slow-motion screen recording shows all four together).
