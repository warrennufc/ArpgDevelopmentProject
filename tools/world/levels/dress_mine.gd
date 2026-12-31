extends "res://tools/world/levels/dress_barrow.gd"
## Dresser for the Ember Mines, Act 2's last zone (World & Levels tool, not
## shipped). It keeps Barrowdeep's cave walls, cages, fire baskets and daylight,
## and brings its own ground, light and works: pit props, rails and tubs
## (mine_works.gd), and the ember crystal, which is alive with fire near the town
## and quite dead by the time the road reaches the mountain's heart.
##
## The whole zone is under the roof, so there is no sun and no sky: ambient is one
## dim cold colour, and every lamp has a source you can see.
## Concept view: docs/art/inspiration/2026-12-26-act2-ember-mines. Original work.

const MINE_KIT := preload("res://tools/world/levels/mine_kit.gd")
const WORKS := preload("res://tools/world/levels/mine_works.gd")
const ROCK := preload("res://tools/world/levels/mine_rock.gd")
const EDGE := preload("res://tools/world/levels/mine_edge.gd")
const GEAR := preload("res://tools/world/levels/mine_gear.gd")

const TRODDEN := Color(0.15, 0.13, 0.115)
const TRODDEN_PALE := Color(0.235, 0.205, 0.175)
## Crushed pale spar the shifts spread on the haul roads, to see their feet by.
const TAILINGS := Color(0.68, 0.565, 0.44)
const ORE_DUST := Color(0.06, 0.055, 0.07)
## What is left of the light in the heart: a dry pale ash.
const ASH := Color(0.44, 0.395, 0.355)
const STONE_COLD := Color(0.31, 0.31, 0.32)
const MINE_ROCK := Color(0.2, 0.195, 0.205)
## How much paler the ground is in the middle of a "worn_spots" circle.
const SPOT_LIFT := 0.3
## Floor height where the last living seams give out, and where all is dead.
const LAST_EMBER := Vector2(-6.0, -8.0)
## What throws no shadow anybody would miss: it lies flat, or against a wall.
const SHADELESS: Array[String] = [
	"LM_rails", "LM_piers", "LM_spoil", "LM_barrow_runs", "ShoreStones"
]

var mk: RefCounted
var works: RefCounted


func crystal_mat() -> Material:
	if not b.mats.has("dead_crystal"):
		var m := ShaderMaterial.new()
		m.resource_name = "dead_crystal"
		m.shader = load("res://assets/shaders/world/dead_crystal.gdshader") as Shader
		b.mats["dead_crystal"] = m
	return b.mats["dead_crystal"]


## The jointed granite of the walls.
func wall_mat() -> Material:
	if not b.mats.has("mine_rock"):
		var m := ShaderMaterial.new()
		m.resource_name = "mine_rock"
		m.shader = load("res://assets/shaders/world/mine_rock.gdshader") as Shader
		b.mats["mine_rock"] = m
	return b.mats["mine_rock"]


func shade_mat() -> Material:
	## For what only the lamps see, from either side: its sheets are single and thin.
	if not b.mats.has("mine_shade"):
		var m := StandardMaterial3D.new()
		m.resource_name = "mine_shade"
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.mats["mine_shade"] = m
	return b.mats["mine_shade"]


func _build_cave_walls(holder: Node) -> void:
	var walls := ROCK.new(self)
	walls.build(holder)
	EDGE.new(self, walls).build(holder)


func _tool() -> SurfaceTool:
	# Every vertex carries UV and UV2 (the grain of timber): a mesh needs them on all of
	# its vertices or on none.
	var st := super._tool()
	st.set_uv(Vector2.ZERO)
	st.set_uv2(Vector2.ZERO)
	return st


## Sawn and hewn oak: grain, splits and the road's dust on whatever faces up.
func _wood() -> Material:
	if not b.mats.has("mine_timber"):
		var m := ShaderMaterial.new()
		m.resource_name = "mine_timber"
		m.shader = load("res://assets/shaders/world/mine_timber.gdshader") as Shader
		b.mats["mine_timber"] = m
	return b.mats["mine_timber"]


func _cave_rock() -> Material:
	var m := super._cave_rock() as ShaderMaterial
	# Granite, not limestone: no pale flowstone, a rusty weep where ore bleeds.
	m.set_shader_parameter("calcite", Color(0.33, 0.24, 0.2))
	m.set_shader_parameter("bed_scale", 0.8)
	m.set_shader_parameter("damp", Color(0.17, 0.165, 0.17))
	m.set_shader_parameter("seep", 0.55)
	return m


