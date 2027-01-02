extends RefCounted
## Act 3 dresser: the old Atlantic oakwood of Doirewood (World & Levels tool, not
## shipped). build_zone.gd calls it for the ground weights, the light, the
## planting, the landmarks and the extra atmosphere; wood_kit.gd grows the meshes.
##
## The planting follows one rule, so the wood can be dense without hiding a
## fight: _sight_top() works out, for any spot, the height above which a plant
## would cover walkable ground from the fixed camera. Every tree carries that
## height, and the shaders' cutaway may only touch what is above it.
##
## Reference: concept pack 2026-12-20-act3-doirewood-arrival (views 02 and 03).
## Original work.

const KIT := preload("res://tools/world/levels/wood_kit.gd")
const LANDMARKS := preload("res://tools/world/levels/oakwood_landmarks.gd")
## How many circles of darker ground the floor's shader holds.
const DIM_SPOTS := 40
const FLOOR_SHADER := "res://assets/shaders/world/wood_floor.gdshader"
const TEX := "res://assets/textures/world/oakwood/"
## Tangent of the camera's pitch: a line of sight drops this much per metre.
const SIGHT_SLOPE := 0.7071
## How far toward the camera's view a tall plant can still hide the floor.
const SIGHT_REACH := 30.0
## Ground is dressed this far from the floor; the frame shows no further.
const DRESS_REACH := 24.0
## Side of the square patches plants are drawn in, by weight, metres.
const HEAVY_CHUNK := 14.0
const MIDDLE_CHUNK := 24.0
const LIGHT_CHUNK := 40.0
const FOLIAGE_LAYER := 2
const ROAD := preload("res://tools/world/levels/oakwood_road.gd")
const BOG := preload("res://tools/world/levels/oakwood_bog.gd")
## The places along the road with a story of their own, each under its own key in the
## layout and in a script of its own.
const PLACES := {
	"cave_terrace": preload("res://tools/world/levels/oakwood_cave.gd"),
	"well_round": preload("res://tools/world/levels/oakwood_well.gd"),
	"old_glade": preload("res://tools/world/levels/oakwood_glade.gd"),
	"burners_camp": preload("res://tools/world/levels/oakwood_camps.gd"),
}

var b: Object
var kit: RefCounted
var rng := RandomNumberGenerator.new()
var drift := FastNoiseLite.new()
## Road past the exit, which the walk mask does not know about.
var road_on: Array[Vector2] = []
var marks: RefCounted
var road: RefCounted
var bog: RefCounted
## Whether the dusk mist stands between this zone's trees (wood_haze.gdshaderinc).
var misty := false

# --- hooks: ground and light ------------------------------------------------


func terrain_shader() -> Shader:
	return load(FLOOR_SHADER) as Shader


func water_shader() -> Shader:
	return load("res://assets/shaders/world/still_water.gdshader") as Shader


func tune_terrain_material(m: ShaderMaterial) -> void:
	for k in ["litter", "moss", "mud"]:
		m.set_shader_parameter(k + "_tex", load("%sfloor_%s.webp" % [TEX, k]))


func _dim_the_way() -> void:
	## "dim_ground": where open ground came out as pale as the hero who stands on it.
	var m := load(b.out_dir + "/terrain_material.res") as ShaderMaterial
	var dim := PackedVector4Array()
	for c: Array in b.z.get("dim_ground", []):
		dim.append(Vector4(c[0], -c[1], c[2], c[3]))
	assert(dim.size() <= DIM_SPOTS, "wood_floor.gdshader has no room for more dim_ground")
	m.set_shader_parameter("dim_count", dim.size())
	dim.resize(DIM_SPOTS)
	m.set_shader_parameter("dim_ground", dim)
	b.save_res(m, "terrain_material")


