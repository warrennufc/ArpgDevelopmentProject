extends "res://tools/world/levels/hospice_camp.gd"
## Landmarks and camp dressing of the Hospice of the Last Lantern (World & Levels
## tool, not shipped), matched to the concept pack
## docs/art/inspiration/2026-12-25-act4-hospice-last-lantern and to real places
## named in docs/art/inspiration/reference/act4-rathsolas.md: a stone "lantern of
## the dead", and a pilgrims' hospital like St John's at Newtown Trim. Local +Z
## faces plan south, toward the camera side. Tall pieces stand on the north and
## west sides, so nothing here hides the court. Original work.


func build_all(props: Node) -> void:
	super(props)
	# A lantern's own stone must not shade the light it holds.
	var body := props.get_node("LM_last_lantern/Mesh") as MeshInstance3D
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var h: Dictionary = b.z["hospice"]
	for i in range(h["tents"].size()):
		var t: Array = h["tents"][i]
		_begin(Vector2(t[0], t[1]))
		_tent(t[2], CLOTHS[int(t[3])], CLOTHS[(int(t[3]) + 2) % 4], t.size() > 4)
		# A tent pitched on the walking floor is solid; one behind its edge need not be.
		var on_floor: bool = b.field_at(b.sd_walk, t[0], t[1]) < 0.0
		_end(props, "tent_%02d" % i, 1.5 if on_floor else 0.0)
	_build_yard(props, h["yard"])
	for i in range(h["lantern_posts"].size()):
		_begin(Vector2(h["lantern_posts"][i][0], h["lantern_posts"][i][1]))
		_lantern_post()
		_end(props, "lantern_post_%02d" % i, 0.18)
	for i in range(h["candles"].size()):
		var c: Array = h["candles"][i]
		_begin(Vector2(c[0], c[1]))
		for k in range(int(c[3])):
			var a := rng.randf() * TAU
			var r := float(c[2]) * sqrt(rng.randf())
			_candle(gp(cos(a) * r, sin(a) * r))
		_end(props, "candles_%02d" % i, 0.0)
	for i in range(h["hearths"].size()):
		_begin(Vector2(h["hearths"][i][0], h["hearths"][i][1]))
		_hearth(h["hearths"][i][2])
		_end(props, "hearth_%02d" % i, float(h["hearths"][i][2]) + 0.1)


## No crater here, and the layout's obstacles are the hearths and posts above.
func _crater_rim(_props: Node) -> void:
	pass


func _obstacles(_props: Node) -> void:
	pass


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


