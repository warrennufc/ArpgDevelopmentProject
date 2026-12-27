extends "res://tools/world/levels/city_star_glass.gd"
## Landmarks of the Act 4 city (World & Levels tool, not shipped), one builder
## per layout landmark "kind", matched to the Rathsolas concept packs:
## docs/art/inspiration/2026-12-20-act4-rathsolas-approach and
## 2026-12-21-act4-rathsolas-high-street. Each landmark becomes Props/LM_<id>, a
## node at the landmark's ground point whose mesh is built in local space
## (local +Z faces plan south, toward the camera side). Landmarks with a
## "block" radius get a collider; the navmesh already leaves them a hole.


func build_all(props: Node) -> void:
	for l in b.z["landmarks"]:
		var at := Vector2(l["pos"][0], l["pos"][1])
		var kind: String = l["kind"]
		if not has_method("_lm_" + kind):
			continue
		_begin(at)
		call("_lm_" + kind)
		_end(props, String(l["id"]), float(l.get("block", 0.0)))
	_crater_rim(props)
	_obstacles(props)


# --- the approach -------------------------------------------------------------


func _lm_wayside_cross() -> void:
	KIT.box(st, Transform3D(), gp(0, 0, 0.2), Vector3(1.0, 0.6, 0.8), STONE_DARK)
	var lean := Transform3D(Basis(Vector3(0, 0, 1), 0.12), gp(0, 0, 0.45))
	KIT.box(st, lean, Vector3(0, 1.5, 0), Vector3(0.36, 3.0, 0.24), CROSS_STONE)
	KIT.box(st, lean, Vector3(0, 2.35, 0), Vector3(1.5, 0.3, 0.24), CROSS_STONE)
	for k in range(10):
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		var p0 := lean * Vector3(cos(a0) * 0.55, 2.35 + sin(a0) * 0.55, 0)
		var p1 := lean * Vector3(cos(a1) * 0.55, 2.35 + sin(a1) * 0.55, 0)
		KIT.beam(st, p0, p1, 0.14, CROSS_STONE)
	KIT.box(st, lean, Vector3(0, 3.1, 0), Vector3(0.5, 0.3, 0.3), CROSS_STONE)


func _lm_cart() -> void:
	## Dropped on its axle where a wheel came off; the load burned to embers.
	var tilt := Transform3D(Basis(Vector3(0, 0, 1), 0.24) * Basis(Vector3.UP, 0.5), gp(0, 0, 0.5))
	KIT.box(st, tilt, Vector3.ZERO, Vector3(1.5, 0.12, 2.8), TIMBER)
	for sx in [-0.72, 0.72]:
		KIT.box(st, tilt, Vector3(sx, 0.25, 0), Vector3(0.08, 0.4, 2.8), TIMBER)
	var wheel := Transform3D(
		tilt.basis * Basis(Vector3(0, 0, 1), PI * 0.5), tilt * Vector3(0.85, 0.05, 0.1)
	)
	KIT.prism(st, wheel, Vector3(0, -0.05, 0), 0.55, 0.55, 0.1, 12, TIMBER, TIMBER)
	KIT.prism(st, Transform3D(), gp(-1.7, -0.9, 0.0), 0.55, 0.55, 0.1, 12, TIMBER, TIMBER)
	KIT.beam(st, tilt * Vector3(-0.5, 0, 1.4), gp(-0.9, -2.9, 0.05), 0.1, TIMBER)
	KIT.beam(st, tilt * Vector3(0.5, 0, 1.4), gp(0.2, -3.0, 0.05), 0.1, TIMBER)
	for k in range(9):
		var v := tilt * Vector3(rng.randf_range(-0.6, 0.6), 0.15, rng.randf_range(-1.2, 1.2))
		KIT.rubble(_fire(), v, Vector3(0.22, 0.08, 0.2), FIRE_IN, rng)
		KIT.rubble(st, v + Vector3(0, 0.05, 0.2), Vector3(0.2, 0.08, 0.2), CHAR, rng)
	for k in range(4):
		KIT.rubble(
			st,
			gp(rng.randf_range(1.0, 2.2), rng.randf_range(-1.5, 1.5), 0.2),
			Vector3(0.32, 0.25, 0.3),
			Color(0.44, 0.37, 0.25, 0.0),
			rng
		)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), gp(2.0, 0.8, 0.3)),
		Vector3.ZERO,
		0.3,
		0.3,
		0.75,
		8,
		TIMBER,
		TIMBER
	)


func _lm_biers() -> void:
	for k in range(2):
		var o := gp(k * 1.4, k * 0.3, 0.05)
		var yaw := Transform3D(Basis(Vector3.UP, 0.3 + k * 0.2), o)
		KIT.box(st, yaw, Vector3.ZERO, Vector3(0.95, 0.08, 2.0), TIMBER)
		var size := Vector3(0.34, 0.22, 0.85) if k == 0 else Vector3(0.24, 0.17, 0.5)
		KIT.rubble(st, yaw * Vector3(0, 0.2, 0), size, LINEN, rng)
		KIT.rubble(st, yaw * Vector3(0, 0.28, -0.75 if k == 0 else -0.45), size * 0.38, LINEN, rng)


func _lm_gibbet() -> void:
	KIT.box(st, Transform3D(), gp(0, 0, 0.25), Vector3(1.0, 0.5, 1.0), STONE_DARK)
	KIT.beam(st, gp(0, 0, 0.3), gp(0, 0, 4.4), 0.28, TIMBER)
	KIT.beam(st, gp(0, 0, 4.1), gp(1.8, 0, 4.1), 0.22, TIMBER)
	KIT.beam(st, gp(0, 0, 3.2), gp(0.9, 0, 4.1), 0.14, TIMBER)
	var c := gp(1.6, 0, 2.2)
	KIT.beam(st, gp(1.6, 0, 4.0), c + Vector3(0, 1.0, 0), 0.05, IRON)
	for k in range(6):
		var a := TAU * k / 6.0
		var o := Vector3(cos(a) * 0.36, 0, sin(a) * 0.36)
		KIT.beam(st, c + o + Vector3(0, -0.9, 0), c + o + Vector3(0, 1.0, 0), 0.04, IRON)
		var o2 := Vector3(cos(a + TAU / 6.0) * 0.36, 0, sin(a + TAU / 6.0) * 0.36)
		KIT.beam(st, c + o + Vector3(0, -0.9, 0), c + o2 + Vector3(0, -0.9, 0), 0.04, IRON)
		KIT.beam(st, c + o + Vector3(0, 1.0, 0), c + o2 + Vector3(0, 1.0, 0), 0.04, IRON)
	for k in range(4):
		KIT.rubble(
			st,
			c + Vector3(rng.randf_range(-0.2, 0.2), -0.8 + k * 0.1, rng.randf_range(-0.2, 0.2)),
			Vector3(0.12, 0.05, 0.08),
			Color(0.62, 0.6, 0.55, 0.0),
			rng
		)


