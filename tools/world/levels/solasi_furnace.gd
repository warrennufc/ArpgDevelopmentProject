extends "res://tools/world/levels/solasi_glassworks.gd"
## The great glass furnace of the Solasi quarter (World & Levels tool, not shipped): 300
## years alight with nobody feeding it. Reference: the wood-fired glass furnace near
## Shinrone, Co. Offaly: stoke hole low in the foot, crucibles on a ledge inside, coals
## raked out in front. The dome is our choice, as in the plan. Original work.

## Furnace: the working mouths stand this far apart round the dome, each so wide (radians).
const MOUTHS := [-0.62, 0.0, 0.62]
const HALF := 0.205
const SILL := 1.2
const SPRUNG := 0.82
const RISEN := 0.62
const LEDGE := 1.04
const SILL_STONE := Color(0.4, 0.29, 0.25, 0.21)
const DRUM := 3.6
## The dome from its ledge to its neck: [height, radius].
const DOME := [
	[0.5, 3.3],
	[1.0, 3.5],
	[1.6, 3.56],
	[2.3, 3.34],
	[3.0, 2.92],
	[3.6, 2.3],
	[4.15, 1.72],
	[4.55, 1.2],
	[4.8, 0.95],
	[5.0, 0.8]
]
## Cracks the fire shows through: [round the dome, height, width] from end to end.
const CRACKS := [
	[[-0.04, 2.95, 0.05], [0.08, 3.12, 0.15], [0.2, 3.2, 0.13], [0.34, 3.42, 0.14]],
	[[1.08, 1.2, 0.03], [1.1, 1.8, 0.11], [1.04, 2.3, 0.12], [1.06, 2.95, 0.02]],
]
## Where the dome's shoulder has burned through, and the patches the daub has fallen from:
## [round, height, half width in radians, half height].
const WOUND := [0.46, 3.42, 0.19, 0.25]
const BARE := [
	[0.46, 3.45, 0.28, 0.38],
	[-1.12, 2.1, 0.22, 0.6],
]

# --- the furnace --------------------------------------------------------------


func furnace() -> void:
	_dome()
	_drum()
	for m: float in MOUTHS:
		_mouth(m, SILL, SPRUNG, RISEN, true)
	_mouth(0.0, 0.1, 0.45, 0.32, false)
	for c: Array in CRACKS:
		_crack(c)
	_wound()
	_bare_bricks()
	_strap(3.02, -1.9, 1.9, false)
	_strap(3.95, -1.9, 0.42, true)
	_plate(-0.42, 3.5, 0.17, 0.25)
	_neck()
	_spills()
	_rack(-1.12)
	_hearth()
	for side: float in [-1.0, 1.0]:
		_cullet_bin(side)


static func _dir(a: float) -> Vector3:
	return Vector3(sin(a + PI * 0.25), 0, cos(a + PI * 0.25))


static func _smooth(y: float) -> float:
	for i in range(1, DOME.size() - 2):
		if y <= DOME[i + 1][0]:
			var t := clampf((y - DOME[i][0]) / (DOME[i + 1][0] - DOME[i][0]), 0.0, 1.0)
			return cubic_interpolate(
				DOME[i][1], DOME[i + 1][1], DOME[maxi(i - 1, 0)][1], DOME[i + 2][1], t
			)
	return DOME[DOME.size() - 2][1]


## How much of the daub is left at a spot: 1 whole, 0 fallen to the bricks.
func _daub(a: float, y: float) -> float:
	var left := 1.0
	for p: Array in BARE:
		var far := Vector2((a - p[0]) / p[2], (y - p[1]) / p[3]).length()
		far += noise.get_noise_2d(a * 9.0, y * 3.0) * 0.45
		left = minf(left, smoothstep(0.85, 1.05, far))
	return left


## How far a spot is from the middle of the burned hole: 1 at its edge.
static func _wounded(a: float, y: float) -> float:
	return Vector2((a - WOUND[0]) / WOUND[2], (y - WOUND[1]) / WOUND[3]).length()


