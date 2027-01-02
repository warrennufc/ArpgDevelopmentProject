extends "res://tools/world/levels/dunkeel_yard.gd"
## The worn stone, thick timber, iron and snow that Dunkeel's court is made of, and the
## household goods built of them: benches, trough, drying rack, washing, tub, well and old
## graves (World & Levels tool, not shipped). Extended by dunkeel_court.gd.
## References: the grave slabs of galloglass and chiefs at Clonca (Donegal) and on Iona;
## the windlass wells and dug-out troughs in Agricola's woodcuts. Original work.

const SPLIT := preload("res://tools/world/levels/split_stone.gd")

## The way to the fixed camera, in the world: what looks away from it is never drawn.
const EYE := Vector3(0.579, 0.574, 0.579)
const GRANITE := Color(0.4, 0.375, 0.37, 0.1)
const COLD_IRON := Color(0.15, 0.145, 0.155, 0.1)
const WET_OAK := Color(0.23, 0.17, 0.12, 0.1)
const PALE_OAK := Color(0.36, 0.31, 0.26, 0.1)
const ROPE := Color(0.42, 0.35, 0.25, 0.1)

# --- stone --------------------------------------------------------------------


func _eye() -> Vector3:
	return xf.basis.inverse() * EYE


## Draws a cut stone: pale where its edges are worn round, dark toward the ground.
func _stone(at: Transform3D, planes: Array[Plane], col: Color, worn: float) -> void:
	var sides := planes.size()
	var all := SPLIT.weathered(planes, worn, rng)
	var shades := []
	for k in range(all.size()):
		shades.append(rng.randf_range(0.92, 1.08) if k < sides else rng.randf_range(1.12, 1.3))
	var tone := func(p: Vector3, n: Vector3, i: int) -> Color:
		var lit: float = shades[i] * lerpf(0.72, 1.14, smoothstep(-0.4, 0.9, n.y))
		lit *= lerpf(0.6, 1.0, smoothstep(0.0, 0.34, p.y - ground(p.x, p.z)))
		return Color(col.r * lit, col.g * lit, col.b * lit, col.a)
	SPLIT.draw(st, at, all, tone, 0.0, 0.0, _eye())


func _block(at: Transform3D, half: Vector3, col: Color, worn := 0.04) -> void:
	_stone(at, SPLIT.block(half, rng, 0.06, 2, 0.24), col, worn)


## One stone of a laid ring, between two radii, two angles and two heights.
func _arc(rim: Vector2, turn: Vector2, high: Vector2, col: Color, worn := 0.04) -> void:
	var mid := (turn.x + turn.y) * 0.5
	var half := (turn.y - turn.x) * 0.5
	var r := (rim.x + rim.y) * 0.5
	var tall := (high.y - high.x) * 0.5
	var tip := Vector3(rng.randfn() * 0.04, 1, rng.randfn() * 0.04)
	var planes: Array[Plane] = [
		Plane(tip.normalized(), tall),
		Plane(Vector3.DOWN, tall),
		Plane(Vector3(1, rng.randf_range(0.02, 0.16), rng.randfn() * 0.06).normalized(), rim.y - r),
		Plane(Vector3.LEFT, r - rim.x * cos(half)),
		Plane(Vector3(-sin(half), 0, cos(half)), sin(half) * r - 0.014),
		Plane(Vector3(-sin(half), 0, -cos(half)), sin(half) * r - 0.014),
	]
	for s: float in [-1.0, 1.0]:  # its outer corners are long gone
		var n := Vector3(1.0, rng.randf_range(0.1, 0.9), s * rng.randf_range(0.4, 1.0))
		var corner := Vector3(rim.y - r, tall, s * (sin(half) * rim.y))
		n = n.normalized()
		planes.append(Plane(n, n.dot(corner) * rng.randf_range(0.74, 0.92)))
	var at := Transform3D(Basis(Vector3.UP, -mid), Vector3.ZERO)
	at.origin = at.basis * Vector3(r, 0, 0) + Vector3(0, (high.x + high.y) * 0.5, 0)
	_stone(at, planes, col, worn)


## A standing slab: `poly` is its outline seen square on (convex, left foot first, then
## right and round), from z.x at its back to z.y at its face. `flakes` come off the face.
func _hewn(at: Transform3D, poly: Array, z: Vector2, col: Color, flakes := 0, worn := 0.05) -> void:
	var planes: Array[Plane] = [Plane(Vector3.BACK, z.y), Plane(Vector3.FORWARD, -z.x)]
	for k in range(poly.size()):
		var p: Vector2 = poly[k]
		var way: Vector2 = poly[(k + 1) % poly.size()] - p
		var n := Vector3(way.y, -way.x, 0).normalized()
		planes.append(Plane(n, n.dot(Vector3(p.x, p.y, 0))))
	for k in range(flakes):
		var n := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.25, 0.45), 1).normalized()
		var reach := -INF
		for p: Vector2 in poly:
			reach = maxf(reach, n.dot(Vector3(p.x, p.y, z.y)))
		planes.append(Plane(n, reach - rng.randf_range(0.03, 0.09)))
	_stone(at, planes, col, worn)


