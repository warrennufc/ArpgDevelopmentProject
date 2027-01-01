extends "res://tools/world/levels/dress_city.gd"
## Dresser for the Solasi quarter, Act 4's alchemists' streets (World & Levels
## tool, not shipped). The same burned city as Rathsolas, told apart by what the
## Solasi made here: the leat that drove their bellows, rows of dead emberlight
## lamps, glass on racks and in heaps, and star-glass coming up through the
## setts, thicker the nearer the hero gets to the Queen's stair. Landmarks are in
## solasi_landmarks.gd, light in solasi_light.gd. Concept:
## docs/art/inspiration/2026-12-26-act4-solasi-quarter. Original work.

const SOLASI_LANDMARKS := preload("res://tools/world/levels/solasi_landmarks.gd")
const SOLASI_LIGHT := preload("res://tools/world/levels/solasi_light.gd")
const WORKS := preload("res://tools/world/levels/solasi_works.gd")
const YARDS := preload("res://tools/world/levels/solasi_yards.gd")
const IRON := Color(0.1, 0.095, 0.09, 0.0)
const KERB := Color(0.46, 0.44, 0.4, 1.0)
const DEAD_GLASS := Color(0.12, 0.0, 0.0, 1.0)
const GLASS_LIT := Color(1.0, 0.0, 0.0, 1.0)
## Glass the shops still hold: blue, violet, smoke and clear. Never orange (fire
## only) and never green (the hostile).
const BLOWN := [
	Color(0.2, 0.32, 0.58, 0.0),
	Color(0.36, 0.26, 0.5, 0.0),
	Color(0.26, 0.29, 0.34, 0.0),
	Color(0.52, 0.58, 0.66, 0.0),
]
## Height of a street lamp's globe above the ground.
const GLOBE_H := 3.35
## Half the leat's width from its middle to the inside of the kerb wall.
const LEAT_HALF := 2.75

## Street lamps moved to the edge of the walkable ground: [Vector2, lit, mirrored in rain].
var lamp_posts := []
var yards: RefCounted
var _pane_fronts := []


func _prepare(builder: Object) -> void:
	super(builder)
	for l in b.z["landmarks"]:
		if l["kind"] == "great_lens":
			crater_c = Vector2(l["pos"][0], l["pos"][1])
			crater_r = Vector2(3.0, 3.0)
	for cl in b.z["clearings"]:
		if cl["name"] == "physic_close":
			close_c = Vector2(cl["center"][0], cl["center"][1])
			close_r = Vector2(cl["radii"][0], cl["radii"][1])
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			paved[b.idx(x, y)] *= 1.0 - 0.8 * _in_ellipse(Vector2(x, y), close_c, close_r)
	for p in b.z["solasi"]["lamps"]:
		lamp_posts.append([_to_kerb(Vector2(p[0], p[1])), int(p[2]) > 0, int(p[2]) == 1])


## A lamp stands just off the walkable ground, so nobody walks through it.
func _to_kerb(p: Vector2) -> Vector2:
	for i in range(24):
		var s: float = b.lerp_field(b.sd_walk, p.x, p.y)
		if absf(s - 0.4) < 0.12:
			break
		p += _grad(p) * clampf(0.4 - s, -0.6, 0.6)
	return p


## Tops of the piers that carry a lamp: the two at the far parapet of each bridge, up the
## screen from whoever crosses. A post has no room there, and both decks lay in the dark.
func bridge_lamps() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for l: Dictionary in b.z["landmarks"]:
		if l["kind"] != "leat_bridge":
			continue
		var at := Vector2(l["pos"][0], l["pos"][1])
		var far: float = WORKS.half_deck(b, at) + WORKS.PARAPET
		for x: float in [-WORKS.PIER, WORKS.PIER]:
			out.append(w3(at.x + x, at.y + far, ground(at.x, at.y) + WORKS.PIER_TOP))
	return out


