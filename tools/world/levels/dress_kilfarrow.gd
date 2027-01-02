extends "res://tools/world/levels/dress_oakwood.gd"
## Dresser for Kilfarrow, the Act 3 town (World & Levels tool, not shipped): a
## walled abbey town at the head of Doirewood. It keeps the oakwood's trees, grass
## and leaf fall and brings its own ground, houses (kilfarrow_buildings.gd), stone
## works (kilfarrow_works.gd), market (kilfarrow_yard.gd), lamps
## (kilfarrow_light.gd), the Abbess's briar and stand-in people (kilfarrow_folk.gd).
## Concept pack: docs/art/inspiration/2026-12-21-act3-kilfarrow-abbey-town.
## Original work.

const HOUSES := preload("res://tools/world/levels/kilfarrow_buildings.gd")
const WORKS := preload("res://tools/world/levels/kilfarrow_works.gd")
const YARD := preload("res://tools/world/levels/kilfarrow_yard.gd")
const LIGHT := preload("res://tools/world/levels/kilfarrow_light.gd")
const WEATHER := preload("res://tools/world/levels/coast_weather.gd")
const MIRROR := preload("res://assets/shaders/world/town_mirror.gdshader")
const WAYSTONE := preload("res://tools/world/levels/kilfarrow_waystone.gd")
const KENNEL_RUN := preload("res://tools/world/levels/kilfarrow_kennel.gd")
const FOLK := preload("res://tools/world/levels/kilfarrow_folk.gd")

## How far the worn way sheds the rain: the ground and its mirror must agree.
const WAY_DRY := 0.35
## Room in town_mirror.gdshader for flames by the street.
const MIRRORED_FLAMES := 4

## Side of the patches of town that cast their shadow as one mesh.
const PATCH := 6.0

## What burns, filled by the pieces as they are built: [kind, place].
var sources := []
var light := LIGHT.new()
var _gate := Vector2.ZERO
var _mats := {}

# --- ground and light -----------------------------------------------------------


func _town(x: float, y: float) -> Vector2:
	## Metres east and north of the gate, as in the layout script.
	return Vector2(x, y) - _gate


func _find_gate(builder: Object) -> void:
	b = builder
	var g: Array = b.z["kilfarrow"]["gate"]
	_gate = Vector2(g[0], g[1])


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/town_street.gdshader") as Shader


func terrain_color(builder: Object, x: int, y: int) -> Color:
	## Weights: grass, mud, leaf litter, wetness (town_ground.gdshader).
	_find_gate(builder)
	var i: int = b.idx(x, y)
	var walk: float = b.sd_walk[i]
	var at := _town(x, y)
	var n: float = b.noise.get_noise_2d(x * 1.6 + 40.0, y * 1.6) * 0.5 + 0.5
	var road: float = b.road[i]
	var wood := smoothstep(-34.0, -44.0, at.y + n * 5.0)
	var grass := 0.95 - 0.3 * n
	var mud := smoothstep(0.15, 0.7, road)
	var litter := 0.15 + 0.5 * smoothstep(0.45, 0.75, n) + wood
	if at.y > -1.0:
		# Behind the walls: beaten yards, grass only where no one treads.
		grass = smoothstep(1.0, 5.0, walk + n * 3.0) * 0.9
		mud = 0.75
	var wet := 0.3 + 0.45 * road * n
	if walk < 0.5 and at.y > -1.0:
		# Over 0.62 the shader stands water here (town_rain.gdshaderinc).
		wet = 0.62 + 0.075 * _gathers(Vector2(x, y))
		wet = lerpf(wet, 0.36, _drains(Vector2(x, y)))
	var pool: float = b.sd_pool[i]
	if pool < 1.6:
		var t := smoothstep(1.6, 0.0, pool)
		mud = maxf(mud, t * 1.3)
		grass *= 1.0 - t
		wet = maxf(wet, t)
	return Color(grass, mud, litter, clampf(wet, 0.0, 1.0))


func _drains(at: Vector2) -> float:
	## 1 on the rises the layout asks for (its "dry" circles): the street's own hollows
	## hold no water there, so no lit wall is mirrored round a hero who stops to talk.
	var out := 0.0
	for q in b.z["kilfarrow"].get("dry", []):
		var off := at.distance_to(Vector2(q[0], q[1]))
		out = maxf(out, 1.0 - smoothstep(0.7, 1.0, off / float(q[2])))
	return out


