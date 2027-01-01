extends "res://tools/world/levels/city_landmarks.gd"
## The Solasi's workshops (World & Levels tool, not shipped): the beehive glass
## furnace, the annealing oven, stills, the still-house and its wheel, clay
## retorts, bridges, glassblowers' benches, physic beds and the book pyre.
## Original work.

## A bridge over the leat: from the deck's edge to the middle of its parapet, from its
## middle to a pier at the end, and the height of a pier's top. In metres.
const PARAPET := 0.32
const PIER := 4.8
const PIER_TOP := 1.37
const ASHLAR := Color(0.47, 0.45, 0.41, 1.0)
const KERB := Color(0.5, 0.48, 0.44, 0.0)
const PAVING := Color(0.4, 0.385, 0.35, 0.25)
const COPPER := Color(0.33, 0.17, 0.11, 0.0)
const COPPER_DARK := Color(0.19, 0.1, 0.075, 0.0)
const BRASS := Color(0.56, 0.44, 0.22, 0.0)
const INLAY := Color(0.42, 0.33, 0.18, 0.0)
const FIRECLAY := Color(0.42, 0.31, 0.25, 0.0)
const SLATE := Color(0.13, 0.135, 0.155, 0.12)
const PARCHMENT := Color(0.56, 0.5, 0.38, 0.0)
const VEIN := Color(0.8, 0.0, 0.0, 1.0)
const BINDINGS := [
	Color(0.25, 0.1, 0.07, 0.0), Color(0.1, 0.13, 0.22, 0.0), Color(0.24, 0.18, 0.1, 0.0)
]


func _crater_rim(_props: Node) -> void:
	pass


## The cover standing on the floor, in the layout's order: stills, benches, beds.
func _obstacles(props: Node) -> void:
	var s: Dictionary = b.z["solasi"]
	var i := 0
	for q in s["stills"]:
		_begin(Vector2(q[0], q[1]))
		_still(i)
		_end(props, "still_%02d" % i, 1.35)
		i += 1
	i = 0
	for q in s["benches"]:
		_begin(Vector2(q[0], q[1]))
		_marver_bench(Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), Vector3.ZERO), i)
		_end(props, "bench_%02d" % i, 0.95)
		i += 1
	i = 0
	for q in s["beds"]:
		_begin(Vector2(q[0], q[1]))
		_physic_bed(Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), Vector3.ZERO))
		_end(props, "bed_%02d" % i, 1.25)
		i += 1
	call("add_lens", props, "great_lens")


## An arched fire mouth in a wall facing `face`: hot at the sill, red at the crown.
func _fire_mouth(face: Transform3D, w: float, h: float) -> void:
	var fwd := face.basis.z
	d.call("_opening", st, _fire(), face, Vector3(-w * 0.5, 0, 0.02), w, h, true, fwd, true)
	KIT.box(st, face, Vector3(0, -0.08, 0.18), Vector3(w + 0.5, 0.16, 0.4), STONE_DARK)


