extends "res://tools/world/levels/solasi_stillworks.gd"
## The Solasi's still-house and its water wheel, the bank of clay retorts in Mercury Lane
## and the stone bridges over the leat (World & Levels tool, not shipped). Matched to the
## Shinrone furnace (ledges and working mouths over a stoke hole) and the alembic in
## docs/art/inspiration/reference/act4-rathsolas.md. Original work.

const WALL := Color(0.44, 0.405, 0.36, 0.21)
const WALL_TOP := Color(0.56, 0.52, 0.46, 0.21)
const MORTAR := Color(0.17, 0.155, 0.14, 0.0)
const SLATES := Color(0.26, 0.255, 0.275, 0.21)
const SLATE_EDGE := Color(0.34, 0.335, 0.35, 0.0)
const SOOT := Color(0.06, 0.05, 0.045, 0.0)
const CLAY := Color(0.43, 0.29, 0.21, 0.0)
const CLAY_WORN := Color(0.95, 0.7, 0.53, 0.0)
const LIMESTONE := Color(0.47, 0.45, 0.41, 0.21)
const LIMESTONE_TOP := Color(0.56, 0.54, 0.49, 0.21)
const COAL := Color(1.0, 0.4, 0.1, 0.0)
const COAL_HOT := Color(1.0, 0.62, 0.3, 0.0)
## The still-house: half its length, and where its two fires burn.
const HALF := 9.0
const HEARTHS: Array[float] = [-4.0, 5.0]
const ROWS := 11
const HERE := Transform3D.IDENTITY

# --- the still-house ------------------------------------------------------------


func house() -> void:
	## An oak front under a slate roof that has started to come down, between stone ends.
	KIT.column(st, HERE, -HALF, HALF, -6.0, -5.3, -1.5, 5.0, 5.0, _dim(WALL, 0.8), WALL_TOP)
	for sx: float in [-1.0, 1.0]:
		_end_wall(sx)
	_frame()
	_roof()
	for x in HEARTHS:
		_fireplace(x)
	_condenser(Vector3(0.9, 0, -3.3))
	for x: float in [-7.4, -6.7, 2.9, 7.6]:
		# Crocks by the posts, one of them on its side.
		var at := Transform3D(Basis(), Vector3(x, 0, -0.75 + rng.randf_range(-0.2, 0.2)))
		if x == -6.7:
			at = Transform3D(
				Basis(Vector3(1, 0, 0.4).normalized(), 1.45), at.origin + Vector3(0, 0.24, 0)
			)
		_crock(at, rng.randf_range(0.85, 1.15))


func _crock(at: Transform3D, s: float) -> void:
	var prof := []
	for p: Vector2 in [
		Vector2(0.18, 0),
		Vector2(0.28, 0.2),
		Vector2(0.27, 0.42),
		Vector2(0.16, 0.56),
		Vector2(0.2, 0.62)
	]:
		prof.append(p * s)
	_hull(at, prof, 10, _dim(CLAY, rng.randf_range(0.6, 0.9)), {"worn": CLAY_WORN})
	_disc(at, 0.6 * s, 0.17 * s, HOLLOW, 8)


## A gable of laid stone: whole blocks on the faces the camera meets, a plain core behind.
func _end_wall(sx: float) -> void:
	var x0: float = 8.3 if sx > 0.0 else -9.0
	for k in range(5):
		var top := 4.75 - 0.33 * k
		KIT.column(
			st,
			HERE,
			x0 + 0.06,
			x0 + 0.64,
			-6.0 + k * 1.2,
			-4.8 + k * 1.2 - (0.06 if k == 4 else 0.0),
			-1.5,
			top,
			top,
			MORTAR,
			MORTAR
		)
	var y := -0.1
	var c := 0
	while y < 4.6:
		var tall := rng.randf_range(0.36, 0.5)
		var z := 0.0
		var first := true
		while z > -5.9:
			var long := rng.randf_range(0.5, 1.0)
			if first:
				long = 0.85 if c % 2 == 0 else 0.5
			long = minf(long, z + 6.0)
			var roof := 4.95 - 0.28 * (z - long * 0.5 + 6.0)
			if y + tall * 0.6 < roof and (sx > 0.0 or first or y + tall > roof - 0.5):
				var tone := rng.randf_range(0.66, 1.34)
				SHAPES.block(
					st,
					Transform3D(Basis(), Vector3(x0 + 0.35, y + tall * 0.5, z - long * 0.5)),
					Vector3(0.7 + rng.randf_range(0.0, 0.07), tall - 0.025, long - 0.03),
					0.06,
					_dim(WALL, tone),
					_dim(WALL_TOP, tone)
				)
			z -= long
			first = false
		y += tall
		c += 1


