extends "res://tools/world/levels/city_houses.gd"
## Act 4 city dresser for build_zone.gd (World & Levels tool, not shipped).
##
## A layout names it with "dresser"; build_zone.gd then calls terrain_color /
## terrain_uv2 for the ground, tune_environment for the sky, build for the set
## dressing and build_atmosphere for ash, smoke and fire. It turns the layout's
## "city" block into the walled, burned town of Rathsolas:
##   - town walls and mural towers, heights capped so they never hide the floor;
##   - gable-fronted stone houses laid along every street edge (roofed, burned,
##     jettied, tower houses), gutted shells and stubs behind them, all facing the
##     nearest street, all capped by the camera rule (a wall of height H hides
##     1.41 H of ground behind it);
##   - landmarks from the concept packs (city_landmarks.gd) and star-glass;
##   - rubble, debris, winter grass outside the walls;
##   - fires that light the streets (city_fire.gd).
## Houses live in city_houses.gd, which this extends. Geometry is merged per 20 m
## chunk (one mesh, four materials) so the camera culls whole chunks and a screen
## costs a handful of draw calls.

const PILLAR := preload("res://tools/world/levels/hospice_stone.gd")
const FIRES := preload("res://tools/world/levels/city_fire.gd")

## Level step on the plan from a thing toward the viewer, per metre of its height, to
## the spot of ground that mirrors it (1 / tan of the camera's pitch).
const MIRRORED_AT := Vector2(1.0, -1.0)
## How far round a pack its fall of ash reaches, in metres.
const ASH_ROUND := 7.0
## How far round a pack its own trodden ground reaches, in metres.
const FIGHT_ROUND := 6.0
## Half the width and height of the view round the hero in which a thorn tree is cut
## down to its foot: the fight's own ellipse, as in leaf_card.gdshader.
const THORN_CUT := Vector2(9.5, 6.2)
## Past this many metres a line of feet leaves no mark.
const WALKED_FAR := 5.0
## How far a fallen beam's end may ride up on a stone, as a share of its old random rise.
const PROPPED := 0.45
const GRIT := Color(0.44, 0.39, 0.33)

var fires: RefCounted
## How wet the ground was baked, per grid point.
var rain := PackedFloat32Array()
## Where rain gathers so that it has a light to mirror: [centre, radius].
var _hollows := []
var _walked := PackedFloat32Array()
var _sprite: Texture2D
var _waypoint_stone: Material


func terrain_shader() -> Shader:
	return load(CITY_GROUND) as Shader


func water_shader() -> Shader:
	return load(CITY_WATER) as Shader


# --- ground -----------------------------------------------------------------


