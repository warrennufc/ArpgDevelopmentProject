extends "res://tools/world/levels/dunkeel_timber.gd"
## Dunkeel's clutter (World & Levels tool, not shipped): the caged fire, ore,
## lamps and everything a mining town leaves lying. References: the concept pack
## docs/art/inspiration/2026-12-26-act2-dunkeel and the mining notes in
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.


func prop(holder: Node, p: Dictionary, i: int) -> void:
	begin(p["pos"], p["face"])
	var s: float = p["size"]
	var shape: Shape3D = call("_" + String(p["kind"]), s)
	var id := "%02d_%s" % [i, p["kind"]]
	finish(holder, id, shape, Transform3D(Basis(), Vector3(0, 0.6, 0)))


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


# --- the court ----------------------------------------------------------------


func _guarded_fire(holder: Node, id: String, pos: Array) -> void:
	## One fire for the whole town, in an iron cage with a lock on it.
	begin_out(pos)
	for k in range(12):
		var a := TAU * k / 12.0
		KIT.rock(
			st, on_ground(cos(a) * 1.0, sin(a) * 1.0, 0.1), Vector3(0.32, 0.26, 0.26), BLOCK, rng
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


func _face_out(pos: Array, deg: float) -> Array:
	var to: Vector2 = (d.OUT as Vector2).rotated(-deg_to_rad(deg))
	return [pos[0] + to.x * 8.0, pos[1] + to.y * 8.0]


# --- props (each returns its collider, or null) -------------------------------


func _lamp_post(_s: float) -> Shape3D:
	KIT.beam(st, on_ground(0, 0, -0.4), Vector3(0.05, 2.75, 0), 0.16, OAK)
	KIT.beam(st, Vector3(0.05, 2.6, 0), Vector3(-0.55, 2.7, 0.35), 0.09, OAK)
	KIT.beam(st, Vector3(0.05, 2.1, 0), Vector3(-0.3, 2.6, 0.2), 0.07, OAK)
	lantern(Vector3(-0.52, 2.66, 0.34), "post")
	for k in range(4):
		KIT.rock(
			st,
			on_ground(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)),
			Vector3(0.22, 0.17, 0.2),
			BLOCK,
			rng
		)
	return b.call("_cyl", 0.18, 2.4)


func _cresset_post(_s: float) -> Shape3D:
	KIT.beam(st, on_ground(0, 0, -0.4), Vector3(0, 1.6, 0), 0.14, OAK)
	_basket(Vector3(0, 1.6, 0), true)
	source("small_cresset", Vector3(0, 2.0, 0))
	return b.call("_cyl", 0.25, 2.0)


func _cold_cresset(_s: float) -> Shape3D:
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(st, on_ground(cos(a) * 0.5, sin(a) * 0.5, -0.1), Vector3(0, 1.35, 0), 0.08, RUST)
	_basket(Vector3(0, 1.3, 0), false)
	return b.call("_cyl", 0.4, 2.0)


func _basket(at: Vector3, burning: bool) -> void:
	for k in range(8):
		var a := TAU * k / 8.0
		var o := Vector3(cos(a), 0, sin(a))
		var o2 := Vector3(cos(a + TAU / 8.0), 0, sin(a + TAU / 8.0))
		KIT.beam(st, at + o * 0.12, at + o * 0.34 + Vector3(0, 0.55, 0), 0.04, RUST)
		KIT.beam(
			st,
			at + o * 0.26 + Vector3(0, 0.36, 0),
			at + o2 * 0.26 + Vector3(0, 0.36, 0),
			0.04,
			RUST
		)
	for k in range(10):
		KIT.rock(
			glow() if burning else st,
			(
				at
				+ Vector3(
					rng.randf_range(-0.16, 0.16),
					0.2 + rng.randf() * 0.16,
					rng.randf_range(-0.16, 0.16)
				)
			),
			Vector3(0.1, 0.08, 0.09),
			PANE if burning else TAR,
			rng
		)


