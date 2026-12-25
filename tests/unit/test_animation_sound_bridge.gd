extends "res://tests/support/sound_bridge_case.gd"
## The crossing cases of docs/audio/combat-sound-events.md: every crossed
## marker once, on the tick it was crossed, whatever the clip does.


func test_marker_at_zero_fires_on_the_first_tick_and_each_loop() -> void:
	_add_clip(&"walk", _clip(0.5, {"foot:l": 0.0, "foot:r": 0.25}))
	player.play(&"walk")
	_step()
	assert_eq(_events(), [&"foot:l"], "first tick")
	_step(29)
	assert_eq(_events(), [&"foot:l", &"foot:r"], "just before the loop point")
	_step(2)
	assert_eq(_events(), [&"foot:l", &"foot:r", &"foot:l"], "just after it")


## 0.6667 is 40 ticks written with four decimals: 33 microseconds past them.
func test_a_rounded_marker_time_is_not_a_tick_late() -> void:
	_add_clip(&"walk", _clip(1.3333, {"foot:r": 0.6667}))
	player.play(&"walk")
	_step(39)
	assert_eq(_events(), [])
	_step()
	assert_eq(_events(), [&"foot:r"])
	assert_almost_eq(fired[0][2], 0.6667, 0.000001, "the marker's own time is reported")


func test_loop_wrap_fires_the_end_then_the_start() -> void:
	_add_clip(&"walk", _clip(1.0, {"foot:l": 0.005, "foot:r": 0.995}))
	player.play(&"walk")
	_step()
	player.seek(0.99, true)
	bridge.tick(TICK)
	fired.clear()
	_step()
	assert_eq(_events(), [&"foot:r", &"foot:l"])
	assert_almost_eq(fired[0][3], 0.0117, 0.0005, "foot:r passed 11.7 ms ago")
	assert_almost_eq(fired[1][3], 0.0017, 0.0005, "foot:l passed 1.7 ms ago")


func test_exactly_once_per_loop_over_a_long_run_at_any_speed() -> void:
	_add_clip(&"walk", _clip(1.3333, {"foot:l": 0.0, "cloth": 0.2083, "foot:r": 0.6667}))
	for speed: float in [0.5, 1.0, 1.37, 2.0, 6.0]:
		player.stop()
		fired.clear()
		player.play(&"walk", -1.0, speed)
		var ticks := 6000
		_step(ticks)
		var travelled := ticks * TICK * speed
		for marker: Array in [[&"foot:l", 0.0], [&"cloth", 0.2083], [&"foot:r", 0.6667]]:
			var expected := int(floor((travelled - marker[1]) / 1.3333)) + 1
			assert_eq(_count(marker[0]), expected, "%s at speed %.2f" % [marker[0], speed])
		var worst := 0.0
		for row in fired:
			worst = maxf(worst, row[3])
		assert_true(worst < TICK + 0.0001, "late by %f s at speed %.2f" % [worst, speed])


func test_double_and_half_speed_keep_game_time() -> void:
	for speed: float in [0.5, 2.0]:
		_add_clip(&"attack%d" % (speed * 10), _clip(1.0, {"whoosh": 0.5}, false))
		player.play(&"attack%d" % (speed * 10), -1.0, speed)
		var ticks := 0
		fired.clear()
		while fired.is_empty() and ticks < 200:
			_step()
			ticks += 1
		var game_time := ticks * TICK
		assert_true(
			game_time >= 0.5 / speed - 0.0001 and game_time < 0.5 / speed + TICK + 0.0001,
			"speed %.1f fired after %f s" % [speed, game_time]
		)


func test_backwards_playback_fires_in_reverse() -> void:
	_add_clip(&"walk", _clip(0.5, {"foot:l": 0.1, "foot:r": 0.3}))
	player.play_backwards(&"walk")
	_step(31)
	assert_eq(_events(), [&"foot:r", &"foot:l"])


func test_seek_does_not_fire_what_it_skipped() -> void:
	_add_clip(&"attack", _clip(2.0, {"whoosh": 0.5, "contact": 0.8, "land": 1.5}, false))
	player.play(&"attack")
	_step(3)
	player.seek(1.0, true)
	_step()
	assert_eq(_events(), [], "forward over whoosh and contact")
	_step(40)
	assert_eq(_events(), [&"land"])
	player.seek(0.6, true)
	_step()
	assert_eq(_events(), [&"land"], "backward")
	_step(20)
	assert_eq(_events(), [&"land", &"contact"])


