extends "res://tools/world/levels/abbey_yard.gd"
## The dead of the Thorn Abbey (World & Levels tool, not shipped): carved headstones
## over their mounds, table tombs with a sister or a ringed cross on the lid, and the
## founder's high cross. Everything else the abbey keeps is in abbey_yard.gd.
##
## References: the concept view (tall round-shouldered stones with candles at their
## feet), the tomb chests with weepers under pointed arches of Irish friaries, the
## ringed cross slabs of Clonmacnoise, the high crosses of Monasterboice. General
## form only, nothing copied. Original work.

## Weathered limestone, darker than the walls: it stands in wet grass under yews of thorn.
const SLAB := Color(0.25, 0.25, 0.245, 0.25)
const LICHENED := Color(0.3, 0.305, 0.25, 0.25)
const CUT := Color(0.13, 0.13, 0.135, 0.0)
const SOD := Color(0.085, 0.092, 0.05, 0.0)
const DUG := Color(0.085, 0.066, 0.05, 0.0)
## How far from the walk a grave needs to be to keep its mound.
const CLEAR_OF_WALK := 0.5
const NICHES := 5

# --- headstones -------------------------------------------------------------------


func gravestones(holder: Node, stones: Array) -> void:
	begin(103, 68)
	var home := xf
	for q in stones:
		rng.seed = hash("grave_%.1f_%.1f" % [q[0], q[1]])
		var x: float = q[0] - 103.0
		var z: float = 68.0 - float(q[1])
		var at := on_ground(x, z)
		var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.17, 0.12))
		lean = lean * Basis(Vector3.BACK, rng.randf_range(-0.13, 0.13))
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])) * lean, at)
		var tone := vary(SLAB.lerp(LICHENED, rng.randf()), 0.16)
		var wide := rng.randf_range(0.62, 0.82)
		var tall := rng.randf_range(0.95, 1.4)
		match rng.randi_range(0, 6):
			0:
				_ringed_stone(t, tall * 1.05, tone)
			1:
				_broken_stone(t, wide, tone)
			2:
				_slab_stone(t, _pointed(wide, tall), tone, true)
			3:
				_plain_cross(t, tall * 0.8, tone)
			4:
				_slab_stone(t, _pointed(wide * 0.9, tall * 0.8), tone, false)
			5:
				_slab_stone(t, _shouldered(wide, tall * 0.75), tone, false)
			_:
				_slab_stone(t, _shouldered(wide, tall), tone, true)
		if d.call("_floor_sd", q[0], q[1]) > CLEAR_OF_WALK:
			_mound(at, deg_to_rad(q[2]))
		if rng.randf() < 0.2:
			_stub_candle(on_ground(x + 0.25, z + 0.3), false)
	xf = home
	finish(holder, "Gravestones")


## Outlines run from the left foot over the head to the right foot, y up.
func _shouldered(w: float, tall: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-w * 0.47, -0.35), Vector2(-w * 0.5, tall * 0.62)])
	var neck := tall * 0.7
	out.append(Vector2(-w * 0.5, neck))
	out.append(Vector2(-w * 0.38, neck + 0.04))
	for k in range(9):
		var a := PI - PI * k / 8.0
		out.append(Vector2(cos(a) * w * 0.36, neck + 0.05 + sin(a) * (tall - neck)))
	out.append(Vector2(w * 0.38, neck + 0.04))
	out.append(Vector2(w * 0.5, neck))
	out.append(Vector2(w * 0.47, -0.35))
	return out


func _pointed(w: float, tall: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-w * 0.44, -0.35)])
	var spring := tall * 0.6
	for k in range(6):
		var u := k / 5.0
		out.append(Vector2(-w * 0.5 * cos(u * PI * 0.5), spring + (tall - spring) * pow(u, 0.8)))
	for k in range(5):
		var u := (4 - k) / 5.0
		out.append(Vector2(w * 0.5 * cos(u * PI * 0.5), spring + (tall - spring) * pow(u, 0.8)))
	out.append(Vector2(w * 0.44, -0.35))
	return out


