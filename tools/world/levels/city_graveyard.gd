extends "res://tools/world/levels/city_carving.gd"
## The cathedral close of Rathsolas (World & Levels tool, not shipped): a city churchyard
## the living stopped tending the night the star fell. Worn ledgers lie flush in the grass
## of the fight; the crosses, tombs and headstones stand in family groups round it, and by
## the north-east corner the last graves were being dug when the fire came.
##
## References, and what is matched from each:
## - the tombs of St Canice's, Kilkenny and the O'Tunney weepers of Jerpoint Abbey: chest
##   tombs with ogee arcades, a saint standing in every bay, a knight in bascinet and mail
##   on the lid with a hound under his feet;
## - the scripture crosses of Monasterboice and Ahenny: stepped base, panelled shaft,
##   pierced ring, hollowed armpits, a little shrine-roofed cap;
## - ledger slabs of the 13th to 16th century (Athassel, Kilcooley): interlace borders, a
##   ringed cross on a stepped foot, an effigy worn to an outline by feet.
##
## Everything is written in the landmark's space (x east, z south). A "face" frame has its
## local Y out of the carved face and its local Z up, so one plate() cuts ledgers, headstones
## and crosses alike. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const LIME := Color(0.74, 0.72, 0.66, 0.21)
const ROUGH := Color(0.62, 0.6, 0.55, 0.25)
## Ledgers keep close to the value of the trodden grass round them.
const LEDGER := Color(0.5, 0.455, 0.405, 0.21)
const HOLLOW := Color(0.075, 0.068, 0.075, 0.0)
const IRON := Color(0.1, 0.09, 0.09, 0.0)
const RUST := Color(0.2, 0.115, 0.075, 0.0)
const SOIL := Color(0.27, 0.2, 0.15, 0.0)
const PIT := Color(0.012, 0.009, 0.01, 0.0)
const OAK := Color(0.27, 0.19, 0.125, 0.0)
const YEW := Color(0.25, 0.255, 0.255, 0.0)
const YEW_DARK := Color(0.1, 0.1, 0.1, 0.0)
const LINEN := Color(0.55, 0.52, 0.45, 0.0)
const CIRCLE := Vector2(0.0, TAU)
## How a ledger is carved.
const PLAIN := 0
const CROSS := 1
const EFFIGY := 2
const INCISED := 3
## The ledgers on the floor: plan x, y of the middle, yaw, carving, cracked.
## They lie head to the west, in three broken rows with quiet grass between.
const LEDGERS := [
	[[197.3, 239.4, 0.05, PLAIN, 0]],
	[[197.2, 242.4, 0.07, PLAIN, 1], [197.5, 245.6, -0.06, INCISED, 0]],
	[[203.3, 241.2, 0.03, PLAIN, 1], [203.1, 246.9, -0.05, EFFIGY, 0]],
	[[203.0, 249.9, -0.08, INCISED, 1]],
	[[209.0, 238.7, 0.06, INCISED, 0]],
	[[208.9, 245.4, 0.05, CROSS, 1], [209.2, 246.95, -0.05, PLAIN, 0]],
	[[209.1, 250.2, 0.1, PLAIN, 1]],
]
## Headstones off the floor, in family rows: x, y, height, shape, yaw, lean back, lean aside.
## The west row by the snapped cross, those behind the knight's tomb against the shade of the
## cathedral, the south row (low enough not to hide the fight) and the east corner.
const HEADSTONES := [
	[[189.2, 248.5, 1.15, 0, -0.35, 0.08, 0.1], [189.4, 249.6, 0.95, 1, -0.3, -0.16, -0.05]],
	[[189.3, 250.7, 1.2, 2, -0.42, 0.05, 0.14], [195.6, 259.5, 1.25, 0, -0.5, 0.06, -0.1]],
	[[196.9, 259.1, 1.05, 2, -0.4, 0.15, 0.05]],
	[[206.9, 232.4, 0.85, 1, -0.45, 0.1, 0.08]],
	[[208.2, 232.1, 1.0, 0, -0.35, -0.08, -0.12], [209.5, 232.3, 0.9, 2, -0.5, 0.18, 0.05]],
	[[218.2, 245.2, 0.85, 0, -0.5, 0.08, -0.14], [218.3, 246.4, 1.0, 1, -0.4, -0.1, 0.06]],
	[[218.1, 247.6, 0.75, 3, -0.5, 0.05, 0.1]],
]


static func graveyard(landmark: RefCounted) -> void:
	var script := load("res://tools/world/levels/city_graveyard.gd") as GDScript
	var close: RefCounted = script.new(landmark)
	close.call("_build")


func _build() -> void:
	for row: Array in LEDGERS:
		for l: Array in row:
			_ledger(_lay(l[0], l[1], l[2]), l[3], l[4] == 1)
	_opened_ledger()
	for row: Array in HEADSTONES:
		for h: Array in row:
			value = 0.78 if float(h[1]) < 240.0 else 1.0
			_headstone(h)
	value = 1.0
	_north_side()
	_west_corner()
	value = 0.62  # a pool of light lies on the south side
	_chest_tomb(Transform3D(Basis(Vector3.UP, -0.1), _stand(202.4, 231.9)), 0.8, false)
	value = 1.0
	_last_graves()


func _north_side() -> void:
	# The whole cross, proud against the shade of the cathedral.
	var at := _stand(207.6, 255.7)
	value = 1.12
	_high_cross(at, -0.62, 1.26)
	value = 1.0
	_chest_tomb(Transform3D(Basis(Vector3.UP, 0.06), _stand(197.4, 255.9)), 1.0, true)
	_railed_plot(Transform3D(Basis(Vector3.UP, -0.08), _stand(193.4, 257.6)))
	_yew(_stand(212.9, 259.4), 0.78)


