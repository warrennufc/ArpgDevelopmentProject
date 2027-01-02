extends RefCounted
## The glassblowers' yard of the Solasi quarter (World & Levels tool, not shipped): the cold
## annealing oven (lehr) and the marver benches; the furnace is in solasi_furnace.gd, which
## extends this. Reference: the glassblower's chair, two long arms the pipe is rolled along.
## Original work.

const SHAPES := preload("res://tools/world/levels/solasi_shapes.gd")
const KIT := preload("res://tools/world/levels/city_kit.gd")

const CLAY := Color(0.52, 0.375, 0.285, 0.21)
const BRICK := Color(0.36, 0.215, 0.165, 0.21)
const STONE := Color(0.42, 0.385, 0.34, 0.21)
const STONE_TOP := Color(0.54, 0.5, 0.44, 0.21)
const SOOT := Color(0.085, 0.072, 0.068, 0.21)
const DARK := Color(0.04, 0.034, 0.032, 0.0)
const IRON := Color(0.15, 0.125, 0.115, 0.0)
const IRON_EDGE := Color(0.34, 0.29, 0.26, 0.0)
const WOOD := Color(0.23, 0.16, 0.11, 0.0)
const WOOD_TOP := Color(0.34, 0.25, 0.175, 0.0)
const COLLAR := Color(0.2, 0.135, 0.085, 0.0)
const DUST := Color(0.44, 0.42, 0.4, 0.0)
## Frozen glass, seedy and grey: nothing in the yard may look like a potion to pick up.
const GLASS := [
	Color(0.27, 0.32, 0.4, 0.0), Color(0.33, 0.35, 0.4, 0.0), Color(0.24, 0.22, 0.25, 0.0)
]

## Lehr: middle and half width of its vault, its springing height and its rise.
const VAULT_Z := -1.2
const VAULT_R := 1.27
const SPRING := 1.25
const RISE := 0.82
const DOORS := [-3.3, -1.1, 1.1, 3.3]
const DOOR := 0.58
const HEARTH := 0.42
const FALLEN := -1.0

var works: RefCounted
var st: SurfaceTool
var rng: RandomNumberGenerator
var noise := FastNoiseLite.new()


func _init(builder: RefCounted) -> void:
	works = builder
	st = builder.get("st")
	rng = builder.get("rng")
	noise.seed = 411
	noise.frequency = 1.0
	noise.fractal_octaves = 2


static func _bell(x: float, wide: float) -> float:
	return exp(-x * x / (wide * wide))


static func _tone(c: Color, t: float) -> Color:
	return Color(c.r * t, c.g * t, c.b * t, c.a)


## A brick or stone bedded in a face, its front worn smaller than its root. `size`: along,
## out, up the face. Only its front and the four sides that stand out are made.
func _bed(
	tool: SurfaceTool, face: Transform3D, size: Vector3, side: Color, top: Color, roll := 0.0
) -> void:
	var f := Transform3D(face.basis * Basis(Vector3.BACK, roll), face.origin)
	var h := Vector3(size.x, size.z, size.y) * 0.5
	var w := minf(0.04, minf(h.x, h.y) * 0.5)
	var root: Array[Vector3] = []
	var front: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		root.append(f * Vector3(c.x * h.x, c.y * h.y, -h.z * 0.4))
		front.append(f * Vector3(c.x * (h.x - w), c.y * (h.y - w), h.z))
	for k in range(4):
		var m := (k + 1) % 4
		var out := (root[k] + root[m]) * 0.5 - f.origin + f.basis.z * h.z
		KIT.quad(tool, root[k], root[m], front[m], front[k], side, out)
	KIT.quad(tool, front[0], front[1], front[2], front[3], top, f.basis.z)


