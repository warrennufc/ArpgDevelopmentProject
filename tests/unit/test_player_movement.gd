extends "res://tests/test_case.gd"
## Spec 0001 (movement and camera feel): the "How to test" unit tests.

const PlayerScene := preload("res://scenes/player/player.tscn")
const Rules := preload("res://scripts/combat/combat_math.gd")


func _new_player() -> Player:
	var player: Player = PlayerScene.instantiate()
	tree.root.add_child(player)
	return player


func test_reaches_full_speed_in_expected_frames_without_overshoot() -> void:
	var v := Vector3.ZERO
	var expected_frames := ceili(6.0 / 60.0 / tick_delta)
	var frames := 0
	while v.length() < 6.0 - 0.0001 and frames < 100:
		v = Player.compute_planar_velocity(v, Vector3.RIGHT, 6.0, 60.0, 80.0, tick_delta)
		frames += 1
		assert_true(v.length() <= 6.0 + 0.0001, "overshot to %s" % v.length())
	assert_eq(frames, expected_frames, "frames to full speed")


func test_stops_at_deceleration_rate_within_quarter_metre() -> void:
	var v := Vector3(6, 0, 0)
	var travelled := 0.0
	var frames := 0
	# Below 0.1 mm/s counts as stopped: move_toward can leave a float residue
	# for one extra tick when 6 / (80 * delta) is a whole number (9 at 120 Hz).
	while v.length() > 0.0001 and frames < 100:
		v = Player.compute_planar_velocity(v, Vector3.ZERO, 6.0, 60.0, 80.0, tick_delta)
		travelled += v.length() * tick_delta
		frames += 1
	assert_eq(frames, ticks_for(6.0 / 80.0), "frames to stop")
	assert_true(travelled < 0.25, "slid %s m" % travelled)


func test_diagonal_input_is_not_faster() -> void:
	var straight := Vector3.ZERO
	var diagonal := Vector3.ZERO
	for i in 30:
		straight = Player.compute_planar_velocity(
			straight, Vector3.RIGHT, 6.0, 60.0, 80.0, tick_delta
		)
		diagonal = Player.compute_planar_velocity(
			diagonal, Vector3(1, 0, 1), 6.0, 60.0, 80.0, tick_delta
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
	assert_almost_eq(player.get_effective_move_speed(), 3.0)
	player.free()


func test_the_slowest_slow_is_the_one_in_the_fundamentals() -> void:
	var player := _new_player()
	var floor_pct: float = Rules.load_tunables()["offence"]["speed_floor_pct"]
	assert_almost_eq(player.min_speed_bonus * 100.0, floor_pct)
	player.free()


func _frames_to_full_speed(bonus: float) -> int:
	var player := _new_player()
	player.stats.set_bonus(&"boots", bonus)
	player.velocity = Vector3.ZERO
	var frames := 0
	# current_speed() is ground speed: velocity.length() would count falling.
	while player.current_speed() < player.get_effective_move_speed() - 0.0001 and frames < 200:
		player._step(Vector3.RIGHT, tick_delta)
		frames += 1
	player.free()
	return frames


func test_time_to_full_speed_is_the_same_with_bonuses() -> void:
	var base := _frames_to_full_speed(0.0)
	assert_true(base < 200, "never reached full speed")
	assert_true(absi(_frames_to_full_speed(0.3) - base) <= 1, "boots change the ramp time")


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
	player._step(Vector3.FORWARD, tick_delta)
	assert_false(player.has_move_target())
	player.free()


func test_click_to_move_arrives_and_stops_without_jitter() -> void:
	var player := _new_player()
	player.set_move_target(Vector3(3, 0, 0))
	for i in ticks_for(2.0):
		player._step(Vector3.ZERO, tick_delta)
		player.global_position += Vector3(player.velocity.x, 0, player.velocity.z) * tick_delta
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


func test_first_frame_with_move_input_has_velocity() -> void:
	var player := _new_player()
	Input.action_press("move_right")
	player._physics_process(tick_delta)
	Input.action_release("move_right")
	var planar := Vector2(player.velocity.x, player.velocity.z).length()
	assert_true(planar > 0.0, "no velocity on the first input frame")
	player.free()


func test_first_frame_after_aim_change_turns_toward_cursor() -> void:
	var player := _new_player()
	player.rotation.y = 0.0
	var target_yaw := Player.facing_yaw(Vector3.RIGHT)
	player.update_facing(Vector3(3, 0, 0), tick_delta)
	assert_true(player.rotation.y != 0.0, "facing did not move on the first frame")
	assert_true(
		absf(angle_difference(player.rotation.y, target_yaw)) < absf(target_yaw),
		"facing turned away from the cursor"
	)
	player.free()


func test_shift_does_not_change_speed() -> void:
	assert_false(InputMap.has_action("sprint"), "old sprint action still exists")
	var player := _new_player()
	_send_shift(true)
	assert_true(Input.is_key_pressed(KEY_SHIFT), "Shift should be held")
	Input.action_press("move_right")
	for i in ticks_for(0.5):
		player._physics_process(tick_delta)
	Input.action_release("move_right")
	_send_shift(false)
	assert_almost_eq(player.get_effective_move_speed(), player.move_speed)
	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), player.move_speed)
	player.free()


