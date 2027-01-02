extends "res://tools/world/levels/dunkeel_court_goods.gd"
## The landmarks of Dunkeel's court (World & Levels tool, not shipped): the caged fire,
## the oath-stone, the strongbox and the waypoint's lamp-stone, built of the stone, iron
## and snow in dunkeel_court_goods.gd. Extended by dunkeel_mine.gd.
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md; the footprint stone on Dunadd,
## iron strongboxes of the 16th century. Original work.

## Where the ember burns in the waypoint stone, from the stone's foot.
const WAYPOINT_EMBER := Vector3(0.17, 1.6, 0.17)


func landmark(holder: Node, lm: Dictionary) -> void:
	var id: String = lm["id"]
	var pos: Array = lm["pos"]
	match String(lm["kind"]):
		"guarded_fire":
			_guarded_fire(holder, id, pos)
		"oath_stone":
			_oath_stone(holder, id, pos)
		"strongbox":
			_strongbox(holder, id, pos)
		"water_wheel":
			_water_wheel(holder, id, pos)
		"launder":
			_launder(holder, id, pos)
		"headframe":
			_headframe(holder, id, pos)


func _guarded_fire(holder: Node, id: String, pos: Array) -> void:
	## One fire for the whole town, in an iron cage with a lock on it. The cage is squat:
	## its lamp hangs over it, and a tall one would bar the court with shadow.
	begin_out(pos)
	for k in range(13):  # a kerb of flags, trodden flat
		var turn := Vector2(k, k + 1) * TAU / 13.0
		var far := rng.randf_range(1.34, 1.46)
		_arc(
			Vector2(1.1, far), turn, Vector2(-0.2, rng.randf_range(0.04, 0.08)), vary(GRANITE, 0.12)
		)
	var from := 0.0
	while from < TAU - 0.2:  # the hearth ring: great stones and small
		var to := minf(from + rng.randf_range(0.42, 0.74), TAU)
		if TAU - to < 0.36:
			to = TAU
		var top := rng.randf_range(0.28, 0.37)
		var tone := vary(_shade(GRANITE, 1.05), 0.2)
		_arc(
			Vector2(0.72, rng.randf_range(1.1, 1.2)),
			Vector2(from, to),
			Vector2(-0.1, top),
			tone,
			0.06
		)
		from = to
	KIT.prism(st, Transform3D(), Vector3(0, 0.0, 0), 0.8, 0.78, 0.27, 14, swept(TAR), swept(TAR))
	_cage()
	for k in range(7):  # charred billets leaned together
		var a := TAU * k / 7.0 + 0.2
		var o := Vector3(cos(a), 0, sin(a))
		_timber(
			o * 0.52 + Vector3(0, 0.3, 0), o * -0.08 + Vector3(0, 0.62, 0), 0.15, 0.13, swept(TAR)
		)
	for k in range(26):
		KIT.rock(
			glow(),
			Vector3(
				rng.randf_range(-0.48, 0.48), 0.31 + rng.randf() * 0.1, rng.randf_range(-0.48, 0.48)
			),
			Vector3(0.12, 0.08, 0.1),
			PANE if k % 3 else PANE_HOT,
			rng
		)
	source("oil_fire", Vector3(0, 0.4, 0))
	finish(
		holder, "LM_%s" % id, b.call("_cyl", 1.05, 1.6), Transform3D(Basis(), Vector3(0, 0.8, 0))
	)


