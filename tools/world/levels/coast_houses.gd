extends "res://tools/world/levels/coast_walls.gd"
## The house walls of Act 1 (World & Levels tool, not shipped), laid a stone at a time like
## the yard walls beside them (coast_walls.gd): Ballywrack's cabins and forge, and on the
## Drowned Strand the round tower and the herds' huts. Only the outside stones are laid,
## and only where the camera looks; behind them stands a dark heart that casts the shadow.
## References: the Ballywrack concept pack (01: rubble cabins, some limewashed); Irish
## byre-houses, clochans and round towers. Original work.

## How far a house stone stands out from the line of its wall, and how deep it is drawn.
const PROUD := 0.05
const DEEP := 0.34
## The dark heart stands this far in behind the line of the wall.
const BACK := 0.13
const LEAN := 0.14
## Mortar has washed out of a house wall: its joints stand wider open than a yard wall's.
const WIDER := 0.008
const LIME := Color(0.47, 0.455, 0.405)
const DRESSED := Color(0.335, 0.33, 0.31)
const SOOT := Color(0.42, 0.4, 0.39)


## Lays the outside stones of a wall along `path` (plan points x, z of its foot, metres).
## Whoever walks the path has the outside on the right. Only stretches the camera sees are
## laid. `o`:
##   top    how high the wall stands (metres along the path -> height)
##   lean   how far it has come in at a height (height -> metres), if it does
##   round  on a tower that narrows, the share of its girth left at a height
##   holes  doors, windows and lintels, [from, to, foot, top] along the path
##   scale  how much bigger than field stones these are
##   longest  the longest stone, metres
##   tone   colour of a stone (how far up the wall it lies, 0 to 1 -> Color)
##   lime   whether the wall was limewashed
##   rough  how little the stones were dressed, 1 for field stones
##   deeper  how much further the foot goes into the ground, metres
##   foot   where the stones begin, if not in the ground
func _lay_along(path: PackedVector2Array, o: Dictionary) -> void:
	var total := 0.0
	for i in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	for run: Vector2 in _in_view(path, total):
		_lay_run(path, run, o)


## The stretches of a path whose outside looks toward the camera, [from, to] in metres.
func _in_view(path: PackedVector2Array, total: float) -> Array[Vector2]:
	var eye := xf.basis.inverse() * TO_CAMERA
	var out: Array[Vector2] = []
	var from := -1.0
	var n := ceili(total / 0.08)
	for i in range(n + 1):
		var u := total * i / n
		var way := _spot(path, u)
		var seen := i < n and way.z * eye.x + way.w * eye.z > 0.02
		if seen and from < 0.0:
			from = maxf(u - 0.16, 0.0)
		elif not seen and from >= 0.0:
			out.append(Vector2(from, minf(u + 0.1, total)))
			from = -1.0
	return out


## A place on a path: x, z and the way its outside looks there.
func _spot(path: PackedVector2Array, u: float) -> Vector4:
	var at := _along(path, u)
	var way := (_along(path, u + 0.12) - _along(path, u - 0.12)).normalized()
	return Vector4(at.x, at.y, -way.y, way.x)


func _along(path: PackedVector2Array, u: float) -> Vector2:
	for i in range(path.size() - 1):
		var leg := path[i].distance_to(path[i + 1])
		if u <= leg or i == path.size() - 2:
			return path[i] + (path[i + 1] - path[i]) / maxf(leg, 0.001) * u
		u -= leg
	return path[0]


