class_name GroundTravel
extends RefCounted
## Where a body would end up going straight over the ground: up and down what it
## could walk, stopped by what it could not. Asks the physics space only, so the
## body itself stays put. For a Blink, which goes the whole way in one tick.

## Metres over the ground between two looks at how high it lies.
const STRIDE := 0.5
## Times a stride is halved next to something steep, over the whole way. It keeps
## the worst case short: one tick has to pay for all of it.
const CLOSER_LOOKS := 6
## Lifted this far while it goes, so the ground underfoot never catches it.
const LIFT := 0.01
## Ground faces one stride may climb before it counts as blocked.
const FACES := 6
## Metres that don't matter.
const SLACK := 0.001


## The places passed from where the body stands, first to last, going this many
## metres (measured flat, like every dodge distance) along a flat direction. It
## ends early where a wall is met. Gaps are crossed in the air, and ground is found
## again below them if it lies no lower than a walk down could have led.
static func path(body: CharacterBody3D, direction: Vector3, metres: float) -> PackedVector3Array:
	var at := body.global_transform
	var places := PackedVector3Array([at.origin])
	var gone := 0.0
	var airborne := 0.0
	var stride := STRIDE
	var closer_looks := CLOSER_LOOKS
	while gone < metres - SLACK:
		stride = minf(stride, metres - gone)
		var lifted := _slide(body, at, Vector3.UP * LIFT)
		var ahead := _climb(body, lifted, direction, stride)
		var went := (ahead.origin - at.origin).dot(direction)
		var fall := (airborne + went) * tan(body.floor_max_angle) + 2.0 * LIFT
		var under := KinematicCollision3D.new()
		var falls := not body.test_move(ahead, Vector3.DOWN * fall, under)
		var lands := not falls and _is_floor(body, under)
		if not falls and not lands and closer_looks > 0:
			# Something steep below: go up to it in smaller strides, on the ground.
			closer_looks -= 1
			stride *= 0.5
			continue
		if lands:
			ahead.origin += under.get_travel()
			airborne = 0.0
		else:
			# Nothing to stand on: go on level.
			ahead.origin -= lifted.origin - at.origin
			airborne += went
		at = ahead
		places.append(at.origin)
		gone += went
		if went < stride - SLACK:
			break
		stride = STRIDE
	return places


## One stride, turned up along every walkable face it meets.
static func _climb(
	body: CharacterBody3D, from: Transform3D, direction: Vector3, stride: float
) -> Transform3D:
	var at := from
	var left := stride
	var way := direction
	for i in FACES:
		var hit := KinematicCollision3D.new()
		if not body.test_move(at, way * left, hit):
			at.origin += way * left
			return at
		at.origin += hit.get_travel()
		left -= hit.get_travel().dot(direction)
		if left <= SLACK or not _is_floor(body, hit):
			return at
		var up := hit.get_normal()
		way = direction + Vector3.UP * maxf(-up.dot(direction) / up.y, 0.0)
		at = _slide(body, at, Vector3.UP * LIFT)
	return at


static func _slide(body: CharacterBody3D, from: Transform3D, motion: Vector3) -> Transform3D:
	var hit := KinematicCollision3D.new()
	return from.translated(hit.get_travel() if body.test_move(from, motion, hit) else motion)


static func _is_floor(body: CharacterBody3D, hit: KinematicCollision3D) -> bool:
	return hit.get_normal().angle_to(Vector3.UP) <= body.floor_max_angle + 0.01