## Dry rock, iron and cloth for a gate that opens before the hero.
func open_mat(kind: String) -> Material:
	var key := "mine_open_" + kind
	if not b.mats.has(key):
		var m := ShaderMaterial.new()
		m.resource_name = key
		if kind == "stone":
			m.shader = load("res://assets/shaders/world/cave_rock_open.gdshader") as Shader
			m.set_shader_parameter("seep", 0.25)
		else:
			m.shader = load("res://assets/shaders/world/section_plain.gdshader") as Shader
			m.set_shader_parameter("roughness", 0.45 if kind == "iron" else 0.95)
			m.set_shader_parameter("metallic", 0.25 if kind == "iron" else 0.0)
		m.set_shader_parameter("focus_distance", b.call("camera_distance"))
		b.mats[key] = m
	return b.mats[key]


func _metal() -> Material:
	# Little to mirror down here: polished iron would go black.
	var m := super._metal() as StandardMaterial3D
	m.metallic = 0.25
	m.roughness = 0.45
	return m


# --- ground -------------------------------------------------------------------


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/mine_ground.gdshader") as Shader


func rubbed_color() -> Color:
	return TAILINGS


func flag_color(k: int) -> Color:
	return STONE_COLD.lerp(TAILINGS, 0.55 + 0.1 * k)


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	b = builder
	var heart := 1.0 - smoothstep(0.75, 1.2, _in_clearing("the_heart", x, y))
	# Bare glass lies in sheets where the heart begins, but not across the way in: he
	# is as dark as it is. There the ash starts at one stride.
	heart = lerpf(heart, roundf(heart), _feet(x, y))
	# In the heart only his own line counts as trodden: the splits close under it.
	return Vector2(lerpf(_trodden(x, y), _feet(x, y), heart), heart)


func terrain_color(builder: Object, x: int, y: int) -> Color:
	b = builder
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var c := TRODDEN.lerp(TRODDEN_PALE, n1 * 0.8)
	var trod := _trodden(x, y)
	c = c.lerp(TAILINGS * (0.88 + 0.2 * n1) * _narrow(x, y), trod * 0.92)
	c = c.lerp(TAILINGS * 1.2, _feet(x, y) * 0.85)
	var dust := 0.35 * n2
	for q in b.z["ore"]:
		var d := Vector2(x, y).distance_to(Vector2(q[0], q[1]))
		dust = maxf(dust, 1.0 - smoothstep(float(q[2]) * 0.8, float(q[2]) + 5.0, d + n1 * 2.0))
	c = c.lerp(ORE_DUST, dust * 0.8 * (1.0 - 0.8 * trod))
	var wet := (0.2 + 0.3 * n2) * (1.0 - 0.8 * trod)
	var heart := 1.0 - smoothstep(0.75, 1.25, _in_clearing("the_heart", x, y) + (n2 - 0.5) * 0.4)
	if heart > 0.0:
		# Ash over black glass, thickest where nobody walks.
		var ash := ASH.lerp(ORE_DUST * 1.4, smoothstep(0.35, 0.9, n1) * 0.12)
		c = c.lerp((ash * 1.25).lerp(ASH * 1.35, _feet(x, y) * 0.8), heart)
		wet = lerpf(wet, 0.12, heart)
	c = c.lerp(c * 0.5, smoothstep(-1.8, 0.0, s) * (1.0 - 0.7 * trod) * (1.0 - _feet(x, y)))
	var pool: float = b.sd_pool[i]
	if pool < 2.4:
		var t := smoothstep(2.4, -0.2, pool)
		c = c.lerp(Color(0.045, 0.042, 0.045), t)
		wet = maxf(wet, t)
	var sky := 1.0 - smoothstep(0.3, 1.0, _in_clearing("sky_landing", x, y) + (n1 - 0.5) * 0.5)
	c = c.lerp(SNOW_SHADE.lerp(SNOW, n1), sky * 0.9)
	if s > 0.0:
		# Broken rock where the hill is cut open, going to black behind it.
		var cut := MINE_ROCK * (0.12 + 0.3 * n1)
		c = c.lerp(
			cut.lerp(ROOF_BLACK, smoothstep(1.5, 5.0, s + n2 * 2.0)), smoothstep(0.4, 1.4, s)
		)
	var bright := 1.0 + SPOT_LIFT * _worn_spot(x, y) * (1.0 - sky)
	c = Color(c.r * bright, c.g * bright, c.b * bright)
	c.a = clampf(wet, 0.0, 1.0) * (1.0 - smoothstep(0.4, 1.6, s))
	return c


