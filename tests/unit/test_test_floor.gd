extends "res://tests/test_case.gd"

const FLOOR_SCENE := "res://scenes/world/test_floor.tscn"


func _spawn_floor() -> TestFloor:
	var floor_scene: PackedScene = load(FLOOR_SCENE)
	var arena := floor_scene.instantiate() as TestFloor
	tree.root.add_child(arena)
	return arena


func test_floor_scene_loads_with_player_camera_and_spawns() -> void:
	var arena := _spawn_floor()
	assert_not_null(arena, "test floor root should be a TestFloor")
	if arena == null:
		return
	assert_not_null(arena.get_node_or_null("Floor"), "test floor needs a floor body")
	assert_not_null(arena.get_node_or_null("Sun"), "test floor needs a light")
	assert_not_null(arena.get_node_or_null("WorldEnvironment"), "test floor needs lighting")
	var rig := arena.get_node_or_null("CameraRig") as IsometricCamera
	assert_not_null(rig, "test floor needs the isometric camera")
	assert_not_null(arena.get_spawn(TestFloor.PLAYER_SPAWN), "player spawn should exist")
	assert_true(arena.get_mob_spawns().size() >= 4, "test floor should offer mob spawns")
	arena.free()


func test_player_starts_at_player_spawn() -> void:
	var arena := _spawn_floor()
	var player := arena.get_node("Player") as Player
	var spawn := arena.get_spawn(TestFloor.PLAYER_SPAWN)
	assert_almost_eq(player.global_position, spawn.global_position, 0.001)
	arena.free()


func test_every_spawn_sits_on_the_floor() -> void:
	var arena := _spawn_floor()
	for marker in arena.get_mob_spawns():
		assert_true(
			TestFloor.is_on_floor_area(marker.global_position, arena.half_extent, 2.0),
			"%s should be on the floor with room to spare" % marker.name
		)
		assert_almost_eq(marker.global_position.y, 0.0, 0.001, "%s height" % marker.name)
	arena.free()


func test_is_on_floor_area_respects_margin() -> void:
	assert_true(TestFloor.is_on_floor_area(Vector3(29, 0, -29), 30.0))
	assert_false(TestFloor.is_on_floor_area(Vector3(29, 0, 0), 30.0, 2.0))
	assert_false(TestFloor.is_on_floor_area(Vector3(0, 0, 31), 30.0))


func test_player_stands_on_floor_after_a_few_frames() -> void:
	var arena := _spawn_floor()
	var player := arena.get_node("Player") as Player
	for i in ticks_for(1.0 / 3.0):
		await tree.physics_frame
	assert_true(absf(player.global_position.y) < 0.2, "player should rest on the floor")
	assert_true(player.is_on_floor(), "player should be grounded on the test floor")
	arena.free()
