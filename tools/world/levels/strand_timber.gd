extends "res://tools/world/levels/strand_shore.gd"
## Ship's timber for the Drowned Strand (World & Levels tool, not shipped): sawn and bent
## pieces whose grain runs the way the wood does, clinker planking that tears board by
## board, casks, crates and rope. Called through strand_wreck.gd. Reference: the
## starting-wreck concept pack; the West Highland galley (birlinn) of the carved grave
## slabs; clinker building, each strake lapped outside the one below. Original work.

const DRAPE := preload("res://tools/world/levels/cloth_drape.gd")
## Heartwood where it has just torn: the palest thing on a new wreck.
const TORN := Color(0.4, 0.3, 0.185, 0.0)
const WET_OAK := Color(0.155, 0.115, 0.08, 0.0)
## Pine tar under the waterline.
const PAYED := Color(0.062, 0.05, 0.042, 0.0)
const WITHY := Color(0.235, 0.18, 0.105, 0.0)
const SACKING := Color(0.3, 0.255, 0.175, 0.0)

## What she is payed with under the waterline: tar, until the weather has had it off.
var bottom := PAYED


func begin(x: float, y: float, face: Variant = null, yaw := 0.0) -> void:
	super(x, y, face, yaw)
	st.set_uv(Vector2.ZERO)  # the first vertex decides that a mesh has them


## Shared vertices are kept once: the opening's meshes come out about a third smaller.
func finish(holder: Node, id: String, shape: Shape3D = null, shape_xf := Transform3D()) -> Node3D:
	st.index()
	return super(holder, id, shape, shape_xf)


## One more shape for a prop that one box would not fit. A prop finished without a shape
## is a plain node, where a shape would stop nobody, so it gets a body of its own.
func _solid(node: Node3D, shape: Shape3D, at: Transform3D) -> void:
	if not node is CollisionObject3D:
		if not node.has_node("Body"):
			var body := StaticBody3D.new()
			body.collision_layer = b.LAYER_WORLD
			body.collision_mask = 0
			body.position = at.origin
			b.call("add", node, body, "Body")
		node = node.get_node("Body")
		at.origin -= node.position
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = at
	b.call("add", node, cs, "Shape%d" % node.get_child_count())


## Tell the shader which way the fibres of the next faces run (clachan.gdshader).
func grain(along: Vector3) -> void:
	var w := (xf.basis * along).normalized()
	if w.y < 0.0:
		w = -w
	var flat := Vector2(w.x, w.z)
	if flat.length() < 0.1:
		flat = Vector2(0.1, 0.0) if flat.length() < 0.001 else flat.normalized() * 0.1
	st.set_uv(flat)


func no_grain() -> void:
	st.set_uv(Vector2.ZERO)


## Same number for the same three numbers, 0 to 1, whatever was drawn before.
func dice(a: float, c: float, e := 0.0) -> float:
	return fposmod(sin(a * 12.9898 + c * 78.233 + e * 37.719) * 43758.5453, 1.0)


## One squared timber through `pts`, bent, not jointed: `size` (across `side`, thick) at
## the first point running to `size1` at the last.
func sweep(pts: Array, side: Vector3, size: Vector2, size1: Vector2, col: Color) -> void:
	var rings := []
	var last := pts.size() - 1
	for k in range(pts.size()):
		var fwd: Vector3 = (pts[mini(k + 1, last)] - pts[maxi(k - 1, 0)]).normalized()
		var s := (side - fwd * side.dot(fwd)).normalized()
		var n := s.cross(fwd)
		var h := size.lerp(size1, float(k) / last) * 0.5
		rings.append([pts[k], s, n, h])
	var shade := []
	for f in range(4):
		shade.append(col * rng.randf_range(0.88, 1.12))
	for k in range(last):
		grain(pts[k + 1] - pts[k])
		for f in range(4):
			var quad := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var r: Array = rings[k + q.x]
				var o := 1.0 if q.y else -1.0
				var out: Vector3 = [r[1], r[2], -r[1], -r[2]][f]
				var over: Vector3 = [r[2], -r[1], -r[2], r[1]][f]
				var ho: float = r[3].x if f % 2 == 0 else r[3].y
				var hv: float = r[3].y if f % 2 == 0 else r[3].x
				quad.append([r[0] + out * ho + over * hv * o, out, shade[f]])
			SHORE.face(st, quad)
	no_grain()
	for k: int in [0, last]:
		var r: Array = rings[k]
		var out: Vector3 = (pts[0] - pts[1] if k == 0 else pts[last] - pts[last - 1]).normalized()
		var cap := []
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var h: Vector2 = r[3]
			cap.append([r[0] + r[1] * q.x * h.x + r[2] * q.y * h.y, out, col * 1.15])
		SHORE.face(st, cap)


