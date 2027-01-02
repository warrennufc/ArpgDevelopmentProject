extends "res://tools/world/levels/dunkeel_piece.gd"
## Dunkeel's works (World & Levels tool, not shipped; the houses are in
## dunkeel_houses.gd, which extends this): the gate at the bridge's end, the
## constable's tower house, the open forge, the parapet and the ember mine's iron
## door. References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

const HEWN_SPLIT := preload("res://tools/world/levels/split_stone.gd")
const HEWN_DRY := preload("res://tools/world/levels/drystone.gd")
## The way to the fixed game camera (yaw 45, pitch 35.264 degrees).
const HEWN_EYE := Vector3(0.57735, 0.57735, 0.57735)


func _doorway(w: float, warm: bool) -> void:
	for k in range(2):
		box(
			on_ground(0.42 + rng.randf_range(-0.1, 0.1), w + 0.35 + k * 0.6, 0.02),
			Vector3(1.4 - k * 0.2, 0.18, 0.62),
			BLOCK,
			rng.randf_range(-0.12, 0.12)
		)
	if warm:
		var hook := Vector3(1.42, 2.3, w + 0.42)
		KIT.beam(st, Vector3(1.42, 2.3, w - 0.05), hook, 0.05, IRON)
		lantern(hook, "door_lamp")
	else:
		# Snow has drifted against a door nobody opens.
		for k in range(5):
			KIT.rock(
				st, on_ground(-0.2 + k * 0.32, w + 0.25, 0.05), Vector3(0.4, 0.3, 0.42), SNOW, rng
			)


## A narrow loop with dressed stones round it.
func _loop(m: Transform3D, hot: bool) -> void:
	var pale := BLOCK * Color(1.2, 1.2, 1.2, 1)
	for e in [-0.25, 0.25]:
		KIT.box(st, m, Vector3(e, 0, 0), Vector3(0.24, 1.35, 0.2), pale)
	KIT.box(st, m, Vector3(0, 0.76, 0), Vector3(0.74, 0.2, 0.22), pale)
	KIT.box(st, m, Vector3(0, -0.76, 0), Vector3(0.84, 0.17, 0.28), pale)
	KIT.box(
		glow() if hot else st,
		m,
		Vector3(0, 0, 0.0),
		Vector3(0.27, 1.32, 0.1),
		PANE_HOT if hot else DARK
	)
	if hot:
		source("loop", m * Vector3(0, 0, 0.25))


func _chain(a: Vector3, c: Vector3, sag: float) -> void:
	var prev := a
	for k in range(1, 25):
		var t := k / 24.0
		var p := a.lerp(c, t) - Vector3(0, sin(PI * t) * sag, 0)
		KIT.beam(st, prev, p, 0.1 if k % 2 else 0.05, RUST)
		prev = p


func _cresset(at: Vector3) -> void:
	KIT.beam(st, at - Vector3(0, 1.0, 0), at + Vector3(0, 0.55, 0), 0.1, IRON)
	for k in range(8):
		var ang := TAU * k / 8.0
		var o := Vector3(cos(ang), 0, sin(ang))
		KIT.beam(
			st, at + o * 0.18 + Vector3(0, 0.5, 0), at + o * 0.42 + Vector3(0, 1.15, 0), 0.045, IRON
		)
		var o2 := Vector3(cos(ang + TAU / 8.0), 0, sin(ang + TAU / 8.0))
		KIT.beam(
			st,
			at + o * 0.34 + Vector3(0, 0.92, 0),
			at + o2 * 0.34 + Vector3(0, 0.92, 0),
			0.04,
			IRON
		)
	for k in range(9):
		KIT.rock(
			glow(),
			(
				at
				+ Vector3(
					rng.randf_range(-0.2, 0.2), 0.75 + rng.randf() * 0.2, rng.randf_range(-0.2, 0.2)
				)
			),
			Vector3(0.12, 0.09, 0.11),
			PANE,
			rng
		)


func _swing(pos: Array, deg: float) -> Array:
	var to: Vector2 = (d.OUT as Vector2).rotated(-deg_to_rad(deg))
	return [pos[0] + to.x * 8.0, pos[1] + to.y * 8.0]


## The same stone lighter or darker: its pattern (the alpha) stays what it was.
static func _hewn_tone(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## Draws a solid cut out by planes (split_stone.gd) as one stone: its worn edges and its
## top catch the light, and the sides the camera never sees are left out.
func _hewn(at: Transform3D, planes: Array[Plane], col: Color, worn := 0.05) -> void:
	var sides := planes.size()
	var cut := HEWN_SPLIT.weathered(planes, worn, rng) if worn > 0.0 else planes
	var skin := func(_p: Vector3, n: Vector3, i: int) -> Color:
		var k := lerpf(0.7, 1.15, smoothstep(-0.5, 0.9, n.y))
		if i >= sides:
			k *= 1.25
		return Color(col.r * k, col.g * k, col.b * k, col.a)
	HEWN_SPLIT.draw(st, at, cut, skin, 0.0, 0.0, xf.basis.inverse() * HEWN_EYE)


## A stone or timber with a given outline (x, y; no hollows in it), from z0 to z1.
## `knocks`: how many pieces frost has split off the face you see.
func _hewn_outline(
	at: Transform3D, outline: Array, z0: float, z1: float, col: Color, worn := 0.05, knocks := 0
) -> void:
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	var planes: Array[Plane] = []
	for i in range(outline.size()):
		var p: Vector2 = outline[i]
		var n := (outline[(i + 1) % outline.size()] - p as Vector2).orthogonal().normalized()
		n = n if n.dot(p - mid) > 0.0 else -n
		planes.append(Plane(Vector3(n.x, n.y, 0), n.dot(p)))
	for k in range(knocks):
		var a := rng.randf() * TAU
		var n := Vector3(cos(a), sin(a), rng.randf_range(0.5, 1.6)).normalized()
		var reach := -INF
		for p: Vector2 in outline:
			reach = maxf(reach, n.dot(Vector3(p.x, p.y, z1)))
		planes.append(Plane(n, reach - rng.randf_range(0.08, 0.24)))
	planes.append(Plane(Vector3.BACK, z1))
	planes.append(Plane(Vector3.FORWARD, -z0))
	_hewn(at, planes, col, worn)


## A squared block whose sides are a little out of true.
func _hewn_block(at: Vector3, size: Vector3, col: Color, worn := 0.06, turn := 0.0) -> void:
	var planes := HEWN_SPLIT.block(size * 0.5, rng, 0.03, 1, 0.14)
	_hewn(Transform3D(Basis(Vector3.UP, turn), at), planes, col, worn)


## A timber with its arrises off.
func _hewn_timber(a: Vector3, c: Vector3, w: float, col: Color) -> void:
	var up := (c - a).normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.8 else Vector3.UP).normalized()
	var at := Transform3D(Basis(side, up, side.cross(up)), (a + c) * 0.5)
	var half := Vector3(w * 0.5, a.distance_to(c) * 0.5, w * 0.5)
	_hewn(at, HEWN_SPLIT.block(half, rng, 0.015, 1, 0.1), col, w * 0.2)