func _lm_burned_camp() -> void:
	for k in range(14):
		var a := TAU * k / 14.0
		KIT.rubble(
			st, gp(cos(a) * 1.1, sin(a) * 1.1, 0.05), Vector3(0.22, 0.12, 0.2), STONE_DARK, rng
		)
	for k in range(10):
		KIT.rubble(
			_fire(),
			gp(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), 0.04),
			Vector3(0.18, 0.06, 0.16),
			FIRE_IN,
			rng
		)
	for k in range(3):
		var a := 0.6 + k * 0.4
		KIT.beam(st, gp(3.0 + cos(a), 1.8 + sin(a), 0.0), gp(3.4, 2.4, 2.2), 0.12, CHAR)
	KIT.beam(st, gp(2.2, 3.0, 0.1), gp(5.0, 0.8, 0.1), 0.14, CHAR)
	var cloth := [
		Color(0.45, 0.14, 0.1, 0.0), Color(0.16, 0.22, 0.38, 0.0), Color(0.44, 0.37, 0.25, 0.0)
	]
	for k in range(7):
		var p := Vector2(rng.randf_range(-4, 4), rng.randf_range(-3.5, 3.5))
		if p.length() < 1.8:
			continue
		KIT.rubble(st, gp(p.x, p.y, 0.15), Vector3(0.35, 0.18, 0.28), cloth[k % 3], rng)
	KIT.prism(st, Transform3D(), gp(-0.2, 0.3, 0.0), 0.32, 0.4, 0.42, 9, IRON, IRON)
	# Hooped shelters round the edge of the camp, burned to their ribs, and what
	# the refugees carried this far. All of it stands off the floor of the fight.
	var ring := [[-8.6, 0.6, 0.2], [-3.6, 7.9, 1.2], [7.6, 6.9, 2.2], [12.4, -6.6, 2.6]]
	for k in range(ring.size()):
		_burned_shelter(Vector2(ring[k][0], ring[k][1]), ring[k][2], cloth[k % 3])
	for k in range(34):
		var a := rng.randf() * TAU
		var p := Vector2(2.0 + cos(a) * rng.randf_range(10.4, 13.0), -2.0 + sin(a) * 9.2)
		if b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y) < 0.4:
			continue
		match k % 4:
			0:
				var cask := Transform3D(Basis(Vector3.UP, a), gp(p.x, p.y))
				KIT.prism(st, cask, Vector3.ZERO, 0.28, 0.26, 0.7, 8, TIMBER, CHAR)
			1:
				KIT.rubble(st, gp(p.x, p.y, 0.18), Vector3(0.4, 0.26, 0.32), cloth[k % 3], rng)
			2:
				var e := p + Vector2(cos(a * 3.0), sin(a * 3.0)) * 1.6
				KIT.beam(st, gp(p.x, p.y, 0.06), gp(e.x, e.y, 0.2), 0.12, CHAR)
			_:
				var o := Transform3D(Basis(Vector3.UP, a), gp(p.x, p.y, 0.25))
				KIT.box(st, o, Vector3.ZERO, Vector3(0.7, 0.5, 0.45), TIMBER)


func _burned_shelter(at: Vector2, yaw: float, cloth: Color) -> void:
	## Four bent hazel hoops on a ridge pole, scorched cloth left on one side.
	var along := Vector2(cos(yaw), sin(yaw))
	var side := Vector2(-along.y, along.x)
	var hoops := []
	for k in range(4):
		var c := at + along * (k * 0.95 - 1.4)
		var pts := []
		for j in range(6):
			var a := PI * j / 5.0
			var q := c + side * cos(a) * 1.25
			pts.append(gp(q.x, q.y, sin(a) * 1.65))
		hoops.append(pts)
		var whole := 5 if k != 2 else 3
		for j in range(whole):
			KIT.beam(st, pts[j], pts[j + 1], 0.09, CHAR)
	KIT.beam(st, hoops[0][2], hoops[3][2], 0.09, CHAR)
	var out := Vector3(side.x, 0.8, -side.y)
	for k in range(3):
		for j in range(2 if k != 1 else 1):
			var dark := cloth * (0.75 if j == 0 else 0.4)
			dark.a = 0.0
			KIT.quad(
				st, hoops[k][j], hoops[k + 1][j], hoops[k + 1][j + 1], hoops[k][j + 1], dark, out
			)
			KIT.quad(
				st, hoops[k][j], hoops[k + 1][j], hoops[k + 1][j + 1], hoops[k][j + 1], dark, -out
			)
	for k in range(5):
		var q := at + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.8))
		KIT.rubble(_fire(), gp(q.x, q.y, 0.05), Vector3(0.16, 0.07, 0.14), COAL, rng)


# --- the walls ----------------------------------------------------------------