func _lm_glass_furnace() -> void:
	## A beehive of fireclay in a stone drum, three glory holes glowing at the yard.
	var sides := 18
	KIT.prism(st, Transform3D(), Vector3(0, -1.0, 0), 3.7, 3.5, 2.1, sides, STONE, STONE_DARK)
	var rings := [[3.3, 1.1], [3.15, 2.3], [2.7, 3.3], [1.95, 4.1], [1.1, 4.6]]
	for k in range(4):
		var r0: Array = rings[k]
		var r1: Array = rings[k + 1]
		var tone := FIRECLAY.lerp(CHAR, 0.18 * k)
		tone.a = 1.0  # rough brickwork, daubed with clay
		KIT.prism(
			st, Transform3D(), Vector3(0, r0[1], 0), r0[0], r1[0], r1[1] - r0[1], sides, tone, tone
		)
	KIT.prism(st, Transform3D(), Vector3(0, 4.4, 0), 0.95, 0.72, 2.5, 12, STONE, CHAR)
	KIT.prism(_fire(), Transform3D(), Vector3(0, 6.86, 0), 0.5, 0.4, 0.08, 10, FIRE_IN, FIRE_IN)
	for h in [1.15, 2.3]:
		# Iron straps holding the clay in.
		for k in range(24):
			var a0 := TAU * k / 24.0
			var a1 := TAU * (k + 1) / 24.0
			var r := 3.36 if h < 2.0 else 3.19
			KIT.beam(
				st,
				Vector3(cos(a0) * r, h, sin(a0) * r),
				Vector3(cos(a1) * r, h, sin(a1) * r),
				0.1,
				IRON
			)
	for k in range(3):
		var turn := Basis(Vector3.UP, PI * 0.25 + (k - 1) * 0.62)
		var mouth := Transform3D(turn, turn * Vector3(0, 1.2, 3.3))
		_fire_mouth(mouth, 1.05, 1.25)
		_blowpipe(turn * Vector3(0.75, 0.0, 4.2), turn * Vector3(0.45, 1.5, 3.35))
	var stoke := Basis(Vector3.UP, PI * 0.25)
	_fire_mouth(Transform3D(stoke, stoke * Vector3(0, 0.12, 3.62)), 0.8, 0.7)
	for k in range(26):
		# Coals raked out, and slag.
		var p := stoke * Vector3(rng.randf_range(-1.4, 1.4), 0.05, rng.randf_range(3.9, 5.2))
		var hot := rng.randf() < 0.4
		KIT.rubble(_fire() if hot else st, p, Vector3(0.16, 0.08, 0.14), COAL if hot else CHAR, rng)
	# Cullet bins either side, heaped with broken glass.
	for sx in [-1.0, 1.0]:
		var bin := Transform3D(stoke, stoke * Vector3(sx * 4.6, 0, 2.6))
		KIT.box(st, bin, Vector3(0, 0.45, 0), Vector3(1.7, 0.9, 1.2), TIMBER)
		for k in range(22):
			var col: Color = (d.get("BLOWN") as Array)[rng.randi() % 4]
			var at := bin * Vector3(rng.randf_range(-0.7, 0.7), 0.92, rng.randf_range(-0.45, 0.45))
			KIT.rubble(st, at, Vector3(0.16, 0.12, 0.14), col, rng)


func _blowpipe(foot: Vector3, head: Vector3) -> void:
	KIT.beam(st, foot, head, 0.045, IRON)
	KIT.rubble(
		st, foot + Vector3(0, 0.12, 0), Vector3(0.13, 0.16, 0.13), Color(0.3, 0.36, 0.46, 0.0), rng
	)


func _marver_bench(xf: Transform3D, i: int) -> void:
	KIT.box(st, xf, Vector3(0, 0.78, 0), Vector3(2.0, 0.14, 0.95), Color(0.36, 0.36, 0.37, 0.25))
	for sx in [-0.8, 0.8]:
		KIT.box(st, xf, Vector3(sx, 0.35, 0), Vector3(0.28, 0.75, 0.8), STONE)
	for k in range(5):
		var col: Color = (d.get("BLOWN") as Array)[(k + i) % 4]
		var c := Vector3(-0.75 + k * 0.36, 0.86, rng.randf_range(-0.25, 0.25))
		if rng.randf() < 0.25:
			KIT.rubble(st, xf * c, Vector3(0.12, 0.05, 0.1), col, rng)
			continue
		KIT.prism(st, xf, c, 0.06, 0.13, 0.16, 7, col, col)
		KIT.prism(st, xf, c + Vector3(0, 0.16, 0), 0.13, 0.05, 0.17, 7, col, col)
	KIT.beam(st, xf * Vector3(-1.2, 0.05, 0.7), xf * Vector3(0.6, 0.95, 0.35), 0.045, IRON)


