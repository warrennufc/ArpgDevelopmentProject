extends "res://tools/world/levels/city_landmarks.gd"
## The pilgrims' camp in the Hospice of the Last Lantern (World & Levels tool, not
## shipped): tents, lanterns, candles, hearths, the garth, and the pitches of the
## people who serve the town. hospice_buildings.gd extends this with the hospice's
## own buildings and gates. Concept pack:
## docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.

const ASHLAR := Color(0.52, 0.49, 0.43, 1.0)
const LIMED := Color(0.6, 0.56, 0.47, 0.5)
const SLATE := Color(0.13, 0.135, 0.155, 0.12)
const CANVAS := Color(0.27, 0.23, 0.17, 0.0)
const PANE := Color(1.0, 0.52, 0.19, 0.0)
const PANE_HOT := Color(1.0, 0.72, 0.38, 0.0)
const TALLOW := Color(0.62, 0.57, 0.45, 0.0)
const BRASS := Color(0.45, 0.33, 0.13, 0.0)
const CLAY := Color(0.36, 0.22, 0.14, 0.0)
const STRAW := Color(0.42, 0.35, 0.19, 0.0)
const HERB := Color(0.19, 0.2, 0.12, 0.0)
const CLOTHS := [
	Color(0.36, 0.31, 0.23, 0.0),
	Color(0.26, 0.21, 0.15, 0.0),
	Color(0.23, 0.12, 0.07, 0.0),
	Color(0.17, 0.18, 0.19, 0.0)
]


func _candle(at: Vector3) -> void:
	var h := rng.randf_range(0.08, 0.24)
	KIT.prism(st, Transform3D(), at, 0.035, 0.03, h, 5, TALLOW, TALLOW)
	KIT.cone(_fire(), Transform3D(), at + Vector3(0, h, 0), 0.026, 0.11, 5, PANE_HOT)


## Cloth seen from both sides.
func _cloth(p: Vector3, q: Vector3, r: Vector3, s: Vector3, col: Color, out: Vector3) -> void:
	KIT.quad(st, p, q, r, s, col, out)
	KIT.quad(st, p, q, r, s, col * 0.55, -out)


## A sheet that sags between its four corners (p, q along one edge; s, r opposite).
func _sag(
	p: Vector3, q: Vector3, r: Vector3, s: Vector3, col: Color, out: Vector3, sag: float
) -> void:
	var n := 5
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / n
		var v := float(j) / n
		var c: Vector3 = p.lerp(q, u).lerp(s.lerp(r, u), v)
		return c - out.normalized() * sag * sin(PI * u) * sin(PI * v)
	for i in range(n):
		for j in range(n):
			var tone := col * (0.92 + 0.16 * float((i * 7 + j * 3) % 5) / 4.0)
			_cloth(
				at.call(i, j),
				at.call(i + 1, j),
				at.call(i + 1, j + 1),
				at.call(i, j + 1),
				tone,
				out
			)


## An iron-framed horn lantern hanging with its hook at `at`.
func _lantern(at: Vector3) -> void:
	KIT.beam(st, at, at + Vector3(0, -0.12, 0), 0.025, IRON)
	KIT.cone(st, Transform3D(), at + Vector3(0, -0.28, 0), 0.2, 0.18, 6, IRON)
	KIT.box(_fire(), Transform3D(), at + Vector3(0, -0.43, 0), Vector3(0.19, 0.28, 0.19), PANE_HOT)
	for sx in [-0.11, 0.11]:
		for sz in [-0.11, 0.11]:
			KIT.box(st, Transform3D(), at + Vector3(sx, -0.43, sz), Vector3(0.03, 0.32, 0.03), IRON)
	KIT.box(st, Transform3D(), at + Vector3(0, -0.6, 0), Vector3(0.26, 0.04, 0.26), IRON)


func _lantern_post() -> void:
	KIT.beam(st, gp(0, 0, -0.2), gp(0.04, 0, 2.7), 0.13, TIMBER)
	KIT.beam(st, gp(0.0, 0, 2.55), gp(0.62, 0, 2.62), 0.09, TIMBER)
	KIT.beam(st, gp(0.02, 0, 2.05), gp(0.45, 0, 2.55), 0.07, TIMBER)
	for k in range(5):
		KIT.rubble(
			st,
			gp(cos(k * 1.3) * 0.24, sin(k * 1.3) * 0.24, 0.04),
			Vector3(0.14, 0.11, 0.12),
			STONE_DARK,
			rng
		)
	_lantern(gp(0.55, 0, 2.55))


