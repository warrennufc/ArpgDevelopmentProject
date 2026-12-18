class_name IsometricCamera
extends Node3D
## Camera rig that follows a target from a fixed isometric angle.
##
## The rig node holds the yaw/pitch rotation; its child Camera3D sits
## [member distance] units back along the rig's local +Z axis and uses an
## orthographic projection for the classic isometric look.

## Node the camera follows (usually the player).
@export var target_path: NodePath
## Horizontal angle of the view. 45 degrees gives the classic diamond grid.
@export_range(0.0, 360.0) var yaw_degrees: float = 45.0
## Downward tilt. 35.264 degrees is "true" isometric; 30 is a common game look.
@export_range(10.0, 80.0) var pitch_degrees: float = 35.264
## How far the camera sits from the target along its view axis.
@export var distance: float = 40.0
## Orthographic view height in world units (smaller = more zoomed in).
@export var ortho_size: float = 18.0
@export var min_ortho_size: float = 10.0
@export var max_ortho_size: float = 32.0
@export var zoom_step: float = 1.5
## Higher values follow the target more tightly.
@export var follow_speed: float = 8.0

var _target: Node3D

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	apply_view_angles()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ortho_size
	camera.position = Vector3(0.0, 0.0, distance)
	camera.far = distance * 4.0
	_target = get_node_or_null(target_path) as Node3D
	if _target:
		global_position = _target.global_position


func _process(delta: float) -> void:
	if _target == null:
		return
	var weight := 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(_target.global_position, weight)


func _unhandled_input(event: InputEvent) -> void:
	var mouse_button := event as InputEventMouseButton
	if mouse_button == null or not mouse_button.pressed:
		return
	if mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP:
		set_zoom(ortho_size - zoom_step)
	elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		set_zoom(ortho_size + zoom_step)


func apply_view_angles() -> void:
	rotation_degrees = Vector3(-pitch_degrees, yaw_degrees, 0.0)


func set_zoom(new_size: float) -> void:
	ortho_size = clampf(new_size, min_ortho_size, max_ortho_size)
	if camera:
		camera.size = ortho_size


func get_target() -> Node3D:
	return _target


## Converts a 2D input vector (x = right, y = down, as returned by
## Input.get_vector) into a world-space direction on the ground plane that
## matches what the player sees on screen for a camera with the given yaw.
static func screen_to_world_direction(input: Vector2, yaw_deg: float) -> Vector3:
	var direction := Vector3(input.x, 0.0, input.y)
	return direction.rotated(Vector3.UP, deg_to_rad(yaw_deg))
