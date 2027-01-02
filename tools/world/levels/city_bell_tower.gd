extends RefCounted
## The fallen bell tower of Rathsolas and the great bell it threw into the yard (World &
## Levels tool, not shipped; called by rathsolas_field.gd).
##
## The square belfry snapped at its second stage. What stands is highest at its north-east
## corner and steps down to the south-west, the way the top went; the top lies there in
## pieces that kept their shape, and behind them the bell's own frame, headstock and wheel,
## and its rope that still points to where it came to rest.
##
## References: the squat square belfries of Irish friaries (Kilmallock, Quin) with their
## twin-light windows, string course and stepped merlons, on a battered foot; medieval oak
## bell-frames, the headstock strapped to the bell's cannons and the wheel that swung it;
## the cracked great bells left where they fell, moulded bands at lip and shoulder.
## Original work.
##
## All is written in the space of the landmark: y = 0 is its ground. Colour alpha: 1 coursed
## rubble, 0.25 one broken stone, 0.21 one dressed stone, 0 a bare face.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FACADE := preload("res://tools/world/levels/city_facade.gd")
const STONE := Color(0.4, 0.38, 0.35, 1.0)
const INSIDE := Color(0.25, 0.235, 0.22, 1.0)
const CORE := Color(0.25, 0.22, 0.19, 0.25)
const PALE := Color(0.56, 0.53, 0.47, 0.21)
const BLOCK := Color(0.4, 0.38, 0.35, 0.21)
const DULL := Color(0.8, 0.8, 0.8, 1.0)
const SETT := Color(0.4, 0.35, 0.31, 0.25)
const EARTH := Color(0.1, 0.085, 0.075, 0.0)
const NIGHT := Color(0.022, 0.02, 0.026, 0.0)
const CHAR := Color(0.055, 0.046, 0.042, 0.0)
const SINGED := Color(0.21, 0.145, 0.1, 0.0)
const SCORCHED := Color(0.13, 0.09, 0.065, 0.0)
const OAK := Color(0.34, 0.24, 0.15, 0.0)
const IRON := Color(0.1, 0.1, 0.105, 0.0)
const ROPE := Color(0.25, 0.225, 0.19, 0.0)
const BRONZE := Color(0.33, 0.235, 0.115, 0.0)
const RUBBED := Color(0.72, 0.53, 0.25, 0.0)
const GREEN := Color(0.19, 0.38, 0.3, 0.0)
const SOOT := Color(0.09, 0.07, 0.05, 0.0)

const COURSE := 0.44
## Half the tower's width, and how thick its walls are.
const HALF := 3.2
const THICK := 1.05
## Where the second stage starts.
const STAGE := 4.3
## The bell: from lip to crown [radius, height], and how thick its metal is.
const PROFILE := [
	[1.05, 0.0],
	[1.13, 0.02],
	[1.17, 0.09],
	[1.13, 0.21],
	[1.0, 0.36],
	[0.95, 0.41],
	[0.975, 0.43],
	[0.975, 0.48],
	[0.91, 0.5],
	[0.84, 0.62],
	[0.745, 0.85],
	[0.685, 1.08],
	[0.65, 1.28],
	[0.685, 1.3],
	[0.685, 1.35],
	[0.64, 1.37],
	[0.63, 1.6],
	[0.67, 1.62],
	[0.67, 1.67],
	[0.62, 1.69],
	[0.58, 1.79],
	[0.48, 1.88],
	[0.34, 1.93],
	[0.0, 1.95],
]
## The faces of a box whose corners count in x, then y, then z.
const SIDES := [[2, 3, 7, 6], [4, 5, 7, 6], [1, 3, 7, 5], [0, 2, 6, 4], [0, 1, 3, 2], [0, 1, 5, 4]]
const METAL := 0.1
const BELL_SIDES := 48
## Where the crack runs: the angle round the bell, and how far up from the lip.
const CRACK_AT := 0.72
const CRACK_HIGH := 1.2

var lm: RefCounted
var st: SurfaceTool
var rng: RandomNumberGenerator
var stain := FastNoiseLite.new()


func _init(landmark: RefCounted) -> void:
	lm = landmark
	st = landmark.get("st")
	rng = landmark.get("rng")
	stain.seed = 226
	stain.frequency = 0.9
	stain.fractal_octaves = 3


static func tower(landmark: RefCounted) -> void:
	var it := new(landmark)
	it._stump()
	it._inside()
	it._doorway()
	it._fallen_belfry()
	it._fallen_corner()
	it._fallen_parapet()
	it._bell_gear()
	it._rope()


static func bell(landmark: RefCounted) -> void:
	var it := new(landmark)
	it._paving()
	it._bell()


# --- shapes -------------------------------------------------------------------


func _gp(x: float, y: float, h := 0.0) -> Vector3:
	return lm.call("gp", x, y, h)


func _tone(c: Color, spread := 0.16) -> Color:
	var k := rng.randf_range(1.0 - spread, 1.0 + spread * 0.7)
	return Color(c.r * k, c.g * k, c.b * k, c.a)


## One stone: a box with worn, uneven corners. Faces turned from the game camera are left
## out, and its foot is darker, where it beds in the one below.
func _stone(xf: Transform3D, c: Vector3, s: Vector3, col: Color, worn := 0.03) -> void:
	var p: Array[Vector3] = []
	for i in range(8):
		var k := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var w := Vector3(rng.randf(), rng.randf(), rng.randf()) * worn
		p.append(xf * (c + k * (s * 0.5 - w)))
	var middle := xf * c
	for f: Array in SIDES:
		var a := p[f[0]]
		var e := p[f[2]]
		var out := (a + e) * 0.5 - middle
		if out.normalized().dot(Vector3(0.58, 0.57, 0.58)) < -0.05:
			continue
		KIT.quad(st, a, p[f[1]], e, p[f[3]], col, out)


## A round bar through `pts`, smooth to the light, its radius going from r0 to r1.
func _bar(pts: Array[Vector3], r0: float, r1: float, sides: int, col: Color) -> void:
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
		var ra := lerpf(r0, r1, float(i) / (pts.size() - 1))
		var rb := lerpf(r0, r1, float(i + 1) / (pts.size() - 1))
		for k in range(sides):
			var out: Array[Vector3] = [
				rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]
			]
			var at: Array[Vector3] = [
				pts[i] + out[0] * ra,
				pts[i] + out[1] * ra,
				pts[i + 1] + out[2] * rb,
				pts[i + 1] + out[3] * rb
			]
			_smooth(at, out, [col, col, col, col])