## The street lamps that still hold a spark lie mirrored at the kerb too.
func _light_hollows() -> Array:
	var out := super()
	for p in lamp_posts:
		if p[2]:
			out.append([p[0] + MIRRORED_AT * GLOBE_H, 2.0])
	return out


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# Deeper into the dusk than Rathsolas: colder and bluer, so the furnaces and the
	# lens each own their colour.
	sky.sky_top_color = Color(0.055, 0.07, 0.13)
	sky.sky_horizon_color = Color(0.27, 0.27, 0.35)
	env.ambient_light_color = Color(0.37, 0.43, 0.57)
	env.ambient_light_energy = 1.05
	env.fog_light_color = Color(0.18, 0.21, 0.29)
	env.adjustment_saturation = 1.08
	sun.light_color = Color(0.66, 0.72, 0.9)
	sun.light_energy = 0.72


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
	lm = SOLASI_LANDMARKS.new(self, mats)
	var holder: Node = b.add(b.zroot, Node3D.new(), "City")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_light_the_lens_court()
	_mark_keep_clear()
	_reserve_leat()
	_build_walls()
	lm.call("build_all", props)
	_plan_houses()
	for h in houses:
		# Most of these houses went cold long ago.
		deal(14, h["p"].x, h["p"].y)
		if h["burning"] == 1 and not h.has("alight") and rng.randf() < 0.5:
			h["burning"] = 0
		_build_house(h)
	yards = YARDS.new(self)
	yards.call("plan", props)
	_build_leat()
	for p in lamp_posts:
		_street_lamp(p[0], p[1])
	for p in bridge_lamps():
		_lamp_head(st_at("stone", Vector2(p.x, -p.z)), Vector2(p.x, -p.z), p, true)
	fires = SOLASI_LIGHT.new(self)
	fires.call("build_fuel")
	_scatter_street_debris()
	_scatter_broken_glass()
	_grow_star_glass()
	_scatter_rubble()
	yards.call("build")
	_flush_chunks(holder, mats)
	_build_foliage()
	_stand_waypoint(props, mats["stone"])


func _build_foliage() -> void:
	super()
	if yards != null:
		yards.call("grow", b.zroot.get_node("Foliage"))


## The yards' goods are pieces of their own, apart from the walls, so that only the sun
## and not every lamp draws them a second time.
func _flush_chunks(holder: Node, mats: Dictionary) -> void:
	super(holder, mats)
	_flush_small(holder, "yard", "Yard", mats["stone"])


## Loose stone lies in drifts by the broken walls, not evenly over every yard. It is still
## rolled where it was, so that nothing else in the zone moves.
func _stones_at(p: Vector2) -> SurfaceTool:
	var off_street: bool = b.field_at(b.sd_walk, p.x, p.y) > 0.8
	var drift: float = b.noise2.get_noise_2d(p.x * 1.7 + 410.0, p.y * 1.7)
	if _in_a_yard(p) or (off_street and drift < 0.02):
		return _nowhere()
	return super(p)


## The Queen's Rath is built on this dresser and has no yards.
func _in_a_yard(p: Vector2) -> bool:
	return yards != null and yards.call("holds", p)


func _nowhere() -> SurfaceTool:
	var never_drawn := SurfaceTool.new()
	never_drawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	return never_drawn


## Cold cracks run out through the setts from the foot of the Binding Lens.
func _light_the_lens_court() -> void:
	var m := load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial
	m.set_shader_parameter("star_center", Vector2(crater_c.x, -crater_c.y))
	m.set_shader_parameter("star_radii", Vector2(9.0, 9.0))
	m.set_shader_parameter("star_energy", 1.8)
	m.set_shader_parameter("puddle_level", 0.66)
	m.set_shader_parameter("earth_detail", 1.0)
	b.save_res(m, "terrain_material")
	# The leat runs clear and cold off the hill, not silted like the city ditch.
	var w := load("%s/water_material.res" % b.out_dir) as ShaderMaterial
	w.set_shader_parameter("deep_color", Color(0.02, 0.035, 0.06))
	w.set_shader_parameter("silt_color", Color(0.06, 0.07, 0.085))
	w.set_shader_parameter("scum_color", Color(0.13, 0.145, 0.17))
	w.set_shader_parameter("sky_low", Color(0.42, 0.52, 0.74))
	w.set_shader_parameter("sky_high", Color(0.1, 0.14, 0.25))
	w.set_shader_parameter("sheen", 0.2)
	w.set_shader_parameter("ash", 0.0)
	w.set_shader_parameter("flow", Vector2(0.0, 1.1))
	b.save_res(w, "water_material")


# --- the leat -----------------------------------------------------------------


func _leat_runs() -> Array:
	var runs := []
	for pl in b.z["pools"]:
		var c: Array = pl["circles"]
		runs.append(Vector2(c[0][1] - 2.0, c[c.size() - 1][1] + 2.0))
	return runs


func _reserve_leat() -> void:
	var lx: float = b.z["solasi"]["leat_x"]
	for run in _leat_runs():
		for y in range(int(run.x) - 1, int(run.y) + 2):
			for dx in range(-5, 6):
				_occ_set(lx + dx, y)


