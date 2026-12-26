extends RefCounted
## Reusable mountain meshes for dress_mountain.gd (World & Levels tool, not
## shipped): wide moor-grass and heather tufts, faceted granite, bare winter
## twig crowns, eroded peat hags as one cut bank, and the round beacon tower.
##
## References: the Slieve Morne concept packs in docs/art/inspiration/
## (2026-12-20-act2-slieve-morne-the-gap, 2026-12-21-act2-slieve-morne-cold-beacon).
## Original work.

const GRASS_SHADER := "res://assets/shaders/world/moor_grass.gdshader"

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder


func grass_mat(key: String, sway: float, drift: float) -> Material:
	if b.mats.has(key):
		return b.mats[key]
	var m := ShaderMaterial.new()
	m.resource_name = key
	m.shader = load(GRASS_SHADER) as Shader
	m.set_shader_parameter("sway_strength", sway)
	m.set_shader_parameter("hue_drift", drift)
	b.mats[key] = m
	return m


func tuft(name: String, root: Color, tips: Array, o: Dictionary) -> Mesh:
	## A patch of `clumps` tussocks inside radius `patch`, each a fountain of thin
	## blades arching outward: root colour in the heart, one of `tips` at the ends.
	rng.seed = int(o["seed"])
	var tall: float = o["tall"]
	var arch: float = o.get("arch", 0.7)
	var width: float = o.get("width", 0.022)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in range(int(o["clumps"])):
		var ca := rng.randf() * TAU
		var cr := sqrt(rng.randf()) * float(o["patch"])
		var heart := Vector3(cos(ca) * cr, 0.0, sin(ca) * cr)
		var size := rng.randf_range(0.65, 1.1)
		for k in range(int(o["blades"])):
			var a := rng.randf() * TAU
			var dir := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-dir.z, 0.0, dir.x) * width * rng.randf_range(0.7, 1.3)
			var h := tall * size * rng.randf_range(0.6, 1.1)
			var lean := h * arch * rng.randf_range(0.25, 1.1)
			var p0 := heart + dir * 0.05
			var p1 := p0 + dir * lean * 0.26 + Vector3.UP * h * 0.52
			var p2 := p0 + dir * lean + Vector3.UP * h * rng.randf_range(0.75, 1.0)
			var tip: Color = tips[rng.randi_range(0, tips.size() - 1)]
			var mid := root.lerp(tip, 0.6)
			# Two triangles, a leaf pinched at the root: the foot is lost in the
			# tussock, so a third one there is drawn for nothing.
			var cols := [root, mid, mid, tip]
			var pts := [p0, p1 + side * 0.9, p1 - side * 0.9, p2]
			for i in [0, 1, 2, 2, 1, 3]:
				st.set_color(cols[i])
				st.add_vertex(pts[i])
	var m := grass_mat(name, float(o.get("sway", 0.16)), float(o.get("drift", 0.55)))
	return b.call("_finish", st, m, "mesh_%s" % name)


