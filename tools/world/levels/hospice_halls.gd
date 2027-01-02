extends "res://tools/world/levels/hospice_camp.gd"
## The hospice's standing buildings (World & Levels tool, not shipped): the chapel, the
## infirmary hall and the pentice on the rath wall, with the walls and slate slopes they share.
## Concept pack: docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.


## Wall along local x from x0 to x1, its face at z, its top from top.call(x).
func _wall(x0: float, x1: float, z: float, thick: float, top: Callable, col: Color) -> void:
	var n := maxi(1, ceili((x1 - x0) / 0.9))
	for k in range(n):
		var a := lerpf(x0, x1, float(k) / n)
		var c := lerpf(x0, x1, float(k + 1) / n)
		KIT.column(
			st, Transform3D(), a, c, z - thick, z, -1.5, top.call(a), top.call(c), col, STONE_DARK
		)


## Side wall along local z.
func _side(x: float, z0: float, z1: float, thick: float, top: Callable, col: Color) -> void:
	var n := maxi(1, ceili((z1 - z0) / 1.1))
	for k in range(n):
		var a := lerpf(z0, z1, float(k) / n)
		var c := lerpf(z0, z1, float(k + 1) / n)
		KIT.column(
			st,
			Transform3D(),
			x - thick * 0.5,
			x + thick * 0.5,
			a,
			c,
			-1.5,
			top.call((a + c) * 0.5),
			top.call((a + c) * 0.5),
			col,
			STONE_DARK
		)


## The tops of a wall from x0 to x1 in lengths of about 0.9 m, for hospice_windows.gd.
func _tops(x0: float, x1: float, top: Callable) -> Array:
	var out := []
	var n := maxi(1, ceili((x1 - x0) / 0.9))
	for k in range(n):
		var a := lerpf(x0, x1, float(k) / n)
		var c := lerpf(x0, x1, float(k + 1) / n)
		out.append([a, c, top.call(a), top.call(c)])
	return out


## A door of upright boards across an arched opening, its face at z.
func _boarded(cut: Array, z: float) -> void:
	var wide: float = cut[1] - cut[0]
	for k in range(5):
		var x: float = cut[0] + wide * (k + 0.5) / 5.0
		var tone := TIMBER * rng.randf_range(0.8, 1.25)
		tone.a = 0.0
		KIT.box(st, Transform3D(), Vector3(x, 1.2, z), Vector3(wide / 5.0 - 0.02, 2.4, 0.06), tone)
	for y in [0.55, 1.55]:
		var strap := Vector3(cut[0] + wide * 0.45, y, z + 0.045)
		KIT.box(st, Transform3D(), strap, Vector3(wide * 0.86, 0.07, 0.03), IRON)
	KIT.box(
		st, Transform3D(), Vector3(cut[1] - 0.2, 1.05, z + 0.06), Vector3(0.1, 0.16, 0.05), IRON
	)


## A slate slope from eaves to ridge in 1 m panels, some fallen in; returns nothing
## where gone.call(i, n) is true.
func _slope(
	x0: float, x1: float, eave: Vector2, ridge: Vector2, out: Vector3, gone: Callable
) -> void:
	var n := ceili((x1 - x0) / 1.0)
	for i in range(n):
		var a := lerpf(x0, x1, float(i) / n)
		var c := lerpf(x0, x1, float(i + 1) / n)
		for j in range(4):
			if gone.call(i, j):
				continue
			var p := eave.lerp(ridge, j / 4.0)
			var q := eave.lerp(ridge, (j + 1) / 4.0)
			# An old roof: it dips between its trusses.
			var dip := 0.14 * sin(i * 1.7) * sin(PI * (j + 0.5) / 4.0)
			KIT.quad(
				st,
				Vector3(a, p.x - dip, p.y),
				Vector3(c, p.x - dip, p.y),
				Vector3(c, q.x - dip, q.y),
				Vector3(a, q.x - dip, q.y),
				SLATE,
				out
			)


