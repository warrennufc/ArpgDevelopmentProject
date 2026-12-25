extends RefCounted
## Act 1 coast dresser for build_zone.gd (World & Levels tool, not shipped).
##
## The Drowned Strand layout names this script as its "dresser". It owns the
## coast's ground colour (wet and dry sand, strandline wrack, marram dunes,
## machair turf, basalt), the open sea surface, marram, reeds and gorse, the
## wrecks, the fish weir, the round tower, the camp and the rain and surf. The
## shared builder keeps terrain, collision, navigation, channel water, lights and
## markers. References: the Act 1 concept packs in docs/art/inspiration/
## (drowned-strand-dunes, drowned-strand-living-sea, starting-wreck, ballywrack)
## and docs/art/inspiration/reference/act1-drowned-strand.md. Original work.

const SEA_SHADER := "res://assets/shaders/world/sea_water.gdshader"
const CHUNK := 40

const SAND_WET := Color(0.24, 0.21, 0.17)
const SAND_DRY := Color(0.47, 0.41, 0.31)
const SAND_DUNE := Color(0.43, 0.38, 0.28)
const MARRAM := Color(0.3, 0.32, 0.2)
const TURF := Color(0.27, 0.29, 0.14)
const TURF_PALE := Color(0.4, 0.38, 0.2)
const TRACK := Color(0.33, 0.29, 0.23)
const WRACK := Color(0.17, 0.14, 0.07)
const BASALT := Color(0.15, 0.15, 0.16)
const TAR := Color(0.1, 0.085, 0.07)
const OAK := Color(0.3, 0.24, 0.17)
const SALT := Color(0.42, 0.41, 0.38)
const STONE := Color(0.36, 0.36, 0.34)

var b: Object
var rng := RandomNumberGenerator.new()
var turf_clearings := ["tower_knoll", "machair", "herald_inlet", "clifftop"]


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func water_shader() -> Shader:
	return load(SEA_SHADER) as Shader


# --- ground -----------------------------------------------------------------


func _turfness(x: float, y: float) -> float:
	## 1 on the machair, the knoll and the clifftop; 0 on the strand.
	var t := 0.0
	for cl in b.z["clearings"]:
		if cl["name"] in turf_clearings:
			var c := Vector2(cl["center"][0], cl["center"][1])
			var r := Vector2(cl["radii"][0], cl["radii"][1]) * 1.35
			var e := Vector2((x - c.x) / r.x, (y - c.y) / r.y).length()
			t = maxf(t, 1.0 - smoothstep(0.75, 1.0, e))
	return t


func _slope(x: int, y: int) -> float:
	var hx: float = b.h_at(x + 1, y) - b.h_at(x - 1, y)
	var hy: float = b.h_at(x, y + 1) - b.h_at(x, y - 1)
	return Vector2(hx, hy).length() * 0.5


func terrain_color(builder: Object, x: int, y: int) -> Color:
	b = builder
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var pv: float = b.sd_pool[i]
	var sea: float = b.sd_sea[i]
	var h: float = b.height[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var turf := _turfness(x, y)
	# Sand darkens and wets toward the water; dune crests go pale and grassy.
	var c := SAND_DRY.lerp(SAND_DUNE, n1 * 0.6)
	var wet := 0.3
	if s > 0.0:
		c = c.lerp(MARRAM, clampf(smoothstep(0.5, 4.0, s) * (0.35 + n2 * 0.5), 0.0, 0.85))
	c = c.lerp(TURF.lerp(TURF_PALE, n2 * 0.7), turf * (0.75 + 0.25 * n1))
	c = c.lerp(TRACK, float(b.road[i]) * 0.45 * (1.0 - turf * 0.3) * (0.6 + 0.4 * n2))
	# The strandline: a ragged band of wrack where the last tide stopped.
	var strand := 1.0 - smoothstep(0.0, 1.2, absf(sea - (3.2 + n2 * 2.2)))
	c = c.lerp(WRACK, strand * 0.75 * (1.0 - turf))
	var water := minf(pv, sea)
	if water < 3.0:
		var t := smoothstep(3.0, -0.4, water)
		c = c.lerp(SAND_WET, t)
		wet = maxf(wet, 0.35 + 0.6 * t)
	# Channel and sea banks: steep faces stay dark wet sand, not pale dune.
	var steep := smoothstep(0.3, 0.8, _slope(x, y)) * (1.0 - smoothstep(2.0, 7.0, water))
	c = c.lerp(SAND_WET.lerp(WRACK, 0.3), steep * 0.85)
	if water < -0.5:
		c = c.lerp(SAND_WET * 0.6, smoothstep(-0.5, -4.0, water))
	# Steep cliff and dune faces show the basalt under the turf.
	var slope := _slope(x, y)
	var rock := smoothstep(0.55, 1.1, slope) * smoothstep(2.5, 5.0, h)
	c = c.lerp(BASALT.lerp(STONE, n1 * 0.35), rock)
	# Steep wet faces would mirror the pale sky at the camera's angle: keep them matt.
	wet *= 1.0 - smoothstep(0.35, 0.9, slope) * 0.8
	c.a = clampf(wet, 0.0, 1.0)
	return c


func terrain_uv2(_builder: Object, _x: int, _y: int) -> Vector2:
	return Vector2.ZERO


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# Grey hour after the storm: cold blue-grey overcast, steady rain, sea fog
	# closing the view within a few dune ridges (dunes and living-sea packs).
	sky.sky_top_color = Color(0.17, 0.2, 0.24)
	sky.sky_horizon_color = Color(0.44, 0.47, 0.5)
	sky.ground_horizon_color = Color(0.3, 0.32, 0.34)
	sky.ground_bottom_color = Color(0.1, 0.11, 0.12)
	env.ambient_light_color = Color(0.56, 0.56, 0.56)
	env.ambient_light_sky_contribution = 0.4
	env.ambient_light_energy = 0.78
	env.tonemap_exposure = 1.0
	env.fog_light_color = Color(0.47, 0.49, 0.51)
	env.fog_density = 0.0022
	env.fog_height = 1.0
	env.fog_height_density = 0.05
	env.volumetric_fog_density = 0.0055
	env.volumetric_fog_albedo = Color(0.7, 0.74, 0.78)
	env.volumetric_fog_emission = Color(0.03, 0.035, 0.045)
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.14
	sun.rotation_degrees = Vector3(-34.0, -100.0, 0.0)
	sun.light_color = Color(0.86, 0.84, 0.82)
	sun.light_energy = 0.62
	sun.shadow_blur = 2.5


# --- build ------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 500
	_build_sea()
	var fol: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_build_plants(fol)
	_build_shore_litter(fol)
	for lm in b.z["landmarks"]:
		_build_landmark(props, lm)
	for t in b.z["togher"]:
		_build_crossing(props, t)
	b.call("_build_waypoint_stone", props)


func _wood() -> Material:
	var m: StandardMaterial3D = b.mat("coast_wood", Color.WHITE, 0.82)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _stone() -> Material:
	return b.mat("coast_stone", Color.WHITE, 0.92)


func _cloth() -> Material:
	var m: StandardMaterial3D = b.mat("coast_cloth", Color.WHITE, 0.95)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _xf(x: float, y: float, yaw_deg: float, sink := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	## Plan yaw: 0 points the local +x axis north, 90 east.
	var basis := Basis(Vector3.UP, deg_to_rad(90.0 - yaw_deg))
	basis = (
		basis
		* Basis(Vector3(0, 0, 1), deg_to_rad(tilt.z))
		* Basis(Vector3(1, 0, 0), deg_to_rad(tilt.x))
	)
	return Transform3D(basis, w3(x, y, float(b.h_at(x, y)) - sink))


# --- the sea ------------------------------------------------------------------


func _build_sea() -> void:
	## One water grid per 40 m chunk over the sea inside the bounds, plus a wide
	## skirt out to the horizon so the camera never sees the end of the world.
	var holder: Node = b.add(b.zroot, Node3D.new(), "Sea")
	var m := ShaderMaterial.new()
	m.shader = load(SEA_SHADER) as Shader
	m.set_shader_parameter("swell_height", 0.16)
	b.save_res(m, "sea_material")
	var lvl := float(b.z["sea"]["level"])
	var step := 2.0
	var chunks := {}
	var y := float(b.by0)
	while y < b.by1:
		var x := float(b.bx0)
		while x < b.bx1:
			var cx := x + step * 0.5
			var cy := y + step * 0.5
			var sd: float = b.field_at(b.sd_sea, cx, cy)
			if sd < 2.5:
				var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
				if not chunks.has(key):
					var nst := SurfaceTool.new()
					nst.begin(Mesh.PRIMITIVE_TRIANGLES)
					chunks[key] = nst
				var st: SurfaceTool = chunks[key]
				var q := [
					Vector2(x, y),
					Vector2(x + step, y),
					Vector2(x + step, y + step),
					Vector2(x, y + step)
				]
				for k in [0, 2, 1, 0, 3, 2]:
					var v: Vector2 = q[k]
					var sdv: float = b.field_at(b.sd_sea, v.x, v.y)
					st.set_color(Color(clampf(1.0 - (-sdv) / 14.0, 0.0, 1.0), 0, 0))
					st.set_normal(Vector3.UP)
					st.add_vertex(w3(v.x, v.y, lvl))
			x += step
		y += step
	for key in chunks:
		var st: SurfaceTool = chunks[key]
		st.index()
		var mesh := st.commit()
		mesh.surface_set_material(0, m)
		b.save_res(mesh, "sea_%d_%d" % [key.x, key.y])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mi, "Sea_%d_%d" % [key.x, key.y])
	# Skirt: four big quads round the bounds, open water (shore mask 0).
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := 500.0
	var x0 := float(b.bx0)
	var y0 := float(b.by0)
	var x1 := float(b.bx1)
	var y1 := float(b.by1)
	var rects := [
		Rect2(x0 - far, y0 - far, far, (y1 - y0) + far * 2.0),
		Rect2(x0, y1, (x1 - x0) * 0.6, far),
		Rect2(x0, y0 - far, (x1 - x0) * 0.3, far),
	]
	for r in rects:
		var rc: Rect2 = r
		var q := [
			rc.position,
			rc.position + Vector2(rc.size.x, 0),
			rc.position + rc.size,
			rc.position + Vector2(0, rc.size.y)
		]
		for k in [0, 2, 1, 0, 3, 2]:
			var v: Vector2 = q[k]
			st2.set_color(Color(0, 0, 0))
			st2.set_normal(Vector3.UP)
			st2.add_vertex(w3(v.x, v.y, lvl - 0.05))
	var skirt := st2.commit()
	skirt.surface_set_material(0, m)
	b.save_res(skirt, "sea_skirt")
	var smi := MeshInstance3D.new()
	smi.mesh = skirt
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, smi, "Skirt")


