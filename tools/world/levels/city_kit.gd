extends RefCounted
## Flat-shaded, low-poly mesh pieces for the Act 4 city dresser (World & Levels
## tool, not shipped). Every piece writes straight into a SurfaceTool with its
## own face normals, so stone blocks keep hard edges at the isometric camera.
##
## Vertex colour alpha picks the pattern in city_stone.gdshader: 1.0 coursed
## rubble stone, 0.5 lime render over stone, 0.0 plain (timber, slate, iron,
## cloth). Faces are oriented from an outward hint, so callers never have to
## think about winding. Original work.

## How much of its colour a fallen block keeps where it meets the ground.
const SHADED := 0.5


## A quad a-b-c-d (any winding); `outward` says which side is the front.
static func quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, outward: Vector3
) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		n = (c - a).cross(d - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(outward) < 0.0:
		var t := b
		b = d
		d = t
		n = -n
	st.set_normal(n.normalized())
	st.set_color(col)
	# Godot's front faces wind clockwise as seen from the front.
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)


static func tri(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, outward: Vector3
) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot(outward) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	st.set_normal(n.normalized())
	st.set_color(col)
	for v in [a, c, b]:
		st.add_vertex(v)


## A column from x0..x1 (local X), z0..z1 (local Z), bottom y0, with its top
## sloping from hl at x0 to hr at x1 (gables, broken wall tops). `xf` places it.
# gdlint:ignore = function-arguments-number
static func column(
	st: SurfaceTool,
	xf: Transform3D,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y0: float,
	hl: float,
	hr: float,
	col: Color,
	top_col: Color
) -> void:
	var p := [
		xf * Vector3(x0, y0, z1),
		xf * Vector3(x1, y0, z1),
		xf * Vector3(x1, hr, z1),
		xf * Vector3(x0, hl, z1),
		xf * Vector3(x0, y0, z0),
		xf * Vector3(x1, y0, z0),
		xf * Vector3(x1, hr, z0),
		xf * Vector3(x0, hl, z0),
	]
	var c: Vector3 = xf * Vector3((x0 + x1) * 0.5, (y0 + (hl + hr) * 0.5) * 0.5, (z0 + z1) * 0.5)
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2]]
	for f in faces:
		var a: Vector3 = p[f[0]]
		var b: Vector3 = p[f[1]]
		var cc: Vector3 = p[f[2]]
		var d: Vector3 = p[f[3]]
		quad(st, a, b, cc, d, col, (a + cc) * 0.5 - c)
	quad(st, p[3], p[2], p[6], p[7], top_col, xf.basis * Vector3.UP)


