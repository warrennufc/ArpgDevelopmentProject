extends RefCounted
## Building blocks for wood_kit.gd and oakwood_landmarks.gd (World & Levels tool,
## not shipped): the oakwood's materials, and the shapes everything is made of:
## tapered limbs, leaf cards, split stones and draped or heaped forms.
## Original work.

const ATLAS := "res://assets/textures/world/oakwood/foliage_atlas.webp"
const LEAF_SHADER := "res://assets/shaders/world/leaf_card.gdshader"
const SOLID_SHADER := "res://assets/shaders/world/wood_solid.gdshader"

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder


# --- materials --------------------------------------------------------------


func leaf_mat(key: String, sway: float, cut: bool, rough := 0.8, gloss := 0.2) -> Material:
	if b.mats.has(key):
		return b.mats[key]
	var m := ShaderMaterial.new()
	m.resource_name = key
	m.shader = load(LEAF_SHADER) as Shader
	m.set_shader_parameter("atlas", load(ATLAS))
	m.set_shader_parameter("sway_strength", sway)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("gloss", gloss)
	_cutaway(m, "cut_leaves", cut)
	b.mats[key] = m
	return m


func solid_mat(key: String, o := {}) -> Material:
	if b.mats.has(key):
		return b.mats[key]
	var m := ShaderMaterial.new()
	m.resource_name = key
	m.shader = load(SOLID_SHADER) as Shader
	_cutaway(m, "cut_wood", bool(o.get("cut", false)))
	for k in ["dark_color", "light_color", "moss_dark", "moss_light"]:
		if o.has(k):
			m.set_shader_parameter(k, o[k])
	for k in ["grain", "moss_on_top", "roughness"]:
		if o.has(k):
			m.set_shader_parameter(k, o[k])
	b.mats[key] = m
	return m


func _cutaway(m: ShaderMaterial, flag: String, on: bool) -> void:
	m.set_shader_parameter(flag, on)
	m.set_shader_parameter("focus_distance", b.camera_distance())
	m.set_shader_parameter("cutaway_strength", 1.0)


func stone_mat() -> Material:
	return solid_mat(
		"wood_stone",
		{
			"dark_color": Color(0.13, 0.13, 0.135),
			"light_color": Color(0.36, 0.355, 0.35),
			"grain": Vector2(3.5, 3.5),
			"moss_on_top": 1.0
		}
	)


func boulder_mat() -> Material:
	## Loose stones on the wood's floor: plain weathered grey under their moss.
	return solid_mat(
		"wood_boulder",
		{
			"dark_color": Color(0.22, 0.218, 0.22),
			"light_color": Color(0.36, 0.355, 0.35),
			"moss_light": Color(0.24, 0.26, 0.13),
			"grain": Vector2(8.0, 7.9),
			"moss_on_top": 1.0
		}
	)


func pale_stone_mat() -> Material:
	## Limestone kept clean by many hands: the waypoint pillar, seen from across a town.
	return solid_mat(
		"pale_stone",
		{
			"dark_color": Color(0.37, 0.365, 0.36),
			"light_color": Color(0.6, 0.59, 0.56),
			"grain": Vector2(4.5, 4.5),
			"moss_on_top": 0.6
		}
	)


func dead_mat() -> Material:
	return solid_mat(
		"dead_wood",
		{
			"dark_color": Color(0.17, 0.14, 0.12),
			"light_color": Color(0.47, 0.42, 0.37),
			"grain": Vector2(22.0, 1.4),
		}
	)


func bark() -> Material:
	return solid_mat("oak_bark", {"cut": true})


func log_mat() -> Material:
	return solid_mat("log_bark", {})


func cut_wood_mat() -> Material:
	## Freshly split and sharpened oak: pale, so a barricade reads in the gloom.
	return solid_mat(
		"cut_wood",
		{
			"dark_color": Color(0.36, 0.28, 0.19),
			"light_color": Color(0.72, 0.61, 0.45),
			"grain": Vector2(26.0, 1.0),
		}
	)


func thorn_mat() -> Material:
	return solid_mat(
		"black_thorn",
		{
			"dark_color": Color(0.03, 0.022, 0.03),
			"light_color": Color(0.13, 0.095, 0.12),
			"grain": Vector2(20.0, 5.0),
			"roughness": 0.6
		}
	)


# --- primitives -------------------------------------------------------------


func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func save(parts: Array, name: String) -> Mesh:
	## parts = [[SurfaceTool, Material], ...]
	var mesh: ArrayMesh = null
	var used := []
	for part in parts:
		var st: SurfaceTool = part[0]
		st.index()
		var before := 0 if mesh == null else mesh.get_surface_count()
		mesh = st.commit(mesh)
		if mesh.get_surface_count() > before:
			used.append(part[1])
	for i in range(used.size()):
		mesh.surface_set_material(i, used[i])
	return b.save_res(mesh, "mesh_" + name)


