extends "res://tools/world/levels/dunkeel_yard.gd"
## What stands in Dunkeel's court and lane (World & Levels tool, not shipped): the
## caged fire, the oath-stone, the strongbox, the well, the washing, the waypoint
## stone. Extended by dunkeel_mine.gd.
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

## Where the ember burns in the waypoint stone, from the stone's foot.
const WAYPOINT_EMBER := Vector3(0.17, 1.6, 0.17)


func landmark(holder: Node, lm: Dictionary) -> void:
	var id: String = lm["id"]
	var pos: Array = lm["pos"]
	match String(lm["kind"]):
		"guarded_fire":
			_guarded_fire(holder, id, pos)
		"oath_stone":
			_oath_stone(holder, id, pos)
		"strongbox":
			_strongbox(holder, id, pos)
		"water_wheel":
			_water_wheel(holder, id, pos)
		"launder":
			_launder(holder, id, pos)
		"headframe":
			_headframe(holder, id, pos)


func _guarded_fire(holder: Node, id: String, pos: Array) -> void:
	## One fire for the whole town, in an iron cage with a lock on it.
	begin_out(pos)
	for k in range(12):
		var a := TAU * k / 12.0
		KIT.rock(
			st,
			on_ground(cos(a) * 1.0, sin(a) * 1.0, 0.1),
			Vector3(0.32, 0.26, 0.26),
			swept(BLOCK),
			rng
		)
	KIT.prism(st, Transform3D(), Vector3(0, 0.0, 0), 0.85, 0.8, 0.3, 12, swept(TAR), swept(TAR))
	for k in range(10):
		var a := TAU * k / 10.0
		var o := Vector3(cos(a), 0, sin(a))
		KIT.beam(
			st, o * 0.72 + Vector3(0, 0.2, 0), o * 0.78 + Vector3(0, 1.25, 0), 0.05, swept(IRON)
		)
		var o2 := Vector3(cos(a + TAU / 10.0), 0, sin(a + TAU / 10.0))
		for y in [0.55, 1.22]:
			KIT.beam(
				st, o * 0.76 + Vector3(0, y, 0), o2 * 0.76 + Vector3(0, y, 0), 0.055, swept(IRON)
			)
	for k in range(9):
		var a := TAU * k / 9.0
		KIT.beam(
			st,
			Vector3(cos(a) * 0.55, 0.32, sin(a) * 0.55),
			Vector3(-cos(a) * 0.1, 0.62, -sin(a) * 0.1),
			0.13,
			swept(TAR)
		)
	for k in range(22):
		KIT.rock(
			glow(),
			Vector3(
				rng.randf_range(-0.5, 0.5), 0.33 + rng.randf() * 0.1, rng.randf_range(-0.5, 0.5)
			),
			Vector3(0.12, 0.08, 0.1),
			PANE if k % 3 else PANE_HOT,
			rng
		)
	source("oil_fire", Vector3(0, 0.4, 0))
	finish(
		holder, "LM_%s" % id, b.call("_cyl", 1.05, 1.6), Transform3D(Basis(), Vector3(0, 0.8, 0))
	)


