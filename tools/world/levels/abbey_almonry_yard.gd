extends "res://tools/world/levels/abbey_graves.gd"
## The alms court's people and leavings (World & Levels tool, not shipped): the dead who
## still sit in the queue, the hurdles and ropes that kept it, the carts they slept under.
## The almonry itself is in abbey_almonry.gd. Places: layouts/abbey_almonry.py.
##
## References: the wattle hurdles and slide-cars (wheelless sledges) of Irish farms about
## 1500, hooded mourners on tomb chests. General form only. Original work.

const ALMS_WOOL := [Color(0.37, 0.335, 0.27), Color(0.2, 0.14, 0.095), Color(0.15, 0.14, 0.135)]
const ALMS_DEAL := Color(0.3, 0.26, 0.21, 0.0)
const ALMS_HURDLE := Color(0.25, 0.2, 0.145, 0.0)
const ALMS_BLANKET := Color(0.17, 0.085, 0.065, 0.0)
## Someone sitting under a cloth, feet to chin: height, how far forward its middle is,
## half width, half depth. The back is at z = 0, the knees look along +z.
const ALMS_SITTER := [
	[-0.1, 0.46, 0.46, 0.62],
	[0.1, 0.44, 0.37, 0.52],
	[0.34, 0.42, 0.33, 0.44],
	[0.5, 0.4, 0.3, 0.37],
	[0.58, 0.27, 0.3, 0.27],
	[0.78, 0.2, 0.3, 0.19],
	[0.89, 0.24, 0.24, 0.17],
	[0.94, 0.28, 0.15, 0.15],
	[0.99, 0.28, 0.16, 0.17],
	[1.1, 0.27, 0.165, 0.18],
	[1.21, 0.24, 0.13, 0.14],
	[1.28, 0.2, 0.05, 0.06]
]


## A plan point in the frame of the piece being built.
func alms_at(x: float, y: float) -> Vector2:
	return Vector2(x - xf.origin.x, -y - xf.origin.z)


## Looking south at 0, east at 90.
static func alms_turn(degrees: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(degrees))


func alms_sitters(people: Array) -> void:
	for q: Array in people:
		var p := alms_at(q[0], q[1])
		var turn := alms_turn(q[2]) * Basis(Vector3.BACK, float(q[3]))
		var t := Transform3D(
			turn.scaled(Vector3.ONE * rng.randf_range(1.06, 1.26)), on_ground(p.x, p.y)
		)
		_alms_sitter(t, vary(ALMS_WOOL[int(q[4])], 0.1))


func _alms_sitter(t: Transform3D, tone: Color) -> void:
	tone.a = 0.0
	var sides := 12
	var phase := rng.randf() * TAU
	var bowed := rng.randf_range(0.04, 0.17)
	var rings := []
	for q: Array in ALMS_SITTER:
		var ring := []
		var up: float = q[0]
		var loose := 0.1 * smoothstep(0.95, 0.3, up)
		for k in range(sides + 1):
			var a := TAU * (k % sides) / sides
			var fold := 1.0 + loose * sin((k % sides) * 2.6 + phase)
			# Two knees push the cloth up in front.
			var knees := 0.07 * maxf(sin(a), 0.0) * absf(cos(a)) * smoothstep(0.1, 0.5, up)
			var head := smoothstep(0.84, 1.0, up)
			var p := Vector3(cos(a) * q[2] * fold, up, q[1] + sin(a) * q[3] * fold)
			p.y += knees * (1.0 - head) * 2.0 - head * bowed
			p.z += head * bowed * 1.6
			ring.append(t * p)
		rings.append(ring)
	for i in range(rings.size() - 1):
		var hub: Vector3 = t * Vector3(0, ALMS_SITTER[i][0], ALMS_SITTER[i][1])
		for k in range(sides):
			var a: Vector3 = rings[i][k]
			var c: Vector3 = rings[i + 1][k + 1]
			var high: float = ALMS_SITTER[i][0]
			var col := dim(
				tone, rng.randf_range(0.9, 1.08) * lerpf(0.6, 1.1, clampf(high, 0.0, 1.0))
			)
			KIT.quad(st, a, rings[i][k + 1], c, rings[i + 1][k], col, (a + c) * 0.5 - hub)
	# Cords round the breast and the throat: laid out for burial, and sat up again.
	for q: Array in [[0.7, 0.315, 0.24, 0.23], [0.93, 0.145, 0.15, 0.24 + bowed * 0.6]]:
		for k in range(10):
			var a := TAU * k / 10.0
			var c := TAU * (k + 1) / 10.0
			var p := t * Vector3(cos(a) * q[1], q[0], q[3] + sin(a) * q[2])
			KIT.beam(
				st, p, t * Vector3(cos(c) * q[1], q[0], q[3] + sin(c) * q[2]), 0.04, dim(ROPE, 0.6)
			)
	# The hood's mouth, and the bowl still held out.
	var brow := Vector3(0, 0.99 - bowed, 0.38 + bowed * 1.6)
	var mouth := t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + bowed * 2.0), brow)
	mouth = mouth * Transform3D(Basis().scaled(Vector3(0.8, 1.0, 1.15)), Vector3.ZERO)
	KIT.prism(st, mouth, Vector3.ZERO, 0.1, 0.095, 0.085, 9, DARK, DARK)
	if rng.randf() < 0.65:
		alms_bowl(t * Vector3(rng.randf_range(-0.1, 0.1), 0.56, 0.68), 0.0)
	else:
		alms_bowl(t * Vector3(rng.randf_range(-0.3, 0.3), 0.03, 1.12), 0.0)