## How high the roof lies: a lean-to falling to the yard, sunk between its posts and
## dragged down round the hole.
func _roof_at(x: float, z: float) -> float:
	var y := 3.2 + (0.5 - z) * 0.295
	var t := clampf((0.5 - z) / 6.6, 0.0, 1.0)
	y -= 0.2 * sin(t * PI) * (0.6 + 0.4 * sin(x * 0.9 + 0.6))
	return y - 0.42 * exp(-Vector2(x - 2.3, (z + 2.0) * 1.2).length_squared() / 3.6)


## How far inside the hole a spot is: 1 on its rim, less inside.
func _hole(x: float, z: float) -> float:
	var v := Vector2((x - 2.2) / 2.0, (z + 1.95) / 1.75)
	return v.length() + 0.16 * sin(x * 5.1 + z * 2.0) + 0.1 * sin(z * 7.3)


func _frame() -> void:
	for k in range(6):
		var x := -HALF + 0.4 + k * (HALF * 2.0 - 0.8) / 5.0
		var head := _roof_at(x, -0.2) - 0.42
		var tone := _dim(OAK, rng.randf_range(0.85, 1.15))
		SHAPES.block(
			st,
			Transform3D(Basis(), Vector3(x, 0.1, -0.2)),
			Vector3(0.62, 0.42, 0.62),
			0.07,
			WALL,
			WALL_TOP
		)
		KIT.beam(st, Vector3(x, 0.25, -0.2), Vector3(x, head, -0.2), 0.34, tone)
		for sx: float in [-1.0, 1.0]:
			if absf(x + sx) > HALF:
				continue
			# Braces grown to a curve, as shipwrights and carpenters chose them.
			var foot := Vector3(x + sx * 0.1, head - 1.0, -0.2)
			var knee := Vector3(x + sx * 0.34, head - 0.4, -0.2)
			KIT.beam(st, foot, knee, 0.2, tone)
			KIT.beam(st, knee, Vector3(x + sx * 0.95, head - 0.04, -0.2), 0.2, tone)
	for k in range(9):
		# The plate sags between the posts.
		var x0 := -HALF + k * 2.0
		KIT.beam(
			st,
			Vector3(x0, _roof_at(x0, -0.2) - 0.28, -0.2),
			Vector3(x0 + 2.0, _roof_at(x0 + 2.0, -0.2) - 0.28, -0.2),
			0.32,
			_dim(OAK, 1.1)
		)
	for k in range(18):
		# Rafter feet poke out under the eave; over the hole the rafters lie bare.
		var x := -HALF + 0.5 + k
		var bare := x > 0.0 and x < 4.6
		var tone := _dim(OAK, rng.randf_range(0.8, 1.2))
		var tip := Vector3(x, _roof_at(x, 0.38) - 0.12, 0.38)
		if not bare:
			KIT.beam(st, tip, Vector3(x, _roof_at(x, -0.5) - 0.12, -0.5), 0.16, tone)
			continue
		if k == 11:
			# Snapped: the foot hangs, the head still sticks out over the hole.
			KIT.beam(st, tip, Vector3(x + 0.2, 2.5, -1.3), 0.17, tone)
			KIT.beam(
				st, Vector3(x, _roof_at(x, -4.4), -4.4), Vector3(x - 0.1, 3.2, -2.5), 0.17, tone
			)
			continue
		var mid := Vector3(x, _roof_at(x, -1.9) - 0.14, -1.9)
		KIT.beam(st, tip, mid, 0.17, tone)
		if k != 12:
			KIT.beam(st, mid, Vector3(x, _roof_at(x, -4.4) - 0.12, -4.4), 0.17, tone)
	KIT.beam(st, Vector3(-0.4, 3.45, -3.1), Vector3(5.0, 3.5, -3.1), 0.2, OAK)