## A round timber through `pts`; the grain follows it round its bends.
func round_wood(pts: Array, radii: Array, col: Color, sides := 9) -> void:
	for k in range(pts.size() - 1):
		grain(pts[k + 1] - pts[k])
		var fwd0: Vector3 = (pts[k + 1] - pts[maxi(k - 1, 0)]).normalized()
		var fwd1: Vector3 = (pts[mini(k + 2, pts.size() - 1)] - pts[k]).normalized()
		var rings := []
		for q: Array in [[k, fwd0], [k + 1, fwd1]]:
			var fwd: Vector3 = q[1]
			var s1 := fwd.cross(Vector3.UP if absf(fwd.y) < 0.8 else Vector3.RIGHT).normalized()
			var s2 := s1.cross(fwd)
			var ring := []
			for j in range(sides + 1):
				var out := s1 * cos(TAU * j / sides) + s2 * sin(TAU * j / sides)
				var tone := col * (0.86 + 0.24 * dice(j % sides, sides))
				ring.append([pts[q[0]] + out * float(radii[q[0]]), out, tone])
			rings.append(ring)
		for j in range(sides):
			SHORE.face(st, [rings[0][j], rings[0][j + 1], rings[1][j + 1], rings[1][j]])
	no_grain()
	for k: int in [0, pts.size() - 1]:
		var out: Vector3 = (pts[0] - pts[1] if k == 0 else pts[k] - pts[k - 1]).normalized()
		var turn := Basis(Quaternion(Vector3.UP, out))
		for j in range(sides):
			var a := turn * Vector3(cos(TAU * j / sides), 0, sin(TAU * j / sides))
			var c := turn * Vector3(cos(TAU * (j + 1) / sides), 0, sin(TAU * (j + 1) / sides))
			var r: float = radii[k]
			KIT.tri(st, pts[k], pts[k] + a * r, pts[k] + c * r, col * 1.2, out)


## Spars and beams of the older pieces, with their grain.
func spar(a: Vector3, c: Vector3, r0: float, r1: float, col: Color, sides := 9) -> void:
	round_wood([a, c], [r0, r1], col, sides)


## A plank lying loose, `wide` across, its far end torn if `torn`.
func plank(a: Vector3, c: Vector3, wide: float, col: Color, roll := 0.0, torn := false) -> void:
	var fwd := (c - a).normalized()
	var side := fwd.cross(Vector3.UP).normalized().rotated(fwd, roll)
	sweep([a, c], side, Vector2(wide, 0.05), Vector2(wide, 0.05), col)
	if torn:
		var up := side.cross(fwd)
		_tear(c - side * wide * 0.5, c + side * wide * 0.5, fwd, up, 0.42, col)


## The slivers of a board torn across between two edge points, reaching along `way`.
func _tear(lo: Vector3, hi: Vector3, way: Vector3, out: Vector3, reach: float, col: Color) -> void:
	var n := 4
	var cuts := [0.0]
	for k in range(1, n):
		cuts.append((k + rng.randf_range(-0.3, 0.3)) / n)
	cuts.append(1.0)
	grain(way)
	for k in range(n):
		var a := lo.lerp(hi, cuts[k])
		var c := lo.lerp(hi, cuts[k + 1])
		var tip := lo.lerp(hi, lerpf(cuts[k], cuts[k + 1], rng.randf_range(0.1, 0.9)))
		tip += way * reach * rng.randf_range(0.15, 1.0) + out * rng.randf_range(-0.04, 0.06)
		for s: float in [1.0, -1.0]:
			var flat := (c - a).cross(tip - a)
			var order := [0, 1, 2] if flat.dot(out * s) < 0.0 else [0, 2, 1]
			var p := [a, c, tip]
			for q: int in order:
				st.set_normal(out * s)
				st.set_color(col.lerp(TORN, 0.75 if q == 2 else 0.3))
				st.add_vertex(p[q])
	no_grain()


