extends RefCounted
## A field of basalt columns that never repeats (World & Levels tool, not shipped).
## Real columnar basalt cracks into uneven cells: mostly five and six sides, some
## wide, some thin. Here every column starts from a wandering point; some points are
## left out, and each column takes the ground nearer to it than to its neighbours. So
## columns fit each other everywhere and no two are alike. They are merged into one
## mesh per chunk, for basalt_column.gdshader with its `merged` switch on.
## Reference: docs/art/inspiration/reference/act1-drowned-strand.md. Original work.

## How far a point wanders off the regular grid, as a share of the pitch.
const WANDER := 0.33
## Share of the points left out, so that their neighbours grow into the space.
const LEFT_OUT := 0.15
## Half the open crack between two columns, metres.
const CRACK := 0.014
## Corners closer together than this are one corner.
const SAME := 0.09
## Side of one merged piece, metres.
const CHUNK := 16.0
## How finely slivers between columns are looked for, metres.
const FINE := 0.05
const NONE := Vector2(INF, INF)
## In uneven rock the share of points left out changes from patch to patch of this many
## cells, between these two: here a stand of slim columns, there a few stout ones.
const PATCH := 4
const SPARSE := Vector2(0.03, 0.46)
## No column is pushed further back than this share of the way to its neighbour.
const LEAST := 0.22

var pitch: float
var row_h: float
## How unlike in width neighbours are: 0 for even paving, about 1.2 for a sea cliff.
var uneven: float
## One surface per chunk while building.
var pieces := {}
var count := 0
## Every column that stands, by its cell: [height of its top, height of its foot].
var standing := {}
var _rings := {}


func _init(column_pitch: float, unevenness := 0.0) -> void:
	pitch = column_pitch
	uneven = unevenness
	row_h = pitch * sqrt(3.0) * 0.5


## Every column in the bounds (a plan rectangle), as [plan point, grid cell].
func columns(from: Vector2, to: Vector2) -> Array:
	var out := []
	for j in range(floori(-to.y / row_h), ceili(-from.y / row_h)):
		for i in range(floori(from.x / pitch), ceili(to.x / pitch)):
			var at := point(i, j)
			var p := Vector2(at.x, -at.y)  # world z runs south
			if at != NONE and p.x > from.x and p.x < to.x and p.y > from.y and p.y < to.y:
				out.append([p, Vector2i(i, j)])
	return out


## Where the column of this cell stands (world x, z), or NONE if it is left out.
func point(i: int, j: int) -> Vector2:
	if _chance(i, j, 1) < _left_out(i, j):
		return NONE
	var shift := 0.5 if posmod(j, 2) == 1 else 0.0
	var off := Vector2.from_angle(_chance(i, j, 2) * TAU) * sqrt(_chance(i, j, 3)) * WANDER
	return (Vector2(i + shift, 0.0) + off) * pitch + Vector2(0.0, j * row_h)


func _left_out(i: int, j: int) -> float:
	if uneven <= 0.0:
		return LEFT_OUT
	var patch := Vector2i(floori(float(i) / PATCH), floori(float(j) / PATCH))
	return lerpf(SPARSE.x, SPARSE.y, pow(_chance(patch.x, patch.y, 7), 1.5))


## How much ground a column takes from its neighbours, square metres.
func _greed(i: int, j: int) -> float:
	return (_chance(i, j, 8) - 0.5) * uneven * pitch * pitch


## The column's outline round its own point, in world x and z.
func outline(cell: Vector2i) -> PackedVector2Array:
	var me := point(cell.x, cell.y)
	var r := pitch * (1.5 if uneven <= 0.0 else 1.9)
	var poly := PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
	for dj in range(-3, 4):
		for di in range(-3, 4):
			var other := point(cell.x + di, cell.y + dj)
			if (di == 0 and dj == 0) or other == NONE:
				continue
			var apart := me.distance_to(other)
			var mine := 0.5
			if uneven > 0.0:
				# The one that takes more pushes the joint off the middle, by what the other loses.
				var more := _greed(cell.x, cell.y) - _greed(cell.x + di, cell.y + dj)
				mine = clampf(0.5 + more / (2.0 * apart * apart), LEAST, 1.0 - LEAST)
			poly = _cut(poly, (other - me).normalized(), apart * mine - CRACK)
	var out := PackedVector2Array()
	for k in range(poly.size()):
		var last := out[out.size() - 1] if out.size() > 0 else poly[poly.size() - 1]
		if poly[k].distance_to(last) > SAME:
			out.append(poly[k])
	return out


