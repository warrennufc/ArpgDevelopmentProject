extends SceneTree
## Builds a hand-laid zone scene from its layout JSON (World & Levels tool).
##
## godot --headless --script res://tools/world/levels/build_zone.gd -- \
##     res://data/world/levels/act3/doirewood.json res://scenes/zones/act3/doirewood.tscn
##
## The layout (paths, clearings, pools, togher planks, packs, landmarks, lights)
## is written by hand; this script turns it into terrain, collision, navigation,
## foliage, props, water, mist, particles, lights and the zone markers described
## in docs/world/levels/README.md. The result is checked in as a fixed level: run
## it again only after editing the JSON, and review the diff. Every random choice
## comes from the layout's seed, so the same JSON always gives the same scene.
##
## A layout may name a "dresser" script (Act 4's city: dress_city.gd). The dresser
## then owns the act's ground colour, set dressing, props and extra atmosphere;
## terrain, collision, navigation, water, lights and markers stay shared here.
##
## A layout may also have a "sea" (Act 1's coast): {"level": h, "polygon": [[x, y]...]}.
## The polygon is open water: blocked like a pool (no walls of its own, the zone
## edge follows the shoreline instead), and the ground falls away under it. The
## dresser draws the sea surface itself.
##
## And a "cliff" (the Wrack Mother's lair): {"height": h, "ramp": m, "polygon": [...]}.
## Off the walk mask the ground inside the polygon stands at h, climbing over the
## first `ramp` metres behind its edge; the dresser hides that slope with rock.

const CHUNK := 40
const TERRAIN_SHADER := "res://assets/shaders/world/zone_terrain.gdshader"
const WATER_SHADER := "res://assets/shaders/world/bog_water.gdshader"
const FOLIAGE_SHADER := "res://assets/shaders/world/foliage.gdshader"
const BARK_SHADER := "res://assets/shaders/world/bark.gdshader"
const CLIMATE_ZONE_SCRIPT := "res://scripts/climate/climate_zone.gd"
const CAMERA_SCRIPT := "res://scripts/camera/isometric_camera.gd"
const LAYER_WORLD := 1
## Where a togher's rail looks for water: a little outside it, in half widths of the deck.
const RAIL_LOOK := 1.3

var z: Dictionary
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var bx0: int
var by0: int
var bx1: int
var by1: int
var gw: int
var gh: int
## Per-vertex fields on the 1 m grid, index = (y - by0) * gw + (x - bx0).
var height := PackedFloat32Array()
var sd_walk := PackedFloat32Array()
var sd_pool := PackedFloat32Array()
var sd_plank := PackedFloat32Array()
var floor_h := PackedFloat32Array()
var road := PackedFloat32Array()
var bog := PackedFloat32Array()
## Signed distance to the sea's shoreline (negative out at sea); 1e9 with no sea.
var sd_sea := PackedFloat32Array()
## Signed distances to the floor under a roof and to the open floor (layouts with
## "underground", Act 2's Barrowdeep); 1e9 where a layout has none.
var sd_under := PackedFloat32Array()
var sd_open := PackedFloat32Array()
## Signed distance to the cliff's foot (negative on the clifftop); 1e9 with no cliff.
var sd_cliff := PackedFloat32Array()
var out_dir: String
var zroot: Node3D
var mats := {}
## Optional act dresser (see the layout's "dresser"); null for the plain wood style.
var dresser: Object = null


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <layout.json> <out.tscn>")
		quit(1)
		return
	var text := FileAccess.get_file_as_string(args[0])
	z = JSON.parse_string(text)
	var out_scene: String = args[1]
	if z.has("dresser"):
		dresser = (load(String(z["dresser"])) as Script).new()
	out_dir = out_scene.get_basename()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	rng.seed = int(z["seed"])
	noise.seed = int(z["seed"])
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	noise2.seed = int(z["seed"]) + 7
	noise2.frequency = 0.16
	var b: Array = z["bounds"]
	bx0 = int(b[0])
	by0 = int(b[1])
	bx1 = int(b[2])
	by1 = int(b[3])
	gw = bx1 - bx0 + 1
	gh = by1 - by0 + 1
	var t0 := Time.get_ticks_msec()
	_compute_fields()
	print("fields: %d ms" % (Time.get_ticks_msec() - t0))
	zroot = Node3D.new()
	zroot.name = String(z["display_name"]).replace(" ", "")
	zroot.set_meta("zone_id", z["id"])
	zroot.set_meta("act", int(z["act"]))
	_build_environment()
	_build_terrain()
	_build_water()
	_build_collision()
	_build_navigation()
	if dresser != null:
		dresser.call("build", self)
	else:
		_build_foliage()
		_build_props()
	_build_lights()
	_build_atmosphere()
	_build_markers()
	_build_climate()
	_own(zroot, zroot)
	var packed := PackedScene.new()
	var err := packed.pack(zroot)
	if err != OK:
		push_error("pack failed %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, out_scene)
	if err == OK:
		_steady_ids(out_scene)
	print("saved %s (%d) in %d ms" % [out_scene, err, Time.get_ticks_msec() - t0])
	zroot.free()
	quit(0 if err == OK else 1)


## Godot gives every node a new random `unique_id` at each save, which rewrote hundreds of
## lines of a zone that had not changed (#346). Each id is made from the node's own path
## here, so the scene's diff shows only what was really edited. Nothing refers to these
## ids: no scene inherits from a zone.
func _steady_ids(scene_path: String) -> void:
	var lines := FileAccess.get_file_as_string(scene_path).split("\n")
	var find_node := RegEx.create_from_string('^\\[node name="([^"]*)"(?:.* parent="([^"]*)")?')
	var find_id := RegEx.create_from_string(" unique_id=-?\\d+")
	var taken := {}
	for i in range(lines.size()):
		var m := find_node.search(lines[i])
		if m == null or find_id.search(lines[i]) == null:
			continue
		var id := steady_id(m.get_string(2).path_join(m.get_string(1)), taken)
		lines[i] = find_id.sub(lines[i], " unique_id=%d" % id)
	var f := FileAccess.open(scene_path, FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()


## A positive 31-bit id from a node's path; a path whose id is taken gets the next free one.
static func steady_id(node_path: String, taken: Dictionary) -> int:
	var id := maxi(hash(node_path) & 0x7fffffff, 1)
	while taken.has(id):
		id = id % 0x7fffffff + 1
	taken[id] = true
	return id


# --- layout maths ---------------------------------------------------------


func idx(x: int, y: int) -> int:
	return (y - by0) * gw + (x - bx0)


## Plan (x, y) at height h to Godot world space.
static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


static func seg_closest(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	## Returns (distance, t) of p to segment ab.
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return Vector2(p.distance_to(a + ab * t), t)


func _compute_fields() -> void:
	var n := gw * gh
	for arr in [
		height, sd_walk, sd_pool, sd_plank, floor_h, road, bog, sd_sea, sd_under, sd_open, sd_cliff
	]:
		arr.resize(n)
	sd_sea.fill(1e9)
	sd_cliff.fill(1e9)
	if z.has("sea"):
		_compute_outline(sd_sea, z["sea"]["polygon"])
	if z.has("cliff"):
		_compute_outline(sd_cliff, z["cliff"]["polygon"])
	var segs := []  # [a, b, ha, hb, wa, wb, main, under]
	for p in z["paths"]:
		var pts: Array = p["points"]
		for i in range(pts.size() - 1):
			var a: Array = pts[i]
			var c: Array = pts[i + 1]
			segs.append(
				[
					Vector2(a[0], a[1]),
					Vector2(c[0], c[1]),
					a[2],
					c[2],
					a[3],
					c[3],
					bool(p["main"]),
					bool(p.get("under", false))
				]
			)
	var circles := []
	for pl in z["pools"]:
		for c in pl["circles"]:
			circles.append(Vector3(c[0], c[1], c[2]))
	for y in range(by0, by1 + 1):
		for x in range(bx0, bx1 + 1):
			var p := Vector2(x, y)
			var best := 1e9
			var under := 1e9
			var open := 1e9
			var wsum := 0.0
			var hsum := 0.0
			var road_v := 0.0
			for s in segs:
				var dt := seg_closest(p, s[0], s[1])
				var r: float = lerpf(s[4], s[5], dt.y) * 0.5
				var score := dt.x - r
				best = minf(best, score)
				if s[7]:
					under = minf(under, score)
				else:
					open = minf(open, score)
				var w := exp(-maxf(score, -r) * 0.6)
				wsum += w
				hsum += w * lerpf(s[2], s[3], dt.y)
				if dt.x < r:
					road_v = maxf(road_v, 1.0 - dt.x / maxf(r, 0.1))
			var bog_v := 0.0
			for cl in z["clearings"]:
				var cc := Vector2(cl["center"][0], cl["center"][1])
				var rr := Vector2(cl["radii"][0], cl["radii"][1])
				var e := Vector2((p.x - cc.x) / rr.x, (p.y - cc.y) / rr.y).length()
				var score := (e - 1.0) * minf(rr.x, rr.y)
				best = minf(best, score)
				if cl.get("under", false):
					under = minf(under, score)
				else:
					open = minf(open, score)
				var w := exp(-maxf(score, -6.0) * 0.6)
				wsum += w
				hsum += w * float(cl["height"])
				if cl["name"] == "black_pools" and e < 1.25:
					bog_v = clampf((1.25 - e) * 3.0, 0.0, 1.0)
			var ps := 1e9
			for c in circles:
				ps = minf(ps, p.distance_to(Vector2(c.x, c.y)) - c.z)
			var pk := 1e9
			for t in z["togher"]:
				var dt := seg_closest(
					p, Vector2(t["from"][0], t["from"][1]), Vector2(t["to"][0], t["to"][1])
				)
				pk = minf(pk, dt.x - float(t["width"]) * 0.5)
			var i := idx(x, y)
			sd_walk[i] = best
			sd_under[i] = under
			sd_open[i] = open
			sd_pool[i] = minf(ps, sd_sea[i])
			sd_plank[i] = pk
			floor_h[i] = hsum / maxf(wsum, 1e-6)
			road[i] = road_v
			bog[i] = bog_v
	# Heights: walkable floor with gentle bumps, raised wooded banks, sunk pools.
	var crag := Vector2.ZERO
	for lm in z["landmarks"]:
		if lm["kind"] == "cave_mouth":
			crag = Vector2(lm["pos"][0], lm["pos"][1])
	for y in range(by0, by1 + 1):
		for x in range(bx0, bx1 + 1):
			var i := idx(x, y)
			var base := floor_h[i]
			var s := sd_walk[i]
			var nv := noise.get_noise_2d(x, y)
			var h := base + nv * 0.18
			if s > 0.0 and z.has("bank"):
				# Flat-ish plots (a city): houses and fields stand on low ground.
				var bk: Dictionary = z["bank"]
				h += minf(float(bk["max"]), smoothstep(0.0, 3.0, s) * float(bk["rise"]) + nv * 0.3)
			elif s > 0.0:
				var rise := smoothstep(0.0, 2.4, s) * 2.6 + clampf((s - 2.4) * 0.12, 0.0, 2.2)
				rise += (nv * 0.5 + 0.5) * 1.6 * smoothstep(1.0, 5.0, s)
				# Mountain shoulders (Act 2): opt-in "ridges" [x, y, height, sigma].
				# A shoulder further than the bank rule looks (22 m) can still hide the
				# floor, so its height is held under the line of sight to the nearest
				# floor toward the camera's view direction (up to 90 m away).
				var ridge := 0.0
				for rg in z.get("ridges", []):
					var dr := Vector2(x, y).distance_to(Vector2(rg[0], rg[1]))
					var sg := float(rg[3])
					ridge += (
						float(rg[2]) * exp(-dr * dr / (2.0 * sg * sg)) * smoothstep(2.0, 10.0, s)
					)
				if ridge > 0.05:
					var far := _view_clearance_far(x, y)
					ridge = minf(ridge, maxf(0.0, (far - 3.0) * 0.6 - 2.0))
					# The camera hangs 40 m back: 28 to 38 m behind the hero its near
					# plane is only 16 m up, and a taller shoulder opens a hole in frame.
					# The frame is 32 m wide, so look from 16 m to either side as well.
					for off in [-16.0, -8.0, 8.0, 16.0]:
						var side := Vector2(x + off * 0.7071, y + off * 0.7071)
						far = minf(far, _view_clearance_far(side.x, side.y))
					if far < 60.0:
						ridge = minf(ridge, maxf(0.0, 12.5 - rise))
				rise += ridge
				if z.has("mounds"):
					rise = _mound_rise(x, y, s, rise)
				if z.has("underground"):
					# Cave rock: a sheer face a stride back from the floor, then flat.
					var cave := smoothstep(1.0, 2.1, s) * (float(z["underground"]["wall"]) + nv)
					rise = lerpf(rise, cave, rock_over(x, y))
				# Banks between the camera and the floor stay low so they never hide
				# the fight; invisible edge walls (not the bank) stop the hero.
				var clear := _view_clearance(x, y)
				h += minf(rise, maxf(0.5, (clear - 1.0) * 0.6))
			if crag != Vector2.ZERO and s > 0.0:
				var dc := Vector2(x, y).distance_to(crag)
				h += 11.0 * exp(-dc * dc / (2.0 * 11.0 * 11.0)) * smoothstep(0.0, 3.0, s)
			if sd_cliff[i] < 0.0 and s > 0.0:
				var cf: Dictionary = z["cliff"]
				var top := float(cf["height"]) + nv * 1.2
				h = lerpf(h, top, smoothstep(0.0, float(cf["ramp"]), -sd_cliff[i]))
			var pv := sd_pool[i]
			if pv < 0.4:
				# "pool_bed" (a height) keeps a long ditch wet where the floor beside it climbs.
				var bed := minf(base - 1.3, float(z.get("pool_bed", 1e9)))
				h = lerpf(h, bed, smoothstep(0.4, -1.1, pv))
			if sd_sea[i] < 0.0:
				# The sea bed shelves away from the shore.
				var lvl := float(z["sea"]["level"])
				h = minf(h, lerpf(h, lvl - 3.0, smoothstep(0.0, 16.0, -sd_sea[i])))
				# No sand bars poking through the surf in 1 m steps.
				h = minf(h, lerpf(lvl + 0.25, lvl - 0.9, smoothstep(0.0, 1.2, -sd_sea[i])))
			height[i] = h


## How far (0..1) a plan point off the floor is solid rock above a cave (layouts
## with "underground"). The ground is split between the open floor and the floor
## under the roof, whichever is nearer; the "open_hill" circle [x, y, r] stays open.
func rock_over(x: float, y: float) -> float:
	if not z.has("underground"):
		return 0.0
	var i := idx(clampi(roundi(x), bx0, bx1), clampi(roundi(y), by0, by1))
	var t := smoothstep(-3.0, 3.0, sd_open[i] - sd_under[i])
	var hill: Array = z["underground"].get("open_hill", [])
	if hill.size() == 3:
		var d := Vector2(x, y).distance_to(Vector2(hill[0], hill[1]))
		t *= smoothstep(float(hill[2]) - 4.0, float(hill[2]) + 4.0, d)
	return t


## Cairns and barrows: opt-in "mounds" [x, y, radius, height], domes heaped over
## whatever runs through them (a passage stays open as a cut).
func _mound_rise(x: int, y: int, s: float, rise: float) -> float:
	for m in z["mounds"]:
		var d := Vector2(x, y).distance_to(Vector2(m[0], m[1])) / float(m[2])
		if d < 1.0:
			return float(m[3]) * sqrt(1.0 - d * d) * smoothstep(0.3, 1.8, s)
	return rise


## Fills `field` with the signed distance to a closed outline, negative inside.
func _compute_outline(field: PackedFloat32Array, outline: Array) -> void:
	var poly := PackedVector2Array()
	for q in outline:
		poly.append(Vector2(q[0], q[1]))
	for y in range(by0, by1 + 1):
		for x in range(bx0, bx1 + 1):
			var p := Vector2(x, y)
			var d := 1e9
			for k in range(poly.size()):
				var dt := seg_closest(p, poly[k], poly[(k + 1) % poly.size()])
				d = minf(d, dt.x)
			field[idx(x, y)] = -d if Geometry2D.is_point_in_polygon(p, poly) else d


func is_floor(x: int, y: int) -> bool:
	if x < bx0 or x > bx1 or y < by0 or y > by1:
		return false
	var i := idx(x, y)
	return sd_walk[i] <= 0.0 and (sd_pool[i] > 0.0 or sd_plank[i] <= 0.0)


func h_at(x: float, y: float) -> float:
	var xi := clampi(int(floor(x)), bx0, bx1 - 1)
	var yi := clampi(int(floor(y)), by0, by1 - 1)
	var fx := clampf(x - xi, 0.0, 1.0)
	var fy := clampf(y - yi, 0.0, 1.0)
	var a := lerpf(height[idx(xi, yi)], height[idx(xi + 1, yi)], fx)
	var c := lerpf(height[idx(xi, yi + 1)], height[idx(xi + 1, yi + 1)], fx)
	return lerpf(a, c, fy)


func lerp_field(arr: PackedFloat32Array, x: float, y: float) -> float:
	var xi := clampi(int(floor(x)), bx0, bx1 - 1)
	var yi := clampi(int(floor(y)), by0, by1 - 1)
	var fx := clampf(x - xi, 0.0, 1.0)
	var fy := clampf(y - yi, 0.0, 1.0)
	var a := lerpf(arr[idx(xi, yi)], arr[idx(xi + 1, yi)], fx)
	var c := lerpf(arr[idx(xi, yi + 1)], arr[idx(xi + 1, yi + 1)], fx)
	return lerpf(a, c, fy)


func field_at(arr: PackedFloat32Array, x: float, y: float) -> float:
	return arr[idx(clampi(roundi(x), bx0, bx1), clampi(roundi(y), by0, by1))]


func pool_water_y(pool: Dictionary) -> float:
	if pool.has("level"):
		return float(pool["level"])  # a sea channel sits at the sea's level
	var s := 0.0
	var c: Array = pool["circles"]
	for cc in c:
		s += field_at(floor_h, cc[0], cc[1])
	return s / c.size() - 0.32


# --- materials ------------------------------------------------------------


func mat(key: String, col: Color, rough := 0.9, emit := Color.BLACK, emit_e := 0.0) -> Material:
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = col
	m.roughness = rough
	m.vertex_color_use_as_albedo = true
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	mats[key] = m
	return m


func leaf_mat(key: String, base_height: float, sway: float) -> Material:
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.resource_name = key
	m.shader = load(FOLIAGE_SHADER) as Shader
	m.set_shader_parameter("base_height", base_height)
	m.set_shader_parameter("sway_strength", sway)
	# The camera-side cutaway finds the hero at the camera's look-at distance.
	m.set_shader_parameter("focus_distance", camera_distance())
	mats[key] = m
	return m


static func camera_distance() -> float:
	## The game camera's distance from the hero (isometric_camera.gd default).
	var rig: Node3D = (load(CAMERA_SCRIPT) as GDScript).new()
	var d: float = rig.get("distance")
	rig.free()
	return d


func bark_mat(key: String, rough: float) -> Material:
	## Trunks and limbs: vertex colour plus the camera-side cutaway above the foot.
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.resource_name = key
	m.shader = load(BARK_SHADER) as Shader
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("focus_distance", camera_distance())
	mats[key] = m
	return m


func save_res(res: Resource, name: String) -> Resource:
	var path := "%s/%s.res" % [out_dir, name]
	var err := ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("save %s failed %d" % [path, err])
	res.take_over_path(path)
	return res


func _own(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_own(c, owner_node)


func add(parent: Node, node: Node, node_name: String) -> Node:
	node.name = node_name
	parent.add_child(node)
	return node


# --- environment, terrain, water ------------------------------------------


func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.18, 0.3)
	sky_mat.sky_horizon_color = Color(0.55, 0.44, 0.5)
	sky_mat.ground_horizon_color = Color(0.3, 0.27, 0.3)
	sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.1)
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.4, 0.44, 0.56)
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_light_affect = 0.2
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.42, 0.42, 0.55)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.4
	env.fog_height = 1.0
	env.fog_height_density = 0.06
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0016
	env.volumetric_fog_albedo = Color(0.62, 0.62, 0.72)
	env.volumetric_fog_emission = Color(0.02, 0.02, 0.035)
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_ambient_inject = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.88
	env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add(zroot, we, "WorldEnvironment")
	var sun := DirectionalLight3D.new()
	# Dusk: the sun is down behind the far wood, a low rose-grey light from the west.
	sun.rotation_degrees = Vector3(-24.0, -78.0, 0.0)
	sun.light_color = Color(0.78, 0.72, 0.8)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.light_volumetric_fog_energy = 0.6
	add(zroot, sun, "DuskLight")
	if dresser != null and dresser.has_method("tune_environment"):
		dresser.call("tune_environment", env, sky_mat, sun)