func rock(
	st: SurfaceTool, c: Vector3, r: Vector3, col: Color, snow: Color, cap: float, bed := -INF
) -> void:
	## A split granite boulder: a sphere cut back by random planes, so it has flat
	## faces and hard edges. Upward faces take `snow` when cap > 0. Nothing is made of
	## it below `bed`, the height it is sunk to.
	var sphere := SphereMesh.new()
	sphere.radial_segments = 14 if r.x > 0.3 else 7
	sphere.rings = 8 if r.x > 0.3 else 4
	sphere.radius = 1.0
	sphere.height = 2.0
	var arr := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var planes := [[Vector3(rng.randf_range(-0.5, 0.5), 1, rng.randf_range(-0.5, 0.5)), 0.8]]
	for k in range(9):
		var n := Vector3(rng.randfn(), rng.randfn() * 0.7, rng.randfn()).normalized()
		planes.append([n, rng.randf_range(0.6, 0.88)])
	var pts := PackedVector3Array()
	for v in verts:
		var k := 1.0
		for pl in planes:
			var d: float = v.dot((pl[0] as Vector3).normalized())
			if d > 0.01:
				k = minf(k, float(pl[1]) / d)
		pts.append(c + Vector3(v.x * r.x, v.y * r.y, v.z * r.z) * k)
	st.set_smooth_group(-1)
	for i in range(0, ids.size(), 3):
		var p0 := pts[ids[i]]
		var p1 := pts[ids[i + 1]]
		var p2 := pts[ids[i + 2]]
		var nrm := (p2 - p0).cross(p1 - p0)
		if nrm.length_squared() < 1e-12 or maxf(p0.y, maxf(p1.y, p2.y)) < bed:
			continue  # a pole's empty triangle, or a face under the ground
		nrm = nrm.normalized()
		var foot := clampf((((p0 + p1 + p2) / 3.0).y - c.y) / maxf(r.y, 0.01) * 0.5 + 0.5, 0.0, 1.0)
		var shade := lerpf(0.6, 1.05, foot) * (0.92 + 0.12 * rng.randf())
		var f := col * Color(shade, shade, shade)
		f = f.lerp(snow, cap * smoothstep(0.8, 0.95, nrm.y))
		st.set_color(f)
		for p in [p0, p1, p2]:
			st.add_vertex(p)


func menhir(st: SurfaceTool, tall: float, half: float, col: Color, snow: Color) -> void:
	## One rough-hewn standing stone: a leaning, tapering slab with an uneven
	## seven-sided section and a slanted, snow-dusted top.
	var sides := 7
	var levels := 9
	var girth := []
	for k in range(sides):
		girth.append(rng.randf_range(0.8, 1.12))
	var rings := []
	for i in range(levels + 1):
		var t := float(i) / levels
		var w := half * (1.12 - 0.5 * t * t) * (0.55 if i == levels else 1.0)
		var ring := []
		for k in range(sides):
			var a := TAU * k / sides
			var g: float = float(girth[k]) * rng.randf_range(0.93, 1.07)
			var slant := 0.18 * cos(a) * smoothstep(0.7, 1.0, t)
			ring.append(
				Vector3(cos(a) * w * g + t * 0.16, t * tall + slant - 0.1, sin(a) * w * g * 0.55)
			)
		rings.append(ring)
	st.set_smooth_group(-1)
	for i in range(levels):
		for k in range(sides):
			var k2 := (k + 1) % sides
			var shade := lerpf(0.72, 1.08, float(i) / levels) * rng.randf_range(0.92, 1.05)
			st.set_color(col * Color(shade, shade, shade))
			for v in [
				rings[i][k],
				rings[i][k2],
				rings[i + 1][k2],
				rings[i][k],
				rings[i + 1][k2],
				rings[i + 1][k]
			]:
				st.add_vertex(v)
	var top := Vector3.ZERO
	for v in rings[levels]:
		top += (v as Vector3) / sides
	st.set_color(col.lerp(snow, 0.8))
	for k in range(sides):
		for v in [rings[levels][k], rings[levels][(k + 1) % sides], top + Vector3.UP * 0.05]:
			st.add_vertex(v)


func ice_crust(st: SurfaceTool, tall: float, half: float) -> void:
	## Rime feathers blown on to the stone's sides and icicles off its shoulders,
	## with a ring of frost needles pushing out of the ground at its foot.
	for k in range(90):
		var a := rng.randf() * TAU
		var y := tall * sqrt(rng.randf())
		var at := Vector3(cos(a) * half * 1.0, y, sin(a) * half * 0.58)
		var to := at + Vector3(0.1 + cos(a) * 0.08, -rng.randf_range(0.12, 0.4), sin(a) * 0.08)
		_sliver(st, at, to, 0.035, Color(0.62, 0.76, 0.92))
	for k in range(140):
		var a := rng.randf() * TAU
		var d := half + 0.15 + sqrt(rng.randf()) * 1.5
		var at := Vector3(cos(a) * d, 0.12, sin(a) * d)
		var out := Vector3(cos(a), rng.randf_range(0.6, 1.6), sin(a)).normalized()
		_sliver(
			st, at, at + out * rng.randf_range(0.12, 0.42) * (2.2 - d), 0.03, Color(0.6, 0.74, 0.9)
		)


