extends "res://tests/support/sound_bridge_case.gd"
## Reported steps weigh what the foot does: it stops the body, catches a stumble,
## carries a run or only shuffles (docs/audio/combat-sound-events.md).


func _keys(names: Array) -> Array[StringName]:
	return Array(names, TYPE_STRING_NAME, &"", null)


## Runs the root for a few ticks at a speed and lets the left foot come down.
func _plant_at(speeds: Array[float], reach := 1.0) -> void:
	bridge.source = PosedClipSource.new()
	for speed in speeds:
		for i in 12:
			root.position.x += speed * TICK
			_step()
	heard.clear()
	bridge._planted[0] = root.position + Vector3(reach, 0, 0)
	bridge.on_foot_planted(0, root.position)


func _voice(key: StringName) -> AudioStreamPlayer3D:
	return bridge.world_audio._pools[key][-1]


func test_the_foot_that_stops_a_run_digs_in() -> void:
	_plant_at([6.0, 0.0])
	assert_eq(heard, _keys([&"foot_stone_run", &"cloth_rags_run", &"scuff_stone"]))
	assert_almost_eq(_voice(&"foot_stone_run").volume_db, bridge.BRAKE_DB)
	assert_almost_eq(_voice(&"foot_stone_run").pitch_scale, bridge.BRAKE_PITCH, 0.001)
	assert_almost_eq(_voice(&"scuff_stone").volume_db, 0.0)
	heard.clear()
	bridge.on_foot_planted(1, root.position)
	assert_eq(heard, _keys([&"foot_stone_walk", &"cloth_rags_walk"]), "the other foot follows")


func test_turning_back_digs_in_and_a_bend_or_a_walk_does_not() -> void:
	_plant_at([6.0, -6.0])
	assert_almost_eq(_voice(&"scuff_stone").volume_db, 0.0, 0.01, "all the speed is lost")
	var gentle: Array[Array] = [[6.0, 6.0], [6.0, 4.5], [1.5, 0.0], [0.0, 6.0]]
	for case in gentle:
		var speeds: Array[float] = []
		speeds.assign(case)
		_last_step_forgotten()
		_plant_at(speeds)
		assert_false(&"scuff_stone" in heard, "from %.1f to %.1f m/s" % case)


func test_a_stop_long_ago_is_forgotten() -> void:
	_plant_at([6.0, 0.0, 0.0, 0.0])
	assert_eq(heard, _keys([&"foot_stone_walk", &"cloth_rags_walk"]))


func _last_step_forgotten() -> void:
	bridge._last_heard.clear()
	bridge._uncaught.clear()


func test_a_shuffle_is_softer_than_a_step() -> void:
	assert_almost_eq(bridge.shuffle_db(0.0), bridge.SHUFFLE_DB)
	assert_almost_eq(bridge.shuffle_db(INF), 0.0)
	assert_true(bridge.shuffle_db(0.3) < bridge.shuffle_db(0.5))
	_plant_at([0.0], 0.05)
	assert_almost_eq(_voice(&"foot_stone_walk").volume_db, bridge.SHUFFLE_DB)
	_last_step_forgotten()
	_plant_at([2.0], 0.05)
	assert_almost_eq(_voice(&"foot_stone_walk").volume_db, 0.0, 0.01, "setting off is no shuffle")


func test_a_step_that_catches_a_stumble_is_heavy() -> void:
	bridge.source = PosedClipSource.new()
	_step()
	bridge.on_foot_planted(0, Vector3.ZERO, true)
	assert_eq(heard, _keys([&"foot_stone_run", &"cloth_rags_run", &"scuff_stone"]))
	var grit := _voice(&"scuff_stone").volume_db
	assert_true(grit < 0.0 and grit > bridge.GRIT_DB, "%.1f dB" % grit)
