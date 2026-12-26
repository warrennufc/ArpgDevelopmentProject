extends "res://tests/test_case.gd"
## Spec 0003 (#85): physics runs at 120 Hz with interpolation on, and the
## spec 0001 tick counts hold at both 60 and 120 Hz.

const PlayerScene := preload("res://scenes/player/player.tscn")
const MAIN_SCENE := "res://scenes/main/main.tscn"
const TICK_RATES: Array[int] = [60, 120]
## Spec 0001 table: ticks from rest to move_speed (input tick = tick 1),
## and ticks from move_speed to a stop. Derived values; Design re-derives
## them when acceleration, acceleration_ease or deceleration change.
const SPEC_START_TICKS := {60: 19, 120: 39}
const SPEC_STOP_TICKS := {60: 5, 120: 9}


func test_project_runs_physics_at_120_hz_with_interpolation() -> void:
	assert_eq(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"), 120)
	assert_true(ProjectSettings.get_setting("physics/common/physics_interpolation"))
	assert_eq(Engine.physics_ticks_per_second, 120)
	assert_almost_eq(tick_delta, 1.0 / 120.0, 0.000001)


func test_ramp_and_stop_tick_counts_match_spec_0001() -> void:
	var player: Player = PlayerScene.instantiate()
	for hz: int in TICK_RATES:
		var delta := 1.0 / hz
		var top := player.move_speed
		var v := Vector3.ZERO
		var ticks := 0
		while v.length() < top - 0.0001 and ticks < 2 * hz:
			v = Player.compute_planar_velocity(
				v,
				Vector3.RIGHT,
				top,
				player.acceleration,
				player.deceleration,
				delta,
				player.acceleration_ease
			)
			ticks += 1
			assert_true(v.length() <= top + 0.0001, "%d Hz overshot to %s" % [hz, v.length()])
		assert_true(
			absi(ticks - SPEC_START_TICKS[hz]) <= 1, "%d Hz start took %d ticks" % [hz, ticks]
		)
		var stop_ticks := 0
		var slid := 0.0
		while v.length() > 0.0001 and stop_ticks < hz:
			v = Player.compute_planar_velocity(
				v, Vector3.ZERO, top, player.acceleration, player.deceleration, delta
			)
			slid += v.length() * delta
			stop_ticks += 1
		assert_true(
			absi(stop_ticks - SPEC_STOP_TICKS[hz]) <= 1,
			"%d Hz stop took %d ticks" % [hz, stop_ticks]
		)
		assert_true(slid < 0.25, "%d Hz slid %s m" % [hz, slid])
	player.free()


func test_first_input_tick_moves_at_both_rates() -> void:
	# #35: movement starts on the tick that reads the input, at any rate.
	for hz: int in TICK_RATES:
		var player: Player = PlayerScene.instantiate()
		tree.root.add_child(player)
		player._step(Vector3.RIGHT, 1.0 / hz)
		assert_true(player.current_speed() > 0.0, "%d Hz: no speed on the input tick" % hz)
		player.free()


func test_camera_follows_interpolated_target_without_double_smoothing() -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	tree.root.add_child(main)
	var player := main.get_node("Player") as Player
	var rig := main.get_node("CameraRig") as IsometricCamera
	assert_eq(rig.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF)
	assert_true(player.is_physics_interpolated(), "the hero stays interpolated")
	player.set_physics_process(false)
	# The first frame builds the hero and the mobs, and runs several ticks.
	for i in 10:
		await tree.process_frame
	await tree.physics_frame
	# Two ticks apart, no reset: the drawn hero is somewhere between them.
	var y := player.global_position.y
	player.global_position = Vector3(0, y, 0)
	player.reset_physics_interpolation()
	await tree.physics_frame
	player.global_position = Vector3(4, y, 0)
	await tree.process_frame
	var drawn := player.get_global_transform_interpolated().origin
	assert_almost_eq(rig.follow_point(), drawn)
	assert_true(drawn.x < 4.0 - 0.001, "drawn %s should trail the tick position" % drawn)
	main.free()
