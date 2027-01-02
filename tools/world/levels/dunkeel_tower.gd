extends "res://tools/world/levels/dunkeel_buildings.gd"
## Dunkeel's constable's tower house (World & Levels tool, not shipped), laid a stone at a
## time. References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md; Clara Castle, Kilkenny (corner
## stones, box over the door) and Dunguaire Castle, Galway (battered foot). Original work.

## Half its width (x) and depth (z) above the batter, and how high its wall walk is.
const HALF := Vector2(4.3, 4.2)
const TOP := 13.2
## Above this the camera never looks: plain wall is enough.
const SEEN := 9.4
## How far the wall stands out at each height: [height, metres].
const BATTER := [[-1.2, 0.72], [0.0, 0.5], [2.8, 0.2], [7.6, 0.08], [TOP, 0.0]]
## The middle of the door, and the height of its threshold.
const DOOR_X := -0.1
const DOOR_Y := 1.0
const WALL := Color(0.335, 0.315, 0.32, 0.25)
const DRESSED := Color(0.5, 0.475, 0.465, 0.25)


func tower_house(holder: Node, id: String, pos: Array) -> void:
	## A gallowglass constable's tower house, backed against the cliff: battered
	## foot, few and narrow loops, a box over the door to drop stones from,
	## stepped battlements. Turned a little, so its corner leads.
	var a := HALF.x
	var c := HALF.y
	begin(pos, _swing(pos, 17.0))
	_core()
	# [x, height, lit] of the loops in the front, [z, height, lit] of those in the side.
	var front := [[-2.5, 3.9, true], [2.3, 4.6, true], [2.4, 9.4, false], [-2.6, 9.0, true]]
	var side := [[1.4, 5.2, true], [-1.6, 8.6, false]]
	var holes := [[a + 0.5 + DOOR_X - 1.3, a + 0.5 + DOOR_X + 1.3, 0.0, 3.5]]
	for q: Array in front:
		holes.append([a + 0.5 + q[0] - 0.4, a + 0.5 + q[0] + 0.4, q[1] - 0.8, q[1] + 0.8])
		_bow_loop(Transform3D(Basis(), Vector3(q[0], q[1], c + 0.17)), q[2])
		if q[0] == 2.3:  # the one behind the box's slit; lamps are named by their order
			source("loop", Vector3(-0.2, 7.4, c + 0.42))
	_hewn_wall(
		Transform3D(Basis(), Vector3(-a - 0.5, 0, c)),
		Vector2(a * 2.0 + 1.0, SEEN),
		_batter,
		holes,
		1.9,
		WALL,
		_lamp_soot
	)
	holes = []
	var turned := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	for q: Array in side:
		holes.append([c + 0.5 - q[0] - 0.4, c + 0.5 - q[0] + 0.4, q[1] - 0.8, q[1] + 0.8])
		_bow_loop(Transform3D(turned, Vector3(a + 0.17, q[1], q[0])), q[2])
	_hewn_wall(
		Transform3D(turned, Vector3(a, 0, c + 0.5)),
		Vector2(c * 2.0 + 0.5, SEEN),
		_batter,
		holes,
		2.3,
		WALL
	)
	_footing()
	_corners()
	_string_course()
	_door_arch()
	_yett()
	_worn_steps()
	_beacon_panel(Vector3(DOOR_X, 4.6, c + 0.2))
	_murder_box()
	var dice := rng.state
	_battlements(a, c, TOP)
	# Its shadow: a plain block with the same teeth and the box over the door.
	var shade := _shade_shape()
	var stones := st
	var after := rng.state
	st = shade
	rng.state = dice
	_battlements(a - 0.15, c - 0.15, TOP)
	box(Vector3(0, TOP * 0.5 - 0.6, 0), Vector3(a * 2.0 - 0.3, TOP + 1.2, c * 2.0 - 0.3), TOWER)
	box(Vector3(DOOR_X, 8.2, c + 0.3), Vector3(2.4, 1.6, 0.9), TOWER)
	st = stones
	rng.state = after
	# The gallowglass's cloth still hangs, faded woad over undyed.
	for s: float in [-1.0, 1.0]:
		_banner(Vector3(s * 2.35 - 0.1, 8.2, c + 0.34), 0.95, 1.75, s)
	var node := finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(a * 2.2, 14.0, c * 2.2)),
		Transform3D(Basis(), Vector3(0, 6.5, 0))
	)
	_spare_the_lamps(node)
	_shade_with(node, shade, LAMPLESS)


