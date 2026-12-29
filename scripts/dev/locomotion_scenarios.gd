class_name LocomotionScenarios
extends RefCounted
## Scripted hero inputs for the locomotion lab and its tests, and a stand-in for
## the player's capsule that answers them with Player's own movement maths.
## Directions are on the ground: x is right and y is up on a map (north = -Z).

const ALL: Array[StringName] = [
	&"start_run_stop",
	&"zigzag",
	&"pivot",
	&"pivot_aim",
	&"circle_strafe",
	&"backpedal",
	&"strafe_slow",
	&"stand_and_turn",
	&"speed_range",
	&"stop_every_phase",
	&"tap_steps",
	&"dodge_leap",
	&"dodge_dash",
	&"dodge_blink",
	&"dodge_run",
]

## Harder on the feet than on the eyes: measured by the tests, filmed on request.
const EXTRA: Array[StringName] = [
	&"start_45",
	&"strafe",
	&"strafe_switch",
	&"back_and_across",
	&"strafe_spam",
	&"start_stop_spam",
	&"dodge_exits",
	&"shoved",
]

const LENGTHS := {
	&"start_run_stop": 3.6,
	&"zigzag": 3.6,
	&"pivot": 3.6,
	&"pivot_aim": 3.6,
	&"circle_strafe": 5.0,
	&"backpedal": 3.4,
	&"stand_and_turn": 5.0,
	&"speed_range": 9.0,
	&"stop_every_phase": 12.0,
	&"tap_steps": 4.0,
	&"dodge_leap": 2.4,
	&"dodge_dash": 2.0,
	&"dodge_blink": 1.8,
	&"dodge_run": 4.2,
	&"strafe_slow": 5.0,
	&"start_45": 2.0,
	&"strafe": 3.4,
	&"strafe_switch": 3.0,
	&"back_and_across": 6.4,
	&"strafe_spam": 4.0,
	&"start_stop_spam": 3.4,
	&"dodge_exits": 5.4,
	&"shoved": 2.4,
}


## What the player asks for at one moment.
class Inputs:
	var move := Vector3.ZERO
	## Direction of the cursor; zero keeps the last facing.
	var aim := Vector3.ZERO
	## False is click to move: the hero faces where it goes.
	var aims := true
	var speed := 6.0
	## Dodge that starts on this tick, toward move (or ahead), if any.
	var dodge := &""
	## Speed forced on the capsule from outside (a knockback), if not zero.
	var shove := Vector3.ZERO


## The capsule: Player's acceleration, braking and turning without a scene.
class Capsule:
	const ACCELERATION := 30.0
	const EASE := 0.35
	const DECELERATION := 80.0
	const TURN := 18.0
	const BASE_SPEED := 6.0
	const DODGE_METRES := {&"leap": 5.0, &"dash": 5.0, &"blink": 6.0}

	var position := Vector3.ZERO
	var velocity := Vector3.ZERO
	var facing := 0.0
	var wish := Vector3.ZERO

	var _covered := 0.0

	## One tick of both the capsule and the body that follows it.
	func drive(animator: HeroAnimator, inputs: Inputs, delta: float) -> void:
		if inputs.dodge != &"":
			var toward := inputs.move if inputs.move != Vector3.ZERO else inputs.aim
			animator.play_dodge(inputs.dodge, toward, DODGE_METRES[inputs.dodge])
			_covered = 0.0
		var dodge := animator.dodge
		if dodge != null:
			_follow_dodge(dodge, inputs, delta)
		if dodge == null or dodge.can_cancel():
			# Out of a dodge he sets off from a standstill, as spec 0001 has it.
			step(inputs, delta)
		animator.advance(delta, position, facing, velocity, wish, inputs.aims)

	func _follow_dodge(dodge: HeroDodge, inputs: Inputs, delta: float) -> void:
		var covered := dodge.travel(dodge.seconds + delta)
		position += dodge.direction * (covered - _covered)
		_covered = covered
		velocity = Vector3.ZERO
		wish = inputs.move * inputs.speed
		if not dodge.can_cancel():
			var turn := 1.0 - exp(-TURN * delta)
			var face := dodge.direction
			if dodge.backward:
				face = inputs.aim if inputs.aim != Vector3.ZERO else dodge.facing()
			facing = lerp_angle(facing, Player.facing_yaw(face), turn)

	func step(inputs: Inputs, delta: float) -> void:
		var factor := inputs.speed / BASE_SPEED
		velocity = Player.compute_planar_velocity(
			velocity,
			inputs.move,
			inputs.speed,
			ACCELERATION * factor,
			DECELERATION * factor,
			delta,
			EASE
		)
		if inputs.shove != Vector3.ZERO:
			velocity = inputs.shove
		position += velocity * delta
		wish = inputs.move * inputs.speed
		var scheme := (
			Player.ControlScheme.WASD_MOUSE_AIM
			if inputs.aims
			else Player.ControlScheme.CLICK_TO_MOVE
		)
		var face := Player.facing_direction(scheme, velocity, inputs.aim)
		if face != Vector3.ZERO:
			var turn := 1.0 - exp(-TURN * delta)
			facing = lerp_angle(facing, Player.facing_yaw(face), turn)


## Dodges of a scenario as [seconds, kind]; one starts on the first tick at or
## after its time.
static func dodges(scenario: StringName) -> Array:
	match scenario:
		&"dodge_leap":
			return [[0.5, &"leap"]]
		&"dodge_dash":
			return [[0.5, &"dash"]]
		&"dodge_blink":
			return [[0.5, &"blink"]]
		&"dodge_run":
			return [[0.9, &"leap"], [2.1, &"dash"], [3.0, &"blink"]]
		&"dodge_exits":
			return [[0.9, &"leap"], [2.3, &"dash"], [3.6, &"blink"]]
	return []