## A slab cut to `line`, its arrises worn round, a sunk panel with a cross on its face.
func _slab_stone(t: Transform3D, line: PackedVector2Array, tone: Color, carved: bool) -> void:
	var thick := rng.randf_range(0.07, 0.1)
	var chips := []
	for k in range(line.size()):
		chips.append(1.0 - 0.07 * pow(rng.randf(), 3.0))
	var ring := func(z: float, shrink: float) -> Array:
		var out := []
		for k in range(line.size()):
			var p := line[k] * Vector2(chips[k] * shrink, 1.0)
			p.y -= (1.0 - shrink) * 0.5 * smoothstep(0.2, 0.9, p.y)
			out.append(t * Vector3(p.x, p.y, z))
		return out
	var rims := [
		ring.call(thick, 0.9),
		ring.call(thick * 0.72, 1.0),
		ring.call(-thick * 0.72, 1.0),
		ring.call(-thick, 0.9)
	]
	var hub := t * Vector3(0, 0.4, 0)
	for r in range(3):
		for k in range(line.size() - 1):
			var a: Vector3 = rims[r][k]
			var c: Vector3 = rims[r + 1][k + 1]
			# Rain keeps the head clean; the foot is dark and green.
			var up := clampf(line[k].y, 0.0, 1.0)
			var col := dim(tone.lerp(MOSSED, 0.5 * (1.0 - up)), lerpf(0.72, 1.08, up))
			KIT.quad(st, a, rims[r][k + 1], c, rims[r + 1][k], col, (a + c) * 0.5 - hub)
	for side in [[rims[0], 1.0], [rims[3], -1.0]]:
		var pts: Array = side[0]
		for k in range(1, pts.size() - 1):
			KIT.tri(st, pts[0], pts[k], pts[k + 1], tone, t.basis.z * float(side[1]))
	if carved:
		var top := line[line.size() / 2].y
		_carved_cross(t * Transform3D(Basis(), Vector3(0, top * 0.68, thick)), top * 0.23)


## A ringed cross in low relief: arms and ring stand up out of a dark ground.
func _carved_cross(t: Transform3D, r: float) -> void:
	KIT.prism(
		st,
		t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO),
		Vector3(0, -0.004, 0),
		r,
		r,
		0.008,
		14,
		CUT,
		CUT
	)
	var pale := dim(LICHENED, 1.15)
	for k in range(14):
		var a := TAU * k / 14.0
		var c := TAU * (k + 1) / 14.0
		KIT.beam(
			st,
			t * Vector3(cos(a) * r, sin(a) * r, 0.006),
			t * Vector3(cos(c) * r, sin(c) * r, 0.006),
			r * 0.2,
			pale
		)
	box(t, Vector3(0, -r * 0.35, 0.01), Vector3(r * 0.34, r * 3.1, 0.026), pale)
	box(t, Vector3(0, 0, 0.012), Vector3(r * 2.3, r * 0.34, 0.026), pale)


func _plain_cross(t: Transform3D, tall: float, tone: Color) -> void:
	## The poorest sisters' marker: a short stout cross, no ring, no carving.
	var hub := Vector3(0, tall * 0.68, 0)
	_shaft(t, Vector3(0, -0.2, 0), hub, [0.14, 0.11], [0.085, 0.075], tone)
	_shaft(t, hub, Vector3(0, tall, 0), [0.11, 0.12], [0.075, 0.07], tone)
	for s in [-1.0, 1.0]:
		var arm := Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), hub)
		var reach := tall * rng.randf_range(0.24, 0.32)
		_shaft(t * arm, Vector3.ZERO, Vector3(0, reach, 0), [0.1, 0.12], [0.07, 0.07], tone)


