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

**Phases.** Every attack has a windup (from input to contact), one contact tick, and a recovery (from contact to the end). There is no multi-tick active window in the Alpha: melee damage is applied once, on the contact tick, to every target inside the shape at that moment (Alpha; the swept window arrives with the combo build, spec 0004 §3). Projectiles spawn on the contact tick and deal damage on the tick they touch a target. A phase ends on the first physics tick whose elapsed time reaches it, counting the input tick as tick 1 (so a 0.32 s windup at 120 Hz is 38.4 ticks, contact on tick 39).

**Input.**

- Attack is a named InputMap action (`attack_primary`, #21). In WASD + mouse aim it fires toward the cursor's ground point; in click to move, clicking an enemy walks into range first (spec 0001).
- Holding the action repeats with a cadence of exactly one total time. The end tick is the old attack's last tick; the next attack is started on that tick but its own tick 1 is the **following** tick (PR #44, `basic_attack.gd`: "a chained attack starts counting next tick"). So the second attack's contact lands on end tick + contact tick: axe 51 + 15 = **66** at 60 Hz and 102 + 30 = **132** at 120 Hz; bow 39 + 21 = **60** / 78 + 42 = **120**; staff 42 + 20 = **62** / 84 + 39 = **123**. A buffered press that fires at the end of recovery follows the same rule.
- One press during windup or recovery is buffered and fires on the first legal tick. It never fires twice, and a later press replaces an earlier buffered one. Spec 0003 sets the buffer window to 0.3 s (`input_buffer_time`): a press that can't fire inside it is dropped. The value has one home, spec 0003's `CombatFeel` resource; until `CombatFeel` exists it sits on each `AttackData` (as in PR #44), and the PR that creates `CombatFeel` moves it there.
- **Dodge** (#17) cancels the attack at once, in windup or recovery (M, 2026-12-19; spec 0003 cancel matrix). A dodge that cancels a windup throws the attack away: no damage, no `hit_landed`, no cooldown reduction. That includes a dodge read on the contact tick itself: input is read before the attack advances, so the dodge wins and no hit lands (PR #44, `request_dodge()`). A dodge read one tick later cancels recovery, and the hit has already landed.
- **Movement input** during recovery cancels the rest of it and the hero starts walking (animation blends out over `recovery_blend_out`, 0.08 s, in the spec 0003 `CombatFeel` resource). During windup the hero is rooted and movement input waits. The one exception is spec 0004 §2's melee magnetism, which carries the Warrior up to 2.0 m toward its target inside the windup, without changing the windup time.
- **Moving never makes him attack faster** (PROPOSED, 2026-12-27). Movement ends the recovery for his feet, not for the next basic attack: that can't start until one total time after the last one started (axe 0.85 s; attack speed scales it). A press before then waits in the 0.3 s buffer as it does in recovery, and a held button starts the swing on the first legal tick. Skills never wait for this, and a dodge clears it, so nothing is locked when he comes out of one. Without this rule, tapping a movement key after every contact gives 144 axe swings a minute instead of 72 (measured on `main`, 60 Hz), which doubles the axe's damage (on paper the staff's too, and the bow's 1.8 times).
- **A new move press clears a buffered attack** (spec 0003 §2, one slot, last press wins). A move key pressed after the buffered attack press cancels recovery, as above, and throws the buffered press away, so the hero walks instead of swinging again. A move key that was already held when the attack was pressed (attacking while strafing) is not a new intent: the buffered attack still fires. When the attack press and a new move press land on the same tick, the attack press stays buffered.
- A skill (#5) pressed during recovery cancels it like a dodge.

**Hits.**

- Damage type is Physical for all three Alpha basics (Fire for the staff waits for the Mage trees). Damage then goes through Armor and Dodge (#22).
- Crit: base 5% chance, 150% damage, larger yellow number. Crit and secondary stats come from #7 and #18 later.
- Each attack that lands at least one hit takes 0.25 s off every skill cooldown, once per attack however many targets it hits.
- Knockback pushes the target directly away from the hero; it never pulls and never pushes through walls. A dead target is not knocked back; it plays its death reaction (spec 0008), which may throw the picture of the body but moves nothing that collides.
- **A wind-up holds its ground** (PROPOSED; built in PR #210). A hit on a normal mob during its attack wind-up still flashes, sounds and rocks it, but does not interrupt the attack and does not push the mob. Outside a wind-up, knockback works as above. Only Stagger, Stun, Freeze, death or a Warrior's Leap landing (spec 0006) stops an attack. Without this rule a hero who stands still and holds attack is never hit by one or three chasers, because every swing breaks every wind-up; M decided on 2026-12-26 that standing still must be punished.

**Projectiles.** Fly straight and level at chest height (1.2 m) from the weapon socket toward the aim point, continuing past it to max range. An arrow stops on the first enemy it touches and disappears at max range. A staff bolt bursts on the first enemy or at max range; the burst hits every enemy in its radius, and the struck enemy takes only the full hit, not both.

**Player hit.** When a mob hits the hero: red screen-edge flash for 0.15 s, the hero flinches, no damage number. Spec 0008 rule 7 has the full table: small, big, dodged, blocked and absorbed hits, and at most three flashes in any second.

## Numbers

Values live in one `AttackData` resource per attack in `data/skills/`, which is the only home for attack timing. The `SkillFx` resources from PR #32 hold presentation only and read their contact time from `AttackData`, never from their own constants (spec 0004 §3). Gear stores no timing: each weapon base in spec 0005's `data/items/gear_bases.json` (PR #51) names its `AttackData` file in `attack_data` (for example `res://data/skills/warrior_axe_basic.tres`), and anything that shows attack speed reads it from that file (axe: 0.85 s, or 1.18 attacks per second). PR #51's `test_weapons_read_timing_from_attack_data` fails if a base ever carries its own `attack_time`. Attack speed bonuses later scale all phases together.

| Value | Warrior axe | Ranger bow | Mage staff | Notes |
| --- | --- | --- | --- | --- |
| Windup (contact time) | 0.25 s | 0.35 s | 0.32 s | PLACEHOLDER (#67). The axe was 0.40 / 0.45 s until 1 Jan 2027: a heavy blow falls at once and is held after it (`docs/animation/heavy-blow-timing.md`). Clips are retimed to these (spec 0004 §5a rule 5) |
| Recovery | 0.60 s | 0.30 s | 0.38 s | PLACEHOLDER (#67) |
| Total (one attack) | 0.85 s | 0.65 s | 0.70 s | PLACEHOLDER (#67) |
| Contact tick at 60 / 120 Hz | 15 / 30 | 21 / 42 | 20 / 39 | Input tick = 1 |
| End tick at 60 / 120 Hz | 51 / 102 | 39 / 78 | 42 / 84 | Last tick of this attack; a chained attack's tick 1 is the next tick |
| Second attack's contact tick at 60 / 120 Hz | 66 / 132 | 60 / 120 | 62 / 123 | Held or buffered repeat: end tick + contact tick |
| Damage | 18 | 13 | 12 | Per target |
| Single-target DPS | 21.2 | 20.0 | 17.1 | Damage / total |
| Shape | 150° arc, 2.5 m (M, 2026-12-20) | Arrow, 12 m | Bolt, 10 m, burst 1.5 m | Range to the target's edge |
| Projectile speed | n/a | 28 m/s | 18 m/s | |
| Burst damage | n/a | n/a | 50% (6) | Light weight |
| Weight | Heavy | Medium | Medium | Picks the #24 feedback row |
| Knockback | 1.0 m | 0.5 m | 0.5 m (burst 0.2 m) | Over 0.12 s, eased out; crit ×1.5 |
| Camera kick | 4 px | none | none | Heavy only |
| Hit flash | 60 ms white, 0.45 | 60 ms white, 0.28 | 60 ms white, 0.28 | Strength by weight (spec 0008). Plus squash |
| Windup sound | heavy swing | bow draw | staff hum (new; release plays fire launch) | Bow draw and staff hum start with the windup. The axe whoosh starts as the blade enters its fastest arc, at least 50 ms before contact. All of them stop when a dodge cancels the windup |
| Impact sound | axe hit | arrow hit | bolt hit | Transient, body and tail layers, 3 variants each |

Why these numbers: range does not enter DPS, so cutting the axe from 3.0 m to 2.5 m leaves every DPS figure unchanged; the Warrior makes up the 0.5 m with melee magnetism (reach + 2.0 m, spec 0004 §2). The Warrior trades a slower swing for the highest single-target DPS and hits everything in its arc, because it must stand in melee. The Ranger's DPS is close behind at a safe range. The Mage hits the hardest groups (the burst) and has the lowest single-target DPS. Balance is tuned against the test mobs in #6; a standard test mob should take about 4 s of basic attacks to kill alone.

**Time to kill, PLACEHOLDER (#6 sets the chaser's life, #67 the timings).** The chaser has no life value yet, so this table shows the 4 s target at an assumed 80 life, and at 100 life to show how sensitive it is. Time to kill = (hits − 1) × total + windup, with hits = ceil(life / damage), no crits and every hit landing. Spec #6 picks the life value so all three classes land between 3.5 and 5 s. With these damage numbers that window is **73 to 84 life**: below 73 the axe kills in 4 hits (2.80 s), and from 85 the staff needs 8 hits (7 × 0.70 + 0.32 = 5.22 s). At 100 life the staff misses 5 s by 0.92 s.

| Test mob life | Warrior axe (18) | Ranger bow (13) | Mage staff (12) |
| --- | --- | --- | --- |
| 80 | 5 hits: 4 × 0.85 + 0.25 = **3.65 s** | 7 hits: 6 × 0.65 + 0.35 = **4.25 s** | 7 hits: 6 × 0.70 + 0.32 = **4.52 s** |
| 100 | 6 hits: 5 × 0.85 + 0.25 = **4.50 s** | 8 hits: 7 × 0.65 + 0.35 = **4.90 s** | 9 hits: 8 × 0.70 + 0.32 = **5.92 s** |

Particle counts, flash strengths and death reactions are in the hit feedback table ([spec 0008](0008-hit-feedback-and-deaths.md), `data/combat/hit_feedback.json`); this spec only picks the row. The table is also the home of knockback and camera kick by weight; the two rows above repeat it.

## Out of scope

The second weapon sets (one-hand + shield, daggers, wand + focus), skills (#5), dodges (#17), damage types other than Physical and status effects (#22), attack speed and crit gear (#18), mob attacks (#6), animation and sound assets (Art, Audio).

## How to test

**Unit tests (Gameplay, `tests/unit/test_basic_attack.gd`):**

- For each class, at both 60 and 120 Hz: windup starts on the input tick or the next; contact lands on the contact tick in the table ± 1 physics tick; the next attack can start on the end tick ± 1 physics tick. Tests read the windup and recovery from the `AttackData` files, not from literals, so a tempo change does not need a test edit. Exactly one data-match test (PR #44's `test_data_matches_spec_table`) asserts that every `AttackData` value equals this table, so a file that drifts from the spec fails CI in one place.
- Damage, `hit_landed`, the impact sound request, VFX spawn and damage number all happen on the same physics tick.
- The axe hits every target inside 150° and 2.5 m and none outside, once each (measured from the hero's centre to the nearest point of the target's collision shape, and from the aim line to that point: a target whose near edge is at 2.45 m and 74° is hit; at 2.55 m or 76° it is not).
- Holding the action gives back-to-back attacks with no idle ticks: the second attack's contact lands on the tick in the "Second attack's contact tick" row (± 1 physics tick) at both rates, so the cadence is exactly one total time. A press during recovery fires once, on the first legal tick.
- Dodge and movement cancel recovery. Dodge also cancels windup on the press tick and the attack deals no damage, emits no `hit_landed` and takes nothing off cooldowns; a dodge pressed on the contact tick (axe: tick 15 at 60 Hz, 30 at 120 Hz) also lands no hit, and one tick later (16 / 31) the hit has landed once; movement during windup waits for contact.
- A new move press after a buffered attack press clears it; a move held from before the press keeps it; press and new move on the same tick keep the press.
- Holding attack and tapping a movement key for one tick after every contact, for 20 s: never more swings than holding attack alone. The hero walks on that tick, and the next contact comes one total time after the last (± 1 physics tick). After a dodge, a held attack starts on the tick control returns.
- An arrow stops at the first enemy; a bolt bursts at max range when it hits nothing; the struck enemy is not hit twice by its own burst.
- One landed attack takes exactly 0.25 s off a skill cooldown, also when it hits five targets; a miss takes nothing.
- No tick pauses on hit (`Engine.time_scale` stays 1.0, physics ticks keep advancing).
- A hero stands still and holds the axe attack for 30 s on one, then three, chasers that cannot die. Each chaser lands at least 75% of the blows it lands on a hero who does nothing (measured: 17 of 21, 81%; `test_standing_still.gd`).

**Which issue covers each test line.** Gameplay PR #44 (first slice of #11) covers phases and tick timing, holding, the buffered press, the 0.3 s buffer (#68), dodge and move cancels, the new-move rule and `Engine.time_scale`. Still open, so QA checks them in later PRs:

| Test line | Owner |
| --- | --- |
| Damage, `hit_landed`, sound, VFX and number on one tick | #11 (next slice: hits and `HitFeedback`), with the feedback rows from #24 |
| Axe arc in and out at 2.5 m and 150° | #11 (hits slice) |
| Arrow stops at first enemy; bolt burst rules | #11 (projectiles slice) |
| 0.25 s off skill cooldowns per landed attack | #5 (starter skills bring the first cooldowns) |

**Playtest check (QA, 2 minutes per class):** hold attack on one test mob, then on a group of five; tap attack and dodge during recovery; check every hit flashes, flinches, sounds and shows a number on the same rendered frame (a slow-motion screen recording shows all four together).
