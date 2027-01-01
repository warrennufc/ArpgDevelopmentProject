extends RefCounted
## The Queen's lamp trees and the dawn terrace (World & Levels tool, not shipped; called
## by rath_landmarks.gd). Her smiths made the trees to carry emberlight: three bars of
## bronze twisted into a trunk like a torc, roots that grip the kerb, boughs hung with
## beaten leaves and pear-shaped glass.
##
## References: the twisted gold torcs of Bronze Age Ireland, the silver branch that
## hangs with fruit in the old voyage tales, turned stone balusters, and the ogham
## pillar stones of Munster, cut along one edge. Original work.
##
## All is written in the space of the landmark: y = 0 is its ground. Colour alpha 0 is a
## bare face in city_stone.gdshader, 0.25 one dressed stone.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const BRONZE := Color(0.2, 0.15, 0.085, 0.0)
const RUBBED := Color(0.5, 0.37, 0.17, 0.0)
const TARNISH := Color(0.2, 0.27, 0.26, 0.0)
const LEAF := Color(0.36, 0.29, 0.15, 0.0)
const GILT := Color(0.62, 0.48, 0.2, 0.0)
const DRESSED := Color(0.47, 0.45, 0.42, 0.25)
const WORN := Color(0.56, 0.54, 0.5, 0.25)
const EARTH := Color(0.085, 0.07, 0.06, 0.0)
const THORN := Color(0.13, 0.095, 0.08, 0.0)
## The light still in a glass fruit (star_glass.gdshader), and a dead one.
const SPARK := Color(0.955, 0.0, 0.0, 1.0)
const DEAD := Color(0.3, 0.0, 0.0, 0.9)
## What the night the star broke did to a tree.
const WHOLE := 0
const GROWN_THROUGH := 1
const BOUGH_DOWN := 2
const SHORN := 3
const CROTCH := 1.85
## The pillar's ogham, groups of strokes from the foot up: [count, side], side -1 and 1
## to one flank, 0 level across the edge, 2 slanting across it.
## It spells SLIGHE, "road" (PROPOSED for Story).
const OGHAM := [[4, 1], [2, 1], [5, 0], [2, 2], [1, -1], [4, 0]]

var st: SurfaceTool
var glass: SurfaceTool
var rng: RandomNumberGenerator
var kept := 1.0


func _init(stone: SurfaceTool, star_glass: SurfaceTool, dice: RandomNumberGenerator) -> void:
	st = stone
	glass = star_glass
	rng = dice


# --- shapes -------------------------------------------------------------------


## A round bar through `pts`, its radius going from r0 to r1, smooth to the light.
## What looks up is tarnished, what the hand or the weather rubs is bright.
func bar(pts: Array[Vector3], r0: float, r1: float, sides: int, col: Color) -> void:
	var side := Vector3.ZERO
	var rings: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	for i in range(pts.size()):
		var along := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		along = along.normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var r := lerpf(r0, r1, float(i) / (pts.size() - 1))
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for k in range(sides + 1):
			var o := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append(pts[i] + o * r)
			out.append(o)
		rings.append(ring)
		outs.append(out)
	for i in range(pts.size() - 1):
		for k in range(sides):
			_smooth(
				[rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]],
				[outs[i][k], outs[i][k + 1], outs[i + 1][k + 1], outs[i + 1][k]],
				col
			)
	var last := pts.size() - 1
	for k in range(sides):
		var tip := pts[last] + (pts[last] - pts[last - 1]).normalized() * r1 * 0.5
		KIT.tri(st, rings[last][k], rings[last][k + 1], tip, col, pts[last] - pts[last - 1])


func _smooth(at: Array, out: Array, col: Color) -> void:
	var flip := ((at[1] - at[0]) as Vector3).cross(at[2] - at[0]).dot(out[0] + out[2]) > 0.0
	for k: int in [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]:
		var n: Vector3 = out[k]
		st.set_normal(n.normalized())
		var c := col.lerp(TARNISH, 0.55 * smoothstep(0.35, 0.95, n.y)) if col.a < 0.1 else col
		st.set_color(c)
		st.add_vertex(at[k])


