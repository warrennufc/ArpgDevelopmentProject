class_name SfxBank
extends RefCounted
## Loads combat sounds from assets/audio/sfx and plays them at a position.
##
## Each event has numbered variants (axe_hit_1.wav ... axe_hit_3.wav) wrapped
## in an AudioStreamRandomizer that never repeats a variant back to back and
## shifts pitch about 5% and volume about 1 dB. Loops (fire_loop.wav) load
## as a single looping stream. Everything plays on the Combat bus, at the levels
## in data/audio/skill_sfx.json.
##
## A skill that lands on a crowd calls play_at() once for every enemy, so every
## one-shot follows HitAudio's crowd rule, and only MAX_LOOPS bodies are heard
## burning at once. An enemy's warning must always be heard whole: it plays through
## MobVoices, never through here.

const SFX_DIR := "res://assets/audio/sfx/"
const PITCH_RANDOM := 1.05
## Tighter than the house 2 dB, so chance never lifts a swing over its hit.
const VOLUME_RANDOM_DB := 1.0
const MAX_VARIANTS := 5
## Most voices one looping sound may have at once for one use. PROPOSED, to set by
## ear (#103).
const MAX_LOOPS := 2
## A blast crosses a pack within this many seconds, and that is one crowd. Shorter than
## the time between two uses of any skill. What lands later starts a new one. PROPOSED (#103).
const CROWD_SECONDS := 0.1

static var _cache := {}
## The pool every one-shot plays from. It outlives the skill that made the sound.
static var _voices: HitAudio
## Looping sound and its use to the players started for it.
static var _loops := {}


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


## Drops cached streams and voices (tests and scene changes; the next play makes
## them again).
static func clear_cache() -> void:
	_cache.clear()
	_loops.clear()
	if is_instance_valid(_voices):
		_voices.free()


## The pool for one-shots, made on first use. The root takes no children while a scene
## is being set up in it, so SkillFxPlayer asks early, and a pool that was refused is
## offered again at the next call.
static func voices(tree: SceneTree) -> HitAudio:
	if not is_instance_valid(_voices):
		_voices = HitAudio.new()
		_voices.name = "SkillVoices"
		_voices.crowd_seconds = CROWD_SECONDS
	if _voices.get_parent() == null:
		tree.root.add_child(_voices)
	return _voices


## Plays a sound at a world position. Returns the voice, or null when there is no
## such sound or enough of it is sounding already. A loop is a player of its own
## under parent, which the caller stops; a one-shot's voice is shared, so leave it be.
## Loops are counted for each use by itself, so burning bodies never silence a fireball.
static func play_at(
	parent: Node, sound: StringName, at: Vector3, volume_db := 0.0, use := &"body"
) -> AudioStreamPlayer3D:
	var audio := stream(sound)
	if audio == null:
		return null
	if audio is AudioStreamWAV:
		return _play_loop(parent, "%s/%s" % [sound, use], audio, at, volume_db)
	var pool := voices(parent.get_tree())
	if not pool.is_inside_tree():
		return null
	pool.sounds[sound] = audio
	return pool.play_in_crowd(sound, at, 1.0, volume_db)


static func _play_loop(
	parent: Node, key: StringName, audio: AudioStream, at: Vector3, volume_db: float
) -> AudioStreamPlayer3D:
	var live: Array = _loops.get(key, []).filter(
		func(player: Variant) -> bool: return is_instance_valid(player) and player.playing
	)
	_loops[key] = live
	if live.size() >= MAX_LOOPS:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = audio
	player.bus = AudioMix.COMBAT
	player.volume_db = volume_db
	# Ortho camera sits far away: keep stereo panning, drop distance fall-off.
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	AudioMix.start_at_full_level(player)
	parent.add_child(player)
	player.global_position = at
	# Enemies lit by one blast burn from different moments of the loop: in step, the
	# same flames add up twice as loud as they should.
	player.play(randf() * audio.get_length())
	live.append(player)
	return player