func _bundle(at: Vector3) -> void:
	var col: Color = CLOTHS[rng.randi() % 4]
	if rng.randf() < 0.6:
		KIT.rubble(st, at + Vector3(0, 0.17, 0), Vector3(0.24, 0.2, 0.22), col, rng)
		KIT.rubble(st, at + Vector3(0.02, 0.38, 0), Vector3(0.08, 0.08, 0.08), col * 0.8, rng)
	else:
		var roll := Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5),
			at + Vector3(0, 0.13, 0)
		)
		KIT.prism(st, roll, Vector3(0, -0.35, 0), 0.14, 0.14, 0.7, 8, col, col * 0.7)


## Straw pallet with a blanket thrown back.
func _pallet(at: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	KIT.box(st, xf, Vector3(0, 0.07, 0), Vector3(0.85, 0.14, 1.9), STRAW)
	KIT.box(st, xf, Vector3(0.05, 0.17, 0.3), Vector3(0.8, 0.08, 1.15), CLOTHS[1 + rng.randi() % 3])
	KIT.rubble(st, xf * Vector3(0, 0.2, -0.75), Vector3(0.28, 0.09, 0.16), LINEN, rng)


## A ridge tent of old sailcloth on a pole frame, one flap thrown back.
func _tent(yaw: float, col: Color, patch: Color) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), gp(0, 0))
	var h := 1.95
	var w := 1.35
	var l := 1.7
	for s in [-1.0, 1.0]:
		var out: Vector3 = xf.basis * Vector3(s, 0.7, 0)
		var a := xf * Vector3(s * w, 0.0, l)
		var c := xf * Vector3(s * w, 0.0, -l)
		var r0 := xf * Vector3(0, h, l)
		var r1 := xf * Vector3(0, h, -l)
		_sag(a, c, r1, r0, col, out, 0.13)
		# A sewn patch, and pegs with their ropes.
		var u := rng.randf_range(0.15, 0.55)
		var lift := out.normalized() * 0.02
		var p0 := a.lerp(c, u).lerp(r0.lerp(r1, u), 0.25) + lift
		var p1 := a.lerp(c, u + 0.25).lerp(r0.lerp(r1, u + 0.25), 0.25) + lift
		var p2 := a.lerp(c, u + 0.25).lerp(r0.lerp(r1, u + 0.25), 0.62) + lift
		var p3 := a.lerp(c, u).lerp(r0.lerp(r1, u), 0.6) + lift
		KIT.quad(st, p0, p1, p2, p3, patch, out)
		for e in [-l, l]:
			KIT.beam(
				st, xf * Vector3(s * w, 0.02, e), xf * Vector3(-s * 0.18, h + 0.3, e), 0.08, TIMBER
			)
			KIT.beam(
				st,
				xf * Vector3(0, h, e),
				xf * Vector3(s * 0.7, 0, e + signf(e) * 1.3),
				0.025,
				STRAW
			)
		# Front flap folded out.
		_cloth(
			xf * Vector3(s * w, 0, l),
			xf * Vector3(s * 0.75, 0, l + 0.7),
			xf * Vector3(s * 0.12, h * 0.86, l + 0.12),
			xf * Vector3(0, h, l),
			col * 0.9,
			xf.basis * Vector3(0, 0.2, 1)
		)
	KIT.beam(
		st, xf * Vector3(0, h + 0.04, -l - 0.2), xf * Vector3(0, h + 0.04, l + 0.2), 0.08, TIMBER
	)
	_cloth(
		xf * Vector3(-w, 0, -l),
		xf * Vector3(w, 0, -l),
		xf * Vector3(0, h, -l),
		xf * Vector3(0, h, -l),
		col * 0.8,
		xf.basis * Vector3(0, 0, -1)
	)
	KIT.box(st, xf, Vector3(0, 0.06, -0.2), Vector3(1.5, 0.1, 2.4), STRAW * 0.8)
	KIT.box(st, xf, Vector3(0.3, 0.15, -0.3), Vector3(0.7, 0.1, 1.5), patch)
	for k in range(3):
		_bundle(xf * Vector3(rng.randf_range(-1.9, 1.9), 0.0, l + rng.randf_range(0.5, 1.3)))


