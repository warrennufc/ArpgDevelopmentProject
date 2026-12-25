extends "res://tests/support/sound_bridge_case.gd"
## Which clip of a blend is heard, which sounds an event plays, and that they
## start in the tick that crossed the marker.


func test_only_the_heavier_clip_of_a_blend_is_heard() -> void:
	var source := FakeSource.new()
	source.add(&"walk", _clip(1.0, {"foot:l": 0.0, "foot:r": 0.5}), 0.7)
	source.add(&"run", _clip(1.0, {"foot:l": 0.02, "foot:r": 0.52}), 0.3)
	bridge.source = source
	for i in 60:
		bridge.tick(TICK)
		source.move(TICK)
	assert_eq(_count(&"foot:l"), 1)
	assert_eq(_count(&"foot:r"), 1)
	assert_true(fired.all(func(row: Array) -> bool: return row[1] == &"walk"))


func test_dominance_swap_neither_repeats_nor_replays() -> void:
	var source := FakeSource.new()
	source.add(&"walk", _clip(1.0, {"foot:l": 0.0, "foot:r": 0.5}), 1.0)
	source.add(&"run", _clip(1.0, {"foot:l": 0.0, "foot:r": 0.5}), 0.0)
	bridge.source = source
	for i in 120:
		var blend := clampf((i - 30) / 60.0, 0.0, 1.0)
		source.weights = [1.0 - blend, blend]
		bridge.tick(TICK)
		source.move(TICK)
	assert_eq(_events(), [&"foot:l", &"foot:r", &"foot:l", &"foot:r"])
	assert_eq(fired[0][1], &"walk")
	assert_eq(fired[3][1], &"run")


func test_colliding_steps_are_heard_once() -> void:
	_add_clip(&"walk", _clip(1.0, {"foot:l": 0.2, "foot:l#2": 0.3, "foot:r": 0.31}))
	player.play(&"walk")
	_step(30)
	assert_eq(_events(), [&"foot:l", &"foot:l", &"foot:r"], "the events are all reported")
	assert_eq(heard, [&"foot_stone_walk", &"foot_stone_walk"], "one foot:l and one foot:r sound")


func test_events_play_the_right_keys() -> void:
	var cases := [
		[&"foot:l", &"walk", &"sand", [&"foot_sand_walk"]],
		[&"foot:r", &"run_heavy_carry", &"mud", [&"foot_mud_run"]],
		[&"foot:r", &"walk_heavy", &"mud", [&"foot_mud_walk"]],
		[&"scuff:l", &"sword_c_heavy", &"grass", [&"scuff_grass"]],
		[&"land", &"leap_land", &"stone", [&"land_stone", &"dodge_leap_land"]],
		[&"land", &"dash_sword", &"stone", [&"scuff_stone", &"dodge_dash_settle"]],
		[&"land", &"roll", &"stone", [&"land_stone"]],
		[&"cloth", &"walk_bowready", &"stone", [&"cloth_rags_walk"]],
		[&"cloth", &"run_jog_100style", &"stone", [&"cloth_rags_run"]],
		[&"cloth", &"roll", &"stone", [&"cloth_rags_burst"]],
		[&"whoosh", &"sword_a_heavy", &"stone", [&"whoosh_axe"]],
		[&"whoosh", &"shield_bash", &"stone", [&"whoosh_targe"]],
		[&"dodge", &"leap_start", &"stone", [&"dodge_leap_push"]],
		[&"dodge", &"roll", &"stone", [&"dodge_dash_rush"]],
		[&"dodge", &"blink_out", &"stone", [&"dodge_blink_out"]],
		[&"dodge", &"blink_in", &"stone", [&"dodge_blink_in"]],
		[&"body:fall", &"death", &"stone", [&"body_fall"]],
		[&"bow:draw", &"bow_shot", &"stone", [&"bow_draw"]],
		[&"bow:release", &"bow_shot", &"stone", [&"bow_release"]],
		[&"cast", &"spell_cast_wand", &"stone", [&"cast_wand"]],
		[&"cast:charge", &"spell_cast_wand", &"stone", []],
		[&"land", &"leap", &"sand", [&"land_sand", &"dodge_leap_land"]],
		[&"land", &"dash", &"sand", [&"scuff_sand", &"dodge_dash_settle"]],
		[&"land", &"blink_in", &"sand", [&"dodge_blink_in"]],
		[&"foot:l", &"strafe_walk_left", &"sand", [&"foot_sand_walk"]],
		[&"cloth", &"strafe_walk_left", &"sand", [&"cloth_rags_walk"]],
		[&"contact", &"sword_a_heavy", &"stone", []],
	]
	for case: Array in cases:
		var keys := bridge.keys_for(case[0], case[1], case[2])
		assert_eq(
			keys, Array(case[3], TYPE_STRING_NAME, &"", null), "%s in %s" % [case[0], case[1]]
		)
		for key in keys:
			assert_true(bridge.sfx.rows.has(key), "%s is not in the manifest" % key)


