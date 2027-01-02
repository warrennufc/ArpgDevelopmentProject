class_name SaveZones
extends RefCounted
## What a save has to know about the world (spec 0011): which zones there are, their packs,
## how many squares of ground each has, where a hero can stand when he comes back, and the
## steps of the story. Read once from data/world/levels and data/story/steps.json.

const LAYOUT := "res://data/world/levels/%s.json"
const STEPS := "res://data/story/steps.json"
const FIRST := "act1_drowned_strand"
## Side of a square of explored ground, in metres.
const SQUARE := 4.0

static var _zones := {}
static var _steps: Array = []


## Every zone by its id, in story order:
## {"name", "town", "places", "packs": {id: mobs}, "corner", "columns", "rows"}.
static func all() -> Dictionary:
	if _zones.is_empty():
		var found := {}
		var id := FIRST
		while id != "" and not found.has(id):
			var act := id.get_slice("_", 0)
			var path := LAYOUT % (act + "/" + id.trim_prefix(act + "_"))
			var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if layout == null:
				break
			found[id] = _zone(layout)
			id = layout["markers"].get("exit_next_zone", "")
		_zones = found
	return _zones


static func steps() -> Array:
	if _steps.is_empty():
		_steps = JSON.parse_string(FileAccess.get_file_as_string(STEPS))["steps"]
	return _steps


static func squares(zone: Dictionary) -> int:
	return zone["columns"] * zone["rows"]


## The square a spot of the ground lies in, counted along x first; -1 outside the zone.
static func square_at(zone: Dictionary, x: float, y: float) -> int:
	var column := floori((x - zone["corner"].x) / SQUARE)
	var row := floori((y - zone["corner"].y) / SQUARE)
	if column < 0 or row < 0 or column >= zone["columns"] or row >= zone["rows"]:
		return -1
	return row * int(zone["columns"]) + column


static func _zone(layout: Dictionary) -> Dictionary:
	var markers: Dictionary = layout["markers"]
	var places: Array[String] = ["start", "far_end"]
	if markers.has("waypoint"):
		places.append("waypoint")
	if layout.has("town"):
		places.append("town")
	for landmark: Dictionary in layout.get("landmarks", []):
		if landmark.get("kind") == "campfire" and "campfire" not in places:
			places.append("campfire")
	var packs := {}
	for pack: Dictionary in layout["packs"]:
		packs[pack["id"]] = int(pack["count"])
	var bounds: Array = layout["bounds"]
	return {
		"name": layout["display_name"],
		"town": layout.has("town"),
		"places": places,
		"packs": packs,
		"corner": Vector2(bounds[0], bounds[1]),
		"columns": ceili((bounds[2] - bounds[0]) / SQUARE),
		"rows": ceili((bounds[3] - bounds[1]) / SQUARE),
	}