## A spot on the furnace's skin, `a` round it from the camera's side, y up it. The clay has
## run in the heat: it bellies over the ledge and hangs in one thick fold round the middle.
func _skin(a: float, y: float, out := 0.0) -> Vector3:
	if y < LEDGE:
		return _dir(a) * (DRUM + out) + Vector3.UP * y
	var calm := 1.0
	for m: float in MOUTHS:
		calm = minf(calm, smoothstep(0.1, 0.3, absf(a - m) + maxf(0.0, y - 2.65) * 0.35))
	var fold := 2.62 + 0.3 * sin(a * 2.1 + 0.6)
	var r := _smooth(y)
	r += 0.25 * smoothstep(fold + 0.1, fold - 0.12, y) * smoothstep(1.2, fold, y) * calm
	r += 0.1 * sin(a * 3.3 + 1.0) * _bell(y - 2.0, 0.8) * calm
	var at := _dir(a) * r + Vector3.UP * y * 1.5
	r += 0.11 * noise.get_noise_3dv(at * 0.8) * smoothstep(4.3, 3.3, y) * (0.3 + calm)
	r += 0.03 * noise.get_noise_3dv(at * 2.2) * calm * smoothstep(4.6, 3.6, y)
	# Where the daub is off, the bricks under it keep the dome's true round.
	r = lerpf(_smooth(y) - 0.13, r, _daub(a, y))
	r -= 0.22 * smoothstep(1.15, 0.7, _wounded(a, y))
	return _dir(a) * (r + out) + _sunk(y) + Vector3.UP * y


## The whole crown has sunk to one side.
static func _sunk(y: float) -> Vector3:
	return Vector3(-0.16, -0.1, 0.12) * smoothstep(2.6, 4.6, y)


## Axes of a brick laid in the dome, true to its round and blind to the lumps of daub.
static func _course(a: float, y: float, out: float) -> Transform3D:
	var up := (Vector3.UP * 0.2 + _dir(a) * (_smooth(y + 0.1) - _smooth(y - 0.1))).normalized()
	var x := Vector3.UP.cross(_dir(a))
	var z := x.cross(up)
	return Transform3D(Basis(x, up, z), _dir(a) * _smooth(y) + _sunk(y) + Vector3.UP * y + z * out)


## The skin's own axes at a spot: x round it, y up it, z out of it.
func _frame(a: float, y: float, out := 0.0) -> Transform3D:
	var x := (_skin(a + 0.02, y) - _skin(a - 0.02, y)).normalized()
	var up := Vector3.UP
	if y > LEDGE + 0.04:
		up = (_skin(a, y + 0.04) - _skin(a, y - 0.04)).normalized()
	var z := x.cross(up).normalized()
	return Transform3D(Basis(x, z.cross(x), z), _skin(a, y) + z * out)


## Fire on the skin: how strongly it glows through (x) and how thick the soot lies (y).
func _heat(a: float, y: float) -> Vector2:
	var glow := 0.0
	for c: Array in CRACKS:
		for p: Array in c:
			var far := Vector2((a - p[0]) * 3.0, y - p[1]).length()
			glow = maxf(glow, 0.3 * _bell(far, 0.24))
	var soot := smoothstep(3.3, 4.5, y) * 0.95
	for m: float in MOUTHS:
		var far := Vector2((a - m) * 3.2, maxf(0.0, y - 2.55) * 0.5).length()
		soot = maxf(soot, 0.62 * _bell(far, 0.36) * smoothstep(2.3, 2.65, y))
		glow = maxf(glow, 0.12 * _bell(Vector2((a - m) * 3.2, y - 1.7).length(), 0.62))
	return Vector2(glow, soot)


func _dome() -> void:
	var around: Array[float] = []
	for a: float in [-2.1, -1.9, -1.72, -1.56, -1.42, -1.29, -1.17, -1.06, -0.96, -0.87]:
		around.append(a)
	for m: float in MOUTHS:
		for k in range(7):
			around.append(m + HALF * (k - 3) / 3.0)
		if m < 0.5:
			around.append_array([m + 0.24, m + 0.31, m + 0.38])
	for a: float in [0.87, 0.96, 1.06, 1.17, 1.29, 1.42, 1.56, 1.72, 1.9, 2.1]:
		around.append(a)
	for i in range(around.size() - 1):
		var a0 := around[i]
		var a1 := around[i + 1]
		var over := 0.0
		for m: float in MOUTHS:
			if absf((a0 + a1) * 0.5 - m) < HALF:
				over = 1.0
		for k in range(16):
			var t0 := k / 16.0
			var t1 := (k + 1) / 16.0
			var feet: Array[float] = [LEDGE, LEDGE]
			if over > 0.0:
				feet = [_arch(a0, SILL, SPRUNG, RISEN), _arch(a1, SILL, SPRUNG, RISEN)]
			_clay_quad(
				[a0, a1, a1, a0],
				[
					lerpf(feet[0], 4.75, t0),
					lerpf(feet[1], 4.75, t0),
					lerpf(feet[1], 4.75, t1),
					lerpf(feet[0], 4.75, t1)
				]
			)
	# Nobody sees the back, but the sun must not shine in through it.
	for k in range(8):
		var a0 := 2.1 + (TAU - 4.2) * k / 8.0
		var a1 := 2.1 + (TAU - 4.2) * (k + 1) / 8.0
		for q: Array in [[-1.0, 2.3], [2.3, 3.6], [3.6, 4.75]]:
			KIT.quad(
				st,
				_dir(a0) * _smooth(q[0]) + Vector3.UP * q[0],
				_dir(a1) * _smooth(q[0]) + Vector3.UP * q[0],
				_dir(a1) * _smooth(q[1]) + Vector3.UP * q[1],
				_dir(a0) * _smooth(q[1]) + Vector3.UP * q[1],
				SOOT,
				_dir(a0)
			)