## A four-cornered face with a normal and a colour at each corner.
func _smooth(at: Array[Vector3], out: Array[Vector3], cols: Array) -> void:
	var n := (at[2] - at[0]).cross(at[3] - at[1])
	# Godot's front faces wind clockwise as seen from the front.
	var flip := n.dot(out[0] + out[2]) > 0.0
	for k: int in [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]:
		st.set_normal(out[k].normalized())
		st.set_color(cols[k])
		st.add_vertex(at[k])


## A heavy squared timber from a to b, its ends splintered, `deep` by `wide`.
func _timber(a: Vector3, b: Vector3, w: float, col: Color, torn := false) -> void:
	KIT.beam(st, a, b, w, _tone(col, 0.1))
	if not torn:
		return
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	for k: float in [-0.3, 0.05, 0.32]:
		var from := b + side * k * w - along * 0.05
		var reach := rng.randf_range(0.18, 0.5)
		KIT.beam(st, from, from + along * reach + side * k * 0.1, w * 0.3, col)


## Points of a smooth line through `via`, [x, y, h] on the landmark's ground.
func _line(via: Array, per: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(via.size() - 1):
		var k: Array[Vector3] = []
		for j in range(-1, 3):
			var q: Array = via[clampi(i + j, 0, via.size() - 1)]
			k.append(Vector3(q[0], q[1], q[2]))
		for s in range(per):
			var q := k[1].cubic_interpolate(k[2], k[0], k[3], float(s) / per)
			out.append(_gp(q.x, q.y, q.z))
	var last: Array = via[-1]
	out.append(_gp(last[0], last[1], last[2]))
	return out


## A heap of fallen stone: a low mound of lime and dust with blocks bedded in it, the big
## ones at its foot. `size` is half its length, half its depth and its height.
func _heap(at: Vector2, size: Vector3, yaw: float, count: int) -> void:
	var around := 11
	var rings: Array[PackedVector3Array] = []
	for q: Array in [[1.0, -0.15], [0.72, 0.42], [0.36, 0.86]]:
		var ring := PackedVector3Array()
		for k in range(around):
			var v := Vector2.from_angle(TAU * k / around) * float(q[0]) * rng.randf_range(0.86, 1.1)
			var p := Vector2(v.x * size.x, v.y * size.y).rotated(yaw) + at
			ring.append(_gp(p.x, p.y, size.z * float(q[1]) * rng.randf_range(0.8, 1.1)))
		rings.append(ring)
	var top := _gp(at.x, at.y, size.z)
	for k in range(around):
		var j := (k + 1) % around
		for i in range(2):
			var a := rings[i]
			var c := rings[i + 1]
			KIT.tri(st, a[k], a[j], c[j], _tone(CORE), Vector3.UP)
			KIT.tri(st, a[k], c[j], c[k], _tone(CORE), Vector3.UP)
		KIT.tri(st, rings[2][k], rings[2][j], top, _tone(CORE), Vector3.UP)
	for k in range(count):
		var r := sqrt(rng.randf())
		var v := Vector2.from_angle(rng.randf() * TAU) * r * 0.95
		var p := Vector2(v.x * size.x, v.y * size.y).rotated(yaw) + at
		var big := lerpf(0.2, 0.42, r * rng.randf())
		var lie := _gp(p.x, p.y, size.z * (1.0 - r * r) * 0.9 + big * 0.1)
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randfn(0, 0.25))
		var col := PALE if rng.randf() < 0.16 else BLOCK
		_stone(
			Transform3D(turn, lie),
			Vector3.ZERO,
			Vector3(big * 1.7, big, big * 1.2),
			_tone(col),
			0.05
		)


# --- masonry --------------------------------------------------------------------


## A wall with its openings cut through it and its top broken off course by course.
func _wall(xf: Transform3D, profile: Array, holes: Array, thick: float, foot: float) -> void:
	var it: RefCounted = FACADE.new(st, null, xf, STONE, INSIDE)
	it.set("thick", thick)
	it.set("foot", foot)
	it.call("build", profile, holes)
	var open: Array = (it.get("openings") as Array).filter(
		func(o: Array) -> bool: return is_inf(o[3])
	)
	for i in range(profile.size()):
		var part: Array = profile[i]
		var middle: float = (part[0] + part[1]) * 0.5
		if open.any(func(o: Array) -> bool: return middle > o[0] and middle < o[1]):
			continue
		_broken_top(xf, part, thick)
		for side: int in [-1, 1]:
			if i + side < 0 or i + side >= profile.size():
				continue
			var low: float = profile[i + side][2]
			var x: float = part[0] if side < 0 else part[1]
			if open.any(
				func(o: Array) -> bool: return absf(x - o[0]) < 0.02 or absf(x - o[1]) < 0.02
			):
				continue
			_toothing(xf, x, side, Vector2(low, part[2]), thick)


## A wall's top edge from a flat list: x, the height from there, the next x, and so on.
func _steps(at: Array) -> Array:
	var out := []
	for i in range(0, at.size() - 1, 2):
		out.append([at[i], at[i + 2], at[i + 1], at[i + 1]])
	return out


## The last course on a broken wall: stones of both faces still in their beds, and the
## lime and rubble of its core sunk between them.
func _broken_top(xf: Transform3D, part: Array, thick: float) -> void:
	var long: float = part[1] - part[0]
	var n := maxi(1, roundi(long / 0.5))
	var deep := minf(0.42, thick * 0.4)
	for k in range(n):
		var l := long / n
		var x: float = part[0] + (k + 0.5) * l
		var h: float = part[2]
		for z: float in [-deep * 0.5 + 0.02, -thick + deep * 0.5 - 0.02]:
			if rng.randf() < 0.2:
				continue
			var tall := rng.randf_range(0.2, 0.42)
			var size := Vector3(l - 0.03, tall, deep * rng.randf_range(0.9, 1.1))
			_stone(xf, Vector3(x, h + tall * 0.5 - 0.02, z), size, _tone(BLOCK, 0.24), 0.05)
		if thick > 0.8:
			var lie := xf * Vector3(x, h + 0.04, -thick * 0.5 + rng.randf_range(-0.1, 0.1))
			KIT.rubble(st, lie, Vector3(0.24, 0.16, 0.2) * rng.randf_range(0.8, 1.3), CORE, rng)


