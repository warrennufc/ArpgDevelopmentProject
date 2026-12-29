extends RefCounted
## The capital's ring walls and mural towers, one stone at a time where the camera sees
## stone by stone: along the top (World & Levels tool, not shipped).
##
## A wall is one unbroken run along its line, mitred at every bend, so no joint shows
## between lengths of it. Below, its faces are plain and city_stone.gdshader draws the
## courses. Its top is built:
##   - whole, it carries a flagged wall-walk, a kerb on the town side and a breast wall
##     with stepped merlons under coping slabs on the field side;
##   - broken, it goes down course by course, the squared stones of its two faces still
##     lying in their beds and the rubble core sunk between them.
## Heights obey the camera rule (dress_city's cap_at): no wall hides walked ground.
##
## References: the stepped Irish merlons of Cahir and Kilmallock; the facing-and-core
## section of the broken town walls at Fethard and Athenry; the Rathsolas approach
## concept pack. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")

## Height of one course, as city_stone.gdshader draws it.
const COURSE := 0.44
## About how long a facing stone is, metres.
const STONE_LONG := 0.62
## How far the wall's foot stands out and how high it reaches.
const PLINTH := Vector2(0.25, 0.9)
## A broken wall never stands lower than this, or the town would lie open.
const LOWEST := 2.2
## The most the top may climb from one facing stone to the next.
const CLIMB := COURSE * 2.0
## Merlons: one every so many metres, how long, and the height of the breast wall, the
## merlon and its middle step over the wall-walk.
const MERLON_EVERY := 2.3
const MERLON_LONG := 1.35
const BREAST := 0.34
const MERLON := 0.92
const MERLON_STEP := 1.2
const PARAPET_THICK := 0.55
## A mural tower: half its width, and how thick its walls are.
const TOWER_HALF := 3.4
const TOWER_THICK := 1.1

## Lime and earth between the stones; and how city_stone.gdshader is told that a block was
## dressed by a mason (no bed lines, or a small slab reads as planed wood).
const BED := Color(0.25, 0.225, 0.19, 0.25)
const DRESSED := 0.21
const MOSS := Color(0.2, 0.21, 0.13, 0.25)

var d: Object  # the city dresser
var rng := RandomNumberGenerator.new()
var broken_line := FastNoiseLite.new()

# The run being built: stations along its line.
var _at := PackedVector2Array()  # on the line, plan
var _out := PackedVector2Array()  # a metre toward the field, mitred at bends
var _run := PackedFloat32Array()  # metres from its start
# Its lengths between stations, one facing stone each.
var _foot := PackedFloat32Array()
var _top := PackedFloat32Array()
var _whole := PackedByteArray()
var _half := 1.2
# Where it goes when it is part of a landmark, and how far that space lies from the zone's.
var _into: SurfaceTool
var _shift := Vector3.ZERO


func _init(dresser: Object) -> void:
	d = dresser
	broken_line.frequency = 0.11
	broken_line.fractal_octaves = 2


# --- a wall -------------------------------------------------------------------


## `points` run along the wall, [x, y] on the plan. `broken` says which of its two ends
## was thrown down, so that it steps down to the ground there.
func wall(wall_name: String, points: Array, height: float, thick: float, broken: Array) -> void:
	rng.seed = hash(wall_name)
	broken_line.seed = hash(wall_name) % 100000
	var line := PackedVector2Array()
	for p: Array in points:
		line.append(Vector2(p[0], p[1]))
	_stake(line, false, (d.get("town") as Rect2).get_center())
	_half = thick * 0.5
	_find_heights(height, broken)
	_raise(false)
	_lay_top(false)


## A square tower on the wall at p, roofless. Whole, it has battlements all round.
func tower(p: Vector2, whole_height: float) -> void:
	rng.seed = hash(Vector2i(p * 10.0))
	broken_line.seed = rng.seed % 100000
	var r := TOWER_HALF - TOWER_THICK * 0.5
	var line := PackedVector2Array(
		[p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(r, r), p + Vector2(-r, r)]
	)
	line.append(line[0])
	_stake(line, true, p)
	_half = TOWER_THICK * 0.5
	_find_heights(whole_height, [false, false])
	_raise(true)
	_lay_top(true)
	_floor(p)
	_loops(p)


