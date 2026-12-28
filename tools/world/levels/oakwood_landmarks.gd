extends RefCounted
## Doirewood's landmarks (World & Levels tool, not shipped), built from wood_kit
## pieces: the cave, cairn, ogham stone, dead pilgrim, Kern plashing, holy well,
## rag tree, the Abbess's thorn, charcoal clamp, cross slab, drowned deer, Kern
## cache, windthrown oaks and the far Kern fire.
##
## References: concept pack 2026-12-20-act3-doirewood-arrival (views 01 to 03);
## docs/art/inspiration/reference/act3-doirewood.md. Original work.

const WOAD := Color(0.045, 0.054, 0.074)
const WOOL := Color(0.34, 0.3, 0.25)
const MADDER := Color(0.33, 0.11, 0.09)
const WELD := Color(0.5, 0.42, 0.2)
const WORKS := preload("res://tools/world/levels/oakwood_works.gd")
## Where the well-house stands from the middle of the holy well.
const WELL_HOUSE := Vector3(1.7, 0.0, -2.3)
## The hole in the waypoint pillar: its middle above the ground, where the ember
## burns, its radius, and half the pillar's thickness.
const HOLE_AT := Vector3(0.0, 1.72, 0.0)
const HOLE_R := 0.2
const PILLAR_DEEP := 0.16

var b: Object
var kit: RefCounted
var works: RefCounted
var rng := RandomNumberGenerator.new()
## Where the landmark being built stands.
var place := Transform3D()


func _init(builder: Object, wood_kit: RefCounted) -> void:
	b = builder
	kit = wood_kit
	works = WORKS.new(builder, wood_kit)


func build(holder: Node, lm: Dictionary) -> bool:
	## Builds one landmark; false hands it back to build_zone.gd.
	var kind: String = lm["kind"]
	var maker := Callable(self, "_" + kind)
	if not has_method("_" + kind):
		return false
	rng.seed = hash(String(lm["id"]))
	kit.rng.seed = rng.seed
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	var yaw: float = b._path_yaw("plashing_gap") if kind == "plashing" else 0.0
	# The well stands round its own pool, so it takes the floor's height, not the
	# sunk bed's.
	var ground: float = b.h_at(x, y)
	if kind == "holy_well":
		ground = b.field_at(b.floor_h, x, y)
	var xf := Transform3D(Basis(Vector3.UP, yaw), b.w3(x, y, ground))
	place = xf
	# [parts, shape, where, further [shape, where]s], "where" an offset or a transform.
	var made: Array = maker.call()
	var mesh: Mesh = kit.save(made[0], "lm_%s" % lm["id"])
	var shape_xf := _where(made[2]) if made.size() > 2 else Transform3D()
	var shape: Shape3D = made[1] if made.size() > 1 else null
	var node: Node3D = b._prop_body(holder, "LM_%s" % lm["id"], mesh, xf, shape, shape_xf)
	node.set_meta("landmark", lm["id"])
	for more: Array in made[3] if made.size() > 3 else []:  # further colliders
		var cs := CollisionShape3D.new()
		cs.shape = more[0]
		cs.transform = _where(more[1])
		b.add(node, cs, "Shape%d" % node.get_child_count())
	if kind == "plashing":
		b._plashing_walls(node, shape_xf)
	return true


func _where(at: Variant) -> Transform3D:
	return at if at is Transform3D else Transform3D(Basis(), at)


func _on_ground(p: Vector3) -> Vector3:
	## Lifts a local point by the ground under it, for things built up a bank.
	var at := place * Vector3(p.x, 0, p.z)
	return p + Vector3.UP * (b.h_at(at.x, -at.z) - place.origin.y)


func _any(up := 0.0) -> Vector3:
	return (
		Vector3(rng.randf_range(-1, 1), rng.randf_range(up, 1), rng.randf_range(-1, 1)).normalized()
	)


func _stack(st: SurfaceTool, at: Vector3, r: Vector3, moss: float, shade := 1.0) -> void:
	kit.rock(st, at, r, moss, rng.randi(), shade)


func _slab(st: SurfaceTool, xf: Transform3D, size: Vector3, moss: float, worn := 0.12) -> void:
	## A dressed stone standing on its foot: a box of 5 x 9 cells, rounded at the
	## head and nibbled along its edges.
	var nx := 5
	var ny := 9
	for face in range(4):
		var turn := Basis(Vector3.UP, face * PI * 0.5)
		var w := size.x if face % 2 == 0 else size.z
		var dp := size.z if face % 2 == 0 else size.x
		for j in range(ny):
			for i in range(nx):
				var q := []
				for c in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					var u := float(c[0]) / nx * 2.0 - 1.0
					var v := float(c[1]) / ny
					var head := 1.0 - 0.45 * pow(maxf(v - 0.8, 0.0) / 0.2, 2.0)
					var p := turn * Vector3(u * w * 0.5 * head, v * size.y, dp * 0.5 * head)
					var nib: float = b.noise2.get_noise_3d(p.x * 9.0, p.y * 7.0, p.z * 9.0)
					p += Vector3(p.x, 0, p.z).normalized() * nib * worn * maxf(size.x, size.z)
					q.append(p)
				var n: Vector3 = (q[3] - q[0]).cross(q[1] - q[0]).normalized() * -1.0
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_color(Color(moss, 1.0, 0.0, 0.5))
					st.set_uv(Vector2(q[k].x + q[k].z, q[k].y))
					st.set_uv2(Vector2.ZERO)
					st.set_normal(xf.basis * -n)
					st.add_vertex(xf * (q[k] as Vector3))
	_stack(st, xf * Vector3(0, size.y * 0.97, 0), Vector3(size.x * 0.33, 0.06, size.z * 0.34), moss)