func _lm_lehr() -> void:
	## A long low vault with its doors open and trays of lamps nobody took out.
	for k in range(9):
		var x := -4.5 + k
		for i in range(6):
			var a0 := PI * i / 6.0
			var a1 := PI * (i + 1) / 6.0
			var p0 := Vector3(x, 0.9 + sin(a0) * 1.1, -1.2 + cos(a0) * 1.25)
			var p1 := Vector3(x, 0.9 + sin(a1) * 1.1, -1.2 + cos(a1) * 1.25)
			var out := Vector3(0, sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
			var on := Vector3(1.0, 0, 0)
			KIT.quad(st, p0, p0 + on, p1 + on, p1, FIRECLAY * rng.randf_range(0.7, 0.95), out)
	KIT.column(st, Transform3D(), -4.5, 4.5, -2.4, 0.06, -1.5, 0.95, 0.95, STONE, STONE_DARK)
	for sx in [-1.0, 1.0]:
		KIT.box(st, Transform3D(), Vector3(sx * 4.6, 1.0, -1.2), Vector3(0.4, 2.6, 2.7), STONE)
	for x in [-3.0, 0.0, 3.0]:
		d.call(
			"_opening",
			st,
			null,
			Transform3D(),
			Vector3(x - 0.6, 0.35, 0.1),
			1.2,
			1.1,
			true,
			Vector3.BACK,
			false
		)
		KIT.box(st, Transform3D(), Vector3(x, 0.55, 0.75), Vector3(1.1, 0.08, 1.2), IRON)
		for k in range(6):
			var col: Color = (d.get("BLOWN") as Array)[rng.randi() % 4]
			var c := Vector3(x - 0.36 + 0.36 * (k % 3), 0.6, 0.55 + 0.4 * (k / 3))
			KIT.prism(st, Transform3D(), c, 0.05, 0.13, 0.15, 7, col, col)
			KIT.prism(st, Transform3D(), c + Vector3(0, 0.15, 0), 0.13, 0.05, 0.16, 7, col, col)


## A copper pot still on a brick hearth: onion head, swan neck, worm tub.
func _still(i: int) -> void:
	var xf := Transform3D(Basis(Vector3.UP, 0.7 + i * 1.1), Vector3.ZERO)
	KIT.prism(st, xf, Vector3(0, -0.2, 0), 1.12, 1.05, 0.85, 12, STONE, STONE_DARK)
	var prof := [
		[0.95, 0.62],
		[1.02, 0.95],
		[0.9, 1.4],
		[0.5, 1.8],
		[0.3, 2.1],
		[0.42, 2.35],
		[0.3, 2.62],
		[0.08, 2.75]
	]
	for k in range(7):
		var a: Array = prof[k]
		var c: Array = prof[k + 1]
		var tone := COPPER.lerp(COPPER_DARK, 0.5 if k < 1 or k == 4 else rng.randf() * 0.3)
		KIT.prism(st, xf, Vector3(0, a[1], 0), a[0], c[0], c[1] - a[1], 14, tone, tone)
	KIT.prism(st, xf, Vector3(0, 1.36, 0), 0.95, 0.95, 0.09, 14, BRASS, BRASS)
	var fallen := i == 3
	var neck := [
		Vector3(0.1, 2.6, 0),
		Vector3(0.5, 2.85, 0),
		Vector3(0.95, 2.7, 0),
		Vector3(1.2, 2.1, 0),
		Vector3(1.25, 1.2, 0)
	]
	if fallen:
		neck = [Vector3(1.0, 0.1, 0.6), Vector3(1.3, 0.12, 0.1), Vector3(1.3, 0.3, -0.5)]
	for k in range(neck.size() - 1):
		KIT.beam(st, xf * neck[k], xf * neck[k + 1], 0.17, COPPER)
	if not fallen:
		KIT.prism(st, xf, Vector3(1.25, 0.0, 0), 0.42, 0.46, 1.15, 10, TIMBER, OPENING)
		for h in [0.25, 0.85]:
			KIT.prism(st, xf, Vector3(1.25, h, 0), 0.47, 0.47, 0.07, 10, IRON, IRON)


func _lm_still_house() -> void:
	## Open bays on oak posts under a slate roof; two hearths alight, shelves of crocks.
	var half := 9.0
	KIT.column(st, Transform3D(), -half, half, -6.0, -5.3, -1.5, 5.0, 5.0, STONE, STONE_DARK)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * half - (0.7 if sx > 0.0 else 0.0)
		for k in range(5):
			var z0 := -6.0 + k * 1.2
			var top := 4.9 - 0.33 * k
			KIT.column(
				st, Transform3D(), x0, x0 + 0.7, z0, z0 + 1.2, -1.5, top, top, STONE, STONE_DARK
			)
	for k in range(6):
		var x := -half + 0.4 + k * (half * 2.0 - 0.8) / 5.0
		KIT.beam(st, Vector3(x, 0, -0.2), Vector3(x, 3.1, -0.2), 0.24, TIMBER)
		KIT.beam(st, Vector3(x, 2.3, -0.2), Vector3(x + 0.8, 3.05, -0.2), 0.14, TIMBER)
		KIT.beam(st, Vector3(x, 3.1, 0.1), Vector3(x, 4.95, -5.6), 0.16, TIMBER)
	KIT.beam(st, Vector3(-half, 3.12, -0.2), Vector3(half, 3.12, -0.2), 0.22, TIMBER)
	for k in range(18):
		if k in [6, 7, 13] or rng.randf() < 0.06:
			continue
		var x0 := -half + k
		var dip := 0.08 * sin(k * 1.3)
		KIT.quad(
			st,
			Vector3(x0, 3.15 - dip, 0.5),
			Vector3(x0 + 1.0, 3.15 - dip, 0.5),
			Vector3(x0 + 1.0, 5.15 - dip, -6.1),
			Vector3(x0, 5.15 - dip, -6.1),
			SLATE,
			Vector3(0, 1, 0.3)
		)
	for x in [-4.0, 5.0]:
		KIT.box(st, Transform3D(), Vector3(x, 0.3, -2.6), Vector3(2.4, 1.0, 1.6), STONE)
		for k in range(12):
			var at := Vector3(x + rng.randf_range(-0.7, 0.7), 0.2, -1.6 + rng.randf_range(0, 0.6))
			KIT.rubble(_fire(), at, Vector3(0.22, 0.12, 0.2), FIRE_IN if k % 3 == 0 else COAL, rng)
		for a in [[0.7, 0.8, 0.9], [0.75, 1.7, 0.4]]:
			KIT.prism(
				st, Transform3D(), Vector3(x, a[1], -2.6), a[0], a[2], 0.9, 12, COPPER, COPPER
			)
	for y in [1.0, 1.7, 2.4]:
		KIT.box(st, Transform3D(), Vector3(0.6, y, -5.0), Vector3(5.0, 0.07, 0.5), TIMBER)
		for k in range(11):
			var clay := FIRECLAY * rng.randf_range(0.5, 1.0)
			clay.a = 0.0
			KIT.prism(
				st,
				Transform3D(),
				Vector3(-1.6 + k * 0.45, y + 0.04, -5.0),
				0.1,
				0.15,
				0.32,
				7,
				clay,
				CHAR
			)


func _lm_leat_wheel() -> void:
	## Undershot wheel, half its paddles gone, its shaft running into the still-house.
	var hub := Vector3(0, 1.0, 0)
	for z in [-0.55, 0.55]:
		for k in range(16):
			var a0 := TAU * k / 16.0
			var a1 := TAU * (k + 1) / 16.0
			if k in [2, 3] and z > 0.0:
				continue
			KIT.beam(
				st,
				hub + Vector3(z, sin(a0) * 2.1, cos(a0) * 2.1),
				hub + Vector3(z, sin(a1) * 2.1, cos(a1) * 2.1),
				0.17,
				TIMBER
			)
		for k in range(4):
			var a := PI * k / 4.0 + 0.2
			var v := Vector3(0, sin(a), cos(a)) * 2.1
			KIT.beam(st, hub + Vector3(z, 0, 0) - v, hub + Vector3(z, 0, 0) + v, 0.12, TIMBER)
	for k in range(16):
		if k in [1, 2, 3, 8, 12]:
			continue
		var a := TAU * k / 16.0
		var turn := Transform3D(Basis(Vector3.RIGHT, -a), hub)
		KIT.box(st, turn, Vector3(0, 0, 2.15), Vector3(1.2, 0.06, 0.55), TIMBER)
	KIT.beam(st, hub - Vector3(2.9, 0, 0), hub + Vector3(4.6, 0, 0), 0.26, TIMBER)
	for x in [-3.0, 3.0]:
		KIT.box(st, Transform3D(), Vector3(x, 0.6, 0), Vector3(0.6, 1.4, 0.9), STONE)


func _lm_retort_wall() -> void:
	## A long furnace bank with three rows of clay retorts, facing the lane.
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.4, 0, 0))
	KIT.column(st, xf, -5.0, 5.0, -2.4, 0.0, -1.5, 3.4, 3.4, FIRECLAY, STONE_DARK)
	KIT.column(st, xf, -5.2, 5.2, -2.6, 0.25, -1.5, 0.7, 0.7, STONE, STONE_DARK)
	for sx in [-5.1, 0.0, 5.1]:
		KIT.box(st, xf, Vector3(sx, 1.7, 0.05), Vector3(0.5, 3.6, 0.5), STONE)
	KIT.prism(st, xf, Vector3(-3.4, 3.2, -1.4), 0.7, 0.5, 2.6, 8, STONE, CHAR)
	var out := xf.basis.z
	for row in range(3):
		for k in range(10):
			var x := -4.4 + k * 0.94 + 0.2 * (row % 2)
			if absf(x) < 0.4 or absf(x) > 4.75:
				continue
			var at := xf * Vector3(x, 1.15 + row * 0.75, 0.0)
			if rng.randf() < 0.16:
				KIT.rubble(st, xf * Vector3(x, 0.8, 0.5), Vector3(0.2, 0.14, 0.18), FIRECLAY, rng)
				KIT.beam(st, at - out * 0.1, at + out * 0.05, 0.34, CHAR)
				continue
			KIT.beam(
				st, at - out * 0.2, at + out * 0.38, 0.34, FIRECLAY * rng.randf_range(0.65, 1.1)
			)
			KIT.beam(st, at + out * 0.37, at + out * 0.41, 0.2, CHAR)
	for k in range(14):
		var p := xf * Vector3(rng.randf_range(-4.5, 4.5), 0.06, rng.randf_range(0.5, 1.6))
		# Quicksilver lies in beads along the foot of the bank.
		KIT.rubble(st, p, Vector3(0.09, 0.04, 0.09), Color(0.62, 0.65, 0.7, 0.0), rng)


