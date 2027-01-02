extends RefCounted
## The gates of Barrowdeep: the barrow mouth, its threshold stone and the lower gate
## (World & Levels tool, not shipped;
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
		"barrow_mouth":
			_barrow_mouth(holder, id, x, y)
		"threshold":
			_threshold(holder, id, x, y)
		"lower_gate":
			_lower_gate(holder, id, x, y)
		_:
			return false
	return true


func _barrow_mouth(holder: Node, id: String, x: float, y: float) -> void:
	## The tomb's mouth made into a gate (packs 01, 02): portal stones and lintel,
	## oak posts and a beam against them, black cloth torn into tails, the door
	## thrown down on the forecourt. Local +x runs into the hill.
	var st: SurfaceTool = d._tool()
	for side in [-1.0, 1.0]:
		var tip := Basis(Vector3(1, 0, 0), side * 0.06)
		d.bk.hewn(
			st,
			Transform3D(tip, Vector3(0.35, 1.25, side * 2.05)),
			Vector3(0.85, 3.1, 0.75),
			d.LIMESTONE,
			0.13
		)
		d.bk.hewn(
			st,
			Transform3D(tip, Vector3(-0.1, 0.75, side * 3.0)),
			Vector3(0.6, 1.9, 1.15),
			d.LIMESTONE_DARK.lerp(d.LIMESTONE, 0.6),
			0.13
		)
	var lintel := Transform3D(Basis(Vector3(1, 0, 0), 0.03), Vector3(0.45, 3.0, 0))
	d.bk.hewn(
		st, lintel, Vector3(1.0, 0.6, 5.2), d.LIMESTONE, 0.1, d.SNOW_SHADE.lerp(d.LIMESTONE, 0.4)
	)
	# Two capstones still bridge the passage further in.
	for q in [[4.6, 2.75], [7.2, 2.6]]:
		d.bk.hewn(
			st,
			Transform3D(Basis(Vector3.UP, 0.08), Vector3(q[0], q[1], 0)),
			Vector3(0.9, 0.42, 4.2),
			d.LIMESTONE_DARK.lerp(d.LIMESTONE, 0.4),
			0.12
		)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), d._xf(x, y, 315.0))
	var wood: SurfaceTool = d._tool()
	for side in [-1.0, 1.0]:
		var foot := Vector3(-0.35, -0.3, side * 1.62)
		b.call(
			"_tube",
			wood,
			[foot, foot + Vector3(0.05, 3.1, 0)],
			[0.15, 0.13],
			d.OAK * Color(0.7, 0.7, 0.7),
			d.OAK * 1.25,
			8
		)
	b.call(
		"_tube",
		wood,
		[Vector3(-0.4, 2.72, -2.5), Vector3(-0.4, 2.8, 2.4)],
		[0.14, 0.13],
		d.OAK * 1.2,
		d.OAK,
		8
	)
	# The door leaf, down in the forecourt with its straps still on.
	var leaf := Transform3D(Basis(Vector3.UP, 0.5), Vector3(-4.2, 0.1, -3.3))
	for k in range(5):
		d._box(
			wood,
			leaf * Transform3D(Basis(), Vector3(0, 0, -0.68 + k * 0.34)),
			Vector3(2.3, 0.09, 0.31),
			d.OAK * Color.WHITE.lerp(Color(0.7, 0.7, 0.7), d.rng.randf())
		)
	for k in [-0.75, 0.75]:
		var strap := leaf * Transform3D(Basis(), Vector3(k, 0.07, 0))
		d._box(wood, strap, Vector3(0.12, 0.04, 1.7), d.IRON)
	d._part(node, wood, d._wood(), "%s_timber" % id, "Timber")
	var cloth: SurfaceTool = d._tool()
	for k in range(9):
		var z0 := -1.55 + k * 0.2
		var long: float = [2.1, 1.7, 2.3, 1.2, 1.6, 0.8, 1.0, 0.45, 0.6][k]
		d._rag(cloth, Vector3(-0.5, 2.72, z0), 0.24, long, d.COURT_BLACK)
	d._part(node, cloth, d._cloth(), "%s_cloth" % id, "Cloth")


