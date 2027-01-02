extends RefCounted
## The roofless cathedral of Rathsolas and its round tower (World & Levels tool, not
## shipped; called by rathsolas_field.gd).
##
## References: St Canice's Cathedral, Kilkenny (a long low church of graded lancets with a
## squat crossing tower, and the round tower standing at its elbow, its door well over a
## man's head); the Collegiate Church of Kilmallock, Co. Limerick (a roofless shell whose
## pale dressed windows and processional south door are set in dark rubble walls); the round
## tower of Ardmore, Co. Waterford (squared stones cut to the curve, a batter, a raised
## round-headed door). From them: dressed stone only where a mason was paid for it (corners,
## openings, set-offs, copings), rubble between. The plan, the door and the ruin are ours.
##
## What happened: the star's blast threw one bay of the nave outward; the roof burned and
## fell, and under it the choir still smoulders. Original work.
##
## Local space of the landmark: +Z is plan south. The south wall's face is z = 0. The
## camera stands to the south-east and above, so small dressed work leaves out the faces
## turned from it; walls keep all of theirs, for their shadows.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const TO_CAM := Vector3(0.58, 0.57, 0.58)
const PALE := Color(0.8, 0.75, 0.68, 0.21)
const WORN := Color(0.6, 0.56, 0.52, 0.21)
const WALL := Color(0.33, 0.315, 0.315, 1.0)
const WALL_LOW := Color(0.28, 0.265, 0.27, 1.0)
const CORE := Color(0.25, 0.235, 0.23, 1.0)
const SHADE := Color(0.016, 0.014, 0.02, 0.0)
const CHAR := Color(0.045, 0.038, 0.036, 0.0)
const FLAG := Color(0.36, 0.34, 0.33, 0.21)
const THICK := 1.0
const REVEAL := 0.7
const HALF_LONG := 18.0
const DEEP := 12.0
const TALL := 10.4
const SILL := 3.5
const BUTTRESSES := [-17.3, -12.0, -6.0, 0.0, 6.0, 12.0, 17.3]
const DOOR_X := 3.0
## The south wall's top from west to east; its third bay lies outside.
const SOUTH_EDGE := "-18 9.7 -12 10.4 -8 10.2 -6.4 9.2 -5.1 8.2 -4.5 7.8 -4.46 3 -3.6 1.75 \
-2.2 1.1 -1.2 1.6 -0.75 4.2 -0.3 7.2 0.9 9.4 2.4 10.4 9 10.4 13 9.6 18 8.6"
## The round tower: [radius at its foot, at its eaves], the foot's depth, and its eaves.
const TOWER_R := [2.7, 2.25]
const TOWER_FOOT := -1.5
const TOWER_EAVES := 22.0
## Its door looks toward the close: the angle from plan east round to the south.
const TOWER_DOOR := 1.02

var lm: RefCounted
var st: SurfaceTool
var rng: RandomNumberGenerator


func _init(of: RefCounted) -> void:
	lm = of
	st = lm.get("st")
	rng = lm.get("rng")


static func cathedral(at: RefCounted) -> void:
	var me := new(at)
	me._south_wall()
	me._south_door(Transform3D(Basis(), Vector3(DOOR_X, 0, 0)))
	me._other_walls()
	me._crossing_tower()
	me._nave()
	me._choir_embers()
	me._fallen_bay()


static func round_tower(at: RefCounted) -> void:
	var me := new(at)
	me._tower_shaft()
	me._tower_door()
	me._tower_stair()
	me._tower_cap()
	me._tower_collar()


func _tone(c: Color, spread := 0.13) -> Color:
	var k := rng.randf_range(1.0 - spread, 1.0 + spread)
	return Color(c.r * k, c.g * k, c.b * k, c.a)


## A face in the space of `o`, and the same left out if it is turned from the camera.
func _quad(o: Transform3D, p: Array, col: Color, out: Vector3) -> void:
	KIT.quad(st, o * p[0], o * p[1], o * p[2], o * p[3], col, o.basis * out)


func _face(o: Transform3D, p: Array, col: Color, out: Vector3) -> void:
	if (o.basis * out).dot(TO_CAM) > 0.01:
		_quad(o, p, col, out)


## An upright face that looks along z: from corner `a` to corner `b` at depth z.
static func _upright(a: Vector2, b: Vector2, z: float) -> Array:
	return [Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z)]


## An upright face that looks along x: from `a` to `b`, each a depth and a height.
static func _cheek(x: float, a: Vector2, b: Vector2) -> Array:
	return [Vector3(x, a.y, a.x), Vector3(x, a.y, b.x), Vector3(x, b.y, b.x), Vector3(x, b.y, a.x)]


## A dressed block between two corners, less the faces nobody sees.
func _blk(o: Transform3D, lo: Vector3, hi: Vector3, col: Color) -> void:
	_face(o, _upright(Vector2(lo.x, lo.y), Vector2(hi.x, hi.y), hi.z), col, Vector3.BACK)
	_face(o, _cheek(hi.x, Vector2(lo.z, lo.y), Vector2(hi.z, hi.y)), col, Vector3.RIGHT)
	_face(o, _cheek(lo.x, Vector2(lo.z, lo.y), Vector2(hi.z, hi.y)), col, Vector3.LEFT)
	var lid := [Vector3(lo.x, hi.y, hi.z), hi, Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z)]
	_face(o, lid, col, Vector3.UP)


## A round rod through `pts`, smooth to the light; the side turned away is left out.
func _rod(pts: Array[Vector3], r: float, col: Color, sides := 7) -> void:
	var side := Vector3.ZERO
	var rings: Array[PackedVector3Array] = []
	for i in range(pts.size()):
		var along := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var ring := PackedVector3Array()
		for k in range(sides + 1):
			ring.append(side * cos(TAU * k / sides) + up * sin(TAU * k / sides))
		rings.append(ring)
	for i in range(pts.size() - 1):
		for k in range(sides):
			var out := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			if (out[0] + out[2] as Vector3).dot(TO_CAM) < -0.5:
				continue
			var at := [pts[i], pts[i], pts[i + 1], pts[i + 1]]
			for q in range(4):
				at[q] += out[q] * r
			var flip := ((at[1] - at[0]) as Vector3).cross(at[2] - at[0]).dot(out[0] + out[2]) > 0.0
			for q: int in [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]:
				st.set_normal(out[q])
				st.set_color(col)
				st.add_vertex(at[q])


## A face the embers shine on: `glow` is the light at each corner, 0 to 1.
func _glowing(p: Array, glow: Array, col: Color, out: Vector3) -> void:
	var lit: SurfaceTool = lm.call("_lit")
	var flip := ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(out) > 0.0
	lit.set_normal(out.normalized())
	lit.set_color(col)
	for i: int in [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]:
		lit.set_uv(Vector2(glow[i], 0.0))
		lit.add_vertex(p[i])