func _west_corner() -> void:
	# The snapped cross: its foot still stands, its shaft and head lie where they fell.
	var at := _stand(193.9, 253.5)
	_cross_base(Transform3D(Basis(Vector3.UP, -0.5), at), 0.95)
	var face := _face(at + Vector3(0, 0.84, 0), -0.5, 0.05, -0.04)
	_cross_shaft(face, 0.95, 0.0, 0.95, true)
	lm.call("_raven", face * Vector3(0.1, 0.0, 0.98), 2.4)
	var lie := _stand(191.2, 253.3)
	var bed := Basis(Vector3.UP, -0.5)
	var piece := Transform3D(bed * Basis(Vector3.RIGHT, 0.08), lie + Vector3(0, 0.14, 0))
	_cross_shaft(piece, 0.95, 1.15, 2.1, false)
	lie = _stand(190.7, 251.9)
	var tipped := bed * Basis(Vector3.RIGHT, 0.34) * Basis(Vector3.BACK, 0.1)
	_cross_head(Transform3D(tipped, lie + Vector3(0, 0.3, 0)), 0.95)
	for k in range(5):
		var p := Vector2(192.6, 252.5) + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 1.1
		var size := Vector3(0.2, 0.13, 0.16) * rng.randf_range(0.6, 1.2)
		KIT.rubble(st, _stand(p.x, p.y) + Vector3(0, 0.05, 0), size, ROUGH * 0.85, rng)


func _ledger(o: Transform3D, carving: int, cracked: bool) -> void:
	## A grave slab trodden flush: 2.1 by 1 m, tapering to the feet as the old ones do.
	var hl := rng.randf_range(0.99, 1.08)
	var hw := rng.randf_range(0.47, 0.53)
	var feet := hw * rng.randf_range(0.8, 0.92)
	var chip := rng.randf_range(0.04, 0.2)
	var worn := rng.randf_range(0.04, 0.16)
	var outline := _pts([-hl, worn - hw, chip - hl, -hw, hl, -feet, hl, feet - worn * 0.8])
	outline.append_array(_pts([hl - chip, feet, -hl, hw]))
	var col := _tone(LEDGER, 0.07)
	# Damp earth in the joint round it.
	var bed := Transform2D().scaled(Vector2(1.03, 1.07)) * outline
	plate(o, bed, -0.1, 0.012, _times(SOIL, 0.62))
	if not cracked:
		plate(o, outline, -0.08, 0.045, col, 0.02)
		_carve(o, carving, hl, minf(hw, feet), col)
		return
	var x := rng.randf_range(-0.25, 0.3)
	var bend := rng.randf_range(-0.16, 0.16)
	var tear := [Vector2(x - bend, -1.0), Vector2(x + 0.05, 0.0), Vector2(x + bend, 1.0)]
	for s: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for t: Vector2 in tear:
			side.append(t + Vector2(s * 0.014, 0.0))
		side.append_array(_pts([s * 2.0, 1.0, s * 2.0, -1.0]))
		var turn := (
			Basis(Vector3.BACK, s * 0.012) * Basis(Vector3.UP, s * rng.randf_range(0.0, 0.03))
		)
		var sunk := Transform3D(turn, Vector3.ZERO)
		for part in Geometry2D.intersect_polygons(outline, side):
			plate(o * sunk, part, -0.08, 0.042, _tone(col, 0.04), 0.018)
	_carve(o, carving, hl, minf(hw, feet), col)


func _carve(o: Transform3D, carving: int, hl: float, hw: float, col: Color) -> void:
	var field := Rect2(-hl + 0.07, -hw + 0.06, hl * 2.0 - 0.14, hw * 2.0 - 0.12)
	var pale := _times(col, 1.16)
	var deep := _times(col, 0.66)
	var y := 0.049
	match carving:
		PLAIN:
			# Only the line cut round its edge is left.
			var c := field.grow(-0.03)
			var p := _rect(c.position.x, c.end.x, c.position.y, c.end.y)
			for k in range(4):
				_ribbon(o, p[k], p[(k + 1) % 4], 0.03, y, deep)
		CROSS:
			_inlay(o, field, y, _times(col, 0.74))
			var x0 := field.position.x + 0.06
			var x1 := field.end.x - 0.06
			var z := field.end.y - 0.055
			for s: float in [-1.0, 1.0]:
				_knot(o, Vector2(x0, s * z), Vector2(x1, s * z), 0.1, y + 0.006, pale)
			_ledger_cross(o, field, y, pale)
		EFFIGY:
			_inlay(o, field, y, _times(col, 0.74))
			_worn_effigy(o, y, pale)
		INCISED:
			# A long-stemmed cross with leafed ends, cut in with a point.
			var h := Vector2(-hl * 0.45, 0.0)
			_ribbon(o, Vector2(h.x - 0.36, 0), Vector2(hl - 0.3, 0), 0.055, y, deep)
			_ribbon(o, h + Vector2(0, -0.3), h + Vector2(0, 0.3), 0.055, y + 0.001, deep)
			for e: Vector2 in [Vector2(-0.36, 0), Vector2(0, -0.3), Vector2(0, 0.3)]:
				var d := e.normalized()
				for s: float in [-1.0, 1.0]:
					var tip := h + e - d * 0.06 + d.orthogonal() * s * 0.1
					_ribbon(o, h + e - d * 0.02, tip, 0.045, y + 0.002, deep)
			_ribbon(o, Vector2(hl - 0.3, -0.2), Vector2(hl - 0.3, 0.2), 0.055, y, deep)
			_ribbon(o, Vector2(hl - 0.18, -0.28), Vector2(hl - 0.18, 0.28), 0.055, y, deep)


func _ledger_cross(o: Transform3D, field: Rect2, y: float, pale: Color) -> void:
	var x := field.position.x + 0.5
	var foot_x := field.end.x
	for k in range(4):
		var a := k * PI * 0.5
		var h := Vector2(y, y + 0.016)
		_ring(o, Vector2(x, 0), Vector2(0.17, 0.235), h, pale, Vector2(a + 0.3, a + 1.27))
	var parts := [[x - 0.38, foot_x - 0.26, 0.065], [x - 0.065, x + 0.065, 0.27]]
	parts.append([foot_x - 0.26, foot_x - 0.17, 0.17])
	parts.append([foot_x - 0.17, foot_x - 0.06, 0.26])
	for p: Array in parts:
		plate(o, _rect(p[0], p[1], -p[2], p[2]), y, y + 0.022, pale)