func _hearth(r: float) -> void:
	for k in range(12):
		var a := TAU * k / 12.0
		KIT.rubble(st, gp(cos(a) * r, sin(a) * r, 0.06), Vector3(0.19, 0.14, 0.16), STONE_DARK, rng)
	# A pot on an iron tripod, and what a day's walking leaves round a fire.
	for k in range(3):
		var a := TAU * k / 3.0 + 0.5
		KIT.beam(st, gp(cos(a) * 0.62, sin(a) * 0.62), gp(0, 0, 1.45), 0.045, IRON)
	KIT.beam(st, gp(0, 0, 1.42), gp(0, 0, 0.95), 0.02, IRON)
	KIT.prism(st, Transform3D(), gp(0, 0, 0.62), 0.15, 0.22, 0.3, 9, IRON, CHAR)
	for k in range(9):
		var a := rng.randf() * TAU
		_bundle(gp(cos(a) * rng.randf_range(1.9, 2.8), sin(a) * rng.randf_range(1.9, 2.8)))
	for k in range(5):
		var a := rng.randf() * TAU
		var at := gp(cos(a) * 1.35, sin(a) * 1.35)
		KIT.prism(st, Transform3D(), at, 0.08, 0.11, 0.16, 7, CLAY, CHAR)
	for k in range(60):
		var a := rng.randf() * TAU
		var q := rng.randf_range(1.0, 3.0)
		var at := gp(cos(a) * q, sin(a) * q, 0.03)
		var e := at + Vector3(cos(a * 7.0), 0.0, sin(a * 7.0)) * rng.randf_range(0.15, 0.35)
		KIT.beam(st, at, e, 0.018, STRAW)


## A line of prayer rags, sagging from the Lantern to a post across the court.
func _rag_line(from: Vector3, to: Vector3) -> void:
	var cloth := [LINEN, CLOTHS[2], LINEN, Color(0.42, 0.11, 0.08, 0.0), CLOTHS[1]]
	var prev := from
	for k in range(1, 29):
		var t := k / 28.0
		var p := from.lerp(to, t) - Vector3(0, 1.1 * sin(PI * t), 0)
		KIT.beam(st, prev, p, 0.02, STRAW)
		if k % 2 == 0 and k < 27:
			var w := (p - prev) * rng.randf_range(0.55, 0.85)
			var drop := Vector3(rng.randf_range(-0.08, 0.02), -rng.randf_range(0.45, 0.85), 0.05)
			var col: Color = cloth[rng.randi() % 5]
			_cloth(p, p + w, p + w * 0.85 + drop, p + drop * 0.85, col, Vector3(0.7, 0.2, 0.7))
		prev = p


func _lm_forge() -> void:
	var x := Transform3D(Basis(), gp(0, 0))
	KIT.box(st, x, Vector3(0, 0.4, 0), Vector3(1.6, 0.85, 1.2), STONE)
	KIT.box(st, x, Vector3(0, 1.5, -0.45), Vector3(1.6, 1.4, 0.3), STONE_DARK)
	KIT.column(st, x, -0.6, 0.6, -0.7, -0.1, 2.0, 3.0, 3.0, STONE_DARK, CHAR)
	for k in range(16):
		KIT.rubble(
			_fire(),
			gp(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3), 0.86),
			Vector3(0.11, 0.07, 0.1),
			COAL,
			rng
		)
	# Bellows, anvil on its stump, quenching trough, tongs, horseshoes.
	KIT.prism(
		st,
		Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), gp(-0.9, 0.0, 0.85)),
		Vector3.ZERO,
		0.2,
		0.42,
		1.0,
		8,
		CLOTHS[2],
		TIMBER
	)
	KIT.prism(st, x, gp(0.9, 1.5), 0.27, 0.24, 0.55, 9, TIMBER, TIMBER)
	KIT.box(st, x, gp(0.9, 1.5, 0.66), Vector3(0.3, 0.2, 0.2), IRON)
	KIT.box(st, x, gp(0.95, 1.5, 0.8), Vector3(0.62, 0.12, 0.22), IRON * 1.5)
	KIT.box(st, x, gp(-1.5, 1.1, 0.25), Vector3(0.6, 0.5, 1.3), TIMBER)
	KIT.box(st, x, gp(-1.5, 1.1, 0.47), Vector3(0.48, 0.04, 1.15), Color(0.03, 0.035, 0.04, 0.0))
	for k in range(5):
		KIT.beam(st, gp(-0.65 + k * 0.2, 0.28, 2.0), gp(-0.65 + k * 0.2, 0.26, 1.45), 0.035, IRON)
	# An awning of sailcloth behind, off the walking floor.
	for sx in [-2.2, 2.0]:
		KIT.beam(st, gp(sx, -1.6), gp(sx, -1.6, 2.2), 0.12, TIMBER)
		KIT.beam(st, gp(sx, 1.0), gp(sx, 0.9, 2.9), 0.12, TIMBER)
	for k in range(6):
		KIT.beam(st, gp(-3.2 + k * 0.12, -0.8), gp(-3.0 + k * 0.1, 0.6, 1.9), 0.05, TIMBER)


