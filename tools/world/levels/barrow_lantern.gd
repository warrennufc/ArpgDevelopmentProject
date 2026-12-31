extends RefCounted
## The lights the Lamplighters took (World & Levels tool, not shipped; called by
## dress_barrow.gd): horn lanterns, all dead. Six iron posts between a pan and a
## stepped lid, panes of sooted horn in the sides that still have them, a stub of
## tallow inside. The panes give a lantern a body, so a heap reads as a hundred
## lanterns from the game camera and not as a tangle of wire.
##
## References: the Barrowdeep concept pack (PR 129), medieval horn lanterns
## ("lanthorns") in the National Museum of Ireland. Original work.

const RUST := Color(0.2, 0.135, 0.1)
const IRON := Color(0.25, 0.235, 0.225)
const HORN := Color(0.52, 0.345, 0.2)
const TALLOW := Color(0.56, 0.52, 0.42)
const SIDES := 6
## Half height and radius of a lantern's body, metres.
const HALF := 0.27
const GIRTH := 0.22

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder


func dead(st: SurfaceTool, xf: Transform3D) -> void:
	## One lantern, its middle at the origin of `xf`, its ring 0.52 m over it.
	var iron := RUST.lerp(IRON, rng.randf()) * rng.randf_range(0.8, 1.25)
	_turned(st, xf, [[0.02, -HALF - 0.03], [GIRTH * 1.18, -HALF - 0.03], [GIRTH, -HALF]], iron)
	_turned(
		st,
		xf,
		[
			[GIRTH * 1.2, HALF - 0.02],
			[GIRTH * 1.12, HALF + 0.03],
			[GIRTH * 0.45, HALF + 0.13],
			[GIRTH * 0.4, HALF + 0.19],
			[0.01, HALF + 0.22]
		],
		iron * 1.25
	)
	b.call("_tube", st, _on(xf, _ring(HALF + 0.27)), _girths(7, 0.014), iron, iron, 3)
	var stub := rng.randf_range(0.05, 0.16)
	var wax := [xf * Vector3(0, -HALF, 0), xf * Vector3(0, stub - HALF, 0)]
	b.call("_tube", st, wax, [0.055, 0.05], TALLOW * 0.7, TALLOW, 5)
	for k in range(SIDES):
		var post := _side(k, GIRTH)
		var foot := xf * (post + Vector3(0, -HALF, 0))
		var head := xf * (post + Vector3(0, HALF, 0))
		b.call("_tube", st, [foot, head], [0.02, 0.02], iron, iron * 1.2, 3)
		if rng.randf() < 0.62:
			_pane(st, xf, k)


func _pane(st: SurfaceTool, xf: Transform3D, k: int) -> void:
	## Horn yellows, and smokes black from the top down.
	var a := _side(k, GIRTH * 0.95)
	var c := _side(k + 1, GIRTH * 0.95)
	var tone := HORN * rng.randf_range(0.55, 1.1)
	var top := HALF * (1.0 if rng.randf() < 0.75 else rng.randf_range(-0.3, 0.6))  # split
	var low := Vector3(0, -HALF, 0)
	var high := Vector3(0, top, 0)
	var q := [xf * (a + low), xf * (c + low), xf * (c + high), xf * (a + high)]
	st.set_smooth_group(-1)
	for v: int in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		st.set_color(tone if v < 2 else tone * 0.42)
		st.add_vertex(q[v])


func _side(k: int, r: float) -> Vector3:
	var a := TAU * k / SIDES
	return Vector3(cos(a), 0, sin(a)) * r


func _turned(st: SurfaceTool, xf: Transform3D, rows: Array, col: Color) -> void:
	## Sheet iron beaten round: rings of [radius, height], joined.
	st.set_smooth_group(-1)
	for i in range(rows.size() - 1):
		for k in range(SIDES):
			var lo: Array = rows[i]
			var hi: Array = rows[i + 1]
			var q := [
				xf * (_side(k, lo[0]) + Vector3(0, lo[1], 0)),
				xf * (_side(k + 1, lo[0]) + Vector3(0, lo[1], 0)),
				xf * (_side(k + 1, hi[0]) + Vector3(0, hi[1], 0)),
				xf * (_side(k, hi[0]) + Vector3(0, hi[1], 0))
			]
			st.set_color(col * (0.85 + 0.15 * (k % 3)))
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[v])


func _ring(at: float) -> Array:
	var out := []
	for k in range(7):
		var a := TAU * k / 6.0
		out.append(Vector3(cos(a) * 0.06, at + sin(a) * 0.06, 0))
	return out