func _lay_run(path: PackedVector2Array, run: Vector2, o: Dictionary) -> void:
	var scale: float = o.get("scale", 1.0)
	var foot := INF
	for k in range(9):
		var q := _spot(path, lerpf(run.x, run.y, k / 8.0))
		foot = minf(foot, ground(q.x, q.y))
	foot = o.get("foot", maxf(foot, -1.5) - 0.08 - float(o.get("deeper", 0.0)))
	var rough: float = o.get("rough", 1.0)
	var holes := []
	for h: Array in o.get("holes", []):
		holes.append(
			[
				(h[0] - run.x) / scale,
				(h[1] - run.x) / scale,
				(h[2] - foot) / scale,
				(h[3] - foot) / scale
			]
		)
	var top := func(u: float) -> float:
		return (float(o["top"].call(run.x + u * scale)) - foot) / scale
	var longest: float = o.get("longest", 0.62)
	var long := (run.y - run.x) / scale
	for s: Array in DRY.lay(long, top, rng, longest / scale, holes, 0.8, 0.16 * rough):
		var big := s.map(func(v: float) -> float: return v * scale)
		var mid := DRY.heart(big)
		var y := foot + mid.y
		var u := run.x + mid.x
		var q := _spot(path, u)
		if y + (big[4] - big[2]) * 0.5 < ground(q.x, q.y) - 0.05:
			continue  # under the sod
		var left: float = o["round"].call(y) if o.has("round") else 1.0
		var half: float = (big[1] - big[0]) * 0.5 * left - WIDER
		for i in range(2, 6):
			big[i] += WIDER * (1.0 if i < 4 else -1.0)
		big[0] = mid.x - half
		big[1] = mid.x + half
		var came_in: float = o["lean"].call(y) if o.has("lean") else 0.0
		var out := Vector3(q.z, 0, q.w)
		var proud := PROUD + rng.randf_range(-0.03, 0.035) * rough  # no two faces in one plane
		var at := Vector3(q.x, y, q.y) - out * (came_in + DEEP * 0.5 - proud)
		var up := clampf((y - foot) / maxf(float(o["top"].call(u)) - foot, 0.5), 0.0, 1.0)
		var turn := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at)
		_house_stone(
			turn, DRY.planes(big, DEEP, rng, rough), o["tone"].call(up), o.get("lime", false)
		)


## One stone of a house wall. Limewash lies on it in a skin that the rain has taken off in
## patches, first from the foot and the corners that stand proud.
func _house_stone(at: Transform3D, planes: Array[Plane], tone: Color, lime: bool) -> void:
	var coat := rng.randf_range(0.88, 1.06)
	var skin := func(p: Vector3, n: Vector3, _i: int) -> Color:
		var lit := tone * lerpf(0.72, 1.12, smoothstep(-0.4, 0.9, n.y))
		if lime:
			var q := xf * p
			var kept: float = b.noise2.get_noise_3d(q.x * 13.0, q.y * 13.0, q.z * 13.0)
			kept += 0.4 * b.noise2.get_noise_3d(q.x * 60.0, q.y * 60.0, q.z * 60.0)
			kept += 0.3 * smoothstep(0.1, 0.9, p.y - ground(p.x, p.z)) - 0.1
			lit = lit.lerp(LIME * coat, 0.9 * smoothstep(-0.1, 0.12, kept))
		lit.a = SHORE.WORN
		return lit
	_draw_fine(at, planes, skin)


## A dressed stone: flat faces, its arrises worn.
func _dressed(at: Transform3D, half: Vector3, tone := DRESSED) -> void:
	tone *= rng.randf_range(0.66, 1.14)
	_house_stone(at, SPLIT.weathered(SPLIT.block(half, rng, 0.02, 1, 0.12), 0.03, rng), tone, false)


## A wall's own mix: grey field stones with dark basalt among them, and a rusty, a mossy or
## a pale one here and there, so that each stone reads on its own from the game camera.
func _house_tone(up: float) -> Color:
	var tone := _wall_tone(up) * rng.randf_range(0.74, 1.14)
	var pick := rng.randf()
	if pick < 0.2:
		tone = tone.lerp(BASALT * 1.25, 0.6)
	elif pick < 0.3:
		tone = tone * Color(1.18, 0.98, 0.76)
	elif pick < 0.38:
		tone = tone * Color(0.9, 1.0, 0.76)
	elif pick < 0.46:
		tone = tone * 1.22
	return tone


func _rope(from: Vector3, to: Vector3, thick: float) -> void:
	var all := st  # a rope net is a thousand triangles, and its shadow is a hair
	st = fine
	super(from, to, thick)
	st = all
	_any_fine = true


# --- cabins -------------------------------------------------------------------


