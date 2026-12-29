extends RefCounted
## The Queen's court, turned to star-glass on their knees the night the star broke
## (World & Levels tool, not shipped; called by rath_landmarks.gd). Four attitudes,
## each its own silhouette from the game camera: a lady at prayer, a lord sat back on
## his heels, one who threw an arm up against the light, and one bowed to the floor.
##
## References: the kneeling mourners and horned headdresses of 15th-century Irish and
## English tomb carving, the shaggy brat worn over a long gown, and the kneeling court
## in docs/art/inspiration/2026-12-26-act4-queens-rath. Original work.
##
## Vertex colour is star_glass.gdshader's: red the light held in the piece, alpha 1
## clear glass down to 0.82 frosted, which is how faces, hands and hems are told apart.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const GOWN := Color(0.3, 0.0, 0.0, 0.98)
const VEIL := Color(0.3, 0.0, 0.0, 0.86)
const SKIN := Color(0.3, 0.0, 0.0, 0.82)
const SIDES := 14
const LADY := 0
const LORD := 1
const WARDING := 2
const BOWED := 3


## One courtier in the space of `o`: -Z is the way they face, the floor is y = 0.
## `who` picks the person (from the place, so that the rubble laid after them is not
## re-rolled); `may_bow` allows the attitude that lies nearly two metres long.
static func courtier(st: SurfaceTool, o: Transform3D, who: int, may_bow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = who
	var pick := rng.randf()
	if may_bow and pick < 0.2:
		_bowed(st, o, rng)
	elif pick < 0.5:
		_lord(st, o, rng)
	elif pick < 0.88:
		_lady(st, o, rng, LADY)
	else:
		_lady(st, o, rng, WARDING)


## What a courtier's shadow is cast by: a plain body inside the glass one.
static func shade(st: SurfaceTool, o: Transform3D, who: int, may_bow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = who
	if may_bow and rng.randf() < 0.2:
		KIT.box(st, o, Vector3(0, 0.17, 0.0), Vector3(0.42, 0.3, 1.0), GOWN)
		return
	KIT.prism(st, o, Vector3(0, 0, 0.12), 0.44, 0.17, 0.72, 6, GOWN, GOWN)
	KIT.prism(st, o, Vector3(0, 0.7, 0.0), 0.17, 0.1, 0.6, 6, GOWN, GOWN)


## The dark glass that ran out round their knees and set on the floor.
static func pool(st: SurfaceTool, o: Transform3D, who: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = who + 1
	var rim: Array[Vector3] = []
	for k in range(9):
		var a := TAU * k / 9.0
		var r := rng.randf_range(0.42, 0.74)
		rim.append(o * Vector3(cos(a) * r * 0.85, 0.03, 0.14 + sin(a) * r))
	for k in range(9):
		KIT.tri(st, o * Vector3(0, 0.045, 0.14), rim[k], rim[(k + 1) % 9], GOWN, Vector3.UP)


## Upright on both knees in a long gown that pools behind her.
static func _lady(st: SurfaceTool, o: Transform3D, rng: RandomNumberGenerator, how: int) -> void:
	var lean := rng.randf_range(-0.03, 0.03)
	# Rings from the hem up: [back, height, half depth, half width, pitch].
	var gown := [
		[0.24, 0.0, 0.6, 0.47, 0.0],
		[0.2, 0.09, 0.47, 0.39, 0.0],
		[0.12, 0.28, 0.32, 0.3, 0.0],
		[0.05, 0.52, 0.215, 0.225, 0.0],
		[0.02, 0.69, 0.135, 0.16, 0.0],
		[0.0, 0.83, 0.15, 0.185, 0.0],
		[-0.02, 0.96, 0.135, 0.205, 0.0],
		[-0.02, 1.04, 0.1, 0.18, 0.0],
		[-0.04, 1.1, 0.055, 0.065, 0.0],
	]
	_loft(st, o, gown, lean, 0.17, rng.randf() * TAU, GOWN)
	var up := how == WARDING
	var head := Vector3(lean, 1.25, -0.02 if up else -0.1)
	_head(st, o, head, 0.35 if up else -0.45)
	# The veil lies over crown and back and leaves the face bare.
	var veil := [
		[0.17, 0.8, 0.09, 0.25, 0.0],
		[0.11, 0.98, 0.1, 0.21, 0.0],
		[head.z + 0.09, 1.16, 0.085, 0.125, 0.0],
		[head.z + 0.045, 1.28, 0.1, 0.112, 0.0],
		[head.z + 0.03, 1.38, 0.05, 0.06, 0.0],
	]
	_loft(st, o, veil, lean, 0.1, rng.randf() * TAU, VEIL)
	if rng.randf() < 0.55:
		for s: float in [-1.0, 1.0]:  # the horned headdress of the Queen's ladies
			var foot := head + Vector3(s * 0.045, 0.085, 0.04)
			_limb(st, o, [foot, foot + Vector3(s * 0.12, 0.035, 0.03)], [0.085, 0.065], VEIL)
	for s: float in [-1.0, 1.0]:
		var shoulder := Vector3(lean + s * 0.185, 0.99, -0.02)
		if up and s > 0.0:
			var elbow := Vector3(0.33, 1.13, -0.24)
			_limb(st, o, [shoulder, elbow], [0.075, 0.07], GOWN)
			_limb(st, o, [elbow, Vector3(0.24, 1.42, -0.4)], [0.095, 0.035], GOWN)
			_limb(st, o, [Vector3(0.24, 1.4, -0.39), Vector3(0.2, 1.57, -0.43)], [0.04, 0.03], SKIN)
			continue
		var bend := Vector3(s * 0.23, 0.73, -0.17)
		var wrist := Vector3(s * 0.04, 0.93, -0.35)
		_limb(st, o, [shoulder, bend], [0.075, 0.065], GOWN)
		_limb(st, o, [bend, wrist], [0.06, 0.075], GOWN)
		_sleeve(st, o, bend, wrist, s)
		_limb(st, o, [wrist, Vector3(s * 0.018, 1.09, -0.39)], [0.038, 0.022], SKIN)


## A long sleeve hanging open under the forearm: two leaves of cloth meeting at a point.
static func _sleeve(
	st: SurfaceTool, o: Transform3D, bend: Vector3, wrist: Vector3, s: float
) -> void:
	var a := bend.lerp(wrist, 0.1)
	var tip := bend.lerp(wrist, 0.75) + Vector3(s * 0.05, -0.42, 0.03)
	var back := bend.lerp(wrist, 0.3) + Vector3(s * 0.05, -0.24, 0.05)
	for side: float in [-1.0, 1.0]:
		var w := Vector3(side * 0.06, 0.0, 0.0)
		var out := o.basis * w
		KIT.tri(st, o * (a + w), o * (wrist + w), o * tip, GOWN, out)
		KIT.tri(st, o * (a + w), o * tip, o * back, GOWN, out)
	var rim := Vector3(0.06, 0.0, 0.0)
	KIT.tri(st, o * (wrist - rim), o * (wrist + rim), o * tip, VEIL, o.basis * Vector3.FORWARD)
	KIT.tri(st, o * (a - rim), o * (a + rim), o * back, GOWN, o.basis * Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		KIT.tri(st, o * (a + rim * side), o * back, o * tip, GOWN, o.basis * Vector3(0, -1, 1))


## Sat back on his heels in a shaggy brat, hands on his thighs, chin on his chest.
static func _lord(st: SurfaceTool, o: Transform3D, rng: RandomNumberGenerator) -> void:
	var lean := rng.randf_range(-0.04, 0.04)
	var brat := [
		[0.24, 0.0, 0.47, 0.45, 0.0],
		[0.2, 0.12, 0.4, 0.38, 0.0],
		[0.14, 0.34, 0.27, 0.31, 0.0],
		[0.06, 0.6, 0.2, 0.275, 0.0],
		[0.0, 0.79, 0.175, 0.26, 0.0],
		[-0.04, 0.89, 0.12, 0.2, 0.0],
		[-0.07, 0.96, 0.06, 0.075, 0.0],
	]
	_loft(st, o, brat, lean, 0.13, rng.randf() * TAU, GOWN)
	for k in range(11):  # the thick fringed collar
		var a := lerpf(-0.35, PI + 0.35, k / 10.0)
		var at := Vector3(lean + cos(a) * 0.19, 0.88 + 0.02 * (k % 2), -0.04 + sin(a) * 0.13)
		_limb(st, o, [at + Vector3(0, 0.05, 0), at * Vector3(1.12, 0.9, 1.0)], [0.06, 0.035], VEIL)
	var head := Vector3(lean, 1.09, -0.14)
	_head(st, o, head, -0.6)
	var hair := [
		[head.z + 0.09, 0.97, 0.075, 0.125, 0.0],
		[head.z + 0.075, 1.09, 0.09, 0.122, 0.0],
		[head.z + 0.055, 1.19, 0.08, 0.095, 0.0],
		[head.z + 0.02, 1.23, 0.035, 0.04, 0.0],
	]
	_loft(st, o, hair, lean, 0.08, 1.0, GOWN)
	if rng.randf() < 0.5:  # a lord's thin circlet
		for k in range(10):
			var a := TAU * k / 10.0
			var c := head + Vector3(cos(a) * 0.125, 0.045, 0.045 + sin(a) * 0.11)
			_limb(st, o, [c, c + Vector3(0, 0.06, 0)], [0.022, 0.012], SKIN)
	for s: float in [-1.0, 1.0]:
		var knee := Vector3(s * 0.17, 0.14, -0.4)
		_limb(st, o, [Vector3(s * 0.12, 0.27, 0.06), knee], [0.16, 0.115], GOWN)
		var elbow := Vector3(s * 0.31, 0.53, -0.08)
		_limb(st, o, [Vector3(s * 0.23, 0.8, -0.03), elbow], [0.085, 0.07], GOWN)
		_limb(st, o, [elbow, Vector3(s * 0.18, 0.32, -0.3)], [0.075, 0.05], GOWN)
		_limb(
			st,
			o,
			[Vector3(s * 0.18, 0.32, -0.29), Vector3(s * 0.15, 0.26, -0.42)],
			[0.045, 0.03],
			SKIN
		)


## Thrown down with the forehead on the flags and both arms out toward the Heart.
static func _bowed(st: SurfaceTool, o: Transform3D, rng: RandomNumberGenerator) -> void:
	var skirt := [
		[0.34, 0.0, 0.55, 0.42, 0.0], [0.3, 0.12, 0.42, 0.33, 0.0], [0.26, 0.28, 0.27, 0.25, 0.0]
	]
	_loft(st, o, skirt, 0.0, 0.15, rng.randf() * TAU, GOWN)
	# The back, from the haunches down to the neck: each ring stands across the spine.
	var back := [
		[0.52, 0.26, 0.1, 0.13, -1.5],
		[0.4, 0.34, 0.19, 0.23, -1.4],
		[0.18, 0.4, 0.19, 0.225, -1.62],
		[-0.06, 0.35, 0.15, 0.185, -1.85],
		[-0.28, 0.26, 0.125, 0.205, -1.95],
		[-0.41, 0.19, 0.085, 0.15, -1.95],
		[-0.48, 0.16, 0.05, 0.06, -1.95],
	]
	_loft(st, o, back, 0.0, 0.05, rng.randf() * TAU, GOWN)
	_head(st, o, Vector3(0, 0.13, -0.57), -1.5)
	_limb(st, o, [Vector3(0, 0.2, -0.45), Vector3(0, 0.23, -0.6)], [0.1, 0.105], VEIL)
	_limb(st, o, [Vector3(0, 0.23, -0.6), Vector3(0, 0.12, -0.7)], [0.105, 0.06], VEIL)
	for s: float in [-1.0, 1.0]:
		var elbow := Vector3(s * 0.31, 0.07, -0.55)
		var wrist := Vector3(s * 0.15, 0.05, -0.83)
		_limb(st, o, [Vector3(s * 0.19, 0.24, -0.3), elbow], [0.085, 0.07], GOWN)
		_limb(st, o, [elbow, wrist], [0.075, 0.085], GOWN)
		_limb(st, o, [wrist, Vector3(s * 0.08, 0.03, -0.98)], [0.045, 0.03], SKIN)


static func _head(st: SurfaceTool, o: Transform3D, at: Vector3, nod: float) -> void:
	var face := o * Transform3D(Basis(Vector3.RIGHT, nod), at)
	var rings := [
		[-0.03, -0.12, 0.035, 0.03, 0.0],
		[-0.015, -0.07, 0.075, 0.062, 0.0],
		[0.0, 0.0, 0.1, 0.082, 0.0],
		[0.005, 0.07, 0.095, 0.078, 0.0],
		[0.01, 0.12, 0.05, 0.045, 0.0],
	]
	_loft(st, face, rings, 0.0, 0.0, 0.0, SKIN)


## Glass over a stack of ovals [back, height, half depth, half width, pitch], flat
## faced as it broke, with `fold` pleats that open toward the first ring.
static func _loft(
	st: SurfaceTool,
	o: Transform3D,
	rings: Array,
	side: float,
	fold: float,
	phase: float,
	col: Color
) -> void:
	var last: Array[Vector3] = []
	var mid := Vector3.ZERO
	for i in range(rings.size()):
		var q: Array = rings[i]
		var c := Vector3(side * float(i) / rings.size(), q[1], q[0])
		var turn := Basis(Vector3.RIGHT, q[4])
		var loose := fold * pow(1.0 - float(i) / rings.size(), 1.5)
		var ring: Array[Vector3] = []
		for k in range(SIDES):
			var a := TAU * k / SIDES
			var w := 1.0 + loose * (sin(a * 5.0 + phase) + 0.5 * sin(a * 3.0 - phase))
			ring.append(o * (c + turn * Vector3(cos(a) * q[3] * w, 0.0, sin(a) * q[2] * w)))
		if i > 0:
			for k in range(SIDES):
				var n := (k + 1) % SIDES
				var out := (last[k] + ring[n]) * 0.5 - (mid + o * c) * 0.5
				KIT.tri(st, last[k], last[n], ring[n], col, out)
				KIT.tri(st, last[k], ring[n], ring[k], col, out)
		last = ring
		mid = o * c
	for k in range(SIDES):
		KIT.tri(
			st,
			last[k],
			last[(k + 1) % SIDES],
			mid,
			col,
			mid - o * Vector3(side, rings[0][1], rings[0][0])
		)


## A round limb from one point to the next, closed at its far end.
static func _limb(st: SurfaceTool, o: Transform3D, pts: Array, radii: Array, col: Color) -> void:
	var a: Vector3 = o * pts[0]
	var c: Vector3 = o * pts[1]
	var along := (c - a).normalized()
	var s1 := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := along.cross(s1)
	var size := o.basis.get_scale().x
	for k in range(6):
		var d0 := s1 * cos(TAU * k / 6.0) + s2 * sin(TAU * k / 6.0)
		var d1 := s1 * cos(TAU * (k + 1) / 6.0) + s2 * sin(TAU * (k + 1) / 6.0)
		var r0: float = radii[0] * size
		var r1: float = radii[1] * size
		KIT.quad(st, a + d0 * r0, a + d1 * r0, c + d1 * r1, c + d0 * r1, col, d0 + d1)
		KIT.tri(st, c + d0 * r1, c + d1 * r1, c + along * r1 * 0.5, col, along)
