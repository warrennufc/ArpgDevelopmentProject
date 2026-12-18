# Spec 0001: Movement and camera feel

Issue: #3 · Owner: Gameplay · Status: proposed by Design, waiting on M's review

## Goal

On a plain white floor, moving the hero feels instant to start, short to stop and heavy enough to have weight. The camera keeps the hero framed from one fixed isometric angle and never makes the player fight it.

## Feel

- **Start:** the hero reaches full speed in about 0.1 s. No visible slide-in.
- **Stop:** the hero stops in 0.075 s and under 0.25 m after input ends. Stopping must feel planted, not icy.
- **Turn:** a 180 degree turn reads as a quick pivot (about 0.13 s), not a snap and not a wide arc. Facing starts rotating on the first physics frame after aim input changes; the exponential smoothing never adds dead frames.
- **Input to action (#35):** movement starts on the physics frame that reads the input, or at the latest the next one (1 frame at 60 Hz). The same budget applies to facing and to stopping.
- **Weight:** comes from animation (foot plants, a slight lean into acceleration) and footstep sound on each plant, not from slow acceleration. Art and Audio hook into the `moving_changed` signal and footstep events.
- **Camera:** follows with a light lag so motion reads, catching up within about 0.3 s. No shake from walking; shake is reserved for combat (#24).

## Rules

**Control schemes** (chosen in settings; both use named InputMap actions only, never hard-coded keys, see #21):

1. **WASD + mouse aim (default).** WASD moves relative to the screen ("up" is up on screen). The hero always faces the cursor, also while moving, so it can walk backwards while aiming. Diagonal input is normalised so it is not faster.
2. **Click to move.** Left click on the ground walks there; holding the button keeps steering toward the cursor. Left click on an enemy walks into range and attacks (range from #4). Shift + left click attacks in place without moving. The hero faces its movement direction while walking and the cursor while attacking or casting.

**Edge cases**

- Any WASD input cancels a click-to-move destination.
- The dodge (Space, #17) cancels a click-to-move destination and ignores current velocity; after the dodge, movement resumes from zero speed with normal acceleration.
- A destination counts as reached within the arrive distance; the hero stops there and does not jitter.
- If the window loses focus, all movement input is released and the hero stops.
- Clicking on a spot the hero cannot reach (Alpha: outside the floor) moves the hero to the nearest reachable point.
- Movement while attacking or casting is defined by #4 and #5, not here.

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

QA asserts the table values with a tolerance of one physics frame (1/60 s) for times and the matching distance.


All values are `@export` on `Player` or `IsometricCamera`, moving to a `data/` resource when classes get their own values.

| Value | Start | Unit | Notes |
| --- | --- | --- | --- |
| `move_speed` | 6.0 | m/s | Same for all three classes in the Alpha |
| `max_speed_bonus` | +0.5 | fraction | Cap on summed bonuses: at most 9.0 m/s |
| `min_speed_bonus` | -0.7 | fraction | Floor for slows: at least 1.8 m/s |
| `acceleration` | 60.0 | m/s² | 6.0 / 60 = 0.1 s to full speed |
| `deceleration` | 80.0 | m/s² | New; stop distance 6² / (2 × 80) = 0.225 m |
| `turn_speed` | 18.0 | 1/s | Exponential rate; about 90% of a turn in 0.13 s |
| `arrive_distance` | 0.2 | m | Click to move |
| `click_marker_time` | 0.4 | s | Ground marker shown where the player clicked |
| `camera_yaw_degrees` | 45.0 | degrees | Fixed |
| `camera_pitch_degrees` | 35.264 | degrees | Fixed |
| `ortho_size` | 18.0 | m | Fixed; shows about 15 m around the hero |
| `follow_speed` | 10.0 | 1/s | Exponential rate; about 95% caught up in 0.3 s |

## Out of scope

Pathfinding around obstacles (straight lines on the Alpha floor; a navigation mesh comes with the first zone), the dodge (#17), attack and skill movement (#4, #5), the key rebinding screen (#21), footstep sounds and animations (Audio, Art), sources of movement speed bonuses (gear, passives and buffs specs).

## How to test

**Unit tests (Gameplay adds them in `tests/unit/test_player_movement.gd`):**

- From rest, `compute_planar_velocity` reaches `move_speed` in `ceil(move_speed / acceleration / delta)` physics frames and never overshoots.
- With no input, speed drops to zero at the deceleration rate and the distance travelled stays under 0.25 m.
- Diagonal input gives the same speed as straight input.
- `get_effective_move_speed()` with bonuses +0.2 and +0.1 gives 7.8 m/s; bonuses summing past the cap give 9.0 m/s; a -0.9 slow gives 1.8 m/s; time to full speed is still 0.1 s.
- `screen_to_world_direction` maps W to screen-up for yaw 45 degrees.
- With aim mode on, the facing yaw points at the cursor's ground position, also while moving the other way.
- WASD input clears a click destination; reaching `arrive_distance` stops the hero.
- Mouse-wheel input leaves the camera's `ortho_size` unchanged. This replaces `tests/unit/test_isometric_camera.gd::test_zoom_is_clamped` in the same PR; do not just delete the old test.
- Holding Shift (or the old sprint action) does not change speed.
- Input to action: on the first physics frame with move input, velocity is above zero; on the first physics frame after aim input changes, facing yaw has moved toward the cursor (no dead frames).
- Window focus loss (`NOTIFICATION_APPLICATION_FOCUS_OUT`) releases movement input and the hero decelerates to a stop.
- A dodge clears a click destination and leaves speed at zero when it ends.
- A click outside the floor sets the destination to the nearest reachable point on the floor.
- No jitter at `arrive_distance`: after arriving, the position stays the same over 30 physics frames.

**Playtest check (QA, 2 minutes on the test floor):** run a figure eight with WASD, then with click to move; tap a direction for one frame (the hero should step, not slide); reverse direction at full speed (pivot, no arc); confirm the hero never leaves the camera's inner third.