func _pole(st: SurfaceTool, a: Vector3, c: Vector3, r0: float, r1: float, moss := 0.0) -> void:
	var mid := a.lerp(c, 0.5) + _any(-1.0) * a.distance_to(c) * 0.03
	kit.tube(st, [a, mid, c], [r0, (r0 + r1) * 0.5, r1], {"moss": moss, "sides": 6, "cap": true})


func waypoint() -> Mesh:
	## Act 3's waypoint: a holed ogham pillar, the ember burning in the hole, in a kerb
	## of split flags trodden into the ground. It faces the fixed camera. PLACEHOLDER
	## (issue #125) until World & Levels has a shared waypoint scene.
	rng.seed = 77
	var st: SurfaceTool = kit.begin()
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.25 + 0.12), Vector3.ZERO)
	_holed_pillar(st, xf)
	_ogham(st, xf)
	var flags := 11
	for k in range(flags):
		if k == 4:  # one is long gone
			continue
		var a0 := TAU * (k + rng.randf_range(0.03, 0.1)) / flags
		var a1 := TAU * (k + rng.randf_range(0.9, 0.97)) / flags
		var near := rng.randf_range(0.95, 1.08)
		var far := rng.randf_range(1.5, 1.72)
		var top := rng.randf_range(0.07, 0.13)
		var ring := []
		for q in [[a0, near], [a0, far], [(a0 + a1) * 0.5, far + 0.09], [a1, far], [a1, near]]:
			ring.append(
				Vector3(cos(q[0]) * q[1], top + rng.randf_range(-0.02, 0.02), sin(q[0]) * q[1])
			)
		_flag(st, ring, rng.randf_range(0.7, 0.95))
	return kit.save([[st, kit.pale_stone_mat()]], "waypoint_stone")


## One triangle of stone, wound to be seen from the side `out` points to.
func _stone_tri(st: SurfaceTool, p: Array, uv: Array, out: Vector3, tone: Color) -> void:
	var order := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) > 0.0:
		order = [0, 2, 1]
	for i: int in order:
		st.set_color(tone)
		st.set_uv(uv[i])
		st.set_uv2(Vector2.ZERO)
		st.set_normal(out)
		st.add_vertex(p[i])


func _stone_quad(st: SurfaceTool, p: Array, out: Vector3, tone: Color) -> void:
	# Laid on the stone's own face, so the grain runs on from one piece to the next.
	var along := Vector3.UP.cross(out).normalized()
	var up := out.cross(along)
	var uv := []
	for q: Vector3 in p:
		uv.append(Vector2(q.dot(along), q.dot(up)))
	_stone_tri(st, [p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], out, tone)
	_stone_tri(st, [p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], out, tone)


## A flagstone lying in the ground: its top, and the edges that stand proud.
func _flag(st: SurfaceTool, ring: Array, shade: float) -> void:
	var tone := Color(0.16, shade, 0.0, 0.5)
	var middle := Vector3.ZERO
	for p: Vector3 in ring:
		middle += p / ring.size()
	for i in range(ring.size()):
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % ring.size()]
		var uv := [Vector2(p.x, p.z), Vector2(q.x, q.z), Vector2(middle.x, middle.z)]
		_stone_tri(st, [p, q, middle], uv, Vector3.UP, tone)
		var out := (p + q) * 0.5 - middle
		out = Vector3(out.x, 0.0, out.z).normalized()
		_stone_quad(
			st,
			[p, q, q + Vector3.DOWN * 0.4, p + Vector3.DOWN * 0.4],
			out,
			tone * Color(1, 0.7, 1, 1)
		)


## How far the pillar's outline lies from the middle of its hole, toward angle `a`.
func _pillar_edge(a: float) -> float:
	var dir := Vector2(cos(a), sin(a))
	var reach := 9.0
	for side in [
		[1.0, 0.0, 0.4], [-1.0, 0.0, 0.38], [0.0, -1.0, HOLE_AT.y + 0.5], [0.0, 1.0, 0.86]
	]:
		var toward := dir.dot(Vector2(side[0], side[1]))
		if toward > 0.01:
			reach = minf(reach, side[2] / toward)
	# Weathered shoulders, one more than the other.
	for side in [[0.5, 0.87, 0.88], [-0.64, 0.77, 0.8]]:
		var toward := dir.dot(Vector2(side[0], side[1]))
		if toward > 0.01:
			reach = minf(reach, side[2] / toward)
	return reach * (1.0 + 0.05 * float(b.noise2.get_noise_2d(dir.x * 40.0, dir.y * 40.0)))