func _barrels(_s: float) -> Shape3D:
	for q in [[0.0, 0.0, 0.95], [0.75, 0.15, 0.95], [0.3, 0.68, 0.85]]:
		_barrel(on_ground(q[0], q[1]), 0.33, q[2])
	_barrel(Vector3(0.36, ground(0.36, 0.1) + 0.95, 0.08), 0.3, 0.8)
	return box_shape(Vector3(1.5, 1.6, 1.4))


func _barrel(at: Vector3, r: float, h: float) -> void:
	var t := Transform3D()
	KIT.prism(st, t, at, r * 0.84, r, h * 0.5, 12, vary(OAK), OAK)
	KIT.prism(st, t, at + Vector3(0, h * 0.5, 0), r, r * 0.84, h * 0.5, 12, vary(OAK), GREY_OAK)
	for y in [0.14, 0.38, 0.62, 0.86]:
		var rr: float = r * (1.02 - 0.17 * absf(y - 0.5) * 2.0)
		KIT.prism(
			st, t, at + Vector3(0, h * y - 0.03, 0), rr + 0.012, rr + 0.012, 0.055, 12, RUST, RUST
		)


func _oil_jars(_s: float) -> Shape3D:
	## Stoneware lamp-oil jars in straw, stoppered and sealed: what the town hoards.
	for q in [
		[0, 0, 0.62], [0.55, 0.12, 0.5], [-0.5, 0.2, 0.55], [0.2, 0.6, 0.46], [-0.25, 0.7, 0.4]
	]:
		var at := on_ground(q[0], q[1])
		var h: float = q[2]
		var clay := vary(Color(0.33, 0.21, 0.145, 0.1), 0.2)
		KIT.prism(st, Transform3D(), at, h * 0.32, h * 0.5, h * 0.55, 12, clay, clay)
		KIT.prism(
			st,
			Transform3D(),
			at + Vector3(0, h * 0.55, 0),
			h * 0.5,
			h * 0.2,
			h * 0.38,
			12,
			clay,
			clay
		)
		KIT.prism(
			st,
			Transform3D(),
			at + Vector3(0, h * 0.93, 0),
			h * 0.22,
			h * 0.24,
			h * 0.12,
			10,
			TAR,
			GREY_OAK
		)
	for k in range(26):
		var a := rng.randf() * TAU
		var p := on_ground(cos(a) * rng.randf() * 0.9, sin(a) * rng.randf() * 0.7 + 0.3, 0.04)
		KIT.beam(
			st,
			p,
			p + Vector3(rng.randf_range(-0.25, 0.25), 0.05, rng.randf_range(-0.25, 0.25)),
			0.03,
			Color(0.4, 0.31, 0.16, 0.1)
		)
	return box_shape(Vector3(1.5, 1.2, 1.2))


func _timber_stack(s: float) -> Shape3D:
	for row in range(3):
		for k in range(4 - row):
			var x := (k - (3 - row) * 0.5) * 0.36
			var y := ground(0, 0) + 0.18 + row * 0.31
			var l := 1.7 * s * rng.randf_range(0.9, 1.1)
			var m := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y, -l))
			KIT.prism(
				st,
				m,
				Vector3.ZERO,
				0.17,
				0.17,
				l * 2.0,
				8,
				vary(OAK),
				vary(Color(0.42, 0.33, 0.22, 0.1))
			)
	return box_shape(Vector3(1.5, 1.2, 3.4 * s))


func _woodpile(_s: float) -> Shape3D:
	for row in range(5):
		for k in range(9 - row % 2):
			var x := -1.1 + k * 0.27 + (row % 2) * 0.13
			var m := Transform3D(
				Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, ground(x, 0) + 0.13 + row * 0.22, -0.4)
			)
			KIT.prism(
				st,
				m,
				Vector3.ZERO,
				0.12,
				0.12,
				0.85,
				6,
				vary(OAK),
				vary(Color(0.45, 0.35, 0.23, 0.1))
			)
	return box_shape(Vector3(2.6, 1.4, 1.0))