## The ragged stump of a snapped spar: long slivers standing round its rim.
func _snapped(p: Vector3, way: Vector3, r: float, reach: float) -> void:
	var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
	for k in range(11):
		var ang := TAU * (k + rng.randf_range(-0.2, 0.2)) / 11.0
		var far := r * (0.86 if k % 3 else 0.35)
		var foot := p + turn * Vector3(cos(ang) * far, -0.12, sin(ang) * far)
		var tip := foot + way.normalized() * reach * rng.randf_range(0.3, 1.0)
		tip += turn * Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(-0.02, 0.07)
		round_wood([foot, tip], [r * 0.3, 0.012], TORN * rng.randf_range(0.65, 1.05), 4)


# --- clinker planking ---------------------------------------------------------


## How many strakes run from keel to rail.
func strakes_of(dim: Vector3) -> int:
	return int(clampf(dim.z * 4.4, 7.0, 12.0))


## The strakes of a hull from e0 to e1. `gone(side, strake 0 to 1, e)` says where the sea
## has had the boards; each strake then ends in its own torn edge.
func _planking(
	lie: Transform3D, dim: Vector3, e0: float, e1: float, gone: Callable, paint: Color
) -> void:
	var strakes := strakes_of(dim)
	var cuts := maxi(4, int((e1 - e0) * dim.x * 0.5 / 0.22))
	for side: float in [-1.0, 1.0]:
		for k in range(strakes):
			var from := -1
			for j in range(cuts + 1):
				var th := (k + 0.5) / strakes
				var out: bool = j == cuts or gone.call(side, th, lerpf(e0, e1, (j + 0.5) / cuts))
				if not out and from < 0:
					from = j
				elif out and from >= 0:
					if j - from > 1:
						var ends := [
							lerpf(e0, e1, float(from) / cuts), lerpf(e0, e1, float(j) / cuts)
						]
						_strake(
							lie, dim, side, Vector2i(k, strakes), ends, [from > 0, j < cuts], paint
						)
					from = -1


func _strake(
	lie: Transform3D, dim: Vector3, side: float, k: Vector2i, ends: Array, torn: Array, paint: Color
) -> void:
	var th0 := float(k.x) / k.y
	var th1 := float(k.x + 1) / k.y
	var span: float = (ends[1] - ends[0]) * dim.x * 0.5
	var n := maxi(1, roundi(span / 0.45))
	var top := k.x == k.y - 1
	var rows := []
	for i in range(n + 1):
		var e := lerpf(ends[0], ends[1], float(i) / n)
		# lower edge standing proud, the shadowed strip under the next lap, upper edge
		var ring := []
		for q: Array in [
			[th0, 1.03], [lerpf(th0, th1, 0.72), 1.006], [th1, 1.0], [th0, 0.99], [th1, 0.965]
		]:
			ring.append(lie * _skin_pt(dim, e, q[0], side, q[1]))
		rows.append([e, ring])
	for i in range(n):
		var a: Array = rows[i][1]
		var c: Array = rows[i + 1][1]
		var e: float = (rows[i][0] + rows[i + 1][0]) * 0.5
		# Boards run four to five metres and butt on a frame. They came from one wood and
		# weathered together: told apart by the lap between strakes, not by colour.
		var board := floorf(e * dim.x * 0.5 / 4.6 + dice(k.x, side) * 3.0)
		var luck := dice(board, k.x, side)
		var col := WET_OAK.lerp(GREY_OAK * 0.62, 0.12 + 0.22 * luck) * lerpf(0.98, 1.16, luck)
		col *= timber
		if th1 < 0.5:
			col = bottom * lerpf(1.1, 1.35, luck)
		var from := col
		var to := col
		if th1 >= 0.5 and k.x == k.y - 2:
			# Madder paint, scoured off in long patches that fade out along the board.
			from = _painted(col, paint, rows[i][0], side, th0)
			to = _painted(col, paint, rows[i + 1][0], side, th0)
		var mid := lie * Vector3(e * dim.x * 0.5, 0.35, 0.0)
		var out := (a[0] - c[0] as Vector3).cross(a[1] - a[0]).normalized()
		if out.dot((a[0] + a[2]) * 0.5 - mid) < 0.0:
			out = -out
		grain(c[0] - a[0])
		var dark := col * (0.22 if not top else 0.8)
		SHORE.face(st, [[a[0], out, from], [c[0], out, to], [c[1], out, to], [a[1], out, from]])
		SHORE.face(st, [[a[1], out, from], [c[1], out, to], [c[2], out, dark], [a[2], out, dark]])
		KIT.quad(st, a[0], c[0], c[3], a[3], col * 0.3, lie.basis * Vector3.DOWN)
		KIT.quad(st, a[3], c[3], c[4], a[4], col * 0.62, -out)
		KIT.quad(st, a[2], c[2], c[4], a[4], col * 1.2, lie.basis * Vector3.UP)
	for q in range(2):
		if not torn[q]:
			continue
		var at: Array = rows[0][1] if q == 0 else rows[n][1]
		var near: Array = rows[1][1] if q == 0 else rows[n - 1][1]
		var way := (at[0] - near[0] as Vector3).normalized()
		var out := (at[2] - at[0] as Vector3).cross(way).normalized() * side * (1.0 if q else -1.0)
		_tear(at[0], at[2], way, out, 0.5, WET_OAK * 1.2 * timber)
	no_grain()