## The ragged edge where the wall steps down: every other stone still sticks out.
func _toothing(xf: Transform3D, x: float, side: int, y: Vector2, thick: float) -> void:
	var h := y.x + COURSE * 0.5
	var k := 0
	while h + COURSE * 0.3 < y.y:
		var out := rng.randf_range(0.1, 0.34) if k % 2 == 1 else rng.randf_range(-0.05, 0.08)
		for z: float in [-0.19, -thick + 0.19]:
			_stone(
				xf,
				Vector3(x + side * (out - 0.2), h, z),
				Vector3(0.44, COURSE - 0.03, 0.42),
				_tone(BLOCK, 0.2),
				0.04
			)
		h += COURSE
		k += 1


## Dressed corner stones, long and short by turns, up the edge at (x, z) of `xf` from y.x
## to y.y. `into` points along x and z into the walls.
func _quoins(xf: Transform3D, edge: Vector2, into: Vector2, y: Vector2, high := COURSE) -> void:
	var h := y.x
	var k := 0
	while h < y.y - 0.1:
		var l := Vector2(0.86, 0.38) if k % 2 == 0 else Vector2(0.38, 0.86)
		l *= rng.randf_range(0.9, 1.08)
		var c := Vector3(
			edge.x + into.x * (l.x * 0.5 - 0.05),
			h + high * 0.5,
			edge.y + into.y * (l.y * 0.5 - 0.05)
		)
		_stone(xf, c, Vector3(l.x, high - 0.025, l.y), _tone(PALE), 0.02)
		h += high
		k += 1


## The long and short stones at both sides of an opening.
func _jambs(xf: Transform3D, cut: Array, top: Vector2, out := 0.05) -> void:
	for side in range(2):
		var x: float = cut[0] if side == 0 else cut[1]
		var away := -1.0 if side == 0 else 1.0
		var h: float = cut[2]
		var k := side
		while h < top[side] - 0.08:
			var high := minf(0.36, top[side] - h)
			var l := 0.36 if k % 2 == 0 else 0.2
			_stone(
				xf,
				Vector3(x + away * (l * 0.5 - 0.015), h + high * 0.5, out - 0.1),
				Vector3(l, high - 0.02, 0.2),
				_tone(PALE),
				0.012
			)
			h += 0.36
			k += 1


## A ring of wedge stones round the pointed head of an opening, from `from` to `to` metres
## off its edge, standing `out` of the wall.
func _arch_ring(
	xf: Transform3D, cut: Array, from: float, to: float, out: float, col: Color
) -> void:
	var curve: Array = FACADE.arch(cut)
	var spring: float = FACADE.springing(cut)
	var middle := Vector2((cut[0] + cut[1]) * 0.5, spring - 0.1)
	for side in range(2):
		for k in range(curve.size() - 1):
			var tone := _tone(col)
			var rim: Array[Vector2] = []
			for j: int in [k, k + 1]:
				var p: Vector2 = curve[j][side]
				var away := (p - middle).normalized()
				if j == curve.size() - 1:
					away = Vector2.DOWN * -1.0
				rim.append_array([p + away * from, p + away * to])
			var f: Array[Vector3] = []
			for p in rim:
				f.append(xf * Vector3(p.x, p.y, out))
			var into := xf.basis.z * -(out + 0.1)
			KIT.quad(st, f[0], f[1], f[3], f[2], tone, xf.basis.z)
			var up := xf.basis * Vector3(rim[1].x - middle.x, rim[1].y - middle.y, 0.0)
			KIT.quad(st, f[1], f[3], f[3] + into, f[1] + into, tone, up)
			KIT.quad(st, f[0], f[2], f[2] + into, f[0] + into, tone, -up)


## A moulded band along a wall: its top sheds the rain.
func _string_course(xf: Transform3D, x: Vector2, y: float) -> void:
	var at := x.x
	while at < x.y - 0.05:
		var l := minf(rng.randf_range(0.7, 1.1), x.y - at)
		l = x.y - at if x.y - at - l < 0.3 else l
		var col := _tone(PALE, 0.1)
		var c := Vector3(at + l * 0.5, y, 0.0)
		_stone(xf, c + Vector3(0, 0.05, 0.04), Vector3(l - 0.015, 0.12, 0.34), col, 0.012)
		_stone(xf, c + Vector3(0, -0.06, 0.0), Vector3(l - 0.015, 0.1, 0.24), col * 0.8, 0.01)
		at += l


## The tracery of a twin-light window, set back in its opening: two pointed lights.
func _twin_light(xf: Transform3D, cut: Array) -> void:
	var back := xf * Transform3D(Basis(), Vector3(0, 0, -0.3))
	var it: RefCounted = FACADE.new(st, null, back, PALE, PALE * Color(0.5, 0.5, 0.5, 1.0))
	it.set("thick", 0.2)
	it.set("foot", cut[2])
	var middle: float = (cut[0] + cut[1]) * 0.5
	var head: float = cut[3]
	var lights := []
	for side: float in [-1.0, 1.0]:
		var half := (float(cut[1]) - float(cut[0])) * 0.25 - 0.08
		var c := middle + side * (half + 0.06)
		lights.append([c - half, c + half, cut[2] + 0.1, head - 0.15, true])
	it.call("build", [[cut[0], cut[1], head, head]], lights)
	var dark: Array[Vector3] = []
	for q: Vector2 in [Vector2(0, 2), Vector2(1, 2), Vector2(1, 3), Vector2(0, 3)]:
		dark.append(back * Vector3(cut[int(q.x)], cut[int(q.y)], -0.21))
	KIT.quad(st, dark[0], dark[1], dark[2], dark[3], NIGHT, back.basis.z)


# --- the stump ----------------------------------------------------------------------


