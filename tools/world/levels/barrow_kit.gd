extends RefCounted
## Reusable tomb and cave meshes for dress_barrow.gd (World & Levels tool, not
## shipped): hewn limestone blocks, cave walls lofted along the walk mask, iron
## lantern cages, dripstone and bones.
##
## References: the Barrowdeep concept pack (PR 129), Loughcrew and Newgrange
## orthostats, Dunmore Cave dripstone. Original work.

const WALL_STEP := 0.5
const WALL_ROWS := 11
## Plan direction the camera looks in.
const AWAY := Vector2(-0.7071, 0.7071)

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder


func hewn(
	st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, rough := 0.14, top := Color.BLACK
) -> void:
	## A weathered block: a box with worn corners and split faces, flat shaded.
	## Upward faces take `top` (snow, moss) unless it is left black.
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 2.0
	var cuts := 2 if size.length() > 1.4 else 1
	cube.subdivide_width = cuts
	cube.subdivide_height = cuts
	cube.subdivide_depth = cuts
	var arr := cube.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nz: FastNoiseLite = b.noise2
	var seed_v := Vector3(rng.randf(), rng.randf(), rng.randf()) * 90.0
	var pts := PackedVector3Array()
	for v in verts:
		# Knock the corners off, then split the faces with noise.
		var q := v.lerp(v.normalized() * 1.2, 0.2) * size * 0.5
		var k := 1.0 + rough * 2.4 * nz.get_noise_3dv(q * 5.0 + seed_v)
		pts.append(q * k)
	st.set_smooth_group(-1)
	for i in range(0, ids.size(), 3):
		var p0 := pts[ids[i]]
		var p1 := pts[ids[i + 1]]
		var p2 := pts[ids[i + 2]]
		var foot := clampf((p0.y + p1.y + p2.y) / 3.0 / maxf(size.y, 0.01) + 0.5, 0.0, 1.0)
		var shade := lerpf(0.62, 1.05, foot) * rng.randf_range(0.92, 1.06)
		var f := col * Color(shade, shade, shade)
		var nrm := (xf.basis * (p2 - p0).cross(p1 - p0)).normalized()
		if top != Color.BLACK:
			f = f.lerp(top, smoothstep(0.75, 0.95, nrm.y))
		st.set_color(f)
		for p in [p0, p1, p2]:
			st.add_vertex(xf * p)


func clint(st: SurfaceTool, size: Vector3, col: Color, top: Color) -> void:
	## A flat slab split on its joints: an uneven four- to six-sided outline, a
	## worn lip and a level top. Base at y = 0.
	var ring: Array[Vector2] = []
	for q in [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]:
		var c := Vector2(float(q[0]) * size.x, float(q[1]) * size.z)
		if rng.randf() < 0.4:
			# A corner has broken away.
			var bite := rng.randf_range(0.18, 0.4)
			var along := Vector2(-signf(c.x) * bite, 0.0)
			var down := Vector2(0.0, -signf(c.y) * bite)
			var first := c.x * c.y > 0.0
			ring.append(c + (down if first else along))
			ring.append(c + (along if first else down))
		else:
			ring.append(c * rng.randf_range(0.93, 1.02))
	st.set_smooth_group(-1)
	var n := ring.size()
	for k in range(n):
		var a := ring[k]
		var c := ring[(k + 1) % n]
		var lip := 0.05
		var ai := a - a.normalized() * lip
		var ci := c - c.normalized() * lip
		var y := size.y
		var lo := [Vector3(a.x, 0, a.y), Vector3(c.x, 0, c.y)]
		var mid := [Vector3(a.x, y - 0.035, a.y), Vector3(c.x, y - 0.035, c.y)]
		var hi := [Vector3(ai.x, y, ai.y), Vector3(ci.x, y, ci.y)]
		st.set_color(col * 0.6)
		for v in [lo[0], lo[1], mid[1], lo[0], mid[1], mid[0]]:
			st.add_vertex(v)
		st.set_color(col * 1.1)
		for v in [mid[0], mid[1], hi[1], mid[0], hi[1], hi[0]]:
			st.add_vertex(v)
		st.set_color(top)
		for v in [hi[0], hi[1], Vector3(0, y + 0.01, 0)]:
			st.add_vertex(v)


