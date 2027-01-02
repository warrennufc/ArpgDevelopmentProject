extends "res://tests/test_case.gd"

var hit_audio: HitAudio


func before_each() -> void:
	hit_audio = HitAudio.new()
	tree.root.add_child(hit_audio)


func after_each() -> void:
	hit_audio.free()
	AudioMix.set_muffle_hz(AudioMix.OPEN_CUTOFF_HZ)


func _tone() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = PackedByteArray()
	wav.data.resize(2205 * 2)
	return wav


func test_bus_layout_has_the_house_buses() -> void:
	for bus_name in [AudioMix.MASTER, AudioMix.MUSIC, AudioMix.SFX, AudioMix.UI]:
		assert_true(AudioServer.get_bus_index(bus_name) >= 0, "missing bus %s" % bus_name)
	for bus_name in [AudioMix.COMBAT, AudioMix.WORLD, AudioMix.VOICE]:
		var bus := AudioServer.get_bus_index(bus_name)
		assert_true(bus >= 0, "missing bus %s" % bus_name)
		assert_eq(AudioServer.get_bus_send(bus), AudioMix.SFX, bus_name)


func test_master_is_limited_and_music_ducks_under_combat() -> void:
	var master := AudioServer.get_bus_index(AudioMix.MASTER)
	assert_true(AudioServer.get_bus_effect(master, 0) is AudioEffectHardLimiter)
	var music := AudioServer.get_bus_index(AudioMix.MUSIC)
	var duck := AudioServer.get_bus_effect(music, 0) as AudioEffectCompressor
	assert_not_null(duck)
	assert_eq(duck.sidechain, AudioMix.COMBAT)
	# Godot clamps attack to 20-2000 us; keep the stored value inside it.
	assert_true(duck.attack_us >= 20.0 and duck.attack_us <= 2000.0)


func test_muffle_is_open_above_threshold_and_deepens_with_low_life() -> void:
	assert_eq(AudioMix.muffle_cutoff_hz(1.0), AudioMix.OPEN_CUTOFF_HZ)
	assert_eq(AudioMix.muffle_cutoff_hz(0.3), AudioMix.OPEN_CUTOFF_HZ)
	assert_almost_eq(AudioMix.muffle_cutoff_hz(0.0), 900.0)
	assert_true(AudioMix.muffle_cutoff_hz(0.1) < AudioMix.muffle_cutoff_hz(0.2))


func test_low_life_muffle_toggles_the_filter_on_combat_and_world() -> void:
	for bus_name in [AudioMix.COMBAT, AudioMix.WORLD]:
		var bus := AudioServer.get_bus_index(bus_name)
		var filter := AudioServer.get_bus_effect(bus, AudioMix.MUFFLE_EFFECT_INDEX)
		var cutoff := AudioMix.muffle_cutoff_hz(0.1)
		AudioMix.set_muffle_hz(cutoff)
		assert_true(AudioServer.is_bus_effect_enabled(bus, AudioMix.MUFFLE_EFFECT_INDEX), bus_name)
		assert_almost_eq((filter as AudioEffectLowPassFilter).cutoff_hz, cutoff, 0.5, bus_name)
		AudioMix.set_muffle_hz(AudioMix.muffle_cutoff_hz(0.9))
		assert_false(AudioServer.is_bus_effect_enabled(bus, AudioMix.MUFFLE_EFFECT_INDEX), bus_name)


func test_randomizer_uses_house_variation() -> void:
	var variants: Array[AudioStream] = [_tone(), _tone(), _tone()]
	var randomizer := AudioMix.make_randomizer(variants)
	assert_eq(randomizer.streams_count, 3)
	assert_almost_eq(randomizer.random_pitch, 1.05)
	assert_almost_eq(randomizer.random_volume_offset_db, 2.0)


func test_a_crit_adds_its_ring_and_a_kill_adds_nothing() -> void:
	hit_audio.sounds = {&"impact_sparth": _tone(), &"hit_crit": _tone()}
	assert_eq(hit_audio.on_hit_landed({"weight": &"heavy"}), 1)
	assert_eq(hit_audio.voice_count(&"hit_crit"), 0)
	# A tick later, or it would be one more enemy of the same swing.
	await tree.physics_frame
	assert_eq(hit_audio.on_hit_landed({"weight": &"heavy", "crit": true, "kill": true}), 2)
	assert_eq(hit_audio.voice_count(&"hit_crit"), 1)


func test_a_layer_without_a_sound_is_left_out() -> void:
	hit_audio.sounds = {&"impact_axe": _tone()}
	assert_eq(hit_audio.on_hit_landed({"weight": &"medium", "crit": true}), 1, "no ring to play")
	assert_eq(hit_audio.voice_count(&"impact_axe"), 1)


func test_the_weapons_own_impact_plays_whatever_the_weight() -> void:
	for key: StringName in [&"impact_sparth", &"impact_axe", &"hit_crit"]:
		hit_audio.sounds[key] = _tone()
	var event := {"weight": &"heavy", "crit": true, "kill": true, "weapon": &"axe"}
	assert_eq(hit_audio.on_hit_landed(event), 2)
	assert_eq(hit_audio.voice_count(&"impact_axe"), 1)
	assert_eq(hit_audio.voice_count(&"impact_sparth"), 0, "the plain heavy hit stays out")
	assert_eq(hit_audio.voice_count(&"hit_crit"), 1)