func _stump() -> void:
	var south := Transform3D(Basis(), Vector3(0, 0, HALF))
	var east := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(HALF, 0, 0))
	var north := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -HALF))
	var west := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-HALF, 0, 0))
	var whole := [0.45, 1.95, 4.75, 6.75, false]
	var torn := [-1.85, -0.35, 4.75, 7.2, false]
	var tops := _steps(
		[-3.2, 3.0, -2.75, 3.9, -2.3, 5.3, -1.85, 6.2, -0.35, 6.6, 0.1, 7.1, 2.3, 7.7, 3.2]
	)
	_wall(south, tops, [[0.1, 1.7, 0.3, 3.2, true], whole, torn], THICK, -1.6)
	_twin_light(south, whole)
	_jambs(south, whole, Vector2(6.75, 6.75))
	_jambs(south, torn, Vector2(5.5, 6.9))
	_torn_light(south, torn)
	for cut: Array in [whole, torn]:  # the sills
		var wide := Vector3(float(cut[1]) - float(cut[0]) + 0.5, 0.16, 0.4)
		var c := Vector3((cut[0] + cut[1]) * 0.5, cut[2] - 0.07, -0.04)
		_stone(south, c, wide, _tone(PALE), 0.01)
	# The label over the whole one.
	_stone(south, Vector3(1.2, 6.87, 0.06), Vector3(2.1, 0.15, 0.28), _tone(PALE), 0.01)
	for x: float in [0.22, 2.18]:
		_stone(south, Vector3(x, 6.66, 0.06), Vector3(0.14, 0.34, 0.26), _tone(PALE), 0.01)
	_wall(
		east,
		_steps([-2.15, 7.0, -1.6, 6.1, -0.9, 5.3, 0.1, 6.1, 0.8, 7.1, 1.5, 7.9, 2.15]),
		[[-0.2, 0.2, 1.5, 3.1, true]],
		THICK,
		-2.4
	)
	_jambs(east, [-0.2, 0.2, 1.5], Vector2(3.0, 3.0))
	_wall(
		north,
		_steps([-3.2, 8.3, -2.3, 7.4, -1.2, 7.0, 1.0, 6.1, 2.2, 5.3, 3.2]),
		[[-0.7, 0.7, 4.8, 6.4, true]],
		THICK,
		-2.0
	)
	_wall(west, _steps([-2.15, 4.8, -1.0, 3.9, 0.3, 3.4, 1.3, 2.6, 2.15]), [], THICK, -1.5)
	_string_course(south, Vector2(-2.75, 2.9), STAGE)
	_string_course(east, Vector2(-2.95, 2.95), STAGE)
	_quoins(Transform3D(), Vector2(HALF, HALF), Vector2(-1, -1), Vector2(1.1, 8.1))
	_quoins(Transform3D(), Vector2(HALF, -HALF), Vector2(-1, 1), Vector2(0.9, 8.7))
	_quoins(Transform3D(), Vector2(-HALF, HALF), Vector2(1, -1), Vector2(1.1, 3.3))
	_plinth()


## What is left of the torn window: the foot of its mullion, and on its standing side the
## springing of a light that leads nowhere.
func _torn_light(xf: Transform3D, cut: Array) -> void:
	var middle: float = (cut[0] + cut[1]) * 0.5
	var sill: float = cut[2]
	_stone(xf, Vector3(middle, sill + 0.3, -0.4), Vector3(0.17, 0.62, 0.2), _tone(PALE), 0.03)
	for side: float in [-1.0, 1.0]:
		var x: float = cut[0] if side < 0.0 else cut[1]
		var tall := 0.5 if side < 0.0 else 1.5
		var c := Vector3(x - side * 0.05, sill + tall * 0.5, -0.4)
		_stone(xf, c, Vector3(0.12, tall, 0.2), _tone(PALE), 0.02)
	for k in range(3):
		var c := Vector3(float(cut[1]) - 0.1 - k * 0.1, sill + 1.56 + k * 0.17, -0.4)
		_stone(xf, c, Vector3(0.24 + k * 0.05, 0.18, 0.2), _tone(PALE), 0.02)


## The battered foot, its slope under a course of dressed stone. It opens for the door.
func _plinth() -> void:
	var dark := Color(0.33, 0.31, 0.285, 1.0)
	for face in range(4):
		var turn := Transform3D(Basis(Vector3.UP, face * PI * 0.5), Vector3.ZERO)
		var spans := [[-1.0, -0.2], [2.0, 1.0]] if face == 0 else [[-1.0, 1.0]]
		for span: Array in spans:
			# A span ends at a corner of the tower (1 or -1, mitred) or at the door's side.
			var ends: Array[PackedVector2Array] = []
			for e: float in span:
				var at := PackedVector2Array()
				for q: Vector2 in [Vector2(0.62, -2.4), Vector2(0.42, 0.55), Vector2(0.0, 1.05)]:
					at.append(Vector2(e * (HALF + q.x) if absf(e) == 1.0 else e, q.y))
				ends.append(at)
			for k in range(2):
				var out: Array[float] = [
					HALF + (0.62 if k == 0 else 0.42), HALF + (0.42 if k == 0 else 0.0)
				]
				var a := ends[0]
				var c := ends[1]
				KIT.quad(
					st,
					turn * Vector3(a[k].x, a[k].y, out[0]),
					turn * Vector3(c[k].x, c[k].y, out[0]),
					turn * Vector3(c[k + 1].x, c[k + 1].y, out[1]),
					turn * Vector3(a[k + 1].x, a[k + 1].y, out[1]),
					dark if k == 0 else PALE,
					turn.basis * Vector3(0, 0.3, 1)
				)
	for x: float in [-0.2, 2.0]:  # its cut ends beside the door
		var inward := Vector3.RIGHT if x < 0.5 else Vector3.LEFT
		KIT.quad(
			st,
			Vector3(x, -1.5, HALF + 0.58),
			Vector3(x, -1.5, HALF),
			Vector3(x, 1.05, HALF),
			Vector3(x, 0.55, HALF + 0.42),
			PALE,
			inward
		)


# --- inside it ----------------------------------------------------------------------


