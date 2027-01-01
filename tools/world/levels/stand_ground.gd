extends RefCounted
## Where a body can be, read from the zone's own navmesh, so that a dresser can keep
## thorn, rails and branches out of the hero (World & Levels tool, not shipped).
##
## The navmesh says where his middle can stand. touches() asks more: whether a thing at
## (x, y) in the plan would be inside him from any of those places.

## Metres from his middle to the edge of his coat.
const BODY := 0.35
## What is lower is stepped over, what is higher passes over his head.
const SHIN := 0.3
const CROWN := 1.9
const CELL := 0.25

var _b: Object
var _held := {}


func _init(builder: Object, nav: NavigationMesh) -> void:
	_b = builder
	var corners := nav.get_vertices()
	var reach := ceili(BODY / CELL)
	var stood := {}
	for i in range(nav.get_polygon_count()):
		var flat := PackedVector2Array()
		var box := Rect2()
		for k in nav.get_polygon(i):
			var p := Vector2(corners[k].x, -corners[k].z)
			box = box.expand(p) if flat.size() > 0 else Rect2(p, Vector2.ZERO)
			flat.append(p)
		var from := Vector2i((box.position / CELL).floor())
		var to := Vector2i((box.end / CELL).ceil())
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x, y) * CELL, flat):
					stood[Vector2i(x, y)] = true
	for c: Vector2i in stood:
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				if Vector2(x, y).length() * CELL <= BODY + CELL * 0.25:
					_held[c + Vector2i(x, y)] = true


func hold(at: Vector2, r: float, is_floor: Callable) -> void:
	## Floor the navmesh leaves out though he can stand there ("keep_off" in the layout).
	var from := Vector2i(((at - Vector2(r, r)) / CELL).floor())
	var to := Vector2i(((at + Vector2(r, r)) / CELL).ceil())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var p := Vector2(x, y) * CELL
			if p.distance_to(at) <= r and is_floor.call(p.x, p.y):
				_held[Vector2i(x, y)] = true


func touches(x: float, y: float) -> bool:
	return _held.has(Vector2i(roundi(x / CELL), roundi(y / CELL)))


func in_him(points: PackedVector3Array, at: Transform3D) -> int:
	## How many of these points, placed by `at`, would be inside a standing hero.
	var n := 0
	for q in points:
		var p := at * q
		if not touches(p.x, -p.z):
			continue
		var high: float = p.y - _b.h_at(p.x, -p.z)
		if high > SHIN and high < CROWN:
			n += 1
	return n


static func along(line: Array, step := 0.12, wide := 0.0) -> PackedVector3Array:
	## Points no further than `step` apart on a line of Vector3, and with `wide` the same
	## again that far to each of its four sides.
	var out := PackedVector3Array()
	for i in range(line.size() - 1):
		var a: Vector3 = line[i]
		var c: Vector3 = line[i + 1]
		var n := maxi(1, ceili(a.distance_to(c) / step))
		# The very last point is its tip.
		for k in range(n + (1 if i == line.size() - 2 else 0)):
			var p := a.lerp(c, k / float(n))
			out.append(p)
			if wide > 0.0:
				for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
					out.append(p + side * wide)
	return out


static func edges(mesh: Mesh, surface := 0, step := 0.2) -> PackedVector3Array:
	## Points along every edge of one surface of a mesh, one for each cube of `step`.
	## Surface 0 of her thorn is the wood; leaves and petals may brush him.
	var arrays := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var seen := {}
	for i in range(0, ids.size() - 2, 3):
		var tri := [v[ids[i]], v[ids[i + 1]], v[ids[i + 2]], v[ids[i]]]
		for p in along(tri, step):
			seen[Vector3i((p / step).round())] = p
	return PackedVector3Array(seen.values())
