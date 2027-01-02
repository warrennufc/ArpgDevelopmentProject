extends "res://tools/world/levels/lair_nest.gd"
## The foot of Ballywrack's beacon stair, as the lair sees it (World & Levels tool, not
## shipped). Called by dress_lair.gd. Original work.

const BEACON_GATE := preload("res://tools/world/levels/beacon_gate.gd")


## The same gate the hero went out by, built by the same hand: only the sea has been at
## the foot of this one.
func stair_gate(holder: Node, id: String, x: float, y: float) -> void:
	begin(x, y, BEACON_GATE.face_from(x, y))
	BEACON_GATE.new(self).build()
	for k in range(26):
		var s := 1.0 if k % 5 < 3 else -1.0
		var at := on_ground(
			s * rng.randf_range(2.9, 5.6), rng.randf_range(0.5, 1.7), rng.randf_range(0.05, 0.5)
		)
		_strap(at, rng.randf_range(0.7, 1.3))
	BEACON_GATE.solids(self, finish(holder, "LM_%s" % id))
