extends RefCounted
## Rounded and hand-laid shapes for the Solasi quarter's landmarks (World & Levels tool,
## not shipped). city_kit.gd gives every face its own hard edge, which is right for broken
## stone and wrong for what the Solasi beat, cast and blew: copper, bronze, glass and clay
## catch the light in one long soft streak. Colours follow city_kit.gd: alpha picks the
## pattern in city_stone.gdshader, 0 is plain metal or wood. Original work.


## A turned form round the local Y axis of `xf`: `profile` holds Vector2(radius, height)
## from the foot up, `colours` one Color or one for each profile point. Normals are smooth
## round the form and along it, but break where the profile turns sharper than `crease`
## (radians), so a rolled lip stays a lip.
static func lathe(
	st: SurfaceTool,
	xf: Transform3D,
	profile: PackedVector2Array,
	sides: int,
	colours: PackedColorArray,
	crease := 0.9
) -> void:
	for i in range(profile.size() - 1):
		var p := profile[i]
		var q := profile[i + 1]
		if p.distance_squared_to(q) < 1e-8:
			continue
		var own := _out(p, q)
		var np := own
		var nq := own
		if i > 0:
			np = _blend(own, _out(profile[i - 1], p), crease)
		if i + 2 < profile.size():
			nq = _blend(own, _out(q, profile[i + 2]), crease)
		var cp := colours[mini(i, colours.size() - 1)]
		var cq := colours[mini(i + 1, colours.size() - 1)]
		for k in range(sides):
			var a := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides))
			var c := Vector3(cos(TAU * (k + 1) / sides), 0, sin(TAU * (k + 1) / sides))
			var ring := [
				[a * p.x + Vector3.UP * p.y, a * np.x + Vector3.UP * np.y, cp],
				[c * p.x + Vector3.UP * p.y, c * np.x + Vector3.UP * np.y, cp],
				[c * q.x + Vector3.UP * q.y, c * nq.x + Vector3.UP * nq.y, cq],
				[a * q.x + Vector3.UP * q.y, a * nq.x + Vector3.UP * nq.y, cq],
			]
			_soft_quad(st, xf, ring, p.x < 1e-4, q.x < 1e-4)


## A round pipe, hoop or arm along `points`, `radius` thick (or one radius a point), with
## smooth normals. `closed` joins the last point to the first. Ends are left open: bury them.
static func tube(
	st: SurfaceTool,
	points: PackedVector3Array,
	radii: PackedFloat32Array,
	sides: int,
	col: Color,
	closed := false
) -> void:
	var n := points.size()
	if n < 2:
		return
	var rings := []
	var side := Vector3.ZERO
	for i in range(n):
		var before := points[(i - 1 + n) % n] if closed else points[maxi(i - 1, 0)]
		var after := points[(i + 1) % n] if closed else points[mini(i + 1, n - 1)]
		var fwd := (after - before).normalized()
		# Carry the last ring's side along, so the pipe never twists.
		if side == Vector3.ZERO:
			side = fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT)
		side = (side - fwd * side.dot(fwd)).normalized()
		var up := side.cross(fwd)
		var r := radii[mini(i, radii.size() - 1)]
		var ring := []
		for k in range(sides):
			var out := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append([points[i] + out * r, out, col])
		rings.append(ring)
	for i in range(n if closed else n - 1):
		var here: Array = rings[i]
		var there: Array = rings[(i + 1) % n]
		var shift := _closest_turn(here, there) if closed and i == n - 1 else 0
		for k in range(sides):
			var m := (k + 1) % sides
			_soft_quad(
				st,
				Transform3D(),
				[here[k], here[m], there[(m + shift) % sides], there[(k + shift) % sides]],
				false,
				false
			)


