class_name GroundSlide
extends RefCounted
## move_and_slide() without its habit of freezing a body at the corner of a prop.
##
## A body that brushes past a box and is within a hair of level with its corner is
## sometimes given no step at all, though its way is free. It reports the floor, or
## the side of the box it could slide along, and stands still for as long as it wants
## to go that way. Lifted by a few millimetres, the same step goes through.

## Metres it is lifted at each try. The snap to the floor takes them back.
## A millimetre, the body's safe margin, is not always enough.
const LIFT := 0.004
## Tries before it gives up for this tick, each from a little higher.
const TRIES := 3
## A step this short, as a share of the one asked for, is no step.
const HELD := 0.02
## Metres a second below which standing still is what was asked for.
const SLOWEST := 0.1


## Moves the body by its velocity over one physics tick, as move_and_slide() does.
static func move(body: CharacterBody3D) -> void:
	var from := body.global_position
	var asked := body.velocity
	var grounded := body.is_on_floor()
	body.move_and_slide()
	if not _is_frozen(body, from, asked):
		return
	for i in TRIES:
		# Set, not moved: a move upward is stopped by the same fault.
		body.global_position = from + Vector3.UP * LIFT * (i + 1)
		body.velocity = asked
		body.move_and_slide()
		if not _is_frozen(body, from, asked):
			break
	if _is_frozen(body, from, asked):
		# Held by something real after all: he stays where he stood.
		body.global_position = from
	if grounded:
		body.apply_floor_snap()


## True when the walls it touches leave it a way to go and it still stands
## where it stood.
static func _is_frozen(body: CharacterBody3D, from: Vector3, asked: Vector3) -> bool:
	var speed := _way_left(body, Vector3(asked.x, 0.0, asked.z)).length()
	if speed < SLOWEST:
		return false
	var went := body.global_position - from
	var step := speed * body.get_physics_process_delta_time()
	return Vector2(went.x, went.z).length() < step * HELD


## What is left of a level velocity once every wall touched has taken its part.
## Nothing, when two walls close the way between them, or when it runs so nearly
## straight into one that Godot stands it still on purpose.
static func _way_left(body: CharacterBody3D, asked: Vector3) -> Vector3:
	var walls: Array[Vector3] = []
	for i in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		for k in hit.get_collision_count():
			var normal := hit.get_normal(k)
			if normal.angle_to(Vector3.UP) > body.floor_max_angle:
				walls.append(Vector3(normal.x, 0.0, normal.z).normalized())
	for wall in walls:
		if asked.angle_to(-wall) < body.wall_min_slide_angle:
			return Vector3.ZERO
	var left := asked
	for wall in walls:
		if left.dot(wall) < 0.0:
			left = left.slide(wall)
	for wall in walls:
		if left.dot(wall) < -SLOWEST:
			return Vector3.ZERO
	return left