## A round tower at `at` in the space of `st`, which is `p` on the plan. Broken, it is
## thrown down to an uneven rim no higher than `height`, whatever the camera rule allows.
func drum(
	st: SurfaceTool,
	at: Transform3D,
	p: Vector2,
	radius: float,
	thick: float,
	height: float,
	whole: bool
) -> void:
	rng.seed = hash(Vector2i(p * 10.0))
	broken_line.seed = rng.seed % 100000
	var line := PackedVector2Array()
	var sides := ceili(TAU * radius / STONE_LONG)
	for k in range(sides):
		line.append(p + Vector2.from_angle(TAU * k / sides) * (radius - thick * 0.5))
	line.append(line[0])
	_into = st
	_shift = at.origin - Vector3(p.x, d.call("ground", p.x, p.y), -p.y)
	_stake(line, true, p)
	_half = thick * 0.5
	var level: float = d.call("ground", p.x, p.y)
	_foot.resize(sides)
	_top.resize(sides)
	_whole.resize(sides)
	for i in range(sides):
		_foot[i] = level
		_whole[i] = 1 if whole else 0
		_top[i] = level + height
		if not whole:
			var drop := broken_line.get_noise_1d(_run[i]) * 0.5 + 0.5
			var up := height - drop * minf(height * 0.45, 2.6) - rng.randf() * 0.3
			_top[i] = floorf((level + maxf(up, 0.9)) / COURSE) * COURSE
	_raise(true)
	_lay_top(true)
	_floor(p, radius - thick)
	_into = null
	_shift = Vector3.ZERO


# --- the line -----------------------------------------------------------------


func _stake(line: PackedVector2Array, closed: bool, inside: Vector2) -> void:
	_at.clear()
	_out.clear()
	_run.clear()
	var last := line.size() - 1
	var outs := PackedVector2Array()
	var middle := (line[last / 2] + line[last / 2 + 1]) * 0.5
	var turn := (line[last / 2 + 1] - line[last / 2]).orthogonal()
	var to_field := 1.0 if turn.dot(middle - inside) > 0.0 else -1.0
	for i in range(last):
		outs.append((line[i + 1] - line[i]).normalized().orthogonal() * to_field)
	var gone := 0.0
	for i in range(last):
		var before := outs[i - 1] if i > 0 else (outs[last - 1] if closed else outs[0])
		var long := line[i].distance_to(line[i + 1])
		var n := maxi(1, roundi(long / STONE_LONG))
		for k in range(n):
			var t := float(k) / n
			if k > 0:
				t += rng.randf_range(-0.2, 0.2) / n
			_at.append(line[i].lerp(line[i + 1], t))
			_out.append(_mitre(before, outs[i]) if k == 0 else outs[i])
			_run.append(gone + t * long)
		gone += long
	_at.append(line[last])
	_out.append(_mitre(outs[last - 1], outs[0]) if closed else outs[last - 1])
	_run.append(gone)


static func _mitre(a: Vector2, b: Vector2) -> Vector2:
	var m := (a + b).normalized()
	return m / maxf(m.dot(a), 0.3)


## A point at `run` metres along the wall, `out` metres toward the field, at height y.
func _p(run: float, out: float, y: float) -> Vector3:
	var i := clampi(_run.bsearch(run) - 1, 0, _run.size() - 2)
	var t := inverse_lerp(_run[i], _run[i + 1], run)
	return _s(i, i + 1, t, out, y)


func _s(i: int, j: int, t: float, out: float, y: float) -> Vector3:
	var q := _at[i].lerp(_at[j], t) + _out[i].lerp(_out[j], t) * out
	return Vector3(q.x, y, -q.y) + _shift


