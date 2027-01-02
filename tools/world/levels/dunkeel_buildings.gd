extends "res://tools/world/levels/dunkeel_piece.gd"
## Dunkeel's works (World & Levels tool, not shipped; the houses are in
## dunkeel_houses.gd, which extends this): the gate at the bridge's end, the
## constable's tower house, the open forge, the parapet and the ember mine's iron
## door. References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.


func _doorway(w: float, warm: bool) -> void:
	for k in range(2):
		box(
			on_ground(0.42 + rng.randf_range(-0.1, 0.1), w + 0.35 + k * 0.6, 0.02),
			Vector3(1.4 - k * 0.2, 0.18, 0.62),
			BLOCK,
			rng.randf_range(-0.12, 0.12)
		)
	if warm:
		var hook := Vector3(1.42, 2.3, w + 0.42)
		KIT.beam(st, Vector3(1.42, 2.3, w - 0.05), hook, 0.05, IRON)
		lantern(hook, "door_lamp")
	else:
		# Snow has drifted against a door nobody opens.
		for k in range(5):
			KIT.rock(
				st, on_ground(-0.2 + k * 0.32, w + 0.25, 0.05), Vector3(0.4, 0.3, 0.42), SNOW, rng
			)


## A narrow loop with dressed stones round it.
func _loop(m: Transform3D, hot: bool) -> void:
	var pale := BLOCK * Color(1.2, 1.2, 1.2, 1)
	for e in [-0.25, 0.25]:
		KIT.box(st, m, Vector3(e, 0, 0), Vector3(0.24, 1.35, 0.2), pale)
	KIT.box(st, m, Vector3(0, 0.76, 0), Vector3(0.74, 0.2, 0.22), pale)
	KIT.box(st, m, Vector3(0, -0.76, 0), Vector3(0.84, 0.17, 0.28), pale)
	KIT.box(
		glow() if hot else st,
		m,
		Vector3(0, 0, 0.0),
		Vector3(0.27, 1.32, 0.1),
		PANE_HOT if hot else DARK
	)
	if hot:
		source("loop", m * Vector3(0, 0, 0.25))


func _chain(a: Vector3, c: Vector3, sag: float) -> void:
	var prev := a
	for k in range(1, 25):
		var t := k / 24.0
		var p := a.lerp(c, t) - Vector3(0, sin(PI * t) * sag, 0)
		KIT.beam(st, prev, p, 0.1 if k % 2 else 0.05, RUST)
		prev = p


func _cresset(at: Vector3) -> void:
	KIT.beam(st, at - Vector3(0, 1.0, 0), at + Vector3(0, 0.55, 0), 0.1, IRON)
	for k in range(8):
		var ang := TAU * k / 8.0
		var o := Vector3(cos(ang), 0, sin(ang))
		KIT.beam(
			st, at + o * 0.18 + Vector3(0, 0.5, 0), at + o * 0.42 + Vector3(0, 1.15, 0), 0.045, IRON
		)
		var o2 := Vector3(cos(ang + TAU / 8.0), 0, sin(ang + TAU / 8.0))
		KIT.beam(
			st,
			at + o * 0.34 + Vector3(0, 0.92, 0),
			at + o2 * 0.34 + Vector3(0, 0.92, 0),
			0.04,
			IRON
		)
	for k in range(9):
		KIT.rock(
			glow(),
			(
				at
				+ Vector3(
					rng.randf_range(-0.2, 0.2), 0.75 + rng.randf() * 0.2, rng.randf_range(-0.2, 0.2)
				)
			),
			Vector3(0.12, 0.09, 0.11),
			PANE,
			rng
		)


func _swing(pos: Array, deg: float) -> Array:
	var to: Vector2 = (d.OUT as Vector2).rotated(-deg_to_rad(deg))
	return [pos[0] + to.x * 8.0, pos[1] + to.y * 8.0]