## The wall by the brighter door lamp has gone black with its smoke (and in its full light
## pale stone would burn out to one patch).
func _lamp_soot(x: float, y: float) -> float:
	var off := Vector2(x - HALF.x - 0.5 - DOOR_X - 1.75, (y - 2.9) * 0.8)
	return 0.55 * smoothstep(2.2, 0.5, off.length())


## How far the face of the wall stands out at height y.
func _batter(y: float) -> float:
	for k in range(BATTER.size() - 1):
		if y < BATTER[k + 1][0]:
			return lerpf(
				BATTER[k][1], BATTER[k + 1][1], inverse_lerp(BATTER[k][0], BATTER[k + 1][0], y)
			)
	return 0.0


## The dark mass the stones are laid against, open at the door; above SEEN it is the wall.
func _core() -> void:
	for k in range(BATTER.size()):
		var y0: float = BATTER[k][0]
		var y1: float = TOP if k == BATTER.size() - 1 else minf(BATTER[k + 1][0], SEEN)
		if k == BATTER.size() - 1:
			y0 = SEEN
		var back := 0.05 if y0 >= SEEN else 0.4
		var col := TOWER if y0 >= SEEN else WALL * Color(0.22, 0.22, 0.24, 0.4)
		for f: Array in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var out := Vector3(f[0], 0, f[1])
			var side := Vector3(-f[1], 0, f[0])
			var ext: float = HALF.x if f[0] != 0 else HALF.y
			var wide: float = HALF.y if f[0] != 0 else HALF.x
			var at := func(x: float, y: float) -> Vector3:
				var grow := _batter(y) - back
				var run := clampf(x, -wide - grow, wide + grow)
				return out * (ext + grow) + side * run + Vector3(0, y, 0)
			var strips := [[-9.0, 9.0, y0]]
			if f[1] == 1 and y0 < 3.4:  # side is -x here
				strips = [[-9.0, -DOOR_X - 0.9, y0], [-DOOR_X + 0.9, 9.0, y0]]
				if y1 > 3.6:
					strips.append([-DOOR_X - 0.9, -DOOR_X + 0.9, 3.6])
			for q: Array in strips:
				KIT.quad(
					st,
					at.call(q[0], q[2]),
					at.call(q[1], q[2]),
					at.call(q[1], y1),
					at.call(q[0], y1),
					col,
					out
				)
	KIT.quad(
		st,
		Vector3(-HALF.x, TOP, -HALF.y),
		Vector3(HALF.x, TOP, -HALF.y),
		Vector3(HALF.x, TOP, HALF.y),
		Vector3(-HALF.x, TOP, HALF.y),
		BLOCK,
		Vector3.UP
	)


