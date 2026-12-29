extends RefCounted
## Reusable mine meshes for dress_mine.gd (World & Levels tool, not shipped):
## ember-crystal prisms and clusters, pit props, tubs and rails, and
## squared masonry.
##
## References: docs/art/inspiration/2026-12-26-act2-ember-mines, Agricola's
## woodcuts of mine works. Original work.

const GLASS := Color(0.07, 0.076, 0.105)
const PITWOOD := Color(0.29, 0.225, 0.16)
const PITWOOD_DARK := Color(0.17, 0.13, 0.095)
const PALE_CUT := Color(0.44, 0.35, 0.24)
const RUST := Color(0.24, 0.13, 0.08)
const IRON := Color(0.15, 0.145, 0.15)
const BEAM_SIDES := 10

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder


func face(st: SurfaceTool, pts: Array, col: Color, centre: Vector3, uvs := [], grain := []) -> void:
	## A flat convex polygon turned to face away from `centre`. `uvs`, one a point,
	## tell the crystal shader where a prism's edges run; `grain` (metres across and
	## along the wood) does the same for mine_timber.gdshader.
	var out: Vector3 = ((pts[0] as Vector3) + pts[1] + pts[2]) / 3.0 - centre
	var up: Vector3 = ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0])
	var turn: bool = up.dot(out) < 0.0
	st.set_smooth_group(-1)
	st.set_color(col)
	for k in range(1, pts.size() - 1):
		for i: int in [0, k + 1, k] if turn else [0, k, k + 1]:
			st.set_uv(uvs[i] if uvs else Vector2(0.5, 0.0))
			st.set_uv2(grain[i] if grain else Vector2.ZERO)
			st.add_vertex(pts[i])


func prism(
	st: SurfaceTool,
	root: Vector3,
	axis: Vector3,
	long: float,
	r: float,
	life := 0.0,
	snapped := false
) -> void:
	## One six-sided prism: uneven sides, a growth step, a chisel tip or a clean
	## break. `life` (0..1) is the ember left in it, strongest at the root.
	var up := axis.normalized()
	var s := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
	var t := s.cross(up)
	var ring := []
	for k in range(6):
		var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / 6.0
		ring.append((s * cos(a) + t * sin(a)) * r * rng.randf_range(0.78, 1.14))
	var step := rng.randf_range(0.35, 0.6)
	# Each face takes the light its own way, or a prism reads as a round log.
	var facet := []
	for k in range(6):
		facet.append([0.55, 1.5, 0.85, 1.9, 0.65, 1.2][k] * rng.randf_range(0.85, 1.15))
	var cuts := [[-0.12, 1.0], [step, 1.0], [step + 0.012, 0.88], [0.8, 0.84]]
	var tone := GLASS * rng.randf_range(0.8, 1.35)
	for i in range(cuts.size() - 1):
		var c0: Array = cuts[i]
		var c1: Array = cuts[i + 1]
		var col := Color(tone.r, tone.g, tone.b, life * (1.0 - 0.75 * maxf(float(c0[0]), 0.0)))
		var mid: Vector3 = root + up * long * (float(c0[0]) + float(c1[0])) * 0.5
		for k in range(6):
			var p: Vector3 = ring[k]
			var q: Vector3 = ring[(k + 1) % 6]
			var lo := root + up * long * float(c0[0])
			var hi := root + up * long * float(c1[0])
			var quad := [lo + p * c0[1], lo + q * c0[1], hi + q * c1[1], hi + p * c1[1]]
			var side: Color = col * float(facet[k])
			side.a = col.a
			var y0 := long * float(c0[0])
			var y1 := long * float(c1[0])
			face(st, quad, side, mid, _strip(y0, y1))
	var top := []
	for k in range(6):
		var p: Vector3 = ring[k]
		var h := long * (rng.randf_range(0.84, 0.95) if snapped else 1.0)
		var w := 0.8 if snapped else 0.08 + 0.2 * absf(p.normalized().dot(s))
		top.append(root + up * h + p * w)
	var shoulder := root + up * long * 0.8
	var tip := Color(tone.r, tone.g, tone.b, life * 0.2) * 1.25
	tip.a = life * 0.2
	for k in range(6):
		var k2 := (k + 1) % 6
		var quad := [shoulder + ring[k] * 0.84, shoulder + ring[k2] * 0.84, top[k2], top[k]]
		var side: Color = tip * float(facet[k])
		side.a = tip.a
		face(st, quad, side, shoulder, _strip(long * 0.8, long))
	var cap := root + up * long * (0.9 if snapped else 1.0)
	for k in range(6):
		face(st, [top[k], top[(k + 1) % 6], cap], tip * 1.2, shoulder)