## Something cut into a flat face: the shape in shade, and light on its lower lip.
func _cut(at: Transform3D, poly: PackedVector2Array, col: Color, lip := 0.022) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	var pale := Color(col.r * 1.5, col.g * 1.5, col.b * 1.5, 0.1)
	for q: Array in [
		[Vector3(lip * 0.4, -lip, 0.004), pale], [Vector3(0, 0, 0.009), swept(col * 0.2)]
	]:
		for i in range(0, tris.size(), 3):
			var v := []
			for j in range(3):
				var p := poly[tris[i + j]]
				v.append(at * (Vector3(p.x, p.y, 0) + (q[0] as Vector3)))
			KIT.tri(st, v[0], v[1], v[2], q[1], at.basis.z)


## A flat shape laid on a face.
func _fill(at: Transform3D, poly: PackedVector2Array, col: Color) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	for i in range(0, tris.size(), 3):
		var v := []
		for j in range(3):
			var p := poly[tris[i + j]]
			v.append(at * Vector3(p.x, p.y, 0))
		KIT.tri(st, v[0], v[1], v[2], swept(col), at.basis.z)


## A shallow carving: the stone a little darker, held by a cut line with a lit edge.
func _carve(at: Transform3D, poly: PackedVector2Array, col: Color) -> void:
	_fill(at.translated_local(Vector3(0, 0, 0.005)), poly, _shade(col, 0.55))
	for k in range(poly.size()):
		var p := Vector3(poly[k].x, poly[k].y, 0.004)
		var e := poly[(k + 1) % poly.size()]
		var to := Vector3(e.x, e.y, 0.004)
		var lit := Vector3(0.016, -0.02, -0.002)
		KIT.beam(st, at * (p + lit), at * (to + lit), 0.035, _shade(col, 1.7))
		KIT.beam(st, at * p, at * to, 0.03, _shade(col, 0.38))


# --- timber, iron, rope -------------------------------------------------------


## A face, if the camera can see it.
func _face(a: Vector3, e: Vector3, c: Vector3, f: Vector3, col: Color, out: Vector3) -> void:
	var n := (c - a).cross(f - e)
	if n.dot(out) < 0.0:
		n = -n
	if n.normalized().dot(_eye()) > -0.05:
		KIT.quad(st, a, e, c, f, col, out)


func _shade(col: Color, by: float) -> Color:
	return Color(col.r * by, col.g * by, col.b * by, col.a)


## A thick hand-hewn timber: no edge left sharp, never quite straight, pale end grain.
func _timber(a: Vector3, e: Vector3, wide: float, deep: float, col: Color) -> void:
	var fwd := (e - a).normalized()
	var side := fwd.cross(Vector3.UP if absf(fwd.y) < 0.85 else Vector3.FORWARD).normalized()
	var up := side.cross(fwd).normalized()
	var w := wide * 0.5
	var h := deep * 0.5
	var cut := minf(w, h) * 0.5
	var shape := [
		Vector2(w, h - cut),
		Vector2(w - cut, h),
		Vector2(cut - w, h),
		Vector2(-w, h - cut),
		Vector2(-w, cut - h),
		Vector2(cut - w, -h),
		Vector2(w - cut, -h),
		Vector2(w, cut - h)
	]
	var rows := []
	for i in range(4):
		var mid := a.lerp(e, i / 3.0)
		if i in [1, 2]:
			mid += (side * rng.randfn() * w + up * rng.randfn() * h) * 0.06
		var row := []
		for p: Vector2 in shape:
			var q := p * rng.randf_range(0.92, 1.04)
			row.append(mid + side * q.x + up * q.y)
		rows.append(row)
	for k in range(8):
		var j := (k + 1) % 8
		var s: Vector2 = shape[k] + shape[j]
		var out := (side * s.x / w + up * s.y / h).normalized()
		var tone := _shade(
			col, lerpf(0.66, 1.12, out.y * 0.5 + 0.5) * (1.25 if k % 2 == 0 else 1.0)
		)
		for i in range(3):
			_face(rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k], tone, out)
	for q: Array in [[rows[0], -fwd], [rows[3], fwd]]:
		if (q[1] as Vector3).dot(_eye()) > 0.0:
			for k in range(1, 7):
				KIT.tri(st, q[0][0], q[0][k], q[0][k + 1], swept(_shade(col, 1.35)), q[1])


## A round bar, rope or pole through `points`; `r` its thickness at each, or one for all.
func _rod(points: Array, r: Variant, sides: int, col: Color) -> void:
	var before := []
	for i in range(points.size()):
		var p: Vector3 = points[i]
		var way: Vector3 = points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		way = way.normalized()
		var s1 := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var s2 := way.cross(s1)
		var wide: float = r[i] if r is Array else r
		var row := []
		for k in range(sides):
			row.append(p + (s1 * cos(TAU * k / sides) + s2 * sin(TAU * k / sides)) * wide)
		for k in range(sides if i else 0):
			var j := (k + 1) % sides
			var out: Vector3 = (before[k] + before[j] + row[k] + row[j]) * 0.25
			out -= (p + (points[i - 1] as Vector3)) * 0.5
			var lit := _shade(col, lerpf(0.7, 1.25, out.normalized().y * 0.5 + 0.5))
			_face(before[k], before[j], row[j], row[k], lit, out)
		before = row


