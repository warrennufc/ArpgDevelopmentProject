extends RefCounted
## House walls with real openings for the Act 4 city (World & Levels tool, not shipped).
##
## Doors and windows used to be flat squares laid on the wall, so a burning house looked
## like orange paper stuck to stone. Here the wall is cut: an opening has jambs, a sill and
## a soffit as deep as the wall, and the fire, or a dark room, stands behind it. The front
## of a burning house is written into its own surface, "stone_lit", whose UV says how
## strongly the fire inside lights that spot (x) and how thick its soot lies (y); see
## FIRELIT in city_stone.gdshaderinc. Original work.
##
## A wall lies in the plane z = 0 of `xf`, x along it, y up it, its outside toward +z.
## `profile` is its top edge, left to right: [x0, x1, height at x0, height at x1].
## An opening is [x0, x1, sill, head, arched], and a sixth entry `false` marks one with no
## light behind it in a wall that has light behind the others.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const ARCH_STEPS := 4
## How much of an arch's width it rises above its springing.
const ARCH_RISE := 0.45
## A head needs this much wall over it, or the opening stands broken open to the sky.
const LINTEL := 0.12
## No piece of wall narrower than this stands alone beside a broken opening, in metres.
const SLIVER := 0.35
## How far the fire reaches over the stone round an opening, and where it has lost most
## of its strength, in metres.
const GLOW_REACH := 0.95
const GLOW_NEAR := 0.32
const GLOW_AT_NEAR := 0.42
## How high soot stands over an opening, in metres.
const SOOT_HIGH := 2.4

var stone: SurfaceTool
## The surface the fire inside shines on, or null for a cold wall.
var lit: SurfaceTool
var xf: Transform3D
var thick := 0.55
## Where the wall's foot is: under the street, which may slope.
var foot := -1.5
## How strongly the light behind the openings lies on the stone, and how thick its soot,
## each against a house fire's 1. A lamplit room has a weaker light and no soot.
var warmth := 1.0
var soot := 1.0
var col: Color
var inside: Color
var openings := []


func _init(
	stone_tool: SurfaceTool, lit_tool: SurfaceTool, place: Transform3D, face: Color, back: Color
) -> void:
	stone = stone_tool
	lit = lit_tool
	xf = place
	col = face
	inside = back


## Lays the wall and cuts its openings. An opening whose head would stand over the broken
## top of the wall is left open to the sky.
func build(profile: Array, holes: Array) -> void:
	openings = []
	for hole: Array in holes:
		var cut := hole.duplicate()
		var top := top_over(profile, cut[0], cut[1])
		if top < float(cut[2]) + 0.25:
			continue
		if top < float(cut[3]) + LINTEL:
			cut[3] = INF
			cut[4] = false
		openings.append(cut)
	openings = openings.filter(_has_its_wall)
	profile = _without_slivers(profile)
	for part: Array in profile:
		_strip(part)
	_ends(profile)
	for cut: Array in openings:
		_line(cut, profile)


## The top edge without steps so close beside an opening broken to the sky that a sliver of
## wall would stand up between the two like a loose slab: such a step moves to its edge.
func _without_slivers(profile: Array) -> Array:
	var out := profile.duplicate(true)
	for cut: Array in openings:
		if not is_inf(cut[3]):
			continue
		for i in range(out.size() - 1):
			var x: float = out[i][1]
			var to := x
			if x < cut[0] and x > cut[0] - SLIVER:
				to = cut[0]
			elif x > cut[1] and x < cut[1] + SLIVER:
				to = cut[1]
			if to > out[i][0] + 0.01 and to < out[i + 1][1] - 0.01:
				out[i][1] = to
				out[i + 1][0] = to
	return out


## Whether there is wall round an opening: over one that stands broken to the sky there is
## none, and the jambs of an upper window would hang in the air.
func _has_its_wall(cut: Array) -> bool:
	for under: Array in openings:
		if is_inf(under[3]) and under[2] < cut[2] and under[0] < cut[1] and under[1] > cut[0]:
			return false
	return true


## The lowest the wall stands anywhere between x0 and x1.
static func top_over(profile: Array, x0: float, x1: float) -> float:
	var low := INF
	for part: Array in profile:
		if part[1] > x0 and part[0] < x1:
			low = minf(low, minf(_top(part, maxf(x0, part[0])), _top(part, minf(x1, part[1]))))
	return low