func _ringed_stone(t: Transform3D, tall: float, tone: Color) -> void:
	## A small standing cross, its ring pierced between the arms.
	var r := tall * 0.2
	var hub := Vector3(0, tall - r * 1.45, 0)
	box(t, Vector3(0, -0.02, 0), Vector3(0.52, 0.3, 0.34), dim(tone, 0.8))
	_shaft(t, Vector3(0, 0.1, 0), hub, [0.13, 0.095], [0.085, 0.075], tone)
	_shaft(t, hub, Vector3(0, tall, 0), [0.075, 0.1], [0.075, 0.075], tone)
	for s in [-1.0, 1.0]:
		var arm := Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), hub)
		_shaft(t * arm, Vector3.ZERO, Vector3(0, r * 1.5, 0), [0.075, 0.1], [0.075, 0.075], tone)
	for k in range(16):
		var a := TAU * k / 16.0
		var c := TAU * (k + 1) / 16.0
		KIT.beam(
			st,
			t * (hub + Vector3(cos(a), sin(a), 0) * r),
			t * (hub + Vector3(cos(c), sin(c), 0) * r),
			0.075,
			dim(tone, 0.9)
		)


## A four-sided stone with bevelled corners from `p` to `q`: half widths and half depths
## at its two ends.
func _shaft(t: Transform3D, p: Vector3, q: Vector3, w: Array, deep: Array, tone: Color) -> void:
	var rims := []
	for e in [[p, w[0], deep[0]], [q, w[1], deep[1]]]:
		var x: float = e[1]
		var z: float = e[2]
		var c := minf(x, z) * 0.3
		var out := []
		for v in [
			[-x + c, z],
			[x - c, z],
			[x, z - c],
			[x, -z + c],
			[x - c, -z],
			[-x + c, -z],
			[-x, -z + c],
			[-x, z - c]
		]:
			out.append(t * ((e[0] as Vector3) + Vector3(v[0], 0, v[1])))
		rims.append(out)
	var mid := t * ((p + q) * 0.5)
	for k in range(8):
		var n := (k + 1) % 8
		var out: Vector3 = (rims[0][k] + rims[1][n]) * 0.5 - mid
		KIT.quad(st, rims[0][k], rims[0][n], rims[1][n], rims[1][k], tone, out)
	for k in range(1, 7):
		KIT.tri(st, rims[1][0], rims[1][k], rims[1][k + 1], dim(tone, 1.1), t.basis * (q - p))


func _broken_stone(t: Transform3D, w: float, tone: Color) -> void:
	## Snapped off at the knee; its head lies face up in the grass before it.
	var line := PackedVector2Array(
		[
			Vector2(-w * 0.47, -0.35),
			Vector2(-w * 0.5, 0.42),
			Vector2(-w * 0.2, 0.3),
			Vector2(w * 0.08, 0.36),
			Vector2(w * 0.3, 0.2),
			Vector2(w * 0.5, 0.26),
			Vector2(w * 0.47, -0.35)
		]
	)
	_slab_stone(t, line, tone, false)
	var flat := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, -1.42)
	var lies := t * Transform3D(flat, Vector3(rng.randf_range(-0.2, 0.2), -0.02, 1.0))
	_slab_stone(lies, _shouldered(w, 0.72), tone, true)


## The turf still humps over whoever lies there, sunk in the middle, wet earth showing.
func _mound(at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	var rise := rng.randf_range(0.1, 0.2)
	var bare := rng.randf() < 0.3
	var rows := []
	for i in range(8):
		var u := i / 7.0
		var row := []
		for j in range(7):
			var v := j / 3.0 - 1.0
			var over := (1.0 - v * v) * sin(PI * clampf(u * 1.08, 0.0, 1.0))
			over *= 1.0 - 0.3 * exp(-pow((u - 0.55) * 5.0, 2.0) - v * v * 4.0)
			var p := t * Vector3(v * 0.46 * (0.8 + 0.2 * sin(PI * u)), 0, 0.12 + u * 1.75)
			var ground: float = b.h_at(xf.origin.x + p.x, -(xf.origin.z + p.z)) - xf.origin.y
			row.append(Vector3(p.x, ground - 0.03 + rise * over + rng.randf_range(0, 0.025), p.z))
		rows.append(row)
	for i in range(7):
		for j in range(6):
			var col := vary(DUG if bare and rng.randf() < 0.6 else SOD, 0.25)
			KIT.quad(
				st, rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], col, Vector3.UP
			)