## A dull blown globe: round, grey with dust on its crown. `cap` gives it the bronze
## collar of a lamp, so a tray of them reads as lamps and not as eggs.
func _blob(at: Transform3D, r: float, col: Color, sides := 7, cap := false) -> void:
	var line := PackedVector2Array()
	var cols := PackedColorArray()
	for t: float in [0.0, 0.75, 1.5, 2.1, 2.65]:
		line.append(Vector2(sin(t) * r, (1.0 - cos(t)) * r))
		cols.append(col.lerp(DUST, 0.55 * smoothstep(1.4, 2.6, t)))
	SHAPES.lathe(st, at, line, sides, cols)
	if cap:
		KIT.prism(st, at, Vector3(0, r * 1.8, 0), r * 0.5, r * 0.42, r * 0.5, 6, COLLAR, IRON_EDGE)


# --- the benches --------------------------------------------------------------


## A marver: one thick slab on two broad stone piers to roll hot glass on. A calm, square
## shape with a pale rubbed edge, so it never passes for an enemy or a weapon in the dusk.
func bench(xf: Transform3D, i: int) -> void:
	# Under the lamp the same stone would shine white.
	var pale := 0.6 if i == 2 else 1.0
	var top := _tone(Color(0.58, 0.52, 0.46, 0.21), pale)
	var edge := _tone(Color(0.8, 0.74, 0.66, 0.0), pale)
	for sx: float in [-0.53, 0.53]:
		for k in range(2):
			var at := Vector3(sx, 0.14 + 0.29 * k, rng.randf_range(-0.015, 0.015))
			var size := Vector3(0.46 - 0.05 * k, 0.3, 0.74 - 0.04 * k)
			var col := _tone(STONE, rng.randf_range(0.9, 1.1))
			SHAPES.block(st, xf * Transform3D(Basis(), at), size, 0.05, col, STONE_TOP)
	# A plank shelf between the piers closes the shape below.
	var shelf := xf * Transform3D(Basis(), Vector3(0, 0.24, 0))
	SHAPES.block(st, shelf, Vector3(0.66, 0.1, 0.62), 0.02, WOOD, WOOD_TOP)
	var slab := xf * Transform3D(Basis(Vector3.BACK, 0.012), Vector3(0, 0.68, 0))
	SHAPES.block(st, slab, Vector3(1.62, 0.2, 0.86), 0.05, _tone(top, 0.72), top)
	# The rubbed arris, a line of light along the two sides the camera sees.
	for z: float in [-0.41, 0.41]:
		KIT.box(st, slab, Vector3(0, 0.082, z), Vector3(1.54, 0.045, 0.035), edge)
	for sx: float in [-0.79, 0.79]:
		KIT.box(st, slab, Vector3(sx, 0.082, 0), Vector3(0.035, 0.045, 0.8), edge)
	_bench_gear(slab * Transform3D(Basis(), Vector3(0, 0.1, 0)), i)


## Little lies on a slab, and low: two dusty globes, shards, a board and the jacks.
func _bench_gear(slab: Transform3D, i: int) -> void:
	if i == 2:
		# The one lamp in the yard that still holds its spark (solasi_light.gd lights it).
		var foot := PackedVector2Array(
			[Vector2(0.15, 0), Vector2(0.14, 0.05), Vector2(0.06, 0.09), Vector2(0.1, 0.16)]
		)
		SHAPES.lathe(st, slab, foot, 9, PackedColorArray([COLLAR]))
		var globe := slab * Transform3D(Basis(), Vector3(0, 0.14, 0))
		_blob(globe, 0.15, Color(0.5, 0.56, 0.64, 0.0), 10)
	for k in range(2):
		var at := slab * Transform3D(Basis(), Vector3(-0.6 + 0.3 * k, -0.01, -0.2 + 0.1 * k))
		_blob(at, 0.13 - 0.02 * k, GLASS[1].lerp(DUST, 0.5), 9)
	for s in range(4):
		var shard := slab * Vector3(0.42 + 0.09 * (s % 3), 0.01, -0.22 + 0.07 * s)
		KIT.rock(st, shard, Vector3(0.09, 0.035, 0.07), GLASS[1], rng)
	# A charred shaping board, flat on the stone, and the jacks: two blades on a bow.
	var lie := slab * Transform3D(Basis(Vector3.UP, 0.35 - 0.3 * i), Vector3(0.24, 0.02, 0.18))
	KIT.box(st, lie, Vector3.ZERO, Vector3(0.34, 0.04, 0.17), WOOD)
	lie = slab * Transform3D(Basis(Vector3.UP, 0.9), Vector3(-0.3, 0.02, 0.2))
	for side: float in [-1.0, 1.0]:
		KIT.beam(st, lie * Vector3(0.16, 0, 0), lie * Vector3(-0.16, 0, side * 0.06), 0.04, IRON)


