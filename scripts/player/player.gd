class_name Player
extends CharacterBody3D
## Player character: camera-relative WASD movement plus click-to-move.
##
## Movement maths lives in small static functions so it can be unit tested
## without a running scene.

## Emitted when the player starts or stops moving.
signal moving_changed(is_moving: bool)

@export var move_speed: float = 6.0
@export var sprint_multiplier: float = 1.6
## Units per second squared used to reach the target speed.
@export var acceleration: float = 40.0
## How quickly the character turns to face its movement direction.
@export var turn_speed: float = 12.0
## Must match the camera rig's yaw so "up" on the keyboard is "up" on screen.
@export var camera_yaw_degrees: float = 45.0
## Distance at which click-to-move considers the destination reached.
@export var arrive_distance: float = 0.2

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _move_target: Vector3
var _has_move_target := false
var _was_moving := false

@onready var needs: SurvivalNeeds = get_node_or_null("SurvivalNeeds")


func _physics_process(delta: float) -> void:
	if Input.is_action_pressed("move_to_cursor"):
		_update_move_target_from_cursor()

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := IsometricCamera.screen_to_world_direction(input, camera_yaw_degrees)
	if direction != Vector3.ZERO:
		_has_move_target = false
	elif _has_move_target:
		direction = direction_to_target(global_position, _move_target, arrive_distance)
		if direction == Vector3.ZERO:
			_has_move_target = false

	var sprinting := Input.is_action_pressed("sprint")
	var speed := move_speed * (sprint_multiplier if sprinting else 1.0)
	var planar := compute_planar_velocity(velocity, direction, speed, acceleration, delta)
	velocity.x = planar.x
	velocity.z = planar.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()

	if direction != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, facing_yaw(direction), 1.0 - exp(-turn_speed * delta))

	var is_moving := planar.length() > 0.05
	if is_moving != _was_moving:
		_was_moving = is_moving
		moving_changed.emit(is_moving)
	if needs:
		needs.activity_multiplier = 1.5 if (is_moving and sprinting) else 1.0


## Sends the player walking to a world position (used by click-to-move and,
## later, by scripted story moments).
func set_move_target(point: Vector3) -> void:
	_move_target = Vector3(point.x, global_position.y, point.z)
	_has_move_target = true


func has_move_target() -> bool:
	return _has_move_target


func _update_move_target_from_cursor() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var ground := Plane(Vector3.UP, global_position.y)
	var origin := cam.project_ray_origin(mouse)
	var hit: Variant = ground.intersects_ray(origin, cam.project_ray_normal(mouse))
	if hit != null:
		set_move_target(hit)


## Moves the current horizontal velocity toward direction * speed.
static func compute_planar_velocity(
	current: Vector3, direction: Vector3, speed: float, accel: float, delta: float
) -> Vector3:
	var flat_direction := Vector3(direction.x, 0.0, direction.z)
	if flat_direction.length() > 1.0:
		flat_direction = flat_direction.normalized()
	var target := flat_direction * speed
	var planar := Vector3(current.x, 0.0, current.z)
	return planar.move_toward(target, accel * delta)


## Y rotation (radians) that makes a node whose front is -Z face direction.
static func facing_yaw(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## Unit direction from position to target on the ground plane, or ZERO when
## within arrive_distance.
static func direction_to_target(position: Vector3, target: Vector3, arrive: float) -> Vector3:
	var offset := Vector3(target.x - position.x, 0.0, target.z - position.z)
	if offset.length() <= arrive:
		return Vector3.ZERO
	return offset.normalized()