# --- plants -------------------------------------------------------------------


func _gorse_mesh() -> Mesh:
	## Wind-cut gorse: a dark spiny mound with yellow flowers (in bloom all
	## winter on the Atlantic coast; the Ballywrack pack's colour note).
	b.rng.seed = 61
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(5):
		var c := Vector3(
			b.rng.randf_range(-0.5, 0.5), b.rng.randf_range(0.3, 0.55), b.rng.randf_range(-0.5, 0.5)
		)
		b.call(
			"_blob",
			st,
			c,
			Vector3(0.6, 0.42, 0.6) * b.rng.randf_range(0.8, 1.2),
			Color(0.1, 0.14, 0.07),
			0.5,
			1
		)
	for k in range(26):
		var a: float = b.rng.randf() * TAU
		var r: float = b.rng.randf_range(0.3, 0.85)
		var c2 := Vector3(cos(a) * r, b.rng.randf_range(0.45, 0.95), sin(a) * r)
		b.call("_blob", st, c2, Vector3.ONE * 0.07, Color(0.78, 0.64, 0.12), 0.2, 0)
	return b.call("_finish", st, b.leaf_mat("coast_gorse", 0.3, 0.02), "mesh_gorse")


func _build_plants(holder: Node) -> void:
	var marram: Mesh = b.call(
		"_blades_mesh",
		"marram",
		Color(0.22, 0.27, 0.15),
		Color(0.44, 0.4, 0.24),
		30,
		0.95,
		0.35,
		41
	)
	var marram_tall: Mesh = b.call(
		"_blades_mesh",
		"marram_tall",
		Color(0.19, 0.24, 0.13),
		Color(0.4, 0.37, 0.22),
		34,
		1.3,
		0.45,
		42
	)
	var reeds: Mesh = b.call(
		"_blades_mesh",
		"sea_reeds",
		Color(0.2, 0.2, 0.11),
		Color(0.36, 0.28, 0.15),
		30,
		1.7,
		0.3,
		43
	)
	var turf: Mesh = b.call(
		"_blades_mesh",
		"machair_grass",
		Color(0.26, 0.31, 0.17),
		Color(0.4, 0.41, 0.25),
		18,
		0.35,
		0.3,
		44
	)
	var gorse := _gorse_mesh()
	var lists := {"marram": [], "marram_tall": [], "reeds": [], "turf": [], "gorse": []}
	rng.seed = int(b.z["seed"]) + 610
	var tries := 95000
	for k in range(tries):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var s: float = b.field_at(b.sd_walk, x, y)
		var pv: float = b.field_at(b.sd_pool, x, y)
		if pv < 0.3 or s > 26.0:
			continue
		var turf_v := _turfness(x, y)
		var yaw := rng.randf() * TAU
		var near_water := pv < 2.6
		if near_water and s > -1.0 and float(b.field_at(b.sd_sea, x, y)) > 2.0:
			if rng.randf() < 0.55:
				lists["reeds"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.8, 1.25), yaw, 0.1)
				)
			continue
		if s > 0.6:
			var clear: float = b.call("_view_clearance", x, y)
			if turf_v > 0.4:
				if rng.randf() < 0.18 and clear > 3.5:
					lists["gorse"].append(
						b.call("_ground_xf", x, y, rng.randf_range(0.8, 1.5), yaw, 0.15)
					)
				elif rng.randf() < 0.6:
					lists["turf"].append(
						b.call("_ground_xf", x, y, rng.randf_range(1.0, 1.8), yaw, 0.02)
					)
			elif clear > 2.5 and rng.randf() < 0.55:
				lists["marram_tall"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.8, 1.3), yaw, 0.05)
				)
			elif rng.randf() < 0.7:
				lists["marram"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.2), yaw, 0.05)
				)
		elif s > -1.6:
			# Fringe tufts along the walk edge, so the floor blends into the dunes.
			if turf_v > 0.4 and rng.randf() < 0.5:
				lists["turf"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.8, 1.3), yaw, 0.02)
				)
			elif turf_v <= 0.4 and rng.randf() < 0.3:
				lists["marram"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.5, 0.8), yaw, 0.05)
				)
		elif turf_v > 0.6 and rng.randf() < 0.12:
			lists["turf"].append(b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.0), yaw, 0.02))
	b.call("_scatter", holder, "Marram", marram, lists["marram"], false)
	b.call("_scatter", holder, "MarramTall", marram_tall, lists["marram_tall"], false)
	b.call("_scatter", holder, "SeaReeds", reeds, lists["reeds"], false)
	b.call("_scatter", holder, "MachairGrass", turf, lists["turf"], false)
	b.call("_scatter", holder, "Gorse", gorse, lists["gorse"], true)
	print(
		(
			"coast plants: marram %d, tall %d, reeds %d, turf %d, gorse %d"
			% [
				lists["marram"].size(),
				lists["marram_tall"].size(),
				lists["reeds"].size(),
				lists["turf"].size(),
				lists["gorse"].size()
			]
		)
	)


