extends RefCounted
## The stonecutter's tools behind the graves of city_graveyard.gd (World & Levels tool, not
## shipped): cut plates, interlace, rings, round bars and lathe-turned bodies, darkened and
## greened toward the ground they stand on. Original work.

const MOSS := Color(0.17, 0.18, 0.11, 0.21)

var lm: RefCounted
var st: SurfaceTool
var rng: RandomNumberGenerator
## Ground height under the piece being built; stone darkens and greens toward it.
var foot := -INF
## The value of the stone being built: less where a light lies on it.
var value := 1.0


func _init(landmark: RefCounted) -> void:
	lm = landmark
	st = lm.get("st")
	rng = lm.get("rng")


func _stand(x: float, y: float) -> Vector3:
	## The landmark's point on the ground at a plan point of the zone; stone fades to it.
	var at := _stand_at(Vector2(x, y))
	foot = at.y
	return at


func _lay(x: float, y: float, yaw: float) -> Transform3D:
	## A frame lying on the slope of the ground: x toward the feet (east), z south.
	foot = -INF
	var ax := Vector2(cos(yaw), sin(yaw))
	var az := Vector2(sin(yaw), -cos(yaw))
	var at := Vector2(x, y)
	var right := _stand_at(at + ax) - _stand_at(at - ax)
	var back := _stand_at(at + az * 0.5) - _stand_at(at - az * 0.5)
	var up := back.cross(right).normalized()
	right = right.normalized()
	var middle := Vector3.ZERO
	for p in _pts([1, 0.5, -1, 0.5, 1, -0.5, -1, -0.5]):
		middle += _stand_at(at + ax * p.x + az * p.y) * 0.25
	return Transform3D(Basis(right, up, right.cross(up)), middle)


func _stand_at(p: Vector2) -> Vector3:
	var o: Vector2 = lm.get("origin")
	return lm.call("gp", p.x - o.x, p.y - o.y)


static func _face(at: Vector3, yaw: float, back := 0.0, aside := 0.0) -> Transform3D:
	## An upright face at `at`: looks east at yaw 0, toward the camera at -0.8. Its local x
	## runs to its left hand, z is up, y comes out of it.
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, back) * Basis(Vector3.RIGHT, aside)
	return Transform3D(b * Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP), at)


func _poly(pts: Array[Vector3], col: Color, outward: Vector3) -> void:
	## A flat convex face; it darkens and greens toward the foot of its stone.
	var n := (pts[1] - pts[0]).cross(pts[2] - pts[0])
	if n.length_squared() < 1e-13:
		return
	var turned := n.dot(outward) < 0.0
	n = (-n if turned else n).normalized()
	if n.y < -0.75:
		return  # an underside: the camera never sees it
	st.set_normal(n)
	var lit := _times(col, _painted(n))
	for i in range(1, pts.size() - 1):
		for k: int in [0, i, i + 1] if turned else [0, i + 1, i]:
			st.set_color(_aged(lit, pts[k].y))
			st.add_vertex(pts[k])


static func _painted(n: Vector3) -> float:
	## The dusk light is even and the moon stands behind these stones: their form is painted,
	## tops pale, the side away from the moon dark.
	return 0.82 + 0.3 * maxf(n.y, 0.0) + 0.06 * n.z - 0.16 * n.x


func _aged(col: Color, y: float) -> Color:
	if foot == -INF:
		return col
	col = _times(col, value)
	var up := smoothstep(0.0, 0.75, y - foot)
	var low := Color(col.r * 0.45, col.g * 0.45, col.b * 0.43, col.a)
	if col.a > 0.18:
		low = low.lerp(Color(MOSS.r, MOSS.g, MOSS.b, col.a), 0.45)
	return low.lerp(col, up)


func _tone(c: Color, spread := 0.1) -> Color:
	return _times(c, rng.randf_range(1.0 - spread, 1.0 + spread))


