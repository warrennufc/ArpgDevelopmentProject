extends RefCounted
## The Solasi's two bronze instruments (World & Levels tool, not shipped): the armillary in
## its court and the mural quadrant its lane is named for. Also the flat cast band and the
## dressed wall stone that they share with the Binding Lens (solasi_lens.gd). Matched to
## Tycho Brahe's great armillary and wall quadrant
## (docs/art/inspiration/reference/act4-rathsolas.md). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const S := preload("res://tools/world/levels/solasi_shapes.gd")

## Cast bronze gone brown, and the same metal where hands and weather keep it bright.
const CAST := Color(0.25, 0.15, 0.065, 0.0)
const CAST_DARK := Color(0.13, 0.078, 0.038, 0.0)
const RUBBED := Color(0.5, 0.32, 0.13, 0.0)
const WORN_GILT := Color(0.58, 0.4, 0.15, 0.0)
## Dressed stone: alpha 0.21 draws the face of one block.
const DRESSED := Color(0.46, 0.44, 0.41, 0.21)
const DRESSED_ROCK := Color(0.4, 0.385, 0.36, 1.0)
const JOINT := Color(0.15, 0.145, 0.145, 0.0)
const SPARK := Color(1.0, 0.0, 0.0, 1.0)

var works: RefCounted


func _init(landmarks: RefCounted) -> void:
	works = landmarks


## Four corners in order round the face, each with its own normal and colour.
static func face(st: SurfaceTool, p: Array, n: Array, c: Array) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = p[t[0]]
		var cross := ((p[t[1]] as Vector3) - a).cross((p[t[2]] as Vector3) - a)
		if cross.length_squared() < 1e-12:
			continue
		# Godot's front faces wind clockwise as seen from the front.
		var turned := cross.dot(n[t[0]] + n[t[1]] + n[t[2]]) > 0.0
		for i: int in [t[0], t[2], t[1]] if turned else t:
			st.set_normal((n[i] as Vector3).normalized())
			st.set_color(c[i])
			st.add_vertex(p[i])


## A heavy flat band, cast in a hoop round local Z: `size` is its inner and outer radius,
## its back and its front; `arc` where it starts and ends and in how many pieces. Its front
## arrises are rubbed bright. The back is left out: the camera never goes round it. `warp`
## may bend it: it gets a point, its angle, and gives the point back.
static func band(
	st: SurfaceTool,
	xf: Transform3D,
	size: Vector4,
	arc: Vector3,
	col: Color,
	edge: Color,
	warp := Callable()
) -> void:
	var bevel := minf(0.05, minf(size.y - size.x, size.w - size.z) * 0.3)
	var cut := [
		Vector2(size.x, size.z),
		Vector2(size.x, size.w - bevel),
		Vector2(size.x + bevel, size.w),
		Vector2(size.y - bevel, size.w),
		Vector2(size.y, size.w - bevel),
		Vector2(size.y, size.z),
	]
	var n := int(arc.z)
	for k in range(n):
		var ang := [lerpf(arc.x, arc.y, float(k) / n), lerpf(arc.x, arc.y, float(k + 1) / n)]
		for i in range(5):
			var along: Vector2 = cut[i + 1] - cut[i]
			var out := Vector2(-along.y, along.x).normalized()
			var pts := []
			var nor := []
			var cols := []
			for c: Array in [[0, i], [1, i], [1, i + 1], [0, i + 1]]:
				var a: float = ang[c[0]]
				var q: Vector2 = cut[c[1]]
				var v := Vector3(cos(a) * q.x, sin(a) * q.x, q.y)
				if warp.is_valid():
					v = warp.call(v, a)
				pts.append(xf * v)
				nor.append(xf.basis * Vector3(cos(a) * out.x, sin(a) * out.x, out.y))
				var tone := 0.94 + 0.08 * sin(a * 3.1 + size.y)
				# One tone of bronze: only here and there is an edge worn bright.
				var rub := clampf(1.7 * sin(a * 2.3 + size.x * 5.0) - 0.7, 0.12, 1.0)
				var cc := col.lerp(edge, rub) if i == 1 or i == 3 else col * tone
				cc.a = 0.0
				cols.append(cc)
			face(st, pts, nor, cols)
	# The two ends of a band that does not close.
	if absf(absf(arc.y - arc.x) - TAU) > 0.01:
		for a: float in [arc.x, arc.y]:
			var end := []
			for q: Vector2 in [cut[0], cut[1], cut[4], cut[5]]:
				var v := Vector3(cos(a) * q.x, sin(a) * q.x, q.y)
				end.append(xf * (warp.call(v, a) if warp.is_valid() else v))
			var out := xf.basis * Vector3(-sin(a), cos(a), 0) * (1.0 if a == arc.y else -1.0)
			face(st, end, [out, out, out, out], [edge, edge, edge, edge])