## 1 on the layout's "worn_spots" [x, y, radius], where he would still be hard to find:
## feet turn there, and have ground the spar finest and palest.
func _worn_spot(x: float, y: float) -> float:
	var most := 0.0
	for q: Array in b.z.get("worn_spots", []):
		var off := Vector2(x - float(q[0]), y - float(q[1])).length()
		most = maxf(most, 1.0 - smoothstep(float(q[2]) * 0.5, float(q[2]), off))
	return most


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.01, 0.014)
	# Never seen: only what puddles, crystal and iron have to mirror.
	sky.sky_top_color = Color(0.2, 0.26, 0.36)
	sky.sky_horizon_color = Color(0.05, 0.06, 0.085)
	sky.ground_horizon_color = Color(0.03, 0.035, 0.045)
	sky.ground_bottom_color = Color(0.01, 0.01, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.56)
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_exposure = 1.05
	env.fog_enabled = false
	env.volumetric_fog_density = 0.0015
	env.volumetric_fog_albedo = Color(0.62, 0.66, 0.76)
	env.volumetric_fog_emission = Color(0.004, 0.006, 0.01)
	env.volumetric_fog_ambient_inject = 0.1
	env.ssao_radius = 1.8
	env.ssao_intensity = 2.8
	env.adjustment_saturation = 0.95
	env.adjustment_contrast = 1.1
	# The contract keeps the node; under a mountain there is no dusk to light.
	sun.visible = false
	sun.light_energy = 0.0
	sun.shadow_enabled = false


# --- build ----------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	kit = KIT.new(b)
	bk = BARROW_KIT.new(b)
	mk = MINE_KIT.new(b)
	works = WORKS.new(self)
	rng.seed = int(b.z["seed"]) + 500
	var fol: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	for lm in b.z["landmarks"]:
		_build_landmark(props, lm)
	b.call("_build_waypoint_stone", props)
	_build_cave_walls(props)
	works.build(props)
	GEAR.new(self).build(props)
	_build_flags(fol)
	_tune_water()
	_build_cave_litter(fol)
	_spare_the_lamps(props)


func _spare_the_lamps(props: Node) -> void:
	## A lamp draws all it lights again for every frame in which somebody moves near it.
	for n in props.find_children("*", "GeometryInstance3D", true, false):
		var whole := String(props.get_path_to(n))
		for id in SHADELESS:
			if whole.begins_with(id):
				(n as GeometryInstance3D).cast_shadow = (
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)


func _build_landmark(holder: Node, lm: Dictionary) -> void:
	var id: String = lm["id"]
	rng.seed = hash(id)
	bk.rng.seed = hash(id)
	mk.rng.seed = hash(id)
	if String(lm["kind"]) == "miner_lamp":
		_lamp_post(holder, id, lm["pos"][0], lm["pos"][1], bool(lm["lit"]))
	elif not works.landmark(holder, lm):
		super._build_landmark(holder, lm)


## 1 where the seams still hold fire, 0 where the marshal has eaten it.
func ember_left(x: float, y: float) -> float:
	return smoothstep(LAST_EMBER.y, LAST_EMBER.x, float(b.field_at(b.floor_h, x, y)))