func _cabin_walls(a: float, w: float, is_lit: bool, burnt: bool) -> void:
	var lime := rng.randf() < 0.45 and not burnt
	var state := rng.state  # the door and the roof keep the dice they always had
	var tone := LIMED if lime else RUBBLE
	if burnt:
		tone = Color(0.17, 0.165, 0.16, 1.0)
	var path := _round_rect(a, w, 0.7)
	var broken := func(u: float) -> float:
		return EAVES * (0.84 + 0.26 * sin(u * 1.3) + 0.12 * sin(u * 3.7 + 1.0))
	var whole := func(_u: float) -> float: return EAVES
	var top: Callable = broken if burnt else whole
	var x_at := _front_start(path, w) + a - 0.7  # the path's length where x is 0
	var door := _door_x(a)
	var win := a * 0.52
	var cuts := [[door - 0.52, door + 0.52, -1.0, 1.78], [win - 0.32, win + 0.32, 0.85, 1.45]]
	var holes := []
	for cut: Array in cuts:
		var from: float = x_at + cut[0]
		var to: float = x_at + cut[1]
		holes.append([from, to, cut[2] - 2.0 if cut[2] < 0.0 else cut[2], cut[3]])
		holes.append([from - 0.25, to + 0.25, cut[3], cut[3] + 0.2])  # the lintel
	_heart(path, top, cuts, x_at, tone)
	for cut: Array in cuts:
		_opening(cut, w, tone, is_lit, burnt)
	var after := rng.state
	rng.state = state
	var o := {
		"top": top,
		"lean": func(y: float) -> float: return LEAN * (y + 1.0) / (EAVES + 1.0),
		"holes": holes,
		"lime": lime,
		"tone": func(up: float) -> Color: return _house_tone(up) * (SOOT if burnt else Color.WHITE)
	}
	_lay_along(path, o)
	if burnt:  # no roof, so the far walls show their inside and all of them their tops
		var inner := _round_rect(a - THICK, w - THICK, 0.3)
		inner.reverse()
		o["holes"] = []
		o["lean"] = func(_y: float) -> float: return 0.0
		var girth := 2.0 * (a + w)
		o["top"] = func(u: float) -> float: return broken.call(girth - u)
		_lay_along(inner, o)
		_loose_top(path, broken, THICK, cuts, x_at)
	rng.state = after


## A rounded rectangle as a path with its outside on the right, starting at the back.
func _round_rect(a: float, c: float, r: float) -> PackedVector2Array:
	var ring := _loop(a, c, r)
	ring.reverse()
	# Start in the middle of the side that is turned furthest from the camera.
	var eye := xf.basis.inverse() * TO_CAMERA
	var first := 0
	for i in range(ring.size()):
		if ring[i].dot(Vector2(eye.x, eye.z)) < ring[first].dot(Vector2(eye.x, eye.z)):
			first = i
	var out := PackedVector2Array()
	for i in range(ring.size() + 1):
		out.append(ring[(first + i) % ring.size()])
	return out


## How far along the path the straight front (z = w) begins.
func _front_start(path: PackedVector2Array, w: float) -> float:
	var u := 0.0
	for i in range(path.size() - 1):
		if absf(path[i].y - w) < 0.001 and absf(path[i + 1].y - w) < 0.001:
			return u
		u += path[i].distance_to(path[i + 1])
	return u


## The wall behind the stones: dark, closed, with the door and window left open.
func _heart(path: PackedVector2Array, top: Callable, cuts: Array, x_at: float, tone: Color) -> void:
	var dark := tone * (0.62 if tone.a < 0.9 else 0.34)
	dark.a = 0.0
	var total := 0.0
	for i in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	var marks := [0.0, total]
	for i in range(1, ceili(total / 0.6)):
		marks.append(total * i / ceili(total / 0.6))
	for cut: Array in cuts:
		marks.append_array([x_at + cut[0], x_at + cut[1]])
	marks.sort()
	for i in range(marks.size() - 1):
		var u0: float = marks[i]
		var u1: float = marks[i + 1]
		if u1 - u0 < 0.001:
			continue
		var lifts := [[-1.0, 99.0]]
		for cut: Array in cuts:
			var x := (u0 + u1) * 0.5 - x_at
			if x > cut[0] and x < cut[1]:
				lifts = [[-1.0, cut[2]], [cut[3], 99.0]]
		var p := _along(path, u0)
		var q := _along(path, u1)
		var out := (q - p).normalized()
		out = Vector2(-out.y, out.x)
		for lift: Array in lifts:
			var hi := Vector2(minf(lift[1], top.call(u0)), minf(lift[1], top.call(u1)))
			if hi.x <= lift[0] or hi.y <= lift[0]:
				continue
			var at := func(on: Vector2, y: float) -> Vector3:
				var back := BACK + LEAN * (y + 1.0) / (EAVES + 1.0)
				return Vector3(on.x - out.x * back, y, on.y - out.y * back)
			var look := Vector3(out.x, 0, out.y)
			KIT.quad(
				st,
				at.call(p, lift[0]),
				at.call(q, lift[0]),
				at.call(q, hi.y),
				at.call(p, hi.x),
				dark,
				look
			)


