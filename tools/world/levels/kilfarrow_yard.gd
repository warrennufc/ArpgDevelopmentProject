extends "res://tools/world/levels/kilfarrow_buildings.gd"
## What stands and lies about in Kilfarrow (World & Levels tool, not shipped):
## the defences in the pasture, the market's stalls and carts, the well, the cross,
## and the pitches of the people who serve the town. Each prop in the layout's
## "kilfarrow" object is one [kind, x, y, yaw, size] entry. Original work.

const HOSPICE_YARD := preload("res://tools/world/levels/hospice_yard.gd")
const LINEN := Color(0.46, 0.43, 0.36, 0.0)
const DYES := [
	Color(0.115, 0.17, 0.3, 0.0),
	Color(0.36, 0.1, 0.075, 0.0),
	Color(0.43, 0.3, 0.09, 0.0),
	Color(0.4, 0.37, 0.3, 0.0),
	Color(0.19, 0.22, 0.12, 0.0)
]
const PEWTER := Color(0.27, 0.27, 0.28, 0.0)
const BRASS := Color(0.36, 0.25, 0.1, 0.0)
const CORE_SHADE := Color(0.2, 0.19, 0.185, 0.0)
const BREAD := Color(0.35, 0.21, 0.1, 0.0)
const ROOTS := Color(0.3, 0.2, 0.11, 0.0)
const KALE := Color(0.13, 0.19, 0.08, 0.0)
## Kinds the hero can bump into: half width, height, half depth.
const BUMPS := {
	"chevaux": Vector3(2.0, 1.2, 0.6),
	"pyre": Vector3(1.7, 1.2, 1.7),
	"gibbet": Vector3(0.25, 3.0, 0.25),
	"high_cross": Vector3(0.6, 3.0, 0.45),
	"broken_cart": Vector3(1.4, 1.0, 0.8),
	"lantern_post": Vector3(0.2, 2.4, 0.2),
	"sacks": Vector3(0.6, 0.6, 0.5),
	"fallen_merlon": Vector3(0.9, 0.7, 0.5),
	"turf_cart": Vector3(1.4, 1.3, 0.75),
	"casks": Vector3(0.7, 1.0, 0.7),
	"biers": Vector3(1.9, 0.7, 1.0),
	"bench": Vector3(0.9, 0.5, 0.25),
	"wax_bench": Vector3(1.1, 0.9, 0.4),
	"physic_bench": Vector3(1.1, 0.9, 0.4),
	"stall": Vector3(1.5, 1.0, 0.7),
	"well": Vector3(1.0, 1.0, 1.0),
	"bread_oven": Vector3(1.1, 1.7, 1.0),
	"cook_fire": Vector3(0.7, 0.5, 0.7),
	"lean_to": Vector3(1.8, 2.0, 0.3),
	"handcart": Vector3(1.1, 0.9, 0.6),
	"crates": Vector3(0.8, 1.0, 0.7),
	"turf_rick": Vector3(1.5, 1.5, 0.8),
	"timber_stack": Vector3(1.8, 1.1, 1.0),
	"sheep": Vector3(0.6, 0.9, 0.35),
	"stocks": Vector3(0.9, 1.3, 0.3),
	"cart_on_side": Vector3(1.3, 1.5, 0.6),
	"baskets": Vector3(0.5, 0.5, 0.5),
	"trough": Vector3(1.0, 0.6, 0.4),
	"cold_brazier": Vector3(0.4, 1.0, 0.4),
	"pony": Vector3(0.6, 1.5, 1.3),
	"hound": Vector3(0.3, 0.6, 0.6),
}


func prop(holder: Node, p: Array, i: int) -> void:
	var kind: String = p[0]
	begin(p[1], p[2], null, p[3])
	if kind == "stall":
		_stall(int(p[4]))
	elif float(p[4]) > 0.0:
		call("_p_" + kind, float(p[4]))
	else:
		call("_p_" + kind)
	var shape: BoxShape3D = null
	var lift := Transform3D()
	if BUMPS.has(kind):
		var s: Vector3 = BUMPS[kind]
		shape = slab(Vector3(s.x * 2.0, s.y, s.z * 2.0))
		lift.origin.y = s.y * 0.5
	finish(holder, "P%02d_%s" % [i, kind], shape, lift)


func landmark(holder: Node, l: Dictionary) -> void:
	begin(l["pos"][0], l["pos"][1])
	call("_lm_" + String(l["kind"]))
	var r: float = l.get("block", 0.0)
	finish(
		holder,
		"LM_" + String(l["id"]),
		b.call("_cyl", r, 1.6) if r > 0.0 else null,
		Transform3D(Basis(), Vector3(0, 0.8, 0))
	)


func post(x: float, z: float, tall: float, w := 0.12, col := GREY_OAK) -> void:
	KIT.beam(st, on_ground(x, z, -0.3), on_ground(x, z, tall), w, vary(col))


func bench_top(size: Vector3) -> void:
	box(Transform3D(), on_ground(0, 0, size.y), Vector3(size.x, 0.08, size.z), GREY_OAK)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			post(sx * size.x * 0.44, sz * size.z * 0.36, size.y, 0.1, OAK)


# --- the pasture ----------------------------------------------------------------


func _p_chevaux(long: float) -> void:
	## A trunk set with sharpened stakes, the nights' first line.
	var a := on_ground(-long * 0.5, 0, 0.55)
	var c := on_ground(long * 0.5, 0, 0.6)
	KIT.beam(st, a, c, 0.26, OAK)
	var n := int(long / 0.42)
	for k in range(n):
		var p := a.lerp(c, (k + 0.5) / n)
		var s := 1.0 if k % 2 else -1.0
		var dir := Vector3(rng.randf_range(-0.12, 0.12), 0.95, s * 0.6).normalized()
		var tip := p + dir * rng.randf_range(1.0, 1.3)
		KIT.beam(st, p - dir * 0.75, tip, 0.085, GREY_OAK * rng.randf_range(0.8, 1.2))
		KIT.beam(st, tip, tip + dir * 0.22, 0.045, LINEN)


