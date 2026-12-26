extends "res://tests/test_case.gd"

const MAIN_SCENE := "res://scenes/main/main.tscn"


func test_main_scene_is_configured() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_eq(path, MAIN_SCENE)
	assert_true(ResourceLoader.exists(path), "main scene file should exist")


func test_main_scene_has_player_and_isometric_camera() -> void:
	var scene: PackedScene = load(MAIN_SCENE)
	assert_not_null(scene)
	var main := scene.instantiate()
	tree.root.add_child(main)

	var player := main.get_node_or_null("Player") as Player
	assert_not_null(player, "Main should contain a Player")

	var rig := main.get_node_or_null("CameraRig") as IsometricCamera
	assert_not_null(rig, "Main should contain an IsometricCamera rig")
	if rig:
		assert_eq(rig.get_target(), player, "camera should follow the player")
		assert_eq(rig.camera.projection, Camera3D.PROJECTION_ORTHOGONAL)
		assert_almost_eq(
			rig.yaw_degrees,
			player.camera_yaw_degrees,
			0.001,
			"player movement must use the camera's yaw"
		)

	assert_not_null(main.get_node_or_null("Ground"), "Main should have ground to walk on")
	main.free()


func test_pressing_up_walks_player_away_from_camera() -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	tree.root.add_child(main)
	var player := main.get_node("Player") as Player
	var rig := main.get_node("CameraRig") as IsometricCamera
	await tree.physics_frame
	var start := player.global_position

	Input.action_press("move_up")
	for i in ticks_for(0.5):
		await tree.physics_frame
	Input.action_release("move_up")

	var moved := player.global_position - start
	var forward := -rig.global_transform.basis.z
	var flat_forward := Vector3(forward.x, 0, forward.z).normalized()
	assert_true(
		Vector2(moved.x, moved.z).length() > 1.0, "player should have moved, moved %s" % moved
	)
	assert_almost_eq(
		Vector3(moved.x, 0, moved.z).normalized(),
		flat_forward,
		0.05,
		"player should walk 'up' the screen"
	)
	assert_true(absf(moved.y) < 0.1, "player should stay on the ground, y moved %s" % moved.y)
	main.free()
