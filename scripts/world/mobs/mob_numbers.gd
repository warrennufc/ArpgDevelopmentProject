class_name MobNumbers
extends RefCounted
## Life and damage of a mob for its role and level. They come from Design's one
## table and formulas (data/balance/fundamentals.json), so nothing in the game
## holds a second copy of them.

const Formulas := preload("res://tools/design/fundamentals/combat_math.gd")

static var _tunables: Dictionary = {}


static func life(role: StringName, level: int) -> float:
	return Formulas.mob_life(_table(), level, role)


## Damage of one basic blow, before the hero's defences.
static func damage(role: StringName, level: int) -> float:
	return Formulas.mob_hit(_table(), level, role)


static func _table() -> Dictionary:
	if _tunables.is_empty():
		_tunables = Formulas.load_tunables()
	return _tunables