## Great stones the tower stands on, rolled here whole: no two stand out alike.
func _footing() -> void:
	for q: Array in [
		[Transform3D(Basis(), Vector3(0, 0, HALF.y)), HALF.x],
		[
			Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(HALF.x, 0, 0)),
			HALF.y
		]
	]:
		var at: Transform3D = q[0]
		var end := float(q[1]) + 0.45
		var x := -end
		while x < end - 0.1:
			var w := rng.randf_range(1.3, 2.3)
			if end - x - w < 0.8:
				w = (end - x) * (0.55 if end - x > 2.3 else 1.0)
			var spot := at * Vector3(x + w * 0.5, 0, 0)
			var foot := minf(ground(spot.x, spot.z), 0.1) - 0.45
			var tall := rng.randf_range(1.2, 1.75)
			var front := rng.randf_range(0.72, 0.92)
			if at.basis.z.z > 0.5 and x < DOOR_X + 1.3 and x + w > DOOR_X - 1.3:
				tall = 0.85 - foot  # under the door
				front = 0.6
			var deep := 1.2
			var mid := Vector3(x + w * 0.5, foot + tall * 0.5, front - deep * 0.5)
			var half := Vector3(w * 0.5 - 0.02, tall * 0.5, deep * 0.5)
			var cut := HEWN_SPLIT.block(half, rng, 0.06, 2, 0.2)
			# Its head runs back to the wall, so that nobody takes it for a bench.
			var back := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(0.8, 1.3))
			back = back.normalized()
			cut.append(
				Plane(back, back.dot(Vector3(0, half.y, half.z - rng.randf_range(0.16, 0.3))))
			)
			_hewn(at * Transform3D(Basis(), mid), cut, vary(_hewn_tone(WALL, 1.55), 0.14), 0.16)
			x += w
	# What the wind has left at its foot, deepest toward the corners.
	var from := rng.randf() * TAU
	var deep := func(x: float, y: float) -> float:
		var high := 0.05 + 0.04 * absf(x) + 0.12 * _hewn_wander(x, from)
		high *= smoothstep(-0.05, 0.75, y)
		var clear := minf(absf(x - DOOR_X) - 1.2, 5.3 - absf(x))
		return minf(high, clear * 0.5) - 0.05
	_hewn_snow(
		_hewn_level(Vector3(0, 0, HALF.y + 1.4)), Rect2(-5.3, 0, 10.6, 0.85), deep, 0.13, true
	)


## Long and short: dressed corner stones, each bedded across the one below, standing
## proud of the wall, their edges gone round.
func _corners() -> void:
	st.set_uv(Vector2(2.0, 0.0))  # bare: the pale edges must run clean up the tower
	for s: float in [-1.0, 1.0]:
		var y := 0.9
		var k := 0 if s > 0.0 else 1
		while y < SEEN + 0.6:
			var up := y / SEEN
			var tall := rng.randf_range(0.62, 0.8) * lerpf(1.15, 0.9, up)
			var long := rng.randf_range(1.5, 1.8) * lerpf(1.15, 0.85, up)
			var short := rng.randf_range(0.8, 0.92)
			var size := Vector3(long if k % 2 else short, tall - 0.015, short if k % 2 else long)
			var out := _batter(y + tall * 0.5) + rng.randf_range(0.13, 0.2)
			var mid := Vector3(
				s * (HALF.x + out - size.x * 0.5), y + tall * 0.5, HALF.y + out - size.z * 0.5
			)
			var cut := HEWN_SPLIT.block(size * 0.5, rng, 0.02, 1 if rng.randf() < 0.6 else 2, 0.2)
			_hewn(Transform3D(Basis(), mid), cut, vary(_hewn_tone(DRESSED, 1.12), 0.1), 0.1)
			y += tall
			k += 1
	st.set_uv(Vector2.ZERO)


## A ledge of slabs round the tower under the upper loops, that throws the wet off.
func _string_course() -> void:
	var y := 6.25
	var out := _batter(y)
	for q: Array in [
		[Transform3D(Basis(), Vector3(0, y, HALF.y + out)), HALF.x],
		[
			Transform3D(
				Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(HALF.x + out, y, 0)
			),
			HALF.y
		]
	]:
		var at: Transform3D = q[0]
		var x := -float(q[1]) - 0.15
		while x < float(q[1]):
			var w := minf(rng.randf_range(0.8, 1.5), float(q[1]) + 0.2 - x)
			var mid := Vector3(x + w * 0.5, rng.randf_range(-0.02, 0.02), -0.02)
			var size := Vector3(w - 0.02, 0.24, 0.5)
			if at.basis.z.x > 0.5 or absf(mid.x - DOOR_X) > 1.2 + w * 0.5 - 0.3:
				var cut := HEWN_SPLIT.block(size * 0.5, rng, 0.03, 1, 0.2)
				_hewn(
					at * Transform3D(Basis(), mid), cut, vary(_hewn_tone(DRESSED, 0.9), 0.12), 0.06
				)
			x += w
	var z := HALF.y + out + 0.2
	icicles(Vector3(-4.2, y - 0.1, z), Vector3(-2.9, y - 0.1, z), 5.0, 0.6)
	icicles(Vector3(1.7, y - 0.1, z), Vector3(3.0, y - 0.1, z), 4.0, 0.5)