## A lathe-turned body round the local Y of `o`: [radius, height] from foot to head.
func turned(tool: SurfaceTool, o: Transform3D, prof: Array, col: Color, sides := 8) -> void:
	for k in range(prof.size() - 1):
		var slant := Vector2(prof[k + 1][1] - prof[k][1], prof[k][0] - prof[k + 1][0]).normalized()
		for i in range(sides):
			var at: Array[Vector3] = []
			var out: Array[Vector3] = []
			for q: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var d := Vector3(cos(TAU * q[0] / sides), 0.0, sin(TAU * q[0] / sides))
				at.append(o * (d * prof[q[1]][0] + Vector3.UP * prof[q[1]][1]))
				out.append((o.basis * (d * slant.x + Vector3.UP * slant.y)).normalized())
			for j: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(out[j])
				tool.set_color(col)
				tool.add_vertex(at[j])


## A beaten leaf from `at` along `dir`, folded down its rib, seen from both sides.
func leaf(at: Vector3, dir: Vector3, length: float, col: Color) -> void:
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	side = (side if side.length_squared() > 0.01 else Vector3.RIGHT).normalized()
	side = side.rotated(dir, rng.randf_range(-0.8, 0.8))
	var up := side.cross(dir)
	var tip := at + dir * length
	var rib := at + dir * length * 0.4 - up * length * 0.1
	for s: float in [-1.0, 1.0]:
		var edge := at + dir * length * 0.45 + side * s * length * 0.3 + up * length * 0.04
		for face: float in [1.0, -1.0]:
			var c := col if face > 0.0 else Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.0)
			KIT.tri(st, at, edge, rib, c, up * face)
			KIT.tri(st, rib, edge, tip, c, up * face)


## Points of a curve from a to d, drawn toward b and then c.
static func curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(n + 1):
		out.append(a.bezier_interpolate(b, c, d, float(i) / n))
	return out


# --- the lamp trees -----------------------------------------------------------


## One of her trees, by what the star did to it. It keeps inside 1.9 m of its foot, and
## above his head outside the kerb. `full` is the share of its leaves and fruit it kept.
func tree(how: int, full: float) -> void:
	kept = full
	var kerb := [[0.8, -0.3], [0.8, 0.16], [0.75, 0.2], [0.62, 0.21], [0.6, 0.15]]
	turned(st, Transform3D(Basis(), Vector3.ZERO), kerb, WORN, 12)
	KIT.prism(st, Transform3D(), Vector3(0, 0.0, 0), 0.62, 0.3, 0.24, 12, EARTH, EARTH)
	var lean := Vector3(rng.randf_range(-0.14, 0.14), 0.0, rng.randf_range(-0.14, 0.14))
	var start := rng.randf() * TAU
	for k in range(6):  # roots, over the earth and the kerb's lip
		var out := Vector3.RIGHT.rotated(Vector3.UP, start + TAU * k / 6.0 + rng.randf() * 0.4)
		var foot := out * rng.randf_range(0.66, 0.76) + Vector3(0, 0.2, 0)
		bar(
			curve(
				Vector3(0, 0.62, 0) + out * 0.1, out * 0.16, out * 0.42 + Vector3.UP * 0.42, foot, 5
			),
			0.085,
			0.03,
			5,
			BRONZE
		)
	for s in range(3):  # the trunk: three bars twisted together
		var pts: Array[Vector3] = []
		for k in range(13):
			var u := k / 12.0
			var a := start + TAU * s / 3.0 + u * TAU * 0.9
			var r := lerpf(0.13, 0.085, u)
			pts.append(Vector3(cos(a) * r, lerpf(0.2, CROTCH + 0.06, u), sin(a) * r) + lean * u)
		bar(pts, 0.12, 0.085, 6, BRONZE)
	for y: float in [0.72, CROTCH - 0.12]:  # the collars that hold them
		var ring := Transform3D(Basis(), lean * (y / CROTCH) + Vector3(0, y, 0))
		var wide := lerpf(0.27, 0.19, y / CROTCH)
		var prof := [[wide - 0.05, -0.05], [wide, -0.03], [wide, 0.03], [wide - 0.05, 0.05]]
		turned(st, ring, prof, RUBBED, 10)
	var crotch := Vector3(0, CROTCH, 0) + lean
	for k in range(7):
		var yaw := start + TAU * k / 7.0 + rng.randf_range(-0.18, 0.18)
		var out := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		if how == SHORN and k in [1, 2, 3]:
			_stump(crotch, out)
		elif how == BOUGH_DOWN and k == 2:
			_hanging_bough(crotch, out)
		else:
			_bough(crotch, out, rng.randf_range(0.85, 1.0), k % 2 == 0)
	# The leader: one bough straight up, so the crown is round and not a bowl.
	if how != SHORN:
		_bough(crotch, lean.normalized() * 0.35, 0.8, true)
	if how == GROWN_THROUGH:
		_star_glass(start)