func _send_shift(pressed: bool) -> void:
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = pressed
	Input.parse_input_event(shift)
	Input.flush_buffered_events()


func test_click_marker_lasts_click_marker_time() -> void:
	var player := _new_player()
	assert_almost_eq(player.click_marker_time, 0.4)
	var marker := player.spawn_click_marker(Vector3(2, 0, 1))
	assert_almost_eq(marker.lifetime, 0.4)
	assert_almost_eq(Vector2(marker.global_position.x, marker.global_position.z), Vector2(2, 1))
	marker._process(0.2)
	assert_false(marker.is_queued_for_deletion(), "gone too early")
	marker._process(0.21)
	assert_true(marker.is_queued_for_deletion(), "still there after 0.4 s")
	player.free()


func test_click_marker_progress() -> void:
	assert_almost_eq(ClickMarker.progress(0.2, 0.4), 0.5)
	assert_almost_eq(ClickMarker.progress(1.0, 0.4), 1.0)
	assert_almost_eq(ClickMarker.progress(0.1, 0.0), 1.0)


func test_eased_start_moves_on_first_frame_and_builds_up() -> void:
	# M (2026-12-19): a short ramp up to top speed, like the slow-down at the end of a click.
	var v := Player.compute_planar_velocity(
		Vector3.ZERO, Vector3.RIGHT, 6.0, 30.0, 80.0, tick_delta, 0.35
	)
	assert_true(v.length() > 0.0, "the hero must move on the first frame of input")
	var first_step := v.length()
	var last_step := first_step
	var frames := 1
	while v.length() < 6.0 - 0.0001 and frames < 200:
		var before := v.length()
		v = Player.compute_planar_velocity(v, Vector3.RIGHT, 6.0, 30.0, 80.0, tick_delta, 0.35)
		last_step = v.length() - before
		frames += 1
		assert_true(v.length() <= 6.0 + 0.0001, "overshot to %s" % v.length())
	assert_true(last_step < first_step * 0.5, "speed gain should taper near top speed")
	var seconds := frames * tick_delta
	assert_true(seconds > 0.2 and seconds < 0.45, "full speed after %s s" % seconds)


func test_ease_of_one_keeps_a_constant_push() -> void:
	var a := Player.compute_planar_velocity(
		Vector3(3, 0, 0), Vector3.RIGHT, 6.0, 30.0, 80.0, tick_delta
	)
	var b := Player.compute_planar_velocity(
		Vector3(3, 0, 0), Vector3.RIGHT, 6.0, 30.0, 80.0, tick_delta, 1.0
	)
	assert_almost_eq(a, b)


func test_current_speed_follows_bonuses_and_ignores_falling() -> void:
	var player := _new_player()
	assert_almost_eq(player.current_speed(), 0.0)
	player.stats.set_bonus(&"boots", 0.5)
	for i in ticks_for(2.0):
		player._step(Vector3.RIGHT, tick_delta)
	assert_almost_eq(player.current_speed(), player.get_effective_move_speed(), 0.001)
	assert_almost_eq(player.current_speed(), 9.0, 0.001)
	player.velocity.y = -5.0
	assert_almost_eq(player.current_speed(), 9.0, 0.001, "vertical speed is not ground speed")
	player.free()