func _terrain_color(x: int, y: int) -> Color:
	var i := idx(x, y)
	var s := sd_walk[i]
	var n1 := noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2 := noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var moss := Color(0.17, 0.24, 0.1)
	var moss_y := Color(0.34, 0.38, 0.14)
	var litter := Color(0.3, 0.19, 0.11)
	var mud := Color(0.2, 0.15, 0.11)
	var peat := Color(0.09, 0.07, 0.06)
	var sph_red := Color(0.5, 0.16, 0.08)
	var sph_och := Color(0.55, 0.4, 0.12)
	var c := moss.lerp(moss_y, n1 * 0.7)
	if s > 0.0:
		# Banks under the wood: leaf litter, russet bracken, dark moss.
		c = c.lerp(litter, clampf(0.35 + n2 * 0.6, 0.0, 1.0) * smoothstep(0.0, 2.0, s))
	c = c.lerp(mud, road[i] * (0.55 + 0.35 * n2))
	var b := bog[i]
	if b > 0.0:
		var sph := sph_red.lerp(sph_och, n2).lerp(moss_y, clampf(n1 - 0.4, 0.0, 1.0))
		c = c.lerp(sph, b * 0.8 * (1.0 - road[i] * 0.6))
	var wet := 0.15 + 0.35 * b
	var pv := sd_pool[i]
	if pv < 1.6:
		var t := smoothstep(1.6, -0.2, pv)
		c = c.lerp(peat, t)
		wet = maxf(wet, t)
	c.a = wet
	return c