## The floors came down inside: rubble to the knees, burnt joists still in the north wall,
## and the legs of the bell-frame hanging out over the break.
func _inside() -> void:
	_heap(Vector2(0.0, 0.2), Vector3(2.5, 2.5, 1.5), 0.0, 26)
	var wall := -HALF + THICK
	for q: Array in [[-1.7, 0.8, 0.2], [-0.75, 2.3, 0.75], [0.35, 1.3, 0.3], [1.35, 2.9, 0.5]]:
		var from := Vector3(q[0], STAGE, wall - 0.3)
		var to := Vector3(float(q[0]) + 0.1, STAGE - float(q[2]), wall + float(q[1]))
		_timber(from, to, 0.24, SCORCHED if q[1] > 1.0 else CHAR, true)
	for k in range(3):  # boards that held on to them
		var z := wall + 0.25 + k * 0.3
		var a := Vector3(-0.95 + 0.2 * k, STAGE + 0.15 - 0.05 * k, z)
		KIT.beam(st, a, a + Vector3(2.5 - 0.5 * k, 0.05, 0.03), 0.07 + 0.08 * (k % 2), CHAR)
	# Two legs of the bell-frame thrust out over the break, and the brace between them.
	_timber(Vector3(-0.3, 2.3, 0.2), Vector3(-4.1, 5.5, 1.3), 0.36, SINGED, true)
	_timber(Vector3(-0.6, 1.9, 1.3), Vector3(-3.8, 4.5, 3.1), 0.34, SINGED, true)
	_timber(Vector3(-3.0, 4.6, 0.95), Vector3(-2.6, 3.5, 2.5), 0.2, CHAR)
	_timber(Vector3(1.2, 1.0, -1.6), Vector3(0.6, 5.7, 0.9), 0.28, CHAR, true)


# --- the door ------------------------------------------------------------------------


func _doorway() -> void:
	var south := Transform3D(Basis(), Vector3(0, 0, HALF))
	var cut := [0.1, 1.7, 0.3, 3.2, true]
	var spring: float = FACADE.springing(cut)
	_jambs(south, cut, Vector2(spring, spring), 0.07)
	_arch_ring(south, cut, -0.02, 0.3, 0.07, PALE)
	_arch_ring(south, cut, 0.3, 0.42, 0.16, PALE * Color(0.85, 0.85, 0.85, 1.0))
	for k in range(2):
		var c := Vector3(0.9, 0.2 - k * 0.2, HALF + 0.3 + k * 0.42)
		_stone(Transform3D(), c, Vector3(2.0 + 0.3 * k, 0.22, 0.62), _tone(PALE), 0.03)
	KIT.quad(
		st,
		Vector3(0.1, 0.31, HALF),
		Vector3(1.7, 0.31, HALF),
		Vector3(1.7, 0.5, HALF - 1.6),
		Vector3(0.1, 0.5, HALF - 1.6),
		CORE * DULL,
		Vector3.UP
	)
	# One leaf still hangs, inward, by its lower strap.
	var hang := Basis(Vector3.UP, 1.0) * Basis(Vector3.BACK, -0.16)
	_door_leaf(Transform3D(hang, Vector3(0.3, 0.42, HALF - 0.5)), 2.1)


## Half an oak door, its foot at the origin and its hinge on the left: planks, two straps.
func _door_leaf(xf: Transform3D, high: float) -> void:
	for k in range(4):
		var tall := high * (0.78 + 0.075 * k)
		if k == 2:
			tall *= 0.84  # stove in
		var c := Vector3(0.1 + k * 0.19, tall * 0.5, 0.0)
		KIT.box(st, xf, c, Vector3(0.175, tall, 0.07), _tone(OAK, 0.2))
	for y: float in [0.35, 1.3]:
		KIT.box(st, xf, Vector3(0.36, y, 0.045), Vector3(0.72, 0.09, 0.03), IRON)


# --- what fell -------------------------------------------------------------------------


## The belfry stage: two sides of it and the corner between, one side with its window. It
## dropped straight and leans where its foot drove in.
func _fallen_belfry() -> void:
	var lean := Basis(Vector3.UP, 0.16) * Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.BACK, 0.17)
	var xf := Transform3D(lean, _gp(-4.55, -3.9, -0.1))
	var south := xf * Transform3D(Basis(), Vector3(0, 0, 1.2))
	var east := xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.5, 0, 0))
	var cut := [-0.95, 0.45, 0.6, 2.25, false]
	_wall(south, _steps([-1.7, 1.2, -1.3, 2.1, -0.95, 2.6, 0.9, 2.9, 1.5]), [cut], 0.7, -0.8)
	_twin_light(south, cut)
	_jambs(south, cut, Vector2(2.1, 2.25))
	_stone(south, Vector3(-0.25, 0.53, 0.0), Vector3(1.8, 0.15, 0.34), _tone(PALE), 0.01)
	_stone(south, Vector3(-0.2, 2.36, 0.06), Vector3(1.8, 0.14, 0.26), _tone(PALE), 0.02)
	_wall(east, _steps([-0.5, 2.5, 0.2, 1.7, 0.8, 0.9, 1.3]), [], 0.7, -0.8)
	_quoins(xf, Vector2(1.5, 1.2), Vector2(-1, -1), Vector2(-0.3, 3.2))
	_heap(Vector2(-4.4, -5.3), Vector3(1.9, 0.8, 0.5), -0.1, 20)
	_heap(Vector2(-2.5, -4.2), Vector3(1.4, 1.2, 0.5), 0.0, 26)


## A length of corner that came down whole and lies on its side, its quoins uppermost.
func _fallen_corner() -> void:
	# Its own up, lying, points to the yard and a little down.
	var up := Vector3(-0.7, 0.3, 0.55).normalized()
	var side := Vector3.UP.cross(up).normalized()
	var xf := Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), _gp(-0.9, -4.6, 0.5))
	xf.basis = Basis(up, 0.3) * xf.basis
	KIT.box(st, xf, Vector3(0, 0, 0), Vector3(1.25, 2.2, 1.1), STONE)
	var edge := Vector2(0.625, -0.55) if (xf.basis.z).y < 0.0 else Vector2(0.625, 0.55)
	_quoins(xf, edge, Vector2(-1, -signf(edge.y)), Vector2(-1.1, 1.25), 0.4)
	for k in range(9):
		var c := Vector3(rng.randf_range(-0.45, 0.45), 1.1, rng.randf_range(-0.4, 0.4))
		KIT.rubble(st, xf * c, Vector3(0.24, 0.16, 0.22), CORE, rng)
	_heap(Vector2(-1.0, -4.9), Vector3(1.7, 1.1, 0.4), 0.3, 16)