func _lm_barbican() -> void:
	## Two drum towers (the east one broken), a gate block with the portcullis
	## jammed half up, the Black Queen's banner rotting on the west drum. All but the
	## west drum sinks out of sight while the hero is under it or just past it.
	opens = true
	var west := Vector2(-5.8, -2.5)
	var east := Vector2(5.8, -2.5)
	var cap_w: float = d.call("cap_at", origin.x + west.x - 3.4, origin.y + west.y + 3.4)
	var hw := clampf(cap_w, 6.0, 12.5)
	KIT.prism(
		st, Transform3D(), lp(west.x, west.y, -1.5), 3.6, 3.3, hw + 1.5, 14, STONE, STONE_DARK
	)
	for k in range(7):
		var a := TAU * (k + 0.5) / 7.0
		var c := lp(west.x + cos(a) * 3.0, west.y + sin(a) * 3.0, hw)
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, -a), c),
			Vector3(0, 0.45, 0),
			Vector3(0.6, 0.9, 1.0),
			STONE
		)
	var tops := []
	for k in range(14):
		tops.append(5.2 + rng.randf() * 2.4 + (1.5 if k in [3, 4, 5] else 0.0))
	KIT.prism(
		st, Transform3D(), lp(east.x, east.y, -1.5), 3.6, 3.4, 8.0, 14, STONE, STONE_DARK, tops
	)
	# Its rubble core and the pier's, met when the gate opens: just under the cut, so no
	# floor or grass shows inside a wall.
	KIT.prism(
		st, Transform3D(), lp(east.x, east.y, -1.0), 3.0, 2.9, 1.9, 14, RUBBLE_CORE, RUBBLE_CORE
	)
	for k in range(26):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 2.6)
		KIT.rubble(
			st,
			lp(east.x + cos(a) * r, east.y + sin(a) * r, 5.0 + rng.randf() * 0.6),
			Vector3(0.5, 0.3, 0.45),
			STONE_DARK,
			rng
		)
	# Gate block: piers either side of the 3.2 m passage, a shallow lintel.
	var gh := minf(hw - 1.5, 8.5)
	KIT.column(st, Transform3D(), -3.5, -1.7, 4.4, -3.2, -1.5, gh, gh, STONE, STONE_DARK)
	KIT.column(st, Transform3D(), 1.7, 3.5, 4.4, -3.2, -1.5, gh, gh, STONE, STONE_DARK)
	KIT.box(st, Transform3D(), lp(2.6, -0.6, 0.0), Vector3(1.7, 1.8, 7.4), RUBBLE_CORE)
	KIT.column(st, Transform3D(), -1.68, 1.7, 4.4, 3.2, 4.5, gh, gh, STONE, STONE_DARK)
	KIT.tri(st, lp(-1.7, 3.15, 4.5), lp(1.7, 3.15, 4.5), lp(0, 3.15, 3.6), OPENING, Vector3.BACK)
	# Portcullis jammed at 2.7 m, one bar bent down.
	for k in range(9):
		var x := -1.55 + k * 0.39
		var bot := 2.7 if k != 6 else 1.6
		KIT.beam(st, lp(x, 3.6, bot), lp(x, 3.6, 4.5), 0.07, IRON)
	for y in [2.9, 3.6, 4.3]:
		KIT.beam(st, lp(-1.6, 3.6, y), lp(1.6, 3.6, y), 0.06, IRON)
	KIT.beam(st, lp(0.79, 3.6, 2.7), lp(1.3, 4.6, 1.2), 0.06, IRON)
	# Armorial plaque over the arch and the banner on the west drum.
	KIT.box(
		st,
		Transform3D(),
		lp(0, 4.45, gh - 1.8),
		Vector3(1.2, 1.0, 0.1),
		Color(0.5, 0.47, 0.41, 0.0)
	)
	var bx := west.x
	var by := west.y - 3.55
	KIT.quad(
		st,
		lp(bx - 0.65, by, hw - 0.6),
		lp(bx + 0.65, by, hw - 0.6),
		lp(bx + 0.65, by, hw - 4.0),
		lp(bx - 0.65, by, hw - 4.6),
		NIGHT_BLUE,
		Vector3.BACK
	)
	KIT.beam(st, lp(bx - 0.8, by + 0.05, hw - 0.55), lp(bx + 0.8, by + 0.05, hw - 0.55), 0.08, IRON)
	for sx in [-0.65, 0.65]:
		KIT.quad(
			st,
			lp(bx + sx - 0.06, by - 0.01, hw - 0.6),
			lp(bx + sx + 0.06, by - 0.01, hw - 0.6),
			lp(bx + sx + 0.06, by - 0.01, hw - 4.3),
			lp(bx + sx - 0.06, by - 0.01, hw - 4.3),
			GILT,
			Vector3.BACK
		)
	# The torn-off gate leaf lying on the causeway: six oak boards broken at one end, held
	# by three iron straps.
	var leaf := Transform3D(Basis(Vector3.UP, 0.35), gp(1.6, -10.0, 0.08))
	var boards: Array[float] = [2.9, 3.0, 2.5, 2.75, 2.05, 1.6]
	for k in range(boards.size()):
		var at := Vector3(-0.725 + k * 0.29, 0.012 * (k % 3), (3.0 - boards[k]) * 0.5)
		var shade := TIMBER * (0.78 + 0.16 * (k * 2 % 5) / 2.0)
		shade.a = TIMBER.a
		KIT.box(st, leaf, at, Vector3(0.26, 0.1, boards[k]), shade)
	for z: float in [1.25, 0.35, -0.55]:
		KIT.box(st, leaf, Vector3(0, 0.075, z), Vector3(1.75, 0.035, 0.11), IRON)


func _lm_breach() -> void:
	## A mound of core rubble and earth filling the fosse, dressed blocks in it.
	for k in range(420):
		var dx := rng.randf_range(-8.5, 8.5)
		var dy := rng.randf_range(-12.0, 9.0)
		var wx := origin.x + dx
		var wy := origin.y + dy
		var s: float = b.field_at(b.sd_walk, wx, wy)
		if s > 4.0:
			continue
		# Broken small where the fight is, and beside it no block may stand high
		# enough to hide a rat.
		var r := rng.randf_range(0.1, 0.2) if s < 0.0 else rng.randf_range(0.3, 1.1)
		r = minf(r, maxf(float(d.call("cap_at", wx, wy)), 0.2))
		var col := STONE_DARK.lerp(STONE, rng.randf())
		if rng.randf() < 0.15:
			KIT.box(
				st,
				Transform3D(
					(
						Basis(Vector3.UP, rng.randf() * TAU)
						* Basis(Vector3(1, 0, 0), rng.randf_range(-0.4, 0.4))
					),
					gp(dx, dy, r * 0.3)
				),
				Vector3.ZERO,
				Vector3(r * 1.6, r * 0.8, r),
				STONE
			)
		else:
			KIT.rubble(st, gp(dx, dy, r * 0.25), Vector3(r, r * 0.6, r * 0.85), col, rng)


