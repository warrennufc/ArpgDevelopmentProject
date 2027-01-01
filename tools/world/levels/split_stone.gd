extends RefCounted
## Rock with flat faces and true corners (World & Levels tool, not shipped): a solid cut
## out by planes, as frost and wedges cut it. shore_kit.gd's stone() is what the sea makes
## of the same rock: round. Every face is found exactly, so an edge is an edge and a stone
## costs a few dozen triangles. Original work.
##
## A solid is a list of planes, their normals pointing out of the rock, in metres.


## The planes of a block of half sizes `half`, each side leaning by up to `lean`, with
## `knocks` corners struck off it (`bite` = how deep, 0 none to 1 half the block).
static func block(
	half: Vector3, rng: RandomNumberGenerator, lean: float, knocks: int, bite: float
) -> Array[Plane]:
	var out: Array[Plane] = []
	for q: Vector3 in [
		Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK
	]:
		var slant := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * lean
		var n := (q + slant.limit_length(lean * 1.8)).normalized()
		out.append(Plane(n, absf(q.dot(half)) * rng.randf_range(0.9, 1.0)))
	for k in range(knocks):
		var way := Vector3(
			-1.0 if rng.randf() < 0.5 else 1.0,
			1.0 if rng.randf() < 0.75 else -1.0,
			-1.0 if rng.randf() < 0.5 else 1.0
		)
		way *= Vector3(
			rng.randf_range(0.25, 1.0), rng.randf_range(0.2, 1.0), rng.randf_range(0.25, 1.0)
		)
		var n := (way / half).normalized()
		var reach := (half * way.sign()).dot(n)
		out.append(Plane(n, reach * (1.0 - bite * rng.randf_range(0.45, 1.0))))
	return out


## The same solid with every edge taken off, `wide` metres deep at the most: rock that has
## stood in the weather has no edge a knife would fit.
static func weathered(
	planes: Array[Plane], wide: float, rng: RandomNumberGenerator
) -> Array[Plane]:
	var out := planes.duplicate()
	var sides := faces(planes)
	for i in range(planes.size()):
		for j in range(i + 1, planes.size()):
			if planes[i].normal.dot(planes[j].normal) > 0.93:
				continue
			var n := (planes[i].normal + planes[j].normal).normalized()
			var edge := -INF
			var shared := 0
			for p: Vector3 in sides[i]:
				if absf(planes[j].distance_to(p)) < 0.002:
					shared += 1
					edge = maxf(edge, n.dot(p))
			if shared >= 2:
				out.append(Plane(n, edge - wide * rng.randf_range(0.35, 1.0)))
	return out


## The corners of each plane's face, in order round it; empty where a plane cuts nothing.
static func faces(planes: Array[Plane]) -> Array:
	var out := []
	for i in range(planes.size()):
		var n := planes[i].normal
		var u := n.cross(Vector3.RIGHT if absf(n.x) < 0.7 else Vector3.UP).normalized() * 20.0
		var v := n.cross(u)
		var at := n * planes[i].d
		var ring := PackedVector3Array([at + u + v, at - u + v, at - u - v, at + u - v])
		for j in range(planes.size()):
			if j != i and not ring.is_empty():
				ring = _cut(ring, planes[j])
		out.append(ring if _area(ring) > 0.00002 else PackedVector3Array())
	return out


static func _cut(ring: PackedVector3Array, by: Plane) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in range(ring.size()):
		var p := ring[k]
		var q := ring[(k + 1) % ring.size()]
		var a := by.distance_to(p)
		var c := by.distance_to(q)
		if a <= 0.0:
			out.append(p)
		if (a < 0.0 and c > 0.0) or (a > 0.0 and c < 0.0):
			out.append(p.lerp(q, a / (a - c)))
	return out if out.size() > 2 else PackedVector3Array()


static func _area(ring: PackedVector3Array) -> float:
	var sum := Vector3.ZERO
	for k in range(1, ring.size() - 1):
		sum += (ring[k] - ring[0]).cross(ring[k + 1] - ring[0])
	return sum.length() * 0.5


