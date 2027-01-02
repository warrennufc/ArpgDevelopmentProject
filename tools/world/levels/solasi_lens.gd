extends RefCounted
## The Binding Lens (World & Levels tool, not shipped): eight metres of thick old glass that
## still holds the fallen star's light, cracked from one wound, in a cast bronze ring between
## two stone piers. Matched to docs/art/inspiration/2026-12-26-act4-solasi-quarter and to
## Tycho Brahe's great rings on their stone piers; the glass itself is made like old crown
## glass: clouded, seedy, thick at the middle. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const S := preload("res://tools/world/levels/solasi_shapes.gd")
const PARTS := preload("res://tools/world/levels/solasi_instruments.gd")
const LENS_SHADER := preload("res://assets/shaders/world/solasi_lens.gdshader")

const IRON := Color(0.1, 0.095, 0.09, 0.0)
## What the shader draws on a face of the glass (vertex green): the polished front, the
## ground bevel round its edge, a broken wall, or the light in a crack.
const FRONT := 0.0
const BEVEL := 0.33
const BROKEN := 0.66
const LIGHT := 1.0
## On the disc, whose edge is at 1: where the blow fell, and where the bevel begins.
const WOUND := Vector2(-0.16, 0.2)
const BEVEL_AT := 0.865
## The long cracks, by angle from the wound. Between the last and the first the glass is gone:
## a wide slanting wedge, since an upright one read as a doorway.
const CRACKS := [-0.2, 0.32, 0.8, 1.42, 1.95, 2.6, 3.15, 3.8, 4.35, 5.05]
const ROWS := 7
## The fallen wedge, against the gap it left: the rest of it is splinters.
const SHARD := 0.6

var works: RefCounted
var face: Basis
var lens_r: float
var lens_h: float
var dice := RandomNumberGenerator.new()
var glass: SurfaceTool
## One path of points for each long crack, from the wound to the bevel, on the disc.
var paths: Array[PackedVector2Array] = []


func _init(landmarks: RefCounted) -> void:
	works = landmarks
	lens_r = works.get("LENS_R")
	lens_h = works.get("LENS_H")
	face = Basis(Vector3.UP, PI * 0.25)


# --- what carries it ----------------------------------------------------------


## It faces the court, tipped back to the sky, on worn steps between two piers.
func stand() -> void:
	var st: SurfaceTool = works.get("st")
	var rng: RandomNumberGenerator = works.get("rng")
	var o := Transform3D(face, Vector3.ZERO)
	_steps(st, o, rng)
	_pier(st, o, rng, -1.0)
	_pier(st, o, rng, 1.0)
	_ring(st)
	_gear(st, o)
	_chains(st, o, rng)
	# Star-glass has come up through the steps and split the pier on that side.
	var g: SurfaceTool = works.call("_glass")
	for k in range(26):
		var a := rng.randf_range(-0.45, 0.95)
		var r := rng.randf_range(3.7, 5.5)
		var l := rng.randf_range(0.7, 3.0) * (1.0 - (r - 3.7) * 0.25)
		if k % 3 == 0:
			l *= 0.5
		var out := o.basis * Vector3(cos(a), 0, sin(a))
		var dir := out * rng.randf_range(0.15, 0.75) + Vector3.UP
		KIT.crystal(g, out * r + Vector3(0, 0.1, 0), dir, l, l * 0.15, PARTS.SPARK, a * 5.0)
	for k in range(4):
		var at := o * Vector3(5.2 + 0.1 * k, 2.6 + k * 0.45, 0.72 - k * 0.1)
		var dir := o.basis * Vector3(0.35 - k * 0.2, 1.0, 0.5)
		KIT.crystal(g, at, dir, 1.2, 0.2, PARTS.SPARK, k * 1.7)