## A wall of laid stones (drystone.gd), `size` long and high, in the frame `at`: x along it,
## +z out of it. `face` (height -> z) batters it, `holes` are [x0, x1, foot, top].
## `soot` (x, height -> 0 to 1) says how far smoke and damp have blackened it.
func _hewn_wall(
	at: Transform3D,
	size: Vector2,
	face: Callable,
	holes: Array,
	scale: float,
	col: Color,
	soot := Callable()
) -> void:
	var open := holes.map(
		func(h: Array) -> Array: return h.map(func(v: float) -> float: return v / scale)
	)
	var top := func(_x: float) -> float: return size.y / scale
	st.set_uv(Vector2(2.0, 0.0))  # too steep to hold snow (hold_stone.gdshader)
	for s: Array in HEWN_DRY.lay(size.x / scale, top, rng, 9.0, open, 0.8, 0.1):
		var big := s.map(func(v: float) -> float: return v * scale)
		var mid := HEWN_DRY.heart(big)
		for i in range(6):  # an open joint round each, deep enough to lie in shade
			big[i] += 0.008 * scale * (1.0 if i in [0, 2, 3] else -1.0)
		var lean := atan2(float(face.call(mid.y)) - float(face.call(mid.y + 0.5)), 0.5)
		var out := float(face.call(mid.y)) + rng.randf_range(-0.05, 0.05) * scale - 0.25
		var turn := Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(mid.x, mid.y, out))
		# Dark ones and light ones lie in drifts, as they came from the quarry.
		var q := xf * (at * turn.origin)
		var tone := 1.0 + 0.6 * float(b.noise2.get_noise_3d(q.x * 9.0, q.y * 9.0, q.z * 9.0))
		var stone := vary(_hewn_tone(col, tone), 0.17)
		if rng.randf() < 0.14:
			stone = stone * Color(1.2, 0.98, 0.86, 1.0)
		if soot.is_valid():
			stone = _hewn_tone(stone, 1.0 - float(soot.call(mid.x, mid.y)))
		# Worn edges only where the player stands close enough to see them.
		var worn := 0.04 if soot.is_valid() and mid.y < 4.6 else 0.0
		_hewn(at * turn, HEWN_DRY.planes(big, 0.5, rng, 0.75), stone, worn)
	st.set_uv(Vector2.ZERO)


## Snow lying on a face of the frame `at` (x and y along it, z out of it): one smooth sheet
## over `area`, as thick as `deep` (x, y -> metres) says. Where that is less than nothing it
## has sunk from sight, so its edge wanders as snow does and never follows the cells.
## `on_earth`: it lies on the ground under a level frame.
func _hewn_snow(
	at: Transform3D, area: Rect2, deep: Callable, cell := 0.13, on_earth := false
) -> void:
	var nx := ceili(area.size.x / cell)
	var ny := ceili(area.size.y / cell)
	var rows := []
	for j in range(ny + 1):
		var row := []
		for i in range(nx + 1):
			var x := area.position.x + area.size.x * i / nx
			var y := area.position.y + area.size.y * j / ny
			var h := float(deep.call(x, y))
			var n := Vector3(
				h - float(deep.call(x + 0.05, y)), h - float(deep.call(x, y + 0.05)), 0.05
			)
			var p := at * Vector3(x, y, maxf(h, -0.12))
			if on_earth:
				p.y += ground(p.x, p.z)
			row.append([p, (at.basis * n).normalized(), h])
		rows.append(row)
	st.set_color(SNOW)
	for j in range(ny):
		for i in range(nx):
			var c := [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
			if maxf(maxf(c[0][2], c[1][2]), maxf(c[2][2], c[3][2])) < -0.01:
				continue
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(c[k][1])
				st.add_vertex(c[k][0])


## Lies flat with z up, x along the piece's own and y away from the eye: for snow on ground.
static func _hewn_level(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), at)


## A wave that never repeats, -1 to 1, to make an edge wander.
static func _hewn_wander(x: float, from: float) -> float:
	return 0.5 * sin(x * 2.3 + from) + 0.3 * sin(x * 5.1 - from * 2.0) + 0.2 * sin(x * 9.7 + from)