func terrain_color(builder: Object, x: int, y: int) -> Color:
	if not prepared:
		_prepare(builder)
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var pv: float = b.sd_pool[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var p := Vector2(x, y)
	var c: Color
	var wet := 0.12
	if _in_town(p):
		var earth := Color(0.29, 0.26, 0.23)
		var ash := Color(0.2, 0.185, 0.17).lerp(Color(0.28, 0.25, 0.21), n2)
		ash = ash.lerp(Color(0.085, 0.08, 0.075), smoothstep(0.62, 0.8, n1) * 0.8)
		c = earth.lerp(ash, smoothstep(-0.3, 1.2, s))
		var close := _in_ellipse(p, close_c, close_r * 1.15)
		if close > 0.0:
			var grass := Color(0.19, 0.19, 0.11).lerp(Color(0.27, 0.22, 0.13), n2)
			c = c.lerp(grass.lerp(Color(0.24, 0.19, 0.14), n1 * 0.4), close)
		var cr := _in_ellipse(p, crater_c, crater_r * 1.25)
		if cr > 0.0:
			var burnt := Color(0.07, 0.07, 0.085).lerp(Color(0.12, 0.12, 0.14), n2)
			c = c.lerp(burnt, cr)
			wet = maxf(wet, cr * 0.45)
		if s < 0.0:
			wet = maxf(wet, 0.22 + 0.15 * n1)
	else:
		var grass := Color(0.4, 0.35, 0.2).lerp(Color(0.27, 0.28, 0.15), n1)
		var bracken := Color(0.36, 0.19, 0.09)
		c = grass.lerp(bracken, smoothstep(0.55, 0.78, n2) * smoothstep(0.0, 2.0, s) * 0.85)
		var trodden := Color(0.3, 0.22, 0.14).lerp(Color(0.22, 0.165, 0.11), n2)
		c = c.lerp(trodden, smoothstep(0.8, -0.8, s))
		if s < 0.0:
			wet = 0.2 + 0.2 * n1
	var trodden := trodden_at(p)
	c = c.lerp(GRIT.lerp(GRIT * 0.85, n2) * maxf(1.0, trodden), minf(trodden, 1.0) * 0.85)
	if pv < 2.0:
		var t := smoothstep(2.0, -0.2, pv)
		c = c.lerp(Color(0.1, 0.085, 0.07), t)
		wet = maxf(wet, t)
	c.a = maxf(wet, _hollow_at(p))
	if rain.is_empty():
		rain.resize(b.sd_walk.size())
	rain[i] = c.a
	return c


## How wet the ground was baked at a spot, 0 to 1.
func rain_at(p: Vector2) -> float:
	return b.lerp_field(rain, p.x, p.y)


## Water lies before every fire and light, where the game camera sees it mirrored.
func _light_hollows() -> Array:
	var out := []
	for l in b.z["lights"]:
		if not String(l["why"]).contains("waypoint"):
			var h: float = l["height"]
			out.append([Vector2(l["pos"][0], l["pos"][1]) + MIRRORED_AT * h, 2.2 + h * 0.45])
	for f in b.z["city"].get("street_fires", []):
		out.append([Vector2(f[0], f[1]) + MIRRORED_AT * float(f[2]) * 1.4, 1.2 + 1.5 * f[2]])
	return out


func _hollow_at(p: Vector2) -> float:
	if _hollows.is_empty():
		_hollows = _light_hollows()
	var most := 0.0
	for h in _hollows:
		most = maxf(most, 1.0 - smoothstep(0.35, 1.0, p.distance_to(h[0]) / h[1]))
	return most


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	if not prepared:
		_prepare(builder)
	var i: int = b.idx(x, y)
	var p := Vector2(x, y)
	var scorch := 0.0
	if _in_town(p):
		var s: float = b.sd_walk[i]
		scorch = 0.08 + smoothstep(0.0, 3.0, s) * 0.35
		for f in fire_pts:
			scorch = maxf(scorch, (1.0 - smoothstep(3.0, 10.0, p.distance_to(f))) * 0.85)
		scorch = maxf(scorch, _in_ellipse(p, crater_c, crater_r * 1.3) * 0.9)
	var trodden := minf(trodden_at(p), 1.0)
	scorch *= 1.0 - trodden
	# The shader reads what is over 1 as wear, so only paving has it; a few stray setts in
	# trodden earth are buried in its grit instead.
	var laid := smoothstep(0.5, 0.85, paved[i])
	if not _in_town(p):
		laid = smoothstep(0.25, 0.8, paved[i])
	var worn := trodden * laid
	var stones := lerpf(paved[i] * (1.0 - trodden), paved[i], laid)
	return Vector2(minf(stones + worn, 1.0) + worn, lerpf(scorch, -1.0, ash_at(p)))


## How worn and pale the ground is at a spot, 0 to 1, so that the hero in his dark rags
## can be seen on it (mob_contrast.gd --hero). The layout's "trodden" says how much: "way"
## down the middle of the route, "fights" round every pack, or a pack's own id, which
## then holds on its ground instead of the way's. Over 1 lays paler grit, on bare earth
## only.
func trodden_at(p: Vector2) -> float:
	var how: Dictionary = city.get("trodden", {})
	if how.is_empty():
		return 0.0
	var inside: float = -b.lerp_field(b.sd_walk, p.x, p.y)
	inside += b.noise2.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.8
	var worn := float(how.get("way", 0.0)) * smoothstep(0.5, 2.4, inside)
	var off_line: float = b.lerp_field(_walked_field(), p.x, p.y)
	var on_line := (1.0 - smoothstep(1.4, 3.2, off_line)) * smoothstep(-0.9, 0.3, inside)
	worn = maxf(worn, on_line * float(how.get("way", 0.0)))
	if not _in_town(p):
		# An open road is worn right across; dark sides drew a black line round it.
		var on_road := smoothstep(0.25, 0.8, float(b.lerp_field(paved, p.x, p.y)))
		worn = maxf(worn, on_road * minf(float(how.get("way", 0.0)), 1.0))
	for spot: Array in city.get("pale_spots", []):
		if _spills(spot) == 0.0:
			worn = maxf(worn, float(spot[3]) * _in_spot(p, spot) * smoothstep(-0.9, 0.3, inside))
	for pack in b.z.get("packs", []):
		var reach: float = float(pack["radius"]) + FIGHT_ROUND
		var away := p.distance_to(Vector2(pack["pos"][0], pack["pos"][1])) / reach
		if away < 1.0:
			# A fight's own ground takes over from the way that runs through it.
			var own := float(how.get(pack["id"], how.get("fights", 0.0)))
			own *= smoothstep(0.2, 1.4, inside)
			worn = lerpf(worn, own, 1.0 - smoothstep(0.6, 1.0, away))
	# A pack's ground ends at the edge of the floor, so what spills over it comes last.
	for spot: Array in city.get("pale_spots", []):
		var out := _spills(spot)
		if out > 0.0:
			var there := _in_spot(p, spot) * smoothstep(-0.9 - out, 0.3 - out, inside)
			worn = maxf(worn, float(spot[3]) * there)
	return worn


## How far past the edge of the floor a pale spot runs on, in metres (its sixth value).
## The hero stands two metres tall on a slanted picture, so where he walks along an edge
## he is seen against the verge behind him, not against the way.
func _spills(spot: Array) -> float:
	return float(spot[5]) if spot.size() > 5 else 0.0


## Whether feet have worn the verge itself away here, so that nothing grows.
func _trampled(p: Vector2) -> bool:
	for spot: Array in city.get("pale_spots", []):
		if _spills(spot) > 0.0 and _in_spot(p, spot) > 0.4:
			return trodden_at(p) > 0.7
	return false


## Weight of a layout "pale_spots" entry [x, y, radius, worn, ash] at p: dark ground off
## the fights (the scorched crater rim, a gate's shade) that a walking hero sank into.
func _in_spot(p: Vector2, spot: Array) -> float:
	var away := p.distance_to(Vector2(spot[0], spot[1])) / float(spot[2])
	if _spills(spot) > 0.0:
		# On grass a round patch reads as a spotlight, so its rim is trodden out unevenly.
		away += b.noise2.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.55
	return 1.0 - smoothstep(0.6, 1.0, away)


## Metres from each grid point to the nearest line of feet: the layout's "walked", the
## shortest way through and from the waypoint to each keeper. It cuts every corner, so it
## runs hard by the walls, where the middle of the street says nothing about it.
func _walked_field() -> PackedFloat32Array:
	if not _walked.is_empty():
		return _walked
	_walked.resize(b.sd_walk.size())
	_walked.fill(WALKED_FAR)
	for line: Array in city.get("walked", []):
		for i in range(line.size() - 1):
			var from := Vector2(line[i][0], line[i][1])
			var to := Vector2(line[i + 1][0], line[i + 1][1])
			var box := Rect2(from, Vector2.ZERO).expand(to).grow(WALKED_FAR)
			for y in range(maxi(b.by0, int(box.position.y)), mini(b.by1, int(box.end.y)) + 1):
				for x in range(maxi(b.bx0, int(box.position.x)), mini(b.bx1, int(box.end.x)) + 1):
					var p := Vector2(x, y)
					var near := p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to))
					var k: int = b.idx(x, y)
					_walked[k] = minf(_walked[k], near)
	return _walked