func _lm_star_table() -> void:
	KIT.box(st, Transform3D(), gp(0, 0, 0.78), Vector3(1.6, 0.07, 0.8), TIMBER)
	for sx in [-0.7, 0.7]:
		for sy in [-0.3, 0.3]:
			KIT.beam(st, gp(sx, sy), gp(sx, sy, 0.76), 0.08, TIMBER)
	KIT.box(
		st,
		Transform3D(),
		gp(0.0, -0.05, 0.83),
		Vector3(1.1, 0.015, 0.5),
		Color(0.55, 0.49, 0.36, 0.0)
	)
	# A brass armillary: three rings about one axis.
	var o := gp(-0.35, 0.05, 1.22)
	for r in [Basis(), Basis(Vector3.UP, 1.2), Basis(Vector3.RIGHT, 1.35)]:
		for k in range(16):
			var a0 := TAU * k / 16.0
			var a1 := TAU * (k + 1) / 16.0
			KIT.beam(
				st,
				o + r * (Vector3(cos(a0), sin(a0), 0) * 0.3),
				o + r * (Vector3(cos(a1), sin(a1), 0) * 0.3),
				0.03,
				BRASS
			)
	KIT.beam(st, gp(-0.35, 0.05, 0.82), o, 0.05, BRASS)
	KIT.crystal(
		_glass(), gp(0.45, 0.05, 0.84), Vector3(0.1, 1, 0.1), 0.34, 0.07, Color(0.9, 0, 0, 1), 0.4
	)
	for k in range(4):
		_candle(gp(0.15 + k * 0.17, -0.25 + 0.1 * (k % 2), 0.82))
	KIT.box(st, Transform3D(), gp(1.2, 0.2, 0.25), Vector3(0.45, 0.5, 0.4), TIMBER)


func _lm_lamp_bench() -> void:
	## Under the pentice: lamps without oil, moulds, a rack of wicks. No light yet.
	KIT.box(st, Transform3D(), gp(0, 0, 0.8), Vector3(2.4, 0.08, 0.6), TIMBER)
	for sx in [-1.05, 1.05]:
		KIT.beam(st, gp(sx, 0), gp(sx, 0, 0.78), 0.12, TIMBER)
	for k in range(6):
		var at := gp(-1.0 + k * 0.38, 0.05 * (k % 2), 0.84)
		KIT.box(
			st,
			Transform3D(),
			at + Vector3(0, 0.16, 0),
			Vector3(0.17, 0.26, 0.17),
			Color(0.3, 0.27, 0.2, 0.0)
		)
		KIT.cone(st, Transform3D(), at + Vector3(0, 0.3, 0), 0.15, 0.14, 6, IRON)
		KIT.box(st, Transform3D(), at, Vector3(0.22, 0.03, 0.22), IRON)