func forge(holder: Node, id: String, pos: Array) -> void:
	## An open-fronted smithy under a slate lean-to, its back to the cliff.
	begin(pos, _swing(pos, -14.0))
	var a := 2.9
	var z0 := -1.9
	var z1 := 1.7
	KIT.column(st, Transform3D(), -a, a, z0 - 0.5, z0, -1.0, 4.1, 4.1, RUBBLE, BLOCK)
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(s * a, 0, 0)),
			z0,
			0.4,
			-0.25,
			0.25,
			-1.0,
			3.9,
			3.0,
			RUBBLE,
			BLOCK
		)
		KIT.beam(
			st, on_ground(s * (a - 0.1), z1, -0.3), Vector3(s * (a - 0.1), 2.55, z1), 0.24, OAK
		)
	KIT.beam(st, Vector3(-a - 0.2, 2.6, z1), Vector3(a + 0.2, 2.6, z1), 0.24, OAK)
	# The roof stops short, so the camera sees the hearth.
	var e := [Vector3(-a - 0.3, 3.75, -0.5), Vector3(a + 0.3, 3.75, -0.5)]
	var r := [Vector3(-a - 0.3, 4.5, z0 - 0.6), Vector3(a + 0.3, 4.5, z0 - 0.6)]
	KIT.quad(st, e[0], e[1], r[1], r[0], SLATE, Vector3(0, 1, 0.3))
	KIT.quad(
		st, e[0], e[1], e[1] - Vector3(0, 0.14, 0), e[0] - Vector3(0, 0.14, 0), OAK, Vector3.BACK
	)
	for k in range(7):
		var x := lerpf(-a, a, k / 6.0)
		KIT.beam(st, Vector3(x, 2.65, z1 + 0.15), Vector3(x, 3.75, -0.55), 0.11, vary(GREY_OAK))
	icicles(e[0] - Vector3(0, 0.1, 0), e[1] - Vector3(0, 0.1, 0), 4.0, 0.5)
	# Hearth: a stone bed of coals under a hood, bellows beside it.
	KIT.column(st, Transform3D(), -1.0, 1.0, z0, z0 + 1.3, -0.4, 0.85, 0.85, RUBBLE, BLOCK)
	for k in range(26):
		KIT.rock(
			glow(),
			Vector3(
				rng.randf_range(-0.6, 0.6),
				0.9 + rng.randf() * 0.12,
				z0 + rng.randf_range(0.35, 1.0)
			),
			Vector3(0.13, 0.09, 0.12),
			PANE if k % 3 else PANE_HOT,
			rng
		)
	KIT.quad(
		st,
		Vector3(-1.1, 2.3, z0 + 1.1),
		Vector3(1.1, 2.3, z0 + 1.1),
		Vector3(0.45, 3.8, z0 + 0.3),
		Vector3(-0.45, 3.8, z0 + 0.3),
		RUBBLE,
		Vector3(0, 0.3, 1)
	)
	KIT.beam(st, Vector3(-1.15, 2.26, z0 + 1.1), Vector3(1.15, 2.26, z0 + 1.1), 0.2, OAK)
	box(Vector3(1.8, 0.75, z0 + 0.8), Vector3(0.75, 0.4, 1.1), swept(OAK), 0.3)
	KIT.beam(st, Vector3(1.55, 0.8, z0 + 0.6), Vector3(0.9, 0.9, z0 + 0.6), 0.1, IRON)
	for k in range(6):
		var x := -2.6 + k * 0.24
		KIT.beam(
			st,
			Vector3(x, 0.0, z0 + 0.5),
			Vector3(x, 1.5 + 0.1 * (k % 3), z0 + 0.1),
			0.05,
			swept(OAK)
		)
		KIT.beam(
			st,
			Vector3(x - 0.16, 1.45 + 0.1 * (k % 3), z0 + 0.14),
			Vector3(x + 0.16, 1.4 + 0.1 * (k % 3), z0 + 0.16),
			0.06,
			swept(IRON)
		)
	KIT.column(st, Transform3D(), -0.55, 0.55, z0 - 0.7, z0, 3.6, 6.0, 6.0, RUBBLE, BLOCK)
	source("forge", Vector3(0, 0.95, z0 + 0.7))
	source("smoke", Vector3(0, 6.2, z0 - 0.35))
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(a * 2.0, 4.0, 2.4)),
		Transform3D(Basis(), Vector3(0, 1.8, -1.2))
	)


