extends "res://tools/world/levels/hospice_yard.gd"
## What the people who fled Rathsolas left along the road to its gate (World & Levels
## tool, not shipped): the city's gallows, the cart that lost its wheel, the shrouded dead,
## the burnt cabins of the suburb outside the wall, and dropped baggage on the verge. It
## adds to and replaces landmarks of city_landmarks.gd for dress_rathsolas.gd; cabins come
## from the layout's city "approach" block.
##
## References: the "Irishtown" cabins outside medieval Irish town walls (clay walls on a
## stone footing, cruck couples, sod and straw roofs), burnt in every siege; town gallows
## on a mound beside the main road; the Irish block-and-spoke cart; the Rathsolas approach
## concept pack. Original work.

const CATHEDRAL := preload("res://tools/world/levels/city_cathedral.gd")
const GRAVEYARD := preload("res://tools/world/levels/city_graveyard.gd")
const BELL_TOWER := preload("res://tools/world/levels/city_bell_tower.gd")
const ALCHEMISTS := preload("res://tools/world/levels/city_alchemists.gd")
const ASH_STRAW := Color(0.13, 0.11, 0.085, 0.0)
const COB := Color(0.36, 0.3, 0.235, 0.5)
const SHROUD := Color(0.43, 0.4, 0.34, 0.0)
const ROPE := Color(0.36, 0.29, 0.18, 0.0)
const RAVEN := Color(0.022, 0.022, 0.028, 0.0)
const DYED := [
	Color(0.3, 0.15, 0.11, 0.0),
	Color(0.16, 0.18, 0.23, 0.0),
	Color(0.35, 0.29, 0.17, 0.0),
	Color(0.36, 0.31, 0.23, 0.0),
]


func build_all(props: Node) -> void:
	super(props)
	var field: Dictionary = d.get("city").get("approach", {})
	rng.seed = int(b.z["seed"]) + 710
	var cabins: Array = field.get("cabins", [])
	for i in range(cabins.size()):
		var c: Array = cabins[i]
		_begin(Vector2(c[0], c[1]))
		_cabin(c[2], Vector2(c[3], c[4]))
		_end(props, "cabin_%d" % i, 0.0)
	var dropped: Array = field.get("dropped", [])
	for i in range(dropped.size()):
		_begin(Vector2(dropped[i][0], dropped[i][1]))
		_baggage(float(dropped[i][2]))
		_end(props, "dropped_%d" % i, 0.0)


# --- pieces ---------------------------------------------------------------------


func _wheel(xf: Transform3D, r: float, whole := true) -> void:
	## A spoked wheel in xf's XY plane, its hub at the origin.
	var felloes := 14
	for k in range(felloes):
		if not whole and k in [3, 4]:
			continue
		var a0 := TAU * k / felloes
		var a1 := TAU * (k + 1.06) / felloes
		var p0 := xf * Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := xf * Vector3(cos(a1) * r, sin(a1) * r, 0)
		KIT.beam(st, p0, p1, 0.1, TIMBER * (0.9 + 0.3 * (k % 2)))
	for k in range(8):
		if not whole and k == 2:
			continue
		var a := TAU * (k + 0.5) / 8.0
		KIT.beam(st, xf.origin, xf * Vector3(cos(a) * r, sin(a) * r, 0), 0.055, TIMBER * 1.25)
	var hub := Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5), xf.origin)
	KIT.prism(st, hub, Vector3(0, -0.14, 0), 0.12, 0.09, 0.28, 8, TIMBER * 0.8, IRON)


func _raven(at: Vector3, yaw: float) -> void:
	var soft := _soft(Transform3D(Basis(Vector3.UP, yaw), at))
	var rows := [
		[Vector3(0, 0.06, 0.27), 0.05, 0.012],
		[Vector3(0, 0.1, 0.12), 0.055, 0.045],
		[Vector3(0, 0.15, -0.02), 0.085, 0.08],
		[Vector3(0, 0.21, -0.12), 0.05, 0.05],
		[Vector3(0, 0.26, -0.16), 0.05, 0.05],
		[Vector3(0, 0.255, -0.27), 0.008, 0.01],
	]
	soft.call("_tube", rows, RAVEN, {"sides": 7, "sub": 1})