## An opening: middle, half width, sill, springing, and how far its point rises over that.
static func _hole(cx: float, half: float, sill: float, spring: float, rise: float) -> Dictionary:
	return {"x": cx, "h": half, "sill": sill, "spring": spring, "rise": rise, "glow": 0.0}


## The same arch struck `e` metres further out from the same two centres.
static func _wider(hole: Dictionary, e: float) -> Dictionary:
	var h: float = hole["h"]
	var r: float = (h * h + hole["rise"] * hole["rise"]) / (2.0 * h)
	var out := hole.duplicate()
	out["h"] = h + e
	out["rise"] = sqrt(maxf((r + e) * (r + e) - (r - h) * (r - h), 0.01))
	return out


## The point at share u of an arch, from its left springing over its point to its right.
static func _on(hole: Dictionary, u: float) -> Vector2:
	var h: float = hole["h"]
	var rise: float = hole["rise"]
	var r := (h * h + rise * rise) / (2.0 * h)
	var full := atan2(rise, r - h)
	var a := full * (1.0 - absf(u * 2.0 - 1.0))
	var x := -h + r - r * cos(a)
	return Vector2(hole["x"] + (x if u <= 0.5 else -x), hole["spring"] + r * sin(a))


## The head of an opening over x.
static func _head(hole: Dictionary, x: float) -> float:
	var h: float = hole["h"]
	var r: float = (h * h + hole["rise"] * hole["rise"]) / (2.0 * h)
	var d := minf(absf(x - hole["x"]), h)
	return hole["spring"] + sqrt(maxf(r * r - (r - h + d) * (r - h + d), 0.0))


## Cut stones round an arch between e0 and e1 outside it, from depth z0 to its face z1, one
## tone to a stone; `span` leaves out what has fallen.
func _ring(
	o: Transform3D,
	hole: Dictionary,
	e: Vector2,
	z: Vector2,
	n: int,
	col: Color,
	span := Vector2(0, 1)
) -> void:
	var inner := _wider(hole, e.x)
	var outer := _wider(hole, e.y)
	for k in range(n):
		var u0 := (k + 0.05) / n
		var u1 := (k + 0.95) / n
		if u0 < span.x or u1 > span.y:
			continue
		var c := _tone(col)
		var p := [_on(inner, u0), _on(inner, u1), _on(outer, u1), _on(outer, u0)]
		var f: Array[Vector3] = []
		var b: Array[Vector3] = []
		for q: Vector2 in p:
			f.append(Vector3(q.x, q.y, z.y))
			b.append(Vector3(q.x, q.y, z.x))
		_face(o, f, c, Vector3.BACK)
		var up := (f[2] + f[3] - f[0] - f[1]).normalized()
		_face(o, [f[0], f[1], b[1], b[0]], c, -up)
		_face(o, [f[3], f[2], b[2], b[3]], c, up)
		_face(o, [f[1], f[2], b[2], b[1]], c, (f[1] - f[0]).normalized())


## Long-and-short work up one side of an opening: `side` -1 is its left jamb.
func _jamb(o: Transform3D, x: float, side: float, y: Vector2, z: Vector2, col := PALE) -> void:
	var n := maxi(1, roundi((y.y - y.x) / 0.44))
	for k in range(n):
		var wide := 0.42 if k % 2 else 0.24
		var lo := Vector3(x, lerpf(y.x, y.y, float(k) / n), z.x)
		var hi := Vector3(x + side * wide, lerpf(y.x, y.y, (k + 1.0) / n) - 0.03, z.y)
		_blk(o, lo.min(hi), lo.max(hi), _tone(col))


## The dressing of a lancet: reveal, sill, surround, hood and what is behind it. `span` is
## the share of its arch that still stands.
func _lancet(o: Transform3D, hole: Dictionary, span := Vector2(0, 1)) -> void:
	var x: float = hole["x"]
	var h: float = hole["h"]
	var y := Vector2(hole["sill"], hole["spring"])
	_ring(o, hole, Vector2(0.0, 0.24), Vector2(-0.1, 0.07), 9, PALE, span)
	_ring(o, hole, Vector2(0.27, 0.4), Vector2(0.0, 0.2), 9, WORN, span)
	_reveal(o, hole, span)
	for s: float in [-1.0, 1.0] if span.y >= 1.0 else [-1.0]:
		_jamb(o, x + s * h, s, y, Vector2(-0.1, 0.07))
		var stop := Vector3(x + s * (h + 0.32), y.y - 0.1, 0.12)
		_blk(o, stop - Vector3(0.1, 0.1, 0.12), stop + Vector3(0.1, 0.1, 0.12), _tone(PALE))
	if span.y < 1.0:
		return
	# The weathered sill throws the rain clear of the wall.
	var s0 := Vector3(x - h - 0.1, y.x + 0.22, -REVEAL)
	var s1 := Vector3(x + h + 0.1, y.x - 0.06, 0.16)
	var lip := [s0, Vector3(s1.x, s0.y, s0.z), s1, Vector3(s0.x, s1.y, s1.z)]
	_face(o, lip, _tone(PALE), Vector3(0, 1, 0.3))
	_blk(o, Vector3(s0.x, s1.y - 0.16, 0), s1, _tone(PALE))


## The depth of an opening, and the room behind: dark, or glowing low down.
func _reveal(o: Transform3D, hole: Dictionary, span: Vector2) -> void:
	var x: float = hole["x"]
	var h: float = hole["h"]
	var y0: float = hole["sill"]
	var y1: float = hole["spring"]
	var glow: float = hole["glow"]
	for s: float in [-1.0, 1.0]:
		if s > 0.0 and span.y < 1.0:
			continue
		var side := _cheek(x + s * h, Vector2(-0.1, y0), Vector2(-REVEAL, y1))
		if glow > 0.0 and (o.basis * Vector3(-s, 0, 0)).dot(TO_CAM) > 0.0:
			for k in range(4):
				side[k] = o * side[k]
			_glowing(side, [glow * 0.6, glow, glow * 0.35, 0.1], WORN, o.basis * Vector3(-s, 0, 0))
		else:
			_face(o, side, WORN, Vector3(-s, 0, 0))
	_ring(o, hole, Vector2(0.0, 0.05), Vector2(-REVEAL, -0.1), 8, WORN, span)
	if span.y < 1.0:
		return
	var at: Array = [0.0, 0.3, 1.0]
	for k in range(2):
		var ya := lerpf(y0, y1 - 0.2, at[k])
		var yb := lerpf(y0, y1 - 0.2, at[k + 1])
		var pane := _upright(Vector2(x - h, ya), Vector2(x + h, yb), -REVEAL)
		if glow > 0.0:
			for q in range(4):
				pane[q] = o * pane[q]
			var heat := [[0.95, 0.5], [0.5, 0.0]]
			var lo: float = glow * heat[k][0]
			var hi: float = glow * heat[k][1]
			_glowing(pane, [lo, lo, hi, hi], Color(0.2, 0.17, 0.17, 1.0), o.basis.z)
		else:
			_quad(o, pane, SHADE, Vector3.BACK)
	for k in range(8):
		var a := _on(hole, k / 8.0)
		var b := _on(hole, (k + 1) / 8.0)
		var fan := [Vector3(a.x, a.y, -REVEAL), Vector3(b.x, b.y, -REVEAL)]
		KIT.tri(st, o * Vector3(x, y1 - 0.2, -REVEAL), o * fan[0], o * fan[1], SHADE, o.basis.z)