func _build_terrain() -> void:
	var holder := add(zroot, Node3D.new(), "Terrain")
	var shader := load(TERRAIN_SHADER) as Shader
	if dresser != null and dresser.has_method("terrain_shader"):
		shader = dresser.call("terrain_shader")
	var m := ShaderMaterial.new()
	m.shader = shader
	if dresser != null and dresser.has_method("tune_terrain_material"):
		dresser.call("tune_terrain_material", m)
	save_res(m, "terrain_material")
	var cols := PackedColorArray()
	cols.resize(gw * gh)
	var uv2s := PackedVector2Array()
	var dressed := dresser != null and dresser.has_method("terrain_color")
	if dressed:
		uv2s.resize(gw * gh)
	var lined := dressed and dresser.has_method("terrain_custom")
	for y in range(by0, by1 + 1):
		for x in range(bx0, bx1 + 1):
			if dressed:
				cols[idx(x, y)] = dresser.call("terrain_color", self, x, y)
				uv2s[idx(x, y)] = dresser.call("terrain_uv2", self, x, y)
			else:
				cols[idx(x, y)] = _terrain_color(x, y)
	for cy in range(by0, by1, CHUNK):
		for cx in range(bx0, bx1, CHUNK):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			if lined:
				st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
			var xe := mini(cx + CHUNK, bx1)
			var ye := mini(cy + CHUNK, by1)
			for y in range(cy, ye):
				for x in range(cx, xe):
					var quad := [
						Vector2i(x, y),
						Vector2i(x + 1, y),
						Vector2i(x + 1, y + 1),
						Vector2i(x, y + 1)
					]
					# Godot z = -y, so wind the quad to face up.
					for k in [0, 2, 1, 0, 3, 2]:
						var q: Vector2i = quad[k]
						st.set_color(cols[idx(q.x, q.y)])
						st.set_uv(Vector2(q.x, q.y) * 0.25)
						if dressed:
							st.set_uv2(uv2s[idx(q.x, q.y)])
						if lined:
							st.set_custom(0, dresser.call("terrain_custom", q.x, q.y))
						st.add_vertex(w3(q.x, q.y, height[idx(q.x, q.y)]))
			st.index()
			st.generate_normals()
			var mesh := st.commit()
			mesh.surface_set_material(0, m)
			save_res(mesh, "terrain_%d_%d" % [cx, cy])
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			add(holder, mi, "Chunk_%d_%d" % [cx, cy])


func _build_water() -> void:
	var holder := add(zroot, Node3D.new(), "Water")
	var m := ShaderMaterial.new()
	m.shader = load(WATER_SHADER) as Shader
	if dresser != null and dresser.has_method("water_shader"):
		m.shader = dresser.call("water_shader")
	save_res(m, "water_material")
	for pl in z["pools"]:
		var wy := pool_water_y(pl)
		var x0 := 1e9
		var y0 := 1e9
		var x1 := -1e9
		var y1 := -1e9
		for c in pl["circles"]:
			x0 = minf(x0, c[0] - c[2] - 1.5)
			y0 = minf(y0, c[1] - c[2] - 1.5)
			x1 = maxf(x1, c[0] + c[2] + 1.5)
			y1 = maxf(y1, c[1] + c[2] + 1.5)
		# A grid clipped to the pool shape (plus a lip under the banks), 0.5 m cells.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var step := 0.5
		var y := y0
		while y < y1:
			var x := x0
			while x < x1:
				var cx := x + step * 0.5
				var cy := y + step * 0.5
				# A sea channel ("level") is not clipped by height: the banks hide its
				# edge, so the waterline follows the terrain instead of 0.5 m steps.
				# "overlap" runs the water that much further under a bank, so the ground
				# draws the edge and not the cells.
				var lap := float(pl.get("overlap", 0.05))
				var under: bool = h_at(cx, cy) < wy + lap or pl.has("level")
				if field_at(sd_pool, cx, cy) < 0.9 and under:
					var rim := clampf(1.0 + field_at(sd_pool, cx, cy), 0.0, 1.0)
					var col := Color(rim, 0, 0)
					var v := [
						Vector2(x, y),
						Vector2(x + step, y),
						Vector2(x + step, y + step),
						Vector2(x, y + step)
					]
					for k in [0, 2, 1, 0, 3, 2]:
						var q: Vector2 = v[k]
						st.set_color(col)
						st.set_normal(Vector3.UP)
						st.add_vertex(w3(q.x, q.y, wy))
				x += step
			y += step
		st.index()
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, m)
		save_res(mesh, "water_%s" % pl["name"])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add(holder, mi, "Pool_%s" % pl["name"])


# --- collision and navigation ---------------------------------------------


func _build_collision() -> void:
	var holder := add(zroot, Node3D.new(), "Collision")
	# Ground: one height map over the whole zone. The wooded banks rise too
	# steeply to climb, so they are the zone's walls.
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	add(holder, body, "Ground")
	var hm := HeightMapShape3D.new()
	hm.map_width = gw
	hm.map_depth = gh
	var data := PackedFloat32Array()
	data.resize(gw * gh)
	for r in range(gh):
		var y := by1 - r
		for c in range(gw):
			data[r * gw + c] = height[idx(bx0 + c, y)]
	hm.map_data = data
	save_res(hm, "ground_heightmap")
	var cs := CollisionShape3D.new()
	cs.shape = hm
	add(body, cs, "HeightMap")
	body.position = Vector3(bx0 + (gw - 1) * 0.5, 0.0, -(by0 + (gh - 1) * 0.5))
	# Black pools: invisible walls round each pool, open where togher planks cross.
	var walls := StaticBody3D.new()
	walls.collision_layer = LAYER_WORLD
	walls.collision_mask = 0
	add(holder, walls, "PoolWalls")
	var faces := PackedVector3Array()
	for pl in z["pools"]:
		for c in pl["circles"]:
			# Short pieces: one left out for a togher must not open a gap a hero fits through.
			var segs := maxi(28, ceili(TAU * float(c[2]) / 0.5))
			for k in range(segs):
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var p0 := Vector2(c[0] + cos(a0) * c[2], c[1] + sin(a0) * c[2])
				var p1 := Vector2(c[0] + cos(a1) * c[2], c[1] + sin(a1) * c[2])
				var mid := (p0 + p1) * 0.5
				if _in_other_pool(mid, c):
					continue  # the water runs on here
				if _plank_dist(mid) < 0.3:
					continue  # a togher crosses here
				if field_at(sd_walk, mid.x, mid.y) > 1.5:
					continue  # deep in the wood already
				_rim_wall(faces, p0, p1, h_at(p0.x, p0.y), h_at(p1.x, p1.y))
	# Zone edge: walls along the walk mask's outline (marching squares on the
	# signed distance), so the edge is smooth and never depends on bank height.
	for y in range(by0, by1):
		for x in range(bx0, bx1):
			# With a sea, the shoreline is part of the zone edge.
			var v := [
				maxf(sd_walk[idx(x, y)], -sd_sea[idx(x, y)]),
				maxf(sd_walk[idx(x + 1, y)], -sd_sea[idx(x + 1, y)]),
				maxf(sd_walk[idx(x + 1, y + 1)], -sd_sea[idx(x + 1, y + 1)]),
				maxf(sd_walk[idx(x, y + 1)], -sd_sea[idx(x, y + 1)])
			]
			var pc := [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]
			var cuts := []
			var land := -1e9  # the highest floor in this square
			for e in range(4):
				if v[e] <= 0.0:
					land = maxf(land, h_at(pc[e].x, pc[e].y))
				var a: float = v[e]
				var b: float = v[(e + 1) % 4]
				if (a <= 0.0) != (b <= 0.0):
					var t := a / (a - b)
					cuts.append((pc[e] as Vector2).lerp(pc[(e + 1) % 4], t))
			if cuts.size() >= 2:
				for k in range(0, cuts.size() - 1, 2):
					var lo := (
						minf(h_at(cuts[k].x, cuts[k].y), h_at(cuts[k + 1].x, cuts[k + 1].y)) - 1.0
					)
					# Over a cliff the ground falls metres in this one square: hold him by the
					# floor he stands on, not by the foot of the drop.
					_edge_wall(faces, cuts[k], cuts[k + 1], lo, maxf(lo + 5.0, land + 4.0))
	# Side rails along every togher where it runs over water.
	for t in z["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var b := Vector2(t["to"][0], t["to"][1])
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x) * (float(t["width"]) * 0.5 + 0.05)
		var ends := togher_ends(t)
		var n := int(a.distance_to(b) / 0.5)
		for k in range(n):
			var y0 := lerpf(ends.x, ends.y, float(k) / n)
			var y1 := lerpf(ends.x, ends.y, float(k + 1) / n)
			var q0 := a.lerp(b, float(k) / n)
			var q1 := a.lerp(b, float(k + 1) / n)
			var m := (q0 + q1) * 0.5
			for out in [side, -side]:
				# Water beside this board, by the navmesh's own measure: a rail over the bank
				# would stop a hero whose path steps on from the side.
				if field_at(sd_pool, m.x + out.x * RAIL_LOOK, m.y + out.y * RAIL_LOOK) < 0.3:
					_rim_wall(faces, q0 + out, q1 + out, y0, y1)
		_togher_body(holder, t)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	save_res(shape, "pool_walls")
	var wcs := CollisionShape3D.new()
	wcs.shape = shape
	add(walls, wcs, "Walls")


## An invisible wall by the water, from below the ground there to over the hero's head.
## Measured from that ground: a zone's floor may lie far above or below zero.
func _rim_wall(faces: PackedVector3Array, p0: Vector2, p1: Vector2, y0: float, y1: float) -> void:
	_wall_quad(faces, p0, p1, minf(y0, y1) - 2.0, maxf(y0, y1) + 2.5)


## A piece of the zone's edge, left open where a togher's planks cross it: a bridge runs
## out over the lip of a gorge or a shore, which is the edge of the ground.
func _edge_wall(faces: PackedVector3Array, p0: Vector2, p1: Vector2, lo: float, hi: float) -> void:
	var near := _plank_dist((p0 + p1) * 0.5) < p0.distance_to(p1)
	var n := maxi(1, ceili(p0.distance_to(p1) / 0.2)) if near else 1
	for k in range(n):
		var q0 := p0.lerp(p1, float(k) / n)
		var q1 := p0.lerp(p1, float(k + 1) / n)
		if not _on_planks((q0 + q1) * 0.5):
			_wall_quad(faces, q0, q1, lo, hi)