## A flat iron hoop, standing `tall`, round a middle.
func _hoop(c: Vector3, r: float, tall: float, col: Color, sides := 16, thick := 0.03) -> void:
	for k in range(sides):
		var o := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides))
		var e := Vector3(cos(TAU * (k + 1) / sides), 0, sin(TAU * (k + 1) / sides))
		var up := Vector3(0, tall * 0.5, 0)
		var tone := vary(col, 0.1)
		_face(c + o * r - up, c + e * r - up, c + e * r + up, c + o * r + up, tone, o + e)
		var inner := r - thick
		_face(
			c + o * inner - up,
			c + e * inner - up,
			c + e * inner + up,
			c + o * inner + up,
			_shade(tone, 0.6),
			-o - e
		)
		_face(
			c + o * r + up,
			c + e * r + up,
			c + e * inner + up,
			c + o * inner + up,
			_shade(tone, 1.5),
			Vector3.UP
		)


## A chain hanging along `points`, its links laid flat and on edge by turns.
func _chain(points: Array, link: float, col: Color) -> void:
	var spots := [points[0]]
	var left := link * 0.74
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var e: Vector3 = points[i + 1]
		var at := left
		while at < a.distance_to(e):
			spots.append(a.lerp(e, at / a.distance_to(e)))
			at += link * 0.74
		left = at - a.distance_to(e)
	for i in range(spots.size() - 1):
		var c: Vector3 = (spots[i] + spots[i + 1]) * 0.5
		var way: Vector3 = (spots[i + 1] - spots[i]).normalized()
		var side := way.cross(Vector3.UP).normalized()
		if i % 2:
			side = side.cross(way)
		var ring := []
		for k in range(7):
			var a := TAU * k / 6.0
			ring.append(c + way * cos(a) * link * 0.52 + side * sin(a) * link * 0.34)
		_rod(ring, link * 0.13, 4, vary(col, 0.12))


## A carved band, `a` long each way from its middle and `tall` across: three strands
## plaited, pale on a cut-back ground.
func _plait(at: Transform3D, a: float, tall: float, pale: Color) -> void:
	var half := tall * 0.5
	KIT.quad(
		st,
		at * Vector3(-a, -half, 0),
		at * Vector3(a, -half, 0),
		at * Vector3(a, half, 0),
		at * Vector3(-a, half, 0),
		_shade(pale, 0.2),
		at.basis.z
	)
	for s: float in [-1.0, 1.0]:
		var edge := s * (half + 0.02)
		KIT.beam(st, at * Vector3(-a, edge, 0), at * Vector3(a, edge, 0), 0.04, _shade(pale, 1.25))
	var parts := roundi(a * 68.0)
	for strand in range(3):
		var before := Vector3.ZERO
		for k in range(parts + 1):
			var t := k / float(parts)
			var turn := t * TAU * a * 2.83 + strand * TAU / 3.0
			# Over and under by turns, as a plait goes.
			var high := 0.012 * cos(turn * 2.0)
			var p := at * Vector3(lerpf(-a, a, t), sin(turn) * tall * 0.36, high)
			if k:
				KIT.beam(st, before, p, 0.07, _shade(pale, 1.3 if high > 0.0 else 1.0))
			before = p


# --- snow ---------------------------------------------------------------------


## Snow lying on something: a soft lump, its edge wandering. `square`: 1 an oval, toward
## 0 a blanket with corners. `melts`: it runs out into the snow round it.
# gdlint:ignore = function-arguments-number
func _mound(
	at: Transform3D, rx: float, rz: float, thick: float, around := 14, square := 1.0, melts := false
) -> void:
	var rows := [[], [], []]
	var phase := rng.randf() * TAU
	for k in range(around):
		var a := TAU * k / around
		var wide := 1.0 + 0.14 * sin(a * 2.0 + phase) + rng.randf_range(-0.1, 0.1)
		var way := Vector2(
			signf(cos(a)) * pow(absf(cos(a)), square), signf(sin(a)) * pow(absf(sin(a)), square)
		)
		var o := Vector3(way.x * rx * wide, 0, way.y * rz * wide)
		var flat := Vector3(cos(a) / rx, 0, sin(a) / rz).normalized()
		for q: Array in [[0, 1.0, 0.0, 0.25], [1, 0.86, 0.62, 0.75], [2, 0.5, 0.95, 2.5]]:
			var n := (flat + Vector3.UP * (float(q[3]) + (1.6 if melts else 0.0))).normalized()
			rows[q[0]].append([at * (o * float(q[1]) + Vector3.UP * thick * float(q[2])), n])
	var hub := [at * Vector3(0, thick, 0), Vector3.UP]
	for k in range(around):
		var j := (k + 1) % around
		for i in range(2):
			_soft(at, [rows[i][k], rows[i][j], rows[i + 1][j]], i)
			_soft(at, [rows[i][k], rows[i + 1][j], rows[i + 1][k]], i)
		_soft(at, [rows[2][k], rows[2][j], hub], 2)