# --- the High Street and the square -------------------------------------------


func _lm_stall() -> void:
	var awning: Color = AWNINGS[rng.randi() % AWNINGS.size()]
	var yaw := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), gp(0, 0))
	for p in [Vector2(-1.25, 0.7), Vector2(1.25, 0.7), Vector2(-1.25, -0.7), Vector2(1.25, -0.7)]:
		KIT.beam(
			st,
			yaw * Vector3(p.x, 0, p.y),
			yaw * Vector3(p.x, 2.1 if p.y > 0 else 2.45, p.y),
			0.1,
			TIMBER
		)
	KIT.box(st, yaw, Vector3(0, 0.9, 0), Vector3(2.6, 0.08, 1.3), TIMBER)
	KIT.quad(
		st,
		yaw * Vector3(-1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.5, -0.85),
		yaw * Vector3(-1.45, 2.5, -0.85),
		awning,
		yaw.basis * Vector3(0, 1, 0.3)
	)
	KIT.quad(
		st,
		yaw * Vector3(-1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.5, -0.85),
		yaw * Vector3(-1.45, 2.5, -0.85),
		awning * 0.6,
		-(yaw.basis * Vector3(0, 1, 0.3))
	)
	var goods := [
		Color(0.66, 0.6, 0.48, 0.0),
		Color(0.48, 0.15, 0.1, 0.0),
		Color(0.2, 0.28, 0.14, 0.0),
		Color(0.5, 0.46, 0.36, 0.0)
	]
	for k in range(12):
		KIT.rubble(
			st,
			yaw * Vector3(rng.randf_range(-1.1, 1.1), 1.0, rng.randf_range(-0.5, 0.5)),
			Vector3(0.1, 0.08, 0.1),
			goods[rng.randi() % 4],
			rng
		)
	for k in range(2):
		KIT.prism(st, yaw, Vector3(-1.9 + k * 3.8, 0, 0.3), 0.3, 0.27, 0.75, 8, TIMBER, TIMBER)


func _lm_stall_smashed() -> void:
	## Smashed by the death coach: boards scattered along the line of its charge.
	var awning: Color = AWNINGS[rng.randi() % AWNINGS.size()]
	for k in range(9):
		var a := gp(rng.randf_range(-2.2, 2.2), rng.randf_range(-1.5, 1.5), 0.06)
		var yaw := rng.randf() * TAU
		KIT.beam(
			st, a, a + Vector3(cos(yaw), 0.02, sin(yaw)) * rng.randf_range(0.8, 2.2), 0.1, TIMBER
		)
	KIT.quad(
		st,
		gp(-1.4, -0.8, 0.05),
		gp(1.2, -1.1, 0.05),
		gp(1.6, 0.7, 0.35),
		gp(-1.0, 0.9, 0.1),
		awning,
		Vector3.UP
	)
	KIT.beam(st, gp(-1.2, 0.6), gp(-1.2, 0.6, 0.9), 0.1, TIMBER)
	KIT.beam(st, gp(1.2, 0.6), gp(1.4, 0.9, 1.3), 0.1, TIMBER)
	for k in range(10):
		KIT.rubble(
			st,
			gp(rng.randf_range(-2.5, 2.5), rng.randf_range(-2, 2), 0.06),
			Vector3(0.1, 0.08, 0.1),
			Color(0.66, 0.6, 0.48, 0.0),
			rng
		)


func _lm_market_cross() -> void:
	## Stepped base of worn blocks, socket stone, chamfered shaft, a little
	## gabled tabernacle head; votive candles all over the steps.
	var radii := [2.6, 2.1, 1.6, 1.1]
	for k in range(4):
		KIT.prism(
			st,
			Transform3D(Basis(Vector3.UP, PI / 8.0)),
			Vector3(0, -0.3 + k * 0.32, 0),
			radii[k],
			radii[k] - 0.05,
			0.32 + (0.3 if k == 0 else 0.0),
			8,
			CROSS_STONE,
			CROSS_STONE
		)
	KIT.box(st, Transform3D(), Vector3(0, 1.3, 0), Vector3(0.85, 0.6, 0.85), CROSS_STONE)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3.UP, PI / 8.0)),
		Vector3(0, 1.6, 0),
		0.2,
		0.15,
		3.6,
		8,
		CROSS_STONE,
		CROSS_STONE
	)
	KIT.box(st, Transform3D(), Vector3(0, 5.55, 0), Vector3(0.62, 0.8, 0.62), CROSS_STONE)
	for k in range(4):
		var basis := Basis(Vector3.UP, k * PI * 0.5)
		KIT.quad(
			st,
			basis * Vector3(-0.18, 5.4, 0.32),
			basis * Vector3(0.18, 5.4, 0.32),
			basis * Vector3(0.18, 5.8, 0.32),
			basis * Vector3(-0.18, 5.8, 0.32),
			OPENING,
			basis * Vector3.BACK
		)
	KIT.cone(
		st, Transform3D(Basis(Vector3.UP, PI / 4.0)), Vector3(0, 5.95, 0), 0.5, 0.55, 4, CROSS_STONE
	)
	KIT.beam(st, Vector3(0, 6.5, 0), Vector3(0, 6.85, 0), 0.08, CROSS_STONE)
	for k in range(46):
		var step := rng.randi_range(0, 3)
		var a := rng.randf() * TAU
		var r: float = float(radii[step]) - rng.randf_range(0.1, 0.35)
		var y := 0.02 + step * 0.32 + (0.3 if step == 0 else 0.0) - 0.3 + 0.32
		var c := Vector3(cos(a) * r, y, sin(a) * r)
		KIT.box(
			st,
			Transform3D(),
			c + Vector3(0, 0.05, 0),
			Vector3(0.05, 0.1, 0.05),
			Color(0.8, 0.76, 0.66, 0.0)
		)
		KIT.box(_fire(), Transform3D(), c + Vector3(0, 0.14, 0), Vector3(0.03, 0.06, 0.03), FIRE_IN)
	var rags := [
		Color(0.48, 0.14, 0.1, 0.0), Color(0.6, 0.45, 0.13, 0.0), Color(0.62, 0.6, 0.55, 0.0)
	]
	for k in range(5):
		var a := TAU * k / 5.0
		var c := Vector3(cos(a) * 0.44, 1.4, sin(a) * 0.44)
		KIT.quad(
			st,
			c,
			c + Vector3(0.06, 0, 0.06),
			c + Vector3(0.08, -0.45, 0.1),
			c + Vector3(0.0, -0.4, 0.02),
			rags[k % 3],
			Vector3(cos(a), 0, sin(a))
		)