func _build_shore_litter(holder: Node) -> void:
	## Wrack heaps, driftwood, cobbles and shells along the strandline.
	b.rng.seed = 71
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(4):
		var c := Vector3(b.rng.randf_range(-0.6, 0.6), 0.08, b.rng.randf_range(-0.3, 0.3))
		b.call(
			"_blob",
			st,
			c,
			Vector3(0.55, 0.07, 0.35),
			WRACK.lerp(Color(0.08, 0.07, 0.04), b.rng.randf()),
			0.6,
			1
		)
	var wrack: Mesh = b.call("_finish", st, b.mat("coast_wrack", Color.WHITE, 0.72), "mesh_wrack")
	var dst := SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_tube",
		dst,
		[Vector3(-1.4, 0.12, 0), Vector3(-0.2, 0.16, 0.12), Vector3(1.3, 0.1, -0.08)],
		[0.13, 0.16, 0.09],
		Color(0.45, 0.43, 0.4),
		Color(0.56, 0.54, 0.5),
		6
	)
	b.call(
		"_tube",
		dst,
		[Vector3(0.4, 0.15, 0.05), Vector3(0.9, 0.3, 0.45)],
		[0.06, 0.03],
		Color(0.5, 0.48, 0.44),
		Color(0.56, 0.54, 0.5),
		4
	)
	var drift: Mesh = b.call(
		"_finish", dst, b.mat("coast_drift", Color.WHITE, 0.8), "mesh_driftwood"
	)
	var cst := SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(9):
		var c2 := Vector3(b.rng.randf_range(-0.7, 0.7), 0.04, b.rng.randf_range(-0.7, 0.7))
		var r: float = b.rng.randf_range(0.1, 0.26)
		var tone := STONE.lerp(Color(0.3, 0.27, 0.23), b.rng.randf())
		b.call("_blob", cst, c2, Vector3(r, r * 0.6, r * 0.85), tone, 0.15, 0)
	for k in range(6):
		var c3 := Vector3(b.rng.randf_range(-0.7, 0.7), 0.015, b.rng.randf_range(-0.7, 0.7))
		var shell := Color(0.12, 0.13, 0.18) if k % 2 == 0 else Color(0.62, 0.58, 0.5)
		b.call("_blob", cst, c3, Vector3(0.035, 0.015, 0.025), shell, 0.1, 0)
	var cobbles: Mesh = b.call(
		"_finish", cst, b.mat("coast_cobble", Color.WHITE, 0.6), "mesh_cobbles"
	)
	var lists := {"wrack": [], "drift": [], "cobbles": []}
	rng.seed = int(b.z["seed"]) + 620
	for k in range(26000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var sea: float = b.field_at(b.sd_sea, x, y)
		var pv: float = b.field_at(b.sd_pool, x, y)
		var s: float = b.field_at(b.sd_walk, x, y)
		if pv < 0.2 or s > 6.0 or _near_landmark(x, y, 2.0):
			continue
		var band := absf(sea - 3.6)
		var chan := pv < 2.5 and sea > 3.0
		var yaw := rng.randf() * TAU
		if (band < 2.2 or chan) and rng.randf() < 0.2:
			lists["wrack"].append(b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.6), yaw, 0.04))
		elif band < 5.0 and rng.randf() < 0.06:
			lists["drift"].append(b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.4), yaw, 0.06))
		elif sea < 14.0 and rng.randf() < 0.07:
			lists["cobbles"].append(
				b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.4), yaw, 0.02)
			)
	b.call("_scatter", holder, "Wrack", wrack, lists["wrack"], false)
	b.call("_scatter", holder, "Driftwood", drift, lists["drift"], true)
	b.call("_scatter", holder, "Cobbles", cobbles, lists["cobbles"], false)
	_build_machair_and_cliff(holder)


func _build_machair_and_cliff(holder: Node) -> void:
	## The machair and knoll: grazed turf with tussocks and half-sunk stones on
	## the floor (they do not block), and columnar basalt breaking through the
	## bank behind the cliff path (Act 1 geology reference: dolerite columns).
	b.rng.seed = 81
	var tussock: Mesh = b.call(
		"_blades_mesh",
		"machair_tussock",
		Color(0.2, 0.25, 0.11),
		Color(0.38, 0.35, 0.17),
		46,
		0.55,
		0.22,
		45
	)
	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call("_blob", sst, Vector3(0, 0.05, 0), Vector3(0.5, 0.2, 0.38), STONE, 0.25, 0)
	b.call("_blob", sst, Vector3(0.45, 0.02, 0.2), Vector3(0.22, 0.1, 0.18), STONE * 0.9, 0.25, 0)
	var stone: Mesh = b.call(
		"_finish", sst, b.mat("coast_fieldstone", Color.WHITE, 0.92), "mesh_fieldstone"
	)
	var cst := SurfaceTool.new()
	cst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lichen := Color(0.4, 0.41, 0.37)
	for k in range(7):
		var a := TAU * k / 7.0
		var r := 0.62 if k > 0 else 0.0
		var hh: float = b.rng.randf_range(1.6, 4.2)
		_prism(
			cst,
			Vector3(cos(a) * r, -0.5, sin(a) * r),
			0.36,
			hh,
			lichen.lerp(BASALT, 0.3),
			Color(0.24, 0.24, 0.24).lerp(Color(0.3, 0.28, 0.25), b.rng.randf()),
			0.1
		)
	var columns: Mesh = b.call("_finish", cst, _stone(), "mesh_basalt_columns")
	var lists := {"tussock": [], "stone": [], "columns": []}
	rng.seed = int(b.z["seed"]) + 630
	for k in range(30000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var s: float = b.field_at(b.sd_walk, x, y)
		if s > 14.0 or float(b.field_at(b.sd_pool, x, y)) < 1.0 or _near_landmark(x, y, 1.0):
			continue
		var yaw := rng.randf() * TAU
		var turf_v := _turfness(x, y)
		var h: float = b.h_at(x, y)
		if s < 0.0 and turf_v > 0.5:
			if rng.randf() < 0.1:
				lists["tussock"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.8, 1.6), yaw, 0.04)
				)
			elif rng.randf() < 0.025:
				lists["stone"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.5), yaw, 0.08)
				)
		elif s > 1.5 and h > 3.0 and rng.randf() < 0.07 and _near_cliff_path(x, y):
			# Columns only where they stand behind the floor, never in front of it.
			var clear: float = b.call("_view_clearance", x, y)
			if clear > 8.0 and _behind_floor(x, y, 12.0):
				lists["columns"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.8, 1.4), yaw, 0.0)
				)
	b.call("_scatter", holder, "Tussocks", tussock, lists["tussock"], false)
	b.call("_scatter", holder, "FieldStones", stone, lists["stone"], true)
	b.call("_scatter", holder, "BasaltColumns", columns, lists["columns"], true)


func _near_cliff_path(x: float, y: float) -> bool:
	for p in b.z["paths"]:
		if p["name"] == "cliff_path":
			var pts: Array = p["points"]
			for i in range(pts.size() - 1):
				var a := Vector2(pts[i][0], pts[i][1])
				var c := Vector2(pts[i + 1][0], pts[i + 1][1])
				if b.seg_closest(Vector2(x, y), a, c).x < 16.0:
					return true
	return false


func _behind_floor(x: float, y: float, maxd: float) -> bool:
	## True when walkable floor lies toward the camera (south-east) within maxd:
	## the point is up-screen of the fight, so a tall thing there hides nothing.
	var d := 1.0
	while d < maxd:
		if float(b.field_at(b.sd_walk, x + d * 0.7071, y - d * 0.7071)) <= 0.0:
			return true
		d += 1.0
	return false


func _booley(holder: Node, id: String, x: float, y: float) -> void:
	## A roofless booley hut: a ring of drystone and sod, its door gap facing
	## the path, a fallen roof timber inside.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	for k in range(n):
		var a := TAU * k / n
		if k == 4 or k == 5:
			continue
		var top := 3 if absf(sin(a * 1.7 + 1.0)) > 0.4 else 2
		for l in range(top):
			var r := 2.0 - l * 0.08
			var p := Vector3(cos(a) * r, 0.18 + l * 0.32, sin(a) * r)
			b.call(
				"_blob",
				st,
				p,
				Vector3(0.32, 0.18, 0.25),
				STONE.lerp(Color(0.3, 0.28, 0.24), rng.randf()),
				0.2,
				0
			)
	b.call(
		"_tube",
		st,
		[Vector3(-1.4, 0.15, 0.4), Vector3(1.2, 0.5, -0.3)],
		[0.09, 0.07],
		TAR.lerp(SALT, 0.3),
		OAK.lerp(SALT, 0.3),
		5
	)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, rng.randf() * 360.0, 0.1),
		b.call("_cyl", 2.2, 1.0),
		Transform3D(Basis(), Vector3(0, 0.5, 0))
	)


func _near_landmark(x: float, y: float, r: float) -> bool:
	for lm in b.z["landmarks"]:
		if lm["kind"] in ["galley_wreck", "hulk", "campfire", "round_tower", "cairn"]:
			var d := Vector2(x, y).distance_to(Vector2(lm["pos"][0], lm["pos"][1]))
			if d < r + (8.5 if lm["kind"] in ["galley_wreck", "hulk"] else 2.5):
				return true
	return b.call("_near_marker", x, y, r)


# --- meshes -------------------------------------------------------------------


func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var c := [
		Vector3(-h.x, -h.y, -h.z),
		Vector3(h.x, -h.y, -h.z),
		Vector3(h.x, h.y, -h.z),
		Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z),
		Vector3(h.x, -h.y, h.z),
		Vector3(h.x, h.y, h.z),
		Vector3(-h.x, h.y, h.z)
	]
	var faces := [
		[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]
	]
	var shades := [0.85, 0.9, 0.8, 0.95, 1.1, 0.6]
	for fi in range(6):
		var f: Array = faces[fi]
		st.set_color(col * Color(shades[fi], shades[fi], shades[fi]))
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(xf * (c[f[k]] as Vector3))