# --- the lehr -----------------------------------------------------------------


## The annealing oven: a long brick vault on a stone front, its back broken over one door.
func lehr() -> void:
	_lehr_front()
	_lehr_vault()
	_lehr_ends()
	_lehr_ruin()
	for k in range(DOORS.size()):
		_lehr_door(k)


## A spot on the vault, t from its front springing (0) over the crown to the back (PI).
func _vault(x: float, t: float, out := 0.0) -> Vector3:
	var sag := 0.3 * _bell(x - FALLEN, 1.25) + 0.1 * _bell(x - 2.4, 0.9)
	sag += 0.05 * noise.get_noise_2d(x * 0.9, t)
	var n := Vector3(0, sin(t), cos(t) * 0.9)
	return Vector3(x, SPRING + (RISE - sag) * sin(t), VAULT_Z + VAULT_R * cos(t)) + n * out


## Is this spot of the vault in the hole where the bay came down?
func _gone(x: float, t: float) -> bool:
	var far := Vector2((x - FALLEN) / 0.98, (t - 0.95) / 0.85).length()
	return far + noise.get_noise_2d(x * 2.3, t * 2.3) * 0.5 < 1.0


func _lehr_vault() -> void:
	var rows := 10
	var reach := 2.15
	for row in range(rows):
		var t := reach * (row + 0.5) / rows
		var x := -4.4
		while x < 4.4:
			var long: float = rng.randf_range(0.42, 0.66)
			long = 4.4 - x if 4.4 - x - long < 0.25 else long
			var mid := x + long * 0.5
			x += long
			if _gone(mid, t):
				continue
			var along := (_vault(mid + 0.1, t) - _vault(mid - 0.1, t)).normalized()
			var up := (_vault(mid, t + 0.05) - _vault(mid, t - 0.05)).normalized()
			var f := Transform3D(Basis(along, up, along.cross(up).normalized()), _vault(mid, t))
			f.origin += f.basis.z * rng.randf_range(-0.03, 0.03)
			# Bricks on the lip of the hole hang down into it.
			var near := _gone(mid + 0.3, t) or _gone(mid - 0.3, t) or _gone(mid, t + 0.2)
			if near:
				f.origin -= f.basis.z * rng.randf_range(0.02, 0.12)
			var col := BRICK.lerp(CLAY, rng.randf()) * rng.randf_range(0.72, 1.12)
			col = col.lerp(SOOT, 0.55 * _door_soot(mid, t))
			col.a = 0.21
			var dusty := col.lerp(DUST, 0.3 * sin(t))
			dusty.a = 0.21
			var size := Vector3(long - 0.03, 0.17, 0.235)
			_bed(st, f, size, col, dusty, rng.randf_range(-0.03, 0.03) * (3.0 if near else 1.0))
	# Mortar under the bricks, and the back nobody sees, closed against the sun.
	for k in range(18):
		var x0 := -4.4 + 8.8 * k / 18.0
		var x1 := x0 + 8.8 / 18.0
		for j in range(7):
			var t0 := PI * j / 7.0
			var t1 := PI * (j + 1) / 7.0
			if _gone((x0 + x1) * 0.5, (t0 + t1) * 0.5):
				continue
			var sunk := -0.04 if t0 < reach else 0.0
			KIT.quad(
				st,
				_vault(x0, t0, sunk),
				_vault(x1, t0, sunk),
				_vault(x1, t1, sunk),
				_vault(x0, t1, sunk),
				SOOT,
				Vector3(0, sin(t0 + 0.2), cos(t0 + 0.2))
			)
	for x: float in [-2.3, 2.2]:
		_vault_strap(x)


