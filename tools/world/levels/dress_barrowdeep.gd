extends "res://tools/world/levels/dress_barrow.gd"
## Barrowdeep's own dresser for build_zone.gd (World & Levels tool, not shipped): the
## rock, roof, light and floors of dress_barrow.gd, and on them the things people made,
## each group in a file of its own: the tomb (barrow_tomb.gd), the gallowglass hold
## (barrow_hold.gd), the gates (barrow_gates.gd) and the Lamplighters' store
## (barrow_store.gd). The Ember Mines go on using dress_barrow.gd as it is.

const TOMB := preload("res://tools/world/levels/barrow_tomb.gd")
const HOLD := preload("res://tools/world/levels/barrow_hold.gd")
const GATES := preload("res://tools/world/levels/barrow_gates.gd")
const STORE := preload("res://tools/world/levels/barrow_store.gd")

## Made once the builder is known.
var _makers: Array[RefCounted] = []


func _crew() -> Array[RefCounted]:
	if _makers.is_empty():
		_makers = [TOMB.new(self), HOLD.new(self), GATES.new(self), STORE.new(self)]
	return _makers


func _build_landmark(holder: Node, lm: Dictionary) -> void:
	rng.seed = hash(lm["id"])
	bk.rng.seed = hash(lm["id"])
	for maker in _crew():
		if maker.landmark(holder, lm):
			return
	super._build_landmark(holder, lm)


func _build_works(holder: Node) -> void:
	_crew()[0].orthostats(holder)
	_crew()[1].pillars(holder)
	_crew()[3].racks(holder)


func _build_litter(holder: Node, _look: RefCounted) -> void:
	_crew()[3].litter(holder)