func _worn_effigy(o: Transform3D, y: float, pale: Color) -> void:
	## A burgess in a long gown, feet together, hands joined: worn to an outline by feet.
	var halo := PackedVector2Array()
	var head := PackedVector2Array()
	for k in range(10):
		var d := Vector2.from_angle(TAU * k / 10.0)
		halo.append(Vector2(-0.68, 0) + d * Vector2(0.2, 0.25))
		head.append(Vector2(-0.67, 0) + d * Vector2(0.15, 0.115))
	plate(o, halo, y, y + 0.006, _times(pale, 0.84))
	plate(o, head, y, y + 0.024, pale)
	var gown := _pts([-0.52, 0.07, -0.45, 0.24, -0.28, 0.29, 0.0, 0.22, 0.2, 0.2])
	gown.append_array(_pts([0.72, 0.28, 0.78, 0.2, 0.88, 0.1]))
	for i in range(gown.size() - 1, -1, -1):
		gown.append(gown[i] * Vector2(1, -1))
	plate(o, gown, y, y + 0.018, pale, 0.012)
	var deep := _times(pale, 0.62)
	for s: float in [-1.0, 1.0]:
		_ribbon(o, Vector2(-0.32, s * 0.19), Vector2(-0.08, s * 0.16), 0.022, y + 0.02, deep)
		_ribbon(o, Vector2(-0.08, s * 0.16), Vector2(-0.24, s * 0.02), 0.022, y + 0.02, deep)
		_ribbon(o, Vector2(0.14, s * 0.05), Vector2(0.74, s * 0.09), 0.022, y + 0.02, deep)
		_ribbon(o, Vector2(0.1, s * 0.12), Vector2(0.72, s * 0.19), 0.018, y + 0.02, deep)


func _opened_ledger() -> void:
	## Somebody lifted this one aside to lay one more in an old grave. The pit is paint
	## on a flat patch: the camera never turns, so it is drawn as it looks from there.
	var o := _lay(197.3, 250.35, 0.06)
	_pit(o, 1.0, 0.44, 0.8, 0.02)
	for k in range(26):
		var z := -0.5 - absf(rng.randfn(0.0, 0.22))
		var at := o * Vector3(rng.randf_range(-1.0, 1.0), 0.02, z)
		var size := Vector3(0.13, 0.06, 0.11) * rng.randf_range(0.5, 1.1)
		KIT.rock(st, at, size, _tone(SOIL, 0.15), rng)
	_ledger(_lay(197.75, 248.95, -0.34), PLAIN, false)


func _pit(o: Transform3D, hl: float, hw: float, deep: float, y: float) -> void:
	## An open grave seen from the game camera: each point takes the colour of what the
	## eye meets in the hole behind it, the far walls fading into black.
	var slide := o.basis.inverse() * Vector3(1.01, 0.0, 1.01) * deep
	var nx := 14
	var nz := 8
	var at := []
	var cols := []
	for i in range(nx + 1):
		for j in range(nz + 1):
			var p := Vector3(lerpf(-hl, hl, float(i) / nx), y, lerpf(-hw, hw, float(j) / nz))
			var west := (p.x + hl) / slide.x
			var north := (p.z + hw) / slide.z
			var wall := 0.72 if west < north else 1.15
			var down := clampf(minf(west, north), 0.0, 1.0)
			at.append(o * p)
			cols.append(_times(SOIL, wall).lerp(PIT, pow(down, 0.42)))
	st.set_normal(o.basis.y)
	for i in range(nx):
		for j in range(nz):
			var a := i * (nz + 1) + j
			var c := a + nz + 1
			for k: int in [a, c, c + 1, a, c + 1, a + 1]:
				st.set_color(cols[k])
				st.add_vertex(at[k])


func _headstone(h: Array) -> void:
	var high: float = h[2]
	var w := high * rng.randf_range(0.3, 0.35)
	var o := _face(_stand(h[0], h[1]), h[4], h[5], h[6])
	var thick := 0.17
	var col := _tone(ROUGH if h[3] == 3 else LIME, 0.12)
	var shape := _stone_outline(int(h[3]), w, high)
	plate(o, shape, 0.0, thick, col, 0.03)
	# The back, for the shadow it throws and the sliver seen when it leans.
	var behind := o * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO)
	plate(behind, Transform2D.FLIP_X * shape, 0.0, 0.01, _times(col, 0.8))
	var y := thick + 0.004
	match int(h[3]):
		0:
			var z := high - w * 1.05
			var pale := _times(col, 1.14)
			_ring(o, Vector2(0, z), Vector2(w * 0.5, w * 0.72), Vector2(y, y + 0.03), pale, CIRCLE)
			plate(o, _rect(-0.05, 0.05, high * 0.3, high - 0.1), y, y + 0.045, pale)
			plate(o, _rect(-w * 0.8, w * 0.8, z - 0.05, z + 0.05), y, y + 0.045, pale)
		1:
			_panel(o, Rect2(-w * 0.6, high * 0.28, w * 1.2, high * 0.44), y, true)
		2:
			for k in range(4):
				var z := high * (0.34 + 0.1 * k)
				var half := w * (0.68 if k < 3 else 0.45)
				_ribbon(o, Vector2(-half, z), Vector2(half, z), 0.03, y, _times(col, 0.5))


