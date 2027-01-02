extends RefCounted
## Doirewood's landmarks (World & Levels tool, not shipped), built from wood_kit
## pieces: the cave, cairn, ogham stone, dead pilgrim, Kern plashing, holy well,
## rag tree, the Abbess's thorn, charcoal clamp, cross slab, drowned deer, Kern
## cache and the far Kern fire. The elk's windthrown oaks are in oakwood_elk.gd, the
## well, its tree and the stations in oakwood_well.gd, the thorn in oakwood_glade.gd.
##
## References: concept pack 2026-12-20-act3-doirewood-arrival (views 01 to 03);
## docs/art/inspiration/reference/act3-doirewood.md. Original work.

const WOAD := Color(0.045, 0.054, 0.074)
const WOOL := Color(0.34, 0.3, 0.25)
const WORKS := preload("res://tools/world/levels/oakwood_works.gd")
const ROAD := preload("res://tools/world/levels/oakwood_road.gd")
const CAVE := preload("res://tools/world/levels/oakwood_cave.gd")
const ELK := preload("res://tools/world/levels/oakwood_elk.gd")
const WELL := preload("res://tools/world/levels/oakwood_well.gd")
const GLADE := preload("res://tools/world/levels/oakwood_glade.gd")
const CAMPS := preload("res://tools/world/levels/oakwood_camps.gd")
## The hole in the waypoint pillar: its middle above the ground, where the ember
## burns, its radius, and half the pillar's thickness.
const HOLE_AT := Vector3(0.0, 1.72, 0.0)
const HOLE_R := 0.2
const PILLAR_DEEP := 0.16

## How pale the flags round the waypoint are: 1 dry stone, less where rain and mud keep
## them dark.
var waypoint_flags := 1.0
var b: Object
var kit: RefCounted
var works: RefCounted
var road: RefCounted
var elk: RefCounted
var rng := RandomNumberGenerator.new()
## Where the landmark being built stands.
var place := Transform3D()
## The layout's own words on the landmark being built.
var entry := {}


func _init(builder: Object, wood_kit: RefCounted) -> void:
	b = builder
	kit = wood_kit
	works = WORKS.new(builder, wood_kit)
	road = ROAD.new(builder, wood_kit)
	elk = ELK.new(builder, wood_kit)


func build(holder: Node, lm: Dictionary) -> bool:
	## Builds one landmark; false hands it back to build_zone.gd.
	var kind: String = lm["kind"]
	var maker := Callable(self, "_" + kind)
	if not has_method("_" + kind):
		return false
	entry = lm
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