func _p_pyre() -> void:
	## The dead are burnt outside the wall each dusk; this one is well alight.
	for k in range(26):
		var ang := TAU * k / 26.0 * 3.0 + rng.randf() * 0.3
		var r := rng.randf_range(0.9, 1.7)
		var p := on_ground(cos(ang) * r, sin(ang) * r, 0.05)
		var q := on_ground(-cos(ang) * 0.25, -sin(ang) * 0.25, rng.randf_range(0.8, 1.7))
		KIT.beam(st, p, q, rng.randf_range(0.1, 0.2), CHAR if k % 3 else OAK)
	for k in range(5):
		var z := -0.7 + k * 0.35
		KIT.beam(st, on_ground(-1.6, z, 0.32), on_ground(1.6, z, 0.36), 0.2, CHAR * 1.4)
	for k in range(42):
		var p := on_ground(
			rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(0.1, 0.5)
		)
		KIT.rock(glow(), p, Vector3(0.16, 0.09, 0.13), COAL * rng.randf_range(0.5, 1.1), rng)
	for k in range(20):
		var ang := rng.randf() * TAU
		var p := on_ground(cos(ang) * 2.0, sin(ang) * 2.0, 0.04)
		KIT.rock(st, p, Vector3(0.16, 0.08, 0.13), CHAR, rng)
	source("pyre", on_ground(0, 0, 0.35))


func _p_gibbet() -> void:
	post(0, 0, 4.0, 0.22, OAK)
	KIT.beam(st, on_ground(-0.2, 0, 3.8), on_ground(1.7, 0, 3.8), 0.18, OAK)
	KIT.beam(st, on_ground(0, 0, 2.9), on_ground(0.9, 0, 3.75), 0.13, OAK)
	var top := on_ground(1.45, 0, 3.7)
	KIT.beam(st, top, top - Vector3(0, 0.6, 0), 0.03, IRON)
	var c := top - Vector3(0, 0.6, 0)
	for k in range(6):
		var a := TAU * k / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		KIT.beam(st, c, c + out * 0.3 - Vector3(0, 0.35, 0), 0.03, IRON * 1.6)
		KIT.beam(
			st,
			c + out * 0.3 - Vector3(0, 0.35, 0),
			c + out * 0.26 - Vector3(0, 1.6, 0),
			0.03,
			IRON * 1.6
		)
	for h in [0.35, 0.95, 1.6]:
		KIT.prism(st, Transform3D(), c - Vector3(0, h, 0), 0.31, 0.31, 0.04, 6, IRON * 1.6, IRON)
	# What is left in it, and the crow that is not done.
	KIT.rock(st, c - Vector3(0, 1.2, 0), Vector3(0.17, 0.36, 0.15), LINEN * 0.45, rng)
	_crow(on_ground(0.5, 0, 3.92))


func _crow(at: Vector3) -> void:
	var black := Color(0.025, 0.026, 0.032, 0.0)
	KIT.beam(st, at + Vector3(-0.12, 0.08, 0), at + Vector3(0.14, 0.2, 0), 0.13, black)
	KIT.beam(st, at + Vector3(-0.12, 0.1, 0), at + Vector3(-0.32, 0.03, 0), 0.07, black)
	KIT.beam(st, at + Vector3(0.14, 0.22, 0), at + Vector3(0.21, 0.27, 0), 0.09, black)
	KIT.beam(st, at + Vector3(0.21, 0.27, 0), at + Vector3(0.31, 0.24, 0), 0.03, black)


func _p_high_cross() -> void:
	## Ringed, worn blank, leaning; older than the abbey.
	var t := Transform3D(Basis(Vector3.BACK, 0.07), on_ground(0, 0, 0.0))
	box(t, Vector3(0, 0.25, 0), Vector3(1.3, 0.7, 1.0), dim(DRESSED, 0.8))
	KIT.prism(st, t, Vector3(0, 0.6, 0), 0.38, 0.27, 2.4, 4, DRESSED, DRESSED)
	box(t, Vector3(0, 2.75, 0), Vector3(1.5, 0.36, 0.3), DRESSED)
	box(t, Vector3(0, 3.1, 0), Vector3(0.36, 0.8, 0.3), DRESSED)
	for k in range(16):
		var a := TAU * k / 16.0
		var c := TAU * (k + 1) / 16.0
		KIT.beam(
			st,
			t * Vector3(cos(a) * 0.55, 2.75 + sin(a) * 0.55, 0),
			t * Vector3(cos(c) * 0.55, 2.75 + sin(c) * 0.55, 0),
			0.15,
			dim(DRESSED, 0.9)
		)
	for k in range(4):
		KIT.prism(
			st, Transform3D(), on_ground(-0.8 + k * 0.35, 0.8), 0.03, 0.03, 0.12, 5, LINEN, LINEN
		)


func wheel(t: Transform3D, r: float) -> void:
	## A spoked cartwheel lying in the local x-y plane.
	for k in range(12):
		var a := TAU * k / 12.0
		var c := TAU * (k + 1) / 12.0
		var p := Vector3(cos(a), sin(a), 0) * r
		KIT.beam(st, t * p, t * (Vector3(cos(c), sin(c), 0) * r), 0.12, OAK)
		if k % 2 == 0:
			KIT.beam(st, t * Vector3.ZERO, t * (p * 0.94), 0.07, GREY_OAK)
	box(t, Vector3.ZERO, Vector3(0.22, 0.22, 0.26), OAK)


func cart(t: Transform3D, wheels := 2) -> void:
	for k in range(5):
		box(t, Vector3(0, 0, -0.44 + k * 0.22), Vector3(2.1, 0.06, 0.205), vary(GREY_OAK))
	for s in [-1.0, 1.0]:
		for h in [0.2, 0.42]:
			box(t, Vector3(0, h, s * 0.57), Vector3(2.1, 0.14, 0.05), vary(OAK, 0.3))
		for x in [-0.95, 0.0, 0.95]:
			box(t, Vector3(x, 0.24, s * 0.61), Vector3(0.08, 0.62, 0.06), OAK)
		KIT.beam(
			st, t * Vector3(-1.0, -0.06, s * 0.42), t * Vector3(2.5, -0.06, s * 0.36), 0.1, OAK
		)
		if wheels == 2 or s < 0.0:
			wheel(t * Transform3D(Basis(), Vector3(-0.1, -0.08, s * 0.78)), 0.62)
	box(t, Vector3(-1.05, 0.28, 0), Vector3(0.05, 0.5, 1.14), OAK)