## A wall in the plane z = 0 of `o`, THICK deep: `top` is its edge as points from left to
## right (two at one x make a step), cut by `holes`.
func _wall(o: Transform3D, top: Array[Vector2], holes: Array, col: Color, foot := -1.5) -> void:
	for i in range(top.size() - 1):
		var a := top[i]
		var b := top[i + 1]
		if b.x - a.x < 0.005:
			_step(o, a, b, holes)
			continue
		var xs := [a.x, b.x]
		for hole: Dictionary in holes:
			for k in range(11):
				xs.append(clampf(_on(hole, k / 10.0).x, a.x, b.x))
		xs.sort()
		for k in range(xs.size() - 1):
			if xs[k + 1] - xs[k] > 0.004:
				var ya := lerpf(a.y, b.y, (xs[k] - a.x) / (b.x - a.x))
				var yb := lerpf(a.y, b.y, (xs[k + 1] - a.x) / (b.x - a.x))
				_strip(o, Vector2(xs[k], ya), Vector2(xs[k + 1], yb), holes, [col, foot])
		var back := Vector3(0, 0, -THICK)
		var lid := [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0)]
		_quad(o, [lid[0], lid[1], lid[1] + back, lid[0] + back], CORE, Vector3.UP)


func _strip(o: Transform3D, a: Vector2, b: Vector2, holes: Array, how: Array) -> void:
	var low := Vector2(how[1], how[1])
	var mid := (a.x + b.x) * 0.5
	var parts := []
	for hole: Dictionary in holes:
		if absf(mid - hole["x"]) < hole["h"] and hole["sill"] < minf(a.y, b.y):
			parts.append([low, Vector2(hole["sill"], hole["sill"])])
			low = Vector2(_head(hole, a.x), _head(hole, b.x))
	parts.append([low, Vector2(a.y, b.y)])
	for part: Array in parts:
		var lo: Vector2 = part[0]
		var hi: Vector2 = part[1]
		for z: float in [0.0, -THICK]:
			var foot := [Vector3(a.x, lo.x, z), Vector3(b.x, lo.y, z)]
			var head := [Vector3(b.x, hi.y, z), Vector3(a.x, hi.x, z)]
			_quad(o, foot + head, how[0], Vector3.BACK if z == 0.0 else Vector3.FORWARD)


## The broken end of a wall where its top steps, less the openings it passes.
func _step(o: Transform3D, a: Vector2, b: Vector2, holes: Array) -> void:
	var spans := [Vector2(minf(a.y, b.y), maxf(a.y, b.y))]
	for hole: Dictionary in holes:
		if absf(a.x - hole["x"]) < hole["h"] and hole["sill"] < spans[0].y:
			var s: Vector2 = spans[0]
			spans = [Vector2(s.x, hole["sill"]), Vector2(maxf(_head(hole, a.x), s.x), s.y)]
	for s: Vector2 in spans:
		if s.y > s.x:
			var end := _cheek(a.x, Vector2(0, s.x), Vector2(-THICK, s.y))
			_quad(o, end, CORE, Vector3(signf(a.y - b.y), 0, 0))


static func _points(list: String) -> Array[Vector2]:
	var n := list.split_floats(" ", false)
	var out: Array[Vector2] = []
	for k in range(0, n.size(), 2):
		out.append(Vector2(n[k], n[k + 1]))
	return out


## A broken top edge: between the points given it goes up and down by courses, each stone
## ending where it will.
func _ragged(points: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = [points[0]]
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var n := clampi(ceili(maxf(absf(b.y - a.y) / 0.5, (b.x - a.x) / 1.3)), 1, 9)
		for k in range(n):
			var x := lerpf(a.x, b.x, (k + 1.0) / n)
			var y := lerpf(a.y, b.y, (k + 1.0) / n)
			if k < n - 1:
				x += rng.randf_range(-0.3, 0.3) * (b.x - a.x) / n
				y += rng.randf_range(-0.16, 0.16)
			out.append(Vector2(x, out[-1].y))
			out.append(Vector2(x, y))
	return out


## Pale corner stones, long and short by turns, up the edge at (x, z); `turn` -1 when the
## work lies to the right of the edge.
func _quoins(o: Transform3D, x: float, z: float, y: Vector2, turn := 1.0, size := 1.0) -> void:
	var n := maxi(1, roundi((y.y - y.x) / (0.5 * size)))
	for k in range(n):
		var a := (0.5 if k % 2 else 0.28) * size
		var b := (0.28 if k % 2 else 0.5) * size
		var lo := Vector3(x - turn * a, lerpf(y.x, y.y, float(k) / n), z - b)
		var hi := Vector3(x + turn * 0.04, lerpf(y.x, y.y, (k + 1.0) / n) - 0.035, z + 0.04)
		_blk(o, lo.min(hi), lo.max(hi), _tone(PALE))


## A course of dressed stones along x, sloped on top: [y0, y1, how far it stands out].
func _course(o: Transform3D, x0: float, x1: float, how: Vector3, lost := 0.0) -> void:
	var x := x0
	while x < x1 - 0.05:
		var l := minf(rng.randf_range(0.8, 1.35), x1 - x)
		if x1 - x - l < 0.35:
			l = x1 - x
		if rng.randf() >= lost:
			var c := _tone(PALE)
			var f0 := Vector3(x + 0.015, how.x, how.z)
			var f1 := Vector3(x + l - 0.015, lerpf(how.x, how.y, 0.5), how.z)
			_blk(o, Vector3(f0.x, how.x, 0), f1, c)
			var slope := [Vector3(f0.x, f1.y, how.z), f1]
			slope.append_array([Vector3(f1.x, how.y, 0.02), Vector3(f0.x, how.y, 0.02)])
			_face(o, slope, c * Color(1.08, 1.08, 1.08, 1.0), Vector3(0, 1, 0.6))
		x += l


## The battered foot of a wall with its moulded plinth: a pale weathering on the slope.
func _plinth(o: Transform3D, x0: float, x1: float, out := 0.0) -> void:
	var foot := [Vector3(x0, -1.5, out + 0.95), Vector3(x1, -1.5, out + 0.95)]
	foot.append_array([Vector3(x1, 0.95, out + 0.36), Vector3(x0, 0.95, out + 0.36)])
	_face(o, foot, WALL_LOW, Vector3(0, 0.2, 1))
	var x := x0
	while x < x1 - 0.05:
		var l := minf(rng.randf_range(0.7, 1.2), x1 - x)
		if x1 - x - l < 0.3:
			l = x1 - x
		var c := _tone(PALE)
		var at := Transform3D(o.basis, o * Vector3(x, 0, out))
		_blk(at, Vector3(0.012, 0.92, 0.0), Vector3(l - 0.012, 1.1, 0.42), c)
		var slope := [Vector3(0.012, 1.1, 0.42), Vector3(l - 0.012, 1.1, 0.42)]
		slope.append_array([Vector3(l - 0.012, 1.42, 0.02), Vector3(0.012, 1.42, 0.02)])
		_face(at, slope, c * Color(1.06, 1.06, 1.06, 1.0), Vector3(0, 1, 1))
		x += l


## A buttress in stages, each drawn in under a gabled set-off. `stands` is where it ends.
func _buttress(o: Transform3D, x: float, stands: float) -> void:
	var at := Transform3D(o.basis, o * Vector3(x, 0, 0))
	var stages := [[0.68, 1.8, 3.2], [0.58, 1.25, 6.3], [0.48, 0.72, 8.7]]
	var foot := -1.5
	for k in range(3):
		var w: float = stages[k][0]
		var deep: float = stages[k][1]
		var top: float = minf(stages[k][2], stands)
		if top <= foot + 0.3:
			return
		KIT.column(st, at, -w, w, 0.0, deep, foot, top, top, WALL, CORE)
		var y := Vector2(1.45 if k == 0 else foot + 0.55, top)
		if y.y - y.x > 0.4:
			_ashlar(at, w, deep, y)
		if k == 0:
			_plinth(at, -w - 0.05, w + 0.05, deep)
			_plinth(at * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), -deep - 0.1, 0, w)
		if stands < float(stages[k][2]):
			for s in range(5):
				var on := Vector3(rng.randf_range(-w, w), top + 0.05, rng.randf_range(0.1, deep))
				KIT.rubble(st, at * on, Vector3(0.36, 0.3, 0.32), _tone(CORE * 1.4), rng)
			return
		_gablet(at, w + 0.08, deep + 0.1, top, 0.85 - k * 0.1)
		foot = top


