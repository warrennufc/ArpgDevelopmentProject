class_name LocomotionSettings
extends Resource
## Every tunable of the hero's movement animation (see hero_animator.gd).
## The shipped values live in data/animation/hero_locomotion.tres.
## A halflife is the time in seconds after which half of an offset is left.

@export_group("Loops")
## Playback rate stays inside this window; longer or shorter strides do the rest.
@export var min_rate := 0.75
@export var max_rate := 1.35
## While speeding up, how far the choice of loop looks ahead to the wanted speed.
@export_range(0.0, 1.0) var anticipation := 0.35
## The same while pivoting, so the hero stays low and running through the turn.
@export_range(0.0, 1.0) var pivot_anticipation := 0.8
## How quickly the choice of loop follows the speed.
@export var loop_halflife := 0.045
## Longest stride stretch; past it the rate goes up after all.
@export var max_stride := 1.6

## Furthest a planted foot travels under the body in one stance, in metres.
@export var max_sweep := 0.8

@export_group("Hips and spine")
## Most the spine and neck may turn away from the hips.
@export_range(0, 90, 0.5, "radians_as_degrees") var twist_limit := deg_to_rad(65.0)
## Travel this far off the aim starts backpedalling...
@export_range(0, 180, 0.5, "radians_as_degrees") var backward_enter := deg_to_rad(105.0)
## ...and it lasts until the travel is this close to the aim again.
@export_range(0, 180, 0.5, "radians_as_degrees") var backward_leave := deg_to_rad(75.0)
@export var hips_turn_halflife := 0.07
## Slower while braking to run back the other way, so a foot plants first.
@export var pivot_turn_halflife := 0.11
## How much faster the free foot comes down for that, as a factor.
@export var pivot_hurry := 1.7
## How far the hips sink while the planted foot takes that load, in metres.
@export var pivot_dip := 0.06
@export var dodge_turn_halflife := 0.035
## Share of the twist reached at Spine, Chest, UpperChest, Neck and Head.
@export var twist_shares: PackedFloat32Array = [0.22, 0.5, 0.78, 0.9, 1.0]

@export_group("Lean")
@export var lean_gain := 0.12
@export_range(0, 45, 0.5, "radians_as_degrees") var lean_limit := deg_to_rad(17.0)
@export var lean_halflife := 0.08
## Share of the lean at Hips, Spine, Chest, UpperChest, Neck and Head: the head
## stays closer to level than the trunk.
@export var lean_shares: PackedFloat32Array = [0.55, 0.75, 0.9, 1.0, 0.75, 0.5]
## How far the hips lead the feet, in metres per radian of lean.
@export var lean_shift := 0.3

@export_group("Blending")
@export var blend_halflife := 0.08
## Extra speed toward the new pose when setting off, so the first tick shows.
@export var start_kick := 9.0
@export var dodge_halflife := 0.045

@export_group("Feet")
@export var foot_release_halflife := 0.06
## A planted foot lets go once the clip wants it this far away, in metres.
@export var max_lock_error := 0.4
## A planted foot turns on its ball once the hips are this far round from it.
@export_range(0, 90, 0.5, "radians_as_degrees") var foot_twist_limit := deg_to_rad(50.0)
## Straightest the leg may get, as a share of its full length.
@export var max_reach := 0.992
## Fastest a planted heel may come up to let the leg reach, radians a second.
@export var heel_rate := 10.0
@export var max_hips_drop := 0.09
@export var hips_drop_halflife := 0.04

@export_group("Stopping and standing")
## Share of the run speed the body carries over its planted feet on a stop.
@export var stop_carry := 0.2
@export var stop_dip := 0.09
@export var settle_halflife := 0.095
## Forward pitch of the trunk per metre of carry.
@export var carry_pitch := 1.6
## Seconds for a foot in the air to come down after a stop.
@export var catch_time := 0.16
## Wait after a stop before the feet step back under the body.
@export var settle_delay := 0.16
@export var step_time := 0.3
@export var step_height := 0.07
## Feet further than this from their idle place take a step.
@export var step_distance := 0.13
@export_range(0, 90, 0.5, "radians_as_degrees") var step_angle := deg_to_rad(25.0)
## Most one step on the spot may turn away from the other foot.
@export_range(0, 120, 0.5, "radians_as_degrees") var widest_step_turn := deg_to_rad(75.0)
## Aim further round than this and a standing hero steps round to face it.
@export_range(0, 90, 0.5, "radians_as_degrees") var turn_angle := deg_to_rad(48.0)