## How thick pale ash lies at a spot, 0 to 1. The layout's "ash_fall" names the packs
## that stood dark on dark ground (mob_contrast.gd) and how much each one needs.
func ash_at(p: Vector2) -> float:
	var falls: Dictionary = city.get("ash_fall", {})
	var most := 0.0
	for spot: Array in city.get("pale_spots", []):
		most = maxf(most, float(spot[4]) * _in_spot(p, spot))
	for pack in b.z["packs"]:
		if falls.has(pack["id"]):
			var reach: float = float(pack["radius"]) + ASH_ROUND
			var away := p.distance_to(Vector2(pack["pos"][0], pack["pos"][1])) / reach
			away += b.noise2.get_noise_2d(p.x * 4.0, p.y * 4.0) * 0.3
			most = maxf(most, float(falls[pack["id"]]) * (1.0 - smoothstep(0.5, 1.0, away)))
	return most


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# Cold, smoky dusk over a burning city: the sky darker and bluer than the
	# wood's, a dull rose-grey band where smoke catches the last light.
	sky.sky_top_color = Color(0.09, 0.1, 0.16)
	sky.sky_horizon_color = Color(0.4, 0.35, 0.37)
	sky.ground_horizon_color = Color(0.24, 0.22, 0.23)
	env.ambient_light_color = Color(0.42, 0.44, 0.51)
	env.ambient_light_energy = 1.05
	env.tonemap_exposure = 1.18
	env.fog_light_color = Color(0.27, 0.28, 0.33)
	env.fog_density = 0.0022
	env.volumetric_fog_density = 0.0075
	env.volumetric_fog_albedo = Color(0.48, 0.51, 0.58)
	env.volumetric_fog_emission = Color(0.04, 0.04, 0.07)
	env.volumetric_fog_ambient_inject = 0.6
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.08
	sun.rotation_degrees = Vector3(-17.0, -80.0, 0.0)
	sun.light_color = Color(0.8, 0.79, 0.86)
	sun.light_energy = 0.85
	# Dusk comes through smoke from a broad piece of sky: far walls cast a soft edge. A hard
	# one lay across the street like a cut-out sheet.
	sun.light_angular_distance = 1.5