func _steps(st: SurfaceTool, o: Transform3D, rng: RandomNumberGenerator) -> void:
	# [radius, foot, height, depth, length of a stone]
	var courses := [
		[5.4, -0.3, 0.62, 0.95, 1.25],
		[4.7, 0.32, 0.32, 0.95, 1.05],
		[4.0, 0.64, 0.32, 0.9, 1.15],
		[3.1, 0.62, 0.3, 0.95, 0.9],
		[2.15, 0.62, 0.29, 1.0, 0.9],
	]
	for c: Array in courses:
		var r: float = c[0]
		KIT.prism(
			st,
			o,
			Vector3(0, c[1], 0),
			r - 0.2,
			r - 0.2,
			float(c[2]) - 0.1,
			20,
			PARTS.JOINT,
			PARTS.JOINT
		)
		var ring := {"r": r, "y": c[1], "tall": c[2], "deep": c[3], "length": c[4]}
		# Through the gap in the glass the floor behind it shows.
		var half := 2.15 if r > 3.5 else PI
		ring.merge({"from": -half, "to": half, "gone": 0.04, "heave": [0.75, 1.9, 0.14]})
		PARTS.worn_course(st, o, rng, ring, PARTS.DRESSED)


## A pier of laid blocks, drawn in toward its head. The camera looks straight at its front.
func _pier(st: SurfaceTool, o: Transform3D, rng: RandomNumberGenerator, side: float) -> void:
	var x := side * 5.45
	var split := side > 0.0
	var y := 0.0
	var row := 0
	KIT.box(st, o, Vector3(x, 2.2, -0.35), Vector3(1.5, 4.6, 1.5), PARTS.JOINT)
	while y < 4.25:
		var f := 1.0 - y * 0.05
		var tall := minf(rng.randf_range(0.52, 0.7), 4.55 - y)
		var wide := (2.2 if row == 0 else 1.95) * f
		var front := (1.2 if row == 0 else 1.05) * f
		var joint := (0.0 if split else (0.2 if row % 2 else -0.22)) * wide
		for s: Array in [[-wide * 0.5, joint], [joint, wide * 0.5]]:
			var mid := Vector3(x + (s[0] + s[1]) * 0.5, y + tall * 0.5, front - 0.5)
			var turn := Transform3D()
			if split and y > 1.2:
				# Its halves lean apart, wider toward the head.
				var open := (y - 1.2) * 0.075 * (-1.0 if s[0] < joint - 0.01 else 1.0)
				turn = Transform3D(Basis(Vector3.BACK, -open * 0.55), Vector3(open, 0, 0))
				turn.origin += mid - turn.basis * mid
			mid.z += rng.randf_range(-0.04, 0.05)
			var size := Vector3(float(s[1]) - float(s[0]) - 0.03, tall - 0.03, 1.0)
			PARTS.stone(st, o * turn, mid, size, rng)
		y += tall
		row += 1
	# The head stone, and the bronze bearing strapped down on it.
	var tip := Transform3D(Basis(Vector3.BACK, -0.07 if split else 0.0), Vector3(x, 4.6, 0.05))
	S.block(
		st,
		o * tip,
		Vector3(2.05, 0.36, 1.95),
		0.1,
		PARTS.DRESSED * Color(0.9, 0.9, 0.9, 1),
		PARTS.DRESSED
	)
	var lie := Transform3D(face * Basis(Vector3.BACK, PI * 0.5), o * Vector3(x + 0.55, lens_h, 0))
	var drum := PackedVector2Array()
	for p: Array in [
		[0, 0], [0.5, 0], [0.5, 0.22], [0.42, 0.26], [0.42, 0.84], [0.5, 0.88], [0.5, 1.1]
	]:
		drum.append(Vector2(p[0], p[1]))
	drum.append(Vector2(0.3, 1.14))
	drum.append(Vector2(0.3, 1.7))
	if side < 0.0:
		lie = Transform3D(face * Basis(Vector3.BACK, -PI * 0.5), o * Vector3(x - 0.55, lens_h, 0))
	var tones := [PARTS.CAST, PARTS.RUBBED, PARTS.CAST_DARK, PARTS.CAST, PARTS.CAST, PARTS.RUBBED]
	S.lathe(st, lie, drum, 16, PackedColorArray(tones), 0.5)
	KIT.box(st, o, Vector3(x, 4.84, 0.0), Vector3(1.3, 0.2, 1.35), PARTS.CAST_DARK)