## Big stone slates laid in courses, each at its own tilt, and a dark board under them.
func _roof() -> void:
	var deep := 6.4 / ROWS
	for r in range(ROWS):
		var z0 := 0.3 - r * deep
		var z1 := maxf(z0 - deep * 1.25, -6.1)
		var x := -HALF
		while x < HALF - 0.1:
			var wide := rng.randf_range(0.5, 0.85)
			if x == -HALF and r % 2:
				wide = 0.35  # a half slate, so the joints break
			var x1 := minf(x + wide, HALF + 0.05)
			var mid := (x + x1) * 0.5
			var hole := _hole(mid, z0 - deep * 0.5)
			var by_stack := false
			for h in HEARTHS:
				by_stack = by_stack or absf(mid - h) < 0.45 and z0 < -1.9 and z0 > -3.2
			if hole < 1.0 or by_stack:
				x = x1
				continue
			KIT.quad(
				st,
				Vector3(x, _roof_at(x, z0) - 0.05, z0),
				Vector3(x1, _roof_at(x1, z0) - 0.05, z0),
				Vector3(x1, _roof_at(x1, z1) - 0.05, z1),
				Vector3(x, _roof_at(x, z1) - 0.05, z1),
				SOOT,
				Vector3.UP
			)
			if rng.randf() < 0.05:
				x = x1
				continue
			var slip := rng.randf_range(0.0, 0.07)
			if rng.randf() < 0.07 or hole < 1.25:
				slip = rng.randf_range(0.08, 0.28)
			var lift := 0.05 + rng.randf_range(0.0, 0.05)
			var turn := rng.randf_range(-0.05, 0.05)
			var tone := rng.randf_range(0.68, 1.25)
			var a := Vector3(x + 0.015, _roof_at(x, z0) + lift, minf(z0 + slip + turn, 0.49))
			var c := Vector3(x1 - 0.015, _roof_at(x1, z0) + lift, minf(z0 + slip - turn, 0.49))
			var up := Vector3(0, 0.0, maxf(-deep * 1.2, -6.1 - z0))
			up.y = _roof_at(mid, z1) - _roof_at(mid, z0) - lift + 0.02
			KIT.quad(st, a, c, c + up, a + up, _dim(SLATES, tone), Vector3.UP)
			var drop := Vector3(0, -0.07, 0)
			KIT.quad(st, a, c, c + drop, a + drop, _dim(SLATE_EDGE, tone), Vector3.BACK)
			x = x1
	for k in range(12):
		# What fell through lies on the floor and on the condenser's side.
		var p := Vector3(rng.randf_range(1.9, 4.0), 0.08, rng.randf_range(-2.4, -0.4))
		var turn := (
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
		)
		SHAPES.block(st, Transform3D(turn, p), Vector3(0.6, 0.08, 0.45), 0.02, SLATE_EDGE, SLATES)


