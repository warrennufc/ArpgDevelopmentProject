extends RefCounted
## The six copper pot stills of the Solasi's still yard (World & Levels tool, not shipped),
## each with its own end: one proud, one burst along its seam, one black with soot, one
## slid off its hearth, one dented dull, one that lost its head. They are cover in a fight,
## so a shape must read from above at 42 pixels a metre. Still-house, wheel, retorts and
## bridges are in solasi_stillhouse.gd, which builds on the helpers here. Matched to the
## still in docs/art/inspiration/2026-12-26-act4-solasi-quarter and the alembic in
## reference/act4-rathsolas.md. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const SHAPES := preload("res://tools/world/levels/solasi_shapes.gd")
const COPPER := Color(0.46, 0.195, 0.082, 0.0)
const COPPER_WORN := Color(1.0, 0.5, 0.2, 0.0)
const COPPER_SOOT := Color(0.12, 0.08, 0.066, 0.0)
const COPPER_DULL := Color(0.36, 0.25, 0.17, 0.0)
const HOLLOW := Color(0.045, 0.03, 0.026, 0.0)
const OAK := Color(0.27, 0.185, 0.115, 0.0)
const IRON := Color(0.12, 0.108, 0.1, 0.0)
const IRON_WORN := Color(0.33, 0.28, 0.24, 0.0)
const BRICK := Color(0.4, 0.27, 0.2, 0.21)
const BRICK_TOP := Color(0.55, 0.42, 0.33, 0.21)
const ASH := Color(0.36, 0.33, 0.3, 0.0)
## Toward the game camera, and its left: where the dusk light comes from in the yard.
const TO_EYE := Vector3(0.58, 0.57, 0.58)
const LEFT := Vector3(-0.707, 0, 0.707)
const RIGHT := Vector3(0.707, 0, -0.707)
## Where a worn bulge mirrors that light to the camera.
const SHINE := Vector3(-0.14, 0.8, 0.58)
## A pot's outline from the hearth to its collar, and its head up to the neck.
const BELLY := [
	Vector2(0.7, 0.5),
	Vector2(0.9, 0.66),
	Vector2(1.0, 0.86),
	Vector2(1.03, 1.08),
	Vector2(0.98, 1.3),
	Vector2(0.84, 1.5),
	Vector2(0.62, 1.64),
	Vector2(0.44, 1.72),
]
const COLLAR := [Vector2(0.5, 1.72), Vector2(0.54, 1.77), Vector2(0.5, 1.83), Vector2(0.33, 1.86)]
const HEAD := [
	Vector2(0.33, 1.84),
	Vector2(0.47, 1.98),
	Vector2(0.52, 2.13),
	Vector2(0.45, 2.3),
	Vector2(0.3, 2.43),
	Vector2(0.23, 2.52),
]

var works: RefCounted
var st: SurfaceTool
var rng: RandomNumberGenerator


func _init(builder: RefCounted) -> void:
	works = builder
	st = builder.st
	rng = builder.rng


func still(i: int) -> void:
	match i % 6:
		0:
			_proud()
		1:
			_burst()
		2:
			_sooty()
		3:
			_toppled()
		4:
			_dented()
		_:
			_headless()


# --- the six ------------------------------------------------------------------


func _proud() -> void:
	## The one they kept polished: whole, its neck carried high into the worm tub.
	var pot := _pot_at(RIGHT)
	_hearth(pot, 1.12, 0.35)
	_pot(pot, COPPER, {})
	_swan_neck(pot, RIGHT, COPPER)
	_worm_tub(RIGHT * 1.2)


func _burst() -> void:
	## Boiled dry and split from foot to shoulder; the copper curled back like bark.
	var pot := _pot_at(LEFT)
	_hearth(pot, 1.12, 1.5)
	var torn := func(i: int, k: int) -> bool: return i > 0 and i < 6 and k in [2, 3]
	_pot(pot, COPPER, {"gone": torn, "hollow": true, "seam": -1.0})
	for edge in [[2, -1.0], [4, 1.0]]:
		# Both lips of the split roll outwards, furthest at the belly.
		var a: float = TAU * float(edge[0]) / 18.0
		var away: Vector3 = Vector3(-sin(a), 0, cos(a)) * float(edge[1])
		var far := 1.0 if edge[0] == 2 else 0.6
		var root := PackedVector3Array()
		var tips := PackedVector3Array()
		for i in range(1, 7):
			var wide := sin(PI * (i - 0.6) / 5.8)
			root.append(pot * _on(BELLY[i], a))
			var curl := (
				Vector3(cos(a), 0.1, sin(a)) * (0.06 + 0.3 * wide * far) + away * 0.14 * wide
			)
			tips.append(root[i - 1] + curl * rng.randf_range(0.45, 1.45) - away * 0.05)
		for i in range(5):
			_leaf(root[i], root[i + 1], tips[i + 1], tips[i])
	_swan_neck(pot, LEFT, COPPER)
	_worm_tub(LEFT * 1.2)