func alms_bowl(at: Vector3, tipped: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, tipped), at)
	KIT.prism(st, t, Vector3.ZERO, 0.08, 0.16, 0.1, 9, vary(ALMS_DEAL, 0.25), DARK)


func alms_staff(p: Vector2, yaw: float, crutch: bool) -> void:
	var out := Vector2(cos(yaw), sin(yaw)) * 0.8
	var a := on_ground(p.x - out.x, p.y - out.y, 0.04)
	var c := on_ground(p.x + out.x, p.y + out.y, 0.06)
	KIT.beam(st, a, c, 0.05, vary(ALMS_DEAL, 0.25))
	if crutch:
		var side := (c - a).cross(Vector3.UP).normalized() * 0.16
		KIT.beam(st, c - side, c + side, 0.06, vary(ALMS_DEAL, 0.2))


## What a traveller ties up in a blanket.
func alms_bundle(p: Vector2, col: Color) -> void:
	var size := rng.randf_range(0.2, 0.3)
	KIT.rock(st, on_ground(p.x, p.y, size * 0.5), Vector3(size * 1.35, size, size), col, rng)
	KIT.prism(st, Transform3D(), on_ground(p.x, p.y, size * 1.3), 0.05, 0.1, 0.1, 6, col, col)


# --- the queue ------------------------------------------------------------------------


## The queue: woven hurdles on its outer side, posts and worn rope on the court's.
func alms_queue(holder: Node, place: Dictionary) -> void:
	var line: Array = place["queue"]
	begin(line[2][0], line[2][1])
	var shapes := []
	for i in range(line.size() - 1):
		var a := alms_at(line[i][0], line[i][1])
		var c := alms_at(line[i + 1][0], line[i + 1][1])
		var way := (c - a).normalized()
		var outer := Vector2(-way.y, way.x) * 0.95
		var long := a.distance_to(c)
		_alms_hurdle(a + outer + way * 0.12, c + outer - way * 0.12, [0.06, 0.24, 1.42, 0.3][i])
		_alms_ropes(a - outer, c - outer, i)
		shapes.append([(a + c) * 0.5, way, long])
		for k in range(4):
			var p := a.lerp(c, rng.randf()) + outer * rng.randf_range(-0.9, 0.6)
			alms_bowl(on_ground(p.x, p.y, 0.05), 1.35 if k % 2 else 0.0)
		alms_staff(
			a.lerp(c, rng.randf_range(0.2, 0.8)) - outer * 0.5, rng.randf() * TAU, i % 2 == 0
		)
		var spot := a.lerp(c, rng.randf_range(0.3, 0.7)) + outer * 0.45
		alms_bundle(spot, vary(ALMS_WOOL[1 + i % 2], 0.2))
	alms_sitters(place["queue_dead"])
	alms_sitters(place["well_dead"])
	for q: Array in place["dropped"]:
		var p := alms_at(q[0], q[1])
		match q[2]:
			"bowl":
				alms_bowl(on_ground(p.x, p.y, 0.06), 1.35)
			"rag":
				_alms_rag(p)
			_:
				alms_staff(p, rng.randf() * TAU, q[2] == "crutch")
	var node := finish(holder, "AlmsQueue")
	for i in range(shapes.size()):
		var way: Vector2 = shapes[i][1]
		_alms_block(node, "Shape%d" % i, shapes[i][0], way, Vector3(shapes[i][2], 1.0, 2.0))


