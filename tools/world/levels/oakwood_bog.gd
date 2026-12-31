extends RefCounted
## The black pools of Doirewood (World & Levels tool, not shipped): what makes the
## clearing a bog. Peat banks under a lip of bog moss round every channel, sedge,
## heather and bog cotton on the hummocks, drowned oaks bleached to bone, mist lying on
## the water and the stag the bog took. dress_oakwood.gd calls it.
##
## References: concept pack 2026-12-20-act3-doirewood-arrival, view 03 (pale curving
## snags, rose sky in black water, a skin of mist, sedge to the brink of every pool);
## Irish raised bogs (peat faces under a turf lip, sphagnum lawns, bog oak). Original work.

const TURF_BLADE := preload("res://assets/shaders/world/turf_blade.gdshader")
const MIST := preload("res://assets/shaders/world/coast_mist.gdshader")
## The clearing that is a bog.
const PLACE := "black_pools"
## Side of the patches grasses are drawn in, metres.
const PATCH := 16.0
## Where a bank's lip stands, by distance from the water's own edge: out over the slope
## the ground makes there, so that none of it shows as a grey beach.
const LIP := -0.3
## Metres between two points along a bank.
const BANK_STEP := 0.3
## Section of a bank from the turf to under the water: metres out over the water, height
## above the ground behind it, how mossy it is, light on it.
const BANK := [
	[-1.1, -0.1, 1.0, 1.0],
	[-0.55, 0.01, 1.0, 1.0],
	[-0.12, 0.05, 1.0, 1.05],
	[0.12, 0.02, 0.8, 0.95],
	[0.2, -0.05, 0.1, 1.0],
	[0.1, -0.13, -0.5, 0.8],
	[0.06, -0.24, -0.5, 1.1],
	[0.16, -0.38, -0.5, 0.75],
	[0.4, -0.9, -0.5, 0.4]
]

var b: Object
var d: Object  # dress_oakwood.gd
var kit: RefCounted
var rng := RandomNumberGenerator.new()
var wander := FastNoiseLite.new()
var crumbs := FastNoiseLite.new()


func _init(builder: Object, dresser: Object) -> void:
	b = builder
	d = dresser
	kit = dresser.kit
	wander.seed = 91
	wander.frequency = 0.3
	crumbs.seed = 92
	crumbs.frequency = 1.1


func build(holder: Node) -> void:
	_black_water()
	_peat_banks(holder)
	_plant(holder)
	_drowned_oaks(holder)


# --- water ------------------------------------------------------------------


func _black_water() -> void:
	## Peat water under a clearing sky: no rain on it, less weed, and the last rose light
	## lying in a few long calm lanes. The water must stay darker than the ground beside it:
	## the hero is pale, and pale pools draw the eye off him.
	var m := load(b.out_dir + "/water_material.res") as ShaderMaterial
	m.set_shader_parameter("rain", 0.0)
	m.set_shader_parameter("sheen_strength", 0.05)
	m.set_shader_parameter("weed_cover", 0.3)
	m.set_shader_parameter("weed_rim", 0.0)
	m.set_shader_parameter("weed_color", Color(0.2, 0.225, 0.115))
	m.set_shader_parameter("sky_color", Color(0.33, 0.29, 0.36))
	m.set_shader_parameter("gleam", 0.21)
	m.set_shader_parameter("gleam_from", 0.65)
	m.set_shader_parameter("mirror_reach", 3.5)
	m.set_shader_parameter("gleam_color", Color(0.56, 0.45, 0.5))
	b.save_res(m, "water_material")


## Mist as two torn sheets under the lip of the banks, so it lies on the water and never
## on the ground or the planks. It takes the place of the generator's fog boxes: those
## stood in the picture as pale upright bands.
func mist(holder: Node) -> void:
	for n in holder.get_children():
		if n is FogVolume and String(n.name).begins_with("Mist"):
			holder.remove_child(n)
			n.free()
	var m := ShaderMaterial.new()
	m.shader = MIST
	m.set_shader_parameter("mist_color", Color(0.33, 0.33, 0.42))
	m.set_shader_parameter("thickness", 0.12)
	# Over the water, which is see-through too.
	m.render_priority = 1
	b.save_res(m, "bog_mist_material")
	var wy := _water_y()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Dictionary = b._clearing(PLACE)
	const STEP := 1.0
	for upper in [0.0, 1.0]:
		var y: float = c["center"][1] - c["radii"][1] - 10.0
		while y < c["center"][1] + c["radii"][1] + 10.0:
			var x: float = c["center"][0] - c["radii"][0] - 10.0
			while x < c["center"][0] + c["radii"][0] + 10.0:
				var q := [
					Vector2(x, y),
					Vector2(x + STEP, y),
					Vector2(x + STEP, y + STEP),
					Vector2(x, y + STEP)
				]
				if q.any(func(p: Vector2) -> bool: return b.lerp_field(b.sd_pool, p.x, p.y) < 0.4):
					for k in [0, 2, 1, 0, 3, 2]:
						var p: Vector2 = q[k]
						var thick := smoothstep(0.5, -1.5, b.lerp_field(b.sd_pool, p.x, p.y))
						thick *= smoothstep(0.1, 1.4, b.lerp_field(b.sd_plank, p.x, p.y))
						st.set_color(Color(thick, upper, 0.0))
						st.set_normal(Vector3.UP)
						st.add_vertex(b.w3(p.x, p.y, wy + 0.1 + 0.16 * upper))
				x += STEP
			y += STEP
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "bog_mist")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, "BogMist")


