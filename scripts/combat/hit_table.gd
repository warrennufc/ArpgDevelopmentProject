class_name HitTable
extends RefCounted
## Reads Design's hit feedback table (spec 0008), the only home of its numbers.

const PATH := "res://data/combat/hit_feedback.json"

static var _table: Dictionary = {}


## How a body dies by a damage type: throw_share, down_seconds and so on.
static func death(type: StringName, overkill := false) -> Dictionary:
	return _read()["deaths"][String(type)]["overkill" if overkill else "normal"]


## What a hit of this weight looks like. Takes [enum AttackData.Weight] or a name.
static func weight(of: Variant) -> Dictionary:
	return _read()["weights"][String(HitAudio.weight_name(of))]


## What an event looks like or adds, such as leap_land, blink_out or overkill.
static func event(key: StringName) -> Dictionary:
	return _read()["events"][String(key)]


## What a critical hit adds.
static func crit() -> Dictionary:
	return _read()["crit"]


## What a blow on the hero shows. Takes a row of the table's "hero_hits".
static func hero_hit(kind: StringName) -> Dictionary:
	return _read()["hero_hits"][String(kind)]


## How an enemy of this material sprays.
static func material(of: StringName) -> Dictionary:
	return _read()["materials"][String(of)]


static func color(of: String) -> Color:
	return Color(_read()["colors"][of] as String)


## The numbers of a whole block, such as "spray" or "number".
static func block(key: StringName) -> Dictionary:
	return _read()[String(key)]


static func limit(key: StringName) -> float:
	return _read()["limits"][String(key)]


## Seconds from a killing blow until the body is gone: down, still, crumbled.
static func corpse_seconds(type: StringName) -> float:
	return death(type)["down_seconds"] + limit(&"body_seconds") + limit(&"crumble_seconds")


static func _read() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table
