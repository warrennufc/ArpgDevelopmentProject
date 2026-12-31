class_name LowLifeMuffle
extends Node
## Dulls the world as the hero's life runs out, and opens the sound up
## again when the life comes back or the hero is gone.
##
## The filter and its curve are AudioMix's: open down to 30% life, then closing
## as the life falls. Music, the interface and the hero's own
## cries and breath are not dulled.
## PLACEHOLDER (#103): the 30% and the depth are starting values, to set by ear.

## Seconds a blow is still heard as it is before the sound closes. Life falls on the
## tick the blow lands, so without this the filter ate the start of that very blow,
## and most of all of the one that kills (PROPOSED).
const HOLD := 0.15
## How fast the sound then closes. From wide open to its dullest takes 0.3 s (PROPOSED).
const OCTAVES_PER_SECOND := 15.0

var _health: Health
## The cutoff now set, and the one the life asks for.
var _heard := AudioMix.OPEN_CUTOFF_HZ
var _wanted := AudioMix.OPEN_CUTOFF_HZ
var _held := 0.0


func _init(health: Health = null) -> void:
	_health = health


func _ready() -> void:
	if _health == null:
		return
	_health.life_changed.connect(_on_life_changed)
	_on_life_changed(_health.life, _health.max_life)


## A hero who keeps being hit does not start the wait again: it ends once per closing.
func _physics_process(delta: float) -> void:
	if _heard <= _wanted:
		_held = 0.0
		return
	_held += delta
	if _held > HOLD:
		_hear(maxf(_wanted, _heard * pow(2.0, -OCTAVES_PER_SECOND * delta)))


func _exit_tree() -> void:
	# The filter sits on a bus, which outlives the hero.
	AudioMix.set_muffle_hz(AudioMix.OPEN_CUTOFF_HZ)


## Opens at once, closes in its own time.
func _on_life_changed(current: float, maximum: float) -> void:
	_wanted = AudioMix.muffle_cutoff_hz(current / maximum if maximum > 0.0 else 1.0)
	if _wanted > _heard:
		_hear(_wanted)


func _hear(cutoff: float) -> void:
	_heard = cutoff
	AudioMix.set_muffle_hz(cutoff)
