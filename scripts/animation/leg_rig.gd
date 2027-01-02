class_name LegRig
extends RefCounted
## Decides where every foot is. Holds no nodes: feed it the body's place each
## frame with [method advance] and read [member feet].
##
## The gait cycle turns with the distance the feet have to cover, not with
## time, so legs match the ground at any speed, in any direction and when
## turning on the spot. A planted foot's position is stored once and not
## touched until it lifts, so it cannot slide.

signal foot_planted(leg: int, position: Vector3)
signal foot_lifted(leg: int, position: Vector3)

enum State { DOWN, SWING, HELD }

## A jump further than this in one step is a teleport: feet are placed anew.
const TELEPORT := 2.5
const VELOCITY_LAG := 0.06
## A carried foot this close to the ground on its way down is set there.
const TOUCH := 0.02
## Seconds a foot set down by an attack stays put before it steps home.
const SETTLE_WAIT := 0.2
## What eases a step out of rhythm may go this much quicker than the quickest part
## of an even gait, so that a steady walk or run is never held up.
const PACE_MARGIN := 1.3
## Strides a second that set the pace when it hardly moves.
const SLOWEST_PACE := 0.8
## Seconds over which a turn is judged before it asks for the other lead.
const BEND_LAG := 0.15

var data: CreatureMotionData
## Height of the ground under a point: func(point: Vector3) -> float.
var ground := Callable()

## World positions of the feet, this frame.
var feet := PackedVector3Array()
var states := PackedInt32Array()
var phases := PackedFloat32Array()
## Progress of each swing, 0..1.
var swings := PackedFloat32Array()
var offsets := PackedFloat32Array()

var origin := Vector3.ZERO
var yaw: float = 0.0
var velocity := Vector3.ZERO
var yaw_rate: float = 0.0
## Speed of the fastest point of the stance, in m/s. Drives the gait.
var foot_speed: float = 0.0
var duty: float = 0.6
var stride: float = 1.0
## Four legs only: a Gait.Quad value, fractional while the gait changes.
var quad_gait: float = 0.0
## Four legs only: the lead each leg canters or gallops on, 1 right and -1 left.
## In between while it changes over.
var leads := Vector4.ONE
## 0 standing, 1 walking or faster.
var activity: float = 0.0
## 0 slow, 1 at the creature's fast gait.
var pace: float = 0.0

var _count: int = 0
var _length: float = 1.0
var _cycle: float = 0.0
var _quad: int = Gait.Quad.WALK
## The lead it is on or going over to.
var _lead: float = 1.0
## The hind leg that has to go over first, or -1 once it is on its way.
var _lead_starts: int = -1
## Legs that go over to _lead in the swing they are in.
var _changing := PackedByteArray()
## Turning speed, smoothed over BEND_LAG.
var _bend: float = 0.0
var _placed := false
var _was_still := true
var _armed := PackedByteArray()
var _from := PackedVector3Array()
var _landing := PackedVector3Array()
var _steps := PackedInt32Array()
## Last weight each foot was carried with, and whether it came down early.
var _held := PackedFloat32Array()
var _touched := PackedByteArray()
var _settle_wait: float = 0.0
var _step_height: float = 0.1
## Furthest flat distance from hip to foot each leg can hold.
var _spans := PackedFloat32Array()
## Rest feet and hip-to-foot offsets turned to the present yaw.
var _arms := PackedVector3Array()
var _hips := PackedVector3Array()


func setup(motion: CreatureMotionData, ground_height: Callable = Callable()) -> void:
	data = motion
	ground = ground_height
	_count = data.legs.size()
	_length = data.leg_length()
	for list: PackedVector3Array in [feet, _from, _landing, _arms, _hips]:
		list.resize(_count)
	for list: PackedFloat32Array in [phases, swings, offsets, _held]:
		list.resize(_count)
	states.resize(_count)
	_armed.resize(_count)
	_changing.resize(_count)
	_touched.resize(_count)
	_steps.resize(_count)
	_spans.resize(_count)
	for i in _count:
		var leg := data.legs[i]
		var drop := leg.hip.y - leg.tip
		var flat := sqrt(maxf(leg.reach() * leg.reach() - drop * drop, 0.01))
		# The last segment tips over the toe toward the body and adds a little.
		_spans[i] = flat + 0.4 * leg.tip
	_placed = false


## Puts every foot at its rest place under the body.
func place(at: Vector3, facing: float) -> void:
	origin = at
	yaw = facing
	_turn_arms()
	velocity = Vector3.ZERO
	yaw_rate = 0.0
	foot_speed = 0.0
	_was_still = true
	for i in _count:
		feet[i] = on_ground(rest_point(i, at, facing))
		_from[i] = feet[i]
		_landing[i] = feet[i]
		states[i] = State.DOWN
		_armed[i] = 0
		_held[i] = 0.0
		_touched[i] = 0
	_settle_wait = 0.0
	_bend = 0.0
	_end_lead_change()
	_placed = true
	_update_gait(0.0)