func tube(st: SurfaceTool, pts: Array, radii: Array, o := {}) -> void:
	## A round limb along pts. o: moss, moss_end, shade, twig, rand, sides, cap,
	## and top: how high this limb and all that hangs from it reach, so the
	## cutaway takes a branch whole instead of sawing it through.
	var top := Vector2(float(o.get("top", 0.0)), 0.0)
	var sides: int = o.get("sides", 6)
	var moss: float = o.get("moss", 0.0)
	var moss_end: float = o.get("moss_end", moss)
	var shade: float = o.get("shade", 1.0)
	var rand: float = o.get("rand", 0.5)
	var twig: float = o.get("twig", 0.0)
	var rings := []
	var norms := []
	var side := Vector3.RIGHT
	var along := [0.0]
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var fwd: Vector3
		if i == 0:
			fwd = (pts[1] - p).normalized()
		elif i == pts.size() - 1:
			fwd = (p - pts[i - 1]).normalized()
		else:
			fwd = (pts[i + 1] - pts[i - 1]).normalized()
		if i > 0:
			along.append(along[i - 1] + p.distance_to(pts[i - 1]))
		# Carry the last ring's side forward, so a bent limb never twists.
		side = side - fwd * side.dot(fwd)
		if side.length() < 0.1:
			side = fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var other := fwd.cross(side)
		var ring := []
		var nr := []
		for k in range(sides + 1):
			var a := TAU * k / sides
			var n := side * cos(a) + other * sin(a)
			ring.append(p + n * float(radii[i]))
			nr.append(n)
		rings.append(ring)
		norms.append(nr)
	for i in range(rings.size() - 1):
		var c0 := Color(lerpf(moss, moss_end, i / (rings.size() - 1.0)), shade, twig, rand)
		var c1 := Color(lerpf(moss, moss_end, (i + 1) / (rings.size() - 1.0)), shade, twig, rand)
		var girth := TAU * maxf(float(radii[0]), 0.03)
		for k in range(sides):
			var q := [[i, k, c0], [i, k + 1, c0], [i + 1, k + 1, c1], [i + 1, k, c1]]
			for j in [0, 2, 1, 0, 3, 2]:
				var v: Array = q[j]
				st.set_color(v[2])
				st.set_uv(Vector2(girth * v[1] / sides, along[v[0]]))
				st.set_uv2(top)
				st.set_normal(norms[v[0]][v[1]])
				st.add_vertex(rings[v[0]][v[1]])
	if o.get("cap", false):
		_cap(st, rings[0], pts[0], (pts[0] - pts[1]).normalized())
		var far: Array = (rings[-1] as Array).duplicate()
		far.reverse()
		_cap(st, far, pts[-1], (pts[-1] - pts[-2]).normalized())


func _cap(st: SurfaceTool, ring: Array, centre: Vector3, n: Vector3) -> void:
	for k in range(ring.size() - 1):
		for v in [centre, ring[k], ring[k + 1]]:
			st.set_color(Color(0.0, 1.5, 0.0, 0.5))
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.set_uv2(Vector2.ZERO)
			st.set_normal(n)
			st.add_vertex(v)


func card(st: SurfaceTool, base: Vector3, up: Vector3, side: Vector3, o: Dictionary) -> void:
	## A leaf card from base along up. o: cell, w, h, tint, normal (or heart: the
	## crown's centre), rand, droop (metres the tip falls), segs, root (tint scale
	## at the foot, for plants that go dark where they meet the ground).
	var cell: Vector2i = o["cell"]
	var w: float = o["w"]
	var h: float = o["h"]
	var tint: Color = o["tint"]
	var segs: int = o.get("segs", 1)
	var droop: float = o.get("droop", 0.0)
	var root: float = o.get("root", 1.0)
	var rand: float = o.get("rand", rng.randf())
	var s := side.normalized() * w * 0.5
	var rows := []
	for i in range(segs + 1):
		var t := float(i) / segs
		rows.append(base + up * h * t + Vector3.DOWN * droop * t * t)
	for i in range(segs):
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var q := [
			[rows[i] - s, 0.0, t0],
			[rows[i] + s, 1.0, t0],
			[rows[i + 1] + s, 1.0, t1],
			[rows[i + 1] - s, 0.0, t1]
		]
		for j in [0, 1, 2, 0, 2, 3]:
			var v: Array = q[j]
			var p: Vector3 = v[0]
			var n: Vector3
			if o.has("heart"):
				n = ((p - (o["heart"] as Vector3)).normalized() + Vector3.UP * 0.35).normalized()
			else:
				n = o.get("normal", Vector3.UP)
			var k := lerpf(root, 1.0, clampf(v[2] * 1.6, 0.0, 1.0))
			st.set_color(Color(tint.r * k, tint.g * k, tint.b * k, rand))
			st.set_uv(Vector2((cell.x + v[1]) * 0.25, (cell.y + 1.0 - v[2]) * 0.25))
			st.set_uv2(Vector2(float(o.get("top", 0.0)), 0.0))
			st.set_normal(n)
			st.add_vertex(p)


