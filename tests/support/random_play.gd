extends RefCounted
## Four seconds of a player mashing the movement keys and throwing the mouse about,
## the same every time for the same seed.

const SECONDS := 4.0

## When each choice starts, and what it is.
var _key_times := PackedFloat32Array()
var _keys := PackedVector3Array()
var _aim_times := PackedFloat32Array()
var _aims := PackedFloat32Array()


func _init(seed_number: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_number
	var t := 0.0
	while t < SECONDS:
		_key_times.append(t)
		# One of eight ways to go, or no key at all.
		var way := dice.randi_range(0, 9)
		var held := way < 8
		_keys.append(Vector3.FORWARD.rotated(Vector3.UP, way * PI / 4.0) if held else Vector3.ZERO)
		t += dice.randf_range(0.05, 0.6)
	t = 0.0
	while t < SECONDS:
		_aim_times.append(t)
		_aims.append(dice.randf_range(-PI, PI))
		t += dice.randf_range(0.05, 0.8)


func inputs(t: float, _delta: float) -> LocomotionScenarios.Inputs:
	var now := LocomotionScenarios.Inputs.new()
	now.move = _keys[_key_times.bsearch(t + 0.0001, false) - 1]
	var aim := _aims[_aim_times.bsearch(t + 0.0001, false) - 1]
	now.aim = Vector3.FORWARD.rotated(Vector3.UP, aim)
	return now