## A mark let into the front of a band, from radius r0 to r1 at angle `a`, `w` metres wide.
static func mark(
	st: SurfaceTool, xf: Transform3D, a: float, at: Vector3, w: float, col: Color
) -> void:
	var out := Vector3(cos(a), sin(a), 0)
	var side := Vector3(-out.y, out.x, 0) * w * 0.5
	var z := Vector3(0, 0, at.z)
	KIT.quad(
		st,
		xf * (out * at.x - side + z),
		xf * (out * at.y - side + z),
		xf * (out * at.y + side + z),
		xf * (out * at.x + side + z),
		col,
		xf.basis.z
	)


## A dressed stone in a wall, its worn face to local +Z: `c` its middle, `size` its full size.
static func stone(
	st: SurfaceTool,
	xf: Transform3D,
	c: Vector3,
	size: Vector3,
	dice: RandomNumberGenerator,
	col := DRESSED
) -> void:
	var tone := dice.randf_range(0.74, 1.16)
	var warm := dice.randf_range(-0.02, 0.025)
	var cc := Color(col.r * tone + warm, col.g * tone, col.b * tone - warm, col.a)
	var turn := Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, dice.randf_range(-0.012, 0.012))
	var side := Color(cc.r * 0.8, cc.g * 0.8, cc.b * 0.84, cc.a)
	S.block(st, xf * Transform3D(turn, c), Vector3(size.x, size.z, size.y), 0.075, side, cc)


## One round step or floor of laid stones, front of it only: some sunk, some gone. `ring`
## as in solasi_shapes.gd `ring_course`, and `heave` [from, to, how much] where it is thrown up.
static func worn_course(
	st: SurfaceTool, xf: Transform3D, dice: RandomNumberGenerator, ring: Dictionary, col: Color
) -> void:
	var r: float = ring["r"]
	var tall: float = ring["tall"]
	var deep: float = ring["deep"]
	var a: float = ring["from"]
	var heave: Array = ring.get("heave", [9.0, 9.0, 0.0])
	while a < float(ring["to"]):
		var wide: float = float(ring["length"]) * dice.randf_range(0.65, 1.35) / r
		var mid := a + wide * 0.5
		a += wide
		if dice.randf() < float(ring.get("gone", 0.05)):
			continue
		var out := r - deep * 0.5 + dice.randf_range(-0.09, 0.05)
		var turn := Basis(Vector3.UP, mid + dice.randf_range(-0.03, 0.03))
		var up := dice.randf_range(-0.05, 0.02)
		turn = turn * Basis(Vector3.RIGHT, dice.randf_range(-0.015, 0.05))
		turn = turn * Basis(Vector3.BACK, dice.randf_range(-0.03, 0.03))
		if mid > float(heave[0]) and mid < float(heave[1]):
			var h: float = heave[2]
			turn = turn * Basis(Vector3.BACK, dice.randf_range(-h, h))
			turn = turn * Basis(Vector3.RIGHT, dice.randf_range(-h, h))
			up += dice.randf_range(-0.05, 0.16)
		var at := Vector3(sin(mid) * out, float(ring["y"]) + tall * 0.5 + up, cos(mid) * out)
		var tone := dice.randf_range(0.76, 1.12)
		var c := Color(col.r * tone, col.g * tone, col.b * tone, col.a)
		var size := Vector3(2.0 * r * tan(wide * 0.5) - 0.05, tall, deep)
		S.block(st, xf * Transform3D(turn, at), size, 0.085, c * Color(0.8, 0.8, 0.84, 1), c)