func _p_broken_cart() -> void:
	## Down on one hub, its load spilt; nobody came back for it.
	cart(
		Transform3D(Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.BACK, 0.1), on_ground(0, 0, 0.5)), 1
	)
	wheel(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.08), on_ground(1.0, 1.7, 0.12)), 0.62)
	crate(on_ground(-0.6, 1.4), Vector3(0.6, 0.45, 0.5), 0.6)
	_sack(on_ground(0.1, 1.1))
	_sack(on_ground(-1.5, 0.9))


func _sack(at: Vector3, col := LINEN) -> void:
	var tone := vary(col * 0.75, 0.2)
	KIT.prism(st, Transform3D(), at, 0.24, 0.27, 0.28, 8, tone, tone)
	KIT.prism(st, Transform3D(), at + Vector3(0, 0.28, 0), 0.27, 0.09, 0.2, 8, tone, tone)
	KIT.prism(st, Transform3D(), at + Vector3(0, 0.47, 0), 0.06, 0.12, 0.1, 6, tone * 0.8, tone)


func _p_sacks() -> void:
	for q in [[-0.35, 0, 0], [0.22, 0.1, 0], [-0.05, 0.5, 0], [-0.06, 0.12, 0.42]]:
		_sack(on_ground(q[0], q[1], q[2]))


func _p_fallen_merlon() -> void:
	var t := Transform3D(Basis(Vector3.BACK, 0.35), on_ground(0, 0, 0.3))
	box(t, Vector3.ZERO, Vector3(1.6, 0.8, 0.7), Color(0.28, 0.27, 0.27, 1.0))
	for k in range(9):
		var p := on_ground(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.0, 1.0), 0.06)
		KIT.rock(st, p, Vector3(0.3, 0.2, 0.25), dim(DRESSED, 0.8), rng)


# --- the street ------------------------------------------------------------------


func _p_turf_cart() -> void:
	var t := Transform3D(Basis(Vector3.BACK, -0.06), on_ground(0, 0, 0.72))
	cart(t)
	for layer in range(4):
		for k in range(6 - layer):
			for z in range(3):
				var p := Vector3(
					(k - (5 - layer) * 0.5) * 0.32, 0.14 + layer * 0.19, (z - 1) * 0.34
				)
				var turn := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), p)
				box(
					t * turn,
					Vector3.ZERO,
					Vector3(0.27, 0.17, 0.32),
					TURF * rng.randf_range(0.8, 1.7)
				)


func _p_biers() -> void:
	## Three of the dead under linen on their boards, a candle at each head.
	for k in range(3):
		var z := -0.9 + k * 0.85
		var y := ground(0, z)
		box(Transform3D(), Vector3(0, y + 0.3, z), Vector3(2.1, 0.07, 0.62), GREY_OAK)
		for x in [-0.8, 0.8]:
			box(Transform3D(), Vector3(x, y + 0.13, z), Vector3(0.1, 0.34, 0.56), OAK)
		var tone := vary(LINEN, 0.12)
		# Feet, knees, chest, brow under one cloth.
		var spine := [
			[-0.98, 0.08],
			[-0.86, 0.26],
			[-0.4, 0.17],
			[0.15, 0.22],
			[0.5, 0.2],
			[0.72, 0.24],
			[0.92, 0.1]
		]
		for i in range(spine.size() - 1):
			for s in [-1.0, 1.0]:
				var a: Array = spine[i]
				var c: Array = spine[i + 1]
				KIT.quad(
					st,
					Vector3(a[0], y + 0.33 + a[1], z),
					Vector3(c[0], y + 0.33 + c[1], z),
					Vector3(c[0], y + 0.24, z + s * 0.36),
					Vector3(a[0], y + 0.24, z + s * 0.36),
					tone * rng.randf_range(0.86, 1.0),
					Vector3(0, 1, s)
				)
		_candle(Vector3(1.2, ground(1.2, z), z), true)


func _candle(at: Vector3, burning: bool) -> void:
	KIT.prism(st, Transform3D(), at, 0.035, 0.03, 0.17, 6, LINEN * 1.2, LINEN)
	if burning:
		KIT.cone(glow(), Transform3D(), at + Vector3(0, 0.17, 0), 0.028, 0.11, 5, PANE_HOT)
		source("candle", at + Vector3(0, 0.24, 0))


func _p_bench() -> void:
	box(Transform3D(), on_ground(0, 0, 0.44), Vector3(1.8, 0.09, 0.36), GREY_OAK)
	for x in [-0.66, 0.66]:
		box(Transform3D(), on_ground(x, 0, 0.2), Vector3(0.14, 0.42, 0.3), OAK)


func _p_wax_bench() -> void:
	## A chandler's dipping frame and moulds: tallow, wicks, not one light.
	bench_top(Vector3(2.0, 0.82, 0.6))
	KIT.prism(st, Transform3D(), on_ground(-0.6, 0, 0.86), 0.18, 0.2, 0.22, 10, IRON * 1.6, LINEN)
	for x in [0.0, 0.8]:
		KIT.beam(st, on_ground(x, 0, 0.86), on_ground(x, 0, 1.45), 0.05, OAK)
	KIT.beam(st, on_ground(-0.05, 0, 1.45), on_ground(0.85, 0, 1.45), 0.05, OAK)
	for k in range(6):
		var p := on_ground(0.1 + k * 0.12, 0, 1.42)
		KIT.beam(st, p, p - Vector3(0, 0.12, 0), 0.01, LINEN)
		KIT.beam(st, p - Vector3(0, 0.12, 0), p - Vector3(0, 0.4, 0), 0.04, LINEN * 1.15)