func _oath_stone(holder: Node, id: String, pos: Array) -> void:
	## Where a gallowglass captain was made: a flat boulder with two footprints
	## worn in it, a leaning slab behind, iron offerings on the rim.
	begin_out(pos)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3.UP, 0.4), Vector3.ZERO),
		Vector3(0, -0.3, 0),
		1.25,
		1.0,
		0.85,
		7,
		BLOCK,
		swept(BLOCK) * Color(0.8, 0.8, 0.85, 1)
	)
	for s in [-1.0, 1.0]:
		KIT.prism(
			st,
			Transform3D(
				Basis(Vector3.UP, s * 0.12).scaled(Vector3(0.6, 1, 1.5)),
				Vector3(s * 0.22, 0.551, 0.1)
			),
			Vector3.ZERO,
			0.17,
			0.17,
			0.012,
			9,
			DARK,
			DARK
		)
	var m := Transform3D(
		Basis(Vector3.BACK, 0.13) * Basis(Vector3.UP, 0.35), Vector3(0.95, 0, -0.9)
	)
	KIT.prism(st, m, Vector3(0, -0.4, 0), 0.52, 0.3, 2.5, 5, BLOCK, BLOCK)
	# A sparth axe cut into the slab's face and old mail hung over its shoulder.
	KIT.beam(st, m * Vector3(-0.06, 0.6, 0.47), m * Vector3(-0.02, 1.7, 0.38), 0.05, swept(DARK))
	KIT.quad(
		st,
		m * Vector3(0.0, 1.75, 0.385),
		m * Vector3(0.24, 1.85, 0.37),
		m * Vector3(0.26, 1.35, 0.41),
		m * Vector3(0.0, 1.45, 0.4),
		swept(DARK),
		m.basis * Vector3.BACK
	)
	for k in range(7):
		var a := 0.4 + k * 0.42
		var at := Vector3(cos(a) * 1.15, 0.0, sin(a) * 1.15)
		KIT.beam(
			st, on_ground(at.x, at.z, 0.03), on_ground(at.x * 1.3, at.z * 1.1, 0.4), 0.045, RUST
		)
	finish(holder, "LM_%s" % id, b.call("_cyl", 1.1, 1.6), Transform3D(Basis(), Vector3(0, 0.6, 0)))


func _strongbox(holder: Node, id: String, pos: Array) -> void:
	begin(pos, _face_out(pos, -12.0))
	KIT.column(st, Transform3D(), -0.95, 0.95, -0.55, 0.6, -0.2, 0.22, 0.22, RUBBLE, swept(BLOCK))
	box(Vector3(0, 0.58, 0), Vector3(1.5, 0.72, 0.85), swept(OAK))
	KIT.prism(
		st,
		Transform3D(
			Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI / 8.0), Vector3(0.75, 0.92, 0)
		),
		Vector3.ZERO,
		0.42,
		0.42,
		1.5,
		8,
		OAK,
		OAK
	)
	for x in [-0.6, 0.0, 0.6]:
		box(Vector3(x, 0.62, 0), Vector3(0.12, 0.8, 0.92), RUST)
		KIT.beam(st, Vector3(x, 0.98, 0.43), Vector3(x, 1.36, 0.12), 0.1, RUST)
	box(Vector3(0, 0.82, 0.47), Vector3(0.26, 0.3, 0.08), IRON * Color(1.8, 1.7, 1.6, 1))
	for s in [-1.0, 1.0]:
		var prev := Vector3(s * 0.75, 0.8, 0)
		for k in range(1, 9):
			var t := k / 8.0
			var p := Vector3(s * (0.75 + 0.7 * t), 0.8 + 0.9 * t - 0.4 * sin(PI * t), -0.6 * t)
			KIT.beam(st, prev, p, 0.08 if k % 2 else 0.045, RUST)
			prev = p
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(1.6, 1.4, 1.0)),
		Transform3D(Basis(), Vector3(0, 0.7, 0))
	)


func _bench(_s: float) -> Shape3D:
	box(Vector3(0, 0.46, 0), Vector3(1.7, 0.09, 0.42), swept(GREY_OAK))
	for s in [-0.6, 0.6]:
		KIT.beam(st, on_ground(s, -0.12, -0.1), Vector3(s, 0.45, -0.08), 0.1, OAK)
		KIT.beam(st, on_ground(s, 0.14, -0.1), Vector3(s, 0.45, 0.1), 0.1, OAK)
	return null