func twigs(
	st: SurfaceTool, base: Vector3, tip: Vector3, reach: float, flag: Vector3, col: Color
) -> void:
	## A spray of fine bare twigs along a limb, swept with the wind. Thin
	## triangles, so the crown is mostly air, as in the winter trees of the pack.
	for k in range(9):
		var from := base.lerp(tip, rng.randf_range(0.35, 1.0))
		var out := (tip - base).normalized() * 0.7
		out += Vector3(rng.randfn(), rng.randfn() * 0.6 + 0.35, rng.randfn()) * 0.55
		out = (out.normalized() + flag * 0.5).normalized()
		var mid := from + out * reach * rng.randf_range(0.3, 0.55)
		var c := col * Color(1, 1, 1).lerp(Color(1.35, 1.3, 1.25), rng.randf())
		_sliver(st, from, mid, 0.022, c)
		for j in range(4):
			var o2 := (
				(out + Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()) * 0.5).normalized()
			)
			var s := from.lerp(mid, rng.randf_range(0.3, 1.0))
			_sliver(st, s, s + (o2 + flag * 0.4) * reach * rng.randf_range(0.2, 0.42), 0.014, c)


func needles(st: SurfaceTool, c: Vector3, r: float) -> void:
	## A Scots pine needle pad: a flat-bottomed puff of short dark needles, lit
	## from above, ragged at the rim.
	for k in range(46):
		var d := Vector3(rng.randfn(), absf(rng.randfn()) * 0.55 - 0.12, rng.randfn()).normalized()
		var from := c + Vector3(rng.randfn(), rng.randfn() * 0.3, rng.randfn()) * r * 0.35
		var to := from + d * r * rng.randf_range(0.45, 0.85)
		var lit := clampf((to.y - c.y) / r + 0.35, 0.0, 1.0)
		var col := Color(0.035, 0.06, 0.04).lerp(
			Color(0.13, 0.18, 0.1), lit * rng.randf_range(0.6, 1)
		)
		_sliver(st, from, to, r * 0.075, col)


func _sliver(st: SurfaceTool, a: Vector3, c: Vector3, w: float, col: Color) -> void:
	var side := (c - a).cross(Vector3(0.55, 0.6, 0.55)).normalized() * w
	st.set_color(col)
	for v in [a - side, a + side, c]:
		st.add_vertex(v)