func _tilted(angle: float) -> Transform3D:
	return Transform3D(face * Basis(Vector3.RIGHT, angle), Vector3(0, lens_h, 0))


## The cast ring: deep enough to throw a shadow on the glass, a scale of degrees round it,
## clamps with bolts over the edge of the glass, two of them sprung.
func _ring(st: SurfaceTool) -> void:
	var tilt := _tilted(-0.42)
	var r0 := lens_r - 0.06
	PARTS.band(
		st, tilt, Vector4(r0, r0 + 0.62, -0.4, 0.3), Vector3(0, TAU, 64), PARTS.CAST, PARTS.RUBBED
	)
	PARTS.band(
		st,
		tilt,
		Vector4(r0 - 0.02, r0 + 0.15, 0.1, 0.44),
		Vector3(0, TAU, 64),
		PARTS.CAST,
		PARTS.RUBBED
	)
	for k in range(120):
		if k % 5 or k in [30, 70, 75]:
			continue  # the gilt has gone from these
		var tone: Color = PARTS.WORN_GILT * (0.62 + 0.3 * sin(k * 1.3) * sin(k * 0.37))
		var at := Vector3(r0 + 0.28, r0 + 0.53, 0.306)
		PARTS.mark(st, tilt, TAU * k / 120.0, at, 0.09, tone)
	for k in range(10):
		var a := TAU * k / 10.0 + 0.2
		var turn := Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, PI * 0.5)
		var at := Vector3(cos(a), sin(a), 0) * (r0 + 0.2) + Vector3(0, 0, 0.42)
		if k in [3, 7]:
			turn = turn * Basis(Vector3.UP, 0.45)
			at += Vector3(cos(a), sin(a), 0.5) * 0.16
		var clamp := tilt * Transform3D(turn, at)
		S.block(st, clamp, Vector3(0.86, 0.3, 0.44), 0.07, PARTS.CAST, PARTS.CAST)
		for x: float in [-0.24, 0.24]:
			KIT.prism(st, clamp, Vector3(x, 0.13, 0), 0.1, 0.07, 0.1, 6, PARTS.CAST, PARTS.RUBBED)
	# The gimbal yoke under it, its horns socketed in the piers.
	PARTS.band(
		st,
		_tilted(-0.5),
		Vector4(4.66, 5.0, -0.3, 0.3),
		Vector3(PI + 0.1, TAU - 0.1, 36),
		PARTS.CAST_DARK,
		PARTS.RUBBED
	)


## A toothed arc on the ring and the worm that tipped it, on the pier that still stands whole.
func _gear(st: SurfaceTool, o: Transform3D) -> void:
	var tilt := _tilted(-0.42)
	for k in range(13):
		var a := PI + 0.22 + k * 0.062
		var turn := Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, PI * 0.5)
		var at := Vector3(cos(a), sin(a), 0) * (lens_r + 0.62) + Vector3(0, 0, 0.1)
		S.block(
			st,
			tilt * Transform3D(turn, at),
			Vector3(0.3, 0.42, 0.15),
			0.04,
			PARTS.CAST,
			PARTS.RUBBED
		)
	var thread := PackedVector2Array([Vector2(0.14, -0.5), Vector2(0.14, 0.0)])
	for k in range(6):
		thread.append(Vector2(0.34, 0.1 + k * 0.22))
		thread.append(Vector2(0.2, 0.21 + k * 0.22))
	thread.append(Vector2(0.14, 1.7))
	var foot := Transform3D(o.basis * Basis(Vector3.BACK, -0.12), o * Vector3(-5.0, 2.35, 1.35))
	S.lathe(st, foot, thread, 10, PackedColorArray([PARTS.CAST, PARTS.CAST, PARTS.RUBBED]), 0.4)
	for y: float in [-0.22, 1.42]:
		KIT.box(st, foot, Vector3(0, y, -0.2), Vector3(0.62, 0.24, 0.85), PARTS.CAST_DARK)
	var crank := PackedVector3Array(
		[
			foot * Vector3(0, -0.5, 0),
			foot * Vector3(0.1, -0.62, 0.05),
			foot * Vector3(-0.62, -0.7, 0.2),
			foot * Vector3(-0.66, -1.1, 0.25)
		]
	)
	S.tube(st, crank, PackedFloat32Array([0.09]), 6, PARTS.RUBBED)