func _lm_tholsel() -> void:
	## Arcade of five pointed arches under a burned hall; the west half of the
	## roof still on, the east half fallen in; an empty bellcote. Abbey Street
	## runs behind it, so the camera rule sets how high the hall may stand.
	var w := 20.0
	var dd := 9.0
	var hh := minf(8.0, _cap_along(w, -dd))
	var rise := minf(3.0, _cap_along(w, -dd * 0.5) - hh)
	var sill := 4.5
	var head := minf(hh - 0.5, 6.4)
	var piers := 6
	var arch_w := (w - piers * 1.0) / 5.0
	var x := -w * 0.5
	for k in range(piers):
		KIT.column(st, Transform3D(), x, x + 1.0, -0.8, 0.0, -1.5, hh, hh, STONE, STONE_DARK)
		x += 1.0
		if k < 5:
			KIT.column(st, Transform3D(), x, x + arch_w, -0.8, 0.0, 3.7, hh, hh, STONE, STONE_DARK)
			KIT.tri(
				st,
				Vector3(x, 2.7, 0.01),
				Vector3(x, 3.7, 0.01),
				Vector3(x + arch_w * 0.5, 3.7, 0.01),
				STONE,
				Vector3.BACK
			)
			KIT.tri(
				st,
				Vector3(x + arch_w, 2.7, 0.01),
				Vector3(x + arch_w * 0.5, 3.7, 0.01),
				Vector3(x + arch_w, 3.7, 0.01),
				STONE,
				Vector3.BACK
			)
			# Hall window above, burned out; the two east ones glow.
			var lit := k >= 3
			var wt := _fire() if lit else st
			KIT.quad(
				wt,
				Vector3(x + arch_w * 0.3, sill, 0.02),
				Vector3(x + arch_w * 0.7, sill, 0.02),
				Vector3(x + arch_w * 0.7, head, 0.02),
				Vector3(x + arch_w * 0.3, head, 0.02),
				FIRE_IN if lit else OPENING,
				Vector3.BACK
			)
			x += arch_w
	KIT.column(
		st, Transform3D(), -w * 0.5, w * 0.5, -0.8, -3.4, 3.6, 4.1, 4.1, STONE_DARK, STONE_DARK
	)
	KIT.quad(
		st,
		Vector3(-w * 0.5, 0, -3.3),
		Vector3(w * 0.5, 0, -3.3),
		Vector3(w * 0.5, 3.6, -3.3),
		Vector3(-w * 0.5, 3.6, -3.3),
		OPENING,
		Vector3.BACK
	)
	KIT.column(
		st, Transform3D(), -w * 0.5, w * 0.5, -dd, -dd + 0.8, -1.5, hh, hh, STONE, STONE_DARK
	)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5 - (0.8 if sx > 0 else 0.0)
		for k in range(6):
			var z0 := -dd + dd * k / 6.0
			var z1 := -dd + dd * (k + 1) / 6.0
			var gl := hh + rise * (1.0 - absf(z0 + dd * 0.5) / (dd * 0.5))
			var gr := hh + rise * (1.0 - absf(z1 + dd * 0.5) / (dd * 0.5))
			KIT.column(
				st,
				Transform3D(Basis(Vector3.UP, 0)),
				x0,
				x0 + 0.8,
				z0,
				z1,
				-1.5,
				minf(gl, gr),
				minf(gl, gr),
				STONE,
				STONE_DARK
			)
	# West half roof, east half charred rafters.
	for side in [1.0, -1.0]:
		var e0 := (
			Vector3(-w * 0.5 - 0.3, hh - 0.2, 0.4)
			if side > 0
			else Vector3(-w * 0.5 - 0.3, hh - 0.2, -dd - 0.4)
		)
		var e1 := Vector3(-0.5, hh - 0.2, e0.z)
		var r0 := Vector3(-w * 0.5 - 0.3, hh + rise + 0.1, -dd * 0.5)
		var r1 := Vector3(-0.5, hh + rise + 0.1, -dd * 0.5)
		KIT.quad(st, e0, e1, r1, r0, Color(0.14, 0.145, 0.165, 0.12), Vector3(0, 1, side))
	for k in range(8):
		var xr := 0.6 + k * 1.15
		if k % 3 == 2:
			continue
		KIT.beam(
			st,
			Vector3(xr, hh - 0.1, 0.0),
			Vector3(
				xr, hh + rise * rng.randf_range(0.5, 1.0), -dd * 0.5 * rng.randf_range(0.6, 1.0)
			),
			0.18,
			CHAR
		)
		KIT.beam(
			st, Vector3(xr, hh - 0.1, -dd), Vector3(xr, hh + rise - 0.2, -dd * 0.5), 0.18, CHAR
		)
	var bell_top := _cap_along(w, -dd * 0.5 + 0.7)
	# Bellcote on the west gable, its bell fallen into the arcade.
	KIT.column(
		st,
		Transform3D(),
		-w * 0.5 - 0.1,
		-w * 0.5 + 0.9,
		-dd * 0.5 - 0.7,
		-dd * 0.5 + 0.7,
		hh + rise - 0.2,
		minf(hh + rise + 1.4, bell_top),
		minf(hh + rise + 1.4, bell_top),
		STONE,
		STONE
	)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3(0, 0, 1), 1.5)),
		Vector3(4.0, -0.4, -1.8),
		0.55,
		0.3,
		0.8,
		10,
		BRONZE,
		BRONZE
	)
	for k in range(8):
		KIT.rubble(
			_fire(),
			Vector3(-4.0 + rng.randf_range(-0.7, 0.7), 0.1, -2.0 + rng.randf_range(-0.6, 0.6)),
			Vector3(0.25, 0.1, 0.2),
			FIRE_IN,
			rng
		)