func _gathers(at: Vector2) -> float:
	## 1 in the middle of a puddle the layout asks for, each laid where it has a lamp, a
	## lit window or the abbess's gate to show: down the screen from it, 1.41 m of ground
	## for each metre it hangs above the street.
	var out := 0.0
	for q in b.z["kilfarrow"].get("puddles", []):
		var off := at - Vector2(q[0], q[1])
		# Longer down the screen than across it: a lamp's image is a tall one.
		var along := Vector2((off.x + off.y) * 1.2, (off.x - off.y) * 0.85) * 0.7071
		out = maxf(out, 1.0 - smoothstep(0.45, 1.0, along.length() / float(q[2])))
	# The kennel's water comes and goes along its run (kilfarrow_kennel.gd).
	var run: Array = b.z["kilfarrow"].get("gutter", [])
	var past := 0.0
	for i in range(run.size() - 1):
		var from := Vector2(run[i][0], run[i][1])
		var to := Vector2(run[i + 1][0], run[i + 1][1])
		var near: Vector2 = b.seg_closest(at, from, to)
		var long := from.distance_to(to)
		var stands := KENNEL_RUN.within(past + near.y * long, b.z["kilfarrow"]["gutter_water"])
		out = maxf(out, 0.85 * stands * (1.0 - smoothstep(0.3, 0.8, near.x)))
		past += long
	return out


func _worn(x: float, y: float) -> float:
	## 1 on the crown of the worn ways (the layout's "worn" chains; a fourth number
	## there makes it paler), 0 off them, with a wandering edge. It keeps the ground
	## under the hero and the fights pale (#214).
	var p := Vector2(x, y)
	var out := 0.0
	var wander: float = b.noise.get_noise_2d(x * 2.6 + 90.0, y * 2.6) * 1.3
	for chain in _chains():
		for i in range(chain.size() - 1):
			var from: Array = chain[i]
			var to: Array = chain[i + 1]
			var near: Vector2 = b.seg_closest(p, Vector2(from[0], from[1]), Vector2(to[0], to[1]))
			var past := near.x + wander - lerpf(from[2], to[2], near.y)
			var pale := lerpf(
				from[3] if from.size() > 3 else 1.0, to[3] if to.size() > 3 else 1.0, near.y
			)
			out = maxf(out, smoothstep(1.3, -1.1, past) * pale)
	return out


func _chains() -> Array:
	return b.z["kilfarrow"]["worn"]


func _pack_uv2(paved: float, soot: float, worn: float) -> Vector2:
	## Paving, then soot above zero and wear below it (town_ground.gdshader).
	return Vector2(paved, soot - worn * (1.0 - soot))


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	_find_gate(builder)
	var walk: float = b.sd_walk[b.idx(x, y)]
	var at := _town(x, y)
	var paved := smoothstep(1.2, -0.9, walk) * smoothstep(-5.5, -3.0, at.y)
	paved *= lerpf(1.0, 0.8, smoothstep(9.0, 15.0, absf(at.x)))
	var soot := 0.0
	for q in [[10.8, -23.4, 4.0], [10.0, 9.6, 5.6], [-14.4, 35.8, 3.2], [15.4, 32.4, 2.0]]:
		soot = maxf(soot, 1.0 - smoothstep(q[2] * 0.4, q[2], at.distance_to(Vector2(q[0], q[1]))))
	return _pack_uv2(paved, soot, _worn(x, y))


func tune_terrain_material(m: ShaderMaterial) -> void:
	super(m)
	# Smoother than the rest, hardly paler, and still wet: M likes this street dark
	# (2026-12-21), and dark ground is where the hero's own light shows him best (#343).
	# At L* 33 to 38 that light is in two minds, so the way stays below it.
	m.set_shader_parameter("worn_stone", Color(0.33, 0.315, 0.3))
	m.set_shader_parameter("chippings", Color(0.3, 0.277, 0.24))
	m.set_shader_parameter("way_dry", WAY_DRY)