## A blanket let fall, trodden flat.
func _alms_rag(p: Vector2) -> void:
	var tone := vary(ALMS_WOOL[rng.randi_range(0, 2)], 0.2)
	tone.a = 0.0
	var turn := rng.randf() * TAU
	var spots := []
	for j in range(5):
		for i in range(6):
			var at := Vector2(i - 2.5, j - 2.0) * 0.2 + Vector2(rng.randf(), rng.randf()) * 0.1
			at = at.rotated(turn) + p
			spots.append(on_ground(at.x, at.y, 0.03 + 0.07 * rng.randf()))
	for j in range(4):
		for i in range(5):
			var k := j * 6 + i
			var col := vary(tone, 0.12)
			KIT.quad(st, spots[k], spots[k + 1], spots[k + 7], spots[k + 6], col, Vector3.UP)


## A collider turned along `way`.
func _alms_block(node: Node, id: String, mid: Vector2, way: Vector2, size: Vector3) -> void:
	block(node, id, on_ground(mid.x, mid.y, size.y * 0.5), size)
	(node.get_node(id) as Node3D).rotation.y = -way.angle()


func _alms_hurdle(a: Vector2, c: Vector2, lean: float) -> void:
	var long := a.distance_to(c)
	var way := (c - a).normalized()
	var mid := (a + c) * 0.5
	var turn := Basis(Vector3.UP, -way.angle()) * Basis(Vector3.RIGHT, lean)
	var t := Transform3D(turn, on_ground(mid.x, mid.y))
	var n := int(long / 0.34)
	for k in range(n + 1):
		var x := lerpf(-long * 0.5, long * 0.5, float(k) / n)
		var foot := t * Vector3(x, -0.2, 0)
		KIT.beam(st, foot, t * Vector3(x, rng.randf_range(0.92, 1.14), 0), 0.065, vary(OAK, 0.25))
	for row in range(8):
		var gone := rng.randf() * 1.6 if row > 5 else 2.0  # the top rods have sprung
		for k in range(n):
			if float(k) / n > gone:
				continue
			var z := 0.05 if (k + row) % 2 else -0.05
			var y := 0.1 + row * 0.108
			var x0 := lerpf(-long * 0.5, long * 0.5, float(k) / n)
			var x1 := lerpf(-long * 0.5, long * 0.5, float(k + 1) / n)
			var col := vary(ALMS_HURDLE, 0.32)
			KIT.beam(st, t * Vector3(x0, y, -z), t * Vector3(x1, y, z), 0.075, col)


func _alms_ropes(a: Vector2, c: Vector2, i: int) -> void:
	var tops := []
	for q: Vector2 in [a, (a + c) * 0.5]:
		var lean := Vector2(rng.randfn(0, 0.07), rng.randfn(0, 0.07))
		var top := on_ground(q.x + lean.x, q.y + lean.y, rng.randf_range(0.92, 1.08))
		KIT.beam(st, on_ground(q.x, q.y, -0.25), top, 0.13, vary(OAK, 0.2))
		KIT.prism(st, Transform3D(), top - Vector3(0, 0.2, 0), 0.1, 0.1, 0.09, 7, ROPE, ROPE)
		tops.append(top - Vector3(0, 0.15, 0))
	_alms_rope(tops[0], tops[1], 0.24)
	if i != 1:  # one span lies where it fell
		var on := on_ground(c.x, c.y, 0.8)
		_alms_rope(tops[1], on, 0.28)
	else:
		_alms_rope(tops[1], on_ground(lerpf(a.x, c.x, 0.9), lerpf(a.y, c.y, 0.9) + 0.3, 0.04), 0.3)