func _sled(_s: float) -> Shape3D:
	for s in [-0.45, 0.45]:
		KIT.beam(st, on_ground(s, -1.0, 0.08), on_ground(s, 1.0, 0.08), 0.13, OAK)
		KIT.beam(st, on_ground(s, 1.0, 0.08), on_ground(s, 1.35, 0.42), 0.12, OAK)
	for k in range(6):
		box(on_ground(0, -0.85 + k * 0.32, 0.27), Vector3(1.15, 0.07, 0.26), vary(GREY_OAK))
	for k in range(14):
		KIT.rock(
			st,
			on_ground(
				rng.randf_range(-0.38, 0.38), rng.randf_range(-0.8, 0.5), 0.42 + rng.randf() * 0.2
			),
			Vector3(0.2, 0.16, 0.18),
			vary(ROCK * Color(0.75, 0.72, 0.78, 1)),
			rng
		)
	return box_shape(Vector3(1.2, 1.2, 2.3))


func _cart(_s: float) -> Shape3D:
	var bed := 0.75
	for k in range(5):
		box(Vector3(-0.56 + k * 0.28, bed, 0), Vector3(0.26, 0.07, 2.3), vary(GREY_OAK))
	for s in [-1.0, 1.0]:
		box(Vector3(s * 0.7, bed + 0.26, 0), Vector3(0.06, 0.5, 2.3), vary(OAK))
		KIT.beam(st, Vector3(s * 0.55, bed - 0.08, 0.9), on_ground(s * 0.5, 2.7, 0.12), 0.1, OAK)
		var hub := Vector3(s * 0.92, 0.62 + ground(s * 0.92, -0.3), -0.3)
		for k in range(12):
			var a0 := TAU * k / 12.0
			var a1 := TAU * (k + 1) / 12.0
			var p0 := hub + Vector3(0, sin(a0), cos(a0)) * 0.6
			KIT.beam(st, p0, hub + Vector3(0, sin(a1), cos(a1)) * 0.6, 0.11, vary(OAK))
			if k % 2:
				KIT.beam(st, hub, p0, 0.06, GREY_OAK)
	KIT.beam(st, Vector3(-0.95, 0.62, -0.3), Vector3(0.95, 0.62, -0.3), 0.12, OAK)
	for k in range(7):
		var sack := Color(0.33, 0.28, 0.2, 0.0) if k % 2 else Color(0.26, 0.2, 0.17, 0.0)
		KIT.rock(
			st,
			Vector3(-0.35 + 0.7 * (k % 2), bed + 0.28 + (0.3 if k > 4 else 0.0), -0.8 + k * 0.27),
			Vector3(0.36, 0.24, 0.3),
			sack,
			rng
		)
	return box_shape(Vector3(1.9, 1.6, 2.5))


func _ore_heap(s: float) -> Shape3D:
	for k in range(int(90 * s)):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.7 * s
		var y := (1.0 - r / (1.8 * s)) * 1.05 * s
		var tone := ROCK * Color(0.7, 0.66, 0.72, 1) if k % 6 else DEAD_EMBER
		KIT.rock(
			st,
			on_ground(cos(a) * r, sin(a) * r, y * 0.8),
			Vector3(0.32, 0.25, 0.28) * rng.randf_range(0.6, 1.2),
			vary(tone),
			rng
		)
	KIT.beam(st, on_ground(1.2 * s, 0.6, 0.4), on_ground(1.9 * s, 1.1, 1.3), 0.06, GREY_OAK)
	return b.call("_cyl", 1.4 * s, 1.4)


