# Spec 0003: Combat feel targets

Issue: #35 (input matches output), feeds #3, #4, #5, #17, #22, #24 · Owner: Design (targets), Gameplay (engine and input), QA (checks), Art and Audio (presentation), World & Levels (reacting surfaces) · Status: PROPOSED by Design; dodge-cancel rule decided by M on 2026-12-19; axe range 2.5 m decided by M on 2026-12-20. The 120 Hz tick is not on `main` yet (#85); the minimum-spec frame rate is PLACEHOLDER (#86)

Research behind these numbers: [docs/design/research/combat-feel.md](../research/combat-feel.md).

## Goal

M, 2026-12-19: "No stutter, fluid action. Combat should feel like the player is in control and absorbed into the game." Target: play like an action RPG built for the mouse (Diablo 3 style), feel as snappy as a top-down MOBA hero (League of Legends style), and let the world react to the fight the way Magicka's elements do, without changing the combat numbers.

This spec sets the rules that every combat spec (0001, 0002, and the dodge, skill and mob specs to come) must meet. It holds no tempo numbers (attack times, kill times, pack sizes). M parked those for the later tempo pass; the reference ranges at the end are input for that pass, not targets.

## The five feel pillars

1. **Instant.** Every press shows a change on the next rendered frame. Nothing waits for an animation to "get ready".
2. **Never stuck.** Every state has a way out. The player can always move, dodge or change their mind within a short, known window.
3. **What you see is what hits.** The swing trail, the arrow and the burst ring are the exact shape and moment of the damage. No hidden hitboxes, no late damage.
4. **Smooth, every frame.** No hitches, no jitter, no frame spikes when a new effect appears for the first time.
5. **The world reacts.** Fire burns brush, lightning crackles over water, frost skins puddles with ice. It is all looks and sound: the world never changes damage or status effects (M, 2026-12-20).

## Rules

### 1. Frame budget and smoothness (Gameplay, project settings)

