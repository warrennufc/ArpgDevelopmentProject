class_name GroundSlide
extends RefCounted
## move_and_slide() without its habit of freezing a body at the corner of a prop.
##
## A body that brushes past a box and is within a hair of level with its corner is
## sometimes given no step at all, though its way is free. It reports only the floor
## as touched, and stands still for as long as it wants to go that way. Lifted by a
## few millimetres, the same step goes through.

## Metres it is lifted. The snap to the floor takes them back on the same tick.
## A millimetre, the body's safe margin, is not always enough.
const LIFT := 0.004
## A step this short, as a share of the one asked for, is no step.
const HELD := 0.02
## Metres a second below which standing still is what was asked for.
const SLOWEST := 0.1


## Moves the body by its velocity over one physics tick, as move_and_slide() does.
static func move(body: CharacterBody3D) -> void:
	var from := body.global_position
	var asked := body.velocity
	body.move_and_slide()
	if not _is_frozen(body, from, asked):
		return
	# Set, not moved: a move upward is stopped by the same fault.
	body.global_position.y += LIFT
	body.velocity = asked
	body.move_and_slide()


## True when it wanted to go, touches no wall and still stands where it stood.
static func _is_frozen(body: CharacterBody3D, from: Vector3, asked: Vector3) -> bool:
	var speed := Vector2(asked.x, asked.z).length()
	if speed < SLOWEST or not body.is_on_floor() or body.is_on_wall():
		return false
	var went := body.global_position - from
	var step := speed * body.get_physics_process_delta_time()
	return Vector2(went.x, went.z).length() < step * HELD