## The most a wall across this landmark (w wide, at local depth z) may rise.
func _cap_along(w: float, z: float) -> float:
	var cap := 99.0
	for k in range(9):
		var x := origin.x + w * (k / 8.0 - 0.5)
		cap = minf(cap, float(d.call("cap_at", x, origin.y - z)))
	return cap


func _lm_well() -> void:
	KIT.prism(st, Transform3D(), Vector3(0, -0.2, 0), 1.1, 1.05, 1.0, 12, STONE, OPENING)
	for sx in [-1.0, 1.0]:
		KIT.beam(st, Vector3(sx, 0.7, 0), Vector3(sx, 2.0, 0), 0.14, TIMBER)
	KIT.beam(st, Vector3(-1.1, 1.85, 0), Vector3(1.1, 1.85, 0), 0.12, TIMBER)
	KIT.beam(st, Vector3(0.2, 1.85, 0), Vector3(0.2, 1.1, 0), 0.03, Color(0.4, 0.34, 0.24, 0.0))
	KIT.prism(st, Transform3D(), Vector3(0.2, 0.85, 0), 0.16, 0.19, 0.28, 8, TIMBER, TIMBER)


func _lm_pillory() -> void:
	KIT.box(st, Transform3D(), Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), STONE_DARK)
	KIT.beam(st, Vector3(0, 0.3, 0), Vector3(0, 2.1, 0), 0.2, TIMBER)
	KIT.box(st, Transform3D(), Vector3(0, 1.55, 0), Vector3(1.5, 0.32, 0.12), TIMBER)
	for x in [-0.45, 0.0, 0.45]:
		KIT.quad(
			st,
			Vector3(x - 0.07, 1.48, 0.07),
			Vector3(x + 0.07, 1.48, 0.07),
			Vector3(x + 0.07, 1.62, 0.07),
			Vector3(x - 0.07, 1.62, 0.07),
			OPENING,
			Vector3.BACK
		)


func _lm_brazier() -> void:
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(
			st,
			Vector3(cos(a) * 0.45, 0, sin(a) * 0.45),
			Vector3(cos(a) * 0.2, 0.95, sin(a) * 0.2),
			0.05,
			IRON
		)
	KIT.prism(st, Transform3D(), Vector3(0, 0.85, 0), 0.22, 0.45, 0.32, 10, IRON, IRON)
	for k in range(9):
		KIT.rubble(
			_fire(),
			Vector3(rng.randf_range(-0.25, 0.25), 1.15, rng.randf_range(-0.25, 0.25)),
			Vector3(0.13, 0.07, 0.11),
			FIRE_IN,
			rng
		)


func _lm_slip() -> void:
	## Worn steps across the narrow slip (low: the hero walks over them).
	var dir := Vector2(-11.0, 4.0).normalized()
	var side := Vector2(-dir.y, dir.x)
	for k in range(4):
		var c := dir * (k * 1.6 - 2.4)
		var a := gp(c.x + side.x * 1.4, c.y + side.y * 1.4, 0.05)
		var e := gp(c.x - side.x * 1.4, c.y - side.y * 1.4, 0.05)
		KIT.beam(st, a, e, 0.16, STONE_DARK)


func _lm_alchemists_hall() -> void:
	## The Solasi alchemists' hall: a burned stone hall with a furnace stack, its
	## yard strewn with crucibles, an alembic and star-glass vials (cold light).
	var w := 15.0
	var dd := 9.0
	var hh := 7.5
	for k in range(int(w / 1.0)):
		var x0 := -w * 0.5 + k
		var top := hh + 2.5 * (1.0 - absf(x0 + 0.5) / (w * 0.5)) - rng.randf() * 0.6
		KIT.column(
			st,
			Transform3D(),
			x0,
			x0 + 1.0,
			-0.7,
			0.0,
			-1.5,
			top,
			top,
			Color(0.58, 0.45, 0.41, 0.5),
			STONE_DARK
		)
	KIT.column(
		st, Transform3D(), -w * 0.5, w * 0.5, -dd, -dd + 0.7, -1.5, hh, hh, STONE, STONE_DARK
	)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5 - (0.7 if sx > 0 else 0.0)
		KIT.column(st, Transform3D(), x0, x0 + 0.7, -dd, 0.0, -1.5, hh, hh, STONE, STONE_DARK)
	for x in [-5.0, -1.5, 2.0, 5.5]:
		KIT.quad(
			st,
			Vector3(x - 0.5, 0, 0.02),
			Vector3(x + 0.5, 0, 0.02),
			Vector3(x + 0.5, 2.4, 0.02),
			Vector3(x - 0.5, 2.4, 0.02),
			OPENING,
			Vector3.BACK
		)
		KIT.quad(
			st,
			Vector3(x - 0.4, 3.8, 0.02),
			Vector3(x + 0.4, 3.8, 0.02),
			Vector3(x + 0.4, 5.4, 0.02),
			Vector3(x - 0.4, 5.4, 0.02),
			OPENING,
			Vector3.BACK
		)
	KIT.prism(
		st,
		Transform3D(),
		Vector3(-w * 0.5 + 1.4, -1.0, -dd + 1.4),
		1.3,
		0.9,
		14.0,
		10,
		STONE,
		STONE_DARK
	)
	for k in range(6):
		KIT.beam(
			st,
			Vector3(-6.0 + k * 2.2, hh, 0.0),
			Vector3(-6.0 + k * 2.2, hh + rng.randf_range(0.8, 2.4), -dd * 0.5),
			0.16,
			CHAR
		)
	# Yard: 13 m south of the hall front.
	var copper := Color(0.45, 0.28, 0.15, 0.0)
	for k in range(9):
		var p := gp(rng.randf_range(-8, 8), rng.randf_range(-20, -6), 0.0)
		KIT.prism(
			st,
			Transform3D(),
			p,
			0.18,
			0.25,
			0.3,
			8,
			Color(0.3, 0.26, 0.22, 0.0),
			Color(0.08, 0.07, 0.06, 0.0)
		)
	var al := gp(-3.0, -10.0, 0.0)
	KIT.rubble(st, al + Vector3(0, 0.35, 0), Vector3(0.35, 0.35, 0.35), copper, rng)
	KIT.beam(st, al + Vector3(0, 0.6, 0), al + Vector3(0.9, 0.3, 0.2), 0.06, copper)
	for k in range(14):
		var p := gp(rng.randf_range(-7, 7), rng.randf_range(-19, -5), 0.0)
		KIT.crystal(
			_glass(),
			p,
			Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3)),
			rng.randf_range(0.15, 0.35),
			0.05,
			GLASS_VEIN,
			rng.randf()
		)
	for k in range(16):
		var p := gp(rng.randf_range(-7, 7), rng.randf_range(-19, -5), 0.02)
		var yaw := rng.randf() * TAU
		var a := p + Vector3(cos(yaw), 0, sin(yaw)) * 0.15
		var c := p + Vector3(cos(yaw + 1.6), 0, sin(yaw + 1.6)) * 0.12
		KIT.quad(st, p, a, a + c - p, c, Color(0.7, 0.66, 0.56, 0.0), Vector3.UP)