# --- build ------------------------------------------------------------------


func build(builder: Object) -> void:
	if not prepared:
		_prepare(builder)
	rng.seed = int(b.z["seed"]) + 500
	var mats := {
		"stone": _shader_mat(CITY_STONE, "city_stone"),
		"fire": _fire_mat("city_fire", 1.7),
		"ember": _fire_mat("city_ember", 0.7),
		"glass": _shader_mat(STAR_GLASS, "star_glass"),
	}
	mats["stone_gate"] = _gate_mat()
	lm = _landmarks(mats)
	var holder: Node = b.add(b.zroot, Node3D.new(), "City")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_light_crater()
	_mark_keep_clear()
	_build_walls()
	lm.call("build_all", props)
	_plan_houses()
	for h in houses:
		_build_house(h)
	fires = FIRES.new(self)
	fires.call("build_fuel")
	_scatter_street_debris()
	_scatter_rubble()
	_flush_chunks(holder, mats)
	_build_foliage()
	_stand_waypoint(props, mats["stone"])


## Act 4's waypoint pillar, an ember behind iron bars (hospice_stone.gd), in the place of
## the builder's plain one.
func _stand_waypoint(props: Node, stone: Material) -> void:
	_waypoint_stone = stone
	b.call("_build_waypoint_stone", props)
	PILLAR.seat_ember(b, props)


## Asked for by build_zone.gd.
func waypoint_mesh() -> Mesh:
	return PILLAR.waypoint_mesh(b, _waypoint_stone)


## Who builds the layout's landmarks; a zone's own dresser may bring its own.
func _landmarks(mats: Dictionary) -> RefCounted:
	return LANDMARKS.new(self, mats)


func _shader_mat(path: String, res_name: String) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	return b.save_res(m, res_name)


## The stone of the town gate, which opens while the hero stands behind it.
func _gate_mat() -> Material:
	var m := ShaderMaterial.new()
	m.shader = load(CITY_STONE_GATE) as Shader
	m.set_shader_parameter("focus_distance", b.camera_distance())
	return b.save_res(m, "city_stone_gate")


func _fire_mat(res_name: String, energy: float) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load(CITY_FIRE) as Shader
	m.set_shader_parameter("energy", energy)
	return b.save_res(m, res_name)


## The cracks round the fallen star are drawn by the ground shader, which needs
## to know where the crater is, and where the town ends and the open road begins.
func _light_crater() -> void:
	var m := load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial
	m.set_shader_parameter("star_center", Vector2(crater_c.x, -crater_c.y))
	m.set_shader_parameter("star_radii", crater_r)
	m.set_shader_parameter("open_road_from", -(town.position.y + 0.3))
	b.save_res(m, "terrain_material")


func _flush_chunks(holder: Node, mats: Dictionary) -> void:
	for key in chunks:
		var c: Dictionary = chunks[key]
		var mesh := ArrayMesh.new()
		for kind in ["stone", "fire", "ember", "glass"]:
			if c.has(kind):
				(c[kind] as SurfaceTool).commit(mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, mats[kind])
		b.save_res(mesh, "city_%d_%d" % [key.x, key.y])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		b.add(holder, mi, "Chunk_%d_%d" % [key.x, key.y])


# --- walls and mural towers -------------------------------------------------


func _build_walls() -> void:
	var tc := town.get_center()
	for wall in city["walls"]:
		var pts: Array = wall["points"]
		var full: float = wall["height"]
		var thick: float = wall["thickness"]
		var broken: Array = wall.get("broken_ends", [false, false])
		var a := Vector2(pts[0][0], pts[0][1])
		var c := Vector2(pts[pts.size() - 1][0], pts[pts.size() - 1][1])
		for si in range(pts.size() - 1):
			var p0 := Vector2(pts[si][0], pts[si][1])
			var p1 := Vector2(pts[si + 1][0], pts[si + 1][1])
			var dir := (p1 - p0).normalized()
			var side := Vector2(dir.y, -dir.x)
			# Battlements go on the outer edge, away from the town.
			var out_sign := 1.0 if (p0 + side * 4.0).distance_to(tc) > p0.distance_to(tc) else -1.0
			var n := ceili(p0.distance_to(p1) / 2.0)
			for k in range(n):
				var q0 := p0.lerp(p1, float(k) / n)
				var q1 := p0.lerp(p1, float(k + 1) / n)
				_wall_piece(q0, q1, side, thick, full, out_sign, a, c, broken)
				for d in [-thick * 0.5 - 0.6, thick * 0.5 + 0.6]:
					_occ_set((q0.x + q1.x) * 0.5 + side.x * d, (q0.y + q1.y) * 0.5 + side.y * d)
				_occ_set((q0.x + q1.x) * 0.5, (q0.y + q1.y) * 0.5)
	for tw in city.get("towers", []):
		_mural_tower(Vector2(tw[0], tw[1]))