func _soft(at: Transform3D, v: Array, row: int) -> void:
	var up := at.basis.orthonormalized()
	var flat: Vector3 = (v[1][0] - v[0][0]).cross(v[2][0] - v[0][0])
	var order := [0, 2, 1] if flat.dot(up * (v[0][1] as Vector3)) > 0.0 else [0, 1, 2]
	st.set_color(SNOW * Color(0.9, 0.93, 0.98, 1) if row == 0 else SNOW)
	for i: int in order:
		st.set_normal(up * (v[i][1] as Vector3))
		st.add_vertex(v[i][0])


## Snow drifted against the foot of something.
func _drift(x: float, z: float, rx: float, rz: float, thick: float) -> void:
	var at := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), on_ground(x, z, -0.03))
	_mound(at, rx * 1.3, rz * 1.35, thick * 0.8, 16, 1.0, true)


# --- goods --------------------------------------------------------------------


func _bench(_s: float) -> Shape3D:
	## Half a trunk, flat side up, polished by sitting, on four legs driven through it.
	_timber(Vector3(-0.85, 0.44, 0), Vector3(0.85, 0.44, 0), 0.42, 0.13, PALE_OAK)
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.13, 0.13]:
			var foot := on_ground(x * 1.16, z * 1.5, -0.1)
			_timber(foot, Vector3(x, 0.42, z), 0.11, 0.11, vary(WET_OAK, 0.12))
			box(Vector3(x, 0.504, z), Vector3(0.09, 0.02, 0.09), swept(OAK), 0.3)
		_timber(Vector3(x * 1.08, 0.2, -0.18), Vector3(x * 1.08, 0.2, 0.18), 0.07, 0.07, WET_OAK)
	if rng.randf() < 0.6:
		_mound(Transform3D(Basis(), Vector3(-0.68, 0.49, 0)), 0.14, 0.17, 0.08, 10)
	return null


func _dry_rack(_s: float) -> Shape3D:
	## The herbalist's rack: two crossed trestles, three poles, and what is left of the
	## herbs tied on them in bundles, frozen pale as straw.
	for x: float in [-1.0, 1.0]:
		_timber(on_ground(x, 0.33, -0.15), Vector3(x, 1.98, -0.06), 0.13, 0.13, vary(GREY_OAK))
		_timber(on_ground(x, -0.33, -0.15), Vector3(x, 1.98, 0.06), 0.13, 0.13, vary(OAK))
		_rod([Vector3(x - 0.07, 1.78, 0), Vector3(x + 0.07, 1.84, 0)], 0.11, 8, ROPE)
		_timber(Vector3(x, 0.62, -0.28), Vector3(x, 0.62, 0.28), 0.09, 0.09, GREY_OAK)
	for q: Array in [[0.72, 0.2], [1.3, 0.11], [1.84, 0.0]]:
		_timber(
			Vector3(-1.15, q[0], q[1]), Vector3(1.13, float(q[0]) + 0.05, q[1]), 0.1, 0.1, GREY_OAK
		)
	for q: Array in [
		[-0.78, 1.84, 0.66],
		[-0.5, 1.84, 0.5],
		[-0.16, 1.84, 0.7],
		[0.5, 1.84, 0.62],
		[0.76, 1.84, 0.46],
		[0.22, 1.32, 0.5],
		[-0.62, 1.3, 0.34]
	]:
		var z: float = 0.08 if q[1] > 1.5 else 0.19
		_bundle(Vector3(q[0], float(q[1]) + 0.02, z), q[2])
	# Snow lies along the poles.
	for q: Array in [[-0.55, 1.89, 0.0, 0.5], [0.5, 1.92, 0.0, 0.52], [-0.1, 1.36, 0.11, 0.4]]:
		var at := Transform3D(Basis(Vector3.BACK, 0.02), Vector3(q[0], q[1], q[2]))
		_mound(at, q[3], 0.085, 0.09, 12, 0.6)
	_mound(
		Transform3D(Basis(Vector3.BACK, 0.02), Vector3(0.3, 0.78, 0.2)), 0.7, 0.085, 0.09, 12, 0.6
	)
	return box_shape(Vector3(2.2, 1.6, 0.5))


## A bundle of stalks hung head down: tied tight at the top, a ragged brush below.
func _bundle(top: Vector3, tall: float) -> void:
	var col := vary(Color(0.66, 0.53, 0.3, 0.1), 0.15)
	_rod([top, top - Vector3(0, tall * 0.25, 0)], [0.03, 0.05], 6, col)
	_rod([top - Vector3(0, 0.05, 0), top - Vector3(0, 0.1, 0)], 0.055, 7, ROPE)
	for k in range(11):
		var a := TAU * k / 11.0 + rng.randf() * 0.3
		var o := Vector3(cos(a), 0, sin(a)) * tall * rng.randf_range(0.14, 0.32)
		var low := top + o - Vector3(0, tall * rng.randf_range(0.8, 1.1), 0)
		_rod(
			[top - Vector3(0, tall * 0.2, 0), low + Vector3(0, tall * 0.3, 0), low],
			[0.035, 0.075, 0.02],
			4,
			vary(col, 0.28)
		)