func _prism(
	st: SurfaceTool, base: Vector3, r: float, h: float, top: Color, side: Color, yaw: float
) -> void:
	## A hexagonal basalt column, its foot darker and wrack-stained.
	var ring_b := []
	var ring_t := []
	for k in range(6):
		var a := yaw + TAU * k / 6.0
		var off := Vector3(cos(a) * r, 0, sin(a) * r)
		ring_b.append(base + off)
		ring_t.append(base + off + Vector3(0, h, 0))
	for k in range(6):
		var k2 := (k + 1) % 6
		var v := [ring_b[k], ring_b[k2], ring_t[k2], ring_t[k]]
		var cc := [side * 0.55, side * 0.55, side, side]
		for j in [0, 2, 1, 0, 3, 2]:
			st.set_color(cc[j])
			st.add_vertex(v[j])
	var cen: Vector3 = base + Vector3(0, h, 0)
	for k in range(6):
		st.set_color(top)
		st.add_vertex(cen)
		st.add_vertex(ring_t[k])
		st.add_vertex(ring_t[(k + 1) % 6])


func _hull(
	st: SurfaceTool, length: float, beam: float, depth: float, breach: Array, seed_i: int
) -> void:
	## A clinker-built Gaelic galley hull (birlinn), bow toward local +x: eight
	## overlapping tarred strakes a side, frames inside, a high stem and stern post
	## and a gunwale rail. breach = [[side, u0, u1, k0, k1], ...] leaves planks out
	## so the frames show (the stove-in side in the starting-wreck pack).
	b.rng.seed = seed_i
	var strakes := 8
	var stations := 26
	for side in [-1, 1]:
		for k in range(strakes):
			var tone := TAR.lerp(OAK, b.rng.randf_range(0.0, 0.35))
			for j in range(stations):
				var u0 := float(j) / stations
				var u1 := float(j + 1) / stations
				var skip := false
				for br in breach:
					if (
						int(br[0]) == side
						and u0 >= br[1]
						and u1 <= br[2]
						and k >= br[3]
						and k <= br[4]
					):
						skip = true
				if skip:
					continue
				var th0 := PI * 0.5 * k / strakes
				var th1 := PI * 0.5 * (k + 1) / strakes
				# Clinker: each strake's lower edge stands proud of the one below.
				var p00 := _hull_pt(u0, th0, length, beam, depth, side, 1.025)
				var p10 := _hull_pt(u1, th0, length, beam, depth, side, 1.025)
				var p11 := _hull_pt(u1, th1, length, beam, depth, side, 1.0)
				var p01 := _hull_pt(u0, th1, length, beam, depth, side, 1.0)
				var low := TAR.lerp(SALT, 0.55) if k <= 1 else tone
				var hi := tone.lerp(SALT, 0.35 if k >= strakes - 2 else 0.12)
				var cs := [low, low, hi, hi]
				var vs := [p00, p10, p11, p01]
				var order := [0, 2, 1, 0, 3, 2] if side > 0 else [0, 1, 2, 0, 2, 3]
				for q in order:
					st.set_color(cs[q])
					st.add_vertex(vs[q])
	# Frames (ribs) every ~0.85 m, inside the planking.
	var nframes := int(length / 0.85)
	for f in range(1, nframes):
		var u := float(f) / nframes
		var pts := []
		var rad := []
		for k in range(9):
			var th := -PI * 0.5 + PI * k / 8.0
			var sgn := -1.0 if th < 0.0 else 1.0
			pts.append(_hull_pt(u, absf(th), length, beam, depth, int(sgn), 0.95))
			rad.append(0.06)
		b.call("_tube", st, pts, rad, TAR.lerp(OAK, 0.5), OAK, 4)
	# Gunwale rails, keel, stem and stern posts.
	for side in [-1, 1]:
		var rail := []
		var rr := []
		for j in range(stations + 1):
			rail.append(_hull_pt(float(j) / stations, PI * 0.5, length, beam, depth, side, 1.02))
			rr.append(0.07)
		b.call("_tube", st, rail, rr, TAR.lerp(SALT, 0.3), TAR.lerp(SALT, 0.3), 4)
	var keel := []
	var kr := []
	for j in range(stations + 1):
		keel.append(_hull_pt(float(j) / stations, 0.0, length, beam, depth, 1, 1.03))
		kr.append(0.12)
	b.call("_tube", st, keel, kr, TAR, TAR, 5)
	for e in [-1.0, 1.0]:
		var end := Vector3(e * length * 0.5, 0.0, 0.0)
		var post := [
			end + Vector3(0, -depth * 0.3, 0),
			end + Vector3(e * 0.45, depth * 0.55, 0),
			end + Vector3(e * 0.55, depth * 1.25, 0),
			end + Vector3(e * 0.3, depth * 1.75, 0)
		]
		b.call("_tube", st, post, [0.16, 0.14, 0.12, 0.08], TAR, TAR.lerp(SALT, 0.4), 5)


func _hull_pt(
	u: float, th: float, length: float, beam: float, depth: float, side: int, push: float
) -> Vector3:
	var e := 2.0 * u - 1.0
	var w := beam * 0.5 * pow(maxf(1.0 - e * e, 0.0), 0.55)
	var d := depth * pow(maxf(1.0 - pow(absf(e), 4.0), 0.0), 0.5)
	var sheer := 0.55 * pow(absf(e), 3.0)
	var y := -d * cos(th) * push + sheer * sin(th)
	return Vector3(e * length * 0.5, y + depth * 0.25, float(side) * w * sin(th) * push)


# --- landmarks ----------------------------------------------------------------


func _build_landmark(holder: Node, lm: Dictionary) -> void:
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	var kind: String = lm["kind"]
	var id: String = lm["id"]
	var yaw := float(lm.get("yaw", 0.0))
	rng.seed = hash(id)
	match kind:
		"galley_wreck":
			_galley(holder, id, x, y, yaw)
		"hulk":
			_hulk(holder, id, x, y, yaw)
		"campfire":
			_camp(holder, id, x, y)
		"cargo_trail":
			_cargo(holder, id, x, y)
		"basalt_reef":
			_reef(holder, id, x, y, 7.0, 0.3, 1.3)
		"basalt_cliff":
			_reef(holder, id, x, y, 11.0, 2.5, 7.5)
		"wrack_heap":
			_wrack_heap(holder, id, x, y)
		"fish_weir":
			_weir(holder, id, x, y)
		"galley_ribs":
			_ribs(holder, id, x, y)
		"round_tower":
			_round_tower(holder, id, x, y)
		"rag_tree":
			_rag_tree(holder, id, x, y)
		"cairn":
			_cairn(holder, id, x, y)
		"banner_spar":
			_banner(holder, id, x, y)
		"town_gate":
			_gate(holder, id, x, y)
		"sandbar":
			pass  # the Merrow's sandbar is the clearing edge itself
		"booley_ruin":
			_booley(holder, id, x, y)


