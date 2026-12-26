class_name HangingChain
extends RefCounted
## A short chain of points that hangs, swings and drags (Verlet, fixed inner
## step). Drives bones; allocates nothing after setup.

const TICK := 1.0 / 120.0
const PASSES := 4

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
var _spare: float = 0.0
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
	_spare = 0.0


func advance(delta: float, anchor: Vector3) -> void:
	if anchor.distance_to(_last_anchor) > 2.0:
		reset(anchor)
	_spare += delta
	var ticks := int(_spare / TICK)
	_spare -= ticks * TICK
	for tick in ticks:
		var held := _last_anchor.lerp(anchor, float(tick + 1) / ticks)
		_tick(held)
	if ticks > 0:
		_last_anchor = anchor
	points[0] = anchor


func _tick(anchor: Vector3) -> void:
	var keep := exp(-air_drag * TICK)
	var fall := Vector3.DOWN * (gravity * TICK * TICK)
	var low := floor_height + 0.03
	for i in range(1, points.size()):
		var at := points[i]
		var move := (at - _before[i]) * keep
		if at.y <= low + 0.002:
			# Dragging on the ground.
			move *= 0.8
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