func terrain_color(builder: Object, x: int, y: int) -> Color:
	## Weights: litter, moss, mud, wetness.
	var i: int = builder.idx(x, y)
	var s: float = builder.sd_walk[i]
	var n: float = builder.noise.get_noise_2d(x * 1.6 + 40.0, y * 1.6) * 0.5 + 0.5
	var road: float = builder.road[i]
	var litter := 0.35 + 0.35 * n
	var moss := 0.75 - 0.5 * n
	if s > 0.0:
		litter = lerpf(litter, 0.6 + 0.3 * n, smoothstep(0.0, 2.0, s))
		moss = lerpf(moss, 0.75 - 0.35 * n, smoothstep(0.0, 2.0, s))
	var mud := smoothstep(0.1, 0.65, road) * 1.15
	# Rain stands in the ruts: long puddles down the hollow road.
	var rut: float = builder.noise2.get_noise_2d(x * 0.9 + 17.0, y * 0.9) * 0.5 + 0.5
	var wet := 0.12 + 0.75 * road * smoothstep(0.35, 0.7, rut)
	var bog: float = builder.bog[i]
	litter *= 1.0 - bog * 0.7
	wet = maxf(wet, bog * 0.45)
	var pv: float = builder.sd_pool[i]
	if pv < 2.0:
		var t := smoothstep(2.0, 0.0, pv)
		mud = maxf(mud, t * 1.2)
		litter *= 1.0 - t
		wet = maxf(wet, t)
	# Ground a big beast has paced to mire ("churned", [x, y, radius, how much]).
	for c in builder.z.get("churned", []):
		var ragged: float = 1.0 + 0.35 * builder.noise2.get_noise_2d(x * 2.1, y * 2.1)
		var far := Vector2(c[0], c[1]).distance_to(Vector2(x, y)) * ragged
		var t: float = smoothstep(c[2], c[2] * 0.35, far) * float(c[3])
		mud = maxf(mud, t * 1.2)
		litter *= 1.0 - t
		moss *= 1.0 - t
		wet = maxf(wet, t * 0.9)
	return Color(litter, moss, mud, clampf(wet, 0.0, 1.0))


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	## Sphagnum, then shade: the floor of the wood goes dark away from the road,
	## so the way on is always the lightest ground in view. It is lit well over the
	## litter's own tone, because dark mobs have to stand out on it (mob_contrast.gd).
	var i: int = builder.idx(x, y)
	var s: float = builder.sd_walk[i]
	var bog: float = builder.bog[i] * (1.0 - 0.7 * float(builder.road[i]))
	bog *= smoothstep(0.2, 1.8, builder.sd_pool[i])
	# Bog moss is the darkest floor in the wood.
	var open_ground := 2.4 + 0.7 * float(builder.bog[i])
	var shade := lerpf(open_ground, 0.55, smoothstep(-1.5, 5.0, s))
	# Years of fires have burnt the ground black round the charcoal clamp.
	for lm in builder.z["landmarks"]:
		if lm["kind"] == "charcoal_platform":
			var far := Vector2(lm["pos"][0], lm["pos"][1]).distance_to(
				Vector2(x, y) + Vector2(drift.get_noise_2d(x * 9.0, y * 9.0), 0.0) * 2.0
			)
			shade *= lerpf(0.25, 1.0, smoothstep(2.4, 5.0, far))
	for c in builder.z.get("churned", []):
		var far := Vector2(c[0], c[1]).distance_to(Vector2(x, y))
		shade *= 1.0 - 0.3 * float(c[3]) * smoothstep(c[2], c[2] * 0.35, far)
	# Below 0 the same number says how deep in the misty wood this is.
	return Vector2(bog if bog > 0.0 else -_deep_in(s), shade)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# After sundown: a cold blue wood under a last bar of rose light.
	sky.sky_top_color = Color(0.2, 0.24, 0.38)
	sky.sky_horizon_color = Color(0.62, 0.48, 0.52)
	env.ambient_light_color = Color(0.36, 0.44, 0.6)
	env.ambient_light_sky_contribution = 0.3
	env.ambient_light_energy = 1.5
	env.tonemap_exposure = 1.3
	env.ssao_radius = 1.0
	env.ssao_intensity = 2.6
	env.ssao_light_affect = 0.35
	env.fog_density = 0.0006
	env.fog_height_density = 0.03
	env.volumetric_fog_density = 0.0012
	env.adjustment_saturation = 0.92
	env.adjustment_contrast = 1.08
	sun.rotation_degrees = Vector3(-30.0, -78.0, 0.0)
	sun.light_color = Color(0.85, 0.72, 0.76)
	# Low sun rakes the floor but not the side of the hero the camera sees, so it is kept
	# under the sky's own light: sunlit ground was as bright as he is.
	sun.light_energy = 0.95
	sun.light_specular = 0.25
	sun.shadow_blur = 1.6
	# Dusk light creeps round the trunks: shade on the road is dim, never a hole.
	sun.shadow_opacity = 0.8
	# One shadow split: the fixed orthographic camera sees one depth band, so more
	# splits only draw the wood again.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# The ground at the top of the frame is 53 m from the camera: shade no further.
	sun.directional_shadow_max_distance = 57.0
	sun.directional_shadow_fade_start = 0.95


func _light_crossings() -> void:
	## The oakwood's floor is darker than the bare banks the shared rushlights were set
	## for: each crossing keeps a pool of warm light on its bank (QA on PR 170). Its middle
	## is held down, because the way runs an arm's length past it.
	for n in (b.zroot as Node).find_children("LampLight_*", "OmniLight3D", true, false):
		var lamp := n as OmniLight3D
		lamp.light_energy = 2.4
		lamp.omni_range = 8.0
		lamp.omni_attenuation = 0.9


func _light_kern_fire(holder: Node) -> void:
	## The shared lamp sits down among the logs, which shade it: lift it into the flames,
	## toward the camera, so the clearing is lit by the fire. The wood round it casts no
	## shade from it, only the sun's: redrawing every oak for one fire doubled the frame.
	for n in holder.get_parent().find_children("Light*", "OmniLight3D", true, false):
		var lamp := n as OmniLight3D
		if String(lamp.get_meta("why", "")) != "Kern fire":
			continue
		lamp.position += Vector3(0.6, 0.9, 0.6)
		lamp.light_energy = 7.0
		lamp.omni_range = 15.0
		lamp.omni_attenuation = 1.5
		lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		lamp.shadow_caster_mask = 1