func _holed_pillar(st: SurfaceTool, xf: Transform3D) -> void:
	const SIDES := 48
	const RINGS := 4
	var tone := Color(0.2, 1.0, 0.0, 0.5)
	for k in range(SIDES):
		var a0 := TAU * k / SIDES
		var a1 := TAU * (k + 1) / SIDES
		var e0 := _pillar_edge(a0)
		var e1 := _pillar_edge(a1)
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		for face in [1.0, -1.0]:
			for j in range(RINGS):
				var u0 := float(j) / RINGS
				var u1 := float(j + 1) / RINGS
				# The face swells a little and rounds off to its edge.
				var z0: float = face * PILLAR_DEEP * (1.0 - 0.25 * u0 * u0 * u0)
				var z1: float = face * PILLAR_DEEP * (1.0 - 0.25 * u1 * u1 * u1)
				var q := [
					HOLE_AT + d0 * lerpf(HOLE_R, e0, u0) + Vector3(0, 0, z0),
					HOLE_AT + d0 * lerpf(HOLE_R, e0, u1) + Vector3(0, 0, z1),
					HOLE_AT + d1 * lerpf(HOLE_R, e1, u1) + Vector3(0, 0, z1),
					HOLE_AT + d1 * lerpf(HOLE_R, e1, u0) + Vector3(0, 0, z0)
				]
				_stone_quad(
					st, q.map(func(p: Vector3) -> Vector3: return xf * p), xf.basis.z * face, tone
				)
		var out := xf.basis * (d0 + d1).normalized()
		var rim := PILLAR_DEEP * 0.75
		var edge := [
			HOLE_AT + d0 * e0 + Vector3(0, 0, rim),
			HOLE_AT + d1 * e1 + Vector3(0, 0, rim),
			HOLE_AT + d1 * e1 - Vector3(0, 0, rim),
			HOLE_AT + d0 * e0 - Vector3(0, 0, rim)
		]
		_stone_quad(st, edge.map(func(p: Vector3) -> Vector3: return xf * p), out, tone)
		var bore := [
			HOLE_AT + d0 * HOLE_R + Vector3(0, 0, PILLAR_DEEP),
			HOLE_AT + d1 * HOLE_R + Vector3(0, 0, PILLAR_DEEP),
			HOLE_AT + d1 * HOLE_R - Vector3(0, 0, PILLAR_DEEP),
			HOLE_AT + d0 * HOLE_R - Vector3(0, 0, PILLAR_DEEP)
		]
		_stone_quad(
			st,
			bore.map(func(p: Vector3) -> Vector3: return xf * p),
			-out,
			tone * Color(0, 0.8, 1, 1)
		)


## Ogham down the stem line of the pillar's face: a name nobody left alive can read.
func _ogham(st: SurfaceTool, xf: Transform3D) -> void:
	var dark := Color(0.0, 0.2, 0.0, 0.5)
	var front := PILLAR_DEEP + 0.004
	var y := 1.28
	for letter in [[3, 1], [5, -1], [2, 0], [4, 1], [1, 0]]:
		for k in range(letter[0]):
			var from := -0.15 if letter[1] <= 0 else 0.0
			var to := 0.15 if letter[1] >= 0 else 0.0
			var q := [
				Vector3(from, y, front),
				Vector3(to, y + 0.015, front),
				Vector3(to, y - 0.02, front),
				Vector3(from, y - 0.035, front)
			]
			_stone_quad(st, q.map(func(p: Vector3) -> Vector3: return xf * p), xf.basis.z, dark)
			y -= 0.062
		y -= 0.05


func _cave_mouth() -> Array:
	var st: SurfaceTool = kit.begin()
	var dark: SurfaceTool = kit.begin()
	# Two leaning jambs and a lintel of split crag round a black throat.
	for side in [-1.0, 1.0]:
		for k in range(5):
			var y := 0.4 + k * 1.15
			var at := Vector3(
				side * (3.7 + rng.randf_range(-0.3, 0.6) - k * 0.22), y, rng.randf_range(0.1, 1.0)
			)
			_stack(st, at, Vector3(1.7, 1.15, 1.7) * rng.randf_range(0.85, 1.2), 0.42, 0.7)
		for k in range(4):
			var at := Vector3(
				side * (6.0 + k * 1.3), 0.6 + rng.randf() * 1.2, rng.randf_range(-1.6, 0.2)
			)
			_stack(st, at, Vector3(1.5, 1.4, 1.4) * rng.randf_range(0.7, 1.1), 0.5, 0.75)
	for k in range(5):
		_stack(
			st,
			Vector3(-3.2 + k * 1.6, 5.5 + sin(k * 1.4) * 0.35, 0.5),
			Vector3(1.5, 0.95, 1.7),
			0.55,
			0.7
		)
	var dark_mat := b.mat("cave_dark", Color.WHITE, 1.0) as StandardMaterial3D
	dark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var void_col := Color(0.004, 0.004, 0.006)
	kit.lathe(
		dark,
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(1, 1, 1)), Vector3(0, 1.9, 0.25)),
		[[0.0, 0.01, void_col], [0.05, 3.6, void_col], [0.9, 3.9, void_col]],
		{"sides": 14}
	)
	return [[[st, kit.stone_mat()], [dark, dark_mat]]]


func _cairn() -> Array:
	var st: SurfaceTool = kit.begin()
	var wood: SurfaceTool = kit.begin()
	for layer in range(6):
		var n := 11 - layer * 2
		var ring := 0.85 - layer * 0.15
		for k in range(maxi(n, 1)):
			var a := TAU * k / maxi(n, 1) + layer * 0.6
			_stack(
				st,
				Vector3(cos(a) * ring, 0.1 + layer * 0.19, sin(a) * ring),
				Vector3(0.27, 0.13, 0.22) * rng.randf_range(0.8, 1.25),
				0.35
			)
	# Driftwood cross, lashed.
	_pole(wood, Vector3(0, 0.6, 0), Vector3(0.08, 2.35, 0), 0.055, 0.04)
	_pole(wood, Vector3(-0.42, 1.85, 0.03), Vector3(0.5, 1.92, -0.02), 0.045, 0.03)
	return [[[st, kit.stone_mat()], [wood, kit.dead_mat()]], b._cyl(0.8, 1.2), Vector3(0, 0.6, 0)]


