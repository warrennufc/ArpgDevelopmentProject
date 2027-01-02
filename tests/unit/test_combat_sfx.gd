extends "res://tests/test_case.gd"
## Checks every take against its manifest row (data/audio/combat_sfx.json).

## About -0.5 dBFS, the ceiling the skill sounds use too.
const MAX_PEAK := 0.944
const MAX_ONSET_SECONDS := 0.002
## The onset is the first sample within 30 dB of the take's own peak, as in
## tools/audio/combat_dsp.py: a fixed level would call a quiet footstep late.
const ONSET_LEVEL := 0.0316
const LOUDNESS_TOLERANCE_DB := 0.5
const BUSES: Array[StringName] = [&"Combat", &"World", &"Voice", &"UI"]

var sfx: CombatSfx


func before_each() -> void:
	sfx = CombatSfx.new()


func test_manifest_rows_are_complete() -> void:
	assert_true(sfx.keys().size() > 0, "manifest has no sounds")
	for key in sfx.keys():
		var row: Dictionary = sfx.rows[key]
		for field in ["variants", "lufs", "bus", "max_seconds", "instant"]:
			assert_true(row.has(field), "%s has no %s" % [key, field])
		assert_true(sfx.bus_for(key) in BUSES, "%s bus %s" % [key, sfx.bus_for(key)])
		var least := 5 if key.begins_with("foot_") or key.begins_with("cloth_rags_run") else 3
		assert_true(sfx.variants(key) >= least, "%s has %d takes" % [key, sfx.variants(key)])


func test_paths_follow_the_naming_rule() -> void:
	var paths := sfx.variant_paths(&"whoosh_axe")
	assert_eq(paths.size(), 4)
	assert_eq(paths[3], "res://assets/audio/combat/whoosh_axe_4.wav")
	assert_eq(sfx.variant_paths(&"no_such_sound").size(), 0)


func test_unknown_key_is_silent_not_an_error() -> void:
	assert_eq(sfx.stream(&"no_such_sound"), null)
	assert_eq(sfx.bus_for(&"no_such_sound"), AudioMix.COMBAT)


func test_every_key_has_all_takes_in_one_randomizer() -> void:
	for key in sfx.keys():
		var stream := sfx.stream(key)
		assert_not_null(stream, "no takes for %s" % key)
		if stream == null:
			continue
		assert_eq(stream.streams_count, sfx.variants(key), "takes for %s" % key)
		assert_eq(stream.playback_mode, AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS)
		assert_eq(sfx.stream(key), stream, "the randomizer is shared, not rebuilt")


func test_sounds_for_bus_splits_the_manifest() -> void:
	var combat := sfx.sounds_for_bus(AudioMix.COMBAT)
	var world := sfx.sounds_for_bus(AudioMix.WORLD)
	var mouth := sfx.sounds_for_bus(AudioMix.VOICE)
	var menus := sfx.sounds_for_bus(AudioMix.UI)
	assert_eq(combat.size() + world.size() + mouth.size() + menus.size(), sfx.keys().size())
	assert_eq(menus.keys(), [&"ui_click", &"ui_hover"])
	assert_true(mouth.has(&"hero_man_death"))
	assert_true(world.has(&"foot_stone_walk"))
	assert_true(combat.has(&"impact_axe"))


func test_takes_match_their_manifest_row() -> void:
	for key in sfx.keys():
		var row: Dictionary = sfx.rows[key]
		for path in sfx.variant_paths(key):
			var wav := WavMeter.read(path)
			assert_false(wav.is_empty(), "%s is not a WAV file" % path)
			if wav.is_empty():
				continue
			assert_eq(wav["channels"], 1, "%s channels" % path)
			assert_eq(wav["rate"], 44100, "%s rate" % path)
			assert_eq(wav["bits"], 16, "%s bits" % path)
			assert_true(wav["peak"] <= MAX_PEAK, "%s peaks at %f" % [path, wav["peak"]])
			var length: float = wav["length"]
			assert_true(length <= row["max_seconds"] + 0.001, "%s lasts %f s" % [path, length])
			if row["instant"]:
				var onset: float = WavMeter.read(path, ONSET_LEVEL * wav["peak"])["onset"]
				assert_true(onset <= MAX_ONSET_SECONDS, "%s starts after %f s" % [path, onset])


func test_takes_sit_on_their_loudness_target() -> void:
	for key in sfx.keys():
		var target: float = sfx.rows[key]["lufs"]
		for path in sfx.variant_paths(key):
			if not FileAccess.file_exists(path):
				fail("missing %s" % path)
				continue
			var measured := WavMeter.momentary_lufs(path)
			assert_true(
				absf(measured - target) <= LOUDNESS_TOLERANCE_DB,
				"%s is %.2f LUFS, target %.1f" % [path, measured, target]
			)


## The weapons' hits lead the mix, because impact comes from sound (0 ms hit-stop).
func test_hits_sit_above_swings_dodges_efforts_and_the_interface() -> void:
	var hits: Array[StringName] = []
	var under: Array[StringName] = []
	for key in sfx.keys():
		if key.begins_with("impact_"):
			hits.append(key)
		for group: String in ["whoosh_", "cast_", "bow_", "dodge_", "ui_"]:
			if key.begins_with(group):
				under.append(key)
		if key.begins_with("hero_") and (key.ends_with("_strike") or key.ends_with("_dodge")):
			under.append(key)
	assert_true(hits.size() >= 5 and under.size() >= 15, "the groups are found")
	for hit in hits:
		for key in under:
			var gap: float = sfx.rows[hit]["lufs"] - sfx.rows[key]["lufs"]
			assert_true(gap >= 2.0, "%s only %.1f dB above %s" % [hit, gap, key])


## A menu may be run through quickly: a click is over before the next one, and
## passing over an entry is always softer than choosing it.
func test_interface_sounds_are_short_and_soft() -> void:
	for path in sfx.variant_paths(&"ui_click"):
		assert_true(WavMeter.read(path)["length"] <= 0.15, "%s is a click" % path)
	for path in sfx.variant_paths(&"ui_hover"):
		assert_true(WavMeter.read(path)["length"] <= 0.08, "%s is a tap" % path)
	assert_true(sfx.rows[&"ui_click"]["lufs"] - sfx.rows[&"ui_hover"]["lufs"] >= 3.0)