## A bough that climbs out of the crotch and bows at its end under its fruit.
func _bough(from: Vector3, out: Vector3, size: float, high: bool) -> void:
	var rise := rng.randf_range(1.2, 1.4) if high else rng.randf_range(0.98, 1.1)
	var top := from + out * 1.05 * size + Vector3(0, rise * size, 0)
	var end := from + out * 1.55 * size + Vector3(0, (rise - 0.28) * size, 0)
	var line := curve(from, from + out * 0.12 + Vector3(0, rise * 0.6, 0), top, end, 7)
	bar(line, 0.07, 0.022, 5, BRONZE)
	_fruit(line[7])
	for j in range(3):
		var at: Vector3 = line[3 + j]
		var turn := (1.0 if j % 2 else -1.0) * rng.randf_range(0.6, 1.1)
		var dir := (line[4 + j] - at).normalized().rotated(Vector3.UP, turn)
		var l := rng.randf_range(0.4, 0.6) * size
		var tip := at + dir * l + Vector3(0, -0.02, 0)
		var twig := curve(at, at + dir * l * 0.4 + Vector3(0, 0.14, 0), tip, tip, 3)
		bar(twig, 0.028, 0.014, 4, BRONZE)
		if rng.randf() < 0.55 * kept:
			_fruit(tip)
		_leaves(twig, 6)
	_leaves(line.slice(3), 9)


func _leaves(line: Array[Vector3], count: int) -> void:
	for k in range(count):
		if rng.randf() > 0.86 * kept:
			continue  # shaken loose that night
		var i := rng.randi_range(0, line.size() - 2)
		var at: Vector3 = line[i].lerp(line[i + 1], rng.randf())
		var dir := (line[i + 1] - line[i]).normalized() * 0.5
		dir += Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 0.9
		dir.y += rng.randf_range(-0.35, 0.5)
		var shine := rng.randf()
		var col := GILT if shine > 0.86 else LEAF.lerp(TARNISH, shine * 0.8)
		leaf(at, dir, rng.randf_range(0.2, 0.3), col)


## A pear of glass on a short wire, capped with bronze. Most still hold a spark.
func _fruit(at: Vector3) -> void:
	var drop := rng.randf_range(0.04, 0.12)
	var o := Transform3D(Basis(), at - Vector3(0, drop + 0.34, 0))
	KIT.beam(st, at, at - Vector3(0, drop, 0), 0.02, BRONZE)
	turned(st, o, [[0.065, 0.28], [0.06, 0.33], [0.0, 0.36]], RUBBED, 7)
	if rng.randf() < 0.12:
		return  # the cap is all that is left
	var pear := [[0.0, 0.0], [0.09, 0.03], [0.125, 0.1], [0.105, 0.19], [0.055, 0.3]]
	turned(glass, o, pear, SPARK if rng.randf() < 0.72 else DEAD, 8)