func _hanged(top: Vector3, drop: float, yaw: float, cloth: Color) -> void:
	## One of the dead left hanging, sewn into sacking: no face, no hands.
	KIT.beam(st, top, top - Vector3.UP * drop, 0.035, ROPE)
	var neck := top - Vector3.UP * drop
	var soft := _soft(Transform3D(Basis(Vector3.UP, yaw), neck - Vector3.UP * 1.62))
	(
		soft
		. call(
			"_tube",
			[
				[Vector3(0.02, -0.05, 0.03), 0.05, 0.04],
				[Vector3(0.02, 0.02, 0.02), 0.115, 0.09],
				[Vector3(0, 0.45, 0.0), 0.135, 0.11],
				[Vector3(0, 0.85, 0), 0.165, 0.13],
				[Vector3(0, 1.22, 0), 0.205, 0.13],
				[Vector3(0, 1.38, 0.0), 0.15, 0.11],
				[Vector3(0.0, 1.45, 0.01), 0.075, 0.07],
				[Vector3(0.05, 1.56, 0.04), 0.105, 0.11],
				[Vector3(0.08, 1.68, 0.05), 0.075, 0.08],
				[Vector3(0.09, 1.72, 0.05), 0.02, 0.02],
			],
			cloth,
			{"flat": true, "fold": 0.06, "beat": 5.0, "sides": 11}
		)
	)
	for h: float in [0.42, 0.95]:
		var tie := Transform3D(Basis(Vector3.UP, yaw), neck + Vector3.UP * (h - 1.62))
		KIT.prism(st, tie, Vector3.ZERO, 0.152 + h * 0.03, 0.152 + h * 0.03, 0.04, 9, ROPE, ROPE)


func _shrouded(xf: Transform3D, length: float, cloth: Color) -> void:
	## One of the dead laid out in linen, head toward -Z.
	var k := length / 1.75
	var rows := [
		[Vector3(0, 0.12, 0.92) * k, 0.03, 0.05],
		[Vector3(0, 0.15, 0.84) * k, 0.12 * k, 0.12 * k],
		[Vector3(0.01, 0.1, 0.6) * k, 0.11 * k, 0.085 * k],
		[Vector3(0.0, 0.12, 0.1) * k, 0.18 * k, 0.11 * k],
		[Vector3(0, 0.14, -0.3) * k, 0.22 * k, 0.13 * k],
		[Vector3(0, 0.13, -0.5) * k, 0.17 * k, 0.1 * k],
		[Vector3(0, 0.12, -0.6) * k, 0.085 * k, 0.08 * k],
		[Vector3(0, 0.14, -0.74) * k, 0.105 * k, 0.11 * k],
		[Vector3(0, 0.12, -0.87) * k, 0.03, 0.04],
	]
	_soft(xf).call("_tube", rows, cloth, {"fold": 0.055, "beat": 5.0, "sides": 14})
	for z: float in [0.55, 0.12, -0.32]:
		var c := Vector3(0, 0.12, z) * k
		var w := (0.13 if z > 0.3 else 0.215) * k
		var arch := []
		for j in range(6):
			var a := PI * j / 5.0
			arch.append(xf * (c + Vector3(cos(a) * w, sin(a) * 0.135 * k, 0)))
		for j in range(5):
			KIT.beam(st, arch[j], arch[j + 1], 0.03, ROPE * 0.8)


func _baggage(reach: float) -> void:
	## What was let fall: sacks, a chest burst open, a cask, a stool, a child's bundle.
	for k in range(rng.randi_range(3, 5)):
		var a := rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * reach * sqrt(rng.randf())
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), gp(p.x, p.y))
		var dyed: Color = DYED[rng.randi() % DYED.size()]
		match rng.randi() % 9 if k > 0 else 0:
			0, 1, 5:
				sack(_soft(xf), rng.randf_range(0.2, 0.28), dyed)
			2, 7:
				_chest(xf, dyed)
			8:
				_bundle(xf, dyed)
			3:
				_y_casks(xf)
			4:
				var on_side := xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.25, 0))
				KIT.prism(
					st, on_side, Vector3(0, -0.3, 0), 0.21, 0.26, 0.3, 11, TIMBER * 1.4, TIMBER
				)
				KIT.prism(st, on_side, Vector3(0, 0, 0), 0.26, 0.21, 0.3, 11, TIMBER * 1.3, CHAR)
				for h: float in [-0.22, 0.18]:
					KIT.prism(st, on_side, Vector3(0, h, 0), 0.262, 0.262, 0.045, 11, IRON, IRON)
			5:
				_wheel(
					xf * Transform3D(Basis(Vector3.RIGHT, -1.42), Vector3(0, 0.1, 0)), 0.5, false
				)