func _strip(from: float, to: float) -> Array:
	## Across a prism's face and along it, for the crystal shader.
	return [Vector2(0, from), Vector2(1, from), Vector2(1, to), Vector2(0, to)]


func cluster(
	st: SurfaceTool, at: Vector3, axis: Vector3, r: float, tall: float, life := 0.0
) -> void:
	## Prisms fanned from one root: a tall one and its broken family.
	prism(st, at, axis, tall, r * 0.5, life, rng.randf() < 0.3)
	for k in range(6):
		var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var lean := (axis.normalized() + out * rng.randf_range(0.35, 0.95)).normalized()
		var size := rng.randf_range(0.25, 0.62)
		var foot := at + out * r * rng.randf_range(0.35, 0.7)
		prism(st, foot, lean, tall * size, r * rng.randf_range(0.18, 0.32), life, rng.randf() < 0.4)


func beam(st: SurfaceTool, a: Vector3, c: Vector3, r: float, col := PITWOOD) -> void:
	## A round pit timber with pale sawn ends.
	var d := (c - a).normalized()
	var s := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var t := d.cross(s).normalized()
	var long := a.distance_to(c)
	var piece := _own_grain(a)
	var last := []
	for i in range(3):
		var ring := []
		var thick: float = r * [1.05, 1.0, 0.94][i]
		for k in range(BEAM_SIDES + 1):
			var ang := TAU * k / BEAM_SIDES
			var at := a.lerp(c, i * 0.5) + (s * cos(ang) + t * sin(ang)) * thick
			ring.append([at, piece + Vector2(ang * r, long * i * 0.5)])
		if last:
			st.set_smooth_group(0)
			for k in range(BEAM_SIDES):
				for v: Array in [last[k], last[k + 1], ring[k + 1], last[k], ring[k + 1], ring[k]]:
					st.set_color(col * (0.85 + 0.075 * i))
					st.set_uv2(v[1])
					st.add_vertex(v[0])
		last = ring
	for q in [[a, -1.0], [c, 1.0]]:
		var n: Vector3 = d * float(q[1])
		var disc := []
		for k in range(8):
			var ang := TAU * k / 8.0
			disc.append((q[0] as Vector3) + n * 0.01 + (s * cos(ang) + t * sin(ang)) * r * 0.97)
		face(st, disc, PALE_CUT, (q[0] as Vector3) - n)


## Where a piece of timber was cut from: no two show the same grain.
func _own_grain(at: Vector3) -> Vector2:
	var h := at.dot(Vector3(12.9898, 78.233, 37.719))
	return Vector2(1.0 + fposmod(h, 41.0), 1.0 + fposmod(h * 1.7, 53.0))