## One dressed or broken block: a box whose top edges are worn round, so it catches a line
## of light. `size` is its full size, `worn` how far the top edge is rubbed away.
static func block(
	st: SurfaceTool, xf: Transform3D, size: Vector3, worn: float, side: Color, top: Color
) -> void:
	var h := size * 0.5
	var w := minf(worn, minf(h.x, minf(h.y, h.z)) * 0.8)
	var low := [
		Vector3(-h.x, -h.y, h.z),
		Vector3(h.x, -h.y, h.z),
		Vector3(h.x, -h.y, -h.z),
		Vector3(-h.x, -h.y, -h.z),
	]
	for k in range(4):
		var m := (k + 1) % 4
		var a: Vector3 = low[k]
		var b: Vector3 = low[m]
		var out := ((a + b) * 0.5 * Vector3(1, 0, 1)).normalized()
		var a1 := Vector3(a.x, h.y - w, a.z)
		var b1 := Vector3(b.x, h.y - w, b.z)
		var a2 := Vector3(a.x - signf(a.x) * w, h.y, a.z - signf(a.z) * w)
		var b2 := Vector3(b.x - signf(b.x) * w, h.y, b.z - signf(b.z) * w)
		_face(st, xf, [a, b, b1, a1], side, out)
		_face(st, xf, [a1, b1, b2, a2], side.lerp(top, 0.7), (out + Vector3.UP).normalized())
	var t := Vector2(h.x - w, h.z - w)
	_face(
		st,
		xf,
		[
			Vector3(-t.x, h.y, t.y),
			Vector3(t.x, h.y, t.y),
			Vector3(t.x, h.y, -t.y),
			Vector3(-t.x, h.y, -t.y),
		],
		top,
		Vector3.UP
	)


## Stones laid in a ring round the local Y axis: one course of a drum, a kerb or a round
## step, each stone its own length and tone. Only the arc `from` to `to` is laid.
static func ring_course(
	st: SurfaceTool,
	xf: Transform3D,
	dice: RandomNumberGenerator,
	ring: Dictionary,
	side: Color,
	top: Color
) -> void:
	var r: float = ring["r"]
	var deep: float = ring["deep"]
	var tall: float = ring["tall"]
	var y: float = ring.get("y", 0.0)
	var length: float = ring.get("length", 0.8)
	var a: float = ring.get("from", 0.0)
	var end: float = ring.get("to", TAU)
	while a < end - 0.02:
		var wide := length * dice.randf_range(0.75, 1.3) / r
		if end - a < wide * 1.5:
			wide = end - a
		var tone := dice.randf_range(0.82, 1.14)
		var mid := a + wide * 0.5
		# Local +Z looks outwards, so the worn edge meets the eye.
		var turn := Transform3D(
			Basis(Vector3.UP, mid), Vector3(sin(mid), 0, cos(mid)) * (r - deep * 0.5)
		)
		turn.origin.y = y + tall * 0.5 + dice.randf_range(-0.01, 0.01)
		var size := Vector3(2.0 * r * tan(wide * 0.5) - 0.025, tall, deep)
		block(st, xf * turn, size, tall * 0.16, _tone(side, tone), _tone(top, tone))
		a += wide


static func _tone(c: Color, t: float) -> Color:
	return Color(c.r * t, c.g * t, c.b * t, c.a)


static func _out(p: Vector2, q: Vector2) -> Vector2:
	var along := q - p
	return Vector2(along.y, -along.x).normalized()


static func _blend(own: Vector2, next: Vector2, crease: float) -> Vector2:
	return own if absf(own.angle_to(next)) > crease else (own + next).normalized()


static func _closest_turn(here: Array, there: Array) -> int:
	var best := 0
	for s in range(here.size()):
		var d := (here[0][0] as Vector3).distance_squared_to(there[s][0])
		if d < (here[0][0] as Vector3).distance_squared_to(there[best][0]):
			best = s
	return best


static func _face(st: SurfaceTool, xf: Transform3D, p: Array, col: Color, out: Vector3) -> void:
	var c := []
	for v: Vector3 in p:
		c.append([v, out, col])
	_soft_quad(st, xf, c, false, false)


## Four corners [point, normal, colour]; the first or last pair may have run to one point.
static func _soft_quad(
	st: SurfaceTool, xf: Transform3D, c: Array, no_foot: bool, no_head: bool
) -> void:
	var tris := []
	if not no_foot:
		tris.append([0, 1, 2])
	if not no_head:
		tris.append([0, 2, 3])
	if no_foot:
		tris = [[0, 2, 3]]
	for t: Array in tris:
		var a: Vector3 = c[t[0]][0]
		var n := ((c[t[1]][0] as Vector3) - a).cross((c[t[2]][0] as Vector3) - a)
		if n.length_squared() < 1e-14:
			continue
		# Godot's front faces wind clockwise as seen from the front.
		var facing := n.dot(c[t[0]][1] + c[t[1]][1] + c[t[2]][1]) > 0.0
		for i: int in [t[0], t[2], t[1]] if facing else t:
			st.set_normal((xf.basis * (c[i][1] as Vector3)).normalized())
			st.set_color(c[i][2])
			st.add_vertex(xf * (c[i][0] as Vector3))