func _galley(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hull(
		st, 17.0, 3.8, 1.7, [[1, 0.62, 0.85, 1, 4], [1, 0.3, 0.4, 2, 3], [-1, 0.0, 0.12, 0, 2]], 301
	)
	# Thwarts and the snapped mast stump with its splinters.
	for k in range(6):
		var u := -5.5 + k * 2.1
		_box(
			st,
			Transform3D(Basis(), Vector3(u, 0.75, 0)),
			Vector3(0.28, 0.07, 3.0),
			OAK.lerp(SALT, 0.2)
		)
	b.call(
		"_tube",
		st,
		[Vector3(0.6, -0.4, 0), Vector3(0.6, 1.6, 0), Vector3(0.65, 2.1, 0.05)],
		[0.2, 0.18, 0.12],
		TAR,
		OAK,
		6
	)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	var xf := _xf(x, y, yaw, -0.6, Vector3(0, 0, 6.0))
	xf.basis = xf.basis * Basis(Vector3(1, 0, 0), deg_to_rad(-13.0))
	var box := BoxShape3D.new()
	box.size = Vector3(15.5, 2.6, 3.4)
	b.call(
		"_prop_body", holder, "LM_%s" % id, mesh, xf, box, Transform3D(Basis(), Vector3(0, 0.6, 0))
	)
	# The fallen mast and yard run down onto the sand, the sail heaped across them.
	var mst := SurfaceTool.new()
	mst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw)))
	var side := Vector2(f.y, -f.x)
	var m0 := Vector2(x, y) + f * 0.6 + side * 1.4
	var m1 := m0 + side * 9.0 + f * 1.5
	var h0: float = b.h_at(m0.x, m0.y)
	var h1: float = b.h_at(m1.x, m1.y)
	var o := w3(m0.x, m0.y, h0)
	var mp := [Vector3.ZERO + Vector3(0, 1.0, 0), w3(m1.x, m1.y, h1 + 0.2) - o]
	b.call("_tube", mst, mp, [0.2, 0.15], TAR.lerp(SALT, 0.3), OAK.lerp(SALT, 0.4), 6)
	var ya := m0 + side * 6.0 - f * 3.5
	var yb := m0 + side * 6.5 + f * 4.0
	b.call(
		"_tube",
		mst,
		[
			w3(ya.x, ya.y, b.h_at(ya.x, ya.y) + 0.12) - o,
			w3(yb.x, yb.y, b.h_at(yb.x, yb.y) + 0.12) - o
		],
		[0.1, 0.1],
		OAK.lerp(SALT, 0.4),
		OAK.lerp(SALT, 0.4),
		5
	)
	var mast_mesh: Mesh = b.call("_finish", mst, _wood(), "mesh_%s_mast" % id)
	b.call("_prop_body", holder, "LM_%s_mast" % id, mast_mesh, Transform3D(Basis(), o))
	# Sail: madder-and-undyed wool, sodden, draped over the yard.
	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sc := m0 + side * 3.6 + f * 0.6
	var sh: float = b.h_at(sc.x, sc.y)
	var so := w3(sc.x, sc.y, sh)
	var n := 12
	for i in range(n):
		for j in range(n):
			var quad := []
			var cols := []
			for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := (float(i + d.x) / n - 0.5) * 4.0
				var v := (float(j + d.y) / n - 0.5) * 3.4
				var p := sc + side * u + f * v
				var lift := (
					0.35 * exp(-pow((u + 0.6) * 0.8, 2.0))
					+ absf(sin(u * 2.9 + v * 1.3)) * 0.18
					+ absf(sin(u * 1.1 - v * 3.7)) * 0.1
				)
				quad.append(w3(p.x, p.y, b.h_at(p.x, p.y) + 0.04 + lift) - so)
				var stripe := int(floor((v + 3.0) / 0.75)) % 2
				var base := Color(0.22, 0.11, 0.08) if stripe == 0 else Color(0.27, 0.24, 0.19)
				cols.append(base * (0.7 + 0.6 * lift))
			for k in [0, 2, 1, 0, 3, 2]:
				sst.set_color(cols[k])
				sst.add_vertex(quad[k])
	var sail: Mesh = b.call("_finish", sst, _cloth(), "mesh_%s_sail" % id)
	b.call("_prop_body", holder, "LM_%s_sail" % id, sail, Transform3D(Basis(), so))


func _hulk(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hull(st, 18.0, 4.4, 2.0, [[1, 0.35, 0.6, 2, 5], [-1, 0.8, 1.0, 0, 3]], 302)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	var xf := _xf(x, y, yaw, -0.3, Vector3(0, 0, -4.0))
	xf.basis = xf.basis * Basis(Vector3(1, 0, 0), deg_to_rad(22.0))
	var box := BoxShape3D.new()
	box.size = Vector3(16.5, 2.6, 3.8)
	b.call(
		"_prop_body", holder, "LM_%s" % id, mesh, xf, box, Transform3D(Basis(), Vector3(0, 0.6, 0))
	)


func _camp(holder: Node, id: String, x: float, y: float) -> void:
	## The castaway's camp: stone ring, driftwood fire, pot on a tripod, a lean-to
	## of plain sail-cloth on two oars, a sea chest, a keg and a coil of rope.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(9):
		var a := TAU * k / 9.0
		b.call(
			"_blob",
			st,
			Vector3(cos(a) * 0.62, 0.08, sin(a) * 0.62),
			Vector3(0.17, 0.12, 0.14),
			STONE,
			0.25,
			0
		)
	for k in range(4):
		var a2 := TAU * k / 4.0 + 0.3
		b.call(
			"_tube",
			st,
			[
				Vector3(cos(a2) * 0.45, 0.05, sin(a2) * 0.45),
				Vector3(cos(a2) * 0.05, 0.28, sin(a2) * 0.05)
			],
			[0.06, 0.04],
			Color(0.12, 0.08, 0.06),
			Color(0.05, 0.04, 0.035),
			5
		)
	for k in range(3):
		var a3 := TAU * k / 3.0
		b.call(
			"_tube",
			st,
			[Vector3(cos(a3) * 0.7, 0.0, sin(a3) * 0.7), Vector3(0, 1.25, 0)],
			[0.03, 0.025],
			OAK,
			OAK,
			4
		)
	b.call(
		"_blob", st, Vector3(0, 0.62, 0), Vector3(0.2, 0.17, 0.2), Color(0.09, 0.09, 0.1), 0.05, 0
	)
	# Lean-to on two oars, west of the fire.
	var o1 := Vector3(-2.2, 0, 1.2)
	var o2 := Vector3(-2.2, 0, -1.4)
	for o in [o1, o2]:
		b.call(
			"_tube", st, [o, o + Vector3(0.25, 1.55, 0)], [0.04, 0.035], OAK.lerp(SALT, 0.3), OAK, 4
		)
	var cloth := [
		o1 + Vector3(0.25, 1.55, 0),
		o2 + Vector3(0.25, 1.55, 0),
		o2 + Vector3(-1.5, 0.02, 0),
		o1 + Vector3(-1.5, 0.02, 0)
	]
	var cc := Color(0.33, 0.31, 0.27)
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(cc * (0.8 if k == 2 or k == 3 else 1.0))
		st.add_vertex(cloth[k])
	_box(
		st,
		Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.4, 0.3, 1.5)),
		Vector3(1.0, 0.6, 0.6),
		TAR.lerp(OAK, 0.5)
	)
	_box(
		st,
		Transform3D(
			Basis(Vector3.UP, 0.4) * Basis(Vector3(0, 0, 1), -0.9), Vector3(1.25, 0.75, 1.55)
		),
		Vector3(1.0, 0.05, 0.6),
		OAK
	)
	b.call(
		"_tube",
		st,
		[Vector3(-0.9, 0.0, -1.8), Vector3(-0.9, 0.62, -1.8)],
		[0.3, 0.3],
		OAK.lerp(TAR, 0.4),
		OAK,
		8
	)
	for k in range(4):
		b.call(
			"_tube",
			st,
			[Vector3(1.1, 0.04 + k * 0.05, -1.0), Vector3(1.1, 0.06 + k * 0.05, -1.0)],
			[0.3 - k * 0.04, 0.3 - k * 0.04],
			Color(0.38, 0.33, 0.23),
			Color(0.38, 0.33, 0.23),
			9
		)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 0.0, 0.02),
		b.call("_cyl", 0.75, 0.6),
		Transform3D(Basis(), Vector3(0, 0.3, 0))
	)
	# The fire itself: low emissive tongues (the flame particles sit on top).
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(5):
		var a4 := TAU * k / 5.0
		b.call(
			"_blob",
			fst,
			Vector3(cos(a4) * 0.12, 0.2, sin(a4) * 0.12),
			Vector3(0.09, 0.22, 0.09),
			Color(1.0, 0.55, 0.2),
			0.3,
			0
		)
	var fm: StandardMaterial3D = b.mat("coast_flame", Color.WHITE, 1.0, Color(1.0, 0.45, 0.14), 3.2)
	var flame: Mesh = b.call("_finish", fst, fm, "mesh_%s_flame" % id)
	b.call("_prop_body", holder, "LM_%s_flame" % id, flame, _xf(x, y, 0.0, 0.0))