func _sooty() -> void:
	## Black to the collar from a chimney fire, patched once already.
	var dir := Vector3(1, 0, 0)
	var pot := _pot_at(dir)
	_hearth(pot, 1.12, 0.05)
	_pot(pot, COPPER_SOOT, {"seam": 1.75, "worn": Color(0.62, 0.36, 0.2, 0.0)})
	_patch(pot, 1.12, 2, COPPER_SOOT)
	_swan_neck(pot, dir, COPPER.lerp(COPPER_SOOT, 0.5))
	_worm_tub(dir * 1.2)


func _toppled() -> void:
	## Its hearth gave way: the pot slid off and hangs over, its neck dragging on the ground.
	var back := Transform3D(Basis(), RIGHT * 0.5 - TO_EYE * Vector3(0.3, 0, 0.3))
	_hearth(back, 0.8, 9.0, 2)
	for k in range(7):
		# The flue the pot was built against, snapped at the top.
		for sx: float in [-0.25, 0.25]:
			if k == 6 and sx > 0.0:
				continue
			var turn := Basis(Vector3.UP, PI * 0.25 + rng.randf_range(-0.05, 0.05))
			var at := RIGHT * (0.42 + sx) + Vector3(-0.6, 0.2 + k * 0.38, -0.6)
			var tone := rng.randf_range(0.8, 1.15)
			SHAPES.block(
				st,
				Transform3D(turn, at),
				Vector3(0.49 if k % 2 else 0.53, 0.36, 0.5),
				0.06,
				_dim(BRICK, tone),
				_dim(BRICK_TOP, tone)
			)
	var over := (LEFT + Vector3(0.18, 0, 0.18)).normalized()
	var lean := Basis(Vector3.UP.cross(over), 0.95)
	var pot := Transform3D(lean, over * -0.12 + Vector3(0, 1.0, 0))
	pot.origin -= lean * Vector3(0, 1.08, 0)
	# The head took the fall: flat on its upper side, stove in toward the yard.
	var dents := [
		[Vector3(0.9, 1.2, 0.5), 0.34, 0.45],
		[Vector3(0.3, 2.2, -0.35), 0.34, 0.3],
		[Vector3(0.4, 2.1, 0.3), 0.26, 0.24],
		[Vector3(-0.1, 2.35, 0.4), 0.2, 0.22],
	]
	_pot(pot, COPPER, {"dents": dents, "sole": true})
	_disc(pot, 2.5, 0.2, HOLLOW, 9)
	for k in range(5):
		# Where the neck tore off, and the neck itself in two pieces on the ground.
		var a := TAU * (k + rng.randf_range(0.0, 0.5)) / 5.0
		var p := pot * _on(Vector2(0.23, 2.47), a)
		var q := pot * _on(Vector2(0.23, 2.47), a + 0.9)
		var tip := pot * _on(Vector2(0.3, 2.5 + rng.randf_range(0.06, 0.2)), a + 0.45)
		_leaf(p, q, tip, tip.lerp(p, 0.2))
	_broken_pipe(over * 1.1 + RIGHT * 0.05 + Vector3(0.2, 0, 0.2), Vector3(0.9, 0, 0.45), 0.72)
	_broken_pipe(over * 1.2 - Vector3(0.45, 0, 0.3), Vector3(-0.35, 0, 0.9), 0.4)
	for k in range(7):
		var a := rng.randf_range(0.2, 2.2)
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.9, 1.25) + Vector3.UP * 0.1
		_loose_brick(p, 0.34)