func _ore_sorting(_s: float) -> Shape3D:
	## A flat anvil stone and what has been picked on it.
	KIT.prism(st, Transform3D(), on_ground(0, 0, -0.2), 0.62, 0.52, 0.6, 7, BLOCK, swept(ROCK))
	for k in range(30):
		var a := rng.randf() * TAU
		var r := 0.2 + rng.randf() * 1.3
		var up := 0.42 if r < 0.5 else 0.05
		KIT.rock(
			st,
			on_ground(cos(a) * r, sin(a) * r, up),
			Vector3(0.11, 0.08, 0.1),
			vary(swept(DEAD_EMBER) if k % 3 == 0 else swept(ROCK)),
			rng
		)
	for s in [-1.0, 1.0]:
		KIT.prism(
			st,
			Transform3D(),
			on_ground(s * 0.95, -0.5),
			0.26,
			0.33,
			0.4,
			10,
			Color(0.3, 0.22, 0.13, 0.1),
			swept(TAR)
		)
	return b.call("_cyl", 0.6, 1.0)


func _dead_ember(s: float) -> Shape3D:
	## Ember crystal hauled out of the mountain with its fire gone: black glass.
	box(on_ground(0, 0, 0.12), Vector3(2.0, 0.12, 1.3) * s, GREY_OAK)
	for k in range(9):
		var lean := Vector3(rng.randf_range(-0.8, 0.8), 1.0, rng.randf_range(-0.6, 0.6))
		KIT.crystal(
			st,
			on_ground(rng.randf_range(-0.6, 0.6) * s, rng.randf_range(-0.35, 0.35) * s, 0.15),
			lean,
			rng.randf_range(0.7, 1.7) * s,
			rng.randf_range(0.13, 0.27) * s,
			vary(DEAD_EMBER, 0.4),
			rng.randf() * TAU
		)
	return box_shape(Vector3(1.9, 1.6, 1.2) * s)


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


func _anvil(_s: float) -> Shape3D:
	KIT.prism(
		st, Transform3D(), on_ground(0, 0, -0.1), 0.32, 0.29, 0.62, 10, swept(OAK), swept(OAK)
	)
	var iron := swept(IRON * Color(1.9, 1.9, 2.0, 1))
	box(Vector3(0, 0.6, 0), Vector3(0.34, 0.12, 0.22), iron)
	box(Vector3(0, 0.76, 0), Vector3(0.62, 0.18, 0.24), iron)
	KIT.cone(
		st,
		Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.3, 0.78, 0)),
		Vector3.ZERO,
		0.1,
		0.34,
		8,
		iron
	)
	KIT.beam(st, Vector3(-0.2, 0.88, 0.05), Vector3(0.25, 0.92, -0.2), 0.045, swept(GREY_OAK))
	box(Vector3(-0.22, 0.9, 0.06), Vector3(0.13, 0.12, 0.24), iron)
	return b.call("_cyl", 0.35, 1.2)


func _trough(_s: float) -> Shape3D:
	KIT.column(st, Transform3D(), -0.9, 0.9, -0.35, 0.35, -0.2, 0.55, 0.55, BLOCK, BLOCK)
	box(Vector3(0, 0.56, 0), Vector3(1.55, 0.03, 0.46), ICE)
	return box_shape(Vector3(1.8, 1.0, 0.8))


func _tool_rack(_s: float) -> Shape3D:
	KIT.beam(st, Vector3(-0.9, 1.1, 0), Vector3(0.9, 1.1, 0), 0.09, OAK)
	for x in [-0.85, 0.85]:
		KIT.beam(st, on_ground(x, 0, -0.2), Vector3(x, 1.25, 0), 0.1, OAK)
	for k in range(5):
		var x := -0.6 + k * 0.3
		KIT.beam(st, on_ground(x, 0.35), Vector3(x, 1.3, -0.02), 0.05, swept(GREY_OAK))
		KIT.beam(
			st,
			Vector3(x - 0.2, 1.22, -0.02),
			Vector3(x + 0.2, 1.32, -0.02),
			0.06,
			swept(IRON * Color(1.6, 1.6, 1.7, 1))
		)
	return box_shape(Vector3(1.9, 1.4, 0.5))