## True well inside a togher's planks. Not at their sides or past their ends, where the
## edge of the ground may run along the deck and still has to hold him.
func _on_planks(p: Vector2) -> bool:
	for t in z["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var b := Vector2(t["to"][0], t["to"][1])
		var along := (p - a).dot((b - a).normalized())
		var aside := absf((p - a).cross((b - a).normalized()))
		if along > 0.0 and along < a.distance_to(b) and aside < float(t["width"]) * 0.5 - 0.1:
			return true
	return false


## True where a spot on the rim of circle `own` lies inside another circle of water. Asked
## of the circles themselves: the 1 m field is too coarse and left holes in the rim.
func _in_other_pool(p: Vector2, own: Array) -> bool:
	for pl in z["pools"]:
		for c in pl["circles"]:
			if c != own and p.distance_to(Vector2(c[0], c[1])) < float(c[2]) - 0.1:
				return true
	return false


func _plank_dist(p: Vector2) -> float:
	var best := 1e9
	for t in z["togher"]:
		var dt := seg_closest(
			p, Vector2(t["from"][0], t["from"][1]), Vector2(t["to"][0], t["to"][1])
		)
		best = minf(best, dt.x - float(t["width"]) * 0.5)
	return best


func _wall_quad(faces: PackedVector3Array, p0: Vector2, p1: Vector2, lo: float, hi: float) -> void:
	var a := w3(p0.x, p0.y, lo)
	var b := w3(p1.x, p1.y, lo)
	var c := w3(p1.x, p1.y, hi)
	var d := w3(p0.x, p0.y, hi)
	faces.append_array([a, b, c, a, c, d])


func togher_y(t: Dictionary) -> float:
	var a: Array = t["from"]
	var b: Array = t["to"]
	return maxf(field_at(floor_h, a[0], a[1]), field_at(floor_h, b[0], b[1])) + 0.06


## Deck heights at the "from" and "to" ends. Flat at togher_y unless the layout
## sets "slope": true (a crossing between banks of different height, such as
## Act 1's fallen mast); then each end meets its own bank.
func togher_ends(t: Dictionary) -> Vector2:
	if not t.get("slope", false):
		var y := togher_y(t)
		return Vector2(y, y)
	var a: Array = t["from"]
	var b: Array = t["to"]
	return Vector2(h_at(a[0], a[1]), h_at(b[0], b[1])) + Vector2(0.06, 0.06)


func _togher_body(holder: Node, t: Dictionary) -> void:
	var a := Vector2(t["from"][0], t["from"][1])
	var b := Vector2(t["to"][0], t["to"][1])
	var ends := togher_ends(t)
	var y := (ends.x + ends.y) * 0.5
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	add(holder, body, "Togher_%s" % t["name"])
	var box := BoxShape3D.new()
	box.size = Vector3(float(t["width"]) + 0.1, 0.3, a.distance_to(b))
	var cs := CollisionShape3D.new()
	cs.shape = box
	add(body, cs, "Deck")
	var mid := (a + b) * 0.5
	var pitch := atan2(ends.y - ends.x, a.distance_to(b))
	box.size.z = Vector2(a.distance_to(b), ends.y - ends.x).length()
	var basis := Basis(Vector3.UP, atan2(-(b - a).x, (b - a).y)) * Basis(Vector3.RIGHT, pitch)
	body.transform = Transform3D(basis, w3(mid.x, mid.y, y - 0.15))


func _build_navigation() -> void:
	var nav := NavigationMesh.new()
	nav.cell_size = 0.25
	# Must match the navigation map's default cell size and height (0.25), or
	# the region silently never joins the map.
	nav.cell_height = 0.25
	nav.agent_radius = 0.5
	nav.agent_height = 1.8
	nav.agent_max_climb = 0.25
	nav.agent_max_slope = 40.0
	nav.region_min_size = 4.0
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var src := NavigationMeshSourceGeometryData3D.new()
	var faces := PackedVector3Array()
	# Only floor goes in, sampled every 0.5 m from the smooth signed distances,
	# so the navmesh follows the walk mask (even the 2.6 m plashing gap) and
	# pools, banks and the wood stay off it.
	var q := 0.5
	var yq := float(by0)
	while yq < by1:
		var xq := float(bx0)
		while xq < bx1:
			var cx := xq + q * 0.5
			var cy := yq + q * 0.5
			var in_floor := lerp_field(sd_walk, cx, cy) <= 0.05
			var in_pool := lerp_field(sd_pool, cx, cy) <= 0.3
			if in_floor and not in_pool and not _blocked(cx, cy):
				var a := w3(xq, yq, h_at(xq, yq))
				var b := w3(xq + q, yq, h_at(xq + q, yq))
				var c := w3(xq + q, yq + q, h_at(xq + q, yq + q))
				var d := w3(xq, yq + q, h_at(xq, yq + q))
				faces.append_array([a, c, b, a, d, c])
			xq += q
		yq += q
	for t in z["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var b := Vector2(t["to"][0], t["to"][1])
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x) * float(t["width"]) * 0.5
		var ends := togher_ends(t)
		var p0 := w3(a.x + side.x, a.y + side.y, ends.x)
		var p1 := w3(b.x + side.x, b.y + side.y, ends.y)
		var p2 := w3(b.x - side.x, b.y - side.y, ends.y)
		var p3 := w3(a.x - side.x, a.y - side.y, ends.x)
		faces.append_array([p0, p2, p1, p0, p3, p2])
		faces.append_array([p0, p1, p2, p0, p2, p3])
	src.add_faces(faces, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nav, src)
	print("navmesh polygons: %d" % nav.get_polygon_count())
	save_res(nav, "navmesh")
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav
	add(zroot, region, "NavigationRegion3D")


## True where a landmark with a "block" radius, or a layout "obstacles" entry
## [x, y, r], stands on the floor (market cross, well, cart, crater crystals):
## the navmesh leaves a hole there so mobs path round it. "keep_off" does the same with
## nothing standing there: a sharp corner of the edge wall that paths cut too close.
func _blocked(x: float, y: float) -> bool:
	for lm in z["landmarks"]:
		if lm.has("block"):
			var r := float(lm["block"]) + 0.25
			if Vector2(x, y).distance_squared_to(Vector2(lm["pos"][0], lm["pos"][1])) < r * r:
				return true
	for o in z.get("obstacles", []) + z.get("keep_off", []):
		var r := float(o[2]) + 0.25
		if Vector2(x, y).distance_squared_to(Vector2(o[0], o[1])) < r * r:
			return true
	var town: Dictionary = z.get("town", {})
	for f in town.get("folk", []) + town.get("services", []):
		# A pitch still waiting for its keeper has nobody standing on it.
		if not f.get("open", true) or f.get("service", "") == "stash":
			continue
		if Vector2(x, y).distance_squared_to(Vector2(f["pos"][0], f["pos"][1])) < 0.36:
			return true
	return false


# --- foliage ---------------------------------------------------------------


func _tube(
	st: SurfaceTool, pts: Array, radii: Array, col_a: Color, col_b: Color, sides := 6
) -> void:
	## A tapered tube along pts (Vector3), vertex colours blend a -> b.
	var rings := []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var fwd: Vector3
		if i < pts.size() - 1:
			fwd = (pts[i + 1] - p).normalized()
		else:
			fwd = (p - pts[i - 1]).normalized()
		var up := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var s1 := fwd.cross(up).normalized()
		var s2 := fwd.cross(s1).normalized()
		var ring := []
		for k in range(sides):
			var a := TAU * k / sides
			ring.append(p + (s1 * cos(a) + s2 * sin(a)) * float(radii[i]))
		rings.append(ring)
	for i in range(rings.size() - 1):
		var ca := col_a.lerp(col_b, float(i) / (rings.size() - 1))
		var cb := col_a.lerp(col_b, float(i + 1) / (rings.size() - 1))
		for k in range(sides):
			var k2 := (k + 1) % sides
			var v := [rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]]
			var cc := [ca, ca, cb, cb]
			for j in [0, 2, 1, 0, 3, 2]:
				st.set_color(cc[j])
				st.add_vertex(v[j])


func _blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, jitter: float, subdiv := 1) -> void:
	## A lumpy low-poly blob (leaf clump, bush, boulder).
	var sphere := SphereMesh.new()
	sphere.radial_segments = 7 + subdiv * 3
	sphere.rings = 4 + subdiv * 2
	sphere.radius = 1.0
	sphere.height = 2.0
	var arr := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var moved := PackedVector3Array()
	for v in verts:
		var k := (
			1.0 + (noise2.get_noise_3d(v.x * 3.0 + c.x, v.y * 3.0 + c.y, v.z * 3.0 + c.z)) * jitter
		)
		moved.append(c + Vector3(v.x * r.x, v.y * r.y, v.z * r.z) * k)
	var base_shade := 0.9 + 0.2 * rng.randf()
	for i in range(ids.size()):
		var v := moved[ids[i]]
		var lift := clampf((v.y - c.y) / maxf(r.y, 0.01) * 0.5 + 0.5, 0.0, 1.0)
		var shade := (
			base_shade
			* (0.85 + 0.3 * (noise2.get_noise_3d(v.x * 4.0, v.y * 4.0, v.z * 4.0) * 0.5 + 0.5))
		)
		st.set_color(col * Color(shade, shade, shade) * (0.55 + 0.5 * lift))
		st.add_vertex(v)


func _finish(st: SurfaceTool, m: Material, name: String) -> Mesh:
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return save_res(mesh, name)


func _oak_mesh(seed_i: int, tall: float, leaf: Color) -> Mesh:
	## A crooked Atlantic sessile oak: short leaning trunk, wide low limbs,
	## clumped russet-olive crown. Built at the origin, base at y = 0.
	rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lv := SurfaceTool.new()
	lv.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark_a := Color(0.16, 0.17, 0.1)  # mossy base
	var bark_b := Color(0.27, 0.25, 0.22)
	var lean := Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
	var trunk := []
	var radii := []
	var n := 5
	for i in range(n):
		var t := float(i) / (n - 1)
		var wob := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		trunk.append(Vector3(0, t * tall * 0.5, 0) + lean * t + wob * t)
		radii.append(lerpf(0.42, 0.2, t) * (tall / 9.0) + 0.05)
	_tube(st, trunk, radii, bark_a, bark_b, 7)
	# Root flare.
	_blob(st, Vector3(0, 0.15, 0), Vector3(0.75, 0.35, 0.75) * (tall / 9.0), bark_a, 0.3, 0)
	var top: Vector3 = trunk[n - 1]
	var limbs := rng.randi_range(3, 5)
	for li in range(limbs):
		var ang := TAU * li / limbs + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(ang), 0, sin(ang))
		var start: Vector3 = trunk[rng.randi_range(2, n - 1)]
		var reach := tall * rng.randf_range(0.28, 0.42)
		var mid := start + out * reach * 0.5 + Vector3.UP * reach * 0.35
		var end := start + out * reach + Vector3.UP * reach * rng.randf_range(0.25, 0.6)
		_tube(st, [start, mid, end], [0.16 * tall / 9.0 + 0.03, 0.1, 0.05], bark_b, bark_b, 5)
		var clumps := rng.randi_range(2, 3)
		for k in range(clumps):
			var cpos := (
				end.lerp(mid, k * 0.4)
				+ Vector3(
					rng.randf_range(-0.6, 0.6),
					rng.randf_range(0.2, 0.9),
					rng.randf_range(-0.6, 0.6)
				)
			)
			var rr := tall * rng.randf_range(0.13, 0.19)
			var lc := leaf.lerp(Color(0.26, 0.13, 0.06), rng.randf_range(0.0, 0.5))
			_blob(lv, cpos, Vector3(rr * 1.2, rr * 0.75, rr * 1.2), lc, 0.45)
	_blob(
		lv,
		top + Vector3(0, tall * 0.18, 0),
		Vector3(tall * 0.22, tall * 0.15, tall * 0.22),
		leaf,
		0.45
	)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, bark_mat("oak_bark", 0.92))
	lv.index()
	lv.generate_normals()
	lv.commit(mesh)
	mesh.surface_set_material(1, leaf_mat("oak_leaves", tall * 0.35, 0.025))
	return save_res(mesh, "mesh_oak_%d" % seed_i)


func _snag_mesh(seed_i: int, tall: float) -> Mesh:
	## A bleached, barkless tree the bog drowned: leaning, a few bare limbs.
	rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bone := Color(0.55, 0.52, 0.5)
	var dark := Color(0.2, 0.18, 0.16)
	var lean := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
	var pts := []
	var rad := []
	for i in range(5):
		var t := i / 4.0
		pts.append(Vector3(0, t * tall, 0) + lean * t * t)
		rad.append(lerpf(0.22, 0.05, t))
	_tube(st, pts, rad, dark, bone, 6)
	for li in range(rng.randi_range(2, 4)):
		var s: Vector3 = pts[rng.randi_range(2, 3)]
		var ang := rng.randf() * TAU
		var e := s + Vector3(cos(ang), 0.9, sin(ang)) * tall * rng.randf_range(0.2, 0.35)
		var m := s.lerp(e, 0.5) + Vector3(0, 0.3, 0)
		_tube(st, [s, m, e], [0.07, 0.045, 0.02], bone, bone, 4)
	return _finish(st, bark_mat("snag_bark", 0.8), "mesh_snag_%d" % seed_i)


func _bush_mesh(
	name: String, col: Color, size: Vector3, lumps: int, seed_i: int, rough := 0.85
) -> Mesh:
	rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(lumps):
		var c := Vector3(
			rng.randf_range(-0.5, 0.5) * size.x,
			size.y * rng.randf_range(0.35, 0.6),
			rng.randf_range(-0.5, 0.5) * size.z
		)
		var r := size * rng.randf_range(0.35, 0.55)
		_blob(st, c, r, col.lerp(col * 1.3, rng.randf()), 0.5, 1)
	var m := mat(name, Color.WHITE, rough)
	if name in ["holly", "scrub"]:
		m = leaf_mat("leaves_%s" % name, 0.4, 0.04)
	return _finish(st, m, "mesh_%s" % name)