func hag(length: float, half: float, seed_i: int, p: Dictionary) -> Dictionary:
	## One eroded peat hag: a bank lofted along its length with a wet black cut
	## face, undercut at the foot, a torn overhanging lip of turf and a rough
	## heather crown that slumps to the ground at both ends. Returns the surface
	## tool and `crown` spots (local) for planting grass on top.
	rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	var ring_cols := []
	var crown := []
	var n := maxi(8, int(length / 0.3))
	var nz: FastNoiseLite = b.noise2
	for i in range(n + 1):
		var t := float(i) / n
		var u := (t - 0.5) * length
		var e := absf(t - 0.5) * 2.0
		var body := sqrt(maxf(0.0, 1.0 - pow(e, 5.0)))
		var h := lerpf(0.12, 1.25 + 0.2 * nz.get_noise_2d(u * 5.0, seed_i), body)
		var bow := nz.get_noise_2d(u * 2.0, seed_i + 50.0) * half * 0.5
		var ring := []
		var cols := []
		for side in [-1.0, 1.0]:
			var tear := nz.get_noise_2d(u * 11.0, seed_i + side * 31.0)
			var bite := nz.get_noise_2d(u * 6.0, seed_i + side * 77.0)
			var w := half * body * (0.92 + 0.22 * bite)
			var prof := [
				[w * 1.22 + 0.1, -0.15, p["peat"]],
				[w * 1.02, h * 0.16, p["peat"]],
				[w * 0.86, h * 0.45, p["peat_lit"]],
				[w * 0.84 + tear * 0.08, h * 0.8, p["peat"]],
				[w * (1.06 + 0.22 * tear), h * 0.86, p["root"]],
				[w * (1.0 + 0.2 * tear), h * 1.02, p["turf"]],
				[w * 0.55, h * 1.12, p["turf"]],
			]
			if side > 0.0:
				prof.reverse()
			for q in prof:
				ring.append(Vector3(u, q[1], bow + side * float(q[0])))
				var g := 0.85 + 0.35 * (nz.get_noise_2d(u * 14.0, float(q[1]) * 30.0) + 0.3)
				cols.append((q[2] as Color) * Color(g, g, g))
		rings.append(ring)
		ring_cols.append(cols)
		if body > 0.6:
			for k in range(4):
				var z := bow + rng.randf_range(-0.85, 0.85) * half * body
				crown.append(Vector3(u + rng.randf_range(-0.15, 0.15), h * 1.0, z))
	for i in range(n):
		for k in range(rings[i].size() - 1):
			var idx := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
			for q in idx:
				st.set_color(ring_cols[q[0]][q[1]])
				st.add_vertex(rings[q[0]][q[1]])
	return {"st": st, "crown": crown}


func cut_bank(st: SurfaceTool, pts: Array, face: float, p: Dictionary) -> void:
	## A turf cutting's working face along `pts` ([position, outward, angle]): two
	## stepped spits of black peat with vertical spade marks, a root band and a
	## torn lip of scraw running back into the hillside. Gaps in `pts` stay open.
	var nz: FastNoiseLite = b.noise2
	var prev := []
	var prev_a := 0.0
	for i in range(pts.size()):
		var q: Array = pts[i]
		var at: Vector3 = q[0]
		var out: Vector3 = q[1]
		var a: float = q[2]
		var cut := 0.1 * nz.get_noise_2d(a * 260.0, 3.0)
		var tear := nz.get_noise_2d(a * 90.0, 40.0)
		var slump := smoothstep(0.25, 0.6, nz.get_noise_2d(a * 22.0, 90.0))
		var h := face * (1.0 + 0.12 * tear) * (1.0 - 0.45 * slump)
		# Each run of the face peters out at its ends instead of stopping square.
		for step in range(1, 6):
			for j in [i - step, i + step]:
				var broken: bool = j < 0 or j >= pts.size()
				if not broken:
					broken = absf(float(pts[j][2]) - a) > 0.03 * step
				if broken:
					h = minf(h, face * step / 6.0)
		var prof := [
			[-0.35 - slump * 0.9, -0.25, p["peat"]],
			[-0.12 + cut - slump * 0.5, h * 0.42, p["peat_lit"]],
			[0.22 + cut, h * 0.46, p["peat"]],
			[0.34 + cut * 0.7, h * 0.84, p["peat_lit"]],
			[0.16 + tear * 0.25, h * 0.9, p["root"]],
			[0.24 + tear * 0.25, h * 1.04, p["turf"]],
			[1.5, h * 1.08, p["turf"]],
			[4.0, h * 0.7, p["turf"]],
		]
		var ring := []
		for k in prof:
			var g := 0.8 + 0.5 * absf(nz.get_noise_2d(a * 300.0, float(k[1]) * 20.0))
			ring.append(
				[
					at + out * float(k[0]) + Vector3.UP * float(k[1]),
					(k[2] as Color) * Color(g, g, g)
				]
			)
		if not prev.is_empty() and a - prev_a < 0.06:
			for k in range(ring.size() - 1):
				for v in [prev[k], ring[k], ring[k + 1], prev[k], ring[k + 1], prev[k + 1]]:
					st.set_color(v[1])
					st.add_vertex(v[0])
		prev = ring
		prev_a = a


