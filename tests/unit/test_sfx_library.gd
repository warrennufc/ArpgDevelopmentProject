extends "res://tests/test_case.gd"

## Sounds that must start on the frame they are played (issue #35).
const INSTANT_KEYS: Array[StringName] = [
	&"hit_light", &"hit_medium", &"hit_heavy", &"hit_crit", &"hit_kill", &"ui_click"
]
const MAX_ONSET_SECONDS := 0.002
const MAX_LENGTH_SECONDS := 1.0
## About -0.5 dBFS: placeholders must not clip before the Master limiter.
const MAX_PEAK := 0.944
## How far a take's measured loudness may sit from its SfxLibrary target.
const LOUDNESS_TOLERANCE_DB := 0.5


func test_paths_follow_the_naming_rule() -> void:
	var paths := SfxLibrary.variant_paths(&"hit_heavy")
	assert_eq(paths.size(), SfxLibrary.VARIANTS)
	assert_eq(paths[0], "res://assets/audio/sfx/hit_heavy_1.wav")
	assert_eq(paths[2], "res://assets/audio/sfx/hit_heavy_3.wav")


func test_keys_are_unique_and_cover_hit_layers() -> void:
	var seen := {}
	for key in SfxLibrary.KEYS:
		assert_false(seen.has(key), "duplicate key %s" % key)
		seen[key] = true
	for layer in [&"hit_light", &"hit_medium", &"hit_heavy", &"hit_crit", &"hit_kill"]:
		assert_true(seen.has(layer), "missing hit layer %s" % layer)


func test_every_key_has_all_takes_loaded() -> void:
	var library := SfxLibrary.load_all()
	assert_eq(library.size(), SfxLibrary.KEYS.size())
	for key in SfxLibrary.KEYS:
		var takes: Array = library[key]
		assert_eq(takes.size(), SfxLibrary.VARIANTS, "takes for %s" % key)
		for stream: AudioStream in takes:
			assert_true(stream is AudioStreamWAV, "%s is not a WAV" % key)
			var length := stream.get_length()
			assert_true(
				length > 0.0 and length <= MAX_LENGTH_SECONDS, "%s length %f" % [key, length]
			)


func test_unknown_key_is_silent_not_an_error() -> void:
	assert_eq(SfxLibrary.load_variants(&"no_such_sound").size(), 0)


func test_source_files_are_mono_16_bit_and_do_not_clip() -> void:
	for key in SfxLibrary.KEYS:
		for path in SfxLibrary.variant_paths(key):
			var wav := WavMeter.read(path)
			assert_false(wav.is_empty(), "%s is not a WAV file" % path)
			assert_eq(wav.get("channels"), 1, "%s channels" % path)
			assert_eq(wav.get("rate"), 44100, "%s rate" % path)
			assert_eq(wav.get("bits"), 16, "%s bits" % path)
			var peak: float = wav.get("peak", 1.0)
			assert_true(peak <= MAX_PEAK, "%s peaks at %f" % [path, peak])


func test_hit_and_click_sounds_start_instantly() -> void:
	for key in INSTANT_KEYS:
		for path in SfxLibrary.variant_paths(key):
			var onset: float = WavMeter.read(path).get("onset", 1.0)
			assert_true(onset <= MAX_ONSET_SECONDS, "%s starts after %f s" % [path, onset])


func test_every_key_has_a_loudness_target() -> void:
	assert_eq(SfxLibrary.LOUDNESS_LUFS.size(), SfxLibrary.KEYS.size())
	for key in SfxLibrary.KEYS:
		assert_true(SfxLibrary.LOUDNESS_LUFS.has(key), "no loudness target for %s" % key)


func test_takes_are_normalised_to_their_loudness_target() -> void:
	for key in SfxLibrary.KEYS:
		var target: float = SfxLibrary.LOUDNESS_LUFS.get(key, 0.0)
		for path in SfxLibrary.variant_paths(key):
			var measured := WavMeter.momentary_lufs(path)
			assert_true(
				absf(measured - target) <= LOUDNESS_TOLERANCE_DB,
				"%s is %.2f LUFS, target %.1f" % [path, measured, target]
			)


func test_hits_and_enemy_tells_sit_above_swings_dodges_efforts_and_ui() -> void:
	var loud := [&"hit_light", &"hit_medium", &"hit_heavy", &"chaser_windup"]
	var quiet := [
		&"axe_swing",
		&"bow_release",
		&"staff_cast",
		&"dodge_leap",
		&"dodge_dash",
		&"dodge_blink",
		&"hero_grunt",
		&"hero_pain",
		&"ui_click",
		&"ui_hover"
	]
	for a in loud:
		for b in quiet:
			var gap: float = SfxLibrary.LOUDNESS_LUFS[a] - SfxLibrary.LOUDNESS_LUFS[b]
			assert_true(gap >= 2.0, "%s only %.1f dB above %s" % [a, gap, b])