func _on(xf: Transform3D, pts: Array) -> Array:
	return pts.map(func(p: Vector3) -> Vector3: return xf * p)


func _girths(n: int, r: float) -> Array:
	var out := []
	out.resize(n)
	out.fill(r)
	return out


func heap(st: SurfaceTool, at: Vector3, how: Dictionary, ground: Callable) -> void:
	## Lanterns thrown down one on another: those at the foot lie on their sides and
	## are crushed, the last few thrown still stand nearly whole on top. `at` is the
	## middle of the heap on the floor. `how`: count, wide (along x), deep (along z),
	## tall, turn (radians; +z then looks at the wall), lean 0..1 (how far the top has
	## moved to the +z side: 1 lies banked up against a wall), crushed (share trodden
	## in), strays. `ground` says how high the floor is under a point.
	var out_to := Vector2(float(how["wide"]), float(how["deep"]))
	var tall: float = how["tall"]
	var count := int(how["count"])
	var lean_on: float = how.get("lean", 0.0)
	var crushed: float = how.get("crushed", 0.35)
	var yaw := Basis(Vector3.UP, float(how.get("turn", 0.0)))
	var spin := rng.randf() * TAU
	for k in range(count):
		# From the outside in and up, evenly round, as a sunflower sets its seeds.
		var t := float(k) / count
		var r := sqrt(1.0 - t)
		var a := spin + k * 2.39996
		var on := Vector2(cos(a), sin(a)) * r * rng.randf_range(0.92, 1.08)
		var mound := 1.0 - pow(r, 1.3)
		var banked := clampf(0.5 + 0.55 * on.y, 0.0, 1.0) * (1.0 - 0.8 * on.x * on.x)
		var lie := tall * lerpf(mound, banked, lean_on)
		var tip := rng.randf_range(1.15, 1.75) if rng.randf() < 0.75 else rng.randf_range(0.1, 0.5)
		if t > 0.85 and lean_on < 0.7 and tall > 0.4:
			tip = rng.randf_range(0.0, 0.6)
		var size := rng.randf_range(0.62, 0.9)
		var squash := Vector3.ONE * size
		if rng.randf() < crushed:
			squash.x *= rng.randf_range(0.4, 0.75) if crushed < 0.7 else rng.randf_range(0.18, 0.5)
		var rest := (GIRTH if tip > 0.8 else HALF) * size
		var axis := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, rng.randfn() * 0.8)
		var p := yaw * Vector3(on.x * out_to.x, 0, on.y * out_to.y)
		_lay(st, at, p, lie + rest * 0.92, Basis(axis, tip), squash, ground)
	# And a few that rolled clear, away from the wall if there is one.
	for k in range(int(how.get("strays", 4))):
		var a := rng.randf_range(PI, TAU) if lean_on > 0.5 else rng.randf() * TAU
		var on := Vector2(cos(a), sin(a)) * (out_to + Vector2.ONE * rng.randf_range(0.15, 0.7))
		var size := Vector3.ONE * rng.randf_range(0.62, 0.8)
		var flat := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		_lay(st, at, yaw * Vector3(on.x, 0, on.y), GIRTH * size.x, flat, size, ground)


func ranks(st: SurfaceTool, at: Vector3, how: Dictionary, ground: Callable) -> void:
	## Lanterns somebody has set out in rows, to count them: most upright, some gone
	## from their place, a few knocked over.
	var yaw := Basis(Vector3.UP, float(how.get("turn", 0.0)))
	var rows := int(how["rows"])
	var each := int(how["each"])
	for j in range(rows):
		for k in range(each):
			var luck := rng.randf()
			if luck < 0.1:
				continue
			var on := Vector3((k - (each - 1) * 0.5) * 0.74, 0, (j - (rows - 1) * 0.5) * 0.58)
			on += Vector3(rng.randfn(), 0, rng.randfn()) * 0.045
			var size := Vector3.ONE * rng.randf_range(0.72, 0.95)
			if luck < 0.2:
				var flat := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
				_lay(st, at, yaw * on, GIRTH * size.x, flat, size, ground)
			else:
				_lay(st, at, yaw * on, (HALF + 0.03) * size.y, Basis(), size, ground)


func _lay(
	st: SurfaceTool, at: Vector3, p: Vector3, up: float, lie: Basis, size: Vector3, ground: Callable
) -> void:
	var turned := lie * Basis(Vector3.UP, rng.randf() * TAU)
	var foot := at + p
	foot.y = float(ground.call(foot)) + up
	dead(st, Transform3D(turned * Basis.from_scale(size), foot))