## Moves the feet for a body now at to, facing facing (yaw, radians).
func advance(delta: float, to: Vector3, facing: float) -> void:
	if not _placed or origin.distance_to(to) > TELEPORT:
		place(to, facing)
		return
	if delta <= 0.0:
		return
	var travel := _track_body(delta, to, facing)
	_update_gait(delta)
	var turn := travel / stride
	var still := foot_speed < data.still_speed
	if _was_still and not still:
		_start_walking()
	_was_still = still
	_cycle = fposmod(_cycle + turn, 1.0)
	for i in _count:
		phases[i] = Gait.phase(_cycle, offsets[i])
		if states[i] == State.SWING:
			_swing(i, delta, turn)
		elif states[i] == State.DOWN:
			_stand(i, still, turn)
	_settle_wait = maxf(_settle_wait - delta, 0.0)
	if still and _settle_wait <= 0.0:
		_tidy_up()


## Takes a foot off its plant and carries it at point: weight 0 leaves it where
## it would stand, 1 puts it at point. Back at 0 it is planted right where it
## was being carried, so a strike lands and stays. For attacks that use the
## feet, and for legs curling in death.
func hold_foot(leg: int, weight: float, point: Vector3, delta: float) -> void:
	var before := _held[leg]
	_held[leg] = weight
	if weight <= 0.0001:
		_held[leg] = 0.0
		_touched[leg] = 0
		if states[leg] == State.HELD:
			_set_down(leg, _from[leg].lerp(point, before))
		return
	if _touched[leg] == 1 and weight <= before:
		return
	_touched[leg] = 0
	if states[leg] != State.HELD:
		states[leg] = State.HELD
		_from[leg] = feet[leg]
		foot_lifted.emit(leg, feet[leg])
	# While the foot is up its landing place drifts to where the body is now.
	var drift := 1.0 - exp(-14.0 * weight * delta)
	_from[leg] = _from[leg].lerp(on_ground(rest_point(leg, origin, yaw)), drift)
	feet[leg] = _from[leg].lerp(point, weight)
	var floor_height := ground_height(feet[leg])
	feet[leg].y = maxf(feet[leg].y, floor_height)
	if weight < before and feet[leg].y < floor_height + TOUCH:
		_touched[leg] = 1
		_set_down(leg, feet[leg])


## Lets go of a planted foot the leg can no longer hold.
func release(leg: int) -> void:
	if states[leg] == State.DOWN:
		_lift(leg, 0.0)


func rest_point(leg: int, at: Vector3, facing: float) -> Vector3:
	return at + data.legs[leg].foot.rotated(Vector3.UP, facing)


func ground_height(point: Vector3) -> float:
	return ground.call(point) if ground.is_valid() else 0.0


func on_ground(point: Vector3) -> Vector3:
	return Vector3(point.x, ground_height(point), point.z)


func feet_down() -> int:
	var count := 0
	for state in states:
		if state == State.DOWN:
			count += 1
	return count


## Load a planted foot carries, 0..1, rising and falling over its stance.
func load_on(leg: int) -> float:
	if states[leg] != State.DOWN or phases[leg] >= duty:
		return 0.0
	return sin(PI * phases[leg] / duty)


## Stances that would fit in a second one after the other: how quick things are
## that happen while a foot stands.
func stances_per_second() -> float:
	return maxf(foot_speed / stride, SLOWEST_PACE) / duty


## Height of the ground a leg stands on or is about to: its share of the tilt.
func footing(leg: int) -> float:
	match states[leg]:
		State.SWING:
			return lerpf(_from[leg].y, _landing[leg].y, swings[leg])
		State.HELD:
			return _from[leg].y
	return feet[leg].y


## Updates velocities and returns how far the busiest foot place moved.
func _track_body(delta: float, to: Vector3, facing: float) -> float:
	var step := to - origin
	step.y = 0.0
	var turned := angle_difference(yaw, facing)
	var travel := step.length()
	if absf(turned) > 0.000001:
		for i in _count:
			var moved := rest_point(i, to, facing) - rest_point(i, origin, yaw)
			moved.y = 0.0
			travel = maxf(travel, moved.length())
	origin = to
	yaw = facing
	if absf(turned) > 0.000001:
		_turn_arms()
	var follow := 1.0 - exp(-delta / VELOCITY_LAG)
	velocity = velocity.lerp(step / delta, follow)
	yaw_rate = lerpf(yaw_rate, turned / delta, follow)
	foot_speed = lerpf(foot_speed, travel / delta, follow)
	return travel