func _lm_infirmary() -> void:
	## The hall: 30 m long, limewashed rubble, lancets lit from the wards, a slate
	## roof mended with canvas, a pentice of oak posts along its front.
	var flat := func(_x: float) -> float: return 5.0
	var windows := []
	for x in [-12.6, -9.0, -5.4, 4.2, 7.8, 11.4]:
		windows.append([x - 0.475, x + 0.475, 2.9, 4.7, true])
	var door := [-0.85, 0.85, 0.22, 2.8, true]
	var lamplit: RefCounted = WINDOWS.new(st, _fire(), _lit(), rng)
	lamplit.call("wall", _tops(-15.0, 15.0, flat), windows + [door], 0.0, 0.8, LIMED)
	for cut: Array in windows:
		lamplit.call("glaze", 0.0, cut, 0.3)
	# Two steps up from the court, over the ground that rises behind the wall.
	lamplit.call("ward", door, -0.8, 0.31)
	_wall(-15.0, 15.0, -7.8, 0.8, flat, STONE)
	var gable := func(z: float) -> float: return 5.0 + 4.4 * (1.0 - absf(z + 4.3) / 4.3)
	for x in [-14.6, 14.6]:
		_side(x, -8.6, 0.0, 0.8, gable, STONE)
	var gone := func(i: int, j: int) -> bool:
		return (
			(i in [20, 21, 22] and j in [1, 2]) or (i in [5, 6] and j == 3) or (i == 27 and j > 1)
		)
	_slope(-15.4, 15.4, Vector2(4.9, 0.4), Vector2(9.5, -4.3), Vector3(0, 1, 1), gone)
	var whole := func(_i: int, _j: int) -> bool: return false
	_slope(-15.4, 15.4, Vector2(4.9, -9.0), Vector2(9.5, -4.3), Vector3(0, 1, -1), whole)
	KIT.beam(st, Vector3(-15.4, 9.5, -4.3), Vector3(15.4, 9.5, -4.3), 0.22, STONE_DARK)
	for k in range(26):
		var x := -14.8 + k * 1.18
		KIT.beam(st, Vector3(x, 4.8, 0.2), Vector3(x, 9.3, -4.3), 0.15, TIMBER)
	_sailcloth(Vector2(4.0, 8.4), Vector2(4.9, 0.4), Vector2(9.5, -4.3))
	for x in [-1.35, 1.35]:  # buttresses each side of the ward door
		KIT.column(
			st, Transform3D(), x - 0.35, x + 0.35, 0.0, 0.7, -1.0, 4.2, 4.2, STONE, STONE_DARK
		)
	KIT.box(st, Transform3D(), Vector3(0, 0.0, 0.8), Vector3(2.6, 0.24, 1.2), ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, 0.1, 0.05), Vector3(1.9, 0.24, 0.6), ASHLAR)
	# The pentice, open over the door.
	for part in [[-14.6, -2.0], [2.0, 14.6]]:
		var pg := func(i: int, j: int) -> bool: return (i * 5 + j * 3) % 17 == 3
		_slope(part[0], part[1], Vector2(2.25, 1.9), Vector2(2.85, 0.0), Vector3(0, 1, 0.4), pg)
		KIT.beam(st, Vector3(part[0], 2.2, 1.75), Vector3(part[1], 2.2, 1.75), 0.16, TIMBER)
		var x: float = part[0] + 0.2
		while x < part[1]:
			var foot := gp(x, -1.75, -0.1)
			KIT.beam(st, foot, Vector3(x, 2.15, 1.75), 0.17, TIMBER)
			KIT.beam(st, Vector3(x, 1.6, 1.75), Vector3(x + 0.5, 2.15, 1.75), 0.1, TIMBER)
			x += 3.05
	for x in [-11.6, -7.4, 6.6, 12.6]:
		_pallet(gp(x, -0.75), PI * 0.5)
	for k in range(10):
		_bundle(gp(rng.randf_range(-14, 14), -rng.randf_range(0.5, 1.3)))
	for x in [-5.2, 4.0, 8.6]:
		KIT.prism(st, Transform3D(), gp(x, -0.5), 0.3, 0.26, 0.8, 9, TIMBER, TIMBER)
	_lantern(Vector3(-2.4, 2.2, 1.75))
	_lantern(Vector3(2.4, 2.2, 1.75))