func _trough(_s: float) -> Shape3D:
	## A trunk hollowed with the adze, hooped with iron, where the smith quenches and the
	## ponies drink: its ice is broken every morning.
	for x: float in [-0.6, 0.6]:
		_timber(on_ground(x, -0.42, 0.04), on_ground(x, 0.42, 0.04), 0.2, 0.22, OAK)
	var outline := [
		Vector2(-0.25, 0.5),
		Vector2(-0.35, 0.56),
		Vector2(-0.37, 0.36),
		Vector2(-0.22, 0.13),
		Vector2(0.22, 0.13),
		Vector2(0.37, 0.36),
		Vector2(0.36, 0.56),
		Vector2(0.25, 0.55),
		Vector2(0.2, 0.36)
	]
	var before := []
	for i in range(6):
		var x := lerpf(-0.9, 0.9, i / 5.0)
		var row := []
		for p: Vector2 in outline:
			var q := p * rng.randf_range(0.95, 1.03)
			row.append(Vector3(x, q.y, q.x))
		for k in range(outline.size() - 1 if i else 0):
			var out := Vector3(0, -1, 0)
			if k in [1, 5]:
				out = Vector3(0, 0.2, -1 if k == 1 else 1)
			elif k in [0, 6]:
				out = Vector3.UP
			elif k == 7:
				out = Vector3(0, 0.3, -1)
			elif k == 4:
				out = Vector3(0, -0.8, 1)
			var col := vary(WET_OAK, 0.1)
			if out == Vector3.UP:
				col = swept(_shade(PALE_OAK, 1.15))
			_face(before[k], before[k + 1], row[k + 1], row[k], col, out)
		before = row
	for s: float in [-1.0, 1.0]:  # its ends are left solid
		_timber(Vector3(s * 0.8, 0.34, -0.33), Vector3(s * 0.8, 0.34, 0.33), 0.24, 0.42, WET_OAK)
		var hoop := []
		for k in range(1, 7):
			var p: Vector2 = outline[k]
			hoop.append(Vector3(s * 0.52, p.y * 1.02, p.x * 1.05))
		for k in range(5):
			KIT.beam(st, hoop[k], hoop[k + 1], 0.075, COLD_IRON)
	box(Vector3(0, 0.36, 0), Vector3(1.4, 0.03, 0.5), Color(0.03, 0.045, 0.07, 0.15))
	for k in range(9):
		var at := Vector3(-0.58 + 0.145 * k, 0.4, rng.randf_range(-0.14, 0.14))
		if k in [5, 6]:
			continue  # the hole they keep open
		var half := Vector3(rng.randf_range(0.1, 0.16), 0.025, rng.randf_range(0.1, 0.16))
		var tilt := Basis(Vector3.UP, rng.randf() * 3.0) * Basis(Vector3.RIGHT, rng.randfn() * 0.12)
		_block(Transform3D(tilt, at), half, vary(ICE, 0.15), 0.01)
	_mound(Transform3D(Basis(), Vector3(-0.78, 0.53, -0.02)), 0.12, 0.28, 0.1, 10)
	return box_shape(Vector3(1.8, 1.0, 0.8))


func _tub(_s: float) -> Shape3D:
	## The wash-tub: staves of uneven height in two hoops, grey water, a shirt half in, and
	## the bat they beat it with.
	var foot := ground(0, 0)
	var n := 13
	for k in range(n):
		var a := TAU * k / n
		var e := TAU * (k + 0.94) / n
		var tall := rng.randf_range(0.48, 0.55) + foot
		var col := vary(PALE_OAK if k % 3 else WET_OAK, 0.14)
		var p := func(at: float, r: float, y: float) -> Vector3:
			return Vector3(cos(at) * r, y, sin(at) * r)
		var out: Vector3 = p.call((a + e) * 0.5, 1.0, 0.0)
		_face(
			p.call(a, 0.42, foot - 0.05),
			p.call(e, 0.42, foot - 0.05),
			p.call(e, 0.51, tall),
			p.call(a, 0.51, tall),
			col,
			out
		)
		_face(
			p.call(a, 0.44, tall),
			p.call(e, 0.44, tall),
			p.call(e, 0.51, tall),
			p.call(a, 0.51, tall),
			_shade(col, 1.4),
			Vector3.UP
		)
		_face(
			p.call(a, 0.44, foot + 0.3),
			p.call(e, 0.44, foot + 0.3),
			p.call(e, 0.44, tall),
			p.call(a, 0.44, tall),
			_shade(col, 0.55),
			-out
		)
	for y: float in [0.13, 0.36]:
		_hoop(Vector3(0, foot + y, 0), 0.445 + y * 0.17, 0.06, COLD_IRON, n)
	KIT.prism(
		st,
		Transform3D(),
		Vector3(0, foot + 0.38, 0),
		0.44,
		0.44,
		0.01,
		n,
		DARK,
		Color(0.12, 0.15, 0.19, 0.15)
	)
	var wool := Color(0.46, 0.42, 0.36, 0.1)
	for q: Array in [[-0.1, 0.41, 0.02, 0.2], [0.12, 0.4, -0.12, 0.16], [0.05, 0.4, 0.16, 0.14]]:
		var at := Transform3D(
			Basis(Vector3.UP, rng.randf() * 3.0), Vector3(q[0], foot + q[1], q[2])
		)
		_block(at, Vector3(q[3], 0.08, float(q[3]) * 0.7), vary(wool, 0.1), 0.04)
	_stiff(
		[
			[Vector3(-0.3, foot + 0.55, 0.32), 0.13, 0.04],
			[Vector3(-0.36, foot + 0.2, 0.42), 0.15, 0.05]
		],
		wool,
		1.0
	)
	_timber(Vector3(0.1, foot + 0.4, -0.05), Vector3(0.42, foot + 0.74, 0.12), 0.06, 0.05, PALE_OAK)
	return b.call("_cyl", 0.5, 1.0)


