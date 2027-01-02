extends RefCounted
## The Solasi's college (World & Levels tool, not shipped): 26 m of laid stone along the
## garth with the library still burning behind five deep windows, each broken its own way.
## Local axes of the front: +x plan north, +z out of the wall toward the garth, y up.
##
## References: the concept pack 2026-12-26-act4-solasi-quarter (tall fire-lit windows under
## a half-fallen roof) and the roofless friary at Kilmallock, Co. Limerick (splayed
## lancets, buttresses with set-offs). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const LAID := preload("res://tools/world/levels/solasi_masonry.gd")
const WINDOWS := preload("res://tools/world/levels/solasi_windows.gd")
const ASHLAR := LAID.ASHLAR
const DRESSED := LAID.DRESSED
const JOINT := LAID.JOINT
const CHAR := LAID.CHAR
const COAL := LAID.COAL
const SLATE := Color(0.15, 0.155, 0.175, 0.12)
const HALF := 13.0
const TOP := 9.0
const THICK := WINDOWS.THICK
const BAYS := WINDOWS.BAYS
const OUTER := WINDOWS.OUTER
const DOOR := {"a": 0.66, "sill": 0.0, "spring": 1.75, "apex": 2.75}
const DOOR_X := 7.5
## Where the roof has fallen in, along the front.
const OPEN_FROM := -1.0
const OPEN_TO := 9.0

var w: RefCounted
var st: SurfaceTool
var lit: SurfaceTool
var fire: SurfaceTool
var rng: RandomNumberGenerator
var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.0, 0, 0))


func _init(works: RefCounted) -> void:
	w = works
	st = works.st
	lit = works._lit()
	fire = works._fire()
	rng = works.rng


func build() -> void:
	_wall()
	_band()
	for k in range(6):
		if k != 4:
			_buttress(-12.5 + k * 5.0, 3.1 if k == 2 else 7.9)
	_porch()
	WINDOWS.new(w, xf).build()
	_parapet()
	_shell()
	_roof()
	_inside()
	_litter()


## How the fire in the windows shows on the front at (x, y): [light, soot].
func _shine(x: float, y: float) -> Vector2:
	var light := 0.0
	var soot := 0.0
	for c: float in BAYS:
		var off := absf(x - c)
		if off > 3.0:
			continue
		var d := maxf(off - OUTER["a"], 0.0) + maxf(OUTER["sill"] - y, 0.0)
		if y > OUTER["spring"]:
			d = maxf(off - LAID.half_at(OUTER, y), 0.0)
		light = maxf(light, 0.46 * clampf(1.0 - d / 1.3, 0.0, 1.0))
		if y > 5.0:
			var wide := clampf(1.25 - off / 1.7, 0.0, 1.0)
			soot = maxf(soot, wide * clampf((y - 4.8) * 0.5, 0.0, 1.0))
	return Vector2(light, soot)


func _face_stone(at: Transform3D, r: Rect2, out: float, tone: Color, shift: Vector3) -> void:
	var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var uv := []
	for q: Vector2 in p:
		var v := shift.y * q.x + shift.x
		uv.append(_shine(v, q.y) * Vector2(1.0 - shift.z, 1.0))
	var t := rng.randf_range(0.72, 1.16)
	var warm := rng.randf_range(0.94, 1.04)
	var col := Color(tone.r * t * warm, tone.g * t, tone.b * t / warm, tone.a)
	LAID.stone(lit, at, p, out, 0.045, col, uv)


