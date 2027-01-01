extends RefCounted
## What people left along the drove road: the kerns' fires, the summit's frozen stone,
## the dead pony, the slide-car and the turf clamp (World & Levels tool, not shipped), used by
## dress_slieve.gd. Original work.

var b: Object  ## the zone builder (build_zone.gd)
var d: RefCounted  ## the dresser (dress_slieve.gd): its colours, materials and `sk`


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	d = dresser


func build(_holder: Node, _lm: Dictionary) -> bool:
	## True when this landmark is one of ours and now stands.
	return false