## Adds one column. `top` and `foot` are heights at its point, `slant` is how much
## its broken top falls per metre along x and z, `lean` how far the top hangs over.
func add(cell: Vector2i, top: float, foot: float, slant: Vector2, lean: Vector2) -> void:
	var ring := outline(cell)
	if ring.size() < 3:
		return
	standing[cell] = [top, foot]
	_column(point(cell.x, cell.y), ring, cell, top, foot, slant, lean)


## Draws a column of outline `ring` round `me`; `cell` picks its tone and its wear.
# gdlint:ignore = function-arguments-number
func _column(
	me: Vector2,
	ring: PackedVector2Array,
	cell: Vector2i,
	top: float,
	foot: float,
	slant: Vector2,
	lean: Vector2
) -> void:
	var id := _chance(cell.x, cell.y, 4)
	var chip := 0.045 + 0.05 * _chance(cell.x, cell.y, 5)
	var rim: Array[Vector3] = []
	var brow: Array[Vector3] = []
	var base: Array[Vector3] = []
	for q in ring:
		var on := me + q
		var y := top + slant.dot(q)
		rim.append(Vector3(on.x + lean.x - q.x * 0.07, y, on.y + lean.y - q.y * 0.07))
		brow.append(Vector3(on.x + lean.x, y - chip, on.y + lean.y))
		base.append(Vector3(on.x, foot, on.y))
	var st := _piece(me)
	var up := Vector3(-slant.x, 1.0, -slant.y).normalized()
	var dish := 0.05 * (_chance(cell.x, cell.y, 6) - 0.5)
	var middle := Vector3(me.x + lean.x, top + dish, me.y + lean.y)
	for k in range(ring.size()):
		var n := (k + 1) % ring.size()
		_tri(st, [middle, rim[k], rim[n]], up, Color(1, id, 0), [0.0, 1.0, 1.0], top)
		var along := ring[n] - ring[k]
		var out := Vector3(along.y, 0.0, -along.x).normalized()
		if out.dot(Vector3(ring[k].x + ring[n].x, 0.0, ring[k].y + ring[n].y)) < 0.0:
			out = -out
		var bevel := (out + Vector3.UP * 0.7).normalized()
		_side(st, [rim[k], rim[n], brow[n], brow[k]], bevel, id, top)
		_side(st, [brow[k], brow[n], base[n], base[k]], out, id, top)
	count += 1


## Where one column takes much more ground than its neighbours, three joints may not meet in
## one corner, and a sliver is left that belongs to nobody: from above, a black hole in the
## rock. This stands a thin column in each one beside a cell of `cells`, a little lower than
## what is round it. Call it when every column stands. Returns how many there were.
func fill_slivers(cells: Array) -> int:
	var seen := {}
	var filled := 0
	for cell: Vector2i in cells:
		var me := point(cell.x, cell.y)
		for q: Vector2 in _ring_of(cell):
			var from := Vector2i(((me + q + q.normalized() * FINE) / FINE).round())
			var sliver := _sliver(from, seen)
			if sliver.size() < 16:
				continue  # hardly wider than a crack
			var hull := Geometry2D.convex_hull(sliver)
			var mid := Vector2.ZERO
			for p in sliver:
				mid += p / sliver.size()
			var beside: Array[Vector2i] = _cells_near(mid).filter(
				func(c: Vector2i) -> bool: return standing.has(c)
			)
			beside.sort_custom(
				func(c: Vector2i, e: Vector2i) -> bool:
					return (
						mid.distance_squared_to(point(c.x, c.y))
						< mid.distance_squared_to(point(e.x, e.y))
					)
			)
			var top := INF
			var foot := INF
			for other in beside.slice(0, 3):  # the ones whose joints did not meet
				top = minf(top, standing[other][0])
				foot = minf(foot, standing[other][1])
			var ring := PackedVector2Array()
			for k in range(hull.size() - 1):  # the last point is the first again
				ring.append((hull[k] - mid) * 1.12)
			if ring.size() > 2:
				_column(mid, ring, cell, top - 0.05, foot, Vector2.ZERO, Vector2.ZERO)
				filled += 1
	return filled