func _wall_piece(
	q0: Vector2,
	q1: Vector2,
	side: Vector2,
	thick: float,
	full: float,
	out_sign: float,
	end_a: Vector2,
	end_b: Vector2,
	broken: Array
) -> void:
	var mid := (q0 + q1) * 0.5
	var cap := 99.0
	for q in [q0, q1]:
		for dd in [-0.5, 0.5]:
			var pp: Vector2 = q + side * thick * dd
			cap = minf(cap, cap_at(pp.x, pp.y))
	var h := minf(full, cap)
	var ruined := h < full - 0.1
	# A breach or a slighted stretch: the wall steps down towards a broken end.
	for e in range(2):
		if broken[e]:
			var dist := mid.distance_to(end_a if e == 0 else end_b)
			h = minf(h, lerpf(1.2, full, smoothstep(0.0, 7.0, dist)))
			ruined = ruined or dist < 7.0
	h = maxf(h, 2.6)
	var g := minf(ground(q0.x, q0.y), ground(q1.x, q1.y))
	var l := q0.distance_to(q1)
	var dir := (q1 - q0) / maxf(l, 0.001)
	var xf := Transform3D(Basis(Vector3.UP, atan2(dir.y, dir.x)), w3(mid.x, mid.y, g))
	var st := st_at("stone", mid)
	var hl := h - (rng.randf() * 1.4 if ruined else 0.0)
	var hr := h - (rng.randf() * 1.4 if ruined else 0.0)
	# A battered base: the bottom metre is a little thicker.
	KIT.column(
		st,
		xf,
		-l * 0.5,
		l * 0.5,
		-thick * 0.5 - 0.25,
		thick * 0.5 + 0.25,
		-1.5,
		0.9,
		0.9,
		STONE_DARK,
		STONE_DARK
	)
	KIT.column(st, xf, -l * 0.5, l * 0.5, -thick * 0.5, thick * 0.5, 0.0, hl, hr, STONE, STONE_DARK)
	if not ruined and h >= full - 0.1:
		# Irish stepped merlons along the outer edge, a wall-walk behind them.
		var zo := out_sign * (thick * 0.5 - 0.3)
		for m in range(2):
			var x0 := -l * 0.5 + m * l * 0.5 + 0.15
			var mh := 0.9 if rng.randf() > 0.15 else 0.35
			KIT.column(st, xf, x0, x0 + 0.65, zo - 0.3, zo + 0.3, h, h + mh, h + mh, STONE, STONE)
			KIT.column(
				st,
				xf,
				x0 + 0.1,
				x0 + 0.55,
				zo - 0.3,
				zo + 0.3,
				h + mh,
				h + mh + 0.3,
				h + mh + 0.3,
				STONE,
				STONE
			)


func _mural_tower(p: Vector2) -> void:
	var cap := 99.0
	for dx in [-3.5, 3.5]:
		for dy in [-3.5, 3.5]:
			cap = minf(cap, cap_at(p.x + dx, p.y + dy))
	var h := clampf(cap, 3.0, 11.5)
	var ruined := cap < 11.0
	var g := ground(p.x, p.y)
	var xf := Transform3D(Basis(), w3(p.x, p.y, g))
	var st := st_at("stone", p)
	for i in range(4):
		var x0 := -3.4 + i * 1.7
		var t := h - (rng.randf() * 2.5 if ruined else 0.0)
		KIT.column(st, xf, x0, x0 + 1.7, -3.4, 3.4, -1.5, t, t, STONE, STONE_DARK)
	# Loops and a doorway on the faces the camera sees (south and east).
	for k in range(int(h / 3.0)):
		var y := 2.0 + k * 3.0
		KIT.quad(
			st,
			xf * Vector3(-0.12, y, 3.42),
			xf * Vector3(0.12, y, 3.42),
			xf * Vector3(0.12, y + 0.9, 3.42),
			xf * Vector3(-0.12, y + 0.9, 3.42),
			OPENING,
			xf.basis * Vector3.BACK
		)
		KIT.quad(
			st,
			xf * Vector3(3.42, y, -0.12),
			xf * Vector3(3.42, y, 0.12),
			xf * Vector3(3.42, y + 0.9, 0.12),
			xf * Vector3(3.42, y + 0.9, -0.12),
			OPENING,
			xf.basis * Vector3.RIGHT
		)
	if not ruined:
		for s in range(4):
			var basis := Basis(Vector3.UP, s * PI * 0.5)
			for m in range(4):
				var x0 := -3.2 + m * 1.7
				KIT.column(
					st,
					Transform3D(basis, xf.origin),
					x0,
					x0 + 0.8,
					2.9,
					3.4,
					h,
					h + 1.0,
					h + 1.0,
					STONE,
					STONE
				)
	for yy in range(-4, 5):
		for xx in range(-4, 5):
			_occ_set(p.x + xx, p.y + yy)


