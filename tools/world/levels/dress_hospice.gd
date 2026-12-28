extends "res://tools/world/levels/dress_city.gd"
## Dresser for the Hospice of the Last Lantern, the Act 4 town (World & Levels
## tool, not shipped). Same burned city as Rathsolas outside the precinct, but
## dark: no fires out there. Inside the precinct people live, so the ground is
## swept, the light is warm, and the buildings are the hospice's own
## (hospice_buildings.gd), lit by hospice_light.gd, with stand-in people
## (hospice_folk.gd). Concept: docs/art/inspiration/2026-12-25-act4-hospice-last-lantern.
## Original work.

const HOSPICE_LANDMARKS := preload("res://tools/world/levels/hospice_buildings.gd")
const HOSPICE_STONE := preload("res://tools/world/levels/hospice_stone.gd")
const HOSPICE_LIGHT := preload("res://tools/world/levels/hospice_light.gd")
const HOSPICE_PEOPLE := preload("res://tools/world/levels/hospice_people.gd")
const HOSPICE_YARD := preload("res://tools/world/levels/hospice_yard.gd")
const HOSPICE_FOLK := preload("res://tools/world/levels/hospice_folk.gd")

var precinct: Rect2
var stone_mat: Material


func _prepare(builder: Object) -> void:
	super(builder)
	var p: Array = b.z["hospice"]["precinct"]
	precinct = Rect2(p[0], p[1], p[2] - p[0], p[3] - p[1])
	# The burial garth is rough grass, like the cathedral close in Rathsolas.
	for cl in b.z["clearings"]:
		if cl["name"] == "burial_garth":
			close_c = Vector2(cl["center"][0], cl["center"][1])
			close_r = Vector2(cl["radii"][0], cl["radii"][1]) + Vector2(4.0, 3.0)
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			paved[b.idx(x, y)] *= 1.0 - _in_ellipse(Vector2(x, y), close_c, close_r)


func _light_hollows() -> Array:
	var out := super()
	for p in b.z["hospice"]["lantern_posts"]:
		if p.size() > 2:  # "dry": its image in a puddle read as a thing in the road
			continue
		out.append([Vector2(p[0] + 0.55, p[1]) + MIRRORED_AT * 2.02, 1.5])
	for h in b.z["hospice"]["hearths"]:
		out.append([Vector2(h[0], h[1]) + MIRRORED_AT * float(h[2]), 1.0 + float(h[2])])
	return out


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# Later than Rathsolas: the last blue of dusk, so the Lantern leads the eye.
	sky.sky_top_color = Color(0.05, 0.06, 0.11)
	sky.sky_horizon_color = Color(0.24, 0.23, 0.29)
	env.ambient_light_color = Color(0.36, 0.41, 0.55)
	env.ambient_light_energy = 0.98
	env.fog_light_color = Color(0.16, 0.18, 0.25)
	env.adjustment_saturation = 1.06
	sun.light_color = Color(0.62, 0.68, 0.88)
	sun.light_energy = 0.62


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
	stone_mat = mats["stone"]
	# Landmarks show steady lamplight in their panes, not the flicker of a house fire.
	var lit := mats.duplicate()
	lit["fire"] = _pane_mat()
	lm = HOSPICE_LANDMARKS.new(self, lit)
	var holder: Node = b.add(b.zroot, Node3D.new(), "City")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_mark_keep_clear()
	for y in range(int(precinct.position.y), int(precinct.end.y) + 1):
		for x in range(int(precinct.position.x), int(precinct.end.x) + 1):
			_occ_set(x, y)
	_dry_the_court()
	_build_walls()
	lm.call("build_all", props)
	_plan_houses()
	for h in houses:
		h["burning"] = 0
		_build_house(h)
	_open_the_yard()
	fires = HOSPICE_LIGHT.new(self)
	fires.call("build_fuel")
	_scatter_street_debris()
	_scatter_rubble()
	_flush_chunks(holder, mats)
	_build_foliage()
	HOSPICE_FOLK.new(b).call("build", b.add(b.zroot, Node3D.new(), "Folk"))
	b.call("_build_waypoint_stone", props)
	_seat_waypoint_ember(props)