func forge(holder: Node, id: String, pos: Array) -> void:
	## An open-fronted smithy under a slate lean-to, its back to the cliff.
	begin(pos, _swing(pos, -14.0))
	var a := 2.9
	var z0 := -1.9
	var z1 := 1.7
	var soot := RUBBLE * Color(0.3, 0.29, 0.29, 0.1)
	KIT.column(st, Transform3D(), -a, a, z0 - 0.5, z0 - 0.3, -1.0, 4.1, 4.1, soot, BLOCK)
	_hewn_wall(
		Transform3D(Basis(), Vector3(-a, -0.3, z0)),
		Vector2(a * 2.0, 3.9),
		func(_y: float) -> float: return 0.0,
		[[a - 1.1, a + 1.1, 0.0, 3.6]],
		1.7,
		RUBBLE * Color(1, 1, 1, 0.25)
	)
	for s: float in [-1.0, 1.0]:
		# Its top has come down in steps: a straight one throws a ruled shadow on the snow.
		for k in range(4):
			var t := k / 4.0
			var high: float = lerpf(3.0, 3.75, t) + [-0.1, -0.65, 0.0, -0.5][k]
			var wide: float = [0.2, 0.28, 0.17, 0.26][k]
			var along := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(s * a, 0, 0))
			var near := lerpf(0.3, z0, t)
			KIT.column(
				st,
				along,
				near + (z0 - 0.3) * 0.25,
				near,
				-wide,
				wide,
				-1.0,
				high,
				high,
				RUBBLE,
				BLOCK
			)
			var cope := Vector3(s * a, high + 0.06, near - 0.27)
			_hewn_block(cope, Vector3(wide * 2.0 + 0.16, 0.16, 0.58), vary(BLOCK), 0.05)
		# The end of each side wall is big stones, and so is its sloping top.
		var y := -0.3
		while y < 2.75:
			var tall := minf(rng.randf_range(0.45, 0.72), 2.95 - y)
			var deep := rng.randf_range(0.5, 0.85)
			var mid := Vector3(s * a, y + tall * 0.5, 0.42 - deep * 0.5)
			_hewn_block(mid, Vector3(0.56, tall - 0.02, deep), vary(BLOCK), 0.07)
			y += tall
		var post := Vector3(s * (a - 0.1), 2.3, z1)
		_hewn_timber(on_ground(post.x, z1, -0.3), post, 0.36, vary(_hewn_tone(OAK, 1.25), 0.1))
		_hewn_block(on_ground(post.x, z1, 0.05), Vector3(0.62, 0.3, 0.6), BLOCK, 0.07)
		_hewn_timber(
			Vector3(post.x, 1.55, z1),
			Vector3(s * (a - 0.95), 2.3, z1),
			0.2,
			swept(_hewn_tone(OAK, 1.1))
		)
	_hewn_timber(
		Vector3(-a - 0.3, 2.33, z1), Vector3(a + 0.62, 2.39, z1), 0.3, swept(_hewn_tone(OAK, 1.3))
	)
	for q: Array in [[-2.7, 0.75], [1.5, 0.45]]:  # what the wind has left on it
		var from := rng.randf() * TAU
		var deep := func(x: float, y: float) -> float:
			var high := 0.1 + 0.05 * _hewn_wander(x * 2.0, from) - absf(y - 0.16) * 0.3
			return minf(high, (float(q[1]) - absf(x - float(q[0]))) * 0.5) - 0.03
		var span := Rect2(q[0] - q[1], 0.0, q[1] * 2.0, 0.32)
		_hewn_snow(_hewn_level(Vector3(0, 2.5, z1 + 0.16)), span, deep, 0.09)
	_forge_front(a, z1)
	_forge_roof(a + 0.3, z0)
	_forge_hearth(z0)
	_forge_bellows(Vector3(1.9, 0.72, z0 + 0.72))
	_forge_tools(z0 + 0.8)
	# The flue: big stones two and two, a slab on feet over it against the snow.
	KIT.column(st, Transform3D(), -0.45, 0.45, z0 - 0.7, z0 - 0.1, 3.6, 5.6, 5.6, soot, DARK)
	for k in range(5):
		var cut := 0.18 if k % 2 else -0.18
		for s: float in [-1.0, 1.0]:
			var wide := 0.56 + s * cut
			var mid := Vector3(s * (0.56 - wide * 0.5), 3.95 + k * 0.4, z0 - 0.35)
			_hewn_block(mid, Vector3(wide, 0.39, 0.72), vary(RUBBLE) * Color(1, 1, 1, 0.25))
	_hewn_block(Vector3(0, 5.86, z0 - 0.35), Vector3(1.3, 0.14, 0.9), BLOCK, 0.04)
	source("forge", Vector3(0, 0.95, z0 + 0.7))
	source("smoke", Vector3(0, 6.2, z0 - 0.35))
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(a * 2.0, 4.0, 2.4)),
		Transform3D(Basis(), Vector3(0, 1.8, -1.2))
	)