## Where a bough was torn off: a stump split into splinters of bronze.
func _stump(from: Vector3, out: Vector3) -> void:
	var l := rng.randf_range(0.3, 0.55)
	var end := from + out * l * 0.7 + Vector3(0, l, 0)
	bar(curve(from, from + out * 0.1 + Vector3(0, 0.25, 0), end, end, 3), 0.075, 0.055, 5, BRONZE)
	for k in range(3):
		var go := (end - from).normalized() + Vector3.RIGHT.rotated(Vector3.UP, k * 2.1) * 0.4
		bar([end - go * 0.05, end + go * rng.randf_range(0.1, 0.22)], 0.035, 0.008, 4, RUBBED)


## A bough half broken off: it hangs by its bark of bronze with its end on the kerb.
func _hanging_bough(from: Vector3, out: Vector3) -> void:
	var knee := from + out * 0.34 + Vector3(0, 0.5, 0)
	var foot := out * 0.64 + Vector3(0, 0.23, 0)
	bar(curve(from, from + Vector3(0, 0.4, 0), knee, knee, 4), 0.075, 0.06, 5, BRONZE)
	var fall := curve(knee, knee + out * 0.3, foot + Vector3(0, 0.7, 0) + out * 0.05, foot, 6)
	bar(fall, 0.05, 0.02, 5, BRONZE)
	_leaves(fall, 12)
	for k in [3, 4, 5]:
		var go := out.rotated(Vector3.UP, 1.2 if k % 2 else -1.2)
		var at: Vector3 = fall[k]
		bar([at, at + go * 0.13 + Vector3(0, -0.05, 0), at + go * 0.2], 0.022, 0.012, 4, BRONZE)


## Star-glass come up through the kerb and grown along the trunk into the crown.
func _star_glass(start: float) -> void:
	for k in range(9):
		var out := Vector3.RIGHT.rotated(Vector3.UP, start + 0.5 + k * 0.36)
		var l := rng.randf_range(0.5, 1.1) if k % 3 else rng.randf_range(1.5, 2.1)
		var dir := out * rng.randf_range(0.08, 0.2) + Vector3.UP
		var vein := Color(rng.randf_range(0.5, 1.0), 0.0, 0.0, 1.0)
		KIT.crystal(glass, out * 0.34 + Vector3(0, 0.1, 0), dir, l, 0.1 + l * 0.055, vein, k * 1.3)


## Leaves and broken glass thrown down round a tree, flat on the flags: he walks over
## them. `floor_at` gives the ground at a local (x, z).
func litter(floor_at: Callable, near: float, far: float, count: int) -> void:
	for k in range(count):
		var at := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(near, far)
		at.y = float(floor_at.call(at.x, at.z)) + 0.03
		if k % 5 == 0:
			var a := at + Vector3(rng.randf_range(0.05, 0.12), 0.0, 0.02)
			var c := at + Vector3(0.02, 0.0, rng.randf_range(0.05, 0.14))
			KIT.tri(glass, at, a, c, DEAD, Vector3.UP)
			continue
		var go := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var shine := rng.randf()
		leaf(at, go, rng.randf_range(0.18, 0.28), LEAF.lerp(TARNISH, shine * 0.9))