func _p_sign() -> void:
	## The chandlers' sign: three gilt candles, on an iron arm off the gable.
	var p := on_ground(-0.35, 0, 3.0)
	KIT.beam(st, p, p + Vector3(1.4, 0, 0), 0.06, IRON * 1.6)
	KIT.beam(st, p - Vector3(0, 0.6, 0), p + Vector3(0.9, 0, 0), 0.05, IRON * 1.6)
	var c := p + Vector3(0.9, -0.55, 0)
	box(Transform3D(), c, Vector3(0.8, 0.66, 0.07), Color(0.12, 0.05, 0.045, 0))
	for x in [-0.22, 0.0, 0.22]:
		for s in [-0.04, 0.04]:
			box(Transform3D(), c + Vector3(x, -0.05, s), Vector3(0.07, 0.34, 0.02), BRASS)
	for x in [-0.3, 0.3]:
		KIT.beam(st, c + Vector3(x, 0.33, 0), c + Vector3(x, 0.55, 0), 0.02, IRON)


func _p_physic_bench() -> void:
	bench_top(Vector3(2.0, 0.82, 0.7))
	for k in range(7):
		var p := on_ground(-0.85 + k * 0.28, 0.1 * (k % 2), 0.86)
		KIT.prism(st, Transform3D(), p, 0.07, 0.09, 0.14 + 0.05 * (k % 3), 8, CLAY, DARK)
	KIT.prism(st, Transform3D(), on_ground(0.5, -0.2, 0.86), 0.08, 0.13, 0.14, 9, DRESSED, DARK)
	for x in [-1.1, 1.1]:
		post(x, -0.4, 2.0, 0.09)
	KIT.beam(st, on_ground(-1.2, -0.4, 1.95), on_ground(1.2, -0.4, 1.95), 0.05, ROPE)
	for k in range(4):
		var p := on_ground(-0.8 + k * 0.5, -0.4, 1.93)
		KIT.cone(
			st,
			Transform3D(Basis(Vector3.RIGHT, PI), p),
			Vector3(0, -0.02, 0),
			0.1,
			0.4,
			6,
			STRAW * 0.6
		)


func _p_herb_beds() -> void:
	for q in [[-1.5, -0.9], [0.6, -0.9], [-1.5, 0.9], [0.6, 0.9]]:
		var c := on_ground(q[0], q[1], 0.08)
		box(Transform3D(), c, Vector3(1.8, 0.22, 1.2), Color(0.09, 0.065, 0.045, 0))
		for s in [-1.0, 1.0]:
			box(Transform3D(), c + Vector3(0, 0.05, s * 0.62), Vector3(1.9, 0.26, 0.06), GREY_OAK)
			box(Transform3D(), c + Vector3(s * 0.92, 0.05, 0), Vector3(0.06, 0.26, 1.2), GREY_OAK)
		for k in range(15):
			var p := c + Vector3(-0.75 + (k % 5) * 0.37, 0.13, -0.36 + (k / 5) * 0.36)
			var tone := KALE.lerp(STRAW * 0.7, rng.randf() * 0.6)
			for j in range(5):
				var a := TAU * j / 5.0 + k
				KIT.beam(st, p, p + Vector3(cos(a) * 0.13, 0.18, sin(a) * 0.13), 0.05, tone)


# --- the market --------------------------------------------------------------------


func awning(half: Vector2, low: float, high: float, col: Color, stripe: Color) -> void:
	## Cloth over a pole frame, sagging between the ropes, scalloped at the front.
	for q in [[-1, 1, low], [1, 1, low], [-1, -1, high], [1, -1, high]]:
		post(q[0] * half.x, q[1] * half.y, q[2] + 0.05, 0.09)
	var nx := 12
	var nz := 5
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / nx
		var v := float(j) / nz
		var sag := 0.17 * sin(PI * v) * (0.6 + 0.4 * sin(PI * u)) + 0.07 * sin(PI * u)
		return Vector3(
			lerpf(-half.x - 0.15, half.x + 0.15, u),
			ground(0, 0) + lerpf(high, low, v) - sag,
			lerpf(-half.y - 0.1, half.y + 0.3, v)
		)
	for i in range(nx):
		var tone := col if (i / 2) % 2 else stripe
		for j in range(nz):
			for s in [1.0, -1.0]:
				KIT.quad(
					st,
					at.call(i, j),
					at.call(i + 1, j),
					at.call(i + 1, j + 1),
					at.call(i, j + 1),
					tone * (1.0 if s > 0.0 else 0.6),
					Vector3(0, s, 0)
				)
		var p: Vector3 = at.call(i, nz)
		var q: Vector3 = at.call(i + 1, nz)
		for s in [1.0, -1.0]:
			KIT.quad(
				st,
				p,
				q,
				q - Vector3(0, 0.2, 0),
				p - Vector3(0, 0.2, 0),
				tone * 0.85,
				Vector3(0, 0, s)
			)


func _stall(kind: int) -> void:
	## 0 the mercer, 1 roots and greens, 3 pots and pewter. The front looks south.
	var dye: Color = [DYES[0], DYES[4], DYES[1], DYES[2]][kind]
	awning(Vector2(1.55, 0.95), 1.95, 2.55, dye, LINEN if kind != 1 else dye * 0.75)
	box(Transform3D(), on_ground(0, 0.35, 0.84), Vector3(3.0, 0.07, 1.0), GREY_OAK)
	box(Transform3D(), on_ground(0, 0.82, 0.46), Vector3(3.0, 0.72, 0.05), vary(OAK, 0.2))
	for x in [-1.35, 0.0, 1.35]:
		post(x, 0.1, 0.82, 0.1, OAK)
	match kind:
		0:
			for k in range(9):
				var x := -1.25 + k * 0.31
				var tone := vary(DYES[k % 5], 0.15)
				var h := 0.1 + 0.09 * (k % 3)
				box(Transform3D(), on_ground(x, 0.4, 0.88 + h * 0.5), Vector3(0.27, h, 0.62), tone)
				if k % 3 == 1:
					box(Transform3D(), on_ground(x, 0.86, 0.66), Vector3(0.27, 0.45, 0.03), tone)
			for k in range(4):
				var x := -1.2 + k * 0.8
				_hung_cloth(
					on_ground(x - 0.28, -0.75, 2.3), on_ground(x + 0.3, -0.75, 2.3), 1.1, DYES[k]
				)
		1:
			for k in range(5):
				var c := on_ground(-1.15 + k * 0.58, 0.4, 0.88)
				KIT.prism(st, Transform3D(), c, 0.2, 0.26, 0.16, 9, ROPE * 0.8, DARK)
				for j in range(9):
					var p := (
						c
						+ Vector3(rng.randf_range(-0.16, 0.16), 0.17, rng.randf_range(-0.16, 0.16))
					)
					var tone: Color = [ROOTS, KALE, BREAD, LINEN * 0.8, ROOTS][k]
					KIT.rock(st, p, Vector3(0.08, 0.07, 0.08), tone, rng)
		_:
			for k in range(11):
				var p := on_ground(-1.3 + k * 0.26, 0.25 + 0.25 * (k % 2), 0.88)
				var tone: Color = [PEWTER, CLAY, BRASS][k % 3]
				KIT.prism(st, Transform3D(), p, 0.07, 0.1, 0.12 + 0.05 * (k % 4), 9, tone, DARK)
			for k in range(5):
				var p := on_ground(-1.1 + k * 0.5, -0.7, 2.2)
				KIT.beam(st, p, p - Vector3(0, 0.25, 0), 0.02, ROPE)
				KIT.prism(
					st, Transform3D(), p - Vector3(0, 0.45, 0), 0.08, 0.13, 0.18, 9, PEWTER, DARK
				)
	lantern(on_ground(1.25, 0.9, 1.92), "stall_lantern")


