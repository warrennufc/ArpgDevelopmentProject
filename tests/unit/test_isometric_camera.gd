extends "res://tests/test_case.gd"

const CameraRigScript := preload("res://scripts/camera/isometric_camera.gd")


func test_screen_up_maps_to_diagonal_at_45_degrees() -> void:
	var dir := IsometricCamera.screen_to_world_direction(Vector2(0, -1), 45.0)
	assert_almost_eq(dir, Vector3(-sqrt(0.5), 0, -sqrt(0.5)))


func test_zero_yaw_keeps_axes() -> void:
	assert_almost_eq(IsometricCamera.screen_to_world_direction(Vector2(1, 0), 0.0), Vector3.RIGHT)
	assert_almost_eq(
		IsometricCamera.screen_to_world_direction(Vector2(0, -1), 0.0), Vector3.FORWARD
	)


func test_screen_up_matches_camera_view_direction() -> void:
	# Pressing "up" must move the player away from the camera, along the
	# camera's forward vector flattened onto the ground.
	var rig: IsometricCamera = CameraRigScript.new()
	rig.yaw_degrees = 45.0
	rig.apply_view_angles()
	var forward := -rig.transform.basis.z
	var flat_forward := Vector3(forward.x, 0, forward.z).normalized()
	var input_up := IsometricCamera.screen_to_world_direction(Vector2(0, -1), rig.yaw_degrees)
	assert_almost_eq(input_up, flat_forward)
	rig.free()


func test_zoom_is_clamped() -> void:
	var rig: IsometricCamera = CameraRigScript.new()
	rig.set_zoom(1000.0)
	assert_eq(rig.ortho_size, rig.max_ortho_size)
	rig.set_zoom(-5.0)
	assert_eq(rig.ortho_size, rig.min_ortho_size)
	rig.free()
