extends RefCounted
## The five windows of the Solasi's college (World & Levels tool, not shipped): pointed,
## cut deep into the wall, the burning library behind them, and each ruined its own way.
## They share their laid frame, drip mould, sloping sill and mullion. Axes: see
## solasi_college.gd. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const LAID := preload("res://tools/world/levels/solasi_masonry.gd")
const EYE := LAID.EYE
const DRESSED := LAID.DRESSED
const CHAR := LAID.CHAR
const COAL := LAID.COAL
const LEAD := Color(0.07, 0.07, 0.08, 0.0)
const THICK := 0.9
## How deep a window is cut. Seen from the side, a deeper splay would hide the fire.
const DEEP := 0.62
## Their middles along the front.
const BAYS := [-10.0, -5.0, 0.0, 5.0, 10.0]
## The window's opening in the wall's face and, narrower, at the back of its splay.
const OUTER := {"a": 1.5, "sill": 2.0, "spring": 5.2, "apex": 7.7}
const INNER := {"a": 1.28, "sill": 2.25, "spring": 5.2, "apex": 7.45}
## The middle of the wall's thickness, where mullions and lead stand, and the fire.
const LEAD_Z := -0.36
const FIRE_Z := -2.5

var w: RefCounted
var st: SurfaceTool
var lit: SurfaceTool
var fire: SurfaceTool
var rng: RandomNumberGenerator
var xf: Transform3D


func _init(works: RefCounted, wall: Transform3D) -> void:
	w = works
	st = works.st
	lit = works._lit()
	fire = works._fire()
	rng = works.rng
	xf = wall


func build() -> void:
	_whole_window(BAYS[0])
	_fallen_window(BAYS[1])
	_book_window(BAYS[2])
	_sagging_window(BAYS[3])
	_beam_window(BAYS[4])


## What every window has: its laid frame, a drip mould, a sloping sill and the fire.
func _window(c: float, heat: float, back := FIRE_Z) -> Transform3D:
	var at := xf * Transform3D(Basis(), Vector3(c, 0, 0))
	LAID.frame(lit, at, [OUTER, INNER, 6, 0.34], DEEP, rng, 0.74)
	for s: float in [-1.0, 1.0]:
		var was := Vector3.ZERO
		for k in range(7):
			var y := lerpf(OUTER["spring"], OUTER["apex"], sin(PI * 0.5 * k / 6.0))
			var up: float = (y - OUTER["spring"]) / (OUTER["apex"] - OUTER["spring"])
			var n := Vector2(s, up * 1.25).normalized() * 0.42
			var p := Vector3(s * LAID.half_at(OUTER, y) + n.x, y + n.y, 0.13)
			if k == 6:
				p = Vector3(0, OUTER["apex"] + 0.44, 0.13)
			if k > 0:
				_bar(at, was, p, 0.15, 0.13, 0.05)
			was = p
	for k in range(3):
		var x0 := -OUTER["a"] + k * 1.0
		var p := [
			at * Vector3(x0 + 0.015, 2.0, 0.2),
			at * Vector3(x0 + 0.985, 2.0, 0.2),
			at * Vector3(x0 + 0.985, 2.27, -DEEP),
			at * Vector3(x0 + 0.015, 2.27, -DEEP)
		]
		var near := Vector2(0.35, 0)
		var far := Vector2(0.72, 0)
		LAID.quad(lit, p, LAID.RUDDY, at.basis * Vector3(0, 1, 0.3), [near, near, far, far])
	_blaze(at, heat, back)
	return at


## The fire, well back in the room: yellow only in its bed, deep red round the edges. It
## is set over and down by as much as the camera's slant moves it behind the opening.
func _blaze(at: Transform3D, heat: float, back: float) -> void:
	var slant := -back - DEEP
	var phase := rng.randf() * TAU
	var nx := 8
	var ny := 9
	var g := []
	for j in range(ny + 1):
		for i in range(nx + 1):
			var x := lerpf(-1.7, 1.7, float(i) / nx)
			var v := float(j) / ny
			var y := lerpf(2.0, 7.6, v)
			var edge := smoothstep(0.0, 0.55, LAID.half_at(INNER, y) + 0.1 - absf(x))
			var lick := 0.12 * sin(x * 3.1 + phase) + 0.08 * sin(x * 7.3 + phase * 2.0)
			var hot := lerpf(0.72, 0.06, clampf(v * 1.35 - lick, 0.0, 1.0)) * heat
			g.append([at * Vector3(x + slant, y - slant, back), Color(1, hot * edge, 0, 0)])
	for j in range(ny):
		for i in range(nx):
			var k := j * (nx + 1) + i
			var c := [g[k], g[k + 1], g[k + nx + 2], g[k + nx + 1]]
			LAID.quad(
				fire,
				c.map(func(q: Array) -> Vector3: return q[0]),
				c.map(func(q: Array) -> Color: return q[1]),
				at.basis.z
			)