## The face of a buttress in courses of dressed stone, one and two to a course, the corner
## stones tailing long and short into the rubble of its side.
func _ashlar(at: Transform3D, w: float, deep: float, y: Vector2) -> void:
	var n := maxi(1, roundi((y.y - y.x) / 0.48))
	for k in range(n):
		var lo := lerpf(y.x, y.y, float(k) / n)
		var hi := lerpf(y.x, y.y, (k + 1.0) / n) - 0.045
		var tail := deep - (0.28 if k % 2 else 0.55)
		var joint := w * rng.randf_range(-0.35, 0.35)
		if k % 2:
			_blk(
				at, Vector3(-w, lo, tail), Vector3(joint - 0.012, hi, deep + 0.04), _tone(PALE, 0.2)
			)
		else:
			joint = -w
		_blk(
			at,
			Vector3(joint + 0.012, lo, tail),
			Vector3(w + 0.04, hi, deep + 0.04),
			_tone(PALE, 0.2)
		)


## The little saddle roof over a set-off, its gable to the front.
func _gablet(at: Transform3D, w: float, deep: float, y: float, rise: float) -> void:
	var c := _tone(PALE, 0.08)
	_blk(at, Vector3(-w, y - 0.02, 0), Vector3(w, y + 0.14, deep), c)
	var eaves := y + 0.14
	var tip := Vector3(0, eaves + rise, deep)
	var foot := [at * Vector3(-w, eaves, deep), at * Vector3(w, eaves, deep)]
	KIT.tri(st, foot[0], foot[1], at * tip, _tone(PALE, 0.08), at.basis.z)
	for s: float in [-1.0, 1.0]:
		var p := [Vector3(s * w, eaves, deep), tip, Vector3(0, tip.y, 0), Vector3(s * w, eaves, 0)]
		_face(at, p, _tone(WORN, 0.08), Vector3(s * rise, w, 0))


func _south_wall() -> void:
	var o := Transform3D()
	var holes := []
	for bay: float in [-15.0, -9.0, 15.0]:
		for k: float in [-1.0, 0.0, 1.0]:
			var high := 6.9 if k == 0.0 else 6.1
			var w := _hole(bay + k * 1.42, 0.5, SILL, high, 1.35)
			w["glow"] = 0.62 if bay > 0.0 and k < 1.0 else 0.0
			holes.append(w)
	for hole: Dictionary in holes:
		_lancet(o, hole)
	var broken := _hole(-4.42, 0.5, SILL, 6.1, 1.35)
	_lancet(o, broken, Vector2(0, 0.46))
	var great := _hole(9.0, 1.75, SILL, 5.9, 2.5)
	_great_window(o, great)
	var door := _hole(DOOR_X, 1.0, -1.5, 2.5, 1.6)
	var edge := _ragged(_points(SOUTH_EDGE))
	_wall(o, edge, holes + [broken, great, door], WALL)
	for k in range(BUTTRESSES.size()):
		_buttress(o, BUTTRESSES[k], 4.7 if k == 2 else 99.0)
	for k in range(BUTTRESSES.size() - 1):
		var x0: float = BUTTRESSES[k] + 0.62
		var x1: float = BUTTRESSES[k + 1] - 0.62
		if k != 3:  # the door has that bay to itself
			_plinth(o, x0, x1)
			_course(o, x0, -4.7 if k == 2 else x1, Vector3(2.95, 3.3, 0.2), 0.06)
	_eaves(edge)


## The course under the lost eaves, where the wall still stands to its full height.
func _eaves(edge: Array[Vector2]) -> void:
	for i in range(edge.size() - 1):
		var y := edge[i].y
		if edge[i + 1].x - edge[i].x > 0.5 and y > 9.9:
			var end := Vector3(edge[i + 1].x, y + 0.02, 0.3)
			_blk(Transform3D(), Vector3(edge[i].x, y - 0.3, -0.2), end, _tone(PALE))


