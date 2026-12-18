extends "res://tests/test_case.gd"
## Spec 0001 (movement and camera feel): the "How to test" unit tests.

const PlayerScene := preload("res://scenes/player/player.tscn")
const DELTA := 1.0 / 60.0


func _new_player() -> Player:
	var player: Player = PlayerScene.instantiate()
	tree.root.add_child(player)
	return player


func test_reaches_full_speed_in_expected_frames_without_overshoot() -> void:
	var v := Vector3.ZERO
	var expected_frames := ceili(6.0 / 60.0 / DELTA)
	var frames := 0
	while v.length() < 6.0 - 0.0001 and frames < 100:
		v = Player.compute_planar_velocity(v, Vector3.RIGHT, 6.0, 60.0, 80.0, DELTA)
		frames += 1
		assert_true(v.length() <= 6.0 + 0.0001, "overshot to %s" % v.length())
	assert_eq(frames, expected_frames, "frames to full speed")


func test_stops_at_deceleration_rate_within_quarter_metre() -> void:
	var v := Vector3(6, 0, 0)
	var travelled := 0.0
	var frames := 0
	while v.length() > 0.0 and frames < 100:
		v = Player.compute_planar_velocity(v, Vector3.ZERO, 6.0, 60.0, 80.0, DELTA)
		travelled += v.length() * DELTA
		frames += 1
	assert_eq(frames, ceili(6.0 / 80.0 / DELTA), "frames to stop")
	assert_true(travelled < 0.25, "slid %s m" % travelled)


func test_diagonal_input_is_not_faster() -> void:
	var straight := Vector3.ZERO
	var diagonal := Vector3.ZERO
	for i in 30:
		straight = Player.compute_planar_velocity(straight, Vector3.RIGHT, 6.0, 60.0, 80.0, DELTA)
		diagonal = Player.compute_planar_velocity(
			diagonal, Vector3(1, 0, 1), 6.0, 60.0, 80.0, DELTA
		)
	assert_almost_eq(diagonal.length(), straight.length())


func test_effective_move_speed_sums_and_clamps_bonuses() -> void:
	var player := _new_player()
	player.stats.set_bonus(&"boots", 0.2)
	player.stats.set_bonus(&"passive", 0.1)
	assert_almost_eq(player.get_effective_move_speed(), 7.8)
	player.stats.set_bonus(&"buff", 0.6)
	assert_almost_eq(player.get_effective_move_speed(), 9.0)
	player.stats.clear()
	player.stats.set_bonus(&"chill", -0.9)
	assert_almost_eq(player.get_effective_move_speed(), 1.8)
	player.free()


func test_time_to_full_speed_is_the_same_with_bonuses() -> void:
	var player := _new_player()
	player.stats.set_bonus(&"boots", 0.3)
	player.velocity = Vector3.ZERO
	var frames := 0
	while player.velocity.length() < player.get_effective_move_speed() - 0.0001 and frames < 100:
		player._step(Vector3.RIGHT, DELTA)
		frames += 1
	assert_eq(frames, ceili(6.0 / 60.0 / DELTA))
	player.free()


func test_w_maps_to_screen_up_at_yaw_45() -> void:
	var w := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	assert_eq(w, Vector2.ZERO, "no keys held in tests")
	var up := IsometricCamera.screen_to_world_direction(Vector2(0, -1), 45.0)
	assert_almost_eq(up, Vector3(-1, 0, -1).normalized())


func test_aim_mode_faces_cursor_while_moving_away() -> void:
	var face := Player.facing_direction(
		Player.ControlScheme.WASD_MOUSE_AIM, Vector3(6, 0, 0), Vector3(-3, 0, 0)
	)
	assert_almost_eq(face, Vector3.LEFT)


func test_click_mode_faces_movement_direction() -> void:
	var face := Player.facing_direction(
		Player.ControlScheme.CLICK_TO_MOVE, Vector3(0, 0, -6), Vector3(5, 0, 0)
	)
	assert_almost_eq(face, Vector3.FORWARD)
	var idle := Player.facing_direction(
		Player.ControlScheme.CLICK_TO_MOVE, Vector3.ZERO, Vector3(5, 0, 0)
	)
	assert_eq(idle, Vector3.ZERO, "idle keeps its heading")


func test_wasd_clears_click_destination() -> void:
	var player := _new_player()
	player.set_move_target(Vector3(5, 0, 0))
	player._step(Vector3.FORWARD, DELTA)
	assert_false(player.has_move_target())
	player.free()


func test_click_to_move_arrives_and_stops_without_jitter() -> void:
	var player := _new_player()
	player.set_move_target(Vector3(3, 0, 0))
	for i in 120:
		player._step(Vector3.ZERO, DELTA)
		player.global_position += Vector3(player.velocity.x, 0, player.velocity.z) * DELTA
	assert_false(player.has_move_target(), "should have arrived")
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), 0.0)
	var distance := player.global_position.distance_to(Vector3(3, 0, 0))
	assert_true(distance <= player.arrive_distance + 0.01, "stopped %s m away" % distance)
	player.free()


func test_focus_loss_releases_movement() -> void:
	var player := _new_player()
	Input.action_press("move_right")
	player.set_move_target(Vector3(5, 0, 0))
	player.release_movement_input()
	assert_false(Input.is_action_pressed("move_right"))
	assert_false(player.has_move_target())
	player.free()