func _chains(st: SurfaceTool, o: Transform3D, rng: RandomNumberGenerator) -> void:
	# One hauling chain still hangs; the other ran out and lies across the steps.
	var hung := PackedVector3Array([Vector3(5.75, 4.9, 1.0), Vector3(5.8, 1.1, 1.3)])
	var run := PackedVector3Array(
		[
			Vector3(-5.8, 4.9, 1.05),
			Vector3(-5.85, 2.6, 1.3),
			Vector3(-5.75, 0.55, 1.4),
			Vector3(-4.75, 0.42, 2.0),
			Vector3(-4.3, 0.42, 2.7),
			Vector3(-3.3, 0.74, 2.95),
			Vector3(-2.3, 0.42, 4.3),
		]
	)
	for path: PackedVector3Array in [hung, run]:
		var flat := false
		for i in range(path.size() - 1):
			var n := maxi(1, int(path[i].distance_to(path[i + 1]) / 0.25))
			for k in range(n):
				var p := o * path[i].lerp(path[i + 1], (k + 0.5) / n)
				var fwd := (o.basis * (path[i + 1] - path[i])).normalized()
				var side := fwd.cross(o.basis.z if absf(fwd.y) > 0.5 else Vector3.UP).normalized()
				var turn := Basis(side, fwd, side.cross(fwd))
				var link := Vector3(0.2, 0.3, 0.07) if flat else Vector3(0.08, 0.3, 0.18)
				KIT.box(
					st, Transform3D(turn, p), Vector3.ZERO, link, IRON * rng.randf_range(1.8, 2.9)
				)
				flat = not flat


# --- the glass ----------------------------------------------------------------


## The lens has its own shader, so it is a mesh of its own under the landmark.
func add_glass(props: Node, id: String) -> void:
	var b: Object = works.get("b")
	# The cracks are drawn by hand, as it were: this seed was chosen for how they run.
	dice.seed = 1181
	glass = SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lay_cracks()
	for k in range(CRACKS.size() - 1):
		_piece(k)
	_broken_wall(0, -1.0)
	_broken_wall(CRACKS.size() - 1, 1.0)
	for k in range(1, CRACKS.size() - 1):
		_crack(k)
	_blow()
	_fallen()
	_splinters()
	glass.index()
	var mesh := glass.commit()
	var m := ShaderMaterial.new()
	m.shader = LENS_SHADER
	m.set_shader_parameter("wound", WOUND)
	mesh.surface_set_material(0, b.call("save_res", m, "binding_lens"))
	b.call("save_res", mesh, "mesh_binding_lens")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = _tilted(-0.42)
	b.call("add", props.get_node("LM_" + id), mi, "BindingLens")


## How far the edge at radius `r` is from the wound along `a`.
func _reach(a: float, r: float) -> float:
	var dir := Vector2.from_angle(a)
	var along := WOUND.dot(dir)
	return -along + sqrt(along * along - WOUND.length_squared() + r * r)