static func _stone_outline(shape: int, w: float, high: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(w, -0.25), Vector2(w * 1.02, high - w)])
	match shape:
		0:  # a plain round head
			for k in range(1, 8):
				var d := Vector2.from_angle(PI * k / 8.0)
				out.append(Vector2(d.x * w * 1.02, high - w + d.y * w))
		1:  # square shoulders and a round head between them
			out.append(Vector2(w, high - w * 0.62))
			for k in range(7):
				var d := Vector2.from_angle(PI * k / 6.0)
				out.append(Vector2(d.x * w * 0.68, high - w * 0.62 + d.y * w * 0.62))
			out.append(Vector2(-w, high - w * 0.62))
		2:  # a low pointed gable
			out.append_array(_pts([w, high - w * 0.5, 0.0, high, -w, high - w * 0.5]))
		_:  # snapped off
			out.append_array(_pts([w * 0.5, high * 0.96, w * 0.1, high * 0.82]))
			out.append_array(_pts([w * -0.45, high * 0.88, w * -0.9, high * 0.6]))
	out.append(Vector2(-w * 1.02, high * 0.55 if shape == 3 else high - w))
	out.append(Vector2(-w, -0.25))
	return out


func _high_cross(at: Vector3, yaw: float, s: float) -> void:
	_cross_base(Transform3D(Basis(Vector3.UP, yaw), at), s)
	var face := _face(at + Vector3(0, 0.88 * s, 0), yaw, -0.02, 0.025)
	_cross_shaft(face, s, 0.0, 2.1, false)
	_cross_head(face * Transform3D(Basis(), Vector3(0, 0, 2.72 * s)), s)


func _frustum(o: Transform3D, r0: float, r1: float, y0: float, y1: float, col: Color) -> void:
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for q: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		lo.append(o * Vector3(q.x * r0, y0, q.y * r0))
		hi.append(o * Vector3(q.x * r1, y1, q.y * r1))
	for k in range(4):
		var j := (k + 1) % 4
		_poly([lo[k], lo[j], hi[j], hi[k]], col, (lo[k] + lo[j]) * 0.5 - o * Vector3(0, y0, 0))
	_poly(hi, _times(col, 1.12), o.basis.y)


func _panel(face: Transform3D, r: Rect2, y: float, upright: bool) -> void:
	## A sunk panel of plaitwork: one strand pair up it, or two along it.
	_inlay(face, r, y, _times(LIME, 0.56))
	var c := r.get_center()
	if upright:
		var wide := r.size.x * 0.86
		_knot(face, Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), wide, y + 0.008, LIME)
		return
	for s: float in [-0.25, 0.25]:
		var z := c.y + s * r.size.y
		_knot(face, Vector2(r.position.x, z), Vector2(r.end.x, z), r.size.y * 0.44, y + 0.008, LIME)


func _cross_base(o: Transform3D, s: float) -> void:
	_frustum(o, 1.02 * s, 0.98 * s, -0.3, 0.2 * s, _tone(ROUGH, 0.05))
	_frustum(o, 0.82 * s, 0.56 * s, 0.2 * s, 0.9 * s, LIME)
	# An interlace panel on each of its two faces toward the camera.
	for turn: float in [0.0, -PI * 0.5]:
		var at := o * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		var b := at.basis * Basis(Vector3.BACK, atan2(0.26, 0.7))
		b = b * Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
		var face := Transform3D(b, at * Vector3(0.69 * s, 0.55 * s, 0))
		_panel(face, Rect2(-0.5 * s, -0.24 * s, s, 0.46 * s), 0.006, false)


func _cross_shaft(face: Transform3D, s: float, from: float, to: float, jagged: bool) -> void:
	## The shaft between two heights (of 2.1), panel over panel; `jagged` breaks its top.
	var w0 := lerpf(0.37, 0.27, from / 2.1) * s
	var w1 := lerpf(0.37, 0.27, to / 2.1) * s
	var high := (to - from) * s
	var d := 0.2 * s
	var outline := _pts([-w0, 0.0, w0, 0.0, w1, high])
	if jagged:
		outline.append_array(_pts([w1 * 0.3, high + 0.16, w1 * -0.4, high - 0.14]))
	outline.append(Vector2(-w1, high + (0.05 if jagged else 0.0)))
	plate(face, outline, -d, d, LIME, 0.045 * s)
	plate(face, outline, -d - 0.005, -d, LIME)
	var panels := maxi(1, roundi(high / (0.68 * s)))
	for k in range(panels):
		var a := high * (k + 0.09) / panels
		var b := high * (k + 0.91) / panels - (0.12 if jagged else 0.0)
		var w := lerpf(w0, w1, (k + 0.5) / panels) - 0.1 * s
		if k % 2 == 1:
			_panel(face, Rect2(-w, a, w * 2.0, b - a), d + 0.005, true)
			continue
		_inlay(face, Rect2(-w, a, w * 2.0, b - a), d + 0.005, _times(LIME, 0.56))
		for x: float in [-0.5, 0.5]:
			_figure(face, Vector2(x * w, a), d, (b - a) * 0.92, _times(LIME, 1.06))
	# Plaitwork down the side that is seen.
	var lean := Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.RIGHT, atan2(w0 - w1, high))
	var side := face * Transform3D(lean, Vector3(0, 0, high * 0.5))
	var strip := Rect2(-0.13 * s, high * -0.42, 0.26 * s, high * 0.84)
	_panel(side, strip, (w0 + w1) * 0.5 + 0.006, true)


func _figure(face: Transform3D, at: Vector2, y: float, high: float, col: Color) -> void:
	## A robed figure in low relief, big-headed: as the carvers did.
	var half := [-0.17, 0.0, 0.17, 0.0, 0.145, 0.62, 0.05, 0.72, -0.05, 0.72, -0.145, 0.62]
	var on := Transform2D(0.0, Vector2(high, high), 0.0, at + Vector2(0, 0.02))
	plate(face, on * _pts(half), y, y + 0.05, col, 0.02)
	var head := PackedVector2Array()
	for k in range(6):
		head.append(at + Vector2(0, high * 0.84) + Vector2.from_angle(TAU * k / 6.0) * high * 0.13)
	plate(face, head, y, y + 0.06, col, 0.02)


