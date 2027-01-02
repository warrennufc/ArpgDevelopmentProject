extends "res://tools/world/levels/hospice_halls.gd"
## The pitches of the people who serve the town (World & Levels tool, not shipped): forge,
## stall, star table, lamp bench, kitchen and beacon pile.
## Concept pack: docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.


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


func _lm_kitchen() -> void:
	## Cold: a domed bread oven, a cauldron on its crane, a table with nothing on it.
	KIT.prism(st, Transform3D(), gp(0.6, 0.6), 1.35, 1.25, 0.8, 12, STONE_DARK, STONE_DARK)
	KIT.prism(st, Transform3D(), gp(0.6, 0.6, 0.8), 1.2, 0.85, 0.65, 12, STONE, STONE)
	KIT.prism(st, Transform3D(), gp(0.6, 0.6, 1.45), 0.85, 0.2, 0.35, 12, STONE, STONE_DARK)
	_kitchen_roof()
	KIT.box(st, Transform3D(), gp(0.6, -0.66, 0.98), Vector3(0.7, 0.45, 0.2), OPENING)
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(st, gp(-1.5 + cos(a) * 0.7, -0.3 + sin(a) * 0.7), gp(-1.5, -0.3, 1.8), 0.06, IRON)
	KIT.prism(st, Transform3D(), gp(-1.5, -0.3, 0.45), 0.28, 0.42, 0.5, 10, IRON, CHAR)
	KIT.box(st, Transform3D(), gp(2.9, 0.4, 0.75), Vector3(0.8, 0.08, 1.9), TIMBER)
	for sy in [-0.4, 1.2]:
		KIT.beam(st, gp(2.9, sy), gp(2.9, sy, 0.72), 0.1, TIMBER)
	for k in range(5):
		KIT.prism(st, Transform3D(), gp(2.9, -0.3 + k * 0.3, 0.79), 0.07, 0.12, 0.07, 8, CLAY, CHAR)
	for k in range(9):
		KIT.rubble(
			st,
			gp(-1.5 + cos(k * 0.7) * 0.8, -0.3 + sin(k * 0.7) * 0.8, 0.06),
			Vector3(0.18, 0.13, 0.15),
			STONE_DARK,
			rng
		)


## Four posts and a slate lean-to over the oven keep the ash out of the bread. Its low
## side is the far one, or it would hide whoever walks past behind it.
func _kitchen_roof() -> void:
	for q in [Vector2(-0.9, 1.8), Vector2(2.3, 1.8), Vector2(-0.9, -0.5), Vector2(2.3, -0.5)]:
		KIT.beam(st, gp(q.x, q.y), gp(q.x, q.y, 2.1 if q.y > 1.0 else 2.9), 0.15, TIMBER)
	var gone := func(i: int, j: int) -> bool: return i == 2 and j == 0
	_slope(-1.2, 2.6, Vector2(2.15, -2.1), Vector2(3.0, 0.8), Vector3(0, 1, -0.3), gone)