## Draws the solid at `at`. `tone` is asked for the colour of each point: (point and normal
## as drawn, index of the plane) -> Color. Faces wider than `step` metres get points of
## their own inside, so lichen and stains can lie on them. `soft` leans the shading from
## each face toward its neighbours', 0 for a flat break. Keep it 0 on anything wide: the
## clachan shader lays its grain by the normal, and a turning normal swirls it.
## `eye` is the way to the camera as drawn: the faces turned from it are left out. The game
## camera never turns, so they are never seen, but such a stone cannot cast a shadow.
# gdlint:ignore = function-arguments-number
static func draw(
	st: SurfaceTool,
	at: Transform3D,
	planes: Array[Plane],
	tone: Callable,
	step := 0.0,
	soft := 0.0,
	eye := Vector3.ZERO
) -> void:
	var sides := faces(planes)
	var heart := Vector3.ZERO
	var count := 0
	for ring: PackedVector3Array in sides:
		for p in ring:
			heart += p
			count += 1
	if count == 0:
		return
	heart /= count
	for i in range(sides.size()):
		var ring: PackedVector3Array = sides[i]
		var out := (at.basis * planes[i].normal).normalized()
		if ring.is_empty() or out.y < -0.75 or out.dot(eye) < -0.02:
			continue  # nobody sees what it lies on, nor its back
		_draw_face(st, at, [ring, planes[i].normal, i, heart], tone, step, soft)


static func _draw_face(
	st: SurfaceTool, at: Transform3D, f: Array, tone: Callable, step: float, soft: float
) -> void:
	var ring: PackedVector3Array = f[0]
	var n: Vector3 = f[1]
	if _area(ring) < step * step * 2.0:
		step = 0.0  # a sliver or a worn edge: its corners say enough
	var mid := Vector3.ZERO
	var round_it := PackedVector3Array()
	for k in range(ring.size()):
		mid += ring[k] / ring.size()
		var next := ring[(k + 1) % ring.size()]
		var parts := 1 if step <= 0.0 else clampi(ceili(ring[k].distance_to(next) / step), 1, 8)
		for j in range(parts):
			round_it.append(ring[k].lerp(next, float(j) / parts))
	var point := func(p: Vector3) -> Array:
		var lean := n.lerp((p - (f[3] as Vector3)).normalized(), soft).normalized()
		var world_n := (at.basis * lean).normalized()
		var world_p := at * p
		return [world_p, world_n, tone.call(world_p, world_n, f[2])]
	var hub: Array = point.call(mid)
	var rows := [round_it.duplicate()]
	var wide := 0.0
	for p in ring:
		wide = maxf(wide, p.distance_to(mid))
	var rings := 1 if step <= 0.0 else clampi(roundi(wide / step), 1, 5)
	for r in range(1, rings):
		var row := PackedVector3Array()
		for p in round_it:
			row.append(p.lerp(mid, float(r) / rings))
		rows.append(row)
	var drawn := rows.map(func(row: PackedVector3Array) -> Array: return Array(row).map(point))
	for k in range(round_it.size()):
		var next := (k + 1) % round_it.size()
		for r in range(rings - 1):
			_tri(st, drawn[r][k], drawn[r][next], drawn[r + 1][next])
			_tri(st, drawn[r][k], drawn[r + 1][next], drawn[r + 1][k])
		_tri(st, drawn[rings - 1][k], drawn[rings - 1][next], hub)


static func _tri(st: SurfaceTool, a: Array, c: Array, e: Array) -> void:
	var flat: Vector3 = (c[0] - a[0]).cross(e[0] - a[0])
	# Godot's front faces wind clockwise as seen from the front.
	for q: Array in [a, e, c] if flat.dot(a[1] + c[1] + e[1]) > 0.0 else [a, c, e]:
		st.set_normal(q[1])
		st.set_color(q[2])
		st.add_vertex(q[0])
