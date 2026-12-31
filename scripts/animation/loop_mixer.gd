class_name LoopMixer
extends RefCounted
## Chooses how much of each walking and running loop to show for a speed and a
## direction of the legs, and bends the path of the feet so that their stance
## covers the ground exactly. Phase 0 of every loop is the left foot landing.
##
## Loops are sorted into gaits by speed and into a forward and a backward family.
## Within a gait the two loops either side of the direction share the work; what
## no loop covers is made by turning the feet's path about the middle of it.

const BINS := 24
const SIDES: Array[int] = [0, 1]
## Native speeds in metres per second where a new gait starts.
const GAITS: Array[float] = [0.0, 2.0, 4.5]


## Loops of about the same speed, sorted by direction.
class SpeedBand:
	var members: PackedInt32Array = []
	## Direction of each, clockwise in radians from the middle of the family.
	var angles: PackedFloat32Array = []


var loops: Array[ClipLibrary.Clip] = []
var weights := PackedFloat32Array()
## Metres the feet travel in one cycle, in the frame of the hips, and cycles per
## second, both as blended.
var stride := Vector3.ZERO
var cadence := 1.0
## How the path of the feet is turned (radians, yaw) and stretched.
var turn := 0.0
var stretch := 1.0

var _families: Array[Array] = [[], []]
var _goal := PackedFloat32Array()
var _starts: Array[PackedFloat32Array] = [[], []]
var _lengths: Array[PackedFloat32Array] = [[], []]
var _strides := PackedVector3Array()
## Ball of each foot at BINS phases of every loop, and in the middle of stance.
var _balls: Array[PackedVector3Array] = [[], []]
var _middles: Array[PackedVector3Array] = [[], []]
## Where each foot points there, seen from above: yaw against the hips.
var _headings: Array[PackedFloat32Array] = [[], []]


func _init(library: ClipLibrary, rig: HeroRig) -> void:
	loops = library.loops()
	weights.resize(loops.size())
	_goal.resize(loops.size())
	for family in 2:
		for _gait in GAITS:
			_families[family].append(SpeedBand.new())
	var pose := rig.new_pose()
	var foot := HeroRig.FootPose.new()
	for i in loops.size():
		var loop := loops[i]
		_sort_in(i)
		var yaw := -deg_to_rad(loop.direction)
		var length := loop.native_speed * loop.length
		_strides.append(LocomotionMath.direction_of(yaw) * length)
		var alone: Array[ClipLibrary.Clip] = [loop]
		for bin in BINS:
			rig.sample(pose, alone, PackedFloat32Array([1.0]), float(bin) / BINS)
			for side in SIDES:
				_balls[side].append(rig.foot_pose(pose, side, foot).ball)
		for side in SIDES:
			var window := loop.window(side)
			_starts[side].append(window.x)
			_lengths[side].append(window.y)
			rig.sample(pose, alone, PackedFloat32Array([1.0]), fposmod(window.x + window.y / 2, 1))
			rig.foot_pose(pose, side, foot)
			_middles[side].append(LocomotionMath.flat(foot.ball))
			var sole := foot.foot * (rig.legs[side].ball - rig.legs[side].heel)
			_headings[side].append(LocomotionMath.yaw_of(sole))


func _sort_in(index: int) -> void:
	var loop := loops[index]
	for family in 2:
		var angle := wrapf(deg_to_rad(loop.direction) - family * PI, -PI, PI)
		if absf(angle) > PI / 2.0 + 0.01:
			continue
		var place := GAITS.size() - 1
		while loop.native_speed < GAITS[place]:
			place -= 1
		var gait: SpeedBand = _families[family][place]
		var at := gait.angles.bsearch(angle)
		gait.angles.insert(at, angle)
		gait.members.insert(at, index)


## Sets the shares for a speed (metres per second) and a direction of the legs
## relative to the hips (radians clockwise). keep is the part of the old shares
## that stays this tick: 0 switches at once.
func choose(speed: float, clockwise: float, keep: float) -> void:
	_set_goal(speed, clockwise)
	stride = Vector3.ZERO
	cadence = 0.0
	for i in weights.size():
		weights[i] = lerpf(_goal[i], weights[i], keep)
		stride += _strides[i] * weights[i]
		cadence += weights[i] / loops[i].length


## Shares that a speed and a direction of the legs ask for in the end.
func _set_goal(speed: float, clockwise: float) -> void:
	_goal.fill(0.0)
	var backward := smoothstep(PI / 3.0, PI * 2.0 / 3.0, absf(wrapf(clockwise, -PI, PI)))
	if backward < 1.0:
		_share_family(0, speed, wrapf(clockwise, -PI, PI), 1.0 - backward)
	if backward > 0.0:
		_share_family(1, speed, wrapf(clockwise - PI, -PI, PI), backward)