## The wall's face, course by course, ending at each window's own dressed stones.
func _wall() -> void:
	var y := -1.0
	while y < 8.0:
		var y1 := y + rng.randf_range(0.44, 0.62)
		for stop: float in [0.72, 2.0, 8.05]:
			if y < stop - 0.01 and y1 > stop - 0.25:
				y1 = stop
		if y > 0.7 and y < 1.9:
			y = 2.0
			continue
		var from := -HALF
		for c: float in BAYS + [HALF]:
			var last := c == HALF
			var b0 := c if last else c - LAID.half_at(OUTER, y)
			var b1 := c if last else c - LAID.half_at(OUTER, y1)
			var f1 := from
			if from > -HALF:
				var was := c - 5.0 if not last else float(BAYS[4])
				f1 = was + LAID.half_at(OUTER, y1)
			var bed := [
				xf * Vector3(from, y, 0),
				xf * Vector3(b0, y, 0),
				xf * Vector3(b1, y1, 0),
				xf * Vector3(f1, y1, 0)
			]
			var dull := Vector2(0.1, 0.3)
			LAID.quad(lit, bed, JOINT, xf.basis.z, [dull, dull, dull, dull])
			var hole0 := LAID.half_at(OUTER, y)
			var sides := Vector2(0.1 if from > -HALF and hole0 > 0.0 else 0.0, 0.1)
			if last or hole0 <= 0.0:
				sides.y = 0.0
			_course(from + sides.x, b0 - sides.y, y, y1)
			from = c + LAID.half_at(OUTER, y)
		y = y1


func _course(x0: float, x1: float, y0: float, y1: float) -> void:
	var x := x0
	while x < x1 - 0.05:
		var wide := rng.randf_range(0.65, 1.35)
		if x1 - x < wide * 1.45:
			wide = x1 - x
		var r := Rect2(x + 0.012, y0 + 0.012, wide - 0.024, y1 - y0 - 0.024)
		_face_stone(xf, r, rng.randf_range(0.02, 0.07), ASHLAR, Vector3(0, 1, 0))
		x += wide


## The Solasi's device along the wall under the windows, a star over a lens, between two
## projecting strings. Cut big, for the camera stands forty metres off.
func _band() -> void:
	for s: Array in [[0.72, 0.16], [1.84, 0.2]]:
		var x := -HALF
		while x < HALF - 0.1:
			var l := minf(rng.randf_range(1.2, 2.0), HALF - x)
			var chipped := rng.randf_range(0.6, 0.8) if rng.randf() < 0.15 else 1.0
			var t := rng.randf_range(0.88, 1.1)
			var c := Vector3(x + l * 0.5, s[0] + 0.07, 0.0)
			var col := Color(DRESSED.r * t, DRESSED.g * t, DRESSED.b * t, 0.21)
			LAID.slab(
				lit, xf, c, Vector3(l - 0.03, 0.15, s[1] * 2.0 * chipped), col, Vector2(0.3, 0)
			)
			x += l
	var x := -HALF
	while x < HALF - 0.01:
		var p := [
			xf * Vector3(x, 0.78, -0.02),
			xf * Vector3(x + 1.0, 0.78, -0.02),
			xf * Vector3(x + 1.0, 1.86, -0.02),
			xf * Vector3(x, 1.86, -0.02)
		]
		var t := rng.randf_range(0.5, 0.62)
		var uv := Vector2(0.16, 0.0)
		LAID.quad(
			lit,
			p,
			Color(ASHLAR.r * t, ASHLAR.g * t, ASHLAR.b * t, 0.21),
			xf.basis.z,
			[uv, uv, uv, uv]
		)
		x += 1.0
	for c: float in BAYS:
		_device(Vector3(c + 0.45, 1.36, 0.0))