## A length of moulded stone in the plane of a window: a flat face and two chamfers.
func _bar(at: Transform3D, a: Vector3, b: Vector3, wide: float, deep: float, light := 0.3) -> void:
	var along := (b - a).normalized()
	var side := Vector3(-along.y, along.x, 0) * wide * 0.5
	var back := Vector3(0, 0, -deep)
	var uv := Vector2(light, 0.1)
	var uvs := [uv, uv, uv, uv]
	LAID.quad(
		lit,
		[
			at * (a - side * 0.4),
			at * (b - side * 0.4),
			at * (b + side * 0.4),
			at * (a + side * 0.4)
		],
		DRESSED,
		at.basis.z,
		uvs
	)
	for s: float in [-1.0, 1.0]:
		var n := at.basis * (side * s + Vector3(0, 0, wide * 0.3))
		LAID.quad(
			lit,
			[
				at * (a + side * s * 0.4),
				at * (b + side * s * 0.4),
				at * (b + side * s + back),
				at * (a + side * s + back)
			],
			DRESSED,
			n,
			uvs
		)


func _mullion(at: Transform3D, top: float) -> void:
	var y := 2.2
	while y < top - 0.05:
		var y1 := minf(y + 0.8, top)
		var off := rng.randf_range(-0.015, 0.015)
		_bar(at, Vector3(off, y, LEAD_Z), Vector3(off, y1 - 0.02, LEAD_Z), 0.3, 0.26)
		y = y1


## The head of one light, side s, and with it half the eye over both. `keep` is how much
## of it still hangs there, from the wall inward.
func _tracery(at: Transform3D, s: float, keep: float) -> void:
	var light := {"a": 0.6, "sill": 2.0, "spring": 4.9, "apex": 5.95}
	for side: float in [-1.0, 1.0]:
		if side * s < 0.0 and keep < 1.0:
			continue
		var was := Vector3.ZERO
		for k in range(5):
			var y := lerpf(light["spring"], light["apex"], sin(PI * 0.5 * k / 4.0))
			var p := Vector3(s * 0.62 + side * LAID.half_at(light, y), y, LEAD_Z)
			if k > 0 and float(k) / 4.0 <= keep + 0.01:
				_bar(at, was, p, 0.17, 0.2)
			was = p
	if keep >= 1.0:
		for k in range(7):
			var a := PI * 0.5 - s * PI * k / 7.0
			var b := PI * 0.5 - s * PI * (k + 1) / 7.0
			var o := Vector3(0, 6.25, LEAD_Z)
			_bar(
				at,
				o + Vector3(cos(a), sin(a), 0) * 0.4,
				o + Vector3(cos(b), sin(b), 0) * 0.4,
				0.17,
				0.2
			)


## Leaded glass in one light, side s: quarries set on their points, in rows from `y0` to
## `y1`. `bend` moves a knot of the net; `glass` is the share of quarries still in it.
func _leads(
	at: Transform3D, s: float, y0: float, y1: float, glass: float, bend := Callable()
) -> void:
	var light := {"a": 0.58, "sill": 2.0, "spring": 4.9, "apex": 5.9}
	var dx := 0.37
	var dy := 0.31
	var rows := int((y1 - y0) / dy)
	var knot := func(i: float, j: int) -> Vector3:
		var y := y0 + j * dy
		var lim := maxf(LAID.half_at(light, y), 0.02)
		var p := Vector3(s * 0.62 + clampf(i * dx, -lim, lim), y, LEAD_Z - 0.1)
		return bend.call(p) if bend.is_valid() else p
	for j in range(rows):
		var first := -2.0 if j % 2 == 0 else -1.5
		for m in range(5 if j % 2 == 0 else 4):
			var i := first + m
			for side: float in [-0.5, 0.5]:
				if absf(i + side) > 2.0:
					continue
				var a: Vector3 = knot.call(i, j)
				var b: Vector3 = knot.call(i + side, j + 1)
				if a.distance_to(b) < 0.08:
					continue
				var thin := Vector3(0.026, 0, 0)
				LAID.quad(
					st,
					[at * (a - thin), at * (a + thin), at * (b + thin), at * (b - thin)],
					LEAD,
					EYE
				)
			if j + 2 <= rows and rng.randf() < glass:
				var pane := [
					knot.call(i, j),
					knot.call(i + 0.5, j + 1),
					knot.call(i, j + 2),
					knot.call(i - 0.5, j + 1)
				]
				var hot := rng.randf_range(0.0, 0.34) * (1.0 - float(j) / rows * 0.6)
				LAID.quad(
					fire,
					pane.map(func(q: Vector3) -> Vector3: return at * (q - Vector3(0, 0, 0.03))),
					Color(1, hot, 0, 0),
					EYE
				)


