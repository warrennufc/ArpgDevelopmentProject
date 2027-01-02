extends RefCounted
## The gallowglass hold under Barrowdeep: its muster hall (World & Levels tool, not shipped;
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
		"trestle":
			_trestle(holder, id, x, y)
		"sparth_rack":
			_sparth_rack(holder, id, x, y)
		_:
			return false
	return true


func pillars(holder: Node) -> void:
	var i := 0
	for p in b.z["pillars"]:
		var st: SurfaceTool = d._tool()
		d.bk.rng.seed = 3200 + i
		var r := float(p[2])
		var tall := float(p[3])
		var col: Color = d.LIMESTONE.lerp(d.LIMESTONE_DARK, 0.35)
		# One upright on a wide foot; the short ones have snapped.
		d.bk.hewn(st, Transform3D(Basis(), Vector3(0, 0.1, 0)), Vector3(r * 2.5, 0.4, r * 2.5), col)
		var y := tall
		var turn := Basis.from_euler(Vector3(d.bk.rng.randf_range(-0.05, 0.05), i * 0.7, 0.03))
		d.bk.hewn(
			st,
			Transform3D(turn, Vector3(0, tall * 0.5 + 0.1, 0)),
			Vector3(r * 1.7, tall + 0.2, r * 1.25),
			col,
			0.13
		)
		if tall > 2.5:
			var head := Transform3D(Basis(), Vector3(0, y + 0.1, 0))
			d.bk.hewn(st, head, Vector3(r * 2.5, 0.36, r * 2.1), col)
		else:
			for k in range(4):
				var a: float = d.bk.rng.randf() * TAU
				var at := Vector3(cos(a) * r * 1.7, 0.18, sin(a) * r * 1.7)
				d.bk.hewn(st, Transform3D(Basis(Vector3.UP, a), at), Vector3(0.6, 0.4, 0.5), col)
		d._put(holder, "pillar_%02d" % i, st, d._dry_rock(), d._xf(p[0], p[1], 20.0 * i), r, tall)
		i += 1


func _trestle(holder: Node, id: String, x: float, y: float) -> void:
	## The muster table thrown on its side, benches and cups about it.
	var st: SurfaceTool = d._tool()
	var tip := Basis(Vector3(1, 0, 0), 1.2)
	for k in range(3):
		d._box(
			st,
			(
				Transform3D(tip, Vector3(0, 0.45, 0))
				* Transform3D(Basis(), Vector3(0, 0, -0.34 + k * 0.34))
			),
			Vector3(3.0, 0.08, 0.32),
			d.OAK * Color.WHITE.lerp(Color(0.7, 0.68, 0.66), d.rng.randf())
		)
	for k in [-1.1, 1.1]:
		b.call(
			"_tube",
			st,
			[Vector3(k, 0.4, 0.1), Vector3(k * 1.05, 0.1, 0.95)],
			[0.06, 0.05],
			d.DARK_WOOD,
			d.OAK,
			5
		)
	var bench := Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.9, 0.22, 1.7))
	d._box(st, bench, Vector3(2.0, 0.08, 0.3), d.OAK)
	for k in [-0.8, 0.8]:
		d._box(
			st,
			bench * Transform3D(Basis(), Vector3(k, -0.12, 0)),
			Vector3(0.1, 0.2, 0.28),
			d.DARK_WOOD
		)
	for k in range(5):
		var at := Vector3(d.rng.randf_range(-1.4, 1.4), 0.05, d.rng.randf_range(0.8, 1.9))
		b.call(
			"_tube", st, [at, at + Vector3(0.12, 0.02, 0.05)], [0.05, 0.06], d.OAK, d.OAK * 1.2, 6
		)
	d._put(holder, id, st, d._wood(), d._xf(x, y, 75.0), 1.2, 0.9)


func _sparth_rack(holder: Node, id: String, x: float, y: float) -> void:
	var st: SurfaceTool = d._tool()
	for k in [-1.2, 1.2]:
		b.call(
			"_tube",
			st,
			[Vector3(k, -0.1, 0), Vector3(k, 1.5, 0)],
			[0.07, 0.06],
			d.DARK_WOOD,
			d.OAK,
			6
		)
	for h in [0.55, 1.3]:
		b.call(
			"_tube", st, [Vector3(-1.35, h, 0), Vector3(1.35, h, 0)], [0.05, 0.05], d.OAK, d.OAK, 5
		)
	var node: Node3D = d._put(holder, id, st, d._wood(), d._xf(x, y, 95.0), 0.9, 1.4)
	var arms: SurfaceTool = d._tool()
	for k in [0, 1, 3, 6]:
		var lean := Basis(Vector3(1, 0, 0), -0.16)
		d._sparth(arms, Transform3D(lean, Vector3(-1.0 + k * 0.33, 0.0, 0.3)))
	var fallen := Basis(Vector3(0, 1, 0), 0.6) * Basis(Vector3(0, 0, 1), -1.5)
	d._sparth(arms, Transform3D(fallen, Vector3(-0.4, 0.08, 1.1)))
	d._part(node, arms, d._metal(), "%s_arms" % id, "Sparths")