## One to a bay, set to the side the buttresses leave in view: a star standing over a long
## lens seen from its edge, on a sunk panel. Worn, for the windows are what the eye should
## find.
func _device(c: Vector3) -> void:
	var glow := Vector2(0.24, 0)
	var uvs := [glow, glow, glow, glow]
	var up := Vector3(0, 0, 0.02)
	var star := c + Vector3(0, 0.14, 0)
	var sunk := [Vector3(-1.1, -0.49, 0), Vector3(1.1, -0.49, 0), Vector3(1.1, 0.49, 0)]
	sunk = (sunk + [Vector3(-1.1, 0.49, 0)]).map(func(q: Vector3) -> Vector3: return c + q)
	LAID.quad(lit, _on_wall(sunk), _tint(ASHLAR, 0.36), xf.basis.z, uvs)
	for k in range(16):
		var u := Vector3(sin(TAU * k / 16), cos(TAU * k / 16), 0)
		var v := Vector3(sin(TAU * (k + 1) / 16), cos(TAU * (k + 1) / 16), 0)
		var r0 := 0.17 if k % 2 == 1 else (0.36 if k % 4 == 0 else 0.29)
		var r1 := 0.17 if k % 2 == 0 else (0.36 if (k + 1) % 4 == 0 else 0.29)
		var peak := star + Vector3(0, 0, 0.15)
		var ray := [star + u * r0 + up, star + v * r1 + up, peak, peak]
		var tone := 1.2 if k % 2 == 1 else 0.8
		LAID.quad(lit, _on_wall(ray), _tint(DRESSED, tone), xf.basis.z, uvs)
	# Two bowed faces that meet in sharp ends.
	var low := c + Vector3(0, -0.34, 0.02)
	for k in range(8):
		var x0 := lerpf(-0.85, 0.85, k / 8.0)
		var x1 := lerpf(-0.85, 0.85, (k + 1) / 8.0)
		var h0 := 0.14 * (1.0 - pow(x0 / 0.85, 2.0))
		var h1 := 0.14 * (1.0 - pow(x1 / 0.85, 2.0))
		var ridge := [low + Vector3(x1, 0, h1 * 0.9), low + Vector3(x0, 0, h0 * 0.9)]
		for s: float in [-1.0, 1.0]:
			var edge := [low + Vector3(x0, s * h0, 0), low + Vector3(x1, s * h1, 0)]
			var tone := 1.1 if s > 0.0 else 0.7
			LAID.quad(lit, _on_wall(edge + ridge), _tint(DRESSED, tone), xf.basis.z, uvs)


func _on_wall(p: Array) -> Array:
	return p.map(func(q: Vector3) -> Vector3: return xf * q)


static func _tint(c: Color, t: float) -> Color:
	return Color(c.r * t, c.g * t, c.b * t, c.a)


## A buttress in three stages, each drawn in under a sloped weathering. One has lost the
## stages over its first.
func _buttress(x: float, height: float) -> void:
	var stages := [[-1.0, 3.1, 1.3, 0.48], [3.1, 5.8, 0.88, 0.45], [5.8, 7.9, 0.48, 0.42]]
	for i in range(3):
		var s: Array = stages[i]
		if s[0] >= height:
			_broken_top(x, s[0], stages[i - 1][2])
			return
		_pier(x, s)
		var next: float = stages[i + 1][2] if i < 2 else 0.04
		_weathering(x, s[1], s[2], next, s[3])


func _pier(x: float, s: Array) -> void:
	var half: float = s[3]
	var z: float = s[2]
	KIT.column(
		st, xf, x - half + 0.03, x + half - 0.03, 0.0, z - 0.03, s[0], s[1], s[1], JOINT, JOINT
	)
	var front := xf * Transform3D(Basis(), Vector3(x, 0, z - 0.04))
	# Its own x runs out of the wall, so its stones are laid along the buttress's depth.
	var flank := (
		xf
		* Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x - half + 0.04, 0, 0))
	)
	var n := roundi((s[1] - s[0]) / 0.5)
	for k in range(n):
		var y0 := lerpf(s[0], s[1], float(k) / n) + 0.012
		var h: float = (s[1] - s[0]) / n - 0.024
		var cut := half * 2.0 * (0.36 if k % 2 == 0 else 0.64) - half
		if rng.randf() < 0.3:
			cut = half
		for q: Array in [[-half, cut], [cut, half]]:
			if q[1] - q[0] > 0.1:
				var r := Rect2(q[0] + 0.01, y0, q[1] - q[0] - 0.02, h)
				_face_stone(front, r, 0.06, DRESSED, Vector3(x, 1, 0.3))
		var along := z * (0.62 if k % 2 == 0 else 0.4) if z > 0.8 else z
		for q: Array in [[0.0, along], [along, z]]:
			if q[1] - q[0] > 0.1:
				var r := Rect2(q[0] + 0.01, y0, q[1] - q[0] - 0.02, h)
				_face_stone(flank, r, 0.06, ASHLAR, Vector3(x - half, 0, 0.2))