func _lay_mirror() -> void:
	## Rain on the street shows what stands behind it (town_mirror.gdshader).
	var ground := load(b.out_dir + "/terrain_material.res") as ShaderMaterial
	var env := (b.zroot.get_node("WorldEnvironment") as WorldEnvironment).environment
	var dusk := env.sky.sky_material as ProceduralSkyMaterial
	var m := ShaderMaterial.new()
	m.shader = MIRROR
	m.set_shader_parameter("way_dry", WAY_DRY)
	m.set_shader_parameter("sky_color", dusk.sky_horizon_color.lerp(dusk.sky_top_color, 0.35))
	_mirror_flames(m)
	ground.next_pass = b.save_res(m, "street_mirror")
	b.save_res(ground, "terrain_material")


func _mirror_flames(m: ShaderMaterial) -> void:
	## Hands the mirror the flames that burn low beside paved ground: each one's image
	## falls down the screen from it (town_mirror.gdshader).
	var foot := PackedVector4Array()
	var form := PackedVector4Array()
	foot.resize(MIRRORED_FLAMES)
	form.resize(MIRRORED_FLAMES)
	var n := 0
	for f: Array in light.flames:
		var at: Vector3 = f[0]
		var tip: float = at.y + f[1].y - b.h_at(at.x, -at.z)
		var image := Vector2(at.x, -at.z) + Vector2(1, -1) * tip * 0.5
		if n < MIRRORED_FLAMES and _town(image.x, image.y).y > -1.0 and tip < 4.0:
			foot[n] = Vector4(at.x, at.y, at.z, 1.0)
			form[n] = f[1]
			n += 1
	m.set_shader_parameter("flame_foot", foot)
	m.set_shader_parameter("flame_form", form)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	light.tune_environment(env, sky, sun)


# --- materials --------------------------------------------------------------------


func _shader_mat(key: String, path: String) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/world/%s.gdshader" % path)
		m.set_shader_parameter("focus_distance", b.camera_distance())
		b.save_res(m, key)
		_mats[key] = m
	return _mats[key]


func stone_mat(opens: bool) -> Material:
	if opens:
		return _shader_mat("town_stone_open_material", "town_stone_open")
	return _shader_mat("town_stone_material", "town_stone")


func glass_mat(opens: bool) -> Material:
	var key := "town_pane_%s" % ("open" if opens else "shut")
	var m := _shader_mat(key, "town_pane")
	m.set_shader_parameter("cut_open", opens)
	return b.save_res(m, key)


# --- build --------------------------------------------------------------------------


func build(builder: Object) -> void:
	_find_gate(builder)
	kit = KIT.new(b)
	drift.seed = int(b.z["seed"]) + 55
	drift.frequency = 0.075
	drift.fractal_octaves = 2
	marks = LANDMARKS.new(b, kit)
	# As dark and wet as the cobbles they lie in: beside pale flags the hero was lost (#214).
	marks.waypoint_flags = 0.35
	var town: Dictionary = b.z["kilfarrow"]
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	var houses := HOUSES.new(self)
	var works := WORKS.new(self)
	var yard := YARD.new(self)
	for c in town["cabins"]:
		houses.house(props, c)
	for i in range(town["walls"].size()):
		houses.wall(props, town["walls"][i], false, i)
	for i in range(town["town_wall"].size()):
		works.town_wall(props, town["town_wall"][i], i)
	for i in range(town["wall_towers"].size()):
		works.wall_tower(props, town["wall_towers"][i], i)
	for i in range(town["precinct_wall"].size()):
		works.precinct_wall(props, town["precinct_wall"][i], i)
	works.bridge(props, b.z["togher"][0])
	for i in range(town["props"].size()):
		yard.prop(props, town["props"][i], i)
	for lm in b.z["landmarks"]:
		if works.has_method(lm["kind"]):
			works.call(lm["kind"], props, lm["id"], lm["pos"])
		else:
			yard.landmark(props, lm)
	_briar(props, town["briar"])
	var foliage: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	_plant_wood(foliage)
	_plant_field(foliage)
	_plant_ivy(foliage)
	FOLK.new(b).build(b.add(b.zroot, Node3D.new(), "Folk"))
	b.call("_build_waypoint_stone", props)


func waypoint_mesh() -> Mesh:
	## The town's own stone. The abbey keeps the holed pillar of the wood.
	if not b.z.has("kilfarrow"):
		return super()
	return b.save_res(
		WAYSTONE.new().mesh(stone_mat(false), glass_mat(false)), "mesh_waypoint_stone"
	)


