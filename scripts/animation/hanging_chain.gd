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
## Furthest the anchor may go in one frame (m) before the chain hangs anew where it is.
const TELEPORT := 2.0
## Longest a link ever gets, in links. The passes alone let a hard jerk stretch the chain to
## twice its length, and it snaps back.
const MOST_STRETCH := 1.15

var points := PackedVector3Array()
var link: float = 0.1
## Height of the floor under the chain.
var floor_height: float = 0.0
var gravity: float = 11.0
var air_drag: float = 1.6
## A ball the chain can't pass through (the chest it hangs in front of).
var bumper := Vector3.ZERO
var bumper_radius: float = 0.0
## Limbs it can't pass through either: each from one point to the next, two points and one
## radius for each. setup() never clears them; move the points before advance().
var limbs := PackedVector3Array()
var limb_radii := PackedFloat32Array()
## Links stay this stiff: every second point keeps this many links apart, so the chain
## bends but can't fold up into a ball. 0: as limp as a thread. 2: a rod.
var least_bend: float = 0.0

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
	if anchor.distance_to(_last_anchor) > TELEPORT:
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
		if least_bend > 0.0:
			_open_out()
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
	var longest := MOST_STRETCH * link
	for i in last:
		var gap := points[i + 1] - points[i]
		if gap.length_squared() > longest * longest:
			points[i + 1] = points[i] + gap.normalized() * longest
	for i in range(1, points.size()):
		var out := points[i] - bumper
		if out.length_squared() < bumper_radius * bumper_radius:
			points[i] = bumper + out.normalized() * bumper_radius
		points[i].y = maxf(points[i].y, low)
	if not limbs.is_empty():
		_keep_off_limbs()


## Spreads points two links apart that the chain has folded onto each other.
func _open_out() -> void:
	var least := least_bend * link
	for i in points.size() - 2:
		var gap := points[i + 2] - points[i]
		var long := gap.length_squared()
		if long >= least * least:
			continue
		long = sqrt(long)
		# Folded flat it has no way to go: any will do.
		var way := gap / long if long > 0.0001 else Vector3.RIGHT
		var push := way * (least - long)
		if i > 0:
			push *= 0.5
			points[i] -= push
		points[i + 2] += push


func _keep_off_limbs() -> void:
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	for k in limb_radii.size():
		var radius := limb_radii[k]
		var from := limbs[2 * k]
		var along := limbs[2 * k + 1] - from
		# Most of the time it hangs well clear of them all.
		if not box.grow(radius).intersects(AABB(from, along).abs()):
			continue
		var long := maxf(along.length_squared(), 0.0001)
		for i in range(1, points.size()):
			var out := points[i] - from
			out -= along * clampf(out.dot(along) / long, 0.0, 1.0)
			if out.length_squared() < radius * radius:
				points[i] += out.normalized() * (radius - out.length())
