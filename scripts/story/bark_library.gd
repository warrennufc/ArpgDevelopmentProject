class_name BarkLibrary
extends RefCounted
## Short in-combat lines (barks) loaded from a JSON file in story/barks/.
##
## Each event (for example "hero.low_life") has a speaker, a cooldown and a
## list of lines with stable ids. Gameplay asks for a line when the event
## happens; Audio can play the voice file named after the line's id. The
## library never returns the same line twice in a row for one event.
## Cooldowns are not enforced here: the caller checks cooldown_seconds().

const DEFAULT_PATH := "res://story/barks/alpha_barks.json"

var _events: Dictionary = {}
var _last_index: Dictionary = {}


## Loads barks from a JSON file. Returns an empty library if the file is
## missing or malformed, and reports the problem with push_error.
static func load_from(path: String = DEFAULT_PATH) -> BarkLibrary:
	var library := BarkLibrary.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("BarkLibrary: cannot open %s" % path)
		return library
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.get("events") is Dictionary:
		push_error("BarkLibrary: %s has no events dictionary" % path)
		return library
	library._events = parsed["events"]
	return library


## Builds a library straight from an events dictionary (used by tests).
static func from_events(events: Dictionary) -> BarkLibrary:
	var library := BarkLibrary.new()
	library._events = events
	return library


func has_event(event: String) -> bool:
	return _events.has(event)


func event_names() -> PackedStringArray:
	return PackedStringArray(_events.keys())


func speaker(event: String) -> String:
	return str(_events.get(event, {}).get("speaker", ""))


func cooldown_seconds(event: String) -> float:
	return float(_events.get(event, {}).get("cooldown_seconds", 0.0))


## All lines for an event, each a Dictionary with "id" and "text".
func lines(event: String) -> Array:
	return _events.get(event, {}).get("lines", [])


## Picks a random line for the event, never the one picked last time for it
## when there is more than one. Returns an empty Dictionary for an unknown or
## empty event.
func pick(event: String, rng: RandomNumberGenerator) -> Dictionary:
	var options := lines(event)
	if options.is_empty():
		return {}
	var index := next_index(options.size(), int(_last_index.get(event, -1)), rng)
	_last_index[event] = index
	return options[index]


## Random index in [0, count) that differs from last_index when count > 1.
static func next_index(count: int, last_index: int, rng: RandomNumberGenerator) -> int:
	if count <= 1:
		return 0
	if last_index < 0 or last_index >= count:
		return rng.randi_range(0, count - 1)
	var index := rng.randi_range(0, count - 2)
	if index >= last_index:
		index += 1
	return index