func _weathering(x: float, y: float, z0: float, z1: float, half: float) -> void:
	var a := half + 0.07
	var out := z0 + 0.1
	var rise := (out - z1) * 1.05
	var t := rng.randf_range(0.95, 1.15)
	var col := Color(DRESSED.r * t, DRESSED.g * t, DRESSED.b * t, 0.21)
	var dim := Vector2(0.12, 0)
	var uv := [dim, dim, dim, dim]
	var low := [Vector3(x - a, y, out), Vector3(x + a, y, out)]
	var lip := [Vector3(x - a, y + 0.13, out), Vector3(x + a, y + 0.13, out)]
	var head := [Vector3(x - a, y + 0.13 + rise, z1), Vector3(x + a, y + 0.13 + rise, z1)]
	var foot := Vector3(x - a, y, 0)
	LAID.quad(lit, [xf * low[0], xf * low[1], xf * lip[1], xf * lip[0]], col, xf.basis.z, uv)
	LAID.quad(
		lit,
		[xf * lip[0], xf * lip[1], xf * head[1], xf * head[0]],
		col,
		xf.basis * Vector3(0, 1, 1),
		uv
	)
	LAID.quad(
		lit, [xf * foot, xf * low[0], xf * lip[0], xf * head[0]], col, xf.basis * Vector3.LEFT, uv
	)


func _broken_top(x: float, y: float, z: float) -> void:
	for k in range(7):
		var at := Vector3(x + rng.randf_range(-0.3, 0.3), y + 0.05, rng.randf_range(0.1, z - 0.2))
		KIT.rubble(st, xf * at, Vector3(0.32, 0.26, 0.3), Color(0.44, 0.41, 0.37, 1.0), rng)


## The door stands in a gabled porch where the fifth buttress would be.
func _porch() -> void:
	var deep := 0.72
	var half := 1.02
	var at := xf * Transform3D(Basis(), Vector3(DOOR_X, 0, deep))
	var flank := (
		xf
		* Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(DOOR_X - half, 0, 0))
	)
	var hood := 4.3
	for k in range(9):
		var y0 := -0.5 + k * 0.5
		var y1 := y0 + 0.5
		var reach := minf(half, (hood - 0.2 - y0) * 0.674)
		var hole := LAID.half_at(DOOR, maxf(y0, 0.0)) + (0.1 if y0 < DOOR["apex"] else 0.0)
		for s: float in [-1.0, 1.0]:
			if reach - hole < 0.1:
				continue
			var x0 := minf(s * hole, s * reach)
			_face_stone(
				at, Rect2(x0 + 0.01, y0, reach - hole - 0.02, 0.48), 0.05, ASHLAR, Vector3(4, 0, 0)
			)
			var bed := [
				at * Vector3(s * LAID.half_at(DOOR, maxf(y0, 0.0)), y0, 0),
				at * Vector3(s * reach, y0, 0),
				at * Vector3(s * reach, y1, 0),
				at * Vector3(s * LAID.half_at(DOOR, maxf(y1, 0.0)), y1, 0)
			]
			LAID.quad(st, bed, JOINT, xf.basis.z)
		if y0 < 2.5:
			_face_stone(flank, Rect2(0.0, y0, deep, 0.48), 0.03, ASHLAR, Vector3(4, 0, 0))
	# The gable behind its stones, whole from the crown of the arch up.
	var peak := at * Vector3(0, hood + 0.05, 0.015)
	var eaves := [at * Vector3(-1.05, 2.78, 0.015), at * Vector3(1.05, 2.78, 0.015)]
	LAID.quad(st, [eaves[0], eaves[1], peak, peak], _tint(ASHLAR, 0.7), xf.basis.z)
	# Two steep coping slabs over it.
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * (half + 0.16), 2.65, 0)
		var head := Vector3(0, hood + 0.1, 0)
		var out := Vector3(0, 0, 0.14)
		var back := Vector3(0, 0, -deep)
		var thick := Vector3(0, 0.24, 0)
		var n := at.basis * Vector3(s, 0.8, 0)
		LAID.quad(
			st,
			[
				at * (foot + out + thick),
				at * (head + out + thick),
				at * (head + back + thick),
				at * (foot + back + thick)
			],
			DRESSED,
			n
		)
		LAID.quad(
			st,
			[
				at * (foot + out),
				at * (head + out),
				at * (head + out + thick),
				at * (foot + out + thick)
			],
			DRESSED,
			at.basis.z
		)
	var inner := {"a": 0.5, "sill": 0.0, "spring": 1.75, "apex": 2.55}
	LAID.frame(lit, at, [DOOR, inner, 4, 0.24], 0.9, rng, 0.35)
	var back := [
		at * Vector3(-1.0, 0, -0.9),
		at * Vector3(1.4, 0, -0.9),
		at * Vector3(1.4, 2.7, -0.9),
		at * Vector3(-1.0, 2.7, -0.9)
	]
	LAID.quad(
		fire,
		back,
		[Color(1, 0.3, 0, 0), Color(1, 0.3, 0, 0), Color(1, 0, 0, 0), Color(1, 0, 0, 0)],
		at.basis.z
	)
	# What is left of the door leaf, leaning on its jamb.
	for k in range(3):
		var tall := [1.9, 1.35, 0.7][k] as float
		LAID.slab(
			st, at, Vector3(0.38 - k * 0.24, tall * 0.5, -0.62), Vector3(0.21, tall, 0.08), CHAR
		)
	for k in range(3):
		var c := Vector3(DOOR_X - 0.05, 0.1 - 0.07 * k, 0.55 + 0.3 * k)
		LAID.slab(st, xf, c, Vector3(2.0 + 0.3 * k, 0.5 - 0.14 * k, 0.34), DRESSED)