func _water_y() -> float:
	for pl in b.z["pools"]:
		if pl["name"] == "central_pool":
			return b.pool_water_y(pl)
	return 0.0


# --- banks ------------------------------------------------------------------


func _in_bog(x: float, y: float, more := 5.0) -> bool:
	## In the clearing, or `more` metres past it.
	var c: Dictionary = b._clearing(PLACE)
	var off := Vector2(x - c["center"][0], y - c["center"][1])
	return (off / Vector2(c["radii"][0] + more, c["radii"][1] + more)).length() < 1.0


func _peat_banks(holder: Node) -> void:
	var peat: Material = kit.solid_mat(
		"peat",
		{
			"dark_color": Color(0.035, 0.026, 0.021),
			"light_color": Color(0.13, 0.094, 0.07),
			"moss_dark": Color(0.1, 0.095, 0.05),
			"moss_light": Color(0.235, 0.215, 0.125),
			"grain": Vector2(2.2, 17.0),
			"moss_on_top": 0.4
		}
	)
	var shore := func(x: float, y: float) -> float: return b.lerp_field(b.sd_pool, x, y)
	var n := 0
	for run: Array in d.road._contours(shore, LIP):
		if not run.any(func(p: Vector2) -> bool: return _in_bog(p.x, p.y)):
			continue
		var points: Array[Vector2] = d.road._resampled(run, BANK_STEP)
		var from := 0
		while from < points.size() - 1:
			var to := mini(from + 40, points.size() - 1)
			if _in_bog(points[from].x, points[from].y, 14.0):
				_bank(holder, points, from, to, n, peat)
				n += 1
			from = to
	print("peat banks %d stretches" % n)


func _bank(
	holder: Node, points: Array[Vector2], from: int, to: int, n: int, peat: Material
) -> void:
	var mid := points[(from + to) / 2]
	var origin: Vector3 = b.w3(mid.x, mid.y, b.h_at(mid.x, mid.y))
	var st: SurfaceTool = kit.begin()
	var grid := []
	var wy := _water_y()
	for i in range(from, to + 1):
		var p := points[i]
		var land := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).orthogonal()
		var slope := Vector2(
			b.lerp_field(b.sd_pool, p.x + 0.6, p.y) - b.lerp_field(b.sd_pool, p.x - 0.6, p.y),
			b.lerp_field(b.sd_pool, p.x, p.y + 0.6) - b.lerp_field(b.sd_pool, p.x, p.y - 0.6)
		)
		land = land.normalized() * (1.0 if land.dot(slope) > 0.0 else -1.0)
		var back := p + land * 1.1
		# Where the channel runs on under the wood's bank, only its foot is cut; and a
		# narrow point of land stands as high as the rest.
		var top := clampf(b.h_at(back.x, back.y), wy + 0.3, wy + 0.62)
		# On a narrow point the turf stops short of the far shore.
		var deep := 0.1
		while deep < 1.1:
			var q := p + land * (deep + 0.1)
			if b.lerp_field(b.sd_pool, q.x, q.y) < LIP + 0.55 * (deep + 0.1):
				break
			deep += 0.1
		# Bites out of the edge, and tongues of moss that hang on.
		var bite := 0.3 * wander.get_noise_2d(p.x, p.y) + 0.12 * crumbs.get_noise_2d(p.x, p.y)
		# Under the planks it is worn down to the mud.
		var worn := smoothstep(1.0, 0.2, b.lerp_field(b.sd_plank, p.x, p.y))
		var row := []
		for j in range(BANK.size()):
			var s: Array = BANK[j]
			var out := maxf(float(s[0]), -deep) + bite * smoothstep(-0.8, 0.0, float(s[0]))
			out += 0.06 * crumbs.get_noise_2d(p.x * 2.0 + j * 9.0, p.y * 2.0)
			var up := float(s[1]) + 0.05 * crumbs.get_noise_2d(p.x + 40.0, p.y + j) * float(j > 0)
			up -= worn * 0.14 * smoothstep(-0.6, 0.0, float(s[0]))
			var at := p - land * out
			var ground := top if j > 0 else float(b.h_at(at.x, at.y)) + 0.02
			row.append(b.w3(at.x, at.y, ground + up) - origin)
		grid.append(row)
	for i in range(grid.size() - 1):
		var inland: Vector3 = grid[i][0] - grid[i][3]
		for j in range(BANK.size() - 1):
			var a: Vector3 = grid[i][j]
			var facing: Vector3 = (grid[i + 1][j] - a).cross(grid[i][j + 1] - a)
			var flip := facing.dot(Vector3.UP - inland.normalized()) < 0.0
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for k in [0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]:
				var s: Array = BANK[q[k][1]]
				st.set_color(Color(s[2], s[3], 0.0, 0.5))
				st.set_uv(Vector2((from + q[k][0]) * BANK_STEP, float(s[1]) - 0.3 * float(s[0])))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(grid[q[k][0]][q[k][1]])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = kit.save([[st, peat]], "peat_bank_%d" % n)
	mi.position = origin
	mi.layers = d.FOLIAGE_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, "PeatBank%d" % n)