func _dry_rack(_s: float) -> Shape3D:
	## The herbalist's racks, bare but for a few black stalks.
	for x in [-1.0, 1.0]:
		KIT.beam(st, on_ground(x, 0.3, -0.2), Vector3(x, 1.9, 0), 0.09, GREY_OAK)
		KIT.beam(st, on_ground(x, -0.3, -0.2), Vector3(x, 1.9, 0), 0.09, GREY_OAK)
	for y in [0.8, 1.35, 1.85]:
		KIT.beam(st, Vector3(-1.15, y, 0), Vector3(1.15, y, 0), 0.06, GREY_OAK)
	for k in range(5):
		var x := rng.randf_range(-0.9, 0.9)
		for q in range(5):
			KIT.beam(
				st,
				Vector3(x, 1.8, 0),
				Vector3(x + rng.randf_range(-0.12, 0.12), 1.3, rng.randf_range(-0.1, 0.1)),
				0.025,
				Color(0.14, 0.11, 0.07, 0.1)
			)
	return box_shape(Vector3(2.2, 1.6, 0.5))


func _trough(_s: float) -> Shape3D:
	KIT.column(st, Transform3D(), -0.9, 0.9, -0.35, 0.35, -0.2, 0.55, 0.55, BLOCK, BLOCK)
	box(Vector3(0, 0.56, 0), Vector3(1.55, 0.03, 0.46), ICE)
	return box_shape(Vector3(1.8, 1.0, 0.8))


func _wash_line(_s: float) -> Shape3D:
	## Miners' shirts frozen stiff. Strung across the camera's view so they show.
	for x in [-2.0, 2.0]:
		KIT.beam(st, on_ground(x, 0, -0.3), Vector3(x, 1.75, 0), 0.1, OAK)
	KIT.beam(st, Vector3(-2.0, 1.68, 0), Vector3(2.0, 1.68, 0), 0.025, GREY_OAK)
	var cols := [
		Color(0.42, 0.37, 0.33),
		Color(0.27, 0.085, 0.06),
		Color(0.09, 0.13, 0.22),
		Color(0.38, 0.33, 0.3)
	]
	for k in range(4):
		var col := Color(cols[k].r, cols[k].g, cols[k].b, 0.1)
		var x := -1.45 + k * 0.96
		var tall := rng.randf_range(0.8, 1.05)
		for f in range(4):
			var xa := x + (f - 2) * 0.17
			var za := 0.05 * sin(f * 1.9 + k)
			var zb := 0.05 * sin((f + 1) * 1.9 + k)
			KIT.quad(
				st,
				Vector3(xa, 1.66, 0),
				Vector3(xa + 0.17, 1.66, 0),
				Vector3(xa + 0.17, 1.66 - tall, zb),
				Vector3(xa, 1.66 - tall, za),
				vary(col, 0.12),
				Vector3.BACK
			)
		for s in [-1.0, 1.0]:
			KIT.quad(
				st,
				Vector3(x + s * 0.34, 1.66, 0),
				Vector3(x + s * 0.34, 1.42, 0),
				Vector3(x + s * 0.54, 0.98, 0.04),
				Vector3(x + s * 0.6, 1.12, 0.02),
				col,
				Vector3.BACK
			)
	return null


func _tub(_s: float) -> Shape3D:
	KIT.prism(st, Transform3D(), on_ground(0, 0), 0.42, 0.52, 0.5, 12, GREY_OAK, swept(ICE))
	return b.call("_cyl", 0.5, 1.0)


func _well(_s: float) -> Shape3D:
	KIT.prism(st, Transform3D(), on_ground(0, 0, -0.3), 1.0, 0.95, 1.05, 14, RUBBLE, BLOCK)
	KIT.prism(st, Transform3D(), Vector3(0, 0.76, 0), 0.62, 0.62, 0.02, 14, DARK, DARK)
	for x in [-0.95, 0.95]:
		KIT.beam(st, on_ground(x, 0, 0), Vector3(x, 1.9, 0), 0.14, OAK)
	KIT.beam(st, Vector3(-1.1, 1.72, 0), Vector3(1.1, 1.72, 0), 0.2, GREY_OAK)
	KIT.beam(st, Vector3(0.1, 1.7, 0.08), Vector3(0.1, 1.2, 0.08), 0.03, GREY_OAK)
	KIT.prism(st, Transform3D(), Vector3(0.1, 0.92, 0.08), 0.15, 0.19, 0.28, 9, OAK, DARK)
	icicles(Vector3(-0.9, 1.64, 0), Vector3(0.9, 1.64, 0), 6.0, 0.3)
	return b.call("_cyl", 1.0, 1.6)