## Ten thick bars that belly out and end in hooks, two straps round them, a lock in front.
func _cage() -> void:
	for k in range(10):
		var a := TAU * (k + 0.5) / 10.0
		var o := Vector3(cos(a), 0, sin(a))
		var bar := []
		for q: Array in [
			[0.58, 0.24], [0.69, 0.5], [0.72, 0.78], [0.66, 1.04], [0.72, 1.2], [0.8, 1.16]
		]:
			bar.append(o * float(q[0]) + Vector3(0, q[1], 0))
		_rod(bar, [0.06, 0.06, 0.06, 0.06, 0.05, 0.025], 6, vary(COLD_IRON, 0.15))
	for q: Array in [[0.52, 0.745, 0.13], [0.98, 0.72, 0.13]]:
		_hoop(Vector3(0, q[0], 0), q[1], q[2], _shade(COLD_IRON, 1.1), 20, 0.05)
		for k in range(20):
			var a := TAU * (k + 0.5) / 20.0
			var o := Vector3(cos(a), 0, sin(a))
			if o.z > -0.1 and k % 2:
				box(o * (float(q[1]) + 0.005) + Vector3(0, q[0], 0), Vector3.ONE * 0.05, RUST, -a)
	box(Vector3(0, 0.74, 0.77), Vector3(0.1, 0.42, 0.05), COLD_IRON)
	box(Vector3(0, 0.66, 0.83), Vector3(0.24, 0.22, 0.1), _shade(COLD_IRON, 1.6))
	box(Vector3(0, 0.65, 0.885), Vector3(0.05, 0.1, 0.01), DARK)
	_rod(
		[
			Vector3(-0.07, 0.76, 0.83),
			Vector3(-0.06, 0.86, 0.83),
			Vector3(0.06, 0.86, 0.83),
			Vector3(0.07, 0.76, 0.83)
		],
		0.025,
		5,
		COLD_IRON
	)


func _oath_stone(holder: Node, id: String, pos: Array) -> void:
	## Where a gallowglass captain was made: a great boulder with two footprints cut in
	## its worn top, a leaning slab behind with his axe on it, old iron left as gifts.
	begin_out(pos)
	var top := Plane(Vector3(-0.16, 1.0, 0.26).normalized(), 0.64)
	var planes: Array[Plane] = [top, Plane(Vector3.DOWN, 0.4)]
	for k in range(8):
		var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / 8.0
		var n := Vector3(cos(a), rng.randf_range(0.02, 0.4), sin(a)).normalized()
		var wide := Vector3(cos(a) * 1.22, 0, sin(a) * 1.0).length()
		planes.append(Plane(n, wide * rng.randf_range(0.88, 1.06)))
		n = Vector3(cos(a + 0.4), rng.randf_range(0.8, 1.5), sin(a + 0.4) * 1.1).normalized()
		if absf(n.x) > 0.3 or n.z < 0.0:
			planes.append(Plane(n, rng.randf_range(0.84, 0.96)))
	_stone(Transform3D(), planes, _shade(GRANITE, 1.06), 0.09)
	var right := Vector3.UP.cross(Vector3.BACK)
	var up := right.slide(top.normal).normalized().cross(top.normal).normalized()
	up = -up if up.z > 0.0 else up
	for s: float in [-1.0, 1.0]:
		var spot := Vector3(s * 0.2 + 0.02, 0, 0.12 - s * 0.1)
		spot.y = (top.d - top.normal.x * spot.x - top.normal.z * spot.z) / top.normal.y
		var x := up.cross(top.normal).normalized()
		var at := Transform3D(Basis(x, up, top.normal) * Basis(Vector3.BACK, -s * 0.07 - 0.2), spot)
		_cut(at, _sole(s), _shade(GRANITE, 1.4), 0.04)
	# The slab, split from the cliff, leaning as if it listened.
	var m := _lean(Vector3(0.9, 0, -0.95), 0.12, 0.17, -0.08)
	_hewn(
		m,
		[
			Vector2(-0.56, -0.4),
			Vector2(0.56, -0.4),
			Vector2(0.52, 1.3),
			Vector2(0.36, 2.1),
			Vector2(0.02, 2.5),
			Vector2(-0.3, 2.3),
			Vector2(-0.54, 1.5)
		],
		Vector2(-0.2, 0.2),
		_shade(GRANITE, 1.0),
		0,
		0.09
	)
	var face := m.translated_local(Vector3(0, 0, 0.2))
	_cut(face, _poly([[-0.17, 0.5], [-0.09, 0.5], [-0.07, 2.12], [-0.14, 2.12]]), GRANITE)
	var blade := [[-0.15, 1.6], [0.08, 1.58], [0.2, 1.42], [0.28, 1.2]]
	blade += [[0.38, 1.42], [0.42, 1.68], [0.36, 1.94], [0.24, 2.12], [0.18, 1.96], [0.06, 1.86]]
	_cut(face, _poly(blade + [[-0.13, 1.86]]), GRANITE, 0.03)
	_mound(Transform3D(Basis(Vector3.BACK, 0.3), m * Vector3(-0.16, 2.33, 0.0)), 0.24, 0.17, 0.12)
	_offerings()
	var lie := Vector3(-0.2, 0, -0.5)  # snow along the back of its top
	lie.y = (top.d - top.normal.x * lie.x - top.normal.z * lie.z) / top.normal.y - 0.03
	_mound(
		Transform3D(Basis(right, top.normal, right.cross(top.normal)), lie),
		0.5,
		0.24,
		0.08,
		18,
		1.0,
		true
	)
	_drift(0.55, -0.62, 0.7, 0.3, 0.5)
	finish(holder, "LM_%s" % id, b.call("_cyl", 1.1, 1.6), Transform3D(Basis(), Vector3(0, 0.6, 0)))