# --- washing ------------------------------------------------------------------


## A piece of cloth frozen stiff with the wind still in it. Each row is [middle, half
## width, how far it bellies out]; it runs from the first row to the last.
func _stiff(rows: Array, col: Color, folds: float, stripes: Array = []) -> void:
	var around := 7
	var phase := rng.randf() * TAU
	var before := []
	for i in range(rows.size()):
		var c: Vector3 = rows[i][0]
		var way: Vector3 = rows[mini(i + 1, rows.size() - 1)][0] - rows[maxi(i - 1, 0)][0]
		var side := Vector3(-way.y, way.x, 0).normalized()
		var row := []
		for k in range(around):
			var u := k / (around - 1.0) * 2.0 - 1.0
			var belly: float = rows[i][2] * sqrt(maxf(1.0 - u * u, 0.0))
			belly += 0.035 * folds * sin(u * 5.0 + phase) * (i + 1.0) / rows.size()
			row.append(c + side * u * float(rows[i][1]) + Vector3(0, 0, belly))
		for k in range(around - 1 if i else 0):
			var p: Vector3 = before[k]
			var flat := (row[k + 1] - p as Vector3).cross(row[k] - before[k + 1]).normalized()
			flat *= signf(flat.z)
			# Painted light: a fold that turns to the sky is pale, its other side dark.
			var lit := 0.96 + 0.5 * flat.x + 0.35 * flat.y
			var tone: Color = stripes[i] if i < stripes.size() else col
			tone = _shade(tone, clampf(lit, 0.5, 1.45) * rng.randf_range(0.94, 1.06))
			KIT.quad(st, p, before[k + 1], row[k + 1], row[k], swept(tone), Vector3(0, 0.1, 1))
		before = row


## A sheet frozen flat where it hung: folds from the rope down, and one low corner bent
## forward as it was when it froze. `top` gives the rope's height at x; `bands` are the
## rows woven in the second colour.
func _sheet(top: Callable, at: Vector3, cols: Array, corner: float, bands: Array = []) -> void:
	var wide := 6
	var deep := 8
	var phase := rng.randf() * TAU
	var spot := func(i: int, k: int) -> Vector3:
		var u := k / float(wide) * 2.0 - 1.0
		var t := i / float(deep)
		var x := at.x + u * at.y + 0.03 * t * sin(phase)
		var p := Vector3(x, float(top.call(x)) + 0.03 - t * at.z, 0.03)
		p.z += 0.045 * sin(u * 4.5 + phase) * (0.25 + t)
		p.y += 0.02 * sin(u * 7.0 + phase) * t
		var bent := maxf(u * corner + t - 1.25, 0.0)
		return p + Vector3(-corner * 0.25, 0.5, 0.55) * bent
	for i in range(deep):
		for k in range(wide):
			var q := [
				spot.call(i, k), spot.call(i, k + 1), spot.call(i + 1, k + 1), spot.call(i + 1, k)
			]
			var flat := (q[1] - q[0] as Vector3).cross(q[2] - q[0]).normalized()
			flat *= signf(flat.z)
			var lit := clampf(0.95 + 0.6 * flat.x + 0.45 * flat.y, 0.6, 1.5)
			var tone := _shade(cols[1 if i in bands else 0], lit * rng.randf_range(0.96, 1.04))
			KIT.quad(st, q[0], q[1], q[2], q[3], swept(tone), Vector3(0, 0.1, 1))