# --- plants -----------------------------------------------------------------


func _blade_mat() -> Material:
	if not b.mats.has("bog_blades"):
		var m := ShaderMaterial.new()
		m.shader = TURF_BLADE
		m.set_shader_parameter("sway", 0.05)
		m.resource_name = "bog_blades"
		b.mats["bog_blades"] = m
	return b.mats["bog_blades"]


## A tuft of real blades that rise and fall over. o: count, tall [from, to], spread (at
## the foot), fall (how far a blade leans out, share of its length), wide (metres), foot
## and tips (colours), joints (3 bends a long blade smoothly, 2 is enough for a short
## one and costs three triangles in place of five), heads (how many carry a white tuft of
## bog cotton).
func _tuft(name: String, seed_i: int, o: Dictionary) -> Mesh:
	rng.seed = seed_i
	var st: SurfaceTool = kit.begin()
	var tips: Array = o["tips"]
	var foot: Color = o["foot"]
	var joints := int(o.get("joints", 2))
	var widths := [0.7, 1.0, 0.75, 0.0] if joints == 3 else [0.8, 0.95, 0.0]
	for k in range(int(o["count"])):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var tall := rng.randf_range(o["tall"][0], o["tall"][1])
		var at := out * sqrt(rng.randf()) * float(o["spread"])
		var fall := tall * float(o["fall"]) * rng.randf_range(0.3, 1.3)
		var across := out.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
		var wide: float = o["wide"]
		var tip: Color = tips[rng.randi_range(0, tips.size() - 1)]
		var line := []
		for i in range(joints + 1):
			var t := float(i) / joints
			var up := tall * (t - 0.35 * float(o["fall"]) * t * t)
			line.append(at + out * fall * t * t + Vector3.UP * (up - 0.03))
		for i in range(joints):
			var w0: Vector3 = across * wide * widths[i]
			var w1: Vector3 = across * wide * widths[i + 1]
			var c0 := foot.lerp(tip, float(i) / joints)
			var c1 := foot.lerp(tip, float(i + 1) / joints)
			var tri := [[line[i] - w0, c0, i], [line[i] + w0, c0, i], [line[i + 1] + w1, c1, i + 1]]
			if i < joints - 1:
				tri += [[line[i] - w0, c0, i], [line[i + 1] + w1, c1, i + 1]]
				tri += [[line[i + 1] - w1, c1, i + 1]]
			for v: Array in tri:
				_blade_point(st, v[0], v[1], float(v[2]) / joints)
		if k < int(o.get("heads", 0)):
			# Cotton hangs in a tuft to the lee of its stem.
			for j in range(4):
				var h := Vector3(
					rng.randf_range(-1, 1), rng.randf_range(-1, 0.6), rng.randf_range(-1, 1)
				)
				var side := h.cross(Vector3(0.3, 1, 0.5)).normalized() * 0.035
				for v: Vector3 in [
					line[joints] + side, line[joints] - side, line[joints] + h.normalized() * 0.075
				]:
					_blade_point(st, v, Color(0.44, 0.42, 0.38), 1.0)
	return kit.save([[st, _blade_mat()]], name)