func _painted(wood: Color, paint: Color, e: float, side: float, th: float) -> Color:
	var worn: float = b.noise2.get_noise_2d(e * 26.0, side * 9.0 + th * 5.0)
	return wood.lerp(paint, smoothstep(-0.35, 0.3, worn) * 0.8)


## Whether the sea has had this stretch of a strake; `rot` is the share that is gone.
func _rotted(dim: Vector3, rot: float, side: float, th: float, e: float) -> bool:
	var board := floorf(e * dim.x * 0.5 / 1.9 + dice(roundf(th * 40.0), side) * 4.0)
	return dice(board, roundf(th * 40.0), side) < rot


## Grown frames, keel and end posts of the older ships, over torn planking: the same
## call as the lair's hull(), so the hulk is built of the same stuff as the galley.
func hull(at: Transform3D, dim: Vector3, e0: float, e1: float, rot: float, paint: Color) -> void:
	var gone := func(side: float, th: float, e: float) -> bool:
		return _rotted(dim, rot, side, th, e)
	_planking(at, dim, e0, e1, gone, paint)
	_frames(at, dim, e0, e1, 0.72, 0.35)
	_backbone(at, dim, e0, e1)


## Keel, and the end posts where this part of her reaches them.
func _backbone(at: Transform3D, dim: Vector3, e0: float, e1: float) -> void:
	var keel := []
	for j in range(9):
		keel.append(at * _skin_pt(dim, lerpf(e0, e1, j / 8.0), 0.0, 1.0, 1.04))
	sweep(keel, at.basis * Vector3.BACK, Vector2(0.22, 0.28), Vector2(0.22, 0.28), PAYED * 1.6)
	for e: float in [-1.0, 1.0]:
		if (e < 0.0 and e0 > -0.99) or (e > 0.0 and e1 < 0.99):
			continue
		var foot := _skin_pt(dim, e, 0.0, 1.0)
		var post := []
		for j in range(6):
			var t := j / 5.0
			post.append(
				at * (foot + Vector3(e * (0.55 * sin(t * 1.5) - 0.3), dim.z * 1.5 * t - 0.2, 0))
			)
		sweep(post, at.basis * Vector3.BACK, Vector2(0.2, 0.36), Vector2(0.15, 0.24), WET_OAK * 1.3)