## The front bay of the roof is gone: one strip of slates still hangs on at the left, the
## rafters are broken off where they rotted, and a torn hide is tied over the right end.
func _forge_front(a: float, z1: float) -> void:
	var foot := Vector3(0, 2.52, z1 + 0.1)
	var head := Vector3(0, 3.66, -0.55)
	var up := (head - foot).normalized()
	var at := Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), foot)
	var long := foot.distance_to(head)
	_hewn_timber(at * Vector3(-a + 0.1, -0.1, 0), at * Vector3(-a + 0.1, long, 0), 0.22, OAK)
	for q: Array in [[-1.35, 0.5], [-0.1, 0.24], [1.2, 0.72], [2.35, 0.4]]:
		var x: float = q[0]
		var low := at * Vector3(x + 0.03, long - float(q[1]), -0.03)
		var high := at * Vector3(x, long + 0.15, 0)
		_hewn_timber(low, high, 0.17, vary(GREY_OAK))
		KIT.cone(st, Transform3D(), low + Vector3(0.03, 0.05, 0), 0.05, -0.2, 4, GREY_OAK)
	# The last one leans where it fell.
	_hewn_timber(
		Vector3(a - 0.1, 2.45, z1 - 0.05), Vector3(a + 0.12, 3.45, z1 - 0.95), 0.18, vary(GREY_OAK)
	)
	for row in range(5):
		var y := row * 0.5 - 0.1
		var x := -a - 0.28 + rng.randf_range(-0.08, 0.05)
		var end: float = -a + [0.05, 0.25, 0.2, 0.45, 0.85][row]
		while x < end:
			var w := rng.randf_range(0.34, 0.55)
			var bite := rng.randf_range(0.03, 0.2)
			var slate := [
				Vector2(x + bite, 0.0),
				Vector2(x + w - 0.02, rng.randf_range(0.0, 0.08)),
				Vector2(x + w - 0.02, 0.66),
				Vector2(x, 0.66),
				Vector2(x, bite)
			]
			var turn := (
				Basis(Vector3.RIGHT, -0.14) * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05))
			)
			var tone := vary(_hewn_tone(SLATE, 0.95), 0.35)
			_hewn_outline(
				at * Transform3D(turn, Vector3(0, y, 0.2)), slate, -0.02, 0.05, swept(tone), 0.018
			)
			x += w
	var cols := 7
	var rows := 6
	var hang := func(i: int, j: int) -> Vector3:
		var u := float(i) / cols
		var v := float(j) / rows
		var drop: float = [0.55, 0.9, 0.7, 1.25, 1.05, 1.5, 1.35, 1.7][i]
		var x := a - 1.05 + 1.3 * u + 0.13 * sin(v * 7.0 + u * 2.0)
		var sag := 0.16 * sin(u * PI) * sin(v * PI) + 0.03 * sin(u * 17.0)
		return at * Vector3(x, long + 0.12 - drop * v, 0.16 - sag)
	for j in range(rows):
		for i in range(cols):
			var hide := Color(0.3, 0.215, 0.15, 0.1)
			KIT.quad(
				st,
				hang.call(i, j),
				hang.call(i + 1, j),
				hang.call(i + 1, j + 1),
				hang.call(i, j + 1),
				vary(hide, 0.08),
				at.basis.z
			)


## Thick slates on boards, in courses, the eave one broken. The hearth keeps the snow off
## the middle; it stays at the back and the ends. It stops short, so the camera sees in.
func _forge_roof(a: float, z0: float) -> void:
	var eave := Vector3(0, 3.66, -0.5)
	var ridge := Vector3(0, 4.42, z0 - 0.6)
	var up := (ridge - eave).normalized()
	var out := Vector3.RIGHT.cross(up).normalized()
	var at := Transform3D(Basis(Vector3.RIGHT, up, out), eave)
	var long := eave.distance_to(ridge)
	# No two boards end alike: a ruled end drew a ruled shadow on the snow beside it.
	var ends := [0.15, -0.5, 0.2, -0.65]
	for k in range(4):
		var y := 0.05 + k * long * 0.25
		var end: float = a + ends[k] - 0.1
		var board := [
			Vector2(-a, y),
			Vector2(end, y),
			Vector2(end - 0.12, y + long * 0.25),
			Vector2(-a, y + long * 0.25)
		]
		_hewn_outline(at, board, -0.12, 0.0, OAK, 0.0)
	_hewn_timber(
		eave + Vector3(-a, -0.14, 0.02), eave + Vector3(a, -0.14, 0.02), 0.24, _hewn_tone(OAK, 1.3)
	)
	for row in range(4):
		var x := -a - 0.05 - rng.randf() * 0.2
		var end: float = a + ends[row]
		while x < end:
			var w := minf(rng.randf_range(0.38, 0.74), end - x)
			var gone := rng.randf() < (0.16 if row == 0 else 0.05)
			if w > 0.12 and not gone:
				var foot := row * 0.5 - 0.08 + rng.randf_range(-0.05, 0.05)
				var head := minf(foot + 0.72, long + 0.05)
				var shape := [
					Vector2(x, rng.randf_range(0.0, 0.05)),
					Vector2(x + w - 0.02, rng.randf_range(0.0, 0.05)),
					Vector2(x + w - 0.02, head - foot),
					Vector2(x, head - foot)
				]
				if row < 2 and rng.randf() < 0.4:  # a corner is off it
					var bite := rng.randf_range(0.1, 0.24)
					shape[0] = Vector2(x + bite, 0.0)
					shape.append(Vector2(x, bite * rng.randf_range(0.6, 1.4)))
				# Its foot rides on the head of the one below.
				var tilt := Basis(Vector3.RIGHT, -0.13 - rng.randf_range(0.0, 0.03))
				var lift := Vector3(0, foot, 0.1 + rng.randf_range(0.0, 0.03))
				var col := vary(_hewn_tone(SLATE, 0.95), 0.35)
				_hewn_outline(at * Transform3D(tilt, lift), shape, -0.02, 0.05, swept(col), 0.018)
			x += w
	var from := rng.randf() * TAU
	var deep := func(x: float, y: float) -> float:
		var end := x / a
		var low := lerpf(1.55, 0.25, end * end * end * end) + 0.3 * _hewn_wander(x, from)
		var rim := minf(a + 0.08 - absf(x), long + 0.12 - y)
		rim = minf(rim, a - 0.3 + 0.45 * _hewn_wander(y * 3.2, 1.0) - x)
		return 0.06 + minf(0.17, (y - low) * 0.5) - 0.4 * smoothstep(0.14, -0.05, rim)
	var over := Rect2(-a - 0.1, 0.0, a * 2.0 + 0.2, long + 0.15)
	_hewn_snow(at * Transform3D(Basis(), Vector3(0, 0, 0.06)), over, deep)
	icicles(eave + Vector3(-a, -0.2, 0.12), eave + Vector3(-a * 0.4, -0.2, 0.12), 4.0, 0.55)
	icicles(eave + Vector3(a * 0.6, -0.2, 0.12), eave + Vector3(a, -0.2, 0.12), 4.0, 0.4)