func _blade_point(st: SurfaceTool, at: Vector3, c: Color, sway: float) -> void:
	st.set_color(Color(c.r, c.g, c.b, sway * sway))
	st.set_normal(Vector3.UP)
	st.add_vertex(at)


func _cushion(name: String, seed_i: int, mat: Material) -> Mesh:
	## A low hump of bog moss, lobed at its edge.
	rng.seed = seed_i
	var st: SurfaceTool = kit.begin()
	const SIDES := 14
	var turn := rng.randf() * 40.0
	var rings := []
	for r: Array in [[0.0, 0.2], [0.38, 0.18], [0.72, 0.11], [1.0, -0.06]]:
		var row := []
		for k in range(SIDES):
			var a := TAU * k / SIDES
			var lobe := 1.0 + 0.55 * wander.get_noise_2d(cos(a) * 3.0 + turn, sin(a) * 3.0)
			var up := float(r[1]) * (1.0 + 0.6 * crumbs.get_noise_2d(cos(a) * r[0] + turn, sin(a)))
			row.append(Vector3(cos(a) * r[0] * lobe, up, sin(a) * r[0] * lobe) * 0.5)
		rings.append(row)
	for i in range(3):
		for k in range(SIDES):
			var n := (k + 1) % SIDES
			for v: Vector3 in [
				rings[i][k],
				rings[i][n],
				rings[i + 1][n],
				rings[i][k],
				rings[i + 1][n],
				rings[i + 1][k]
			]:
				st.set_color(Color(1.3, 0.8 + v.y * 2.4, 0.0, 0.5))
				st.set_uv(Vector2(v.x, v.z))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(v)
	st.generate_normals()
	return kit.save([[st, mat]], name)


func _plant(holder: Node) -> void:
	var olive := [Color(0.17, 0.18, 0.1), Color(0.22, 0.205, 0.125), Color(0.14, 0.155, 0.095)]
	var straw := [Color(0.29, 0.235, 0.155), Color(0.225, 0.18, 0.125), Color(0.19, 0.175, 0.115)]
	var dark := Color(0.075, 0.07, 0.05)
	var sedge := {"count": 26, "spread": 0.13, "wide": 0.011, "foot": dark}
	var heath := [Color(0.15, 0.085, 0.09), Color(0.11, 0.07, 0.075), Color(0.13, 0.1, 0.07)]
	var red: Material = kit.solid_mat(
		"bog_moss_red",
		{"moss_dark": Color(0.12, 0.058, 0.04), "moss_light": Color(0.3, 0.17, 0.11)}
	)
	var green: Material = kit.solid_mat(
		"bog_moss_green",
		{"moss_dark": Color(0.085, 0.1, 0.035), "moss_light": Color(0.27, 0.29, 0.11)}
	)
	var kinds := {
		"SedgeTall":
		_tuft(
			"sedge_tall",
			201,
			_with(sedge, {"joints": 3, "tall": [0.45, 0.85], "fall": 0.75, "tips": olive + straw})
		),
		"SedgeDry":
		_tuft("sedge_dry", 202, _with(sedge, {"tall": [0.28, 0.5], "fall": 0.95, "tips": straw})),
		"SedgeGreen":
		_tuft("sedge_green", 203, _with(sedge, {"tall": [0.22, 0.42], "fall": 0.9, "tips": olive})),
		"Heather":
		_tuft(
			"heather",
			204,
			{
				"count": 44,
				"spread": 0.26,
				"wide": 0.014,
				"foot": Color(0.07, 0.05, 0.045),
				"tall": [0.14, 0.32],
				"fall": 0.5,
				"tips": heath
			}
		),
		"BogCotton":
		_tuft(
			"bog_cotton",
			205,
			_with(sedge, {"count": 16, "tall": [0.3, 0.5], "fall": 0.45, "tips": olive, "heads": 8})
		),
		"MossRed": _cushion("bog_moss_red", 206, red),
		"MossGreen": _cushion("bog_moss_green", 207, green)
	}
	var out := {}
	for k in kinds:
		out[k] = []
	rng.seed = int(b.z["seed"]) + 410
	var c: Dictionary = b._clearing(PLACE)
	var y: float = c["center"][1] - c["radii"][1] - 14.0
	while y < c["center"][1] + c["radii"][1] + 14.0:
		var x: float = c["center"][0] - c["radii"][0] - 14.0
		while x < c["center"][0] + c["radii"][0] + 14.0:
			var p := Vector2(x + rng.randf() * 0.42, y + rng.randf() * 0.42)
			x += 0.42
			var roll := rng.randf()
			var size := rng.randf_range(0.75, 1.25)
			var kind := _what_grows(p, roll)
			if kind.is_empty():
				continue
			if kind.begins_with("Moss"):
				size *= rng.randf_range(0.8, 1.9)
			d._put(out[kind], p.x, p.y, size, 0.02)
			if b.lerp_field(b.sd_pool, p.x, p.y) < 0.6:
				# On the lip, not on the slope that runs down under it.
				var seat: Transform3D = out[kind][-1][0]
				seat.origin.y = maxf(seat.origin.y, b.lerp_field(b.floor_h, p.x, p.y) - 0.01)
				out[kind][-1][0] = seat
		y += 0.42
	var total := 0
	for k: String in kinds:
		total += (out[k] as Array).size()
		_patches(holder, k, kinds[k], out[k])
	print("bog plants %d" % total)