## The choir's great window: two lights and a wheel under one arch. The blast took the
## wheel's east side and the head of the east light.
func _great_window(o: Transform3D, great: Dictionary) -> void:
	var x: float = great["x"]
	var h: float = great["h"]
	var spring: float = great["spring"]
	great["glow"] = 0.8
	_reveal(o, great, Vector2(0, 1))
	_ring(o, great, Vector2(0.0, 0.3), Vector2(-0.1, 0.08), 15, PALE)
	_ring(o, great, Vector2(0.33, 0.5), Vector2(0.0, 0.26), 15, WORN)
	for s: float in [-1.0, 1.0]:
		_jamb(o, x + s * h, s, Vector2(SILL, spring), Vector2(-0.1, 0.08))
		var stop := Vector3(x + s * (h + 0.42), spring - 0.1, 0.13)
		_blk(o, stop - Vector3(0.13, 0.15, 0.13), stop + Vector3(0.13, 0.15, 0.17), _tone(PALE))
	_blk(o, Vector3(x - h - 0.2, SILL - 0.2, -0.3), Vector3(x + h + 0.2, SILL, 0.18), _tone(PALE))
	var z := Vector2(-0.42, -0.14)
	_blk(o, Vector3(x - 0.13, SILL, z.x), Vector3(x + 0.13, spring, z.y), _tone(PALE))
	var bar := Vector2(-0.02, 0.17)
	var left := _hole(x - h * 0.5, h * 0.5 - 0.13, SILL, spring - 0.1, 1.05)
	var right := _hole(x + h * 0.5, h * 0.5 - 0.13, SILL, spring - 0.1, 1.05)
	_ring(o, left, bar, z, 8, PALE)
	_ring(o, right, bar, z, 8, PALE, Vector2(0, 0.4))
	_blk(o, Vector3(x + 0.13, SILL, z.x), Vector3(x + 0.2, spring - 1.2, z.y), _tone(PALE))
	# The wheel: its upper arc whole, of the lower one what the west light carries.
	var wheel := _hole(0.0, 0.42, 0.0, 0.0, 0.42)
	var hub := o * Transform3D(Basis(), Vector3(x, spring + 1.25, 0))
	_ring(hub, wheel, Vector2(0, 0.17), z, 9, PALE, Vector2(0, 0.7))
	hub = hub * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO)
	_ring(hub, wheel, Vector2(0, 0.17), z, 9, PALE, Vector2(0.55, 1))


## The processional door: a gabled front built out from the wall, four orders of shafts and
## arches drawing in to the opening, worn steps before it. `o` is the middle of its sill.
func _south_door(o: Transform3D) -> void:
	var front := 0.8
	var inner := _hole(0.0, 0.95, -1.5, 2.5, 1.6)
	var outer := _wider(inner, 1.0)
	# The masonry of the front, cut by the widest order.
	var wide := 2.3
	var shoulder := 4.5
	var tip := 7.5
	var at := o * Transform3D(Basis(), Vector3(0, 0, front))
	_wall(at, _points("-2.3 4.5 0 7.5 2.3 4.5"), [outer], WALL)
	_face(at, _cheek(wide, Vector2(0, -1.5), Vector2(-front, shoulder)), WALL, Vector3.RIGHT)
	for s: float in [-1.0, 1.0]:
		_gable_coping(at, s, Vector3(wide, shoulder, tip), front)
		_quoins(at, s * wide, 0.0, Vector2(0.0, shoulder - 0.1), s, 0.9)
		_jamb(at, s * 0.24, s, Vector2(5.5, 6.05), Vector2(0.0, 0.1))
	_ring(at, outer, Vector2(0.03, 0.19), Vector2(0.0, 0.2), 17, PALE)
	for k in range(4):
		_order(at, inner, k)
	# A small niche in the gable: whoever stood in it is gone.
	var niche := _hole(0.0, 0.24, 5.5, 6.05, 0.4)
	_ring(at, niche, Vector2(0.0, 0.14), Vector2(0.0, 0.1), 7, PALE)
	_blk(at, Vector3(-0.42, 5.34, 0), Vector3(0.42, 5.5, 0.26), _tone(PALE))
	_face(at, _upright(Vector2(-0.23, 5.5), Vector2(0.23, 6.15), 0.012), SHADE, Vector3.BACK)
	_face(at, _upright(Vector2(-0.12, 6.15), Vector2(0.12, 6.33), 0.012), SHADE, Vector3.BACK)
	for k in range(3):
		var y := 0.1 - 0.13 * k
		var w := 2.2 + 0.32 * k
		for j in range(4):
			var x0 := lerpf(-w, w, j / 4.0)
			var x1 := lerpf(-w, w, (j + 1) / 4.0)
			var lo := Vector3(x0 + 0.01, -1.2, -0.9 if k == 0 else 0.0)
			var hi := Vector3(x1 - 0.01, y + rng.randf() * 0.02, 0.55 + 0.42 * k)
			_blk(at, lo, hi, _tone(PALE if k != 1 else WORN))


## The sloping coping of a gable's side, in stones, with a knob at its foot.
func _gable_coping(at: Transform3D, s: float, size: Vector3, deep: float) -> void:
	var a := Vector3((size.x + 0.14) * s, size.y - 0.18, 0)
	var way := Vector3(0, size.z, 0) - a
	var turn := Basis(Vector3.BACK, atan2(way.y * -s, way.x * -s))
	for k in range(5):
		var o := at * Transform3D(turn, a + way * (k + 0.5) / 5.0)
		var half := way.length() * 0.098
		_blk(o, Vector3(-half, 0, -deep - 0.14), Vector3(half, 0.26, 0.14), _tone(PALE))
	_blk(at, a + Vector3(-0.2, -0.2, -0.3), a + Vector3(0.2, 0.16, 0.2), PALE)


## One order of the door, counted from the outside: its step of jamb and arch, the shaft in
## the angle with its base and capital, and the roll over it. The inner ones catch the light
## of what burns in the nave.
func _order(at: Transform3D, inner: Dictionary, k: int) -> void:
	var deep := 0.34
	var wide := 0.25
	var z := -deep * k
	var hole := _wider(inner, 1.0 - wide * (k + 1))
	var spring: float = inner["spring"]
	var glow: float = [0.0, 0.0, 0.14, 0.34][k]
	var h: float = hole["h"]
	# Depth of the step outside this order, then its own face.
	var step := Vector2(z - deep, z)
	_ring(at, hole, Vector2(wide - 0.02, wide + 0.02), step, 15, WORN)
	_ring(at, hole, Vector2(0.0, wide), Vector2(z - deep - 0.3, z - deep), 15, PALE)
	for s: float in [-1.0, 1.0]:
		var x := s * (h + wide)
		_face(at, _cheek(x, Vector2(step.y, 0), Vector2(step.x, spring)), WORN, Vector3(-s, 0, 0))
		var lo := Vector3(minf(s * h, x), 0, step.x - 0.4)
		_blk(at, lo, Vector3(maxf(s * h, x), spring, step.x), _tone(WORN, 0.05))
		if glow > 0.0 and s < 0.0:
			var warm := _cheek(s * h + 0.006, Vector2(step.x - 0.4, 0), Vector2(step.x, spring))
			for j in range(4):
				warm[j] = at * warm[j]
			_glowing(warm, [glow * 1.5, glow, 0.0, glow * 0.3], WORN, Vector3.RIGHT)
		if k == 3:
			continue
		var foot := Vector3(x - s * 0.13, 0.0, step.x + 0.13)
		_blk(at, foot + Vector3(-0.17, 0, -0.17), foot + Vector3(0.17, 0.3, 0.17), _tone(PALE))
		_rod([at * (foot + Vector3(0, 0.3, 0)), at * (foot + Vector3(0, 0.42, 0))], 0.145, PALE, 8)
		if not (k == 1 and s > 0.0):  # one shaft was robbed long ago
			var ends: Array[Vector3] = [
				foot + Vector3(0, 0.4, 0), foot + Vector3(0, spring - 0.3, 0)
			]
			_rod([at * ends[0], at * ends[1]], 0.09, PALE, 8)
		var cap := foot + Vector3(0, spring - 0.3, 0)
		KIT.prism(st, at, cap, 0.1, 0.19, 0.2, 8, _tone(PALE), PALE)
		_blk(at, cap + Vector3(-0.2, 0.2, -0.2), cap + Vector3(0.2, 0.32, 0.2), _tone(PALE))
	_archivolt(at, _wider(hole, wide - 0.13), step.x + 0.13, k)