func _blades_mesh(
	name: String, col_a: Color, col_b: Color, count: int, tall: float, spread: float, seed_i: int
) -> Mesh:
	## Rushes, moor-grass and bracken: a tuft of thin bent blades.
	rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(count):
		var a := rng.randf() * TAU
		var r := rng.randf() * spread
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var bend := Vector3(cos(a), 0, sin(a)) * tall * rng.randf_range(0.15, 0.5)
		var h := tall * rng.randf_range(0.6, 1.1)
		var w := 0.03 + 0.03 * rng.randf()
		var side := Vector3(-sin(a), 0, cos(a)) * w
		var tip := base + bend + Vector3.UP * h
		var midp := base + bend * 0.3 + Vector3.UP * h * 0.6
		var c2 := col_a.lerp(col_b, rng.randf())
		for tri in [[base - side, base + side, midp], [midp - side * 0.6, midp + side * 0.6, tip]]:
			for v in tri:
				var t: float = clampf((v.y) / maxf(h, 0.01), 0.0, 1.0)
				st.set_color(c2 * (0.55 + 0.6 * t))
				st.add_vertex(v)
			for v in [tri[0], tri[2], tri[1]]:
				var t2: float = clampf((v.y) / maxf(h, 0.01), 0.0, 1.0)
				st.set_color(c2 * (0.55 + 0.6 * t2))
				st.add_vertex(v)
	var m := mat(name, Color.WHITE, 0.9)
	(m as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return _finish(st, m, "mesh_%s" % name)


func _scatter(holder: Node, name: String, mesh: Mesh, xforms: Array, shadows := true) -> void:
	## One MultiMesh per 40 m chunk so the camera culls what it cannot see. A dresser
	## may ask for smaller ones (a chunk is drawn whole if any of it is in view).
	var by_chunk := {}
	var side := float(CHUNK)
	if dresser != null and dresser.has_method("chunk_size"):
		side = float(dresser.call("chunk_size", mesh, xforms.size()))
	for t in xforms:
		var tr: Transform3D = t
		var key := Vector2i(int(tr.origin.x / side), int(-tr.origin.z / side))
		if not by_chunk.has(key):
			by_chunk[key] = []
		by_chunk[key].append(tr)
	for key in by_chunk:
		var list: Array = by_chunk[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in range(list.size()):
			mm.set_instance_transform(i, list[i])
		# Kept inside the scene file: one .res per chunk would be hundreds of files.
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add(holder, mmi, "%s_%d_%d" % [name, key.x, key.y])


func _view_clearance(x: float, y: float) -> float:
	## Metres from (x, y) toward the camera's view direction (the camera sits to
	## the south-east and looks north-west) before reaching walkable ground. A
	## tree taller than ~0.7 x this hides the floor behind it.
	var d := 0.0
	while d < 22.0:
		var px := x - d * 0.7071
		var py := y + d * 0.7071
		if field_at(sd_walk, px, py) <= 0.0:
			return d
		d += 1.0
	return 99.0


func _view_clearance_far(x: float, y: float) -> float:
	## Like _view_clearance, but looks up to 90 m (for mountain shoulders).
	var d := 0.0
	while d < 90.0:
		if field_at(sd_walk, x - d * 0.7071, y + d * 0.7071) <= 0.0:
			return d
		d += 1.0
	return 999.0


func _ground_xf(x: float, y: float, s: float, yaw: float, sink := 0.05) -> Transform3D:
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s))
	return Transform3D(b, w3(x, y, h_at(x, y) - sink))


func _build_foliage() -> void:
	var holder := add(zroot, Node3D.new(), "Foliage")
	var oaks := [
		_oak_mesh(11, 10.0, Color(0.17, 0.18, 0.08)),
		_oak_mesh(12, 8.5, Color(0.27, 0.15, 0.07)),
		_oak_mesh(13, 11.5, Color(0.14, 0.16, 0.08)),
		_oak_mesh(14, 6.5, Color(0.24, 0.16, 0.08)),
	]
	var holly := _bush_mesh("holly", Color(0.07, 0.12, 0.08), Vector3(2.2, 2.6, 2.2), 5, 21, 0.55)
	var scrub := _bush_mesh("scrub", Color(0.13, 0.09, 0.06), Vector3(1.6, 0.9, 1.6), 5, 22)
	var boulder := _bush_mesh(
		"boulder", Color(0.13, 0.16, 0.1), Vector3(1.4, 0.8, 1.2), 2, 23, 0.95
	)
	var bracken := _blades_mesh(
		"bracken", Color(0.45, 0.22, 0.09), Color(0.32, 0.17, 0.08), 22, 0.9, 0.5, 24
	)
	var rushes := _blades_mesh(
		"rushes", Color(0.24, 0.27, 0.13), Color(0.4, 0.36, 0.2), 26, 1.0, 0.25, 25
	)
	var moorgrass := _blades_mesh(
		"moorgrass", Color(0.5, 0.42, 0.25), Color(0.36, 0.3, 0.2), 30, 0.55, 0.35, 26
	)
	var snags := [_snag_mesh(31, 7.0), _snag_mesh(32, 9.0), _snag_mesh(33, 5.5)]
	var stump := _bush_mesh("bog_oak", Color(0.06, 0.05, 0.05), Vector3(0.9, 0.7, 0.9), 2, 27, 0.6)
	var mossgrass := _blades_mesh(
		"mossgrass", Color(0.2, 0.26, 0.1), Color(0.38, 0.36, 0.16), 24, 0.32, 0.3, 28
	)
	var moss_x := []
	var tall_x := [[], [], [], []]
	var holly_x := []
	var scrub_x := []
	var boulder_x := []
	var bracken_x := []
	var rush_x := []
	var moor_x := []
	var snag_x := [[], [], []]
	var stump_x := []
	rng.seed = int(z["seed"]) + 100
	var exit_at := Vector2(z["markers"]["exit"][0], z["markers"]["exit"][1])
	# Wood: jittered 3.4 m grid over the banks within sight of the floor.
	var step := 2.9
	var yy := by0 + 1.0
	while yy < by1 - 1:
		var xx := bx0 + 1.0
		while xx < bx1 - 1:
			var x := xx + rng.randf_range(-1.2, 1.2)
			var y := yy + rng.randf_range(-1.2, 1.2)
			xx += step
			var s := field_at(sd_walk, x, y)
			if s < 1.0 or s > 24.0:
				continue
			if field_at(sd_pool, x, y) < 0.5:
				continue
			# A tree of height H hides ground up to H / tan(35.26) = 1.41 H behind it,
			# and its crown reaches ~4 m to each side, so test a band, not a line.
			var clear := 99.0
			for off in [-4.0, -2.0, 0.0, 2.0, 4.0]:
				clear = minf(clear, _view_clearance(x + off * 0.7071, y + off * 0.7071))
			var yaw := rng.randf() * TAU
			var allowed := (clear - 2.5) * 0.65
			# The road runs on past the exit, but the walk mask stops there, so the
			# rule above can't see it: keep the ground round the exit to low scrub.
			if Vector2(x, y).distance_to(exit_at) < 17.0:
				allowed = minf(allowed, 2.5)
			if allowed > 7.5 and s > 4.5:
				var k := rng.randi_range(0, 2)
				var sc := rng.randf_range(0.85, 1.15)
				tall_x[k].append(_ground_xf(x, y, sc, yaw, 0.3))
			elif allowed > 5.0 and s > 3.0:
				tall_x[3].append(_ground_xf(x, y, rng.randf_range(0.8, 1.05), yaw, 0.3))
			elif s > 1.4 and allowed > 1.0 and rng.randf() < 0.8:
				if allowed > 2.8 and rng.randf() < 0.5:
					holly_x.append(_ground_xf(x, y, rng.randf_range(0.7, 1.1), yaw))
				else:
					scrub_x.append(_ground_xf(x, y, rng.randf_range(0.8, 1.3), yaw))
			# Undergrowth under everything.
			for k2 in range(3):
				var ux := x + rng.randf_range(-1.7, 1.7)
				var uy := y + rng.randf_range(-1.7, 1.7)
				if field_at(sd_walk, ux, uy) > 0.3:
					bracken_x.append(
						_ground_xf(ux, uy, rng.randf_range(0.8, 1.4), rng.randf() * TAU)
					)
			if rng.randf() < 0.12:
				boulder_x.append(_ground_xf(x, y, rng.randf_range(0.6, 1.4), yaw, 0.25))
		yy += step
	# Floor edges: tufts and the odd mossy boulder where ground meets bank.
	for y in range(by0, by1, 1):
		for x in range(bx0, bx1, 1):
			var i := idx(x, y)
			var s := sd_walk[i]
			var pv := sd_pool[i]
			var jx := x + rng.randf_range(0, 1)
			var jy := y + rng.randf_range(0, 1)
			if (
				pv > -0.6
				and pv < 1.2
				and s < 3.0
				and field_at(sd_plank, jx, jy) > 0.4
				and rng.randf() < 0.75
			):
				rush_x.append(_ground_xf(jx, jy, rng.randf_range(0.7, 1.3), rng.randf() * TAU))
			elif bog[i] > 0.2 and s < 0.0 and pv > 1.2 and road[i] < 0.3 and rng.randf() < 0.22:
				moor_x.append(_ground_xf(jx, jy, rng.randf_range(0.7, 1.3), rng.randf() * TAU))
			elif s > -0.8 and s < 0.8 and road[i] < 0.2 and rng.randf() < 0.25:
				bracken_x.append(_ground_xf(jx, jy, rng.randf_range(0.6, 1.0), rng.randf() * TAU))
			if s > -0.5 and s < 1.0 and rng.randf() < 0.025:
				boulder_x.append(
					_ground_xf(jx, jy, rng.randf_range(0.4, 0.9), rng.randf() * TAU, 0.2)
				)
	# Open floor off the trodden road: drifts of low grass, fern and stones, so a
	# clearing reads as ground and not as one flat colour. Nothing here is over
	# knee height or collides, so it never hides or blocks the fight.
	for y in range(by0, by1):
		for x in range(bx0, bx1):
			var i := idx(x, y)
			if sd_walk[i] > -0.6 or sd_pool[i] < 1.0 or road[i] > 0.35 or bog[i] > 0.2:
				continue
			var drift := noise2.get_noise_2d(x * 0.7 + 90.0, y * 0.7) * 0.5 + 0.5
			for k in range(3):
				var fx := x + rng.randf()
				var fy := y + rng.randf()
				if rng.randf() < smoothstep(0.42, 0.72, drift) * 0.85:
					moss_x.append(_ground_xf(fx, fy, rng.randf_range(0.7, 1.5), rng.randf() * TAU))
			if drift > 0.5 and rng.randf() < 0.05:
				bracken_x.append(_ground_xf(x, y, rng.randf_range(0.45, 0.7), rng.randf() * TAU))
			if rng.randf() < 0.012:
				boulder_x.append(
					_ground_xf(x, y, rng.randf_range(0.12, 0.3), rng.randf() * TAU, 0.05)
				)
	# The bog: drowned snags on island edges and in pools, bog oak in the water.
	for k in range(46):
		var cl := _clearing("black_pools")
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var x: float = cl["center"][0] + cos(a) * r * (cl["radii"][0] + 6.0)
		var y: float = cl["center"][1] + sin(a) * r * (cl["radii"][1] + 6.0)
		if (
			field_at(sd_plank, x, y) < 1.5
			or (
				field_at(sd_walk, x, y) < -1.0
				and field_at(sd_pool, x, y) > 1.0
				and rng.randf() < 0.7
			)
		):
			continue
		if _near_marker(x, y, 4.0):
			continue
		if field_at(sd_pool, x, y) < -0.8 and rng.randf() < 0.55:
			stump_x.append(_ground_xf(x, y, rng.randf_range(0.6, 1.3), rng.randf() * TAU, 0.0))
			continue
		var clear := _view_clearance(x, y)
		var kk := 2 if clear < 6.0 else rng.randi_range(0, 2)
		snag_x[kk].append(_ground_xf(x, y, rng.randf_range(0.8, 1.15), rng.randf() * TAU, 0.3))
	for k in range(4):
		_scatter(holder, "Oak%d" % k, oaks[k], tall_x[k])
	_scatter(holder, "Holly", holly, holly_x)
	_scatter(holder, "Scrub", scrub, scrub_x)
	_scatter(holder, "Boulder", boulder, boulder_x)
	_scatter(holder, "Bracken", bracken, bracken_x, false)
	_scatter(holder, "Rushes", rushes, rush_x, false)
	_scatter(holder, "MoorGrass", moorgrass, moor_x, false)
	_scatter(holder, "MossGrass", mossgrass, moss_x, false)
	for k in range(3):
		_scatter(holder, "Snag%d" % k, snags[k], snag_x[k])
	_scatter(holder, "BogOak", stump, stump_x)
	var total := holly_x.size() + scrub_x.size() + bracken_x.size() + rush_x.size() + moor_x.size()
	for k in range(4):
		total += tall_x[k].size()
	print(
		(
			"foliage instances: %d (oaks %d)"
			% [total, tall_x[0].size() + tall_x[1].size() + tall_x[2].size() + tall_x[3].size()]
		)
	)