# --- tombs ---------------------------------------------------------------------------


func _p_table_tomb() -> void:
	## A tomb chest: plinth, blind arcade with a weeper in every arch, a moulded lid.
	var dice := rng.randf()
	box(Transform3D(), on_ground(0, 0, 0.02), Vector3(2.4, 0.4, 1.2), dim(SLAB, 0.75))
	box(Transform3D(), on_ground(0, 0, 0.25), Vector3(2.18, 0.08, 1.0), dim(DRESSED, 0.62))
	box(Transform3D(), on_ground(0, 0, 0.52), Vector3(1.86, 0.5, 0.68), dim(SLAB, 0.42))
	for s in [-1.0, 1.0]:
		_blind_arcade(frame(on_ground(0, 0, 0.29) + Vector3(0, 0, s * 0.42), Vector3(0, 0, s)))
		var end := frame(on_ground(0, 0, 0.29) + Vector3(s * 1.0, 0, 0), Vector3(s, 0, 0))
		box(end, Vector3(0, 0.24, -0.05), Vector3(0.84, 0.48, 0.1), dim(DRESSED, 0.66))
		_carved_cross(end * Transform3D(Basis(), Vector3(0, 0.26, 0.0)), 0.13)
	var slid := dice > 0.72
	var turn := Basis(Vector3.UP, 0.2 if slid else rng.randf_range(-0.03, 0.03))
	if slid:
		turn = turn * Basis(Vector3.RIGHT, 0.07)
	var lid := Transform3D(turn, on_ground(0, 0.16 if slid else 0.0, 0.8))
	var top := vary(dim(DRESSED, 0.8).lerp(LICHENED, 0.6), 0.1)
	for q in [
		[2.2, 1.0, 0.05, 0.0, 0.66], [2.32, 1.12, 0.07, 0.055, 0.86], [2.2, 1.0, 0.05, 0.11, 0.9]
	]:
		box(lid, Vector3(0, q[3], 0), Vector3(q[0], q[2], q[1]), dim(top, q[4]))
	var bed := lid * Transform3D(Basis(), Vector3(0, 0.135, 0))
	if dice < 0.5:
		_effigy(bed, dim(top, 1.06))
	else:
		_cross_slab(bed, dim(top, 1.12))
	for k in range(rng.randi_range(1, 4)):
		_stub_candle(on_ground(rng.randf_range(-0.9, 0.9), rng.randf_range(0.75, 0.95)), false)


## Pointed niches along a tomb's side, a small hooded mourner standing in each.
func _blind_arcade(t: Transform3D) -> void:
	var tone := dim(DRESSED, 0.72)
	var step := 1.92 / NICHES
	for k in range(NICHES + 1):
		var x := -0.96 + k * step
		box(t, Vector3(x, 0.24, -0.02), Vector3(0.085, 0.48, 0.09), tone)
	box(t, Vector3(0, 0.45, -0.03), Vector3(2.0, 0.07, 0.09), tone)
	for k in range(NICHES):
		var x := -0.96 + (k + 0.5) * step
		for s in [-1.0, 1.0]:
			for q in [[1.0, 0.27, 0.78, 0.36], [0.78, 0.36, 0.0, 0.43]]:
				KIT.tri(
					st,
					t * Vector3(x + s * step * 0.5 * q[0], q[1], 0.015),
					t * Vector3(x + s * step * 0.5 * q[2], q[3], 0.015),
					t * Vector3(x + s * step * 0.5, 0.45, 0.015),
					tone,
					t.basis.z
				)
		var robe := vary(dim(DRESSED, 0.6), 0.12)
		KIT.prism(st, t, Vector3(x, 0.0, -0.07), 0.085, 0.05, 0.25, 6, robe, robe)
		KIT.prism(st, t, Vector3(x, 0.24, -0.07), 0.042, 0.03, 0.08, 6, robe, robe)