func cross_stone(
	st: SurfaceTool, xf: Transform3D, size: Vector3, light: float, moss: float
) -> void:
	## A round-headed slab, its foot at the origin and its face to +z, with a ringed
	## cross cut deep enough to hold shadow.
	const NX := 20
	const NY := 30
	var skew := rng.randf_range(-0.04, 0.04)
	var rows := []
	for j in range(NY + 1):
		var v := float(j) / NY
		var row := []
		# Straight sides, a round head, one shoulder lower than the other.
		var wide := 0.5 * size.x * sqrt(maxf(1.0 - pow(maxf(v - 0.72, 0.0) / 0.285, 2.0), 0.02))
		for i in range(NX + 1):
			var u := float(i) / NX * 2.0 - 1.0
			var nib: float = 0.02 * b.noise2.get_noise_2d(v * 30.0 + u * 3.0, size.x * 90.0)
			var at := Vector3(u * (wide + nib) + skew * v, v * size.y, 0.0)
			var hub := at - Vector3(skew * 0.66, size.y * 0.66, 0.0)
			var arm := size.x * 0.075
			var cut := maxf(
				(
					smoothstep(arm, arm * 0.45, absf(hub.x))
					* smoothstep(0.48, 0.42, absf(hub.y + 0.1))
				),
				(
					smoothstep(arm, arm * 0.45, absf(hub.y))
					* smoothstep(0.42, 0.37, absf(at.x) / size.x)
				)
			)
			var halo := absf(Vector2(hub.x, hub.y).length() - size.x * 0.25)
			cut = maxf(cut, smoothstep(arm * 0.8, arm * 0.3, halo))
			var edge := maxf(absf(u), 1.0 if j == NY else 0.0)
			at.z = size.z * 0.5 - 0.022 * cut - 0.05 * pow(edge, 8.0)
			row.append([xf * at, light * lerpf(1.0, 0.2, cut), moss * (1.0 - cut)])
		rows.append(row)
	var front := xf.basis.z
	for j in range(NY):
		for i in range(NX):
			for v: Array in [
				rows[j][i],
				rows[j + 1][i + 1],
				rows[j][i + 1],
				rows[j][i],
				rows[j + 1][i],
				rows[j + 1][i + 1]
			]:
				st.set_color(Color(v[2], v[1], 0.0, 0.5))
				var flat: Vector3 = xf.affine_inverse() * (v[0] as Vector3)
				st.set_uv(Vector2(flat.x, flat.y))
				st.set_uv2(Vector2.ZERO)
				st.set_normal(front)
				st.add_vertex(v[0])
	# Its thickness and its back.
	var deep := -front * size.z
	for j in range(NY):
		for i: int in [0, NX]:
			var p: Vector3 = rows[j][i][0]
			var q: Vector3 = rows[j + 1][i][0]
			var out := xf.basis.x * (1.0 if i == NX else -1.0) + xf.basis.y * (0.6 * j / NY)
			road.face(st, [p, q, q + deep, p + deep], out, moss, light * 0.8)
		road.face(
			st,
			[
				rows[j][0][0] + deep,
				rows[j][NX][0] + deep,
				rows[j + 1][NX][0] + deep,
				rows[j + 1][0][0] + deep
			],
			-front,
			moss,
			light * 0.7
		)
	var last: Array = rows[NY]
	road.face(
		st,
		[last[0][0], last[NX][0], last[NX][0] + deep, last[0][0] + deep],
		xf.basis.y,
		moss,
		light
	)


func cup(st: SurfaceTool, at: Vector3, fallen: bool) -> void:
	## A turned wooden cup, dark inside.
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	if fallen:
		turn = turn * Basis(Vector3.RIGHT, 1.45)
	var xf := Transform3D(turn, at)
	var up := xf.basis.y
	kit.tube(
		st, [at - up * 0.06, at, at + up * 0.08], [0.05, 0.08, 0.088], {"sides": 8, "shade": 0.75}
	)
	kit.tube(st, [at + up * 0.079, at + up * 0.081], [0.088, 0.0], {"sides": 8, "shade": 0.3})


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
		_flag(st, ring, rng.randf_range(0.7, 0.95) * waypoint_flags)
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


func _cave() -> RefCounted:
	return CAVE.new(b, b.dresser)


func _cave_mouth() -> Array:
	return _cave().mouth(place, elk)


func _cairn() -> Array:
	return _cave().cairn(place)


func _standing_stone() -> Array:
	return _cave().ogham_stone()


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
	return road.plashing(_on_ground)


func _station() -> Array:
	return _round().station(bool(entry.get("ruined", false)))


func _round() -> RefCounted:
	return WELL.new(b, b.dresser)


func _holy_well() -> Array:
	return _round().holy_well(works, _candle_mat())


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
	return _round().rag_tree()


func _thorn() -> Array:
	return GLADE.new(b, b.dresser).thorn(entry)


func _candle_mat() -> Material:
	return b.mat("candle_flame", Color(1.0, 0.72, 0.36), 1.0, Color(1.0, 0.6, 0.24), 4.0)


func _charcoal_platform() -> Array:
	return CAMPS.new(b, b.dresser).clamp()


func _carcass() -> Array:
	return b.dresser.bog.stag()


