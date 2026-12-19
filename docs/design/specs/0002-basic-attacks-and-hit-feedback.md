# Spec 0002: Basic attacks and hit feedback

Issue: #4 · Owner: Gameplay (attack logic), Art and Audio (presentation) · Status: proposed by Design, waiting on M's review; input buffer and dodge cancel follow spec 0003 (#48)

## Goal

Each class's basic attack for its Alpha weapon (Warrior two-handed axe, Ranger bow, Mage staff) answers the button on the next frame, lands with a clear contact moment, and makes the target react. Hitting a mob on the white test floor should feel good with no skills, no loot and no world.

## Feel

- **Responsive:** the windup starts on the physics frame that reads the input, or the next one (#35). The hero turns to the cursor on that same frame.
- **Readable contact:** one contact frame per attack. Damage, `hit_landed`, impact sound, VFX and damage number all happen on that frame.
- **Never frozen:** hit-stop is 0 ms on every hit (M, 2026-12-18). Impact comes from the five-layer recipe: white flash and squash, flinch and knockback, particles, camera kick (heavy only), sound.
- **Fluid chains:** holding the attack button repeats the attack with no gap. Moving or dodging can cut recovery short, never windup.
- **Weight per class:** the axe is slow and heavy and hits everything in front; the bow is steady and precise; the staff bolt is lighter with a small burst.

## Rules

**Phases.** Every attack has a windup (from input to contact), one contact frame, and a recovery (from contact to the end). There is no multi-frame active window in the Alpha: melee damage is applied once, on the contact frame, to every target inside the shape at that moment. Projectiles spawn on the contact frame and deal damage on the frame they touch a target.

**Input.**

- Attack is a named InputMap action (`attack_primary`, #21). In WASD + mouse aim it fires toward the cursor's ground point; in click to move, clicking an enemy walks into range first (spec 0001).
- Holding the action repeats: the next windup starts on the frame recovery ends.
- One press during windup or recovery is buffered and fires on the first legal frame. It never fires twice, and a later press replaces an earlier buffered one. Spec 0003 sets the buffer window to 0.3 s (`input_buffer_time`): a press that can't fire inside it is dropped.
- **Dodge** (#17) cancels the attack at once, in windup or recovery (M, 2026-12-19; spec 0003 cancel matrix). A dodge that cancels a windup throws the attack away: no damage, no `hit_landed`, no cooldown reduction.
- **Movement input** during recovery cancels the rest of it and the hero starts walking (animation blends out over `recovery_blend_out`, 0.08 s, in the spec 0003 `CombatFeel` resource). During windup the hero is rooted and movement input waits.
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
| Windup (contact time) | 0.40 s | 0.35 s | 0.32 s | Matches PR #32's clips |
| Recovery | 0.45 s | 0.30 s | 0.38 s | |
| Total (one attack) | 0.85 s | 0.65 s | 0.70 s | |
| Damage | 18 | 13 | 12 | Per target |
| Single-target DPS | 21.2 | 20.0 | 17.1 | Damage / total |
| Shape | 150° arc, 3.0 m | Arrow, 12 m | Bolt, 10 m, burst 1.5 m | Range to the target's edge |
| Projectile speed | n/a | 28 m/s | 18 m/s | |
| Burst damage | n/a | n/a | 50% (6) | Light weight |
| Weight | Heavy | Medium | Medium | Picks the #24 feedback row |
| Knockback | 1.0 m | 0.5 m | 0.5 m (burst 0.2 m) | Over 0.12 s, eased out; crit ×1.5 |
| Camera kick | 4 px | none | none | Heavy only |
| Hit flash | 60 ms white | 60 ms white | 60 ms white | Plus squash |
| Windup sound | heavy swing | bow draw | staff hum (new; release plays fire launch) | Starts with windup |
| Impact sound | axe hit | arrow hit | bolt hit | Transient, body and tail layers, 3 variants each |

Why these numbers: the Warrior trades a slower swing for the highest single-target DPS and hits everything in its arc, because it must stand in melee. The Ranger's DPS is close behind at a safe range. The Mage hits the hardest groups (the burst) and has the lowest single-target DPS. Balance is tuned against the test mobs in #6; a standard test mob should take about 4 s of basic attacks to kill alone.

Exact particle counts, flash curves and death reactions are in the hit feedback table (#24); this spec only picks the row.

## Out of scope

The second weapon sets (one-hand + shield, daggers, wand + focus), skills (#5), dodges (#17), damage types other than Physical and status effects (#22), attack speed and crit gear (#18), mob attacks (#6), animation and sound assets (Art, Audio).

## How to test

**Unit tests (Gameplay, `tests/unit/test_basic_attack.gd`):**

- For each class, windup starts on the input frame or the next; contact lands at windup ± 1 frame; the next attack can start at total time ± 1 frame.
- Damage, `hit_landed`, the impact sound request, VFX spawn and damage number all happen on the same physics frame.
- The axe hits every target inside 150° and 3 m and none outside, once each.
- Holding the action gives back-to-back attacks with no idle frames; a press during recovery fires once, on the first legal frame.
- Dodge and movement cancel recovery. Dodge also cancels windup on the press frame and the attack deals no damage, emits no `hit_landed` and takes nothing off cooldowns; movement during windup waits for contact.
- An arrow stops at the first enemy; a bolt bursts at max range when it hits nothing; the struck enemy is not hit twice by its own burst.
- One landed attack takes exactly 0.25 s off a skill cooldown, also when it hits five targets; a miss takes nothing.
- No frame pauses on hit (`Engine.time_scale` stays 1.0, physics frames keep advancing).

**Playtest check (QA, 2 minutes per class):** hold attack on one test mob, then on a group of five; tap attack and dodge during recovery; check every hit flashes, flinches, sounds and shows a number on the same frame.