func _turn_arms() -> void:
	var turn := Basis(Vector3.UP, yaw)
	for i in _count:
		_arms[i] = turn * data.legs[i].foot
		_hips[i] = turn * data.legs[i].hip


func _update_gait(delta: float) -> void:
	var froude := Gait.froude(foot_speed, _length)
	activity = smoothstep(data.still_speed, data.still_speed * 6.0, foot_speed)
	pace = clampf(froude / data.fast_froude, 0.0, 1.0)
	if _count == 4:
		_quad = Gait.pick_quad(froude, _quad, data.quad_changes)
		quad_gait = move_toward(quad_gait, _quad, data.gait_change_rate * delta)
		var row := clampi(int(quad_gait), 0, 2)
		duty = lerpf(data.quad_duty[row], data.quad_duty[row + 1], quad_gait - row)
		pace = quad_gait / 3.0
		_update_lead(delta)
	else:
		duty = lerpf(data.duty_slow, data.duty_fast, sqrt(pace))
	Gait.fill_offsets(offsets, _count, quad_gait, data.wave, leads)
	stride = Gait.stride_length(
		foot_speed, _length, data.stride_factor, data.stride_exponent, data.shortest_stride_ratio
	)
	# Short steps when turning on the spot, as animals do.
	var turning := 1.0 - clampf(velocity.length() / maxf(foot_speed, 0.001), 0.0, 1.0)
	stride *= lerpf(1.0, data.turn_stride, turning)
	stride = minf(stride, data.longest_stance_ratio * _length / duty)
	_step_height = _length * lerpf(data.step_height_ratio, data.fast_step_height_ratio, pace)


## Picks the lead for the bend it runs in. A flying change, as a horse does it:
## each leg goes over during its own next swing, the trailing hind leg first, so
## no foot stands longer or shorter than in any other stride.
func _update_lead(delta: float) -> void:
	_bend = lerpf(_bend, yaw_rate, 1.0 - exp(-delta / BEND_LAG))
	var inside := -signf(_bend) if absf(_bend) > data.lead_turn_rate else _lead
	if quad_gait <= Gait.Quad.TROT:
		# No lead to see yet, so it strikes off into the canter on the lead that suits the bend.
		_lead = inside
		_end_lead_change()
		return
	if leads == Vector4.ONE * _lead:
		var trailing := 2 if _lead > 0.0 else 3
		if inside != _lead and states[trailing] == State.DOWN:
			_lead = inside
			_lead_starts = trailing
	for i in _count:
		if _changing[i] == 1:
			leads[i] = lerpf(-_lead, _lead, swings[i]) if states[i] == State.SWING else _lead
			_changing[i] = 1 if states[i] == State.SWING else 0


func _end_lead_change() -> void:
	leads = Vector4.ONE * _lead
	_lead_starts = -1
	_changing.fill(0)


## How much faster than usual a leg swings so that it lands in step with the lead
## it changes to.
func _swing_tempo(leg: int) -> float:
	if _changing[leg] == 0:
		return 1.0
	var row := clampi(int(quad_gait), 0, 2)
	var right := Gait.QUAD_OFFSETS[row].lerp(Gait.QUAD_OFFSETS[row + 1], quad_gait - row)
	var later := Gait.lead_offset(right, leg, _lead) - Gait.lead_offset(right, leg, -_lead)
	return (1.0 - duty) / (1.0 - duty + later)


## Sets off on the leg that lags furthest behind, on this very frame.
func _start_walking() -> void:
	var heading := velocity.normalized()
	var best := 0
	var furthest := -INF
	for i in _count:
		if states[i] != State.DOWN:
			continue
		var away := rest_point(i, origin, yaw) - feet[i]
		var behind := away.dot(heading) if heading != Vector3.ZERO else away.length()
		if behind > furthest + 0.01:
			furthest = behind
			best = i
	_cycle = offsets[best] + duty
	for i in _count:
		var into := Gait.phase(_cycle, offsets[i]) - duty
		_armed[i] = 1 if into < 0.15 * (1.0 - duty) + 0.001 else 0


func _stand(leg: int, still: bool, turn: float) -> void:
	var phase := phases[leg]
	if phase < duty:
		_armed[leg] = 1
	if still:
		return
	if _armed[leg] == 1 and phase >= duty:
		# Only what this frame went past the end of the stance: a foot that is late for
		# its step starts it now, or it would hop to where it should have been by now.
		_lift(leg, minf(phase - duty, turn) / (1.0 - duty))
		return
	# Shoved or turned hard: catch the body before the leg is overstretched.
	var out := feet[leg] - origin
	var away := out - _arms[leg]
	away.y = 0.0
	var limit := 0.66 * data.longest_stance_ratio * _length
	if away.length_squared() > limit * limit and feet_down() > data.fewest_down:
		_lift(leg, 0.0)
		return
	out -= _hips[leg] + away * data.hip_slide
	out.y = 0.0
	limit = 0.96 * _spans[leg]
	if out.length_squared() > limit * limit:
		_lift(leg, 0.0)