# --- over and behind the wall -----------------------------------------------------


## How much the parapet has lost at x: nothing at the ends, all of it where the roof fell.
func _lost(x: float) -> float:
	var gap := smoothstep(OPEN_FROM - 2.2, OPEN_FROM + 0.5, x) * smoothstep(OPEN_TO + 1.0, 5.0, x)
	return clampf(gap * 1.1 + rng.randf_range(-0.3, 0.2), 0.0, 1.0)


func _parapet() -> void:
	var x := -HALF
	while x < HALF - 0.1:
		var l := minf(rng.randf_range(0.9, 1.4), HALF - x)
		var t := rng.randf_range(0.85, 1.12)
		var col := Color(DRESSED.r * t, DRESSED.g * t, DRESSED.b * t, 0.21)
		var soot := _shine(x + l * 0.5, 7.9) * Vector2(0, 1)
		LAID.slab(
			lit, xf, Vector3(x + l * 0.5, 8.16, -0.33), Vector3(l - 0.02, 0.2, 1.2), col, soot
		)
		LAID.slab(lit, xf, Vector3(x + l * 0.5, 7.94, 0.02), Vector3(0.24, 0.26, 0.3), col, soot)
		var lost := _lost(x + l * 0.5)
		var top := snappedf(lerpf(TOP - 0.14, 8.26, lost), 0.3)
		if top > 8.3:
			var h := top - 8.26
			LAID.slab(
				lit,
				xf,
				Vector3(x + l * 0.5, 8.26 + h * 0.5, -0.4),
				Vector3(l - 0.02, h, 0.86),
				col,
				soot
			)
		if lost < 0.12:
			var c := Vector3(x + l * 0.5, TOP - 0.06, -0.4)
			LAID.slab(st, xf, c, Vector3(l - 0.02, 0.18, 1.14), DRESSED)
		elif rng.randf() < 0.6:
			var at := xf * Vector3(x + l * 0.5, top + 0.1, -0.4)
			KIT.rubble(st, at, Vector3(0.34, 0.2, 0.3), Color(0.42, 0.39, 0.35, 1.0), rng)
		x += l