func _cargo(holder: Node, id: String, x: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(16):
		var p := Vector2(x, y) + Vector2(rng.randf_range(-7, 6), rng.randf_range(-5, 9))
		if b.field_at(b.sd_sea, p.x, p.y) < -1.0:
			p.x += 3.0
		var o := w3(p.x - x, p.y - y, b.h_at(p.x, p.y) - b.h_at(x, y))
		var kind := k % 4
		var yaw := rng.randf() * TAU
		var tone := OAK.lerp(TAR, rng.randf_range(0.2, 0.7)).lerp(SALT, rng.randf_range(0.0, 0.3))
		if kind == 0:
			var lying := rng.randf() < 0.5
			var axis := Vector3(cos(yaw), 0, sin(yaw)) * 0.45 if lying else Vector3(0, 0.8, 0)
			var base := o + (Vector3(0, 0.3, 0) if lying else Vector3(0, -0.05, 0))
			b.call(
				"_tube",
				st,
				[base - axis * 0.5, base, base + axis * 0.5],
				[0.26, 0.31, 0.26],
				tone,
				tone,
				9
			)
		elif kind == 1:
			var size := Vector3(0.8, 0.6, 0.6) * rng.randf_range(0.8, 1.2)
			_box(
				st,
				Transform3D(
					Basis(Vector3.UP, yaw) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.2, 0.2)),
					o + Vector3(0, size.y * 0.35, 0)
				),
				size,
				tone
			)
		elif kind == 2:
			b.call(
				"_blob",
				st,
				o + Vector3(0, 0.18, 0),
				Vector3(0.4, 0.22, 0.3),
				Color(0.36, 0.32, 0.25),
				0.3,
				0
			)
		else:
			var d := Vector3(cos(yaw), 0, sin(yaw))
			b.call(
				"_tube",
				st,
				[
					o - d * 1.8 + Vector3(0, 0.05, 0),
					o + d * 1.2 + Vector3(0, 0.06, 0),
					o + d * 1.8 + Vector3(0, 0.05, 0)
				],
				[0.04, 0.05, 0.12],
				OAK.lerp(SALT, 0.4),
				OAK,
				4
			)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, _xf(x, y, 0.0, 0.0))


func _reef(
	holder: Node, id: String, x: float, y: float, spread: float, hmin: float, hmax: float
) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lichen := Color(0.4, 0.41, 0.37)
	var n := int(spread * spread * 1.4)
	var placed := []
	for k in range(n):
		var p := Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread) * 0.6)
		var r := rng.randf_range(0.32, 0.5)
		var ok := true
		for q in placed:
			if p.distance_to(q) < r * 1.75:
				ok = false
		if not ok or p.length() > spread:
			continue
		placed.append(p)
		var gx := x + p.x
		var gy := y + p.y
		if b.field_at(b.sd_walk, gx, gy) < 0.6 and b.field_at(b.sd_sea, gx, gy) > 0.5:
			continue  # keep columns off the walkable sand
		var fall := 1.0 - p.length() / spread
		var hh := lerpf(hmin, hmax, fall * rng.randf_range(0.6, 1.0))
		var base := w3(p.x, p.y, b.h_at(gx, gy) - b.h_at(x, y) - 0.4)
		var side := BASALT.lerp(Color(0.2, 0.19, 0.18), rng.randf())
		_prism(
			st,
			base,
			r,
			hh + 0.4,
			lichen.lerp(BASALT, rng.randf_range(0.2, 0.7)),
			side,
			rng.randf_range(-0.2, 0.2)
		)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, _xf(x, y, 0.0, 0.0))


func _wrack_heap(holder: Node, id: String, x: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(14):
		var p := Vector3(rng.randf_range(-3.0, 3.0), 0.12, rng.randf_range(-1.2, 1.2))
		b.call(
			"_blob",
			st,
			p,
			Vector3(rng.randf_range(0.4, 0.9), 0.09, rng.randf_range(0.3, 0.6)),
			WRACK.lerp(Color(0.25, 0.22, 0.09), rng.randf()),
			0.6,
			1
		)
	for k in range(6):
		var a := rng.randf() * TAU
		var p0 := Vector3(rng.randf_range(-3.0, 3.0), 0.1, rng.randf_range(-1.0, 1.0))
		b.call(
			"_tube",
			st,
			[p0, p0 + Vector3(cos(a), 0.05, sin(a)) * 1.4],
			[0.04, 0.02],
			Color(0.2, 0.15, 0.06),
			Color(0.28, 0.22, 0.08),
			4
		)
	var mesh: Mesh = b.call("_finish", st, b.mat("coast_wrack", Color.WHITE, 0.45), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, _xf(x, y, 15.0, 0.05))


func _weir(holder: Node, id: String, x: float, y: float) -> void:
	## Leaning stake rows with sagging wattle, either side of the catwalk, set
	## across the channel's current (living-sea pack 02, Irish intertidal weirs).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t: Dictionary = b.z["togher"][0]
	for tt in b.z["togher"]:
		if tt["kind"] == "weir_catwalk":
			t = tt
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var dir := (c - a).normalized()
	var across := Vector2(-dir.y, dir.x)
	var oy: float = b.h_at(x, y)
	var wl := 0.0
	for pl in b.z["pools"]:
		if pl["name"] == "weir_channel":
			wl = b.pool_water_y(pl)
	for row in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		for k in range(-9, 10):
			if absf(k) < 2:
				continue  # the gap the tide tore, where the catwalk now runs
			var p: Vector2 = Vector2(x, y) + dir * (k * 0.9) + across * (float(row) * 1.35)
			var top := 0.9 + rng.randf_range(-0.3, 0.4)
			var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
			var base := w3(p.x - x, p.y - y, b.h_at(p.x, p.y) - oy - 0.5)
			var tip := Vector3(base.x, wl - oy + top, base.z) + lean
			b.call(
				"_tube", st, [base, tip], [0.07, 0.05], TAR.lerp(SALT, 0.3), OAK.lerp(SALT, 0.5), 5
			)
			if prev != Vector3.ZERO and rng.randf() < 0.75:
				for lvl in [0.0, 0.22, 0.44]:
					var sag := Vector3(0, -0.12 - rng.randf() * 0.1, 0)
					var q0 := prev + Vector3(0, -0.4 + lvl, 0)
					var q1 := Vector3(base.x, wl - oy - 0.1 + lvl, base.z)
					b.call(
						"_tube",
						st,
						[q0, (q0 + q1) * 0.5 + sag, q1],
						[0.03, 0.03, 0.03],
						Color(0.22, 0.17, 0.1),
						Color(0.3, 0.24, 0.14),
						3
					)
			prev = Vector3(tip.x, wl - oy + 0.3, tip.z)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, Transform3D(Basis(), w3(x, y, oy)))


func _build_crossing(holder: Node, t: Dictionary) -> void:
	## The deck the hero walks on: weir catwalk planks, or the fallen mast with
	## hatch boards lashed beside it.
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var ends: Vector2 = b.call("togher_ends", t)
	var y := ends.x
	var dir := (c - a).normalized()
	var width := float(t["width"])
	var length := a.distance_to(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := w3(a.x, a.y, y)
	var yaw := atan2(-dir.x, dir.y)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, atan2(ends.y - ends.x, length))
	if t["kind"] == "fallen_mast":
		b.call(
			"_tube",
			st,
			[
				Vector3(0, -0.1, 0.8),
				Vector3(0, -0.05, -length * 0.5),
				Vector3(0, -0.12, -length - 0.8)
			],
			[0.34, 0.32, 0.26],
			TAR.lerp(SALT, 0.35),
			OAK.lerp(SALT, 0.4),
			8
		)
		var n := int(length / 0.7)
		for k in range(n):
			var z := -(k + 0.5) * length / n
			_box(
				st,
				Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(width * 0.25, 0.05, z)
				),
				Vector3(width * 0.7, 0.07, 0.62),
				OAK.lerp(SALT, rng.randf_range(0.1, 0.4))
			)
		for k in range(4):
			var z2 := -length * (k + 0.5) / 4.0
			b.call(
				"_tube",
				st,
				[Vector3(-0.4, 0.1, z2), Vector3(0.3, 0.25, z2), Vector3(width * 0.6, 0.08, z2)],
				[0.03, 0.03, 0.03],
				Color(0.4, 0.36, 0.27),
				Color(0.4, 0.36, 0.27),
				3
			)
	else:
		var n2 := int(length / 0.32)
		for k in range(n2):
			var z3 := -(k + 0.5) * length / n2
			var gap := rng.randf() < 0.07
			if gap:
				continue
			_box(
				st,
				Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)),
					Vector3(rng.randf_range(-0.05, 0.05), 0.0, z3)
				),
				Vector3(width * rng.randf_range(0.92, 1.05), 0.06, 0.27),
				TAR.lerp(OAK, rng.randf_range(0.3, 0.9))
			)
		for sd in [-1.0, 1.0]:
			b.call(
				"_tube",
				st,
				[
					Vector3(sd * width * 0.45, -0.06, 0.3),
					Vector3(sd * width * 0.45, -0.06, -length - 0.3)
				],
				[0.07, 0.07],
				TAR,
				TAR,
				4
			)
			for k in range(4):
				var zz := -length * k / 3.0
				b.call(
					"_tube",
					st,
					[Vector3(sd * width * 0.5, -1.4, zz), Vector3(sd * width * 0.5, 0.45, zz)],
					[0.08, 0.06],
					TAR.lerp(SALT, 0.3),
					OAK.lerp(SALT, 0.4),
					5
				)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_cross_%s" % t["name"])
	b.call("_prop_body", holder, "Crossing_%s" % t["name"], mesh, Transform3D(basis, o))


