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


func test_camera_has_no_zoom_controls() -> void:
	var rig: IsometricCamera = CameraRigScript.new()
	assert_false(rig.has_method("set_zoom"), "the isometric view is fixed; no zoom")
	rig.free()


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


func test_mouse_wheel_leaves_ortho_size_unchanged() -> void:
	var rig: IsometricCamera = CameraRigScript.new()
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	rig.add_child(cam)
	tree.root.add_child(rig)
	var before := rig.ortho_size
	for button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = true
		tree.root.push_input(event)
	assert_eq(rig.ortho_size, before)
	assert_eq(cam.size, before)
	rig.free()


func test_follow_catches_up_within_point_three_seconds() -> void:
	# The rig follows per render frame, so check common refresh rates, not
	# the physics tick.
	for fps: int in [60, 120, 144]:
		var position := Vector3.ZERO
		var target := Vector3(10, 0, 0)
		for i in ceili(0.3 * fps - 0.001):
			position = IsometricCamera.follow_step(position, target, 10.0, 1.0 / fps)
		assert_true(position.x >= 9.5, "%d fps: camera only reached %s" % [fps, position.x])
		assert_true(position.x < 10.0, "%d fps: camera should lag, not snap" % fps)
