class_name BodyFollow
extends RefCounted
## Works out how the trunk rides on the feet: rise and fall with their load,
## tilt with the ground under them, lean with speeding up and cornering.

## Most the load on all feet strays from its average in a walk, as a share of it.
const WALK_LOAD := 0.12
## Share of a stance by which the trunk lags behind the load on a foot. Without it
## the trunk would turn round in one frame when a foot takes or loses its load.
const LOAD_LAG := 0.1

## Trunk offset from its rest height, and pitch, yaw, roll in radians. All in
## the creature's own frame.
var height: float = 0.0
var tilt := Vector3.ZERO
## Share of weight on the front feet minus the back, -1..1.
var front_load: float = 0.0
## Speed change in the creature's frame, smoothed (m/s^2).
var push := Vector3.ZERO
## Share of the breathing rise shown. A dead creature fades it out.
var breath: float = 1.0

## Load the trunk feels on each foot: see _ease_loads().
var _loads := PackedFloat32Array()
## The same before the trunk lags behind it.
var _paced := PackedFloat32Array()
var _slope := Vector2.ZERO
var _ground: float = 0.0
var _last_velocity := Vector3.ZERO
var _lean := DampedSpring.new()
var _time: float = 0.0


func reset(rig: LegRig) -> void:
	_last_velocity = Vector3.ZERO
	push = Vector3.ZERO
	_lean.reset()
	_loads.resize(rig.feet.size())
	_paced.resize(rig.feet.size())
	for i in _loads.size():
		_loads[i] = rig.load_on(i)
		_paced[i] = _loads[i]
	_read_ground(rig)


func advance(delta: float, rig: LegRig) -> void:
	var data := rig.data
	var length := data.leg_length()
	_time += delta
	var last_ground := _ground
	var last_slope := _slope
	_read_ground(rig)
	var follow := 1.0 - exp(-delta / 0.09)
	_ground = lerpf(last_ground, _ground, follow)
	_slope = last_slope.lerp(_slope, follow)

	var change := (rig.velocity - _last_velocity) / delta
	_last_velocity = rig.velocity
	# Smooth first, clamp the use of it after: clamping single frames would cut
	# a mover's uneven steps unequally and leave a lean that isn't there.
	push = push.lerp(change.rotated(Vector3.UP, -rig.yaw), follow)
	var most := data.longest_lean_deg
	var wanted := Vector3(
		clampf(-push.z * data.accel_pitch_deg, -most, most),
		0.0,
		clampf(-push.x * data.corner_roll_deg, -most, most)
	)
	var lean := _lean.step(wanted, data.lean_frequency, data.lean_damping, delta)

	_ease_loads(delta, rig)
	var loads := _read_loads(rig)
	# With most feet always down the load hardly changes, so a walk needs more
	# rise per load than a trot to show its step.
	var walk := clampf((rig.duty - 0.5) * 8.0, 0.0, 1.0)
	var bob := loads.x * data.bob_ratio
	bob += _usual_in_walk(loads.x) * (data.walk_bob_ratio - data.bob_ratio) * walk
	front_load = loads.y
	var chest := sin(_time * TAU * data.breath_rate) * data.breath_height * breath
	height = (
		_ground
		- bob * length
		- rig.pace * data.fast_crouch_ratio * length
		+ chest * (1.0 - 0.6 * rig.activity)
	)
	tilt.x = _slope.x * data.ground_tilt + deg_to_rad(lean.x - loads.y * data.load_pitch_deg)
	tilt.z = _slope.y * data.ground_tilt + deg_to_rad(lean.z + loads.z * data.load_roll_deg)


## The load a walk's extra rise is made for hardly leaves its average. Setting off,
## feet come and go out of rhythm and it swings twenty times as far, which would
## throw the trunk about: so the extra rise stops growing there.
func _usual_in_walk(change: float) -> float:
	return change / sqrt(1.0 + pow(change / WALK_LOAD, 2.0))


## Mean footing above the body's origin, and the slope of the plane through
## the feet as pitch (x) and roll (y).
func _read_ground(rig: LegRig) -> void:
	var count := rig.feet.size()
	var total := 0.0
	for i in count:
		total += rig.footing(i)
	var mean := total / count
	var rise := Vector2.ZERO
	var spread := Vector2.ZERO
	for i in count:
		var foot := rig.data.legs[i].foot
		var above := rig.footing(i) - mean
		rise += Vector2(-foot.z, foot.x) * above
		spread += Vector2(foot.z * foot.z, foot.x * foot.x)
	_ground = mean - rig.origin.y
	_slope = Vector2(atan2(rise.x, spread.x), atan2(rise.y, spread.y))


## A step out of rhythm (setting off, a foot caught early, one set down late)
## takes a foot's load away or brings it in one frame, and the trunk would hop
## with it. Weight goes over at the pace of a normal step at the most.
func _ease_loads(delta: float, rig: LegRig) -> void:
	var most := LegRig.PACE_MARGIN * PI * rig.stances_per_second() * delta
	var give := 1.0 - exp(-delta * rig.stances_per_second() / LOAD_LAG)
	for i in _loads.size():
		_paced[i] = move_toward(_paced[i], rig.load_on(i), most)
		_loads[i] = lerpf(_loads[i], _paced[i], give)


## x: total load against its average. y: front minus back. z: left minus right.
func _read_loads(rig: LegRig) -> Vector3:
	var count := rig.feet.size()
	var total := 0.0
	var front := 0.0
	var side := 0.0
	for i in count:
		var weight := _loads[i]
		var foot := rig.data.legs[i].foot
		total += weight
		front += weight * -signf(foot.z)
		side += weight * -signf(foot.x)
	var usual := count * rig.duty * 2.0 / PI
	return Vector3(total / usual - 1.0, front / usual, side / usual) * rig.activity