# --- hooks: planting --------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	kit = KIT.new(b)
	road = ROAD.new(b, kit)
	misty = true
	drift.seed = int(b.z["seed"]) + 55
	drift.frequency = 0.075
	drift.fractal_octaves = 2
	var ex: Array = b.z["markers"]["exit"]
	for k in range(5):
		road_on.append(Vector2(ex[0] + k * 6.0, ex[1] + k * 0.8))
	var holder: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	_dim_the_way()
	_plant_trees(holder)
	_plant_banks(holder)
	_plant_floor(holder)
	bog = BOG.new(b, self)
	_plant_rushes(holder)
	bog.build(holder)
	_float_leaves(holder)
	_cut_banks(holder)
	_pave_road(holder)
	_plant_thorn(holder)
	marks = LANDMARKS.new(b, kit)
	b._build_props()
	for key: String in PLACES:
		if b.z.has(key):
			(PLACES[key].new(b, self) as RefCounted).build(b.zroot.get_node("Props"))
			_stand_solid(key)
	_light_crossings()


func _stand_solid(key: String) -> void:
	## Plain round colliders for what a place has standing on its floor ("bodies":
	## [x, y, radius]), so he can't be steered through it by hand.
	var body := StaticBody3D.new()
	body.collision_layer = b.LAYER_WORLD
	body.collision_mask = 0
	b.add(b.zroot.get_node("Props"), body, "Solid_" + key)
	for s: Array in b.z[key].get("bodies", []):
		var post := CollisionShape3D.new()
		post.shape = b._cyl(s[2], 2.0)
		post.position = b.w3(s[0], s[1], float(b.h_at(s[0], s[1])) + 0.9)
		b.add(body, post, "Round%d" % body.get_child_count())


func _deep_in(s: float) -> float:
	## 0 at the road's edge, 1 where the mist between the trees is at its thickest.
	return smoothstep(1.6, 8.5, s)


func _floor_sd(x: float, y: float) -> float:
	var d: float = b.field_at(b.sd_walk, x, y)
	for p in road_on:
		d = minf(d, p.distance_to(Vector2(x, y)) - 3.5)
	return d


func _sight_top(x: float, y: float, half_width: float) -> float:
	## The height above the ground at (x, y) past which a plant this wide starts to
	## cover walkable ground (knee height up) behind it, seen from the camera.
	var top := 99.0
	var off := -half_width
	while off <= half_width + 0.01:
		var d := 0.0
		while d < SIGHT_REACH:
			var px := x + off * 0.7071 - d * 0.7071
			var py := y + off * 0.7071 + d * 0.7071
			if _floor_sd(px, py) <= 0.0:
				var floor_y: float = b.field_at(b.floor_h, px, py)
				top = minf(top, floor_y + 0.45 + d * SIGHT_SLOPE)
				break
			d += 1.0
		off += maxf(half_width * 0.5, 0.5)
	return top - float(b.h_at(x, y))


func _dry(x: float, y: float, margin: float) -> bool:
	return b.field_at(b.sd_pool, x, y) > margin


func _spread(cell: float, chance: Callable) -> Array[Vector2]:
	## Jittered grid over the zone, kept where chance(x, y) says so.
	var out: Array[Vector2] = []
	var y: float = b.by0 + 1.0
	while y < b.by1 - 1.0:
		var x: float = b.bx0 + 1.0
		while x < b.bx1 - 1.0:
			var p := Vector2(x, y) + Vector2(rng.randf(), rng.randf()) * cell
			x += cell
			if p.x >= b.bx1 - 1 or p.y >= b.by1 - 1:
				continue
			var c: float = chance.call(p.x, p.y)
			if c > 0.0 and rng.randf() < c:
				out.append(p)
		y += cell
	return out


func _landmark_near(x: float, y: float, r: float) -> bool:
	for lm in b.z["landmarks"]:
		if Vector2(lm["pos"][0], lm["pos"][1]).distance_to(Vector2(x, y)) < r:
			return true
	return false


func _put(list: Array, x: float, y: float, s: float, sink := 0.05, keep := 99.0) -> void:
	var deep := 0.0
	if misty:
		deep = _deep_in(_floor_sd(x, y)) * (1.0 - float(b.field_at(b.bog, x, y)))
	list.append([b._ground_xf(x, y, s, rng.randf() * TAU, sink), keep, deep])


func _scatter(holder: Node, name: String, mesh: Mesh, list: Array, shadows := true) -> void:
	## Like build_zone's _scatter, plus each plant's own cutaway height and how deep it
	## stands in the mist.
	list = list.filter(func(it: Array) -> bool: return not _felled(it[0].origin, name))
	if list.is_empty():
		return
	var by_chunk := {}
	var size := _chunk_size(mesh)
	# Decided for the whole kind: a patch without the numbers would never be cut away.
	var cut := list.any(
		func(it: Array) -> bool: return it[1] < 90.0 or (it.size() > 2 and it[2] > 0.01)
	)
	for item in list:
		var o: Vector3 = (item[0] as Transform3D).origin
		var key := Vector2i(int(o.x / size), int(-o.z / size))
		if not by_chunk.has(key):
			by_chunk[key] = []
		by_chunk[key].append(item)
	for key in by_chunk:
		var items: Array = by_chunk[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = cut
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in range(items.size()):
			mm.set_instance_transform(i, items[i][0])
			if cut:
				mm.set_instance_custom_data(
					i, Color(items[i][1], items[i][2] if items[i].size() > 2 else 0.0, 0, 0)
				)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		# A layer of its own, so a lamp can leave the planting out of its shadows.
		mmi.layers = FOLIAGE_LAYER
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mmi, "%s_%d_%d" % [name, key.x, key.y])