func _outward(i: int) -> Vector3:
	var o := (_at[i + 1] - _at[i]).orthogonal().normalized()
	o = o if o.dot(_out[i]) > 0.0 else -o
	return Vector3(o.x, 0.0, -o.y)


# --- how high it stands ---------------------------------------------------------


func _find_heights(height: float, broken: Array) -> void:
	var n := _at.size() - 1
	_foot.resize(n)
	_top.resize(n)
	_whole.resize(n)
	var ground := PackedFloat32Array()
	for i in range(n):
		var m := (_at[i] + _at[i + 1]) * 0.5
		ground.append(d.call("ground", m.x, m.y))
	for i in range(n):
		# The wall-walk is level, whatever the ground does under it.
		var level := 0.0
		var lowest := ground[i]
		for k in range(-8, 9):
			var g := ground[clampi(i + k, 0, n - 1)]
			level += g / 17.0
			if absi(k) < 2:
				lowest = minf(lowest, g)
		_foot[i] = lowest
		var may := _may_stand(i)
		var left := INF
		for e in range(2):
			if broken[e]:
				left = minf(left, absf(_run[i] - (0.0 if e == 0 else _run[n])))
		_whole[i] = 1 if may >= height - 0.1 and left > 7.5 else 0
		if _whole[i] == 1:
			_top[i] = level + height
			continue
		var up := minf(may, height)
		if left < 7.5:
			up = minf(up, lerpf(1.0, height, smoothstep(0.0, 7.5, left)))
		up -= (broken_line.get_noise_1d(_run[i]) * 0.5 + 0.5) * 1.5 + rng.randf() * 0.3
		up = maxf(up, 0.9 if left < 5.0 else LOWEST)
		_top[i] = floorf((level + up) / COURSE) * COURSE
	# A top climbs a course or two from stone to stone, it never leaps.
	for pass_over in range(2):
		for k in range(1, n):
			var i := k if pass_over == 0 else n - 1 - k
			var beside := i - 1 if pass_over == 0 else i + 1
			if _top[i] > _top[beside] + CLIMB:
				_top[i] = _top[beside] + CLIMB
				_whole[i] = 0


## The most the wall may rise at a length of it before it hides walked ground.
func _may_stand(i: int) -> float:
	var may := 99.0
	for t: float in [0.0, 0.5, 1.0]:
		for side: float in [-1.0, 1.0]:
			var q := _at[i].lerp(_at[i + 1], t) + _out[i] * _half * side
			may = minf(may, d.call("cap_at", q.x, q.y))
	return may


# --- its faces ------------------------------------------------------------------


## The bed the top stones lie on: a course under a broken top, the walk itself if whole.
func _bed(i: int) -> float:
	return _top[i] if _whole[i] == 1 else _top[i] - COURSE


func _raise(closed: bool) -> void:
	var stone: Color = d.get("STONE")
	var dark: Color = d.get("STONE_DARK")
	var n := _at.size() - 1
	for i in range(n):
		var st := _stone_of(i)
		var bed := _bed(i)
		var foot := _foot[i] - 1.5
		var shelf := _foot[i] + PLINTH.y
		for side: float in [-1.0, 1.0]:
			var face := _outward(i) * side
			var e := _half * side
			var out := (_half + PLINTH.x) * side
			var up := minf(shelf, bed)
			_side(st, i, out, foot, up, dark, face)
			_side(st, i, e, up, bed, stone, face)
			KIT.quad(
				st,
				_s(i, i + 1, 0.0, out, up),
				_s(i, i + 1, 1.0, out, up),
				_s(i, i + 1, 1.0, e, minf(up + 0.2, bed)),
				_s(i, i + 1, 0.0, e, minf(up + 0.2, bed)),
				dark,
				face + Vector3.UP
			)
		KIT.quad(
			st,
			_s(i, i + 1, 0.0, -_half, bed),
			_s(i, i + 1, 1.0, -_half, bed),
			_s(i, i + 1, 1.0, _half, bed),
			_s(i, i + 1, 0.0, _half, bed),
			BED,
			Vector3.UP
		)
		if i + 1 < n:
			_riser(st, i + 1, bed, _bed(i + 1), stone, _along(i))
		elif closed:
			_riser(st, i + 1, bed, _bed(0), stone, _along(i))
		else:
			_riser(st, n, _foot[i] - 1.5, bed, stone, -_along(i))
	if not closed:
		_riser(_stone_of(0), 0, _foot[0] - 1.5, _bed(0), stone, _along(0))


