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
			var wav := _read_wav(path)
			assert_eq(wav.get("channels"), 1, "%s channels" % path)
			assert_eq(wav.get("rate"), 44100, "%s rate" % path)
			assert_eq(wav.get("bits"), 16, "%s bits" % path)
			var peak: float = wav.get("peak", 1.0)
			assert_true(peak <= MAX_PEAK, "%s peaks at %f" % [path, peak])


func test_hit_and_click_sounds_start_instantly() -> void:
	for key in INSTANT_KEYS:
		for path in SfxLibrary.variant_paths(key):
			var onset: float = _read_wav(path).get("onset", 1.0)
			assert_true(onset <= MAX_ONSET_SECONDS, "%s starts after %f s" % [path, onset])


func test_every_key_has_a_loudness_target() -> void:
	assert_eq(SfxLibrary.LOUDNESS_LUFS.size(), SfxLibrary.KEYS.size())
	for key in SfxLibrary.KEYS:
		assert_true(SfxLibrary.LOUDNESS_LUFS.has(key), "no loudness target for %s" % key)


func test_takes_are_normalised_to_their_loudness_target() -> void:
	for key in SfxLibrary.KEYS:
		var target: float = SfxLibrary.LOUDNESS_LUFS.get(key, 0.0)
		for path in SfxLibrary.variant_paths(key):
			var measured := _momentary_lufs(path)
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


## Loudest 100 ms window (25 ms hop) of K-weighted signal (ITU-R BS.1770
## filter; a 100 ms window because hearing integrates short sounds that fast).
## A sound shorter than a window is measured as if padded with silence.
func _momentary_lufs(path: String) -> float:
	var bytes := FileAccess.get_file_as_bytes(path)
	var rate := bytes.decode_u32(24)
	var count := (bytes.size() - 44) / 2
	var window := int(0.1 * rate)
	var hop := int(0.025 * rate)
	var squares := PackedFloat64Array()
	squares.resize(maxi(count, window))
	var stages := _k_weight_stages(rate)
	var state := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0])
	for i in squares.size():
		var x := bytes.decode_s16(44 + i * 2) / 32768.0 if i < count else 0.0
		for s in 2:
			var c: PackedFloat64Array = stages[s]
			var o := s * 4
			var y := c[0] * x + c[1] * state[o] + c[2] * state[o + 1]
			y -= c[3] * state[o + 2] + c[4] * state[o + 3]
			state[o + 1] = state[o]
			state[o] = x
			state[o + 3] = state[o + 2]
			state[o + 2] = y
			x = y
		squares[i] = x * x
	var best := 0.0
	var start := 0
	while start + window <= squares.size():
		var total := 0.0
		for i in range(start, start + window):
			total += squares[i]
		best = maxf(best, total / window)
		start += hop
	return -0.691 + 10.0 * log(maxf(best, 1e-12)) / log(10.0)


## BS.1770 pre-filter (high shelf) and RLB high pass as [b0, b1, b2, a1, a2].
func _k_weight_stages(rate: int) -> Array[PackedFloat64Array]:
	var k := tan(PI * 1681.974450955533 / rate)
	var vh := pow(10.0, 3.999843853973347 / 20.0)
	var vb := pow(vh, 0.4996667741545416)
	var q := 0.7071752369554196
	var a0 := 1.0 + k / q + k * k
	var shelf := PackedFloat64Array(
		[
			(vh + vb * k / q + k * k) / a0,
			2.0 * (k * k - vh) / a0,
			(vh - vb * k / q + k * k) / a0,
			2.0 * (k * k - 1.0) / a0,
			(1.0 - k / q + k * k) / a0,
		]
	)
	k = tan(PI * 38.13547087602444 / rate)
	q = 0.5003270373238773
	a0 = 1.0 + k / q + k * k
	var high_pass := PackedFloat64Array(
		[1.0, -2.0, 1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0]
	)
	return [shelf, high_pass]


## Reads a plain 44-byte-header PCM WAV: format, peak and the time the
## signal first passes 5% of full scale.
func _read_wav(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() <= 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		fail("%s is not a WAV file" % path)
		return {}
	var rate := bytes.decode_u32(24)
	var peak := 0.0
	var onset := -1.0
	for i in range(44, bytes.size() - 1, 2):
		var level := absf(bytes.decode_s16(i) / 32768.0)
		peak = maxf(peak, level)
		if onset < 0.0 and level > 0.05:
			onset = float(i - 44) / 2.0 / rate
	return {
		"channels": bytes.decode_u16(22),
		"rate": rate,
		"bits": bytes.decode_u16(34),
		"peak": peak,
		"onset": onset if onset >= 0.0 else INF,
	}