func _lay_cracks() -> void:
	for a: float in CRACKS:
		var path := PackedVector2Array()
		var long := _reach(a, BEVEL_AT)
		var side := Vector2.from_angle(a + PI * 0.5)
		var swing := 1.0 if dice.randf() < 0.5 else -1.0
		for t in range(ROWS + 1):
			var p := WOUND + Vector2.from_angle(a) * long * t / ROWS
			if t > 0:
				# Glass breaks in long straight runs that kink, first one way, then the other.
				p += side * swing * dice.randf_range(0.01, 0.055) * minf(1.0, t / 3.0)
				if dice.randf() < 0.65:
					swing = -swing
			if t == ROWS:
				p = p.normalized() * BEVEL_AT
			path.append(p)
		paths.append(path)


## Height of the glass over its own middle plane: domed, then ground away to the edge.
func _rise(p: Vector2) -> float:
	var r := p.length()
	if r <= BEVEL_AT:
		return 0.2 + 0.36 * (1.0 - r * r / (BEVEL_AT * BEVEL_AT))
	return lerpf(0.2, -0.16, (r - BEVEL_AT) / (1.0 - BEVEL_AT))


func _put(p: Vector2, z: float, n: Vector3, c: Color) -> void:
	glass.set_normal(n.normalized())
	glass.set_color(c)
	glass.set_uv(p)
	glass.add_vertex(Vector3(p.x * lens_r, p.y * lens_r, z))


## Corners [point on the disc, height, normal, colour] in order round a face seen from +Z.
func _quad(q: Array) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector2 = q[t[0]][0]
		var turned := ((q[t[1]][0] as Vector2) - a).cross((q[t[2]][0] as Vector2) - a) > 0.0
		for i: int in [t[0], t[2], t[1]] if turned else t:
			_put(q[i][0], q[i][1], q[i][2], q[i][3])


## The glass between crack k and the next: a little out of true with its neighbours, so
## each piece takes the light its own way.
func _piece(k: int) -> void:
	var tone := dice.randf()
	var lean := Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(0.03, 0.09)
	var mid := (paths[k][ROWS - 2] + paths[k + 1][ROWS - 2]) * 0.5
	# Across the piece; the light of a crack dies away from it.
	var cols := [[0.0, 1.0], [0.13, 0.3], [0.5, 0.0], [0.87, 0.3], [1.0, 1.0]]
	var grid := []
	for t in range(ROWS + 2):
		var row := []
		for s: Array in cols:
			var p: Vector2
			var kind := BEVEL if t > ROWS else FRONT
			if t > ROWS:
				p = (grid[ROWS][row.size()][0] as Vector2).normalized()
			else:
				var a := lerpf(CRACKS[k], CRACKS[k + 1], s[0])
				p = WOUND + Vector2.from_angle(a) * _reach(a, BEVEL_AT) * t / ROWS
				p += (_bend(k, t)).lerp(_bend(k + 1, t), s[0])
				if t == ROWS:
					p = p.normalized() * BEVEL_AT
			var n := Vector3(p.x * 0.3 - lean.x, p.y * 0.3 - lean.y, 1.0)
			if t > ROWS:
				n = Vector3(p.x, p.y, 1.1)
			var z := _rise(p) + (p - mid).dot(lean) * lens_r * 0.6
			row.append([p, z, n, Color(tone, kind, float(t) / ROWS, s[1])])
		grid.append(row)
	for t in range(ROWS + 1):
		for i in range(cols.size() - 1):
			var q := [grid[t][i], grid[t + 1][i], grid[t + 1][i + 1], grid[t][i + 1]]
			if t == ROWS:
				# The bevel is a face of its own: a hard line parts it from the front.
				q = q.duplicate(true)
				for j: int in [0, 3]:
					q[j][2] = Vector3(q[j][0].x, q[j][0].y, 1.1)
				for j in range(4):
					q[j][3] = Color(tone, BEVEL, 1.0 if j in [1, 2] else 0.0, q[j][3].a)
			_quad(q)