## The print of a bare foot, heel low and toes up; `s` is which foot.
static func _sole(s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Array in [
		[-0.05, -0.29],
		[0.05, -0.29],
		[0.085, -0.2],
		[0.07, -0.04],
		[0.115, 0.12],
		[0.1, 0.24],
		[0.03, 0.31],
		[-0.06, 0.29],
		[-0.105, 0.2],
		[-0.085, 0.04],
		[-0.08, -0.2]
	]:
		out.append(Vector2(q[0] * s * 1.15, q[1]) * 1.2)
	if s < 0.0:
		out.reverse()
	return out


## Iron given to the stone: a sword let into the ground, a helmet, collars, a spearhead.
func _offerings() -> void:
	var old := Color(0.36, 0.25, 0.19, 0.1)
	var foot := on_ground(-0.96, 1.08, -0.1)
	var tip := foot + Vector3(-0.06, 1.3, -0.2)
	var way := (tip - foot).normalized()
	KIT.beam(st, foot, foot.lerp(tip, 0.78), 0.085, Color(0.4, 0.39, 0.4, 0.1))
	_rod([foot.lerp(tip, 0.76), tip], 0.036, 6, swept(OAK))
	var guard := foot.lerp(tip, 0.78)
	_rod([guard - Vector3(0.2, -0.05, 0), guard, guard + Vector3(0.2, -0.05, 0)], 0.04, 6, old)
	KIT.rock(st, tip + way * 0.03, Vector3.ONE * 0.09, old, rng)
	for q: Array in [[-0.2, 1.2, 0.2], [0.18, 1.16, 0.15]]:
		var ring := []
		for k in range(13):
			var a := TAU * k / 12.0
			var at := Vector2(float(q[0]) + cos(a) * q[2], float(q[1]) + sin(a) * q[2])
			ring.append(on_ground(at.x, at.y, 0.08 - 0.05 * sin(a)))
		_rod(ring, 0.035, 5, vary(old))
	var helm := on_ground(0.6, 1.1, 0.0)
	_rod(
		[
			helm,
			helm + Vector3(0, 0.1, 0),
			helm + Vector3(-0.01, 0.2, -0.02),
			helm + Vector3(-0.02, 0.31, -0.05)
		],
		[0.2, 0.19, 0.14, 0.01],
		9,
		_shade(old, 1.1)
	)


func _strongbox(holder: Node, id: String, pos: Array) -> void:
	## The town's savings: a squat chest more iron than oak, set on a stone step and
	## chained to the foot of the tower.
	begin(pos, _face_out(pos, -12.0))
	for q: Array in [[-0.62, 0.66], [0.03, 0.62], [0.65, 0.6]]:
		var half := Vector3(float(q[1]) * 0.5, 0.22, 0.3)
		_block(Transform3D(Basis(), Vector3(q[0], 0.03, 0.34)), half, vary(GRANITE, 0.12), 0.05)
		half.z = 0.26
		_block(Transform3D(Basis(), Vector3(q[0], 0.04, -0.24)), half, vary(GRANITE, 0.12), 0.05)
	var dark := Color(0.2, 0.1, 0.06, 0.1)
	for y: float in [0.36, 0.63]:
		for z: float in [-0.34, 0.34]:
			_timber(Vector3(-0.74, y, z), Vector3(0.74, y, z), 0.15, 0.27, vary(dark, 0.12))
		_timber(Vector3(0.7, y, -0.38), Vector3(0.7, y, 0.38), 0.13, 0.27, vary(dark, 0.12))
	# The lid: a low vault of staves, and the straps that run over it and down the front.
	var arch := func(t: float, grow: float, x: float) -> Vector3:
		return Vector3(x, 0.79 + (0.33 + grow) * sin(t * PI), (0.43 + grow) * cos(t * PI))
	for k in range(6):
		var t := k / 6.0
		var out: Vector3 = arch.call(t + 0.083, 0.0, 0.0) - Vector3(0, 0.7, 0)
		_face(
			arch.call(t, 0.0, -0.78),
			arch.call(t, 0.0, 0.78),
			arch.call(t + 0.155, 0.0, 0.78),
			arch.call(t + 0.155, 0.0, -0.78),
			vary(_shade(dark, 1.15), 0.14),
			out
		)
		KIT.tri(
			st,
			Vector3(0.78, 0.76, 0),
			arch.call(t, 0.0, 0.78),
			arch.call(t + 0.167, 0.0, 0.78),
			_shade(dark, 0.8),
			Vector3.RIGHT
		)
	var iron := Color(0.33, 0.3, 0.295, 0.1)
	for x: float in [-0.7, -0.32, 0.32, 0.7]:
		_strap(arch, x, 0.17 if absf(x) > 0.5 else 0.14, vary(iron, 0.1))
	for q: Array in [[0.79, 0.11], [0.27, 0.12]]:
		box(Vector3(0, q[0], 0.435), Vector3(1.6, q[1], 0.05), iron)
		box(Vector3(0.79, q[0], 0), Vector3(0.05, q[1], 0.86), iron)
	var plate := Transform3D(Basis(), Vector3(0, 0.6, 0.45))
	_hewn(
		plate,
		[
			Vector2(-0.09, -0.24),
			Vector2(0.09, -0.24),
			Vector2(0.19, -0.06),
			Vector2(0.19, 0.22),
			Vector2(-0.19, 0.22),
			Vector2(-0.19, -0.06)
		],
		Vector2(-0.05, 0.05),
		_shade(iron, 1.35),
		0,
		0.02
	)
	plate.origin.z += 0.05
	var key := [[-0.05, -0.13], [0.05, -0.13], [0.025, 0.0], [0.05, 0.06], [0.0, 0.11]]
	_cut(plate, _poly(key + [[-0.05, 0.06], [-0.025, 0.0]]), iron, 0.012)
	_mound(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(-0.1, 1.09, -0.16)), 0.5, 0.16, 0.09)
	_mound(Transform3D(Basis(), Vector3(-0.72, 0.22, 0.46)), 0.2, 0.12, 0.08, 9)
	# The chain: through a ring on the chest's side, over the snow, to a ring in the tower.
	var hang := []
	var wall := Vector3(1.6, 1.0, 0.12)
	for k in range(9):
		var t := k / 8.0
		var p := Vector3(0.82, 0.62, 0.2).lerp(wall, t)
		hang.append(p + Vector3(0, -0.34, 0.36) * sin(PI * t))
	_chain(hang, 0.24, _shade(iron, 1.25))
	_block(Transform3D(Basis(), wall), Vector3(0.16, 0.16, 0.06), iron, 0.02)
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(1.6, 1.4, 1.0)),
		Transform3D(Basis(), Vector3(0, 0.7, 0))
	)