func _seat_waypoint_ember() -> void:
	super()
	if b.z.has("kilfarrow"):
		b.zroot.get_node("Props/WaypointStone/Ember").position = WAYSTONE.EMBER_AT


func build_atmosphere(builder: Object, holder: Node) -> void:
	_find_gate(builder)
	_seat_waypoint_ember()
	light.build_fires(b, holder)
	_lay_mirror()
	var rain := WEATHER.new()
	rain.b = b
	rain.call("_build_rain", holder)
	# Kilfarrow's rain is a drizzle: fewer drops, half as bright as on the coast.
	for node in holder.get_children():
		if String(node.name).begins_with("Rain_"):
			(node as GPUParticles3D).amount = 620
	var streak := load(b.out_dir + "/rain_streak.res") as QuadMesh
	(streak.material as ShaderMaterial).set_shader_parameter("strength", 0.42)
	b.save_res(streak, "rain_streak")
	_ground_mist(holder)
	_leaf_fall(holder)
	_moths(holder)
	_gather_shadows()


func _gather_shadows() -> void:
	## Every lamp that casts shadows draws each thing in its reach again, one by one, and
	## a market is made of small things. So what stands still casts its shadow as part of
	## one plain mesh for each patch of town. Houses, walls and landmarks are few, or
	## open before the hero, and keep their own; so does whatever is cut out of a card.
	var patches := {}
	var props: Node = b.zroot.get_node("Props")
	for body in props.get_children() + b.zroot.get_node("Folk").get_children():
		var id := String(body.name)
		var briar := id.begins_with("Briar")
		if not (briar or id.begins_with("P") or body.get_parent() != props):
			continue
		if id.begins_with("PrecinctWall"):
			continue
		var casts := body.get_node_or_null("Shadow") as MeshInstance3D
		var drawn := body.get_node("Mesh") as MeshInstance3D
		if casts == null:
			casts = drawn
		var cell := Vector2i(
			(body as Node3D).position.x / PATCH, (body as Node3D).position.z / PATCH
		)
		if not patches.has(cell):
			patches[cell] = [PackedVector3Array(), PackedInt32Array()]
		var into: Transform3D = (body as Node3D).transform * casts.transform
		# Of a briar only the canes (its first surface): leaves are cards.
		for s in range(1 if briar else casts.mesh.get_surface_count()):
			_add_shade(patches[cell], casts.mesh.surface_get_arrays(s), into)
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if casts != drawn:
			DirAccess.remove_absolute(casts.mesh.resource_path)
			casts.free()
	var holder: Node = b.add(b.zroot, Node3D.new(), "Shade")
	for cell: Vector2i in patches:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = patches[cell][0]
		arrays[Mesh.ARRAY_INDEX] = patches[cell][1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var id := "%d_%d" % [cell.x, -cell.y]
		var mi := MeshInstance3D.new()
		mi.mesh = b.save_res(mesh, "shade_%s" % id)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		b.add(holder, mi, "Shade_%s" % id)
	# The ground lies under every lamp: it has nothing to throw a shadow on.
	for piece in b.zroot.get_node("Terrain").find_children("*", "MeshInstance3D", true, false):
		(piece as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_shade(patch: Array, from: Array, into: Transform3D) -> void:
	## Adds one surface to a patch, its corners shared: a shadow needs places only.
	var points: PackedVector3Array = into * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index := PackedInt32Array()
	if from[Mesh.ARRAY_INDEX] != null:
		index = from[Mesh.ARRAY_INDEX]
	else:
		index = PackedInt32Array(range(points.size()))
	var seen := {}
	for i in index:
		var key := points[i].snapped(Vector3.ONE * 0.002)
		if not seen.has(key):
			seen[key] = (patch[0] as PackedVector3Array).size()
			patch[0].append(points[i])
		patch[1].append(seen[key])


func _leaf_fall(holder: Node) -> void:
	for q in [
		["Wood", 0.0, -40.0, 16.0, 40],
		["Pasture", 0.0, -20.0, 15.0, 26],
		["Market", 0.0, 28.0, 15.0, 22],
		["Alms", 0.0, 43.0, 10.0, 16]
	]:
		var p := _gate + Vector2(q[1], q[2])
		var at: Vector3 = b.w3(p.x, p.y, float(b.h_at(p.x, p.y)) + 5.0)
		var name := "LeafFall_%s" % q[0]
		b.call(
			"_particles",
			holder,
			name,
			at,
			Vector3(q[3], 3.0, 9.0),
			q[4],
			Color(0.3, 0.2, 0.14),
			0.0,
			11.0,
			Vector3(0.35, -0.6, 0.15),
			0.1
		)
		var fall := holder.get_node(name) as GPUParticles3D
		var turn := fall.process_material as ParticleProcessMaterial
		turn.angle_max = 360.0
		turn.angular_velocity_min = -90.0
		turn.angular_velocity_max = 90.0
		var quad := fall.draw_pass_1 as QuadMesh
		var m := quad.material as StandardMaterial3D
		m.emission_enabled = false
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.albedo_texture = _petal_picture()


func _petal_picture() -> Texture2D:
	## One fallen petal or leaf, soft-edged and notched, so what drifts down is not a
	## square.
	var img := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for py in range(32):
		for px in range(32):
			var u := (px - 15.5) / 15.5
			var v := (py - 15.5) / 15.5
			var half := 0.62 * sqrt(maxf(1.0 - v * v, 0.0)) * (0.75 - 0.3 * v)
			var notch := 0.3 * smoothstep(0.55, 1.0, -v) * smoothstep(0.35, 0.0, absf(u))
			var inside := smoothstep(0.0, 0.16, half - absf(u) - notch)
			var shade := 0.72 + 0.28 * smoothstep(-0.6, 0.6, u + v * 0.4)
			img.set_pixel(px, py, Color(shade, shade, shade, inside))
	img.generate_mipmaps()
	return b.save_res(ImageTexture.create_from_image(img), "petal_picture")


func _moths(holder: Node) -> void:
	## Pale moths round the street lanterns; violet pollen under the briar.
	var i := 0
	for q in sources:
		if not q[0] in ["lantern", "stall_lantern", "bloom"]:
			continue
		var bloom: bool = q[0] == "bloom"
		b.call(
			"_particles",
			holder,
			"%s%02d" % ["Pollen" if bloom else "Moths", i],
			q[1],
			Vector3(1.6, 1.0, 1.6) if bloom else Vector3(0.4, 0.3, 0.4),
			14 if bloom else 5,
			Color(0.6, 0.42, 1.0) if bloom else Color(0.75, 0.62, 0.42),
			2.2 if bloom else 0.7,
			6.0 if bloom else 2.5,
			Vector3(0.08, -0.12, 0.05) if bloom else Vector3(0.1, 0.12, 0.1),
			0.04
		)
		i += 1


# --- briar and leaf --------------------------------------------------------------------


func _briar(holder: Node, canes: Array) -> void:
	## The Abbess's briar: roots behind her wall and heaves over it onto the town.
	for i in range(canes.size()):
		var c: Array = canes[i]
		kit.rng.seed = 700 + i
		rng.seed = 900 + i
		var at := _town(c[0], c[1])
		var wood: SurfaceTool = kit.begin()
		var leaves: SurfaceTool = kit.begin()
		var glow: SurfaceTool = kit.begin()
		var foot := Vector3(c[0], b.h_at(c[0], c[1]), -float(c[1]))
		var out := Vector3(c[2], 0, -float(c[3])).normalized()
		var reach: float = c[4]
		var crawls := at.y < -10.0
		var heads := []
		for k in range(7 if crawls else 10):
			var side := out.cross(Vector3.UP) * rng.randf_range(-1.5, 1.5)
			var turn := out.rotated(Vector3.UP, rng.randf_range(-0.55, 0.55))
			var far := reach * rng.randf_range(0.5, 1.0)
			var thick := rng.randf_range(0.035, 0.1)
			if crawls:
				kit.cane(wood, leaves, glow if c[5] else null, side, turn, far, thick)
				heads.append(foot + side + turn * far * 0.5 + Vector3(0, 1.0, 0))
				continue
			var wall_top := 4.6 if at.y > 0.0 else 5.6
			if absf(at.x) < 6.0:
				far *= 0.6
			var pts := _heave(side, turn, far, wall_top, at.y > 0.0)
			_thorn(wood, leaves, glow if c[5] else null, pts, thick)
			heads.append(foot + pts[6])
		var parts := [
			[wood, kit.thorn_mat()], [leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]
		]
		if c[5]:
			parts.append([glow, kit.bloom_mat()])
			sources.append(["bloom", heads[0]])
		var mesh: Mesh = kit.save(parts, "briar_%02d" % i)
		b.call("_prop_body", holder, "Briar_%02d" % i, mesh, Transform3D(Basis(), foot))


func _heave(start: Vector3, out: Vector3, reach: float, wall: float, over: bool) -> Array:
	## The line of one cane: up behind the wall, over its top and down the far side
	## (over), or up the face from the ditch bank.
	var pts := []
	var peak := wall + rng.randf_range(0.3, 1.9)
	var end := rng.randf_range(0.6, 3.4) if over else wall * rng.randf_range(0.5, 1.05)
	var knock := out.cross(Vector3.UP) * rng.randf_range(-0.9, 0.9)
	for i in range(12):
		var t := i / 11.0
		var h := lerpf(-0.2, end, t) + 4.0 * (peak - end * 0.5) * t * (1.0 - t)
		if not over:
			h = lerpf(-0.2, end, smoothstep(0.0, 0.9, t)) + sin(t * PI) * 0.7
		pts.append(start + out * reach * t + knock * sin(t * 5.0) * 0.35 + Vector3(0, h, 0))
	return pts


func _thorn(
	wood: SurfaceTool, leaves: SurfaceTool, glow: SurfaceTool, pts: Array, thick: float
) -> void:
	var radii := []
	for i in range(pts.size()):
		radii.append(thick * lerpf(1.0, 0.25, i / (pts.size() - 1.0)))
	kit.tube(wood, pts, radii, {"moss": -0.4, "sides": 5})
	for i in range(1, pts.size() - 1):
		for j in range(3):
			var n := Vector3(
				rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)
			)
			n = n.normalized()
			var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], rng.randf())
			kit.tube(
				wood,
				[p, p + n * maxf(thick * 3.0, 0.16)],
				[thick * 0.5, 0.002],
				{"moss": -0.4, "sides": 3}
			)
		if rng.randf() < 0.5:
			var n := Vector3(rng.randf_range(-1, 1), 0.6, rng.randf_range(-1, 1)).normalized()
			kit.card(
				leaves,
				pts[i],
				n,
				n.cross(Vector3(0.3, 0.2, 1)),
				{
					"cell": KIT.BRAMBLE,
					"w": 0.4,
					"h": 0.4,
					"tint": Color(0.17, 0.1, 0.13).lerp(Color(0.33, 0.12, 0.1), rng.randf()),
					"normal": Vector3.UP
				}
			)
		if glow != null and rng.randf() < 0.3:
			kit.flower(glow, pts[i] as Vector3 + Vector3.UP * thick, rng.randf_range(0.06, 0.12))