## Crown of the mouth at angle `a`, in metres up the furnace.
static func _arch(a: float, sill: float, spring: float, rise: float) -> float:
	var near := 9.0
	for m: float in MOUTHS:
		near = minf(near, absf(a - m))
	return sill + spring + rise * sqrt(maxf(0.0, 1.0 - pow(near / HALF, 2.0)))


func _clay_quad(a: Array, y: Array) -> void:
	var lit: SurfaceTool = works._lit()
	for i: int in [0, 2, 1, 0, 3, 2]:
		var f := _frame(a[i], y[i])
		var ash := 0.5 + 0.6 * noise.get_noise_3dv(f.origin * 1.1 + Vector3.ONE * 30.0)
		var col := CLAY.lerp(BRICK, ash * ash * 0.45)
		# Pale where the fold has dried, dark in the hollow under it.
		col = _tone(col, 1.0 + 0.22 * noise.get_noise_3dv(f.origin * 1.7))
		# The sides turn to the sky: paler there, so the dome keeps its edge against the dusk.
		col = _tone(col, 1.0 + 0.5 * smoothstep(0.95, 1.5, absf(a[i])))
		col = col.lerp(SOOT, (1.0 - _daub(a[i], y[i])) * 0.8)
		# Soot goes into the colour: the shader's own soot breaks up on a round face.
		var hot := _heat(a[i], y[i])
		col = col.lerp(SOOT, hot.y * 0.85)
		lit.set_uv(Vector2(hot.x, 0.0))
		lit.set_normal(f.basis.z)
		lit.set_color(col)
		lit.add_vertex(f.origin)


## Three courses of laid stone and a worn ledge the glassblowers stood their pots on.
func _drum() -> void:
	var turn := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		for k in range(3):
			var ring := {
				"r": DRUM - 0.02 * k,
				"deep": 0.5,
				"tall": [0.37, 0.27, 0.28][k],
				"y": [-0.04, 0.33, 0.6][k],
				"length": [1.0, 0.7, 0.85][k]
			}
			ring["from"] = 0.29 if side > 0.0 else -1.9
			ring["to"] = 1.9 if side > 0.0 else -0.29
			SHAPES.ring_course(st, turn, rng, ring, _tone(STONE, 0.85 + 0.1 * k), STONE)
		var ledge := {"r": DRUM + 0.07, "deep": 0.45, "tall": 0.18, "y": 0.88, "length": 0.95}
		ledge["from"] = 0.26 if side > 0.0 else -1.9
		ledge["to"] = 1.9 if side > 0.0 else -0.26
		SHAPES.ring_course(st, turn, rng, ledge, _tone(STONE, 1.1), STONE_TOP)
	for k in range(14):
		# The dark between the stones.
		var a0 := -2.1 + 4.2 * k / 14.0
		var a1 := a0 + 0.3
		if absf(a0 + 0.15) < 0.2:
			continue
		var foot := Vector3.DOWN
		KIT.quad(
			st,
			_dir(a0) * 3.3 + foot,
			_dir(a1) * 3.3 + foot,
			_dir(a1) * 3.3 + Vector3.UP,
			_dir(a0) * 3.3 + Vector3.UP,
			DARK,
			_dir(a0)
		)