## Metres from the middle of a bridge's deck to its edge.
static func half_deck(builder: Object, at: Vector2) -> float:
	var half := 0.0
	for i in range(12):
		if float(builder.lerp_field(builder.sd_walk, at.x, at.y + i * 0.25)) < 0.05:
			half = i * 0.25
	return half


func _lm_leat_bridge() -> void:
	## A flat stone span; low parapets, an arch ring showing on each face.
	var half := half_deck(b, origin)
	for sz in [-1.0, 1.0]:
		var z: float = sz * (half + PARAPET)
		# The far parapet stands right behind whoever crosses: pale stone, rubbed by hands.
		var pale := 1.45 if sz < 0.0 else 1.0
		var wall := Color(ASHLAR.r * pale, ASHLAR.g * pale, ASHLAR.b * pale, ASHLAR.a)
		var coping := Color(KERB.r * pale, KERB.g * pale, KERB.b * pale, KERB.a)
		for k in range(9):
			var x0 := -4.5 + k
			var gone: bool = k == 5 and sz > 0.0
			var h := 0.32 if gone else 0.86
			KIT.column(
				st, Transform3D(), x0, x0 + 0.97, z - 0.24, z + 0.24, -0.9, h, h, wall, coping
			)
		for x: float in [-PIER, PIER]:
			KIT.box(st, Transform3D(), Vector3(x, 0.5, z), Vector3(0.62, 1.5, 0.7), ASHLAR)
			KIT.box(st, Transform3D(), Vector3(x, 1.3, z), Vector3(0.78, 0.14, 0.86), KERB)
		for k in range(8):
			var a0 := PI * k / 8.0
			var a1 := PI * (k + 1) / 8.0
			KIT.beam(
				st,
				Vector3(cos(a0) * 2.6, -1.25 + sin(a0) * 0.95, z + sz * 0.26),
				Vector3(cos(a1) * 2.6, -1.25 + sin(a1) * 0.95, z + sz * 0.26),
				0.3,
				KERB
			)