func _cross_head(o: Transform3D, s: float) -> void:
	## Head of a ringed cross round the middle of its arms: hollowed armpits, pierced ring,
	## a boss, and the little shrine on top.
	var arm := PackedVector2Array()
	for k in range(4):
		var reach := 0.98 if k % 2 == 0 else (0.9 if k == 1 else 0.68)
		var half := [0.25, 0.25, 0.42, 0.17, 0.66, 0.2, reach, 0.26, reach, -0.26, 0.66, -0.2]
		for p in _pts(half + [0.42, -0.17]):
			arm.append(Vector2(p.x, -p.y).rotated(k * PI * 0.5) * s)
	var d := 0.19 * s
	plate(o, arm, -d, d, LIME, 0.04 * s)
	plate(o, arm, -d - 0.005, -d, LIME)
	for k in range(4):
		var a := k * PI * 0.5
		var r := Vector2(0.56, 0.78) * s
		_ring(o, Vector2.ZERO, r, Vector2(-d, d) * 0.72, LIME, Vector2(a + 0.2, a + 1.37))
	for k in range(3):  # the sunk field of each arm
		var on := o * Transform3D(Basis(Vector3.UP, (1 - k) * PI * 0.5), Vector3.ZERO)
		_panel(on, Rect2(-0.1 * s, 0.38 * s, 0.2 * s, 0.48 * s), d + 0.005, true)
	var rim := Vector2(0.17, 0.25) * s
	_ring(o, Vector2.ZERO, rim, Vector2(d, d + 0.05), _times(LIME, 1.1), CIRCLE)
	_turned(o, [[0.15 * s, d], [0.13 * s, d + 0.08], [0.0, d + 0.14]], _times(LIME, 1.1), 8)
	if s < 1.0:
		return  # the fallen head lost its cap
	var z := 0.88 * s
	var gable := _pts([-0.32, z, 0.32, z, 0.29, z + 0.26, 0.0, z + 0.56, -0.29, z + 0.26])
	plate(o, gable, -d - 0.06, d + 0.06, _times(LIME, 1.04), 0.03)
	plate(o, gable, -d - 0.065, -d - 0.06, LIME)


func _slab_box(o: Transform3D, hx: float, hz: float, y0: float, y1: float, col: Color) -> void:
	plate(o, _rect(-hx, hx, -hz, hz), y0, y1, col, minf(0.04, (y1 - y0) * 0.35))


func _chest_tomb(o: Transform3D, s: float, knight: bool) -> void:
	## An altar tomb lying east and west: plinth, arcaded chest, moulded lid.
	var hx := 1.3
	var hz := 0.66
	var top := 0.95 * s
	_slab_box(o, hx + 0.24, hz + 0.24, -0.3, 0.12, _tone(ROUGH, 0.06))
	_slab_box(o, hx + 0.08, hz + 0.08, 0.1, 0.25, LIME)
	_slab_box(o, hx - 0.09, hz - 0.09, 0.2, top, HOLLOW)
	var south := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP)
	var east := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.UP)
	_arcade(o * Transform3D(south, Vector3(0, 0.24, hz - 0.09)), hx, top - 0.24, 5)
	_arcade(o * Transform3D(east, Vector3(hx - 0.09, 0.24, 0)), hz, top - 0.24, 2)
	if knight:
		_slab_box(o, hx + 0.06, hz + 0.06, top, top + 0.07, LIME)
		_slab_box(o, hx + 0.14, hz + 0.14, top + 0.07, top + 0.21, _times(LIME, 1.05))
		_knight(o * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, top + 0.21, 0)))
		return
	# The other was opened: its lid is split, one half slid off against the side.
	var lx := -hx - 0.12
	var lid := _pts([lx, -hz - 0.12, 0.28, -hz - 0.12, 0.1, -0.1, 0.22, hz + 0.12, lx, hz + 0.12])
	plate(o, lid, top, top + 0.15, _times(LIME, 1.02), 0.04)
	var line := _times(LIME, 0.55)
	for r: Array in [[lx, 0.12, -hz, 0.05], [lx, 0.12, hz, 0.05], [-hx + 0.2, 0.06, 0.0, 0.07]]:
		_ribbon(o, Vector2(r[0], r[2]), Vector2(r[1], r[2]), r[3], top + 0.154, line)
	_ribbon(o, Vector2(-0.75, -0.34), Vector2(-0.75, 0.34), 0.07, top + 0.156, line)
	var slid := _pts([-0.5, -0.78, 0.55, -0.78, 0.55, 0.78, -0.35, 0.78])
	var b := Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, -0.98)
	plate(o * Transform3D(b, Vector3(hx + 0.42, top * 0.52, 0.06)), slid, 0.0, 0.14, LIME, 0.04)


func _arcade(face: Transform3D, half: float, high: float, bays: int) -> void:
	## Ogee arches on slim shafts along a side, a saint standing in every bay.
	var w := half * 2.0 / bays
	var out := 0.09
	var post := 0.045
	var spring := high * 0.52
	for k in range(bays):
		var x := -half + w * k
		var head := PackedVector2Array([Vector2(x, high), Vector2(x, spring)])
		for i in range(9):
			var t := i / 8.0
			var up := 1.0 - absf(t * 2.0 - 1.0)
			# Ogee: full below, drawn up to a point.
			var rise := 0.62 * sin(minf(up * 1.5, 1.0) * PI * 0.5) + 0.38 * pow(up, 2.5)
			var z := lerpf(spring, high - 0.07, rise)
			head.append(Vector2(lerpf(x + post, x + w - post, t), z))
		head.append(Vector2(x + w, spring))
		head.append(Vector2(x + w, high))
		plate(face, head, 0.0, out, LIME)
		_saint(face * Transform3D(Basis(), Vector3(x + w * 0.5, 0.015, 0.0)), high * 0.8, k)
	for k in range(bays + 1):
		var x := clampf(-half + w * k, -half + post, half - post)
		plate(
			face, _rect(x - post, x + post, 0.0, spring), 0.0, out + 0.02, _times(LIME, 1.06), 0.02
		)
	plate(face, _rect(-half, half, high - 0.05, high), out, out + 0.03, _times(LIME, 1.08))


