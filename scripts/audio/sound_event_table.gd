class_name SoundEventTable
extends RefCounted
## Loads a rig's sound events and installs them as animation markers.
##
## Godot 4.8's glTF import drops markers and clip extras, so the events live in
## data/audio/sound_events/<rig>.json (written by
## tools/audio/clip_sound_events.py) and are put back on the clips at load.
##
## Marker names must be unique inside a clip, so the second and later markers
## of one event get a suffix: "foot:l", "foot:l#2", "foot:l#3". The part before
## the "#" is the event of the contract in docs/audio/combat-sound-events.md.
## Two markers cannot share a time either (Godot replaces the first one), so
## simultaneous events sit MARKER_GAP apart.

const TABLE_DIR := "res://data/audio/sound_events"
const SUFFIX := "#"
## Wide enough that Godot's relative time comparison keeps both markers.
const MARKER_GAP := 0.0002
## Every event the contract names.
const EVENTS: Array[StringName] = [
	&"foot:l",
	&"foot:r",
	&"scuff:l",
	&"scuff:r",
	&"land",
	&"cloth",
	&"breath",
	&"effort",
	&"whoosh",
	&"contact",
	&"grip",
	&"dodge",
	&"bow:draw",
	&"bow:release",
	&"cast:charge",
	&"cast",
	&"vocal",
	&"body:fall",
]

## Clip name to {"length", "loop", "speed", "source", "events"}.
var clips: Dictionary = {}


## The table of one rig, for example load_rig("castaway"). Empty when the file
## is missing or broken.
static func load_rig(rig: String) -> SoundEventTable:
	var path := "%s/%s.json" % [TABLE_DIR, rig]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("SoundEventTable: cannot read %s" % path)
		return SoundEventTable.new()
	return from_data(parsed)


static func from_data(data: Dictionary) -> SoundEventTable:
	var table := SoundEventTable.new()
	table.clips = data.get("clips", {})
	return table


## The table inside Animation's <file>.clips.json: clip name to a row whose
## "sound_events" are in our format. Clips without any are left out.
static func from_clips(info: Dictionary) -> SoundEventTable:
	var table := SoundEventTable.new()
	for clip: String in info:
		var events: Array = info[clip].get("sound_events", [])
		if not events.is_empty():
			table.clips[clip] = {"events": events, "loop": info[clip].get("loop", false)}
	return table


## The contract event of a marker: "foot:l#2" gives "foot:l".
static func event_name(marker: StringName) -> StringName:
	return StringName(String(marker).get_slice(SUFFIX, 0))


## True when a clip already carries sound markers, from Animation or from an
## earlier install.
static func has_sound_markers(animation: Animation) -> bool:
	for marker in animation.get_marker_names():
		if event_name(marker) in EVENTS:
			return true
	return false


## Adds the events of one clip to an animation. Returns how many were added:
## none when the clip carries its own sound markers, because those win (#120).
static func add_markers(animation: Animation, events: Array) -> int:
	if has_sound_markers(animation):
		return 0
	var sorted := events.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["t"] < b["t"])
	var times := PackedFloat64Array()
	for entry: Dictionary in sorted:
		var time := float(entry["t"])
		if not times.is_empty():
			time = maxf(time, times[-1] + MARKER_GAP)
		times.append(time)
	# Markers pushed past the end move back in front of it.
	var latest := animation.length
	for i in range(times.size() - 1, -1, -1):
		times[i] = minf(times[i], latest)
		latest = times[i] - MARKER_GAP
	var seen := {}
	for i in sorted.size():
		var event: String = sorted[i]["event"]
		seen[event] = seen.get(event, 0) + 1
		var marker := event if seen[event] == 1 else event + SUFFIX + str(seen[event])
		animation.add_marker(marker, times[i])
	return sorted.size()


## Installs one clip that no AnimationPlayer holds. Returns the markers added.
func install_clip(clip: StringName, animation: Animation) -> int:
	return add_markers(animation, clips[clip]["events"]) if clips.has(clip) else 0


## Installs every clip the player has. Returns how many markers were added.
func install(player: AnimationPlayer) -> int:
	var added := 0
	for clip: String in clips:
		if player.has_animation(clip):
			added += add_markers(player.get_animation(clip), clips[clip]["events"])
	return added