func _lm_bell_tower_ruin() -> void:
	var tops := [7.5, 5.5, 8.6, 6.2]
	for s in range(4):
		var basis := Basis(Vector3.UP, s * PI * 0.5)
		for k in range(4):
			var x0 := -3.0 + k * 1.5
			var t: float = float(tops[s]) - rng.randf() * 2.0 - k * 0.4
			KIT.column(
				st, Transform3D(basis), x0, x0 + 1.5, 2.3, 3.0, -1.5, t, t, STONE, STONE_DARK
			)
	KIT.beam(st, Vector3(-2.5, 5.0, 0), Vector3(1.5, 3.2, 2.6), 0.24, CHAR)
	KIT.beam(st, Vector3(2.0, 4.6, -1.0), Vector3(-0.5, 0.4, 3.6), 0.24, CHAR)
	for k in range(60):
		var p := gp(rng.randf_range(-5, 5), rng.randf_range(-7, -2), 0.0)
		var r := rng.randf_range(0.2, 0.7)
		KIT.rubble(
			st,
			p + Vector3(0, r * 0.25, 0),
			Vector3(r, r * 0.6, r),
			STONE_DARK.lerp(STONE, rng.randf()),
			rng
		)


func _lm_fallen_bell() -> void:
	## On its side, mouth to the viewer, split from the lip up.
	var xf := Transform3D(
		Basis(Vector3.UP, -0.45) * Basis(Vector3(0, 0, 1), 1.32), Vector3(0, 1.02, 0)
	)
	# Lip, sound bow, waist, shoulder, crown: [height, radius].
	var rings := [
		[-0.95, 1.2],
		[-0.8, 1.17],
		[-0.6, 0.98],
		[-0.2, 0.82],
		[0.4, 0.71],
		[0.72, 0.62],
		[0.86, 0.42]
	]
	for i in range(rings.size() - 1):
		var foot := Vector3(0, rings[i][0], 0)
		var tall: float = rings[i + 1][0] - rings[i][0]
		var tone := BRONZE.lightened(0.07) if i in [1, 4] else BRONZE
		KIT.prism(st, xf, foot, rings[i][1], rings[i + 1][1], tall, 24, tone, BRONZE)
	for k in range(24):
		# The rim's thickness, then the dark inside.
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		var lip := Vector3(0, -0.95, 0)
		var out := xf.basis * Vector3.DOWN
		KIT.quad(
			st,
			xf * (lip + p0 * 1.2),
			xf * (lip + p1 * 1.2),
			xf * (lip + p1 * 1.05),
			xf * (lip + p0 * 1.05),
			BRONZE.lightened(0.12),
			out
		)
		KIT.tri(
			st,
			xf * (lip + p0 * 1.05),
			xf * (lip + p1 * 1.05),
			xf * Vector3(0, 0.3, 0),
			OPENING,
			out
		)
	for x in [-0.16, 0.16]:
		# The loops it hung by.
		KIT.box(st, xf, Vector3(x, 1.0, 0), Vector3(0.1, 0.3, 0.34), BRONZE)
	KIT.beam(st, xf * Vector3(0.1, 0.2, 0), xf * Vector3(0.5, -1.0, 0.1), 0.1, IRON)
	KIT.beam(st, xf * Vector3(0.62, -0.96, 1.0), xf * Vector3(0.52, 0.1, 0.62), 0.05, OPENING)


func _lm_round_tower() -> void:
	KIT.prism(
		st,
		Transform3D(),
		Vector3(0, -1.5, 0),
		2.7,
		2.25,
		23.5,
		16,
		Color(0.46, 0.44, 0.4, 1.0),
		STONE_DARK
	)
	KIT.cone(st, Transform3D(), Vector3(0, 22.0, 0), 2.45, 3.6, 16, Color(0.36, 0.35, 0.33, 1.0))
	var door := Vector3(0, 3.2, 2.62)
	KIT.quad(
		st,
		door + Vector3(-0.4, 0, 0),
		door + Vector3(0.4, 0, 0),
		door + Vector3(0.4, 1.8, 0),
		door + Vector3(-0.4, 1.8, 0),
		OPENING,
		Vector3.BACK
	)
	for k in range(4):
		var a := TAU * k / 4.0 + 0.4
		var n := Vector3(cos(a), 0, sin(a))
		var c := n * 2.32 + Vector3(0, 19.8, 0)
		var sd := Vector3(-n.z, 0, n.x) * 0.25
		KIT.quad(
			st, c - sd, c + sd, c + sd + Vector3(0, 1.0, 0), c - sd + Vector3(0, 1.0, 0), OPENING, n
		)


