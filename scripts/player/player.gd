class_name Player
extends CharacterBody3D
## Player character: movement and facing per Spec 0001 (movement and camera).
##
## Two control schemes: WASD with the hero facing the mouse cursor (default),
## or click to move. Movement maths lives in small static functions so it can
## be unit tested without a running scene.

## Emitted when the player starts or stops moving.
signal moving_changed(is_moving: bool)

enum ControlScheme { WASD_MOUSE_AIM, CLICK_TO_MOVE }

const MOVE_ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right", &"move_to_cursor"
]

@export var control_scheme := ControlScheme.WASD_MOUSE_AIM
## Base run speed in m/s. Gear, passives and buffs add to it through [member stats].
@export var move_speed: float = 6.0
## Cap on summed movement speed bonuses (+0.5 = at most 1.5x base speed).
@export var max_speed_bonus: float = 0.5
## Floor for summed slows (-0.7 = at least 0.3x base speed).
@export var min_speed_bonus: float = -0.7
## m/s² when setting off from standing, at base speed. The push eases off as the
## hero nears top speed (see [member acceleration_ease]): about 0.3 s to full run.
@export var acceleration: float = 30.0
## Share of [member acceleration] still pushing at top speed (1.0 = no easing).
## Lower values give a softer last stretch up to full speed.
@export var acceleration_ease: float = 0.35
## m/s² used to stop when there is no input, at base speed.
@export var deceleration: float = 80.0
## Exponential turn rate (1/s).
@export var turn_speed: float = 18.0
## Must match the camera rig's yaw so "up" on the keyboard is "up" on screen.
@export var camera_yaw_degrees: float = 45.0
## Distance at which click-to-move considers the destination reached.
@export var arrive_distance: float = 0.2
## Seconds the ground marker stays where the player clicked to move.
@export var click_marker_time: float = 0.4

## Movement speed bonuses and slows. Never write move_speed from outside.
var stats := MovementStats.new()

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _move_target: Vector3
var _has_move_target := false
var _was_moving := false

@onready var health: Health = get_node_or_null("Health")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_movement_input()


func _physics_process(delta: float) -> void:
	var cursor: Variant = _cursor_ground_point()
	if control_scheme == ControlScheme.CLICK_TO_MOVE:
		if cursor != null and Input.is_action_pressed("move_to_cursor"):
			set_move_target(cursor)
			if Input.is_action_just_pressed("move_to_cursor"):
				# Mark where the hero will stop, which is the click unless it
				# was off the walkable ground.
				spawn_click_marker(_move_target)

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := IsometricCamera.screen_to_world_direction(input, camera_yaw_degrees)
	_step(direction, delta)
	move_and_slide()

	var aim := Vector3.ZERO
	if control_scheme == ControlScheme.WASD_MOUSE_AIM and cursor != null:
		aim = (cursor as Vector3) - global_position
	update_facing(aim, delta)


## Turns the hero toward aim (WASD + aim) or its movement (click to move).
## Rotation starts on the same frame, so aim input has no dead frames.
func update_facing(aim: Vector3, delta: float) -> void:
	var face := facing_direction(control_scheme, velocity, aim)
	if face != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, facing_yaw(face), 1.0 - exp(-turn_speed * delta))


## Shows a short-lived ground marker where the player clicked to move.
func spawn_click_marker(point: Vector3) -> ClickMarker:
	var marker := ClickMarker.new()
	marker.lifetime = click_marker_time
	var parent := get_parent() if get_parent() != null else self
	parent.add_child(marker)
	marker.global_position = Vector3(point.x, point.y + 0.02, point.z)
	return marker


## One movement step without move_and_slide, so tests can drive it.
## wasd_direction is the world-space keyboard direction (ZERO for none).
func _step(wasd_direction: Vector3, delta: float) -> void:
	var direction := wasd_direction
	if direction != Vector3.ZERO:
		_has_move_target = false
	elif _has_move_target:
		direction = direction_to_target(global_position, _move_target, arrive_distance)
		if direction == Vector3.ZERO:
			_has_move_target = false
			velocity.x = 0.0
			velocity.z = 0.0

	var speed := get_effective_move_speed()
	var factor := speed / move_speed if move_speed > 0.0 else 1.0
	if _has_move_target:
		var remaining := global_position.distance_to(_move_target) - arrive_distance
		speed = arrival_speed(speed, remaining, deceleration * factor)
	var planar := compute_planar_velocity(
		velocity,
		direction,
		speed,
		acceleration * factor,
		deceleration * factor,
		delta,
		acceleration_ease
	)
	velocity.x = planar.x
	velocity.z = planar.z
	if is_inside_tree() and is_on_floor():
		velocity.y = 0.0
	elif is_inside_tree():
		velocity.y -= _gravity * delta

	var is_moving := planar.length() > 0.05
	if is_moving != _was_moving:
		_was_moving = is_moving
		moving_changed.emit(is_moving)