## A mouth cut through the thickness of the wall: brick arch, glowing throat, and in a
## working mouth the ledge with its crucible. `mid` round the dome, the rest in metres.
func _mouth(mid: float, sill: float, spring: float, rise: float, pot: bool) -> void:
	var lit: SurfaceTool = works._lit()
	var fire: SurfaceTool = works._fire()
	var f := Transform3D(Basis(Vector3.UP, mid + PI * 0.25), Vector3.UP * sill)
	var rim: Array[Vector3] = []
	var n := 8
	for k in range(n + 1):
		var t := PI * k / n
		var p := f.affine_inverse() * _skin(mid - HALF * cos(t), sill + spring + rise * sin(t))
		rim.append(Vector3(p.x, spring + rise * sin(t), p.z))
	rim.push_front(Vector3(rim[0].x, -0.05, rim[0].z))
	rim.append(Vector3(rim[n + 1].x, -0.05, rim[n + 1].z))
	# The throat narrows a little inwards; past it the chamber opens out again.
	var depths := [0.0, 0.42, 0.8]
	for j in range(2):
		for k in range(rim.size() - 1):
			var ring: Array[Vector3] = []
			var heat: Array[float] = []
			for q: Array in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j + 1]]:
				var p := rim[q[0]]
				var thin: float = 1.0 - 0.1 * depths[q[1]]
				ring.append(f * Vector3(p.x * thin, p.y * thin, p.z - depths[q[1]]))
				heat.append((0.1 if q[1] == 1 else 0.5) * (1.0 - p.y / (spring + rise)))
			var inward := f * Vector3(0, spring * 0.6, 2.9) - (ring[0] + ring[2]) * 0.5
			if j == 0:
				lit.set_uv(Vector2(0.42, 0.0))
				KIT.quad(lit, ring[0], ring[1], ring[2], ring[3], _tone(BRICK, 0.7), inward)
			else:
				_ember_quad(ring, heat, inward)
	# The floor glows hotter inwards, the far wall from yellow at its foot to deep red.
	lit.set_uv(Vector2(0.25, 0.0))
	KIT.box(lit, f, Vector3(0, -0.07, 3.3), Vector3(1.35, 0.14, 0.5), _tone(BRICK, 0.45))
	var far := 1.7
	var path := [
		[0.0, 3.1, 0.14],
		[0.0, 2.6, 0.48],
		[0.0, far, 0.66],
		[0.45, far, 0.5],
		[0.95, far, 0.2],
		[1.7, far, 0.0]
	]
	for k in range(5):
		var ring: Array[Vector3] = []
		for c: Array in [[k, -0.72], [k, 0.72], [k + 1, 0.72], [k + 1, -0.72]]:
			ring.append(f * Vector3(c[1], path[c[0]][0], path[c[0]][1]))
		var heat: Array[float] = [path[k][2], path[k][2], path[k + 1][2], path[k + 1][2]]
		_ember_quad(ring, heat, f.basis * Vector3(0, 1, 0.6))
	for sx: float in [-0.66, 0.66]:
		var ring: Array[Vector3] = [
			f * Vector3(sx, 0, 2.65),
			f * Vector3(sx, 0, far),
			f * Vector3(sx, 1.5, far),
			f * Vector3(sx, 1.5, 2.65)
		]
		_ember_quad(ring, [0.5, 0.62, 0.05, 0.0], f.basis * Vector3(-sx, 0, 0))
	if pot:
		var at := (
			f
			* Transform3D(
				Basis().scaled(Vector3(0.95, 0.85, 0.95)), Vector3(0.12 * signf(mid), 0, 2.55)
			)
		)
		lit.set_uv(Vector2(0.12, 0.0))
		SHAPES.lathe(
			lit,
			at,
			PackedVector2Array(
				[
					Vector2(0.27, 0),
					Vector2(0.36, 0.3),
					Vector2(0.38, 0.36),
					Vector2(0.28, 0.36),
					Vector2(0.25, 0.2)
				]
			),
			12,
			PackedColorArray([_tone(BRICK, 0.35)])
		)
		KIT.prism(
			fire,
			at,
			Vector3(0, 0.2, 0),
			0.26,
			0.26,
			0.04,
			10,
			Color(0, 0.6, 0),
			Color(0, 0.62, 0, 0)
		)
	_surround(f, rim, pot)


