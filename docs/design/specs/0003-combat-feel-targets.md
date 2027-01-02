# Spec 0003: Combat feel targets

Issue: #35 (input matches output), feeds #3, #4, #5, #17, #22, #24 · Owner: Design (targets), Gameplay (engine and input), QA (checks), Art and Audio (presentation), World & Levels (reacting surfaces) · Status: PROPOSED by Design; dodge-cancel rule decided by M on 2026-12-19; axe range 2.5 m decided by M on 2026-12-20. The 120 Hz tick is on `main`; the minimum PC decided by M on 2026-12-20 (#86)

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

- **Physics at 120 ticks per second with physics interpolation on.** Interpolation removes the jitter that 60 Hz physics shows on 120 Hz and 144 Hz monitors. The faster tick wins back the latency that interpolation adds (Godot docs, "Fixing jitter, stutter and input lag"). Specs 0001 and 0002 state their tolerances as ± 1 physics tick and give tick counts at both 60 and 120 Hz. Both are on `main` (#85); tests read `Engine.physics_ticks_per_second` or run at both rates.
- **Logic budget: one physics tick.** An attack, skill, dodge, move or facing change starts on the tick that reads the input, or the next one (8.3 ms at 120 Hz). This tightens #35's one-frame-at-60-Hz budget without changing its wording.
- **End to end, press to pixels:** at most 50 ms on a 60 Hz screen with V-Sync on, at most 30 ms on a 144 Hz screen. QA measures it by hand (below).
- **Frame pacing:** on the reference PC (RTX 3080 Ti) the game holds 144 fps in the 40-mob stress fight (PROPOSED, 2026-12-21: the target and its 1% low measure), measured with the frame cap and V-Sync off: the 1% low is at least 144 fps. **1% low** means what [technical.md](../../production/direction/technical.md) says: the average of the slowest 1% of frames, here at most 6.94 ms. On the test floor, on the reference PC, no frame takes longer than 16.7 ms (one frame at 60 fps), judged on the single worst frame, not an average. **Recorded scenarios** (so two testers record the same thing): *test-floor run*, a 60 s scripted run on the test floor with one chaser (a bot circles it and holds attack), recording from 2 s after the load screen closes; *stress fight*, 40 chasers spawned in a ring 10 m around the hero, the same bot, 60 s, recording from 2 s after the load screen closes. During combat, no frame takes more than twice the median frame time either, which catches spikes on a fast machine where 16.7 ms is easy. **Minimum PC (M, 2026-12-20, #86):** an RTX 2060-class card with 16 GB of RAM holds 60 fps at 1080p in the stress fight (99th-percentile frame at most 16.7 ms), with a 1% low of at least 50 fps (the slowest 1% of frames average at most 20 ms). technical.md owns the budgets for it; nobody has measured it on such a PC yet (#242).
- **No first-time stutter.** Every material, particle effect and shader that a zone or the test floor can show is compiled while the level loads. Spawn each VFX once behind the loading screen and use Godot's pipeline precompilation for Forward+. The first cast of every skill produces no frame longer than any other frame is allowed to be: 16.7 ms, one frame at 60 fps, on the reference PC; technical.md sets the worst frame for the minimum PC. The reference PC's 144 fps pacing is checked separately by the stress-fight lines; a first cast is not held to 6.94 ms. A hitch on the first effect is a bug, not a warm-up cost.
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

- **Facing snaps.** When an attack or skill starts, the hero faces the aim point on that tick, with no smoothing. Smoothing (spec 0001 `turn_speed`) is only for walking. This is the rule's facing; the drawn body gets there as below.
- **The body strikes where the blow lands** (PROPOSED, #294). The drawn chest starts to turn on the windup's first tick, and on the contact tick it is within **15°** of the swing's aim, from any starting angle and in both control schemes. A swing ends a drawn dodge as soon as `can_cancel()` allows, as walking does, and lifts the slow turn after a dodge. The rules, damage and timings don't change. See "Turning into a swing" below.
- **A camera kick moves the picture, never what the player points at** (PROPOSED, #457, not on `main` yet). The aim point, the enemy under the cursor and the click-to-move goal are read as if the camera were not kicked, in both control schemes. Worked example: at the 8 px limit of §7 the ground under the cursor shifts by 0.23 m, which would turn him 13° with the cursor 1 m from him, and a click near an enemy's edge would miss it, so he would walk instead of striking. The camera's light lag as it follows him stays in the aim, because the player sees it and steers by it. Whatever reads the cursor next (items on the ground, say) goes by the same rule.
- **Hover highlight.** The enemy under the cursor gets its outline and life bar on the same frame the cursor reaches it. The hover area is 1.3 times the enemy's collision radius, so small or fast mobs are easy to pick.
- **Melee aim lock.** For melee basics and melee skills the target is picked in this order: (1) the hovered enemy; (2) otherwise an enemy whose collision edge is within 1.0 m of the cursor's ground point (measured to the nearest point of its collision shape, as spec 0002's arc test is); (3) otherwise the nearest enemy inside a 60° cone toward the aim point and within reach + 2.0 m for strikes, or within the skill's travel distance for gap-closers (spec 0004 §2). If one is picked, facing locks to that enemy's centre on the windup's first tick and stays on it through the windup and any magnetism lunge, so the hero never lunges sideways. If none is picked, facing uses the raw cursor direction and there is no lunge. This one pick is also the target of spec 0004 §2's melee magnetism (up to 2.0 m inside the windup) and of every gap-closer (§5). Ranged attacks and spells always use the raw cursor, so a precise player stays precise.
- **Sticky click target (click-to-move scheme).** Holding left click on an enemy keeps attacking that enemy until it dies or the button is released, even if the cursor drifts off it.
- **Skill casting mode** (setting, #21): **Quick cast** is the default; the skill fires at the cursor on key press. **Cast on release** shows the range and area while the key is held and fires when it is let go. Both use the same buffer and cancel rules.

**Turning into a swing.** Today a hero who dodges back from an enemy and then hits it swings with his back to it. Degrees between the drawn chest and the aim just before contact, real player scene, WASD, each cell the worse of 60 and 120 Hz. "Trial" is a rough change of a dozen lines to `HeroAnimator`, made only to see whether the rule can be met:

| Then he swings | Axe 0.40 s: today | trial | Bow 0.35 s: today | trial | Staff 0.32 s: today | trial |
| --- | --- | --- | --- | --- | --- | --- |
| After a Leap / Dash / Blink straight back | 180 / 180 / 180 | 12 / 15 / 11 | 180 / 180 / 180 | 13 / 16 / 22 | 180 / 180 / 180 | 13 / 17 / 15 |
| After one aside | 90 / 90 / 90 | 5 / 3 / 5 | not run | not run | 90 / 90 / 90 | 7 / 5 / 7 |
| Standing, enemy straight behind | 70 | 9 | 79 | 8 | 82 | 8 |
| Standing, 135° off | 28 | 12 | 35 | 15 | 38 | 15 |

**The axe's two columns are out of date.** They were measured while it landed at 0.40 s. Since 1 January 2027 it lands at **0.25 s, tick 15 / 30** at 60 / 120 Hz (spec 0002), so the chest has 0.15 s less. On paper a half turn still fits: 165° eased over 0.25 s peaks near 990° a second. Whether the feet can follow is open, because a step then gets 0.10 s. Run the trial again with 0.25 s (spec 0014).

- **The 15° can be met,** but not by turning the hips alone: a dodge's end and the wait before the first step must go, and the steps must fit the windup (at most 0.4 of it each). The Blink with a bow (22°) and the Dash at 16 and 17° still need tuning.
- **How fast.** At base attack speed the chest turns at most **1,450° a second** (PROPOSED). The trial peaks at 1,111 to 1,443; a standing hero already reaches 1,023 today. This replaces the 860 first asked in #294, which is a dodge's limit; slower is better if the 15° still holds.
- **Feet.** A planted foot slides at most **1 cm** in one stance, measured as `test_hero_dodges.gd` does, and turns on its ball by at most **30°** in one stance; up to 90° only when the enemy is straight behind a standing hero, where one foot is the pivot. A foot that has to go farther steps. The trial misses this: its worst turns are 31 and 87°, and the ball of a turning foot moved up to 1.3 cm in one frame.
- **Attack speed.** At the 75% cap the staff's windup is 0.18 s. From behind, the trial is then still up to 34° off at 120 Hz and 60° at 60 Hz. So above base attack speed neither the 15° nor the 1,450° is a limit yet; both are set when gear with attack speed is in the game.
- **Not judged yet:** nobody has watched the trial. How it reads is Animation's call, with the real swing clips. Patch, test and output: project files, `design/swing_turn_prototype_28dec/`.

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
| Stress fight 1% low (PROPOSED) | ≥ 144 fps (slowest 1% of frames average ≤ 6.94 ms), frame cap and V-Sync off | Reference PC, stress fight |
| Minimum-PC frame rate (M, #86) | 60 fps at 1080p, 1% low ≥ 50 fps | RTX 2060-class card, 16 GB RAM, stress fight |
| First-cast frame | ≤ 16.7 ms (one frame at 60 fps) | Reference PC, every skill and VFX |
| `input_buffer_time` | 0.3 s | `CombatFeel` (its one home; until `CombatFeel` exists it sits on each `AttackData`, as in PR #44, and moves in the PR that creates `CombatFeel`) |
| `hover_radius_scale` | 1.3 | `CombatFeel` |
| `melee_magnet_radius` | 1.0 m | `CombatFeel` (aim lock pick radius; also picks spec 0004's magnetism target) |
| `gap_closer_max_time` | 0.3 s (18 ticks at 60 Hz, 36 at 120 Hz) | Spec 0004 §2 owns it; class skill data is checked against it |
| Chest off the aim on the contact tick (PROPOSED) | ≤ 15° | `HeroAnimator`, every basic attack at its base speed |
| Chest turn into a swing / planted foot's turn (PROPOSED) | ≤ 1,450° a second / ≤ 30° (90° for a half turn from a stand) | `HeroAnimator`, at base speed |
| `recovery_blend_out` | 0.08 s | `CombatFeel` (used by spec 0002) |
| Mob tell (> 15% life) | ≥ 0.5 s | Mob specs |
| Boss tell (> 30% life) | ≥ 0.8 s plus ground marker | Boss specs |
| `shake_max_px` / `shake_stack_cap_px` / `shake_decay` | 6 px (Shatter 8 px) / 8 px / 0.15 s | `CombatFeel` (used by spec 0008) |
| `foot_slide_max` (idles) | 0.01 m spread of a planted foot over one stance, and 0.01 m per 0.1 s for sudden jumps | Owned by the animation tools: `DRIFT_DISTANCE` and `POP_DISTANCE` in `tools/animation/motion_metrics.py` (PR 84). This row quotes them and is updated when the tool changes |
| `foot_slide_max` (walk and run) | 0.05 m per step. PLACEHOLDER (#89) until the animation tools assert a locomotion limit; then this row quotes it | Animation tools |
| `steam_puff_time` | 2.0 s | `CombatFeel` (section 8) |
| `brush_fire_spread_speed` / `brush_fire_time` | 1.0 m/s / 4.0 s | `CombatFeel` (section 8) |

## Reference ranges for the later tempo pass (not targets)

From the research, for the parked tempo pass: these games all keep a basic attack between about 0.5 and 1.0 s at the start of the game. Windup is usually around 30% of the attack (League of Legends' baseline windup share is 0.3). Most early Diablo 3 and Torchlight trash mobs die in one to three hits, so packs melt and the player keeps moving. Path of Exile 2 deliberately slows this down so each monster is an encounter. Our spec 0002 timings (0.65 to 0.85 s) are on the long side of that range. The axe's windup is 29% of its attack since 1 January 2027 (it was 47%); the staff's 46% and the bow's 54% are still heavy, and spec 0014 looks at them.

## Out of scope

Tempo (attack times, kill times, pack density), class skill lists and trees, gear stats, mob rosters (other threads), the key rebinding screen (#21), sound assets.

## How to test

**Automated (QA, extends the #34 harness and #35 checks):**

- Project settings: physics ticks are 120 and physics interpolation is on. Built: `test_physics_tick.gd` and `test_motion_smoothing.gd`.
- For attack, skill, dodge, move and facing: the state changes on the input tick or the next one.
- Buffer: a press during recovery fires on the first legal tick; a press 18 ticks (60 Hz) / 36 ticks (120 Hz) before the first legal tick fires, and one 19 / 37 ticks before it never fires; two presses keep only the last; a kept dodge isn't replaced by an attack press.
- New move: a move press after a buffered attack press clears it and no attack starts; a move held from before the press keeps it and the attack fires on the first legal tick; press and new move on the same tick keep the press.
- Same-tick priority: dodge, skill, attack and move pressed on one tick run the dodge.
- Cancel matrix: one test per cell. A dodge cancelling a windup deals no damage, emits no `hit_landed` and refunds a skill's cooldown; a dodge read on the contact tick does the same, and one read a tick later cancels recovery after exactly one hit.
- Releasing a held attack leaves nothing queued: no attack starts after the current one.
- Facing equals the aim direction on the windup's first tick.
- Camera kick: with the camera kicked 8 px up, down, left and right, the aim point, the enemy under a cursor 1 px inside its edge, and the click-to-move goal are the same as without a kick, and the kick itself plays on. The same fight with and without the kick, at a fixed frame step and with the same input, is the same on every tick, facing included. `test_fights_play_the_same.gd` stays on the real clock: with the fix, 112 pairs of 112 were equal (QA, 1 January).
- Turning into a swing: real player scene, both control schemes, 60 and 120 Hz, with the windups of the axe, bow and staff. After each dodge, back and aside, with attack held; and from a stand with the enemy 90, 135 and 180° off. On the contact tick the chest is within 15° of the aim; the limits on the chest's speed and the planted feet hold on every tick; hits, damage and contact ticks are the same as before.
- Aim lock: with the enemy outside the 60° cone, an enemy whose collision edge is 1.0 m from the cursor is picked and one at 1.1 m is not; with no enemy near the cursor, the nearest enemy in the 60° cone within reach + 2.0 m is picked, and one at 31° off the aim line is not; facing equals the picked enemy's direction on every tick of the windup, lunge included; ranged attacks never lock.
- Gap-closers: every gap-closer's distance / speed is at most 0.3 s (≤ 18 ticks at 60 Hz, ≤ 36 at 120 Hz); default kinds stop at the target's edge; Headlong ends at full distance past the target; Cutthroat Step ends 0.5 m past the target's far edge.
- Frame recorder, *test-floor run* (reference PC): no frame over 16.7 ms. *Stress fight* (reference PC, frame cap and V-Sync off): 1% low at least 144 fps (slowest 1% of frames average ≤ 6.94 ms) and no frame over 2 × the median; no `instantiate()` calls on hit ticks (count pooled objects before and after).
- First-cast check: cast every skill once on a fresh load and record the worst frame: ≤ 16.7 ms on the reference PC (must pass); on CI, which has no GPU, the number is logged as advisory.
- Fire on Dry brush spreads at 1 m/s and stops after 4 s. Damage and status results for a hit on a Wet, burning or icy surface equal the same hit on bare floor.

**Hand measurement (QA, once per milestone):** film the mouse button and the screen with a phone at 240 fps. Count frames from the button going down to the first visible change, over 10 presses each for attack, dodge and move. Report the median in ms at 60 Hz and 144 Hz.

**Playtest additions (QA checklist #19, section 4):**

- *Mid-swing escape:* start a Warrior axe swing and press Space at once. The hero dodges straight away.
- *Let go:* mash attack five times, then let go. After the release, at most one more attack starts, and only if the last press came no more than 0.3 s before the swing in progress ended its recovery. With the 0.85 s axe swing, the hero finishes the swing in progress, plays at most one more, and stops. Check with the debug input log (press, release, attack start and end ticks per action, shown on screen or written to the console): count attack starts after the release, and compare the last press's tick with the end tick of the swing it was buffered behind.
- *Pick the small one:* click a small mob inside a group of five. The right one is hit first time, 9 out of 10 tries.
- *Leap, swing, swing:* chain a gap-closer into basic attacks with no visible pause.
- *Rain test:* fight the chaser in the Wet puddle with each class. Each skill visibly and audibly reacts with the water, and the damage numbers match the bare floor.