func _alms_rope(a: Vector3, c: Vector3, sag: float) -> void:
	var from := a
	for k in range(1, 8):
		var u := k / 7.0
		var to := a.lerp(c, u) - Vector3(0, sag * sin(PI * u), 0)
		to.y = maxf(to.y, ground(to.x, to.z) + 0.03)
		KIT.beam(st, from, to, 0.055, ROPE)
		from = to


# --- what they slept under --------------------------------------------------------------


func alms_shelters(holder: Node, list: Array) -> void:
	for i in range(list.size()):
		var q: Array = list[i]
		begin(q[1], q[2], null, q[3])
		var size := Vector3(1.8, 1.2, 1.2)
		if q[0] == "cart":
			_alms_cart_shelter()
			size = Vector3(2.4, 1.4, 1.8)
		else:
			_alms_slide_car()
		var lift := Transform3D(Basis(), Vector3(0, size.y * 0.5, 0))
		finish(holder, "AlmsShelter%d" % i, slab(size), lift)


## A farm cart turned over on its side, a blanket pegged out from its rail, straw under it.
func _alms_cart_shelter() -> void:
	cart(Transform3D(Basis(Vector3.RIGHT, -1.28), on_ground(0, -0.45, 0.66)))
	var tone := ALMS_BLANKET
	for i in range(8):
		for j in range(4):
			var p := []
			for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := (i + e.x) / 8.0
				var v := (j + e.y) / 4.0
				var at := on_ground(lerpf(-1.05, 0.45, u), lerpf(-0.3, 1.05, v))
				at.y += lerpf(1.22, 0.06, v) - 0.16 * sin(PI * v) + 0.04 * sin(u * 17.0 + v * 3.0)
				p.append(at)
			var col := vary(dim(tone, 1.25 if i in [1, 6] else 0.9), 0.1)
			KIT.quad(st, p[0], p[1], p[2], p[3], col, Vector3(0, 1, 1))
	for k in range(60):
		var at := on_ground(rng.randf_range(0.2, 1.25), rng.randf_range(0.0, 0.8), 0.05)
		var a := rng.randf() * TAU
		KIT.beam(st, at, at + Vector3(cos(a), 0.1, sin(a)) * 0.3, 0.035, vary(dim(STRAW, 0.8), 0.3))
	shrouded(
		Transform3D(
			Basis(Vector3.UP, 0.1).scaled(Vector3(0.85, 1, 0.9)), on_ground(0.95, 0.55, 0.03)
		),
		dim(SHROUD, 0.75)
	)
	alms_bowl(on_ground(-0.2, 1.35, 0.03), 0.0)
	alms_bundle(Vector2(1.5, -0.2), ALMS_WOOL[2])


## Two long runners and a wicker body: what a poor hill farm has in place of wheels.
func _alms_slide_car() -> void:
	var t := Transform3D(Basis(Vector3.RIGHT, -1.05), on_ground(0, 0, 0.5))
	t.basis = t.basis.scaled(Vector3.ONE * 1.25)
	for s: float in [-1.0, 1.0]:
		KIT.beam(st, t * Vector3(-1.0, 0, s * 0.45), t * Vector3(1.6, 0.1, s * 0.3), 0.1, OAK)
	for k in range(7):
		var x := -0.9 + k * 0.3
		KIT.beam(
			st, t * Vector3(x, 0.05, -0.5), t * Vector3(x, 0.05, 0.5), 0.07, vary(ALMS_DEAL, 0.3)
		)
	for s: float in [-1.0, 1.0]:
		for k in range(7):
			var x := -0.9 + k * 0.3
			KIT.beam(
				st,
				t * Vector3(x, 0, s * 0.48),
				t * Vector3(x, 0.55, s * 0.56),
				0.05,
				vary(OAK, 0.3)
			)
		for row in range(4):
			var y := 0.12 + row * 0.12
			var z := s * (0.5 + 0.02 * row)
			KIT.beam(
				st, t * Vector3(-0.95, y, z), t * Vector3(0.95, y, z), 0.07, vary(ALMS_HURDLE, 0.3)
			)
	for k in range(5):
		_sack(on_ground(-0.8 + k * 0.35, 0.75 + 0.12 * (k % 2)), LINEN * 0.7)