func _standing_stone() -> Array:
	var st: SurfaceTool = kit.begin()
	var cuts: SurfaceTool = kit.begin()
	var xf := Transform3D(
		Basis(Vector3(0, 0, 1), 0.08) * Basis(Vector3.UP, 0.5), Vector3(0, -0.4, 0)
	)
	_slab(st, xf, Vector3(0.72, 2.8, 0.42), 0.32)
	# Ogham: short strokes either side of one edge, read upward.
	for k in range(19):
		var y := 0.75 + k * 0.095
		if k % 5 == 4:
			continue
		var side := -1.0 if (k / 5) % 2 else 1.0
		var p := xf * Vector3(0.375, y, 0.215)
		var q := xf * (Vector3(0.24, y, 0.235) if side < 0.0 else Vector3(0.39, y, 0.06))
		kit.tube(cuts, [p, q], [0.014, 0.012], {"moss": -1.0, "sides": 3, "shade": 0.25})
	for k in range(5):
		var a := rng.randf() * TAU
		_stack(st, Vector3(cos(a) * 0.6, 0.02, sin(a) * 0.6), Vector3(0.24, 0.13, 0.2), 0.5)
	return [[[st, kit.stone_mat()], [cuts, kit.stone_mat()]], b._cyl(0.45, 2.0), Vector3(0, 1.0, 0)]


func _cross_slab() -> Array:
	var st: SurfaceTool = kit.begin()
	var xf := Transform3D(
		Basis(Vector3(0, 0, 1), -0.3) * Basis(Vector3.UP, 0.6), Vector3(0, -0.35, 0)
	)
	_slab(st, xf, Vector3(0.82, 1.9, 0.22), 0.4)
	# A ringed cross in low relief on the face toward the togher.
	var hub := Vector3(0, 1.28, 0.125)
	for d in [Vector3(0, 0.42, 0), Vector3(0, -0.8, 0), Vector3(0.32, 0, 0), Vector3(-0.32, 0, 0)]:
		kit.tube(
			st, [xf * hub, xf * (hub + d)], [0.055, 0.075], {"moss": 0.1, "sides": 5, "shade": 1.2}
		)
	var ring := []
	var rr := []
	for k in range(17):
		ring.append(xf * (hub + Vector3(cos(TAU * k / 16.0), sin(TAU * k / 16.0), 0) * 0.23))
		rr.append(0.035)
	kit.tube(st, ring, rr, {"moss": 0.1, "sides": 4, "shade": 1.2})
	return [[[st, kit.stone_mat()]], b._cyl(0.45, 2.0), Vector3(0, 1.0, 0)]


func _dead_pilgrim() -> Array:
	var st: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var wood: SurfaceTool = kit.begin()
	_stack(st, Vector3(0.75, 0.5, -0.1), Vector3(0.95, 0.85, 0.9), 0.6)
	_stack(st, Vector3(1.3, 0.2, 0.75), Vector3(0.5, 0.4, 0.45), 0.6)
	# Slumped against the stone in a hooded woad brat, knees drawn up.
	var lean := Basis(Vector3(0, 0, 1), -0.32)
	var dim := WOAD * 0.55
	kit.lathe(
		cloth,
		Transform3D(lean, Vector3(-0.02, -0.02, 0)),
		[
			[0.0, 0.62, dim],
			[0.18, 0.5, WOAD],
			[0.5, 0.34, WOAD],
			[0.78, 0.27, WOAD],
			[0.9, 0.14, WOAD]
		],
		{"folds": 7, "fold": 0.13, "sides": 24}
	)
	kit.lathe(
		cloth,
		Transform3D(lean * Basis(Vector3(0, 0, 1), 0.75), Vector3(0.2, 0.84, 0)),
		[[0.0, 0.2, WOAD], [0.14, 0.21, WOAD], [0.28, 0.14, WOAD], [0.36, 0.02, WOAD]],
		{"folds": 3, "fold": 0.06, "sides": 14}
	)
	kit.lathe(
		cloth,
		Transform3D(Basis(Vector3(0, 0, 1), 1.15), Vector3(0.12, 0.9, 0)),
		[[0.0, 0.13, Color(0.01, 0.01, 0.012)], [0.1, 0.02, Color(0.01, 0.01, 0.012)]],
		{"sides": 10}
	)
	for z in [-0.17, 0.2]:
		kit.lathe(
			cloth,
			Transform3D(Basis(Vector3(0, 0, 1), 0.5), Vector3(-0.55, 0.02, z)),
			[[0.0, 0.17, dim], [0.3, 0.14, WOAD], [0.42, 0.05, WOAD]],
			{"sides": 10}
		)
	# Staff and an open satchel.
	_pole(wood, Vector3(-0.35, 0.05, 0.75), Vector3(-1.75, 0.09, 1.1), 0.03, 0.025)
	kit.lathe(
		cloth,
		Transform3D(Basis(), Vector3(-0.7, 0, -0.65)),
		[[0.0, 0.24, WOOL * 0.6], [0.16, 0.22, WOOL * 0.75], [0.22, 0.05, WOOL * 0.5]],
		{"sides": 10}
	)
	return [
		[[st, kit.stone_mat()], [cloth, kit.cloth_mat()], [wood, kit.dead_mat()]],
		b._cyl(1.0, 1.4),
		Vector3(0.4, 0.7, 0)
	]


