class_name HitTable
extends RefCounted
## Reads Design's hit feedback table (spec 0008), the only home of its numbers.

const PATH := "res://data/combat/hit_feedback.json"

static var _table: Dictionary = {}


## How a body dies by a damage type: throw_share, down_seconds and so on.
static func death(type: StringName, overkill := false) -> Dictionary:
	return _read()["deaths"][String(type)]["overkill" if overkill else "normal"]


static func limit(key: StringName) -> float:
	return _read()["limits"][String(key)]


## Seconds from a killing blow until the body is gone: down, still, crumbled.
static func corpse_seconds(type: StringName) -> float:
	return death(type)["down_seconds"] + limit(&"body_seconds") + limit(&"crumble_seconds")


static func _read() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table
