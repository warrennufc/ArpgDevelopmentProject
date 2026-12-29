extends "res://tests/test_case.gd"
## One swing lands on every enemy in its arc on the same tick. Its sounds share
## their level, so a crowd is a little louder than one enemy and never four times
## as loud (measured before: 7 dB louder, over full scale), and nobody's hit is cut.

var hit_audio: HitAudio
var bridge: AnimationSoundBridge


func before_each() -> void:
	hit_audio = HitAudio.new()
	tree.root.add_child(hit_audio)
	bridge = AnimationSoundBridge.new()
	bridge.source = PosedClipSource.new()
	tree.root.add_child(bridge)


func after_each() -> void:
	hit_audio.free()
	bridge.free()


func _tone() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var silence := PackedByteArray()
	silence.resize(2205 * 2)
	wav.data = silence
	return wav


func test_crowd_starts_share_one_tick_and_leave_other_sounds_alone() -> void:
	hit_audio.max_voices_per_sound = 2
	hit_audio.sounds = {&"hit_light": _tone(), &"hit_heavy": _tone()}
	var first := hit_audio.play_in_crowd(&"hit_light", Vector3.ZERO, 1.0, -3.0)
	var second := hit_audio.play_in_crowd(&"hit_light", Vector3.ZERO, 1.0, -3.0)
	assert_almost_eq(first.volume_db, -3.0, 0.001)
	assert_almost_eq(second.volume_db, -3.0 - hit_audio.crowd_step_db, 0.001)
	assert_eq(hit_audio.play_in_crowd(&"hit_light", Vector3.ZERO), null, "no voice left this tick")
	assert_true(first.playing and second.playing, "and neither was cut for it")
	assert_almost_eq(hit_audio.play_in_crowd(&"hit_heavy", Vector3.ZERO).volume_db, 0.0, 0.001)
	assert_eq(hit_audio.play_in_crowd(&"missing", Vector3.ZERO), null)
	# A plain play() is never thinned, whatever the crowd did.
	assert_almost_eq(hit_audio.play(&"hit_light", Vector3.ZERO).volume_db, 0.0, 0.001)


## Seven enemies in one swing, as player_attack.gd reports them: one tick.
func test_a_swing_through_a_crowd_keeps_its_first_hit() -> void:
	var pool := bridge.combat_audio
	var heard := 0
	for i in 7:
		var hit := {"weight": &"heavy", "weapon": &"sparth", "position": Vector3(i, 0, 0)}
		heard += pool.on_hit_landed(hit)
	assert_eq(heard, pool.voice_limit(&"impact_sparth"), "as many as there are voices")
	var voices: Array = pool._pools[&"impact_sparth"]
	var levels: Array[float] = []
	for voice: AudioStreamPlayer3D in voices:
		assert_true(voice.playing)
		levels.append(voice.volume_db)
		assert_almost_eq(voice.position.x, float(levels.size() - 1), 0.001, "nobody's voice taken")
	assert_almost_eq(levels[0], 0.0, 0.001, "the first hit is whole")
	var power := 0.0
	for n in levels.size():
		assert_almost_eq(levels[n], -pool.crowd_step_db * n, 0.001, "hit %d" % (n + 1))
		power += db_to_linear(levels[n]) ** 2
	var louder := 10.0 * log(power) / log(10.0)
	assert_true(louder > 0.5 and louder < 3.0, "a crowd is %.1f dB louder than one" % louder)
	await tree.physics_frame
	var next := pool.play_in_crowd(&"impact_sparth", Vector3.ZERO)
	assert_almost_eq(next.volume_db, 0.0, 0.001, "the next swing starts whole again")