## An axis-aligned box in local space (centre, size), placed by xf.
static func box(st: SurfaceTool, xf: Transform3D, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	column(
		st,
		xf,
		c.x - h.x,
		c.x + h.x,
		c.z - h.z,
		c.z + h.z,
		c.y - h.y,
		c.y + h.y,
		c.y + h.y,
		col,
		col
	)


## A tapered prism (tower, shaft, step, bowl). `tops` optionally gives a top
## height per side for broken, jagged tops; the cap is then left open.
static func prism(
	st: SurfaceTool,
	xf: Transform3D,
	base: Vector3,
	r0: float,
	r1: float,
	h: float,
	sides: int,
	col: Color,
	top_col: Color,
	tops: Array = []
) -> void:
	var ring0 := []
	var ring1 := []
	for k in range(sides + 1):
		var a := TAU * k / sides
		var dir := Vector3(cos(a), 0.0, sin(a))
		var th: float = h if tops.is_empty() else float(tops[k % sides])
		ring0.append(xf * (base + dir * r0))
		ring1.append(xf * (base + dir * lerpf(r0, r1, th / maxf(h, 0.01)) + Vector3(0, th, 0)))
	var axis0: Vector3 = xf * base
	var along: Vector3 = (xf.basis * Vector3.UP).normalized()
	for k in range(sides):
		var mid: Vector3 = (ring0[k] + ring1[k + 1]) * 0.5
		var out := mid - axis0
		out -= along * out.dot(along)  # a prism lying on its side has sides all round too
		quad(st, ring0[k], ring0[k + 1], ring1[k + 1], ring1[k], col, out)
	if tops.is_empty():
		var top: Vector3 = xf * (base + Vector3(0, h, 0))
		for k in range(sides):
			tri(st, top, ring1[k], ring1[k + 1], top_col, xf.basis * Vector3.UP)


static func cone(
	st: SurfaceTool, xf: Transform3D, base: Vector3, r: float, h: float, sides: int, col: Color
) -> void:
	var tip: Vector3 = xf * (base + Vector3(0, h, 0))
	var c: Vector3 = xf * (base + Vector3(0, h * 0.3, 0))
	for k in range(sides):
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var p0: Vector3 = xf * (base + Vector3(cos(a0), 0, sin(a0)) * r)
		var p1: Vector3 = xf * (base + Vector3(cos(a1), 0, sin(a1)) * r)
		tri(st, p0, p1, tip, col, (p0 + p1) * 0.5 - c)


## A beam of square section w from a to b (rafters, posts, shafts, bars).
static func beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var fwd := b - a
	if fwd.length_squared() < 1e-8:
		return
	var up := Vector3.UP if absf(fwd.normalized().dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var s1 := fwd.cross(up).normalized() * w * 0.5
	var s2 := fwd.cross(s1).normalized() * w * 0.5
	var c := (a + b) * 0.5
	var q := [a + s1 + s2, a - s1 + s2, a - s1 - s2, a + s1 - s2]
	var r := [b + s1 + s2, b - s1 + s2, b - s1 - s2, b + s1 - s2]
	for k in range(4):
		var k2 := (k + 1) % 4
		quad(st, q[k], q[k2], r[k2], r[k], col, (q[k] + r[k2]) * 0.5 - c)
	quad(st, q[0], q[1], q[2], q[3], col, a - b)
	quad(st, r[0], r[1], r[2], r[3], col, b - a)


## A piece of building rubble: a fallen block that broke along its beds, with flat
## faces and square arrises, most with one corner knocked off, lying down more often
## than leaning. Anything that is not stone (alpha 0.3 or less) is a rock().
static func rubble(
	st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator
) -> void:
	if col.a <= 0.3:
		rock(st, c, r, col, rng)
		return
	var yaw := rng.randf() * TAU
	var tilt := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	var k: Array[Vector3] = []
	for i in range(8):
		k.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	var shade := rng.randf_range(0.8, 1.15)
	# One stone: its own bare face, not a wall pattern shrunk onto it.
	var cc := Color(col.r * shade, col.g * shade, col.b * shade, 0.25)
	_block(st, c, r, cc, yaw, tilt, k)


## A broken block of stone (rubble, heaved setts, sacks with a cloth colour): a
## box with every corner knocked about, so it lies on a face like real rubble.
static func rock(
	st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator
) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU)
	basis = basis * Basis(Vector3.RIGHT, rng.randf_range(-0.55, 0.55))
	basis = basis * Basis(Vector3.BACK, rng.randf_range(-0.45, 0.45))
	var v := []
	for i in range(8):
		var corner := Vector3(
			1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0
		)
		var k := Vector3(
			rng.randf_range(0.45, 0.95), rng.randf_range(0.55, 1.0), rng.randf_range(0.45, 0.95)
		)
		v.append(c + basis * (corner * k * r))
	var shade := rng.randf_range(0.8, 1.15)
	# A block is one stone: its own bare face, not a wall pattern shrunk onto it.
	var face := 0.25 if col.a > 0.3 else col.a
	var cc := Color(col.r * shade, col.g * shade, col.b * shade, face)
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var a: Vector3 = v[f[0]]
		var b: Vector3 = v[f[1]]
		var d: Vector3 = v[f[2]]
		var e: Vector3 = v[f[3]]
		tri(st, a, b, d, cc, (a + b + d) / 3.0 - c)
		tri(st, a, d, e, cc, (a + d + e) / 3.0 - c)


## A flat face of a block, darker toward the ground it lies on, where dirt and shade gather:
## `low` holds the corners that touch it.
static func _grounded(
	st: SurfaceTool, pts: Array[Vector3], col: Color, outward: Vector3, low: Array[int]
) -> void:
	var n := (pts[1] - pts[0]).cross(pts[2] - pts[0])
	if n.length_squared() < 1e-12:
		return
	var turned := n.dot(outward) < 0.0
	st.set_normal((-n if turned else n).normalized())
	var dark := Color(col.r * SHADED, col.g * SHADED, col.b * SHADED, col.a)
	for i in range(1, pts.size() - 1):
		# Godot's front faces wind clockwise as seen from the front.
		for k: int in [0, i, i + 1] if turned else [0, i + 1, i]:
			st.set_color(dark if k in low else col)
			st.add_vertex(pts[k])


## The block of rubble(). Its underside is left out: the game camera never sees it.
static func _block(
	st: SurfaceTool,
	c: Vector3,
	r: Vector3,
	col: Color,
	yaw: float,
	tilt: Vector2,
	k: Array[Vector3]
) -> void:
	var lean := Vector2(
		pow(absf(tilt.x), 3.0) * signf(tilt.x), pow(absf(tilt.y), 3.0) * signf(tilt.y)
	)
	var basis := Basis(Vector3.UP, yaw)
	basis = basis * Basis(Vector3.RIGHT, lean.x * 0.6) * Basis(Vector3.BACK, lean.y * 0.6)
	var h := (Vector3(0.6, 0.62, 0.55) + k[0] * Vector3(0.38, 0.33, 0.35)) * r
	# A block is a little out of square: its top slides over its bed.
	var skew := Vector3((k[1].x - 0.5) * 0.3 * h.x, 0.0, (k[1].z - 0.5) * 0.3 * h.z)
	var foot: Array[Vector3] = []
	var top: Array[Vector3] = []
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		foot.append(c + basis * Vector3(q.x * h.x, -h.y, q.y * h.z))
		top.append(c + basis * (Vector3(q.x * h.x, h.y, q.y * h.z) * 0.96 + skew))
	var lid := col * Color(1.1, 1.1, 1.1, 1.0)
	if k[2].x > 0.7:
		for i in range(4):
			var j := (i + 1) % 4
			var out := (foot[i] + top[j]) * 0.5 - c
			_grounded(st, [foot[i], foot[j], top[j], top[i]], col, out, [0, 1])
		_grounded(st, [top[0], top[1], top[2], top[3]], lid, basis.y, [])
		return
	# Corner 0 is knocked off (the yaw decides which way that looks).
	var cut := Vector3(0.25, 0.3, 0.25) + k[3] * Vector3(0.45, 0.5, 0.45)
	var e1 := top[0].lerp(top[1], cut.x)
	var e3 := top[0].lerp(top[3], cut.z)
	var down := top[0].lerp(foot[0], cut.y)
	for i in [1, 2]:
		var out := (foot[i] + top[i + 1]) * 0.5 - c
		_grounded(st, [foot[i], foot[i + 1], top[i + 1], top[i]], col, out, [0, 1])
	for q in [[1, e1], [3, e3]]:
		var j: int = q[0]
		var e: Vector3 = q[1]
		var out := (foot[0] + top[j]) * 0.5 - c
		_grounded(st, [foot[0], foot[j], top[j], e, down], col, out, [0, 1])
	_grounded(st, [e1, top[1], top[2], top[3], e3], lid, basis.y, [])
	_grounded(st, [e1, e3, down], col * Color(1.2, 1.2, 1.2, 1.0), top[0] - c, [])


## A crystal standing on `base` along `dir`: six uneven sides, each shaft face ending
## at its own height, the point off centre, as quartz grows. The vertex colour carries
## what star_glass.gdshader draws with: red the vein strength, and on a shaft face
## (alpha 0.5) green runs across it and blue up it; on a point (alpha 0) green and
## blue are the weights of its two foot corners, so the shader finds every arris.
static func crystal(
	st: SurfaceTool,
	base: Vector3,
	dir: Vector3,
	length: float,
	radius: float,
	col: Color,
	twist: float
) -> void:
	dir = dir.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var s1 := dir.cross(up).normalized()
	var s2 := dir.cross(s1).normalized()
	var grain := base.x * 3.7 + base.z * 5.3 + twist * 2.9
	var r0: Array[Vector3] = []
	var r1: Array[Vector3] = []
	var rise: Array[float] = []
	for k in range(6):
		var a := TAU * k / 6.0 + twist + (_grain(grain, k) - 0.5) * 0.5
		var off := (s1 * cos(a) + s2 * sin(a)) * radius * lerpf(0.76, 1.14, _grain(grain, k + 6))
		var h := lerpf(0.6, 0.86, _grain(grain, k + 12))
		r0.append(base + off - dir * radius * 0.6)
		r1.append(r0[k].lerp(base + off * 0.82 + dir * length, h))
		rise.append(h)
	var lean := (s1 * (_grain(grain, 20) - 0.5) + s2 * (_grain(grain, 21) - 0.5)) * radius
	var tip := base + dir * length + lean * 0.9
	var axis := base + dir * length * 0.4
	for k in range(6):
		var j := (k + 1) % 6
		var out := (r0[k] + r1[j]) * 0.5 - axis
		out -= dir * out.dot(dir)
		var n := (r0[j] - r0[k]).cross(r1[k] - r0[k]).normalized()
		n = n if n.dot(out) > 0.0 else -n
		var left := Color(col.r, 0.0, 0.0, 0.5)
		var right := Color(col.r, 1.0, 0.0, 0.5)
		var left_up := Color(col.r, 0.0, rise[k], 0.5)
		var right_up := Color(col.r, 1.0, rise[j], 0.5)
		_facet(st, r0[k], r0[j], r1[j], [left, right, right_up], n)
		_facet(st, r0[k], r1[j], r1[k], [left, right_up, left_up], n)
		n = (r1[j] - r1[k]).cross(tip - r1[k]).normalized()
		n = n if n.dot(out) > 0.0 else -n
		var point := [Color(col.r, 1, 0, 0), Color(col.r, 0, 1, 0), Color(col.r, 0, 0, 0)]
		_facet(st, r1[k], r1[j], tip, point, n)


static func _grain(from: float, k: int) -> float:
	return fposmod(sin(from + k * 12.9898) * 43758.5453, 1.0)


## A triangle with a colour at each corner, turned to face along n.
static func _facet(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, cols: Array, n: Vector3
) -> void:
	st.set_normal(n)
	var order := [0, 2, 1] if (b - a).cross(c - a).dot(n) > 0.0 else [0, 1, 2]
	var v := [a, b, c]
	for i in order:
		st.set_color(cols[i])
		st.add_vertex(v[i])
