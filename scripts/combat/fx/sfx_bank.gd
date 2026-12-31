class_name SfxBank
extends RefCounted
## Loads combat sounds from assets/audio/sfx and plays them at a position.
##
## Each event has numbered variants (axe_hit_1.wav ... axe_hit_3.wav) wrapped
## in an AudioStreamRandomizer that never repeats a variant back to back and
## shifts pitch about 5% and volume about 1 dB. Loops (fire_loop.wav) load
## as a single looping stream. Everything plays on the Combat bus, at the levels
## in data/audio/skill_sfx.json.

const SFX_DIR := "res://assets/audio/sfx/"
const PITCH_RANDOM := 1.05
## Tighter than the house 2 dB, so chance never lifts a swing over its hit.
const VOLUME_RANDOM_DB := 1.0
const MAX_VARIANTS := 5

static var _cache := {}


static func has_sound(sound: StringName) -> bool:
	return stream(sound) != null


## The randomised stream for an event, or null if no file exists.
static func stream(sound: StringName) -> AudioStream:
	if sound == &"":
		return null
	if _cache.has(sound):
		return _cache[sound]
	var result: AudioStream = null
	var single := SFX_DIR + String(sound) + ".wav"
	if ResourceLoader.exists(single):
		var loop := load(single) as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = loop.get_length() * loop.mix_rate
		result = loop
	else:
		var random := AudioStreamRandomizer.new()
		random.random_pitch = PITCH_RANDOM
		random.random_volume_offset_db = VOLUME_RANDOM_DB
		random.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		for i in range(1, MAX_VARIANTS + 1):
			var path := "%s%s_%d.wav" % [SFX_DIR, sound, i]
			if ResourceLoader.exists(path):
				random.add_stream(-1, load(path))
		if random.streams_count > 0:
			result = random
	_cache[sound] = result
	return result


## Drops cached streams (tests and scene changes; the next play reloads them).
static func clear_cache() -> void:
	_cache.clear()


## Plays a sound at a world position. Returns the player so loops can be
## stopped; one-shots free themselves.
static func play_at(
	parent: Node, sound: StringName, at: Vector3, volume_db := 0.0
) -> AudioStreamPlayer3D:
	var audio := stream(sound)
	if audio == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = audio
	player.bus = AudioMix.COMBAT
	player.volume_db = volume_db
	# Ortho camera sits far away: keep stereo panning, drop distance fall-off.
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.max_polyphony = 4
	AudioMix.start_at_full_level(player)
	parent.add_child(player)
	player.global_position = at
	player.play()
	if not (audio is AudioStreamWAV):
		player.finished.connect(player.queue_free)
	return player