# --- rubble, debris and foliage ---------------------------------------------


func _scatter_rubble() -> void:
	## Fallen stone along the house fronts and in the plots, charred beams.
	var step := 1.6
	var y := town.position.y + 1.0
	while y < town.end.y - 1.0:
		var x := town.position.x + 1.0
		while x < town.end.x - 1.0:
			var px := x + rng.randf_range(-0.7, 0.7)
			var py := y + rng.randf_range(-0.7, 0.7)
			x += step
			var s: float = b.field_at(b.sd_walk, px, py)
			if s < -0.6 or s > 6.0 or b.field_at(b.sd_pool, px, py) < 1.0:
				continue
			var here := Vector2(px, py)
			if _swept(here):
				continue
			var near_edge := s < 1.2
			if rng.randf() > _rubble_chance(here, near_edge):
				continue
			var st := _stones_at(here)
			var c := w3(px, py, ground(px, py))
			var size := rng.randf_range(0.15, 0.45) if s < 0.2 else rng.randf_range(0.25, 0.8)
			for k in range(rng.randi_range(1, 4)):
				var o := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
				var col := STONE_DARK.lerp(STONE, rng.randf())
				if rng.randf() < 0.12:
					col = RENDERS[rng.randi() % RENDERS.size()]
				KIT.rubble(st, c + o, Vector3(size, size * 0.6, size * 0.8), col, rng)
			if s > 0.4 and rng.randf() < 0.12:
				var a := here + Vector2(rng.randf_range(-1, 1), -rng.randf_range(-1, 1))
				var yaw := rng.randf() * TAU
				var lift := rng.randf_range(0.0, 0.8) * PROPPED
				_fallen_beam(st, a, Vector2(cos(yaw), -sin(yaw)) * rng.randf_range(1.5, 3.5), lift)
		y += step


## A charred beam lying where it fell: both ends on the ground, or one of them on a stone.
## It lies off the street, or it is a dark bar under the hero's feet.
func _fallen_beam(st: SurfaceTool, from: Vector2, along: Vector2, lift: float) -> void:
	var lies := along
	if b.field_at(b.sd_walk, from.x + lies.x, from.y + lies.y) < 0.3:
		lies = -along
	for t in [0.0, 0.5, 1.0]:
		var p: Vector2 = from + lies * t
		if b.field_at(b.sd_walk, p.x, p.y) < 0.3 or b.field_at(b.sd_pool, p.x, p.y) < 0.6:
			return
	var to := from + lies
	var foot := w3(from.x, from.y, ground(from.x, from.y) + 0.07)
	var tip := w3(to.x, to.y, ground(to.x, to.y) + 0.07 + lift)
	KIT.beam(st, foot, tip, 0.2, CHAR)
	if lift > 0.12:
		var own := RandomNumberGenerator.new()
		own.seed = hash(Vector2i(from * 10.0))
		var under := foot.lerp(tip, 0.86)
		under.y = ground(under.x, -under.z) + lift * 0.35
		KIT.rubble(st, under, Vector3(0.34, lift * 0.55, 0.3), STONE_DARK, own)


## Ground the layout keeps free of fallen stone and litter (`city.swept`): on a narrow
## deck even a knee-high block at the edge hides part of the fight.
func _swept(p: Vector2) -> bool:
	for c in city.get("swept", []):
		if p.distance_to(Vector2(c[0], c[1])) < float(c[2]):
			return true
	return false


## Ground cleared later (`city.cleared`): its stones are rolled like all the others and
## then thrown away, so that no stone elsewhere in the zone moves.
func _cleared(p: Vector2) -> bool:
	for c in city.get("cleared", []):
		if p.distance_to(Vector2(c[0], c[1])) < float(c[2]):
			return true
	return false


## Where a spot's fallen stones and litter are built; from cleared ground they go nowhere.
func _stones_at(p: Vector2) -> SurfaceTool:
	if not _cleared(p):
		return st_at("stone", p)
	var never_drawn := SurfaceTool.new()
	never_drawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	return never_drawn