## The gables, the far wall and the back of the front, which carry the sun's shadow.
func _shell() -> void:
	var body := Color(0.4, 0.38, 0.35, 1.0)
	KIT.column(st, xf, -HALF, HALF, -9.0, -8.2, -1.5, TOP, TOP, body, JOINT)
	for s: float in [-1.0, 1.0]:
		var x0 := HALF * s - (THICK if s > 0.0 else 0.0)
		for k in range(6):
			var z0 := -9.0 + 1.5 * k
			var high := func(z: float) -> float: return TOP + 4.9 * (1.0 - absf(z + 4.5) / 4.5)
			var gable: float = high.call(z0 + 0.75) + 0.25
			KIT.column(st, xf, x0, x0 + THICK, z0, z0 + 1.5, -1.5, gable, gable, body, DRESSED)
	# The wall between the windows, seen by the sun only.
	var from := -HALF
	for c: float in BAYS + [HALF + 1.3]:
		var to := minf(c - 1.3, HALF)
		KIT.quad(
			st,
			xf * Vector3(from, -1, -THICK),
			xf * Vector3(to, -1, -THICK),
			xf * Vector3(to, 8.2, -THICK),
			xf * Vector3(from, 8.2, -THICK),
			JOINT,
			-xf.basis.z
		)
		from = c + 1.3


func _slope(x: float, v: float, lift := 0.0) -> Vector3:
	return xf * Vector3(x, lerpf(TOP - 0.35, TOP + 4.7, v) + lift, lerpf(-0.45, -4.5, v))


func _roof() -> void:
	for run: Array in [[-HALF - 0.1, OPEN_FROM, 1.0], [OPEN_TO, HALF + 0.1, -1.0]]:
		for r in range(8):
			var a: float = run[0]
			var b: float = run[1]
			var bite := rng.randf_range(-0.9, 0.7)
			if run[2] > 0.0:
				b += bite
			else:
				a += bite
			var x := a
			while x < b - 0.05:
				var l := minf(rng.randf_range(1.2, 2.0), b - x)
				var lift := rng.randf_range(0.03, 0.12)
				var t := rng.randf_range(0.8, 1.25)
				var col := Color(SLATE.r * t, SLATE.g * t, SLATE.b * t, 0.12)
				var v0 := r / 8.0 - 0.02
				var v1 := (r + 1) / 8.0
				var p := [
					_slope(x, v0, lift), _slope(x + l, v0, lift), _slope(x + l, v1), _slope(x, v1)
				]
				LAID.quad(st, p, col, Vector3.UP)
				LAID.quad(st, [p[0], p[1], _slope(x + l, v0), _slope(x, v0)], CHAR, xf.basis.z)
				LAID.quad(
					st,
					[p[0], p[3], _slope(x, v1, -0.1), _slope(x, v0)],
					CHAR,
					xf.basis * Vector3.LEFT
				)
				x += l
		# The far slope only keeps the sun off.
		KIT.quad(
			st,
			xf * Vector3(run[0], TOP, -9.2),
			xf * Vector3(run[1], TOP, -9.2),
			xf * Vector3(run[1], TOP + 4.7, -4.5),
			xf * Vector3(run[0], TOP + 4.7, -4.5),
			SLATE,
			xf.basis * Vector3(0, 1, -1)
		)
	# Charred couples over the gap, no two broken at the same height.
	for k in range(9):
		var x := OPEN_FROM + 0.4 + k * 1.15 + rng.randf_range(-0.15, 0.15)
		var t := rng.randf_range(0.25, 0.75) if k % 4 != 1 else 1.0
		var head := _slope(x + rng.randf_range(-0.2, 0.2), t)
		KIT.beam(st, _slope(x, 0.0), head, 0.24, CHAR)
		KIT.rubble(fire, head, Vector3(0.15, 0.13, 0.15), COAL, rng)
		var far := xf * Vector3(x, TOP - 0.2, -8.6)
		var up := rng.randf_range(0.5, 1.0) if k % 4 != 1 else 1.0
		KIT.beam(st, far, far.lerp(xf * Vector3(x, TOP + 4.4, -4.5), up), 0.24, CHAR)
	KIT.beam(st, xf * Vector3(-1.6, TOP + 4.5, -4.5), xf * Vector3(2.4, TOP + 3.9, -4.5), 0.3, CHAR)
	KIT.beam(st, _slope(-1.6, 0.5, -0.1), _slope(3.4, 0.44, -0.2), 0.2, CHAR)


