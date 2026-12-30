extends "res://tools/world/levels/dress_solasi.gd"
## Dresser for the Queen's Rath, Act 4's last zone (World & Levels tool, not
## shipped). A ringfort palace: the household's burned ranges fill the outer ward,
## the inner ward was kept clear and star-glass has taken it, and the throne hall
## stands open on the crown. Landmarks are in rath_landmarks.gd (wards),
## rath_hall.gd (hall) and rath_heart.gd (stair, mound, Heart), light in rath_light.gd. Concept:
## docs/art/inspiration/2026-12-26-act4-queens-rath. Original work.

const RATH_LANDMARKS := preload("res://tools/world/levels/rath_heart.gd")
const RATH_LIGHT := preload("res://tools/world/levels/rath_light.gd")

var crown := Vector2.ZERO
var inner_r := 0.0
var outer_r := 0.0


func _prepare(builder: Object) -> void:
	super(builder)
	var r: Dictionary = b.z["rath"]
	crown = Vector2(r["center"][0], r["center"][1])
	inner_r = r["inner_wall"]
	outer_r = r["outer_wall"]
	for l in b.z["landmarks"]:
		if l["kind"] == "ember_heart":
			crater_c = Vector2(l["pos"][0], l["pos"][1])
			crater_r = Vector2(5.0, 5.0)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# The last of the light: the sky nearly out, so the Heart is the one warm thing.
	sky.sky_top_color = Color(0.045, 0.058, 0.115)
	sky.sky_horizon_color = Color(0.24, 0.24, 0.33)
	env.ambient_light_color = Color(0.36, 0.42, 0.57)
	env.ambient_light_energy = 1.12
	env.fog_light_color = Color(0.16, 0.19, 0.28)
	sun.light_color = Color(0.64, 0.71, 0.92)
	sun.light_energy = 1.2
	# One split: under this camera everything is about as far away, so four only drew each
	# wall four times over.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 62.0
	sun.directional_shadow_fade_start = 0.95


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
	lm = RATH_LANDMARKS.new(self, mats)
	var holder: Node = b.add(b.zroot, Node3D.new(), "City")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_crack_the_floor()
	_mark_keep_clear()
	_keep_wards_clear()
	_build_walls()
	lm.call("build_all", props)
	_plan_houses()
	for h in houses:
		deal(14, h["p"].x, h["p"].y)
		if h["burning"] == 1 and not h.has("alight") and rng.randf() < 0.4:
			h["burning"] = 0
		_build_house(h)
	for p in lamp_posts:
		_street_lamp(p[0], p[1])
	fires = RATH_LIGHT.new(self)
	fires.call("build_fuel")
	_scatter_street_debris()
	_scatter_broken_glass()
	_grow_star_glass()
	_scatter_rubble()
	_flush_chunks(holder, mats)
	_build_foliage()
	_stand_waypoint(props, mats["stone"])


## The rath is laid in broad flags, and the cold cracks run out from the dais.
func _crack_the_floor() -> void:
	var m := load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial
	m.set_shader_parameter("flag_center", Vector2(crown.x, -crown.y))
	m.set_shader_parameter("flag_radius", inner_r - 0.5)
	m.set_shader_parameter("star_center", Vector2(crater_c.x, -crater_c.y))
	m.set_shader_parameter("star_radii", Vector2(13.0, 13.0))
	m.set_shader_parameter("star_energy", 1.7)
	m.set_shader_parameter("puddle_level", 0.64)
	b.save_res(m, "terrain_material")


## No houses in the inner ward, on the wall-walk or in the fosse: only the
## household's ranges in the outer ward, and the city's roofs beyond.
func _keep_wards_clear() -> void:
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			var r := Vector2(x, y).distance_to(crown)
			if r < inner_r + 2.0 or absf(r - outer_r - 5.0) < 8.0:
				_occ_set(x, y)


func _glass_growth(p: Vector2) -> float:
	var r := p.distance_to(crown)
	return 1.0 if r < inner_r else 0.35 + 0.3 * clampf((outer_r - r) / 30.0, -1.0, 1.0)


func _rubble_chance(p: Vector2, near_edge: bool) -> float:
	return super(p, near_edge) * (0.55 if p.distance_to(crown) < inner_r else 1.0)


func _leat_mist(_holder: Node) -> void:
	pass