func wall_chains(level: float) -> Array:
	## The outline of the floor under the roof, as ordered point lists: marching
	## squares on the walk mask's signed distance at `level` metres off the floor.
	var next := {}
	var starts := {}
	for y in range(b.by0, b.by1):
		for x in range(b.bx0, b.bx1):
			var i: int = b.idx(x, y)
			if absf(float(b.sd_walk[i])) > 3.0 or b.sd_under[i] > b.sd_open[i]:
				continue
			var pc := [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]
			var v := []
			for q in pc:
				v.append(float(b.sd_walk[b.idx(int(q.x), int(q.y))]) - level)
			var into: Array[Vector2] = []
			var out: Array[Vector2] = []
			for e in range(4):
				var a: float = v[e]
				var c: float = v[(e + 1) % 4]
				if (a <= 0.0) == (c <= 0.0):
					continue
				var cut := (pc[e] as Vector2).lerp(pc[(e + 1) % 4], a / (a - c))
				if a <= 0.0:
					into.append(cut)
				else:
					out.append(cut)
			for k in range(mini(into.size(), out.size())):
				var ka := Vector2i((into[k] * 1000.0).round())
				next[ka] = [into[k], out[k]]
				starts[Vector2i((out[k] * 1000.0).round())] = true
	var chains := []
	var heads := next.keys().filter(func(k: Vector2i) -> bool: return not starts.has(k))
	heads.append_array(next.keys())
	for h in heads:
		if not next.has(h):
			continue
		var pts: Array[Vector2] = [next[h][0]]
		var at: Vector2i = h
		while next.has(at):
			var seg: Array = next[at]
			next.erase(at)
			pts.append(seg[1])
			at = Vector2i(((seg[1] as Vector2) * 1000.0).round())
		if pts.size() > 3:
			chains.append(_resample(pts, WALL_STEP))
	return chains


func _resample(pts: Array[Vector2], step: float) -> Array[Vector2]:
	var out: Array[Vector2] = [pts[0]]
	var left := step
	for i in range(pts.size() - 1):
		var a := pts[i]
		var c := pts[i + 1]
		var d := a.distance_to(c)
		var t := left
		while t <= d:
			out.append(a.lerp(c, t / maxf(d, 1e-6)))
			t += step
		left = t - d
	out.append(pts[pts.size() - 1])
	return out


func outward(p: Vector2) -> Vector2:
	var e := 0.6
	var g := Vector2(
		b.lerp_field(b.sd_walk, p.x + e, p.y) - b.lerp_field(b.sd_walk, p.x - e, p.y),
		b.lerp_field(b.sd_walk, p.x, p.y + e) - b.lerp_field(b.sd_walk, p.x, p.y - e)
	)
	return g.normalized()


func wall_top(p: Vector2, n: Vector2) -> float:
	## Height of the rock behind a wall point over the floor in front of it (the
	## builder already keeps the camera side low, so walls there are only a kerb).
	var q := p + n * 2.4
	var f := p - n * 0.6
	var top := maxf(0.2, float(b.h_at(q.x, q.y)) - float(b.h_at(f.x, f.y)))
	if n.dot(AWAY) >= 0.0:
		return top
	# A wall that slants past the camera's view: the rock is measured well behind its
	# face, so the face itself could still stand up in front of the floor.
	var back := 0.0
	while back < 8.0 and float(b.lerp_field(b.sd_walk, q.x, q.y)) > 0.0:
		back += 0.25
		q = p + n * 0.6 + AWAY * back
	return minf(top, 0.3 + back * 0.6)


func wall_column(
	p: Vector2, n: Vector2, tall: float, col: Color, cap: Color, rub := 0.0, rubbed := Color.WHITE
) -> Array:
	## One vertical strip of cave wall: [position, colour, rub] from below the floor to
	## the rock behind, with bedding ledges, hollows and a lean away from the room.
	## `rub` (0..1) is how far passing hands and shoulders have worn its foot pale.
	var nz: FastNoiseLite = b.noise
	var n2: FastNoiseLite = b.noise2
	var f := p - n * 0.4
	var base: float = b.h_at(f.x, f.y)
	var out := []
	var body := smoothstep(0.8, 3.0, tall)
	for r in range(WALL_ROWS):
		var t := float(r) / (WALL_ROWS - 1)
		var y := lerpf(-0.35, tall, t)
		var bulge := 1.1 * nz.get_noise_3d(p.x * 3.4, y * 5.0, p.y * 3.4)
		var ledge := 0.6 * n2.get_noise_3d(p.x * 0.7, y * 7.0, p.y * 0.7)
		# Kept in front of the terrain's own rise, or its black rock shows through.
		var o := minf(0.15 + t * 0.75 + maxf(-0.35, (bulge + ledge) * body), 0.6 + t * 0.7)
		var g := 0.72 + 0.5 * (n2.get_noise_3d(p.x * 1.4, y * 3.0, p.y * 1.4) * 0.5 + 0.5)
		# Contact shade at the foot and the roof's dark at the top.
		g *= lerpf(0.55, 1.0, smoothstep(-0.2, 0.7, y))
		var c := col * Color(g, g, g)
		c = c.lerp(cap, smoothstep(0.72, 1.0, t) * body * 0.75)
		var q := p + n * o
		# Ragged on top, and fading out along the wall, like any handled stone.
		var reach := 2.2 + 0.9 * n2.get_noise_2d(p.x * 2.0, p.y * 2.0)
		var worn := rub * (1.0 - smoothstep(reach - 0.6, reach + 0.7, y))
		c = c.lerp(rubbed * (0.84 + 0.26 * g), worn * 0.92)
		out.append([Vector3(q.x, base + y, -q.y), c, worn])
	var back := p + n * 3.0
	out.append(
		[Vector3(back.x, maxf(base + tall, b.h_at(back.x, back.y)) + 0.05, -back.y), cap, 0.0]
	)
	return out