## The hearth: a bed of big stones between two cheeks, a stone hood over it.
func _forge_hearth(z0: float) -> void:
	var soot := Color(0.05, 0.04, 0.038, 0.1)
	var stone := BLOCK * Color(0.95, 0.9, 0.86, 1.0)
	KIT.column(st, Transform3D(), -1.1, 1.1, z0 - 0.1, z0 + 0.05, 0.5, 3.6, 3.6, soot, soot)
	KIT.column(st, Transform3D(), -0.95, 0.95, z0, z0 + 1.2, -0.4, 0.84, 0.84, soot, soot)
	for row in range(2):
		var x := -1.3
		while x < 1.25:
			var w := minf(rng.randf_range(0.55, 1.05), 1.3 - x)
			if 1.3 - x - w < 0.3:
				w = 1.3 - x
			var tall := 0.55 if row == 0 else 0.42
			var mid := Vector3(x + w * 0.5, 0.17 if row == 0 else 0.66, z0 + 1.13)
			var out := 0.08 if row == 0 else 0.0
			_hewn_block(mid, Vector3(w - 0.02, tall, 0.36 + out * 2.0), vary(stone), 0.06)
			x += w
	# Coals, and the black ones not yet caught lying round and over them.
	for k in range(64):
		var hot := k % 5 < 2
		var spot := Vector3(rng.randf_range(-0.78, 0.78), 0.0, rng.randf_range(0.3, 0.98))
		var far := Vector2(spot.x / 0.8, (spot.z - 0.7) / 0.5).length()
		if hot and far > 0.85:
			continue
		spot.y = 0.86 + 0.15 * (1.0 - far * 0.7) + rng.randf() * 0.05
		KIT.rock(
			glow() if hot else st,
			spot + Vector3(0, 0, z0),
			Vector3(0.095, 0.075, 0.09) * rng.randf_range(0.8, 1.25),
			Color(1.0, 0.3, 0.04, 0.0) if hot else Color(0.045, 0.035, 0.035, 0.1),
			rng
		)
	for s: float in [-1.0, 1.0]:
		for k in range(3):
			var mid := Vector3(s * 1.1, 1.05 + k * 0.37, z0 + 0.5)
			_hewn_block(mid, Vector3(0.36 + 0.06 * (k % 2), 0.37, 1.0), vary(stone), 0.05)
	# The hood leans back to the flue, blacker the higher.
	_hewn_block(
		Vector3(0, 2.14, z0 + 0.98), Vector3(2.5, 0.34, 0.34), _hewn_tone(stone, 1.15), 0.06
	)
	var back := atan2(0.75, 1.4)
	var at := Transform3D(Basis(Vector3.RIGHT, -back), Vector3(0, 2.3, z0 + 1.05))
	for k in range(3):
		var y := k * 0.52
		var wide := lerpf(1.15, 0.5, k / 3.0)
		var less := lerpf(1.15, 0.5, (k + 1) / 3.0)
		var cut := rng.randf_range(-0.3, 0.3) * wide
		var col := _hewn_tone(stone, lerpf(0.95, 0.5, k / 2.0))
		col.a = 0.1
		for half: Array in [[-wide, cut - 0.01, -less], [cut + 0.01, wide, less]]:
			var top := [Vector2(cut - 0.01, y + 0.5), Vector2(half[2], y + 0.5)]
			if half[2] > 0.0:
				top = [Vector2(half[2], y + 0.5), Vector2(cut + 0.01, y + 0.5)]
			var shape := [Vector2(half[0], y), Vector2(half[1], y)] + top
			_hewn_outline(at, shape, -0.3, 0.0, vary(col, 0.12), 0.04)
	for s: float in [-1.0, 1.0]:  # its ends
		KIT.tri(
			st,
			Vector3(s * 1.2, 2.3, z0 + 1.0),
			Vector3(s * 1.2, 2.3, z0),
			Vector3(s * 0.5, 3.8, z0 + 0.1),
			soot,
			Vector3(s, 0.3, 0)
		)


## Great bellows on a trestle: two boards like a pear, a pleated hide between them, the
## nozzle in the fire, and the pole that works them.
func _forge_bellows(at: Vector3) -> void:
	var hide := Color(0.26, 0.13, 0.075, 0.1)
	var wood := swept(_hewn_tone(GREY_OAK, 1.15))
	var pear := [
		Vector2(-0.62, -0.1),
		Vector2(0.1, -0.44),
		Vector2(0.45, -0.42),
		Vector2(0.66, 0.0),
		Vector2(0.45, 0.42),
		Vector2(0.1, 0.44),
		Vector2(-0.62, 0.1)
	]
	var flat := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	for k in range(6):  # bottom board, four pleats, top board: open toward the back
		var board := k == 0 or k == 5
		var turn := Basis(Vector3.BACK, k * 0.075)
		var size := 1.0 if board else (0.97 if k % 2 else 0.84)
		var shape := pear.map(func(p: Vector2) -> Vector2: return p * size)
		var hinge := Vector3(-0.62, 0.02 + k * 0.035, 0)
		var place := Transform3D(turn, hinge) * Transform3D(Basis(), Vector3(0.62, 0, 0))
		var thick := 0.035 if board else 0.05
		_hewn_outline(
			Transform3D(Basis(), at) * place * Transform3D(flat, Vector3.ZERO),
			shape,
			-thick,
			thick,
			wood if board else vary(hide, 0.15),
			0.012
		)
	KIT.beam(st, at + Vector3(-0.55, 0.06, 0), at + Vector3(-1.0, 0.14, 0), 0.12, swept(IRON))
	for x: float in [-0.35, 0.5]:
		for z: float in [-0.3, 0.3]:
			var foot := at + Vector3(x * 1.15, -0.95, z * 1.2)
			KIT.beam(st, foot, at + Vector3(x, 0.0, z), 0.12, swept(OAK))
	var head := at + Vector3(0.45, 1.25, -0.2)
	_hewn_timber(head + Vector3(0.1, -0.05, 0), head + Vector3(-0.85, 0.2, 0.1), 0.1, wood)
	KIT.beam(st, head, at + Vector3(0.6, 0.7, 0), 0.035, swept(IRON))


