extends "res://tools/world/levels/dress_mountain.gd"
## Dresser for Dunkeel, the Act 2 town (World & Levels tool, not shipped): a
## ledge in a mountain crack, cliff behind and gorge in front. It keeps Slieve
## Morne's snowfall and smoke and brings its own ground, rock (dunkeel_rock.gd,
## dunkeel_crag.gd),
## houses (dunkeel_houses.gd, dunkeel_buildings.gd), timberwork and clutter (dunkeel_yard.gd,
## dunkeel_mine.gd),
## lamps (dunkeel_light.gd) and stand-in people (dunkeel_folk.gd).
## Concept pack: docs/art/inspiration/2026-12-26-act2-dunkeel. Original work.

const BUILDINGS := preload("res://tools/world/levels/dunkeel_houses.gd")
const YARD := preload("res://tools/world/levels/dunkeel_mine.gd")
const CRACK := preload("res://tools/world/levels/dunkeel_rock.gd")
const LIGHT := preload("res://tools/world/levels/dunkeel_light.gd")
const FOLK := preload("res://tools/world/levels/dunkeel_folk.gd")

## Plan direction from the cliff out over the gorge, toward the fixed camera.
const OUT := Vector2(0.70711, -0.70711)
## Height of the ledge along its length (u, metres), from the layout's paths.
const LEDGE := [
	[14.0, 10.0], [24.0, 10.2], [34.0, 10.5], [54.0, 10.7], [66.0, 11.0], [75.0, 11.2], [86.0, 11.4]
]

## What burns, filled by the pieces as they are built: [kind, place].
var sources := []
var light := LIGHT.new()
var _origin := Vector2.ZERO
var _stone_mat: ShaderMaterial
var _crag_mat: ShaderMaterial
var _pane_mat: StandardMaterial3D

# --- the ledge's own axes -----------------------------------------------------


func to_ledge(x: float, y: float) -> Vector2:
	var p := Vector2(x, y) - _origin
	return Vector2((p.x + p.y) * OUT.x, (p.x - p.y) * OUT.x)


func from_ledge(u: float, v: float) -> Vector2:
	return _origin + Vector2(u + v, u - v) * OUT.x


func to_ledge_of(landmark: String) -> Vector2:
	for lm in b.z["landmarks"]:
		if lm["id"] == landmark:
			return to_ledge(lm["pos"][0], lm["pos"][1])
	return Vector2.ZERO


func ledge_height(u: float) -> float:
	for k in range(LEDGE.size() - 1):
		if u <= LEDGE[k + 1][0]:
			var t := clampf((u - LEDGE[k][0]) / (LEDGE[k + 1][0] - LEDGE[k][0]), 0.0, 1.0)
			return lerpf(LEDGE[k][1], LEDGE[k + 1][1], t)
	return LEDGE[LEDGE.size() - 1][1]


func _find_axes(builder: Object) -> void:
	b = builder
	var o: Array = b.z["dunkeel"]["frame"]["origin"]
	_origin = Vector2(o[0], o[1])


# --- ground -------------------------------------------------------------------


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/hold_ground.gdshader") as Shader