## Old sail stretched over the worst hole in the roof: three cloths sewn edge to edge, slack
## between the ropes that hold it to the eaves and the ridge. `span` is along the roof.
func _sailcloth(span: Vector2, eave: Vector2, ridge: Vector2) -> void:
	const N := 24
	const M := 16
	const LIFT := 0.24
	var out := Vector3(0, 1, 1).normalized()
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / N
		var v := float(j) / M
		# Its edges are drawn in between the lashings.
		var draw_in := 0.16 * absf(sin(u * PI * 4.0)) * (1.0 - 2.0 * v)
		var p := eave.lerp(ridge, lerpf(0.16, 0.8, v) + draw_in * 0.3)
		var side := 0.14 * absf(sin(v * PI * 3.0)) * (1.0 - 2.0 * u)
		var fold := 0.05 * sin(u * 31.0 + 1.6 * sin(v * 5.0)) * sin(PI * v)
		var slack := 0.13 * sin(PI * u) * sin(PI * v)
		var over := Vector3(lerpf(span.x, span.y, u) + side, p.x, p.y)
		return over + out * (LIFT + fold - slack)
	for i in range(N):
		# One cloth is newer than its neighbours, and each seam is a dark doubled hem.
		var tone := CANVAS * ([1.0, 1.22, 0.9][int(i * 3.0 / N)] as float)
		if i in [N / 3, 2 * N / 3]:
			tone *= 0.62
		tone.a = 0.0
		for j in range(M):
			var a: Vector3 = at.call(i, j)
			var c: Vector3 = at.call(i + 1, j)
			var e: Vector3 = at.call(i + 1, j + 1)
			var f: Vector3 = at.call(i, j + 1)
			# KIT.quad turns a face toward the way it is told: give each its own slope.
			var n := (c - a).cross(f - a).normalized()
			KIT.quad(st, a, c, e, f, tone, n if n.dot(out) > 0.0 else -n)
	for k in range(5):
		var i := roundi(N * k / 4.0)
		var low: Vector3 = at.call(i, 0)
		var high: Vector3 = at.call(i, M)
		KIT.beam(st, low, Vector3(low.x, eave.x + 0.02, eave.y + 0.02), 0.035, LINEN * 0.6)
		KIT.beam(st, high, Vector3(high.x, ridge.x + 0.14, ridge.y), 0.035, LINEN * 0.6)