func _felled(at: Vector3, plant: String) -> bool:
	## Whether a place along the road has cleared this spot ("felled": [x, y, radius], or
	## with a fourth entry true for trees alone). Plants are taken out after the dice are
	## rolled, so clearing one spot moves nothing else in the wood.
	var tree := plant.contains("Oak") or plant.begins_with("Holly") or plant.begins_with("Sapling")
	for key: String in PLACES:
		for f: Array in (b.z.get(key, {}) as Dictionary).get("felled", []):
			if f.size() > 3 and f[3] and not tree:
				continue
			if Vector2(at.x - f[0], -at.z - f[1]).length() < f[2]:
				return true
	return false


func _scatter_shaded(holder: Node, name: String, mesh: Mesh, shade: Mesh, lists: Array) -> void:
	## Draws one mesh and casts the shadow of a lighter one. lists: the plants, and
	## those of them whose shade can matter.
	_scatter(holder, name, mesh, lists[0], false)
	_scatter(holder, "Shade" + name, shade, lists[1])
	for n in holder.get_children():
		if String(n.name).begins_with("Shade" + name + "_"):
			(n as GeometryInstance3D).cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			)


func _chunk_size(mesh: Mesh) -> float:
	## A chunk is drawn whole if any of it is in view, so heavy plants go in patches
	## smaller than the screen (32 m across) and grass in a few large ones.
	var corners := 0
	for i in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(i)
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		corners += ids.size()
	if corners > 1200:
		return HEAVY_CHUNK
	return MIDDLE_CHUNK if corners > 600 else LIGHT_CHUNK


func _oak_pair(name: String, seed_i: int, tall: float, o: Dictionary) -> Array:
	var bare := o.duplicate()
	bare["no_twigs"] = true
	return [kit.oak(name, seed_i, tall, o), kit.oak(name + "_shade", seed_i, tall, bare)]


func _plant_trees(holder: Node) -> void:
	var oaks := [
		_oak_pair("oak_russet", 11, 9.5, {"tints": KIT.RUSSET, "leaves": 0.72, "moss": 0.9}),
		_oak_pair(
			"oak_olive", 12, 10.5, {"tints": KIT.OLIVE, "leaves": 0.8, "moss": 0.95, "ivy": 1.0}
		),
		_oak_pair("oak_bare", 13, 9.0, {"tints": KIT.RUSSET, "leaves": 0.22, "moss": 0.8}),
	]
	var hollies := [kit.holly("holly_a", 21, 2.6), kit.holly("holly_b", 22, 3.8)]
	var saplings := [
		kit.sapling("sapling_a", 31, 2.6, KIT.RUSSET), kit.sapling("sapling_b", 32, 3.6, KIT.OLIVE)
	]
	var oak_x := [[], [], []]
	var holly_x := [[], []]
	var sap_x := [[], []]
	rng.seed = int(b.z["seed"]) + 100
	var trunks: Array[Vector2] = []
	var spots := _spread(
		2.6,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s < 1.5 or s > DRESS_REACH or not _dry(x, y, 1.0):
				return 0.0
			return 0.85
	)
	for p in spots:
		if road.off_the_fence(p.x, p.y) < 3.0:
			continue
		var top := _sight_top(p.x, p.y, 3.0)
		var s := _floor_sd(p.x, p.y)
		var crowded := trunks.any(func(q: Vector2) -> bool: return q.distance_to(p) < 3.6)
		# Between the camera and a floor the wood stands thinner and further back;
		# there the bracken and briars carry the bank.
		var camera_side := top < 60.0
		var room := s > (3.8 if camera_side else 3.5)
		if camera_side and rng.randf() < 0.63:
			room = false
		# Drawn from the spot itself, so thinning one lane never re-rolls the rest.
		var chance := absf(fmod(sin(p.x * 12.99 + p.y * 78.23) * 43758.5, 1.0))
		for t in b.z.get("thin_wood", []):  # [x, y, radius, share kept]
			if p.distance_to(Vector2(t[0], t[1])) < t[2] and chance > t[3]:
				room = false
		if not crowded and room and top > 2.2 and not _landmark_near(p.x, p.y, 4.0):
			trunks.append(p)
			var k := rng.randi_range(0, 2)
			if drift.get_noise_2d(p.x, p.y) > 0.25 and k == 0:
				k = 2
			# Trees no one can cut away stand whole; the rest keep what hides nothing.
			_put(oak_x[k], p.x, p.y, rng.randf_range(0.85, 1.15), 0.1, top)
			continue
		top = _sight_top(p.x, p.y, 1.0)
		if _landmark_near(p.x, p.y, 3.0) or (camera_side and rng.randf() < 0.52):
			continue
		if top > 0.9 and rng.randf() < 0.42:
			_put(holly_x[rng.randi_range(0, 1)], p.x, p.y, rng.randf_range(0.7, 1.1), 0.1, top)
		elif top > 0.7 and rng.randf() < 0.6:
			_put(sap_x[rng.randi_range(0, 1)], p.x, p.y, rng.randf_range(0.7, 1.15), 0.05, top)
	for k in range(3):
		_scatter_shaded(holder, "Oak%d" % k, oaks[k][0], oaks[k][1], [oak_x[k], oak_x[k]])
	for k in range(2):
		_scatter(holder, "Holly%d" % k, hollies[k], holly_x[k])
		_scatter(holder, "Sapling%d" % k, saplings[k], sap_x[k])
	print(
		(
			"oaks %d, holly %d, saplings %d"
			% [
				trunks.size(),
				holly_x[0].size() + holly_x[1].size(),
				sap_x[0].size() + sap_x[1].size()
			]
		)
	)