func _crate_stack(_s: float) -> Shape3D:
	for q in [[-0.5, 0.0, 0.0, 0.1], [0.5, 0.05, 0.0, -0.15], [-0.05, 0.0, 0.8, 0.3]]:
		var c := Vector3(q[0], ground(q[0], q[1]) + 0.4 + float(q[2]), q[1])
		var m := Transform3D(Basis(Vector3.UP, q[3]), c)
		KIT.box(st, m, Vector3.ZERO, Vector3(0.8, 0.74, 0.74), vary(GREY_OAK))
		for s in [-1.0, 1.0]:
			KIT.box(st, m, Vector3(s * 0.36, 0, 0.38), Vector3(0.1, 0.78, 0.05), OAK)
			KIT.box(st, m, Vector3(0, s * 0.33, 0.38), Vector3(0.84, 0.1, 0.05), OAK)
	return box_shape(Vector3(1.9, 1.8, 0.9))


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


func _lamp_bench(_s: float) -> Shape3D:
	## The lamp-maker's bench: frames and horn, not one of them lit.
	box(Vector3(0, 0.82, 0), Vector3(2.1, 0.1, 0.7), GREY_OAK)
	for x in [-0.9, 0.9]:
		for z in [-0.25, 0.25]:
			KIT.beam(st, on_ground(x, z, -0.1), Vector3(x, 0.8, z), 0.1, OAK)
	for k in range(4):
		var c := Vector3(-0.75 + k * 0.45, 1.05, 0.05 * (k % 2))
		KIT.box(st, Transform3D(), c, Vector3(0.17, 0.28, 0.17), Color(0.2, 0.17, 0.12, 0.1))
		KIT.cone(st, Transform3D(), c + Vector3(0, 0.15, 0), 0.17, 0.16, 6, IRON)
		box(c - Vector3(0, 0.16, 0), Vector3(0.22, 0.04, 0.22), IRON)
	return box_shape(Vector3(2.1, 1.1, 0.8))


func _cog_stack(_s: float) -> Shape3D:
	## Spare gear for the stamps: a lantern-pinion and a cog leaning on it.
	var m := Transform3D(Basis(Vector3.RIGHT, -0.35), on_ground(0, 0, 0.75))
	for k in range(16):
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1) / 16.0
		var p0 := Vector3(cos(a0), sin(a0), 0) * 0.72
		KIT.beam(st, m * p0, m * (Vector3(cos(a1), sin(a1), 0) * 0.72), 0.17, vary(OAK))
		KIT.beam(st, m * p0, m * (p0 * 1.24), 0.09, GREY_OAK)
	for k in range(3):
		var a := PI * k / 3.0
		var o := Vector3(cos(a), sin(a), 0) * 0.7
		KIT.beam(st, m * o, m * -o, 0.12, GREY_OAK)
	return box_shape(Vector3(1.8, 1.5, 0.8))


func _ore_cart(_s: float) -> Shape3D:
	for s in [-1.0, 1.0]:
		KIT.beam(st, on_ground(s * 0.42, -2.6, 0.04), on_ground(s * 0.42, 2.6, 0.04), 0.1, GREY_OAK)
	for k in range(9):
		box(on_ground(0, -2.4 + k * 0.6, 0.0), Vector3(1.3, 0.08, 0.2), vary(OAK))
	KIT.prism(
		st,
		Transform3D(
			Basis(Vector3.UP, PI * 0.25).scaled(Vector3(1.0, 1, 1.35)), Vector3(0, 0.36, 0)
		),
		Vector3.ZERO,
		0.62,
		0.82,
		0.72,
		4,
		vary(OAK),
		TAR
	)
	for s in [-1.0, 1.0]:
		for z in [-0.42, 0.42]:
			var m := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.42 + 0.05, 0.24, z))
			KIT.prism(st, m, Vector3.ZERO, 0.2, 0.2, 0.1, 10, RUST, RUST)
	for k in range(16):
		KIT.rock(
			st,
			Vector3(
				rng.randf_range(-0.4, 0.4), 1.08 + rng.randf() * 0.14, rng.randf_range(-0.6, 0.6)
			),
			Vector3(0.2, 0.15, 0.18),
			vary(DEAD_EMBER if k % 4 == 0 else ROCK),
			rng
		)
	return box_shape(Vector3(1.3, 1.4, 1.8))