func _clearing(name: String) -> Dictionary:
	for cl in z["clearings"]:
		if cl["name"] == name:
			return cl
	return {}


func _near_marker(x: float, y: float, r: float) -> bool:
	for p in z["packs"]:
		if Vector2(x, y).distance_to(Vector2(p["pos"][0], p["pos"][1])) < r:
			return true
	return false


# --- props and landmarks ----------------------------------------------------


func _prop_body(
	parent: Node,
	name: String,
	mesh: Mesh,
	xf: Transform3D,
	shape: Shape3D = null,
	shape_xf := Transform3D.IDENTITY
) -> Node3D:
	var n := Node3D.new()
	if shape != null:
		var body := StaticBody3D.new()
		body.collision_layer = LAYER_WORLD
		body.collision_mask = 0
		n = body
	n.transform = xf
	add(parent, n, name)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add(n, mi, "Mesh")
	if shape != null:
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = shape_xf
		add(n, cs, "Shape")
	return n


func _cyl(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c


func _build_props() -> void:
	var holder := add(zroot, Node3D.new(), "Props")
	rng.seed = int(z["seed"]) + 200
	var stone := mat("stone", Color.WHITE, 0.9)
	var wood := mat("wood", Color.WHITE, 0.85)
	for lm in z["landmarks"]:
		var x: float = lm["pos"][0]
		var y: float = lm["pos"][1]
		var gy := h_at(x, y)
		var kind: String = lm["kind"]
		if dresser != null and dresser.has_method("build_landmark"):
			if dresser.call("build_landmark", self, holder, lm):
				continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shape: Shape3D = null
		var shape_xf := Transform3D.IDENTITY
		match kind:
			"cave_mouth":
				# Dark crag lips framing the opening; the crag itself is terrain.
				for k in range(7):
					var a := PI * (0.15 + 0.7 * k / 6.0)
					_blob(
						st,
						Vector3(cos(a) * 6.0, 1.5 + sin(a) * 3.0, -sin(a) * 2.5 - 1.0),
						Vector3(2.6, 2.4, 2.2),
						Color(0.15, 0.15, 0.16),
						0.35,
						1
					)
				_blob(
					st,
					Vector3(0, 1.4, -2.6),
					Vector3(4.0, 2.6, 1.0),
					Color(0.01, 0.01, 0.012),
					0.15,
					1
				)
			"cairn":
				for k in range(14):
					var a := rng.randf() * TAU
					var r := rng.randf() * 0.7
					_blob(
						st,
						Vector3(cos(a) * r, 0.2 + k * 0.06, sin(a) * r),
						Vector3(0.35, 0.22, 0.3),
						Color(0.32, 0.32, 0.3),
						0.3,
						0
					)
				_tube(
					st,
					[Vector3(0, 0.5, 0), Vector3(0, 2.0, 0)],
					[0.05, 0.04],
					Color(0.5, 0.45, 0.38),
					Color(0.55, 0.5, 0.42),
					4
				)
				_tube(
					st,
					[Vector3(-0.4, 1.6, 0), Vector3(0.4, 1.6, 0)],
					[0.04, 0.04],
					Color(0.5, 0.45, 0.38),
					Color(0.55, 0.5, 0.42),
					4
				)
				shape = _cyl(0.8, 1.2)
				shape_xf.origin.y = 0.6
			"standing_stone", "cross_slab":
				var tilt := 0.0 if kind == "standing_stone" else 0.35
				var hgt := 2.4 if kind == "standing_stone" else 1.3
				var pts := [
					Vector3(0, -0.4, 0),
					Vector3(sin(tilt) * hgt * 0.5, hgt * 0.5, 0),
					Vector3(sin(tilt) * hgt, hgt, 0)
				]
				_tube(st, pts, [0.38, 0.33, 0.2], Color(0.3, 0.31, 0.3), Color(0.4, 0.41, 0.4), 4)
				shape = _cyl(0.45, 2.0)
				shape_xf.origin.y = 1.0
			"dead_pilgrim":
				_blob(
					st, Vector3(0.6, 0.5, 0), Vector3(0.9, 0.7, 0.8), Color(0.2, 0.25, 0.15), 0.3, 1
				)
				_blob(
					st, Vector3(0, 0.45, 0), Vector3(0.35, 0.5, 0.3), Color(0.16, 0.2, 0.3), 0.2, 1
				)  # woad brat
				_blob(
					st,
					Vector3(-0.05, 0.98, 0),
					Vector3(0.18, 0.2, 0.18),
					Color(0.14, 0.17, 0.26),
					0.1,
					0
				)
				_tube(
					st,
					[Vector3(-0.3, 0.05, 0.3), Vector3(-1.4, 0.05, 0.6)],
					[0.03, 0.03],
					Color(0.4, 0.33, 0.24),
					Color(0.4, 0.33, 0.24),
					4
				)
				shape = _cyl(1.0, 1.4)
				shape_xf.origin = Vector3(0.4, 0.7, 0)
			"plashing":
				# Young oaks laid across the road from both banks, leaving the gap.
				for side in [-1.0, 1.0]:
					for k in range(4):
						var off: float = side * (1.5 + k * 0.9)
						var a := Vector3(off, 0.25 + k * 0.12, -1.0 + k * 0.6)
						var b := Vector3(off + side * 3.5, 0.6 + k * 0.1, -1.6 + k * 0.6)
						_tube(
							st,
							[a, b],
							[0.12, 0.08],
							Color(0.26, 0.22, 0.17),
							Color(0.3, 0.25, 0.2),
							5
						)
						_blob(
							st,
							a + Vector3(0, 0.3, 0),
							Vector3(0.8, 0.5, 0.7),
							Color(0.34, 0.2, 0.1),
							0.5,
							0
						)
					for k in range(3):
						var s0 := Vector3(float(side) * (1.6 + k * 0.7), 0, 0.8)
						_tube(
							st,
							[s0, s0 + Vector3(0, 1.1, 0.5)],
							[0.06, 0.01],
							Color(0.5, 0.42, 0.3),
							Color(0.6, 0.52, 0.4),
							4
						)
			"holy_well":
				for k in range(12):
					var a := TAU * k / 12.0
					_blob(
						st,
						Vector3(cos(a) * 1.7, 0.2, sin(a) * 1.7),
						Vector3(0.45, 0.32, 0.4),
						Color(0.35, 0.36, 0.34),
						0.25,
						0
					)
				_blob(
					st,
					Vector3(2.6, 0.25, 0.8),
					Vector3(0.5, 0.35, 0.5),
					Color(0.33, 0.33, 0.31),
					0.15,
					0
				)  # bullaun
				shape = _cyl(2.1, 0.8)
				shape_xf.origin.y = 0.4
			"rag_tree":
				var trunk := [Vector3(0, 0, 0), Vector3(0.3, 1.2, 0.1), Vector3(0.2, 2.4, -0.2)]
				_tube(
					st, trunk, [0.18, 0.12, 0.07], Color(0.2, 0.18, 0.15), Color(0.26, 0.23, 0.2), 6
				)
				_blob(
					st,
					Vector3(0.2, 2.8, 0),
					Vector3(1.5, 0.9, 1.4),
					Color(0.14, 0.13, 0.09),
					0.6,
					1
				)
				var dyes := [
					Color(0.75, 0.55, 0.18),
					Color(0.45, 0.14, 0.1),
					Color(0.18, 0.24, 0.42),
					Color(0.7, 0.66, 0.58)
				]
				for k in range(16):
					var a := rng.randf() * TAU
					var r := 0.6 + rng.randf() * 0.8
					var top := Vector3(cos(a) * r, 2.3 + rng.randf() * 0.6, sin(a) * r)
					_tube(
						st,
						[top, top + Vector3(0.05, -0.45, 0)],
						[0.07, 0.05],
						dyes[k % 4],
						dyes[k % 4],
						3
					)
				shape = _cyl(0.3, 2.0)
				shape_xf.origin.y = 1.0
			"thorn":
				# The Thorn Abbess's growth: wrist-thick black cables with violet blooms.
				for k in range(18):
					var a := rng.randf() * TAU
					var p0 := Vector3(
						cos(a) * rng.randf_range(0.5, 4.0), 0.1, sin(a) * rng.randf_range(0.5, 4.0)
					)
					var p1 := (
						p0
						+ Vector3(
							rng.randf_range(-2, 2),
							rng.randf_range(0.6, 2.2),
							rng.randf_range(-2, 2)
						)
					)
					var p2 := (
						p1
						+ Vector3(
							rng.randf_range(-2, 2),
							rng.randf_range(-0.6, 0.8),
							rng.randf_range(-2, 2)
						)
					)
					_tube(
						st,
						[p0, p1, p2],
						[0.09, 0.07, 0.03],
						Color(0.05, 0.04, 0.05),
						Color(0.09, 0.07, 0.09),
						5
					)
				shape = _cyl(2.5, 2.0)
				shape_xf.origin.y = 1.0
			"charcoal_platform":
				_blob(
					st,
					Vector3(0, 0.05, 0),
					Vector3(3.2, 0.12, 3.2),
					Color(0.05, 0.045, 0.04),
					0.1,
					1
				)
				_blob(
					st, Vector3(0, 0.5, 0), Vector3(1.6, 0.8, 1.6), Color(0.08, 0.07, 0.06), 0.3, 1
				)
				shape = _cyl(1.6, 1.4)
				shape_xf.origin.y = 0.6
			"carcass":
				_blob(
					st, Vector3(0, 0.3, 0), Vector3(1.1, 0.4, 0.45), Color(0.35, 0.22, 0.15), 0.3, 1
				)
				for k in range(7):
					var px := -0.6 + k * 0.2
					_tube(
						st,
						[Vector3(px, 0.3, -0.4), Vector3(px, 0.75, 0), Vector3(px, 0.3, 0.4)],
						[0.025, 0.02, 0.025],
						Color(0.75, 0.72, 0.65),
						Color(0.75, 0.72, 0.65),
						3
					)
			"cache":
				_blob(
					st,
					Vector3(0, 0.3, 0),
					Vector3(0.6, 0.35, 0.45),
					Color(0.3, 0.22, 0.14),
					0.15,
					0
				)
				_blob(
					st,
					Vector3(0.6, 0.15, 0.3),
					Vector3(0.3, 0.2, 0.3),
					Color(0.2, 0.24, 0.32),
					0.2,
					0
				)
				shape = _cyl(0.7, 0.8)
				shape_xf.origin.y = 0.4
			"fallen_oak":
				# Windthrown oaks: trunk, broken limbs and a torn-up plate of roots.
				for k in range(3):
					var a := 0.5 + k * 1.15 + rng.randf_range(-0.25, 0.25)
					var ring := TAU * k / 3.0 + 0.6
					var off := Vector3(cos(ring) * 6.0, 0.45, sin(ring) * 4.6)
					var d := Vector3(cos(a), 0, sin(a)) * 3.8
					_windthrown_oak(st, off, d)
			"campfire":
				for k in range(9):
					var a := TAU * k / 9.0
					_blob(
						st,
						Vector3(cos(a) * 0.8, 0.12, sin(a) * 0.8),
						Vector3(0.22, 0.16, 0.2),
						Color(0.3, 0.3, 0.29),
						0.2,
						0
					)
				for k in range(4):
					var a := TAU * k / 4.0 + 0.3
					_tube(
						st,
						[Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6), Vector3(0, 0.45, 0)],
						[0.06, 0.04],
						Color(0.12, 0.09, 0.07),
						Color(0.05, 0.04, 0.04),
						4
					)
				shape = _cyl(0.9, 0.6)
				shape_xf.origin.y = 0.3
		if st.commit() == null:
			continue
		var mesh := _finish(
			st,
			(
				stone
				if (
					kind
					in [
						"cave_mouth",
						"cairn",
						"standing_stone",
						"cross_slab",
						"holy_well",
						"campfire"
					]
				)
				else wood
			),
			"mesh_lm_%s" % lm["id"]
		)
		var yaw := 0.0
		if kind == "plashing":
			yaw = _path_yaw("plashing_gap")
		var xf := Transform3D(Basis(Vector3.UP, yaw), w3(x, y, gy))
		var node := _prop_body(holder, "LM_%s" % lm["id"], mesh, xf, shape, shape_xf)
		node.set_meta("landmark", lm["id"])
		if kind == "plashing":
			_plashing_walls(node, shape_xf)
	if dresser != null and dresser.has_method("build_toghers"):
		dresser.build_toghers(holder)
		_build_togher_lamps(holder)
	else:
		_build_togher_planks(holder)
	_build_waypoint_stone(holder)