## What he makes and what he makes it with, hung by size from a rail
## that stands out where the fire lights them.
func _forge_tools(z: float) -> void:
	var steel := Color(0.52, 0.56, 0.64, 0.1)
	var wood := swept(_hewn_tone(OAK, 0.9))
	_hewn_timber(Vector3(-2.62, 2.1, z), Vector3(-1.42, 2.1, z), 0.13, wood)
	for x: float in [-2.56, -1.48]:
		_hewn_timber(on_ground(x, z, -0.1), Vector3(x, 2.1, z), 0.13, wood)
	for q: Array in [[-2.2, 0.75], [-1.84, 1.0], [-1.52, 0.85]]:
		KIT.beam(
			st, Vector3(q[0], 2.02, z + 0.09), Vector3(q[0], q[1], z + 0.09), 0.06, swept(GREY_OAK)
		)
	var near := Transform3D(Basis(), Vector3(0, 0, z + 0.12))
	for s: float in [-1.0, 1.0]:  # a pick
		var head := [Vector2(0, 1.82), Vector2(0, 1.96), Vector2(s * 0.34, 1.78)]
		_hewn_outline(
			near * Transform3D(Basis(), Vector3(-1.84, 0, 0)), head, -0.03, 0.05, steel, 0.0
		)
	_hewn_block(Vector3(-2.2, 0.85, z + 0.12), Vector3(0.34, 0.17, 0.16), steel, 0.03)
	var blade := [
		Vector2(-1.66, 1.2),
		Vector2(-1.38, 1.2),
		Vector2(-1.4, 0.86),
		Vector2(-1.52, 0.72),
		Vector2(-1.64, 0.86)
	]
	_hewn_outline(near, blade, -0.01, 0.03, steel, 0.0)
	for s: float in [-1.0, 1.0]:  # tongs
		KIT.beam(
			st,
			Vector3(1.55 + s * 0.03, 2.3, z - 0.62),
			Vector3(1.55 + s * 0.1, 1.5, z - 0.62),
			0.04,
			steel
		)
	for k in range(7):  # coal for the day, in the corner
		KIT.rock(
			st,
			on_ground(-2.1 + rng.randf_range(-0.45, 0.45), z + rng.randf_range(0.25, 0.7), 0.1),
			Vector3(0.24, 0.2, 0.22),
			TAR * Color(1.2, 1.2, 1.3, 1) + Color(0, 0, 0, 0.1),
			rng
		)


func adit(holder: Node, id: String, pos: Array) -> void:
	## The way into the ember mine: a mouth of raw stones under a cracked lintel, one leaf
	## of the iron door standing open on the dark. The bars are on this side.
	begin_out(pos)
	var z := 0.4
	var dull := TOWER * Color(0.4, 0.4, 0.42, 0.25)
	for s: float in [-1.0, 1.0]:
		var x0 := minf(s * 1.84, s * 3.05)
		var x1 := maxf(s * 1.84, s * 3.05)
		KIT.column(st, Transform3D(), x0, x1, z - 3.4, z - 0.25, -1.0, 4.0, 4.0, dull, BLOCK)
		_adit_jamb(s, z)
	KIT.column(st, Transform3D(), -3.05, 3.05, z - 3.4, z - 0.25, 3.3, 4.1, 4.1, dull, BLOCK)
	_adit_lintel(z)
	# The dark behind.
	KIT.quad(
		st,
		Vector3(-1.85, -0.2, z - 3.0),
		Vector3(1.85, -0.2, z - 3.0),
		Vector3(1.85, 3.4, z - 3.0),
		Vector3(-1.85, 3.4, z - 3.0),
		DARK,
		Vector3.BACK
	)
	# Props just inside, and more of them going off into the dark.
	for k in range(3):
		var at: float = [z + 0.14, z - 1.75, z - 2.6][k]
		var wood := swept(GREY_OAK * (1.0 if k == 0 else 0.5 - 0.18 * k))
		for s: float in [-1.0, 1.0]:
			_hewn_timber(
				Vector3(s * 1.6, ground(s * 1.6, at) - 0.2, at),
				Vector3(s * 1.52, 3.02, at),
				0.32,
				wood
			)
		if k > 0:
			_hewn_timber(Vector3(-1.8, 3.12, at), Vector3(1.8, 3.16, at), 0.34, wood)
	# Door leaves: riveted iron, one shut, one thrown back.
	_leaf(Transform3D(Basis(), Vector3(-1.7, 0, z - 0.35)), 1.7)
	_leaf(Transform3D(Basis(Vector3.UP, deg_to_rad(-62.0)), Vector3(1.7, 0, z - 0.2)), -1.7)
	for s: float in [-1.0, 1.0]:
		var hook := Vector3(s * 2.4, 3.0, z + 0.75)
		KIT.beam(st, hook - Vector3(0, 0, 0.8), hook, 0.07, IRON)
		lantern(hook, "adit lamp" if s < 0 else "small_lamp")
	# The great bar that holds it shut at night leans by the jamb.
	_hewn_timber(on_ground(2.85, z + 0.62), Vector3(2.95, 2.9, z + 0.4), 0.2, GREY_OAK)
	_sill(z)
	var node := finish(holder, "LM_%s" % id)
	for s: float in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(s * 2.45, 2.0, z - 1.6)
		b.add(node, body, "Jamb%s" % ("Left" if s < 0 else "Right"))
		var cs := CollisionShape3D.new()
		cs.shape = box_shape(Vector3(1.4, 5.0, 3.4))
		b.add(body, cs, "Shape")