## A length of crushed neck lying at `p` along `way`, open and dark at its near end.
func _broken_pipe(p: Vector3, way: Vector3, long: float) -> void:
	var fwd := way.normalized()
	var bow := fwd.cross(Vector3.UP) * 0.12
	var line := PackedVector3Array()
	for t: float in [-0.5, -0.1, 0.2, 0.5]:
		line.append(p + fwd * t * long + bow * (1.0 - 4.0 * t * t) + Vector3.UP * 0.13)
	_pipe(line, PackedFloat32Array([0.17, 0.15, 0.1, 0.16]), COPPER_DULL)
	_disc(Transform3D(Basis(Quaternion(Vector3.UP, fwd)), line[3]), 0.0, 0.14, HOLLOW, 8)


func _dented() -> void:
	## Dull brown with age; something fell against it and its tub burst.
	var dir := Vector3(0, 0, 1)
	var pot := _pot_at(dir)
	_hearth(pot, 1.12, 1.35)
	var dents := [
		[Vector3(0.85, 1.25, 0.5), 0.36, 0.42],
		[Vector3(0.1, 1.0, 1.0), 0.18, 0.3],
		[Vector3(0.45, 2.15, 0.2), 0.2, 0.22],
	]
	_pot(pot, COPPER_DULL, {"dents": dents, "worn": Color(0.78, 0.55, 0.36, 0.0)})
	_patch(pot, 1.0, 0, COPPER_DULL)
	var neck := PackedVector3Array()
	for p: Vector2 in [
		Vector2(0, 2.45),
		Vector2(0.1, 2.66),
		Vector2(0.36, 2.74),
		Vector2(0.62, 2.55),
		Vector2(0.72, 2.2),
		Vector2(0.9, 1.95)
	]:
		neck.append(pot.origin + dir * p.x + Vector3.UP * p.y)
	_pipe(neck, PackedFloat32Array([0.23, 0.21, 0.19, 0.14, 0.17, 0.16]), COPPER_DULL)
	_hoop_round(neck[5], Vector3(0.18, -0.25, 0), 0.2, COPPER_WORN)
	# The tub's foot still stands; the staves fell open like a flower.
	var at := dir * 1.15
	_staves(Transform3D(Basis(), at), 0.36, 0.38, 0.3)
	for k in range(7):
		var a := 0.3 + k * 0.62
		var out := Vector3(cos(a), 0, sin(a))
		var far := 0.58 if out.dot(dir) > 0.3 else 0.7
		KIT.beam(
			st,
			at + out * 0.3 + Vector3.UP * 0.1,
			at + out * far + Vector3.UP * rng.randf_range(0.12, 0.6),
			0.13,
			_dim(OAK, rng.randf_range(0.7, 1.15))
		)


func _headless() -> void:
	## The head blew off and lies by the hearth; the stirring pole still stands in the mash.
	var dir := Vector3(1, 0, 0)
	var pot := _pot_at(dir)
	_hearth(pot, 1.12, 0.1)
	# It stands in the full light of a fire, where clean copper would glow like a prize.
	var burnt := Color(0.15, 0.1, 0.075, 0.0)
	var rubbed := Color(0.36, 0.25, 0.17, 0.0)
	var stove := [[Vector3(0.75, 1.3, 0.65), 0.22, 0.4]]
	_pot(pot, burnt, {"head": false, "seam": 0.2, "worn": rubbed, "dents": stove})
	var mouth := [Vector2(0.44, 1.86), Vector2(0.4, 1.7), Vector2(0.46, 1.5)]
	_hull(pot, mouth, 16, HOLLOW, {"inward": true, "flat": true})
	_disc(pot, 1.62, 0.46, Color(0.1, 0.075, 0.06, 0.0), 12)
	var pole := pot * Vector3(0.1, 1.6, 0.05)
	KIT.beam(st, pole, pot * Vector3(-0.42, 2.75, 0.3), 0.1, OAK)
	KIT.beam(st, pot * Vector3(-0.56, 2.62, 0.1), pot * Vector3(-0.26, 2.72, 0.5), 0.09, OAK)
	# The head lies crushed half flat, its torn skirt gaping at the yard.
	var tip := Basis(Quaternion(Vector3.UP, Vector3(-0.9, 0.22, 0.05).normalized()))
	var head := Transform3D(tip.scaled(Vector3(1.0, 0.74, 1.0)), Vector3(0.9, 0.33, 0.8))
	head.origin -= head.basis * Vector3(0, 2.1, 0)
	var crushed := [
		[head.affine_inverse() * Vector3(0.9, 0.7, 0.85), 0.3, 0.26],
		[head.affine_inverse() * Vector3(0.75, 0.4, 1.25), 0.2, 0.2],
	]
	var ripped := func(i: int, k: int) -> bool: return i == 0 and k % 3 == 0
	_hull(head, HEAD, 12, burnt, {"worn": rubbed, "dents": crushed, "gone": ripped, "hollow": true})
	_disc(head, 2.5, 0.22, HOLLOW, 8)
	_worm_tub(Vector3(0.95, 0, -0.75), 0.34)


