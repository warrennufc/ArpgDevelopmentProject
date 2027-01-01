extends "res://tests/test_case.gd"
## A hit's first milliseconds carry its punch, so every 3D voice must start at full
## level. Records what really comes out of a bus: a tone that is as loud in its
## first 3 ms as later on. Godot's own fade-in costs it 4 dB or more (#103).

const BUS := &"AttackTest"
const TONE_HZ := 1000
## The game camera's distance to the hero.
const CAMERA := 40.0

var root: Node3D
var capture := AudioEffectCapture.new()


func before_each() -> void:
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, BUS)
	AudioServer.add_bus_effect(bus, capture)
	root = Node3D.new()
	var camera := Camera3D.new()
	camera.position.z = CAMERA
	root.add_child(camera)
	tree.root.add_child(root)
	camera.make_current()


func after_each() -> void:
	root.free()
	AudioServer.remove_bus(AudioServer.get_bus_index(BUS))


## A square wave, equally loud from its first sample to its last.
func _tone() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = roundi(AudioServer.get_mix_rate())
	var bytes := PackedByteArray()
	var count := wav.mix_rate / 10
	bytes.resize(count * 2)
	for i in count:
		var up := (i * TONE_HZ * 2 / wav.mix_rate) % 2 == 0
		bytes.encode_s16(i * 2, 8000 if up else -8000)
	wav.data = bytes
	return wav


## Level of the first 3 ms against the level from 20 to 30 ms, in dB.
func _attack_db(voice: AudioStreamPlayer3D) -> float:
	voice.bus = BUS
	for i in 30:
		await tree.physics_frame
	var sound := capture.get_buffer(capture.get_frames_available())
	var start := 0
	while start < sound.size() and sound[start].is_zero_approx():
		start += 1
	var per_ms := AudioServer.get_mix_rate() / 1000.0
	if sound.size() - start < 30 * per_ms:
		return -INF
	return linear_to_db(
		(
			_level(sound, start, start + roundi(3 * per_ms))
			/ _level(sound, start + roundi(20 * per_ms), start + roundi(30 * per_ms))
		)
	)


func _level(sound: PackedVector2Array, from: int, to: int) -> float:
	var sum := 0.0
	for i in range(from, to):
		sum += sound[i].x * sound[i].x
	return sqrt(sum / (to - from))


func test_a_hit_starts_at_full_level_wherever_it_lands() -> void:
	var pool := HitAudio.new()
	pool.bus = BUS
	pool.sounds = {&"hit_heavy": _tone()}
	root.add_child(pool)
	# Nearer than unit_size, at the hero, and far across the screen.
	for depth: float in [12.0, 0.0, -12.0]:
		capture.clear_buffer()
		var attack := await _attack_db(pool.play(&"hit_heavy", Vector3(4, 0, depth)))
		assert_almost_eq(attack, 0.0, 0.5, "%.0f m towards the camera" % depth)


func test_a_reused_voice_starts_at_full_level() -> void:
	var pool := HitAudio.new()
	pool.bus = BUS
	pool.max_voices_per_sound = 1
	pool.sounds = {&"hit_heavy": _tone()}
	root.add_child(pool)
	var voice := pool.play(&"hit_heavy", Vector3.ZERO)
	for i in 3:
		await tree.physics_frame
	pool.fade_out(voice)
	for i in 30:
		await tree.physics_frame
	capture.clear_buffer()
	assert_eq(pool.play(&"hit_heavy", Vector3.ZERO), voice)
	assert_almost_eq(await _attack_db(voice), 0.0, 0.5)


func test_a_skill_effect_starts_at_full_level() -> void:
	# A bare WAV is a loop to SfxBank, which starts anywhere in it.
	SfxBank._cache[&"attack_test"] = AudioMix.make_randomizer([_tone()], 0.0, 0.0)
	var voice := SfxBank.play_at(root, &"attack_test", Vector3.ZERO)
	assert_almost_eq(await _attack_db(voice), 0.0, 0.5)
	SfxBank.clear_cache()