## A narrow loop, splayed, with two dressed stones a side, a lintel and a sill.
func _bow_loop(m: Transform3D, hot: bool) -> void:
	for s: float in [-1.0, 1.0]:
		for k in range(2):
			var wide := 0.36 if (k + int(s > 0.0)) % 2 else 0.25
			var mid := Vector3(s * (0.13 + wide * 0.5), -0.32 + k * 0.64, 0.0)
			var cut := HEWN_SPLIT.block(Vector3(wide, 0.63, 0.42) * 0.5, rng, 0.02, 0, 0.0)
			_hewn(m * Transform3D(Basis(), mid), cut, vary(DRESSED, 0.1), 0.06)
	for q: Array in [[0.78, 0.95, 0.3, 0.44], [-0.77, 1.05, 0.24, 0.6]]:
		var cut := HEWN_SPLIT.block(Vector3(q[1], q[2], q[3]) * 0.5, rng, 0.02, 1, 0.2)
		_hewn(m * Transform3D(Basis(), Vector3(0, q[0], 0.0)), cut, vary(DRESSED, 0.1), 0.05)
	KIT.box(
		glow() if hot else st,
		m,
		Vector3(0, 0, -0.05),
		Vector3(0.28, 1.32, 0.1),
		PANE_HOT if hot else DARK
	)
	if hot:
		source("loop", m * Vector3(0, 0, 0.25))


## The stones of a pointed arch, half `w` wide inside and `thick` through the ring, from
## its springing at height `y`: `n` a side and a key. Returns nothing but stones.
func _arch(w: float, y: float, thick: Vector2, depth: Vector2, n: int, col: Color) -> void:
	var off := w * 0.35  # each side is struck from a point beyond the middle
	var r := w + off
	var end := acos(off / r)
	for s: float in [-1.0, 1.0]:
		for k in range(n):
			var deep := thick.x if k % 2 else thick.y
			var a0 := end * k / (n + 0.5) + 0.012
			var a1 := end * (k + 1) / (n + 0.5) - 0.012
			var at := func(ang: float, far: float) -> Vector2:
				var x := cos(ang) * (r + far) - off
				return Vector2(DOOR_X + s * maxf(x, 0.008), y + sin(ang) * (r + far))
			var mid := at.call((a0 + a1) * 0.5, deep) as Vector2
			var shape := [
				at.call(a0, 0.0), at.call(a0, deep), mid, at.call(a1, deep), at.call(a1, 0.0)
			]
			var proud := depth.y + rng.randf_range(-0.04, 0.04)
			_hewn_outline(Transform3D(), shape, depth.x, proud, vary(col, 0.12), 0.05)
	# The key, a size bigger than the rest and standing out from them.
	var foot := end * n / (n + 0.5) + 0.01
	var x0 := cos(foot) * r - off
	var x1 := cos(foot) * (r + thick.y) - off
	var high := y + sin(end) * (r + thick.y)
	var shape := [
		Vector2(DOOR_X - x0, y + sin(foot) * r),
		Vector2(DOOR_X + x0, y + sin(foot) * r),
		Vector2(DOOR_X + x1 * 1.15, high),
		Vector2(DOOR_X - x1 * 1.15, high + 0.03)
	]
	_hewn_outline(Transform3D(), shape, depth.x, depth.y + 0.08, _hewn_tone(col, 1.08), 0.05)


