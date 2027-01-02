class_name LocomotionSettings
extends Resource
## Every tunable of the hero's movement animation (see hero_animator.gd).
## The shipped values live in data/animation/hero_locomotion.tres.
## A halflife is the time in seconds after which half of an offset is left.

@export_group("Body")
## Thickness of the boots' soles in metres. The body's rest pose, and every clip with
## it, stands barefoot on the floor: whoever shows the body lifts it by this much.
@export var boot_sole := 0.0216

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
## The same while only a change of direction slows him down.
@export var corner_halflife := 0.3
## Least acceleration toward the wanted way that counts as that, in m/s squared.
@export var corner_push := 4.0
## Longest stride stretch; past it the rate goes up after all.
@export var max_stride := 1.6
## Most the path of the feet may be turned from where the loops run.
@export_range(0, 90, 0.5, "radians_as_degrees") var max_path_turn := deg_to_rad(60.0)

## Furthest a planted foot travels under the body in one stance, in metres.
@export var max_sweep := 0.8

@export_group("Hips and spine")
## Most the chest is asked to turn away from the hips.
@export_range(0, 90, 0.5, "radians_as_degrees") var twist_limit := deg_to_rad(46.0)
## Most it gets there with the swing of the stride on top.
@export_range(0, 90, 0.5, "radians_as_degrees") var widest_twist := deg_to_rad(50.0)
## How far the chest goes ahead of the hips when the whole body turns to a new way.
@export_range(0, 90, 0.5, "radians_as_degrees") var chest_lead := deg_to_rad(30.0)
## Share of the stride's chest swing that is gone at the full twist.
@export_range(0.0, 1.0) var twist_calm := 0.75
## Share of a sideways turn that the hips take at a walk and at a run; the legs
## step across for the rest.
@export_range(0.0, 1.0) var walk_hips_share := 0.25
@export_range(0.0, 1.0) var run_hips_share := 0.5
## Travel this far off the aim starts backpedalling...
@export_range(0, 180, 0.5, "radians_as_degrees") var backward_enter := deg_to_rad(105.0)
## ...and it lasts until the travel is this close to the aim again.
@export_range(0, 180, 0.5, "radians_as_degrees") var backward_leave := deg_to_rad(75.0)
@export var hips_turn_halflife := 0.07
## Slower while braking to run back the other way, so a foot plants first.
@export var pivot_turn_halflife := 0.08
## How much faster the free foot comes down for that, as a factor.
@export var pivot_hurry := 1.4
@export var pivot_hurry_halflife := 0.03
## How far the hips sink while the planted foot takes that load, in metres.
@export var pivot_dip := 0.06
## How the hips come round to the way of a dodge: they ease into the turn, and
## never go faster than this, in radians a second. A real jump with half a turn in
## it spins at about that.
@export var dodge_turn_halflife := 0.06
@export var dodge_turn_speed := 10.0
## A dash is over sooner, so he turns more sharply.
@export var dash_turn_speed := 14.0
## For this many seconds after a dodge he turns no faster than this, so he does not
## whip back to his aim while he is still rising from the crouch.
@export var dodge_exit_seconds := 0.5
@export var dodge_exit_turn_speed := 7.0
## How much faster than the hips the chest may turn over the ground meanwhile.
@export var dodge_chest_share := 1.5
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
## The hips drop into it a little slower than the limbs.
@export var dodge_hips_halflife := 0.065
## A blink crouches on the spot, with nothing to throw the body down: the hips
## ease into it, and never fall faster than this in metres a second.
@export var blink_hips_halflife := 0.12
@export var blink_fall_speed := 2.2
## How quickly the hips come up when he runs on out of a dodge's crouch.
@export var rise_halflife := 0.17

@export_group("Attacks")
## Seconds for the old pose to halve when a swing starts, and for the hips to come
## half way round to the aim. Both are over well before the shortest wind-up is.
@export var swing_halflife := 0.045
@export var swing_turn_halflife := 0.035
## Fastest the hips turn to the aim of a swing, in radians per second.
@export var swing_turn_speed := 16.0
## Seconds after the blow he stays on its aim, until the axe has lost its speed, and how
## fast he may then turn to the cursor, in radians per second.
@export var swing_aim_hold := 0.17
@export var swing_recover_turn_speed := 5.0
## Seconds of a step into the stance of a swing, and how far a foot may be off it.
@export var swing_step_time := 0.15
@export var swing_step_distance := 0.12