func _solid_near(x: float, y: float, r: float) -> bool:
	## Inside or against a house, a wall or the church.
	var at := _town(x, y)
	if absf(at.y) < 1.4 + r or absf(at.y - 48.0) < 0.9 + r:
		return true
	if at.y > 49.0 and at.y < 66.0 + r and absf(at.x) < 21.0 + r:
		return true
	for c in b.z["kilfarrow"]["cabins"]:
		var half := maxf(c["size"][0], c["size"][1]) * 0.5
		if Vector2(c["pos"][0], c["pos"][1]).distance_to(Vector2(x, y)) < half + 0.6 + r:
			return true
	return _landmark_near(x, y, 2.0 + r)


func _plant_wood(holder: Node) -> void:
	## Doirewood's last trees, thinning to the pasture; thorns and saplings in the
	## back plots and behind the abbey.
	var oaks := [
		_oak_pair("oak_russet", 11, 9.5, {"tints": KIT.RUSSET, "leaves": 0.72, "moss": 0.9}),
		_oak_pair(
			"oak_olive", 12, 10.5, {"tints": KIT.OLIVE, "leaves": 0.8, "moss": 0.95, "ivy": 1.0}
		),
		_oak_pair("oak_bare", 13, 9.0, {"tints": KIT.RUSSET, "leaves": 0.22, "moss": 0.8}),
	]
	var saplings := [
		kit.sapling("sapling_a", 31, 2.6, KIT.RUSSET), kit.sapling("sapling_b", 32, 3.6, KIT.OLIVE)
	]
	var oak_x := [[], [], []]
	var sap_x := [[], []]
	var stood: Array[Vector2] = []
	rng.seed = int(b.z["seed"]) + 100
	var spots := _spread(
		2.4,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			var at := _town(x, y)
			if s < 1.6 or not _dry(x, y, 1.0) or _solid_near(x, y, 0.8):
				return 0.0
			if at.y > 0.0:
				return 0.8 if at.y > 68.0 else 0.13
			var wood := smoothstep(-26.0, -37.0, at.y)
			return (
				maxf(wood, smoothstep(17.0, 26.0, absf(at.x)) * 0.9)
				* (0.9 if at.y < -13.0 else 0.0)
			)
	)
	for p in spots:
		var top := _sight_top(p.x, p.y, 3.0)
		var crowded := stood.any(func(q: Vector2) -> bool: return q.distance_to(p) < 4.0)
		var town := _town(p.x, p.y).y > 0.0 and _town(p.x, p.y).y < 66.0
		if not crowded and not town and top > 2.4 and rng.randf() < (0.35 if top < 60.0 else 0.8):
			stood.append(p)
			_put(oak_x[rng.randi_range(0, 2)], p.x, p.y, rng.randf_range(0.8, 1.1), 0.1, top)
			continue
		top = _sight_top(p.x, p.y, 1.0)
		if top > 0.8 and rng.randf() < 0.6:
			_put(sap_x[rng.randi_range(0, 1)], p.x, p.y, rng.randf_range(0.7, 1.1), 0.05, top)
	for k in range(3):
		_scatter_shaded(holder, "Oak%d" % k, oaks[k][0], oaks[k][1], [oak_x[k], oak_x[k]])
	for k in range(2):
		_scatter(holder, "Sapling%d" % k, saplings[k], sap_x[k])
	print("oaks %d, saplings %d" % [stood.size(), sap_x[0].size() + sap_x[1].size()])


