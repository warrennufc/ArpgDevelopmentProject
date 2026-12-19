class_name SfxLibrary
extends RefCounted
## Finds Emberfall's sound effect files by key.
##
## Each key has VARIANTS takes named <key>_<n>.wav in SFX_DIR, for example
## hit_heavy_1.wav to hit_heavy_3.wav. The Alpha placeholders are made by
## tools/audio/synth_placeholder_sfx.py; keep its key list in step with
## KEYS. The hit_* keys are the layers HitAudio plays for one hit.

const SFX_DIR := "res://assets/audio/sfx"
const VARIANTS := 3
const KEYS: Array[StringName] = [
	&"hit_light",
	&"hit_medium",
	&"hit_heavy",
	&"hit_crit",
	&"hit_kill",
	&"axe_swing",
	&"bow_release",
	&"staff_cast",
	&"dodge_leap",
	&"dodge_dash",
	&"dodge_blink",
	&"dummy_hit",
	&"chaser_spot",
	&"chaser_windup",
	&"chaser_hit",
	&"chaser_death",
	&"ui_click",
	&"ui_hover",
	&"hero_grunt",
	&"hero_pain",
	&"hero_breath",
]


## Resource paths of every take of a key, in order.
static func variant_paths(key: StringName) -> PackedStringArray:
	var paths := PackedStringArray()
	for n in range(1, VARIANTS + 1):
		paths.append("%s/%s_%d.wav" % [SFX_DIR, key, n])
	return paths


## Loads every take of a key that exists. An unknown key gives an empty
## list, so a missing sound stays silent instead of crashing.
static func load_variants(key: StringName) -> Array[AudioStream]:
	var streams: Array[AudioStream] = []
	for path in variant_paths(key):
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				streams.append(stream)
	return streams


## Every key mapped to its loaded takes.
static func load_all() -> Dictionary:
	var library := {}
	for key in KEYS:
		library[key] = load_variants(key)
	return library