func _with(a: Dictionary, o: Dictionary) -> Dictionary:
	var both := a.duplicate()
	both.merge(o, true)
	return both


func _what_grows(p: Vector2, roll: float) -> String:
	## Sedge to the brink of every pool, then a mosaic: heather on the dry humps, bog
	## cotton in the wet, moss in cushions, and bare trodden peat where the way goes.
	var shore: float = b.lerp_field(b.sd_pool, p.x, p.y)
	# Sedge follows the channels on into the wood.
	if not _in_bog(p.x, p.y, 14.0 if shore < 1.15 else 5.0):
		return ""
	if shore < -0.24 or b.lerp_field(b.sd_plank, p.x, p.y) < 0.35:
		return ""
	if d._landmark_near(p.x, p.y, 1.7) or (shore > 1.15 and d._floor_sd(p.x, p.y) > 5.0):
		return ""
	return "" if b.lerp_field(b.road, p.x, p.y) > 0.3 else _by_wetness(p, roll, shore)


func _by_wetness(p: Vector2, roll: float, shore: float) -> String:
	var dry := wander.get_noise_2d(p.x * 0.45 + 60.0, p.y * 0.45)
	var tuft := wander.get_noise_2d(p.x * 1.5, p.y * 1.5 + 90.0)
	if shore < 1.15:
		if roll < 0.44:
			return "SedgeTall"
		return "SedgeDry" if roll < 0.66 else ("MossGreen" if roll < 0.7 else "")
	# Where he fights the ground is trodden: half as much stands there.
	var share := 1.0
	for pk in b.z["packs"]:
		var off := p.distance_to(Vector2(pk["pos"][0], pk["pos"][1]))
		share = minf(share, lerpf(0.4, 1.0, smoothstep(2.0, 6.0, off)))
	roll /= share
	if dry > 0.16:
		if roll < 0.34:
			return "Heather"
		return "MossRed" if roll < 0.39 else ("SedgeDry" if roll < 0.5 else "")
	var grown := ""
	if dry < -0.24:
		if roll < 0.07:
			grown = "BogCotton"
		elif roll < 0.42:
			grown = "SedgeGreen" if roll < 0.36 else "MossGreen"
	elif tuft > 0.0 and roll < 0.42:
		grown = "SedgeDry" if roll < 0.26 else "SedgeGreen"
	elif roll > 0.98 and share > 0.9:
		grown = "MossRed"
	return grown