func _p_well() -> void:
	for k in range(14):
		var a := TAU * k / 14.0
		var turn := Basis(Vector3.UP, -a)
		for layer in range(3):
			var tilt := Transform3D(
				turn, on_ground(cos(a) * 0.95, sin(a) * 0.95, 0.1 + layer * 0.27)
			)
			box(tilt, Vector3.ZERO, Vector3(0.34, 0.26, 0.42), vary(DRESSED, 0.18))
		var cap := Transform3D(turn, on_ground(cos(a) * 0.95, sin(a) * 0.95, 0.83))
		box(cap, Vector3.ZERO, Vector3(0.44, 0.13, 0.45), vary(dim(DRESSED, 1.1), 0.12))
	KIT.prism(
		st,
		Transform3D(),
		on_ground(0, 0, 0.0),
		0.8,
		0.8,
		0.35,
		12,
		DARK,
		Color(0.02, 0.025, 0.035, 0)
	)
	for x in [-1.05, 1.05]:
		post(x, 0, 2.2, 0.16, OAK)
	var y := ground(0, 0) + 1.7
	KIT.beam(st, Vector3(-1.2, y, 0), Vector3(1.45, y, 0), 0.17, GREY_OAK)
	KIT.beam(st, Vector3(1.45, y, 0), Vector3(1.45, y - 0.35, 0.15), 0.06, IRON * 1.6)
	KIT.beam(st, Vector3(0.1, y, 0), Vector3(0.1, y - 0.6, 0), 0.03, ROPE)
	KIT.prism(st, Transform3D(), Vector3(0.1, y - 0.9, 0), 0.13, 0.17, 0.3, 9, OAK, DARK)
	# A little shingled roof.
	for s in [-1.0, 1.0]:
		KIT.quad(
			st,
			Vector3(-1.35, y + 1.05, 0),
			Vector3(1.35, y + 1.05, 0),
			Vector3(1.35, y + 0.4, s * 0.85),
			Vector3(-1.35, y + 0.4, s * 0.85),
			SLATES,
			Vector3(0, 1, s)
		)


func _p_bread_oven() -> void:
	## Cold: a stone dome, a scoured pot, no smoke.
	KIT.prism(st, Transform3D(), on_ground(0, 0, -0.2), 1.15, 1.1, 0.95, 12, WALL, DRESSED)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.72), 1.0, 0.8, 0.5, 12, CLAY * 0.8, CLAY)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 1.22), 0.8, 0.25, 0.36, 12, CLAY * 0.8, CLAY)
	box(Transform3D(), on_ground(0, 0.98, 1.0), Vector3(0.62, 0.46, 0.2), DARK)
	box(Transform3D(), on_ground(0, 1.0, 1.28), Vector3(0.9, 0.16, 0.24), DRESSED)
	KIT.prism(st, Transform3D(), on_ground(1.6, 0.7), 0.24, 0.3, 0.42, 10, IRON * 1.7, DARK)
	KIT.beam(st, on_ground(-1.35, 0.7), on_ground(-1.0, 0.1, 1.9), 0.05, GREY_OAK)


func _p_cook_fire() -> void:
	for k in range(11):
		var a := TAU * k / 11.0
		KIT.rock(
			st,
			on_ground(cos(a) * 0.72, sin(a) * 0.72, 0.06),
			Vector3(0.2, 0.15, 0.17),
			DRESSED,
			rng
		)
	for k in range(7):
		var a := TAU * k / 7.0
		KIT.beam(
			st,
			on_ground(cos(a) * 0.6, sin(a) * 0.6, 0.05),
			on_ground(-cos(a) * 0.1, 0, 0.4),
			0.1,
			CHAR
		)
	for k in range(14):
		var p := on_ground(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35), 0.1)
		KIT.rock(glow(), p, Vector3(0.12, 0.07, 0.1), COAL * rng.randf_range(0.6, 1.1), rng)
	var top := on_ground(0, -0.1, 2.0)
	for k in range(3):
		var a := TAU * k / 3.0 + 0.6
		KIT.beam(st, on_ground(cos(a) * 1.05, sin(a) * 1.05), top, 0.07, GREY_OAK)
	KIT.beam(st, top, top - Vector3(0, 0.8, 0), 0.02, IRON)
	KIT.prism(
		st, Transform3D(), top - Vector3(0, 1.2, 0), 0.24, 0.32, 0.4, 12, IRON * 1.6, BREAD * 0.5
	)
	source("cook_fire", on_ground(0, 0, 0.15))


func _p_lean_to() -> void:
	## Where the refugees sleep: sailcloth off a rick, straw, a child's things.
	awning(Vector2(1.9, 1.1), 1.5, 2.2, LINEN * 0.62, LINEN * 0.55)
	for k in range(4):
		var p := on_ground(-1.3 + k * 0.85, 0.0, 0.07)
		box(
			Transform3D(Basis(Vector3.UP, 0.1 * k), p),
			Vector3(),
			Vector3(0.7, 0.16, 1.6),
			STRAW * 0.7
		)
		var tone: Color = DYES[(k + 1) % 5] * 0.8
		box(
			Transform3D(Basis(Vector3.UP, 0.1 * k), p + Vector3(0, 0.12, 0.1)),
			Vector3(),
			Vector3(0.66, 0.1, 1.1),
			tone
		)
	_sack(on_ground(1.6, 0.9))