## One iron strap over the lid and down the front, with its rivets.
func _strap(arch: Callable, x: float, wide: float, iron: Color) -> void:
	var w := wide * 0.5
	for k in range(6):
		var t := k / 6.0
		var out: Vector3 = arch.call(t + 0.083, 0.0, x) - Vector3(x, 0.7, 0)
		_face(
			arch.call(t, 0.035, x - w),
			arch.call(t, 0.035, x + w),
			arch.call(t + 0.167, 0.035, x + w),
			arch.call(t + 0.167, 0.035, x - w),
			_shade(iron, 1.0 + 0.3 * sin(t * PI)),
			out
		)
		var inner: Vector3 = arch.call(t + 0.167, -0.01, x + w)
		_face(
			arch.call(t, 0.035, x + w),
			arch.call(t + 0.167, 0.035, x + w),
			inner,
			arch.call(t, -0.01, x + w),
			_shade(iron, 0.7),
			Vector3.RIGHT
		)
		if k in [1, 2]:
			box(arch.call(t, 0.045, x), Vector3.ONE * 0.05, _shade(iron, 1.7))
	box(Vector3(x, 0.5, 0.435), Vector3(wide, 0.56, 0.06), iron)
	for y: float in [0.36, 0.64]:
		box(Vector3(x, y, 0.47), Vector3(0.055, 0.055, 0.04), _shade(iron, 1.7))