## Where a foot points against the hips in the middle of its stance, as blended.
func heading(side: int) -> float:
	var turned := 0.0
	for i in weights.size():
		turned += _headings[side][i] * weights[i]
	return turned


## How much further round a foot will point against the hips, in the middle of its
## stance, once the shares have settled on a speed and a direction of the legs.
func heading_to_come(side: int, speed: float, clockwise: float) -> float:
	_set_goal(speed, clockwise)
	var turned := 0.0
	for i in weights.size():
		turned += _headings[side][i] * (_goal[i] - weights[i])
	return turned


func _share_family(family: int, speed: float, angle: float, share: float) -> void:
	var below: SpeedBand = null
	var below_speed := 0.0
	for gait: SpeedBand in _families[family]:
		if gait.members.is_empty():
			continue
		var gait_speed := _speed_of(gait, angle)
		if speed < gait_speed:
			var up := 1.0
			if below != null:
				up = inverse_lerp(below_speed, gait_speed, speed)
				_share_gait(below, angle, share * (1.0 - up))
			_share_gait(gait, angle, share * up)
			return
		below = gait
		below_speed = gait_speed
	if below != null:
		_share_gait(below, angle, share)


func _speed_of(gait: SpeedBand, angle: float) -> float:
	var at := _place(gait, angle)
	var low := loops[gait.members[int(at)]].native_speed
	var high := loops[gait.members[mini(int(at) + 1, gait.members.size() - 1)]].native_speed
	return lerpf(low, high, at - floorf(at))


func _share_gait(gait: SpeedBand, angle: float, share: float) -> void:
	var at := _place(gait, angle)
	_goal[gait.members[int(at)]] += share * (1.0 - at + floorf(at))
	if at > floorf(at):
		_goal[gait.members[int(at) + 1]] += share * (at - floorf(at))


## Place of an angle among a gait's loops: 1.25 is a quarter past the second.
static func _place(gait: SpeedBand, angle: float) -> float:
	for i in gait.angles.size():
		if angle < gait.angles[i]:
			if i == 0:
				return 0.0
			return i - 1 + inverse_lerp(gait.angles[i - 1], gait.angles[i], angle)
	return gait.angles.size() - 1.0


## Bends the path of the feet to a ground speed: travel is where the capsule
## goes in one cycle, in the frame of the hips. keep is the part of the old bend
## that stays this tick.
func fit(travel: Vector3, most_stretch: float, most_turn: float, keep: float) -> void:
	var old_stretch := stretch
	var old_turn := turn
	var own := stride.length()
	var asked := travel.length()
	# Loops that pull against each other, as in the middle of a pivot, have no
	# path worth bending.
	var firm := smoothstep(0.25, 0.8, own)
	stretch = lerpf(1.0, clampf(asked / maxf(own, 0.01), 0.0, most_stretch), firm)
	turn = 0.0
	if asked > 0.01:
		var gap := wrapf(LocomotionMath.yaw_of(travel) - LocomotionMath.yaw_of(stride), -PI, PI)
		# Past what a leg can turn it fades out again, so half a turn never flips it.
		var fade := 1.0 - smoothstep(most_turn, most_turn * 2.0, absf(gap))
		turn = clampf(gap, -most_turn, most_turn) * firm * fade
	stretch = lerpf(stretch, old_stretch, keep)
	turn = lerpf(turn, old_turn, keep)


## Where the bent path puts a ball of the foot that the loops have at ball.
func bend(ball: Vector3, side: int) -> Vector3:
	var middle := Vector3.ZERO
	for i in weights.size():
		middle += _middles[side][i] * weights[i]
	var from := ball - middle
	var bent := Quaternion(Vector3.UP, turn) * Vector3(from.x, 0.0, from.z) * stretch
	return Vector3(middle.x + bent.x, ball.y, middle.z + bent.z)


## Planted window of a foot as (start, length) in phase.
func window(side: int) -> Vector2:
	var length := 0.0
	var start := Vector2.ZERO
	for i in weights.size():
		length += _lengths[side][i] * weights[i]
		start += Vector2.from_angle(_starts[side][i] * TAU) * weights[i]
	return Vector2(fposmod(start.angle() / TAU, 1.0), length)


## Phase whose feet are nearest to these two places, in the frame of the hips.
func closest_phase(left: Vector3, right: Vector3) -> float:
	var best := 0
	var best_cost := INF
	for bin in BINS:
		var balls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		for i in weights.size():
			if weights[i] > 0.0:
				for side in SIDES:
					balls[side] += _balls[side][i * BINS + bin] * weights[i]
		var cost := balls[0].distance_squared_to(left) + balls[1].distance_squared_to(right)
		if cost < best_cost:
			best_cost = cost
			best = bin
	return float(best) / BINS