# --- parts of a still ---------------------------------------------------------


## The pot stands a little away from its tub, so both stay inside the collider.
func _pot_at(dir: Vector3) -> Transform3D:
	return Transform3D(Basis(), dir * -0.25)


## A round hearth of laid brick-stones with an iron ash door at angle `door` (radians,
## 0 is plan south; PI / 4 faces the camera). Only the side the camera sees is laid.
func _hearth(at: Transform3D, r: float, door: float, courses := 3) -> void:
	KIT.prism(st, at, Vector3(0, -0.2, 0), r - 0.1, r - 0.14, 0.75, 12, HOLLOW, HOLLOW)
	var tall := 0.22
	for c in range(courses):
		for arc in [[PI * 0.25 - 2.0, door - 0.26], [door + 0.26, PI * 0.25 + 2.0]]:
			var from: float = arc[0]
			var to: float = minf(arc[1], PI * 0.25 + 2.0)
			if door > 6.0:
				to = PI * 0.25 + 2.0
			if to - from < 0.2 or c == 2 and door > 6.0:
				continue
			var ring := {"r": r + 0.03 * (2 - c), "deep": 0.34, "tall": tall, "y": c * tall - 0.02}
			ring.merge({"from": from, "to": to, "length": 0.5})
			SHAPES.ring_course(st, at, rng, ring, BRICK, BRICK_TOP)
	if door > 6.0:
		return
	var face := at * Transform3D(Basis(Vector3.UP, door), Vector3(sin(door), 0, cos(door)) * r)
	SHAPES.block(
		st,
		face * Transform3D(Basis(), Vector3(0, 0.55, -0.12)),
		Vector3(0.78, 0.2, 0.36),
		0.05,
		BRICK,
		BRICK_TOP
	)
	KIT.box(st, face, Vector3(0, 0.22, -0.14), Vector3(0.52, 0.46, 0.04), HOLLOW)
	# The door hangs open, and cold ash has run out of it.
	var leaf := face * Transform3D(Basis(Vector3.UP, 0.9), Vector3(-0.25, 0.24, 0.05))
	KIT.box(st, leaf, Vector3(0.2, 0, 0), Vector3(0.42, 0.4, 0.05), IRON)
	KIT.box(st, leaf, Vector3(0.2, 0.2, 0.0), Vector3(0.44, 0.05, 0.08), IRON_WORN)
	KIT.rock(st, face * Vector3(0.05, 0.02, 0.02), Vector3(0.3, 0.12, 0.2), ASH, rng)