func _saint(at: Transform3D, high: float, k: int) -> void:
	## One of the weepers: gowned, big-headed, something held before him.
	var o := Transform3D(Basis(at.basis.x, at.basis.z, at.basis.y * 0.55), at.origin)
	var col := _tone(_times(LIME, 0.98), 0.08)
	var h := high
	_turned(o, [[0.1, 0.0], [0.075, h * 0.35], [0.1, h * 0.6], [0.04, h * 0.7]], col, 7)
	var head := [[0.03, h * 0.7], [0.085, h * 0.8], [0.07, h * 0.92], [0.0, h * 0.98]]
	_turned(o, head, col, 7)
	if k % 2 == 0:
		var held := Vector3(0.05, 0.09, h * 0.3)
		_bar([at * held, at * (held + Vector3(0.02, 0, h * 0.45))], 0.014, 0.014, 4, col)
	else:
		_inlay(at, Rect2(-0.05, h * 0.38, 0.1, h * 0.15), 0.075, _times(col, 1.15))


func _limb(o: Transform3D, rows: Array, sides: int, col: Color) -> void:
	## A carved body through rows of [middle, half width, half height] along local z. What
	## looks up is rubbed pale, the flanks are painted into shade.
	var tip := rows.size() - 1
	for i in range(tip):
		for k in range(sides):
			var at := []
			var out := []
			var tones := []
			for q: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = TAU * q[1] / sides
				var row: Array = rows[q[0]]
				var flat := Vector3(cos(a) * float(row[1]), sin(a) * float(row[2]), 0.0)
				at.append(o * ((row[0] as Vector3) + flat))
				var to_tip: Array = rows[mini(int(q[0]) + 1, tip)]
				var n := Vector3(cos(a) / float(row[1]), sin(a) / float(row[2]), 0.0).normalized()
				n.z = clampf((float(row[2]) - float(to_tip[2])) * 5.0, -1.0, 1.0)
				out.append((o.basis * n).normalized())
				tones.append(0.42 + 0.8 * smoothstep(-0.25, 0.85, n.normalized().y))
			var across := ((at[1] - at[0]) as Vector3).cross(at[2] - at[0])
			var flip := across.dot(out[0] + out[2]) > 0.0
			for v: int in [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]:
				st.set_normal(out[v])
				st.set_color(_times(_aged(col, (at[v] as Vector3).y), tones[v]))
				st.add_vertex(at[v])


func _knight(xf: Transform3D) -> void:
	## The knight on his tomb, feet (+z) to the east, a hound under them. Larger than life
	## and deep cut, so he reads from above: pale on the shaded field of his lid.
	_inlay(xf, Rect2(-0.68, -1.32, 1.36, 2.64), 0.006, _times(LIME, 0.5))
	_inlay(xf, Rect2(-0.45, -0.72, 0.9, 1.95), 0.01, _times(LIME, 0.3))
	plate(xf, _rect(-0.4, 0.4, -1.26, -0.8), 0.0, 0.14, _times(LIME, 0.8), 0.05)
	var o := xf * Transform3D(Basis.from_scale(Vector3(1.18, 1.35, 1.0)), Vector3.ZERO)
	var col := _times(LIME, 1.08)
	var mail := _times(LIME, 0.9)
	var torso := "0 .1 .36 .27 .06,0 .12 .26 .25 .11,0 .14 .02 .2 .13,0 .17 -.25 .22 .17"
	_limb(o, _rows(torso + ",0 .17 -.5 .29 .17,0 .15 -.66 .24 .12,0 .15 -.74 .1 .08"), 12, col)
	var thigh := "0 .11 .2 .105 .11,0 .12 .5 .085 .09,0 .14 .6 .095 .1"
	var leg := _rows(thigh + ",0 .11 .72 .085 .085,0 .1 .98 .055 .065,0 .14 1.06 .05 .13")
	for s: float in [-1.0, 1.0]:
		_limb(o * Transform3D(Basis(), Vector3(s * 0.125, 0, 0)), leg, 8, mail)
		var elbow := o * Vector3(s * 0.35, 0.16, -0.26)
		_bar([o * Vector3(s * 0.3, 0.2, -0.58), elbow], 0.095, 0.08, 7, mail)
		_bar([elbow, o * Vector3(s * 0.035, 0.34, -0.42)], 0.075, 0.05, 7, mail)
	# Hands joined in prayer, and the pointed bascinet with the face in it.
	_bar([o * Vector3(0, 0.32, -0.4), o * Vector3(0, 0.46, -0.56)], 0.07, 0.03, 6, col)
	var helm := "0 .2 -.72 .14 .09,0 .23 -.84 .15 .15,0 .23 -.98 .13 .13,0 .21 -1.1 .07 .07"
	_limb(o, _rows(helm + ",0 .2 -1.19 .015 .015"), 10, col)
	var visor := _pts([-0.07, 0.07, -0.075, -0.05, 0.0, -0.12, 0.075, -0.05, 0.07, 0.07])
	var at := o * Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 0.36, -0.84))
	plate(at, visor, 0.0, 0.03, _times(LIME, 0.42))
	# Sword and belt.
	_bar([o * Vector3(-0.2, 0.26, -0.04), o * Vector3(-0.33, 0.05, 0.92)], 0.04, 0.02, 4, col)
	_bar([o * Vector3(-0.09, 0.28, -0.05), o * Vector3(-0.33, 0.22, 0.02)], 0.026, 0.026, 4, col)
	var turned := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 1.2))
	var hound := "0 .08 -.34 .03 .03,0 .11 -.24 .09 .12,0 .1 0 .075 .09,0 .14 .14 .07 .1"
	_limb(o * turned, _rows(hound + ",0 .17 .24 .06 .075,0 .15 .38 .025 .03"), 7, mail)