func cage(
	iron: SurfaceTool,
	glow: SurfaceTool,
	at: Vector3,
	size: float,
	tip: Basis,
	col := Color(0.11, 0.1, 0.1)
) -> void:
	## An iron lantern cage about 0.6 m tall, `at` its hook: six bowed bars, three
	## hoops, a cap. With `glow` the last of a flame sits in it.
	var r := 0.23 * size
	var h := 0.6 * size
	var xf := Transform3D(tip, at)
	for k in range(6):
		var a := TAU * k / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		var pts := [
			xf * Vector3(0, -0.06, 0),
			xf * (d * r * 0.8 + Vector3(0, -0.16 * size, 0)),
			xf * (d * r + Vector3(0, -h * 0.55, 0)),
			xf * (d * r * 0.7 + Vector3(0, -h, 0))
		]
		b.call("_tube", iron, pts, [0.018, 0.02, 0.02, 0.018], col, col, 4)
	for q in [[0.16 * size, 0.82], [h * 0.55, 1.02], [h, 0.72]]:
		var ring := []
		for k in range(9):
			var a := TAU * k / 8.0
			ring.append(xf * Vector3(cos(a) * r * q[1], -float(q[0]), sin(a) * r * q[1]))
		var rad := []
		rad.resize(9)
		rad.fill(0.02)
		b.call("_tube", iron, ring, rad, col, col, 4)
	b.call(
		"_tube",
		iron,
		[xf * Vector3(0, -0.2 * size, 0), xf * Vector3(0, -0.04, 0), xf * Vector3(0, 0.12, 0)],
		[r * 0.7, 0.05, 0.015],
		col,
		col,
		6
	)
	if glow != null:
		b.call(
			"_blob",
			glow,
			xf * Vector3(0, -h * 0.62, 0),
			Vector3(0.09, 0.15, 0.09) * size,
			Color(1.0, 0.62, 0.26),
			0.25,
			0
		)


func dripstone(st: SurfaceTool, r: float, tall: float, col: Color) -> void:
	## A cluster of stalagmites round one broken column, smooth and ribbed.
	for k in range(5):
		var a := TAU * k / 5.0 + rng.randf()
		var main := k == 0
		var off := Vector3.ZERO if main else Vector3(cos(a), 0, sin(a)) * r * 0.95
		var h := tall if main else tall * rng.randf_range(0.18, 0.5)
		var w := r * 0.72 if main else r * rng.randf_range(0.25, 0.42)
		var pts := []
		var rad := []
		for i in range(8):
			var t := i / 7.0
			pts.append(off + Vector3(0, h * t - 0.15, 0))
			var rib := 1.0 + 0.16 * sin(t * h * 9.0 + a)
			rad.append(w * (1.0 - pow(t, 1.6) * (0.62 if main else 0.93)) * rib)
		b.call("_tube", st, pts, rad, col * Color(0.6, 0.6, 0.62), col, 9)
		# Close the top.
		b.call(
			"_blob",
			st,
			pts[7],
			Vector3(rad[7], rad[7] * 0.6, rad[7]) * 1.05,
			col * Color(1.1, 1.1, 1.08),
			0.15,
			0
		)


func bones(st: SurfaceTool, count: int, spread: float) -> void:
	var col := Color(0.52, 0.47, 0.38)
	for k in range(count):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * spread
		var p := Vector3(cos(a) * d, 0.05 + 0.18 * rng.randf() * (1.0 - d / spread), sin(a) * d)
		var c := col * Color.WHITE.lerp(Color(0.6, 0.58, 0.55), rng.randf())
		if k % 5 == 0:
			b.call("_blob", st, p + Vector3(0, 0.07, 0), Vector3(0.11, 0.12, 0.14), c, 0.15, 0)
			continue
		var y := rng.randf() * TAU
		var dir := Vector3(cos(y), rng.randf_range(-0.15, 0.15), sin(y))
		var half := dir * rng.randf_range(0.12, 0.24)
		b.call(
			"_tube",
			st,
			[p - half, p - half * 0.8, p + half * 0.8, p + half],
			[0.035, 0.018, 0.018, 0.035],
			c,
			c,
			4
		)
