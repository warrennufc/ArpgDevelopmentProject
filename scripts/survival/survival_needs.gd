class_name SurvivalNeeds
extends Node
## Tracks hunger and thirst for a character.
##
## Values run from 0 (starving/parched) to max_value (full). They drain each
## frame; activity_multiplier lets gameplay make sprinting or fighting drain
## faster. Balance numbers are placeholders owned by the Design department.

signal need_changed(need: StringName, value: float)
signal need_depleted(need: StringName)

const HUNGER := &"hunger"
const THIRST := &"thirst"

@export var max_value: float = 100.0
@export var hunger_drain_per_minute: float = 2.0
@export var thirst_drain_per_minute: float = 3.0
## Set to false to pause draining (menus, cutscenes, difficulty settings).
@export var draining := true

var hunger: float = 100.0
var thirst: float = 100.0
var activity_multiplier: float = 1.0


func _ready() -> void:
	hunger = max_value
	thirst = max_value


func _process(delta: float) -> void:
	if draining:
		tick(delta)


## Advances the needs by delta_seconds of game time.
func tick(delta_seconds: float) -> void:
	var minutes := delta_seconds / 60.0 * activity_multiplier
	_set_need(HUNGER, hunger - hunger_drain_per_minute * minutes)
	_set_need(THIRST, thirst - thirst_drain_per_minute * minutes)


func eat(amount: float) -> void:
	_set_need(HUNGER, hunger + amount)


func drink(amount: float) -> void:
	_set_need(THIRST, thirst + amount)


func get_need(need: StringName) -> float:
	return hunger if need == HUNGER else thirst


func _set_need(need: StringName, value: float) -> void:
	var old := get_need(need)
	var clamped := clampf(value, 0.0, max_value)
	if is_equal_approx(old, clamped):
		return
	if need == HUNGER:
		hunger = clamped
	else:
		thirst = clamped
	need_changed.emit(need, clamped)
	if clamped <= 0.0 and old > 0.0:
		need_depleted.emit(need)