## Frames bent to the skin, `gap` metres apart; `short` is the share that has snapped.
func _frames(
	lie: Transform3D, dim: Vector3, e0: float, e1: float, gap: float, short: float
) -> void:
	var n := maxi(2, roundi((e1 - e0) * dim.x * 0.5 / gap))
	for j in range(n + 1):
		var e := clampf(lerpf(e0, e1, float(j) / n), -0.95, 0.95)
		for side: float in [-1.0, 1.0]:
			var luck := dice(j, side, dim.x)
			var top := 1.0 if luck > short else lerpf(0.5, 0.9, luck / maxf(short, 0.01))
			var pts := []
			for k in range(8):
				pts.append(lie * _skin_pt(dim, e, top * k / 7.0, side, 0.935))
			if top == 1.0:
				# Its head stands clear of the rail.
				var rise := 0.12 + 0.2 * dice(j, side, 2.0)
				pts.append(pts[7] + lie.basis * Vector3(0, rise, side * 0.05))
			var tone := WET_OAK * lerpf(1.0, 1.7, dice(j, 5.0, side)) * timber
			sweep(pts, lie.basis * Vector3.RIGHT, Vector2(0.14, 0.13), Vector2(0.11, 0.1), tone)
			if top < 1.0:
				var way: Vector3 = (pts[7] - pts[6]).normalized()
				var half := lie.basis * Vector3(0.055, 0, 0)
				_tear(
					pts[7] - half, pts[7] + half, way, lie.basis * Vector3(0, 0, side), 0.25, tone
				)


# --- rope, casks and cargo ----------------------------------------------------


## A rope hanging or lying slack between two points.
func _line(a: Vector3, c: Vector3, sag: float, w := 0.045) -> void:
	var pts := []
	var thick := []
	for k in range(13):
		var t := k / 12.0
		var p := a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		pts.append(p)
		thick.append(w * 0.5)
	SHORE.tube(st, pts, thick, ROPE * 0.75, 5)


func _coil(x: float, z: float, r: float) -> void:
	## Rope let fall: turns that miss each other, and a tail off across the sand.
	var pts := []
	var thick := []
	for k in range(52):
		var ang := k * 0.42
		var rr := r * (1.0 + 0.14 * sin(k * 0.61 + x) - 0.006 * k)
		var over := 0.03 + 0.05 * absf(sin(k * 0.9 + z)) + 0.0015 * k
		pts.append(on_ground(x + cos(ang) * rr, z + sin(ang) * rr * 0.86, over))
		thick.append(0.024)
	for k in range(1, 9):
		var t := k / 8.0
		var way := 0.5 * sin(t * 5.0)
		pts.append(on_ground(x + r * (0.6 + 2.2 * t), z + r * (0.4 + way), 0.03))
		thick.append(0.024)
	SHORE.tube(st, pts, thick, ROPE * 0.95, 5)


## A coopered cask: bellied staves, withy hoops, a head let in below the chime.
func cask(p: Vector3, lying := false, turn := 0.0) -> void:
	var tall := 0.86
	var t := Transform3D(Basis(Vector3.UP, turn), p)
	if lying:
		var over := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI * 0.5)
		over = over * Basis(Vector3.UP, rng.randf() * TAU)
		t = Transform3D(over, p + Vector3(0, 0.31, 0))
		t.origin -= t.basis * Vector3(0, tall * 0.5, 0)
	var staves := 16
	var girth := func(h: float) -> float: return 0.255 + 0.095 * sin(PI * lerpf(0.06, 0.94, h))
	grain(t.basis * Vector3.UP)
	var wood := WET_OAK.lerp(GREY_OAK, rng.randf_range(0.15, 0.55)) * 1.15
	for k in range(staves):
		var tone := wood * rng.randf_range(0.72, 1.2)
		for j in range(6):
			var quad := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var ang := TAU * (k + q.x) / staves
				var h := (j + q.y) / 6.0
				var out := Vector3(cos(ang), 0, sin(ang))
				var lean := Vector3(0, -0.3 * cos(PI * h), 0)
				var n := t.basis * (out + lean).normalized()
				quad.append([t * (out * float(girth.call(h)) + Vector3(0, h * tall, 0)), n, tone])
			SHORE.face(st, quad)
	no_grain()
	for h: float in [0.05, 0.13, 0.3, 0.7, 0.87, 0.95]:
		var ring := []
		var thick := []
		for k in range(17):
			var ang := TAU * k / 16.0
			var r: float = girth.call(h) + 0.006
			ring.append(t * Vector3(cos(ang) * r, h * tall, sin(ang) * r))
			thick.append(0.021)
		SHORE.tube(st, ring, thick, WITHY * rng.randf_range(0.8, 1.15), 4)
	for end: float in [0.035, 0.965]:
		var up := t.basis * (Vector3.UP if end > 0.5 else Vector3.DOWN)
		grain(t.basis * Vector3.RIGHT)
		for k in range(4):
			var r: float = girth.call(end) - 0.012
			var x0 := lerpf(-r, r, k / 4.0)
			var x1 := lerpf(-r, r, (k + 1) / 4.0)
			var z0 := sqrt(maxf(r * r - x0 * x0, 0.0))
			var z1 := sqrt(maxf(r * r - x1 * x1, 0.0))
			var y := end * tall
			KIT.quad(
				st,
				t * Vector3(z0, y, x0),
				t * Vector3(z1, y, x1),
				t * Vector3(-z1, y, x1),
				t * Vector3(-z0, y, x0),
				wood * rng.randf_range(0.8, 1.15),
				up
			)
	no_grain()


