class_name CreatureMotionData
extends Resource
## Everything Animation tunes on one creature: legs, gait, body follow-through,
## hit rules and keyed moves. Lengths marked "ratio" are multiplied by leg
## length, so a bigger creature takes longer, higher steps with no new numbers.

@export var legs: Array[LegSpec] = []
## Limbs that strike instead of walk, left then right. hip is the shoulder,
## foot the tip of the claw, tip the length of the claw itself.
@export var arms: Array[LegSpec] = []

@export_group("Gait")
## Stride = leg length x factor x Froude ^ exponent.
@export var stride_factor: float = 2.3
@export var stride_exponent: float = 0.3
@export var shortest_stride_ratio: float = 0.5
## Furthest a foot travels under the body in one stance, as a leg ratio.
@export var longest_stance_ratio: float = 0.75
## Share of the usual stride used when turning on the spot.
@export var turn_stride: float = 0.6
## Share of the stride a foot stands: slow and fast, for 2, 6 and 8 legs.
@export var duty_slow: float = 0.64
@export var duty_fast: float = 0.55
## Froude number at which duty_fast is reached.
@export var fast_froude: float = 1.0
## The same for four legs: walk, trot, canter, gallop.
@export var quad_duty := PackedFloat32Array([0.64, 0.46, 0.36, 0.28])
## Froude numbers of walk-trot, trot-canter and canter-gallop.
@export var quad_changes := PackedFloat32Array([0.5, 2.4, 4.5])
## Gaits crossed per second while changing.
@export var gait_change_rate: float = 2.5
## Turning faster than this (radians a second), a canter or gallop goes over to
## the lead on the inside of the bend, as a horse does to keep its balance.
@export var lead_turn_rate: float = 0.4
## Delay of each leg pair behind the one in front, in strides.
@export var wave: float = 0.0
## Side to side and fore-aft scatter of footfalls, as a leg ratio.
@export var scatter_ratio: float = 0.0

@export_group("Step")
@export var step_height_ratio: float = 0.12
@export var fast_step_height_ratio: float = 0.16
@export var shortest_swing: float = 0.1
@export var longest_swing: float = 0.32
## A standing foot further than this from its rest place takes a tidy-up step.
@export var settle_ratio: float = 0.09
## Feet that may tidy up at the same time.
@export var settle_feet: int = 1
## A lagging foot is only picked up early while more feet than this stand.
@export var fewest_down: int = 1
## Slower than this (m/s at the feet) counts as standing.
@export var still_speed: float = 0.06

@export_group("Body")
## Rise and fall with the load on the feet, as a leg ratio: walking (most feet
## down) and running.
@export var walk_bob_ratio: float = 0.03
@export var bob_ratio: float = 0.03
## Nose dip when the front feet carry, and roll toward the loaded side.
@export var load_pitch_deg: float = 3.0
@export var load_roll_deg: float = 1.0
## Lean per m/s^2 of speeding up (nose up) and of cornering (into the turn).
@export var accel_pitch_deg: float = 0.8
@export var corner_roll_deg: float = 1.2
@export var longest_lean_deg: float = 9.0
@export var lean_frequency: float = 1.6
@export var lean_damping: float = 0.55
## How much of the ground's slope the body takes on.
@export var ground_tilt: float = 0.8
## Lowers the body with speed, as a leg ratio.
@export var fast_crouch_ratio: float = 0.03
## Share of the foot's swing taken by the shoulder blade or pelvis.
@export var hip_slide: float = 0.0
@export var breath_height: float = 0.008
@export var breath_rate: float = 0.35
## Way it likes to travel, measured from its nose: 0 for a horse, 90 for a crab.
@export var travel_side_deg: float = 0.0

@export_group("Look")
## Where its eyes are at rest, from its feet.
@export var look_from := Vector3(0.0, 1.0, -0.5)
## Furthest it turns to look: yaw and pitch in degrees.
@export var most_look := Vector2(50.0, 25.0)
## How quickly it looks at a target, and how lazily about, in Hz.
@export var look_frequency: float = 2.2
@export var wander_frequency: float = 0.7

@export_group("Hits")
@export var role: HitRules.Role = HitRules.Role.FODDER
## Elites stagger when this share of their maximum life lands before their poise
## recovers. A share, because life and damage both grow with level. PROPOSED.
@export_range(0.0, 1.0) var stagger_share: float = 0.25
## Share of maximum life their poise recovers a second. PROPOSED.
@export_range(0.0, 1.0) var poise_regen_share: float = 0.02

@export_group("Moves")
@export var moves: Array[KeyedMove] = []


## Mean leg length; stride and step height scale with it.
func leg_length() -> float:
	var total := 0.0
	for leg in legs:
		total += leg.length()
	return total / maxf(legs.size(), 1.0)


func find_move(move_name: StringName) -> KeyedMove:
	for move in moves:
		if move.name == move_name:
			return move
	return null


## Yaw that points the creature's preferred side along its travel while its
## nose stays as near to facing_yaw as it can. A crab circles and closes in
## sideways; a horse just faces where it goes.
func travel_yaw(velocity: Vector3, facing_yaw: float) -> float:
	if Vector2(velocity.x, velocity.z).length() < still_speed:
		return facing_yaw
	var course := atan2(-velocity.x, -velocity.z)
	var side := deg_to_rad(travel_side_deg)
	var left := course + side
	var right := course - side
	var nearer_left := (
		absf(angle_difference(facing_yaw, left)) < absf(angle_difference(facing_yaw, right))
	)
	return left if nearer_left else right