## The broken top of a wall with nothing on it: loose stones, bedded in soot and rain.
func _loose_top(
	path: PackedVector2Array, top: Callable, thick: float, cuts: Array, x_at: float
) -> void:
	var total := 0.0
	for i in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	var u := 0.1
	while u < total:
		var q := _spot(path, u)
		var over := false
		for cut: Array in cuts:
			over = over or (u > x_at + cut[0] - 0.1 and u < x_at + cut[1] + 0.1)
		for row in range(0 if over else 2):
			var half := Vector3(rng.randf_range(0.14, 0.26), rng.randf_range(0.07, 0.13), 0.17)
			var back := thick * (0.3 + 0.42 * row)
			var out := Vector3(q.z, 0, q.w)
			var y: float = float(top.call(u)) + rng.randf_range(-0.05, 0.04)
			var turn := Basis.from_euler(
				Vector3(0, atan2(out.x, out.z) + rng.randf_range(-0.4, 0.4), rng.randfn() * 0.12)
			)
			var at := Transform3D(turn, Vector3(q.x, y, q.y) - out * back)
			_house_stone(at, SPLIT.block(half, rng, 0.15, 5, 0.4), _house_tone(1.0) * SOOT, false)
		u += rng.randf_range(0.28, 0.44)


func _weight(at: Vector3, size: Vector3) -> void:
	_fallen_stone(at, size, BLOCK)


## Three boards on two ledges, as a wright makes a shutter out of wreck planks.
func _shutter(mid: Vector3, size: Vector2) -> void:
	for k in range(3):
		var x := mid.x + (k - 1) * size.x / 3.0
		var tall := size.y + rng.randf_range(-0.05, 0.03)
		var board := Vector3(size.x / 3.0 - 0.015, tall, 0.04)
		var tone := OAK.lerp(GREY_OAK, rng.randf_range(0.3, 1.0))
		KIT.box(st, Transform3D(), Vector3(x, mid.y, mid.z + 0.05), board, tone)
	for s: float in [-0.28, 0.28]:
		var at := mid + Vector3(0, s * size.y, 0.085)
		KIT.box(st, Transform3D(), at, Vector3(size.x - 0.03, 0.07, 0.035), OAK)


# --- low walls, the tower and the huts ----------------------------------------


func _hearth() -> void:
	_low_wall(Rect2(-0.8, -0.55, 1.6, 1.1), 0.84)
	_low_wall(Rect2(-0.8, -0.72, 1.6, 0.34), 1.6)


func _low_wall(foot: Rect2, tall: float) -> void:
	var to := foot.end
	var dark := BLOCK * 0.36
	var heart := foot.grow(-BACK)
	KIT.column(
		st,
		Transform3D(),
		heart.position.x,
		heart.end.x,
		heart.position.y,
		heart.end.y,
		-1.0,
		tall - 0.03,
		tall - 0.03,
		dark,
		dark
	)
	var path := PackedVector2Array(
		[
			foot.position,
			Vector2(foot.position.x, to.y),
			to,
			Vector2(to.x, foot.position.y),
			foot.position
		]
	)
	_lay_along(path, {"top": func(_u: float) -> float: return tall, "tone": _house_tone})