## How far crack k strays at row t from the straight line.
func _bend(k: int, t: int) -> Vector2:
	var a: float = CRACKS[k]
	return paths[k][t] - WOUND - Vector2.from_angle(a) * _reach(a, BEVEL_AT) * t / ROWS


## The thickness of the glass, bared where the wedge fell out: a slope of shelly flakes from
## the front arris back into the gap. `side` is which way the gap lies.
func _broken_wall(k: int, side: float) -> void:
	var path := paths[k].duplicate()
	path.append(path[ROWS].normalized())
	var inner := []
	for t in range(path.size()):
		var along := (path[mini(t + 1, path.size() - 1)] - path[maxi(t - 1, 0)]).normalized()
		var into := Vector2(-along.y, along.x) * side
		var room := path[t].distance_to(WOUND) * 0.26
		inner.append(path[t] + into * minf(dice.randf_range(0.07, 0.2), room))
	for t in range(path.size() - 1):
		var tone := dice.randf()
		var cut := dice.randf_range(0.3, 0.6)
		var front := [path[t], path[t + 1]]
		var back := [inner[t], inner[t + 1]]
		var out: Vector2 = (back[0] - front[0] + back[1] - front[1]).normalized()
		for s: Array in [[0.0, cut, 0.35], [cut, 1.0, 0.95]]:
			var n := Vector3(out.x * s[2], out.y * s[2], 0.7)
			var q := []
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var d: float = s[c[1]]
				var p: Vector2 = front[c[0]].lerp(back[c[0]], d)
				var z := lerpf(_rise(front[c[0]]) + 0.02, -0.32, d)
				q.append([p, z, n, Color(tone, BROKEN, d, 0.0)])
			_quad(q)


## A ribbon of light along `pts`, `w` wide at each point, a little proud of the glass.
func _ribbon(pts: Array, w: Array) -> void:
	# Seen again, dim, on the far side of the thick glass.
	var far := []
	for p: Vector2 in pts:
		far.append(p + Vector2(0.018, -0.042))
	_strip(far, w, 0.11, 0.2)
	_strip(pts, w, 0.15, 1.0)


func _strip(pts: Array, w: Array, lift: float, bright: float) -> void:
	for i in range(pts.size() - 1):
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var side := (q - p).orthogonal().normalized() * 0.5
		var c := Color(1, LIGHT, bright, 1)
		var zp := _rise(p) + lift
		var zq := _rise(q) + lift
		var n := Vector3.BACK
		_quad(
			[
				[p - side * w[i], zp, n, c],
				[q - side * w[i + 1], zq, n, c],
				[q + side * w[i + 1], zq, n, c],
				[p + side * w[i], zp, n, c],
			]
		)


func _crack(k: int) -> void:
	var path := paths[k]
	var w := []
	for t in range(ROWS + 1):
		w.append(lerpf(0.027, 0.008, float(t) / ROWS) * dice.randf_range(0.65, 1.35))
	var pts := Array(path)
	# Bent by the bevel, the crack steps aside as it crosses it.
	_ribbon(pts, w)
	var turned := (path[ROWS] as Vector2).rotated(0.02)
	_ribbon([turned, turned.normalized() * 0.985], [0.014, 0.008])
	# Forks leave it on both sides, always outwards.
	for t: int in [2, 3, 5]:
		if dice.randf() < 0.3:
			continue
		var side := 1.0 if (t + k) % 2 else -1.0
		_fork(
			path[t],
			CRACKS[k] + side * dice.randf_range(0.45, 0.85),
			dice.randf_range(0.14, 0.34),
			1
		)


func _fork(from: Vector2, a: float, long: float, again: int) -> void:
	var pts := [from]
	var w := [0.012]
	for i in range(3):
		var p: Vector2 = pts[i] + Vector2.from_angle(a + dice.randf_range(-0.2, 0.2)) * long / 3.0
		if p.length() > BEVEL_AT:
			break
		pts.append(p)
		w.append(0.012 * (1.0 - (i + 1) / 3.0))
		if again and i == 0:
			_fork(p, a + (0.7 if dice.randf() < 0.5 else -0.7), long * 0.55, 0)
	_ribbon(pts, w)