func test_gait_override_and_heavy_pitch() -> void:
	bridge.gait_by_clip = {&"stalk": &"heavy_walk"}
	_add_clip(&"stalk", _clip(1.0, {"foot:l": 0.2}))
	player.play(&"stalk")
	_step(15)
	assert_eq(heard, [&"foot_stone_walk"])
	var voice: AudioStreamPlayer3D = bridge.world_audio._pools[&"foot_stone_walk"][-1]
	assert_almost_eq(voice.pitch_scale, AnimationSoundBridge.HEAVY_PITCH)
	assert_eq(voice.bus, AudioMix.WORLD)


func test_voices_are_warm_before_the_first_sound() -> void:
	assert_eq(bridge.combat_audio.voice_count(&"whoosh_axe"), 2)
	var before := bridge.combat_audio.get_child_count()
	_add_clip(&"attack", _clip(1.0, {"whoosh": 0.0}, false))
	player.play(&"attack")
	_step()
	assert_eq(heard, [&"whoosh_axe"])
	assert_eq(bridge.combat_audio.get_child_count(), before, "no node is added on a hit")


## In the running game, not stepped by hand: the marker, the hit and both
## voices all happen inside the physics tick that crossed the marker.
func test_sound_starts_in_the_tick_that_crossed_the_marker() -> void:
	var animation := _clip(1.0, {"foot:l": 0.06, "whoosh": 0.0602}, false)
	_add_clip(&"attack", animation)
	bridge.set_physics_process(true)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	var crossed: Array[int] = []
	var mixing: Array[int] = []
	var early := TickProbe.new()
	early.process_physics_priority = 50  # after the animation, before the bridge
	early.action = func() -> void:
		if (
			crossed.is_empty()
			and player.is_playing()
			and player.current_animation_position >= 0.0602
		):
			crossed.append(Engine.get_physics_frames())
	var late := TickProbe.new()
	late.process_physics_priority = HitAudio.VOICE_PRIORITY + 1
	late.action = func() -> void:
		var voice: AudioStreamPlayer3D = bridge.combat_audio._pools[&"whoosh_axe"][-1]
		if mixing.is_empty() and voice.playing and voice.get_stream_playback().is_playing():
			mixing.append(Engine.get_physics_frames())
	root.add_child(early)
	root.add_child(late)
	player.play(&"attack")
	for i in 12:
		await tree.physics_frame
	assert_eq(_events(), [&"foot:l", &"whoosh"])
	assert_eq(crossed.size(), 1)
	assert_eq(fired[1][4], crossed[0], "marker fired on the tick that crossed it")
	assert_eq(mixing, crossed, "the voice was handed to the mixer in that same tick")


func test_tapping_move_does_not_click_the_first_step() -> void:
	_add_clip(&"idle", _clip(2.0, {}))
	_add_clip(&"walk", _clip(1.3333, {"foot:l": 0.0, "foot:r": 0.6667}))
	for i in 5:
		player.play(&"idle")
		_step(6)
		player.play(&"walk")
		_step(6)
	assert_eq(heard, [] as Array[StringName], "taps shorter than a step are silent")
	_step(40)
	assert_eq(heard, [&"foot_stone_walk"] as Array[StringName], "the first real step is heard")


func test_no_step_is_lost_at_top_speed() -> void:
	# The jog at the 6 m/s run speed, with the +50 % cap on top.
	_add_clip(&"run", _clip(0.7917, {"foot:r": 0.3333, "foot:l": 0.75}))
	player.play(&"run", -1.0, 4.6)
	_step(60)
	var stride := 0.7917 / 4.6
	assert_true(absi(heard.size() - int(2.0 / stride)) <= 1, "heard %d steps" % heard.size())


func test_swing_sound_follows_the_speed_of_its_clip() -> void:
	_add_clip(&"attack", _clip(1.0, {"whoosh": 0.1}, false))
	player.play(&"attack", -1.0, 1.2)
	_step(10)
	var voice: AudioStreamPlayer3D = bridge.combat_audio._pools[&"whoosh_axe"][-1]
	assert_almost_eq(voice.pitch_scale, 1.2)