func _plant_field(holder: Node) -> void:
	## Long unmown grass, docks and bracken in the pasture; weeds against every wall.
	var pale := [Color(0.25, 0.28, 0.14), Color(0.34, 0.32, 0.19), Color(0.19, 0.24, 0.12)]
	var long: Mesh = kit.grass(
		"pasture_grass",
		72,
		{"cells": KIT.GRASS, "tints": pale, "count": 5, "size": 0.62, "spread": 0.22, "wide": 1.3}
	)
	var short: Mesh = kit.grass(
		"town_grass",
		61,
		{"cells": KIT.GRASS, "tints": pale, "count": 4, "size": 0.34, "spread": 0.16, "wide": 1.3}
	)
	var rush: Mesh = kit.grass(
		"rushes",
		71,
		{
			"cells": [KIT.RUSH, KIT.GRASS[0]],
			"tints": pale,
			"count": 4,
			"size": 1.05,
			"spread": 0.14,
			"wide": 0.8
		}
	)
	var fern: Mesh = kit.fronds(
		"bracken_b",
		42,
		{
			"cells": KIT.BRACKEN,
			"tints": [Color(0.32, 0.2, 0.145), Color(0.26, 0.155, 0.12)],
			"count": 7,
			"length": 0.95,
			"rise": 0.6,
			"flat": 0.5
		}
	)
	var weed: Mesh = kit.low_shrub(
		"yard_weeds", 44, KIT.IVY, [Color(0.17, 0.22, 0.1), Color(0.24, 0.24, 0.12)], 0.5
	)
	var out := {"LongGrass": [], "TownGrass": [], "Rushes": [], "Bracken": [], "Weeds": []}
	rng.seed = int(b.z["seed"]) + 300
	var spots := _spread(
		0.5,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s > 20.0 or not _dry(x, y, -0.2) or b.field_at(b.sd_plank, x, y) < 1.0:
				return 0.0
			var at := _town(x, y)
			var road: float = b.field_at(b.road, x, y)
			var patch := 0.5 + 0.5 * drift.get_noise_2d(x * 2.0, y * 2.0)
			if at.y > 1.0:
				if s < 0.15 or _solid_near(x, y, -0.7):
					return 0.0
				return smoothstep(2.6, 0.2, s) * 0.55 + patch * 0.28
			return (1.0 - smoothstep(0.08, 0.4, road)) * (0.35 + 0.75 * patch)
	)
	for p in spots:
		var at := _town(p.x, p.y)
		var pool: float = b.field_at(b.sd_pool, p.x, p.y)
		var roll := rng.randf()
		if _worn(p.x, p.y) > 0.3 + 0.5 * roll:
			continue
		if pool < 1.2:
			if roll < 0.45:
				_put(out["Rushes"], p.x, p.y, rng.randf_range(0.6, 1.2))
		elif at.y > 1.0:
			_put(out["TownGrass" if roll < 0.7 else "Weeds"], p.x, p.y, rng.randf_range(0.6, 1.2))
		elif at.y < -33.0 and _floor_sd(p.x, p.y) > 0.3 and roll < 0.45:
			_put(out["Bracken"], p.x, p.y, rng.randf_range(0.6, 1.1))
		else:
			# Tall in drifts, cropped short between them; bracken creeping back in.
			var drifted := smoothstep(-0.25, 0.4, drift.get_noise_2d(p.x * 1.3 + 90.0, p.y * 1.3))
			var tall := lerpf(0.45, 1.5, drifted) * rng.randf_range(0.75, 1.2)
			if drift.get_noise_2d(p.x * 1.1 + 400.0, p.y * 1.1) > 0.22 and roll < 0.3:
				if _floor_sd(p.x, p.y) > -0.8:
					_put(out["Bracken"], p.x, p.y, rng.randf_range(0.5, 0.95))
			elif roll < 0.35 + 0.65 * drifted:
				_put(out["LongGrass" if drifted > 0.3 else "TownGrass"], p.x, p.y, tall)
	# Tufts the layout asks for by place: the rest are dealt again with every change.
	for q: Array in b.z["kilfarrow"].get("weeds", []) if b.z.has("kilfarrow") else []:
		_put(out[q[3]], q[0], q[1], q[2])
	var meshes := {
		"LongGrass": long, "TownGrass": short, "Rushes": rush, "Bracken": fern, "Weeds": weed
	}
	var total := 0
	for k in out:
		total += (out[k] as Array).size()
		_scatter(holder, k, meshes[k], out[k], false)
	print("field cover %d" % total)