## How likely a spot is to hold fallen stone; a dresser may thin it where people live.
func _rubble_chance(_p: Vector2, near_edge: bool) -> float:
	return 0.55 if near_edge else 0.25


func _scatter_street_debris() -> void:
	## What the townsfolk dropped: casks, crocks, sacks, baskets, boards, by the
	## house fronts, never in the middle of a street.
	var cloth := [
		Color(0.45, 0.14, 0.1, 0.0),
		Color(0.16, 0.22, 0.38, 0.0),
		Color(0.6, 0.45, 0.14, 0.0),
		Color(0.44, 0.37, 0.25, 0.0),
	]
	for k in range(500):
		var px := rng.randf_range(town.position.x, town.end.x)
		var py := rng.randf_range(town.position.y, town.end.y)
		var s: float = b.field_at(b.sd_walk, px, py)
		if s < -1.4 or s > -0.2 or _swept(Vector2(px, py)):
			continue
		var here := Vector2(px, py)
		var st := _stones_at(here)
		var c := w3(px, py, ground(px, py))
		var r := rng.randf()
		if r < 0.35:
			KIT.prism(
				st,
				Transform3D(Basis(), c),
				Vector3.ZERO,
				0.3,
				0.27,
				0.75,
				8,
				TIMBER,
				Color(0.32, 0.24, 0.16, 0.0)
			)
		elif r < 0.6:
			_dropped_bundle(st, c, cloth[rng.randi() % 4])
		elif r < 0.8:
			var crock := Color(0.42, 0.28, 0.18, 0.0)
			KIT.prism(st, Transform3D(Basis(), c), Vector3.ZERO, 0.16, 0.12, 0.35, 7, crock, crock)
		else:
			var yaw := rng.randf() * TAU
			var e := c + Vector3(cos(yaw), 0.05, sin(yaw)) * rng.randf_range(0.8, 1.8)
			KIT.beam(st, c + Vector3(0, 0.05, 0), e, 0.12, TIMBER)


func _dropped_bundle(st: SurfaceTool, at: Vector3, col: Color) -> void:
	KIT.rubble(st, at + Vector3(0, 0.2, 0), Vector3(0.32, 0.25, 0.28), col, rng)


## Side of a patch of one plant (build_zone._scatter): the winter grass is most of what
## the camera draws outside the walls, so its patches are small enough to be left out.
func chunk_size(_mesh: Mesh, count: int) -> float:
	return 14.0 if count > 400 else 40.0


func _build_foliage() -> void:
	## Outside the walls: winter grass, dead bracken and a few bare thorn trees,
	## each kept below the camera rule. Inside: weeds on the burned plots.
	var holder: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var grass: Mesh = b.call(
		"_blades_mesh",
		"winter_grass",
		Color(0.3, 0.26, 0.13),
		Color(0.2, 0.2, 0.1),
		26,
		0.5,
		0.35,
		4201
	)
	var bracken: Mesh = b.call(
		"_blades_mesh",
		"dead_bracken",
		Color(0.36, 0.17, 0.07),
		Color(0.26, 0.13, 0.06),
		20,
		0.8,
		0.45,
		4202
	)
	var weeds: Mesh = b.call(
		"_blades_mesh",
		"ash_weeds",
		Color(0.24, 0.24, 0.14),
		Color(0.3, 0.27, 0.16),
		14,
		0.4,
		0.25,
		4203
	)
	# The thorns stand far apart, so only one that is truly in the way needs cutting.
	var bark := b.call("bark_mat", "snag_bark", 0.8) as ShaderMaterial
	bark.set_shader_parameter("cutaway_radius", THORN_CUT)
	var thorn: Mesh = b.call("_snag_mesh", 4204, 5.5)
	var thorn2: Mesh = b.call("_snag_mesh", 4205, 4.0)
	rng.seed = int(b.z["seed"]) + 600
	var gx := []
	var bx := []
	var wx := []
	var tx := []
	var t2 := []
	var y: float = b.by0 + 0.5
	while y < b.by1 - 0.5:
		var x: float = b.bx0 + 0.5
		while x < b.bx1 - 0.5:
			var px := x + rng.randf_range(-0.6, 0.6)
			var py := y + rng.randf_range(-0.6, 0.6)
			x += 0.95
			var s: float = b.field_at(b.sd_walk, px, py)
			if (
				b.field_at(b.sd_pool, px, py) < 0.6
				or _occ_get(px, py) and _in_town(Vector2(px, py))
			):
				continue
			var xf: Transform3D = b.call(
				"_ground_xf", px, py, rng.randf_range(0.7, 1.3), rng.randf() * TAU, 0.05
			)
			if _in_ellipse(Vector2(px, py), close_c, close_r * 1.08) > 0.25:
				# The cathedral close went to rough grass between the graves.
				if rng.randf() < 0.42:
					gx.append(xf.scaled_local(Vector3(0.8, 0.62, 0.8)))
				continue
			if _in_town(Vector2(px, py)):
				if s > -0.5 and rng.randf() < 0.1:
					wx.append(xf)
				continue
			if s > 0.2:
				if rng.randf() < 0.72:
					gx.append(xf)
				elif rng.randf() < 0.5:
					bx.append(xf)
				if s > 4.0 and rng.randf() < 0.0065:
					var clear := cap_at(px, py)
					if clear > 6.0:
						tx.append(xf)
					elif clear > 4.4:
						t2.append(xf)
			elif s > -1.2 and rng.randf() < 0.25:
				gx.append(xf)
		y += 0.95
	b.call("_scatter", holder, "WinterGrass", grass, gx, false)
	b.call("_scatter", holder, "DeadBracken", bracken, bx, false)
	b.call("_scatter", holder, "AshWeeds", weeds, wx, false)
	b.call("_scatter", holder, "ThornTree", thorn, tx)
	b.call("_scatter", holder, "ThornTreeSmall", thorn2, t2)