func _pit_props(_s: float) -> Shape3D:
	for k in range(9):
		var x := -1.0 + k * 0.24
		var p := on_ground(x, 0.7 + rng.randf_range(-0.1, 0.1), -0.1)
		KIT.beam(
			st,
			p,
			Vector3(x + rng.randf_range(-0.15, 0.15), 2.5 + rng.randf_range(-0.3, 0.3), -0.5),
			0.17,
			vary(OAK)
		)
	KIT.beam(st, Vector3(-1.3, 1.9, -0.45), Vector3(1.3, 1.9, -0.45), 0.14, GREY_OAK)
	return box_shape(Vector3(2.4, 2.2, 1.1))


func _fallen_drum(_s: float) -> Shape3D:
	## What came off the right-hand drum, never cleared: nobody can spare the hands.
	for k in range(34):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.8
		KIT.rock(
			st,
			on_ground(cos(a) * r, sin(a) * r, 0.1 + maxf(0.0, 0.7 - r * 0.4)),
			Vector3(0.42, 0.26, 0.32) * rng.randf_range(0.6, 1.2),
			vary(BLOCK),
			rng
		)
	KIT.beam(st, on_ground(-1.2, 0.9, 0.2), on_ground(1.4, -0.5, 1.1), 0.22, OAK)
	return b.call("_cyl", 1.9, 1.2)


func _tramway(s: float) -> Shape3D:
	## Oak rails the ore carts run on, half sunk in the mud.
	var z := -5.5 * s
	while z < 5.5 * s:
		box(
			on_ground(rng.randf_range(-0.08, 0.08), z, 0.03),
			Vector3(1.35, 0.09, 0.2),
			swept(vary(GREY_OAK)),
			rng.randf_range(-0.05, 0.05)
		)
		z += 0.62
	for x in [-0.42, 0.42]:
		var prev := on_ground(x, -5.7 * s, 0.13)
		for k in range(1, 9):
			var p := on_ground(x, lerpf(-5.7, 5.7, k / 8.0) * s, 0.13)
			KIT.beam(st, prev, p, 0.09, swept(vary(GREY_OAK)))
			prev = p
	return null


func _kibbles(_s: float) -> Shape3D:
	## Iron-hooped ore buckets, one on its side.
	for q in [[0.0, 0.0], [0.8, 0.25]]:
		KIT.prism(st, Transform3D(), on_ground(q[0], q[1]), 0.26, 0.36, 0.62, 10, vary(OAK), TAR)
		KIT.prism(
			st, Transform3D(), on_ground(q[0], q[1], 0.38), 0.335, 0.345, 0.07, 10, RUST, RUST
		)
	var m := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), on_ground(0.3, 0.6, 0.34))
	KIT.prism(st, m, Vector3.ZERO, 0.26, 0.36, 0.62, 10, vary(OAK), DARK)
	return box_shape(Vector3(1.5, 1.2, 1.2))


func _road_cairn(_s: float) -> Shape3D:
	for k in range(26):
		var t := k / 26.0
		var a := k * 2.4
		var r := 0.75 * (1.0 - t)
		KIT.rock(
			st,
			on_ground(cos(a) * r, sin(a) * r, t * 1.5),
			Vector3(0.34, 0.2, 0.3) * (1.1 - t * 0.5),
			BLOCK,
			rng
		)
	return b.call("_cyl", 0.7, 1.6)