func _lm_woodpile() -> void:
	## The beacon the fire-keeper would light: split oak stacked in a cone.
	for k in range(26):
		var a := TAU * k / 13.0 + (0.24 if k > 12 else 0.0)
		var r := 0.95 if k < 13 else 0.62
		KIT.beam(
			st,
			gp(cos(a) * r, sin(a) * r),
			gp(-cos(a) * 0.1, -sin(a) * 0.1, 1.75 + rng.randf() * 0.35),
			rng.randf_range(0.11, 0.17),
			TIMBER * rng.randf_range(0.9, 1.5)
		)
	for k in range(14):
		KIT.beam(
			st,
			gp(1.6 + (k % 5) * 0.2, -0.5, 0.1 + (k / 5) * 0.19),
			gp(1.6 + (k % 5) * 0.2, 0.6, 0.1 + (k / 5) * 0.19),
			0.18,
			TIMBER * 1.3
		)


func _lm_garth() -> void:
	## Pilgrims' graves: slabs, small crosses, two fresh mounds with candles.
	for k in range(58):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.4, 1.0)
		var p := Vector2(cos(a) * 11.0 * r, sin(a) * 6.5 * r)
		var walk: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if walk < -1.2 or walk > 2.5:
			continue
		var lean := Transform3D(
			(
				Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
				* Basis(Vector3.BACK, rng.randf_range(-0.16, 0.16))
			),
			gp(p.x, p.y)
		)
		if k % 3 == 0:
			KIT.box(st, lean, Vector3(0, 0.08, 0.5), Vector3(0.75, 0.16, 1.7), ASHLAR)
		elif k % 3 == 1:
			KIT.box(st, lean, Vector3(0, 0.5, 0), Vector3(0.18, 1.1, 0.14), CROSS_STONE)
			KIT.box(st, lean, Vector3(0, 0.75, 0), Vector3(0.6, 0.17, 0.14), CROSS_STONE)
		else:
			KIT.box(st, lean, Vector3(0, 0.38, 0), Vector3(0.55, 0.85, 0.13), CROSS_STONE)
	for m in [Vector2(-4.2, -3.6), Vector2(3.4, -3.9)]:
		for k in range(22):
			var q := Vector2(rng.randf_range(-0.42, 0.42), rng.randf_range(-0.9, 0.9))
			KIT.rubble(
				st,
				gp(m.x + q.x, m.y + q.y, 0.08),
				Vector3(0.24, 0.16, 0.24),
				Color(0.17, 0.12, 0.08, 0.0),
				rng
			)
		KIT.beam(st, gp(m.x, m.y + 1.1), gp(m.x, m.y + 1.1, 0.9), 0.07, TIMBER)
		KIT.beam(st, gp(m.x - 0.28, m.y + 1.1, 0.65), gp(m.x + 0.28, m.y + 1.1, 0.65), 0.07, TIMBER)
		for k in range(4):
			_candle(gp(m.x - 0.4 + k * 0.25, m.y + 0.95))


func _lm_physic_beds() -> void:
	for k in range(3):
		var y := -1.6 + k * 1.6
		KIT.box(
			st,
			Transform3D(),
			gp(0.6, y, 0.14),
			Vector3(3.4, 0.3, 1.0),
			Color(0.13, 0.095, 0.065, 0.0)
		)
		for s in [-0.52, 0.52]:
			KIT.box(st, Transform3D(), gp(0.6, y + s, 0.17), Vector3(3.5, 0.38, 0.07), TIMBER)
		for j in range(26):
			var at := gp(0.6 + rng.randf_range(-1.6, 1.6), y + rng.randf_range(-0.4, 0.4), 0.28)
			var tip := (
				at
				+ Vector3(
					rng.randf_range(-0.2, 0.2),
					rng.randf_range(0.2, 0.6),
					rng.randf_range(-0.2, 0.2)
				)
			)
			KIT.beam(st, at, tip, 0.035, HERB if j % 3 else STRAW)


func _lm_handcart() -> void:
	var x := Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.14), gp(0, 0, 0.62))
	KIT.box(st, x, Vector3.ZERO, Vector3(1.1, 0.08, 1.9), TIMBER)
	for sx in [-0.55, 0.55]:
		KIT.box(st, x, Vector3(sx, 0.2, 0), Vector3(0.06, 0.32, 1.9), TIMBER)
		KIT.beam(st, x * Vector3(sx, 0, 0.9), x * Vector3(sx * 0.8, 0.1, 2.3), 0.08, TIMBER)
		var wheel := Transform3D(
			x.basis * Basis(Vector3(0, 0, 1), PI * 0.5), x * Vector3(sx * 1.25, -0.1, 0)
		)
		KIT.prism(st, wheel, Vector3(0, -0.04, 0), 0.5, 0.5, 0.08, 12, TIMBER, TIMBER)
	for k in range(9):
		_bundle(
			(
				x
				* Vector3(
					rng.randf_range(-0.35, 0.35), 0.05 + 0.12 * (k % 3), rng.randf_range(-0.7, 0.7)
				)
			)
		)