## Planar (ground) speed in m/s after this frame's step, with every bonus,
## slow, ease-in and arrival braking applied. The one source of truth for
## animation playback rate and QA's foot-slide checks; ignores falling.
func current_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Base speed with every gear, passive and buff bonus applied once.
func get_effective_move_speed() -> float:
	return MovementStats.effective_speed(
		move_speed, stats.total_bonus(), min_speed_bonus, max_speed_bonus
	)


## Sends the player walking to a world position (used by click-to-move and,
## later, by scripted story moments). A point the hero can't reach becomes
## the nearest reachable one (#87).
func set_move_target(point: Vector3) -> void:
	var reachable := reachable_point(point)
	_move_target = Vector3(reachable.x, global_position.y, reachable.z)
	_has_move_target = true


## The nearest point on this world's navigation map, or the point itself when
## the world has no live navigation region (unit tests, empty scenes). A level
## that was just freed keeps its region in the map until the next sync, and
## the map then answers the origin, so a point owned by no live node is ignored.
func reachable_point(point: Vector3) -> Vector3:
	if not is_inside_tree():
		return point
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	var region := NavigationServer3D.map_get_closest_point_owner(map, point)
	if not is_live_region(map, region):
		return point
	return NavigationServer3D.map_get_closest_point(map, point)


## True when `region` is still on `map` and owned by a live node. Until the
## next sync the map can answer with a region that was already freed, and
## asking the server about a freed region logs an engine error, so the map's
## own region list is checked first.
static func is_live_region(map: RID, region: RID) -> bool:
	if not region.is_valid() or not region in NavigationServer3D.map_get_regions(map):
		return false
	return is_instance_id_valid(NavigationServer3D.region_get_owner_id(region))


## Where click-to-move is heading (meaningful while has_move_target()).
func get_move_target() -> Vector3:
	return _move_target


func has_move_target() -> bool:
	return _has_move_target


func clear_move_target() -> void:
	_has_move_target = false


## Lets go of every movement action and destination, so the hero stops.
## Called when the window loses focus.
func release_movement_input() -> void:
	for action in MOVE_ACTIONS:
		if InputMap.has_action(action):
			Input.action_release(action)
	_has_move_target = false


func _cursor_ground_point() -> Variant:
	if not is_inside_tree():
		return null
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mouse := get_viewport().get_mouse_position()
	var ground := Plane(Vector3.UP, global_position.y)
	return ground.intersects_ray(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))


## Moves the current horizontal velocity toward direction * speed, using
## accel while there is input and decel when there is none. With input, the push
## fades from accel (standing) to accel * ease (at top speed), so the hero builds
## up to a run instead of snapping to it, but still moves on the first frame.
static func compute_planar_velocity(
	current: Vector3,
	direction: Vector3,
	speed: float,
	accel: float,
	decel: float,
	delta: float,
	ease: float = 1.0
) -> Vector3:
	var flat_direction := Vector3(direction.x, 0.0, direction.z)
	if flat_direction.length() > 1.0:
		flat_direction = flat_direction.normalized()
	var target := flat_direction * speed
	var planar := Vector3(current.x, 0.0, current.z)
	var rate := decel
	if flat_direction != Vector3.ZERO:
		var along := clampf(planar.dot(flat_direction.normalized()) / maxf(speed, 0.001), 0.0, 1.0)
		rate = accel * lerpf(1.0, ease, along)
	return planar.move_toward(target, rate * delta)


## Top speed that still lets the hero stop within remaining metres, so
## click-to-move slows into its destination instead of overshooting it.
static func arrival_speed(speed: float, remaining: float, decel: float) -> float:
	return minf(speed, sqrt(maxf(remaining, 0.0) * 2.0 * decel))


## Ground direction the hero should face: the cursor in WASD + aim mode
## (also while moving the other way), otherwise the movement direction.
## Returns ZERO when there is nothing to face, so the hero keeps its heading.
static func facing_direction(scheme: ControlScheme, velocity: Vector3, aim: Vector3) -> Vector3:
	var flat_aim := Vector3(aim.x, 0.0, aim.z)
	if scheme == ControlScheme.WASD_MOUSE_AIM and flat_aim.length() > 0.01:
		return flat_aim.normalized()
	var flat_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if scheme == ControlScheme.CLICK_TO_MOVE and flat_velocity.length() > 0.05:
		return flat_velocity.normalized()
	return Vector3.ZERO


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
