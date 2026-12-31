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


func heap(st: SurfaceTool, at: Vector3, reach: float, tall: float, count: int) -> void:
	## Lanterns thrown down one on another: those at the foot lie on their sides and
	## are crushed, the last few thrown still stand nearly whole on top. `at` is the
	## middle of the heap on the floor.
	var turn := rng.randf() * TAU
	for k in range(count):
		# From the outside in and up, evenly round, as a sunflower sets its seeds.
		var t := float(k) / count
		var out := reach * sqrt(1.0 - t)
		var a := turn + k * 2.39996
		var lie := tall * (1.0 - pow(out / reach, 1.3))
		var tip := rng.randf_range(1.15, 1.75) if rng.randf() < 0.75 else rng.randf_range(0.1, 0.5)
		if t > 0.85:
			tip = rng.randf_range(0.0, 0.6)
		var lean := Basis(Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, rng.randfn() * 0.8), tip)
		var size := rng.randf_range(0.62, 0.9)
		var squash := Vector3.ONE * size
		if t < 0.7 and rng.randf() < 0.45:
			squash.x *= rng.randf_range(0.45, 0.75)
		var rest := (GIRTH if tip > 0.8 else HALF) * size
		var p := at + Vector3(cos(a) * out, lie + rest * 0.92, sin(a) * out)
		var turned := lean * Basis(Vector3.UP, rng.randf() * TAU)
		dead(st, Transform3D(turned * Basis.from_scale(squash), p))
	# And a few that rolled clear.
	for k in range(4):
		var a := rng.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * (reach + rng.randf_range(0.15, 0.6))
		var flat := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		var size := Vector3.ONE * rng.randf_range(0.62, 0.8)
		dead(st, Transform3D(flat * Basis.from_scale(size), p + Vector3(0, GIRTH * size.x, 0)))