func _wash_line(_s: float) -> Shape3D:
	## The miners' wash, frozen hard on a slack rope between two crooked poles. Strung
	## across the camera's view so it shows.
	for q: Array in [[-2.0, 0.1, 1.78], [2.0, -0.12, 1.72]]:
		var x: float = q[0]
		_rod(
			[
				on_ground(x - q[1], 0.02, -0.3),
				Vector3(x + float(q[1]) * 0.9, 0.7, 0.05),
				Vector3(x - float(q[1]) * 0.3, 1.25, -0.03),
				Vector3(x, q[2], 0)
			],
			[0.085, 0.075, 0.07, 0.055],
			7,
			vary(WET_OAK)
		)
		for s: float in [-1.0, 1.0]:  # the fork the rope lies in
			_rod(
				[Vector3(x, float(q[2]) - 0.14, 0), Vector3(x + s * 0.13, float(q[2]) + 0.08, 0)],
				[0.05, 0.03],
				6,
				WET_OAK
			)
	var sag := func(x: float) -> float: return 1.74 - 0.3 * (1.0 - x * x / 4.0) - x * 0.01
	var line := []
	for k in range(13):
		var x := lerpf(-2.0, 2.0, k / 12.0)
		line.append(Vector3(x, sag.call(x), 0))
	_rod(line, 0.028, 5, ROPE)
	var undyed := Color(0.6, 0.52, 0.39, 0.1)
	var madder := Color(0.42, 0.09, 0.055, 0.1)
	var woad := Color(0.17, 0.25, 0.38, 0.1)
	# A bed sheet, a banded blanket, a rag, and a dyed cloth: no two one length. The rag
	# hangs where the washerwoman stands behind, so that she stays in view.
	_sheet(sag, Vector3(-1.36, 0.43, 1.1), [undyed, undyed], -1.0)
	_sheet(sag, Vector3(-0.42, 0.37, 0.78), [madder, undyed * 0.9], 1.0, [5, 7])
	_sheet(sag, Vector3(0.3, 0.17, 0.34), [undyed * 0.85, undyed], 1.0)
	_sheet(sag, Vector3(1.5, 0.31, 0.92), [woad, undyed], 1.0, [6])
	icicles(Vector3(-1.72, 0.52, 0.06), Vector3(-1.1, 0.5, 0.06), 9.0, 0.2)
	for x: float in [-1.7, -1.02, -0.7, -0.14, 0.2, 0.4, 1.28, 1.72]:  # split pegs
		var y: float = sag.call(x)
		_timber(Vector3(x, y + 0.07, 0.07), Vector3(x, y - 0.08, 0.09), 0.035, 0.035, PALE_OAK)
	for q: Array in [[-0.9, 0.1], [0.8, 0.22], [1.1, 0.1]]:
		_mound(Transform3D(Basis(), Vector3(q[0], sag.call(q[0]), 0)), q[1], 0.045, 0.06, 8)
	return null


# --- well ---------------------------------------------------------------------


func _well(_s: float) -> Shape3D:
	## A wellhead of laid stones with a worn coping, a windlass with its rope and bucket,
	## and a little roof to keep the snow out of it.
	for row in range(4):
		var n := 11 if row < 3 else 9
		var from := rng.randf() * TAU
		for k in range(n):
			var turn := Vector2(k + rng.randf_range(-0.1, 0.1), k + 1 + rng.randf_range(-0.1, 0.1))
			turn = turn * TAU / n + Vector2(from, from)
			var low := -0.25 + row * 0.24
			var out := 0.93 + rng.randf_range(-0.03, 0.05)
			if row == 3:
				_arc(
					Vector2(0.55, out + 0.04),
					turn,
					Vector2(low, low + rng.randf_range(0.2, 0.26)),
					vary(_shade(GRANITE, 1.12), 0.12),
					0.06
				)
			else:
				_arc(Vector2(0.6, out), turn, Vector2(low, low + 0.25), vary(GRANITE, 0.26), 0.045)
	KIT.prism(st, Transform3D(), Vector3(0, 0.3, 0), 0.68, 0.68, 0.02, 14, DARK, DARK)
	_hoop(Vector3(0, 0.4, 0), 0.66, 0.3, _shade(GRANITE, 0.3), 14)
	for x: float in [-0.86, 0.86]:
		_timber(on_ground(x, 0, -0.1), Vector3(x, 1.78, 0), 0.17, 0.17, WET_OAK)
		_timber(Vector3(x, 1.38, 0.02), Vector3(x, 1.8, 0.28), 0.09, 0.09, OAK)
		_timber(Vector3(x, 1.82, -0.34), Vector3(x, 1.82, 0.34), 0.12, 0.12, OAK)
	_rod([Vector3(-0.98, 1.28, 0), Vector3(0.98, 1.28, 0)], 0.1, 9, PALE_OAK)
	for k in range(7):
		var x := -0.16 + k * 0.05
		_rod([Vector3(x, 1.28, 0), Vector3(x + 0.045, 1.28, 0)], 0.135, 9, vary(ROPE, 0.25))
	# The crank, and the rope down to a bucket that waits over the hole.
	_rod(
		[Vector3(0.95, 1.28, 0), Vector3(1.06, 1.28, 0), Vector3(1.08, 1.06, 0.2)],
		0.03,
		6,
		COLD_IRON
	)
	_rod([Vector3(1.06, 1.06, 0.2), Vector3(1.1, 1.06, 0.2)], 0.045, 6, PALE_OAK)
	_rod([Vector3(0.02, 1.28, 0.13), Vector3(0.02, 1.02, 0.13)], 0.025, 5, ROPE)
	var pail := Vector3(0.02, 0.6, 0.13)
	KIT.prism(
		st, Transform3D(), pail, 0.17, 0.23, 0.32, 10, _shade(PALE_OAK, 1.2), swept(ICE * 0.5)
	)
	_hoop(pail + Vector3(0, 0.07, 0), 0.195, 0.05, COLD_IRON, 10)
	_hoop(pail + Vector3(0, 0.27, 0), 0.236, 0.06, COLD_IRON, 10, 0.04)
	var bail := []
	for k in range(7):
		bail.append(pail + Vector3(cos(PI * k / 6.0) * 0.2, 0.28 + 0.16 * sin(PI * k / 6.0), 0))
	_rod(bail, 0.018, 5, COLD_IRON)
	_well_roof()
	return b.call("_cyl", 1.0, 1.6)