## Belly, collar, girdle and head. `how`: dents, gone, hollow, worn, seam (angle), sole,
## and false for "head" where it was lost.
func _pot(at: Transform3D, col: Color, how: Dictionary) -> void:
	var worn: Color = how.get("worn", COPPER_WORN)
	var look := how.duplicate()
	look["worn"] = worn
	look["hammered"] = 0.1
	_hull(at, BELLY, 18, col, look)
	if how.get("sole", false):
		_disc(at, 0.52, 0.72, COPPER_SOOT, 14, -1.0)
	_hull(at, COLLAR, 16, col.lerp(worn, 0.55), {"worn": worn})
	if how.get("head", true):
		look.erase("gone")
		_hull(at, HEAD, 14, col, look)
	# A riveted girdle round the widest part, and one upright seam.
	if not how.has("gone"):
		var girdle := [Vector2(1.04, 1.1), Vector2(1.06, 1.13), Vector2(1.03, 1.25)]
		var band := {"worn": worn, "dents": how.get("dents", [])}
		_hull(at, girdle, 18, col.lerp(worn, 0.3), band)
		for k in range(18):
			var a := TAU * (k + 0.5) / 18.0
			if Vector3(cos(a), 0.3, sin(a)).dot(TO_EYE) > 0.0:
				_rivet(at, _pushed(_on(Vector2(1.03, 1.18), a), band["dents"]), worn)
	var seam: float = how.get("seam", PI * 0.25)
	var last := at * _on(BELLY[0], seam)
	for i in range(BELLY.size() - 1):
		var mid: Vector2 = BELLY[i].lerp(BELLY[i + 1], 0.5)
		var next := at * _pushed(_on(BELLY[i + 1], seam), how.get("dents", []))
		var side := at.basis * Vector3(-sin(seam), 0, cos(seam)) * 0.07
		var out := at.basis * Vector3(cos(seam), 0.3, sin(seam))
		var lift := out.normalized() * 0.03
		var tone := _painted(col.lerp(worn, 0.25), worn, out.normalized())
		KIT.quad(
			st,
			last - side + lift,
			last + side + lift,
			next + side + lift,
			next - side + lift,
			tone,
			out
		)
		_rivet(at, _pushed(_on(mid + Vector2(0.03, 0), seam), how.get("dents", [])), worn)
		last = next


## The neck climbs, turns over like a swan's and dives into the tub.
func _swan_neck(at: Transform3D, dir: Vector3, col: Color) -> void:
	var line := PackedVector3Array()
	for p: Vector2 in [
		Vector2(0.0, 2.46),
		Vector2(0.05, 2.64),
		Vector2(0.24, 2.8),
		Vector2(0.52, 2.85),
		Vector2(0.84, 2.76),
		Vector2(1.12, 2.5),
		Vector2(1.3, 2.1),
		Vector2(1.4, 1.6),
		Vector2(1.45, 0.9)
	]:
		line.append(at.origin + dir * p.x + Vector3.UP * p.y)
	_pipe(line, PackedFloat32Array([0.24, 0.23, 0.22, 0.2, 0.18, 0.16, 0.14, 0.13, 0.12]), col)
	for k in [3, 6]:
		_hoop_round(
			line[k], line[k + 1] - line[k - 1], 0.25 - 0.014 * k, col.lerp(COPPER_WORN, 0.6)
		)


func _worm_tub(at: Vector3, r := 0.42) -> void:
	_staves(Transform3D(Basis(), at), r, r + 0.05, 1.15)


## An oak tub: every stave its own tone, two iron hoops, black water inside.
func _staves(at: Transform3D, r0: float, r1: float, h: float) -> void:
	var sides := 12
	for k in range(sides):
		var a := _on(Vector2(1, 0), TAU * k / sides)
		var c := _on(Vector2(1, 0), TAU * (k + 1) / sides)
		var out := (a + c).normalized()
		var tall := Vector3.UP * (h + rng.randf_range(-0.05, 0.05))
		var tone := _dim(OAK, rng.randf_range(0.65, 1.15))
		if out.dot(TO_EYE) > -0.2:
			KIT.quad(
				st,
				at * (a * r0),
				at * (c * r0),
				at * (c * r1 + tall),
				at * (a * r1 + tall),
				tone,
				out
			)
		else:
			KIT.quad(
				st,
				at * (a * (r1 - 0.06) + tall * 0.7),
				at * (c * (r1 - 0.06) + tall * 0.7),
				at * (c * (r1 - 0.06) + tall),
				at * (a * (r1 - 0.06) + tall),
				_dim(tone, 0.5),
				-out
			)
		var rim := _dim(OAK, 1.55)
		KIT.quad(
			st,
			at * (a * r1 + tall),
			at * (c * r1 + tall),
			at * (c * (r1 - 0.07) + tall),
			at * (a * (r1 - 0.07) + tall),
			rim,
			Vector3.UP
		)
	_disc(at, h * 0.86, r1 - 0.06, Color(0.05, 0.055, 0.065, 0.0), sides)
	for y: float in [0.2, 0.75]:
		var r := lerpf(r0, r1, y) + 0.02
		var hoop := [Vector2(r, h * y), Vector2(r, h * y + 0.08), Vector2(r - 0.04, h * y + 0.09)]
		_hull(at, hoop, sides, IRON, {"worn": IRON_WORN})