## A cask the surf has beaten open: staves sprung out of their hoops.
func _stove_cask(at: Vector3, turn: float) -> void:
	for s in range(9):
		var ang := turn + rng.randf_range(-0.5, 0.5) + (PI if s % 3 == 0 else 0.0)
		var way := Vector3(cos(ang), 0, sin(ang))
		var mid := at + Vector3(-way.z, 0, way.x) * rng.randf_range(-0.55, 0.55)
		mid += way * rng.randf_range(-0.2, 0.3)
		var pts := []
		for k in range(5):
			var u := k / 4.0 - 0.5
			var p := mid + way * u * 0.86
			pts.append(on_ground(p.x, p.z, 0.035 + 0.09 * cos(u * PI) + 0.012 * s))
		var side := Vector3(-way.z, 0, way.x)
		var tone := WET_OAK * rng.randf_range(1.0, 1.8)
		sweep(pts, side, Vector2(0.11, 0.025), Vector2(0.1, 0.025), tone)
	for s in range(2):
		var ring := []
		var thick := []
		for k in range(15):
			var ang := TAU * k / 14.0
			var c := at + Vector3(0.3 * s - 0.1, 0, 0.35 * s)
			ring.append(on_ground(c.x + cos(ang) * 0.32, c.z + sin(ang) * 0.3, 0.05 + 0.05 * s))
			thick.append(0.02)
		SHORE.tube(st, ring, thick, WITHY, 4)


## A sodden sack slumped on the sand, tied at the neck.
func _sack(p: Vector3, turn: float, col: Color) -> void:
	var way := Vector3(cos(turn), 0, sin(turn))
	var n := 9
	var sides := 12
	var rings := []
	for k in range(n + 1):
		var u := float(k) / n
		var r := 0.27 * pow(sin(PI * clampf(u * 0.86 + 0.07, 0.0, 1.0)), 0.55)
		if u > 0.86:
			r = lerpf(0.05, 0.13, (u - 0.86) / 0.14)  # the ruffle past the tie
		var c := p + way * (u - 0.5) * 0.92
		c = on_ground(c.x, c.z)
		var ring := []
		for j in range(sides + 1):
			var ang := TAU * j / sides
			var fold := 1.0 + 0.07 * sin(ang * 5.0 + u * 6.0) + 0.05 * sin(ang * 3.0 - u * 9.0)
			var off := Vector3(-way.z, 0, way.x) * cos(ang) * r * fold * 1.15
			var h := maxf(r * 0.62 + sin(ang) * r * fold * 0.72, 0.0)
			var tone := col * (0.6 + 0.5 * clampf(h / 0.3, 0.0, 1.0)) * (0.7 + 2.2 * (fold - 0.86))
			tone.a = 0.0
			ring.append([c + off + Vector3(0, h, 0), Vector3.UP, tone])
		rings.append(ring)
	for k in range(n + 1):
		for j in range(sides + 1):
			var du: Vector3 = rings[mini(k + 1, n)][j][0] - rings[maxi(k - 1, 0)][j][0]
			var dv: Vector3 = rings[k][(j + 1) % sides][0] - rings[k][(j + sides - 1) % sides][0]
			var nrm := du.cross(dv).normalized()
			var away: Vector3 = rings[k][j][0] - (rings[k][0][0] + rings[k][sides / 2][0]) * 0.5
			rings[k][j][1] = nrm if nrm.dot(away + Vector3(0, 0.05, 0)) > 0.0 else -nrm
	for k in range(n):
		for j in range(sides):
			SHORE.face(st, [rings[k][j], rings[k][j + 1], rings[k + 1][j + 1], rings[k + 1][j]])
	var tie := p + way * 0.335
	tie = on_ground(tie.x, tie.z, 0.05)
	var loop := []
	var thick := []
	for k in range(9):
		var ang := TAU * k / 8.0
		loop.append(
			tie + Vector3(-way.z, 0, way.x) * cos(ang) * 0.075 + Vector3(0, sin(ang) * 0.06, 0)
		)
		thick.append(0.016)
	SHORE.tube(st, loop, thick, ROPE, 4)