## A brick hearth, jambs, a turned arch and a hood that narrows to its stack. The flames
## of solasi_light.gd burn on the hearth stone, just behind the arch.
func _fireplace(x: float) -> void:
	KIT.box(st, HERE, Vector3(x, 0.05, -2.1), Vector3(2.5, 0.34, 2.3), _dim(BRICK, 0.8))
	for k in range(5):
		_brick(Vector3(x - 1.04 + k * 0.52, 0.06, -0.9), Vector3(0.5, 0.36, 0.34))
	KIT.box(st, HERE, Vector3(x, 1.2, -2.75), Vector3(1.9, 2.2, 0.2), SOOT)
	for sx: float in [-1.0, 1.0]:
		KIT.box(
			st, HERE, Vector3(x + sx * 1.0, 1.1, -2.1), Vector3(0.4, 2.1, 1.1), _dim(BRICK, 0.55)
		)
		for k in range(5):
			var wide := 0.5 if k % 2 == 0 else 0.42
			_brick(Vector3(x + sx * 1.02, 0.42 + k * 0.34, -1.7), Vector3(wide, 0.32, 0.5))
	for k in range(7):
		var a := PI * (0.17 + 0.66 * (k + 0.5) / 7.0)
		var at := Vector3(x + cos(a) * 1.18, 1.25 + sin(a) * 0.98, -1.66)
		_brick(at, Vector3(0.33, 0.46, 0.5), Basis(Vector3.BACK, a - PI * 0.5))
	var y := 2.36
	for k in range(9):
		# The hood draws in course by course, then the stack goes up through the slates.
		var w := maxf(2.3 - 0.4 * k, 0.95)
		var tall := 0.31
		var n := 4 if w > 1.5 else 2
		for j in range(n):
			var wide := w / n
			_brick(
				Vector3(x - w * 0.5 + wide * (j + 0.5), y + tall * 0.5, -2.15 - minf(k, 3) * 0.06),
				Vector3(wide - 0.02, tall, maxf(1.3 - 0.13 * k, 0.9))
			)
		y += tall
	_disc(Transform3D(Basis(), Vector3(x, 0, -2.33)), y + 0.01, 0.3, SOOT, 8)
	for k in range(14):
		var p := Vector3(x + rng.randf_range(-0.62, 0.62), 0.3, rng.randf_range(-1.9, -1.1))
		var hot := k % 3 != 0
		var tone := COAL_HOT if k % 4 == 1 else COAL
		KIT.rock(
			works._fire() if hot else st, p, Vector3(0.2, 0.13, 0.18), tone if hot else SOOT, rng
		)
	for k in range(3):
		KIT.beam(
			st,
			Vector3(x - 0.5 + k * 0.3, 0.3, -1.0),
			Vector3(x - 0.25 + k * 0.25, 0.52, -2.1),
			0.16,
			SOOT
		)


func _brick(at: Vector3, size: Vector3, turn := Basis()) -> void:
	var tone := rng.randf_range(0.72, 1.16)
	SHAPES.block(st, Transform3D(turn, at), size, 0.05, _dim(BRICK, tone), _dim(BRICK_TOP, tone))


## The great copper that cooled what both hearths drove over, under the hole in the roof.
func _condenser(p: Vector3) -> void:
	var at := Transform3D(Basis(Vector3.BACK, 0.05), p)
	SHAPES.ring_course(
		st,
		at,
		rng,
		{"r": 1.35, "deep": 0.5, "tall": 0.35, "from": -0.9, "to": 2.4},
		BRICK,
		BRICK_TOP
	)
	var prof := [
		Vector2(1.1, 0.2),
		Vector2(1.2, 0.6),
		Vector2(1.22, 1.3),
		Vector2(1.16, 1.9),
		Vector2(1.26, 1.95),
		Vector2(1.24, 2.05),
		Vector2(0.95, 2.35),
		Vector2(0.5, 2.55),
		Vector2(0.24, 2.6)
	]
	var dents := [[Vector3(0.8, 2.1, 0.7), 0.3, 0.5]]
	_hull(at, prof, 20, COPPER, {"worn": COPPER_WORN, "hammered": 0.1, "dents": dents})
	for y: float in [0.75, 1.5]:
		var hoop := [Vector2(1.24, y), Vector2(1.27, y + 0.03), Vector2(1.24, y + 0.16)]
		_hull(at, hoop, 20, IRON, {"worn": IRON_WORN})
		for k in range(9):
			_rivet(at, _on(Vector2(1.27, y + 0.08), TAU * (k - 1) / 20.0), IRON_WORN)
	for x in HEARTHS:
		var line := PackedVector3Array(
			[
				at * Vector3(0, 2.5, 0),
				at * Vector3(0, 2.85, 0),
				Vector3(lerpf(p.x, x, 0.25), 3.05, p.z + 0.2),
				Vector3(lerpf(p.x, x, 0.7), 2.95, -2.6),
				Vector3(x + signf(p.x - x) * 0.7, 2.7, -2.3)
			]
		)
		_pipe(line, PackedFloat32Array([0.2, 0.19, 0.16, 0.14, 0.13]), COPPER, 8)


# --- the wheel --------------------------------------------------------------------