func _lm_hospice_chapel() -> void:
	## Gable to the court with its great window still glazed; the roof half down.
	var gable := func(x: float) -> float:
		var fallen := 1.3 * maxf(0.0, sin(x * 2.3)) if x < -2.4 else 0.0
		return 6.8 + 5.4 * (1.0 - absf(x) / 5.4) - fallen
	var lights := []
	for w in [[-1.45, 4.2], [0.0, 5.5], [1.45, 4.2]]:
		lights.append([w[0] - 0.525, w[0] + 0.525, 3.0, 3.0 + w[1], true])
	var door := [-4.15, -3.05, 0.0, 2.4, true, false]
	var lamplit: RefCounted = WINDOWS.new(st, _fire(), _lit(), rng)
	lamplit.call("wall", _tops(-5.4, 5.4, gable), lights + [door], 0.3, 0.9, STONE)
	for cut: Array in lights:
		lamplit.call("glaze", 0.3, cut, 0.36)
	# The side door is shut: oak boards on strap hinges, set back in its arch.
	_boarded(door, 0.3 - 0.4)
	var broken := func(z: float) -> float: return 6.6 - maxf(0.0, sin(z * 1.9)) * 1.2 + z * 0.25
	for x in [-5.0, 5.0]:
		_side(x, -8.2, -0.6, 0.8, broken, STONE)
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(),
			s * 5.4 - 0.45,
			s * 5.4 + 0.45,
			0.2,
			1.1,
			-1.0,
			4.6,
			4.6,
			STONE,
			STONE_DARK
		)
	var ruin := func(i: int, j: int) -> bool: return i > 2 or (i == 2 and j > 1)
	for s in [-1.0, 1.0]:
		var n := 7
		for i in range(n):
			for j in range(4):
				if ruin.call(i, j):
					continue
				var p := Vector2(5.6, 6.6).lerp(Vector2(0, 11.9), j / 4.0)
				var q := Vector2(5.6, 6.6).lerp(Vector2(0, 11.9), (j + 1) / 4.0)
				var z0 := -0.4 - i * 1.1
				KIT.quad(
					st,
					Vector3(p.x * s, p.y, z0),
					Vector3(p.x * s, p.y, z0 - 1.1),
					Vector3(q.x * s, q.y, z0 - 1.1),
					Vector3(q.x * s, q.y, z0),
					SLATE,
					Vector3(s, 1, 0)
				)
			var t := rng.randf_range(0.45, 1.0)
			var foot := Vector3(5.2 * s, 6.6, -0.8 - i * 1.05)
			KIT.beam(st, foot, foot.lerp(Vector3(0, 11.8, foot.z), t), 0.17, CHAR)
	# Bellcote on the gable, its bell still hung.
	for s in [-0.6, 0.6]:
		KIT.box(st, Transform3D(), Vector3(s, 12.9, -0.15), Vector3(0.36, 1.9, 0.7), ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, 13.95, -0.15), Vector3(1.7, 0.26, 0.8), ASHLAR)
	KIT.cone(st, Transform3D(), Vector3(0, 14.05, -0.15), 0.7, 0.7, 4, ASHLAR)
	KIT.prism(st, Transform3D(), Vector3(0, 12.7, -0.15), 0.34, 0.16, 0.62, 10, BRONZE, BRONZE)
	for k in range(3):  # the chapel steps
		var s := 3.4 - k * 0.45
		KIT.box(
			st,
			Transform3D(),
			gp(0.0, -0.4 - (2 - k) * 0.42, 0.08 + k * 0.13),
			Vector3(s * 2.0, 0.26, 0.46),
			ASHLAR
		)


func _lm_pentice() -> void:
	## Lean-to on the rath wall (east-facing): the alms chest and beds under it.
	for y in [-2.8, 0.0, 2.8, 5.0]:
		KIT.beam(st, gp(2.3, y, -0.1), gp(2.3, y, 2.15), 0.17, TIMBER)
		KIT.beam(st, gp(2.3, y, 2.15), gp(-1.2, y, 3.2), 0.13, TIMBER)
	KIT.beam(st, gp(2.3, -3.0, 2.2), gp(2.3, 5.2, 2.2), 0.17, TIMBER)
	for k in range(8):
		if k == 5:
			continue
		var y0 := -3.0 + k * 1.03
		KIT.quad(
			st,
			gp(2.6, y0, 2.18),
			gp(2.6, y0 + 1.0, 2.18),
			gp(-1.2, y0 + 1.0, 3.3),
			gp(-1.2, y0, 3.3),
			SLATE,
			Vector3(0.4, 1, 0)
		)
	_pallet(gp(0.7, -1.8), PI * 0.5)
	_pallet(gp(0.7, 1.9), PI * 0.5)
	_pallet(gp(0.7, 3.9), PI * 0.5)
	# The alms chest: iron-bound oak on two stones, a candle at each end.
	var c := Transform3D(Basis(), gp(2.9, 0.0, 0.18))
	KIT.box(st, c, Vector3(0, 0.3, 0), Vector3(0.7, 0.55, 1.35), TIMBER)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c * Vector3(0, 0.55, 0)),
		Vector3(0, -0.67, 0),
		0.35,
		0.35,
		1.34,
		10,
		TIMBER * 1.2,
		TIMBER
	)
	for z in [-0.5, 0.0, 0.5]:
		KIT.box(st, c, Vector3(0, 0.42, z), Vector3(0.76, 0.84, 0.07), IRON)
	KIT.box(st, c, Vector3(0.37, 0.45, 0), Vector3(0.05, 0.2, 0.18), BRASS)
	for z in [-0.95, 0.95]:
		for k in range(3):
			_candle(c * Vector3(rng.randf_range(-0.1, 0.3), -0.15, z + k * 0.09))
	_lantern(gp(2.3, 1.4, 2.15))
