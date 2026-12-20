class_name SfxLibrary
extends RefCounted
## Finds Emberfall's sound effect files by key.
##
## Each key has VARIANTS takes named <key>_<n>.wav in SFX_DIR, for example
## hit_heavy_1.wav to hit_heavy_3.wav. The hit_* keys are the layers
## HitAudio plays for one hit.
##
## PLACEHOLDER (#74): every file in SFX_DIR is a synthesised Alpha stand-in
## made by tools/audio/synth_placeholder_sfx.py, not a final sound. Keep the
## generator's key list in step with KEYS until #74 replaces the set.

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
## Loudness target of every take: its loudest 100 ms window of K-weighted
## signal (ITU-R BS.1770 filter, short window for short sounds), in LUFS.
## Hits lead the mix because impact comes from sound (0 ms hit-stop); enemy
## tells sit just under them, efforts, swings and dodges under those, UI and
## breathing lowest. The generator normalises to these. See
## docs/audio/sfx-loudness.md.
const LOUDNESS_LUFS := {
	&"hit_light": -15.0,
	&"hit_medium": -14.5,
	&"hit_heavy": -14.0,
	&"hit_crit": -15.0,
	&"hit_kill": -14.0,
	&"axe_swing": -18.0,
	&"bow_release": -18.0,
	&"staff_cast": -18.0,
	&"dodge_leap": -17.0,
	&"dodge_dash": -18.0,
	&"dodge_blink": -18.0,
	&"dummy_hit": -15.0,
	&"chaser_spot": -17.0,
	&"chaser_windup": -15.0,
	&"chaser_hit": -15.0,
	&"chaser_death": -17.0,
	&"ui_click": -22.0,
	&"ui_hover": -26.0,
	&"hero_grunt": -18.0,
	&"hero_pain": -17.0,
	&"hero_breath": -24.0,
}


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