## A sister carved asleep, hands together, her feet on a stone. Head at -x.
func _effigy(t: Transform3D, tone: Color) -> void:
	box(t, Vector3(-0.82, 0.05, 0), Vector3(0.36, 0.1, 0.52), dim(tone, 0.82))
	# [x, half width, height]: veil, brow, chin, shoulders, breast, hip, knee, hem, feet.
	var rows := [
		[-0.99, 0.05, 0.12],
		[-0.94, 0.13, 0.22],
		[-0.84, 0.16, 0.29],
		[-0.73, 0.15, 0.25],
		[-0.64, 0.23, 0.17],
		[-0.5, 0.29, 0.21],
		[-0.28, 0.27, 0.23],
		[0.0, 0.25, 0.19],
		[0.32, 0.24, 0.17],
		[0.62, 0.25, 0.13],
		[0.82, 0.24, 0.13],
		[0.88, 0.13, 0.22],
		[0.97, 0.12, 0.2],
		[0.99, 0.08, 0.02]
	]
	var rings := []
	for i in range(rows.size()):
		var q: Array = rows[i]
		var ring := []
		for k in range(13):
			var a := PI * k / 12.0
			# From the waist down her habit falls in folds.
			var fold := 1.0 + 0.13 * sin(k * 2.1 + 0.4) * smoothstep(-0.55, 0.1, q[0])
			var high: float = q[2] * pow(sin(a), 0.75) * fold
			ring.append(t * Vector3(q[0], high, cos(a) * q[1]))
		rings.append(ring)
	for i in range(rings.size() - 1):
		for k in range(12):
			var a: Vector3 = rings[i][k]
			var c: Vector3 = rings[i + 1][k + 1]
			var hub: Vector3 = t * Vector3((rows[i][0] + rows[i + 1][0]) * 0.5, -0.12, 0)
			KIT.quad(st, a, rings[i][k + 1], c, rings[i + 1][k], tone, (a + c) * 0.5 - hub)
	# The face in its wimple, forearms, hands raised together.
	KIT.prism(st, t, Vector3(-0.83, 0.27, 0), 0.075, 0.05, 0.045, 8, tone, dim(tone, 1.12))
	for s in [-1.0, 1.0]:
		KIT.beam(
			st, t * Vector3(-0.3, 0.17, s * 0.25), t * Vector3(-0.42, 0.27, s * 0.03), 0.09, tone
		)
		KIT.beam(
			st,
			t * Vector3(-0.42, 0.25, s * 0.025),
			t * Vector3(-0.53, 0.37, s * 0.012),
			0.05,
			dim(tone, 1.14)
		)


## A long ringed cross in relief, stepped at the foot. Head at -x.
func _cross_slab(t: Transform3D, tone: Color) -> void:
	var flat := (
		t
		* Transform3D(
			Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.5, 0.01, 0)
		)
	)
	_carved_cross(flat, 0.29)
	box(t, Vector3(0.36, 0.015, 0), Vector3(1.0, 0.03, 0.1), tone)
	for k in range(3):
		box(t, Vector3(0.98 - k * 0.09, 0.015, 0), Vector3(0.08, 0.03, 0.62 - k * 0.17), tone)
	for z in [-0.43, 0.43]:
		box(t, Vector3(0, 0.012, z), Vector3(2.04, 0.024, 0.035), dim(tone, 0.85))


# --- the founder's cross ---------------------------------------------------------------


