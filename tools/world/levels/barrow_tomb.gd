extends RefCounted
## The tomb of Barrowdeep and its dead (World & Levels tool, not shipped;
## called by dress_barrowdeep.gd). Original work.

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
		"basin_stone":
			_basin_stone(holder, id, x, y)
		"bones":
			_bone_heap(holder, id, x, y)
		"bier":
			_bier(holder, id, x, y)
		_:
			return false
	return true


func orthostats(holder: Node) -> void:
	## Tomb and souterrain: upright slabs shoulder to shoulder down both sides,
	## with a course of corbels on the far side (Loughcrew, Drumena).
	var st: SurfaceTool = d._tool()
	d.bk.rng.seed = 3100
	var n := 0
	for chain in d.bk.wall_chains(0.05):
		var gap := 0.0
		for i in range(chain.size()):
			gap -= 0.5
			var p: Vector2 = chain[i]
			if p.y > 152.0 or gap > 0.0:
				continue
			var out: Vector2 = d.bk.outward(p)
			var top: float = d.bk.wall_top(p, out)
			var w: float = d.bk.rng.randf_range(0.8, 1.35)
			gap = w - 0.1
			var tall := clampf(top + 0.3, 0.55, d.bk.rng.randf_range(1.8, 2.4))
			if out.dot(d.TOWARD_CAMERA) > 0.15:
				# Between the camera and the way down: a kerb, never a wall.
				tall = minf(tall, d.KERB)
				top = 0.0
			var q := p + out * 0.22
			var yaw := rad_to_deg(atan2(out.x, out.y))
			var f := p - out * 0.5
			var base: float = b.h_at(f.x, f.y)
			var xf := Transform3D(
				Basis(Vector3.UP, deg_to_rad(90.0 - yaw + d.bk.rng.randf_range(-5, 5))),
				d.w3(q.x, q.y, base + tall * 0.5 - 0.2)
			)
			var col: Color = d.LIMESTONE_DARK.lerp(d.LIMESTONE, d.bk.rng.randf())
			d.bk.hewn(st, xf, Vector3(0.45, tall + 0.3, w), col, 0.16)
			n += 1
			if top > tall + 0.4:
				for c in range(int((top - tall) / 0.42)):
					var at := q + out * (0.1 + c * 0.12)
					var cx := Transform3D(xf.basis, d.w3(at.x, at.y, base + tall + 0.12 + c * 0.42))
					var size := Vector3(0.7, 0.42, w * d.bk.rng.randf_range(0.8, 1.1))
					d.bk.hewn(st, cx, size, col.lerp(d.LIMESTONE_DARK, 0.5), 0.12)
	d._part(holder, st, d._dry_rock(), "orthostats", "Orthostats")
	print("orthostats: %d" % n)


func _basin_stone(holder: Node, id: String, x: float, y: float) -> void:
	var st: SurfaceTool = d._tool()
	d.bk.hewn(
		st, Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(1.7, 0.5, 1.3), d.LIMESTONE, 0.08
	)
	b.call(
		"_blob", st, Vector3(0, 0.42, 0), Vector3(0.6, 0.05, 0.45), d.LIMESTONE_DARK * 0.4, 0.1, 1
	)
	d.bk.bones(st, 9, 0.55)
	d._put(holder, id, st, d._dry_rock(), d._xf(x, y, 40.0), 0.8, 0.6)


func _bone_heap(holder: Node, id: String, x: float, y: float) -> void:
	var st: SurfaceTool = d._tool()
	d.bk.bones(st, 90, 1.5)
	d._put(holder, id, st, b.mat("barrow_bone", Color.WHITE, 0.85), d._xf(x, y, 0.0))


func _bier(holder: Node, id: String, x: float, y: float) -> void:
	## A stone bier. The first holds a gallowglass laid out in his mail; the second
	## is empty, its shroud dragged off.
	var st: SurfaceTool = d._tool()
	d.bk.hewn(
		st, Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(2.5, 0.75, 1.1), d.LIMESTONE, 0.07
	)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), d._xf(x, y, 80.0), 1.0, 0.8)
	var cloth: SurfaceTool = d._tool()
	if id.ends_with("1"):
		var body: SurfaceTool = d._tool()
		for q in [
			[-0.1, 0.27, 0.13, 0.3],
			[0.32, 0.24, 0.12, 0.28],
			[-0.5, 0.26, 0.1, 0.2],
			[0.75, 0.32, 0.09, 0.2]
		]:
			b.call(
				"_blob",
				body,
				Vector3(q[0], 0.76, 0),
				Vector3(q[1], q[2], q[3]),
				Color(0.2, 0.2, 0.21),
				0.12,
				1
			)
		b.call(
			"_tube",
			body,
			[Vector3(-0.72, 0.78, 0), Vector3(-0.9, 0.8, 0), Vector3(-1.06, 0.8, 0)],
			[0.15, 0.13, 0.02],
			d.STEEL,
			d.STEEL,
			8
		)
		d._sparth(body, Transform3D(Basis(Vector3(0, 0, 1), 1.57), Vector3(0.95, 0.93, 0.02)))
		d._part(node, body, d._metal(), "%s_dead" % id, "Dead")
		for k in range(4):
			d._rag(cloth, Vector3(1.0 - k * 0.24, 0.72, 0.56), 0.2, 0.55, d.LINEN * 0.7)
	else:
		for k in range(8):
			var z0 := -0.4 + k * 0.12
			d._rag(cloth, Vector3(1.25, 0.7, z0), 0.16, 0.68, d.LINEN)
		b.call(
			"_blob", cloth, Vector3(1.6, 0.05, 0.1), Vector3(0.6, 0.07, 0.5), d.LINEN * 0.85, 0.6, 1
		)
	d._part(node, cloth, d._cloth(), "%s_shroud" % id, "Shroud")