## How the fire inside shows on the wall's face at (x, y): [light, soot], both 0 to 1.
func fire_on(x: float, y: float) -> Vector2:
	var light := 0.0
	var black := 0.0
	for cut: Array in openings:
		if not is_lit(cut):
			continue
		var off := Vector2(
			maxf(maxf(cut[0] - x, x - cut[1]), 0.0), maxf(maxf(cut[2] - y, y - cut[3]), 0.0)
		)
		var away := maxf(off.x, off.y)
		if away <= GLOW_NEAR:
			light = maxf(light, lerpf(1.0, GLOW_AT_NEAR, away / GLOW_NEAR))
		elif away < GLOW_REACH:
			var k := (away - GLOW_NEAR) / (GLOW_REACH - GLOW_NEAR)
			light = maxf(light, GLOW_AT_NEAR * (1.0 - k))
		if y >= float(cut[3]) - 0.01:
			var wide := maxf(1.0 - off.x / GLOW_NEAR, 0.0)
			black = maxf(black, wide * (1.0 - (y - float(cut[3])) / SOOT_HIGH))
	return Vector2(light * warmth, clampf(black, 0.0, 1.0) * soot)


## Whether there is a light behind an opening, in a wall that is lit at all.
static func is_lit(cut: Array) -> bool:
	return cut.size() < 6 or bool(cut[5])


static func _top(part: Array, x: float) -> float:
	return remap(x, part[0], part[1], part[2], part[3])


## One length of wall between two steps of its top: both faces and the top. Only the face
## the fire shines on is cut finer than its openings ask for.
func _strip(part: Array) -> void:
	for front: bool in [true, false]:
		var fine := front and lit != null
		var at := [part[0], part[1]]
		for cut: Array in openings:
			at.append_array([cut[0], cut[1]])
			if fine:
				for off: float in [GLOW_NEAR, GLOW_REACH]:
					at.append_array([cut[0] - off, cut[1] + off])
		at = _between(at, part[0], part[1])
		for i in range(at.size() - 1):
			_bay(part, at[i], at[i + 1], front, fine)


## A narrow upright strip of one face, from its foot to its top, less the openings. The
## inner face brings the top of the wall with it.
func _bay(part: Array, xa: float, xb: float, front: bool, fine: bool) -> void:
	var ends := Vector2(_top(part, xa), _top(part, xb))
	var low := minf(ends.x, ends.y)
	var at := [foot, low]
	var here := []
	for cut: Array in openings:
		if cut[0] < xb - 0.001 and cut[1] > xa + 0.001:
			here.append(cut)
			at.append_array([cut[2], cut[3]])
		if fine and cut[0] - GLOW_REACH < xb and cut[1] + GLOW_REACH > xa:
			at.append_array([cut[2], cut[3], cut[3] + SOOT_HIGH])
			for off: float in [GLOW_NEAR, GLOW_REACH]:
				at.append_array([cut[2] - off, cut[3] + off])
	at = _between(at, foot, low)
	var open_top := false
	for j in range(at.size() - 1):
		var ya: float = at[j]
		var yb: float = at[j + 1]
		var middle := (ya + yb) * 0.5
		var last := j == at.size() - 2
		var hollow := false
		for cut: Array in here:
			hollow = hollow or (middle > cut[2] and middle < cut[3])
		if hollow:
			open_top = open_top or last
			continue
		var top := ends if last else Vector2(yb, yb)
		if front:
			_face([xa, ya], [xb, ya], [xb, top.y], [xa, top.x])
			continue
		KIT.quad(
			stone,
			xf * Vector3(xa, ya, -thick),
			xf * Vector3(xb, ya, -thick),
			xf * Vector3(xb, top.y, -thick),
			xf * Vector3(xa, top.x, -thick),
			inside,
			-xf.basis.z
		)
	if not front and not open_top:
		KIT.quad(
			stone,
			xf * Vector3(xa, ends.x, 0),
			xf * Vector3(xb, ends.y, 0),
			xf * Vector3(xb, ends.y, -thick),
			xf * Vector3(xa, ends.x, -thick),
			inside,
			xf.basis.y
		)


## A piece of the outer face; its corners run anticlockwise from the lower left.
func _face(a: Array, b: Array, c: Array, d: Array) -> void:
	var k := []
	for v: Array in [a, b, c, d]:
		k.append(xf * Vector3(v[0], v[1], 0.0))
	if lit == null:
		KIT.quad(stone, k[0], k[1], k[2], k[3], col, xf.basis.z)
		return
	var fire := [fire_on(a[0], a[1]), fire_on(b[0], b[1]), fire_on(c[0], c[1]), fire_on(d[0], d[1])]
	lit.set_normal(xf.basis.z.normalized())
	lit.set_color(col)
	for i: int in [0, 2, 1, 0, 3, 2]:
		lit.set_uv(fire[i])
		lit.add_vertex(k[i])


