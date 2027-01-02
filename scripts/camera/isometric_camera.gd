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
## Orthographic view height in world units. Fixed: there is no zoom (Spec 0001).
@export var ortho_size: float = 18.0
## Exponential follow rate (1/s); 10 catches up about 95% in 0.3 s.
@export var follow_speed: float = 10.0

var _target: Node3D

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	apply_view_angles()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ortho_size
	camera.position = Vector3(0.0, 0.0, distance)
	camera.far = distance * 4.0
	# The rig moves every render frame in _process, so physics interpolation
	# must not smooth it a second time (Godot docs, physics interpolation:
	# cameras). It follows the target's interpolated position instead.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_node_or_null(target_path) as Node3D
	if _target:
		global_position = _target.global_position
	var picture := PaintedPicture.new()
	picture.hero = _target
	add_child(picture)


func _process(delta: float) -> void:
	if _target == null:
		return
	global_position = follow_step(global_position, follow_point(), follow_speed, delta)


## Where the rig is heading this render frame: the target's position blended
## between the last two physics ticks, so 120 Hz movement shows smoothly at
## any refresh rate. Off the tree or with interpolation off, the raw position.
func follow_point() -> Vector3:
	if _target.is_inside_tree() and _target.is_physics_interpolated_and_enabled():
		return _target.get_global_transform_interpolated().origin
	return _target.global_position


func apply_view_angles() -> void:
	rotation_degrees = Vector3(-pitch_degrees, yaw_degrees, 0.0)


func get_target() -> Node3D:
	return _target


## Converts a 2D input vector (x = right, y = down, as returned by
## Input.get_vector) into a world-space direction on the ground plane that
## matches what the player sees on screen for a camera with the given yaw.
static func screen_to_world_direction(input: Vector2, yaw_deg: float) -> Vector3:
	var direction := Vector3(input.x, 0.0, input.y)
	return direction.rotated(Vector3.UP, deg_to_rad(yaw_deg))


## Moves the rig from current toward target with exponential smoothing,
## independent of frame rate.
static func follow_step(current: Vector3, target: Vector3, rate: float, delta: float) -> Vector3:
	return current.lerp(target, 1.0 - exp(-rate * delta))