func _lm_last_lantern() -> void:
	## A lantern of the dead: worn steps, a clustered shaft, a glazed stone head.
	var y := 0.0
	for s: Array in [[1.7, 0.3], [1.32, 0.28], [0.98, 0.28]]:
		STONEWORK.step(st, y, s[0], s[1], rng)
		y += s[1]
		# Candles crowd together where people knelt, and the wax runs over the edge.
		for k in range(int(s[0] * 4.0)):
			var mid := TAU * (k + rng.randf_range(0.0, 0.7)) / int(s[0] * 4.0)
			var out := Vector3(cos(mid), 0, sin(mid))
			STONEWORK.wax(st, out * s[0] * 0.86 + Vector3(0, y, 0), out, s[0] * 0.95, rng)
			for c in range(rng.randi_range(2, 5)):
				var a := mid + rng.randf_range(-0.11, 0.11) / float(s[0])
				var r: float = s[0] * rng.randf_range(0.8, 0.89)
				_candle(Vector3(cos(a) * r, y, sin(a) * r))
	STONEWORK.step(st, y, 0.66, 0.5, rng)
	STONEWORK.shaft(st, y + 0.5, 3.0, 5, rng)
	STONEWORK.band(st, y + 0.5, 0.45, 0.2)
	STONEWORK.band(st, y + 2.0, 0.4, 0.13)
	STONEWORK.band(st, y + 3.4, 0.5, 0.18)
	STONEWORK.band(st, y + 3.56, 0.68, 0.17)
	var h := y + 3.73
	KIT.box(_fire(), Transform3D(), Vector3(0, h + 0.5, 0), Vector3(0.56, 0.86, 0.56), PANE_HOT)
	for sx in [-0.4, 0.4]:
		for sz in [-0.4, 0.4]:
			KIT.box(st, Transform3D(), Vector3(sx, h + 0.5, sz), Vector3(0.15, 1.0, 0.15), ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, h + 1.05, 0), Vector3(1.04, 0.14, 1.04), ASHLAR)
	for k in range(4):
		var turn := Transform3D(Basis(Vector3.UP, k * PI * 0.5), Vector3(0, h, 0))
		KIT.beam(st, turn * Vector3(-0.36, 0.72, 0.42), turn * Vector3(0, 1.02, 0.42), 0.1, ASHLAR)
		KIT.beam(st, turn * Vector3(0.36, 0.72, 0.42), turn * Vector3(0, 1.02, 0.42), 0.1, ASHLAR)
		KIT.tri(
			st,
			turn * Vector3(-0.5, 1.12, 0.52),
			turn * Vector3(0.5, 1.12, 0.52),
			turn * Vector3(0, 1.62, 0.52),
			ASHLAR,
			turn.basis * Vector3.BACK
		)
		KIT.box(st, turn, Vector3(0, 0.5, 0.31), Vector3(0.04, 0.9, 0.04), IRON)
	KIT.cone(st, Transform3D(), Vector3(0, h + 1.12, 0), 0.62, 1.25, 8, ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, h + 2.55, 0), Vector3(0.07, 0.5, 0.07), ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, h + 2.6, 0), Vector3(0.32, 0.07, 0.07), ASHLAR)
	# Staves the pilgrims leave when they arrive, and small bundles at the foot.
	for k in range(9):
		var a := 3.45 + k * 0.19 + rng.randf_range(-0.06, 0.06)
		var foot := gp(cos(a) * 1.9, sin(a) * 1.9)
		var lean := a + rng.randf_range(-0.25, 0.25)
		var rest := Vector3(cos(lean) * 0.58, rng.randf_range(1.3, 1.5), -sin(lean) * 0.58)
		KIT.beam(st, foot, foot.lerp(rest, rng.randf_range(1.0, 1.25)), 0.042, TIMBER)
	_rag_line(Vector3(0, y + 2.9, 0), gp(-5.4, -8.6, 2.5))
	_rag_line(Vector3(0, y + 2.9, 0), gp(7.6, 13.0, 2.3))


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