## Dressed kerb walls down both sides of the leat, broken here and there, with
## iron mooring rings of light rail between the stones.
func _build_leat() -> void:
	var lx: float = b.z["solasi"]["leat_x"]
	for run in _leat_runs():
		for side in [-1.0, 1.0]:
			var x: float = lx + side * (LEAT_HALF + 0.3)
			var y: float = run.x
			deal(50, x, y)
			while y < run.y:
				var l := rng.randf_range(1.0, 1.7)
				var g := ground(x + side * 0.7, y + l * 0.5)
				var h := 0.72 if rng.randf() > 0.12 else 0.2
				# Whole stones on the camera's side stay low where the street is close.
				h = minf(h, maxf(cap_at(x, y), 0.25))
				var xf := Transform3D(Basis(), w3(x, y + l * 0.5, g))
				var st := st_at("stone", Vector2(x, y))
				var shade := KERB.lerp(STONE_DARK, rng.randf() * 0.6)
				KIT.column(st, xf, -0.32, 0.32, -l * 0.5, l * 0.5 - 0.03, -2.4, h, h, shade, KERB)
				y += l


# --- lamps and glass ----------------------------------------------------------


## An iron standard with a blown globe in a four-ribbed cage. The emberlight in
## it died when the star cracked.
func _street_lamp(p: Vector2, lit: bool) -> void:
	var g := ground(p.x, p.y)
	var st := st_at("stone", p)
	var o := w3(p.x, p.y, g)
	deal(51, p.x, p.y)
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
	if lit:
		lean *= 0.3
	KIT.prism(st, Transform3D(), o + Vector3(0, -0.3, 0), 0.34, 0.26, 0.65, 8, STONE_DARK, KERB)
	var head := o + Vector3(0, GLOBE_H - 0.42, 0) + lean
	KIT.beam(st, o + Vector3(0, 0.3, 0), head, 0.1, IRON)
	_lamp_head(st, p, head, lit)


## The iron cradle and the glass globe of a street lamp, on its post or on a pier.
func _lamp_head(st: SurfaceTool, p: Vector2, head: Vector3, lit: bool) -> void:
	KIT.prism(st, Transform3D(), head, 0.2, 0.26, 0.08, 8, IRON, IRON)
	var c := head + Vector3(0, 0.42, 0)
	for k in range(4):
		var out := Vector3(cos(k * PI * 0.5 + 0.4), 0, sin(k * PI * 0.5 + 0.4))
		KIT.beam(st, c + out * 0.22 - Vector3(0, 0.34, 0), c + out * 0.32, 0.035, IRON)
		KIT.beam(st, c + out * 0.32, c + out * 0.1 + Vector3(0, 0.38, 0), 0.035, IRON)
	KIT.cone(st, Transform3D(), c + Vector3(0, 0.34, 0), 0.18, 0.28, 6, IRON)
	if rng.randf() < 0.3 and not lit:
		return  # this globe is smashed
	var glass := st_at("glass", p)
	var vein := GLASS_LIT if lit else DEAD_GLASS
	KIT.prism(glass, Transform3D(), c - Vector3(0, 0.27, 0), 0.12, 0.27, 0.24, 8, vein, vein)
	KIT.prism(glass, Transform3D(), c - Vector3(0, 0.03, 0), 0.27, 0.12, 0.3, 8, vein, vein)


## Racks of finished lamps and hanging panes by the shop doors, instead of the
## awnings and banners of the High Street.
func _street_colour(st: SurfaceTool, xf: Transform3D, w: float, hw: float) -> void:
	var r := rng.randf()
	if r < 0.42:
		var x0 := w * 0.02
		var x1 := x0 + 1.5
		var foot := xf * Vector3(x1, 0.0, 0.6)
		if _swept(Vector2(foot.x, -foot.z)):
			# Built into thin air, so the houses after this one keep their looks.
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for y in [0.35, 0.95, 1.55]:
			KIT.box(st, xf, Vector3((x0 + x1) * 0.5, y, 0.3), Vector3(1.5, 0.05, 0.4), TIMBER)
			for k in range(5):
				if rng.randf() < 0.3:
					continue
				var c := Vector3(x0 + 0.17 + k * 0.29, y + 0.03, 0.3 + rng.randf_range(-0.06, 0.06))
				var col: Color = BLOWN[rng.randi() % BLOWN.size()]
				var s := rng.randf_range(0.8, 1.15)
				KIT.prism(st, xf, c, 0.05 * s, 0.11 * s, 0.14 * s, 6, col, col)
				KIT.prism(
					st, xf, c + Vector3(0, 0.14 * s, 0), 0.11 * s, 0.04 * s, 0.14 * s, 6, col, col
				)
		for x in [x0, x1]:
			KIT.box(st, xf, Vector3(x, 0.95, 0.3), Vector3(0.07, 1.9, 0.42), TIMBER)
	elif r < 0.75 and hw > 3.6:
		# Bull's-eye panes strung on a bracket over the street.
		_pane_fronts.append(Vector2(xf.origin.x, xf.origin.z))
		var y := 3.1
		KIT.beam(st, xf * Vector3(-0.9, y, 0.05), xf * Vector3(-0.9, y, 1.3), 0.07, IRON)
		for k in range(4):
			var z := 0.3 + k * 0.28
			var col: Color = BLOWN[rng.randi() % BLOWN.size()]
			KIT.box(
				st, xf, Vector3(-0.9, y - 0.35 - 0.12 * (k % 2), z), Vector3(0.03, 0.4, 0.22), col
			)