func ashlar(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	## One squared block with a worn chamfer, for the legion's and empire's work, and
	## every sawn board: the grain runs along its longest side.
	var h := size * 0.5
	# A board keeps its thickness; only a real block has its edges knocked off.
	var thin := minf(h.x, minf(h.y, h.z))
	var e := 0.035 if thin > 0.08 else thin * 0.12
	var tone := col * rng.randf_range(0.82, 1.12)
	var piece := _own_grain(xf.origin)
	var length := size.max_axis_index()
	for ax in range(3):
		for side in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var quad := []
			var grain := []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = side * h[ax]
				p[u] = q[0] * (h[u] - e)
				p[v] = q[1] * (h[v] - e)
				quad.append(xf * p)
				grain.append(piece + (Vector2(p[v], p[u]) if u == length else Vector2(p[u], p[v])))
			var lit := tone * (1.12 if ax == 1 and side > 0 else 0.92)
			face(st, quad, lit, xf.origin, [], grain)
	if thin > 0.08:
		_chamfers(st, xf, h, e, tone, piece)


func _chamfers(
	st: SurfaceTool, xf: Transform3D, h: Vector3, e: float, tone: Color, piece: Vector2
) -> void:
	## The twelve worn edges of a block; the upper ones catch the light.
	for ax in range(3):
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for q: Array in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
			var strip := []
			for w: Array in [[-1.0, 0.0], [1.0, 0.0], [1.0, 1.0], [-1.0, 1.0]]:
				var p := Vector3.ZERO
				p[ax] = w[0] * (h[ax] - e)
				p[u] = q[0] * (h[u] - e * w[1])
				p[v] = q[1] * (h[v] - e * (1.0 - w[1]))
				strip.append(xf * p)
			var up: bool = (u == 1 and q[0] > 0.0) or (v == 1 and q[1] > 0.0)
			var grain := [piece, piece, piece, piece]
			face(st, strip, tone * (1.3 if up else 0.7), xf.origin, [], grain)


func wall(
	st: SurfaceTool,
	xf: Transform3D,
	long: float,
	tall: float,
	thick: float,
	col: Color,
	ruin := 0.0
) -> void:
	## Coursed squared stone along local x from the origin; `ruin` drops top blocks.
	var y := 0.0
	var row := 0
	while y < tall - 0.05:
		var ch := minf(rng.randf_range(0.36, 0.48), tall - y)
		var x := 0.0 if row % 2 == 0 else -0.35
		while x < long:
			var w := rng.randf_range(0.6, 1.05)
			var x0 := maxf(x, 0.0)
			var x1 := minf(x + w, long)
			x += w
			if x1 - x0 < 0.12 or (y + ch > tall - ruin and rng.randf() < 0.5):
				continue
			var at := Vector3((x0 + x1) * 0.5, y + ch * 0.5, rng.randf_range(-0.025, 0.025))
			ashlar(st, xf * Transform3D(Basis(), at), Vector3(x1 - x0, ch, thick), col)
		y += ch
		row += 1


func tub(wood: SurfaceTool, iron: SurfaceTool, xf: Transform3D, full: bool) -> void:
	## An ore tub on four iron wheels: planked, strapped, 1.5 x 0.9 x 0.75 m.
	for side in [-1.0, 1.0]:
		for k in range(3):
			var y := 0.42 + k * 0.23
			var out := 0.36 + k * 0.045
			var plank := Transform3D(Basis(), Vector3(0, y, side * out))
			ashlar(wood, xf * plank, Vector3(1.5, 0.21, 0.06), PITWOOD * 0.9)
			var end := Transform3D(Basis(), Vector3(side * (0.7 + k * 0.03), y, 0))
			ashlar(wood, xf * end, Vector3(0.06, 0.21, out * 2.0), PITWOOD * 0.8)
		for w in [-0.45, 0.45]:
			var hub := Vector3(w, 0.18, side * 0.34)
			var axle := [xf * (hub - Vector3(0, 0, 0.04)), xf * (hub + Vector3(0, 0, 0.04))]
			b.call("_tube", iron, axle, [0.18, 0.18], IRON, RUST, 12)
		for x in [-0.5, 0.0, 0.5]:
			var strap := Transform3D(
				Basis(Vector3.RIGHT, side * 0.19), Vector3(x, 0.66, side * 0.45)
			)
			ashlar(iron, xf * strap, Vector3(0.07, 0.72, 0.03), RUST)
	ashlar(
		wood, xf * Transform3D(Basis(), Vector3(0, 0.33, 0)), Vector3(1.5, 0.07, 0.72), PITWOOD_DARK
	)
	if full:
		for k in range(16):
			var at := Vector3(rng.randf_range(-0.58, 0.58), 0.98, rng.randf_range(-0.3, 0.3))
			var r := rng.randf_range(0.1, 0.2)
			b.call(
				"_blob", wood, xf * at, Vector3(r, r * 0.8, r), Color(0.11, 0.105, 0.125), 0.5, 0
			)
