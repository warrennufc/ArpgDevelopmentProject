extends "res://tools/world/levels/hospice_pitches.gd"
## The burial garth and what lies round it (World & Levels tool, not shipped): graves,
## physic beds, rag tree, hand cart and the footings of the older ward.
## Concept pack: docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.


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
			if level > 1 and rng.randf() < 0.35:
				var col: Color = [LINEN * 0.7, CLOTHS[2], CLOTHS[0], Color(0.22, 0.06, 0.04, 0.0)][
					rng.randi() % 4
				]
				var side := Vector3(0.07, 0, -0.05)
				var drop := Vector3(0.05, -rng.randf_range(0.35, 0.7), 0.05)
				_cloth(to, to + side, to + side + drop, to + drop, col, Vector3(0.7, 0, 0.7))
		tips = next


func _lm_old_ward() -> void:
	## An older ward, burnt long before the fall: footings and one standing corner.
	var top := func(v: float) -> float:
		return 0.55 + 0.9 * absf(sin(v * 1.3)) + 0.5 * absf(sin(v * 3.1 + 1.0))
	_wall(-9.0, -1.4, 4.4, 0.8, top, STONE)
	_wall(1.6, 9.0, 4.4, 0.8, top, STONE)
	var tall := func(v: float) -> float: return clampf(3.0 - v * 0.22, 0.8, 4.6)
	_wall(-9.0, 9.0, -4.2, 0.8, top, STONE)
	_side(-8.6, -4.6, 4.0, 0.8, top, STONE)
	_side(8.6, -4.6, 4.0, 0.8, tall, STONE)
	for x in [-4.4, 0.0, 4.4]:  # stumps of the ward's pillars
		KIT.prism(st, Transform3D(), gp(x, 0.0, -0.2), 0.42, 0.4, 0.5, 8, ASHLAR, ASHLAR)
		KIT.prism(
			st,
			Transform3D(),
			gp(x, 0.0, 0.3),
			0.3,
			0.28,
			rng.randf_range(0.3, 1.3),
			8,
			ASHLAR,
			ASHLAR
		)
	for k in range(60):
		var at := Vector2(rng.randf_range(-9.5, 9.5), rng.randf_range(-5.0, 5.0))
		var s := rng.randf_range(0.1, 0.3)
		KIT.rubble(
			st, gp(at.x, at.y, 0.04), Vector3(s, s * 0.6, s), Color(0.4, 0.37, 0.32, 0.25), rng
		)