# --- the waypoint -------------------------------------------------------------


func waypoint_stone() -> Mesh:
	## The lamp-stone: a granite boulder split from crown to foot, its halves leaned
	## together and strapped with iron. In the cleft burns an ember behind bars, for this
	## town locks up every flame it has. PLACEHOLDER (issue #177) until World & Levels has
	## one shared waypoint scene.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	rng.seed = 177
	var at: Array = b.z["markers"]["waypoint"]
	var x0: float = at[0]
	var y0: float = float(at[1]) + 3.4  # where build_zone.gd stands it
	# It faces the fixed camera, turned a little so that one of its sides shows too.
	var turn := Basis(Vector3.UP, PI * 0.25 + 0.26)
	xf = Transform3D(turn, w3(x0, y0, b.h_at(x0, y0)))
	var pale := _shade(GRANITE, 0.98)
	_way_foot(pale)
	var one := Transform3D()
	_hewn(  # the foot of the left half, then of the right
		one,
		[
			Vector2(-0.64, -0.3),
			Vector2(-0.02, -0.3),
			Vector2(-0.02, 1.27),
			Vector2(-0.52, 1.24),
			Vector2(-0.62, 0.5)
		],
		Vector2(-0.34, 0.44),
		pale,
		2,
		0.06
	)
	_hewn(
		one,
		[
			Vector2(0.02, -0.3),
			Vector2(0.62, -0.3),
			Vector2(0.62, 0.4),
			Vector2(0.53, 1.25),
			Vector2(0.02, 1.27)
		],
		Vector2(-0.32, 0.42),
		_shade(pale, 0.93),
		2,
		0.06
	)
	_hewn(  # and the two shoulders that lean in over the ember
		one,
		[
			Vector2(-0.53, 1.2),
			Vector2(-0.29, 1.2),
			Vector2(-0.05, 2.15),
			Vector2(-0.03, 2.72),
			Vector2(-0.16, 2.88),
			Vector2(-0.36, 2.76),
			Vector2(-0.46, 2.2)
		],
		Vector2(-0.32, 0.42),
		pale,
		3,
		0.07
	)
	_hewn(
		one,
		[
			Vector2(0.29, 1.2),
			Vector2(0.54, 1.2),
			Vector2(0.47, 1.95),
			Vector2(0.37, 2.44),
			Vector2(0.16, 2.56),
			Vector2(0.04, 2.45),
			Vector2(0.05, 2.15)
		],
		Vector2(-0.28, 0.39),
		_shade(pale, 0.9),
		3,
		0.07
	)
	# The cleft is black with a hundred years of soot.
	var soot := Color(0.03, 0.026, 0.026, 0.1)
	KIT.quad(
		st,
		Vector3(-0.34, 1.2, -0.1),
		Vector3(0.34, 1.2, -0.1),
		Vector3(0.06, 2.4, -0.1),
		Vector3(-0.06, 2.4, -0.1),
		soot,
		Vector3.BACK
	)
	for s: float in [-1.0, 1.0]:
		KIT.quad(
			st,
			Vector3(s * 0.28, 1.2, 0.34),
			Vector3(s * 0.28, 1.2, -0.1),
			Vector3(s * 0.04, 2.15, -0.1),
			Vector3(s * 0.04, 2.15, 0.34),
			soot,
			Vector3(-s, -0.3, 0)
		)
		_rod([Vector3(s * 0.13, 1.22, 0.39), Vector3(s * 0.13, 2.2, 0.38)], 0.034, 6, COLD_IRON)
	for y: float in [1.37, 1.86]:
		_rod([Vector3(-0.28, y, 0.4), Vector3(0.28, y, 0.4)], 0.028, 6, COLD_IRON)
	_girdle(2.24, 0.45, 0.15)
	_plait(Transform3D(Basis(), Vector3(0, 0.78, 0.448)), 0.53, 0.34, pale)
	var cap := Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-0.22, 2.76, 0.03))
	_mound(cap, 0.2, 0.32, 0.09, 16, 0.7)
	cap = Transform3D(Basis(Vector3.BACK, -0.3), Vector3(0.25, 2.46, 0.03))
	_mound(cap, 0.18, 0.28, 0.08, 16, 0.7)
	# The node stands unturned: take the turn back into the mesh.
	var raw := st.commit()
	st = SurfaceTool.new()
	st.append_from(raw, 0, Transform3D(turn, Vector3.ZERO))
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	b.save_res(mesh, "mesh_waypoint_stone")
	return mesh


