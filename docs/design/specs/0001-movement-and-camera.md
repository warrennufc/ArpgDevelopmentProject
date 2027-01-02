# Spec 0001: Movement and camera feel

Issue: #3 · Owner: Gameplay · Status: built in Gameplay PR #38 (merged), with M's eased ~0.3 s build-up (2026-12-19, commit f6b81ff) replacing this spec's first 0.1 s start. #87 and #88 are built. Not built yet: "Click to move finds its way" (PROPOSED, #138). Ticks move to 120 Hz in #85. "Steps that fit the speed" is PROPOSED (30 Dec 2026, closes #132)

## Goal

On a plain white floor, moving the hero feels instant to start, short to stop and heavy enough to have weight. The camera keeps the hero framed from one fixed isometric angle and never makes the player fight it.

## Feel

- **Start:** the hero builds up to a run over about 0.32 s, with the push easing off as it nears top speed, and moves on the very first tick (M, 2026-12-19: smooth eased start, mirroring the click-to-move slow-down; replaces the earlier 0.1 s snap). No visible slide-in.
- **Stop:** the hero stops in 0.075 s (**5 physics ticks at 60 Hz, 9 at 120 Hz**) and under 0.25 m after input ends. Stopping must feel planted, not icy.
- **Turn:** a 180 degree turn reads as a quick pivot (about 0.13 s), not a snap and not a wide arc. Facing starts rotating on the first physics tick after aim input changes; the exponential smoothing never adds dead ticks.
- **Input to action (#35):** movement starts on the physics tick that reads the input, or at the latest the next one (one physics tick: 16.7 ms at 60 Hz, 8.3 ms at 120 Hz, spec 0003). The same budget applies to facing and to stopping.
- **Weight:** comes from animation (foot plants, a slight lean into acceleration), footstep sound on each plant and the eased build-up, never from a delay before the first step. Art and Audio hook into the `moving_changed` signal and footstep events.
- **Camera:** follows with a light lag so motion reads, catching up within about 0.3 s. No shake from walking; shake is reserved for combat (#24).

## Rules

**Control schemes** (chosen in settings; both use named InputMap actions only, never hard-coded keys, see #21):

1. **WASD + mouse aim (default).** WASD moves relative to the screen ("up" is up on screen). The hero always faces the cursor, also while moving, so it can walk backwards while aiming. Diagonal input is normalised so it is not faster.
2. **Click to move.** Left click on the ground walks there; holding the button keeps steering toward the cursor. Left click on an enemy walks into range and attacks (range from #4). Shift + left click attacks in place without moving. The hero faces its movement direction while walking and the cursor while attacking or casting.

**Edge cases**

- Any WASD input cancels a click-to-move destination.
- The dodge (Space, #17) cancels a click-to-move destination and ignores current velocity; after the dodge, movement resumes from zero speed with the normal eased build-up (#88).
- A destination counts as reached within the arrive distance; the hero stops there and does not jitter.
- If the window loses focus, all movement input is released and the hero stops.
- Clicking on a spot the hero cannot reach (Alpha: outside the floor) moves the hero to the nearest reachable point (#87).
- Movement while attacking or casting is defined by #4 and #5, not here.

**Click to move finds its way** (PROPOSED, 1 January 2027, for #138; not built yet)

Today a click sends him in a straight line, and he sticks at a corner, a bridge mouth or a rock in 299 of 18,345 test clicks along the ways of all 14 zones. A trial that follows the zone's navigation map left 7, each a fault of its zone.

1. **He goes round.** He asks the map for the way from where he stands to the clicked point and heads for its next corner. He asks on the tick of the click, so he still moves and turns on that tick (#35), and then every 0.1 s while he has a destination (a held button: every tick, rule 3).
2. **Corners.** One nearer than 0.3 m is behind him: he heads for the next on that same tick, also between two asks. He doesn't slow down for a corner, only for the end, so braking and `arrive_distance` count the metres left **along the way**.
3. **A held button** moves the destination with the cursor on every tick. So while it is held he asks on **every tick**, not ten times a second: only the map can say whether the way has a corner. If it has none, he runs straight at the cursor, as today. **He never runs off the other way:** while the button is held and the way is longer than twice the straight line plus 4 m, he runs straight at the cursor and stops where the ground does. Only a fresh click sends him on such a long way round.
4. **Ground he can't reach.** He goes to the end of the way the map gives, which is the nearest point he can get to, and the marker shows there. On a fresh click with the end less than 0.2 m from him he only turns to the cursor.
5. **A click on an enemy** uses the same way, asked again every 0.1 s because the enemy moves. He strikes from his reach, but never with a wall between them: then he keeps walking round.
6. **Enemies are not on the map.** He slides along them as he does with WASD. If he is free to walk and **covers less than 0.3 m along the way in 0.5 s**, he drops the destination and stands, ready for the next order. What counts is the ground behind him, never the metres left: on each tick add how far he moved toward the corner he is heading for, and nothing for a step sideways or back. A destination that runs ahead of him, a held cursor or a fast enemy, therefore never stops a hero who is running. A wind-up or dodge starts the 0.5 s again. He never runs on the spot. A held button tries again at once when the cursor has moved 0.5 m or the way is free.
7. **Nothing else changes.** A wind-up roots him and the destination waits; a dodge or any WASD key clears it; a world without a map keeps the straight line. WASD never uses the map.

*Worked example, rule 2.* At the speed cap he covers 0.9 m between two asks, three times the corner's 0.3 m, so without stepping on between asks he would run past a corner and turn back. *Rule 3.* The cursor is 6 m off across a ravine and the bridge makes the way 31 m: 31 > 2 × 6 + 4, so a held button brings him to the edge, and a click sends him over the bridge.

*Rule 6.* Metres covered in 0.5 s, at 120 Hz with the eased start:

| Speed | Running | From standing | Turning round at full speed |
| --- | --- | --- | --- |
| Slowest slow, 3.0 m/s | 1.50 | 1.12 | 0.52 |
| Base, 6.0 m/s | 3.00 | 2.23 | 1.03 |
| Cap, 9.0 m/s | 4.50 | 3.35 | 1.55 |

The smallest is 0.52 m, well over 0.3. Counting metres left instead, a cursor held 5 m ahead of him would give 0 and stop him twice a second.

*Cost:* one ask takes 11 to 45 µs, 142 µs at worst (cloud machine). After a click that is ten a second, which is nothing. While the button is held it is one a tick: at worst 142 µs of the 8.3 ms a tick has at 120 Hz, 1.7%. There is one hero, so that is affordable.

**Camera**

- Fixed yaw 45 degrees and pitch 35.264 degrees, orthographic. No zoom, no rotation, no player control of the camera (M's decision).
- The camera centres on the hero with exponential smoothing. No look-ahead in the Alpha.

**Removed from the current prototype**

- Mouse-wheel zoom in `IsometricCamera` is removed (no zoom).
- The Shift sprint in `Player` is removed (M, 2026-12-18): Shift is needed for attack in place, and the class dodge covers bursts of movement.

**Movement speed stat hook** (M, 2026-12-18)

- Base speed is raised only by a `movement_speed` bonus from gear (boots), passives and buffs; there is no sprint key.
- Bonuses are percentages that add together, then apply once: `speed = move_speed × (1 + sum of bonuses)`, clamped to `[min_speed_bonus, max_speed_bonus]` before multiplying. Slows (Chill, later) are negative bonuses in the same sum.
- `Player` exposes a `get_effective_move_speed()` that reads the sum from one place (a stats component), so gear, passives and buffs never write to `move_speed` directly.
- Acceleration and deceleration scale with the same factor, so time to full speed and stop distance feel the same at any speed.

## Numbers

QA asserts the table values with a tolerance of ± 1 physics tick for times and the matching distance. Two kinds of test keep the code and this table together. **One data-match test** asserts that each export named in the Export column below equals the Start value, and that `Player.camera_yaw_degrees` equals `IsometricCamera.yaw_degrees` (the player uses its copy to map WASD to the screen in `screen_to_world_direction`, so the two must never drift; `Player` has no pitch export because the mapping needs only yaw). Today `test_player_movement.gd` copies `60.0` as a literal and passes against a stale spec; this test replaces it. **Every other test reads the exports** (or the `data/` resource once it exists), never literals, so a deliberate tuning change fails in exactly one place: the data-match test, which Design updates with the table. The tick counts in this table (19 and 39 for the start, 5 and 9 for the stop) are derived values, re-derived whenever `acceleration`, `acceleration_ease` or `deceleration` changes. Tick counts follow the cross-spec convention: ceil(t × hz − 0.001), with the input tick counted as tick 1.

All values are `@export` on `Player` or `IsometricCamera`, moving to a `data/` resource when classes get their own values.

| Export | Start | Unit | Notes |
| --- | --- | --- | --- |
| `Player.move_speed` | 6.0 | m/s | Same for all three classes in the Alpha |
| `Player.max_speed_bonus` | +0.5 | fraction | Cap on summed bonuses: at most 9.0 m/s |
| `Player.min_speed_bonus` | -0.5 | fraction | Floor for slows: at least 3.0 m/s. The same as `offence.speed_floor_pct` in the fundamentals (was -0.7, 1.8 m/s, until 30 Dec 2026) |
| `Player.acceleration` | 30.0 | m/s² | Push from standing (M, 2026-12-19) |
| `Player.acceleration_ease` | 0.35 | fraction | Share of `acceleration` still pushing at top speed; the push fades linearly with speed. Full speed from rest in **19 ticks (0.317 s) at 60 Hz, 39 ticks (0.325 s) at 120 Hz** |
| `Player.deceleration` | 80.0 | m/s² | Stop from 6 m/s in 0.075 s = **5 ticks at 60 Hz (4.5 rounds up), 9 ticks at 120 Hz**. Stop distance 6² / (2 × 80) = 0.225 m is the continuous value; stepped at 60 Hz it is about 0.18 m (4.67 + 3.33 + 2.00 + 0.67 + 0 m/s, each × 1/60 s). The test bound is < 0.25 m |
| `Player.turn_speed` | 18.0 | 1/s | Exponential rate; about 90% of a turn in 0.13 s |
| `Player.arrive_distance` | 0.2 | m | Click to move |
| `Player.click_marker_time` | 0.4 | s | Ground marker shown where the player clicked |
| `Player.camera_yaw_degrees` | 45.0 | degrees | Fixed; must equal `IsometricCamera.yaw_degrees` |
| `IsometricCamera.yaw_degrees` | 45.0 | degrees | Fixed |
| `IsometricCamera.pitch_degrees` | 35.264 | degrees | Fixed |
| `IsometricCamera.distance` | 40.0 | m | Fixed; orthographic, so it only keeps the near plane clear of tall props |
| `IsometricCamera.ortho_size` | 18.0 | m | Fixed; shows about 15 m around the hero |
| `IsometricCamera.follow_speed` | 10.0 | 1/s | Exponential rate; about 95% caught up in 0.3 s |

## Steps that fit the speed (PROPOSED, 30 Dec 2026)

Planted feet are not enough. A slow jog played three times too fast keeps its feet planted and still scurries. So the legs have limits of their own, the same for every hero and for every way he can go against the aim.

**What "good" is.** M wants smooth, Diablo 3-like movement from motion capture (19 Dec 2026), and kept today's full-speed run (26 Dec 2026). Large action games play a loop near its own speed and let the stride do the rest ([research note](../../research/2026-12-21-fast-run-without-foot-sliding.md)). One of them reported 60% more stride and 15% more playback speed. We allow less stretch and more playback speed, because our fastest loop already takes a full 2.00 m step at 6 m/s: 60% more would be 3.2 m, which nobody runs. Real runners were measured by [Dorn, Schache and Pandy (2012), table 2](https://cob.silverchair.com/jeb/article-pdf/215/11/1944/1445059/1944.pdf): nine people, 1.76 m tall on average. They speed up with longer steps first, and with quicker ones only near a sprint. One of their strides is two steps, so the paper's numbers are halved or doubled here.

| Running forward | Real: steps a second | Hero | Real: metres a step | Hero |
| --- | --- | --- | --- | --- |
| 3.5 m/s (hero 3.6) | 2.62 | 2.85 | 1.31 | 1.27 |
| 5.2 m/s (hero 5.1) | 2.94 | 2.96 | 1.71 | 1.72 |
| 7.0 m/s (hero 6.9) | 3.50 | 3.45 | 2.00 | 2.00 |
| 9.0 m/s | 4.36 | 4.05 | 2.05 | 2.22 |

**Limits while the speed is steady** (held for a second, from the slowest slow, 3.0 m/s, to the bonus cap, 9.0 m/s):

| Limit | Value | Most measured | Why |
| --- | --- | --- | --- |
| Playback rate of the loops against their files | 0.75 to 1.35 | 0.98 to 1.35 | Outside it, arms and hips look slowed down or fast-forwarded. The range the hero was built and approved with |
| Stride stretched at most | 1.25 times | 1.20 | More, and the leg reaches where the body never went |
| Steps a second, up to 6.0 m/s | 3.85 | 3.61 (3.5 m/s, diagonally back) | Room for backpedalling, which takes shorter, quicker steps. A slowed hero must not patter |
| Steps a second, faster than 6.0 m/s | 4.25 | 4.05 | Below a real sprinter's 4.36 |
| Metres a step | 2.3 | 2.22 | The longest real strides measured at 9 m/s: average plus two standard deviations |

The last three count what the player sees. They also catch a loop that was sped up or stretched in its file, which the first two cannot.

**While the hero turns, starts or stops** the legs may hurry to get a foot down to push from. The rate may be over 1.35 for at most 0.2 s at a time (12 ticks at 60 Hz, 24 at 120 Hz), and in that time the legs may get at most 0.2 of a step ahead of where 1.35 would have them. One step of the run lasts 0.33 s, so this reads as one quick catch-step. Measured over 40 random plays of four seconds, at 3, 6 and 9 m/s and both tick rates: at most 0.15 s and 0.12 of a step. In single moments the rate itself peaks at 2.2, and at 3.3 when he runs at 9 m/s; that is allowed, because the legs hardly get anywhere in it. How hard a knee may snap is limited to 75 rad/s in one tick, for both heroes, from 3 to 9 m/s (`test_feet_hold_under_random_keys_and_aim` and `test_hero_speeds.gd`).

**The shieldmaiden** has her own loops in PR #369. Measured from that branch she keeps every limit, with the same highest values to within 0.05. The test checks her as soon as her files are in the project.

**Worked example.** The hero runs at 6.0 m/s with +30% speed, so 7.8 m/s, straight ahead. The run covers 4.0 m in a cycle of 0.667 s, two steps. 7.8 / 6.0 = 1.30, inside the window, so the stride keeps its length: 3.90 steps a second of 2.00 m. At 9.0 m/s the rate stops at 1.35 and the stride grows by 1.11: 4.05 steps of 2.22 m. The old jog (1.955 m/s, 0.8 s cycle) would need 4.6 times its rate at 9.0 m/s, or 2.9 with its stride stretched by 1.6: about 7 steps a second. It fails.

If a new speed, loop or hero breaks a limit, the loop is replaced or a nearer one is added. The limits don't move without Design.

**Known and allowed.** Around 75 degrees off the aim he changes over to backpedalling, so his rate wavers and none of the steady limits is judged there. It is still a fault if a planted foot slides or he patters. Backward and diagonally back the steps also fall by up to 10% from 3.5 to 6.0 m/s, because the slow backward run itself steps quicker (3.33 a second) than the fast one (3.00). Straight ahead and 45 degrees aside they never fall as he speeds up (#393; `test_steps_never_slow_down_as_he_speeds_up`).

## Out of scope

How enemies find their way (spec 0007), the dodge (#17), attack and skill movement (#4, #5), the key rebinding screen (#21), footstep sounds and animations (Audio, Art), sources of movement speed bonuses (gear, passives and buffs specs).

## How to test

**Unit tests (Gameplay adds them in `tests/unit/test_player_movement.gd`):**

- From rest, stepping `compute_planar_velocity` with the `Player`'s own `move_speed`, `acceleration` and `acceleration_ease` reaches `move_speed` in 19 ticks at 60 Hz and 39 ticks at 120 Hz (± 1 tick) and never overshoots. The ramp is not a straight line, so there is no closed-form `ceil(...)` count; the expected ticks come from this table and are re-derived if a value changes. Worked example at 60 Hz: tick 1 adds 30 × 1/60 = 0.50 m/s; at 3 m/s the push is 30 × (1 - 0.65 × 0.5) = 20.25 m/s², so each tick adds 0.34 m/s; the last ticks near 6 m/s add 30 × 0.35 / 60 = 0.175 m/s.
- With no input, from `move_speed`, speed reaches zero in 5 ticks at 60 Hz and 9 ticks at 120 Hz (± 1 tick), and the distance travelled stays under 0.25 m (the stepped value is about 0.18 m at 60 Hz).
- Diagonal input gives the same speed as straight input.
- `get_effective_move_speed()` with bonuses +0.2 and +0.1 gives 7.8 m/s; bonuses summing past the cap give 9.0 m/s; a -0.9 slow gives 3.0 m/s, and the floor equals the one in the fundamentals; time to full speed is still 19 ticks at 60 Hz and 39 at 120 Hz, because acceleration scales with the same factor (checked at 7.8 and 9.0 m/s).
- Steps that fit the speed: `tests/unit/test_locomotion_playback_window.gd` checks the steady limits at nine speeds from 3.0 to 9.0 m/s, twelve ways against the aim, and the hurry limits in 8 random plays at 3, 6 and 9 m/s, all at 60 and 120 Hz. It has the limits written out, so raising one in the animation settings can't make it pass.
- `screen_to_world_direction` maps W to screen-up for yaw 45 degrees.
- With aim mode on, the facing yaw points at the cursor's ground position, also while moving the other way.
- WASD input clears a click destination; reaching `arrive_distance` stops the hero.
- Mouse-wheel input leaves the camera's `ortho_size` unchanged. This replaces `tests/unit/test_isometric_camera.gd::test_zoom_is_clamped` in the same PR; do not just delete the old test.
- Holding Shift (or the old sprint action) does not change speed.
- Input to action: on the first physics tick with move input, velocity is above zero; on the first physics tick after aim input changes, facing yaw has moved toward the cursor (no dead ticks).
- Window focus loss (`NOTIFICATION_APPLICATION_FOCUS_OUT`) releases movement input and the hero decelerates to a stop.
- A dodge clears a click destination and leaves speed at zero when it ends (#88, with the dodge build).
- A click outside the floor sets the destination to the nearest reachable point on the floor (#87).
- **Click to move finds its way** (not built yet; real player scene, 60 and 120 Hz):
  - Round an L-shaped wall he reaches the point, and never stands still on the way. On the click's first tick his speed is above zero and his facing has moved toward the first corner.
  - At +50% speed past three corners 1 m apart he never turns back. His speed drops only before the end.
  - Held button, cursor swept slowly across a post: his direction changes by at most 90° in any 0.1 s, and he never stops. Held across a ravine as in the worked example, he stands at the edge; a fresh click takes him over the bridge.
  - **A running hero is never stopped** (rule 6), at 3.0, 6.0 and 9.0 m/s: button held for 5 s with the cursor always 5 m ahead, and a click on an enemy that runs away faster than he does for 5 s. The destination is never dropped and his speed never falls. The same with the cursor swung to straight behind him once a second: it is never dropped.
  - Three enemies in a closed row across a 3 m lane: he stands within 1 s, and walks on when clicked after one of them dies.
  - An enemy behind a wall, inside his reach: no swing until he sees it.
  - By script in the pull request: `tools/world/levels/way_clicks.tscn` (PR #467) over all 14 zones leaves at most the 7 known clicks.
- No jitter at `arrive_distance`: after arriving, the position stays the same over 30 physics ticks.

**Playtest check (QA, 2 minutes on the test floor):** run a figure eight with WASD, then with click to move; tap a direction for one physics tick (as short a tap as you can) (the hero should take a short step and settle, not slide); reverse direction at full speed (pivot, no arc); with a 50% slow and with +50% speed, run every way round the cursor (no pattering, no floating giant steps); confirm the hero never leaves the camera's inner third.