static func _door_soot(x: float, t: float) -> float:
	var thick := 0.0
	for at: float in DOORS:
		thick = maxf(thick, _bell(x - at, 0.55) * smoothstep(1.5, 0.0, t))
	return thick


func _vault_strap(x: float) -> void:
	var last := []
	for k in range(9):
		var t := 2.1 * k / 8.0
		var row := [_vault(x - 0.09, t, 0.12), _vault(x + 0.09, t, 0.12), _vault(x + 0.1, t, 0.0)]
		if k > 0:
			var out := Vector3(0, sin(t), cos(t))
			KIT.quad(st, last[0], last[1], row[1], row[0], _tone(IRON, 1.25), out)
			KIT.quad(st, last[1], last[2], row[2], row[1], IRON_EDGE, Vector3.RIGHT)
		last = row
	KIT.box(st, Transform3D(), Vector3(x, 0.62, 0.14), Vector3(0.16, 1.3, 0.1), IRON)


func _lehr_front() -> void:
	for course in range(4):
		var y: float = [0.0, HEARTH, 0.72, 1.0][course]
		var tall: float = [HEARTH, 0.3, 0.28, 0.27][course]
		var x := -4.4
		while x < 4.38:
			var end := 4.4
			for at: float in DOORS:
				if course > 0 and course < 3:
					if x > at - DOOR - 0.01 and x < at + DOOR - 0.01:
						x = at + DOOR
					elif at - DOOR > x + 0.01:
						end = minf(end, at - DOOR)
			if course == 3:
				end = 4.4
			var long: float = rng.randf_range(0.5, 0.85)
			long = end - x if end - x - long < 0.3 else long
			var col := _tone(STONE, rng.randf_range(0.72, 1.05))
			col = col.lerp(
				SOOT, 0.6 if course == 3 and _door_soot(x + long * 0.5, 0.0) > 0.5 else 0.0
			)
			var deep: float = rng.randf_range(0.36, 0.42)
			var at := Transform3D(
				Basis(), Vector3(x + long * 0.5, y + tall * 0.5, deep * 0.5 - 0.3)
			)
			SHAPES.block(
				st, at, Vector3(long - 0.025, tall - 0.015, deep), 0.045, col, _tone(col, 1.3)
			)
			x += long
	# The oven's floor and its far wall, seen through the doors and the hole.
	var hall := Transform3D()
	KIT.box(st, hall, Vector3(0, 0.0, -1.25), Vector3(8.8, HEARTH * 2.0, 2.1), _tone(SOOT, 1.1))
	KIT.quad(
		st,
		Vector3(-4.4, 0.3, -2.3),
		Vector3(4.4, 0.3, -2.3),
		Vector3(4.4, 1.4, -2.3),
		Vector3(-4.4, 1.4, -2.3),
		_tone(SOOT, 1.5),
		Vector3.BACK
	)


## Stepped stone ends, as high as the vault they hold.
func _lehr_ends() -> void:
	for sx: float in [-1.0, 1.0]:
		for course in range(5):
			var half: float = [1.36, 1.34, 1.34, 1.08, 0.62][course]
			var z := -half
			var tall := 0.46
			while z < half - 0.02:
				var long: float = rng.randf_range(0.55, 0.85)
				long = half - z if half - z - long < 0.35 else long
				if course < 4 or sx > 0.0 or z < 0.0:
					var col := _tone(STONE, rng.randf_range(0.75, 1.1))
					var at := Vector3(sx * 4.6, tall * (course + 0.5), VAULT_Z + z + long * 0.5)
					var size := Vector3(0.44, tall - 0.015, long - 0.025)
					SHAPES.block(
						st, Transform3D(Basis(), at), size, 0.06, col, _tone(STONE_TOP, 0.95)
					)
				z += long