func wheel() -> void:
	## An undershot wheel off its bearing: the yard end of the axle has dropped and snapped,
	## two felloes are gone from the near rim and most of the far one. The near rim stands
	## clear of the paddles and is rubbed pale, so that the circle reads from the yard.
	var wet := _dim(OAK, 1.7)
	var hub := Transform3D(Basis(Vector3.BACK, -0.1), Vector3(0, 1.22, 0))
	_rim(hub, -0.5, [3, 4, 5, 6], _dim(OAK, 0.9))
	_rim(hub, 0.55, [5], _dim(OAK, 2.9))
	for k in range(6):
		var a := TAU * k / 6.0 + 0.2
		var out := Vector3(0, sin(a), cos(a))
		var far := 1.65 if k != 2 else 0.95
		KIT.beam(
			st,
			hub * Vector3(0.52, 0, 0),
			hub * (out * far + Vector3(0.52, 0, 0)),
			0.2,
			_dim(OAK, rng.randf_range(2.3, 2.7))
		)
		if k % 2 == 0:
			KIT.beam(
				st, hub * Vector3(-0.5, 0, 0), hub * (out * 1.6 - Vector3(0.5, 0, 0)), 0.17, OAK
			)
	for k in range(16):
		if k in [6, 11]:
			continue
		var turn := hub * Transform3D(Basis(Vector3.RIGHT, -TAU * (k + 0.5) / 16.0), Vector3.ZERO)
		turn = turn * Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05)), Vector3.ZERO)
		var tone := _dim(wet, rng.randf_range(0.75, 1.15))
		var long := 0.95 if k not in [3, 9] else 0.45
		for j in range(2):
			# Two boards to a paddle, standing out past the rim like the teeth of a cog.
			var at := Vector3(0.43 - long * 0.5, 0, 1.78 + j * 0.29)
			KIT.box(st, turn, at, Vector3(long, 0.1, 0.27), _dim(tone, 1.0 + 0.25 * j))
	var drum := hub * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	KIT.prism(st, drum, Vector3(0, -0.72, 0), 0.34, 0.34, 1.44, 10, wet, _dim(wet, 1.3))
	for y: float in [-0.74, 0.6]:
		KIT.prism(st, drum, Vector3(0, y, 0), 0.38, 0.38, 0.14, 10, IRON, IRON_WORN)
	KIT.prism(st, drum, Vector3(0, -1.25, 0), 0.19, 0.17, 0.55, 8, wet, _dim(wet, 1.5))
	KIT.prism(st, drum, Vector3(0, 0.6, 0), 0.19, 0.19, 2.3, 8, wet, wet)
	# The other half of the shaft stayed on its bearing and points at the still-house.
	KIT.beam(st, Vector3(2.7, 1.45, 0), Vector3(4.6, 1.15, 0), 0.3, wet)
	for x: float in [-3.0, 3.0]:
		var high := 4 if x < 0.0 else 3
		for c in range(high):
			for j in range(2):
				var tone := rng.randf_range(0.78, 1.15)
				var long := 0.5 if (c + j) % 2 == 0 else 0.4
				SHAPES.block(
					st,
					Transform3D(Basis(), Vector3(x, 0.1 + c * 0.36, -0.22 + j * 0.45)),
					Vector3(0.62, 0.35, long),
					0.06,
					_dim(WALL, tone),
					_dim(WALL_TOP, tone)
				)