func _build_flags(holder: Node) -> void:
	## The hold's laid floor: worn flagstones, sunk and missing in patches.
	var meshes := []
	for k in range(8):  # the four stones again, palest, for where every foot falls
		var st := _tool()
		bk.rng.seed = 3650 + k % 4
		var col := flag_color(k if k < 4 else 5)
		if k >= 4:  # feet have kept these clean: the hall was where he showed least
			col = Color(col.r * 1.16, col.g * 1.16, col.b * 1.16, col.a)
		bk.clint(st, Vector3([1.3, 0.9, 1.6, 1.1][k % 4], 0.2, 0.86), col, col)
		meshes.append(b.call("_finish", st, _dry_rock(), "mesh_flag_%d" % k))
	var xs := [[], [], [], [], [], [], [], []]
	rng.seed = 3660
	for e in b.z["flags"]:
		var row := 0
		var y: float = e[1] - e[3]
		while y < e[1] + e[3]:
			var x: float = e[0] - e[2] + rng.randf()
			while x < e[0] + e[2]:
				var k := rng.randi_range(0, 3)
				var w: float = [1.3, 0.9, 1.6, 1.1][k]
				if _off_walked(x + w * 0.5, y) < 1.8 or _worn_spot(x + w * 0.5, y) > 0.35:
					k += 4
				var cx := x + w * 0.5
				x += w + 0.04
				var q := Vector2((cx - e[0]) / float(e[2]), (y - e[1]) / float(e[3])).length()
				var worn: float = b.noise.get_noise_2d(cx * 2.0, y * 2.0 + 90.0)
				var s: float = b.lerp_field(b.sd_walk, cx, y)
				if q > 1.0 + worn or worn < -0.16 or s > -0.5 or not _roofed(cx, y):
					continue
				var t: Transform3D = b.call(
					"_ground_xf",
					cx,
					y,
					1.0,
					rng.randf_range(-0.03, 0.03),
					rng.randf_range(0.12, 0.17)
				)
				xs[k].append(t)
			row += 1
			y += 0.9
	for k in range(8):
		b.call("_scatter", holder, "Flags%d" % k, meshes[k], xs[k], false)


