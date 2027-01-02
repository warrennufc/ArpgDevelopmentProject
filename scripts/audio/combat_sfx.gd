class_name CombatSfx
extends RefCounted
## The recorded sounds (combat, creatures, the hero, the menus), read from the
## manifest data/audio/combat_sfx.json.
##
## The manifest is the only list of keys: takes, loudness target, bus and
## longest length all live there, and tools/audio builds the files from the
## same rows. Each key has takes named <key>_<n>.wav in SFX_DIR. A take that
## does not exist yet is skipped, and a key with none stays silent.

const MANIFEST_PATH := "res://data/audio/combat_sfx.json"
const SFX_DIR := "res://assets/audio/combat"

## Sound key to its manifest row.
var rows: Dictionary = {}

var _streams: Dictionary = {}


func _init(manifest_path: String = MANIFEST_PATH) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if parsed is Dictionary:
		var sounds: Dictionary = parsed.get("sounds", {})
		for key: String in sounds:
			rows[StringName(key)] = sounds[key]
	else:
		push_error("CombatSfx: cannot read %s" % manifest_path)


## Every sound key, in manifest order.
func keys() -> Array[StringName]:
	var found: Array[StringName] = []
	found.assign(rows.keys())
	return found


## Bus a key plays on. Unknown keys go to Combat.
func bus_for(key: StringName) -> StringName:
	return StringName(str(_row(key).get("bus", AudioMix.COMBAT)))


## Number of takes the manifest asks for.
func variants(key: StringName) -> int:
	return int(_row(key).get("variants", 0))


## The key's own cap on voices at once, or 0 for the pool's house cap.
func max_voices(key: StringName) -> int:
	return int(_row(key).get("max_voices", 0))


## Resource paths of every take the manifest asks for, in order.
func variant_paths(key: StringName) -> PackedStringArray:
	var paths := PackedStringArray()
	for n in range(1, variants(key) + 1):
		paths.append("%s/%s_%d.wav" % [SFX_DIR, key, n])
	return paths


## The takes of a key that exist, each played at random with the house
## variation, or null when there are none.
func stream(key: StringName) -> AudioStreamRandomizer:
	if not _streams.has(key):
		var takes: Array[AudioStream] = []
		for path in variant_paths(key):
			if ResourceLoader.exists(path):
				takes.append(load(path) as AudioStream)
		_streams[key] = null if takes.is_empty() else _randomizer(key, takes)
	return _streams[key]


## Key to stream for every key on one bus that has a take: what
## HitAudio.sounds wants.
func sounds_for_bus(bus: StringName) -> Dictionary:
	var sounds := {}
	for key: StringName in rows:
		if bus_for(key) == bus and stream(key) != null:
			sounds[key] = stream(key)
	return sounds


## Key to its own cap for every key on one bus that has one: what
## HitAudio.voice_limits wants.
func voice_limits_for_bus(bus: StringName) -> Dictionary:
	var limits := {}
	for key: StringName in rows:
		if bus_for(key) == bus and max_voices(key) > 0:
			limits[key] = max_voices(key)
	return limits


## Swings, hits and dodges name a tight volume spread in the manifest, so chance
## never lifts a swing over a hit. The rest take the house spread.
func _randomizer(key: StringName, takes: Array[AudioStream]) -> AudioStreamRandomizer:
	var row := _row(key)
	if row.has("volume_spread_db"):
		return AudioMix.make_randomizer(takes, 0.05, float(row["volume_spread_db"]))
	return AudioMix.make_randomizer(takes)


func _row(key: StringName) -> Dictionary:
	return rows.get(key, {})