## Four corners of glowing wall, each with a heat of its own, so no mouth is one flat red.
func _ember_quad(p: Array[Vector3], heat: Array[float], out: Vector3) -> void:
	var fire: SurfaceTool = works._fire()
	var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	var order := [0, 2, 1, 0, 3, 2] if n.dot(out) > 0.0 else [0, 1, 2, 0, 2, 3]
	for i: int in order:
		fire.set_normal(n if n.dot(out) > 0.0 else -n)
		fire.set_color(Color(0, heat[i], 0, 0))
		fire.add_vertex(p[i])


## The ring of thick firebricks round a mouth, and its slab of a sill.
func _surround(f: Transform3D, rim: Array[Vector3], pot: bool) -> void:
	var lit: SurfaceTool = works._lit()
	var heart := Vector3(0, rim[1].y * 0.75, 0)
	for k in range(-1, rim.size()):
		# Two stones to a jamb, then the bricks of the arch, each a little askew.
		var p := rim[clampi(k, 0, rim.size() - 1)]
		var q := rim[clampi(k + 1, 0, rim.size() - 1)]
		if k == -1:
			q = rim[0].lerp(rim[1], 0.55)
		elif k == 0:
			p = rim[0].lerp(rim[1], 0.55)
		elif k == rim.size() - 2:
			q = p.lerp(q, 0.45)
		elif k == rim.size() - 1:
			p = rim[k - 1].lerp(q, 0.45)
		var along := Vector3(q.x - p.x, q.y - p.y, 0)
		var mid := (p + q) * 0.5
		var away := Vector3(along.y, -along.x, 0).normalized()
		if away.dot(mid - heart) < 0.0:
			away = -away
		var thick: float = rng.randf_range(0.2, 0.34)
		var x := along.normalized()
		var at := Transform3D(
			Basis(x, Vector3.BACK.cross(x), Vector3.BACK), mid + away * thick * 0.5
		)
		at.origin.z = maxf(p.z, q.z) - 0.02
		lit.set_uv(Vector2(0.1, 0.0))
		var col := _tone(BRICK, rng.randf_range(0.5, 0.85))
		_bed(lit, f * at, Vector3(along.length() * 0.95, 0.3, thick), col, _tone(col, 1.35))
	if pot:
		lit.set_uv(Vector2(0.1, 0.0))
		var slab := f * Transform3D(Basis(), Vector3(0, -0.11, 3.44))
		SHAPES.block(lit, slab, Vector3(1.6, 0.2, 0.52), 0.05, SILL_STONE, SILL_STONE)


## A split in the clay: a jagged line of fire between two lips that curl away from it.
func _crack(line: Array) -> void:
	var pts: Array[Vector3] = []
	for i in range(line.size() - 1):
		for k in range(3):
			var t := k / 3.0
			var p := Vector3(line[i][0], line[i][1], line[i][2]).lerp(
				Vector3(line[i + 1][0], line[i + 1][1], line[i + 1][2]), t
			)
			p.x += (0.022 if (i * 3 + k) % 2 else -0.022) * rng.randf_range(0.5, 1.3)
			pts.append(p)
	pts.append(Vector3(line[-1][0], line[-1][1], 0.01))
	pts[0].z = 0.01
	for i in range(pts.size() - 1):
		var rows := []
		for p: Vector3 in [pts[i], pts[i + 1]]:
			var w := p.z * 0.5
			var lip := 0.03 + p.z * 0.55
			var row := []
			for c: Array in [
				[-w - lip * 1.6, 0.0],
				[-w - lip * 0.5, lip * 0.7],
				[-w, 0.02],
				[w, 0.02],
				[w + lip * 0.5, lip * 0.7],
				[w + lip * 1.6, 0.0]
			]:
				row.append(_skin(p.x + c[0] / 3.0, p.y, c[1]))
			rows.append(row)
		var out := _dir(pts[i].x) + Vector3.UP * 0.3
		var wide := clampf((pts[i].z + pts[i + 1].z) * 3.0, 0.0, 1.0)
		for c in range(5):
			var tool: SurfaceTool = works._fire() if c == 2 else works._lit()
			var col := Color(0, 0.16 + 0.24 * wide, 0, 0) if c == 2 else _tone(CLAY, 0.85)
			works._lit().set_uv(Vector2(0.35 if c in [1, 3] else 0.1, 0.1))
			KIT.quad(tool, rows[0][c], rows[0][c + 1], rows[1][c + 1], rows[1][c], col, out)