func _book(at: Vector3, yaw: float) -> void:
	var xf := Transform3D(
		Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)), at
	)
	var col: Color = BINDINGS[rng.randi() % BINDINGS.size()]
	KIT.box(st, xf, Vector3.ZERO, Vector3(0.38, 0.1, 0.28), col)
	KIT.box(st, xf, Vector3(0.02, 0, 0.01), Vector3(0.36, 0.07, 0.29), PARCHMENT)


func _lm_book_pyre() -> void:
	for k in range(150):
		var a := rng.randf() * TAU
		var r := 1.6 * sqrt(rng.randf())
		var h := (1.0 - r / 1.7) * 1.1 * rng.randf_range(0.6, 1.0)
		if rng.randf() < 0.3:
			KIT.rubble(
				_fire() if rng.randf() < 0.5 else st,
				Vector3(cos(a) * r, h, sin(a) * r),
				Vector3(0.2, 0.08, 0.16),
				COAL if rng.randf() < 0.6 else CHAR,
				rng
			)
		else:
			_book(Vector3(cos(a) * r, h + 0.05, sin(a) * r), rng.randf() * TAU)
	for k in range(5):
		var a := TAU * k / 5.0
		KIT.beam(
			st,
			Vector3(cos(a) * 1.7, 0, sin(a) * 1.7),
			Vector3(cos(a) * 0.3, 1.7, sin(a) * 0.3),
			0.12,
			CHAR
		)
	for k in range(70):
		var p := gp(rng.randf_range(-6, 6), rng.randf_range(-6, 5), 0.05)
		var u := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.14
		var v := Vector3(-u.z, 0.02, u.x) * 0.75
		KIT.quad(st, p, p + u, p + u + v, p + v, PARCHMENT * rng.randf_range(0.6, 1.0), Vector3.UP)