## The door stands deep in the wall: one arch proud of it, a lower one behind.
func _door_arch() -> void:
	var c := HALF.y
	var spring := 2.25
	for q: Array in [
		[0.86, c - 0.3, c + 0.86, _hewn_tone(DRESSED, 1.08)],
		[0.68, c - 0.3, c + 0.5, _hewn_tone(WALL, 1.1)]
	]:
		var w: float = q[0]
		var outer := w > 0.8
		for s: float in [-1.0, 1.0]:
			var y := DOOR_Y - (0.35 if outer else 0.05)
			var k := 0 if s < 0.0 else 1
			while y < spring - 0.01:
				var tall := minf(rng.randf_range(0.42, 0.56), spring - y)
				if spring - y - tall < 0.25:
					tall = spring - y
				var wide := (0.72 if k % 2 else 0.46) if outer else 0.3
				var size := Vector3(wide, tall - 0.015, float(q[2]) - float(q[1]))
				var mid := Vector3(
					DOOR_X + s * (w + wide * 0.5), y + tall * 0.5, (float(q[1]) + float(q[2])) * 0.5
				)
				_hewn_block(mid, size, vary(q[3], 0.12), 0.06)
				y += tall
				k += 1
		var thick := Vector2(0.42, 0.52) if outer else Vector2(0.26, 0.26)
		_arch(w, spring, thick, Vector2(q[1], q[2]), 5 if outer else 4, q[3])
	KIT.column(
		st,
		Transform3D(),
		DOOR_X - 1.0,
		DOOR_X + 1.0,
		c - 0.4,
		c + 0.26,
		-0.4,
		0.94,
		0.94,
		BLOCK,
		BLOCK
	)
	for s: float in [-1.0, 1.0]:
		var hook := Vector3(DOOR_X + s * 1.75, 3.05, c + 1.05)
		KIT.beam(st, hook - Vector3(0, 0, 0.8), hook, 0.07, IRON)
		KIT.beam(st, hook - Vector3(0, 0.45, 0.75), hook - Vector3(0, 0, 0.25), 0.05, IRON)
		lantern(hook, "tower_lamp" if s > 0 else "small_lamp")


## The oak door, and before it the yett: a grille of bars woven through each other.
func _yett() -> void:
	var z := HALF.y + 0.08
	var iron := Color(0.2, 0.2, 0.23, 0.1)
	for k in range(4):
		var x := DOOR_X - 0.51 + k * 0.34
		box(
			Vector3(x, 2.15, z - 0.06),
			Vector3(0.325, 2.4, 0.1),
			swept(vary(_hewn_tone(OAK, 2.3), 0.25))
		)
	for k in range(5):
		var x := DOOR_X - 0.56 + k * 0.28
		KIT.beam(st, Vector3(x, 1.0, z + 0.1), Vector3(x, 3.3, z + 0.1), 0.065, iron)
	for k in range(5):
		var y := 1.2 + k * 0.4
		KIT.beam(
			st,
			Vector3(DOOR_X - 0.68, y, z + 0.13),
			Vector3(DOOR_X + 0.68, y, z + 0.13),
			0.075,
			iron
		)
		for i in range(5):  # a collar where two bars cross
			var x := DOOR_X - 0.56 + i * 0.28
			box(Vector3(x, y, z + 0.16), Vector3(0.12, 0.12, 0.06), iron * Color(1.9, 1.85, 1.8, 1))
	box(Vector3(DOOR_X + 0.42, 1.8, z + 0.2), Vector3(0.24, 0.3, 0.1), _hewn_tone(RUST, 1.3))