func _plant_ivy(holder: Node) -> void:
	## Sheets of ivy on the town's south face, the precinct wall and the church.
	kit.rng.seed = 95
	var leaves: SurfaceTool = kit.begin()
	for k in range(70):
		var u: float = kit.rng.randf_range(-1.0, 1.0)
		var v: float = kit.rng.randf()
		if absf(u) > 1.0 - 0.6 * v:
			continue
		var up := Vector3(kit.rng.randf_range(-0.7, 0.7), -1.0, 0.25).normalized()
		kit.card(
			leaves,
			Vector3(u * 1.5, v * 3.2, 0.05 + 0.1 * kit.rng.randf()),
			up,
			up.cross(Vector3.BACK),
			{
				"cell": KIT.IVY,
				"w": 0.55,
				"h": 0.55,
				"tint": Color(0.13, 0.17, 0.09).lerp(Color(0.24, 0.13, 0.1), kit.rng.randf() * 0.6),
				"normal": (Vector3.BACK + Vector3.UP * 0.5).normalized()
			}
		)
	var mesh: Mesh = kit.save(
		[[leaves, kit.leaf_mat("ivy_cards", 0.01, false, 0.85, 0.12)]], "ivy_sheet"
	)
	var list := []
	rng.seed = 96
	for x in range(-50, 56, 2):
		if absf(x) > 5.5 and rng.randf() < 0.55:
			list.append(_ivy_at(x + rng.randf(), 0.93, rng.randf_range(0.7, 1.5)))
		if absf(x) > 4.5 and rng.randf() < 0.5:
			list.append(_ivy_at(x + rng.randf(), -47.42, rng.randf_range(0.6, 1.25)))
	_scatter(holder, "Ivy", mesh, list, false)


func _ivy_at(x: float, south: float, size: float) -> Array:
	var p := _gate + Vector2(x, -south)
	var h: float = b.h_at(p.x, p.y)
	return [Transform3D(Basis().scaled(Vector3(size, size, 1.0)), b.w3(p.x, p.y, h - 0.1)), 99.0]