## What shows of the wall's thickness: at both ends, and where its top steps.
func _ends(profile: Array) -> void:
	for i in range(profile.size() + 1):
		var left: float = foot if i == 0 else profile[i - 1][3]
		var right: float = foot if i == profile.size() else profile[i][2]
		if absf(left - right) < 0.01:
			continue
		var x: float = profile[0][0] if i == 0 else profile[i - 1][1]
		if _is_open_to_sky(x):
			continue
		var broken := i > 0 and i < profile.size()
		var out := xf.basis.x * (-1.0 if right > left else 1.0)
		KIT.quad(
			stone,
			xf * Vector3(x, minf(left, right), 0),
			xf * Vector3(x, minf(left, right), -thick),
			xf * Vector3(x, maxf(left, right), -thick),
			xf * Vector3(x, maxf(left, right), 0),
			inside if broken else col,
			out
		)


## Whether an opening at x is broken open to the sky: the wall's top has no steps there.
func _is_open_to_sky(x: float) -> bool:
	for cut: Array in openings:
		if is_inf(cut[3]) and x > cut[0] - 0.001 and x < cut[1] + 0.001:
			return true
	return false


## The jambs, the sill, and the arch or the flat head of an opening.
func _line(cut: Array, profile: Array) -> void:
	var st := stone if lit == null else lit
	if lit != null:
		lit.set_uv(Vector2(warmth, 0.15 * soot) if is_lit(cut) else Vector2.ZERO)
	var x0: float = cut[0]
	var x1: float = cut[1]
	var y0: float = cut[2]
	var broken := is_inf(cut[3])
	var head: float = cut[3]
	var spring := springing(cut)
	var ends := Vector2(spring, spring)
	if broken:
		ends = Vector2(
			top_over(profile, x0 - 0.02, x0 - 0.002), top_over(profile, x1 + 0.002, x1 + 0.02)
		)
	# Where the wall broke off, its core shows and not its plaster.
	var core := inside if broken else col
	_deep(st, Vector2(x0, y0), Vector2(x0, ends.x), xf.basis.x, core)
	_deep(st, Vector2(x1, y0), Vector2(x1, ends.y), -xf.basis.x, core)
	_deep(st, Vector2(x0, y0), Vector2(x1, y0), xf.basis.y)
	if broken:
		return
	if not cut[4]:
		_deep(st, Vector2(x0, head), Vector2(x1, head), -xf.basis.y)
		return
	# A two-centred arch: the wall fills the corners over it, and is seen from below.
	var curve := arch(cut)
	for side in range(2):
		var corner := Vector3(x0 if side == 0 else x1, head, 0.0)
		for k in range(ARCH_STEPS):
			var a: Vector2 = curve[k][side]
			var b: Vector2 = curve[k + 1][side]
			KIT.tri(
				st,
				xf * corner,
				xf * Vector3(a.x, a.y, 0),
				xf * Vector3(b.x, b.y, 0),
				col,
				xf.basis.z
			)
			var down := Vector3((x0 + x1) * 0.5 - a.x, -0.4, 0.0)
			_deep(st, a, b, xf.basis * down)


## A strip as deep as the wall behind the line from a to b on its face.
func _deep(st: SurfaceTool, a: Vector2, b: Vector2, toward: Vector3, tone := col) -> void:
	KIT.quad(
		st,
		xf * Vector3(a.x, a.y, 0),
		xf * Vector3(b.x, b.y, 0),
		xf * Vector3(b.x, b.y, -thick),
		xf * Vector3(a.x, a.y, -thick),
		tone,
		toward
	)


static func springing(cut: Array) -> float:
	return float(cut[3]) - ((cut[1] - cut[0]) * ARCH_RISE if cut[4] else 0.0)


## The arch over an opening: for each step from its springing to its point, the spot on
## its left and on its right side.
static func arch(cut: Array) -> Array:
	var out := []
	var spring := springing(cut)
	var middle: float = (cut[0] + cut[1]) * 0.5
	for k in range(ARCH_STEPS + 1):
		var t := float(k) / ARCH_STEPS
		var half: float = (cut[1] - cut[0]) * 0.5 * (1.0 - t * t)
		var y := spring + (float(cut[3]) - spring) * sin(t * PI * 0.5)
		out.append([Vector2(middle - half, y), Vector2(middle + half, y)])
	return out


## The values of `at` between lo and hi, in order and without doubles.
static func _between(at: Array, lo: float, hi: float) -> Array:
	var out := []
	at.sort()
	for v: float in at:
		if v >= lo and v <= hi and (out.is_empty() or v - float(out[-1]) > 0.004):
			out.append(v)
	if out.is_empty() or float(out[-1]) < hi:
		out.append(hi)
	return out