## The moulding over an order's shafts: a roll, or a row of dogtooth.
func _archivolt(at: Transform3D, line: Dictionary, z: float, k: int) -> void:
	if k == 3:
		return
	if k != 1:
		var pts: Array[Vector3] = []
		for j in range(15):
			var p := _on(line, j / 14.0)
			pts.append(at * Vector3(p.x, p.y, z))
		_rod(pts, 0.1, PALE, 8)
		return
	var out := Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.25)
	for j in range(19):
		if j in [12, 13]:
			continue
		var p := _on(line, (j + 0.5) / 19.0)
		var o := at * Transform3D(out, Vector3(p.x, p.y, z - 0.08))
		KIT.cone(st, o, Vector3.ZERO, 0.17, 0.21, 4, _tone(PALE, 0.08))


## North wall, both gables: the east one, with its three graded lights, is seen from the
## crater road; the others only past the broken bay and over the walls.
func _other_walls() -> void:
	var north := Transform3D(Basis(), Vector3(0, 0, -DEEP + THICK))
	var holes := []
	for k in range(5):
		holes.append(_hole(-15.0 + 6.0 * k, 0.6, 3.6, 6.6, 1.5))
	var edge := _ragged(_points("-18 10.4 -9 9.2 -4 10 6 10.8 18 10.2"))
	_wall(north, edge, holes, WALL_LOW)
	for k in range(3):
		_ring(north, holes[k], Vector2(0, 0.24), Vector2(-0.2, 0.06), 9, WORN)
	var turned := Basis(Vector3.UP, PI * 0.5)
	var east := Transform3D(turned, Vector3(HALF_LONG, 0, -DEEP * 0.5))
	var lights := []
	for k: float in [-1.0, 0.0, 1.0]:
		lights.append(_hole(k * 2.0, 0.6, 3.0, 8.0 if k == 0.0 else 6.4, 1.6))
	var half := DEEP * 0.5
	_wall(east, _ragged(_points("-6 10.4 -2.6 12.9 -0.3 15 1.4 13.4 6 10.2")), lights, WALL)
	for light: Dictionary in lights:
		_lancet(east, light)
	_plinth(east, -half, half)
	_course(east, -half, half, Vector3(2.5, 2.85, 0.2))
	for s: float in [-1.0, 1.0]:
		_quoins(east, s * half, 0.0, Vector2(1.4, 10.0), s)
		_buttress(east, s * 4.4, 99.0)
	var west := Transform3D(turned, Vector3(-HALF_LONG + THICK, 0, -DEEP * 0.5))
	_wall(west, _ragged(_points("-6 10.6 -2 14 1 13 6 10")), [], WALL)


## The squat tower over the crossing and its battlements, seen from far off.
func _crossing_tower() -> void:
	var half := 4.2
	var head := 19.0
	var edge := _points("-4.2 19 4.2 19")
	for s in range(4):
		var turn := Basis(Vector3.UP, s * PI * 0.5)
		var at := Vector3(5.0, 0, -DEEP * 0.5) + turn * Vector3(0, 0, half)
		var o := Transform3D(turn, at)
		var holes := [_hole(-0.75, 0.5, 13.6, 16.0, 1.0), _hole(0.75, 0.5, 13.6, 16.0, 1.0)]
		_wall(o, edge, holes if s < 2 else [], WALL, 7.5)
		for m in range(5):
			var x := -half + 1.72 * m
			if s == 0 and m == 3:
				continue  # one merlon went with the blast
			var top := head + 0.9
			KIT.column(st, o, x, x + 1.5, -0.6, 0.0, head, top, top, WALL, WORN)
		if s < 2:
			_lancet(o, holes[0])
			_lancet(o, holes[1])
			_quoins(o, half, 0.0, Vector2(9.0, head), 1.0, 1.2)
			_course(o, -half, half, Vector3(12.6, 13.0, 0.22))


## A stump of the nave's arcade: a round pier with four shafts on a moulded base.
func _pier(at: Vector3, high: float) -> void:
	var xf := Transform3D(Basis(), at)
	_blk(xf, Vector3(-0.85, -0.3, -0.85), Vector3(0.85, 0.22, 0.85), _tone(WORN))
	KIT.prism(st, xf, Vector3(0, 0.22, 0), 0.8, 0.62, 0.26, 12, PALE, PALE)
	var y := 0.48
	while y < high:
		var top := minf(y + 0.55, high)
		var c := _tone(PALE)
		KIT.prism(st, xf, Vector3(0, y, 0), 0.52, 0.52, top - y - 0.015, 12, c, CORE)
		for k in range(4):
			var a := TAU * k / 4.0
			var p := at + Vector3(cos(a) * 0.55, y, sin(a) * 0.55)
			if top < high or k % 2:
				_rod([p, p + Vector3(0, top - y - 0.015, 0)], 0.13, c, 6)
		y = top


## What is seen through the gap: flags, piers of the arcade, a fallen rib, burned roof.
func _nave() -> void:
	for i in range(18):
		for j in range(10):
			if rng.randf() < 0.08:
				continue
			var x := -13.0 + i * 1.05 + (0.4 if j % 2 else 0.0)
			var z := -1.15 - j
			var p: Array[Vector3] = []
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				p.append(_ground(x + c.x * 1.02, z - c.y * 0.97, 0.06))
			KIT.quad(st, p[0], p[1], p[2], p[3], _tone(FLAG, 0.25), Vector3.UP)
	_pier(_ground(-8.5, -4.9), 3.9)
	_pier(_ground(-5.0, -4.9), 1.5)
	_pier(_ground(-10.6, -8.4), 2.6)
	# A vault rib came down whole and broke in three across the stump.
	var from := _ground(-3.6, -2.4, 0.25)
	var over := _ground(-7.4, -4.0, 3.0)
	for k in range(3):
		var pts: Array[Vector3] = []
		for j in range(5):
			var u := (k + j * 0.23) / 3.0
			var p := from.lerp(over, u)
			p.y += sin(u * PI) * 0.75 - 0.22 * k * (1.0 - j * 0.15)
			pts.append(p)
		_rod(pts, 0.2, _tone(PALE), 7)
		for i in range(pts.size()):
			pts[i] += Vector3(0.1, -0.06, 0.2)
		_rod(pts, 0.1, _tone(WORN), 5)
	for k in range(7):
		var a := _ground(rng.randf_range(-12, -7), rng.randf_range(-9.5, -6), 0.25)
		var b := a + Vector3(rng.randf_range(1.5, 3.6), rng.randf_range(0.0, 1.3), 0)
		b.z += rng.randf_range(-1.5, 1.5)
		KIT.beam(st, a, b, 0.24, CHAR)
	for k in range(16):
		var r := rng.randf_range(0.2, 0.5)
		var p := _ground(rng.randf_range(-9, -1.5), rng.randf_range(-3.8, -1.3), r * 0.35)
		KIT.rubble(st, p, Vector3(r, r * 0.7, r), _tone(WORN), rng)