## The shoulder burned through: a ragged hole with the red of the chamber in it, and the
## bricks that are left hanging over its upper edge.
func _wound() -> void:
	var fire: SurfaceTool = works._fire()
	var lit: SurfaceTool = works._lit()
	var edge: Array[Vector2] = []
	var n := 13
	for k in range(n):
		var t := TAU * k / n
		var far: float = rng.randf_range(0.62, 1.12)
		edge.append(Vector2(WOUND[0] + cos(t) * WOUND[2] * far, WOUND[1] + sin(t) * WOUND[3] * far))
	var heart := _skin(WOUND[0], WOUND[1], 0.1)
	var out := _dir(WOUND[0]) + Vector3.UP
	for k in range(n):
		var p := edge[k]
		var q := edge[(k + 1) % n]
		var hot := Color(0, 0.4 if p.y < WOUND[1] else 0.16, 0, 0)
		KIT.tri(fire, heart, _skin(p.x, p.y, 0.05), _skin(q.x, q.y, 0.05), hot, out)
		if p.y < WOUND[1] + 0.06:
			continue
		var f := _course(p.x, p.y + 0.12, -0.02)
		lit.set_uv(Vector2(0.16, 0.0))
		var col := _tone(BRICK, rng.randf_range(0.5, 0.9))
		_bed(lit, f, Vector3(0.36, 0.24, 0.17), col, _tone(col, 1.3), rng.randf_range(-0.2, 0.2))


## Bricks in the patches the daub has dropped from, with gaps where they went too.
func _bare_bricks() -> void:
	var lit: SurfaceTool = works._lit()
	for p: Array in BARE:
		var y: float = p[1] - p[3]
		var row := 0
		while y < p[1] + p[3]:
			var step := 0.37 / _smooth(y)
			var a: float = p[0] - p[2] + step * 0.5 * (row % 2)
			while a < p[0] + p[2]:
				if _daub(a, y) < 0.4 and _wounded(a, y) > 1.1 and rng.randf() > 0.08:
					var col := _tone(BRICK, rng.randf_range(0.7, 1.25))
					lit.set_uv(Vector2(_heat(a, y).x, 0.0))
					var f := _course(a, y, rng.randf_range(-0.09, -0.04))
					_bed(lit, f, Vector3(0.35, 0.16, 0.165), col, _tone(col, 1.15))
				a += step
			y += 0.185
			row += 1


## The skin with its lumps evened out, as a taut strap or a plate spans them.
func _belly(a: float, y: float, out: float) -> Vector3:
	var sum := Vector3.ZERO
	for k in range(-2, 3):
		sum += _skin(a + 0.07 * k, y, out)
	return sum / 5.0 + _dir(a) * 0.03


## An iron strap round the belly with its rivets; a `burst` one has sprung at its end.
func _strap(y: float, from: float, to: float, burst: bool) -> void:
	var n := 26
	var rows := []
	for k in range(n + 1):
		var a := lerpf(from, to, float(k) / n)
		var free := smoothstep(to - 0.32, to, a) if burst else 0.0
		var h := y + 0.05 * sin(a * 2.7 + y) - 0.3 * free
		var out := 0.06 + 0.5 * free * free
		rows.append(
			[_belly(a, h - 0.1, out), _belly(a, h + 0.1, out), _belly(a, h + 0.11, out - 0.13)]
		)
		if k % 5 == 2 and free == 0.0:
			_bed(
				st,
				Transform3D(_frame(a, h).basis, _belly(a, h, out)),
				Vector3(0.11, 0.09, 0.11),
				IRON_EDGE,
				IRON_EDGE
			)
	for k in range(n):
		var out := _dir(lerpf(from, to, float(k) / n))
		var p: Array = rows[k]
		var q: Array = rows[k + 1]
		var rust := IRON.lerp(Color(0.3, 0.17, 0.11, 0.0), 0.3 + rng.randf() * 0.5)
		KIT.quad(st, p[0], q[0], q[1], p[1], rust, out)
		KIT.quad(st, p[1], q[1], q[2], p[2], IRON_EDGE, out + Vector3.UP * 3.0)