func rock(
	st: SurfaceTool,
	c: Vector3,
	r: Vector3,
	moss: float,
	seed_i: int,
	shade := 1.0,
	sides := 14,
	by_face := false
) -> void:
	## A split, weathered stone: a sphere cut by random planes, so it has faces
	## and edges instead of a pillow's curve. Fewer sides for small pieces of a heap.
	## by_face lays the grain flat on each face, for a stone big enough to show it smear.
	var r2 := RandomNumberGenerator.new()
	r2.seed = seed_i
	var planes := []
	for k in range(9):
		var n := Vector3(r2.randf_range(-1, 1), r2.randf_range(-0.6, 1), r2.randf_range(-1, 1))
		planes.append([n.normalized(), r2.randf_range(0.55, 0.88)])
	var sphere := SphereMesh.new()
	sphere.radial_segments = sides
	sphere.rings = sides / 2 + 1
	sphere.radius = 1.0
	sphere.height = 2.0
	var arr := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var moved := PackedVector3Array()
	for v in verts:
		var p := v
		for pl in planes:
			var d: float = p.dot(pl[0]) - float(pl[1])
			if d > 0.0:
				p -= (pl[0] as Vector3) * d
		moved.append(c + p * r)
	for i in range(0, ids.size(), 3):
		var t := [moved[ids[i]], moved[ids[i + 1]], moved[ids[i + 2]]]
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
		if n.length() < 1e-7:
			continue
		n = n.normalized()
		for v in t:
			st.set_color(Color(moss, shade, 0.0, 0.5))
			var uv := Vector2(v.x + v.z * 0.6, v.y * 0.8 + v.z * 0.7)
			if by_face:
				var side := n.abs()
				if side.y > maxf(side.x, side.z):
					uv = Vector2(v.x, v.z)
				else:
					uv = Vector2(v.z if side.x > side.z else v.x, v.y)
			st.set_uv(uv)
			st.set_uv2(Vector2.ZERO)
			st.set_normal(n)
			st.add_vertex(v)


func cloth_mat() -> Material:
	var m := b.mat("weathered_cloth", Color.WHITE, 0.95) as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func bloom_mat() -> Material:
	if b.mats.has("briar_bloom"):
		return b.mats["briar_bloom"]
	var m := StandardMaterial3D.new()
	m.resource_name = "briar_bloom"
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(0.55, 0.35, 1.0)
	m.emission_energy_multiplier = 1.6
	b.mats["briar_bloom"] = m
	return m


func lathe(st: SurfaceTool, xf: Transform3D, rings: Array, o: Dictionary) -> void:
	## A draped or heaped shape: rings = [height, radius, colour], with `folds`
	## ripples of depth `fold` growing toward the hem and `rough` lumps.
	var sides: int = o.get("sides", 20)
	var folds: int = o.get("folds", 0)
	var fold: float = o.get("fold", 0.0)
	var rough: float = o.get("rough", 0.0)
	var phase := rng.randf() * TAU
	var grid := []
	for i in range(rings.size()):
		var row := []
		var t := 1.0 - float(i) / (rings.size() - 1)
		for k in range(sides + 1):
			var a := TAU * k / sides
			var r: float = rings[i][1] * (1.0 + fold * t * sin(a * folds + phase + i * 0.4))
			r *= 1.0 + 0.08 * sin(a * 2.0 + phase * 3.0)
			r *= (
				1.0
				+ (
					rough
					* b.noise2.get_noise_3d(cos(a) * 9.0, rings[i][0] * 9.0 + phase, sin(a) * 9.0)
				)
			)
			row.append(xf * Vector3(cos(a) * r, rings[i][0], sin(a) * r))
		grid.append(row)
	for i in range(rings.size() - 1):
		for k in range(sides):
			var q := [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]
			var n: Vector3 = (grid[i + 1][k] - grid[i][k]).cross(grid[i][k + 1] - grid[i][k])
			if n.length() < 1e-8:
				n = Vector3.UP
			n = n.normalized()
			for j in [0, 1, 2, 0, 2, 3]:
				st.set_color(rings[q[j][0]][2])
				st.set_uv(Vector2(float(q[j][1]) / sides * 3.0, rings[q[j][0]][0]))
				st.set_normal(n)
				st.add_vertex(grid[q[j][0]][q[j][1]])
