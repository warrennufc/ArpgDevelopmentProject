class_name Health
extends Node
## Life pool for any character (player or monster).
##
## Max life comes from a base value plus Stamina. There are no healing
## potions in Emberfall: life returns through regeneration (gear, passives,
## food buffs) and resting. Numbers are placeholders owned by Design.

signal life_changed(current: float, maximum: float)
signal died

## Life every character has before stats.
@export var base_life: float = 50.0
## Extra maximum life granted per point of Stamina.
@export var life_per_stamina: float = 5.0
## Starting Stamina; the stats system will set this later.
@export var stamina: int = 10:
	set(value):
		stamina = value
		_refresh_max_life()
## Life restored per second while alive.
@export var life_regen_per_second: float = 1.0

var max_life: float = 0.0
var life: float = 0.0


func _init() -> void:
	max_life = compute_max_life(base_life, stamina, life_per_stamina)
	life = max_life


## On the physics tick, like every other rule of a fight: life that came back once a
## drawn frame arrived in lumps at a low frame rate, and a blow could kill or not
## by how many frames were drawn before it (#333).
func _physics_process(delta: float) -> void:
	regenerate(delta)


## Maximum life for the given base, Stamina and per-Stamina bonus.
static func compute_max_life(base: float, stamina_points: int, per_stamina: float) -> float:
	return base + stamina_points * per_stamina


func is_alive() -> bool:
	return life > 0.0


func take_damage(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	_set_life(life - amount)
	if not is_alive():
		died.emit()


func heal(amount: float) -> void:
	if is_alive() and amount > 0.0:
		_set_life(life + amount)


## Applies life_regen_per_second for delta_seconds. Dead characters don't regenerate.
func regenerate(delta_seconds: float) -> void:
	if life < max_life:
		heal(life_regen_per_second * delta_seconds)


## Restores full life, used when respawning.
func restore_full() -> void:
	_set_life(max_life)


func _set_life(value: float) -> void:
	var clamped := clampf(value, 0.0, max_life)
	# Exactly the same, not nearly: "nearly" grows with the number, and ate a small
	# regeneration whole once the life total was big (#367).
	if clamped == life:
		return
	life = clamped
	life_changed.emit(life, max_life)


func _refresh_max_life() -> void:
	var ratio := life / max_life if max_life > 0.0 else 1.0
	max_life = compute_max_life(base_life, stamina, life_per_stamina)
	life = max_life * ratio
