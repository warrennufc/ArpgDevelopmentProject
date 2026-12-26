extends RefCounted
## Reusable mine meshes for dress_mine.gd (World & Levels tool, not shipped):
## ember-crystal prisms and clusters, pit props, tubs and rails, kneeling
## gallowglass and squared masonry.
##
## References: docs/art/inspiration/2026-12-26-act2-ember-mines, Agricola's
## woodcuts of mine works. Original work.

const GLASS := Color(0.07, 0.076, 0.105)
const PITWOOD := Color(0.29, 0.225, 0.16)
const PITWOOD_DARK := Color(0.17, 0.13, 0.095)
const PALE_CUT := Color(0.44, 0.35, 0.24)
const RUST := Color(0.24, 0.13, 0.08)
const IRON := Color(0.15, 0.145, 0.15)
const MAIL := Color(0.17, 0.175, 0.19)
const FROST := Color(0.5, 0.55, 0.63)

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder


func face(st: SurfaceTool, pts: Array, col: Color, centre: Vector3) -> void:
	## A flat convex polygon turned to face away from `centre`.
	var out: Vector3 = ((pts[0] as Vector3) + pts[1] + pts[2]) / 3.0 - centre
	var up: Vector3 = ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0])
	var turn: bool = up.dot(out) < 0.0
	st.set_smooth_group(-1)
	st.set_color(col)
	for k in range(1, pts.size() - 1):
		var tri := [pts[0], pts[k + 1], pts[k]] if turn else [pts[0], pts[k], pts[k + 1]]
		for p in tri:
			st.add_vertex(p)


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
			face(st, quad, side, mid)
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
		face(st, quad, side, shoulder)
	var cap := root + up * long * (0.9 if snapped else 1.0)
	for k in range(6):
		face(st, [top[k], top[(k + 1) % 6], cap], tip * 1.2, shoulder)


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
	b.call("_tube", st, [a, a.lerp(c, 0.5), c], [r * 1.05, r, r * 0.94], col * 0.8, col, 8)
	var d := (c - a).normalized()
	for q in [[a, -1.0], [c, 1.0]]:
		var n: Vector3 = d * float(q[1])
		var s := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var t := s.cross(n)
		var disc := []
		for k in range(8):
			var ang := TAU * k / 8.0
			disc.append((q[0] as Vector3) + n * 0.01 + (s * cos(ang) + t * sin(ang)) * r * 0.97)
		face(st, disc, PALE_CUT, (q[0] as Vector3) - n)


func ashlar(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	## One squared block with a worn chamfer, for the legion's and empire's work.
	var h := size * 0.5
	var e := 0.035
	var tone := col * rng.randf_range(0.82, 1.12)
	for ax in range(3):
		for side in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var quad := []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = side * h[ax]
				p[u] = q[0] * (h[u] - e)
				p[v] = q[1] * (h[v] - e)
				quad.append(xf * p)
			var lit := tone * (1.12 if ax == 1 and side > 0 else 0.92)
			face(st, quad, lit, xf.origin)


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


func rag_sheet(st: SurfaceTool, rows: Array, col: Color) -> void:
	## Joins rows of points into cloth.
	for r in range(rows.size() - 1):
		var a: Array = rows[r]
		var c: Array = rows[r + 1]
		st.set_smooth_group(0)
		for k in range(a.size() - 1):
			var shade := 0.72 + 0.4 * absf(sin(k * 1.7))
			st.set_color(col * shade)
			for v in [a[k], c[k], c[k + 1], a[k], c[k + 1], a[k + 1]]:
				st.add_vertex(v)


func kneeler(iron: SurfaceTool, cloth: SurfaceTool, seed_i: int) -> void:
	## A gallowglass on one knee, head bowed, hands on the haft of his planted
	## sparth. Local +x is the way he faces. Mail and plate go to `iron`.
	rng.seed = 700 + seed_i
	var skirt := []
	for q in [[0.02, 0.5, 0.42], [0.3, 0.4, 0.35], [0.62, 0.27, 0.25], [0.88, 0.2, 0.25]]:
		skirt.append(q)
	skirt.append_array([[1.12, 0.19, 0.29], [1.25, 0.13, 0.2]])
	var prev := []
	for q in skirt:
		var ring := []
		for k in range(18):
			var a := TAU * k / 18.0
			var fold := 1.0 + 0.06 * sin(a * 6.0 + seed_i) * (1.0 - float(q[0]))
			ring.append(Vector3(cos(a) * q[1] * fold + q[0] * 0.07, q[0], sin(a) * q[2] * fold))
		if not prev.is_empty():
			iron.set_smooth_group(0)
			for k in range(18):
				iron.set_color(MAIL * (0.55 + 0.45 * float(q[0])))
				var k2 := (k + 1) % 18
				for v in [prev[k], ring[k2], ring[k], prev[k], prev[k2], ring[k2]]:
					iron.add_vertex(v)
		prev = ring
	var shin := [Vector3(0.05, 0.42, 0.15), Vector3(0.48, 0.5, 0.17), Vector3(0.5, 0.02, 0.17)]
	b.call("_tube", iron, shin, [0.14, 0.12, 0.07], MAIL * 0.7, IRON, 8)
	for s in [-1.0, 1.0]:
		var arm := [
			Vector3(0.09, 1.16, s * 0.27),
			Vector3(0.32, 0.95, s * 0.3),
			Vector3(0.52, 0.98, s * 0.05)
		]
		b.call("_tube", iron, arm, [0.095, 0.085, 0.055], MAIL, MAIL * 0.8, 8)
		b.call(
			"_blob", iron, Vector3(0.08, 1.18, s * 0.27), Vector3(0.13, 0.09, 0.11), IRON, 0.05, 1
		)
	var neck := [Vector3(0.1, 1.16, 0), Vector3(0.16, 1.29, 0), Vector3(0.2, 1.4, 0)]
	b.call("_tube", iron, neck, [0.24, 0.18, 0.13], MAIL * 0.9, MAIL * 1.1, 12)
	var helm := [
		Vector3(0.27, 1.33, 0),
		Vector3(0.23, 1.46, 0),
		Vector3(0.15, 1.58, 0),
		Vector3(0.05, 1.68, 0)
	]
	b.call("_tube", iron, helm, [0.13, 0.145, 0.105, 0.005], IRON * 1.3, IRON * 2.2, 12)
	var rows := []
	for r in range(8):
		var t := r / 7.0
		var row := []
		for k in range(11):
			var u := k / 10.0 - 0.5
			var drop := 1.27 - 1.22 * t
			if r == 7:
				drop += rng.randf_range(0.0, 0.2)
			var bulge := 0.04 * sin(k * 1.4 + seed_i)
			row.append(Vector3(-0.07 - 0.42 * pow(t, 0.8) + bulge, drop, u * (0.52 + 0.55 * t)))
		rows.append(row)
	rag_sheet(cloth, rows, Color(0.13, 0.07, 0.065))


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