## Flat vector from a leg's hip to a point, the hip having slid toward it.
func _hip_offset(leg: int, point: Vector3, at: Vector3, facing: float) -> Vector3:
	var spec := data.legs[leg]
	var out := point - at - spec.hip.rotated(Vector3.UP, facing)
	out -= (point - rest_point(leg, at, facing)) * data.hip_slide
	out.y = 0.0
	return out


func _lift(leg: int, progress: float) -> void:
	states[leg] = State.SWING
	swings[leg] = progress
	_armed[leg] = 0
	_steps[leg] += 1
	_from[leg] = feet[leg]
	_landing[leg] = feet[leg]
	if _count == 4 and leads[leg] != _lead and (_lead_starts < 0 or _lead_starts == leg):
		_lead_starts = -1
		_changing[leg] = 1
	foot_lifted.emit(leg, feet[leg])


func _swing(leg: int, delta: float, turn: float) -> void:
	# The limits are judged on the smoothed speed. Judged frame by frame, a
	# mover that only moves on some frames would swing faster than it walks.
	var tempo := _swing_tempo(leg)
	var rate := foot_speed / (stride * (1.0 - duty)) * tempo
	var gain := turn / (1.0 - duty) * tempo
	var slowest := minf(tempo, 1.0) / data.longest_swing
	if rate <= slowest or rate >= 1.0 / data.shortest_swing:
		rate = clampf(rate, slowest, 1.0 / data.shortest_swing)
		gain = rate * delta
	var left := maxf(1.0 - swings[leg], 0.0)
	var time_left := maxf(left / rate - delta, 0.0)
	swings[leg] += gain
	var place := _landing_place(leg, time_left)
	_landing[leg] = on_ground(place)
	if swings[leg] >= 0.9999:
		_plant(leg, _landing[leg])
		return
	var t := swings[leg]
	var foot := _from[leg].lerp(_landing[leg], t * t * (3.0 - 2.0 * t))
	var lift := _step_height * Gait.swing_lift(t)
	foot.y = maxf(foot.y + lift, ground_height(foot) + 0.4 * lift)
	feet[leg] = foot


## Where the foot should come down: ahead of its rest place by half a stance,
## so the body passes over it, on a path that may curve.
func _landing_place(leg: int, time_left: float) -> Vector3:
	var facing := yaw + yaw_rate * time_left
	var arm := data.legs[leg].foot.rotated(Vector3.UP, facing)
	var place := origin + velocity * time_left + arm
	if foot_speed > 0.001:
		var drift := velocity + Vector3.UP.cross(arm) * yaw_rate
		drift.y = 0.0
		place += (drift / foot_speed).limit_length(1.0) * (0.5 * stride * duty * activity)
	if data.scatter_ratio > 0.0:
		var seed_value := _steps[leg] * 12.9898 + leg * 78.233
		var spread := data.scatter_ratio * _length * activity
		place.x += (fposmod(sin(seed_value) * 43758.5, 1.0) - 0.5) * spread
		place.z += (fposmod(sin(seed_value + 1.7) * 24634.6, 1.0) - 0.5) * spread
	# Never set a foot down where the leg could hardly hold it.
	var ahead := origin + velocity * time_left
	var reach := _hip_offset(leg, place, ahead, facing)
	var most := 0.88 * _spans[leg]
	if reach.length() > most:
		place -= reach * ((1.0 - most / reach.length()) / (1.0 - data.hip_slide))
	return place


func _set_down(leg: int, at: Vector3) -> void:
	_settle_wait = SETTLE_WAIT
	_plant(leg, on_ground(at))


func _plant(leg: int, at: Vector3) -> void:
	states[leg] = State.DOWN
	swings[leg] = 0.0
	feet[leg] = at
	foot_planted.emit(leg, at)


## Standing: feet left in awkward places step home, a few at a time and never
## two neighbours together.
func _tidy_up() -> void:
	var lifted := 0
	for state in states:
		if state == State.SWING:
			lifted += 1
	while lifted < data.settle_feet:
		var worst := -1
		var error := data.settle_ratio * _length
		for i in _count:
			if states[i] != State.DOWN or _neighbour_up(i):
				continue
			var off := feet[i] - rest_point(i, origin, yaw)
			off.y = 0.0
			if off.length() > error:
				error = off.length()
				worst = i
		if worst < 0:
			return
		_lift(worst, 0.0)
		lifted += 1


func _neighbour_up(leg: int) -> bool:
	if states[leg ^ 1] != State.DOWN:
		return true
	if leg >= 2 and states[leg - 2] != State.DOWN:
		return true
	return leg + 2 < _count and states[leg + 2] != State.DOWN