## What came down with the bay: bricks heaped on the oven floor and run out of its door.
func _lehr_ruin() -> void:
	for k in range(34):
		var inside := k < 23
		var x: float = FALLEN + rng.randf_range(-0.85, 0.85)
		var at := Vector3(x, 0.0, rng.randf_range(-2.0, -0.5))
		at.y = HEARTH + 0.08 + 0.36 * _bell(x - FALLEN, 0.6) * rng.randf()
		if not inside:
			at = Vector3(x, 0.07, rng.randf_range(0.25, 1.15))
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		turn = turn * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
		var col := BRICK.lerp(CLAY, rng.randf())
		var size := Vector3(rng.randf_range(0.24, 0.46), 0.17, 0.215)
		SHAPES.block(st, Transform3D(turn, at), size, 0.04, _tone(col, 0.9), _tone(col, 1.25))


## Each door another way: one thrown open, one under the fall, one jammed half down, one shut.
func _lehr_door(k: int) -> void:
	var x: float = DOORS[k]
	KIT.box(st, Transform3D(), Vector3(x, 1.03, 0.15), Vector3(DOOR * 2.0 + 0.34, 0.12, 0.1), IRON)
	var leaf := Transform3D(Basis(), Vector3(x, 0.72, 0.15))
	if k == 0:
		leaf = Transform3D(Basis(Vector3.UP, -2.0), Vector3(x + DOOR, 0.72, 0.16))
		leaf = leaf * Transform3D(Basis(), Vector3(-DOOR, 0, 0))
	elif k == 1:
		leaf = Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(x - 0.75, 0.3, 0.5))
	elif k == 2:
		leaf = Transform3D(Basis(Vector3.BACK, 0.1), Vector3(x, 1.02, 0.2))
	var size := Vector3(DOOR * 2.0 - 0.02, 0.6, 0.07)
	SHAPES.block(st, leaf, size, 0.02, _tone(IRON, 1.35), IRON_EDGE)
	for sx: float in [-0.36, 0.36]:
		KIT.box(st, leaf, Vector3(sx, 0, 0.05), Vector3(0.1, 0.6, 0.05), IRON_EDGE)
	if k in [0, 2]:
		_tray(Transform3D(Basis(Vector3.UP, 0.05 - 0.05 * k), Vector3(x, 0.5, 0.42)), k)


## An iron tray drawn half out of its door, with lamp globes nobody came back for.
func _tray(at: Transform3D, k: int) -> void:
	KIT.box(st, at, Vector3(0, 0, 0), Vector3(1.04, 0.06, 1.7), _tone(IRON, 1.3))
	KIT.box(st, at, Vector3(0, 0.05, 0.84), Vector3(1.1, 0.14, 0.06), IRON_EDGE)
	for sx: float in [-0.53, 0.53]:
		KIT.box(st, at, Vector3(sx, 0.05, 0), Vector3(0.05, 0.12, 1.7), IRON_EDGE)
		KIT.box(st, at, Vector3(sx * 0.85, -0.27, 0.72), Vector3(0.08, 0.5, 0.08), IRON)
	for j in range(6):
		var spot := Vector3(-0.33 + 0.33 * (j % 3), 0.03, 0.58 - 0.4 * (j / 3))
		if rng.randf() < 0.2:
			KIT.rock(st, at * (spot + Vector3.UP * 0.03), Vector3(0.14, 0.06, 0.12), GLASS[1], rng)
			continue
		_blob(at * Transform3D(Basis(), spot), 0.16, GLASS[(j + k) % 2], 8, true)
