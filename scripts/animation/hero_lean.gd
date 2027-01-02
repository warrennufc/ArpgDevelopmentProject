class_name HeroLean
extends RefCounted
## The body's answer to speeding up, cornering and stopping: it leans into the push,
## and at a halt the weight goes on a little before it settles back.

## Lean as a ground vector: direction and radians.
var lean := Vector3.ZERO
## How far the hips are ahead of the feet after a stop, in metres.
var carry := Vector3.ZERO
## Forward pitch of the trunk for it, as a ground vector in radians. The chest comes
## after the hips.
var nod := Vector3.ZERO

var _lean_velocity := Vector3.ZERO
var _carry_velocity := Vector3.ZERO
var _nod_velocity := Vector3.ZERO


func reset() -> void:
	lean = Vector3.ZERO
	carry = Vector3.ZERO
	nod = Vector3.ZERO
	_lean_velocity = Vector3.ZERO
	_carry_velocity = Vector3.ZERO
	_nod_velocity = Vector3.ZERO


## He comes to a halt with this velocity.
func carry_on(momentum: Vector3, settings: LocomotionSettings) -> void:
	_carry_velocity += momentum * settings.stop_carry


## accel is what he leans into: zero for none.
func advance(delta: float, accel: Vector3, settings: LocomotionSettings) -> void:
	var goal := LocomotionMath.lean_from_acceleration(
		accel, settings.lean_gain, settings.lean_limit
	)
	var s := LocomotionMath.spring_decay(lean - goal, _lean_velocity, settings.lean_halflife, delta)
	lean = goal + s[0]
	_lean_velocity = s[1]
	s = LocomotionMath.spring_decay(carry, _carry_velocity, settings.settle_halflife, delta)
	carry = s[0]
	_carry_velocity = s[1]
	goal = carry * settings.carry_pitch
	s = LocomotionMath.spring_decay(nod - goal, _nod_velocity, settings.nod_halflife, delta)
	nod = goal + s[0]
	_nod_velocity = s[1]