func _p_handcart() -> void:
	cart(Transform3D(Basis(Vector3.BACK, -0.12), on_ground(0, 0, 0.66)))
	var t := Transform3D(Basis(Vector3.BACK, -0.12), on_ground(0, 0, 0.66))
	for k in range(5):
		var p := t * Vector3(-0.7 + k * 0.32, 0.03, rng.randf_range(-0.25, 0.25))
		_sack(p, [LINEN, ROPE, LINEN * 0.8][k % 3])


## A pack pony waiting at the farrier's, looking along local -z.
func _p_pony() -> void:
	_beast("_y_pony")


func _p_hound() -> void:
	_beast("_y_hound")


## One of the animals that the towns share (hospice_yard.gd).
func _beast(kind: String) -> void:
	var yard: RefCounted = HOSPICE_YARD.new(d, {})
	yard.set("st", st)
	yard.set("rng", rng)
	yard.call(kind, Transform3D(Basis(), on_ground(0, 0)))


func _p_crates() -> void:
	crate(on_ground(-0.35, 0), Vector3(0.8, 0.6, 0.65), 0.1)
	crate(on_ground(0.5, 0.2), Vector3(0.6, 0.5, 0.55), -0.3)
	crate(on_ground(-0.3, 0.02, 0.6), Vector3(0.55, 0.42, 0.5), 0.5)


func _p_stocks() -> void:
	for x in [-0.8, 0.8]:
		post(x, 0, 1.25, 0.16, OAK)
	box(Transform3D(), on_ground(0, 0, 0.72), Vector3(1.6, 0.3, 0.1), GREY_OAK)
	box(Transform3D(), on_ground(0, 0, 1.04), Vector3(1.6, 0.3, 0.1), GREY_OAK)
	for x in [-0.45, 0.0, 0.45]:
		for s in [-0.055, 0.055]:
			box(Transform3D(), on_ground(x, s, 0.88), Vector3(0.16, 0.16, 0.02), DARK)
	box(Transform3D(), on_ground(0, -0.6, 0.4), Vector3(1.5, 0.08, 0.3), OAK)


func _p_cart_on_side() -> void:
	## Turned over against the alms gate, wheels in the air.
	var t := Transform3D(Basis(Vector3.RIGHT, 1.42), on_ground(0, 0, 0.72))
	cart(t)
	KIT.beam(st, on_ground(-0.8, 1.4), on_ground(-0.6, 0.3, 1.3), 0.13, GREY_OAK)


func _p_cold_brazier() -> void:
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(
			st,
			on_ground(cos(a) * 0.4, sin(a) * 0.4),
			on_ground(cos(a) * 0.2, sin(a) * 0.2, 0.75),
			0.05,
			IRON * 1.6
		)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.65), 0.22, 0.4, 0.35, 8, IRON * 1.6, CHAR)
	for k in range(4):
		KIT.beam(
			st, on_ground(0.7 + k * 0.14, -0.4, 0.1), on_ground(0.7 + k * 0.14, 0.4, 0.1), 0.12, OAK
		)


func _p_gutter() -> void:
	## The street's kennel: two loose rows of setts, tipped inward, winding down to a
	## barred drain in the town wall. The rain between them is the ground's own
	## (dress_kilfarrow._gathers), so it mirrors the lamps like any puddle.
	var here := Vector2(xf.origin.x, -xf.origin.z)
	var line := Curve2D.new()
	for p in b.z["kilfarrow"]["gutter"]:
		line.add_point(Vector2(p[0] - here.x, here.y - p[1]))
	for i in range(1, line.point_count - 1):
		var lean := (line.get_point_position(i + 1) - line.get_point_position(i - 1)) * 0.17
		line.set_point_in(i, -lean)
		line.set_point_out(i, lean)
	var long := line.get_baked_length()
	for side: float in [-1.0, 1.0]:
		var at := 0.0
		while at < long - 0.3:
			var size := Vector3(rng.randf_range(0.2, 0.52), 0.12, rng.randf_range(0.17, 0.29))
			var mid := at + size.x * 0.5
			at += size.x + 0.012
			if rng.randf() < 0.07:
				continue
			var c := line.sample_baked(mid)
			var along := (
				(line.sample_baked(mid + 0.15) - line.sample_baked(mid - 0.15)).normalized()
			)
			var out := Vector2(-along.y, along.x) * side
			c += out * (0.36 + rng.randf_range(-0.035, 0.035))
			var ahead := c + along * 0.3
			var fall := ground(ahead.x, ahead.y) - ground(c.x, c.y)
			var t := Transform3D(
				(
					Basis(Vector3.UP, -along.angle() + rng.randf_range(-0.07, 0.07))
					* Basis(Vector3.BACK, atan2(fall, 0.3))
					* Basis(Vector3.RIGHT, side * -0.17 + rng.randf_range(-0.05, 0.05))
				),
				on_ground(c.x, c.y, -0.024 + rng.randf_range(-0.022, 0.018))
			)
			_sett(t, size, vary(dim(DRESSED, 0.56), 0.34))
	# Where it leaves: a barred mouth under two stones in the foot of the wall.
	var mouth := line.sample_baked(long)
	var t := Transform3D(Basis(), on_ground(mouth.x, mouth.y, 0.0))
	box(t, Vector3(0, 0.18, -0.12), Vector3(0.62, 0.42, 0.1), NIGHT)
	for x: float in [-0.44, 0.44]:
		box(t, Vector3(x, 0.2, 0), Vector3(0.3, 0.5, 0.34), vary(DRESSED, 0.15))
	box(t, Vector3(0, 0.5, 0), Vector3(1.3, 0.24, 0.36), vary(DRESSED, 0.1))
	for k in range(4):
		box(t, Vector3(-0.21 + k * 0.14, 0.2, 0.05), Vector3(0.035, 0.42, 0.035), IRON)


