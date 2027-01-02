class_name GearTables
extends RefCounted
## The bases and mods every item is made of (spec 0005), read once from data/items/.

const BASES := "res://data/items/gear_bases.json"
const DROPS := "res://data/items/drops.json"
const MODS := "res://data/items/gear_mods.json"

static var _bases := {}
static var _mods := {}
static var _drops := {}


## Every base by its id.
static func bases() -> Dictionary:
	if _bases.is_empty():
		_bases = _by_id(BASES, "bases")
	return _bases


## Every mod by its id.
static func mods() -> Dictionary:
	if _mods.is_empty():
		_mods = _by_id(MODS, "mods")
	return _mods


## What drops and how often, and what it takes to wear it (spec 0010).
static func drops() -> Dictionary:
	if _drops.is_empty():
		_drops = JSON.parse_string(FileAccess.get_file_as_string(DROPS))
	return _drops


static func _by_id(path: String, list: String) -> Dictionary:
	var found := {}
	for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path))[list]:
		found[StringName(row["id"])] = row
	return found
