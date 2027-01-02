extends "res://tools/world/levels/hospice_yard.gd"
## The pilgrims' camp in the Hospice of the Last Lantern (World & Levels tool, not
## shipped): tents, lanterns, candles, hearths, the garth, and the pitches of the
## people who serve the town. hospice_buildings.gd extends this with the hospice's
## own buildings and gates. Concept pack:
## docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.

const CANVAS_WORK := preload("res://tools/world/levels/hospice_canvas.gd")
const WINDOWS := preload("res://tools/world/levels/hospice_windows.gd")
const STONEWORK := preload("res://tools/world/levels/hospice_stone.gd")
const ASHLAR := Color(0.52, 0.49, 0.43, 1.0)
const LIMED := Color(0.6, 0.56, 0.47, 0.5)
const SLATE := Color(0.13, 0.135, 0.155, 0.12)
const CANVAS := Color(0.27, 0.23, 0.17, 0.0)
const PANE := Color(1.0, 0.52, 0.19, 0.0)
const PANE_HOT := Color(1.0, 0.72, 0.38, 0.0)
const BRASS := Color(0.45, 0.33, 0.13, 0.0)
const HERB := Color(0.19, 0.2, 0.12, 0.0)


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
	if rng.randf() < 0.6:  # a sack, tied at the neck and slumped to one side
		var soft := _soft(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at))
		sack(soft, rng.randf_range(0.17, 0.23), col * 1.15)
	else:
		var roll := Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5),
			at + Vector3(0, 0.13, 0)
		)
		KIT.prism(st, roll, Vector3(0, -0.35, 0), 0.14, 0.14, 0.7, 10, col, col * 0.7)
		for y: float in [-0.2, 0.16]:  # tied with cord
			KIT.prism(st, roll, Vector3(0, y, 0), 0.146, 0.146, 0.035, 10, STRAW, STRAW)


## Straw pallet with a blanket thrown back.
func _pallet(at: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	KIT.box(st, xf, Vector3(0, 0.07, 0), Vector3(0.85, 0.14, 1.9), STRAW)
	KIT.box(st, xf, Vector3(0.05, 0.17, 0.3), Vector3(0.8, 0.08, 1.15), CLOTHS[1 + rng.randi() % 3])
	KIT.rubble(st, xf * Vector3(0, 0.2, -0.75), Vector3(0.28, 0.09, 0.16), LINEN, rng)


## A tent of old sailcloth (hospice_canvas.gd), with a traveller's bundles before it.
func _tent(yaw: float, col: Color, patch: Color, round_one: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), gp(0, 0))
	if round_one:
		CANVAS_WORK.pavilion(st, xf, col, patch, rng)
	else:
		CANVAS_WORK.ridge(st, xf, col, patch, rng)
	for k in range(3):
		var side := -1.0 if k == 0 else 1.0
		_bundle(
			xf * Vector3(side * rng.randf_range(0.9, 1.6), 0.0, 1.7 + rng.randf_range(0.5, 1.2))
		)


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
	var cloth := [LINEN * 0.75, CLOTHS[2], CLOTHS[0], Color(0.27, 0.085, 0.06, 0.0), CLOTHS[1]]
	var prev := from
	var gap := 0
	for k in range(1, 57):
		var t := k / 56.0
		var p := from.lerp(to, t) - Vector3(0, 1.1 * sin(PI * t), 0)
		KIT.beam(st, prev, p, 0.02, STRAW)
		gap -= 1
		if gap < 1 and k < 54:
			gap = rng.randi_range(1, 5)  # each tied where someone stood, not at even steps
			var along := (p - prev).normalized() * rng.randf_range(0.07, 0.17)
			var col: Color = cloth[rng.randi() % 5]
			var drop := Vector3(rng.randf_range(-0.06, 0.06), -rng.randf_range(0.2, 0.55), 0.04)
			var knot := p - Vector3(0, 0.07, 0)
			var out := Vector3(0.7, 0.2, 0.7)
			# Gathered at the knot, two folds of different tone, a torn slanting end.
			_cloth(p, p + along * 0.5, knot + along * 0.7, knot, col, out)
			_cloth(knot, knot + along * 0.5, knot + along * 0.7 + drop, knot + drop * 0.8, col, out)
			var fold := col * 0.78
			_cloth(
				knot + along * 0.5,
				knot + along,
				knot + along * 1.5 + drop * 0.7,
				knot + along * 0.7 + drop,
				fold,
				out
			)
		prev = p