func _along(i: int) -> Vector3:
	var a := (_at[i + 1] - _at[i]).normalized()
	return Vector3(a.x, 0.0, -a.y)


func _side(
	st: SurfaceTool, i: int, out: float, y0: float, y1: float, col: Color, face: Vector3
) -> void:
	KIT.quad(
		st,
		_s(i, i + 1, 0.0, out, y0),
		_s(i, i + 1, 1.0, out, y0),
		_s(i, i + 1, 1.0, out, y1),
		_s(i, i + 1, 0.0, out, y1),
		col,
		face
	)


## The step across the wall at station i, where it stands y0 high before and y1 after.
func _riser(st: SurfaceTool, i: int, y0: float, y1: float, col: Color, along: Vector3) -> void:
	if absf(y1 - y0) < 0.001:
		return
	KIT.quad(
		st,
		_s(i, i, 0.0, -_half, y0),
		_s(i, i, 0.0, _half, y0),
		_s(i, i, 0.0, _half, y1),
		_s(i, i, 0.0, -_half, y1),
		col,
		along * (-1.0 if y1 > y0 else 1.0)
	)


func _stone_of(i: int) -> SurfaceTool:
	return _tool((_at[i] + _at[i + 1]) * 0.5)


func _tool(p: Vector2) -> SurfaceTool:
	return _into if _into != null else d.call("st_at", "stone", p) as SurfaceTool


# --- its top --------------------------------------------------------------------


func _lay_top(closed: bool) -> void:
	var n := _at.size() - 1
	for i in range(n):
		if _whole[i] == 1:
			_wall_walk(i, closed)
		else:
			_broken_course(i)
	var long: float = _run[n]
	var count := floori(long / MERLON_EVERY)
	var every := long / maxi(count, 1)
	for k in range(count):
		var from := (k + 0.5) * every - MERLON_LONG * 0.5
		if _stands_whole(from - 0.2, from + MERLON_LONG + 0.2):
			_merlon(from)


## One stone of its own, laid between two stations of the wall, its edges a little worn.
func _block(
	st: SurfaceTool, run: Vector2, out: Vector2, y: Vector2, col: Color, worn: float
) -> void:
	var foot: Array[Vector3] = []
	var top: Array[Vector3] = []
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var r := lerpf(run.x, run.y, c.x)
		var o := lerpf(out.x, out.y, c.y)
		foot.append(_p(r, o, y.x))
		r += rng.randf_range(0.0, worn) * (1.0 - 2.0 * c.x)
		o += rng.randf_range(0.0, worn) * signf(out.y - out.x) * (1.0 - 2.0 * c.y)
		top.append(_p(r, o, y.y - rng.randf_range(0.0, worn)))
	var middle := (foot[0] + top[2]) * 0.5
	var shade := rng.randf_range(0.78, 1.16)
	var c4 := Color(col.r * shade, col.g * shade, col.b * shade, DRESSED)
	if worn == 0.0:
		c4 = col  # no single stone but a piece of coursed wall, its joints drawn by the shader
	elif rng.randf() < 0.12:
		c4 = Color(c4.r * 1.12, c4.g * 0.95, c4.b * 0.78, DRESSED)
	for k in range(4):
		var j := (k + 1) % 4
		var out_of := (foot[k] + foot[j]) * 0.5 - middle
		KIT.quad(st, foot[k], foot[j], top[j], top[k], c4, Vector3(out_of.x, 0.0, out_of.z))
	KIT.tri(st, top[0], top[1], top[2], c4, Vector3.UP)
	KIT.tri(st, top[0], top[2], top[3], c4, Vector3.UP)