func _plashing() -> Array:
	## Young oaks half cut and laid from both banks, woven through stakes, with
	## sharpened poles toward whoever comes up the road.
	var wood: SurfaceTool = kit.begin()
	var pale: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	for side in [-1.0, 1.0]:
		for k in range(7):
			var z := rng.randf_range(-0.6, 0.6)
			var h := 0.25 + 0.2 * k
			var root := _on_ground(Vector3(side * rng.randf_range(4.6, 5.8), h * 0.4, z * 2.6))
			var tip := _on_ground(Vector3(side * rng.randf_range(1.4, 1.75), h, z))
			var mid := _on_ground(Vector3(side * 3.4, h * 0.8, z - 0.1))
			mid.y = maxf(mid.y, root.lerp(tip, 0.5).y + 0.15)
			kit.tube(
				wood,
				[root, mid, tip],
				[0.2, 0.15, 0.08],
				{"moss": 0.5, "moss_end": 0.1, "sides": 7, "cap": true}
			)
			var o := {
				"heart": Vector3(side * 3.4, 0.2, 0),
				"tall": 5.0,
				"wood": wood,
				"cards": leaves,
				"tints": kit.RUSSET,
				"leaves": 0.6,
				"moss": 0.3
			}
			for j in range(3):
				var p := root.lerp(tip, rng.randf_range(0.3, 0.95)) + Vector3(0, 0.12, 0)
				var d := (
					Vector3(-side * 0.7, rng.randf_range(0.2, 0.9), rng.randf_range(-0.7, 0.7))
					. normalized()
				)
				kit._limb(o, p, d, rng.randf_range(0.7, 1.3), 0.045, 1)
		for k in range(5):  # upright stakes the stems are woven through
			var x: float = side * (1.55 + k * 0.85)
			var foot := _on_ground(Vector3(x, -0.2, rng.randf_range(-0.25, 0.25)))
			_pole(
				pale,
				foot,
				foot + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(1.5, 1.95), 0.1),
				0.06,
				0.05
			)
		for k in range(6):  # sharpened poles
			var x: float = side * (1.6 + k * 0.62)
			for way in [1.0, -1.0]:
				if way < 0.0 and k % 2:
					continue
				var foot := _on_ground(Vector3(x, 0.0, way * 0.35))
				var point := _on_ground(Vector3(x + rng.randf_range(-0.15, 0.15), 1.05, way * 1.45))
				kit.tube(
					pale, [foot, foot.lerp(point, 0.86), point], [0.055, 0.048, 0.004], {"sides": 6}
				)
	return [
		[
			[wood, kit.log_mat()],
			[pale, kit.cut_wood_mat()],
			[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]
		]
	]


func _holy_well() -> Array:
	var st: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	for course in range(3):
		for k in range(15):
			var a := TAU * (k + course * 0.5) / 15.0
			if course > 0 and k in [2, 3, 4]:
				continue  # the worn gap where pilgrims kneel
			_stack(
				st,
				Vector3(cos(a) * 1.8, 0.06 + course * 0.22, sin(a) * 1.8),
				Vector3(0.45, 0.16, 0.33) * rng.randf_range(0.85, 1.15),
				0.45
			)
	for k in range(5):  # kneeling flags
		_stack(
			st,
			Vector3(-0.7 + rng.randf() * 0.4 + k * 0.42, 0.0, 2.45 + 0.3 * (k % 2)),
			Vector3(0.36, 0.06, 0.3),
			0.25
		)
	_stack(st, Vector3(2.7, 0.22, 1.0), Vector3(0.6, 0.42, 0.55), 0.35)  # bullaun
	_stack(st, Vector3(2.7, 0.56, 1.0), Vector3(0.2, 0.05, 0.2), 0.0, 0.4)
	_stack(st, Vector3(-1.7, 0.7, -1.2), Vector3(0.5, 0.95, 0.24), 0.5)  # leaning head stone
	for k in range(9):  # white votive pebbles
		var a := rng.randf_range(0.6, 2.2)
		_stack(st, Vector3(cos(a) * 1.85, 0.6, sin(a) * 1.8), Vector3(0.05, 0.035, 0.05), -1.0, 2.1)
	for k in range(4):
		_rag(cloth, Vector3(-1.85 + k * 0.12, 1.2 - k * 0.08, -0.98), [WELD, WOOL, MADDER, WOAD][k])
	works.rng.seed = rng.seed
	works.well_house(st, glow, WELL_HOUSE)
	return [
		[[st, kit.stone_mat()], [cloth, kit.cloth_mat()], [glow, _candle_mat()]],
		b._cyl(2.1, 0.8),
		Vector3(0, 0.4, 0),
		[[b._cyl(1.3, 2.0), WELL_HOUSE + Vector3(0, 1.0, 0)]]
	]


func _rag(st: SurfaceTool, at: Vector3, col: Color) -> void:
	## A torn strip tied on, hanging and blown a little to one side.
	var a := rng.randf() * TAU
	var side := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.035, 0.07)
	var length := rng.randf_range(0.3, 0.65)
	var blow := Vector3(0.12, 0, 0.05) * rng.randf_range(0.4, 1.6)
	var last := [at - side * 0.4, at + side * 0.4]
	for i in range(1, 4):
		var t := i / 3.0
		var c := at + Vector3.DOWN * length * t + blow * t * t + side * sin(t * 5.0) * 0.4
		var now := [c - side, c + side * (1.0 if i < 3 else 0.2)]
		for v in [last[0], last[1], now[1], last[0], now[1], now[0]]:
			st.set_color(col * (1.05 - 0.4 * t))
			st.set_normal((Vector3.UP + side.cross(Vector3.UP).normalized()).normalized())
			st.add_vertex(v)
		last = now