## A raised bed along local X: a dressed kerb, dead roses, and the bronze frame they
## were trained on. `high` is the most it may rise here.
func rose_bed(o: Transform3D, length: float, high: float) -> void:
	var half := length * 0.5
	for z: float in [-0.55, 0.55]:
		var x := -half
		while x < half - 0.2:
			var l := minf(rng.randf_range(0.5, 0.8), half - x)
			var c := Vector3(
				x + l * 0.5, 0.1 + rng.randf() * 0.04, z + rng.randf_range(-0.03, 0.03)
			)
			if rng.randf() > 0.1:
				KIT.box(st, o, c, Vector3(l - 0.03, 0.55, 0.22), _tone(DRESSED))
			x += l
	for x: float in [-half, half]:
		KIT.box(st, o, Vector3(x, 0.14, 0), Vector3(0.26, 0.62, 1.32), _tone(WORN))
	KIT.box(st, o, Vector3(0, 0.05, 0), Vector3(length - 0.2, 0.4, 0.95), EARTH)
	var apex := Vector3(rng.randf_range(-0.1, 0.1), minf(high, 1.9), 0.0)
	if high > 1.0:
		for k in range(4):
			var foot := Vector3(0.36 if k in [0, 3] else -0.36, 0.2, 0.36 if k < 2 else -0.36)
			bar([o * foot, o * foot.lerp(apex, 0.5), o * apex], 0.028, 0.02, 4, BRONZE)
		turned(
			st, o * Transform3D(Basis(), apex), [[0.03, -0.05], [0.08, 0.04], [0.0, 0.15]], RUBBED
		)
	for k in range(int(length * 5.0)):
		var at := Vector3(
			rng.randf_range(-half + 0.2, half - 0.2), 0.22, rng.randf_range(-0.3, 0.3)
		)
		var tall := minf(rng.randf_range(0.5, 1.2), high - 0.3)
		if tall < 0.25:
			continue
		var bend := Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.35, 0.35))
		var end := at + bend + Vector3(0, tall * 0.85, 0)
		var cane := curve(
			at, at + Vector3(0, tall * 0.7, 0), end + Vector3(0, tall * 0.3, 0), end, 4
		)
		for i in range(cane.size()):
			cane[i] = o * cane[i]
		bar(cane, 0.022, 0.009, 3, THORN)
		if k % 3 == 0:
			leaf(cane[3], bend + Vector3(0, -0.4, 0), 0.13, Color(0.2, 0.07, 0.06, 0.0))


func _tone(c: Color) -> Color:
	var k := rng.randf_range(0.82, 1.12)
	return Color(c.r * k, c.g * k, c.b * k, c.a)


# --- the terrace --------------------------------------------------------------


## A balustrade on an arc of radius r, from angle a0 to a1 (plan radians), between two
## piers. `broken` leaves a stretch of its middle thrown down. `o` is at the centre.
func balustrade(o: Transform3D, r: float, a0: float, a1: float, broken: bool) -> void:
	var n := maxi(2, roundi((a1 - a0) * r / 0.42))
	var gap := Vector2(rng.randf_range(0.25, 0.4), rng.randf_range(0.6, 0.78))
	for k in range(n):
		var u := (k + 0.5) / n
		var a := lerpf(a0, a1, u)
		var down := broken and u > gap.x and u < gap.y
		_course(o, r, [lerpf(a0, a1, float(k) / n), lerpf(a0, a1, (k + 1.0) / n)], -0.3, 0.2, 0.5)
		var foot := o * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a), 0.0, -sin(a)) * r)
		if down:
			if rng.randf() < 0.6:  # a snapped foot is left on the plinth
				var left := [[0.11, 0.2], [0.08, 0.27], [0.12, 0.36], [0.07, 0.42], [0.0, 0.44]]
				turned(st, foot, left, _tone(WORN))
			continue
		var prof := [
			[0.11, 0.2], [0.07, 0.25], [0.13, 0.37], [0.12, 0.44], [0.06, 0.6], [0.1, 0.68]
		]
		turned(st, foot, prof, _tone(WORN))
	# The rail is laid in longer stones than the balusters stand.
	var stones := maxi(1, roundi((a1 - a0) * r / 1.25))
	for k in range(stones):
		var u := (k + 0.5) / stones
		if not broken or u < gap.x - 0.04 or u > gap.y + 0.04:
			var ends := [lerpf(a0, a1, float(k) / stones), lerpf(a0, a1, (k + 1.0) / stones)]
			_course(o, r, ends, 0.68, 0.87, 0.44)