## The top course of a broken wall: a stone of each face, most still in their beds, and
## the core between them, washed down below its faces.
func _broken_course(i: int) -> void:
	var st := _stone_of(i)
	var stone: Color = d.get("STONE")
	var dark: Color = d.get("STONE_DARK")
	var bed := _bed(i)
	var run := Vector2(_run[i], _run[i + 1])
	for side: float in [-1.0, 1.0]:
		if rng.randf() < 0.14:
			continue
		var deep := rng.randf_range(0.42, minf(0.72, _half * 0.8))
		var high := COURSE * rng.randf_range(0.72, 1.06)
		_block(
			st,
			Vector2(run.x + 0.012, run.y - 0.012),
			Vector2(_half + 0.015, _half - deep) * side,
			Vector2(bed, bed + high),
			stone,
			0.07
		)
	var core := _half - 0.5
	for k in range(4 if core > 0.4 else 1):
		var col := dark.lerp(stone, rng.randf() * 0.7)
		if rng.randf() < 0.2:
			col = MOSS
			col.a = 1.0
		KIT.rubble(
			st,
			_p(rng.randf_range(run.x, run.y), rng.randf_range(-core, core), bed + 0.1),
			Vector3(0.27, 0.12, 0.23) * rng.randf_range(0.7, 1.2),
			col,
			rng
		)


## The flags of the wall-walk, the kerb over the town and the breast wall on the field
## side. A tower's walls are too thin for flags: its floor is behind them.
func _wall_walk(i: int, thin: bool) -> void:
	var st := _stone_of(i)
	var stone: Color = d.get("STONE")
	var walk := _bed(i)
	var run := Vector2(_run[i] + 0.012, _run[i + 1] - 0.012)
	var breast := _half - PARAPET_THICK
	_block(st, run, Vector2(_half, breast), Vector2(walk, walk + BREAST - 0.1), stone, 0.0)
	var coped := Vector2(_half + 0.07, breast - 0.07)
	_block(st, run, coped, Vector2(walk + BREAST - 0.1, walk + BREAST), stone * 1.12, 0.03)
	if thin:
		return
	_block(
		st,
		run,
		Vector2(-_half - 0.09, -_half + 0.38),
		Vector2(walk - 0.16, walk + 0.12),
		stone,
		0.04
	)
	var flags := breast - (-_half + 0.4)
	var split := rng.randf_range(0.35, 0.65)
	var from := -_half + 0.4
	for part: Vector2 in [Vector2(0.0, split), Vector2(split, 1.0)]:
		var o := Vector2(from + flags * part.x + 0.012, from + flags * part.y - 0.012)
		var up := walk + rng.randf_range(0.03, 0.07)
		_block(st, run, o, Vector2(walk - 0.05, up), stone * 0.6, 0.015)


func _stands_whole(from: float, to: float) -> bool:
	for i in range(_whole.size()):
		if _run[i + 1] > from and _run[i] < to and _whole[i] == 0:
			return false
	return from > 0.0 and to < _run[_run.size() - 1]


## A stepped Irish merlon of three lengths, each course of it a stone, the coping slabs
## standing a hand's breadth proud. Some have lost their middle step, or more.
func _merlon(from: float) -> void:
	var stone: Color = d.get("STONE")
	var i := clampi(_run.bsearch(from + MERLON_LONG * 0.5) - 1, 0, _whole.size() - 1)
	var st := _stone_of(i)
	var walk := _bed(i)
	var lost := rng.randf()
	var third := MERLON_LONG / 3.0
	for k in range(3):
		var up := MERLON_STEP if k == 1 else MERLON
		if lost < 0.12:
			up = BREAST + rng.randf_range(0.1, 0.4)
		elif lost < 0.24 and k > 0:
			up = MERLON - rng.randf_range(0.1, 0.45)
		var run := Vector2(from + k * third, from + (k + 1) * third)
		var out := Vector2(_half, _half - PARAPET_THICK)
		var y := walk + up - 0.1
		_block(st, run, out, Vector2(walk + BREAST - 0.02, y), stone, 0.0)
		if lost < 0.12:
			continue
		var over := Vector2(run.x - 0.06, run.y + 0.06)
		if k == 0:
			over.y = run.y
		elif k == 2:
			over.x = run.x
		var slab := Vector2(_half + 0.07, _half - PARAPET_THICK - 0.07)
		_block(st, over, slab, Vector2(y, y + 0.11), stone * 1.2, 0.03)