func _lm_rag_tree() -> void:
	## A bare hawthorn, bent by the wind, tied with what pilgrims had to leave.
	var tips := [[gp(0, 0, -0.2), Vector3(0.18, 1.0, 0.05), 1.5, 0.3]]
	for level in range(4):
		var next := []
		for tip in tips:
			var from: Vector3 = tip[0]
			var dir: Vector3 = (tip[1] as Vector3).normalized()
			var to := from + dir * float(tip[2])
			KIT.beam(st, from, to, tip[3], Color(0.13, 0.1, 0.08, 0.0))
			for k in range(3 if level > 0 else 4):
				var spread := Vector3(
					rng.randf_range(-1, 1.3), rng.randf_range(0.1, 0.9), rng.randf_range(-1, 1)
				)
				next.append([to, dir * 0.6 + spread, float(tip[2]) * 0.72, float(tip[3]) * 0.55])
			if level > 1 and rng.randf() < 0.7:
				var col: Color = [LINEN * 0.7, CLOTHS[2], CLOTHS[0], Color(0.22, 0.06, 0.04, 0.0)][
					rng.randi() % 4
				]
				var side := Vector3(0.16, 0, -0.1)
				var drop := Vector3(0.05, -rng.randf_range(0.35, 0.7), 0.05)
				_cloth(to, to + side, to + side + drop, to + drop, col, Vector3(0.7, 0, 0.7))
		tips = next


func _lm_pedlar_stall() -> void:
	## A pedlar's pitch: a trestle, a striped awning, packs and blades for sale.
	var x := Transform3D(Basis(Vector3.UP, 0.25), gp(0, 0))
	for q in [Vector2(-1.3, 0.75), Vector2(1.3, 0.75), Vector2(-1.3, -0.75), Vector2(1.3, -0.75)]:
		KIT.beam(
			st,
			x * Vector3(q.x, 0, q.y),
			x * Vector3(q.x, 2.1 if q.y > 0 else 2.5, q.y),
			0.1,
			TIMBER
		)
	KIT.box(st, x, Vector3(0, 0.88, 0), Vector3(2.6, 0.08, 1.2), TIMBER)
	for k in range(8):
		var u0 := -1.45 + k * 0.3625
		var tone: Color = CLOTHS[0] if k % 2 == 0 else CLOTHS[2]
		_sag(
			x * Vector3(u0, 2.1, 0.95),
			x * Vector3(u0 + 0.3625, 2.1, 0.95),
			x * Vector3(u0 + 0.3625, 2.55, -0.9),
			x * Vector3(u0, 2.55, -0.9),
			tone,
			x.basis * Vector3(0, 1, 0.3),
			0.0
		)
		KIT.quad(
			st,
			x * Vector3(u0, 2.1, 0.95),
			x * Vector3(u0 + 0.3625, 2.1, 0.95),
			x * Vector3(u0 + 0.3, 1.82, 0.97),
			x * Vector3(u0 + 0.06, 1.82, 0.97),
			tone * 0.85,
			x.basis * Vector3.BACK
		)
	for k in range(6):  # blades and axes laid out in a row
		var at := Vector3(-1.0 + k * 0.4, 0.95, -0.1)
		KIT.beam(
			st, x * (at + Vector3(0, 0, -0.35)), x * (at + Vector3(0.05, 0, 0.4)), 0.045, IRON * 2.2
		)
		KIT.beam(
			st, x * (at + Vector3(-0.09, 0, 0.18)), x * (at + Vector3(0.13, 0, 0.16)), 0.04, BRASS
		)
	for k in range(7):
		_bundle(x * Vector3(rng.randf_range(-2.0, 2.0), 0, 1.1 + rng.randf() * 0.7))
	KIT.prism(st, x, Vector3(-1.8, 0, 0.1), 0.3, 0.27, 0.78, 9, TIMBER, TIMBER)
	_lantern(x * Vector3(1.15, 2.05, 0.85))