## A square of copper riveted over an old wound, round the belly's side number `k`.
func _patch(at: Transform3D, y: float, k: int, col: Color) -> void:
	var a0 := TAU * (k - 0.2) / 18.0
	var a1 := TAU * (k + 1.3) / 18.0
	var out := _on(Vector2(1, 0.15), (a0 + a1) * 0.5).normalized()
	var lo := Vector2(1.07, y - 0.22)
	var hi := Vector2(1.03, y + 0.24)
	var tone := col.lerp(COPPER, 0.65)
	KIT.quad(st, at * _on(lo, a0), at * _on(lo, a1), at * _on(hi, a1), at * _on(hi, a0), tone, out)
	for q in [[lo, a0], [lo, a1], [hi, a0], [hi, a1]]:
		_rivet(at, _on(q[0], lerpf(q[1], (a0 + a1) * 0.5, 0.2)), COPPER.lerp(COPPER_WORN, 0.4))


func _rivet(at: Transform3D, p: Vector3, col: Color) -> void:
	var out := Vector3(p.x, 0.25, p.z).normalized()
	var turn := Basis(Quaternion(Vector3.UP, out))
	KIT.cone(st, at * Transform3D(turn, p), Vector3.ZERO, 0.05, 0.05, 4, col)


## One torn tongue of copper, dark outside and bright where it ripped.
func _leaf(a: Vector3, b: Vector3, c: Vector3, e: Vector3) -> void:
	var out := (b - a).cross(c - a).normalized()
	out = out if out.dot(TO_EYE) > 0.0 else -out
	KIT.quad(st, a, b, c, e, COPPER.lerp(COPPER_WORN, 0.45), out)
	KIT.quad(st, a, b, c, e, COPPER_SOOT, -out)
	KIT.beam(st, e, c, 0.05, COPPER_WORN)


func _loose_brick(p: Vector3, size: float) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	turn = turn * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
	var tone := rng.randf_range(0.75, 1.1)
	var box := Vector3(size, size * 0.6, size * 0.7)
	SHAPES.block(
		st, Transform3D(turn, p), box, size * 0.1, _dim(BRICK, tone), _dim(BRICK_TOP, tone)
	)


# --- helpers both files use -----------------------------------------------------


## A beaten or thrown form round the local Y axis. Like SHAPES.lathe, but it can be dented
## and torn, and wears the painted shine that plain lit vertex colour never gives: see
## _painted. `how`: worn (Color), dents [[point, depth, width]], gone (Callable(row, side)),
## hollow (draw the inside too), inward (draw only the inside), hammered (0 to 1), flat.
func _hull(at: Transform3D, prof: Array, sides: int, col: Color, how := {}) -> void:
	var worn: Color = how.get("worn", col)
	var dents: Array = how.get("dents", [])
	var gone: Callable = how.get("gone", Callable())
	var beaten: float = how.get("hammered", 0.0)
	var pts := []
	for p: Vector2 in prof:
		var ring := []
		for k in range(sides):
			ring.append(at * _pushed(_on(p, TAU * k / sides), dents))
		pts.append(ring)
	var flat := []
	for i in range(prof.size() - 1):
		var ring := []
		for k in range(sides):
			var m := (k + 1) % sides
			var up: Vector3 = (pts[i + 1][k] + pts[i + 1][m]) - (pts[i][k] + pts[i][m])
			var on: Vector3 = (pts[i][m] + pts[i + 1][m]) - (pts[i][k] + pts[i + 1][k])
			ring.append(up.cross(on).normalized())
		flat.append(ring)
	var dice: Array[float] = []
	for k in range(sides * prof.size()):
		dice.append(rng.randf_range(-beaten, beaten))
	for i in range(prof.size() - 1):
		for k in range(sides):
			if gone.is_valid() and gone.call(i, k):
				continue
			var m := (k + 1) % sides
			var own: Vector3 = flat[i][k]
			var face := []
			for c in [[i, k], [i, m], [i + 1, m], [i + 1, k]]:
				var n := Vector3.ZERO
				for side: Vector2i in [
					Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 0)
				]:
					var row: int = c[0] + side.x
					if row < 0 or row >= flat.size():
						continue
					var near: Vector3 = flat[row][(c[1] + side.y + sides) % sides]
					if near.dot(own) > 0.62:  # a rolled lip stays a lip
						n += near
				n = n.normalized()
				var knock := dice[c[0] * sides + c[1]]
				var tone := _painted(_dim(col, 1.0 + knock * 1.6), worn, n)
				face.append([pts[c[0]][c[1]], n, tone])
			if not how.get("inward", false):
				_face(face, 1.0)
			if how.get("hollow", false) or how.get("inward", false):
				for v: Array in face:
					v[2] = HOLLOW if how.get("flat", false) else HOLLOW.lerp(col, 0.25)
				_face(face, -1.0)


