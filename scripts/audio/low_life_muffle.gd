class_name LowLifeMuffle
extends Node
## Dulls every sound effect as the hero's life runs out, and opens the sound up
## again when the life comes back or the hero is gone.
##
## The filter and its curve are AudioMix's: open down to 30% life, then closing
## as the life falls. Music and the interface are not dulled.
## PLACEHOLDER (#103): the 30% and the depth are starting values, to set by ear.

var _health: Health


func _init(health: Health = null) -> void:
	_health = health


func _ready() -> void:
	if _health == null:
		return
	_health.life_changed.connect(_on_life_changed)
	_on_life_changed(_health.life, _health.max_life)


func _exit_tree() -> void:
	# The filter sits on a bus, which outlives the hero.
	AudioMix.apply_low_life_muffle(1.0)


func _on_life_changed(current: float, maximum: float) -> void:
	AudioMix.apply_low_life_muffle(current / maximum if maximum > 0.0 else 1.0)