func _ribs(holder: Node, id: String, x: float, y: float) -> void:
	## An older wreck: keel, a few ribs and the stem post listing on the bank.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_tube",
		st,
		[Vector3(-6, -0.2, 0), Vector3(0, -0.1, 0), Vector3(6, 0.1, 0)],
		[0.15, 0.15, 0.13],
		TAR.lerp(SALT, 0.4),
		TAR.lerp(SALT, 0.4),
		5
	)
	for k in range(9):
		var u := -5.0 + k * 1.2
		if k == 3 or k == 6:
			continue
		for sd in [-1.0, 1.0]:
			var tall := 1.8 - absf(u) * 0.12 + rng.randf_range(-0.4, 0.2)
			b.call(
				"_tube",
				st,
				[Vector3(u, -0.1, 0), Vector3(u, 0.4, sd * 1.3), Vector3(u + 0.1, tall, sd * 1.75)],
				[0.1, 0.08, 0.05],
				TAR.lerp(SALT, 0.5),
				SALT,
				4
			)
	b.call(
		"_tube",
		st,
		[Vector3(6, 0.1, 0), Vector3(6.6, 1.4, 0), Vector3(6.5, 3.0, 0)],
		[0.15, 0.13, 0.08],
		TAR.lerp(SALT, 0.4),
		SALT,
		5
	)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, _xf(x, y, -40.0, 0.3, Vector3(-8.0, 0, 0)))


func _round_tower(holder: Node, id: String, x: float, y: float) -> void:
	## The broken round tower: tapering rubble shaft, a door well above the
	## ground with fire light inside, a jagged broken top and rubble at the foot.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 18
	var rings := 14
	var tall := 15.0
	for r in range(rings):
		for k in range(sides):
			var k2 := (k + 1) % sides
			var t0 := float(r) / rings
			var t1 := float(r + 1) / rings
			var top0 := tall * t0
			var top1 := tall * t1
			var a0 := TAU * k / sides
			var a1 := TAU * k2 / sides
			# The broken top: some columns stop short.
			var brk := tall * (0.82 + 0.18 * absf(sin(k * 1.9 + 0.7)))
			if top0 >= brk:
				continue
			top1 = minf(top1, brk)
			var r0 := lerpf(2.7, 2.15, top0 / tall)
			var r1 := lerpf(2.7, 2.15, top1 / tall)
			# The door faces south-east, toward the camera, 3 m up.
			var door := (k == 2 or k == 3) and top0 >= 3.0 and top1 <= 5.2
			var course := 0.85 + 0.15 * sin(top0 * 9.0 + k * 2.1)
			var col := (
				STONE.lerp(Color(0.28, 0.28, 0.27), 0.5 + 0.5 * sin(k * 3.7 + r * 1.3)) * course
			)
			if door:
				col = Color(0.03, 0.025, 0.02)
			var v := [
				Vector3(cos(a0) * r0, top0 - 0.6, sin(a0) * r0),
				Vector3(cos(a1) * r0, top0 - 0.6, sin(a1) * r0),
				Vector3(cos(a1) * r1, top1 - 0.6, sin(a1) * r1),
				Vector3(cos(a0) * r1, top1 - 0.6, sin(a0) * r1)
			]
			var cs := [col * 0.85, col * 0.85, col, col]
			for j in [0, 2, 1, 0, 3, 2]:
				st.set_color(cs[j])
				st.add_vertex(v[j])
	for k in range(22):
		var a := rng.randf() * TAU
		var rr := rng.randf_range(2.6, 5.0)
		b.call(
			"_blob",
			st,
			Vector3(cos(a) * rr, 0.1, sin(a) * rr),
			Vector3(0.4, 0.25, 0.32) * rng.randf_range(0.6, 1.4),
			STONE * 0.85,
			0.3,
			0
		)
	var smat: StandardMaterial3D = b.mat("coast_tower", Color.WHITE, 0.92)
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh: Mesh = b.call("_finish", st, smat, "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 0.0, 0.0),
		b.call("_cyl", 2.8, 8.0),
		Transform3D(Basis(), Vector3(0, 4, 0))
	)
	# Fire glow in the door (the light that motivates the warm patch on the knoll).
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a13 := TAU * 2.5 / sides
	b.call(
		"_blob",
		fst,
		Vector3(cos(a13) * 2.3, 3.1, sin(a13) * 2.3),
		Vector3(0.35, 0.3, 0.35),
		Color(1.0, 0.55, 0.2),
		0.3,
		0
	)
	var fm: StandardMaterial3D = b.mat("coast_flame", Color.WHITE, 1.0, Color(1.0, 0.45, 0.14), 3.2)
	var glow: Mesh = b.call("_finish", fst, fm, "mesh_%s_fire" % id)
	b.call("_prop_body", holder, "LM_%s_fire" % id, glow, _xf(x, y, 0.0, 0.0))


func _rag_tree(holder: Node, id: String, x: float, y: float) -> void:
	var tree: Mesh = b.call("_snag_mesh", 77, 4.2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rag_cols := [
		Color(0.55, 0.52, 0.45),
		Color(0.36, 0.14, 0.11),
		Color(0.17, 0.22, 0.34),
		Color(0.45, 0.4, 0.3)
	]
	for k in range(34):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.4, 1.5)
		var p := Vector3(cos(a) * r + 0.6, rng.randf_range(1.8, 3.6), sin(a) * r)
		var w := Vector3(0.04, 0, 0.03)
		var drop := Vector3(rng.randf_range(0.05, 0.2), -rng.randf_range(0.3, 0.6), 0.02)
		var c: Color = rag_cols[k % rag_cols.size()]
		for v in [p - w, p + w, p + w + drop, p - w, p + w + drop, p - w + drop]:
			st.set_color(c)
			st.add_vertex(v)
	var rags: Mesh = b.call("_finish", st, _cloth(), "mesh_%s_rags" % id)
	var xf := _xf(x, y, 0.0, 0.05)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		tree,
		xf,
		b.call("_cyl", 0.3, 2.0),
		Transform3D(Basis(), Vector3(0, 1, 0))
	)
	b.call("_prop_body", holder, "LM_%s_rags" % id, rags, xf)


func _cairn(holder: Node, id: String, x: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers := 7
	for l in range(layers):
		var rr := 0.95 * (1.0 - float(l) / layers) + 0.12
		var n := maxi(1, int(rr * 7))
		for k in range(n):
			var a := TAU * k / n + l * 0.6
			var p := Vector3(cos(a) * rr * 0.7, 0.06 + l * 0.2, sin(a) * rr * 0.7)
			b.call(
				"_blob",
				st,
				p,
				Vector3(0.3, 0.1, 0.24),
				STONE.lerp(Color(0.5, 0.5, 0.47), rng.randf()),
				0.2,
				0
			)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 0.0, 0.05),
		b.call("_cyl", 0.8, 1.4),
		Transform3D(Basis(), Vector3(0, 0.7, 0))
	)


func _banner(holder: Node, id: String, x: float, y: float) -> void:
	## The Wrack Herald's fleet banner: a mast-spar planted in the sand, a
	## sodden, torn banner of dark sea-blue with a pale crescent.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_tube",
		st,
		[Vector3(0, -0.3, 0), Vector3(0.1, 4.2, 0)],
		[0.12, 0.08],
		TAR,
		TAR.lerp(SALT, 0.3),
		6
	)
	b.call(
		"_tube", st, [Vector3(-0.1, 3.9, -1.2), Vector3(0.1, 3.95, 1.2)], [0.05, 0.05], TAR, TAR, 4
	)
	var n := 8
	for i in range(n):
		for j in range(6):
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var v0 := float(j) / 6.0
			var v1 := float(j + 1) / 6.0
			if v1 > 0.7 + 0.3 * sin(i * 2.3) and j > 2:
				continue  # torn hem
			var quad := []
			for q in [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]:
				var z: float = -1.1 + q.x * 2.2
				var yy: float = 3.9 - q.y * 2.4
				quad.append(Vector3(0.12 + sin(q.x * 5.0 + q.y * 3.0) * 0.12, yy, z))
			var mark := (
				Vector2(u0 - 0.5, v0 - 0.4).length() < 0.25
				and Vector2(u0 - 0.6, v0 - 0.35).length() > 0.18
			)
			var c := Color(0.48, 0.48, 0.44) if mark else Color(0.08, 0.1, 0.14)
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(c)
				st.add_vertex(quad[k])
	var mesh: Mesh = b.call("_finish", st, _cloth(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 40.0, 0.0),
		b.call("_cyl", 0.2, 3.0),
		Transform3D(Basis(), Vector3(0, 1.5, 0))
	)
	# The witch-light: a small hostile-green flame on the spar top.
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_blob", gst, Vector3(0.1, 4.35, 0), Vector3(0.12, 0.2, 0.12), Color(0.5, 0.9, 0.55), 0.3, 0
	)
	var gm: StandardMaterial3D = b.mat(
		"coast_witchlight", Color.WHITE, 1.0, Color(0.45, 0.9, 0.5), 4.0
	)
	var g: Mesh = b.call("_finish", gst, gm, "mesh_%s_light" % id)
	b.call("_prop_body", holder, "LM_%s_light" % id, g, _xf(x, y, 40.0, 0.0))