func _plant_banks(holder: Node) -> void:
	var russet := [Color(0.32, 0.2, 0.145), Color(0.26, 0.155, 0.12), Color(0.37, 0.265, 0.185)]
	var green := [Color(0.17, 0.235, 0.12), Color(0.225, 0.27, 0.135), Color(0.14, 0.2, 0.12)]
	var bracken := [
		kit.fronds(
			"bracken_a",
			41,
			{
				"cells": KIT.BRACKEN,
				"tints": russet,
				"count": 9,
				"length": 1.25,
				"rise": 1.1,
				"flat": 0.3
			}
		),
		kit.fronds(
			"bracken_b",
			42,
			{
				"cells": KIT.BRACKEN,
				"tints": russet,
				"count": 7,
				"length": 0.95,
				"rise": 0.6,
				"flat": 0.5
			}
		),
	]
	var fern: Mesh = kit.fronds(
		"fern", 43, {"cells": [KIT.FERN], "tints": green, "count": 9, "length": 0.8, "rise": 0.9}
	)
	var berry: Mesh = kit.low_shrub(
		"bilberry",
		44,
		KIT.IVY,
		[Color(0.2, 0.26, 0.11), Color(0.27, 0.15, 0.12), Color(0.13, 0.18, 0.12)],
		0.8
	)
	var bramble: Mesh = kit.low_shrub(
		"bramble",
		45,
		KIT.BRAMBLE,
		[Color(0.2, 0.24, 0.1), Color(0.3, 0.13, 0.11), Color(0.22, 0.16, 0.12)],
		0.9
	)
	var briars := [kit.briar("briar_a", 46, 7, 1.7, true), kit.briar("briar_b", 47, 5, 1.3, false)]
	var logs := [kit.fallen_log("log_a", 48, 4.6, 0.3), kit.fallen_log("log_b", 49, 3.0, 0.19)]
	var rocks := [
		kit.boulder("boulder_a", 51, Vector3(0.9, 0.65, 0.75)),
		kit.boulder("boulder_b", 52, Vector3(0.5, 0.4, 0.6)),
	]
	var out := {}
	for k in [
		"Bracken0",
		"Bracken1",
		"Fern",
		"Bilberry",
		"Bramble",
		"Briar0",
		"Briar1",
		"Log0",
		"Log1",
		"Boulder0",
		"Boulder1"
	]:
		out[k] = []
	rng.seed = int(b.z["seed"]) + 200
	var spots := _spread(
		1.15,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s < 0.15 or s > DRESS_REACH or not _dry(x, y, 0.8):
				return 0.0
			# Deep in, the mist has it: half as much there is as good as all of it.
			return lerpf(0.95, 0.4, smoothstep(6.0, 13.0, s))
	)
	for p in spots:
		if _landmark_near(p.x, p.y, 1.8) or road.off_the_fence(p.x, p.y) < 1.9:
			continue
		var s := _floor_sd(p.x, p.y)
		var d := drift.get_noise_2d(p.x, p.y)
		var d2 := drift.get_noise_2d(p.x * 1.7 + 300.0, p.y * 1.7)
		var top := _sight_top(p.x, p.y, 0.5)
		var size := rng.randf_range(0.75, 1.25)
		if top < 0.9:
			size *= 0.6
		var roll := rng.randf()
		if roll < 0.022 and s > 1.2 and road.off_the_fence(p.x, p.y) > 4.0:
			_put(out["Log%d" % rng.randi_range(0, 1)], p.x, p.y, rng.randf_range(0.8, 1.2), 0.05)
		elif roll < 0.06:
			_put(out["Boulder%d" % rng.randi_range(0, 1)], p.x, p.y, size * 1.1, 0.12)
		elif d2 > 0.2 and roll < 0.34:
			_put(out["Briar%d" % rng.randi_range(0, 1)], p.x, p.y, size, 0.05)
		elif d > 0.02:
			_put(out["Bracken%d" % (0 if top > 1.0 and rng.randf() < 0.6 else 1)], p.x, p.y, size)
		elif d > -0.22:
			_put(out["Fern" if rng.randf() < 0.6 else "Bilberry"], p.x, p.y, size)
		else:
			_put(out["Bilberry" if rng.randf() < 0.55 else "Bramble"], p.x, p.y, size)
	var meshes := {
		"Bracken0": bracken[0],
		"Bracken1": bracken[1],
		"Fern": fern,
		"Bilberry": berry,
		"Bramble": bramble,
		"Briar0": briars[0],
		"Briar1": briars[1],
		"Log0": logs[0],
		"Log1": logs[1],
		"Boulder0": rocks[0],
		"Boulder1": rocks[1]
	}
	var total := 0
	for k in out:
		total += (out[k] as Array).size()
		_scatter(holder, k, meshes[k], out[k], String(k).begins_with("Log"))
	print("undergrowth %d" % total)