## One rim of the wheel, sixteen felloes sawn to the curve, at `x` along the axle.
func _rim(hub: Transform3D, x: float, gone: Array, col: Color) -> void:
	for k in range(16):
		if k in gone:
			continue
		var tone := _dim(col, rng.randf_range(0.86, 1.08))
		for half in range(2):
			var v := []
			for a: float in [TAU * (k + half * 0.5) / 16.0, TAU * (k + half * 0.5 + 0.5) / 16.0]:
				var out := Vector3(0, sin(a), cos(a))
				for q: Vector2 in [Vector2(1.5, 0.09), Vector2(1.94, 0.09), Vector2(1.94, -0.09)]:
					v.append(hub * (out * q.x + Vector3(x + q.y, 0, 0)))
				v.append(hub * (out * 1.5 + Vector3(x - 0.09, 0, 0)))
			var out := (v[1] + v[5]) * 0.5 - hub * Vector3(x, 0, 0) as Vector3
			KIT.quad(st, v[0], v[1], v[5], v[4], tone, hub.basis.x)
			KIT.quad(st, v[1], v[2], v[6], v[5], _dim(tone, 0.8), out)
			KIT.quad(st, v[0], v[3], v[7], v[4], _dim(tone, 0.5), -out)
			for e: int in [0, 4]:
				var away: Vector3 = (v[e] - v[4 - e]) as Vector3
				if e == 0 and half == 0 and (k + 15) % 16 in gone:
					KIT.quad(st, v[0], v[1], v[2], v[3], _dim(tone, 0.6), away)
				if e == 4 and half == 1 and (k + 1) % 16 in gone:
					KIT.quad(st, v[4], v[5], v[6], v[7], _dim(tone, 0.6), away)
		# An iron strap over the joint.
		var turn := hub * Transform3D(Basis(Vector3.RIGHT, -TAU * k / 16.0), Vector3(x, 0, 0))
		if x > 0.0 and k % 2 == 0:
			KIT.box(st, turn, Vector3(0.1, 0, 1.72), Vector3(0.05, 0.13, 0.46), IRON)


# --- the retort bank --------------------------------------------------------------


func retorts() -> void:
	## A long furnace bank of daubed clay; the retorts sit in it up to their necks.
	var face := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.27, 0, 0))
	KIT.column(st, face, -5.0, 5.0, -2.5, -0.3, -1.5, 3.3, 3.3, MORTAR, _dim(CLAY, 0.6))
	_clay_front(face)
	for c in range(2):
		_course(face, Vector2(-5.2, 5.2), c * 0.36 - 0.05, 0.36, 0.3 - c * 0.12, 1.0)
	_course(face, Vector2(-5.0, 5.0), 3.16, 0.28, 0.2, 0.86)
	for x: float in [-5.05, 0.0, 5.05]:
		for c in range(9):
			var tone := rng.randf_range(0.78, 1.14)
			var wide := 0.62 if c % 2 == 0 else 0.52
			SHAPES.block(
				st,
				face * Transform3D(Basis(), Vector3(x, 0.15 + c * 0.39, 0.06)),
				Vector3(wide, 0.38, 0.56),
				0.06,
				_dim(WALL, tone),
				_dim(WALL_TOP, tone)
			)
	for c in range(6):
		# The flue, its top course half gone.
		var ring := {"r": 0.72 - c * 0.035, "deep": 0.3, "tall": 0.43, "y": 3.2 + c * 0.43}
		ring.merge({"from": -2.3 if c < 5 else -0.7, "to": 1.6, "length": 0.72})
		var at := face * Transform3D(Basis(), Vector3(-3.4, 0, -1.4))
		SHAPES.ring_course(st, at, rng, ring, BRICK, BRICK_TOP)
	KIT.prism(st, face, Vector3(-3.4, 3.2, -1.4), 0.45, 0.35, 2.3, 8, SOOT, SOOT)
	for row in range(3):
		for k in range(5):
			for half in [-1.0, 1.0]:
				var x: float = half * (0.78 + k * 0.92) + (0.16 if row == 1 else -0.06)
				if absf(x) > 4.62 or absf(x) < 0.55:
					continue
				var at := face * Transform3D(Basis(), Vector3(x, 1.08 + row * 0.8, 0.0))
				_retort(at, rng.randf())
	for k in range(7):
		# The vault behind the face has shed bricks, and they lie about on top.
		var p := Vector3(rng.randf_range(-1.6, 4.2), 3.36, rng.randf_range(-2.0, -0.9))
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.2)
		_brick(face * p, Vector3(0.55, 0.3, 0.38), turn)
	for k in range(9):
		# Shards along the foot, and dull beads of quicksilver among them.
		var p := face * Vector3(rng.randf_range(-4.5, 4.5), 0.07, rng.randf_range(0.45, 1.2))
		if k % 3 == 0:
			KIT.rock(st, p, Vector3(0.16, 0.05, 0.13), Color(0.4, 0.42, 0.45, 0.0), rng)
		else:
			KIT.rock(st, p, Vector3(0.24, 0.12, 0.2), _dim(CLAY, 1.1), rng)