func _patches(holder: Node, name: String, mesh: Mesh, list: Array) -> void:
	var by := {}
	for it: Array in list:
		var o: Vector3 = (it[0] as Transform3D).origin
		(by.get_or_add(Vector2i(int(o.x / PATCH), int(-o.z / PATCH)), []) as Array).append(it[0])
	for key: Vector2i in by:
		var at: Array = by[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = at.size()
		for i in range(at.size()):
			mm.set_instance_transform(i, at[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.layers = d.FOLIAGE_LAYER
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mmi, "%s_%d_%d" % [name, key.x, key.y])


# --- drowned trees ----------------------------------------------------------


func _drowned_oaks(holder: Node) -> void:
	var trees := [
		_drowned_oak("drowned_oak_a", 211, 7.0),
		_drowned_oak("drowned_oak_b", 214, 8.5),
		_drowned_oak("drowned_oak_c", 219, 5.6)
	]
	var stands := [[], [], []]
	var sunk := []
	var stubs := []
	rng.seed = int(b.z["seed"]) + 420
	var c: Dictionary = b._clearing(PLACE)
	var stood: Array[Vector2] = []
	# The great ones stand where the layout puts them ("drowned_oaks", [x, y, size]).
	for t: Array in b.z.get("drowned_oaks", []):
		stood.append(Vector2(t[0], t[1]))
		d._put(
			stands[stood.size() % 3],
			t[0],
			t[1],
			t[2],
			0.15,
			maxf(d._sight_top(t[0], t[1], 1.5), 0.6)
		)
	for k in range(420):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var p := Vector2(
			c["center"][0] + cos(a) * r * (c["radii"][0] + 7.0),
			c["center"][1] + sin(a) * r * (c["radii"][1] + 7.0)
		)
		var shore: float = b.field_at(b.sd_pool, p.x, p.y)
		if d._floor_sd(p.x, p.y) < 0.8 and shore > -0.3:
			continue
		if b.field_at(b.sd_plank, p.x, p.y) < 1.5 or b._near_marker(p.x, p.y, 3.0):
			continue
		if stood.any(func(q: Vector2) -> bool: return q.distance_to(p) < 4.6):
			continue
		stood.append(p)
		# Close below a floor he walks on only something low may stand.
		var top: float = d._sight_top(p.x, p.y, 1.5)
		if top < 2.6 and b.field_at(b.sd_plank, p.x, p.y) < 3.2:
			stood.pop_back()  # a stump behind him on the planks would swallow his outline
		elif top < 2.6 and (shore > -1.0 or rng.randf() < 0.55):
			d._put(stubs, p.x, p.y, rng.randf_range(0.75, 1.3), 0.1)
			var seat: Transform3D = stubs[-1][0]
			seat.origin.y = maxf(seat.origin.y, _water_y() - 0.12)
			stubs[-1][0] = seat
		elif shore < -1.0 and rng.randf() < 0.3:
			d._put(sunk, p.x, p.y, rng.randf_range(0.7, 1.2), -0.75)
		else:
			d._put(
				stands[rng.randi_range(0, 2)],
				p.x,
				p.y,
				rng.randf_range(0.8, 1.15),
				0.15,
				maxf(top, 0.6)
			)
	for k in range(3):
		d._scatter(holder, "Snag%d" % k, trees[k], stands[k])
	d._scatter(holder, "BogOak", kit.fallen_log("bog_oak", 84, 3.4, 0.24), sunk)
	d._scatter(holder, "BogStump", _stump(), stubs)
	print("drowned oaks and stumps %d, bog oak %d" % [stood.size() - sunk.size(), sunk.size()])


## What is left of an oak the bog preserved: black, waist high at most, torn at the top,
## its roots spread where the peat has shrunk away from them.
func _stump() -> Mesh:
	rng.seed = 233
	kit.rng.seed = 233
	var st: SurfaceTool = kit.begin()
	for k in range(9):
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / 9.0
		var out := Vector3(cos(a), 0, sin(a))
		var up := rng.randf_range(0.3, 0.75)
		kit.tube(
			st,
			[
				out * 0.2 - Vector3.UP * 0.4,
				out * 0.17 + Vector3.UP * up * 0.5,
				out * 0.13 + Vector3.UP * up
			],
			[0.13, 0.11, 0.015],
			{"moss": 0.2, "moss_end": -0.5, "sides": 5}
		)
	for k in range(4):
		var a := TAU * (k + rng.randf_range(-0.42, 0.42)) / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		var far := rng.randf_range(0.55, 1.5)
		var bend := out.cross(Vector3.UP) * rng.randf_range(-0.4, 0.4)
		kit.tube(
			st,
			[
				out * 0.12 + Vector3.UP * 0.2,
				out * far * 0.4 + Vector3.UP * 0.1,
				(out + bend) * far * 0.75 + Vector3.UP * 0.05,
				(out + bend * 2.0) * far - Vector3.UP * 0.35
			],
			[0.13, 0.1, 0.07, 0.03],
			{"moss": 0.25, "moss_end": -0.5, "sides": 5}
		)
	var m: Material = kit.solid_mat(
		"bog_oak_black",
		{
			"dark_color": Color(0.06, 0.05, 0.045),
			"light_color": Color(0.2, 0.17, 0.15),
			"grain": Vector2(14.0, 1.2),
			"roughness": 0.7
		}
	)
	return kit.save([[st, m]], "bog_stump")


## Barkless and bleached: it leans out of its roots, forks once or twice, and every limb
## sweeps out and up in one long curve.
func _drowned_oak(name: String, seed_i: int, tall: float) -> Mesh:
	rng.seed = seed_i
	kit.rng.seed = seed_i
	var st: SurfaceTool = kit.begin()
	var a := rng.randf() * TAU
	var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.25, 0.5)
	var girth := 0.036 * tall
	for k in range(5):
		var r := TAU * (k + rng.randf_range(-0.3, 0.3)) / 5.0
		var out := Vector3(cos(r), 0, sin(r))
		kit.tube(
			st,
			[
				Vector3(0, 0.75, 0) + out * girth * 0.4,
				out * girth * 1.9 + Vector3.UP * 0.12,
				out * girth * 4.2 - Vector3.UP * 0.7
			],
			[girth * 0.62, girth * 0.5, girth * 0.2],
			{"moss": 0.6, "sides": 5}
		)
	_sweep(st, Vector3(0, -0.7, 0), (Vector3.UP + lean).normalized(), tall * 0.55, girth, 0, 0.0)
	var m: Material = kit.solid_mat(
		"snag_wood",
		{
			"cut": true,
			"dark_color": Color(0.36, 0.335, 0.315),
			"light_color": Color(0.58, 0.55, 0.52),
			"grain": Vector2(7.0, 0.8),
			"roughness": 0.85
		}
	)
	return kit.save([[st, m]], name)


func _sweep(
	st: SurfaceTool, from: Vector3, dir: Vector3, long: float, r: float, depth: int, top: float
) -> void:
	var n: int = [7, 6, 5, 4][depth]
	var pts := [from]
	var radii := [r]
	var way := dir
	# It bends one way all along, then turns up toward the light.
	var bend := dir.cross(Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1))).normalized()
	bend *= rng.randf_range(0.1, 0.24) * (1.0 if depth > 0 else 0.6)
	for i in range(n):
		way = (way + bend + Vector3.UP * (0.05 + 0.05 * depth)).normalized()
		pts.append(pts[-1] + way * long / n)
		radii.append(r * lerpf(1.0, 0.42 if depth < 3 else 0.2, (i + 1.0) / n))
	var high := top
	for q: Vector3 in pts:
		high = maxf(high, q.y)
	kit.tube(
		st,
		pts,
		radii,
		{
			"moss": 0.5 if depth == 0 else -0.5,
			"moss_end": -0.6,
			"sides": [8, 6, 4, 3][depth],
			"top": high if depth > 0 else 0.0,
			"rand": rng.randf()
		}
	)
	if depth == 3:
		return
	var kids: int = [3, 3, 3][depth]
	for k in range(kids):
		var at := n if k == 0 else rng.randi_range(n / 2, n)
		var a := rng.randf() * TAU
		var side := Vector3(cos(a), rng.randf_range(-0.05, 0.5), sin(a))
		_sweep(
			st,
			pts[at],
			(way * (0.8 if k == 0 else 0.35) + side * 0.8).normalized(),
			long * rng.randf_range(0.5, 0.78),
			float(radii[at]) * (0.95 if k == 0 else 0.7),
			depth + 1,
			high
		)