func _rag_tree() -> Array:
	## A wind-bent hawthorn, near bare, hung with a village's prayers.
	var wood: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var trunk := [
		Vector3(0, -0.3, 0),
		Vector3(0.12, 0.6, 0.05),
		Vector3(-0.1, 1.2, 0.0),
		Vector3(0.2, 1.8, -0.15),
		Vector3(0.55, 2.3, -0.2)
	]
	kit.tube(
		wood, trunk, [0.27, 0.19, 0.16, 0.13, 0.09], {"moss": 0.6, "moss_end": 0.1, "sides": 8}
	)
	var o := {
		"heart": Vector3(0.4, 2.2, 0),
		"tall": 4.0,
		"wood": wood,
		"cards": leaves,
		"tints": [Color(0.2, 0.17, 0.11), Color(0.3, 0.13, 0.1)],
		"leaves": 0.3,
		"moss": 0.2
	}
	for k in range(7):
		var a := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		kit._limb(
			o,
			trunk[2 + k % 3],
			Vector3(cos(a) + 0.3, rng.randf_range(0.25, 0.9), sin(a)).normalized(),
			rng.randf_range(1.4, 2.1),
			0.075,
			2 if k % 2 else 1
		)
	var dyes := [WELD, MADDER, WOAD, WOOL, WOOL * 1.3]
	for k in range(64):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.35, 1.75)
		_rag(
			cloth,
			Vector3(cos(a) * r + 0.35, 2.75 - r * 0.32 + rng.randf_range(-0.35, 0.3), sin(a) * r),
			dyes[k % 5]
		)
	return [
		[
			[wood, kit.log_mat()],
			[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)],
			[cloth, kit.cloth_mat()]
		],
		b._cyl(0.3, 2.0),
		Vector3(0, 1.0, 0)
	]


func _thorn() -> Array:
	## The Thorn Abbess's growth: canes as thick as a wrist heaving out of the
	## ground, looping back in, tangled over a smothered stone, violet in bloom.
	var wood: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	var st: SurfaceTool = kit.begin()
	_stack(st, Vector3(0.2, 0.5, 0), Vector3(1.0, 1.1, 0.8), 0.5, 0.6)
	for k in range(70):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 2.3)
		var start := Vector3(cos(a) * r, 0, sin(a) * r)
		var big := k < 24
		var heading := a + rng.randf_range(-1.6, 1.6)
		var out := Vector3(cos(heading), 0, sin(heading))
		var reach := rng.randf_range(2.0, 3.6) if big else rng.randf_range(1.0, 2.2)
		kit.cane(
			wood,
			leaves,
			glow,
			start,
			out,
			reach,
			rng.randf_range(0.07, 0.12) if big else rng.randf_range(0.025, 0.045)
		)
	for k in range(15):  # blooms massed at the heart
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.9
		kit.flower(
			glow,
			Vector3(cos(a) * r, rng.randf_range(0.5, 1.7) * (1.0 - r * 0.2), sin(a) * r),
			rng.randf_range(0.07, 0.12)
		)
	return [
		[
			[wood, kit.thorn_mat()],
			[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)],
			[glow, kit.bloom_mat()],
			[st, kit.stone_mat()]
		],
		b._cyl(2.5, 2.0),
		Vector3(0, 1.0, 0)
	]


func _ember_mat() -> Material:
	return b.mat("ember_bed", Color(0.5, 0.12, 0.03), 1.0, Color(1.0, 0.32, 0.07), 3.0)


func _char_mat() -> Material:
	return kit.solid_mat(
		"charred_wood",
		{
			"dark_color": Color(0.012, 0.011, 0.012),
			"light_color": Color(0.07, 0.065, 0.065),
			"grain": Vector2(14.0, 9.0),
			"roughness": 0.75
		}
	)


func _candle_mat() -> Material:
	return b.mat("candle_flame", Color(1.0, 0.72, 0.36), 1.0, Color(1.0, 0.6, 0.24), 4.0)


func _charcoal_platform() -> Array:
	works.rng.seed = rng.seed
	var parts: Array = works.clamp_parts()
	return [
		[
			[parts[0], kit.solid_mat("clamp_earth", works.CLAMP_EARTH)],
			[parts[1], _char_mat()],
			[parts[2], _ember_mat()],
			[parts[3], kit.log_mat()]
		],
		b._cyl(2.0, 1.4),
		Vector3(0, 0.6, 0)
	]