## One row of laid stones along local X, standing `out` proud of the bank.
func _course(
	face: Transform3D, span: Vector2, y: float, tall: float, out: float, whole: float
) -> void:
	var x := span.x
	while x < span.y - 0.1:
		var long := minf(rng.randf_range(0.55, 1.05), span.y - x)
		if rng.randf() < whole:
			var tone := rng.randf_range(0.75, 1.15)
			SHAPES.block(
				st,
				face * Transform3D(Basis(), Vector3(x + long * 0.5, y + tall * 0.5, out - 0.3)),
				Vector3(long - 0.03, tall - 0.015, 0.6),
				0.06,
				_dim(WALL, tone),
				_dim(WALL_TOP, tone)
			)
		x += long


## Clay thrown on by hand and baked: uneven, red at the ledges, black above every mouth.
func _clay_front(face: Transform3D) -> void:
	var across := 18
	var up := 6
	var pts := []
	for j in range(up + 1):
		var row := []
		for i in range(across + 1):
			var y := 0.5 + 2.75 * j / up
			var z := 0.05 + 0.07 * sin(i * 1.7 + j * 2.1) + rng.randf_range(-0.04, 0.04)
			row.append(Vector3(-5.0 + 10.0 * i / across, y, z))
		pts.append(row)
	for j in range(up):
		for i in range(across):
			var tone := rng.randf_range(0.62, 0.86)
			var col := CLAY.lerp(SOOT, 0.34 if (j + 1) % 3 == 0 else 0.08)
			KIT.quad(
				st,
				face * (pts[j][i] as Vector3),
				face * (pts[j][i + 1] as Vector3),
				face * (pts[j + 1][i + 1] as Vector3),
				face * (pts[j + 1][i] as Vector3),
				_dim(col, tone),
				face.basis.z
			)


## A round clay retort lying in the bank, mouth out and a little down. `fate` under 0.3:
## smashed to a ragged shell; under 0.42: gone, its hole left.
func _retort(at: Transform3D, fate: float) -> void:
	var lying := at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.16), Vector3.ZERO)
	var col := _dim(CLAY, rng.randf_range(1.2, 1.7))
	var nest := [Vector2(0.42, -0.02), Vector2(0.4, 0.13), Vector2(0.29, 0.15)]
	_hull(lying, nest, 8, _dim(CLAY, 0.62), {"worn": CLAY})
	if fate < 0.3:
		_disc(lying, 0.14, 0.33, HOLLOW, 9)
		if fate > 0.12:
			return
		var ragged := func(i: int, k: int) -> bool: return (k * 5 + i * 3) % 7 < 3
		var shell := [Vector2(0.33, 0.1), Vector2(0.35, 0.24), Vector2(0.31, 0.4)]
		_hull(lying, shell, 9, col, {"worn": CLAY_WORN, "gone": ragged, "hollow": true})
		return
	var prof := [
		Vector2(0.34, 0.1),
		Vector2(0.35, 0.26),
		Vector2(0.26, 0.42),
		Vector2(0.19, 0.5),
		Vector2(0.27, 0.58),
		Vector2(0.25, 0.63),
		Vector2(0.16, 0.62)
	]
	_hull(lying, prof, 9, col, {"worn": CLAY_WORN, "hammered": 0.04})
	_disc(lying, 0.615, 0.17, HOLLOW, 8)


# --- the bridges ------------------------------------------------------------------


## `side` is how far the middle of each parapet stands from the middle of the deck, `pier`
## how far along the end piers stand and `top` how high: lamps stand on two of them.
func bridge(side: float, pier: float, top: float) -> void:
	for sz: float in [-1.0, 1.0]:
		var z := sz * side
		# The far parapet stands right behind whoever crosses: pale stone, rubbed by hands.
		var pale := 1.45 if sz < 0.0 else 1.06
		var wall := _dim(LIMESTONE, pale)
		var coping := _dim(LIMESTONE_TOP, pale)
		for c in range(2):
			_parapet_course(z, c, sz > 0.0, wall, coping)
		_coping(z, sz > 0.0, _dim(coping, 1.06))
		for x: float in [-pier, pier]:
			for c in range(4):
				var h := 1.48 / 4.0
				var tone := rng.randf_range(0.84, 1.1)
				SHAPES.block(
					st,
					Transform3D(Basis(), Vector3(x, -0.25 + h * (c + 0.5), z)),
					Vector3(0.62, h, 0.7) - (Vector3(0.03, 0, 0.03) if c % 2 else Vector3.ZERO),
					0.04,
					_dim(LIMESTONE, tone),
					_dim(LIMESTONE_TOP, tone)
				)
			SHAPES.block(
				st,
				Transform3D(Basis(), Vector3(x, top - 0.07, z)),
				Vector3(0.78, 0.14, 0.86),
				0.03,
				LIMESTONE_TOP,
				_dim(LIMESTONE_TOP, 1.08)
			)
	_arch(side + 0.23)