func _threshold(holder: Node, id: String, x: float, y: float) -> void:
	## The carved entrance stone: a long low slab with pecked cups and rings on
	## the face toward the camera (Newgrange K1, pack 02).
	var st: SurfaceTool = d._tool()
	d.bk.hewn(
		st, Transform3D(Basis(), Vector3(0, 0.38, 0)), Vector3(2.9, 0.95, 0.8), d.LIMESTONE, 0.06
	)
	var cut: Color = d.LIMESTONE * 1.45
	for q in [[-0.85, 0.42, 0.3], [0.0, 0.46, 0.34], [0.85, 0.4, 0.27]]:
		for r in range(3):
			var rad: float = float(q[2]) * (r + 1) / 3.0
			var ring := []
			for k in range(15):
				var a := TAU * k / 14.0
				ring.append(Vector3(q[0] + cos(a) * rad, q[1] + sin(a) * rad, 0.43))
			var girth := []
			girth.resize(15)
			girth.fill(0.02)
			b.call("_tube", st, ring, girth, cut, cut, 4)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), d._xf(x, y, 65.0))
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 1.0, 0.8)
	d._add_box(node, box, Vector3(0, 0.45, 0))


func _lower_gate(holder: Node, id: String, x: float, y: float) -> void:
	## A drystone wall across the cave mouth with one way through: jambs, a long
	## lintel and a portcullis jammed half up. Local +x is the way out.
	var st: SurfaceTool = d._tool()
	var xf: Transform3D = d._xf(x, y, 338.0)
	for side in [-1.0, 1.0]:
		for c in range(7):
			d.bk.hewn(
				st,
				Transform3D(
					Basis(Vector3.UP, d.rng.randf_range(-0.05, 0.05)),
					Vector3(0, 0.22 + c * 0.48, side * 2.15)
				),
				Vector3(1.25, 0.52, 0.95),
				d.LIMESTONE.lerp(d.LIMESTONE_DARK, d.rng.randf() * 0.5),
				0.07
			)
		var z0 := 2.7
		while z0 < 9.0:
			var w: float = d.rng.randf_range(0.6, 1.1)
			var p := xf * Vector3(0, 0, side * (z0 + w * 0.5))
			var g: float = float(b.h_at(p.x, -p.z)) - xf.origin.y
			var courses := int(clampf((3.3 - g) / 0.36, 0.0, 9.0) * (1.0 - 0.06 * (z0 - 2.7)))
			for c in range(courses):
				d.bk.hewn(
					st,
					Transform3D(
						Basis(),
						Vector3(
							d.rng.randf_range(-0.06, 0.06),
							g + 0.15 + c * 0.36,
							side * (z0 + w * 0.5)
						)
					),
					Vector3(0.9, 0.38, w),
					d.LIMESTONE.lerp(d.LIMESTONE_DARK, d.rng.randf() * 0.7),
					0.09
				)
			z0 += w
	d.bk.hewn(
		st, Transform3D(Basis(), Vector3(0, 3.6, 0)), Vector3(1.2, 0.55, 5.4), d.LIMESTONE, 0.07
	)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), xf)
	var iron: SurfaceTool = d._tool()
	var jam := Transform3D(Basis(Vector3(1, 0, 0), 0.05), Vector3(0.1, 0, 0))
	for k in range(7):
		var z1 := -1.5 + k * 0.5
		b.call(
			"_tube",
			iron,
			[jam * Vector3(0, 3.5, z1), jam * Vector3(0, 2.35, z1), jam * Vector3(0, 2.1, z1)],
			[0.04, 0.04, 0.005],
			d.IRON,
			d.IRON,
			5
		)
	for h in [2.5, 2.95, 3.35]:
		var bar := [jam * Vector3(0, h, -1.65), jam * Vector3(0, h, 1.65)]
		b.call("_tube", iron, bar, [0.035, 0.035], d.IRON, d.IRON, 5)
	d._part(node, iron, d._metal(), "%s_portcullis" % id, "Portcullis")