## The armillary: a globe of flat bronze bands on four cast arms. Its ecliptic sprang open
## when the star cracked, and star-glass has grown where the little earth was.
func armillary() -> void:
	var st: SurfaceTool = works.get("st")
	var rng: RandomNumberGenerator = works.get("rng")
	var flat := Transform3D()
	for s: Array in [
		[1.95, -0.2, 0.5, 0.75, 0.72], [1.45, 0.3, 0.3, 0.8, 0.62], [0.95, 0.6, 0.3, 0.9, 0.6]
	]:
		KIT.prism(st, flat, Vector3(0, s[1], 0), s[0], s[0], s[2] - 0.1, 12, JOINT, JOINT)
		var ring := {"r": s[0] + 0.15, "y": s[1], "tall": s[2], "deep": s[3], "length": s[4]}
		# The far side of a step is hidden by the one above it.
		ring.merge({"from": -1.9, "to": 3.5, "gone": 0.07})
		worn_course(st, flat, rng, ring, DRESSED * Color(0.84, 0.84, 0.84, 1))
	var y := 0.9
	(
		S
		. lathe(
			st,
			Transform3D(Basis(), Vector3(0, y, 0)),
			PackedVector2Array(
				[
					Vector2(0.62, -0.1),
					Vector2(0.62, 0.12),
					Vector2(0.44, 0.24),
					Vector2(0.3, 0.42),
					Vector2(0.3, 0.6),
					Vector2(0.46, 0.72),
					Vector2(0.46, 0.84),
					Vector2(0.0, 0.92),
				]
			),
			14,
			PackedColorArray([CAST_DARK, CAST, RUBBED, CAST_DARK, CAST, RUBBED, CAST, CAST_DARK]),
			0.5
		)
	)
	var c := Vector3(0, y + 2.9, 0)
	for k in range(4):
		var a := TAU * k / 4.0 + 0.32
		var out := Vector3(cos(a), 0, sin(a))
		var pts := PackedVector3Array()
		for q: Array in [
			[0.2, 0.55], [0.75, 0.62], [1.35, 1.0], [1.78, 1.7], [1.9, 2.4], [1.92, 2.85]
		]:
			pts.append(out * float(q[0]) + Vector3(0, y + float(q[1]), 0))
		S.tube(st, pts, PackedFloat32Array([0.17, 0.16, 0.14, 0.12, 0.1, 0.13]), 8, CAST)
		var collar := Transform3D(Basis(Vector3.UP, -a), pts[3])
		KIT.box(st, collar, Vector3.ZERO, Vector3(0.32, 0.12, 0.32), RUBBED * 0.8)
	_globe(st, c)
	# What grew in its heart: a white core with long splinters standing out of it.
	var g: SurfaceTool = works.call("_glass")
	KIT.rock(g, c - Vector3(0, 0.25, 0), Vector3(0.42, 0.46, 0.42), SPARK, rng)
	for k in range(11):
		var a := k * 2.4
		var rise := rng.randf_range(0.1, 1.3) if k else 3.0
		var out := Vector3(cos(a), rise, sin(a)).normalized()
		var l := rng.randf_range(0.7, 1.15) if k else 1.5
		KIT.crystal(g, c - Vector3(0, 0.3, 0) + out * 0.12, out, l, l * 0.17, SPARK, k)