## It stands on two steps: a ring of split flags level with the court, one long gone, and
## on them a course of heavy stones worn down by knees.
func _way_foot(pale: Color) -> void:
	var from := 0.0
	var k := 0
	while from < TAU - 0.01:
		var to := from + rng.randf_range(0.4, 0.74)
		if TAU - to < 0.4:
			to = TAU
		var turn := Vector2(from, to)
		from = to
		k += 1
		if k == 7:
			continue
		var rim := Vector2(rng.randf_range(0.72, 0.8), rng.randf_range(1.5, 1.75))
		_arc(rim, turn, Vector2(-0.2, rng.randf_range(0.08, 0.13)), vary(pale, 0.14), 0.05)
	for i in range(8):
		var turn := Vector2(i + 0.3, i + 1.3) * TAU / 8.0
		var rim := Vector2(0.3, rng.randf_range(0.78, 0.86))
		_arc(rim, turn, Vector2(-0.1, rng.randf_range(0.22, 0.29)), vary(pale, 0.12), 0.06)


## An iron strap round both halves at height y, `a` wide each way, with its wedges.
func _girdle(y: float, a: float, tall: float) -> void:
	var z := 0.43
	box(Vector3(0, y, z), Vector3(a * 2.0, tall, 0.05), COLD_IRON)
	box(Vector3(a, y, 0.06), Vector3(0.05, tall, z * 2.0 - 0.1), _shade(COLD_IRON, 0.8))
	box(Vector3(0, y + tall * 0.5, z - 0.01), Vector3(a * 2.0, 0.014, 0.06), _shade(COLD_IRON, 2.0))
	for x: float in [-0.8, -0.3, 0.3, 0.8]:
		box(Vector3(a * x, y, z + 0.03), Vector3(0.06, 0.06, 0.03), _shade(COLD_IRON, 2.0))