## A stretch of parapet thrown furthest: it lies on its inner face against the rest, two
## stepped merlons toward the yard.
func _fallen_parapet() -> void:
	var up := Vector3(0.12, -0.3, 0.93).normalized()
	var face := Vector3(0.1, 1.0, 0.5)
	var side := up.cross(face).normalized()
	var xf := Transform3D(Basis(side, up, side.cross(up)), _gp(-2.0, -6.2, 0.55))
	for x: float in [-1.5, -0.75, 0.0, 0.75, 1.5]:
		for y: float in [-0.62, -0.2]:
			if x > 1.0 and y < -0.5:
				continue
			var off := 0.18 if y < -0.5 else 0.0
			_stone(xf, Vector3(x + off, y, 0), Vector3(0.73, 0.4, 0.5), _tone(BLOCK * DULL), 0.03)
	_stone(xf, Vector3(0, 0.05, 0), Vector3(3.8, 0.11, 0.64), _tone(PALE), 0.02)
	for m: float in [-1.15, 1.1]:
		for k in range(3):
			var high := 0.95 if k == 1 else 0.42
			if m > 0.0 and k == 2:
				high = 0.2  # knocked off
			var c := Vector3(m + (k - 1) * 0.42, 0.1 + high * 0.5, 0)
			_stone(xf, c, Vector3(0.41, high, 0.48), _tone(BLOCK), 0.015)
			if high > 0.3:
				c.y = 0.15 + high
				_stone(xf, c, Vector3(0.5, 0.12, 0.62), _tone(PALE), 0.015)


# --- what hung the bell ------------------------------------------------------------------


func _bell_gear() -> void:
	# The headstock: an oak baulk, a hump where the cannons sat, its iron straps, a gudgeon.
	var stock := Transform3D(
		Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.05), _gp(4.75, -7.45, 0.22)
	)
	KIT.box(st, stock, Vector3.ZERO, Vector3(2.1, 0.36, 0.4), OAK)
	KIT.box(st, stock, Vector3(0, 0.26, 0), Vector3(1.15, 0.2, 0.36), OAK * 1.1)
	for x: float in [-0.48, -0.2, 0.2, 0.48]:
		KIT.box(st, stock, Vector3(x, 0.08, 0), Vector3(0.1, 0.62, 0.47), IRON)
	for x: float in [-1.0, 1.0]:
		KIT.box(st, stock, Vector3(x * 0.95, 0, 0), Vector3(0.12, 0.4, 0.44), IRON)
		_bar([stock * Vector3(x * 1.0, 0, 0), stock * Vector3(x * 1.28, 0, 0)], 0.07, 0.06, 7, IRON)
	# A trestle of the frame, thrown back on the rubble: its sill, one raked leg and the
	# stump of the other, the head that carried a gudgeon.
	var face := Vector3(0.5, 0.55, 0.75).normalized()
	var x := Vector3.UP.cross(face).normalized()
	var lie := Transform3D(Basis(x, face.cross(x), face), _gp(4.5, -5.6, 0.14))
	_timber(lie * Vector3(-1.5, 0, 0), lie * Vector3(1.6, 0, 0), 0.3, OAK, true)
	_timber(lie * Vector3(-1.05, 0.1, 0), lie * Vector3(-0.6, 1.75, 0), 0.25, OAK * 1.1)
	_timber(lie * Vector3(1.05, 0.1, 0), lie * Vector3(0.95, 0.6, 0), 0.25, SCORCHED, true)
	_timber(lie * Vector3(-0.95, 1.85, 0), lie * Vector3(0.35, 1.9, 0.05), 0.3, OAK, true)
	_wheel()
	# The clapper.
	var pts := _line([[1.4, -8.0, 0.1], [2.0, -7.85, 0.1], [2.5, -7.5, 0.14]], 2)
	_bar(pts, 0.05, 0.075, 7, IRON)
	var ball := pts[-1]
	var along := (pts[-1] - pts[-2]).normalized()
	for q: Array in [[-0.14, 0.1, 0.17], [0.0, 0.17, 0.15], [0.12, 0.15, 0.06]]:
		var from: float = q[0]
		_bar([ball + along * from, ball + along * (from + 0.14)], q[1], q[2], 9, IRON)
	_bar([ball + along * 0.24, ball + along * 0.42], 0.06, 0.04, 7, IRON)


## The wheel the rope ran on, leaning on the frame with a piece of its rim gone.
func _wheel() -> void:
	var r := 1.12
	var face := Vector3(0.62, 0.55, 0.6).normalized()
	var x := Vector3.UP.cross(face).normalized()
	var xf := Transform3D(Basis(x, face.cross(x), face), _gp(1.9, -6.6, 0.84))
	var n := 22
	for k in range(n):
		if k in [3, 4, 5]:
			continue
		var at: Array[Vector3] = []
		for j in range(2):
			var a := TAU * (k + j) / n
			at.append(Vector3(cos(a), sin(a), 0))
		var tone := _tone(OAK, 0.12)
		for side: float in [-0.085, 0.085]:  # two flanges, the groove dark between them
			var out := Vector3(0, 0, 0.045)
			var z := Vector3(0, 0, side)
			_ring_piece(xf, at, Vector2(r - 0.14, r), z - out, z + out, tone)
		_ring_piece(
			xf, at, Vector2(r - 0.14, r - 0.06), Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), CHAR
		)
		if k % 5 == 1:
			_ring_piece(
				xf, at, Vector2(r - 0.16, r + 0.02), Vector3(0, 0, -0.14), Vector3(0, 0, 0.14), IRON
			)
	for k in range(8):
		if k == 1:
			continue
		var d := Vector3(cos(TAU * (k + 0.25) / 8), sin(TAU * (k + 0.25) / 8), 0)
		KIT.beam(st, xf * (d * 0.1), xf * (d * (r - 0.1)), 0.1, _tone(OAK, 0.12))
	var hub := Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5), xf.origin)
	KIT.prism(st, hub, Vector3(0, -0.16, 0), 0.2, 0.2, 0.32, 8, OAK * 0.8, IRON)


func _ring_piece(
	xf: Transform3D, at: Array[Vector3], r: Vector2, back: Vector3, front: Vector3, col: Color
) -> void:
	var p: Array[Vector3] = []
	for z: Vector3 in [front, back]:
		for d in at:
			p.append(xf * (d * r.x + z))
			p.append(xf * (d * r.y + z))
	var out := xf.basis * (at[0] + at[1])
	KIT.quad(st, p[0], p[1], p[3], p[2], col, xf.basis.z)
	KIT.quad(st, p[1], p[3], p[7], p[5], col, out)
	KIT.quad(st, p[0], p[2], p[6], p[4], col, -out)