func _cache() -> Array:
	## The dead Kern, head on his bundle, spear broken, Dusk fungus round him (PROPOSED for Story).
	var glade: RefCounted = GLADE.new(b, b.dresser)
	glade._start(entry["pos"][0], entry["pos"][1], 275)
	var lies: Array = glade.place["kern_lies"]
	var folk: SurfaceTool = kit.begin()
	var pole: SurfaceTool = kit.begin()
	var wool := Color(0.135, 0.11, 0.078)
	var cloak := Transform3D(Basis.from_scale(Vector3(1.05, 1, 0.55)), Vector3(-0.35, 0, lies[1]))
	var cloth := [[0.0, 0.95, wool * 0.25], [0.05, 0.8, wool * 0.4], [0.07, 0.01, wool * 0.4]]
	kit.lathe(folk, cloak, cloth, {"sides": 26, "folds": 7, "fold": 0.16})
	var down := Basis(Vector3.UP, PI * 0.5 + float(lies[2])) * (GLADE.ON_HIS_BACK as Basis)
	var fallen := Transform3D(down.scaled(Vector3.ONE * 1.3), Vector3(lies[0], 0.2, lies[1]))
	var look := {"hem": 0.6, "nod": 0.25, "hair": "brown", "beard": 0.0}
	look["reach"] = [[-0.34, -0.3, 0], [0.5, 0.08, 0.08], [-0.36, -0.44, -0.02], [0.66, 0.16, 0.06]]
	glade.kern(folk, fallen, look, 12)
	var roll := []  # his bundle: a blanket rolled and strapped
	for r: Array in glade.place["kern_roll"]:
		roll.append([r[0], r[1], wool * r[2]])
	kit.lathe(folk, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.6, 0.2, -0.4)), roll, {})
	glade._spear(pole, pole, Vector3(-0.55, 0.06, 1.3), Vector3(0.75, 0.06, 1.0))
	kit.tube(pole, [Vector3(-0.72, 0.05, 1.2), Vector3(-1.75, 0.05, 1.0)], [0.034, 0.03])
	glade._targe(folk, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-0.42, 0.2, 0.82)))
	# Its light (the layout's own) stays; half the plants, and close about him.
	for l: Dictionary in b.z["lights"]:
		if Vector2(l["pos"][0], l["pos"][1]).distance_to(glade.home) < 3.0:
			l.erase("source")
	var clump := fungus_clump(rng)
	var gills := clump.surface_get_material(0).duplicate() as StandardMaterial3D
	gills.emission_energy_multiplier = 0.3
	gills.albedo_color = Color(0.6, 0.6, 0.6)
	var fungus: SurfaceTool = kit.begin()
	for p: Array in glade.place["kern_fungus"]:
		var grown := Basis(Vector3.UP, p[0] * 9.0) * float(p[2])
		fungus.append_from(clump, 0, Transform3D(grown, Vector3(p[0], 0.0, p[1])))
	var parts := [[folk, kit.cloth_mat()], [pole, kit.dead_mat()], [fungus, gills]]
	var legs := [b._cyl(0.5, 0.6), GLADE.VIEW * Vector3(-1.0, 0.3, 0.3)]
	return [glade._turned(parts), b._cyl(entry["block"], 1.2), Vector3(0, 0.5, 0), [legs]]


func _windthrow() -> Array:
	return elk.windthrow(entry, _on_ground)


func _elk_signs() -> Array:
	return elk.signs(entry, _on_ground)


func _campfire() -> Array:
	return CAMPS.new(b, b.dresser).fire()


func fungus_clump(dice: RandomNumberGenerator) -> Mesh:
	## Five caps on stems, their gills alight.
	var stem: SurfaceTool = kit.begin()
	for k in range(5):
		var a := dice.randf() * TAU
		var at := Vector3(cos(a), 0, sin(a)) * dice.randf_range(0.03, 0.16)
		var r := dice.randf_range(0.04, 0.085)
		var tall := r * dice.randf_range(1.6, 2.6)
		var turn := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP), -0.3)
		var dim := Color(0.05, 0.1, 0.15)
		var lit := Color(0.1, 0.24, 0.32)
		kit.lathe(
			stem,
			Transform3D(turn, at),
			[
				[0.0, r * 0.25, dim],
				[tall * 0.8, r * 0.2, lit],
				[tall * 0.72, r, lit],
				[tall, r * 0.72, dim],
				[tall * 1.12, r * 0.05, dim]
			],
			{"sides": 9}
		)
	var m := StandardMaterial3D.new()
	m.resource_name = "dusk_fungus"
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(0.1, 0.27, 0.42)
	m.emission_energy_multiplier = 0.55
	return kit.save([[stem, m]], "dusk_fungus")