# --- the drowned stag -------------------------------------------------------


## A stag the bog took and gave back: on its side at the brink, flank open to the ribs,
## antlers up, and two ravens that got there first.
func stag() -> Array:
	rng.seed = 230
	kit.rng.seed = 230
	var hide: SurfaceTool = kit.begin()
	var bone: SurfaceTool = kit.begin()
	var bird: SurfaceTool = kit.begin()
	var fur := {"moss": -0.5, "sides": 10, "cap": true}
	# Rump, belly, the hollow where the flank fell in, shoulder, neck, head.
	kit.tube(
		hide,
		[
			Vector3(1.05, 0.12, 0.05),
			Vector3(0.85, 0.2, 0.04),
			Vector3(0.5, 0.22, 0.0),
			Vector3(0.1, 0.12, -0.02),
			Vector3(-0.3, 0.14, -0.02),
			Vector3(-0.62, 0.24, 0.0),
			Vector3(-0.85, 0.24, 0.04),
			Vector3(-1.15, 0.2, 0.16),
			Vector3(-1.42, 0.17, 0.32)
		],
		[0.08, 0.24, 0.29, 0.22, 0.22, 0.3, 0.2, 0.13, 0.11],
		fur
	)
	kit.tube(
		hide,
		[Vector3(-1.38, 0.18, 0.28), Vector3(-1.6, 0.16, 0.5), Vector3(-1.72, 0.09, 0.72)],
		[0.125, 0.105, 0.05],
		fur
	)
	for leg: Array in [
		[Vector3(0.75, 0.15, 0.2), Vector3(0.85, 0.12, 0.72), Vector3(0.6, 0.05, 1.2)],
		[Vector3(0.62, 0.2, 0.16), Vector3(0.45, 0.24, 0.66), Vector3(0.28, 0.08, 1.12)],
		[Vector3(-0.6, 0.15, 0.2), Vector3(-0.42, 0.13, 0.7), Vector3(-0.62, 0.05, 1.12)],
		[Vector3(-0.66, 0.22, 0.16), Vector3(-0.85, 0.26, 0.55), Vector3(-0.98, 0.07, 1.0)]
	]:
		kit.tube(hide, leg, [0.1, 0.05, 0.035], {"moss": -0.5, "sides": 6, "cap": true})
	for k in range(9):
		var x := -0.5 + k * 0.115
		var high := 0.46 - 0.012 * absf(k - 3.0)
		kit.tube(
			bone,
			[
				Vector3(x, 0.3, -0.24),
				Vector3(x + 0.02, high, -0.05),
				Vector3(x + 0.05, high - 0.06, 0.16),
				Vector3(x + 0.07, 0.17 + rng.randf_range(-0.03, 0.06), 0.31)
			],
			[0.02, 0.021, 0.018, 0.009],
			{"sides": 4}
		)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(-1.47, 0.26, 0.36) + Vector3(0.09, 0, 0.09) * side
		var beam := [
			foot,
			foot + Vector3(0.02 + 0.13 * side, 0.26, -0.08 + 0.14 * side),
			foot + Vector3(-0.12 + 0.26 * side, 0.55, -0.12 + 0.24 * side),
			foot + Vector3(-0.3 + 0.2 * side, 0.84, 0.02 + 0.18 * side)
		]
		kit.tube(bone, beam, [0.03, 0.028, 0.022, 0.007], {"sides": 5})
		for k in range(1, 4):
			var p: Vector3 = (beam[k - 1] as Vector3).lerp(beam[k], 0.75)
			var tine := p + Vector3(-0.2, 0.17, 0.12)
			kit.tube(
				bone,
				[p, p.lerp(tine, 0.6) - Vector3(0, 0.03, 0), tine],
				[0.017, 0.013, 0.004],
				{"sides": 4}
			)
	_raven(bird, Transform3D(Basis(Vector3.UP, 2.5), Vector3(0.42, 0.5, 0.0)), 0.55)
	_raven(bird, Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.35, 0.02, 1.62)), 0.1)
	var wet: Material = kit.solid_mat(
		"wet_hide",
		{
			"dark_color": Color(0.075, 0.052, 0.04),
			"light_color": Color(0.2, 0.14, 0.1),
			"grain": Vector2(30.0, 5.0),
			"roughness": 0.6
		}
	)
	var old: Material = kit.solid_mat(
		"old_bone",
		{
			"dark_color": Color(0.27, 0.24, 0.2),
			"light_color": Color(0.56, 0.52, 0.45),
			"grain": Vector2(12.0, 3.0)
		}
	)
	var black: Material = kit.solid_mat(
		"raven",
		{
			"dark_color": Color(0.012, 0.012, 0.016),
			"light_color": Color(0.04, 0.042, 0.055),
			"grain": Vector2(30.0, 9.0),
			"roughness": 0.45
		}
	)
	return [[[bone, old], [hide, wet], [bird, black]]]