## The bell rope: from the headstock over the setts toward the bell, flat underfoot.
func _rope() -> void:
	var via := [
		[1.6, -6.9, 0.1],
		[0.7, -7.5, 0.035],
		[-0.3, -8.6, 0.035],
		[-1.0, -9.6, 0.035],
		[-1.3, -11.0, 0.035],
		[-2.4, -11.5, 0.035],
	]
	_bar(_line(via, 7), 0.045, 0.045, 5, ROPE)
	for k in range(4):  # its frayed end
		var a := _gp(-2.4, -11.5, 0.035)
		var b := _gp(-2.68 - 0.06 * (k % 2), -11.45 - 0.09 * k, 0.02)
		_bar([a, b], 0.018, 0.008, 3, ROPE)


# --- the bell ---------------------------------------------------------------------------


## The setts it smashed: bared earth and the stones heaved up round it, all inside its
## collider, and a few thrown flat beyond.
func _paving() -> void:
	var rim: Array[Vector3] = []
	for k in range(20):
		var v := Vector2.from_angle(TAU * k / 20.0) * rng.randf_range(1.15, 1.4)
		rim.append(_gp(v.x, v.y, 0.03))
	for k in range(20):
		KIT.tri(st, _gp(0, 0, 0.05), rim[k], rim[(k + 1) % 20], EARTH, Vector3.UP)
	for row: Array in [[30, 1.02, 1.12, 0.08, 0.3], [40, 1.26, 1.4, 0.02, 0.12]]:
		for k in range(row[0]):
			var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / float(row[0])
			var out := Vector3(cos(a), 0, -sin(a))
			var r := rng.randf_range(row[1], row[2])
			var tilt := Basis(out.cross(Vector3.UP).normalized(), rng.randf_range(0.05, 0.7))
			var turn := tilt * Basis(Vector3.UP, a + rng.randf_range(-0.4, 0.4))
			var size := Vector3(rng.randf_range(0.2, 0.34), 0.18, rng.randf_range(0.2, 0.3))
			var at := _gp(cos(a) * r, sin(a) * r, rng.randf_range(row[3], row[4]))
			_stone(Transform3D(turn, at), Vector3.ZERO, size, _tone(SETT, 0.2), 0.04)
	for k in range(9):
		var v := Vector2.from_angle(-2.4 + k * 0.5 + rng.randf() * 0.3) * rng.randf_range(1.75, 2.6)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		_stone(
			Transform3D(turn, _gp(v.x, v.y, 0.0)),
			Vector3.ZERO,
			Vector3(0.24, 0.13, 0.19),
			_tone(SETT),
			0.03
		)


func _bell() -> void:
	# It lies on its lip and its shoulder, so its mouth looks a little up at the camera.
	var mouth := Vector3(-0.42, 0.29, 0.92).normalized()
	var x := Vector3.UP.cross(mouth).normalized()
	var at := _gp(0, 0) + Vector3(-0.36, 1.0, 0.8)
	var xf := Transform3D(Basis(x, -mouth, x.cross(-mouth)), at)
	_bell_skin(xf)
	_bell_hollow(xf)
	_inscription(xf)
	_cannons(xf)


## Where the skin of the bell is at step k of its sides, at height y: the sides part at
## the crack, whose edges run up in a jagged line.
func _round(k: int, y: float) -> float:
	var open := 0.0
	var jag := 0.0
	if y < CRACK_HIGH:
		var left := 1.0 - y / CRACK_HIGH
		open = 0.12 * sqrt(left) + 0.16 * left * left
		jag = 0.09 * sin(y * 11.0) + 0.05 * sin(y * 23.0 + 1.0)
	var u := float(k) / BELL_SIDES
	var near := maxf(absf(u - 0.5) * 2.0 - 0.8, 0.0) * 5.0
	return CRACK_AT + open * 0.5 + u * (TAU - open) + jag * near


func _bell_skin(xf: Transform3D) -> void:
	var slopes: Array[Vector2] = []
	for i in range(PROFILE.size() - 1):
		var step := Vector2(PROFILE[i + 1][0] - PROFILE[i][0], PROFILE[i + 1][1] - PROFILE[i][1])
		slopes.append(Vector2(step.y, -step.x).normalized())
	for i in range(PROFILE.size() - 1):
		# Round where it is cast round, sharp at the edges of its mouldings.
		var ends: Array[Vector2] = [slopes[i], slopes[i]]
		if i > 0 and slopes[i].dot(slopes[i - 1]) > 0.8:
			ends[0] = (slopes[i] + slopes[i - 1]).normalized()
		if i < slopes.size() - 1 and slopes[i].dot(slopes[i + 1]) > 0.8:
			ends[1] = (slopes[i] + slopes[i + 1]).normalized()
		for k in range(BELL_SIDES):
			var at: Array[Vector3] = []
			var out: Array[Vector3] = []
			var cols := []
			for q: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 1]]:
				var r: float = PROFILE[i + q[1]][0]
				var y: float = PROFILE[i + q[1]][1]
				var a := _round(q[0], y)
				var dir := Vector3(cos(a), 0, sin(a))
				at.append(xf * (dir * r + Vector3(0, y, 0)))
				out.append(xf.basis * (dir * ends[q[1]].x + Vector3(0, ends[q[1]].y, 0)))
				cols.append(_patina(dir, r, y, out[-1].y))
			_smooth(at, out, cols)


## The colour of the metal: rubbed bright on the sound-bow and the edges of its bands,
## green where the wet stood, sooted from the fire that brought it down.
func _patina(dir: Vector3, r: float, y: float, up: float) -> Color:
	var spot := stain.get_noise_3d(dir.x * 1.4, y * 1.1, dir.z * 1.4) * 0.5 + 0.5
	var run := stain.get_noise_3d(dir.x * 4.0, y * 0.5 + 9.0, dir.z * 4.0) * 0.5 + 0.5
	var col := BRONZE.lerp(RUBBED, 0.18 * up + 0.1)
	col = col.lerp(SOOT, 0.55 * smoothstep(0.52, 0.72, run))
	col = col.lerp(GREEN, 0.9 * smoothstep(0.44, 0.6, spot))
	if y > 0.03 and y < 0.36:
		var strike := 1.0 - absf(y - 0.18) / 0.18
		col = col.lerp(RUBBED, 0.85 * clampf(strike, 0.0, 1.0))
	for band: float in [0.43, 1.315, 1.645]:
		if absf(y - band) < 0.03:
			col = col.lerp(RUBBED, 0.45)
		elif absf(y - band) < 0.05:
			col = col.lerp(SOOT, 0.5)
	return col * lerpf(0.55, 1.0, smoothstep(-0.7, 0.2, up)) * (1.0 if r > 0.0 else 0.9)