func crate(p: Vector3, s: Vector3, turn: float) -> void:
	## Slatted, corner-posted, one or two slats stove in.
	var t := Transform3D(Basis(Vector3.UP, turn), p + Vector3(0, s.y * 0.5, 0))
	KIT.box(st, t, Vector3.ZERO, s * Vector3(0.9, 0.9, 0.9), DARK * 1.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			grain(Vector3.UP)
			var post := Vector3(sx * s.x * 0.47, 0, sz * s.z * 0.47)
			KIT.box(
				st, t, post, Vector3(0.08, s.y * 1.02, 0.08), WET_OAK * rng.randf_range(1.2, 1.7)
			)
	var rows := maxi(3, roundi(s.y / 0.17))
	for k in range(rows):
		var h := ((k + 0.5) / rows - 0.5) * s.y
		for f in range(4):
			if rng.randf() < 0.1 and k > 0:
				continue
			var across := f < 2
			var o := 1.0 if f % 2 else -1.0
			var c := Vector3(0, h, o * s.z * 0.5) if across else Vector3(o * s.x * 0.5, h, 0)
			var size := Vector3(
				s.x if across else 0.035, s.y / rows * 0.86, 0.035 if across else s.z
			)
			grain(t.basis * (Vector3.RIGHT if across else Vector3.BACK))
			KIT.box(
				st,
				t,
				c,
				size,
				WET_OAK.lerp(GREY_OAK, rng.randf() * 0.6) * rng.randf_range(1.0, 1.5)
			)
	var lids := maxi(3, roundi(s.z / 0.18))
	grain(t.basis * Vector3.RIGHT)
	for k in range(lids):
		var z := ((k + 0.5) / lids - 0.5) * s.z
		var slip := rng.randf_range(-0.03, 0.03)
		var tone := WET_OAK.lerp(GREY_OAK, rng.randf() * 0.7) * rng.randf_range(1.1, 1.6)
		KIT.box(
			st, t, Vector3(slip, s.y * 0.51, z), Vector3(s.x * 1.02, 0.035, s.z / lids * 0.88), tone
		)
	no_grain()


func _p_salvage() -> void:
	## Cargo that came ashore whole: crates, sodden sacks, a spar's broken end.
	crate(on_ground(-0.45, -0.2), Vector3(0.95, 0.7, 0.75), 0.2)
	crate(on_ground(-0.4, -0.15, 0.72), Vector3(0.6, 0.42, 0.5), 0.7)
	crate(on_ground(0.55, 0.15), Vector3(0.7, 0.5, 0.6), -0.4)
	for k in range(3):
		_sack(on_ground(0.52 * k - 0.35, 0.82 + 0.1 * (k % 2)), 1.3 + 0.4 * k, SACKING)
	plank(on_ground(-1.2, 0.5, 0.05), on_ground(1.1, 1.3, 0.1), 0.2, WET_OAK * 1.6, 0.1, true)


func _p_casks() -> void:
	cask(on_ground(-0.35, -0.2))
	cask(on_ground(0.38, -0.3))
	cask(on_ground(0.1, 0.5), true, rng.randf() * TAU)
	grain(Vector3(1, 0, 0.3))
	plank(on_ground(-0.75, -0.3, 0.9), on_ground(0.6, 0.0, 0.93), 0.24, GREY_OAK * 0.8, 0.0, true)
