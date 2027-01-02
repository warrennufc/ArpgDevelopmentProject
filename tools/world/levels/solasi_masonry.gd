extends RefCounted
## Laid stone for the Solasi's college and star tower (World & Levels tool, not shipped):
## single stones with worn edges set in a wall's face, and the dressed stones of a pointed
## opening cut deep into it. Faces the fixed camera never sees are not built, so a wall can
## be laid stone by stone and stay cheap. Original work.

## Toward the fixed game camera. Faces turned away from it are never built.
const EYE := Vector3(0.579, 0.574, 0.579)
const ASHLAR := Color(0.47, 0.45, 0.41, 0.21)
const DRESSED := Color(0.56, 0.53, 0.47, 0.21)
## Stone close to the fire, which only ever lights it red.
const RUDDY := Color(0.46, 0.27, 0.19, 0.21)
const JOINT := Color(0.15, 0.135, 0.12, 0.25)
const CHAR := Color(0.06, 0.05, 0.045, 0.0)
const COAL := Color(1.0, 0.36, 0.1, 0.0)


## A quad a-b-c-d round its edge, left out if the camera can never see its front. `cols`
## is one Color or four; `uvs`, for the surface fire shines on, holds [light, soot].
static func quad(
	to: SurfaceTool, p: Array, cols: Variant, outward: Vector3, uvs: Array = []
) -> void:
	var n: Vector3 = (p[2] - p[0]).cross(p[3] - p[1])
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var order := [0, 2, 1, 0, 3, 2]
	if n.dot(outward) < 0.0:
		n = -n
		order = [0, 1, 2, 0, 2, 3]
	if n.dot(EYE) < -0.03:
		return
	to.set_normal(n)
	for i: int in order:
		to.set_color(cols if cols is Color else cols[i])
		if not uvs.is_empty():
			to.set_uv(uvs[i])
		to.add_vertex(p[i])


## One stone in a wall's face: four corners in the face's own plane, standing `out` proud
## of it, with its edges worn off all round.
static func stone(
	to: SurfaceTool,
	at: Transform3D,
	p: Array,
	out: float,
	worn: float,
	col: Color,
	uvs := [],
	edge := 1.12
) -> void:
	var mid: Vector2 = (p[0] + p[1] + p[2] + p[3]) * 0.25
	var low := []
	var high := []
	for q: Vector2 in p:
		var inward := Vector2(signf(mid.x - q.x), signf(mid.y - q.y)) * worn
		low.append(at * Vector3(q.x, q.y, out - worn * 1.6))
		high.append(at * Vector3(q.x + inward.x, q.y + inward.y, out))
	quad(to, high, col, at.basis.z, uvs)
	var rim := Color(col.r * edge, col.g * edge, col.b * edge, col.a)
	for k in range(4):
		var m := (k + 1) % 4
		var side: Vector2 = (p[k] + p[m]) * 0.5 - mid
		var facing := at.basis * Vector3(side.x, side.y, 0.0).normalized() + at.basis.z * 0.5
		var uv := [] if uvs.is_empty() else [uvs[k], uvs[m], uvs[m], uvs[k]]
		quad(to, [low[k], low[m], high[m], high[k]], rim, facing, uv)


## Half the width of a pointed opening at height y.
static func half_at(o: Dictionary, y: float) -> float:
	if y >= o["apex"] or y < o["sill"] - 0.01:
		return 0.0
	var a: float = o["a"]
	var rise: float = o["apex"] - o["spring"]
	var up := maxf(y - o["spring"], 0.0)
	var r := (a * a + rise * rise) / (2.0 * a)
	return maxf(a - r + sqrt(maxf(r * r - up * up, 0.0)), 0.0)


## Heights of the joints up one side of an opening: even courses, then even voussoirs.
static func joints(o: Dictionary, courses: int, arch: int) -> Array:
	var out := []
	for k in range(courses):
		out.append(lerpf(o["sill"], o["spring"], float(k) / courses))
	for k in range(arch + 1):
		out.append(lerpf(o["spring"], o["apex"], sin(PI * 0.5 * k / arch)))
	return out


