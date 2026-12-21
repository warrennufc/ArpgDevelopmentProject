extends "res://tests/test_case.gd"

const PlayerScene := preload("res://scenes/player/player.tscn")


func test_velocity_accelerates_toward_target_speed() -> void:
	var v := Player.compute_planar_velocity(Vector3.ZERO, Vector3.FORWARD, 6.0, 40.0, 80.0, 0.05)
	assert_almost_eq(v, Vector3(0, 0, -2.0))


func test_velocity_never_exceeds_speed() -> void:
	var v := Vector3.ZERO
	for i in 100:
		v = Player.compute_planar_velocity(v, Vector3(1, 0, 1), 6.0, 40.0, 80.0, 0.05)
	assert_almost_eq(v.length(), 6.0)


func test_velocity_decelerates_to_stop_without_input() -> void:
	var v := Player.compute_planar_velocity(Vector3(1, 0, 0), Vector3.ZERO, 6.0, 40.0, 80.0, 0.1)
	assert_almost_eq(v, Vector3.ZERO)


func test_facing_yaw_points_front_along_direction() -> void:
	for direction in [Vector3.FORWARD, Vector3.RIGHT, Vector3(1, 0, 1).normalized()]:
		var basis := Basis(Vector3.UP, Player.facing_yaw(direction))
		assert_almost_eq(-basis.z, direction, 0.001, "facing %s" % direction)


func test_direction_to_target_stops_on_arrival() -> void:
	var dir := Player.direction_to_target(Vector3.ZERO, Vector3(4, 3, 0), 0.2)
	assert_almost_eq(dir, Vector3.RIGHT)
	assert_eq(Player.direction_to_target(Vector3.ZERO, Vector3(0.1, 0, 0), 0.2), Vector3.ZERO)


func test_player_scene_has_health() -> void:
	var player: Player = PlayerScene.instantiate()
	tree.root.add_child(player)
	assert_not_null(player.health, "Player should have a Health child")
	assert_true(player.is_in_group("player"))
	player.free()