## Seen over the broken parapet: burned presses along the far wall, and a stretch of roof
## lying where it slid down against them.
func _inside() -> void:
	for i in range(7):
		for j in range(4):
			var x := -1.0 + i * 2.0
			var y := j * 2.25
			var p := [
				xf * Vector3(x, y, -8.15),
				xf * Vector3(x + 2, y, -8.15),
				xf * Vector3(x + 2, y + 2.25, -8.15),
				xf * Vector3(x, y + 2.25, -8.15)
			]
			var low := Vector2(0.8 - j * 0.2, 0.3 + j * 0.15)
			var high := Vector2(0.6 - j * 0.2, 0.45 + j * 0.15)
			LAID.quad(lit, p, Color(0.36, 0.33, 0.3, 1.0), xf.basis.z, [low, low, high, high])
	for k in range(3):
		var at := (
			xf
			* Transform3D(
				Basis(Vector3.BACK, [0.0, -0.05, 0.12][k]), Vector3(1.4 + k * 4.6, 0, -7.7)
			)
		)
		for s: float in [-1.35, 1.35]:
			LAID.slab(st, at, Vector3(s, 3.1, 0), Vector3(0.2, 6.2, 0.7), CHAR)
		for j in range(5):
			var y := 1.5 + j * 1.15
			LAID.slab(st, at, Vector3(0, y, 0), Vector3(2.7, 0.14, 0.7), CHAR)
			var x := -1.2
			while x < 1.0 and rng.randf() < 0.85:
				var l := rng.randf_range(0.3, 0.8)
				var h := rng.randf_range(0.5, 0.85)
				var col := CHAR.lerp(Color(0.3, 0.13, 0.08, 0), rng.randf())
				LAID.slab(st, at, Vector3(x + l * 0.5, y + h * 0.5, 0.05), Vector3(l, h, 0.5), col)
				x += l + rng.randf_range(0.03, 0.4)
	var slide := Transform3D(
		Basis(Vector3.UP, 0.16) * Basis(Vector3.RIGHT, 0.78), Vector3(5.6, 4.6, -5.6)
	)
	for r in range(6):
		var at := xf * slide
		var z := -2.4 + r * 0.8
		var a := -2.2 + rng.randf_range(-0.5, 0.6)
		var b := 2.2 + rng.randf_range(-0.6, 0.5)
		var p := [
			at * Vector3(a, 0.0, z),
			at * Vector3(b, 0.0, z),
			at * Vector3(b, 0.12, z + 0.86),
			at * Vector3(a, 0.12, z + 0.86)
		]
		LAID.quad(st, p, SLATE, Vector3.UP)
		LAID.slab(st, at, Vector3((a + b) * 0.5, 0.02, z + 0.86), Vector3(b - a, 0.12, 0.05), CHAR)
	for k in range(16):
		var at := xf * Vector3(rng.randf_range(-1, 9), 0.2, rng.randf_range(-7.0, -3.0))
		KIT.rubble(fire, at, Vector3(0.5, 0.3, 0.45), COAL, rng)


## What came down along the foot of the wall: parapet stones, and books thrown clear.
func _litter() -> void:
	for k in range(11):
		var x := lerpf(-3.0, 6.0, rng.randf())
		var at := xf * Vector3(x, 0.16, rng.randf_range(0.5, 1.9))
		var s := rng.randf_range(0.24, 0.46)
		KIT.rubble(st, at, Vector3(s, s * 0.6, s * 0.8), Color(0.46, 0.43, 0.38, 1.0), rng)
	for k in range(24):
		var at := xf * Vector3(rng.randf_range(-HALF, HALF), 0.1, rng.randf_range(0.6, 2.2))
		w._book(at, rng.randf() * TAU)