func _physic_bed(xf: Transform3D) -> void:
	for sz in [-1.0, 1.0]:
		KIT.box(st, xf, Vector3(0, 0.22, sz * 0.75), Vector3(2.3, 0.45, 0.1), TIMBER)
	for sx in [-1.0, 1.0]:
		KIT.box(st, xf, Vector3(sx * 1.15, 0.22, 0), Vector3(0.1, 0.5, 1.5), TIMBER)
	KIT.box(st, xf, Vector3(0, 0.18, 0), Vector3(2.2, 0.36, 1.4), Color(0.13, 0.11, 0.095, 0.0))
	for k in range(34):
		var p := Vector3(rng.randf_range(-1.0, 1.0), 0.36, rng.randf_range(-0.6, 0.6))
		var lean := Vector3(
			rng.randf_range(-0.25, 0.25), rng.randf_range(0.3, 0.75), rng.randf_range(-0.25, 0.25)
		)
		KIT.beam(st, xf * p, xf * (p + lean), 0.03, Color(0.33, 0.31, 0.28, 0.0))


func _lm_dead_beds() -> void:
	## More beds round the rim of the close, off the floor.
	for k in range(9):
		var a := TAU * k / 9.0 + 0.25
		var p := Vector2(cos(a) * 13.4, sin(a) * 11.2)
		if b.lerp_field(b.sd_walk, origin.x + p.x, origin.y + p.y) < 1.0:
			continue
		if float(d.call("cap_at", origin.x + p.x, origin.y + p.y)) < 0.8:
			continue
		_physic_bed(Transform3D(Basis(Vector3.UP, a + PI * 0.5), gp(p.x, p.y)))