## Whether glass panes already hang over the street from the house front at `at`.
func has_panes(at: Vector3) -> bool:
	for p: Vector2 in _pane_fronts:
		if p.distance_to(Vector2(at.x, at.z)) < 0.6:
			return true
	return false


## Shattered lamps and slag along the edges of the ground, never in the middle.
func _scatter_broken_glass() -> void:
	for k in range(5200):
		deal(52, k, 0.0)
		var p := Vector2(
			rng.randf_range(town.position.x, town.end.x),
			rng.randf_range(town.position.y, town.end.y)
		)
		var s: float = b.field_at(b.sd_walk, p.x, p.y)
		if s < -2.6 or s > 0.6 or b.field_at(b.sd_pool, p.x, p.y) < 1.4:
			continue
		var c := w3(p.x, p.y, ground(p.x, p.y) + 0.03)
		var st := st_at("loose", p)
		for j in range(rng.randi_range(2, 5)):
			var a := rng.randf() * TAU
			var q := c + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			var size := rng.randf_range(0.06, 0.17)
			var col: Color = BLOWN[rng.randi() % BLOWN.size()] * rng.randf_range(0.7, 1.3)
			col.a = 0.0
			KIT.tri(
				st,
				q + Vector3(cos(a), 0.2, sin(a)) * size,
				q + Vector3(cos(a + 2.0), 0.0, sin(a + 2.0)) * size,
				q + Vector3(cos(a + 4.0), 0.35, sin(a + 4.0)) * size,
				col,
				Vector3.UP
			)


## How far the star-glass has taken a spot, 0 to 1: more the nearer the rath.
func _glass_growth(p: Vector2) -> float:
	return clampf((p.y - 60.0) / 190.0, 0.0, 1.0)


## Star-glass has come up between the houses, more and taller toward the north.
func _grow_star_glass() -> void:
	for k in range(9000):
		deal(53, k, 0.0)
		var p := Vector2(
			rng.randf_range(town.position.x, town.end.x),
			rng.randf_range(town.position.y, town.end.y)
		)
		var s: float = b.field_at(b.sd_walk, p.x, p.y)
		var north := _glass_growth(p)
		if s < 0.5 or s > 4.0 or rng.randf() > 0.04 + 0.3 * north * north:
			continue
		if b.field_at(b.sd_pool, p.x, p.y) < 1.0:
			continue
		var cap := cap_at(p.x, p.y)
		if cap < 0.4:
			continue
		var glass := _nowhere() if _in_a_yard(p) else st_at("glass", p)
		var base := w3(p.x, p.y, ground(p.x, p.y) - 0.1)
		for j in range(rng.randi_range(2, 5)):
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			var l := minf(rng.randf_range(0.4, 1.4) + 2.2 * north * rng.randf(), cap)
			var dir := out * rng.randf_range(0.1, 0.6) + Vector3.UP
			var vein := Color(rng.randf_range(0.2, 0.9), 0, 0, 1)
			KIT.crystal(glass, base + out * 0.25, dir, l, l * 0.13, vein, a)


func build_atmosphere(builder: Object, holder: Node) -> void:
	super(builder, holder)
	_leat_mist(holder)


## Steam off the leat where the still-house drains into it, and by the bridges.
func _leat_mist(holder: Node) -> void:
	var lx: float = b.z["solasi"]["leat_x"]
	for y in [66.0, 81.0, 100.0, 171.0, 186.0]:
		_p(
			holder,
			"LeatMist_%d" % int(y),
			w3(lx, y, ground(lx + 4.0, y) + 0.2),
			Vector3(2.2, 0.25, 6.0),
			26,
			Color(0.42, 0.48, 0.6, 0.05),
			0.25,
			7.0,
			Vector3(0.12, 0.05, 0.1),
			3.6
		)