## One curved stone of a course: [from, to] in plan radians, y0 to y1, `deep` across.
func _course(o: Transform3D, r: float, ends: Array, y0: float, y1: float, deep: float) -> void:
	var col := _tone(WORN)
	var joint := 0.008 / r
	var steps := 3
	for k in range(steps):
		var a := lerpf(ends[0] + joint, ends[1] - joint, float(k) / steps)
		var c := lerpf(ends[0] + joint, ends[1] - joint, (k + 1.0) / steps)
		var p: Array[Vector3] = []
		for q: Array in [[a, -0.5], [c, -0.5], [c, 0.5], [a, 0.5]]:
			p.append(Vector3(cos(q[0]), 0.0, -sin(q[0])) * (r + q[1] * deep))
		var lo := Vector3(0, y0, 0)
		var hi := Vector3(0, y1, 0)
		KIT.quad(
			st, o * (p[0] + hi), o * (p[1] + hi), o * (p[2] + hi), o * (p[3] + hi), col, Vector3.UP
		)
		KIT.quad(st, o * (p[0] + lo), o * (p[1] + lo), o * (p[1] + hi), o * (p[0] + hi), col, -p[0])
		KIT.quad(st, o * (p[3] + lo), o * (p[2] + lo), o * (p[2] + hi), o * (p[3] + hi), col, p[3])
		if k == 0:
			KIT.quad(
				st,
				o * (p[0] + lo),
				o * (p[3] + lo),
				o * (p[3] + hi),
				o * (p[0] + hi),
				col,
				p[0] - p[1]
			)
		if k == steps - 1:
			KIT.quad(
				st,
				o * (p[1] + lo),
				o * (p[2] + lo),
				o * (p[2] + hi),
				o * (p[1] + hi),
				col,
				p[1] - p[0]
			)


## A pier with a moulded cap and a bronze globe on it, or only the pin it stood on.
func pier(o: Transform3D, ball: bool) -> void:
	KIT.box(st, o, Vector3(0, -0.02, 0), Vector3(0.86, 0.6, 0.86), _tone(DRESSED))
	KIT.box(st, o, Vector3(0, 0.6, 0), Vector3(0.66, 0.72, 0.66), _tone(WORN))
	KIT.box(st, o, Vector3(0, 1.0, 0), Vector3(0.84, 0.13, 0.84), _tone(WORN))
	KIT.box(st, o, Vector3(0, 1.1, 0), Vector3(0.6, 0.1, 0.6), _tone(DRESSED))
	if not ball:
		KIT.beam(st, o * Vector3(0, 1.1, 0), o * Vector3(0.05, 1.32, 0), 0.05, BRONZE)
		return
	var foot := [[0.2, 1.15], [0.1, 1.2], [0.09, 1.25], [0.15, 1.29]]
	var globe := [[0.15, 1.29], [0.215, 1.37], [0.235, 1.47], [0.2, 1.59], [0.11, 1.67]]
	turned(st, o, foot, BRONZE, 10)
	turned(st, o, globe, BRONZE.lerp(TARNISH, 0.35), 10)
	turned(st, o, [[0.245, 1.44], [0.262, 1.47], [0.245, 1.5]], RUBBED, 10)
	turned(st, o, [[0.11, 1.67], [0.05, 1.71], [0.065, 1.75], [0.0, 1.95]], RUBBED, 8)