func _lm_cathedral() -> void:
	## Roofless great church: lancet windows and buttresses along the south wall
	## (the side the camera sees), a squat crossing tower, the east gable.
	var w := 36.0
	var dd := 12.0
	var hh := 11.0
	var n := 12
	for k in range(n):
		var x0 := -w * 0.5 + w * k / n
		var x1 := -w * 0.5 + w * (k + 1) / n
		var t := hh - (rng.randf() * 2.5 if k > 8 else rng.randf() * 0.5)
		KIT.column(st, Transform3D(), x0, x1, -1.0, 0.0, -1.5, t, t, STONE, STONE_DARK)
		KIT.column(st, Transform3D(), x0, x1, -dd, -dd + 1.0, -1.5, hh, hh, STONE, STONE_DARK)
		if k % 2 == 1 and k < n - 1:
			var xc := x1
			KIT.column(
				st, Transform3D(), xc - 0.6, xc + 0.6, 0.0, 1.2, -1.5, 6.5, 5.5, STONE, STONE
			)
		else:
			var xc := (x0 + x1) * 0.5
			KIT.quad(
				st,
				Vector3(xc - 0.55, 2.6, 0.02),
				Vector3(xc + 0.55, 2.6, 0.02),
				Vector3(xc + 0.55, 7.6, 0.02),
				Vector3(xc - 0.55, 7.6, 0.02),
				OPENING,
				Vector3.BACK
			)
			KIT.tri(
				st,
				Vector3(xc - 0.55, 7.6, 0.02),
				Vector3(xc + 0.55, 7.6, 0.02),
				Vector3(xc, 8.7, 0.02),
				OPENING,
				Vector3.BACK
			)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5 - (1.0 if sx > 0 else 0.0)
		for k in range(6):
			var z0 := -dd + dd * k / 6.0
			var z1 := -dd + dd * (k + 1) / 6.0
			var g := hh + 5.0 * (1.0 - absf((z0 + z1) * 0.5 + dd * 0.5) / (dd * 0.5))
			KIT.column(st, Transform3D(), x0, x0 + 1.0, z0, z1, -1.5, g, g, STONE, STONE_DARK)
	for k in range(3):
		var zc := -dd * 0.5 + (k - 1) * 2.0
		var ht := 9.0 if k == 1 else 7.5
		KIT.quad(
			st,
			Vector3(w * 0.5 + 0.02, 2.5, zc - 0.5),
			Vector3(w * 0.5 + 0.02, 2.5, zc + 0.5),
			Vector3(w * 0.5 + 0.02, ht, zc + 0.5),
			Vector3(w * 0.5 + 0.02, ht, zc - 0.5),
			OPENING,
			Vector3.RIGHT
		)
	# Crossing tower.
	var tx := 5.0
	var th := 19.0
	for s in range(4):
		var basis := Basis(Vector3.UP, s * PI * 0.5)
		var o := Vector3(tx, 0, -dd * 0.5)
		KIT.column(
			st, Transform3D(basis, o), -4.2, 4.2, 3.4, 4.2, hh - 1.0, th, th, STONE, STONE_DARK
		)
		for m in range(5):
			var x0 := -4.0 + m * 1.7
			KIT.column(
				st,
				Transform3D(basis, o),
				x0,
				x0 + 0.85,
				3.6,
				4.2,
				th,
				th + 0.9,
				th + 0.9,
				STONE,
				STONE
			)
		KIT.quad(
			st,
			o + basis * Vector3(-0.5, 14.5, 4.22),
			o + basis * Vector3(0.5, 14.5, 4.22),
			o + basis * Vector3(0.5, 17.0, 4.22),
			o + basis * Vector3(-0.5, 17.0, 4.22),
			OPENING,
			basis * Vector3.BACK
		)
	for k in range(70):
		var p := Vector3(
			rng.randf_range(-w * 0.45, w * 0.45), 0.0, rng.randf_range(-dd + 1.5, -1.5)
		)
		var r := rng.randf_range(0.3, 0.9)
		KIT.rubble(
			st,
			p + Vector3(0, r * 0.2, 0),
			Vector3(r, r * 0.55, r),
			STONE_DARK.lerp(STONE, rng.randf()),
			rng
		)


func _lm_graveyard() -> void:
	## Ledger slabs lie flat in the grass, so the fight runs over them; upright
	## stones and little crosses stand only off the floor, round its edge.
	for k in range(90):
		var p := Vector2(rng.randf_range(-13, 21), rng.randf_range(-13, 9))
		var s: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if s > 2.4 or (s < 0.3 and k % 3 != 0):
			continue
		var tilt := (
			Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
			* Basis(Vector3(1, 0, 0), rng.randf_range(-0.12, 0.12))
		)
		if s < 0.3:
			KIT.box(
				st,
				Transform3D(Basis(Vector3.UP, rng.randf_range(-0.35, 0.35)), gp(p.x, p.y, 0.01)),
				Vector3.ZERO,
				Vector3(0.7, 0.12, 1.6),
				Color(0.4, 0.39, 0.36, 0.25)
			)
		else:
			var lean := tilt * Basis(Vector3(0, 0, 1), rng.randf_range(-0.2, 0.2))
			KIT.box(
				st,
				Transform3D(lean, gp(p.x, p.y, 0.0)),
				Vector3(0, 0.45, 0),
				Vector3(0.6, 0.9, 0.14),
				Color(0.4, 0.39, 0.36, 0.25)
			)
			if k % 4 == 1:
				var arm := Vector3(0.95, 0.2, 0.14)
				var at := Transform3D(lean, gp(p.x, p.y, 0.0))
				KIT.box(st, at, Vector3(0, 0.75, 0), arm, Color(0.4, 0.39, 0.36, 0.25))