# --- atmosphere ---------------------------------------------------------------


func build_atmosphere(builder: Object, holder: Node) -> void:
	if not prepared:
		_prepare(builder)
	fires.call("wet_streets")
	fires.call("build", holder)
	# Star-glass motes rising from the crater and round the great mass.
	_p(
		holder,
		"StarMotes_crater",
		w3(crater_c.x, crater_c.y, ground(crater_c.x, crater_c.y) + 1.5),
		Vector3(crater_r.x, 1.5, crater_r.y),
		140,
		Color(0.62, 0.76, 1.0),
		3.0,
		6.0,
		Vector3(0, 0.35, 0),
		0.05
	)
	for lmk in b.z["landmarks"]:
		var px: float = lmk["pos"][0]
		var py: float = lmk["pos"][1]
		if lmk["kind"] == "star_glass_mass":
			_p(
				holder,
				"StarMotes_" + lmk["id"],
				w3(px, py, ground(px, py) + 8.0),
				Vector3(9, 8, 6),
				160,
				Color(0.62, 0.76, 1.0),
				3.0,
				7.0,
				Vector3(0, 0.4, 0),
				0.07
			)
		elif lmk["kind"] in ["splinters", "shard_field"]:
			# Lantern Moths (neutral, VFX only) drawn to the shards.
			_p(
				holder,
				"Moths_" + lmk["id"],
				w3(px, py, ground(px, py) + 1.2),
				Vector3(2.2, 0.8, 2.2),
				12,
				Color(0.86, 0.84, 0.74),
				1.4,
				4.0,
				Vector3(0.5, 0.2, 0.4),
				0.07
			)
	# Falling ash over every chunk with streets in it.
	var done := {}
	var y: float = b.by0
	while y < b.by1:
		var x: float = b.bx0
		while x < b.bx1:
			if b.field_at(b.sd_walk, x, y) <= 0.0:
				var key := Vector2i(floori(x / 20.0), floori(y / 20.0))
				if not done.has(key):
					done[key] = true
					var cx := key.x * 20.0 + 10.0
					var cy := key.y * 20.0 + 10.0
					_p(
						holder,
						"Ash_%d_%d" % [key.x, key.y],
						w3(cx, cy, ground(cx, cy) + 6.0),
						Vector3(11, 5, 11),
						90,
						Color(0.6, 0.58, 0.55, 0.85),
						0.35,
						9.0,
						Vector3(0.35, -0.55, 0.15),
						0.05
					)
			x += 4.0
		y += 4.0


func _p(
	holder: Node,
	name: String,
	pos: Vector3,
	box: Vector3,
	amount: int,
	col: Color,
	emit: float,
	life: float,
	vel: Vector3,
	size: float
) -> void:
	## Like build_zone.gd's _particles, but with a soft round sprite, so flames,
	## smoke and ash read as puffs and flakes, never as square blocks.
	b.call("_particles", holder, name, pos, box, amount, col, emit, life, vel, size)
	var p := holder.get_node(name) as GPUParticles3D
	var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	m.albedo_texture = _soft_sprite()
	var pm := p.process_material as ParticleProcessMaterial
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft


func _soft_sprite() -> Texture2D:
	if _sprite == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_sprite = b.save_res(t, "soft_sprite")
	return _sprite