func _lm_broken_gate() -> void:
	## The rath's inner gate: the north drum stands, the south drum and the arch
	## came down across each other. The way through is a clear 4.2 m.
	var north := gp(-0.9, 6.0)
	KIT.prism(
		st, Transform3D(), north + Vector3(0, -1.0, 0), 3.05, 2.85, 1.9, 18, STONE_DARK, STONE_DARK
	)
	KIT.prism(st, Transform3D(), north, 2.85, 2.7, 9.4, 18, STONE, STONE_DARK)
	KIT.prism(
		st, Transform3D(), north + Vector3(0, 9.4, 0), 2.95, 2.95, 0.5, 18, ASHLAR, STONE_DARK
	)
	for k in range(9):
		if k in [3, 7]:
			continue
		var turn := Transform3D(Basis(Vector3.UP, TAU * k / 9.0), north + Vector3(0, 9.9, 0))
		KIT.box(st, turn, Vector3(0, 0.4, 2.62), Vector3(1.05, 0.8, 0.5), ASHLAR)
		KIT.box(st, turn, Vector3(0, 0.95, 2.62), Vector3(0.55, 0.35, 0.5), ASHLAR)
	for y in [2.4, 5.6]:
		for a in [0.3, 1.2]:
			var turn := Transform3D(Basis(Vector3.UP, a), north)
			KIT.box(st, turn, Vector3(0, y, 2.78), Vector3(0.14, 1.0, 0.1), OPENING)
	# The springing of the lost arch, still bonded into the drum.
	for k in range(5):
		var t := k * 0.24
		KIT.box(
			st,
			Transform3D(
				Basis(Vector3.RIGHT, -t),
				north + Vector3(0.6, 3.7 + 1.9 * sin(t), 2.7 + 1.9 * (1.0 - cos(t)))
			),
			Vector3.ZERO,
			Vector3(1.6, 0.52, 0.5),
			ASHLAR
		)
	# Pilgrim cloth where the Queen's banner hung.
	for k in range(4):
		var a := 0.55 + k * 0.22
		var turn := Transform3D(Basis(Vector3.UP, a), north + Vector3(0, 6.9, 0))
		var l := rng.randf_range(1.8, 3.0)
		_cloth(
			turn * Vector3(-0.28, 0, 2.86),
			turn * Vector3(0.28, 0, 2.86),
			turn * Vector3(0.22, -l, 2.98),
			turn * Vector3(-0.24, -l * 0.9, 2.96),
			[LINEN, Color(0.42, 0.11, 0.08, 0.0), CLOTHS[0], Color(0.12, 0.17, 0.3, 0.0)][k],
			turn.basis * Vector3.BACK
		)
	var south := Vector2(-0.6, -5.9)
	var stub := minf(2.4, float(d.call("cap_at", origin.x - 0.6, origin.y - 4.0)))
	var tops := []
	for k in range(17):
		tops.append(maxf(0.7, stub * (0.65 + 0.35 * sin(k * 1.9))))
	KIT.prism(
		st,
		Transform3D(),
		gp(south.x, south.y, -0.5),
		2.7,
		2.6,
		1.6,
		16,
		STONE,
		STONE_DARK,
		tops.slice(0, 17)
	)
	for k in range(330):
		var a := rng.randf() * TAU
		var r := 3.9 * sqrt(rng.randf())
		var p := south + Vector2(cos(a) * r * 1.2, sin(a) * r)
		if b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y) < 0.35:
			continue
		var s := rng.randf_range(0.12, 0.38)
		var lift := maxf(0.0, 1.5 * (1.0 - r / 4.0)) * rng.randf_range(0.4, 1.0)
		KIT.rubble(
			st,
			gp(p.x, p.y, lift),
			Vector3(s, s * 0.65, s * 0.8),
			Color(0.42, 0.39, 0.34, 0.25),
			rng
		)
	for k in range(70):
		var p := Vector2(rng.randf_range(-6, 6), rng.randf_range(-4.5, 4.5))
		var walk: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if walk < -0.9:
			continue
		var s := rng.randf_range(0.08, 0.22)
		KIT.rubble(
			st, gp(p.x, p.y, 0.03), Vector3(s, s * 0.6, s), Color(0.4, 0.37, 0.32, 0.25), rng
		)