func _bundle(xf: Transform3D, cloth: Color) -> void:
	## A blanket roll somebody dropped, half come undone.
	var roll := [
		[Vector3(0, 0.14, 0.42), 0.05, 0.05],
		[Vector3(0, 0.15, 0.36), 0.15, 0.14],
		[Vector3(0.02, 0.15, 0.0), 0.17, 0.15],
		[Vector3(0, 0.15, -0.36), 0.15, 0.14],
		[Vector3(0, 0.14, -0.42), 0.05, 0.05],
	]
	_soft(xf).call("_tube", roll, cloth, {"fold": 0.05, "beat": 4.0, "sides": 11})
	var loose := [
		[Vector3(0.1, 0.12, 0.0), 0.05, 0.34],
		[Vector3(0.35, 0.035, 0.03), 0.03, 0.36],
		[Vector3(0.75, 0.025, 0.1), 0.02, 0.3],
	]
	for i in range(2):
		var p: Array = loose[i]
		var q: Array = loose[i + 1]
		var tone := cloth * rng.randf_range(0.8, 1.0)
		var a := xf * ((p[0] as Vector3) + Vector3(0, 0, p[2]))
		var c := xf * ((p[0] as Vector3) - Vector3(0, 0, p[2]))
		var e := xf * ((q[0] as Vector3) - Vector3(0, 0, q[2]))
		var g := xf * ((q[0] as Vector3) + Vector3(0, 0, q[2]))
		KIT.quad(st, a, c, e, g, tone, Vector3.UP)


func _chest(xf: Transform3D, spill: Color) -> void:
	var wood := TIMBER * 1.3
	KIT.box(st, xf, Vector3(0, 0.2, -0.2), Vector3(0.86, 0.4, 0.05), wood)
	KIT.box(st, xf, Vector3(0, 0.2, 0.2), Vector3(0.86, 0.4, 0.05), wood)
	for x: float in [-0.41, 0.41]:
		KIT.box(st, xf, Vector3(x, 0.2, 0), Vector3(0.05, 0.4, 0.4), wood * 0.85)
	KIT.box(st, xf, Vector3(0, 0.05, 0), Vector3(0.8, 0.04, 0.36), CHAR)
	var lid := xf * Transform3D(Basis(Vector3.RIGHT, -1.9), Vector3(0, 0.4, -0.22))
	KIT.box(st, lid, Vector3(0, 0, 0.22), Vector3(0.88, 0.05, 0.44), wood * 1.1)
	for x: float in [-0.28, 0.28]:
		KIT.box(st, xf, Vector3(x, 0.2, 0.0), Vector3(0.05, 0.42, 0.46), IRON)
	var cloth := [
		[Vector3(-0.1, 0.3, 0.02), 0.2, 0.13],
		[Vector3(0.05, 0.42, 0.18), 0.2, 0.08],
		[Vector3(0.1, 0.22, 0.34), 0.18, 0.05],
		[Vector3(0.16, 0.04, 0.6), 0.24, 0.035],
		[Vector3(0.2, 0.03, 0.8), 0.1, 0.02],
	]
	_soft(xf).call("_tube", cloth, spill, {"fold": 0.12, "beat": 5.0, "sides": 11})


# --- landmarks --------------------------------------------------------------------


func _lm_gallows() -> void:
	## The city's three-legged gallows on its kerbed mound: two still hang, one rope is cut.
	var foot := Transform3D(Basis(Vector3.UP, 0.4), gp(0, 0, -0.35))
	KIT.prism(st, foot, Vector3.ZERO, 2.15, 2.0, 0.74, 13, STONE, Color(0.4, 0.33, 0.25, 0.0))
	for k in range(17):
		var a := TAU * k / 17.0 + rng.randf_range(-0.05, 0.05)
		var kerb := Transform3D(
			Basis(Vector3.UP, -a), gp(0, 0, 0.27) + Vector3(cos(a), 0, sin(a)) * 1.93
		)
		var size := Vector3(rng.randf_range(0.34, 0.46), rng.randf_range(0.14, 0.24), 0.66)
		KIT.box(
			st,
			kerb,
			Vector3(0, 0.12 - size.y * 0.5, 0),
			size,
			STONE_DARK * Color(1.2, 1.2, 1.2, 0.25)
		)
	for k in range(40):
		var a := rng.randf() * TAU
		var chip := gp(0, 0, 0.39) + Vector3(cos(a), 0, sin(a)) * 1.6 * sqrt(rng.randf())
		KIT.rubble(st, chip, Vector3(0.09, 0.04, 0.07) * rng.randf_range(0.6, 1.6), STONE_DARK, rng)
	var tops := []
	for k in range(3):
		var a := TAU * k / 3.0 + 0.25
		var out := Vector3(cos(a), 0, sin(a))
		var base := gp(0, 0, 0.2) + out * 1.45
		var top := gp(0, 0, 4.15) + out * 1.3
		KIT.beam(st, base, top + Vector3.UP * 0.35, 0.27, TIMBER * 1.15)
		for s: float in [-1.0, 1.0]:
			var prop := base + out.rotated(Vector3.UP, s * 0.9) * 0.55
			KIT.beam(st, prop, base + Vector3.UP * 0.75, 0.13, TIMBER * 0.9)
		tops.append(top)
	for k in range(3):
		var p: Vector3 = tops[k]
		var q: Vector3 = tops[(k + 1) % 3]
		var over := (q - p).normalized() * 0.4
		KIT.beam(st, p - over, q + over, 0.2, TIMBER)
		KIT.beam(st, p.lerp(q, 0.22), p - Vector3.UP * 0.7, 0.11, TIMBER * 0.9)
		KIT.beam(st, p.lerp(q, 0.78), q - Vector3.UP * 0.7, 0.11, TIMBER * 0.9)
	var under := func(k: int, t: float) -> Vector3:
		return (tops[k] as Vector3).lerp(tops[(k + 1) % 3], t) - Vector3.UP * 0.08
	_hanged(under.call(0, 0.42), 0.75, 0.6, SHROUD)
	_hanged(under.call(2, 0.55), 0.95, 2.3, SHROUD * Color(0.72, 0.68, 0.62, 0.0))
	var cut: Vector3 = under.call(1, 0.5)
	KIT.beam(st, cut, cut - Vector3(0.03, 0.62, 0), 0.035, ROPE)
	KIT.beam(st, cut - Vector3(0.03, 0.62, 0), cut - Vector3(-0.05, 0.78, 0.04), 0.05, ROPE)
	# The hangman's ladder, let fall against the mound on the side away from the road:
	# on the near side its rungs stood against the hero's back.
	var rail := Vector3(-2.2, 0, 1.7).normalized()
	for s: float in [-0.21, 0.21]:
		var off := Vector3(-rail.z, 0, rail.x) * s
		KIT.beam(st, gp(-1.2, -0.9, 0.42) + off, gp(-3.4, -2.6, 0.1) + off, 0.075, TIMBER * 1.2)
	for k in range(8):
		var c := gp(-1.2, -0.9, 0.42).lerp(gp(-3.4, -2.6, 0.1), (k + 0.5) / 8.0)
		var off := Vector3(-rail.z, 0, rail.x) * 0.23
		KIT.beam(st, c - off, c + off, 0.045, TIMBER * 1.4)
	_raven((tops[0] as Vector3) + Vector3.UP * 0.4, 0.7)
	_raven(under.call(1, 0.35) + Vector3.UP * 0.2, 2.2)
	_raven(gp(-1.0, -1.25, 0.42), 4.0)