func _p_flags(long: float) -> void:
	## Worn flagstones before the doors, two or three deep.
	var x := -long * 0.5
	while x < long * 0.5:
		var w := rng.randf_range(0.6, 1.05)
		var z := -0.95
		while z < 0.9:
			var deep := rng.randf_range(0.5, 0.85)
			var fall := ground(x + w, z) - ground(x, z)
			var turn := (
				Basis(Vector3.BACK, atan2(fall, w))
				* Basis(Vector3.UP, rng.randf_range(-0.04, 0.04))
			)
			if rng.randf() < 0.9:
				var at := Transform3D(turn, on_ground(x + w * 0.5, z + deep * 0.5, -0.02))
				box(
					at,
					Vector3(),
					Vector3(w - 0.05, 0.14, deep - 0.05),
					vary(dim(DRESSED, 0.5), 0.25)
				)
			z += deep
		x += w


func _p_straw(size: float) -> void:
	## Trodden straw, thrown down where the beasts were stood.
	for k in range(int(size * size * 70.0)):
		var a := rng.randf() * TAU
		var r := rng.randf() * size
		var p := on_ground(cos(a) * r, sin(a) * r * 0.7, 0.02 + rng.randf() * 0.04)
		var dir := Vector3(cos(a * 7.0), 0.05, sin(a * 7.0)) * rng.randf_range(0.12, 0.3)
		var side := Vector3(-dir.z, 0, dir.x).normalized() * 0.014
		KIT.quad(
			st,
			p - side,
			p + side,
			p + dir + side,
			p + dir - side,
			vary(STRAW * 0.8, 0.35),
			Vector3.UP
		)


func _p_hens() -> void:
	for k in range(5):
		var p := on_ground(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.9, 0.9))
		var a := rng.randf() * TAU
		var f := Vector3(cos(a), 0, sin(a))
		var tone: Color = [
			Color(0.2, 0.1, 0.05, 0), Color(0.33, 0.3, 0.25, 0), Color(0.06, 0.055, 0.06, 0)
		][k % 3]
		KIT.beam(st, p + f * 0.02, p + Vector3(0, 0.14, 0), 0.02, BRASS)
		KIT.beam(
			st, p + Vector3(0, 0.2, 0) - f * 0.13, p + Vector3(0, 0.21, 0) + f * 0.12, 0.17, tone
		)
		KIT.beam(
			st,
			p + Vector3(0, 0.22, 0) - f * 0.12,
			p + Vector3(0, 0.36, 0) - f * 0.24,
			0.09,
			tone * 0.8
		)
		var head := p + Vector3(0, 0.12 if k % 2 else 0.36, 0) + f * 0.2
		KIT.beam(st, p + Vector3(0, 0.22, 0) + f * 0.1, head, 0.07, tone)
		KIT.beam(st, head, head + Vector3(0, 0.06, 0), 0.04, Color(0.4, 0.05, 0.04, 0))


func _p_baskets() -> void:
	for q in [[-0.4, 0.0], [0.25, 0.25], [0.1, -0.4]]:
		var p := on_ground(q[0], q[1])
		KIT.prism(st, Transform3D(), p, 0.22, 0.31, 0.32, 10, vary(ROPE * 0.85), DARK)
		KIT.prism(st, Transform3D(), p + Vector3(0, 0.3, 0), 0.33, 0.33, 0.05, 10, ROPE, ROPE)
		for k in range(8):
			var o := Vector3(rng.randf_range(-0.2, 0.2), 0.36, rng.randf_range(-0.2, 0.2))
			KIT.rock(
				st,
				p + o,
				Vector3(0.1, 0.08, 0.1),
				[ROOTS, KALE, TURF * 1.5][int(q[0] > 0) + int(q[1] < 0)],
				rng
			)


func _p_trough() -> void:
	box(Transform3D(), on_ground(0, 0, 0.25), Vector3(2.0, 0.5, 0.75), DRESSED)
	box(Transform3D(), on_ground(0, 0, 0.5), Vector3(1.7, 0.02, 0.5), Color(0.03, 0.036, 0.048, 0))


# --- landmarks ----------------------------------------------------------------------


func _lm_market_cross() -> void:
	## Octagonal steps, a clustered shaft, a lantern head with worn figures.
	for k in range(4):
		KIT.prism(
			st,
			Transform3D(),
			on_ground(0, 0, -0.25 + k * 0.27),
			1.75 - k * 0.36,
			1.75 - k * 0.36,
			0.28,
			8,
			dim(DRESSED, 0.8 + 0.07 * k),
			dim(DRESSED, 0.85 + 0.07 * k)
		)
	var y := ground(0, 0) + 0.85
	box(Transform3D(), Vector3(0, y + 0.25, 0), Vector3(0.66, 0.5, 0.66), DRESSED)
	KIT.prism(st, Transform3D(), Vector3(0, y + 0.5, 0), 0.22, 0.17, 2.7, 8, DRESSED, DRESSED)
	KIT.prism(st, Transform3D(), Vector3(0, y + 3.2, 0), 0.18, 0.4, 0.26, 8, DRESSED, DRESSED)
	box(Transform3D(), Vector3(0, y + 3.8, 0), Vector3(0.56, 0.7, 0.42), DRESSED)
	for out: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		box(
			frame(Vector3(0, y + 3.8, 0) + out * 0.25, out),
			Vector3(),
			Vector3(0.24, 0.5, 0.06),
			CORE_SHADE
		)
	KIT.cone(st, Transform3D(), Vector3(0, y + 4.15, 0), 0.45, 0.5, 4, DRESSED)
	box(Transform3D(), Vector3(0, y + 4.8, 0), Vector3(0.12, 0.5, 0.1), DRESSED)
	box(Transform3D(), Vector3(0, y + 4.86, 0), Vector3(0.36, 0.11, 0.1), DRESSED)
	for k in range(9):
		var a := -0.4 + k * 0.34
		_candle(Vector3(cos(a) * 1.6, ground(0, 0) + 0.03, sin(a) * 1.6), k == 4)