func _railed_plot(o: Transform3D) -> void:
	## A family's plot behind an iron rail on a kerb; the near corner was pushed in.
	var hx := 1.55
	var hz := 1.0
	for s: float in [-1.0, 1.0]:
		var long := _rect(-hx - 0.1, hx + 0.1, s * hz - 0.1, s * hz + 0.1)
		plate(o, long, -0.3, 0.16, _tone(ROUGH, 0.08), 0.03)
		var end := _rect(s * hx - 0.1, s * hx + 0.1, -hz + 0.1, hz - 0.1)
		plate(o, end, -0.3, 0.16, _tone(ROUGH, 0.08), 0.03)
	var corner := [Vector2(-hx, hz), Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz)]
	for k in range(4):
		var a: Vector2 = corner[k]
		var b: Vector2 = corner[(k + 1) % 4]
		var n := roundi(a.distance_to(b) / 0.26)
		var rail: Array[Vector3] = []
		for i in range(n + 1):
			var p := a.lerp(b, float(i) / n)
			# The south-east corner leans in where something heavy went over it.
			var push := smoothstep(1.7, 0.2, p.distance_to(corner[3]))
			var head := Vector3(p.x - push * 0.5, 1.02 - push * 0.3, p.y - push * 0.42)
			var post := i == 0 or i == n
			var tip := o * head
			var base := o * Vector3(p.x, 0.12, p.y)
			if not post and rng.randf() < 0.1:
				continue
			var col := _times(IRON, 1.7).lerp(RUST, rng.randf() * 0.8)
			KIT.beam(st, base, tip, 0.06 if post else 0.034, col)
			var up := (tip - base).normalized()
			_bar([tip, tip + up * 0.05, tip + up * 0.17], 0.045, 0.008, 4, col)
			rail.append(base.lerp(tip, 0.86))
		for i in range(rail.size() - 1):
			KIT.beam(st, rail[i], rail[i + 1], 0.045, IRON)
	# A coped stone over the grave inside and a small ringed cross at its head.
	var ridge := o * Transform3D(Basis(), Vector3(0.25, 0.0, 0.05))
	var coped := _pts([-0.38, 0.0, -0.38, 0.2, 0.0, 0.46, 0.38, 0.2, 0.38, 0.0])
	var along := ridge * Transform3D(Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), Vector3.ZERO)
	plate(along, coped, -0.95, 0.95, LIME, 0.03)
	var at := o * Vector3(-1.05, 0.0, 0.0)
	var head := _face(at + Vector3(0, 1.25, 0), -0.25, 0.1, -0.08)
	plate(head, _rect(-0.16, 0.16, -1.4, -0.3), -0.1, 0.1, LIME, 0.03)
	for turn: float in [0.0, PI * 0.5]:
		var spin := head * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		plate(spin, _rect(-0.45, 0.45, -0.105, 0.105), -0.1, 0.1, LIME, 0.025)
	_ring(head, Vector2.ZERO, Vector2(0.22, 0.34), Vector2(-0.07, 0.07), LIME, CIRCLE)


func _yew(where: Vector3, size: float) -> void:
	## A churchyard yew older than the church, dead: one broad body of fused stems, split
	## down its heart into two leaning halves over a black hollow, its boughs bare.
	var ground := st
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := Vector3.ZERO
	var heart: Array[Vector3] = [at - Vector3(0, 0.3, 0), at + Vector3(0, 0.8, 0)]
	heart.append(at + Vector3(0, 1.9, 0))
	_bar(heart, 0.62, 0.04, 9, YEW_DARK * 0.35)
	var apart := Vector3(0.8, 0.0, -0.6).normalized()
	for k in range(19):
		var a := TAU * k / 19.0 + rng.randf() * 0.15
		var d := Vector3(cos(a), 0.0, sin(a))
		var s := 1.0 if d.dot(apart) > 0.0 else -1.0
		var open := absf(d.dot(apart))
		if open < 0.2 and d.x + d.z > 0.0:
			continue  # the split, toward the camera
		var base := at + d * (0.72 + 0.28 * open) * rng.randf_range(0.9, 1.1)
		var crown := at + apart * s * 0.8 + Vector3(0, 2.3 + 0.35 * s, 0) + d * 0.17
		var waist := at + d * 0.7 + Vector3(0, 1.0, 0)
		var toe := base + d * 0.45 - Vector3(0, 0.2, 0)
		var line := _curve(toe, base + Vector3(0, 0.3, 0), waist, crown, 6)
		var thick := rng.randf_range(0.17, 0.3)
		_bar(line, thick, 0.16, 6, YEW_DARK.lerp(YEW, rng.randf() if k % 2 else 0.75))
	for k in range(9):
		var s := 1.0 if k % 2 else -1.0
		var go := (apart * s).rotated(Vector3.UP, (k / 2 - 2) * 0.62 + rng.randf_range(-0.2, 0.2))
		var crown := at + apart * s * 0.8 + Vector3(0, 2.3 + 0.35 * s, 0)
		_bough(crown, go, rng.randf_range(1.0, 1.75), rng.randf_range(0.8, 2.2), k in [3, 6])
	var tree := st.commit()
	st = ground
	st.append_from(tree, 0, Transform3D(Basis.from_scale(Vector3.ONE * size), where))


func _bough(from: Vector3, go: Vector3, reach: float, rise: float, torn: bool) -> void:
	var end := from + go * reach + Vector3(0, rise, 0)
	var sway := go.cross(Vector3.UP) * rng.randf_range(-0.5, 0.5)
	var knee := from + go * reach * 0.25 + Vector3(0, 0.25, 0)
	var bend := end - go * 0.3 + sway - Vector3(0, rise * 0.55, 0)
	var line := _curve(from - Vector3(0, 0.3, 0), knee, bend, end, 6)
	var col := _tone(YEW, 0.12)
	if torn:
		line = line.slice(0, 4)
		_bar(line, 0.17, 0.11, 6, col)
		for k in range(3):
			var a: Vector3 = line[3] + Vector3(0.05 * (k - 1), 0, 0.04 * (k % 2))
			_bar([a, a + (line[3] - line[2]) * 0.6 + sway * 0.1 * k], 0.045, 0.008, 4, LINEN * 0.7)
		return
	_bar(line, 0.19, 0.045, 6, col)
	for k in range(5):
		var at: Vector3 = line[2 + k % 4]
		var turn := (1.0 if k % 2 else -1.0) * rng.randf_range(0.5, 1.1)
		var dir := go.rotated(Vector3.UP, turn) * rng.randf_range(0.6, 0.95)
		var tip := at + dir + Vector3(0, rng.randf_range(0.1, 0.65), 0)
		_bar(_curve(at, at + dir * 0.5, tip - Vector3(0, 0.25, 0), tip, 3), 0.055, 0.018, 4, col)
		for j in range(2):
			var twig := tip + dir.rotated(Vector3.UP, 0.9 if j else -0.7) * 0.5
			_bar([tip, twig + Vector3(0, 0.15 * j, 0)], 0.018, 0.005, 3, col)