## Its inside, darker the deeper, the rim, and the raw metal in the crack.
func _bell_hollow(xf: Transform3D) -> void:
	var rows := [
		[1.03, 0.0], [0.99, 0.16], [0.86, 0.42], [0.7, 0.85], [0.6, 1.3], [0.5, 1.72], [0.0, 1.8]
	]
	var tones := [
		RUBBED, BRONZE * 0.9, BRONZE * 0.5, BRONZE * 0.24, SOOT * 0.5, SOOT * 0.35, SOOT * 0.3
	]
	for i in range(rows.size() - 1):
		for k in range(BELL_SIDES):
			var at: Array[Vector3] = []
			var out: Array[Vector3] = []
			var cols := []
			for q: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 1]]:
				var y: float = rows[i + q[1]][1]
				var a := _round(q[0], y)
				var dir := Vector3(cos(a), 0, sin(a))
				at.append(xf * (dir * float(rows[i + q[1]][0]) + Vector3(0, y, 0)))
				out.append(xf.basis * (dir * -0.94 + Vector3(0, -0.34, 0)))
				var c: Color = tones[i + q[1]]
				cols.append(Color(c.r, c.g, c.b, 0.0))
			_smooth(at, out, cols)
	for k: int in [0, BELL_SIDES]:  # both lips of the crack
		for i in range(12):
			var p: Array[Vector3] = []
			for q: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, METAL], [i, METAL]]:
				var a := _round(k, PROFILE[q[0]][1])
				var r: float = PROFILE[q[0]][0] - q[1]
				p.append(xf * Vector3(cos(a) * r, PROFILE[q[0]][1], sin(a) * r))
			var turn := CRACK_AT + (PI * 0.5 if k == BELL_SIDES else -PI * 0.5)
			var toward := xf.basis * Vector3(-cos(turn), 0, -sin(turn))
			KIT.quad(st, p[0], p[1], p[2], p[3], RUBBED * 1.15, -toward)


## The raised band round its shoulder: strokes in groups along a stem, as ogham is cut, a
## pattern and no word.
func _inscription(xf: Transform3D) -> void:
	var a := -0.9
	var k := 0
	while a < 3.4:
		var count: int = [3, 1, 4, 2, 5, 2, 3][k % 7]
		var side: int = [1, 0, -1, 1, 0, -1, 0][k % 7]
		for i in range(count):
			var y := Vector2(1.39, 1.58)
			if side != 0:
				y = Vector2(1.47, 1.58) if side > 0 else Vector2(1.39, 1.5)
			_raised(xf, Vector2(a, a + 0.05), y)
			a += 0.095
		a += 0.13
		k += 1
	a = -0.9
	while a < 3.4:
		_raised(xf, Vector2(a, a + 0.13), Vector2(1.475, 1.495))
		a += 0.13


func _raised(xf: Transform3D, a: Vector2, y: Vector2) -> void:
	var p: Array[Vector3] = []
	for r: float in [0.672, 0.62]:
		for q: Vector2 in [
			Vector2(a.x, y.x), Vector2(a.y, y.x), Vector2(a.y, y.y), Vector2(a.x, y.y)
		]:
			p.append(xf * Vector3(cos(q.x) * r, q.y, sin(q.x) * r))
	var middle := (p[4] + p[6]) * 0.5
	KIT.quad(st, p[0], p[1], p[2], p[3], RUBBED * 0.85, p[0] - xf * Vector3(0, y.x, 0))
	for k in range(4):
		var j := (k + 1) % 4
		KIT.quad(st, p[k], p[j], p[j + 4], p[k + 4], BRONZE * 0.6, (p[k] + p[j]) * 0.5 - middle)


## The six loops it hung by round a stump, one torn away, and the chain that still holds
## on to them; the Bell-carrier drags its twin.
func _cannons(xf: Transform3D) -> void:
	_bar([xf * Vector3(0, 1.9, 0), xf * Vector3(0, 2.2, 0)], 0.15, 0.13, 9, BRONZE)
	KIT.prism(st, xf, Vector3(0, 2.18, 0), 0.16, 0.12, 0.06, 9, BRONZE, RUBBED)
	for k in range(6):
		var a := TAU * k / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var loop: Array[Vector3] = []
		for q: Array in [[0.4, 1.88], [0.43, 2.05], [0.36, 2.19], [0.22, 2.22], [0.12, 2.15]]:
			loop.append(xf * (d * float(q[0]) + Vector3(0, q[1], 0)))
		if k == 1:
			loop = loop.slice(0, 2)
		_bar(loop, 0.06, 0.055, 7, BRONZE if k % 2 else BRONZE.lerp(GREEN, 0.4))
	var hang := xf * Vector3(-0.3, 2.15, 0.1)
	var foot := _gp(-0.75, 1.5, 0.08)
	var run: Array[Vector3] = [hang, hang.lerp(foot, 0.5) + Vector3(0, -0.1, 0)]
	var via := [
		[-0.75, 1.5, 0.07],
		[-1.3, 1.95, 0.07],
		[-2.0, 1.6, 0.07],
		[-2.6, 1.0, 0.07],
		[-3.3, 1.25, 0.07]
	]
	run.append_array(_line(via, 6))
	var gone := 0.0
	var flip := false
	for i in range(run.size() - 1):
		var long := run[i].distance_to(run[i + 1])
		while gone < long:
			_link(run[i].lerp(run[i + 1], gone / long), run[i + 1] - run[i], flip)
			flip = not flip
			gone += 0.235
		gone -= long


func _link(at: Vector3, along: Vector3, flip: bool) -> void:
	along = along.normalized()
	var side := along.cross(Vector3.UP).normalized().rotated(along, 0.65 if flip else -0.35)
	var pts: Array[Vector3] = []
	for k in range(9):
		var a := TAU * k / 8.0
		pts.append(at + along * cos(a) * 0.155 + side * sin(a) * 0.085)
	_bar(pts, 0.028, 0.028, 4, IRON * 1.3)