func _grave_slabs(_s: float) -> Shape3D:
	## Gallowglass grave slabs propped at the oath-stone: the old garrison.
	for k in range(4):
		var m := Transform3D(
			(
				Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
				* Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.05))
			),
			on_ground(-1.2 + k * 0.85, 0.2 * sin(k * 2.0), -0.3)
		)
		var tall := rng.randf_range(1.1, 1.5)
		KIT.box(st, m, Vector3(0, tall * 0.5, 0), Vector3(0.55, tall, 0.14), vary(BLOCK, 0.15))
		KIT.box(st, m, Vector3(0, tall * 0.62, 0.075), Vector3(0.07, tall * 0.5, 0.02), swept(DARK))
		KIT.box(st, m, Vector3(0, tall * 0.76, 0.075), Vector3(0.28, 0.07, 0.02), swept(DARK))
	return box_shape(Vector3(3.2, 1.2, 0.7))


func waypoint_stone() -> Mesh:
	## A lamp-stone: a split granite pillar with a niche cut through it, the ember
	## behind two iron bars, for this town locks up every flame it has. PLACEHOLDER
	## (issue #177) until World & Levels has one shared waypoint scene.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 177
	var pale := BLOCK * Color(0.86, 0.85, 0.83, 1.0)
	# It faces the fixed camera, as every pillar on this road does.
	var m := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	KIT.column(st, m, -0.43, 0.43, -0.25, 0.25, -0.4, 1.3, 1.3, pale, swept(pale))
	KIT.column(st, m, -0.42, -0.2, -0.245, 0.24, 1.3, 1.92, 1.9, pale, swept(pale))
	KIT.column(st, m, 0.2, 0.41, -0.24, 0.245, 1.3, 1.9, 1.92, pale, swept(pale))
	KIT.column(st, m, -0.21, 0.21, -0.24, -0.1, 1.3, 1.91, 1.91, swept(TAR), swept(TAR))
	KIT.column(st, m, -0.42, 0.41, -0.24, 0.24, 1.9, 2.62, 2.36, pale, pale)
	for x: float in [-0.08, 0.08]:
		KIT.beam(st, m * Vector3(x, 1.28, 0.21), m * Vector3(x, 1.93, 0.21), 0.035, swept(IRON))
	# Ogham down the pillar's edge: strokes across it, in groups.
	var y := 1.12
	for group: int in [2, 4, 1, 3]:
		for k in range(group):
			KIT.beam(st, m * Vector3(0.24, y, 0.252), m * Vector3(0.435, y, 0.252), 0.028, DARK)
			y -= 0.075
		y -= 0.11
	# A kerb of split flags, level with the court, one long gone.
	var flags := 11
	for k in range(flags):
		if k == 7:
			continue
		var a0 := TAU * (k + rng.randf_range(0.03, 0.1)) / flags
		var a1 := TAU * (k + rng.randf_range(0.9, 0.97)) / flags
		var near := rng.randf_range(0.95, 1.05)
		var far := rng.randf_range(1.5, 1.75)
		var top := rng.randf_range(0.08, 0.14)
		var tone := vary(swept(pale), 0.14)
		var ring := []
		for q in [[a0, near], [a0, far], [(a0 + a1) * 0.5, far + 0.09], [a1, far], [a1, near]]:
			ring.append(Vector3(cos(q[0]) * q[1], top, sin(q[0]) * q[1]))
		var mid: Vector3 = (ring[0] + ring[2] + ring[4]) / 3.0
		for i in range(5):
			var p: Vector3 = ring[i]
			var e: Vector3 = ring[(i + 1) % 5]
			var down := Vector3(0, -0.3, 0)
			KIT.tri(st, mid, p, e, tone, Vector3.UP)
			KIT.quad(st, p, e, e + down, p + down, tone, (p + e) * 0.5 - mid)
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	b.save_res(mesh, "mesh_waypoint_stone")
	return mesh