func _carcass() -> Array:
	## A stag the bog took and gave back: spine, ribs, hide, the antlers up.
	var bone: SurfaceTool = kit.begin()
	var hide: SurfaceTool = kit.begin()
	var brown := Color(0.12, 0.085, 0.07)
	kit.lathe(
		hide,
		Transform3D(
			Basis(Vector3(0, 0, 1), PI * 0.5).scaled(Vector3(1, 1, 1)), Vector3(0.95, 0.12, 0)
		),
		[
			[0.0, 0.05, brown],
			[0.3, 0.3, brown],
			[0.9, 0.34, brown * 1.2],
			[1.5, 0.26, brown],
			[1.85, 0.1, brown]
		],
		{"sides": 14, "folds": 5, "fold": 0.12}
	)
	var spine := []
	var sr := []
	for i in range(8):
		spine.append(Vector3(-1.0 + i * 0.27, 0.5 + sin(i * 0.5) * 0.12, 0))
		sr.append(0.045)
	kit.tube(bone, spine, sr, {"sides": 5})
	for k in range(8):
		var x := -0.65 + k * 0.17
		for side in [-1.0, 1.0]:
			var h := 0.3 * (1.0 - absf(k - 3.5) * 0.06)
			kit.tube(
				bone,
				[
					Vector3(x, 0.56, 0),
					Vector3(x + 0.03, 0.6, side * h),
					Vector3(x + 0.06, 0.25, side * h * 1.3),
					Vector3(x + 0.1, 0.05, side * h * 0.9)
				],
				[0.022, 0.022, 0.019, 0.01],
				{"sides": 4}
			)
	_stack(bone, Vector3(-1.45, 0.24, 0.1), Vector3(0.28, 0.12, 0.13), 0.0, 1.2)
	for side in [-1.0, 1.0]:
		var pts := [
			Vector3(-1.3, 0.32, 0.1 + side * 0.06),
			Vector3(-1.2, 0.62, 0.1 + side * 0.32),
			Vector3(-1.35, 0.95, 0.1 + side * 0.45),
			Vector3(-1.6, 1.2, 0.1 + side * 0.36)
		]
		kit.tube(bone, pts, [0.035, 0.03, 0.024, 0.008], {"sides": 5})
		for k in range(1, 4):
			var p: Vector3 = pts[k]
			kit.tube(bone, [p, p + Vector3(-0.24, 0.16, side * 0.05)], [0.02, 0.004], {"sides": 4})
	return [
		[
			[
				bone,
				kit.solid_mat(
					"old_bone",
					{
						"dark_color": Color(0.27, 0.24, 0.2),
						"light_color": Color(0.56, 0.52, 0.45),
						"grain": Vector2(12.0, 3.0)
					}
				)
			],
			[hide, kit.cloth_mat()]
		]
	]


func _cache() -> Array:
	## A dead Kern's bundle: brat rolled and strapped, a targe, two darts.
	var cloth: SurfaceTool = kit.begin()
	var wood: SurfaceTool = kit.begin()
	var strap := Color(0.1, 0.07, 0.05)
	kit.lathe(
		cloth,
		Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.6, 0.26, 0)),
		[
			[0.0, 0.18, WOOL * 0.6],
			[0.05, 0.26, WOOL * 0.8],
			[0.3, 0.27, WOOL * 0.8],
			[0.32, 0.23, strap],
			[0.38, 0.23, strap],
			[0.4, 0.27, WOOL * 0.8],
			[0.8, 0.27, WOOL * 0.8],
			[0.82, 0.23, strap],
			[0.88, 0.23, strap],
			[0.9, 0.27, WOOL * 0.8],
			[1.15, 0.26, WOOL * 0.8],
			[1.2, 0.16, WOOL * 0.5]
		],
		{"sides": 16}
	)
	kit.lathe(
		cloth,
		Transform3D(Basis(Vector3(1, 0, 0), 1.0), Vector3(0.1, 0.32, 0.42)),
		[
			[0.0, 0.38, strap],
			[0.04, 0.38, Color(0.2, 0.14, 0.1)],
			[0.06, 0.1, Color(0.24, 0.17, 0.12)],
			[0.12, 0.07, Color(0.2, 0.2, 0.21)],
			[0.14, 0.01, Color(0.26, 0.26, 0.27)]
		],
		{"sides": 22}
	)
	for k in range(2):
		_pole(
			wood,
			Vector3(-0.9, 0.05 + k * 0.05, 0.55 + k * 0.12),
			Vector3(0.7, 0.1, 0.85 - k * 0.2),
			0.016,
			0.012
		)
	return [
		[[cloth, kit.cloth_mat()], [wood, kit.dead_mat()]], b._cyl(0.7, 0.8), Vector3(0, 0.4, 0)
	]


func _fallen_oak() -> Array:
	## Three windthrown oaks round the arena, root plates torn up on edge.
	var wood: SurfaceTool = kit.begin()
	var earth: SurfaceTool = kit.begin()
	var solid := []
	for k in range(3):
		var a := 0.5 + k * 1.15 + rng.randf_range(-0.25, 0.25)
		var ring := TAU * k / 3.0 + 0.6
		var mid := Vector3(cos(ring) * 6.0, 0.45, sin(ring) * 4.6)
		var dir := Vector3(cos(a), 0, sin(a))
		var foot := mid - dir * 3.8
		var across := dir.cross(Vector3.UP)
		var pts := []
		var radii := []
		for i in range(8):
			var t := i / 7.0
			pts.append(
				foot + dir * 7.6 * t + Vector3(0, 0.12 * t, 0) + across * sin(t * 5.0 + k) * 0.18
			)
			radii.append(lerpf(0.6, 0.22, t) * rng.randf_range(0.94, 1.06))
		kit.tube(wood, pts, radii, {"moss": 0.55, "moss_end": 0.3, "sides": 11, "cap": true})
		for j in range(20):  # root plate
			var ra := TAU * j / 20.0 + rng.randf_range(-0.15, 0.15)
			var out := across * cos(ra) + Vector3.UP * sin(ra)
			var reach := rng.randf_range(1.0, 1.75)
			var p1 := foot + out * reach * 0.55 - dir * rng.randf_range(0.0, 0.3)
			var p2 := foot + out * reach - dir * rng.randf_range(0.1, 0.8) + _any(-1.0) * 0.2
			p1.y = maxf(p1.y, 0.04)
			p2.y = maxf(p2.y, -0.05)
			kit.tube(
				wood, [foot + out * 0.25, p1, p2], [0.17, 0.09, 0.015], {"moss": 0.15, "sides": 5}
			)
		for j in range(16):  # peat and stones held in the roots
			var ra := rng.randf() * TAU
			var at := (
				foot
				+ (across * cos(ra) + Vector3.UP * sin(ra)) * rng.randf_range(0.2, 0.95)
				- dir * 0.1
			)
			if at.y > 0.0:
				_stack(earth, at, Vector3(0.36, 0.34, 0.36) * rng.randf_range(0.6, 1.1), 0.25, 0.42)
		for j in range(6):  # broken limbs
			var base: Vector3 = pts[rng.randi_range(3, 7)]
			var out := across * (1.0 if j % 2 else -1.0) + dir * rng.randf_range(0.2, 0.9)
			out.y = rng.randf_range(0.2, 0.9)
			var len := rng.randf_range(0.7, 1.7)
			kit.tube(
				wood,
				[base, base + out * len * 0.5 + _any() * 0.1, base + out * len],
				[0.15, 0.1, 0.03],
				{"moss": 0.3, "sides": 6}
			)
		# Too thick to walk through: the layout's "obstacles" lead paths round them.
		var lie := Basis(dir, Vector3.UP, across)
		var trunk := BoxShape3D.new()
		trunk.size = Vector3(7.6, 1.8, 0.9)
		solid.append([trunk, Transform3D(lie, mid)])
		var plate := BoxShape3D.new()
		plate.size = Vector3(0.7, 2.6, 2.6)
		solid.append([plate, Transform3D(lie, foot - dir * 0.2)])
	return [
		[[wood, kit.log_mat()], [earth, kit.stone_mat()]], solid[0][0], solid[0][1], solid.slice(1)
	]