func _last_graves() -> void:
	## Three hurried mounds in a row, the fourth grave dug and empty, and the one it was
	## dug for still on the bier.
	var rows := [[216.1, 253.3, 0.05], [215.8, 254.6, -0.07], [216.0, 255.85, 0.04]]
	for k in range(rows.size()):
		var at := _stand(rows[k][0], rows[k][1])
		var o := Transform3D(Basis(Vector3.UP, rows[k][2]), at)
		_mound(o, 1.05, 0.48, 0.5)
		_marker(o * Transform3D(Basis(), Vector3(-1.2, 0, 0)), k)
	var pit := _lay(215.8, 257.35, 0.02)
	_pit(pit, 1.0, 0.46, 0.9, 0.06)
	_mound(pit * Transform3D(Basis(), Vector3(0.1, 0, -0.85)), 1.05, 0.34, 0.5)
	# A spade left standing in the spoil, another dropped where the digger ran.
	var spoil := pit * Vector3(0.5, 0.42, -0.85)
	_spade(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.2), spoil))
	var flat := Basis(Vector3.UP, 0.9) * Basis(Vector3.BACK, PI * 0.5 - 0.06)
	_spade(Transform3D(flat, _stand(214.6, 252.2) + Vector3(0, 0.07, 0)))
	_bier(Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.3), _stand(213.0, 255.6)))


func _mound(o: Transform3D, hx: float, hz: float, high: float) -> void:
	## Earth thrown up in spadefuls: a long heap, lumpy, darker at its foot.
	foot = -INF
	var from := rng.randf() * 50.0
	var at := func(a: float, r: float) -> Vector3:
		var p := Vector2.from_angle(a) * r
		var lump := 1.0 + 0.16 * sin(p.x * 7.0 + from) * cos(p.y * 5.0 + p.x * 3.0 + from * 1.7)
		p *= 1.0 + 0.1 * sin(a * 3.0 + from) * r
		return Vector3(p.x * hx, high * pow(maxf(1.0 - r * r, 0.0), 0.7) * lump - 0.04, p.y * hz)
	for i in range(4):
		for k in range(16):
			var pts := []
			var out := []
			for q: Vector2 in [
				Vector2(k, i), Vector2(k, i + 1), Vector2(k + 1, i + 1), Vector2(k + 1, i)
			]:
				var p: Vector3 = at.call(TAU * q.x / 16.0, q.y / 4.0)
				pts.append(o * p)
				out.append(o.basis * Vector3(p.x / (hx * hx), 0.25 / high, p.z / (hz * hz)))
			_smooth(pts, out, _tone(SOIL, 0.1))
	for k in range(9):
		var p: Vector3 = at.call(rng.randf() * TAU, rng.randf_range(0.5, 1.1))
		var size := Vector3(0.1, 0.07, 0.09) * rng.randf_range(0.6, 1.3)
		KIT.rock(st, o * Vector3(p.x, maxf(p.y, 0.02), p.z), size, _tone(SOIL, 0.2), rng)


func _marker(o: Transform3D, k: int) -> void:
	## A lath driven in askew, or only a board: there was no time for more.
	var lean := o * Transform3D(Basis(Vector3.BACK, 0.12 - 0.1 * k), Vector3.ZERO)
	var wood := _tone(_times(OAK, 1.35), 0.12)
	if k == 1:
		KIT.box(st, lean, Vector3(0, 0.38, 0), Vector3(0.06, 0.85, 0.3), wood)
		return
	KIT.box(st, lean, Vector3(0, 0.38, 0), Vector3(0.07, 0.85, 0.13), wood)


func _spade(o: Transform3D) -> void:
	## Shaft up the local Y from its blade at the origin.
	_bar([o * Vector3(0, 0.15, 0), o * Vector3(0, 1.1, 0)], 0.028, 0.026, 5, _times(OAK, 1.5))
	_bar([o * Vector3(0, 1.1, -0.11), o * Vector3(0, 1.1, 0.11)], 0.026, 0.026, 5, _times(OAK, 1.6))
	KIT.box(st, o, Vector3(0, 0.02, 0), Vector3(0.03, 0.34, 0.24), _times(OAK, 1.1))
	KIT.box(st, o, Vector3(0, -0.13, 0), Vector3(0.036, 0.12, 0.26), IRON * 2.2)


func _bier(o: Transform3D) -> void:
	## A hand bier, long in z: two carrying poles on four legs, the dead in linen on it.
	for s: float in [-1.0, 1.0]:
		var end := Vector3(s * 0.3, 0.5, 1.35)
		_bar([o * (end * Vector3(1, 1, -1)), o * end], 0.045, 0.045, 5, _times(OAK, 1.2))
		for z: float in [-0.8, 0.8]:
			KIT.beam(st, o * Vector3(s * 0.33, 0, z), o * Vector3(s * 0.3, 0.5, z), 0.075, OAK)
	for k in range(7):
		var z := -0.9 + k * 0.3
		KIT.box(st, o, Vector3(0, 0.53, z), Vector3(0.7, 0.035, 0.16), _tone(OAK, 0.15))
	lm.call("_shrouded", o * Transform3D(Basis(), Vector3(0, 0.55, 0)), 1.75, LINEN)