func _globe(st: SurfaceTool, c: Vector3) -> void:
	# The horizon lies flat and carries the scale; the rest turn inside it.
	var level := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), c)
	band(st, level, Vector4(1.72, 2.14, -0.09, 0.09), Vector3(0, TAU, 40), CAST * 2.0, WORN_GILT)
	# Its lip is worn bright all round, or the dark ring sank into the dark court.
	var lip := WORN_GILT * 1.7
	band(st, level, Vector4(2.06, 2.16, -0.06, 0.13), Vector3(0, TAU, 40), lip, lip)
	for k in range(60):
		if k % 13 == 4:
			continue  # worn away
		var long := k % 5 == 0
		var tone := WORN_GILT * (1.5 if k % 3 else 1.9)
		mark(st, level, TAU * k / 60.0, Vector3(1.84 if long else 1.95, 2.05, 0.095), 0.075, tone)
	var meridian := Transform3D(Basis(Vector3.UP, 1.15), c)
	band(st, meridian, Vector4(1.5, 1.72, -0.1, 0.1), Vector3(0, TAU, 40), CAST * 1.6, WORN_GILT)
	var colure := Transform3D(Basis(Vector3.UP, -0.1) * Basis(Vector3.RIGHT, -0.1), c)
	band(st, colure, Vector4(1.32, 1.48, -0.08, 0.08), Vector3(0, TAU, 32), CAST * 1.6, WORN_GILT)
	var tropic := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.95), c)
	band(st, tropic, Vector4(1.16, 1.26, -0.17, 0.17), Vector3(0, TAU, 32), CAST * 1.6, WORN_GILT)
	# The ecliptic has burst its rivets: one end is flung up and out, the other hangs.
	var sprung := Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, -1.15), c)
	var fling := func(p: Vector3, a: float) -> Vector3:
		var up := clampf((a - 6.6) / 1.2, 0.0, 1.0)
		var down := clampf((4.2 - a) / 1.2, 0.0, 1.0)
		var out := Vector3(cos(a), sin(a), 0)
		return (
			p
			+ out * (0.3 * up * up + 0.25 * down * down)
			+ Vector3(0, 0, 0.4 * up * up - 0.3 * down)
		)
	band(
		st,
		sprung,
		Vector4(1.5, 1.6, -0.2, 0.2),
		Vector3(3.0, 7.8, 32),
		CAST * 1.6,
		WORN_GILT,
		fling
	)
	# The axis, thrown out of true, snapped short above the heart.
	var pole := Vector3(0.36, 0.9, -0.24).normalized()
	for s: Array in [
		[-1.95, -0.5, 0.075], [0.9, 2.05, 0.075], [1.55, 1.78, 0.17], [-1.8, -1.6, 0.15]
	]:
		var ends := PackedVector3Array([c + pole * float(s[0]), c + pole * float(s[1])])
		S.tube(st, ends, PackedFloat32Array([s[2], float(s[2]) * 0.9]), 8, RUBBED)


## The mural quadrant: a wall of laid stone, its east end fallen, with a quarter circle of
## broad bronze let into it and the sighting arm still raised to where the star was.
func mural_quadrant() -> void:
	var st: SurfaceTool = works.get("st")
	var rng: RandomNumberGenerator = works.get("rng")
	var flat := Transform3D()
	_wall(st, rng)
	# A broad flat arc let into the wall and cramped to it, hung from the pin as the old
	# wall quadrants were, in a frame of two plain straps.
	var hub := Vector3(-3.5, 4.95, 0.05)
	var xf := Transform3D(Basis(), hub)
	band(st, xf, Vector4(3.1, 4.5, -0.1, 0.1), Vector3(-PI * 0.5, 0.0, 26), CAST, RUBBED)
	for a: float in [0.0, -PI * 0.5]:
		_bar(st, hub, a, Vector2(0.0, 4.5), Vector2(0.2, 0.16), CAST_DARK)
	# Degrees: three lines let into the metal, and a mark at each one, longer at the tens.
	for line: float in [3.28, 3.78, 4.3]:
		for k in range(30):
			var a := -PI * 0.5 + PI * 0.5 * (k + 0.5) / 30.0
			mark(st, xf, a, Vector3(line, line + 0.04, 0.106), line * 0.053, WORN_GILT * 0.75)
	for k in range(1, 36):
		if k in [8, 20, 21, 29]:
			continue
		var from: float = 3.32 if k % 4 == 0 else 3.82
		mark(
			st,
			xf,
			-PI * 0.5 * k / 36.0,
			Vector3(from, 4.3, 0.108),
			0.09 if k % 4 == 0 else 0.05,
			WORN_GILT * (0.95 if k % 4 == 0 else 0.75)
		)
	for a: float in [-0.2, -0.62, -0.98, -1.42]:
		# Broad iron cramps hold its rim to the stone.
		_bar(st, hub, a, Vector2(4.3, 4.78), Vector2(0.34, 0.3), CAST_DARK)
	# The sighting rule: a thin bar on the pin. Its foot reads the scale, its head stands
	# clear over the wall, still raised to where the star was.
	var aim := -1.13
	_bar(st, hub + Vector3(0, 0, 0.2), aim, Vector2(-1.15, 4.62), Vector2(0.17, 0.1), RUBBED)
	for at: float in [-1.0, 3.9]:
		_bar(st, hub + Vector3(0, 0, 0.3), aim, Vector2(at, at + 0.1), Vector2(0.34, 0.26), RUBBED)
	S.lathe(
		st,
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub),
		PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.24, 0.3), Vector2(0.0, 0.38)]),
		12,
		PackedColorArray([CAST_DARK, CAST, RUBBED])
	)
	for k in range(9):
		# What fell lies in the foot of the wall, off the lane.
		var at := Vector3(rng.randf_range(1.4, 4.9), 0.12, rng.randf_range(0.15, 0.7))
		KIT.rubble(
			st, flat * at, Vector3(0.34, 0.26, 0.3) * rng.randf_range(0.6, 1.3), DRESSED_ROCK, rng
		)