- **Physics at 120 ticks per second with physics interpolation on.** Interpolation removes the jitter that 60 Hz physics shows on 120 Hz and 144 Hz monitors. The faster tick wins back the latency that interpolation adds (Godot docs, "Fixing jitter, stutter and input lag"). Specs 0001 and 0002 state their tolerances as ± 1 physics tick and give tick counts at both 60 and 120 Hz. **Migration (#85, owner Gameplay):** `main` still runs at the default 60 Hz and three test files hard-code 1/60. The switch to 120 Hz and the change that makes every test read `Engine.physics_ticks_per_second` (or run at both rates, as Gameplay PR #44 already does) land in one PR, so the suite never runs half-migrated.
- **Logic budget: one physics tick.** An attack, skill, dodge, move or facing change starts on the tick that reads the input, or the next one (8.3 ms at 120 Hz). This tightens #35's one-frame-at-60-Hz budget without changing its wording.
- **End to end, press to pixels:** at most 50 ms on a 60 Hz screen with V-Sync on, at most 30 ms on a 144 Hz screen. QA measures it by hand (below).
- **Frame pacing:** on the reference PC (RTX 3080 Ti) the game holds 144 fps in the 40-mob stress fight (PROPOSED, 2026-12-21: the target and its 1% low measure), measured with the frame cap and V-Sync off: the 1% low is at least 144 fps, so the 99th-percentile frame time is at most 6.94 ms. On the test floor, on the reference PC, no frame takes longer than 16.7 ms (one frame at 60 fps), judged on the single worst frame, not an average. **Recorded scenarios** (so two testers record the same thing): *test-floor run*, a 60 s scripted run on the test floor with one chaser (a bot circles it and holds attack), recording from 2 s after the load screen closes; *stress fight*, 40 chasers spawned in a ring 10 m around the hero, the same bot, 60 s, recording from 2 s after the load screen closes. During combat, no frame takes more than twice the median frame time either, which catches spikes on a fast machine where 16.7 ms is easy. PLACEHOLDER (#86): on the minimum spec it holds 60 fps with a 1% low of at least 50 fps, once M agrees what the minimum PC is.
- **No first-time stutter.** Every material, particle effect and shader that a zone or the test floor can show is compiled while the level loads. Spawn each VFX once behind the loading screen and use Godot's pipeline precompilation for Forward+. The first cast of every skill produces no frame longer than any other frame is allowed to be: 16.7 ms, one frame at the 60 fps floor that every machine must hold. The reference PC's 144 fps pacing is checked separately by the stress-fight lines; a first cast is not held to 6.94 ms. A hitch on the first effect is a bug, not a warm-up cost.
- **No spawning on the hit frame.** Projectiles, damage numbers, hit VFX, decals and corpse effects come from pools that are filled at load. Nothing calls `instantiate()` during a fight.
- **Display defaults:** Exclusive Fullscreen and V-Sync on, with the frame rate capped just below the monitor refresh (`refresh - refresh * refresh / 3600`, for example 138 fps at 144 Hz). This gives near no-V-Sync latency without tearing on G-Sync and FreeSync screens. Settings (#27) adds a "Low latency" toggle that sets the swapchain image count to 2, plus a V-Sync toggle.

### 2. Input buffer (changes spec 0002)

- **Window: 0.3 s.** A press made while an action is busy fires on the first legal tick if that tick comes within 0.3 s. If it doesn't, the press is dropped. In ticks, with exactly 0.3 s counted as inside (PR #44, `basic_attack.gd`): a press up to **18 ticks at 60 Hz / 36 ticks at 120 Hz** before the first legal tick fires; a press **19 / 37 ticks** before it is dropped. This stops the "my character did three more swings after I let go" feeling. Spec 0002's "never dropped" becomes "never dropped inside the window".
- **One slot, last press wins.** A new press replaces the buffered one, except that a kept dodge has its own slot (spec 0006 rule 9) and only another dodge replaces it.
- **A new move press takes the slot.** A move key pressed after a buffered attack or skill press throws that press away, so the hero walks instead of attacking again (in recovery, the move also cancels the rest of the recovery, as in the matrix). A move key already held when the attack was pressed is not a new intent and leaves the buffered press alone (attacking while strafing). If the attack press and a new move press land on the same tick, the attack press stays buffered. In windup the matrix still applies: the move waits for contact.
- **Priority when two presses land on the same tick:** dodge, then skill, then basic attack, then movement.
- **Holding is not buffering.** A held attack or skill repeats on the tick its recovery ends (0002). Releasing the button stops the repeat at once; nothing queued is left behind.

### 3. Cancel matrix (changes spec 0002 and issue #17)

M decided on 2026-12-19 that the dodge cancels anything, including a windup, so the player is never locked in.

What each input does in each phase of the hero's current action:

| Input → / Phase ↓ | Move | Basic attack | Skill | Dodge |
| --- | --- | --- | --- | --- |
| Idle or walking | Moves | Starts | Starts | Starts |
| Windup (before contact) | Waits; buffered move starts after contact | Buffered (0.3 s) | Buffered (0.3 s) | **Cancels at once** (M, 2026-12-19) |
| Contact tick (input is read before the hit) | Waits one tick | Buffered | Buffered | **Cancels at once; no hit lands** |
| Recovery | Cancels recovery; walking starts, blend out `recovery_blend_out` | Buffered, fires when recovery ends | Cancels recovery | Cancels recovery |
| Dodge in progress | Buffered for the dodge's end | Buffered (0.3 s) | Buffered (0.3 s) | Dropped with a "not ready" cue; kept only in the last 0.3 s of the cooldown (spec 0006) |
| Hero flinch (hit by a mob) | Allowed; a flinch never roots | Allowed | Allowed | Allowed |

- **A dodge that cancels a windup** throws away the attack: no damage, no `hit_landed`, and no cooldown reduction from basic hits. A cancelled skill windup refunds its cooldown in full. Ending the action is never punished. The contact tick counts as windup for this: input is read before the attack advances, so a dodge read on that tick wins and no hit lands (PR #44, `request_dodge()`). One tick later the hit has landed and the dodge cancels recovery.
- **Walking out of a recovery is free, a faster attack is not** (PROPOSED). After a move cancels recovery, "Idle or walking" starts a skill or a dodge at once, but the next basic attack keeps its rhythm (spec 0002, "Moving never makes him attack faster").
- **Only stuns and freezes take control away** (on the hero, spec 0009: Freeze 0.75 s, only from heavy attacks, confirmed by M on 2026-12-28; Stun 0.4 s, also only from heavy attacks, PROPOSED). A plain hit makes the hero flinch visually and never locks the controls.

### 4. Aim, facing and targeting

- **Facing snaps.** When an attack or skill starts, the hero faces the aim point on that tick, with no smoothing. Smoothing (spec 0001 `turn_speed`) is only for walking.
- **Hover highlight.** The enemy under the cursor gets its outline and life bar on the same frame the cursor reaches it. The hover area is 1.3 times the enemy's collision radius, so small or fast mobs are easy to pick.
- **Melee aim lock.** For melee basics and melee skills the target is picked in this order: (1) the hovered enemy; (2) otherwise an enemy whose collision edge is within 1.0 m of the cursor's ground point (measured to the nearest point of its collision shape, as spec 0002's arc test is); (3) otherwise the nearest enemy inside a 60° cone toward the aim point and within reach + 2.0 m for strikes, or within the skill's travel distance for gap-closers (spec 0004 §2). If one is picked, facing locks to that enemy's centre on the windup's first tick and stays on it through the windup and any magnetism lunge, so the hero never lunges sideways. If none is picked, facing uses the raw cursor direction and there is no lunge. This one pick is also the target of spec 0004 §2's melee magnetism (up to 2.0 m inside the windup) and of every gap-closer (§5). Ranged attacks and spells always use the raw cursor, so a precise player stays precise.
- **Sticky click target (click-to-move scheme).** Holding left click on an enemy keeps attacking that enemy until it dies or the button is released, even if the cursor drifts off it.
- **Skill casting mode** (setting, #21): **Quick cast** is the default; the skill fires at the cursor on key press. **Cast on release** shows the range and area while the key is held and fires when it is let go. Both use the same buffer and cancel rules.

### 5. Getting into the fight (melee classes)

M wants melee to "engage up close, with skills bringing you to the mobs". Every gap-closer skill (designed in the class threads) must meet these feel rules:

- Travels 5 to 8 m in at most **0.3 s** (spec 0004 §2, PROPOSED there): **18 ticks at 60 Hz, 36 at 120 Hz**. Every gap-closer states its speed, so the check is distance / speed ≤ 0.3 s. The hero is never slower to arrive than walking would be.
- Aims at the §4 aim-lock pick (hovered, within 1.0 m of the cursor, or the 60° cone fallback) if that enemy is within the skill's travel distance; otherwise it travels its full distance toward the cursor.
- **Landing, default:** stops at the target's collision edge and never overshoots behind it. **Named exceptions** (spec 0004 §2): *Headlong* passes through enemies to its full distance; *Cutthroat Step* lands 0.5 m behind the target's far edge. A new gap-closer uses the default unless 0004 lists it as an exception.
- Deals its hit on the landing tick, with the full five-layer impact (#24), so arriving *is* the attack.
- Can be followed by any input buffered during travel, so leap, swing, swing chains without a gap.

### 6. Animation serves the input (Art, Gameplay)

- **The visual is the hit.** Each melee swing's trail is drawn along the attack's real damage shape (for example the axe's 150° arc at 2.5 m, M 2026-12-20, spec 0004 §5a). The clip is retimed so its contact marker lands on the logic contact tick (0002; spec 0004 §5a rule 5), checked by #35.
- **Weapon as part of the body.** Both hands are held to the weapon's grip points with IK through the whole clip, and the weapon's follow-through carries into the recovery, never a snap back. A bow string and a staff's head move with the release frame.
- **Attack speed scales smoothly.** Attack and cast speed scale the whole clip and all phases by the exact factor. There are no animation breakpoints where speed only changes in steps, a known pain point of older Diablo games.
- **Movement keeps feet planted.** A planted foot that slides more than `foot_slide_max` (table below) counts as an Animation bug, because it makes control feel floaty even when the logic is exact.

### 7. Reading the fight (World & Levels, Art, Audio)

- **Enemy tells.** A mob attack that can take more than 15% of the hero's life has a windup of at least 0.5 s with a visible pose and a sound. A boss attack that can take more than 30% has at least 0.8 s and a ground marker that shows its exact area. A dodge pressed when the tell starts must always be in time.
- **Hits on mobs always read.** Every hit makes a normal mob flinch visibly (#24). The flinch is visual only: it never interrupts the mob's attack unless a Stagger or Stun status says so (#22) or a Warrior's Leap lands beside it (spec 0006).
- **Kills feel big.** Overkill hits throw the body or burst it (approved gore direction). Diablo 3's designers note that exaggerated deaths were a big part of why its combat felt satisfying.
- **Screen shake has a budget.** Shake only on the events that have a kick in the hit feedback table (spec 0008): heavy hits, Stagger, Shatter, Overload, the Leap landing, big hits on the hero, and boss slams. Each shake is at most 6 px (Shatter alone 8 px, from the approved doc) and dies out in 0.15 s, and overlapping shakes never add up past 8 px. The hero never shakes the screen with light attacks.
- **The hero is always visible.** When a wall or tree hides the hero, an outline shows through.

### 8. The world reacts (World & Levels, Art, Audio)

Inspired by Magicka's element mixing, the ground and weather react to skills. This builds on M's decision that every act has reactive weather.

**M, 2026-12-20: the world reacts, but combat doesn't change.** Surfaces never change damage, status effects, movement speed or any other part of the hero's or a mob's output. A fire skill burns the brush; it does not Ignite whoever stands in it. Damage-changing interactions are removed for now.

| Surface or weather | Comes from | How it reacts (looks and sound only) |
| --- | --- | --- |
| **Wet** | Rain, shallow water, tide pools (Act 1 beach) | Lightning crackles across the water; frost leaves a skin of ice; fire hisses and leaves a 2 s steam puff. |
| **Dry brush** | Jungle undergrowth, straw, old sails | Fire catches and spreads 1 m per second for 4 s, then leaves scorched ground. |
| **Ice** | Frozen pools, caves (Act 2) | Fire melts it into puddles; heavy hits crack it. |
| **Oil** | Lamps and barrels (Act 4 city) | Fire lights it into a burning patch that burns out. |

- Reactions are for both sides' skills and never deal damage or block targeting. Steam and smoke are see-through enough that a target is always visible.
- Every surface is readable from its look and sound at the edge of the camera view (15 m), and sounds different under foot.
- Reactions come from pools like any other VFX (section 1), so a burning field never costs a frame.
- The Alpha white test floor gets one Wet puddle and one Dry brush patch so the reactions can be seen before any zone is built.

### 9. Keep the player absorbed (Gameplay UI, Art)

- The middle of the screen is for the fight. HUD panels stay at the edges; normal damage numbers are small and short-lived (crits larger, as 0002 says).
- No pop-ups, tutorials or level-up windows interrupt control during combat. They wait until the fight ends or show at the edge without taking input.

## Numbers

All values go in one `CombatFeel` resource in `data/` (or project settings where noted), so QA can assert them. Every timing in this spec, presentation timings included, is read from its named key here; tests and code never copy the number.

| Value | Target | Where |
| --- | --- | --- |
| `physics/common/physics_ticks_per_second` | 120 | Project settings |
| `physics/common/physics_interpolation` | on | Project settings |
| `logic_response_ticks` | 1 | `CombatFeel` |
| Logic response | ≤ 1 physics tick (8.3 ms) | All actions |
| Press to pixels | ≤ 50 ms at 60 Hz, ≤ 30 ms at 144 Hz | Hand-measured |
| Worst frame, test floor | ≤ 16.7 ms, single worst frame | Reference PC |
| Worst combat frame | ≤ 2 × median frame time | Stress fight |
| Stress fight 1% low (PROPOSED) | ≥ 144 fps (99th-percentile frame ≤ 6.94 ms), frame cap and V-Sync off | Reference PC, stress fight |
| Minimum-spec frame rate | 60 fps, 1% low ≥ 50 fps. PLACEHOLDER (#86) | Minimum PC, once agreed |
| First-cast frame | ≤ 16.7 ms (one frame at 60 fps) | Every skill and VFX |
| `input_buffer_time` | 0.3 s | `CombatFeel` (its one home; until `CombatFeel` exists it sits on each `AttackData`, as in PR #44, and moves in the PR that creates `CombatFeel`) |
| `hover_radius_scale` | 1.3 | `CombatFeel` |
| `melee_magnet_radius` | 1.0 m | `CombatFeel` (aim lock pick radius; also picks spec 0004's magnetism target) |
| `gap_closer_max_time` | 0.3 s (18 ticks at 60 Hz, 36 at 120 Hz) | Spec 0004 §2 owns it; class skill data is checked against it |
| `recovery_blend_out` | 0.08 s | `CombatFeel` (used by spec 0002) |
| Mob tell (> 15% life) | ≥ 0.5 s | Mob specs |
| Boss tell (> 30% life) | ≥ 0.8 s plus ground marker | Boss specs |
| `shake_max_px` / `shake_stack_cap_px` / `shake_decay` | 6 px (Shatter 8 px) / 8 px / 0.15 s | `CombatFeel` (used by spec 0008) |
| `foot_slide_max` (idles) | 0.01 m spread of a planted foot over one stance, and 0.01 m per 0.1 s for sudden jumps | Owned by the animation tools: `DRIFT_DISTANCE` and `POP_DISTANCE` in `tools/animation/motion_metrics.py` (PR 84). This row quotes them and is updated when the tool changes |
| `foot_slide_max` (walk and run) | 0.05 m per step. PLACEHOLDER (#89) until the animation tools assert a locomotion limit; then this row quotes it | Animation tools |
| `steam_puff_time` | 2.0 s | `CombatFeel` (section 8) |
| `brush_fire_spread_speed` / `brush_fire_time` | 1.0 m/s / 4.0 s | `CombatFeel` (section 8) |

## Reference ranges for the later tempo pass (not targets)

From the research, for the parked tempo pass: these games all keep a basic attack between about 0.5 and 1.0 s at the start of the game. Windup is usually around 30% of the attack (League of Legends' baseline windup share is 0.3). Most early Diablo 3 and Torchlight trash mobs die in one to three hits, so packs melt and the player keeps moving. Path of Exile 2 deliberately slows this down so each monster is an encounter. Our spec 0002 timings (0.65 to 0.85 s, windup 46 to 54%) are on the heavy side of that range; the tempo pass should look at windup share first.

## Out of scope

Tempo (attack times, kill times, pack density), class skill lists and trees, gear stats, mob rosters (other threads), the key rebinding screen (#21), sound assets.

## How to test

**Automated (QA, extends the #34 harness and #35 checks):**

- Project settings: physics ticks are 120 and physics interpolation is on. Pending #85: this check fails on `main` today and is added in the migration PR.
- For attack, skill, dodge, move and facing: the state changes on the input tick or the next one.
- Buffer: a press during recovery fires on the first legal tick; a press 18 ticks (60 Hz) / 36 ticks (120 Hz) before the first legal tick fires, and one 19 / 37 ticks before it never fires; two presses keep only the last; a kept dodge isn't replaced by an attack press.
- New move: a move press after a buffered attack press clears it and no attack starts; a move held from before the press keeps it and the attack fires on the first legal tick; press and new move on the same tick keep the press.
- Same-tick priority: dodge, skill, attack and move pressed on one tick run the dodge.
- Cancel matrix: one test per cell. A dodge cancelling a windup deals no damage, emits no `hit_landed` and refunds a skill's cooldown; a dodge read on the contact tick does the same, and one read a tick later cancels recovery after exactly one hit.
- Releasing a held attack leaves nothing queued: no attack starts after the current one.
- Facing equals the aim direction on the windup's first tick.
- Aim lock: with the enemy outside the 60° cone, an enemy whose collision edge is 1.0 m from the cursor is picked and one at 1.1 m is not; with no enemy near the cursor, the nearest enemy in the 60° cone within reach + 2.0 m is picked, and one at 31° off the aim line is not; facing equals the picked enemy's direction on every tick of the windup, lunge included; ranged attacks never lock.
- Gap-closers: every gap-closer's distance / speed is at most 0.3 s (≤ 18 ticks at 60 Hz, ≤ 36 at 120 Hz); default kinds stop at the target's edge; Headlong ends at full distance past the target; Cutthroat Step ends 0.5 m past the target's far edge.
- Frame recorder, *test-floor run* (reference PC): no frame over 16.7 ms. *Stress fight* (reference PC, frame cap and V-Sync off): 1% low at least 144 fps (99th-percentile frame ≤ 6.94 ms) and no frame over 2 × the median; no `instantiate()` calls on hit ticks (count pooled objects before and after).
- First-cast check: cast every skill once on a fresh load and record the worst frame: ≤ 16.7 ms on the reference PC (must pass); on CI, which has no GPU, the number is logged as advisory.
- Fire on Dry brush spreads at 1 m/s and stops after 4 s. Damage and status results for a hit on a Wet, burning or icy surface equal the same hit on bare floor.

**Hand measurement (QA, once per milestone):** film the mouse button and the screen with a phone at 240 fps. Count frames from the button going down to the first visible change, over 10 presses each for attack, dodge and move. Report the median in ms at 60 Hz and 144 Hz.

**Playtest additions (QA checklist #19, section 4):**

- *Mid-swing escape:* start a Warrior axe swing and press Space at once. The hero dodges straight away.
- *Let go:* mash attack five times, then let go. After the release, at most one more attack starts, and only if the last press came no more than 0.3 s before the swing in progress ended its recovery. With the 0.85 s axe swing, the hero finishes the swing in progress, plays at most one more, and stops. Check with the debug input log (press, release, attack start and end ticks per action, shown on screen or written to the console): count attack starts after the release, and compare the last press's tick with the end tick of the swing it was buffered behind.
- *Pick the small one:* click a small mob inside a group of five. The right one is hit first time, 9 out of 10 tries.
- *Leap, swing, swing:* chain a gap-closer into basic attacks with no visible pause.
- *Rain test:* fight the chaser in the Wet puddle with each class. Each skill visibly and audibly reacts with the water, and the damage numbers match the bare floor.
