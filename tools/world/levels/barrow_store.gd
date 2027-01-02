extends RefCounted
## The Lamplighters' store in Barrowdeep and what lies about its floors
## (World & Levels tool, not shipped;
## called by dress_barrowdeep.gd). Original work.

const LANTERN := preload("res://tools/world/levels/barrow_lantern.gd")

var d: Object  ## the dresser
var b: Object


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b


func landmark(holder: Node, lm: Dictionary) -> bool:
	## Builds the landmark if it is one of this file's kinds.
	var id: String = lm["id"]
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	match String(lm["kind"]):
		"cage_store":
			_cage_heaps(holder, id)
		_:
			return false
	return true


func racks(holder: Node) -> void:
	var lanterns := LANTERN.new(b)
	lanterns.rng.seed = 3960
	var i := 0
	for q in b.z["cage_racks"]:
		var n := int(q[3])
		var half := n * 0.375
		var wood: SurfaceTool = d._tool()
		d.rng.seed = 3900 + i
		for e in [-1.0, 1.0]:
			for s in [-1.0, 1.0]:
				b.call(
					"_tube",
					wood,
					[Vector3(e * half, -0.1, s * 0.4), Vector3(e * half, 2.35, -s * 0.05)],
					[0.065, 0.055],
					d.DARK_WOOD,
					d.OAK,
					6
				)
		b.call(
			"_tube",
			wood,
			[Vector3(-half - 0.25, 2.25, 0), Vector3(half + 0.25, 2.25, 0)],
			[0.07, 0.07],
			d.OAK,
			d.DARK_WOOD,
			6
		)
		var iron: SurfaceTool = d._tool()
		var glow: SurfaceTool = d._tool()
		var lit := int(q[4])
		for k in range(n):
			var hx := -half + (k + 0.5) * 0.75
			var drop: float = d.rng.randf_range(0.15, 0.55)
			var hook := Vector3(hx, 2.2 - drop, 0)
			b.call("_tube", iron, [Vector3(hx, 2.2, 0), hook], [0.014, 0.014], d.IRON, d.IRON, 3)
			var on := k >= (n - lit) / 2 and k < (n - lit) / 2 + lit
			var size: float = d.rng.randf_range(0.85, 1.1)
			var turn := Basis(Vector3.UP, d.rng.randf())
			if on:
				d.bk.cage(iron, glow, hook, size, turn)
			else:
				var hung := Basis.from_scale(Vector3.ONE * size)
				lanterns.dead(iron, Transform3D(turn * hung, hook - Vector3(0, 0.55 * size, 0)))
		var id := "cage_rack_%d" % i
		var node: Node3D = d._put(holder, id, wood, d._wood(), d._xf(q[0], q[1], q[2]))
		d._part(node, iron, d._metal(), "%s_cages" % id, "Cages").cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		if lit > 0:
			d._part(node, glow, d._ember_mat(), "%s_flames" % id, "Flames").cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
		var box := BoxShape3D.new()
		box.size = Vector3(half * 2.0 + 0.2, 2.2, 0.8)
		d._add_box(node, box, Vector3(0, 1.1, 0))
		i += 1


func _cage_heaps(holder: Node, id: String) -> void:
	## The dead lanterns of the store, no two heaps alike (the layout's "cage_heaps"
	## says what each one is): thrown in a heap, banked against the wall, trodden flat
	## in the way, brought down with their rack, or set out in rows.
	var iron: SurfaceTool = d._tool()
	var wood: SurfaceTool = d._tool()
	var lanterns := LANTERN.new(b)
	lanterns.rng.seed = 3950
	var origin: Vector3 = d.w3(81, 303, float(b.h_at(81, 303)))
	var ground := func(p: Vector3) -> float:
		return float(b.h_at(p.x + origin.x, -(p.z + origin.z))) - origin.y
	for h in b.z["cage_heaps"]:
		var how: Dictionary = h.duplicate()
		how["turn"] = deg_to_rad(float(h["yaw"]))
		var at: Vector3 = d.w3(h["at"][0], h["at"][1], 0.0) - Vector3(origin.x, 0, origin.z)
		if h["kind"] == "ranks":
			lanterns.ranks(iron, at, how, ground)
			continue
		lanterns.heap(iron, at, how, ground)
		if h["kind"] == "rack":
			_fallen_rack(wood, at + Vector3(0, float(ground.call(at)), 0), float(how["turn"]))
	var rusty: Material = b.mat("barrow_rust", Color.WHITE, 0.9)
	var node: Node3D = d._put(holder, id, iron, rusty, Transform3D(Basis(), origin))
	d._shadeless(node.get_node("Mesh"))
	d._part(node, wood, d._wood(), "%s_rack" % id, "FallenRack")
	var i := 0
	for h in b.z["cage_heaps"]:
		var foot: Vector3 = d.w3(h["at"][0], h["at"][1], float(b.h_at(h["at"][0], h["at"][1]))) - origin
		var tall := float(h.get("tall", 0.3))
		var turn := deg_to_rad(float(h["yaw"]))
		var spread := Vector3(float(h["wide"]), 1.0, float(h["deep"]))
		var box := BoxShape3D.new()
		box.size = Vector3(spread.x * 1.6, tall + 0.4, spread.z * 1.6)
		d._add_box(node, box, foot + Vector3(0, box.size.y * 0.5, 0), turn)
		if h["kind"] == "rack":
			# The trestle that still stands, up to its beam.
			var trestle := BoxShape3D.new()
			trestle.size = Vector3(0.6, 1.6, 1.0)
			d._add_box(node, trestle, foot + Basis(Vector3.UP, turn) * Vector3(-1.35, 0.8, 0), turn)
		var rows := [[1.05, -0.1], [0.92, tall * 0.55], [0.45, tall + 0.35]]
		if h["kind"] == "ranks":
			rows = [[1.0, -0.1], [1.0, 0.4]]
		var shade: Node3D = d._lathe_shade(node, "cage_heap_%d" % i, rows, rows[-1][1] + 0.1)
		shade.transform = Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(spread), foot)
		i += 1


func _fallen_rack(st: SurfaceTool, at: Vector3, turn: float) -> void:
	## One of the lantern racks gone over: a trestle still up on one leg pair, the beam
	## down across the heap and the other legs flat under it.
	var yaw := Basis(Vector3.UP, turn)
	var sticks := [
		[Vector3(-1.55, 0.0, -0.42), Vector3(-1.2, 1.55, 0.02), 0.06],
		[Vector3(-1.5, 0.0, 0.46), Vector3(-1.17, 1.6, -0.05), 0.06],
		[Vector3(-1.45, 1.52, 0.0), Vector3(1.8, 0.12, 0.3), 0.068],
		[Vector3(0.2, 0.07, -0.9), Vector3(1.8, 0.1, -0.5), 0.06],
		[Vector3(0.5, 0.34, 0.55), Vector3(1.7, 0.06, 0.9), 0.055],
	]
	for q in sticks:
		var line := [at + yaw * (q[0] as Vector3), at + yaw * (q[1] as Vector3)]
		b.call("_tube", st, line, [q[2], q[2] * 0.85], d.DARK_WOOD, d.OAK, 6)


func litter(holder: Node) -> void:
	## PLACEHOLDER shapes until this file has its own.
	var look: RefCounted = d.BARROW_LOOK.new(d)
	look.litter(holder)