func _windthrown_oak(st: SurfaceTool, mid: Vector3, d: Vector3) -> void:
	var bark_a := Color(0.42, 0.34, 0.24)
	var bark_b := Color(0.55, 0.46, 0.34)
	var foot := mid - d
	var dir := d.normalized()
	var across := dir.cross(Vector3.UP)
	_tube(
		st,
		[foot, mid + Vector3(0, 0.1, 0), mid + d + Vector3(0, 0.25, 0)],
		[0.62, 0.48, 0.24],
		bark_a,
		bark_b,
		9
	)
	# Moss along the upper side.
	for k in range(5):
		var t := lerpf(-0.8, 0.5, k / 4.0)
		_blob(
			st,
			mid + d * t + Vector3(0, 0.42, 0),
			Vector3(0.85, 0.2, 0.46),
			Color(0.36, 0.4, 0.15),
			0.5,
			1
		)
	# Root plate: a disc of torn peat bristling with roots.
	_blob(st, foot - dir * 0.2, Vector3(0.75, 1.0, 0.75), Color(0.24, 0.17, 0.11), 0.6, 1)
	for k in range(13):
		var a := TAU * k / 13.0 + rng.randf_range(-0.2, 0.2)
		var out := across * cos(a) + Vector3.UP * sin(a)
		var reach := rng.randf_range(1.2, 2.0)
		var p1 := foot + out * reach * 0.6 - dir * rng.randf_range(0.0, 0.4)
		var p2 := foot + out * reach - dir * rng.randf_range(0.2, 1.0)
		p1.y = maxf(p1.y, 0.05)
		p2.y = maxf(p2.y, 0.0)
		_tube(st, [foot, p1, p2], [0.2, 0.11, 0.03], bark_a, bark_b, 5)
	# Broken limbs toward the crown end.
	for k in range(5):
		var base := mid + d * rng.randf_range(0.25, 0.95) + Vector3(0, 0.25, 0)
		var out := across * (1.0 if k % 2 else -1.0) + dir * rng.randf_range(0.3, 0.9)
		out.y = rng.randf_range(0.1, 0.8)
		var tip := base + out * rng.randf_range(0.9, 1.7)
		_tube(st, [base, tip], [0.15, 0.03], bark_a, bark_b, 5)


func _path_yaw(name: String) -> float:
	for p in z["paths"]:
		if p["name"] == name:
			var a: Array = p["points"][0]
			var b: Array = p["points"][-1]
			var d := Vector2(b[0] - a[0], b[1] - a[1])
			# Local x of the prop runs across the road.
			return atan2(-d.x, d.y) + PI * 0.5 - PI * 0.5
	return 0.0


func _plashing_walls(node: Node, _xf: Transform3D) -> void:
	## Invisible blockers for the laid oaks, so the gap is the only way through.
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	add(node, body, "Blockers")
	for side in [-1.0, 1.0]:
		var box := BoxShape3D.new()
		box.size = Vector3(4.0, 1.6, 1.4)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = Vector3(side * 3.3, 0.8, 0)
		add(body, cs, "Side%d" % int(side))


func _build_togher_planks(holder: Node) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = int(z["seed"]) + 300
	for t in z["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var b := Vector2(t["to"][0], t["to"][1])
		var y := togher_y(t)
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var n := int(a.distance_to(b) / 0.34)
		for k in range(n):
			if rng.randf() < 0.04:
				continue  # a rotted-out plank
			var c := a.lerp(b, (k + 0.5) / n)
			var half := float(t["width"]) * 0.5 * rng.randf_range(0.85, 1.1)
			var skew := rng.randf_range(-0.12, 0.12)
			var sag := -0.06 * sin(PI * float(k) / n) + rng.randf_range(-0.03, 0.02)
			# Silvered, weathered oak: clearly lighter than the black water so the
			# walkable line of a crossing reads at the game camera (QA on PR 126).
			var col := Color(0.2, 0.17, 0.135).lerp(Color(0.37, 0.32, 0.26), rng.randf())
			var p0 := c - side * half - dir * 0.15 + dir * skew
			var p1 := c + side * half - dir * 0.15 - dir * skew
			var p2 := c + side * half + dir * 0.15 - dir * skew
			var p3 := c - side * half + dir * 0.15 + dir * skew
			var v := [
				w3(p0.x, p0.y, y + sag),
				w3(p1.x, p1.y, y + sag),
				w3(p2.x, p2.y, y + sag),
				w3(p3.x, p3.y, y + sag)
			]
			# Clockwise seen from above, or the deck's top faces are culled and
			# only the plank edges show (the deck read as a ladder until this).
			# Flat shaded: smoothed normals make sawn planks look like round logs.
			st.set_smooth_group(-1)
			for j in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.add_vertex(v[j])
			var down := Vector3(0, -0.08, 0)
			for e in [[0, 1], [1, 2], [2, 3], [3, 0]]:
				var q := [v[e[0]], v[e[1]], v[e[1]] + down, v[e[0]] + down]
				for j in [0, 2, 1, 0, 3, 2]:
					st.set_color(col * 0.55)
					st.add_vertex(q[j])
		st.set_smooth_group(0)
		# Two thin, darker side logs pin the deck and give its edge a value step.
		for sgn in [-1.0, 1.0]:
			var off: Vector2 = side * (float(t["width"]) * 0.5 + 0.06) * float(sgn)
			var ra: Vector2 = a + off
			var rb: Vector2 = b + off
			_tube(
				st,
				[w3(ra.x, ra.y, y + 0.02), w3(rb.x, rb.y, y + 0.02)],
				[0.045, 0.045],
				Color(0.3, 0.27, 0.21),
				Color(0.34, 0.3, 0.24),
				5
			)
		# Leaning marker posts at each end.
		for p in [a, b]:
			var base := w3(p.x + side.x * 1.2, p.y + side.y * 1.2, h_at(p.x, p.y) - 0.2)
			_tube(
				st,
				[base, base + Vector3(rng.randf_range(-0.2, 0.2), 1.5, rng.randf_range(-0.2, 0.2))],
				[0.07, 0.05],
				Color(0.2, 0.17, 0.13),
				Color(0.27, 0.23, 0.18),
				5
			)
	var mesh := _finish(st, mat("planks", Color.WHITE, 0.8), "mesh_togher")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add(holder, mi, "TogherPlanks")
	_build_togher_lamps(holder)


func _build_togher_lamps(holder: Node) -> void:
	## A rushlight in a horn lantern hung on each crossing's first post: a small,
	## motivated warm light that pulls the eye to where the bog can be crossed.
	var lamp := SphereMesh.new()
	lamp.radius = 0.09
	lamp.height = 0.2
	lamp.radial_segments = 6
	lamp.rings = 3
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(1.0, 0.75, 0.45)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.62, 0.3)
	lm.emission_energy_multiplier = 3.0
	lamp.material = lm
	save_res(lamp, "mesh_togher_lamp")
	for t in z["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var b := Vector2(t["to"][0], t["to"][1])
		var dir := (b - a).normalized()
		var post := a + Vector2(-dir.y, dir.x) * 1.2 * float(t.get("lamp_side", 1))
		var p := w3(post.x, post.y, h_at(a.x, a.y) + 1.2)
		var bulb := MeshInstance3D.new()
		bulb.mesh = lamp
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = p
		add(holder, bulb, "Lamp_%s" % t["name"])
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.66, 0.36)
		o.light_energy = 1.3
		o.omni_range = 6.5
		o.omni_attenuation = 1.6
		o.light_volumetric_fog_energy = 1.0
		o.position = p
		o.set_meta("why", "togher rushlight: marks the bog crossing")
		add(holder, o, "LampLight_%s" % t["name"])


func _build_waypoint_stone(holder: Node) -> void:
	## PLACEHOLDER (issue #125) look for the waypoint until World & Levels has a waypoint
	## scene: a ring of low stones round an ogham pillar with an ember set in it.
	var p: Array = z["markers"]["waypoint"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(8):
		var a := TAU * k / 8.0
		_blob(
			st,
			Vector3(cos(a) * 2.2, 0.15, sin(a) * 2.2),
			Vector3(0.4, 0.25, 0.35),
			Color(0.3, 0.31, 0.3),
			0.2,
			0
		)
	_tube(
		st,
		[Vector3(0, -0.3, 0), Vector3(0.05, 1.2, 0), Vector3(0, 2.2, 0)],
		[0.32, 0.28, 0.18],
		Color(0.3, 0.31, 0.3),
		Color(0.38, 0.39, 0.38),
		5
	)
	var mesh: Mesh = null
	if dresser != null and dresser.has_method("waypoint_mesh"):
		mesh = dresser.call("waypoint_mesh")
	else:
		mesh = _finish(st, mat("stone", Color.WHITE, 0.9), "mesh_waypoint_stone")
	# The marker is where the hero arrives; the stone stands just north of it.
	var sx: float = p[0]
	var sy: float = p[1] + 3.4
	var node := _prop_body(
		holder,
		"WaypointStone",
		mesh,
		Transform3D(Basis(), w3(sx, sy, h_at(sx, sy))),
		_cyl(0.4, 2.2),
		Transform3D(Basis(), Vector3(0, 1.1, 0))
	)
	var ember := SphereMesh.new()
	ember.radius = 0.12
	ember.height = 0.24
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 0.5, 0.2)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.45, 0.15)
	em.emission_energy_multiplier = 6.0
	ember.material = em
	save_res(ember, "mesh_waypoint_ember")
	var mi := MeshInstance3D.new()
	mi.mesh = ember
	mi.position = Vector3(0.0, 1.55, 0.3)
	add(node, mi, "Ember")