func _lm_parish_chest() -> void:
	var t := Transform3D(Basis(Vector3.UP, 0.5), on_ground(0, 0))
	box(t, Vector3(0, 0.38, 0), Vector3(1.35, 0.62, 0.7), OAK)
	KIT.prism(
		st,
		Transform3D(t.basis * Basis(Vector3.BACK, PI * 0.5), t * Vector3(0.675, 0.66, 0)),
		Vector3.ZERO,
		0.35,
		0.35,
		1.35,
		10,
		OAK,
		OAK
	)
	for x in [-0.55, -0.2, 0.2, 0.55]:
		box(t, Vector3(x, 0.52, 0), Vector3(0.08, 1.04, 0.75), IRON * 1.9)
	for x in [-0.35, 0.0, 0.35]:
		box(t, Vector3(x, 0.62, 0.38), Vector3(0.16, 0.2, 0.05), BRASS)
	# Chained to the cross.
	var prev := t * Vector3(-0.68, 0.5, 0)
	for k in range(1, 9):
		var u := k / 8.0
		var p := (t * Vector3(-0.68, 0.5, 0)).lerp(on_ground(-1.6, -0.45, 0.4), u)
		p.y -= 0.35 * sin(PI * u)
		KIT.beam(st, prev, p, 0.055, IRON * 2.0)
		prev = p


func _lm_forge() -> void:
	## A farrier's hearth under a slate lean-to, open to the market.
	for x in [-1.9, 1.9]:
		post(x, 1.3, 2.35, 0.18, OAK)
		post(x, -1.3, 3.0, 0.18, OAK)
	KIT.beam(st, on_ground(-2.0, 1.3, 2.3), on_ground(2.0, 1.3, 2.3), 0.16, OAK)
	var lo := ground(0, 0) + 2.42
	KIT.quad(
		st,
		Vector3(-2.3, lo + 0.75, -1.6),
		Vector3(2.3, lo + 0.75, -1.6),
		Vector3(2.3, lo + 0.12, 0.5),
		Vector3(-2.3, lo + 0.12, 0.5),
		SLATES,
		Vector3.UP
	)
	KIT.quad(
		st,
		Vector3(-2.3, lo + 0.62, -1.6),
		Vector3(2.3, lo + 0.62, -1.6),
		Vector3(2.3, lo, 0.5),
		Vector3(-2.3, lo, 0.5),
		OAK * 0.6,
		Vector3.DOWN
	)
	box(Transform3D(), on_ground(-0.5, -0.5, 0.4), Vector3(1.6, 0.9, 1.1), WALL)
	box(Transform3D(), on_ground(-0.5, -1.15, 1.5), Vector3(1.7, 3.0, 0.4), WALL)
	for k in range(20):
		var p := on_ground(
			-0.5 + rng.randf_range(-0.55, 0.55), -0.45 + rng.randf_range(-0.35, 0.35), 0.88
		)
		KIT.rock(glow(), p, Vector3(0.13, 0.07, 0.11), COAL * rng.randf_range(0.6, 1.1), rng)
	source("forge", on_ground(-0.5, -0.4, 0.95))
	KIT.prism(st, Transform3D(), on_ground(1.0, 0.7), 0.28, 0.25, 0.55, 9, OAK, GREY_OAK)
	box(Transform3D(), on_ground(1.0, 0.7, 0.66), Vector3(0.28, 0.2, 0.2), IRON * 1.5)
	box(Transform3D(), on_ground(1.05, 0.7, 0.81), Vector3(0.66, 0.13, 0.22), IRON * 2.2)
	KIT.prism(
		st, Transform3D(), on_ground(-1.4, 0.9), 0.3, 0.34, 0.5, 10, OAK, Color(0.03, 0.04, 0.05, 0)
	)
	for k in range(6):
		var p := on_ground(-1.85, 1.3, 1.9) + Vector3(0.12 + k * 0.17, 0.35, 0.02)
		KIT.beam(st, p, p + Vector3(0, -0.2, 0.05), 0.045, IRON * 2.0)


func _lm_rag_hawthorn() -> void:
	## An old thorn bent by the wind, bare, its twigs hung with rags of vows.
	var tips := []
	_bough(on_ground(0, 0, -0.2), Vector3(0.25, 1.0, 0.05), 1.7, 0.2, 5, tips)
	for p: Vector3 in tips:
		if rng.randf() > 0.62:
			continue
		var tone := vary(DYES[rng.randi_range(0, 4)] * 1.15, 0.2)
		var drop := rng.randf_range(0.28, 0.6)
		var side := Vector3(rng.randf_range(0.03, 0.06), 0, rng.randf_range(-0.03, 0.03))
		var end := p + Vector3(rng.randf_range(-0.06, 0.14), -drop, rng.randf_range(-0.06, 0.06))
		for s in [1.0, -1.0]:
			KIT.quad(
				st, p - side, p + side, end + side * 1.3, end - side * 1.3, tone, Vector3(0, 0.3, s)
			)
	for k in range(8):
		var a := TAU * k / 8.0
		var p := on_ground(cos(a) * 1.0, sin(a) * 1.0, 0.05)
		KIT.rock(st, p, Vector3(0.24, 0.17, 0.2), dim(DRESSED, 0.9), rng)
	for k in range(4):
		_candle(on_ground(0.5 + k * 0.2, 0.95 - k * 0.12), k % 2 == 0)


func _bough(from: Vector3, dir: Vector3, long: float, w: float, depth: int, tips: Array) -> void:
	var mid := from + dir.normalized() * long * 0.5
	mid += Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)) * long
	var end := mid + (dir.normalized() + Vector3(0.18, -0.06, 0)).normalized() * long * 0.5
	var bark := Color(0.13, 0.115, 0.1, 0.0)
	KIT.beam(st, from, mid, w, bark)
	KIT.beam(st, mid, end, w * 0.8, bark)
	if depth <= 2:
		tips.append(end)
		tips.append(mid)
	if depth == 0:
		return
	for k in range(3 if depth > 3 else 2):
		var turn := Vector3(
			rng.randf_range(-1, 1), rng.randf_range(-0.15, 0.7), rng.randf_range(-1, 1)
		)
		_bough(
			end,
			dir.normalized() * 0.7 + turn,
			long * rng.randf_range(0.6, 0.8),
			w * 0.58,
			depth - 1,
			tips
		)