func _lm_cart() -> void:
	## Dropped on its axle where a wheel came off; the load burned to embers.
	var tilt := Transform3D(Basis(Vector3(0, 0, 1), 0.2) * Basis(Vector3.UP, 0.5), gp(0, 0, 0.62))
	for k in range(6):
		var shade := TIMBER * rng.randf_range(0.75, 1.3)
		KIT.box(st, tilt, Vector3(-0.625 + k * 0.25, 0, 0), Vector3(0.235, 0.07, 2.7), shade)
	for z: float in [-1.1, 0.0, 1.1]:
		KIT.box(st, tilt, Vector3(0, -0.09, z), Vector3(1.55, 0.11, 0.12), TIMBER * 0.8)
	for sx: float in [-0.76, 0.76]:
		KIT.beam(st, tilt * Vector3(sx, 0.52, -1.35), tilt * Vector3(sx, 0.52, 1.35), 0.075, TIMBER)
		for k in range(8):
			if sx > 0.0 and k in [3, 4]:
				continue
			var z := -1.25 + k * 0.357
			var stave := TIMBER * rng.randf_range(0.8, 1.3)
			KIT.beam(st, tilt * Vector3(sx, 0, z), tilt * Vector3(sx, 0.55, z), 0.055, stave)
	KIT.beam(st, tilt * Vector3(-1.05, -0.17, 0.1), tilt * Vector3(1.05, -0.17, 0.1), 0.12, TIMBER)
	var on := tilt.basis * Basis(Vector3.UP, PI * 0.5)
	_wheel(Transform3D(on, tilt * Vector3(-0.98, -0.02, 0.1)), 0.62)
	_wheel(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.1), gp(1.9, 0.7, 0.09)), 0.62, false)
	for sx: float in [-0.55, 0.55]:
		var end := gp(-0.75 + sx * 0.8, -3.5, 0.07)
		KIT.beam(st, tilt * Vector3(sx, -0.03, 1.3), end, 0.1, TIMBER * 1.2)
	for k in range(13):
		var v := tilt * Vector3(rng.randf_range(-0.55, 0.55), 0.14, rng.randf_range(-1.15, 1.15))
		KIT.rock(_fire(), v, Vector3(0.17, 0.07, 0.15), FIRE_IN, rng)
		KIT.rock(st, v + Vector3(0.05, 0.05, 0.13), Vector3(0.17, 0.09, 0.13), CHAR, rng)
	for k in range(4):
		var p := gp(rng.randf_range(1.1, 2.6), rng.randf_range(-2.0, -0.4))
		var lie := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)
		sack(_soft(lie), rng.randf_range(0.22, 0.29), DYED[3] * rng.randf_range(0.8, 1.15))
	_y_casks(Transform3D(Basis(Vector3.UP, 0.8), gp(-1.9, 1.2)))