## Amounts, not a colour (hold_ground.gdshader): r snow, g slush, b ore dust and
## soot, a wet.
func terrain_color(builder: Object, x: int, y: int) -> Color:
	_find_axes(builder)
	var n: float = b.noise2.get_noise_2d(x, y)
	var at := to_ledge(x, y)
	var walk := _walk_or_road(x, y, at)
	var snow := smoothstep(-1.9, 0.9, walk + n * 1.6)
	var slush := 1.0 - smoothstep(0.4, 2.6, absf(walk + 1.3 + n))
	var wet := smoothstep(-0.6, -2.4, walk) * (0.5 + 0.5 * n)
	var dust := 0.0
	# The forge and the fire keep the ground round them bare.
	for q in [["forge", 5.4], ["oil_fire", 3.0], ["adit", 3.0]]:
		var far := at.distance_to(to_ledge_of(q[0])) + n
		snow *= smoothstep(float(q[1]) * 0.6, q[1], far)
	for q in [["forge", 5.5], ["windlass", 5.0], ["adit", 6.0], ["oil_fire", 2.6]]:
		dust = maxf(
			dust, 1.0 - smoothstep(float(q[1]) * 0.4, q[1], at.distance_to(to_ledge_of(q[0])))
		)
	var yard := 1.0 - smoothstep(3.0, 12.0, at.distance_to(Vector2(86.4, -1.4)) + n * 4.0)
	dust = maxf(dust, yard * (0.5 + 0.6 * n))
	# Old snow still lies in patches where fewer boots go.
	wet *= 1.0 - yard * 0.7
	var patch: float = b.noise.get_noise_2d(x * 2.6 + 90.0, y * 2.6)
	snow = maxf(
		snow, smoothstep(0.16, 0.42, patch + yard * 0.12) * smoothstep(-5.5, -2.0, walk) * 0.75
	)
	if at.y > 27.0:
		# The far bank: a road through deep snow, not a street.
		snow = smoothstep(-1.5, 0.3, walk + n * 1.2)
		slush *= 0.6
	for c in b.z["dunkeel"]["cabins"]:
		if not c["lit"]:
			continue
		var pos := Vector2(c["pos"][0], c["pos"][1])
		var to := (Vector2(c["face"][0], c["face"][1]) - pos).normalized()
		var door := pos + to * (float(c["size"][1]) * 0.5 + 1.0)
		snow *= smoothstep(0.8, 2.8, door.distance_to(Vector2(x, y)) + n)
	var gate := smoothstep(1.9, 1.1, absf(at.x - 11.0) + n * 0.5)
	gate *= smoothstep(4.0, 6.0, at.y) * smoothstep(15.0, 13.5, at.y)
	# In the passage it is trampled to thin snow and slush: he stands there in the
	# drums' shade by a lamp, and bare flags were as dark as he is.
	snow = lerpf(snow, 0.56, gate)
	slush = maxf(slush, gate)
	wet *= 1.0 - gate
	return Color(snow, clampf(slush, 0.0, 1.0), dust, clampf(wet, 0.0, 1.0))


## x: paving, y: the way people walk, spread with crushed spar (#214: he must
## stand out against the ground wherever he can walk).
func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	_find_axes(builder)
	var at := to_ledge(x, y)
	var way := smoothstep(0.5, -1.0, _walk_or_road(x, y, at))
	# Boots carry it right up to the mine door, where he stood dark on dark.
	way = maxf(way, 1.0 - smoothstep(2.0, 3.6, at.distance_to(to_ledge_of("adit"))))
	if at.y > 12.5:
		return Vector2(0.0, way)
	var court := 1.0 - smoothstep(9.0, 15.0, at.distance_to(Vector2(48.5, -2.0)))
	var gate := 1.0 - smoothstep(4.0, 7.5, at.distance_to(Vector2(11.0, 5.0)))
	return Vector2(clampf(maxf(maxf(court, gate), 0.44 if at.x < 80.0 else 0.12), 0.0, 1.0), way)


## Metres outside the walkable ground (negative inside). Past the entrance the road
## he came by runs on out of the picture; the invisible wall is where it always was.
func _walk_or_road(x: float, y: float, at: Vector2) -> float:
	var walk: float = b.sd_walk[b.idx(int(x), int(y))]
	if at.y < 44.0:
		return walk
	var road := Vector2(17.0, 52.0)
	for q in [Vector2(21.0, 58.0), Vector2(23.0, 66.0), Vector2(22.0, 80.0)]:
		walk = minf(
			walk, at.distance_to(Geometry2D.get_closest_point_to_segment(at, road, q)) - 2.3
		)
		road = q
	return walk


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	light.tune_environment(env, sky, sun)


# --- build --------------------------------------------------------------------


func build(builder: Object) -> void:
	_find_axes(builder)
	rng.seed = int(b.z["seed"]) + 500
	var town: Dictionary = b.z["dunkeel"]
	var rock: Node = b.add(b.zroot, Node3D.new(), "Rock")
	CRACK.new(self).call("build", rock)
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	var houses := BUILDINGS.new(self)
	var yard := YARD.new(self)
	for c in town["cabins"]:
		houses.house(props, c)
	for i in range(town["walls"].size()):
		houses.parapet(props, town["walls"][i], i)
	for i in range(town["props"].size()):
		yard.prop(props, town["props"][i], i)
	for lm in b.z["landmarks"]:
		match String(lm["kind"]):
			"crack_gate":
				houses.gatehouse(props, lm["id"], lm["pos"])
			"tower_house":
				houses.tower_house(props, lm["id"], lm["pos"])
			"forge":
				houses.forge(props, lm["id"], lm["pos"])
			"adit":
				houses.adit(props, lm["id"], lm["pos"])
			_:
				yard.landmark(props, lm)
	yard.bridge(rock, b.z["togher"][0])
	var foliage: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	_build_growth(foliage)
	_build_bank_trees(foliage, town["trees"])
	FOLK.new(b).build(b.add(b.zroot, Node3D.new(), "Folk"))
	b.call("_build_waypoint_stone", props)
	(props.get_node("WaypointStone/Ember") as Node3D).position = YARD.WAYPOINT_EMBER