static func _times(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


func plate(
	o: Transform3D, shape: PackedVector2Array, y0: float, y1: float, col: Color, cut := 0.0
) -> void:
	## A slab of any outline (local x, z) from y0 to y1, its upper arris cut by `cut`.
	var n := shape.size()
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(shape) else -1.0
	var top: Array[Vector3] = []
	var rim: Array[Vector3] = []
	var low: Array[Vector3] = []
	for i in range(n):
		var a := (shape[i] - shape[(i + n - 1) % n]).normalized()
		var b := (shape[(i + 1) % n] - shape[i]).normalized()
		var into := Vector2(-a.y - b.y, a.x + b.x) * turn
		into = into.normalized() / maxf(0.5, sqrt(maxf(0.0, (1.0 + a.dot(b)) * 0.5)))
		if not Geometry2D.is_point_in_polygon(shape[i] + into * 0.002, shape):
			into = -into
		var t := shape[i] + into * cut
		top.append(o * Vector3(t.x, y1, t.y))
		rim.append(o * Vector3(shape[i].x, y1 - cut, shape[i].y))
		low.append(o * Vector3(shape[i].x, y0, shape[i].y))
	var up := o.basis.y
	var tris := Geometry2D.triangulate_polygon(shape)
	for i in range(0, tris.size(), 3):
		_poly([top[tris[i]], top[tris[i + 1]], top[tris[i + 2]]], col, up)
	for i in range(n):
		var j := (i + 1) % n
		var edge := shape[j] - shape[i]
		var side := Vector2(edge.y, -edge.x).normalized()
		var mid := (shape[i] + shape[j]) * 0.5
		if Geometry2D.is_point_in_polygon(mid + side * 0.003, shape):
			side = -side
		var out := o.basis * Vector3(side.x, 0.0, side.y)
		_poly([low[i], low[j], rim[j], rim[i]], _times(col, 0.86), out)
		if cut > 0.0:
			_poly([rim[i], rim[j], top[j], top[i]], _times(col, 1.14), out + up)


static func _rect(x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	return _pts([x0, z0, x1, z0, x1, z1, x0, z1])


static func _pts(n: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, n.size(), 2):
		out.append(Vector2(n[i], n[i + 1]))
	return out


static func _rows(text: String) -> Array:
	## Sections of a carved limb for _limb(), written "x y z half-width half-height, ...".
	var out := []
	for part in text.split(","):
		var n := part.split_floats(" ", false)
		out.append([Vector3(n[0], n[1], n[2]), n[3], n[4]])
	return out


func _flat(o: Transform3D, shape: PackedVector2Array, y: float, col: Color) -> void:
	## Paint on a face: a convex shape lying on it, y over its plane.
	var at: Array[Vector3] = []
	for p in shape:
		at.append(o * Vector3(p.x, y, p.y))
	_poly(at, col, o.basis.y)


func _inlay(o: Transform3D, r: Rect2, y: float, col: Color) -> void:
	## A sunk panel: the field behind a relief, painted in shade.
	_flat(o, _rect(r.position.x, r.end.x, r.position.y, r.end.y), y, col)


func _ribbon(o: Transform3D, a: Vector2, b: Vector2, wide: float, y: float, col: Color) -> void:
	var s := (b - a).orthogonal().normalized() * wide * 0.5
	_flat(o, PackedVector2Array([a + s, b + s, b - s, a - s]), y, col)


func _knot(o: Transform3D, a: Vector2, b: Vector2, wide: float, y: float, col: Color) -> void:
	## Two strands plaited from a to b, `wide` across: the interlace of the borders.
	var along := b - a
	var side := along.orthogonal().normalized() * wide * 0.5
	var n := maxi(2, roundi(along.length() / (wide * 1.15)))
	for k in range(n):
		var p := a + along * (float(k) / n)
		var q := a + along * ((k + 1.0) / n)
		var s := 1.0 if k % 2 else -1.0
		_ribbon(o, p - side * s, q + side * s, wide * 0.3, y, _times(col, 0.9))
		_ribbon(o, p + side * s, q - side * s, wide * 0.34, y + 0.004, col)


func _ring(o: Transform3D, c: Vector2, r: Vector2, h: Vector2, col: Color, arc: Vector2) -> void:
	## An arc of a ring, radii r.x to r.y, heights h.x to h.y.
	var n := maxi(2, roundi((arc.y - arc.x) / 0.3))
	for k in range(n):
		var a := Vector2.from_angle(lerpf(arc.x, arc.y, float(k) / n))
		var b := Vector2.from_angle(lerpf(arc.x, arc.y, (k + 1.0) / n))
		var at := [c + a * r.x, c + b * r.x, c + b * r.y, c + a * r.y]
		var hi: Array[Vector3] = []
		var lo: Array[Vector3] = []
		for p: Vector2 in at:
			hi.append(o * Vector3(p.x, h.y, p.y))
			lo.append(o * Vector3(p.x, h.x, p.y))
		var out := o.basis * Vector3(a.x + b.x, 0.0, a.y + b.y)
		_poly(hi, col, o.basis.y)
		_poly([lo[2], lo[3], hi[3], hi[2]], _times(col, 0.9), out)
		_poly([lo[0], lo[1], hi[1], hi[0]], _times(col, 0.62), -out)


func _bar(pts: Array[Vector3], r0: float, r1: float, sides: int, col: Color) -> void:
	## A round bar through pts, smooth to the light.
	var side := Vector3.ZERO
	var rings: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	for i in range(pts.size()):
		var along := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for k in range(sides + 1):
			var d := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append(pts[i] + d * lerpf(r0, r1, float(i) / (pts.size() - 1)))
			out.append(d)
		rings.append(ring)
		outs.append(out)
	for i in range(pts.size() - 1):
		for k in range(sides):
			var at := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			var n := [outs[i][k], outs[i][k + 1], outs[i + 1][k + 1], outs[i + 1][k]]
			_smooth(at, n, col)
	var last := pts.size() - 1
	var on := (pts[last] - pts[last - 1]).normalized()
	for k in range(sides):
		_poly([rings[last][k], rings[last][k + 1], pts[last] + on * r1 * 0.5], col, on)


func _smooth(at: Array, out: Array, col: Color) -> void:
	var across := ((at[1] - at[0]) as Vector3).cross(at[2] - at[0])
	var flip := across.dot(out[0] + out[2]) > 0.0
	for k: int in [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]:
		var n: Vector3 = out[k]
		st.set_normal(n.normalized())
		st.set_color(_times(_aged(col, (at[k] as Vector3).y), 1.05 * _painted(n.normalized())))
		st.add_vertex(at[k])


func _turned(o: Transform3D, prof: Array, col: Color, sides := 7) -> void:
	## A body turned round the local Y of o: [radius, height] from foot to head.
	for k in range(prof.size() - 1):
		var rise := Vector2(prof[k + 1][1] - prof[k][1], prof[k][0] - prof[k + 1][0]).normalized()
		for i in range(sides):
			var at := []
			var out := []
			for q: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var d := Vector3(cos(TAU * q[0] / sides), 0.0, sin(TAU * q[0] / sides))
				at.append(o * (d * prof[q[1]][0] + Vector3.UP * prof[q[1]][1]))
				out.append(o.basis * (d * rise.x + Vector3.UP * rise.y))
			_smooth(at, out, col)


static func _curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(n + 1):
		out.append(a.bezier_interpolate(b, c, d, float(i) / n))
	return out