func _lm_wayside_cross() -> void:
	## The leaning high cross where the old road comes off the rise: a tapered shaft on a
	## stepped base, the ring pierced between its arms, a gabled cap.
	var worn := CROSS_STONE * Color(0.95, 0.95, 0.95, 0.25)
	KIT.box(
		st,
		Transform3D(Basis(Vector3.UP, 0.06), gp(0, 0, 0.1)),
		Vector3.ZERO,
		Vector3(1.5, 0.5, 1.3),
		worn
	)
	KIT.box(
		st,
		Transform3D(Basis(Vector3.UP, 0.1), gp(0, 0, 0.5)),
		Vector3.ZERO,
		Vector3(1.0, 0.45, 0.85),
		worn
	)
	var lean := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.11), gp(0, 0, 0.7))
	for k in range(5):
		var w := lerpf(0.52, 0.4, k / 4.0)
		var y := 0.24 + k * 0.48
		KIT.box(
			st, lean, Vector3(0, y, 0), Vector3(w, 0.485, 0.3), worn * rng.randf_range(0.9, 1.1)
		)
		KIT.box(st, lean, Vector3(0, y, 0.155), Vector3(w * 0.62, 0.36, 0.03), worn * 0.78)
	var c := Vector3(0, 2.75, 0)
	KIT.box(st, lean, c, Vector3(0.4, 1.1, 0.29), worn)
	KIT.box(st, lean, c, Vector3(1.62, 0.36, 0.28), worn * 1.05)
	for sx: float in [-0.72, 0.72]:
		KIT.box(st, lean, c + Vector3(sx, 0, 0), Vector3(0.24, 0.46, 0.3), worn)
	KIT.prism(
		st,
		lean * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c),
		Vector3(0, -0.18, 0),
		0.17,
		0.12,
		0.36,
		9,
		worn,
		worn
	)
	for k in range(16):
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1.05) / 16.0
		var p0 := lean * (c + Vector3(cos(a0), sin(a0), 0) * 0.6)
		KIT.beam(st, p0, lean * (c + Vector3(cos(a1), sin(a1), 0) * 0.6), 0.16, worn * 0.92)
	KIT.box(st, lean, c + Vector3(0, 0.7, 0), Vector3(0.52, 0.34, 0.36), worn)
	KIT.cone(st, lean, c + Vector3(0, 0.86, 0), 0.36, 0.26, 4, worn)
	for k in range(3):  # what pilgrims and the fleeing left at its foot
		sack(_soft(Transform3D(Basis(), gp(0.9 + 0.4 * k, -0.7 + 0.35 * k))), 0.13, DYED[k])


func _lm_burned_camp() -> void:
	## The refugees' camp burned out across the road: a hearth, the ribs of their shelters
	## round the edge of the fight, and what they had carried this far.
	for k in range(14):
		var a := TAU * k / 14.0
		var size := Vector3(0.2, 0.12, 0.17) * rng.randf_range(0.8, 1.2)
		KIT.rubble(st, gp(cos(a) * 1.05, sin(a) * 1.05, 0.05), size, STONE_DARK, rng)
	for k in range(12):
		var at := gp(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), 0.04)
		KIT.rock(_fire(), at, Vector3(0.15, 0.06, 0.13), FIRE_IN, rng)
	for k in range(5):
		var a := TAU * k / 5.0 + 0.3
		KIT.beam(
			st, gp(cos(a) * 0.95, sin(a) * 0.95, 0.1), gp(-cos(a) * 0.1, 0.1, 0.32), 0.12, CHAR
		)
	KIT.prism(st, Transform3D(), gp(-1.7, 0.4, 0.0), 0.25, 0.33, 0.34, 11, IRON, CHAR)
	var ring := [[-8.6, 0.6, 0.2], [-3.6, 7.9, 1.2], [7.6, 6.9, 2.2], [12.4, -6.6, 2.6]]
	for k in range(ring.size()):
		_burned_shelter(Vector2(ring[k][0], ring[k][1]), ring[k][2], DYED[k])
	for k in range(30):
		var a := TAU * (k + rng.randf()) / 30.0
		var p := Vector2(2.0 + cos(a) * rng.randf_range(10.6, 13.0), -2.0 + sin(a) * 9.4)
		if b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y) < 0.5:
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), gp(p.x, p.y))
		var dyed: Color = DYED[rng.randi() % DYED.size()]
		match k % 6:
			0, 3:
				sack(_soft(xf), rng.randf_range(0.18, 0.27), dyed)
			1:
				_bundle(xf, dyed)
			2:
				_chest(xf, dyed)
			4:
				var turn := rng.randf() * TAU
				var e := p + Vector2(cos(turn), sin(turn)) * 1.6
				KIT.beam(st, gp(p.x, p.y, 0.06), gp(e.x, e.y, 0.2), 0.11, CHAR)
			5:
				_y_casks(xf)