## A plate riveted over an old split.
func _plate(mid: float, y: float, wide: float, tall: float) -> void:
	var cut := [[-1.0, -0.9], [0.85, -1.0], [1.0, 0.75], [-0.8, 1.0]]
	var flat := []
	for c: Array in cut:
		flat.append(Vector2(mid + c[0] * wide, y + c[1] * tall))
	for i in range(4):
		for j in range(4):
			var q := []
			for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var low: Vector2 = flat[0].lerp(flat[1], c[0] / 4.0)
				var p := low.lerp(flat[3].lerp(flat[2], c[0] / 4.0), c[1] / 4.0)
				q.append(_belly(p.x, p.y, 0.08))
			KIT.quad(st, q[0], q[1], q[2], q[3], _tone(IRON, 1.3), _dir(mid) + Vector3.UP)
	for i in range(4):
		var p: Vector2 = flat[i]
		var q: Vector2 = flat[(i + 1) % 4]
		for k in range(2):
			var at := p.lerp(q, k / 2.0).lerp(Vector2(mid, y), 0.12)
			_bed(
				st,
				Transform3D(_frame(at.x, at.y).basis, _belly(at.x, at.y, 0.09)),
				Vector3(0.1, 0.08, 0.1),
				IRON_EDGE,
				IRON_EDGE
			)


## The neck: courses of sooty brick, the top one half gone, round the flue's own glow.
func _neck() -> void:
	var at := Transform3D(Basis(Vector3.BACK, 0.03), Vector3(-0.16, 0, 0.12))
	at = at * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	SHAPES.lathe(
		st,
		at,
		PackedVector2Array([Vector2(0.92, 4.4), Vector2(0.7, 5.0), Vector2(0.55, 6.5)]),
		12,
		PackedColorArray([DARK])
	)
	var y := 4.5
	var k := 0
	while y < 6.8:
		var t := (y - 4.5) / 2.4
		var tall := 0.4
		var r := lerpf(1.02, 0.72, sqrt(t)) + (0.08 if k == 5 else 0.0)
		var ring := {
			"r": r,
			"deep": 0.3,
			"tall": tall - 0.015,
			"y": y,
			"length": 0.55,
			"from": k * 0.37,
			"to": k * 0.37 + TAU
		}
		if y > 6.3:
			ring["from"] = -1.9
			ring["to"] = 1.1
		var col := _tone(STONE, rng.randf_range(0.6, 0.8)).lerp(SOOT, 0.25 + 0.5 * t)
		SHAPES.ring_course(st, at, rng, ring, col, _tone(col, 1.5))
		y += tall
		k += 1
	KIT.prism(
		works._fire(),
		at,
		Vector3(0, 6.42, 0),
		0.5,
		0.46,
		0.06,
		10,
		Color(0, 0.3, 0, 0),
		Color(0, 0.3, 0, 0)
	)


## Glass that boiled over the sills and froze as it ran; one thread is still soft.
func _spills() -> void:
	for m: float in MOUTHS:
		var from: float = m + rng.randf_range(-0.09, 0.0)
		for k in range(3):
			var long: float = [0.4, 0.85, 0.3][k] * rng.randf_range(0.8, 1.15)
			_drip(st, from + 0.048 * k, SILL + 0.03, long, 0.06 + 0.02 * (k % 2), 0.13)
	_drip(works._fire(), 0.062, SILL - 0.02, 0.5, 0.04, 0.2)
	for q: Array in [[-0.27, 1.72, 0.6], [0.95, 1.7, 0.62], [0.33, 3.05, 0.62], [0.5, 3.02, 0.95]]:
		_drip(st, q[0], q[1], q[2], 0.07, 0.03)


func _drip(tool: SurfaceTool, a: float, y: float, long: float, r: float, out: float) -> void:
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array([r * 0.5, r * 1.1, r * 0.8, r * 0.7, r * 1.25, r * 0.9, 0.004])
	var down := [-0.02, 0.05, 0.35, 0.7, 0.88, 0.97, 1.0]
	for i in range(7):
		pts.append(_skin(a + 0.01 * sin(i * 1.3 + a * 20.0), y - long * down[i], out))
	var col := Color(0.13, 0.16, 0.23, 0.0)
	SHAPES.tube(tool, pts, radii, 4, Color(0, 0.3, 0, 0) if tool != st else col)


## An iron rack between two mouths with blowpipes hung on it, some still gathered.
func _rack(a: float) -> void:
	var f := Transform3D(Basis(Vector3.UP, a + PI * 0.25), Vector3.ZERO)
	var z := 3.78
	KIT.beam(st, f * Vector3(-0.52, 2.42, z), f * Vector3(0.52, 2.36, z), 0.09, IRON_EDGE)
	for sx: float in [-0.44, 0.44]:
		KIT.beam(st, f * Vector3(sx, 2.4, z), f * Vector3(sx, 2.56, 3.1), 0.08, IRON)
	for k in range(3):
		var x := -0.3 + 0.29 * k
		var long: float = [1.3, 0.85, 1.1][k] * rng.randf_range(0.9, 1.05)
		var foot := f * Vector3(x + rng.randf_range(-0.05, 0.05), 2.45 - long, z + 0.05)
		KIT.beam(st, f * Vector3(x, 2.5, z + 0.07), foot, 0.065, IRON)
		if k != 1:
			_blob(Transform3D(Basis(), foot + Vector3(0, -0.14, 0)), 0.1, GLASS[k % 3])