func _whole_window(c: float) -> void:
	var at := _window(c, 0.95)
	_mullion(at, 4.95)
	for s: float in [-1.0, 1.0]:
		_tracery(at, s, 1.0)
	_leads(at, -1.0, 2.3, 5.9, 0.8)
	_leads(at, 1.0, 3.5, 5.9, 0.7)


## Its mullion snapped and its tracery came down: the widest and hottest of the five.
func _fallen_window(c: float) -> void:
	var at := _window(c, 1.02)
	_mullion(at, 3.25)
	_bar(at, Vector3(-0.02, 3.2, LEAD_Z), Vector3(0.05, 3.5, LEAD_Z), 0.16, 0.16)
	_tracery(at, 1.0, 0.75)
	_tracery(at, -1.0, 0.5)
	# The eye of the window lies broken on the sill and on the ground below.
	for k in range(4):
		var a := 0.3 + k * 0.42
		var o := Vector3(0.75, 1.95, -0.25)
		_bar(
			at,
			o + Vector3(cos(a), sin(a), 0) * 0.55,
			o + Vector3(cos(a + 0.42), sin(a + 0.42), 0) * 0.55,
			0.19,
			0.18
		)
	for k in range(5):
		var p := at * Vector3(rng.randf_range(-1.1, 1.3), 0.15, rng.randf_range(0.5, 1.5))
		KIT.rubble(st, p, Vector3(0.42, 0.16, 0.2), DRESSED * Color(1, 1, 1, 4.0), rng)


## Shelves gave way behind it and the folios slid against the mullion and over the sill.
func _book_window(c: float) -> void:
	var at := _window(c, 1.0)
	_mullion(at, 4.95)
	_tracery(at, 1.0, 1.0)
	_tracery(at, -1.0, 0.5)
	var y := 1.1
	var x := 1.35
	for k in range(13):
		var thick := rng.randf_range(0.2, 0.32)
		var wide := rng.randf_range(0.75, 1.1)
		var turn := Basis(Vector3.BACK, 0.05 + k * 0.022 + rng.randf_range(-0.05, 0.05))
		var lie := at * Transform3D(turn, Vector3(x, y + thick * 0.5, -1.35))
		var col := CHAR.lerp(Color(0.2, 0.07, 0.04, 0), rng.randf() * 0.6)
		LAID.slab(st, lie, Vector3.ZERO, Vector3(wide, thick - 0.03, 0.5), col)
		x -= rng.randf_range(0.0, 0.07)
		y += thick
	# One shelf came down across the stack.
	KIT.beam(st, at * Vector3(-0.35, 1.5, -1.5), at * Vector3(1.9, 3.1, -1.2), 0.24, CHAR)
	for k in range(4):
		var p := at * Vector3(0.25 + k * 0.3, 2.33 + 0.09 * (k % 2), -0.35 + 0.1 * (k % 3))
		w._book(p, 0.5 + k * 1.3)


## The heat softened its leads: the net hangs out over the sill like a wet cloth.
func _sagging_window(c: float) -> void:
	var at := _window(c, 1.0)
	_mullion(at, 4.95)
	_tracery(at, 1.0, 1.0)
	_tracery(at, -1.0, 1.0)
	_leads(at, 1.0, 4.4, 5.9, 0.6)
	_leads(
		at,
		-1.0,
		2.9,
		5.6,
		0.3,
		func(p: Vector3) -> Vector3:
			var t := clampf((5.3 - p.y) / 2.4, 0.0, 1.0)
			var sway := (p.x + 0.62) * 0.35 * t
			return p + Vector3(0.3 * t * t - sway, -0.75 * t * t + absf(sway) * 0.7, 0.75 * t * t)
	)


## A charred roof timber came through it and rests on the sill.
func _beam_window(c: float) -> void:
	# The gable stands close behind this one: its fire burns nearer, to show whole.
	var at := _window(c, 0.95, -1.35)
	_mullion(at, 2.9)
	_tracery(at, 1.0, 0.5)
	_tracery(at, -1.0, 0.75)
	KIT.beam(st, at * Vector3(0.6, 4.2, -1.3), at * Vector3(-0.35, 2.05, 0.75), 0.3, CHAR)
	# Its broken half lies alongside it. Laid across, the two would read as a cross.
	KIT.beam(st, at * Vector3(0.95, 3.0, -1.2), at * Vector3(0.5, 2.05, 0.3), 0.22, CHAR)
	KIT.rubble(fire, at * Vector3(-0.36, 2.02, 0.78), Vector3(0.17, 0.17, 0.12), COAL, rng)
