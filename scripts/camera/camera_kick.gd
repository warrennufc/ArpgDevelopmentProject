class_name CameraKick
extends Node
## Knocks the picture along a heavy blow for a moment (spec 0008). It only moves
## the camera's own offset, so the rig goes on following the hero underneath.

## The screen height Design's pixels are counted at.
const SCREEN := 1080.0

var _kicks: Array[Dictionary] = []
var _camera: Camera3D


## Where the cursor points, as [origin, direction], read without the knock: a blow moves
## the picture, not the player's hand. The offsets are set aside and put back, because
## taking them off the ray instead rounds differently and two equal fights part (#457).
static func cursor_ray(camera: Camera3D) -> Array[Vector3]:
	var knocked := Vector2(camera.h_offset, camera.v_offset)
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	var mouse := camera.get_viewport().get_mouse_position()
	var ray: Array[Vector3] = [camera.project_ray_origin(mouse), camera.project_ray_normal(mouse)]
	camera.h_offset = knocked.x
	camera.v_offset = knocked.y
	return ray


## way is a direction in the world. Kicks of different ticks add up, to a limit.
func push(way: Vector3, pixels: float, seconds: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or pixels <= 0.0:
		return
	var basis := camera.global_basis
	# The camera goes against the blow, so the picture jumps along it.
	var on_screen := -Vector2(way.dot(basis.x), way.dot(basis.y)).normalized()
	_kicks.append({"by": on_screen * pixels, "seconds": seconds, "age": 0.0})


## How far the camera is off its place, in pixels.
func offset() -> Vector2:
	var sum := Vector2.ZERO
	for kick in _kicks:
		var left := maxf(1.0 - kick["age"] / kick["seconds"], 0.0)
		sum += kick["by"] * left * left
	return sum.limit_length(HitTable.limit(&"kick_stack_px"))


func _exit_tree() -> void:
	_put_back()


func _process(delta: float) -> void:
	if _kicks.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if _camera != camera:
		_put_back()
	_camera = camera
	if camera != null:
		var metres := offset() * camera.size / SCREEN
		camera.h_offset = metres.x
		camera.v_offset = metres.y
	# One that is over has just put the camera back.
	_kicks = _kicks.filter(func(kick: Dictionary) -> bool: return kick["age"] < kick["seconds"])
	for kick in _kicks:
		kick["age"] += delta


func _put_back() -> void:
	if is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