func _lm_dusk_gate() -> void:
	## The way on: a postern in the hall yard's wall, its leaves gone, half shut
	## with carts' timber and pales; watch lanterns this side, star-glass beyond.
	var z := -4.0
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(),
			s * 3.0 - 1.15,
			s * 3.0 + 1.15,
			z - 1.5,
			z + 1.5,
			-1.5,
			6.6,
			6.6,
			STONE,
			STONE_DARK
		)
		KIT.column(
			st,
			Transform3D(),
			s * 3.0 - 1.3,
			s * 3.0 + 1.3,
			z - 1.65,
			z + 1.65,
			6.6,
			6.9,
			6.9,
			ASHLAR,
			STONE_DARK
		)
		for m in [-0.8, 0.8]:
			KIT.box(
				st,
				Transform3D(),
				Vector3(s * 3.0 + m, 7.3, z + 1.2),
				Vector3(0.6, 0.8, 0.5),
				ASHLAR
			)
			KIT.box(
				st,
				Transform3D(),
				Vector3(s * 3.0 + m, 7.3, z - 1.2),
				Vector3(0.6, 0.8, 0.5),
				ASHLAR
			)
	# A pointed arch of voussoirs carrying a wall-walk.
	for s in [-1.0, 1.0]:
		for k in range(6):
			var t0 := k / 6.0
			var t1 := (k + 1) / 6.0
			var p := Vector3(s * 1.9 * (1.0 - t0 * t0), 3.1 + 1.7 * sin(t0 * PI * 0.5), z)
			var q := Vector3(s * 1.9 * (1.0 - t1 * t1), 3.1 + 1.7 * sin(t1 * PI * 0.5), z)
			for dz in [-1.1, -0.35, 0.4, 1.15]:
				KIT.beam(
					st,
					p + Vector3(0, 0.2, dz),
					q + Vector3(0, 0.2, dz),
					0.76,
					ASHLAR if dz > 1 else STONE
				)
	KIT.box(st, Transform3D(), Vector3(0, 5.75, z), Vector3(3.8, 0.9, 2.6), STONE)
	# The barricade, pulled aside: a stake horse each side of the way, and what else the
	# watch had to hand leaning on the gate.
	_stake_horse(Vector2(-3.0, -0.9), Vector2(-5.2, 0.5))
	_stake_horse(Vector2(2.4, 0.3), Vector2(4.6, -1.1))
	for k in range(3):
		var x := 2.45 + k * 0.42
		KIT.beam(st, gp(x, 1.7), gp(x + 0.12, 2.28, 2.3 - k * 0.35), 0.14, TIMBER)
	for s in [-1.0, 1.0]:
		# The watch lantern's post: its lamp is in the layout's lights.
		var px := -4.4 if s < 0 else 3.4
		KIT.beam(st, gp(px - s * 0.35, -2.4), gp(px - s * 0.35, -2.4, 2.85), 0.13, TIMBER)
		KIT.beam(st, gp(px - s * 0.4, -2.4, 2.75), gp(px + 0.1, -2.4, 2.78), 0.09, TIMBER)
		_lantern(gp(px, -2.4, 2.76))
	var wheel := Transform3D(Basis(Vector3.RIGHT, 1.25), gp(-2.75, 2.1, 0.62))
	for k in range(12):
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		KIT.beam(
			st,
			wheel * Vector3(cos(a0) * 0.6, 0, sin(a0) * 0.6),
			wheel * Vector3(cos(a1) * 0.6, 0, sin(a1) * 0.6),
			0.09,
			TIMBER
		)
		if k % 2 == 0:
			KIT.beam(
				st,
				wheel * Vector3.ZERO,
				wheel * Vector3(cos(a0) * 0.6, 0, sin(a0) * 0.6),
				0.05,
				TIMBER
			)


## Crossed, sharpened stakes through a beam: they stand on their own feet, so the horse can
## be dragged across the way. `from` and `to` are the beam's ends in local metres.
func _stake_horse(from: Vector2, to: Vector2) -> void:
	const BEAM_UP := 0.72
	var along := (to - from).normalized()
	var across := along.orthogonal()
	KIT.beam(st, gp(from.x, from.y, BEAM_UP), gp(to.x, to.y, BEAM_UP), 0.17, TIMBER)
	for k in range(6):
		var mid := from.lerp(to, 0.08 + k * 0.168)
		var side := across * (0.62 if k % 2 == 0 else -0.62)
		var foot := gp(mid.x + side.x, mid.y + side.y, -0.05)
		var through := gp(mid.x, mid.y, BEAM_UP) - foot
		var tip := foot + through * rng.randf_range(1.75, 2.1)
		KIT.beam(st, foot, tip, 0.11, TIMBER)
		KIT.beam(st, tip, tip + through.normalized() * 0.14, 0.05, STRAW)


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