## A flat bar in the plane of the wall from a hub, `reach` along the angle, `size` wide, deep.
func _bar(
	st: SurfaceTool, hub: Vector3, a: float, reach: Vector2, size: Vector2, col: Color
) -> void:
	var turn := Basis(Vector3.BACK, a)
	var mid := hub + turn * Vector3((reach.x + reach.y) * 0.5, 0, 0)
	var xf := Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), mid)
	var long := Vector3(reach.y - reach.x, size.y, size.x)
	S.block(st, xf, long, 0.045, col.lerp(RUBBED, 0.35), col)


func _wall(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	# How high the stones still stand at each metre from the west end.
	var stands := [5.6, 5.6, 5.6, 5.6, 5.6, 5.5, 4.9, 4.2, 3.2, 2.3]
	for k in range(9):
		var x0 := -4.5 + k
		var hl: float = float(stands[k]) - 0.4
		var hr: float = float(stands[k + 1]) - 0.4
		KIT.column(st, Transform3D(), x0, x0 + 1.0, -1.1, -0.12, -1.5, hl, hr, JOINT, DRESSED * 0.7)
	var y := -0.4
	var row := 0
	while y < 5.55:
		var tall := rng.randf_range(0.5, 0.72)
		if 5.6 - y - tall < 0.35:
			tall = 5.6 - y
		var x := -4.5 - (0.35 if row % 2 else 0.0)
		while x < 4.45:
			var wide := minf(rng.randf_range(0.8, 1.5), 4.6 - x)
			var mid := x + wide * 0.5
			var top: float = stands[clampi(int(mid + 4.5), 0, 9)]
			if y + tall * 0.6 < top + rng.randf_range(-0.25, 0.2):
				var out := rng.randf_range(-0.03, 0.04)
				# The top course runs right through: its bed is what the camera sees.
				var deep := 1.12 if y + tall * 1.8 > top else 0.4
				stone(
					st,
					Transform3D(),
					Vector3(mid, y + tall * 0.5, out - deep * 0.5),
					Vector3(wide - 0.03, tall - 0.03, deep),
					rng
				)
			x += wide
		y += tall
		row += 1
	# A buttress holds the west end; the east one went with the wall.
	for s: Array in [[-4.6, 5.0], [4.6, 1.9]]:
		y = -0.4
		while y < float(s[1]):
			var tall := rng.randf_range(0.55, 0.75)
			var size := Vector3(rng.randf_range(0.82, 0.96), tall - 0.03, 1.5)
			stone(st, Transform3D(), Vector3(s[0], y + tall * 0.5, 0.0), size, rng)
			y += tall
