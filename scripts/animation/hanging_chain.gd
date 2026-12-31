class_name HangingChain
extends RefCounted
## A short chain of points that hangs, swings and drags (Verlet). Drives bones;
## allocates nothing after setup.
##
## A frame is cut into whole inner steps, as near to TICK as they fit. With steps of
## exactly TICK the time left over was made up on a later frame, and at 144 frames a
## second the chain jerked up to 6 cm back and forth behind a galloping horse.

const TICK := 1.0 / 120.0
## Share of its speed a link keeps over one TICK on the ground.
const DRAG_KEPT := 0.8
const PASSES := 4
## A frame shorter than this waits for the next one: the pull that keeps the links together
## within so short a step would throw them about in a longer one after it.
const SHORTEST := TICK / 4.0

var points := PackedVector3Array()
var link: float = 0.1
## Height of the floor under the chain.
var floor_height: float = 0.0
var gravity: float = 11.0
var air_drag: float = 1.6
## A ball the chain can't pass through (the chest it hangs in front of).
var bumper := Vector3.ZERO
var bumper_radius: float = 0.0

var _before := PackedVector3Array()
## Length of the inner step before, in seconds.
var _last_step: float = TICK
## Time of frames too short for a step.
var _owed: float = 0.0
var _last_anchor := Vector3.ZERO


func setup(count: int, link_length: float, anchor: Vector3) -> void:
	link = link_length
	points.resize(count)
	_before.resize(count)
	reset(anchor)


func reset(anchor: Vector3) -> void:
	for i in points.size():
		points[i] = anchor + Vector3.DOWN * (link * i)
		_before[i] = points[i]
	_last_anchor = anchor
	_last_step = TICK
	_owed = 0.0


func advance(delta: float, anchor: Vector3) -> void:
	if anchor.distance_to(_last_anchor) > 2.0:
		reset(anchor)
	delta += _owed
	_owed = 0.0
	if delta < SHORTEST:
		_owed = delta
		points[0] = anchor
		return
	var steps := maxi(1, roundi(delta / TICK))
	var step := delta / steps
	for i in steps:
		_tick(_last_anchor.lerp(anchor, float(i + 1) / steps), step)
	_last_anchor = anchor


func _tick(anchor: Vector3, step: float) -> void:
	# The way a link went in the step before counts for as much of this one as fits.
	var keep := exp(-air_drag * step) * step / _last_step
	var fall := Vector3.DOWN * (gravity * step * (step + _last_step) * 0.5)
	var dragged := pow(DRAG_KEPT, step / TICK)
	_last_step = step
	var low := floor_height + 0.03
	for i in range(1, points.size()):
		var at := points[i]
		var move := (at - _before[i]) * keep
		if at.y <= low + 0.002:
			# Dragging on the ground.
			move *= dragged
		_before[i] = at
		points[i] = at + move + fall
	points[0] = anchor
	var last := points.size() - 1
	for p in PASSES:
		var here := anchor
		for i in last:
			var next := points[i + 1]
			var gap := next - here
			var long := maxf(gap.length(), 0.0001)
			var fix := gap * ((long - link) / long)
			if i > 0:
				fix *= 0.5
				points[i] = here + fix
			here = next - fix
		points[last] = here
	for i in range(1, points.size()):
		var out := points[i] - bumper
		if out.length_squared() < bumper_radius * bumper_radius:
			points[i] = bumper + out.normalized() * bumper_radius
		points[i].y = maxf(points[i].y, low)