func _burned_shelter(at: Vector2, yaw: float, cloth: Color) -> void:
	## Hazel hoops on a ridge pole with the burnt cloth still hanging in them, sagging
	## between the hoops, its edges eaten by the fire; the last hoop has come down.
	var along := Vector2(cos(yaw), sin(yaw))
	var side := Vector2(-along.y, along.x)
	var fallen := rng.randf_range(0.35, 0.75)
	var over := func(u: float, v: float) -> Vector3:
		# u along the ridge, 0 to 3 hoops; v over the hoop, 0 to 1.
		var a := PI * v
		var down := lerpf(1.0, fallen, smoothstep(1.6, 3.0, u))
		var sag := sin(PI * fposmod(u, 1.0)) * 0.16
		var q: Vector2 = at + along * (u * 0.95 - 1.4) + side * cos(a) * (1.3 - sag)
		return gp(q.x, q.y, sin(a) * (1.65 * down - sag))
	for u in range(4):
		for j in range(8):
			if u == 2 and j > 4:
				continue  # snapped
			KIT.beam(st, over.call(u, j / 8.0), over.call(u, (j + 1) / 8.0), 0.08, CHAR)
	KIT.beam(st, over.call(0, 0.5), over.call(2, 0.5), 0.09, CHAR)
	# How far up from the ground the cloth is left, on either side.
	var from := rng.randf() * 50.0
	for u in range(18):
		for v in range(20):
			var foot := minf(v, 19 - v) / 10.0
			var eaten: float = b.noise2.get_noise_2d(from + u * 2.6, (v + 40) * 2.6) * 0.5 + 0.5
			var left := (0.85 if v < 10 else 0.6) - foot * 0.55 - eaten * 0.62
			if left < 0.0:
				continue
			var tone := cloth.lerp(ASH_STRAW, 1.0 - smoothstep(0.0, 0.22, left))
			tone = tone * (0.8 + 0.4 * eaten)
			tone.a = 0.0
			var c0: Vector3 = over.call(u / 6.0, v / 20.0)
			var c1: Vector3 = over.call((u + 1) / 6.0, v / 20.0)
			var c2: Vector3 = over.call((u + 1) / 6.0, (v + 1) / 20.0)
			var c3: Vector3 = over.call(u / 6.0, (v + 1) / 20.0)
			var out := c0 - gp(at.x, at.y, 0.2)
			KIT.quad(st, c0, c1, c2, c3, tone, out)
			KIT.quad(st, c0, c1, c2, c3, tone * 0.7, -out)
	for k in range(60):
		var q := at + Vector2(rng.randfn(0.0, 0.85), rng.randfn(0.0, 0.7))
		var r := rng.randf_range(0.05, 0.15)
		KIT.rock(st, gp(q.x, q.y, 0.02), Vector3(r * 1.7, r * 0.45, r * 1.2), CHAR, rng)
		if k % 6 == 0:
			KIT.rock(_fire(), gp(q.x + 0.1, q.y, 0.03), Vector3(0.06, 0.03, 0.05), COAL, rng)