# --- lights, atmosphere ----------------------------------------------------


func _build_lights() -> void:
	var holder := add(zroot, Node3D.new(), "Lights")
	var i := 0
	for l in z["lights"]:
		var o := OmniLight3D.new()
		var c: Array = l["color"]
		o.light_color = Color(c[0], c[1], c[2])
		o.light_energy = float(l["energy"])
		o.omni_range = float(l["range"])
		o.omni_attenuation = 1.4
		o.shadow_enabled = l.get("shadow", float(l["energy"]) >= 2.0)
		o.light_volumetric_fog_energy = 1.5
		o.position = w3(
			l["pos"][0], l["pos"][1], h_at(l["pos"][0], l["pos"][1]) + float(l["height"])
		)
		o.set_meta("why", l["why"])
		add(holder, o, "Light%02d_%s" % [i, String(l["why"]).split(" ")[0]])
		# Act 2 also names the landmark a lamp comes from here; that draws its own flame.
		if l.get("source", "") in ["rushlight", "fungus"]:
			_light_source(holder, o, String(l["source"]))
		i += 1
	if dresser != null:
		return
	# Violet blooms on the thorn and teal fungus: tiny emissive points that read
	# as sources for the glow around them.
	rng.seed = int(z["seed"]) + 400
	var bloom := SphereMesh.new()
	bloom.radius = 0.07
	bloom.height = 0.14
	bloom.radial_segments = 6
	bloom.rings = 3
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.7, 0.5, 1.0)
	bm.emission_enabled = true
	bm.emission = Color(0.62, 0.42, 1.0)
	bm.emission_energy_multiplier = 4.0
	bloom.material = bm
	save_res(bloom, "mesh_bloom")
	var fungus := SphereMesh.new()
	fungus.radius = 0.06
	fungus.height = 0.06
	fungus.radial_segments = 6
	fungus.rings = 2
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.75, 0.78)
	fm.emission_enabled = true
	fm.emission = Color(0.25, 0.7, 0.75)
	fm.emission_energy_multiplier = 2.5
	fungus.material = fm
	save_res(fungus, "mesh_fungus")
	var bx := []
	var fx := []
	for lm in z["landmarks"]:
		if lm["kind"] == "thorn":
			for k in range(60):
				var a := rng.randf() * TAU
				var r := rng.randf() * 4.0
				var x: float = lm["pos"][0] + cos(a) * r
				var y: float = lm["pos"][1] + sin(a) * r
				bx.append(Transform3D(Basis(), w3(x, y, h_at(x, y) + rng.randf_range(0.3, 2.0))))
	for k in range(900):
		var x := rng.randf_range(bx0, bx1)
		var y := rng.randf_range(by0, by1)
		var s := field_at(sd_walk, x, y)
		if s < 0.5 or s > 5.0:
			continue
		var bias := 1.0 if field_at(bog, x, y) > 0.0 or field_at(sd_pool, x, y) < 3.0 else 0.25
		if rng.randf() > bias:
			continue
		fx.append(
			Transform3D(
				Basis().scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), w3(x, y, h_at(x, y) + 0.05)
			)
		)
		if rng.randf() < 0.3:
			bx.append(Transform3D(Basis(), w3(x + 0.4, y, h_at(x, y) + rng.randf_range(0.4, 1.2))))
	var fol := zroot.get_node("Foliage")
	_scatter(fol, "ThornBloom", bloom, bx, false)
	_scatter(fol, "DuskFungus", fungus, fx, false)


func _light_source(holder: Node, light: OmniLight3D, kind: String) -> void:
	## The thing that gives a layout light off: "rushlight" is a stub burning in a
	## horn lantern, "fungus" a cluster of Dusk fungus.
	var col := light.light_color
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0 if kind == "rushlight" else 1.4
	var n := 1 if kind == "rushlight" else 14
	var dot := SphereMesh.new()
	dot.radius = 0.09
	dot.height = 0.2 if n == 1 else 0.09
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = m
	for k in range(n):
		var mi := MeshInstance3D.new()
		mi.mesh = dot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = light.position
		if n > 1:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 1.1
			var x := light.position.x + cos(a) * r
			var y := -light.position.z + sin(a) * r
			mi.position = w3(x, y, h_at(x, y) + 0.04)
			mi.scale = Vector3.ONE * rng.randf_range(0.6, 1.4)
		add(holder, mi, "%s_%s_%d" % [light.name, kind, k])


func _build_atmosphere() -> void:
	var holder := add(zroot, Node3D.new(), "Atmosphere")
	# Knee-high mist lying on the black pools, thinning over the hummocks.
	var mist := FogMaterial.new()
	mist.density = 0.16
	mist.albedo = Color(0.7, 0.7, 0.78)
	mist.height_falloff = 1.6
	mist.edge_fade = 0.6
	save_res(mist, "mist_material")
	var i := 0
	for pl in z["pools"]:
		var wy := pool_water_y(pl)
		for c in pl["circles"]:
			var fv := FogVolume.new()
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			fv.size = Vector3(c[2] * 2.2, 0.9, c[2] * 2.2)
			fv.material = mist
			fv.position = w3(c[0], c[1], wy + 0.2)
			add(holder, fv, "Mist%02d" % i)
			i += 1
	# Clear the mist over each togher deck (negative density subtracts), so the
	# planks, the bog's only walkable line, never sink into the haze.
	var clear := FogMaterial.new()
	clear.density = -0.3
	clear.edge_fade = 0.3
	var misty: Array = z["togher"].filter(
		func(t: Dictionary) -> bool: return t.get("clear_mist", not t.has("kind"))
	)
	if not misty.is_empty():
		save_res(clear, "mist_clear_material")
	for t in misty:
		var a := Vector2(t["from"][0], t["from"][1])
		var b := Vector2(t["to"][0], t["to"][1])
		var fv := FogVolume.new()
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		fv.size = Vector3(float(t["width"]) + 1.6, 1.6, a.distance_to(b) + 1.0)
		fv.material = clear
		var mid := (a + b) * 0.5
		var basis := Basis(Vector3.UP, atan2(-(b - a).x, (b - a).y))
		fv.transform = Transform3D(basis, w3(mid.x, mid.y, togher_y(t) + 0.4))
		add(holder, fv, "MistClear_%s" % t["name"])
	if dresser != null:
		dresser.call("build_atmosphere", self, holder)
		return
	# Drifting spores over the bog and embers over the fires.
	var bp := _clearing("black_pools")
	_particles(
		holder,
		"BogSpores",
		w3(bp["center"][0], bp["center"][1], 1.5),
		Vector3(bp["radii"][0], 1.5, bp["radii"][1]),
		260,
		Color(0.45, 0.85, 0.85),
		1.6,
		9.0,
		Vector3(0.15, 0.05, 0.1),
		0.05
	)
	for lm in z["landmarks"]:
		if lm["kind"] in ["campfire", "charcoal_platform"]:
			var p := w3(lm["pos"][0], lm["pos"][1], h_at(lm["pos"][0], lm["pos"][1]) + 0.4)
			var big: bool = lm["kind"] == "campfire"
			_particles(
				holder,
				"Embers_%s" % lm["id"],
				p,
				Vector3(0.4, 0.2, 0.4),
				60 if big else 20,
				Color(1.0, 0.5, 0.18),
				6.0,
				2.5,
				Vector3(0, 1.2, 0),
				0.035
			)
			if big:
				_particles(
					holder,
					"Flame_%s" % lm["id"],
					p,
					Vector3(0.25, 0.05, 0.25),
					70,
					Color(1.0, 0.42, 0.12),
					8.0,
					0.6,
					Vector3(0, 1.0, 0),
					0.18
				)


func _particles(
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
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.position = pos
	p.visibility_aabb = AABB(-box - Vector3(2, 2, 2), box * 2.0 + Vector3(4, 6, 4))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = vel.normalized() if vel.length() > 0.0 else Vector3.UP
	pm.initial_velocity_min = vel.length() * 0.5
	pm.initial_velocity_max = vel.length() * 1.2
	pm.spread = 35.0
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_speed_random = 0.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = emit
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add(holder, p, name)


# --- markers, climate -------------------------------------------------------


func _marker(parent: Node, name: String, p: Array, group: String) -> Marker3D:
	var m := Marker3D.new()
	m.position = w3(p[0], p[1], h_at(p[0], p[1]))
	add(parent, m, name)
	m.add_to_group(group, true)
	return m


func _build_markers() -> void:
	var holder := add(zroot, Node3D.new(), "Markers")
	var mk: Dictionary = z["markers"]
	_marker(holder, "Entrance", mk["entrance"], "zone_entrance")
	_marker(holder, "PlayerSpawn", mk["player_spawn"], "zone_player_spawn")
	var wp := _marker(holder, "Waypoint", mk["waypoint"], "zone_waypoint")
	wp.set_meta("saves", true)
	var ex := _marker(holder, "Exit", mk["exit"], "zone_exit")
	ex.set_meta("next_zone", mk["exit_next_zone"])
	if mk.has("exit_opens_after"):
		ex.set_meta("opens_after", mk["exit_opens_after"])
	var packs := add(holder, Node3D.new(), "Packs")
	for p in z["packs"]:
		var m := _marker(packs, String(p["id"]), p["pos"], "pack_spawn")
		m.set_meta("roster", p["roster"])
		m.set_meta("count", int(p["count"]))
		m.set_meta("tier", p["tier"])
		m.set_meta("radius", float(p["radius"]))
	var lms := add(holder, Node3D.new(), "Landmarks")
	for lm in z["landmarks"]:
		var m := _marker(lms, String(lm["id"]), lm["pos"], "zone_landmark")
		m.set_meta("kind", lm["kind"])
		m.set_meta("note", lm["note"])
	if z.has("town"):
		_build_town_markers(holder, z["town"])
	if z.has("boss_arena"):
		var arena := _clearing(z["boss_arena"]["clearing"])
		var m := _marker(holder, "BossArena", arena["center"], "zone_boss_arena")
		m.set_meta("pack", z["boss_arena"]["pack"])
		m.set_meta("radii", Vector2(arena["radii"][0], arena["radii"][1]))


## A town's services and people (docs/world/levels/README.md, "Towns"). Each
## marker looks down -Z at the point the layout names.
func _build_town_markers(holder: Node, town: Dictionary) -> void:
	var services := add(holder, Node3D.new(), "Services")
	for s in town["services"]:
		var m := _marker(services, String(s["id"]), s["pos"], "town_service")
		_face(m, s)
		m.set_meta("service", s["service"])
		m.set_meta("open", bool(s["open"]))
		m.set_meta("unlocked_by", String(s.get("unlocked_by", "")))
		m.set_meta("note", s["note"])
	var folk := add(holder, Node3D.new(), "Folk")
	for f in town["folk"]:
		var m := _marker(folk, String(f["id"]), f["pos"], "town_folk")
		_face(m, f)
		m.set_meta("role", f["role"])
		m.set_meta("pose", f["pose"])


func _face(m: Node3D, entry: Dictionary) -> void:
	var to := Vector2(entry["face"][0] - entry["pos"][0], entry["face"][1] - entry["pos"][1])
	m.rotation.y = atan2(-to.x, to.y)


func _build_climate() -> void:
	var cz := Node3D.new()
	cz.set_script(load(CLIMATE_ZONE_SCRIPT))
	cz.set("profile", load(String(z["climate"])))
	add(zroot, cz, "ClimateZone")