# --- a tower's floor and loops ----------------------------------------------------


## What lies inside a tower's walls: its lead-stripped floor if it stands whole, else the
## fallen floors heaped inside, with charred joists across them.
func _floor(p: Vector2, round_half := 0.0) -> void:
	var st := _tool(p)
	var stone: Color = d.get("STONE")
	var r := round_half if round_half > 0.0 else TOWER_HALF - TOWER_THICK
	var lowest := INF
	var whole := true
	for i in range(_top.size()):
		lowest = minf(lowest, _bed(i))
		whole = whole and _whole[i] == 1
	var y := lowest - (0.05 if whole else 0.35)
	var middle := Vector3(p.x, y, -p.y) + _shift
	var n := _at.size() - 1
	for i in range(n):
		KIT.tri(st, middle, _s(i, i, 0.0, -_half, y), _s(i, i + 1, 1.0, -_half, y), BED, Vector3.UP)
	var share := r / 2.3
	for k in range(int((16 if whole else 40) * share * share)):
		var q := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r * 0.95
		if round_half <= 0.0:
			q = Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r)) * 0.86
		var big := rng.randf_range(0.2, 0.36) if whole else rng.randf_range(0.26, 0.5)
		# Fallen stone lies deepest against the walls.
		var heap := 0.0 if whole else q.length() / r * 0.3
		var at := middle + Vector3(q.x, big * 0.2 + heap, -q.y)
		KIT.rubble(st, at, Vector3(big, big * 0.45, big * 0.8), stone * 0.85, rng)
	for k in range(0 if whole or round_half > 0.0 else 3):
		var a := middle + Vector3(-r + 0.4 + k * 1.3, 0.5, -r * 0.8)
		var b := a + Vector3(rng.randf_range(0.2, 1.4), rng.randf_range(-0.3, 0.3), r * 1.5)
		KIT.beam(st, a, b, 0.2, d.get("CHAR"))


## Arrow loops on the two faces the camera sees, dressed round with paler stone.
func _loops(p: Vector2) -> void:
	var st: SurfaceTool = d.call("st_at", "stone", p)
	var g: float = d.call("ground", p.x, p.y)
	var opening: Color = d.get("OPENING")
	for face: Vector3 in [Vector3.BACK, Vector3.RIGHT]:
		var side := Vector3.UP.cross(face)
		var middle := Vector3(p.x, 0.0, -p.y) + face * TOWER_HALF
		var y := g + 2.0
		while y + 1.2 < _lowest_on(p, face):
			for part: Array in [[0.3, -0.14, 1.04, 0.012], [0.08, 0.0, 0.9, 0.02]]:
				var half: float = part[0]
				var at := middle + face * float(part[3])
				var col: Color = opening if half < 0.1 else (d.get("STONE") as Color) * 1.15
				col.a = 0.0 if half < 0.1 else 0.25
				KIT.quad(
					st,
					at - side * half + Vector3.UP * (y + float(part[1])),
					at + side * half + Vector3.UP * (y + float(part[1])),
					at + side * half + Vector3.UP * (y + float(part[2])),
					at - side * half + Vector3.UP * (y + float(part[2])),
					col,
					face
				)
			y += 3.0


## The lowest the tower's wall stands near the middle of the side that looks along `face`.
func _lowest_on(p: Vector2, face: Vector3) -> float:
	var want := p + Vector2(face.x, -face.z) * TOWER_HALF
	var low := INF
	for i in range(_top.size()):
		if ((_at[i] + _at[i + 1]) * 0.5).distance_to(want) < 1.4:
			low = minf(low, _bed(i))
	return low