func _lm_breach() -> void:
	## The curtain broken through: a mound of its small core stones filling the fosse, and
	## lumps of the wall lying as they fell, still mortared.
	for k in range(420):  # the core's earth and lime, the mound everything lies in
		var p := Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-10.5, 8.0))
		var s: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if s < 0.7 or s > 3.6:
			continue
		var room: float = d.call("cap_at", origin.x + p.x, origin.y + p.y)
		var high := minf(0.12 + s * 0.2, maxf(room * 0.7, 0.12))
		var wide := rng.randf_range(0.35, 0.8)
		var earth := Color(0.27, 0.24, 0.2, 0.0) * rng.randf_range(0.85, 1.1)
		earth.a = 0.0
		KIT.rock(st, gp(p.x, p.y, 0.0), Vector3(wide, high, wide * 0.8), earth, rng)
	for k in range(1300):
		var dx := rng.randf_range(-8.5, 8.5)
		var dy := rng.randf_range(-12.0, 9.0)
		var s: float = b.field_at(b.sd_walk, origin.x + dx, origin.y + dy)
		if s > 4.5 or (s < 0.0 and k % 3 != 0):
			continue
		# Broken small where the fight is, and beside it no block may stand high enough to
		# hide a rat.
		var r := (
			rng.randf_range(0.08, 0.17) if s < 0.0 else lerpf(0.09, 0.62, pow(rng.randf(), 2.6))
		)
		r = minf(r, maxf(float(d.call("cap_at", origin.x + dx, origin.y + dy)), 0.2))
		var heap := 0.0 if s < 0.3 else rng.randf() * minf(s * 0.3, 0.6)
		var tone := STONE_DARK.lerp(STONE, rng.randf())
		KIT.rubble(st, gp(dx, dy, r * 0.25 + heap), Vector3(r, r * 0.65, r * 0.85), tone, rng)
	for k in range(60):
		var p := Vector2(rng.randf_range(-7.5, 7.5), rng.randf_range(-9.0, 7.0))
		var s: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if s < 1.3 or s > 4.0 or k % 5 != 0:
			continue
		var size := Vector3(
			rng.randf_range(1.6, 2.8), rng.randf_range(0.8, 1.4), rng.randf_range(1.2, 1.7)
		)
		var room: float = d.call("cap_at", origin.x + p.x, origin.y + p.y)
		size.y = minf(size.y, maxf(room, 0.3))
		var lie := (
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		)
		var at := Transform3D(lie, gp(p.x, p.y, size.y * 0.25))
		var hl := size.y * rng.randf_range(0.3, 0.7)
		KIT.column(
			st,
			at,
			-size.x * 0.5,
			0,
			-size.z * 0.5,
			size.z * 0.5,
			-0.6,
			hl,
			size.y * 0.6,
			STONE,
			STONE_DARK
		)
		KIT.column(
			st,
			at,
			0,
			size.x * 0.5,
			-size.z * 0.42,
			size.z * 0.5,
			-0.6,
			size.y * 0.6,
			hl * 0.6,
			STONE,
			STONE_DARK
		)


func _lm_biers() -> void:
	## Two of the camp's dead, laid on doors for biers and sewn into linen.
	for k in range(2):
		var lie := Transform3D(Basis(Vector3.UP, 0.35 + k * 0.22), gp(k * 1.5, k * 0.35, 0.13))
		var wide := 0.92 if k == 0 else 0.76
		var length := 2.05 if k == 0 else 1.5
		for i in range(4):
			var x := (i - 1.5) * wide / 4.0
			var shade := TIMBER * rng.randf_range(0.35, 0.8)
			KIT.box(st, lie, Vector3(x, 0, 0), Vector3(wide / 4.0 - 0.02, 0.06, length), shade)
		for z: float in [-0.36, 0.36]:
			KIT.box(st, lie, Vector3(0, -0.06, z * length), Vector3(wide, 0.07, 0.12), TIMBER * 0.7)
			KIT.box(st, lie, Vector3(0, 0.035, z * length), Vector3(wide, 0.02, 0.07), IRON)
		var up := lie * Transform3D(Basis(), Vector3(0, 0.03, 0))
		_shrouded(up, 1.78 if k == 0 else 1.2, LINEN * rng.randf_range(0.72, 0.8))
	for k in range(3):  # stubs of the candles somebody lit for them
		var p := gp(-0.75 + k * 0.17, -0.9 - 0.1 * k)
		KIT.prism(st, Transform3D(Basis(), p), Vector3.ZERO, 0.035, 0.025, 0.12, 6, TALLOW, TALLOW)