func _well_roof() -> void:
	var ridge := 2.06
	var eaves := 1.86
	_timber(Vector3(-1.0, ridge - 0.05, 0), Vector3(1.0, ridge - 0.07, 0), 0.12, 0.12, OAK)
	var n := 8
	for k in range(n):  # split boards, none the same length
		var x := lerpf(-0.9, 0.9, k / (n - 1.0))
		for s: float in [-1.0, 1.0]:
			var down := Vector3(x + rng.randfn() * 0.015, eaves, s * rng.randf_range(0.34, 0.4))
			_timber(
				Vector3(x, ridge, s * 0.01),
				down,
				0.25,
				0.05,
				swept(vary(OAK.lerp(GREY_OAK, 0.5), 0.3))
			)
	var fall := atan2(ridge - eaves, 0.37)
	var at := Transform3D(Basis(Vector3.RIGHT, fall), Vector3(-0.06, ridge - 0.07, 0.14))
	_mound(at, 0.9, 0.22, 0.13, 26, 0.4)
	_mound(Transform3D(Basis(), Vector3(-0.04, ridge - 0.02, -0.06)), 0.92, 0.14, 0.1, 22, 0.4)
	icicles(Vector3(-0.85, eaves - 0.02, 0.37), Vector3(0.85, eaves - 0.02, 0.37), 7.0, 0.26)


# --- graves -------------------------------------------------------------------


func _grave_slabs(_s: float) -> Shape3D:
	## The old garrison at the oath-stone. Nobody is left to set them straight: each leans
	## its own way, one has fallen on its neighbour's foot and broken.
	var m := _lean(Vector3(0.56, 0, -0.22), 0.1, 0.16, -0.2)
	_hewn(
		m,
		[
			Vector2(-0.3, -0.4),
			Vector2(0.3, -0.4),
			Vector2(0.37, 0.95),
			Vector2(0.24, 1.2),
			Vector2(-0.02, 1.3),
			Vector2(-0.28, 1.16),
			Vector2(-0.37, 0.9)
		],
		Vector2(-0.1, 0.1),
		_shade(GRANITE, 1.1),
		0,
		0.045
	)
	# A panel of plaitwork up its face, as they carved them at home.
	_plait(
		m * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.68, 0.106)), 0.36, 0.34, GRANITE
	)
	m = _lean(Vector3(-0.16, 0, -0.3), 0.3, -0.2, -0.3)
	_hewn(
		m,
		[
			Vector2(-0.36, -0.4),
			Vector2(0.36, -0.4),
			Vector2(0.38, 0.5),
			Vector2(0.2, 0.74),
			Vector2(-0.16, 0.7),
			Vector2(-0.38, 0.42)
		],
		Vector2(-0.13, 0.13),
		_shade(GRANITE, 0.84),
		1,
		0.06
	)
	# The fallen one, in two pieces.
	for q: Array in [[0.34, 0.26, 0.42, 0.25, 0.12], [1.0, 0.2, 0.25, 0.23, -0.18]]:
		var flat := Transform3D(
			Basis(Vector3.UP, 0.22) * Basis(Vector3.BACK, q[4]), on_ground(q[0], q[1], 0.13)
		)
		_block(flat, Vector3(q[2], 0.1, q[3]), _shade(GRANITE, 1.0), 0.045)
	m = _lean(Vector3(1.38, 0, -0.16), 0.2, -0.2, -0.1)
	_hewn(
		m,
		[
			Vector2(-0.22, -0.4),
			Vector2(0.22, -0.4),
			Vector2(0.24, 0.6),
			Vector2(0.12, 0.8),
			Vector2(-0.12, 0.8),
			Vector2(-0.24, 0.6)
		],
		Vector2(-0.09, 0.09),
		_shade(GRANITE, 1.02),
		0,
		0.04
	)
	m.origin += m.basis.z * 0.09
	_cut(
		m,
		_poly(
			[
				[-0.03, 0.25],
				[0.03, 0.25],
				[0.035, 0.49],
				[0.13, 0.48],
				[0.13, 0.56],
				[0.035, 0.55],
				[0.03, 0.68],
				[-0.03, 0.68],
				[-0.035, 0.55],
				[-0.13, 0.56],
				[-0.13, 0.48],
				[-0.035, 0.49]
			]
		),
		GRANITE,
		0.015
	)
	for q: Array in [
		[0.66, -0.08, 0.5, 0.2, 0.3], [-0.2, -0.1, 0.42, 0.24, 0.26], [1.36, 0.04, 0.36, 0.22, 0.26]
	]:
		_drift(q[0], q[1], q[2], q[3], q[4])
	return box_shape(Vector3(3.2, 1.2, 0.7))


## Where a slab stands: turned, tipped sideways and tipped back.
func _lean(at: Vector3, turn: float, side: float, back: float) -> Transform3D:
	var tip := Basis(Vector3.BACK, side) * Basis(Vector3.RIGHT, back)
	return Transform3D(Basis(Vector3.UP, turn) * tip, on_ground(at.x, at.z))


static func _poly(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(Vector2(p[0], p[1]))
	return out