func adit(holder: Node, id: String, pos: Array) -> void:
	## The way into the ember mine: a stone portal in the cliff, one leaf of the
	## iron door standing open on the dark. The bars are on this side.
	begin_out(pos)
	var z := 0.4
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(),
			minf(s * 1.75, s * 3.1),
			maxf(s * 1.75, s * 3.1),
			z - 3.4,
			z,
			-1.0,
			4.3,
			4.3,
			TOWER,
			BLOCK
		)
		for k in range(8):
			var long := 0.75 if k % 2 else 0.45
			box(
				Vector3(s * (1.75 + long * 0.5 - 0.06), 0.2 + k * 0.5, z + 0.04),
				Vector3(long, 0.42, 0.3),
				vary(BLOCK * Color(1.15, 1.15, 1.15, 1), 0.12)
			)
		KIT.beam(st, Vector3(s * 1.55, -0.2, z - 0.7), Vector3(s * 1.4, 3.1, z - 0.7), 0.34, OAK)
	KIT.column(st, Transform3D(), -3.1, 3.1, z - 3.4, z, 3.3, 4.7, 4.7, TOWER, BLOCK)
	box(Vector3(0, 3.42, z + 0.05), Vector3(4.4, 0.55, 0.35), BLOCK * Color(1.15, 1.15, 1.15, 1))
	KIT.beam(st, Vector3(-1.75, 3.1, z - 0.7), Vector3(1.75, 3.1, z - 0.7), 0.36, OAK)
	icicles(Vector3(-2.0, 3.15, z + 0.2), Vector3(2.0, 3.15, z + 0.2), 5.0, 0.7)
	# The dark behind.
	KIT.quad(
		st,
		Vector3(-1.75, -0.2, z - 3.0),
		Vector3(1.75, -0.2, z - 3.0),
		Vector3(1.75, 3.4, z - 3.0),
		Vector3(-1.75, 3.4, z - 3.0),
		DARK,
		Vector3.BACK
	)
	# Door leaves: riveted iron on oak, one shut, one thrown back.
	_leaf(Transform3D(Basis(), Vector3(-1.7, 0, z - 0.35)), 1.7)
	_leaf(Transform3D(Basis(Vector3.UP, deg_to_rad(-62.0)), Vector3(1.7, 0, z - 0.2)), -1.7)
	for s in [-1.0, 1.0]:
		var hook := Vector3(s * 2.4, 3.0, z + 0.75)
		KIT.beam(st, hook - Vector3(0, 0, 0.8), hook, 0.07, IRON)
		lantern(hook, "adit lamp" if s < 0 else "small_lamp")
	# The great bar that holds it shut at night leans by the jamb.
	KIT.beam(st, on_ground(2.7, z + 0.5), Vector3(2.35, 3.0, z + 0.12), 0.2, GREY_OAK)
	_sill(z)
	var node := finish(holder, "LM_%s" % id)
	for s in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(s * 2.45, 2.0, z - 1.6)
		b.add(node, body, "Jamb%s" % ("Left" if s < 0 else "Right"))
		var cs := CollisionShape3D.new()
		cs.shape = box_shape(Vector3(1.4, 5.0, 3.4))
		b.add(body, cs, "Shape")


## The threshold: worn pale slabs, swept, hardly proud of the ground. A brown figure before
## a brown door had nothing pale behind him.
func _sill(z: float) -> void:
	var pale := BLOCK * Color(1.9, 1.9, 1.9, 1)
	st.set_uv(Vector2(2.0, 0.0))  # granite that holds no snow (hold_stone.gdshader)
	for row in range(3):
		var x := -1.72 - row * 0.3 - rng.randf_range(0.0, 0.25)
		var end := 1.72 + row * 0.3 + rng.randf_range(0.0, 0.25)
		while x < end - 0.3:
			var w := minf(rng.randf_range(0.6, 1.15), end - x)
			var deep := rng.randf_range(0.8, 0.88) if row < 2 else rng.randf_range(0.5, 0.95)
			var at := on_ground(x + w * 0.5, z - 0.78 + row * 0.86 + deep * 0.5, 0.01)
			var turn := rng.randf_range(-0.03, 0.03)
			box(at, Vector3(w - 0.05, 0.1, deep), vary(pale, 0.12), turn)
			x += w
	st.set_uv(Vector2.ZERO)


## Iron worn grey by hands and rime: black iron swallowed the hero on the threshold.
func _leaf(m: Transform3D, wide: float) -> void:
	var c := wide * 0.5
	var w := absf(wide)
	KIT.box(st, m, Vector3(c, 1.5, 0), Vector3(w, 3.1, 0.12), vary(Color(0.26, 0.235, 0.23, 0.0)))
	for y in [0.35, 1.5, 2.65]:
		KIT.box(st, m, Vector3(c, y, 0.08), Vector3(w, 0.18, 0.06), RUST)
		for k in range(5):
			KIT.box(
				st,
				m,
				Vector3(lerpf(0.12, w - 0.12, k / 4.0) * signf(wide), y, 0.12),
				Vector3(0.08, 0.08, 0.05),
				IRON * Color(1.8, 1.7, 1.7, 1)
			)
	KIT.box(st, m, Vector3(c, 2.1, 0.08), Vector3(0.5, 0.35, 0.05), DARK)
	for k in range(3):
		KIT.box(st, m, Vector3(c - 0.14 + k * 0.14, 2.1, 0.11), Vector3(0.04, 0.35, 0.04), IRON)