## stoop: how far its head is down (0 upright, 1 at its feet).
func _raven(st: SurfaceTool, xf: Transform3D, stoop: float) -> void:
	var o := {"moss": -0.5, "sides": 7, "cap": true}
	var head := Vector3(0.17, 0.3 - 0.16 * stoop, 0)
	var body := [Vector3(-0.17, 0.13, 0), Vector3(-0.05, 0.17, 0), Vector3(0.07, 0.21, 0), head]
	kit.tube(st, _seat(xf, body), [0.035, 0.075, 0.07, 0.042], o)
	kit.tube(st, _seat(xf, [head, head + Vector3(0.1, -0.03, 0)]), [0.024, 0.004], o)
	kit.tube(st, _seat(xf, [Vector3(-0.15, 0.14, 0), Vector3(-0.36, 0.08, 0)]), [0.04, 0.022], o)
	for s: float in [-1.0, 1.0]:
		kit.tube(
			st,
			_seat(xf, [Vector3(0.0, 0.14, 0.035 * s), Vector3(0.02, 0.0, 0.04 * s)]),
			[0.009, 0.007],
			{"sides": 3}
		)


func _seat(xf: Transform3D, pts: Array) -> Array:
	return pts.map(func(p: Vector3) -> Vector3: return xf * p)