## What fell outward from a broken stretch: rail stones and balusters on the flags,
## one at each of the `places` until `count` is reached.
func thrown_down(places: Array[Transform3D], count: int) -> void:
	for k in range(mini(count, places.size())):
		var o := places[k]
		var tip := Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.25, 0.1))
		if k % 3 == 0:
			KIT.box(st, o, Vector3(0, 0.1, 0), Vector3(1.05, 0.19, 0.44), _tone(WORN))
		else:
			var prof := [
				[0.0, -0.3], [0.11, -0.29], [0.07, -0.2], [0.13, -0.06], [0.06, 0.18], [0.0, 0.2]
			]
			turned(st, o * Transform3D(tip, Vector3(0, 0.1, 0)), prof, _tone(WORN))


## The stone the Beacon Road was measured from: a rough pillar older than the rath, with
## ogham cut along the edge that looks at the terrace and gilded by the Queen.
func road_stone(o: Transform3D, tall: float) -> void:
	for k in range(2):
		var r := 1.15 - 0.3 * k
		var step := [
			[r, -0.4 + 0.2 * k],
			[r, 0.14 + 0.2 * k],
			[r - 0.05, 0.18 + 0.2 * k],
			[0.3, 0.18 + 0.2 * k]
		]
		turned(st, o, step, _tone(DRESSED if k else WORN), 9)
	# Rings of an uneven four-sided stone; corner 0 is the inscribed edge, along +Z.
	var rings: Array[PackedVector3Array] = []
	var levels := 7
	for i in range(levels):
		var u := float(i) / (levels - 1)
		var w := lerpf(0.44, 0.27, u * u) * ([1.0, 1.1, 1.02, 1.12, 0.98, 1.06, 0.9][i] as float)
		var ring := PackedVector3Array()
		for k in range(4):
			var a := PI * 0.5 - TAU * k / 4.0
			var off := w * (1.0 if k == 0 else rng.randf_range(0.72, 1.12))
			var y := 0.3 + u * (tall - ([0.0, 0.12, 0.5, 0.3][k] as float) * u)
			ring.append(Vector3(cos(a) * off + u * 0.1, y, sin(a) * off - u * 0.12))
		rings.append(ring)
	var stone := Color(0.44, 0.43, 0.41, 0.25)
	for i in range(levels - 1):
		for k in range(4):
			var j := (k + 1) % 4
			var out := (rings[i][k] + rings[i][j]) * 0.5 * Vector3(1, 0, 1)
			KIT.tri(st, o * rings[i][k], o * rings[i][j], o * rings[i + 1][j], stone, o.basis * out)
			KIT.tri(
				st, o * rings[i][k], o * rings[i + 1][j], o * rings[i + 1][k], stone, o.basis * out
			)
	var top := rings[levels - 1]
	for q: Array in [[0, 1, 2], [0, 2, 3]]:
		KIT.tri(st, o * top[q[0]], o * top[q[1]], o * top[q[2]], WORN, Vector3.UP)
	var y := 0.75
	for letter: Array in OGHAM:
		for k in range(letter[0]):
			_stroke(o, rings, y, letter[1], tall)
			y += 0.075
		y += 0.2


## One stroke across or beside the inscribed edge, a gilded groove.
func _stroke(
	o: Transform3D, rings: Array[PackedVector3Array], y: float, side: int, tall: float
) -> void:
	var u := clampf((y - 0.3) / tall, 0.0, 0.999) * (rings.size() - 1)
	var i := int(u)
	var at := func(k: int) -> Vector3: return rings[i][k].lerp(rings[i + 1][k], u - i)
	var lift := Vector3(0, 0, 0.008)
	var edge: Vector3 = at.call(0) + lift
	var left: Vector3 = at.call(0).lerp(at.call(3), 0.34) + lift
	var right: Vector3 = at.call(0).lerp(at.call(1), 0.34) + lift
	if side == 2:
		left.y -= 0.07
		right.y += 0.07
	if side != 1:
		KIT.beam(st, o * edge, o * left, 0.024, GILT)
	if side != -1:
		KIT.beam(st, o * edge, o * right, 0.024, GILT)