func _face(c: Array, turn: float) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = c[t[0]][0]
		var n: Vector3 = ((c[t[1]][0] as Vector3) - a).cross((c[t[2]][0] as Vector3) - a)
		if n.length_squared() < 1e-12:
			continue
		# Godot's front faces wind clockwise as seen from the front.
		var facing := n.dot((c[t[0]][1] + c[t[1]][1] + c[t[2]][1]) * turn) > 0.0
		for i: int in [t[0], t[2], t[1]] if facing else t:
			st.set_normal((c[i][1] as Vector3) * turn)
			st.set_color(c[i][2])
			st.add_vertex(c[i][0])


## A pipe of beaten copper: SHAPES.tube with the painted shine.
func _pipe(line: PackedVector3Array, radii: PackedFloat32Array, col: Color, sides := 9) -> void:
	var rings := []
	var side := Vector3.ZERO
	for i in range(line.size()):
		var fwd := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = fwd.cross(Vector3.RIGHT if absf(fwd.x) < 0.8 else Vector3.BACK)
		side = (side - fwd * side.dot(fwd)).normalized()
		var up := side.cross(fwd)
		var ring := []
		for k in range(sides):
			var out := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append([line[i] + out * radii[i], out, _painted(col, COPPER_WORN, out)])
		rings.append(ring)
	for i in range(line.size() - 1):
		for k in range(sides):
			var m := (k + 1) % sides
			_face([rings[i][k], rings[i][m], rings[i + 1][m], rings[i + 1][k]], 1.0)


## A raised band round a pipe at `p` that runs along `fwd`.
func _hoop_round(p: Vector3, fwd: Vector3, r: float, col: Color) -> void:
	var turn := Basis(Quaternion(Vector3.UP, fwd.normalized()))
	var band := [
		Vector2(r - 0.05, -0.06), Vector2(r, -0.04), Vector2(r, 0.04), Vector2(r - 0.05, 0.06)
	]
	_hull(Transform3D(turn, p), band, 9, col)


func _disc(at: Transform3D, y: float, r: float, col: Color, sides: int, up := 1.0) -> void:
	var c := at * Vector3(0, y, 0)
	for k in range(sides):
		var p := at * _on(Vector2(r, y), TAU * k / sides)
		var q := at * _on(Vector2(r, y), TAU * (k + 1) / sides)
		KIT.tri(st, c, p, q, col, at.basis * Vector3.UP * up)


## The world shader has no polish, so the shine of worn metal and glaze is painted on, as
## on a figurine: a soft streak where a bulge mirrors the dusk, a warm line down its left.
func _painted(col: Color, worn: Color, n: Vector3) -> Color:
	var streak := pow(maxf(n.dot(SHINE), 0.0), 6.0) * 0.72
	var edge := smoothstep(0.6, 0.95, n.dot(LEFT)) * 0.9
	var shade := clampf(0.86 + 0.34 * n.y, 0.6, 1.1)
	var out := _dim(col, shade).lerp(worn, clampf(streak + edge, 0.0, 0.92))
	return Color(out.r, out.g, out.b, col.a)


static func _dim(c: Color, t: float) -> Color:
	return Color(c.r * t, c.g * t, c.b * t, c.a)


## A point at (radius, height) turned to `angle` round the Y axis.
static func _on(p: Vector2, angle: float) -> Vector3:
	return Vector3(cos(angle) * p.x, p.y, sin(angle) * p.x)


static func _pushed(p: Vector3, dents: Array) -> Vector3:
	for q: Array in dents:
		var near: float = p.distance_squared_to(q[0]) / (q[2] * q[2])
		p -= Vector3(p.x, 0, p.z).normalized() * (q[1] * exp(-near))
	return p