func _campfire() -> Array:
	## The Kerns' fire: ringed, fed, with a brushwood lean-to at its back.
	var st: SurfaceTool = kit.begin()
	var char: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	var wood: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	for k in range(11):
		var a := TAU * k / 11.0
		_stack(
			st,
			Vector3(cos(a) * 0.85, 0.07, sin(a) * 0.85),
			Vector3(0.23, 0.17, 0.2) * rng.randf_range(0.8, 1.2),
			0.0,
			0.6
		)
	for k in range(7):
		var a := TAU * k / 7.0 + 0.3
		kit.tube(
			char,
			[
				Vector3(cos(a) * 0.72, 0.08, sin(a) * 0.72),
				Vector3(cos(a + 0.4) * 0.05, 0.55 + 0.05 * k, sin(a + 0.4) * 0.05)
			],
			[0.075, 0.045],
			{"sides": 6, "cap": true}
		)
	for k in range(30):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.55
		_stack(glow, Vector3(cos(a) * r, 0.07, sin(a) * r), Vector3(0.09, 0.05, 0.08), 0.0)
	# A brushwood bothy against the north-west bank, its mouth to the fire.
	var to_fire := Vector3(1, 0, 1).normalized()
	var side := Vector3(1, 0, -1).normalized()
	var back := to_fire * -4.6
	var front_top := back + to_fire * 1.2 + Vector3.UP * 1.75
	var rear_top := back - to_fire * 1.4 + Vector3.UP * 1.25
	_pole(wood, rear_top - to_fire * 0.2, front_top + to_fire * 0.25, 0.06, 0.05)
	for way in [-1.0, 1.0]:
		var slope: Vector3 = side * way
		_pole(
			wood,
			front_top - Vector3.UP * 1.75 + slope * 1.25,
			front_top + Vector3.UP * 0.18 - slope * 0.12,
			0.05,
			0.04
		)
		for k in range(9):
			var top := front_top.lerp(rear_top, k / 8.0)
			var low := Vector3(top.x, 0, top.z) + slope * lerpf(1.25, 1.0, k / 8.0)
			_pole(wood, low, top, 0.035, 0.025)
			for j in range(6):
				var fall := (low - top).normalized()
				var face: Vector3 = fall.cross(to_fire) * way
				if face.y < 0.0:
					face = -face
				var tint: Color = kit.RUSSET[(j + k) % 4] * rng.randf_range(0.55, 0.95)
				kit.card(
					leaves,
					top.lerp(low, j / 6.5) + face * (0.06 + 0.02 * (j % 2)),
					(fall + to_fire * rng.randf_range(-0.4, 0.4)).normalized(),
					to_fire,
					{
						"cell": kit.BRACKEN[(j + k) % 2],
						"w": 0.6,
						"h": 0.65,
						"tint": tint,
						"normal": (face + Vector3.UP).normalized()
					}
				)
	for k in range(2):  # bedrolls, feet to the fire
		var at := back + side * (-0.45 + k * 0.9) + to_fire * 1.9 + Vector3.UP * 0.13
		var turn := Basis(Vector3.UP, -PI * 0.25) * Basis(Vector3(0, 0, 1), PI * 0.5)
		kit.lathe(
			cloth,
			Transform3D(turn, at),
			[
				[0.0, 0.1, WOOL * 0.15],
				[0.06, 0.19, WOOL * 0.22],
				[1.2, 0.21, WOOL * 0.22],
				[1.3, 0.1, WOOL * 0.15]
			],
			{"sides": 12, "folds": 4, "fold": 0.08, "rough": 0.2}
		)
	return [
		[
			[st, kit.stone_mat()],
			[char, _char_mat()],
			[glow, _ember_mat()],
			[wood, kit.dead_mat()],
			[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)],
			[cloth, kit.cloth_mat()]
		],
		b._cyl(0.9, 0.6),
		Vector3(0, 0.3, 0)
	]