## Is this stretch of the camera side's parapet broken down, and how far?
func _fallen(x: float, near: bool) -> int:
	if not near or x < -0.5 or x > 2.7:
		return 0
	return 2 if x > 0.1 and x < 2.2 else 1


func _parapet_course(z: float, c: int, near: bool, wall: Color, coping: Color) -> void:
	var x := -4.5
	while x < 4.45:
		var long := minf(rng.randf_range(0.6, 1.05), 4.5 - x)
		if 4.5 - x - long < 0.35:
			long = 4.5 - x
		var mid := x + long * 0.5
		x += long
		if c == 1 and _fallen(mid, near) == 2:
			continue
		var tone := rng.randf_range(0.82, 1.1)
		var y := -0.02 if c == 0 else 0.34
		SHAPES.block(
			st,
			Transform3D(Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)), Vector3(mid, y + 0.18, z)),
			Vector3(long - 0.03, 0.35, 0.46),
			0.05,
			_dim(wall, tone),
			_dim(coping, tone)
		)


func _coping(z: float, near: bool, col: Color) -> void:
	var x := -4.5
	while x < 4.45:
		var long := minf(rng.randf_range(0.8, 1.2), 4.5 - x)
		if 4.5 - x - long < 0.4:
			long = 4.5 - x
		var mid := x + long * 0.5
		x += long
		if _fallen(mid, near) > 0:
			continue
		var tone := rng.randf_range(0.9, 1.08)
		SHAPES.block(
			st,
			Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02)), Vector3(mid, 0.78, z)),
			Vector3(long - 0.025, 0.18, 0.58),
			0.06,
			_dim(col, tone),
			_dim(col, tone * 1.06)
		)


## The face over the water on the camera's side: a ring of wedge stones and the spandrels
## laid round it.
func _arch(z: float) -> void:
	var ring := 13
	KIT.box(st, HERE, Vector3(0, -0.65, z - 0.48), Vector3(9.4, 1.25, 0.5), _dim(MORTAR, 0.45))
	for k in range(ring):
		var a := PI * (k + 0.5) / ring
		var tone := (1.2 if k % 2 else 0.92) * rng.randf_range(0.92, 1.08)
		var at := Vector3(cos(a) * 2.5, -0.85 + sin(a) * 0.88, z - 0.2)
		var turn := Basis(Vector3.BACK, atan2(sin(a) * 2.5, cos(a) * 0.88) - PI * 0.5)
		SHAPES.block(
			st,
			Transform3D(turn, at),
			Vector3(0.54 if k != ring / 2 else 0.62, 0.42, 0.5),
			0.05,
			_dim(LIMESTONE, tone),
			_dim(LIMESTONE_TOP, tone)
		)
	for c in range(3):
		var y := -0.24 - c * 0.38
		var inner := 2.75 * sqrt(maxf(0.0, 1.0 - pow((y + 0.85) / 1.12, 2.0)))
		for sx: float in [-1.0, 1.0]:
			var x := inner
			while x < 4.9:
				var long := minf(rng.randf_range(0.5, 0.95), 5.0 - x)
				var tone := rng.randf_range(0.74, 1.05)
				SHAPES.block(
					st,
					Transform3D(Basis(), Vector3(sx * (x + long * 0.5), y, z - 0.25)),
					Vector3(long - 0.03, 0.36, 0.5),
					0.04,
					_dim(LIMESTONE, tone),
					_dim(LIMESTONE_TOP, tone)
				)
				x += long