## With the game's own recordings: no weapon, or one nobody recorded, is still heard.
func test_a_hit_without_a_known_weapon_sounds_by_its_weight() -> void:
	var sfx := CombatSfx.new()
	hit_audio.sounds = sfx.sounds_for_bus(AudioMix.COMBAT)
	var wanted := {&"light": &"impact_skean", &"medium": &"impact_axe", &"heavy": &"impact_sparth"}
	var last := -INF
	for weight in HitAudio.WEIGHTS:
		for event: Dictionary in [{"weight": weight}, {"weight": weight, "weapon": &"spade"}]:
			assert_eq(hit_audio.on_hit_landed(event), 1, "%s is heard" % event)
		assert_eq(
			hit_audio.voice_count(wanted[weight]), 2, "%s plays %s" % [weight, wanted[weight]]
		)
		var level: float = sfx.rows[wanted[weight]]["lufs"]
		assert_true(level > last, "%s is louder than the lighter one" % weight)
		last = level


func test_prewarm_makes_voices_within_the_cap() -> void:
	hit_audio.max_voices_per_sound = 3
	hit_audio.sounds = {&"hit_light": _tone(), &"hit_heavy": null}
	hit_audio.prewarm()
	assert_eq(hit_audio.voice_count(&"hit_light"), 2)
	assert_eq(hit_audio.voice_count(&"hit_heavy"), 0)
	hit_audio.prewarm(9)
	assert_eq(hit_audio.voice_count(&"hit_light"), 3)
	hit_audio.play(&"hit_light", Vector3.ZERO)
	assert_eq(hit_audio.get_child_count(), 3)


func test_pitch_applies_to_one_play_only() -> void:
	hit_audio.max_voices_per_sound = 1
	hit_audio.sounds = {&"hit_light": _tone()}
	assert_almost_eq(hit_audio.play(&"hit_light", Vector3.ZERO, 0.9).pitch_scale, 0.9)
	assert_almost_eq(hit_audio.play(&"hit_light", Vector3.ZERO).pitch_scale, 1.0)


func test_voices_per_sound_are_capped() -> void:
	hit_audio.max_voices_per_sound = 3
	hit_audio.sounds = {&"hit_light": _tone()}
	for i in 20:
		assert_not_null(hit_audio.play(&"hit_light", Vector3(i, 0, 0)))
	assert_true(hit_audio.voice_count(&"hit_light") <= 3)
	assert_eq(hit_audio.get_child_count(), hit_audio.voice_count(&"hit_light"))


func test_full_pool_steals_the_voice_that_started_longest_ago() -> void:
	hit_audio.max_voices_per_sound = 3
	hit_audio.sounds = {&"hit_light": _tone()}
	var first := hit_audio.play(&"hit_light", Vector3.ZERO)
	var second := hit_audio.play(&"hit_light", Vector3.ZERO)
	var third := hit_audio.play(&"hit_light", Vector3.ZERO)
	# Pool full: the 4th hit takes the first voice.
	assert_eq(hit_audio.play(&"hit_light", Vector3.ZERO), first)
	# The second voice ends on its own, so the 5th hit reuses it.
	second.stop()
	assert_eq(hit_audio.play(&"hit_light", Vector3.ZERO), second)
	# Pool full again: the 6th hit must cut the third voice, the oldest
	# still ringing, not the 5th hit that started one call earlier.
	assert_eq(hit_audio.play(&"hit_light", Vector3.ZERO), third)
	assert_eq(hit_audio.voice_count(&"hit_light"), 3)


func test_weight_accepts_gameplay_enum_and_names() -> void:
	assert_eq(HitAudio.weight_name(0), &"light")
	assert_eq(HitAudio.weight_name(2), &"heavy")
	assert_eq(HitAudio.weight_name(&"Medium"), &"medium")
	assert_eq(HitAudio.weight_name("nonsense"), &"light")
	hit_audio.sounds = {&"impact_sparth": _tone()}
	assert_eq(hit_audio.on_hit_landed({"weight": 2}), 1)


func test_a_sound_can_have_its_own_cap() -> void:
	hit_audio.max_voices_per_sound = 2
	hit_audio.voice_limits = {&"hit_heavy": 5}
	hit_audio.sounds = {&"hit_heavy": _tone(), &"hit_light": _tone()}
	for i in 8:
		hit_audio.play(&"hit_heavy", Vector3.ZERO)
		hit_audio.play(&"hit_light", Vector3.ZERO)
	assert_eq(hit_audio.voice_count(&"hit_heavy"), 5)
	assert_eq(hit_audio.voice_count(&"hit_light"), 2)


func test_voices_keep_hits_bright_at_camera_distance() -> void:
	hit_audio.sounds = {&"hit_light": _tone()}
	var player := hit_audio.play(&"hit_light", Vector3.ZERO)
	assert_true(player.attenuation_filter_cutoff_hz > 20000.0)
	var camera := IsometricCamera.new()
	var fade := 1.0 - camera.distance / player.max_distance
	var level := linear_to_db(minf(player.unit_size / camera.distance, 1.0) * fade)
	camera.free()
	assert_true(level > -1.5, "%.1f dB lost between hero and camera" % level)


func test_pooled_voice_picks_up_a_swapped_stream() -> void:
	var old_tone := _tone()
	var new_tone := _tone()
	hit_audio.sounds = {&"hit_light": old_tone}
	hit_audio.play(&"hit_light", Vector3.ZERO).stop()
	hit_audio.sounds = {&"hit_light": new_tone}
	assert_eq(hit_audio.play(&"hit_light", Vector3.ZERO).stream, new_tone)


func test_players_send_to_the_combat_bus() -> void:
	hit_audio.sounds = {&"hit_heavy": _tone()}
	var player := hit_audio.play(&"hit_heavy", Vector3(2, 0, 3))
	assert_eq(player.bus, AudioMix.COMBAT)
	assert_almost_eq(player.global_position, Vector3(2, 0, 3))
	assert_eq(hit_audio.play(&"missing", Vector3.ZERO), null)