func _ground(x: float, z: float, h := 0.0) -> Vector3:
	return lm.call("gp", x, -z, h)


## What still burns: coals under the fallen roof, and their light on the flags by the door.
func _choir_embers() -> void:
	var fire: SurfaceTool = lm.call("_fire")
	for spot: Array in [[DOOR_X - 2.5, -3.0, 1.0], [-9.0, -7.0, 0.8]]:
		var at := _ground(spot[0], spot[1])
		for s in range(4):
			var q := Basis(Vector3.UP, s * PI * 0.5)
			var p := [Vector3(0, 0.08, 0), Vector3(1.7, 0.08, 0), Vector3(1.7, 0.08, 1.7)]
			p.append(Vector3(0, 0.08, 1.7))
			for j in range(4):
				p[j] = at + q * p[j]
			_glowing(p, [spot[2], 0.0, 0.0, 0.0], FLAG, Vector3.UP)
		for k in range(12):
			var turn := rng.randf() * TAU
			var off := Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(0.0, 0.8)
			var c := Color(1.0, rng.randf_range(0.3, 0.5), 0.1, 0.0)
			var size := Vector3(0.16, 0.09, 0.13) * rng.randf_range(0.7, 1.3)
			KIT.rock(fire, at + off + Vector3(0, 0.12, 0), size, c, rng)
			KIT.rock(st, at + off * 1.25 + Vector3(0, 0.13, 0), size * 1.4, CHAR, rng)
		for k in range(4):
			var turn := k * 1.5 + 0.3
			var out := Vector3(cos(turn), 0, sin(turn)) * 1.3
			out.y = 0.12
			KIT.beam(st, at + out, at + Vector3(out.x * -0.3, 0.55, out.z * -0.3), 0.19, CHAR)


## How high the heap lies at (x, z): thrown out of the gap, steep at the wall.
static func _heap(x: float, z: float) -> float:
	var u := (x + 2.7 - z * 0.12) / (2.5 + z * 0.2)
	var v := z / 5.4
	return 1.9 * maxf(1.0 - u * u, 0.0) * pow(maxf(1.0 - v, 0.0), 1.35)


func _fallen_bay() -> void:
	# Mortar and core under the stones.
	var n := 9
	for i in range(n):
		for j in range(n):
			var p: Array[Vector3] = []
			var any := 0.0
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x := lerpf(-6.3, 1.4, float(i + c.x) / n)
				var z := lerpf(-0.6, 5.4, float(j + c.y) / n)
				var h := _heap(x, maxf(z, 0.0))
				any += h
				p.append(_ground(x, z, h - 0.06))
			if any > 0.05:
				KIT.tri(st, p[0], p[1], p[2], _tone(WALL_LOW * 0.5, 0.2), Vector3.UP)
				KIT.tri(st, p[0], p[2], p[3], _tone(WALL_LOW * 0.5, 0.2), Vector3.UP)
	var laid: Array[Vector3] = []
	for k in range(420):
		var z := pow(rng.randf(), 0.8) * 5.6
		var x := -2.7 + z * 0.12 + rng.randf_range(-1.0, 1.0) * (2.4 + z * 0.22)
		var r := rng.randf_range(0.2, 0.36) + 0.34 * pow(rng.randf(), 4.0)
		var near := func(q: Vector3) -> bool:
			return Vector2(q.x - x, q.y - z).length() < (q.z + r) * 0.72
		if not _clear(x, z, r) or laid.any(near):
			continue
		laid.append(Vector3(x, z, r))
		var col := PALE if laid.size() % 3 == 0 else CORE.lerp(WALL, rng.randf())
		col *= 0.72  # darker than the wall, so the graves before it stand out
		col.a = 1.0
		var size := Vector3(r * 1.25, r * 0.85, r)
		KIT.rubble(st, _ground(x, z, _heap(x, z) + r * 0.22), size, col, rng)
	_thrown_arch()


## Whether a stone of radius r at (x, z) keeps off the floor he walks on.
func _clear(x: float, z: float, r: float) -> bool:
	var at: Vector2 = lm.get("origin")
	var b: Object = lm.get("b")
	return float(b.call("field_at", b.get("sd_walk"), at.x + x, at.y - z)) > 0.5 + r


## The head of the lost window: a length of its arch still in one piece on the heap.
func _thrown_arch() -> void:
	var lie := Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, -1.3) * Basis(Vector3.BACK, 0.9)
	var o := Transform3D(lie, _ground(-2.5, 2.9, 1.2))
	var arch := _hole(0.0, 0.62, -1.0, -0.1, 1.5)
	_ring(o, arch, Vector2(0.0, 0.34), Vector2(-0.3, 0.1), 9, PALE, Vector2(0, 0.62))
	_ring(o, arch, Vector2(0.34, 0.47), Vector2(-0.2, 0.2), 9, WORN, Vector2(0, 0.5))


static func _radius(y: float) -> float:
	return lerpf(TOWER_R[0], TOWER_R[1], (y - TOWER_FOOT) / (TOWER_EAVES - TOWER_FOOT))


static func _polar(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)


## Courses of big squared stones, each cut to the curve, over a dark core; only the half of
## it that is ever seen has its stones. The door is a real hole.
func _tower_shaft() -> void:
	var core := Color(0.13, 0.12, 0.12, 0.0)
	var gap := 0.5 / 2.55  # half the door's width as an angle
	var steps := 24
	for k in range(steps):
		var a0 := TOWER_DOOR + gap + (TAU - gap * 2.0) * k / steps
		var a1 := TOWER_DOOR + gap + (TAU - gap * 2.0) * (k + 1) / steps
		_core(a0, a1, Vector2(TOWER_FOOT, TOWER_EAVES), core)
	_core(TOWER_DOOR - gap, TOWER_DOOR + gap, Vector2(TOWER_FOOT, 2.9), core)
	_core(TOWER_DOOR - gap, TOWER_DOOR + gap, Vector2(4.9, TOWER_EAVES), core)
	var y := TOWER_FOOT + 1.0
	while y < TOWER_EAVES - 0.1:
		var high := minf(rng.randf_range(0.46, 0.66), TOWER_EAVES - y)
		if TOWER_EAVES - y - high < 0.3:
			high = TOWER_EAVES - y
		var a := PI * 0.25 - 1.75 - rng.randf() * 0.3
		while a < PI * 0.25 + 1.75:
			var wide := rng.randf_range(0.24, 0.46)
			_curved(a, a + wide, Vector2(y, y + high), gap)
			a += wide
		y += high