## A cabin of the burnt suburb: clay walls on a stone footing broken down to the sills,
## the couples that held its roof standing charred, the thatch fallen in as a black heap.
func _cabin(yaw: float, size: Vector2) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var at := func(x: float, z: float, h: float) -> Vector3:
		var q := xf * Vector3(x, 0, z)
		return gp(q.x, -q.z, h)
	var cap := func(x: float, z: float) -> float:
		var q := xf * Vector3(x, 0, z)
		return float(d.call("cap_at", origin.x + q.x, origin.y - q.z))
	var sides := [
		[Vector2(-hx, hz), Vector2(hx, hz)],
		[Vector2(hx, hz), Vector2(hx, -hz)],
		[Vector2(hx, -hz), Vector2(-hx, -hz)],
		[Vector2(-hx, -hz), Vector2(-hx, hz)],
	]
	for s in range(4):
		var a: Vector2 = sides[s][0]
		var z: Vector2 = sides[s][1]
		var n := ceili(a.distance_to(z) / 0.62)
		var last := rng.randf_range(0.8, 1.6)
		for k in range(n):
			var p := a.lerp(z, float(k) / n)
			var q := a.lerp(z, float(k + 1) / n)
			var mid := (p + q) * 0.5
			var doorway := s == 0 and absf(mid.x - hx * 0.15) < 0.62
			# The gable ends stand highest; the long walls have washed down in the rain.
			var stands := 1.5 + (1.0 - absf(mid.y) / hz) * 1.1 if s % 2 == 1 else 1.05
			var top := clampf(stands * rng.randf_range(0.55, 1.1), 0.3, 2.5)
			top = clampf(top, last - 0.45, last + 0.45)
			top = minf(top, maxf(cap.call(mid.x, mid.y), 0.3))
			if doorway:
				top = 0.12
			var dir := (q - p).normalized()
			var lie := Transform3D(
				xf.basis * Basis(Vector3.UP, atan2(-dir.y, dir.x)), at.call(mid.x, mid.y, 0)
			)
			var w := p.distance_to(q) * 0.5 + 0.01
			KIT.column(st, lie, -w, w, -0.3, 0.3, -0.5, 0.26, 0.26, STONE, STONE_DARK)
			if top > 0.3:
				var soot := COB.lerp(CHAR, rng.randf_range(0.25, 0.6))
				soot.a = 0.0
				var hl := last if k > 0 and not doorway and last > 0.3 else top
				hl = minf(hl, maxf(cap.call(p.x, p.y), 0.3))
				KIT.column(st, lie, -w, w, -0.23, 0.23, 0.26, hl, top, COB, soot)
			last = maxf(top, 0.3)
	# Two charred couples still stand; the third has gone over with the ridge.
	var room: float = cap.call(0, 0)
	for k in range(3):
		var x := lerpf(-hx * 0.6, hx * 0.6, k / 2.0)
		var high := minf(3.1, room)
		if high < 1.6:
			break
		var lean := 0.12 if k < 2 else 1.3
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = at.call(x, s * (hz - 0.25), 0.1)
			var knee: Vector3 = at.call(x + lean * 0.3, s * (hz - 0.45), minf(1.5, high * 0.55))
			var top: Vector3 = at.call(x + lean, s * 0.06, high if k < 2 else high * 0.55)
			KIT.beam(st, foot, knee, 0.17, CHAR)
			KIT.beam(st, knee, top, 0.14, CHAR)
	if room > 3.0:
		KIT.beam(st, at.call(-hx * 0.75, 0.05, 3.05), at.call(hx * 0.12, 0, 2.95), 0.12, CHAR)
	_fallen_thatch(at, hx, hz)
	for k in range(9):
		var p := Vector2(rng.randf_range(-hx, hx), rng.randf_range(-hz, hz)) * 0.85
		var turn := rng.randf() * TAU
		var q := p + Vector2(cos(turn), sin(turn)) * rng.randf_range(0.8, 1.7)
		q = q.clamp(Vector2(-hx, -hz) * 0.9, Vector2(hx, hz) * 0.9)
		var up := rng.randf_range(0.3, 0.75)
		KIT.beam(st, at.call(p.x, p.y, up), at.call(q.x, q.y, 0.25), 0.1, CHAR)


func _fallen_thatch(at: Callable, hx: float, hz: float) -> void:
	## A sagging sheet of black straw over the floor, higher where the ridge came down.
	var nx := 9
	var nz := 6
	var grid := []
	for i in range(nx + 1):
		var row := []
		for j in range(nz + 1):
			var u := lerpf(-1.0, 1.0, float(i) / nx)
			var v := lerpf(-1.0, 1.0, float(j) / nz)
			var h := 0.12 + 0.5 * (1.0 - v * v) * (0.55 + 0.45 * sin(u * 2.6 + 0.8))
			h += rng.randf_range(-0.09, 0.11)
			row.append(at.call(u * (hx - 0.2), v * (hz - 0.2), h))
		grid.append(row)
	for i in range(nx):
		for j in range(nz):
			var tone := ASH_STRAW.lerp(CHAR, rng.randf() * 0.8) * rng.randf_range(0.8, 1.3)
			tone.a = 0.0
			KIT.tri(st, grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], tone, Vector3.UP)
			KIT.tri(st, grid[i][j], grid[i + 1][j + 1], grid[i][j + 1], tone * 0.93, Vector3.UP)
	for k in range(70):  # straw ends sticking out of it
		var g: Vector3 = grid[rng.randi() % (nx + 1)][rng.randi() % (nz + 1)]
		var way := Vector3(
			rng.randf_range(-1, 1), rng.randf_range(0.1, 0.6), rng.randf_range(-1, 1)
		)
		KIT.beam(st, g, g + way.normalized() * rng.randf_range(0.25, 0.6), 0.025, STRAW * 0.6)


# --- the landmarks past the square ------------------------------------------------


func _lm_cathedral() -> void:
	if not CATHEDRAL.cathedral(self):
		super()


func _lm_round_tower() -> void:
	if not CATHEDRAL.round_tower(self):
		super()


func _lm_graveyard() -> void:
	if not GRAVEYARD.graveyard(self):
		super()


func _lm_bell_tower_ruin() -> void:
	if not BELL_TOWER.tower(self):
		super()


func _lm_fallen_bell() -> void:
	if not BELL_TOWER.bell(self):
		super()


func _lm_alchemists_hall() -> void:
	if not ALCHEMISTS.hall(self):
		super()