func build_atmosphere(builder: Object, holder: Node) -> void:
	_find_axes(builder)
	_build_snowfall(holder)
	light.build_fires(b, holder)
	_gorge_mist(holder)


## Cold mist that lies in the gorge, below the bridge.
func _gorge_mist(holder: Node) -> void:
	for k in range(9):
		var p := from_ledge(-14.0 + k * 14.0, 19.0)
		_soft(
			holder,
			"GorgeMist_%d" % k,
			w3(p.x, p.y, 4.2),
			Vector3(7, 0.8, 7),
			12,
			Color(0.36, 0.43, 0.55, 0.05),
			11.0,
			Vector3(0.3, 0.03, -0.25),
			9.0
		)


## Asked for by build_zone.gd.
func waypoint_mesh() -> Mesh:
	return YARD.new(self).waypoint_stone()


func stone_mat() -> Material:
	if _stone_mat == null:
		_stone_mat = ShaderMaterial.new()
		_stone_mat.shader = load("res://assets/shaders/world/hold_stone.gdshader")
		b.save_res(_stone_mat, "hold_stone_material")
	return _stone_mat


func crag_mat() -> Material:
	if _crag_mat == null:
		_crag_mat = ShaderMaterial.new()
		_crag_mat.shader = load("res://assets/shaders/world/hold_crag.gdshader")
		b.save_res(_crag_mat, "hold_crag_material")
	return _crag_mat


func pane_mat() -> Material:
	if _pane_mat == null:
		_pane_mat = StandardMaterial3D.new()
		_pane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pane_mat.vertex_color_use_as_albedo = true
		_pane_mat.albedo_color = Color(1.25, 1.25, 1.25)
		_pane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.save_res(_pane_mat, "lamp_pane")
	return _pane_mat


# --- growth -------------------------------------------------------------------


## Dead moor grass standing through the snow on the far bank and in odd corners
## of the ledge: thin bent blades that take the light like the ground does.
func _build_growth(holder: Node) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 41
	for k in range(30):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.3
		var root := Vector3(cos(a) * r, -0.05, sin(a) * r)
		var tall := rng.randf_range(0.35, 0.8)
		var tip := (
			root + Vector3(0.3 * tall, tall, 0.12 * tall) + Vector3(cos(a), 0, sin(a)) * tall * 0.3
		)
		var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.014, 0.026)
		var tone := Color(0.24, 0.17, 0.085).lerp(Color(0.42, 0.33, 0.18), rng.randf())
		# Both faces drawn, both lit from above: a flipped normal turns grass black.
		var foot := [root - side, root + side, tip]
		for k2 in [0, 1, 2, 0, 2, 1]:
			st.set_normal(Vector3.UP)
			st.set_color(tone if k2 == 2 else tone * 0.55)
			st.add_vertex(foot[k2])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.metallic_specular = 0.1
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "mesh_dead_grass")
	var spots: Array = []
	for k in range(5200):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var walk: float = b.field_at(b.sd_walk, x, y)
		if walk < 0.6 or walk > 22.0 or float(b.field_at(b.sd_sea, x, y)) < 1.0:
			continue
		var at := to_ledge(x, y)
		var bank := at.y > 26.0
		if not bank and (at.y < 4.0 or rng.randf() > 0.25):
			continue
		if float(b.noise.get_noise_2d(x * 2.4, y * 2.4)) < (0.02 if bank else 0.12):
			continue
		spots.append(
			b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.15), rng.randf() * 0.7, 0.03)
		)
	b.call("_scatter", holder, "DeadGrass", mesh, spots, false)


## Winter trees on the far bank, where the road comes off the mountain.
func _build_bank_trees(holder: Node, trees: Array) -> void:
	kit = KIT.new(b)
	var tall := {"pine": 9.5, "birch": 7.0, "thorn": 3.2, "rowan": 5.0}
	var made := {}
	rng.seed = 43
	for t in trees:
		var kind: String = t[0]
		if not made.has(kind):
			made[kind] = [_tree_mesh(kind, 420 + made.size(), tall[kind]), []]
		made[kind][1].append(
			b.call("_ground_xf", t[1], t[2], rng.randf_range(0.8, 1.15), rng.randf() * TAU, 0.2)
		)
	for kind: String in made:
		var pair: Array = made[kind][0]
		b.call("_scatter", holder, kind.capitalize(), pair[0], made[kind][1], true)
		b.call("_scatter", holder, kind.capitalize() + "Crown", pair[1], made[kind][1], false)