## Where the star's light struck: crushed white glass, and broken rings round it.
func _blow() -> void:
	var c := Color(1, LIGHT, 1, 1)
	var rim := []
	for k in range(11):
		rim.append(WOUND + Vector2.from_angle(TAU * k / 11.0) * dice.randf_range(0.035, 0.085))
	for k in range(11):
		var z := _rise(WOUND) + 0.17
		var n := Vector3.BACK
		_quad([[WOUND, z, n, c], [rim[k], z, n, c], [rim[(k + 1) % 11], z, n, c], [WOUND, z, n, c]])
	for s: Array in [
		[0, 2], [1, 3], [2, 2], [3, 3], [4, 2], [5, 3], [6, 2], [7, 3], [8, 2], [5, 1]
	]:
		var k: int = s[0]
		var t: int = s[1]
		var p := paths[k][t]
		var q := paths[k + 1][t]
		var mid := (p + q) * 0.5 + ((p + q) * 0.5 - WOUND) * dice.randf_range(0.0, 0.14)
		_ribbon([p, mid, q], [0.012, 0.007, 0.011])


## The wedge that fell, in one great piece and a litter of small ones, on the steps.
func _fallen() -> void:
	var back := _tilted(-0.42).affine_inverse()
	# Cut to the very edges it broke from, though its corners did not survive the fall.
	var scaled := lens_r * SHARD
	var wedge := []
	for t: int in [0, 2, 4, 6, 7]:
		wedge.append(paths[CRACKS.size() - 1][t] * scaled)
	var a0 := paths[CRACKS.size() - 1][ROWS].angle()
	var a1 := paths[0][ROWS].angle()
	for k in range(5):
		wedge.append(Vector2.from_angle(lerpf(a0, a1, (k + 0.5) / 5.0)) * scaled)
	for t: int in [7, 6, 4, 2]:
		wedge.append(paths[0][t] * scaled)
	var mid := Vector2.ZERO
	for p: Vector2 in wedge:
		mid += p / wedge.size()
	var lie := face * Basis(Vector3.RIGHT, -0.95) * Basis(Vector3.BACK, 0.12)
	lie = lie * Basis(Vector3.UP, 0.08)
	var at := Transform3D(lie, face * Vector3(0.95, 1.12, 4.2))
	_slab(back * at.translated_local(Vector3(-mid.x, -mid.y, 0)), wedge, 0.5, 0.26)
	for k in range(13):
		var a := dice.randf_range(-0.5, 1.0)
		var r := dice.randf_range(3.3, 5.1)
		var y := 1.02 if r < 3.9 else (0.7 if r < 4.6 else 0.38)
		var size := dice.randf_range(0.14, 0.36)
		var bits := []
		for i in range(5):
			bits.append(Vector2.from_angle(TAU * i / 5.0) * size * dice.randf_range(0.55, 1.2))
		var turn := face * Basis(Vector3.UP, dice.randf() * TAU)
		turn = turn * Basis(Vector3.RIGHT, dice.randf_range(-1.4, -0.9))
		_slab(back * Transform3D(turn, face * Vector3(sin(a) * r, y, cos(a) * r)), bits, 0.16, 0.05)


