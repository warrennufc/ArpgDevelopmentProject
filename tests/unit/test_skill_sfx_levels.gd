extends "res://tests/test_case.gd"
## The skill and status sounds sit in the sound-effects mix (#405): on the Combat
## bus, each take on its level in data/audio/skill_sfx.json, and a hit always louder
## than the swing or cast that leads to it.

const LEVELS_PATH := "res://data/audio/skill_sfx.json"
const SKILL_DIR := "res://data/skills/"
const TOLERANCE_DB := 0.5
## About -0.5 dBFS, as for the other sound sets.
const MAX_PEAK := 0.944
## A hit leads its own swing or cast by this much, more than chance can take back:
## each play varies by up to VOLUME_RANDOM_DB either way.
const HIT_LEAD_DB := 3.0

var levels: Dictionary


func before_each() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	levels = parsed["sounds"] if parsed is Dictionary else {}


func after_each() -> void:
	SfxBank.clear_cache()


func _takes(sound: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for file in DirAccess.get_files_at(SfxBank.SFX_DIR):
		var take := file.trim_suffix(".wav")
		if (
			file.ends_with(".wav")
			and (take == sound or take.trim_prefix(sound + "_").is_valid_int())
		):
			paths.append(SfxBank.SFX_DIR + file)
	return paths


func _skills() -> Array[SkillFx]:
	var skills: Array[SkillFx] = []
	for file in DirAccess.get_files_at(SKILL_DIR):
		var skill := load(SKILL_DIR + file) as SkillFx
		if skill != null:
			skills.append(skill)
	return skills


func test_a_skill_sound_plays_in_the_sound_effects_mix() -> void:
	var root := Node3D.new()
	tree.root.add_child(root)
	for sound: StringName in [&"slam", &"fire_loop"]:
		var voice := SfxBank.play_at(root, sound, Vector3.ZERO)
		assert_eq(voice.bus, AudioMix.COMBAT, "%s bus" % sound)
		voice.stop()
	root.queue_free()
	await tree.create_timer(0.1).timeout


func test_every_take_sits_on_its_level() -> void:
	assert_true(levels.size() > 0, "no levels in %s" % LEVELS_PATH)
	for sound: String in levels:
		var takes := _takes(sound)
		var least := 1 if levels[sound]["role"] == "loop" else 3
		assert_true(takes.size() >= least, "%s has %d takes" % [sound, takes.size()])
		for path in takes:
			var measured := WavMeter.momentary_lufs(path)
			var target: float = levels[sound]["lufs"]
			assert_true(
				absf(measured - target) <= TOLERANCE_DB,
				"%s is %.2f LUFS, target %.1f" % [path, measured, target]
			)
			var peak: float = WavMeter.read(path)["peak"]
			assert_true(peak <= MAX_PEAK, "%s peaks at %f" % [path, peak])


func test_every_take_is_a_mono_16_bit_wav() -> void:
	for sound: String in levels:
		for path in _takes(sound):
			var wav := WavMeter.read(path)
			assert_false(wav.is_empty(), "%s is not a WAV file" % path)
			assert_eq(wav.get("channels"), 1, "%s channels" % path)
			assert_eq(wav.get("rate"), 44100, "%s rate" % path)
			assert_eq(wav.get("bits"), 16, "%s bits" % path)


func test_every_sound_a_skill_or_status_uses_has_a_level() -> void:
	var skills := _skills()
	assert_true(skills.size() > 0, "no skills found")
	var used := {&"ash_death": true}
	for skill in skills:
		for sound: StringName in [
			skill.windup_sound,
			skill.release_sound,
			skill.travel_sound,
			skill.impact_sound,
			skill.land_sound,
		]:
			used[sound] = true
	for preset: Dictionary in StatusFx.PRESETS.values():
		used[preset.get("sound", &"")] = true
		used[preset.get("loop_sound", &"")] = true
	used.erase(&"")
	for sound: StringName in used:
		assert_true(levels.has(String(sound)), "%s has no level" % sound)


func test_a_hit_is_louder_than_what_leads_to_it() -> void:
	assert_true(HIT_LEAD_DB > 2.0 * SfxBank.VOLUME_RANDOM_DB, "chance can hide a hit")
	for skill in _skills():
		if skill.impact_sound == &"":
			continue
		var hit: float = levels[String(skill.impact_sound)]["lufs"]
		for sound: StringName in [skill.windup_sound, skill.release_sound]:
			if sound != &"":
				var lead: float = hit - float(levels[String(sound)]["lufs"])
				assert_true(
					lead >= HIT_LEAD_DB,
					"%s: %s leads %s by %.1f dB" % [skill.id, skill.impact_sound, sound, lead]
				)