func _tune_water() -> void:
	## The sump is deep and still, but not a hole in the picture: a cold green
	## body, a wide sheen from the crack above, and the lamps drawn long across it.
	super._tune_water()
	for mi in b.zroot.get_node("Water").get_children():
		var m := (mi as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		m.set_shader_parameter("deep_color", Color(0.03, 0.065, 0.075))
		m.set_shader_parameter("shallow_color", Color(0.13, 0.14, 0.125))
		m.set_shader_parameter("sky_sheen", Color(0.16, 0.24, 0.33))
		m.set_shader_parameter("sheen_strength", 0.34)
		m.set_shader_parameter("mirror_strength", 0.85)
		b.save_res(m, "water_material")


func _build_cave_litter(holder: Node) -> void:
	## Broken rock along the foot of the walls, and ember crystal growing out of
	## it: thicker the deeper the road goes, and darker.
	var rubble := []
	for k in range(2):
		var st := _tool()
		bk.rng.seed = 5200 + k
		for j in range(9):
			var a: float = bk.rng.randf() * TAU
			var d: float = sqrt(bk.rng.randf()) * 0.8
			var size: Vector3 = Vector3(0.5, 0.34, 0.42) * bk.rng.randf_range(0.35, 1.15)
			var at := Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * d, 0.06, sin(a) * d))
			bk.hewn(st, at, size, MINE_ROCK * bk.rng.randf_range(0.7, 1.25), 0.2)
		rubble.append(b.call("_finish", st, _dry_rock(), "mesh_mine_rubble_%d" % k))
	var glass := []
	for k in range(4):
		var st := _tool()
		mk.rng.seed = 5300 + k
		var life := 1.0 if k == 3 else 0.0
		mk.cluster(st, Vector3(0, -0.1, 0), Vector3(0.1, 1, 0.05), 0.42, 0.95 + 0.25 * k, life)
		glass.append(b.call("_finish", st, crystal_mat(), "mesh_mine_crystal_%d" % k))
	var rx := [[], []]
	var gx := [[], [], [], []]
	rng.seed = 5400
	for k in range(70000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var s: float = b.lerp_field(b.sd_walk, x, y)
		if s < -2.6 or s > 0.95 or float(b.field_at(b.sd_pool, x, y)) < 0.4:
			continue
		var deep := smoothstep(-3.0, -11.5, float(b.field_at(b.floor_h, x, y)))
		var r := rng.randf() / maxf(0.04, 1.0 - smoothstep(-0.2, 2.4, -s))
		var yaw := rng.randf() * TAU
		if r < 0.2:
			var size := rng.randf_range(0.45, 1.1)
			var which := rng.randi_range(0, 1)
			if s < -0.9 and float(b.road[b.idx(roundi(x), roundi(y))]) > 0.3:
				continue  # tubs and feet keep the middle of the road clear
			if _off_walked(x, y) < 1.3:
				continue  # and the line everybody walks, hard by the wall
			rx[which].append(b.call("_ground_xf", x, y, size, yaw, 0.03))
		elif r < 0.215 + 0.1 * deep and s > -0.9:
			# Low on the camera's side, so nothing pokes up in front of a fight.
			var size := rng.randf_range(0.35, 0.75 + 0.65 * deep)
			if float(b.call("_view_clearance", x, y)) < 6.0:
				size = minf(size, 0.5)
			var living := ember_left(x, y) > 0.5 and rng.randf() < 0.45
			var which := 3 if living else rng.randi_range(0, 2)
			gx[which].append(b.call("_ground_xf", x, y, size, yaw, 0.05))
	for k in range(2):
		b.call("_scatter", holder, "MineRubble%d" % k, rubble[k], rx[k], true)
	for k in range(4):
		b.call("_scatter", holder, "EmberCrystal%d" % k, glass[k], gx[k], k != 3)


# --- air --------------------------------------------------------------------------


func _build_snowfall(_holder: Node) -> void:
	pass  # under the mountain; the sky shaft's own flakes are below


func _daylight_shape(kind: String, i: int) -> Texture2D:
	## Cracks in this mountain are long: daylight falls in a band, broken where the
	## rock pinches it, and dies away softly on every side.
	if kind != "crack":
		return super._daylight_shape(kind, i)
	var n := 192
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	for py in range(n):
		for px in range(n):
			var u := Vector2(px + 0.5, py + 0.5) / n * 2.0 - Vector2.ONE
			var along := u.y
			var bend := 0.22 * sin(along * 2.6 + i * 1.7)
			bend += 0.3 * b.noise.get_noise_2d(along * 14.0 + i * 50.0, 5.0)
			var wide: float = 0.34 + 0.4 * b.noise.get_noise_2d(along * 22.0 + i * 90.0, 40.0)
			var off := absf(u.x - bend) / maxf(wide, 0.05)
			var v := pow(1.0 - smoothstep(0.0, 1.0, off), 1.3)
			v *= 1.0 - smoothstep(0.35, 0.95, u.length())
			img.set_pixel(px, py, Color(v, v, v))
	return b.save_res(ImageTexture.create_from_image(img), "daylight_shape_%d" % i)


func build_atmosphere(builder: Object, holder: Node) -> void:
	super.build_atmosphere(builder, holder)
	# The one shaft of day over Fergal's floor hangs in his ash, as in the concept.
	var shaft_air := (holder.get_node("Beam00") as FogVolume).material.duplicate() as FogMaterial
	shaft_air.density = 0.085
	b.save_res(shaft_air, "heart_beam_material")
	(holder.get_node("Beam00") as FogVolume).material = shaft_air
	var shaft: Array = b.call("_clearing", "sky_landing")["center"]
	var foot := w3(shaft[0], shaft[1], float(b.h_at(shaft[0], shaft[1])))
	_soft(
		holder,
		"ShaftSnow",
		foot + Vector3(0, 5.0, 0),
		Vector3(4.5, 1.0, 4.0),
		90,
		Color(0.86, 0.9, 1.0, 0.9),
		6.0,
		Vector3(0.12, -0.95, 0.05),
		0.075
	)
	var heart: Dictionary = b.call("_clearing", "the_heart")
	var hc: Array = heart["center"]
	b.call(
		"_particles",
		holder,
		"HeartAsh",
		w3(hc[0], hc[1], float(b.h_at(hc[0], hc[1])) + 2.5),
		Vector3(heart["radii"][0], 2.5, heart["radii"][1]),
		170,
		Color(0.34, 0.35, 0.4),
		0.6,
		9.0,
		Vector3(0.1, -0.22, 0.06),
		0.045
	)
	for lm in b.z["landmarks"]:
		if lm["kind"] == "marshals_seat":
			works.legion.light_threads(holder, lm)
	# Sparks lifting off the seams that still live, drawn down the mine.
	for lm in b.z["landmarks"]:
		if lm["kind"] != "living_seam":
			continue
		var at := w3(lm["pos"][0], lm["pos"][1], float(b.h_at(lm["pos"][0], lm["pos"][1])) + 1.2)
		b.call(
			"_particles",
			holder,
			"Sparks_%s" % lm["id"],
			at,
			Vector3(0.9, 0.7, 0.9),
			26,
			Color(1.0, 0.45, 0.14),
			6.0,
			3.4,
			Vector3(-0.2, 0.3, -0.35),
			0.028
		)