## One side of the mouth: stones as big as a man, as the quarry left them, a pinning or
## two between, and the snow the door has pushed aside at its foot.
func _adit_jamb(s: float, z: float) -> void:
	var rows := [[-0.5, 0.95], [0.95, 1.55], [1.55, 2.6], [2.6, 3.32]]
	if s > 0.0:
		rows = [[-0.5, 0.7], [0.7, 1.75], [1.75, 2.25], [2.25, 3.32]]
	for k in range(rows.size()):
		var y0: float = rows[k][0]
		var y1: float = rows[k][1]
		var inner := 1.74 + rng.randf_range(0.0, 0.12)
		var outer := 3.12 - rng.randf_range(0.0, 0.22) + (0.15 if k == 0 else 0.0)
		var marks := [inner, outer]
		if y1 - y0 < 0.65:  # the low rows are two stones
			marks = [inner, lerpf(inner, outer, rng.randf_range(0.35, 0.65)), outer]
		for i in range(marks.size() - 1):
			var tip := rng.randf_range(-0.05, 0.05)
			var shape := [
				Vector2(s * (float(marks[i]) + 0.02), y0 + 0.01),
				Vector2(s * (float(marks[i + 1]) - rng.randf_range(0.0, 0.1)), y0 + 0.01),
				Vector2(s * (float(marks[i + 1]) - 0.02), y1 - 0.05 - absf(tip)),
				Vector2(s * (float(marks[i]) + rng.randf_range(0.02, 0.08)), y1 - 0.05)
			]
			var face := z + rng.randf_range(0.14, 0.38) + (0.06 if k == 0 else 0.0)
			var turn := Basis(Vector3.UP, rng.randf_range(-0.03, 0.03))
			var col := vary(BLOCK * Color(1.25, 1.25, 1.29, 1), 0.27)
			_hewn_outline(Transform3D(turn, Vector3.ZERO), shape, z - 1.2, face, col, 0.045, 2)
	var from := rng.randf() * TAU
	var deep := func(x: float, y: float) -> float:
		var to_end := minf(absf(x) - 1.8, 3.5 - absf(x))
		var high := 0.3 + 0.1 * _hewn_wander(x, from) - 0.9 * absf(y - 0.4)
		return minf(high, to_end * 0.6 - 0.06)
	var span := Rect2(minf(s * 1.8, s * 3.5), -0.1, 1.7, 1.0)
	_hewn_snow(_hewn_level(Vector3(0, 0, z + 0.85)), span, deep, 0.11, true)


## One great stone over the whole mouth, cracked through but whole, a beam driven up under
## it and a prop where the crack is.
func _adit_lintel(z: float) -> void:
	var pale := BLOCK * Color(1.45, 1.45, 1.5, 1)
	var shape := [
		Vector2(-3.12, 3.4),
		Vector2(-2.9, 3.24),
		Vector2(2.95, 3.21),
		Vector2(3.14, 3.5),
		Vector2(2.9, 4.28),
		Vector2(1.5, 4.46),
		Vector2(-1.4, 4.52),
		Vector2(-2.85, 4.34)
	]
	var face := z + 0.34
	_hewn_outline(Transform3D(), shape, z - 0.9, face, pale, 0.05, 5)
	var crack := [
		Vector3(-0.58, 3.25, 0.05),
		Vector3(-0.44, 3.5, 0.07),
		Vector3(-0.62, 3.68, 0.045),
		Vector3(-0.34, 3.93, 0.06),
		Vector3(-0.42, 4.14, 0.035),
		Vector3(-0.2, 4.46, 0.05)
	]
	for k in range(crack.size() - 1):
		var p: Vector3 = crack[k]
		var q: Vector3 = crack[k + 1]
		for side: Array in [[-0.5, 0.5, DARK, 0.012], [0.5, 1.1, _hewn_tone(pale, 1.35), 0.01]]:
			var out: float = face + float(side[3])
			KIT.quad(
				st,
				Vector3(p.x + p.z * side[0], p.y, out),
				Vector3(p.x + p.z * side[1], p.y, out),
				Vector3(q.x + q.z * side[1], q.y, out),
				Vector3(q.x + q.z * side[0], q.y, out),
				side[2],
				Vector3.BACK
			)
	var wood := swept(_hewn_tone(GREY_OAK, 1.15))
	_hewn_timber(Vector3(-2.0, 3.0, z + 0.2), Vector3(2.0, 3.04, z + 0.2), 0.42, wood)
	_hewn_timber(on_ground(-0.66, z + 0.1, -0.2), Vector3(-0.54, 2.84, z + 0.18), 0.34, wood)
	_hewn_block(Vector3(-0.54, 2.76, z + 0.18), Vector3(0.85, 0.16, 0.44), wood, 0.03)
	for k in range(4):  # loose rock lying on it
		var x := -2.5 + k * 1.55 + rng.randf_range(-0.2, 0.2)
		boulder(Vector3(x, 4.25, z - 0.75), Vector3(0.75, 0.42, 0.6), _hewn_tone(ROCK, 1.3))
	var from := rng.randf() * TAU
	var deep := func(x: float, y: float) -> float:
		var high := 0.2 + 0.09 * _hewn_wander(x, from) - 0.25 * smoothstep(0.35, 0.0, y)
		high -= 0.3 * smoothstep(0.16, 0.0, absf(x + 0.2)) * smoothstep(0.7, 0.2, y)
		return high - 0.5 * smoothstep(2.45, 3.05, absf(x))
	_hewn_snow(_hewn_level(Vector3(0, 4.33, z + 0.28)), Rect2(-3.1, 0.0, 6.2, 1.5), deep)
	# Ice where the seep runs: a thick bunch by each side, thin ones at the crack.
	for q: Array in [
		[-1.62, 0.7], [-1.4, 1.1], [-1.2, 0.8], [-1.05, 0.45], [-0.4, 0.5], [1.35, 0.5], [1.5, 0.8]
	]:
		var tall: float = q[1]
		var top := Vector3(q[0], 3.28, z + 0.31)
		ice_rope(top, 0.05 + tall * 0.06, tall, ICE * Color(1.1, 1.1, 1.1, 1))
	icicles(Vector3(-2.6, 3.34, z + 0.31), Vector3(-0.9, 3.26, z + 0.31), 4.0, 0.4)
	icicles(Vector3(0.9, 3.24, z + 0.31), Vector3(1.7, 3.26, z + 0.31), 7.0, 0.7)