## Asked for by build_zone.gd.
func waypoint_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var own := RandomNumberGenerator.new()
	own.seed = 171
	HOSPICE_STONE.waypoint(st, own)
	var mesh := st.commit()
	mesh.surface_set_material(0, stone_mat)
	return b.save_res(mesh, "mesh_waypoint_stone")


## The ember lies in the opening of the pillar, behind the bars.
func _seat_waypoint_ember(props: Node) -> void:
	var ember := props.get_node("WaypointStone/Ember") as MeshInstance3D
	var deep := Vector3(sin(PI * 0.25), 0.0, cos(PI * 0.25)) * 0.03
	ember.position = Vector3(0, HOSPICE_STONE.NICHE_Y - 0.1, 0) + deep
	ember.scale = Vector3(0.85, 1.1, 0.85)
	var glow := (ember.mesh as SphereMesh).material as StandardMaterial3D
	glow.emission_energy_multiplier = 1.8
	b.save_res(ember.mesh, "mesh_waypoint_ember")


## The court is swept and drained: small puddles between the setts, not pools.
func _dry_the_court() -> void:
	var m := load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial
	m.set_shader_parameter("puddle_level", 0.72)
	b.save_res(m, "terrain_material")


## Houses kept out of the precinct while they were laid; now weeds may grow in it,
## though not under a roof.
func _open_the_yard() -> void:
	for y in range(int(precinct.position.y) + 2, int(precinct.end.y) - 1):
		for x in range(int(precinct.position.x) + 4, int(precinct.end.x) - 1):
			var under_roof := y >= 80 and x <= 108 or x <= 66 and y >= 60
			if not under_roof:
				occ[b.idx(x, y)] = 0


## No cloth is left on the looted streets outside.
func _street_colour(_st: SurfaceTool, _xf: Transform3D, _w: float, _hw: float) -> void:
	pass


## A dropped bundle is a tied sack here, close to people who would see it as one.
func _dropped_bundle(st: SurfaceTool, at: Vector3, col: Color) -> void:
	var soft: RefCounted = HOSPICE_PEOPLE.new()
	(soft.get("rng") as RandomNumberGenerator).seed = rng.randi()
	soft.set("st", st)
	soft.set("alpha", 0.0)
	soft.set("frame", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at))
	HOSPICE_YARD.sack(soft, 0.21, col * 0.7)


func _pane_mat() -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.1, 1.1, 1.1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return b.save_res(m, "lamplit_pane")


func _rubble_chance(p: Vector2, near_edge: bool) -> float:
	if not precinct.has_point(p):
		return super(p, near_edge)
	return 0.04 if near_edge else 0.09


func build_atmosphere(builder: Object, holder: Node) -> void:
	if not prepared:
		_prepare(builder)
	fires.call("wet_streets")
	fires.call("build", holder)
	for l in b.z["landmarks"]:
		var at := w3(l["pos"][0], l["pos"][1], ground(l["pos"][0], l["pos"][1]))
		if l["kind"] == "last_lantern":
			# Lantern Moths circle the one light that never went out.
			_p(
				holder,
				"Moths_" + l["id"],
				at + Vector3(0, 4.9, 0),
				Vector3(1.7, 1.2, 1.7),
				26,
				Color(1.0, 0.86, 0.6),
				1.8,
				4.0,
				Vector3(0.5, 0.15, 0.4),
				0.07
			)
		elif l["kind"] == "splinters":
			_p(
				holder,
				"StarMotes_" + l["id"],
				at + Vector3(0, 1.4, 0),
				Vector3(3, 1.2, 3),
				30,
				Color(0.62, 0.76, 1.0),
				2.4,
				6.0,
				Vector3(0, 0.3, 0),
				0.05
			)
	# Thin ash still falls over the court, warm where the light catches it.
	for c in [
		Vector2(46, 48), Vector2(68, 62), Vector2(86, 62), Vector2(104, 66), Vector2(120, 82)
	]:
		_p(
			holder,
			"Ash_%d_%d" % [int(c.x), int(c.y)],
			w3(c.x, c.y, ground(c.x, c.y) + 6.0),
			Vector3(11, 5, 11),
			60,
			Color(0.62, 0.58, 0.52, 0.8),
			0.35,
			9.0,
			Vector3(0.3, -0.5, 0.15),
			0.05
		)
