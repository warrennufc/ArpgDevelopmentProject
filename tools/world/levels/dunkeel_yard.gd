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


func _face_out(pos: Array, deg: float) -> Array:
	var to: Vector2 = (d.OUT as Vector2).rotated(-deg_to_rad(deg))
	return [pos[0] + to.x * 8.0, pos[1] + to.y * 8.0]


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
	# A march stone: a tall thin slab set on end, leaning a little, in a cone of stones split
	# from the same bed. Its one mark, a flame over a bowl, says a beacon burns ahead.
	var split := preload("res://tools/world/levels/split_stone.gd")
	var grow := preload("res://tools/world/levels/dunkeel_pine.gd")
	var stone := Color(0.4, 0.375, 0.37, 0.25)
	var slab: Array[Plane] = split.block(Vector3(0.34, 1.05, 0.16), rng, 0.025, 0, 0.0)
	slab.append(Plane(Vector3(0.5, 0.86, 0.0).normalized(), 0.99))  # worn shoulders
	slab.append(Plane(Vector3(-0.6, 0.8, 0.0).normalized(), 0.97))
	slab.append(Plane(Vector3(-0.99, 0.12, 0.0).normalized(), 0.33))
	var front := slab[5]
	slab = split.weathered(slab, 0.05, rng)
	var lean := Basis(Vector3.BACK, -0.07) * Basis(Vector3.UP, 0.1) * Basis(Vector3.RIGHT, -0.05)
	var at := Transform3D(lean, on_ground(0.0, -0.1, 0.84))
	split.draw(st, at, slab, func(_p: Vector3, _n: Vector3, _i: int) -> Color: return stone)
	var top := lean * Vector3(0, 1, 0)
	var crown := at * Vector3(0.0, 0.97, 0.0)
	var snow := Color(SNOW.r, SNOW.g, SNOW.b, 0.0)
	# Snow on its head, a little longer than wide.
	for x: float in [-0.13, 0.0, 0.13]:
		var foot := crown + lean * Vector3(x, -0.3 * absf(x), 0)
		grow.limb(
			st,
			[foot - top * 0.03, foot + top * 0.03, foot + top * 0.085, foot + top * 0.11],
			[0.16, 0.185, 0.12, 0.03],
			[snow, snow, snow, snow],
			9,
			true
		)
	_beacon_mark(at, front)
	# The foot: rings of stones, each leaning in on the one below.
	for ring: Array in [[11, 0.76, 0.1, 1.1], [9, 0.56, 0.28, 1.0], [7, 0.37, 0.46, 0.85]]:
		var n: int = ring[0]
		for k in range(n):
			var a := TAU * (k + rng.randf_range(-0.2, 0.2) + 0.5 * float(ring[2])) / n
			var size := Vector3(0.24, 0.12, 0.19) * float(ring[3]) * rng.randf_range(0.85, 1.2)
			var block: Array[Plane] = split.block(size, rng, 0.12, 2, 0.35)
			block = split.weathered(block, 0.04, rng)
			var turn := Basis(Vector3.UP, PI * 0.5 - a + rng.randf_range(-0.25, 0.25))
			turn = turn * Basis(Vector3.RIGHT, rng.randf_range(0.3, 0.5))
			var tone := vary(stone, 0.12)
			split.draw(
				st,
				Transform3D(turn, on_ground(cos(a) * ring[1], sin(a) * ring[1] - 0.05, ring[2])),
				block,
				func(_p: Vector3, _n: Vector3, _i: int) -> Color: return tone
			)
	return b.call("_cyl", 0.7, 1.6)


## A flame over a bowl, cut broad and shallow in the face of the march stone.
func _beacon_mark(at: Transform3D, front: Plane) -> void:
	var flame := [[0.0, 0.66], [0.1, 0.44], [0.13, 0.27], [0.08, 0.13], [0.0, 0.09]]
	for k in range(4, 0, -1):
		flame.append([-flame[k - 1][0] * 0.94, flame[k - 1][1] - 0.02 * (k - 1)])
	flame[flame.size() - 1] = flame[0]
	var bowl := [
		[-0.22, 0.14], [-0.17, 0.0], [-0.07, -0.08], [0.07, -0.08], [0.17, 0.0], [0.22, 0.14]
	]
	for line: Array in [flame, bowl]:
		for k in range(line.size() - 1):
			var p := Vector2(line[k][0], line[k][1])
			var q := Vector2(line[k + 1][0], line[k + 1][1])
			var side := (q - p).orthogonal().normalized() * 0.027
			var on := (q - p).normalized() * 0.012
			var four := []
			for c: Vector2 in [p - side - on, q - side + on, q + side + on, p + side - on]:
				var n := front.normal
				var z := (front.d - n.x * c.x - n.y * (c.y + 0.1)) / n.z + 0.006
				four.append(at * Vector3(c.x, c.y + 0.1, z))
			KIT.quad(
				st, four[0], four[1], four[2], four[3], Color(0.1, 0.09, 0.095, 0.1), at.basis.z
			)