func _core(a0: float, a1: float, y: Vector2, col: Color) -> void:
	var r0 := _radius(y.x) - 0.06
	var r1 := _radius(y.y) - 0.06
	var p := [_polar(a0, r0, y.x), _polar(a1, r0, y.x), _polar(a1, r1, y.y), _polar(a0, r1, y.y)]
	_quad(Transform3D(), p, col, _polar((a0 + a1) * 0.5, 1.0, 0.0))


## One stone of the shaft between two angles, stopped at the door.
func _curved(a0: float, a1: float, y: Vector2, gap: float) -> void:
	if y.y > 2.9 and y.x < 4.75:
		if a0 < TOWER_DOOR and a1 > TOWER_DOOR - gap:
			a1 = TOWER_DOOR - gap
		elif a0 >= TOWER_DOOR and a0 < TOWER_DOOR + gap:
			a0 = TOWER_DOOR + gap
		if a1 - a0 < 0.03:
			return
	var shade := rng.randf()
	var tint := 1.32 if shade > 0.86 else (0.7 if shade < 0.16 else 1.0)
	var col := _tone(Color(0.47 * tint, 0.44 * tint, 0.42 * tint, 0.21), 0.1)
	var out := rng.randf_range(0.0, 0.035)
	a0 += 0.008
	a1 -= 0.008
	var y0 := y.x + 0.012
	var y1 := y.y - 0.012
	for k in range(2):
		var b0 := lerpf(a0, a1, k * 0.5)
		var b1 := lerpf(a0, a1, k * 0.5 + 0.5)
		var r := Vector2(_radius(y0), _radius(y1)) + Vector2(out, out)
		var p := [
			_polar(b0, r.x, y0), _polar(b1, r.x, y0), _polar(b1, r.y, y1), _polar(b0, r.y, y1)
		]
		var face := _polar((b0 + b1) * 0.5, 1.0, 0.0)
		_quad(Transform3D(), p, col, face)
		var back := face * 0.1
		var lid := [p[3], p[2], p[2] - back, p[3] - back]
		_quad(Transform3D(), lid, col * Color(1.15, 1.15, 1.15, 1.0), Vector3.UP)


## The frame of a thing on the shaft: its z looks out from the wall at angle a.
func _on_tower(a: float, y: float) -> Transform3D:
	var out := Vector3(cos(a), 0, sin(a))
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), out * _radius(y))


## The raised door: a round head on inclined jambs, pale, standing a little proud.
func _tower_door() -> void:
	var o := _on_tower(TOWER_DOOR, 3.6)
	var hole := _hole(0.0, 0.42, 2.95, 4.25, 0.43)
	var z := Vector2(-0.75, 0.1)
	_ring(o, hole, Vector2(0.0, 0.3), z, 7, PALE)
	_ring(o, hole, Vector2(0.33, 0.45), Vector2(-0.1, 0.17), 7, WORN)
	for s: float in [-1.0, 1.0]:
		_jamb(o, s * 0.42, s, Vector2(2.95, 4.25), z)
	_blk(o, Vector3(-0.8, 2.68, -0.75), Vector3(0.8, 2.95, 0.2), _tone(PALE))
	_quad(o, _upright(Vector2(-0.6, 2.9), Vector2(0.6, 4.8), -0.72), SHADE, Vector3.BACK)


## Sockets of the lost wooden stair, rising round the wall to the door; the stubs of two
## joists and the landing's brackets are still in theirs.
func _tower_stair() -> void:
	for k in range(4):
		_socket(TOWER_DOOR - 0.5 - 0.27 * k, 2.3 - 0.42 * k, 0.6 if k == 1 else 0.0)
	_socket(TOWER_DOOR - 0.14, 2.35, 0.0)
	_socket(TOWER_DOOR + 0.2, 2.35, 0.8)


func _socket(a: float, y: float, stub: float) -> void:
	var o := _on_tower(a, y)
	_blk(o, Vector3(-0.24, y + 0.1, -0.1), Vector3(0.24, y + 0.3, 0.07), _tone(PALE))
	_quad(o, _upright(Vector2(-0.12, y - 0.13), Vector2(0.12, y + 0.1), 0.042), SHADE, Vector3.BACK)
	if stub > 0.0:
		KIT.beam(st, o * Vector3(0, y, -0.1), o * Vector3(0.04, y - 0.05, stub), 0.2, CHAR)


## The cap of corbelled stone, a stone's width over its eaves.
func _tower_cap() -> void:
	var rows := 9
	for k in range(rows):
		var y0 := TOWER_EAVES + 3.55 * k / rows
		var r0 := lerpf(2.45, 0.1, float(k) / rows)
		var r1 := lerpf(2.45, 0.1, (k + 1.0) / rows) + 0.05
		var tone := _tone(Color(0.36, 0.34, 0.34, 0.21), 0.14)
		KIT.prism(st, Transform3D(), Vector3(0, y0, 0), r0, r1, 3.55 / rows, 20, tone, tone)
	var eaves := Vector3(0, TOWER_EAVES - 0.16, 0)
	KIT.prism(st, Transform3D(), eaves, 2.36, 2.5, 0.17, 20, WORN, WORN)


## Stones fallen from the landing and the cornice lie against the foot in a collar, thick
## below the door and thin round the sides.
func _tower_collar() -> void:
	for k in range(50):
		var a := TOWER_DOOR - 0.1 + rng.randfn(0.0, 0.75)
		var near := exp(-pow((a - TOWER_DOOR) * 0.9, 2.0))
		var out := pow(rng.randf(), 1.4) * (0.5 + 1.3 * near)
		var r := rng.randf_range(0.18, 0.34) + 0.2 * rng.randf() * out
		var p := _polar(a, 2.75 + out, 0.0)
		if not _clear(p.x, p.z, r):
			continue
		var high := maxf(0.75 * near * (1.0 - out / 1.9), 0.0) * rng.randf_range(0.4, 1.0)
		var col := PALE if rng.randf() < 0.25 else Color(0.47, 0.44, 0.42, 1.0)
		col.a = 1.0
		var at := _ground(p.x, p.z, high + r * 0.25)
		KIT.rubble(st, at, Vector3(r * 1.2, r * 0.85, r), col, rng)