## Steps trodden hollow in the middle, the snow shovelled to both sides.
func _worn_steps() -> void:
	var z0 := HALF.y + 2.45
	var z1 := HALF.y + 0.35
	var wide := 1.3
	var cols := 13
	for k in range(5):
		var y := 0.2 * (k + 1)
		var front := lerpf(z0, z1, k / 5.0)
		var back := front - 0.5 if k < 4 else z1 - 0.1
		var ends := wide + rng.randf_range(-0.04, 0.04)
		var joint := rng.randi_range(4, 8)
		var tone := vary(_hewn_tone(DRESSED, 1.02), 0.08)
		var hollow := rng.randf_range(0.05, 0.08)
		var skew := rng.randf_range(-0.2, 0.2)
		var at := func(i: int, up: float, z: float) -> Vector3:
			var u := (i * 2.0 / cols) - 1.0
			var dip := hollow * clampf(1.0 - pow(absf(u - skew), 2.0) * 1.6, 0.0, 1.0)
			return Vector3(DOOR_X + u * ends, y - dip - up, z + 0.5 * dip * float(z > back))
		for i in range(cols):
			var u := absf((i + 0.5) * 2.0 / cols - 1.0)
			var col := tone if i < joint else tone * Color(0.86, 0.86, 0.88, 1)
			if i == joint:
				col = tone * Color(0.5, 0.5, 0.5, 1)
			st.set_uv(Vector2(2.0, 0.0))
			KIT.quad(
				st,
				at.call(i, 0.07, front),
				at.call(i + 1, 0.07, front),
				at.call(i + 1, 0.8, front),
				at.call(i, 0.8, front),
				col * Color(0.62, 0.62, 0.64, 1),
				Vector3.BACK
			)
			KIT.quad(
				st,
				at.call(i, 0.07, front),
				at.call(i + 1, 0.07, front),
				at.call(i + 1, 0.0, front - 0.07),
				at.call(i, 0.0, front - 0.07),
				col * Color(1.3, 1.3, 1.3, 1),
				Vector3(0, 1, 1)
			)
			# Bare where feet go, white at the ends (UV.x in hold_stone.gdshader).
			st.set_uv(Vector2(2.0 + smoothstep(0.62, 0.9, u), 0.0))
			KIT.quad(
				st,
				at.call(i, 0.0, front - 0.07),
				at.call(i + 1, 0.0, front - 0.07),
				at.call(i + 1, 0.0, back),
				at.call(i, 0.0, back),
				col,
				Vector3.UP
			)
		st.set_uv(Vector2.ZERO)
		KIT.quad(
			st,
			Vector3(DOOR_X + ends, y, front),
			Vector3(DOOR_X + ends, y, back),
			Vector3(DOOR_X + ends, y - 0.8, back),
			Vector3(DOOR_X + ends, y - 0.8, front),
			tone * Color(0.7, 0.7, 0.7, 1),
			Vector3.RIGHT
		)
	# Shovelled to both sides: a ridge down each end of the flight, banked up from outside.
	var rise := Vector3(0, 1.0, z1 - z0)
	var up := rise.normalized()
	var flight := Transform3D(
		Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), Vector3(DOOR_X, 0.1, z0 - 0.05)
	)
	for s: float in [-1.0, 1.0]:
		var from := rng.randf() * TAU
		var ridge := func(x: float, y: float) -> float:
			var off := absf(s * x - wide + 0.02) / (0.25 + 0.08 * _hewn_wander(y * 2.0, from))
			var high := 0.08 + 0.05 * _hewn_wander(y * 1.5, from + 2.0)
			return high * (1.0 - off * off) - 0.03 - 0.3 * smoothstep(0.3, 0.0, y)
		_hewn_snow(flight, Rect2(s * wide - 0.45, 0.0, 0.9, rise.length()), ridge, 0.1)
		var bank := func(x: float, y: float) -> float:
			var off := clampf((s * x - wide + 0.1) / 0.62, 0.0, 1.0)
			var high := (0.12 + y * 0.1) * (1.0 - off * off) + 0.05 * _hewn_wander(y * 2.0, from)
			return high - 0.06 - 0.3 * smoothstep(0.3, 0.0, y)
		var span := Rect2(minf(s * (wide - 0.1), s * (wide + 0.6)), 0.0, 0.7, 1.75)
		_hewn_snow(_hewn_level(Vector3(DOOR_X, 0, z0)), span, bank, 0.1, true)