## A tower's outside: bigger stones than a man would carry to a yard wall, laid with more
## care. `radius` (height -> metres), `top` (degrees round from the door
## -> height), `holes` [degrees from the door, half the width in metres, foot, top].
func _face_tower(radius: Callable, top: Callable, holes: Array) -> void:
	var r0: float = radius.call(0.0)
	var girth := TAU * r0
	var path := _ring(r0, 40, DOOR + 180.0)
	# The path starts behind and comes round to the door half way along.
	var on_path := []
	for h: Array in holes:
		var mid := girth * (0.5 + float(h[0]) / 360.0)
		on_path.append([mid - float(h[1]), mid + float(h[1]), h[2], h[3]])
	var o := {
		"top": func(u: float) -> float: return top.call(u / girth * 360.0 - 180.0),
		"lean": func(y: float) -> float: return r0 - float(radius.call(maxf(y, 0.0))),
		"round": func(y: float) -> float: return float(radius.call(maxf(y, 0.0))) / r0,
		"holes": on_path,
		"scale": 1.55,
		"longest": 0.85,
		"rough": 0.3,
		"deeper": 0.3,
		"tone":
		func(up: float) -> Color:
			var own := lerpf(0.3, 1.0, up)
			return _house_tone(own).lerp(_wall_tone(own), 0.45) * 1.06
	}
	_lay_along(path, o)


## A circle with its outside on the right, from `start` (degrees, anticlockwise from east).
func _ring(r: float, n: int, start: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(n + 1):
		# Anticlockwise seen from above, z being south.
		var a := deg_to_rad(start + 360.0 * k / n)
		out.append(Vector2(cos(a), -sin(a)) * r)
	return out


## A herds' hut: a ring of field stones two deep, broken down to `top` (degrees round
## from the door -> height).
func _face_ring(outer: float, inner: float, top: Callable) -> void:
	for side: float in [1.0, -1.0]:
		var r := outer if side > 0.0 else inner
		var path := _ring(r, 36, DOOR + 180.0)
		if side < 0.0:
			path.reverse()
		var girth := TAU * r
		var o := {
			"top": func(u: float) -> float: return top.call((u / girth * 360.0 - 180.0) * side),
			"longest": 0.46,
			"tone": _house_tone
		}
		_lay_along(path, o)
	for turn in range(360):  # big stones right through the wall on both sides of the way in
		var before: float = top.call(turn - 0.5)
		var after: float = top.call(turn + 0.5)
		if (before < 0.0) != (after < 0.0):
			_ring_jamb(
				deg_to_rad(DOOR + turn), Vector2(inner, outer), maxf(before, after), after > 0.0
			)


## The end of a ring wall at its door, `after` if the wall goes on the way the angle grows.
func _ring_jamb(angle: float, span: Vector2, tall: float, after: bool) -> void:
	var out := Vector3(cos(angle), 0, -sin(angle))
	var turn := Basis(Vector3.UP, atan2(out.x, out.z))
	var into := Vector3(-sin(angle), 0, -cos(angle)) * (1.0 if after else -1.0)
	var foot := ground(out.x * span.y, out.z * span.y) - 0.1
	var y := foot
	while y < tall - 0.04:
		var high := clampf(rng.randf_range(0.17, 0.3), 0.0, maxf(tall - y, 0.1))
		var half := Vector3(rng.randf_range(0.15, 0.24), high * 0.5 - 0.008, 0.0)
		half.z = (span.y - span.x) * 0.5 + rng.randf_range(0.02, 0.07)
		var at := out * (span.x + span.y) * 0.5 + into * (half.x - 0.05)
		at.y = y + high * 0.5
		var tip := Basis.from_euler(
			Vector3(rng.randfn() * 0.03, rng.randfn() * 0.06, rng.randfn() * 0.03)
		)
		var tone := _house_tone(clampf(y / maxf(tall, 0.5), 0.0, 1.0))
		_house_stone(
			Transform3D(turn * tip, at), SPLIT.block(half, rng, 0.07, 4, 0.25), tone, false
		)
		y += high


func _fallen_stone(at: Vector3, size: Vector3, tone: Color) -> void:
	var skin := _house_tone(0.9)
	if tone.g > tone.r * 1.1:
		skin = skin.lerp(tone, 0.4)  # one that carries moss
	var turn := Basis.from_euler(
		Vector3(rng.randfn() * 0.09, rng.randf() * TAU, rng.randfn() * 0.09)
	)
	_house_stone(Transform3D(turn, at), SPLIT.block(size, rng, 0.13, 5, 0.3), skin, false)