func _p_high_cross() -> void:
	## Older than the abbey: a ringed cross on a stepped foot, worn panels up its shaft,
	## a little out of true.
	var t := Transform3D(Basis(Vector3.BACK, 0.06), on_ground(0, 0))
	var tone := SLAB.lerp(LICHENED, 0.4)
	for q in [[1.5, 1.2, 0.3, 0.02], [1.2, 0.92, 0.26, 0.28], [0.9, 0.66, 0.24, 0.52]]:
		var turn := t * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)), Vector3.ZERO)
		_sett(
			turn * Transform3D(Basis(), Vector3(0, q[3], 0)),
			Vector3(q[0], q[2], q[1]),
			vary(tone, 0.1)
		)
	var hub := Vector3(0, 2.75, 0)
	_shaft(t, Vector3(0, 0.6, 0), hub, [0.29, 0.21], [0.2, 0.16], tone)
	_shaft(t, hub, Vector3(0, 3.5, 0), [0.17, 0.24], [0.15, 0.15], tone)
	for s in [-1.0, 1.0]:
		var arm := t * Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), hub)
		_shaft(arm, Vector3.ZERO, Vector3(0, 0.84, 0), [0.17, 0.24], [0.15, 0.15], tone)
	# The ring, as deep as a hand and pierced at its four quarters.
	var n := 28
	for k in range(n):
		var p := _on_ring(hub, TAU * k / n)
		var q := _on_ring(hub, TAU * (k + 1) / n)
		var out: Vector3 = (p[1] + q[1]) * 0.5 - hub
		for z in [0.1, -0.1]:
			var dz := Vector3(0, 0, z)
			KIT.quad(
				st,
				t * (p[0] + dz),
				t * (q[0] + dz),
				t * (q[1] + dz),
				t * (p[1] + dz),
				tone,
				t.basis * dz
			)
		for e in [[1, 1.0], [0, -1.0]]:
			var dz := Vector3(0, 0, 0.1)
			var i: int = e[0]
			KIT.quad(
				st,
				t * (p[i] - dz),
				t * (q[i] - dz),
				t * (q[i] + dz),
				t * (p[i] + dz),
				dim(tone, 0.85),
				t.basis * out * float(e[1])
			)
	# Panels: a raised frame round sunk fields, bosses in them; one great boss at the hub.
	for s in [1.0, -1.0]:
		for k in range(4):
			var y := 0.72 + k * 0.46
			var w := lerpf(0.27, 0.2, k / 3.0)
			var z: float = s * (lerpf(0.198, 0.168, k / 3.0) + 0.002)
			box(t, Vector3(0, y + 0.19, z), Vector3(w * 1.5, 0.34, 0.012), dim(CUT, 1.3))
			for g in range(6):
				var at := Vector3((g % 2 - 0.5) * w * 0.7, y + 0.09 + (g / 2) * 0.1, z)
				box(t, at, Vector3(w * 0.42, 0.055, 0.05), vary(tone, 0.14))
			box(t, Vector3(0, y - 0.02, z), Vector3(w * 1.8, 0.045, 0.04), dim(tone, 1.1))
		var face := t * Transform3D(Basis(Vector3.RIGHT, s * PI * 0.5), hub)
		KIT.prism(st, face, Vector3(0, 0.14, 0), 0.15, 0.08, 0.09, 10, dim(tone, 1.1), tone)
		for q in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, -0.55 * s)]:
			KIT.prism(st, face, q + Vector3(0, 0.14, 0), 0.085, 0.045, 0.06, 8, tone, tone)
	# A house-shaped cap, as the old masons gave them.
	KIT.prism(st, t, Vector3(0, 3.5, 0), 0.3, 0.05, 0.26, 4, dim(tone, 0.9), tone)
	for k in range(5):
		_stub_candle(on_ground(-0.6 + k * 0.28 + rng.randf() * 0.1, 0.78 + 0.1 * (k % 2)), false)


static func _on_ring(hub: Vector3, a: float) -> Array:
	var out := Vector3(cos(a), sin(a), 0)
	return [hub + out * 0.5, hub + out * 0.68]