func test_seek_onto_a_marker_fires_it_once() -> void:
	_add_clip(&"attack", _clip(2.0, {"whoosh": 0.5}, false))
	player.play(&"attack")
	_step(2)
	player.seek(0.5, true)
	bridge.tick(TICK)
	_step(10)
	assert_eq(_events(), [&"whoosh"])


func test_seek_backwards_in_a_loop_is_not_a_wrap() -> void:
	_add_clip(&"walk", _clip(1.0, {"foot:l": 0.2, "foot:r": 0.7}))
	player.play(&"walk")
	_step(31)
	fired.clear()
	player.seek(0.3, true)
	_step()
	assert_eq(_events(), [])


func test_clip_change_drops_the_old_clip_and_starts_the_new() -> void:
	_add_clip(&"walk", _clip(1.0, {"foot:l": 0.105}))
	_add_clip(&"attack", _clip(1.0, {"effort": 0.0, "whoosh": 0.3}, false))
	player.play(&"walk")
	_step(6)
	player.play(&"attack", 0.2)
	_step(20)
	assert_eq(_events(), [&"effort", &"whoosh"])


func test_replaying_the_same_clip_starts_it_again() -> void:
	_add_clip(&"attack", _clip(0.5, {"effort": 0.0, "whoosh": 0.2}, false))
	for i in 3:
		player.stop()
		player.play(&"attack")
		_step(20)
	assert_eq(_count(&"effort"), 3, "cut short and restarted")
	assert_eq(_count(&"whoosh"), 3)
	_step(20)
	player.play(&"attack")
	_step(2)
	assert_eq(_count(&"effort"), 4, "restarted after it ran out")


func test_stopping_early_in_a_loop_does_not_hide_the_next_start() -> void:
	_add_clip(&"walk", _clip(1.0, {"foot:l": 0.0}))
	player.play(&"walk")
	_step()
	player.stop()
	for i in 30:
		bridge.tick(TICK)
	player.play(&"walk")
	_step()
	assert_eq(_events(), [&"foot:l", &"foot:l"])
	for i in 10:
		player.play(&"walk")  # game code often asks again every tick
		_step()
	assert_eq(_count(&"foot:l"), 2)


func test_clip_that_runs_out_fires_its_last_marker() -> void:
	_add_clip(&"attack", _clip(0.505, {"foot:l": 0.505}, false))
	player.play(&"attack")
	_step(60)
	assert_eq(_events(), [&"foot:l"])


func test_queued_clip_does_not_swallow_the_end_of_the_first() -> void:
	_add_clip(&"attack", _clip(0.505, {"foot:l": 0.503}, false))
	_add_clip(&"walk", _clip(1.0, {"foot:r": 0.0}))
	player.play(&"attack")
	player.queue(&"walk")
	_step(33)
	assert_eq(_events(), [&"foot:l", &"foot:r"])


func test_clip_shorter_than_a_tick_fires_everything_once() -> void:
	_add_clip(&"blip", _clip(0.01, {"effort": 0.0, "whoosh": 0.005, "contact": 0.01}, false))
	player.play(&"blip")
	_step(10)
	assert_eq(_events(), [&"effort", &"whoosh", &"contact"])
	fired.clear()
	_add_clip(&"buzz", _clip(0.01, {"cloth": 0.002, "breath": 0.008}))
	player.play(&"buzz")
	_step(10)
	assert_eq(_count(&"cloth"), 10, "a loop shorter than a tick fires once per tick")
	assert_eq(_count(&"breath"), 10)


func test_pause_is_silent_and_resumes_without_a_double() -> void:
	_add_clip(&"walk", _clip(1.0, {"foot:l": 0.1, "foot:r": 0.3}))
	player.play(&"walk")
	_step(7)
	assert_eq(_events(), [&"foot:l"])
	player.pause()
	for i in 30:
		bridge.tick(TICK)  # advance() would move even a paused player
	assert_eq(_events(), [&"foot:l"])
	player.play()
	_step(13)
	assert_eq(_events(), [&"foot:l", &"foot:r"])
