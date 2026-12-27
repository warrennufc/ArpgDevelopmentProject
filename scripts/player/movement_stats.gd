class_name MovementStats
extends RefCounted
## The one place movement speed bonuses are summed.
##
## Gear (boots), passives and buffs add a percentage bonus under their own
## source id; slows add a negative one. The player never has its base
## move_speed changed directly (Spec 0001, movement speed stat hook).

var _bonuses: Dictionary = {}


## Adds or replaces the bonus from one source, as a fraction (0.2 = +20%).
func set_bonus(source: StringName, fraction: float) -> void:
	_bonuses[source] = fraction


func remove_bonus(source: StringName) -> void:
	_bonuses.erase(source)


func clear() -> void:
	_bonuses.clear()


## Sum of every bonus and slow, before clamping.
func total_bonus() -> float:
	var total := 0.0
	for fraction: float in _bonuses.values():
		total += fraction
	return total


## Base speed times (1 + summed bonuses), with the sum clamped first.
static func effective_speed(
	base_speed: float, bonus: float, min_bonus: float, max_bonus: float
) -> float:
	return base_speed * (1.0 + clampf(bonus, min_bonus, max_bonus))