## Inputs for the tick from t to t + delta.
static func inputs_for(scenario: StringName, t: float, delta: float) -> Inputs:
	var i := inputs_at(scenario, t)
	for dodge: Array in dodges(scenario):
		if t + 0.00001 >= dodge[0] and t - delta + 0.00001 < dodge[0]:
			i.dodge = dodge[1]
	return i


static func inputs_at(scenario: StringName, t: float) -> Inputs:
	var i := Inputs.new()
	i.aim = _ground(0, 1)
	match scenario:
		&"start_run_stop":
			i.aims = false
			if t > 0.5 and t < 2.0:
				i.move = _ground(1, 0)
		&"zigzag":
			i.aims = false
			if t > 0.4 and t < 3.0:
				i.move = _ground(1, 1) if fmod(t - 0.4, 0.9) < 0.45 else _ground(1, -1)
		&"pivot":
			i.aims = false
			if t > 0.4 and t < 2.8:
				i.move = _ground(1, 0) if fmod(t - 0.4, 1.6) < 0.8 else _ground(-1, 0)
		&"pivot_aim":
			i.aim = _ground(1, 0)
			if t > 0.4 and t < 2.8:
				i.move = _ground(1, 0) if fmod(t - 0.4, 1.6) < 0.8 else _ground(-1, 0)
		&"circle_strafe":
			if t > 0.4 and t < 4.4:
				var angle := (t - 0.4) / 4.0 * TAU
				i.move = Vector3(sin(angle), 0, -cos(angle))
		&"backpedal":
			if t > 0.4 and t < 2.6:
				i.move = _ground(0, -1)
				i.speed = 4.5
		&"strafe_slow", &"strafe":
			i.speed = 1.8 if scenario == &"strafe_slow" else 6.0
			var half: float = LENGTHS[scenario] * 0.5
			if t > 0.4 and t < half - 0.2:
				i.move = _ground(1, 0)
			elif t > half and t < half * 2.0 - 0.6:
				i.move = _ground(-1, 0)
		&"start_45":
			if t > 0.4 and t < 1.4:
				i.move = _ground(1, 1)
		&"strafe_switch":
			# Over the edge between strafing and backpedalling, and back.
			if t > 0.4 and t < 2.4:
				i.move = _ground(3, -2) if fmod(t - 0.4, 1.0) > 0.5 else _ground(3, 1)
		&"back_and_across":
			# From running sideways to the far back diagonal and round again, each
			# leg long enough to settle and of another length, so the keys change in
			# another part of the stride.
			var turns: Array[float] = [0.4, 1.1, 1.9, 2.75, 3.4, 4.3, 5.05, 5.8]
			var ways: Array[Vector3] = [
				_ground(0, -1),
				_ground(1, 0),
				_ground(-1, -1),
				_ground(-1, 0),
				_ground(1, -1),
				_ground(-1, 0),
				_ground(1, 1),
			]
			var leg := turns.bsearch(t, false) - 1
			if leg >= 0 and leg < ways.size():
				i.move = ways[leg]
		&"strafe_spam":
			if t > 0.4 and t < 3.4:
				i.move = _ground(1, 0) if fmod(t - 0.4, 0.3) < 0.15 else _ground(-1, 0)
		&"start_stop_spam":
			i.aims = false
			if t > 0.4 and t < 2.8 and fmod(t - 0.4, 0.3) < 0.15:
				i.move = _ground(1, 0)
		&"dodge_exits":
			# Out of each dodge into another direction than it went in.
			if t > 0.3 and t < 4.9:
				i.move = [_ground(0, 1), _ground(1, 0), _ground(-1, -1), _ground(0, 1)][int(
					(t + 0.25) / 1.3
				)]
		&"shoved":
			if t > 0.4 and t < 1.5:
				i.shove = _ground(1, 0) * 5.0
		&"stand_and_turn":
			var circle := smoothstep(0.5, 3.8, t) * TAU
			i.aim = Vector3(sin(circle), 0, -cos(circle))
			if t > 4.0:
				i.aim = _ground(0, -1)
		&"speed_range":
			i.aims = false
			if t > 0.4 and t < 8.4:
				i.move = _ground(1, 0)
				i.speed = 1.8 + 7.2 * smoothstep(0.8, 7.0, t)
		&"stop_every_phase":
			i.aims = false
			# Runs of growing length, so the stop lands on another part of the
			# stride each time.
			var lap := int(t / 1.5)
			var into := fmod(t, 1.5)
			if into > 0.2 and into < 0.7 + lap * 0.05:
				i.move = _ground(1, 0) if lap % 2 == 0 else _ground(-1, 0)
		&"dodge_leap", &"dodge_dash", &"dodge_blink":
			i.aim = _ground(1, 0)
		&"dodge_run":
			i.aims = false
			if t > 0.3 and t < 3.9:
				i.move = _ground(1, 0)
		&"tap_steps":
			i.aim = _ground(1, 1)
			var into := fmod(t, 0.8)
			if into > 0.3 and into < 0.38 + 0.05 * int(t / 0.8):
				i.move = [_ground(1, 0), _ground(0, -1), _ground(-1, 0), _ground(0, 1)][
					int(t / 0.8) % 4
				]
	return i


static func _ground(east: float, north: float) -> Vector3:
	return Vector3(east, 0, -north).normalized()