## Young star-glass among the dark, still lit from its root by what came up with it.
func _splinters() -> void:
	var back := _tilted(-0.42).affine_inverse()
	for s: Array in [
		[2.9, 3.0, 1.7, 0.3, 0.5],
		[3.5, 2.6, 2.5, 0.36, 0.25],
		[4.1, 2.2, 1.9, 0.3, 0.6],
		[4.5, 1.5, 2.9, 0.38, 0.3],
		[3.9, 3.3, 1.1, 0.24, 0.9],
		[5.0, 2.1, 1.2, 0.25, 0.8],
		[5.35, 0.75, 2.1, 0.26, 0.2],
	]:
		var out := Vector3(s[0], 0, s[1]).normalized()
		var dir := (out * float(s[4]) + Vector3.UP).normalized()
		var side := dir.cross(Vector3.BACK).normalized()
		var turn := face * Basis(side, side.cross(-dir), dir)
		var y := 0.2 if Vector2(s[0], s[1]).length() > 4.6 else 0.5
		if float(s[0]) > 5.2:
			y = 2.5  # out of the split in the pier
		_splinter(back * Transform3D(turn, face * Vector3(s[0], y, s[1])), s[2], s[3])


func _splinter(xf: Transform3D, long: float, wide: float) -> void:
	var foot := []
	var neck := []
	for k in range(5):
		var at := Vector2.from_angle(TAU * k / 5.0 + 0.3) * wide * dice.randf_range(0.75, 1.15)
		foot.append([at, 0.0])
		neck.append([at * 0.85, long * dice.randf_range(0.62, 0.84)])
	for k in range(5):
		var m := (k + 1) % 5
		var tone := dice.randf()
		var out := ((foot[k][0] + foot[m][0]) as Vector2).normalized()
		var root := Color(tone, BROKEN, 0.16, 0)
		var high := Color(tone, BROKEN, 0.75, 0)
		var tip := Color(tone, BROKEN, 0.3, 0)
		var n := Vector3(out.x, out.y, 0.0)
		_loose(xf, [foot[k], foot[m], neck[m], neck[k]], n, [root, root, high, high])
		n.z = 0.5
		_loose(xf, [neck[k], neck[m], [Vector2.ZERO, long]], n, [high, high, tip])


## A thick piece of the glass lying loose: its front, the chipped slope round it, its sides.
func _slab(xf: Transform3D, outline: Array, thick: float, chip: float) -> void:
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	var top := []
	for p: Vector2 in outline:
		top.append(p + (mid - p).normalized() * chip * dice.randf_range(0.6, 1.4))
	var n := outline.size()
	var bright := thick > 0.3
	for k in range(n):
		var m := (k + 1) % n
		var tone := dice.randf()
		var out := ((outline[k] + outline[m]) * 0.5 - mid).normalized() as Vector2
		var front := Color(0.55 if bright else tone, FRONT, 0.4, 0.0)
		var flat := [[mid, 0.0], [top[k], 0.0], [top[m], 0.0]]
		_loose(xf, flat, Vector3.BACK, [front, front, front])
		var lit := Color(tone, BROKEN, 0.0, 0)
		var half := Color(tone, BROKEN, 0.45, 0)
		var deep := Color(tone, BROKEN, 1.0, 0)
		var slope := [[top[k], 0.0], [top[m], 0.0], [outline[m], -chip], [outline[k], -chip]]
		_loose(xf, slope, Vector3(out.x, out.y, 1.0), [lit, lit, half, half])
		var wall := [
			[outline[k], -chip], [outline[m], -chip], [outline[m], -thick], [outline[k], -thick]
		]
		_loose(xf, wall, Vector3(out.x, out.y, 0.1), [half, half, deep, deep])


func _loose(xf: Transform3D, pts: Array, n: Vector3, cols: Array) -> void:
	for i in range(1, pts.size() - 1):
		var p := []
		for j: int in [0, i, i + 1]:
			p.append(Vector3(pts[j][0].x, pts[j][0].y, pts[j][1]))
		var turned := ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(n) > 0.0
		for j: int in [0, 2, 1] if turned else [0, 1, 2]:
			var k: int = [0, i, i + 1][j]
			glass.set_normal((xf.basis * n).normalized())
			glass.set_color(cols[k])
			# The great piece keeps its old place in the light: brightest where the wound was.
			glass.set_uv(Vector2(p[j].x, p[j].y) / (lens_r * SHARD))
			glass.add_vertex(xf * (p[j] as Vector3))