func round_tower(st: SurfaceTool, p: Dictionary) -> void:
	## A squat round drystone tower: battered foot, long flat slabs in uneven
	## courses with dark gaps between them, a corbelled parapet with a fallen gap,
	## and a lintelled door on local +z.
	var r0: float = p["radius"]
	var tall: float = p["tall"]
	var y := 0.0
	var course := 0
	while y < tall:
		var ch := rng.randf_range(0.24, 0.42)
		var t := y / tall
		var r := r0 + 0.55 * (1.0 - smoothstep(0.0, 0.35, t)) - 0.12 * t
		var a := rng.randf() * 0.4
		var end := a + TAU
		while a < end - 0.04:
			var w := minf(rng.randf_range(0.45, 1.15), (end - a) * r)
			var am := a + w * 0.5 / r
			a += w / r
			if y < 1.9 and absf(wrapf(am, -PI, PI)) < 0.2:
				continue
			var g := rng.randf()
			var col: Color = (p["stone"] as Color).lerp(p["stone_dark"], g * 0.6)
			col = col.lerp(p["damp"], (1.0 - smoothstep(0.0, 0.22, t)) * 0.55)
			col = col.lerp(p["soot"], smoothstep(0.86, 1.0, t) * 0.45 * rng.randf())
			if rng.randf() < 0.12:
				col = col.lerp(p["lichen"], 0.35)
			var rot := Basis(Vector3.UP, am + rng.randf_range(-0.03, 0.03))
			var out := r - 0.25 + rng.randf_range(-0.05, 0.07)
			var size := Vector3(w * 1.02 - 0.03, ch - 0.03, 0.55)
			(p["box"] as Callable).call(
				st, Transform3D(rot, rot * Vector3(0, y + ch * 0.5, out)), size, col, 0.0
			)
		y += ch
		course += 1
	# The dark core behind the joints, and the roof with drifted snow.
	var core := CylinderMesh.new()
	core.top_radius = r0 - 0.42
	core.bottom_radius = r0
	core.height = tall
	core.radial_segments = 20
	core.rings = 1
	var arr := core.get_mesh_arrays()
	var cv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in arr[Mesh.ARRAY_INDEX]:
		var v: Vector3 = cv[i] + Vector3(0, tall * 0.5, 0)
		st.set_color(
			p["snow"] if v.y > tall - 0.05 and Vector2(v.x, v.z).length() < 0.1 else p["soot"]
		)
		st.add_vertex(v)
	# Corbel course and parapet; three merlons have fallen on the weather side.
	for k in range(22):
		var a := TAU * k / 22.0
		var rot := Basis(Vector3.UP, a)
		var stone: Color = (p["stone"] as Color).lerp(p["stone_dark"], rng.randf() * 0.5)
		(p["box"] as Callable).call(
			st,
			Transform3D(rot, rot * Vector3(0, tall + 0.12, r0 - 0.12)),
			Vector3(0.9, 0.26, 0.75),
			stone,
			0.0
		)
		if k in [9, 10, 11] or k % 2 == 1 and k in [3, 15]:
			continue
		(p["box"] as Callable).call(
			st,
			Transform3D(rot, rot * Vector3(0, tall + 0.62, r0 - 0.08)),
			Vector3(0.74, rng.randf_range(0.6, 0.85), 0.5),
			stone,
			0.55
		)
	# Door: jambs, a long lintel and the dark inside.
	var rd := r0 + 0.35
	(p["box"] as Callable).call(
		st,
		Transform3D(Basis(), Vector3(0, 0.95, rd - 0.45)),
		Vector3(1.2, 1.9, 0.2),
		p["soot"],
		0.0
	)
	(p["box"] as Callable).call(
		st,
		Transform3D(Basis(), Vector3(0, 2.05, rd - 0.05)),
		Vector3(2.0, 0.32, 0.7),
		p["stone"],
		0.4
	)