func _gate(holder: Node, id: String, x: float, y: float) -> void:
	## Ballywrack's bawn wall and gate on the clifftop: rubble wall with a
	## timber gate, a lantern on the post and a thatched cabin roof beyond.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd in [-1.0, 1.0]:
		for k in range(10):
			var u: float = sd * (1.8 + k * 1.1)
			var hh := 2.1 - k * 0.04 + rng.randf_range(-0.1, 0.1)
			_box(
				st,
				Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)),
					Vector3(u, hh * 0.5 - 0.3, -absf(u) * 0.25)
				),
				Vector3(1.15, hh, 0.9),
				STONE.lerp(Color(0.3, 0.3, 0.28), rng.randf())
			)
		_box(
			st, Transform3D(Basis(), Vector3(sd * 1.5, 1.1, 0)), Vector3(0.5, 2.8, 0.5), STONE * 0.9
		)
	_box(
		st,
		Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.6, 0.9, 0.6)),
		Vector3(1.4, 1.9, 0.12),
		OAK.lerp(TAR, 0.4)
	)
	# Cabin beyond the wall: rounded rubble walls, hipped thatch.
	var cab := Vector3(-3.0, 0.0, -7.0)
	b.call(
		"_blob",
		st,
		cab + Vector3(0, 0.9, 0),
		Vector3(3.2, 1.0, 2.2),
		Color(0.45, 0.44, 0.4),
		0.08,
		1
	)
	b.call(
		"_blob",
		st,
		cab + Vector3(0, 2.2, 0),
		Vector3(3.5, 1.2, 2.5),
		Color(0.3, 0.25, 0.16),
		0.15,
		1
	)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var box := BoxShape3D.new()
	box.size = Vector3(24.0, 3.0, 1.2)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, -45.0, 0.1),
		box,
		Transform3D(Basis(), Vector3(0, 1.0, -1.5))
	)
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_blob",
		lst,
		Vector3(1.5, 2.7, 0.35),
		Vector3(0.14, 0.18, 0.14),
		Color(1.0, 0.6, 0.25),
		0.1,
		0
	)
	b.call(
		"_blob",
		lst,
		cab + Vector3(1.2, 1.0, 2.15),
		Vector3(0.25, 0.25, 0.06),
		Color(1.0, 0.55, 0.22),
		0.05,
		0
	)
	var lm: StandardMaterial3D = b.mat("coast_flame", Color.WHITE, 1.0, Color(1.0, 0.45, 0.14), 3.2)
	var lantern: Mesh = b.call("_finish", lst, lm, "mesh_%s_lantern" % id)
	b.call("_prop_body", holder, "LM_%s_lantern" % id, lantern, _xf(x, y, -45.0, 0.1))


# --- atmosphere -----------------------------------------------------------------


func build_atmosphere(builder: Object, holder: Node) -> void:
	b = builder
	_build_rain(holder)
	for lm in b.z["landmarks"]:
		var p := w3(lm["pos"][0], lm["pos"][1], b.h_at(lm["pos"][0], lm["pos"][1]))
		if lm["kind"] == "campfire":
			b.call(
				"_particles",
				holder,
				"Flame_%s" % lm["id"],
				p + Vector3(0, 0.35, 0),
				Vector3(0.22, 0.05, 0.22),
				60,
				Color(1.0, 0.45, 0.14),
				7.0,
				0.55,
				Vector3(0, 1.0, 0),
				0.16
			)
			b.call(
				"_particles",
				holder,
				"Embers_%s" % lm["id"],
				p + Vector3(0, 0.5, 0),
				Vector3(0.35, 0.2, 0.35),
				50,
				Color(1.0, 0.5, 0.18),
				6.0,
				2.4,
				Vector3(0.3, 1.3, 0),
				0.035
			)
			_soft(
				holder,
				"Smoke_%s" % lm["id"],
				p + Vector3(0, 1.6, 0),
				Vector3(0.4, 0.6, 0.4),
				40,
				Color(0.34, 0.33, 0.33, 0.35),
				0.0,
				6.0,
				Vector3(0.6, 0.9, 0.2),
				1.4
			)
		elif lm["kind"] == "round_tower":
			_soft(
				holder,
				"Smoke_%s" % lm["id"],
				p + Vector3(0, 13.0, 0),
				Vector3(1.2, 0.8, 1.2),
				30,
				Color(0.34, 0.33, 0.33, 0.3),
				0.0,
				7.0,
				Vector3(0.7, 0.8, 0.2),
				2.0
			)
		elif lm["kind"] == "banner_spar":
			b.call(
				"_particles",
				holder,
				"WitchMotes_%s" % lm["id"],
				p + Vector3(0, 3.0, 0),
				Vector3(1.5, 1.5, 1.5),
				24,
				Color(0.45, 0.9, 0.5),
				3.0,
				3.0,
				Vector3(0, 0.3, 0),
				0.05
			)
	# Sea spray off the surf along the shore beside the strand.
	var k := 0
	var y := float(b.by0) + 4.0
	while y < b.by1:
		var x := float(b.bx0)
		while x < b.bx1:
			var sd: float = b.field_at(b.sd_sea, x, y)
			if sd > -3.0 and sd < 0.0 and b.field_at(b.sd_walk, x, y) < 4.0:
				_soft(
					holder,
					"Spray%02d" % k,
					w3(x, y, 0.5),
					Vector3(5.0, 0.3, 5.0),
					14,
					Color(0.75, 0.78, 0.8, 0.14),
					0.0,
					3.0,
					Vector3(0.8, 0.4, 0.0),
					2.2
				)
				k += 1
				x += 14.0
			x += 2.0
		y += 14.0


func _build_rain(holder: Node) -> void:
	## Constant rain: one emitter per 40 m chunk that holds walkable ground, so
	## the camera only draws what it can see. Thin streaks that keep upright.
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.74, 0.8, 0.18)
	q.material = m
	b.save_res(q, "rain_streak")
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 0.5, 20)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0, -2, 0)
	b.save_res(pm, "rain_process")
	for cy in range(b.by0, b.by1, CHUNK):
		for cx in range(b.bx0, b.bx1, CHUNK):
			var any := false
			var hsum := 0.0
			var hn := 0
			for yy in range(cy, mini(cy + CHUNK, b.by1), 4):
				for xx in range(cx, mini(cx + CHUNK, b.bx1), 4):
					if b.field_at(b.sd_walk, xx, yy) < 10.0:
						any = true
						hsum += float(b.h_at(xx, yy))
						hn += 1
			if not any:
				continue
			var p := GPUParticles3D.new()
			p.amount = 1400
			p.lifetime = 1.1
			p.preprocess = 1.1
			p.process_material = pm
			p.draw_pass_1 = q
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.position = w3(cx + CHUNK * 0.5, cy + CHUNK * 0.5, hsum / hn + 14.0)
			p.visibility_aabb = AABB(Vector3(-22, -20, -22), Vector3(44, 22, 44))
			b.add(holder, p, "Rain_%d_%d" % [cx, cy])


func _soft(
	holder: Node,
	name: String,
	pos: Vector3,
	box: Vector3,
	amount: int,
	col: Color,
	_emit: float,
	life: float,
	vel: Vector3,
	size: float
) -> void:
	## Smoke and spray puffs: unlit soft discs (a radial gradient, so they never
	## read as squares) that grow and fade over their life.
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.position = pos
	p.visibility_aabb = AABB(-box - Vector3(3, 3, 3), box * 2.0 + Vector3(6, 10, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = vel.normalized()
	pm.initial_velocity_min = vel.length() * 0.5
	pm.initial_velocity_max = vel.length() * 1.1
	pm.spread = 25.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	m.albedo_texture = tex
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, p, name)