## The patch of ground round `from` that no column covers, on a grid of FINE, or nothing
## where the patch is open ground and not a sliver.
func _sliver(from: Vector2i, seen: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var next: Array[Vector2i] = [from]
	while not next.is_empty():
		var at: Vector2i = next.pop_back()
		if seen.has(at):
			continue
		seen[at] = true
		var p := Vector2(at) * FINE
		if _covered(p):
			continue
		out.append(p)
		if out.size() > 400:
			return PackedVector2Array()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			next.append(at + way)
	return out


## True where a cell of the field lies, whether or not its column stands.
func _covered(p: Vector2) -> bool:
	for cell in _cells_near(p):
		var ring := _ring_of(cell)
		if Geometry2D.is_point_in_polygon(p - point(cell.x, cell.y), ring):
			return true
		for k in range(ring.size()):
			var at := point(cell.x, cell.y)
			var side := Geometry2D.get_closest_point_to_segment(
				p - at, ring[k], ring[(k + 1) % ring.size()]
			)
			if side.distance_to(p - at) < CRACK * 1.6:
				return true
	return false


func _cells_near(p: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var j0 := roundi(p.y / row_h)
	var i0 := roundi(p.x / pitch)
	for j in range(j0 - 2, j0 + 3):
		for i in range(i0 - 2, i0 + 3):
			var at := point(i, j)
			if at != NONE and at.distance_to(p) < pitch * 1.9:
				out.append(Vector2i(i, j))
	return out


func _ring_of(cell: Vector2i) -> PackedVector2Array:
	if not _rings.has(cell):
		_rings[cell] = outline(cell)
	return _rings[cell]


## One loose length of column, broken off square at both ends, round its own middle.
func drum(cell: Vector2i, length: float) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := outline(cell)
	var up := Vector3.UP * length * 0.5
	for k in range(ring.size()):
		var a := Vector3(ring[k].x, 0.0, ring[k].y)
		var q := ring[(k + 1) % ring.size()]
		var c := Vector3(q.x, 0.0, q.y)
		var out := (a + c).normalized()
		_tri(st, [up * 1.06, a + up, c + up], Vector3.UP, Color(1, 0, 0), [0.0, 1.0, 1.0], 0.0)
		_tri(st, [-up, a - up, c - up], Vector3.DOWN, Color(1, 0, 0), [0.0, 1.0, 1.0], 0.0)
		_side(st, [a + up, c + up, c - up, a - up], out, 0.0, 0.0)
	return st


## Hands the finished pieces over: `keep` is called with (mesh, name) for each.
func finish(material: Material, keep: Callable) -> void:
	for key: Vector2i in pieces:
		var st: SurfaceTool = pieces[key]
		st.index()
		var mesh := st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_material(0, material)
		keep.call(mesh, "%d_%d" % [key.x, key.y])


func _piece(at: Vector2) -> SurfaceTool:
	var key := Vector2i(floori(at.x / CHUNK), floori(-at.y / CHUNK))
	if not pieces.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		pieces[key] = st
	return pieces[key]


func _side(st: SurfaceTool, v: Array, n: Vector3, id: float, top: float) -> void:
	var tone := Color(0, id, 0)
	_tri(st, [v[0], v[1], v[2]], n, tone, [0.0, 1.0, 1.0], top)
	_tri(st, [v[0], v[2], v[3]], n, tone, [0.0, 1.0, 0.0], top)


func _tri(st: SurfaceTool, v: Array, n: Vector3, tone: Color, across: Array, top: float) -> void:
	# Godot's front faces wind clockwise as seen from the front.
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for k: int in order:
		st.set_normal(n)
		st.set_color(tone)
		st.set_uv(Vector2(across[k], top))
		st.add_vertex(v[k])


## Keeps the part of a convex outline within `reach` of the origin along `way`.
func _cut(poly: PackedVector2Array, way: Vector2, reach: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(poly.size()):
		var a := poly[k]
		var c := poly[(k + 1) % poly.size()]
		var da := a.dot(way) - reach
		var dc := c.dot(way) - reach
		if da <= 0.0:
			out.append(a)
		if da * dc < 0.0:
			out.append(a.lerp(c, da / (da - dc)))
	return out


## A fixed number from 0 to 1 for a cell; `salt` picks which one.
func _chance(i: int, j: int, salt: int) -> float:
	return float(posmod(hash(Vector3i(i, j, salt * 131)), 10007)) / 10007.0