## A carved stone over the door: a beacon burning in its basket, a rope laid round it.
func _beacon_panel(at: Vector3) -> void:
	var m := Transform3D(Basis(), at)
	var field := WALL * Color(0.55, 0.55, 0.58, 0.4)
	var carved := DRESSED * Color(1.12, 1.12, 1.12, 0.4)
	KIT.box(st, m, Vector3(0, 0, 0.02), Vector3(1.1, 1.1, 0.1), field)
	for s: float in [-1.0, 1.0]:
		_hewn_block(at + Vector3(s * 0.61, 0, 0.1), Vector3(0.2, 1.2, 0.36), DRESSED, 0.05)
	_hewn_block(at + Vector3(0, -0.62, 0.12), Vector3(1.55, 0.2, 0.42), DRESSED, 0.05)
	_hewn_outline(  # the hood that keeps the wet off it
		m,
		[
			Vector2(-0.85, 0.56),
			Vector2(0.85, 0.56),
			Vector2(0.85, 0.68),
			Vector2(0.0, 0.94),
			Vector2(-0.85, 0.68)
		],
		-0.1,
		0.46,
		_hewn_tone(DRESSED, 1.05),
		0.05
	)
	for k in range(18):
		var ang := TAU * k / 18.0
		var bead := Vector3(cos(ang), sin(ang), 0) * 0.42 + Vector3(0, -0.02, 0.1)
		var turn := Basis(Vector3.BACK, ang + 0.75)
		var cut := HEWN_SPLIT.block(Vector3(0.05, 0.095, 0.05), rng, 0.0, 0, 0.0)
		_hewn(m * Transform3D(turn, bead), cut, carved, 0.03)
	var leaf := [
		Vector2(0, -0.02),
		Vector2(0.085, 0.1),
		Vector2(0.07, 0.2),
		Vector2(0, 0.36),
		Vector2(-0.07, 0.2),
		Vector2(-0.085, 0.1)
	]
	for q: Array in [[-0.13, -0.5, 0.72], [0.13, 0.5, 0.72], [0.0, 0.0, 1.0]]:
		var turn := Basis(Vector3.BACK, -float(q[1])).scaled(Vector3(q[2], q[2], 1))
		_hewn_outline(
			m * Transform3D(turn, Vector3(q[0], -0.06, 0.02)), leaf, 0.0, 0.13, carved, 0.03
		)
	_hewn_outline(
		m,
		[Vector2(-0.24, -0.07), Vector2(0.24, -0.07), Vector2(0.13, -0.24), Vector2(-0.13, -0.24)],
		0.0,
		0.17,
		carved,
		0.03
	)
	_hewn_outline(
		m,
		[Vector2(-0.04, -0.22), Vector2(0.04, -0.22), Vector2(0.11, -0.37), Vector2(-0.11, -0.37)],
		0.0,
		0.13,
		carved,
		0.02
	)