## The threshold: worn pale slabs, swept, hardly proud of the ground. A brown figure before
## a brown door had nothing pale behind him.
func _sill(z: float) -> void:
	var pale := BLOCK * Color(1.9, 1.9, 1.9, 1)
	st.set_uv(Vector2(2.0, 0.0))  # granite that holds no snow (hold_stone.gdshader)
	for row in range(3):
		var x := -1.72 - row * 0.3 - rng.randf_range(0.0, 0.25)
		var end := 1.72 + row * 0.3 + rng.randf_range(0.0, 0.25)
		while x < end - 0.3:
			var w := minf(rng.randf_range(0.6, 1.15), end - x)
			var deep := rng.randf_range(0.8, 0.88) if row < 2 else rng.randf_range(0.5, 0.95)
			var at := on_ground(x + w * 0.5, z - 0.78 + row * 0.86 + deep * 0.5, 0.01)
			var turn := rng.randf_range(-0.03, 0.03)
			box(at, Vector3(w - 0.05, 0.1, deep), vary(pale, 0.12), turn)
			x += w
	st.set_uv(Vector2.ZERO)


## Iron worn grey by hands and rime: black iron swallowed the hero on the threshold.
## Plates in a heavy frame, straps with domed rivets, a barred spy hole, rime at the foot.
func _leaf(m: Transform3D, wide: float) -> void:
	var s := signf(wide)
	var w := absf(wide)
	var plate := Color(0.215, 0.245, 0.29, 0.1)
	var frame := Color(0.15, 0.15, 0.165, 0.1)
	var rime := func(p: Vector3, n: Vector3, _i: int) -> Color:
		var q := xf * p
		var k: float = b.noise2.get_noise_3d(q.x * 40.0, q.y * 40.0, q.z * 40.0) * 0.5
		k += smoothstep(1.0, 0.0, p.y - ground(p.x, p.z))
		var lit := plate * lerpf(0.9, 1.2, smoothstep(0.0, 0.8, n.y))
		lit = lit.lerp(SNOW * 0.8, 0.75 * smoothstep(0.5, 0.9, k))
		lit.a = plate.a
		return lit
	var eye := xf.basis.inverse() * HEWN_EYE
	for row in range(3):
		var size := Vector3(w, 1.022, 0.1)
		var at := Vector3(s * w * 0.5, 0.48 + row * 1.03, 0)
		var cut := HEWN_SPLIT.block(size * 0.5, rng, 0.012, 0, 0.0)
		HEWN_SPLIT.draw(st, m * Transform3D(Basis(), at), cut, rime, 0.22, 0.0, eye)
	var bar := func(x: float, y: float, size: Vector2, out: float, tone: Color) -> void:
		var half := Vector3(size.x, size.y, 0.09) * 0.5
		var cut := HEWN_SPLIT.block(half, rng, 0.0, 0, 0.0)
		_hewn(m * Transform3D(Basis(), Vector3(s * x, y, out)), cut, tone, 0.02)
	for x: float in [0.08, w - 0.08]:
		bar.call(x, 1.5, Vector2(0.17, 3.1), 0.07, frame)
	bar.call(w * 0.5, 3.0, Vector2(w, 0.17), 0.07, frame)
	for y: float in [0.3, 1.4, 2.62]:
		bar.call(w * 0.5, y, Vector2(w, 0.24), 0.1, frame * Color(1.5, 1.35, 1.25, 1))
		for k in range(5):
			var at := Vector3(s * lerpf(0.14, w - 0.14, k / 4.0), y, 0.14)
			var dome := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
			KIT.cone(st, m * dome, Vector3.ZERO, 0.075, 0.07, 6, Color(0.4, 0.4, 0.42, 0.1))
	KIT.box(st, m, Vector3(s * w * 0.5, 2.05, 0.06), Vector3(0.56, 0.4, 0.06), DARK)
	for k in range(4):
		var x := s * w * 0.5 - 0.21 + k * 0.14
		KIT.box(st, m, Vector3(x, 2.05, 0.11), Vector3(0.05, 0.42, 0.05), _hewn_tone(frame, 1.6))
	var ring := m * Vector3(s * (w - 0.3), 1.05, 0.14)
	for k in range(8):
		var o := func(i: int) -> Vector3:
			return m.basis * Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0) * 0.14
		KIT.beam(st, ring + o.call(k), ring + o.call(k + 1), 0.045, _hewn_tone(frame, 1.7))