func _cut_banks(holder: Node) -> void:
	## The road's far side, all the way: a worn face of earth and roots. Not on the side
	## toward the camera, where it would show its back.
	var skip := func(x: float, y: float) -> bool:
		return not _dry(x, y, 1.6) or _landmark_near(x, y, 2.4) or road.off_the_fence(x, y) < 1.2
	var banks: Array = road.cut_banks(_floor_sd, skip)
	for k in range(banks.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = banks[k][1]
		mi.position = banks[k][0]
		mi.layers = FOLIAGE_LAYER
		# It faces away from the low sun, in its own shade already.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add(holder, mi, "CutBank%d" % k)
	print("cut bank %d stretches" % banks.size())


func _pave_road(holder: Node) -> void:
	## Flags of the old pilgrim road, in the stretches nobody has robbed of them.
	const KINDS := 3
	var lists := []
	for k in range(KINDS):
		lists.append([])
	var way: Array[Vector2] = []
	for p in b.z["paths"]:
		if p["main"]:
			for q in p["points"]:
				way.append(Vector2(q[0], q[1]))
	rng.seed = int(b.z["seed"]) + 700
	var gone := 0.0
	var laid: Array[Vector3] = []  # x, y and size
	for i in range(way.size() - 1):
		var a := way[i]
		var c := way[i + 1]
		var dir := (c - a).normalized()
		var steps := int(a.distance_to(c) / 0.62)
		for k in range(steps):
			gone += 0.62
			var whole := drift.get_noise_2d(gone * 2.1, 900.0)
			for lane in [-1.35, -0.45, 0.45, 1.35]:
				# Whole stretches, and between them a stray to every few steps.
				var chance := maxf(smoothstep(-0.12, 0.32, whole) * (1.0 - 0.3 * absf(lane)), 0.07)
				if rng.randf() > chance:
					continue
				var p := a + dir * (k + rng.randf_range(-0.2, 0.2)) * 0.62
				p += dir.orthogonal() * (float(lane) + rng.randf_range(-0.12, 0.12))
				if _floor_sd(p.x, p.y) > -0.5 or not _dry(p.x, p.y, 1.4):
					continue
				if b.field_at(b.bog, p.x, p.y) > 0.15 or _landmark_near(p.x, p.y, 1.6):
					continue
				var size := rng.randf_range(0.55, 1.2)
				var close := func(q: Vector3) -> bool:
					return Vector2(q.x, q.y).distance_to(p) < 0.5 * (size + q.z)
				if laid.any(close):
					continue
				laid.append(Vector3(p.x, p.y, size))
				var turn := dir.angle() + rng.randf_range(-0.5, 0.5)
				lists[rng.randi_range(0, KINDS - 1)].append(
					[road.lies_on_ground(p.x, p.y, turn, size), 99.0]
				)
	for k in range(KINDS):
		_scatter(
			holder, "RoadFlag%d" % k, road.flag_mesh("road_flag_%d" % k, 111 + k), lists[k], false
		)
	print("road flags %d" % laid.size())


func _plant_thorn(holder: Node) -> void:
	## Her briar comes down to the road where the layout says ("thorn_banks", [x, y,
	## radius]): heaps on the banks, never where they would stand before the fight.
	var heaps := [
		kit.thicket("thorn_a", 121, {"canes": 14, "mothers": 4, "reach": 2.3}),
		kit.thicket(
			"thorn_b",
			122,
			{"canes": 13, "mothers": 3, "reach": 1.8, "blooms": 2, "bloom_size": 0.6}
		)
	]
	# Her flowers are a glimmer in the dusk here, not lamps as they are round her abbey.
	(kit.bloom_mat() as StandardMaterial3D).emission_energy_multiplier = 0.7
	var lists := [[], []]
	var stood: Array[Vector2] = []
	rng.seed = int(b.z["seed"]) + 800
	var spots := _spread(
		1.0,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s < 0.7 or s > 6.0 or not _dry(x, y, 1.0):
				return 0.0
			for t in b.z.get("thorn_banks", []):
				if Vector2(x, y).distance_to(Vector2(t[0], t[1])) < t[2]:
					return lerpf(0.9, 0.3, smoothstep(1.5, 6.0, s))
			return 0.0
	)
	for p in spots:
		var crowded := stood.any(func(q: Vector2) -> bool: return q.distance_to(p) < 2.1)
		if crowded or _landmark_near(p.x, p.y, 2.5) or _sight_top(p.x, p.y, 1.6) < 1.7:
			continue
		stood.append(p)
		_put(lists[rng.randi_range(0, 1)], p.x, p.y, rng.randf_range(0.75, 1.1), 0.05)
	for k in range(2):
		_scatter_shaded(holder, "ThornHeap%d" % k, heaps[k][0], heaps[k][1], [lists[k], lists[k]])
	print("thorn heaps %d" % stood.size())


func _plant_floor(holder: Node) -> void:
	## Open ground off the trodden road: nothing over knee height, nothing solid.
	var tuft: Mesh = kit.grass(
		"mossgrass",
		61,
		{
			"cells": KIT.GRASS,
			"tints": [Color(0.22, 0.255, 0.13), Color(0.3, 0.305, 0.17), Color(0.34, 0.29, 0.19)],
			"count": 4,
			"size": 0.42,
			"spread": 0.16,
			"wide": 1.3
		}
	)
	var small: Mesh = kit.fronds(
		"fern_small",
		62,
		{
			"cells": [KIT.FERN],
			"tints": [Color(0.24, 0.34, 0.13), Color(0.34, 0.36, 0.14)],
			"count": 6,
			"length": 0.42,
			"rise": 0.7
		}
	)
	var stone: Mesh = kit.boulder("road_stone", 63, Vector3(0.24, 0.16, 0.2))
	var tufts := []
	var ferns := []
	var stones := []
	rng.seed = int(b.z["seed"]) + 300
	var spots := _spread(
		0.55,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s > 0.5 or not _dry(x, y, 0.9) or b.field_at(b.bog, x, y) > 0.2:
				return 0.0
			var road: float = b.field_at(b.road, x, y)
			var edge := smoothstep(-2.6, 0.2, s) * 0.5
			var patch := smoothstep(-0.05, 0.35, drift.get_noise_2d(x * 2.2, y * 2.2)) * 0.3
			return (edge + patch) * (1.0 - smoothstep(0.1, 0.45, road))
	)
	for p in spots:
		var roll := rng.randf()
		if roll < 0.86:
			_put(tufts, p.x, p.y, rng.randf_range(0.6, 1.35), 0.02)
		elif roll < 0.965:
			_put(ferns, p.x, p.y, rng.randf_range(0.7, 1.3), 0.02)
		else:
			_put(stones, p.x, p.y, rng.randf_range(0.5, 1.3), 0.04)
	_scatter(holder, "MossGrass", tuft, tufts, false)
	_scatter(holder, "FloorFern", small, ferns, false)
	_scatter(holder, "RoadStone", stone, stones, false)
	print("floor cover %d" % (tufts.size() + ferns.size() + stones.size()))


func _plant_rushes(holder: Node) -> void:
	## Rushes round the wallows and the well; the black pools have their own planting.
	var rush: Mesh = kit.grass(
		"rushes",
		71,
		{
			"cells": [KIT.RUSH, KIT.GRASS[0]],
			"tints": [Color(0.24, 0.26, 0.15), Color(0.35, 0.315, 0.2), Color(0.28, 0.23, 0.16)],
			"count": 4,
			"size": 1.15,
			"spread": 0.14,
			"wide": 0.8
		}
	)
	var list := []
	rng.seed = int(b.z["seed"]) + 400
	var spots := _spread(
		0.6,
		func(x: float, y: float) -> float:
			var pv: float = b.field_at(b.sd_pool, x, y)
			if pv < -0.7 or pv > 1.3 or _floor_sd(x, y) > 14.0 or bog._in_bog(x, y):
				return 0.0
			return 0.12 + 0.6 * smoothstep(-0.25, 0.3, drift.get_noise_2d(x * 2.0, y * 2.0))
	)
	for p in spots:
		_put(list, p.x, p.y, rng.randf_range(0.6, 1.25), 0.05)
	_scatter(holder, "Rushes", rush, list, false)


func _float_leaves(holder: Node) -> void:
	## Drowned leaves and pondweed drifted against the rims of the black pools.
	var raft: Mesh = kit.raft("pool_leaves", 91)
	var list := []
	for pl in b.z["pools"]:
		var wy: float = b.pool_water_y(pl)
		for c in pl["circles"]:
			for k in range(int(float(c[2]) * 9.0)):
				var a := rng.randf() * TAU
				var r: float = c[2] * sqrt(rng.randf_range(0.2, 1.0))
				var x: float = c[0] + cos(a) * r
				var y: float = c[1] + sin(a) * r
				var pv: float = b.field_at(b.sd_pool, x, y)
				var gathers := smoothstep(-3.5, -0.5, pv) * 0.8 + 0.05
				if pv > -0.3 or rng.randf() > gathers:
					continue
				var at: Vector3 = b.w3(x, y, wy + 0.012)
				var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(
					Vector3.ONE * rng.randf_range(0.6, 1.3)
				)
				list.append([Transform3D(turn, at), 99.0])
	_scatter(holder, "PoolLeaves", raft, list, false)


func build_landmark(_builder: Object, holder: Node, lm: Dictionary) -> bool:
	return marks.build(holder, lm)


func build_toghers(holder: Node) -> void:
	marks.works.toghers(holder)


func waypoint_mesh() -> Mesh:
	return marks.waypoint()


## The ember burns in the hole of the waypoint pillar, and its light falls on the side
## of the stone the camera sees.
func _seat_waypoint_ember() -> void:
	var stone: Node3D = b.zroot.get_node("Props/WaypointStone")
	var ember := stone.get_node("Ember") as Node3D
	ember.position = LANDMARKS.HOLE_AT
	for n in b.zroot.get_node("Lights").get_children():
		if String(n.get_meta("why", "")).contains("waypoint"):
			(n as Node3D).position = stone.position + ember.position + Vector3(0.75, 0.0, 0.75)


# --- hooks: atmosphere ------------------------------------------------------


func build_atmosphere(builder: Object, holder: Node) -> void:
	b = builder
	_seat_waypoint_ember()
	_light_kern_fire(holder)
	_grow_fungus(b.zroot.get_node("Lights"))
	var pools: Dictionary = b._clearing("black_pools")
	b._particles(
		holder,
		"BogSpores",
		b.w3(pools["center"][0], pools["center"][1], 1.5),
		Vector3(pools["radii"][0], 1.5, pools["radii"][1]),
		260,
		Color(0.45, 0.85, 0.85),
		1.6,
		9.0,
		Vector3(0.15, 0.05, 0.1),
		0.05
	)
	bog.mist(holder)
	_ground_mist(holder)
	_falling_leaves(holder)
	for lm in b.z["landmarks"]:
		if not lm["kind"] in ["campfire", "charcoal_platform"]:
			continue
		var x: float = lm["pos"][0]
		var y: float = lm["pos"][1]
		var p: Vector3 = b.w3(x, y, b.h_at(x, y) + 0.4)
		var big: bool = lm["kind"] == "campfire"
		b._particles(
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
		if not big:
			_clamp_smoke(holder, p + Vector3(0.3, 1.2, 0.5))
		if big:
			b._particles(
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


func _grow_fungus(lights: Node) -> void:
	## Dusk fungus as what it is: little clumps of caps on stems, their gills alight.
	rng.seed = int(b.z["seed"]) + 900
	kit.rng.seed = rng.seed
	var clump: Mesh = marks.fungus_clump(rng)
	for n in lights.get_children():
		if n is MeshInstance3D and String(n.name).contains("_fungus_"):
			(n as MeshInstance3D).mesh = clump
			(n as MeshInstance3D).rotation.y = rng.randf() * TAU


func _clamp_smoke(holder: Node, at: Vector3) -> void:
	## A thin blue reek off the smouldering side, drifting up and away from the fight.
	b._particles(
		holder,
		"ClampSmoke",
		at,
		Vector3(0.35, 0.1, 0.35),
		40,
		Color(0.5, 0.53, 0.62, 0.022),
		0.0,
		6.0,
		Vector3(-0.1, 0.8, -0.1),
		1.5
	)
	var p := holder.get_node("ClampSmoke") as GPUParticles3D
	(p.process_material as ParticleProcessMaterial).spread = 9.0
	var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	m.emission_enabled = false
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(0.5, 0.02)
	disc.width = 64
	disc.height = 64
	m.albedo_texture = disc


func _ground_mist(holder: Node) -> void:
	## Knee-high mist pooled along the foot of the banks, thin enough to fight in.
	var mist := FogMaterial.new()
	mist.density = 0.055
	mist.albedo = Color(0.62, 0.68, 0.8)
	mist.height_falloff = 1.1
	mist.edge_fade = 0.75
	b.save_res(mist, "mist_ground_material")
	rng.seed = int(b.z["seed"]) + 500
	var n := 0
	for p in b.z["paths"]:
		var pts: Array = p["points"]
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var c := Vector2(pts[i + 1][0], pts[i + 1][1])
			for k in range(maxi(1, int(a.distance_to(c) / 9.0))):
				var side := (c - a).orthogonal().normalized() * rng.randf_range(-4.5, 4.5)
				var at := a.lerp(c, rng.randf()) + side
				var fv := FogVolume.new()
				fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
				fv.size = Vector3(rng.randf_range(7, 13), 2.2, rng.randf_range(7, 13))
				fv.material = mist
				fv.position = b.w3(at.x, at.y, b.field_at(b.floor_h, at.x, at.y) + 0.35)
				b.add(holder, fv, "GroundMist%02d" % n)
				n += 1


func _falling_leaves(holder: Node) -> void:
	## A leaf comes down now and then over every clearing in the wood.
	for cl in b.z["clearings"]:
		if cl["name"] in ["black_pools", "cave_terrace"]:
			continue
		var c: Array = cl["center"]
		var r: Array = cl["radii"]
		var at: Vector3 = b.w3(c[0], c[1], float(cl["height"]) + 4.5)
		var name := "LeafFall_%s" % cl["name"]
		b._particles(
			holder,
			name,
			at,
			Vector3(r[0], 2.5, r[1]),
			26,
			Color(0.34, 0.25, 0.19),
			0.0,
			11.0,
			Vector3(0.25, -0.55, 0.12),
			0.1
		)
		var quad := (holder.get_node(name) as GPUParticles3D).draw_pass_1 as QuadMesh
		var m := quad.material as StandardMaterial3D
		m.emission_enabled = false
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
