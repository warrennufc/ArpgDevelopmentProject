extends "res://tools/world/levels/ballywrack_goods.gd"
## Ballywrack's gate to the beacon stair and the way down to it (World & Levels tool, not
## shipped). Called by dress_ballywrack.gd. Original work.

const GATE := preload("res://tools/world/levels/beacon_gate.gd")


func stair_gate(holder: Node, id: String, x: float, y: float) -> void:
	begin(x, y, GATE.face_from(x, y))
	GATE.new(self).build()
	var node := finish(holder, "LM_%s" % id)
	# [out from the middle, toward the stair, radius, height]
	for q: Array in [
		[2.8, 0.1, 0.55, 4.0],
		[3.7, 0.6, 0.55, 3.0],
		[4.7, 0.9, 0.6, 2.4],
		[-2.8, 0.1, 0.55, 4.0],
		[-3.7, -0.1, 0.5, 1.2],
		[-4.7, -0.5, 0.5, 1.2],
		[-5.7, -1.1, 0.5, 1.2]
	]:
		var at := Transform3D(Basis(), on_ground(q[0], q[1], q[3] * 0.5))
		_solid(node, b.call("_cyl", q[2], q[3]), at)


## Nobody came back up to be buried: stones over an empty grave, the oar stood in them
## that would have been laid with him. `which` picks one of three.
func _p_empty_grave(which: float) -> void:
	var kind := int(which)
	var long: float = [1.25, 0.95, 0.8][kind - 1]
	for layer in range(4):
		var shrink := 1.0 - layer * 0.23
		var n := [15, 11, 7, 3][layer] as int
		for k in range(n):
			var a := TAU * (k + 0.5 * layer) / n + rng.randf_range(-0.1, 0.1)
			var at := on_ground(cos(a) * long * shrink, sin(a) * 0.62 * shrink, layer * 0.19)
			var big := Vector3(0.3, 0.17, 0.24) * rng.randf_range(0.8, 1.25)
			SHORE.stone(st, at, big, FIELD * rng.randf_range(0.85, 1.25), rng, 3, 0.6)
	for k in range(5):
		var a := rng.randf() * TAU
		var at := on_ground(cos(a) * long * 0.4, sin(a) * 0.25, 0.3)
		SHORE.stone(st, at, Vector3(0.34, 0.24, 0.28), FIELD, rng, 3, 0.6)
	match kind:
		1:
			_grave_oar(
				Vector3(-0.75, 0, 0), Vector3(-0.5, 2.9, -0.1), Color(0.19, 0.085, 0.06, 0.0)
			)
			_grave_cloak(on_ground(0.25, 0.18, 0.62))
		2:
			_grave_oar(
				Vector3(-0.3, 0, -0.1), Vector3(0.45, 2.1, 0.0), Color(0.12, 0.145, 0.18, 0.0)
			)
			_grave_oar(Vector3(0.35, 0, -0.15), Vector3(0.75, 1.3, -0.1), Color.BLACK, false)
		3:
			_grave_oar(Vector3(0.1, 0, -0.1), Vector3(-0.75, 1.9, 0.1), DRIFTWOOD * 0.8)
	# What people leave: a cup of something, and white shells in a row along the foot.
	for k in range(7):
		var at := on_ground(
			-0.7 + k * 0.22 + rng.randf_range(-0.05, 0.05), 1.0 + 0.1 * sin(k), 0.04
		)
		SHORE.stone(st, at, Vector3(0.1, 0.05, 0.09), Color(0.5, 0.48, 0.42, 0.0), rng, 2)
	var cup := on_ground(long * 0.55, 0.84, 0.0)
	KIT.prism(st, Transform3D(), cup + Vector3(0, 0.11, 0), 0.09, 0.13, 0.22, 8, CLAY, DARK)


## Blade up, painted as her crew painted them, a rag tied under it; or a broken stump.
func _grave_oar(foot: Vector3, way: Vector3, paint: Color, whole := true) -> void:
	var from := on_ground(foot.x, foot.z, 0.1)
	var top := from + way
	var tone := DRIFTWOOD * 0.85
	round_wood([from, top], [0.06, 0.052], tone, 7)
	if not whole:
		_snapped(top, way, 0.06, 0.35)
		return
	var up := way.normalized()
	# Broadside to the camera.
	var flat := (xf.basis.inverse() * Vector3(0.75, 0.0, -0.66)).normalized()
	var neck := top + up * 0.3
	var tip := neck + up * 0.95
	sweep([top - up * 0.1, neck], flat, Vector2(0.1, 0.08), Vector2(0.27, 0.06), tone)
	sweep([neck, neck.lerp(tip, 0.55)], flat, Vector2(0.27, 0.06), Vector2(0.31, 0.05), tone)
	sweep([neck.lerp(tip, 0.55), tip], flat, Vector2(0.31, 0.05), Vector2(0.26, 0.04), paint)
	var gate := GATE.new(self)
	gate._lashing([top - up * 0.12, top - up * 0.06, top], 0.085, ROPE * 1.1)
	gate._rag(top - up * 0.05, rng.randf_range(0.8, 1.1), 0.17, GATE.RAGS[rng.randi() % 5])


## His cloak, folded over the stones and a stone set on it.
func _grave_cloak(at: Vector3) -> void:
	SHORE.stone(st, at, Vector3(0.55, 0.13, 0.42), Color(0.13, 0.155, 0.2, 0.0) * 1.3, rng, 5)
	SHORE.stone(st, at + Vector3(0.05, 0.14, 0), Vector3(0.17, 0.1, 0.14), FIELD * 1.3, rng, 3, 0.6)