## The box over the door, on corbels of three stones each, its floor open between them.
func _murder_box() -> void:
	var c := HALF.y
	var x0 := DOOR_X - 1.3
	var x1 := DOOR_X + 1.3
	for k in range(4):
		var x := lerpf(x0 + 0.18, x1 - 0.18, k / 3.0)
		for i in range(3):
			var out: float = [0.5, 0.86, 1.22][i]
			var y := 5.55 + i * 0.3
			var nose := 0.16
			var turned := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
			_hewn_outline(
				Transform3D(turned, Vector3(x, y, c)),
				[
					Vector2(-0.1, 0),
					Vector2(out - nose, 0),
					Vector2(out, nose),
					Vector2(out, 0.29),
					Vector2(-0.1, 0.29)
				],
				-0.21,
				0.21,
				vary(_hewn_tone(DRESSED, 1.15), 0.1),
				0.04
			)
	_hewn_block(Vector3(DOOR_X, 6.56, c + 0.55), Vector3(2.85, 0.24, 1.15), DRESSED, 0.07)
	var dark := WALL * Color(0.25, 0.25, 0.26, 0.4)
	KIT.column(st, Transform3D(), x0 + 0.2, x1 - 0.2, c, c + 0.72, 6.5, 8.4, 8.4, dark, dark)
	var flat := func(_y: float) -> float: return 0.0
	_hewn_wall(
		Transform3D(Basis(), Vector3(x0, 6.68, c + 0.98)),
		Vector2(x1 - x0, 1.75),
		flat,
		[[x1 - DOOR_X - 0.45, x1 - DOOR_X + 0.25, 0.0, 1.55]],
		1.5,
		_hewn_tone(WALL, 1.12)
	)
	_hewn_wall(
		Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(x1, 6.68, c + 0.98)),
		Vector2(1.0, 1.75),
		flat,
		[],
		1.5,
		_hewn_tone(WALL, 1.12)
	)
	# The watcher's slit in its front. The light is the one behind it in the wall.
	for s: float in [-1.0, 1.0]:
		var mid := Vector3(-0.2 + s * 0.27, 7.42, c + 0.85)
		_hewn_block(mid, Vector3(0.28, 1.35, 0.4), vary(DRESSED, 0.1), 0.05)
	KIT.box(
		glow(), Transform3D(), Vector3(-0.2, 7.42, c + 0.84), Vector3(0.28, 1.35, 0.1), PANE_HOT
	)
	# Slates pitched over it, the snow sliding off them.
	var pitch := Transform3D(Basis(Vector3.RIGHT, -0.95), Vector3(DOOR_X, 8.4, c + 1.14))
	for row in range(3):
		var x := -1.5
		while x < 1.45:
			var w := minf(rng.randf_range(0.34, 0.62), 1.5 - x)
			var y := row * 0.42 + rng.randf_range(-0.05, 0.05)
			_hewn_outline(
				pitch * Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, y, 0.1)),
				[
					Vector2(x, 0),
					Vector2(x + w - 0.02, rng.randf_range(-0.04, 0.04)),
					Vector2(x + w - 0.02, 0.55),
					Vector2(x, 0.55)
				],
				-0.04,
				0.04,
				swept(vary(_hewn_tone(SLATE, 1.0), 0.3)),
				0.02
			)
			x += w
	var from := rng.randf() * TAU
	var deep := func(x: float, y: float) -> float:
		var low := 0.75 + 0.35 * _hewn_wander(x * 1.6, from)
		return 0.06 + minf(0.14, (y - low) * 0.5) - 0.12 * smoothstep(1.35, 1.5, absf(x))
	_hewn_snow(pitch * Transform3D(Basis(), Vector3(0, 0, 0.07)), Rect2(-1.5, 0.2, 3.0, 1.15), deep)


func _banner(top: Vector3, wide: float, tall: float, sway: float) -> void:
	KIT.beam(
		st, top + Vector3(-wide * 0.65, 0.05, 0), top + Vector3(wide * 0.65, 0.05, 0), 0.07, OAK
	)
	var rows := 9
	var cols := 5
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / cols
		var v := float(j) / rows
		var ragged := 0.22 * sin(i * 2.4 + sway) if j == rows else 0.0
		return (
			top
			+ Vector3(
				(u - 0.5) * wide + 0.05 * sin(v * 4.0 + sway),
				-tall * v + ragged,
				0.07 * sin(u * 7.0 + v * 3.0 + sway) * (0.4 + v)
			)
		)
	for j in range(rows):
		for i in range(cols):
			var edge: bool = i == 0 or i == cols - 1
			var col := Color(0.3, 0.275, 0.23, 0.1) if edge else Color(0.1, 0.16, 0.3, 0.1)
			KIT.quad(
				st,
				at.call(i, j),
				at.call(i + 1, j),
				at.call(i + 1, j + 1),
				at.call(i, j + 1),
				vary(col, 0.1),
				Vector3.BACK
			)


## Irish battlements: each merlon steps up in the middle.
func _battlements(a: float, c: float, top: float) -> void:
	for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var out := Vector3(f[0], 0, f[1])
		var side := Vector3(-f[1], 0, f[0])
		var ext: float = a if f[0] != 0 else c
		var wide: float = c if f[0] != 0 else a
		var m := Transform3D(Basis(side, Vector3.UP, out), out * ext + Vector3(0, top, 0))
		KIT.column(st, m, -wide, wide, -0.42, 0.06, -0.1, 0.62, 0.62, TOWER, BLOCK)
		for k in range(3):
			var u := lerpf(-wide, wide, (k + 0.5) / 3.0)
			KIT.column(st, m, u - 0.8, u + 0.8, -0.42, 0.06, 0.6, 1.15, 1.15, TOWER, BLOCK)
			if rng.randf() > 0.15:
				KIT.column(st, m, u - 0.38, u + 0.38, -0.42, 0.06, 1.1, 1.72, 1.72, TOWER, BLOCK)