## The dressed stones of a pointed opening: long and short jambs, voussoirs, and the splay
## behind them `deep` into the wall. `glow` is the fire's light on them, 0 for a cold one.
static func frame(
	to: SurfaceTool,
	at: Transform3D,
	sizes: Array,
	deep: float,
	dice: RandomNumberGenerator,
	glow := -1.0
) -> void:
	var outer: Dictionary = sizes[0]
	var inner: Dictionary = sizes[1]
	var arch: int = sizes[2]
	var wide: float = sizes[3]
	var courses := maxi(2, roundi((outer["spring"] - outer["sill"]) / 0.52))
	var ys := joints(outer, courses, arch)
	var zs := joints(inner, courses, arch)
	# The keystone, which stands out a little further than the rest.
	var head: float = outer["apex"]
	var cold := Vector2(maxf(glow, 0.0) * 0.4, 0.15)
	var key := [
		Vector2(-0.09, head - 0.08),
		Vector2(0.09, head - 0.08),
		Vector2(0.17, head + wide + 0.04),
		Vector2(-0.17, head + wide + 0.04)
	]
	stone(to, at, key, 0.15, 0.03, DRESSED, [cold, cold, cold, cold] if glow >= 0.0 else [])
	for s: float in [-1.0, 1.0]:
		for j in range(ys.size() - 1):
			var p := Vector2(s * half_at(outer, ys[j]), ys[j])
			var q := Vector2(s * half_at(outer, ys[j + 1]), ys[j + 1])
			var t := dice.randf_range(0.84, 1.12)
			var col := Color(DRESSED.r * t, DRESSED.g * t, DRESSED.b * t, 0.21)
			var reach := wide * (1.45 if j % 2 == 0 else 0.9)
			var n0 := Vector2(s, 0) * reach
			var n1 := n0
			if ys[j + 1] > outer["spring"] + 0.01:
				var rise: float = outer["apex"] - outer["spring"]
				n0 = Vector2(s * 1.0, (p.y - outer["spring"]) / rise * 1.25).normalized() * wide
				n1 = Vector2(s * 1.0, (q.y - outer["spring"]) / rise * 1.25).normalized() * wide
			var gap := (q - p).normalized() * 0.015
			var soot := clampf((ys[j] - outer["spring"]) * 0.35, 0.0, 0.8)
			var face := []
			var deeper := []
			if glow >= 0.0:
				var near := Vector2(glow * 0.72, soot * 0.5)
				var far := Vector2(glow * 0.3, soot)
				face = [near, near, far, far]
				deeper = [near, near, Vector2(glow, soot * 0.4), Vector2(glow, soot * 0.4)]
			stone(to, at, [p + gap, q - gap, q + n1 - gap, p + n0 + gap], 0.11, 0.035, col, face)
			var i0 := Vector2(s * half_at(inner, zs[j]), zs[j])
			var i1 := Vector2(s * half_at(inner, zs[j + 1]), zs[j + 1])
			var hot := Color(RUDDY.r * t, RUDDY.g * t, RUDDY.b * t, 0.21) if glow > 0.0 else col
			var reveal := [
				at * Vector3(p.x + gap.x, p.y + gap.y, 0.06),
				at * Vector3(q.x - gap.x, q.y - gap.y, 0.06),
				at * Vector3(i1.x, i1.y - 0.02, -deep),
				at * Vector3(i0.x, i0.y + 0.02, -deep),
			]
			var into := at.basis * Vector3(-s, -0.2, 0.3)
			quad(to, reveal, hot, into, deeper)


## A box of three faces, for what only the camera's side is seen of.
static func slab(
	to: SurfaceTool, at: Transform3D, c: Vector3, s: Vector3, col: Color, uv := Vector2(-1, 0)
) -> void:
	var h := s * 0.5
	var uvs := [] if uv.x < 0.0 else [uv, uv, uv, uv]
	for a in [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP]
	]:
		var u: Vector3 = a[0] * h
		var v: Vector3 = a[1] * h
		for sgn: float in [-1.0, 1.0]:
			var n: Vector3 = a[2] * sgn
			var m := c + n * h
			var p := [at * (m - u - v), at * (m + u - v), at * (m + u + v), at * (m - u + v)]
			quad(to, p, col, at.basis * n, uvs)


## The corners over a pointed opening, out to `reach` from its middle, which courses that
## end square beside the arch leave open.
static func spandrels(
	to: SurfaceTool, at: Transform3D, o: Dictionary, reach: float, col: Color
) -> void:
	for k in range(5):
		var y0 := lerpf(o["spring"] - 0.1, o["apex"] + 0.5, k / 5.0)
		var y1 := lerpf(o["spring"] - 0.1, o["apex"] + 0.5, (k + 1) / 5.0)
		for s: float in [-1.0, 1.0]:
			var p := [
				at * Vector3(s * half_at(o, y0), y0, -0.05),
				at * Vector3(s * reach, y0, -0.05),
				at * Vector3(s * reach, y1, -0.05),
				at * Vector3(s * half_at(o, y1), y1, -0.05)
			]
			quad(to, p, col, at.basis.z)
