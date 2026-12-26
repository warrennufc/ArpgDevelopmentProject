extends "res://tests/test_case.gd"
## QA (PR 38): current_speed() drives the walk/run blend and playback rate, so it
## must move one way only while ramping up, braking into a click or coasting to a stop.

const PlayerScene := preload("res://scenes/player/player.tscn")


func _new_player() -> Player:
	var player: Player = PlayerScene.instantiate()
	tree.root.add_child(player)
	return player


func test_current_speed_rises_steadily_during_the_ramp() -> void:
	# QA (PR 38): the walk-to-run blend reads current_speed(); one frame going
	# the wrong way during the ease-in would show as foot jitter.
	var player := _new_player()
	var previous := player.current_speed()
	var frames := 0
	while player.current_speed() < player.get_effective_move_speed() - 0.0001 and frames < 120:
		player._step(Vector3.RIGHT, tick_delta)
		frames += 1
		assert_true(
			player.current_speed() > previous,
			(
				"speed fell or stalled on ramp frame %d: %s -> %s"
				% [frames, previous, player.current_speed()]
			)
		)
		previous = player.current_speed()
	assert_true(frames > 1 and frames < 120, "ramp took %d frames" % frames)
	player.free()


func test_current_speed_falls_steadily_while_braking_into_a_click() -> void:
	var player := _new_player()
	player.set_move_target(Vector3(6, 0, 0))
	var peak := 0.0
	var previous := 0.0
	var braking := false
	for i in ticks_for(4.0):
		player._step(Vector3.ZERO, tick_delta)
		player.global_position += Vector3(player.velocity.x, 0, player.velocity.z) * tick_delta
		var speed := player.current_speed()
		peak = maxf(peak, speed)
		if braking:
			assert_true(
				speed <= previous + 0.0001,
				"speed rose while braking on frame %d: %s -> %s" % [i, previous, speed]
			)
		elif speed < previous - 0.0001:
			braking = true
		previous = speed
		if not player.has_move_target():
			break
	assert_true(braking, "the hero never braked")
	assert_true(peak > 4.0, "should get up to speed before braking (peak %s)" % peak)
	assert_almost_eq(player.current_speed(), 0.0)
	player.free()


func test_current_speed_falls_steadily_when_keys_are_released() -> void:
	var player := _new_player()
	for i in ticks_for(1.0):
		player._step(Vector3.RIGHT, tick_delta)
	var previous := player.current_speed()
	for i in ticks_for(1.0):
		player._step(Vector3.ZERO, tick_delta)
		assert_true(player.current_speed() <= previous + 0.0001, "speed rose after release")
		previous = player.current_speed()
	assert_almost_eq(player.current_speed(), 0.0)
	player.free()