## What the last stoker left: coals raked out of the stoke hole, going cold as they lie
## further off, the rake itself and a pipe propped by each outer mouth.
func _hearth() -> void:
	var f := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	for k in range(34):
		var t: float = rng.randf()
		var x: float = rng.randf_range(-1.0, 1.0) * lerpf(0.35, 1.45, t)
		var at := f * Vector3(x, 0.05, lerpf(3.3, 5.1, t))
		var hot: bool = rng.randf() > t * 0.95
		var size := Vector3(0.13, 0.09, 0.12) * rng.randf_range(0.75, 1.35)
		var col := Color(0, 0.4 - 0.2 * t, 0, 0) if hot else Color(0.12, 0.1, 0.095, 0.0)
		if not hot:
			if k % 2 == 0:
				continue
			size *= Vector3(0.8, 0.4, 0.8)
			at.y = 0.02
			col = Color(0.17, 0.14, 0.13, 0.0)
		KIT.rock(works._fire() if hot else st, at, size, col, rng)
	KIT.beam(st, f * Vector3(1.35, 0.06, 4.35), f * Vector3(1.0, 1.55, 3.6), 0.065, IRON)
	KIT.box(st, f, Vector3(1.36, 0.09, 4.4), Vector3(0.5, 0.17, 0.07), IRON_EDGE)
	for q: Array in [[-0.95, -0.9], [0.98, 0.94]]:
		blowpipe(_dir(q[0]) * 3.95, _dir(q[1]) * 3.55 + Vector3.UP * 1.95)


func blowpipe(foot: Vector3, head: Vector3) -> void:
	KIT.beam(st, foot, head, 0.055, IRON)
	KIT.beam(st, head, head + (head - foot).normalized() * 0.12, 0.085, IRON_EDGE)
	_blob(Transform3D(Basis(), foot), 0.12, GLASS[0])


## A plank bin of broken glass for the melt, one board burst and its load run out.
func _cullet_bin(side: float) -> void:
	var f := Transform3D(Basis(Vector3.UP, PI * 0.25 + side * 0.1), Vector3.ZERO)
	f.origin = Basis(Vector3.UP, PI * 0.25) * Vector3(side * 4.6, 0, 2.6)
	KIT.box(st, f, Vector3(0, 0.3, -0.05), Vector3(1.5, 0.75, 1.0), DARK)
	for k in range(3):
		var y := 0.15 + 0.3 * k
		for z: float in [0.55, -0.55]:
			var long: float = rng.randf_range(1.66, 1.8)
			if z > 0.0 and k == 2 and side > 0.0:
				continue
			var lean := (
				f * Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.03, 0.03)), Vector3(0, y, z))
			)
			SHAPES.block(
				st, lean, Vector3(long, 0.28, 0.1), 0.03, _tone(WOOD, 0.85 + 0.15 * k), WOOD_TOP
			)
		var end := f * Transform3D(Basis(), Vector3(0.78, y, 0))
		SHAPES.block(st, end, Vector3(0.1, 0.28, 1.05), 0.03, WOOD, WOOD_TOP)
	for sx: float in [-0.7, 0.7]:
		KIT.box(st, f, Vector3(sx, 0.5, 0.63), Vector3(0.14, 1.06, 0.08), IRON)
	for k in range(15):
		var at := Vector3(rng.randf_range(-0.66, 0.66), 0.0, rng.randf_range(-0.42, 0.42))
		at.y = 0.72 + 0.3 * (1.0 - absf(at.x)) * (1.0 - absf(at.z))
		if k > 11:
			at = Vector3(rng.randf_range(-0.5, 0.5), 0.05, rng.randf_range(0.68, 0.82))
		var size := Vector3(0.3, 0.16, 0.25) * rng.randf_range(0.7, 1.2)
		KIT.rock(st, f * at, size, GLASS[rng.randi() % 3], rng)