@export_group("Feet")
## Height a sole keeps over the floor while it travels, in metres: slowly, and
## fast. clear_speeds is where slow ends and fast begins, in metres a second.
@export var clearance := 0.03
@export var fast_clearance := 0.055
@export var clear_speeds := Vector2(0.5, 3.0)
## How fast it gets up there, and comes down to land, in metres a second.
@export var lift_speed := 0.6
@export var fast_lift_speed := 1.8
@export var landing_speed := 0.6
@export var fast_landing_speed := 1.5
## How hard a foot in the air slows down to land, in metres a second squared.
@export var landing_brake := 140.0
## The same for a foot caught in the air by a dodge: metres a second it may still
## travel for every metre it is up.
@export var dodge_landing_slope := 60.0
## A foot that missed this much of its time on the ground waits for the next.
@export_range(0.0, 1.0) var latest_landing := 0.45
## Furthest a loaded ankle folds; past it the heel comes up.
@export_range(0, 90, 0.5, "radians_as_degrees") var ankle_limit := deg_to_rad(40.0)
@export var foot_release_halflife := 0.06
## A planted foot lets go once the clip wants it this far away, in metres.
@export var max_lock_error := 0.4
## A planted foot turns on its ball once the hips are this far round from it.
@export_range(0, 90, 0.5, "radians_as_degrees") var foot_twist_limit := deg_to_rad(40.0)
## The same for a foot that already lands further round.
@export_range(0, 90, 0.5, "radians_as_degrees") var foot_hold_limit := deg_to_rad(45.0)
## How fast it turns there, in radians a second, and how far round it has to be
## before it lets go altogether.
@export var foot_pivot_speed := 18.0
## How far round from a planted foot the hips may turn; they wait there until it
## leaves the floor.
@export_range(0, 90, 0.5, "radians_as_degrees") var stance_turn_limit := deg_to_rad(45.0)
## How quickly a foot in the air turns ahead of the hips, to land the way they
## are turning.
@export var foot_lead_halflife := 0.05
@export_range(0, 90, 0.5, "radians_as_degrees") var most_foot_lead := deg_to_rad(45.0)
## A planted foot pivots on its ball, or on the toes or the heel once the ball is
## this far off the floor, in metres.
@export var pivot_on_toes_height := 0.002
@export var pivot_on_heel_height := 0.01
@export_range(0, 180, 0.5, "radians_as_degrees") var foot_let_go := deg_to_rad(58.0)
## Straightest the leg may get, as a share of its full length.
@export var max_reach := 0.992
## Fastest a planted heel may come up to let the leg reach, radians a second.
@export var heel_rate := 10.0
@export var max_hips_drop := 0.09
@export var hips_drop_halflife := 0.045
@export var hips_rise_halflife := 0.11

@export_group("Stopping and standing")
## Share of the run speed the body carries over its planted feet on a stop.
@export var stop_carry := 0.2
@export var settle_halflife := 0.095
## Forward pitch of the trunk per metre of carry.
@export var carry_pitch := 2.4
## How far the chest comes after the hips in that, as a halflife.
@export var nod_halflife := 0.05
## How far the hips sink to take the load as he stops from a full run, and for how
## long he goes on down.
@export var brake_dip := 0.075
@export var brake_time := 0.1
## How far ahead of him the braking foot lands, from a full run.
@export var brake_reach := 0.3
## Share of the other foot's step after which the braking foot may go back.
@export_range(0.0, 1.0) var brake_let_go := 0.7
## Shortest and longest time for a foot in the air to come down after a stop (the one
## that brakes, and the other), how high it is carried, and how much higher for every
## metre it has to go.
@export var brake_times := Vector2(0.1, 0.12)
@export var catch_times := Vector2(0.08, 0.17)
@export var catch_height := Vector2(0.04, 0.05)
## Wait after a stop before the feet step back under the body: the braking foot holds
## that long.
@export var settle_delay := 0.2
@export var step_time := 0.3
@export var step_height := 0.07
## Feet further than this from their idle place take a step. The foot that
## stands in front anyway brakes within that, and stays: taking it back is a shuffle.
@export var step_distance := 0.16
@export_range(0, 90, 0.5, "radians_as_degrees") var step_angle := deg_to_rad(25.0)
## Most one step on the spot may turn away from the other foot.
@export_range(0, 120, 0.5, "radians_as_degrees") var widest_step_turn := deg_to_rad(75.0)
## The same against the hips, outward and inward.
@export_range(0, 120, 0.5, "radians_as_degrees") var step_off_hips := deg_to_rad(75.0)
@export_range(0, 120, 0.5, "radians_as_degrees") var step_inward := deg_to_rad(50.0)
## Aim further round than this and a standing hero steps round to face it.
@export_range(0, 90, 0.5, "radians_as_degrees") var turn_angle := deg_to_rad(44.0)

@export_group("Breathing")
## How deep the captured breath is played when rested, and when spent.
@export var breath_rested := 1.0
@export var breath_spent := 3.0
## Share of it that shows while he walks or runs.
@export_range(0.0, 1.0) var breath_on_the_move := 0.6
## How quickly the depth follows, and how quickly he comes round to a clock that was
## set, as when a cry pushes the air out.
@export var breath_size_halflife := 0.2
@export var breath_jump_halflife := 0.15

@export_group("Shoves")
## Pushed faster than this with no input for shove_delay seconds, the hero runs
## with the push instead of standing on it.
@export var shove_speed := 1.0
@export var shove_delay := 0.1
## Or sooner: once a foot he stands on is left this far behind, in metres.
@export var shove_reach := 0.35
