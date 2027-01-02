extends "res://tools/world/levels/dress_mountain.gd"
## Act 2 barrow dresser for build_zone.gd (World & Levels tool, not shipped).
##
## The Barrowdeep layout names this script as its "dresser". The spur above
## reuses the mountain dresser's moor plants, winter trees and snow; this script
## adds the great cairn and its gate, the limestone pavement, the Lamplighter's
## cages, and everything under the roof: cave walls lofted along the walk mask,
## tomb orthostats, pillars, dripstone, the hold's furniture, the cage store and
## the lower gate. The rock above a cave is drawn black. A shadow-only roof keeps
## the sun out except where the layout's "holes" let daylight fall in, and
## reflection probes swap the sky's ambient light for the cave's.
##
## References: the Barrowdeep concept pack (PR 129) and its real places
## (Loughcrew cairn T, Newgrange, Drumena souterrain, Dunmore Cave, the Burren).
## Original work.

const BARROW_KIT := preload("res://tools/world/levels/barrow_kit.gd")
const DEPTHS := preload("res://tools/world/levels/cave_depths.gd")
const BARROW_LOOK := preload("res://tools/world/levels/barrow_look.gd")
const BARROW_ROCK := preload("res://tools/world/levels/barrow_rock.gd")
const BARROW_FLOOR := preload("res://tools/world/levels/barrow_floor.gd")
const LANTERN := preload("res://tools/world/levels/barrow_lantern.gd")
const STONE_KIT := preload("res://tools/world/levels/slieve_kit.gd")

## Plan direction from the floor toward the fixed camera, and how high a stone
## standing on that side of a narrow way may be.
const TOWARD_CAMERA := Vector2(0.7071, -0.7071)
const KERB := 0.6
## Visual layer of the unseen roof (kept out of the daylight spots' shadows).
const ROOF_LAYER := 2
## And of its hanging sides, which stop a lamp's light at the end of its own cave.
const SKIRT_LAYER := 4
const LIMESTONE := Color(0.4, 0.4, 0.385)
const LIMESTONE_DARK := Color(0.23, 0.23, 0.235)
const CAVE_WALL := Color(0.34, 0.335, 0.325)
const ROOF_BLACK := Color(0.009, 0.01, 0.013)
const CLAY := Color(0.225, 0.19, 0.155)
const CLAY_PALE := Color(0.33, 0.295, 0.245)
## Limestone flour and dried silt, trodden pale where the dead walk their rounds.
const FLOUR := Color(0.64, 0.56, 0.445)
## The grit of the drove road above, in the open.
const ROAD_GRIT := Color(0.43, 0.385, 0.3)
const OAK := Color(0.27, 0.24, 0.2)
const COURT_BLACK := Color(0.025, 0.025, 0.03)
const LINEN := Color(0.4, 0.37, 0.31)
## The spur's stones: the Burren's pale limestone, rolled by ice.
const FIELDSTONE := Color(0.43, 0.42, 0.395)
const FIELDSTONE_DARK := Color(0.25, 0.25, 0.25)
## What throws no shadow anybody would miss: it lies flat, or a hand high.
const FLAT: Array[String] = [
	"GourLips", "GourWater", "Duckboards", "RoostHeaps", "RoostBones", "ShoreStones"
]
## How much paler the ground is in the middle of a "worn_spots" circle.
const SPOT_LIFT := 0.3
## A stone of the shore lies no higher over the water than this (m). Where a wall rises
## straight out of a pool, the ring of stones ran up over its black top and hung there.
const SHORE_HIGH := 1.2

var bk: RefCounted
var rock: RefCounted
var floors: RefCounted

# --- ground -------------------------------------------------------------------


func _roofed(x: float, y: float) -> bool:
	## True where a point belongs to the ground under the roof.
	return float(b.field_at(b.sd_under, x, y)) < float(b.field_at(b.sd_open, x, y))


func _in_sinkhole(x: float, y: float) -> float:
	return 1.0 - smoothstep(0.55, 1.0, _in_clearing("sinkhole", x, y))


func _trodden(x: int, y: int) -> float:
	## 0 to 1 where feet have worn the floor pale and even: the way through and the
	## open middle of every hall, not the wall's foot or the water's edge. Without it
	## the hero and the dead are lost against the dark (#214).
	var i: int = b.idx(x, y)
	var worn := smoothstep(-0.5, -2.2, float(b.sd_walk[i]))
	worn = maxf(worn, smoothstep(0.02, 0.3, float(b.road[i])))
	worn *= 0.84 + 0.16 * smoothstep(0.25, 0.6, b.noise2.get_noise_2d(x * 1.6, y * 1.6) + 0.5)
	worn *= smoothstep(0.3, 1.6, float(b.sd_pool[i]))
	return maxf(worn, _feet(x, y))


## 1 on the line the hero really walks, hard by the wall or the water as it may be.
func _feet(x: float, y: float) -> float:
	return 1.0 - smoothstep(1.0, 2.4, _off_walked(x, y))


## What feet, hands and shoulders have rubbed the rock to, in the caves.
func rubbed_color() -> Color:
	return FLOUR * 1.4  # a wall gets less of the light than the floor


func _narrow(x: int, y: int) -> float:
	## A squeeze is worn palest of all: every foot falls on the same strip, and the
	## dark walls stand close on both sides.
	var i: int = b.idx(x, y)
	return 1.0 + 0.35 * smoothstep(-2.6, -1.0, float(b.sd_walk[i])) * float(b.road[i])


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/barrow_terrain.gdshader") as Shader


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	b = builder
	if not _roofed(x, y):
		return Vector2.ZERO
	return Vector2(1.0 - _in_sinkhole(x, y) * 0.6, _trodden(x, y))


func terrain_color(builder: Object, x: int, y: int) -> Color:
	var open := super.terrain_color(builder, x, y)
	# Dusk on limestone turf: greyer and lower than the mountain's straw.
	var a := open.a
	open = open.lerp(Color(0.19, 0.155, 0.09), 0.5) * 0.74
	open = open.lerp(ROAD_GRIT, smoothstep(0.1, 0.45, float(b.road[b.idx(x, y)])) * 0.75)
	open = open.lerp(ROAD_GRIT * 1.2, maxf(_feet(x, y), _worn_spot(x, y)) * 0.85)
	if float(b.sd_walk[b.idx(x, y)]) > 0.4 and _on_cairn(x, y, -0.6):
		open = LIMESTONE_DARK * 0.55
	open.a = a
	var over: float = b.rock_over(x, y)
	if not _roofed(x, y) and over <= 0.0:
		return open
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var c := CLAY.lerp(CLAY_PALE, n1 * 0.8).lerp(LIMESTONE_DARK, n2 * 0.45)
	c = c.lerp(CLAY_PALE * 1.1, float(b.road[i]) * 0.4)
	# Dark gathers at the foot of the walls.
	c = c.lerp(c * 0.55, smoothstep(-1.8, 0.0, s))
	var trod := _trodden(x, y)
	c = c.lerp(FLOUR * (0.88 + 0.2 * n1) * _narrow(x, y), trod * 0.92)
	c = c.lerp(FLOUR * 1.28 * lerpf(1.0, _narrow(x, y), 0.6), _feet(x, y) * 0.85)
	# Not all the way, or bare ground between flags shines out in their square shape.
	c = c.lerp(FLOUR * (1.28 + SPOT_LIFT), _worn_spot(x, y) * 0.5)
	var wet := (0.2 + 0.35 * n2) * (1.0 - 0.8 * trod)
	var hole := _in_sinkhole(x, y)
	if hole > 0.0:
		# Soil, moss and thin snow where the sky gets in.
		var ground := Color(0.2, 0.19, 0.1).lerp(STRAW, n1 * 0.5)
		var lying := maxf(smoothstep(0.5, 0.72, n2) * 0.8, 0.72 * trod)
		ground = ground.lerp(SNOW_SHADE.lerp(SNOW, n1), lying)
		c = c.lerp(ground, hole)
	if float(b.sd_pool[i]) < 2.0:
		var t := smoothstep(2.0, -0.2, float(b.sd_pool[i])) * (1.0 - 0.85 * _feet(x, y))
		c = c.lerp(Color(0.05, 0.05, 0.055), t)
		wet = maxf(wet, t)
	if s > 0.0:
		# Bare rock where the hill breaks off, fading to black over the caves.
		var hill: Array = b.z["underground"]["open_hill"]
		var out := Vector2(x, y).distance_to(Vector2(hill[0], hill[1])) - float(hill[2])
		var brow := 1.0 - smoothstep(2.0, 15.0, out + n1 * 4.0)
		var rock := ROOF_BLACK.lerp(LIMESTONE_DARK * (0.4 + 0.35 * n2), brow)
		c = c.lerp(rock, smoothstep(0.6, 1.8, s) * over)
		if over < 1.0 and s > 0.8:
			c = c.lerp(open, (1.0 - over) * smoothstep(0.8, 1.6, s))
	c.a = clampf(wet, 0.0, 1.0) * (1.0 - smoothstep(0.4, 1.6, s))
	return c


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super.tune_environment(env, sky, sun)
	# Later than Slieve Morne: dusk on the spur, and no haze to grey out the caves.
	env.ambient_light_energy = 0.4
	env.fog_density = 0.0003
	env.fog_height_density = 0.0
	env.volumetric_fog_density = 0.0012
	env.volumetric_fog_emission = Color(0.006, 0.008, 0.012)
	env.volumetric_fog_ambient_inject = 0.1
	env.ssao_radius = 1.8
	env.ssao_intensity = 2.6
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 0.86
	sun.light_energy = 0.44
	sun.light_color = Color(0.86, 0.85, 0.88)
	sun.shadow_opacity = 0.95


# --- the mountain dresser's hooks, kept off the rock over the caves -------------


func _hides_floor(x: float, y: float, top: float) -> bool:
	if float(b.rock_over(x, y)) > 0.25 or _on_cairn(x, y, 1.0):
		return true  # nothing grows or lies on the roof rock or on a cairn
	return super._hides_floor(x, y, top)


func _plant(list: Array, x: float, y: float, s: float, yaw: float) -> void:
	# The turf runs right up to the cut of the souterrain on the open hill.
	var turf: bool = float(b.rock_over(x, y)) <= 0.4 and float(b.field_at(b.sd_walk, x, y)) > 1.4
	if not turf and (float(b.rock_over(x, y)) > 0.4 or _roofed(x, y)):
		if _in_sinkhole(x, y) < 0.35 or _near_fall(x, y) or float(b.field_at(b.sd_walk, x, y)) > 0:
			return
	if _on_cairn(x, y, 0.4):
		return
	super._plant(list, x, y, s, yaw)


func _on_cairn(x: float, y: float, pad: float) -> bool:
	for m in b.z["mounds"]:
		if Vector2(x, y).distance_to(Vector2(m[0], m[1])) < float(m[2]) + pad:
			return true
	for lm in b.z["landmarks"]:
		if lm["kind"] == "small_cairn":
			var d := Vector2(x, y).distance_to(Vector2(lm["pos"][0], lm["pos"][1]))
			if d < float(lm["radius"]) + pad:
				return true
	return false


func _near_fall(x: float, y: float) -> bool:
	for r in b.z["roof_fall"]:
		if Vector2(x, y).distance_to(Vector2(r[0], r[1])) < float(r[2]) + 0.2:
			return true
	return false


func _build_snowfall(holder: Node) -> void:
	super._build_snowfall(holder)
	# No snow under the roof: a shower whose 40 m square is partly rock is broken
	# into 10 m ones, and only those with nothing but sky over them stay.
	var small: ParticleProcessMaterial = null
	for node in holder.get_children():
		if not String(node.name).begins_with("Snow_"):
			continue
		var shower := node as GPUParticles3D
		var at := shower.position
		if _sky_over(at.x, -at.z, CHUNK * 0.5):
			if _open_floor_near(at.x, -at.z, CHUNK * 0.5):
				continue
			holder.remove_child(node)
			node.free()
			continue
		if small == null:
			small = shower.process_material.duplicate() as ParticleProcessMaterial
			small.emission_box_extents = Vector3(4.0, 0.5, 4.0)
			b.save_res(small, "snow_process_small")
		for k in range(16):
			var x := at.x + (k % 4) * 10.0 - 15.0
			var y := -at.z + (k / 4) * 10.0 - 15.0
			if not _sky_over(x, y, 8.0) or float(b.field_at(b.sd_open, x, y)) > 14.0:
				continue
			var p := shower.duplicate() as GPUParticles3D
			p.amount = 70
			p.process_material = small
			p.position = w3(x, y, float(b.h_at(x, y)) + 12.0)
			p.visibility_aabb = AABB(Vector3(-10, -20, -10), Vector3(20, 22, 20))
			b.add(holder, p, "%s_%d" % [node.name, k])
		holder.remove_child(node)
		node.free()


func _open_floor_near(x: float, y: float, reach: float) -> bool:
	var n := int(reach)
	for dy in range(-n, n + 1, 4):
		for dx in range(-n, n + 1, 4):
			if float(b.field_at(b.sd_open, x + dx, y + dy)) < 10.0:
				return true
	return false


func _sky_over(x: float, y: float, reach: float) -> bool:
	## True where no floor within `reach` lies under the hill's rock.
	var n := int(reach)
	for dy in range(-n, n + 1, 2):
		for dx in range(-n, n + 1, 2):
			var under: float = b.field_at(b.sd_under, x + dx, y + dy)
			if under < 1.0 and float(b.rock_over(x + dx, y + dy)) > 0.2:
				return false
	return true


# --- build ----------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	bk = BARROW_KIT.new(b)
	rock = BARROW_ROCK.new(self)
	floors = BARROW_FLOOR.new(self, rock)
	super.build(builder)
	var props: Node = b.zroot.get_node("Props")
	var fol: Node = b.zroot.get_node("Foliage")
	_build_cave_walls(props)
	_build_orthostats(props)
	_build_pillars(props)
	_build_roof_fall(props)
	_build_cage_racks(props)
	var look := BARROW_LOOK.new(self)
	look.cairn_stones(fol)
	look.pavement(props)
	look.hill_edge(fol)
	floors.gours(props)
	floors.breakdown(props)
	look.roosts(props)
	look.boards(props)
	look.litter(props)
	floors.flags(props)
	(props.get_node("WaypointStone/Mesh") as MeshInstance3D).mesh = floors.waypoint_mesh()
	_tune_water()
	_build_cave_litter(fol)
	_build_roof()
	_build_ambient_boxes()
	var beds := {
		"tones": [LIMESTONE_DARK, LIMESTONE, LIMESTONE_DARK], "mat": rock.rock_mat(), "beds": 2
	}
	beds["long"] = 1.5
	beds["rough"] = 0.17
	beds["clear"] = 0.0
	DEPTHS.new(self, beds, _ground_top).build(props)
	_spare_the_lamps(props, FLAT)


func _build_landmark(holder: Node, lm: Dictionary) -> void:
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	var id: String = lm["id"]
	rng.seed = hash(id)
	bk.rng.seed = hash(id)
	match String(lm["kind"]):
		"lamp_post":
			_lamp_post(holder, id, x, y, bool(lm["lit"]))
		"lamp_down":
			_lamp_down(holder, id, x, y)
		"small_cairn":
			_small_cairn(holder, id, x, y, float(lm["radius"]))
		"great_cairn":
			_kerb(holder, id)
		"barrow_mouth":
			_barrow_mouth(holder, id, x, y)
		"threshold":
			_threshold(holder, id, x, y)
		"barricade":
			_barricade(holder, id, x, y)
		"basin_stone":
			_basin_stone(holder, id, x, y)
		"bones":
			_bone_heap(holder, id, x, y)
		"fire_basket":
			_fire_basket(holder, id, x, y)
		"trestle":
			_trestle(holder, id, x, y)
		"sparth_rack":
			_sparth_rack(holder, id, x, y)
		"banner":
			_banner(holder, id, x, y)
		"bier":
			_bier(holder, id, x, y)
		"dugout":
			var boat := _tool()
			floors.dugout(boat)
			_put(holder, id, boat, _wood(), _xf(x, y, 60.0), 0.9, 0.6)
		"cage_store":
			_cage_heaps(holder, id)
		"lower_gate":
			_lower_gate(holder, id, x, y)
		"deep_lamp":
			pass  # cave_depths.gd sets it on its own ledge
		_:
			super._build_landmark(holder, lm)


func _tree_mesh(kind: String, seed_i: int, tall: float) -> Array:
	## The birches are Slieve Morne's, with twigs to the very top: the mountain's ended in
	## a sawn pale pole, which shone against the dark over the sinkhole.
	# Made for a birch too: the trees after it share the dice, and keep their shapes.
	var plain := super._tree_mesh(kind, seed_i, tall)
	if kind != "birch":
		return plain
	var sk := STONE_KIT.new(b)
	var look := {
		"bark": Color(0.6, 0.57, 0.53),
		"limb": Color(0.36, 0.31, 0.28),
		"twig": Color(0.2, 0.125, 0.105),
		"tips": Color(0.33, 0.19, 0.15),
		"droop": 0.85,
		"limbs": 13,
		"from": 0.36,
		"sprays": 5,
	}
	var made: Array = sk.broadleaf(seed_i, tall, Vector3(0.7071, 0, -0.7071), look)
	var twigs: Material = b.mat("mtn_twigs", Color.WHITE, 0.9)
	(twigs as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var name := "mesh_birch_%d" % seed_i
	var bark: Material = sk.shader_mat("birch_bark", sk.BIRCH_SHADER)
	var fine: SurfaceTool = made[1]  # its normals were set by hand, so no _finish
	fine.index()
	var crown := fine.commit()
	crown.surface_set_material(0, twigs)
	return [b.call("_finish", made[0], bark, name), b.call("save_res", crown, name + "_crown")]


func _boulder_mesh(k: int) -> Mesh:
	## Loose stones on the spur: worn limestone, the snow lying on them as it fell and
	## not cut on like a cap (moor_rock.gdshader).
	var sk := STONE_KIT.new(b)
	sk.rng.seed = 3020 + k
	var st := _tool()
	sk.boulder(st, FIELDSTONE, FIELDSTONE_DARK, 0.55, 1 + k)
	return b.call("_finish", st, sk.rock_mat(), "mesh_mtn_boulder_%d" % k)


func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _cave_rock() -> Material:
	return _rock_mat("barrow_rock", 1.0)


func _rock_mat(key: String, seep: float) -> Material:
	if not b.mats.has(key):
		var m := ShaderMaterial.new()
		m.resource_name = key
		m.shader = load("res://assets/shaders/world/cave_rock.gdshader") as Shader
		m.set_shader_parameter("seep", seep)
		b.mats[key] = m
	return b.mats[key]


func _dry_rock() -> Material:
	return _rock_mat("barrow_stone", 0.25)


func _ember_mat() -> Material:
	return b.mat("mtn_lantern", Color.WHITE, 1.0, Color(1.0, 0.5, 0.18), 3.0)


func _put(
	holder: Node, id: String, st: SurfaceTool, m: Material, xf: Transform3D, r := 0.0, tall := 1.0
) -> Node3D:
	## One prop with an optional round collider of radius r.
	var mesh: Mesh = b.call("_finish", st, m, "mesh_%s" % id)
	if r <= 0.0:
		return b.call("_prop_body", holder, "LM_%s" % id, mesh, xf)
	return b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		xf,
		b.call("_cyl", r, tall),
		Transform3D(Basis(), Vector3(0, tall * 0.5, 0))
	)


func _shadeless(n: Node) -> void:
	(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func shade_mat() -> Material:
	## For what only the lamps see, from either side: its sheets are single and thin.
	if not b.mats.has("barrow_shade"):
		var m := StandardMaterial3D.new()
		m.resource_name = "barrow_shade"
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.mats["barrow_shade"] = m
	return b.mats["barrow_shade"]


func lathe(st: SurfaceTool, rows: Array, tip: float, foot := Vector3.ZERO, sides := 12) -> void:
	## A round outline from rings of [radius, height] up to a point at `tip`.
	for k in range(sides):
		var a := TAU * k / sides
		var c := TAU * (k + 1) / sides
		for j in range(rows.size()):
			var low: Array = rows[j]
			var top: Array = rows[j + 1] if j + 1 < rows.size() else [0.0, tip]
			var q := []
			for e: Array in [[a, low], [c, low], [c, top], [a, top]]:
				var out := float(e[1][0])
				q.append(foot + Vector3(cos(e[0]) * out, e[1][1], sin(e[0]) * out))
			for v: int in [0, 1, 2, 0, 2, 3] if top[0] > 0.0 else [0, 1, 2]:
				st.add_vertex(q[v])


func _lathe_shade(node: Node, id: String, rows: Array, tip: float) -> MeshInstance3D:
	## What the lamps draw in place of something finely modelled: its outline in a few
	## dozen triangles. A lamp draws all it lights again whenever anybody moves near it.
	var st := _tool()
	lathe(st, rows, tip)
	var shade := _part(node, st, shade_mat(), id + "_shade", "Shade_" + id)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return shade


func _spare_the_lamps(props: Node, flat: Array[String]) -> void:
	## Takes the shadow from what lies flat or against a wall, by the start of its path.
	for n in props.find_children("*", "GeometryInstance3D", true, false):
		var whole := String(props.get_path_to(n))
		for id in flat:
			if whole.begins_with(id):
				_shadeless(n)


func _ground_top(p: Vector2) -> float:
	return b.h_at(p.x, p.y)


func _part(node: Node, st: SurfaceTool, m: Material, file: String, part: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.call("_finish", st, m, "mesh_%s" % file)
	b.add(node, mi, part)
	return mi


# --- rock ---------------------------------------------------------------------


func _build_cave_walls(holder: Node) -> void:
	rock.build(holder)


func _build_orthostats(holder: Node) -> void:
	## Tomb and souterrain: upright slabs shoulder to shoulder down both sides,
	## with a course of corbels on the far side (Loughcrew, Drumena).
	var st := _tool()
	bk.rng.seed = 3100
	var n := 0
	for chain in bk.wall_chains(0.05):
		var gap := 0.0
		for i in range(chain.size()):
			gap -= 0.5
			var p: Vector2 = chain[i]
			if p.y > 152.0 or gap > 0.0:
				continue
			var out: Vector2 = bk.outward(p)
			var top: float = bk.wall_top(p, out)
			var w: float = bk.rng.randf_range(0.8, 1.35)
			gap = w - 0.1
			var tall := clampf(top + 0.3, 0.55, bk.rng.randf_range(1.8, 2.4))
			if out.dot(TOWARD_CAMERA) > 0.15:
				# Between the camera and the way down: a kerb, never a wall.
				tall = minf(tall, KERB)
				top = 0.0
			var q := p + out * 0.22
			var yaw := rad_to_deg(atan2(out.x, out.y))
			var f := p - out * 0.5
			var base: float = b.h_at(f.x, f.y)
			var xf := Transform3D(
				Basis(Vector3.UP, deg_to_rad(90.0 - yaw + bk.rng.randf_range(-5, 5))),
				w3(q.x, q.y, base + tall * 0.5 - 0.2)
			)
			var col := LIMESTONE_DARK.lerp(LIMESTONE, bk.rng.randf())
			bk.hewn(st, xf, Vector3(0.45, tall + 0.3, w), col, 0.16)
			n += 1
			if top > tall + 0.4:
				for c in range(int((top - tall) / 0.42)):
					var at := q + out * (0.1 + c * 0.12)
					var cx := Transform3D(xf.basis, w3(at.x, at.y, base + tall + 0.12 + c * 0.42))
					var size := Vector3(0.7, 0.42, w * bk.rng.randf_range(0.8, 1.1))
					bk.hewn(st, cx, size, col.lerp(LIMESTONE_DARK, 0.5), 0.12)
	_part(holder, st, _dry_rock(), "orthostats", "Orthostats")
	print("orthostats: %d" % n)


func _build_pillars(holder: Node) -> void:
	var i := 0
	for p in b.z["pillars"]:
		var st := _tool()
		bk.rng.seed = 3200 + i
		var r := float(p[2])
		var tall := float(p[3])
		var col := LIMESTONE.lerp(LIMESTONE_DARK, 0.35)
		# One upright on a wide foot; the short ones have snapped.
		bk.hewn(st, Transform3D(Basis(), Vector3(0, 0.1, 0)), Vector3(r * 2.5, 0.4, r * 2.5), col)
		var y := tall
		var turn := Basis.from_euler(Vector3(bk.rng.randf_range(-0.05, 0.05), i * 0.7, 0.03))
		bk.hewn(
			st,
			Transform3D(turn, Vector3(0, tall * 0.5 + 0.1, 0)),
			Vector3(r * 1.7, tall + 0.2, r * 1.25),
			col,
			0.13
		)
		if tall > 2.5:
			var head := Transform3D(Basis(), Vector3(0, y + 0.1, 0))
			bk.hewn(st, head, Vector3(r * 2.5, 0.36, r * 2.1), col)
		else:
			for k in range(4):
				var a: float = bk.rng.randf() * TAU
				var at := Vector3(cos(a) * r * 1.7, 0.18, sin(a) * r * 1.7)
				bk.hewn(st, Transform3D(Basis(Vector3.UP, a), at), Vector3(0.6, 0.4, 0.5), col)
		_put(holder, "pillar_%02d" % i, st, _dry_rock(), _xf(p[0], p[1], 20.0 * i), r, tall)
		i += 1
	i = 0
	for p in b.z["dripstone"]:
		var st := _tool()
		rock.rng.seed = 3300 + i
		rock.dripstone(st, float(p[2]), float(p[3]))
		var id := "dripstone_%02d" % i
		var node := _put(holder, id, st, rock.rock_mat(), _xf(p[0], p[1], 0.0), p[2], 2.0)
		_shadeless(node.get_node("Mesh"))
		var r := float(p[2])
		var tall := float(p[3])
		_lathe_shade(node, id, [[r * 1.4, -0.1], [r * 0.6, 0.35], [r * 0.38, tall * 0.7]], tall)
		i += 1


func _build_roof_fall(holder: Node) -> void:
	var i := 0
	for p in b.z["roof_fall"]:
		var st := _tool()
		bk.rng.seed = 3400 + i
		var r := float(p[2])
		var tip := Basis.from_euler(Vector3(0.25, i * 1.3, 0.18))
		bk.hewn(
			st,
			Transform3D(tip, Vector3(0, r * 0.35, 0)),
			Vector3(r * 1.9, r * 1.1, r * 1.5),
			LIMESTONE,
			0.16,
			SNOW_SHADE
		)
		for k in range(7):
			var a: float = bk.rng.randf() * TAU
			var d: float = r * bk.rng.randf_range(0.85, 1.35)
			bk.hewn(
				st,
				Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * d, 0.12, sin(a) * d)),
				Vector3(0.7, 0.45, 0.55) * bk.rng.randf_range(0.5, 1.1),
				LIMESTONE.lerp(LIMESTONE_DARK, bk.rng.randf()),
				0.16
			)
		_put(holder, "roof_fall_%02d" % i, st, _dry_rock(), _xf(p[0], p[1], 0.0), r * 0.9, r)
		i += 1


func flag_color(k: int) -> Color:
	## Four stones, a shade apart: worn pale by the same feet as the floor.
	return LIMESTONE_DARK.lerp(FLOUR, 0.72 + 0.08 * k)


func _tune_water() -> void:
	## Cave water: black and still, a cold sheen from the cracks above.
	for mi in b.zroot.get_node("Water").get_children():
		var m := (mi as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		m.set_shader_parameter("deep_color", Color(0.006, 0.014, 0.02))
		m.set_shader_parameter("shallow_color", Color(0.05, 0.065, 0.065))
		m.set_shader_parameter("sky_sheen", Color(0.12, 0.2, 0.3))
		m.set_shader_parameter("sheen_strength", 0.12)
		m.set_shader_parameter("ripple_strength", 0.07)
		b.save_res(m, "water_material")
	if b.z["underground"].get("shelf", false):
		_limestone_shelf()
	# Broken calcite and boulders along the waterline, so the shore reads.
	var st := _tool()
	bk.rng.seed = 3680
	rng.seed = 3680
	var left_out := _tool()  # still cut, so the stones beside them keep their shapes
	for pl in b.z["pools"]:
		var dry: float = float(b.pool_water_y(pl)) + SHORE_HIGH
		for c in pl["circles"]:
			for k in range(int(float(c[2]) * 34.0)):
				var a := rng.randf() * TAU
				var x: float = c[0] + cos(a) * (float(c[2]) + 0.25)
				var y: float = c[1] + sin(a) * (float(c[2]) + 0.25)
				# Broken into falls of rock with bare silt between them, some of it
				# out in the shallows, so the shore is not a string of beads.
				var out := rng.randf_range(-0.9, 1.1)
				x += cos(a) * out
				y += sin(a) * out
				var fall: float = b.noise.get_noise_2d(x * 2.6 + 70.0, y * 2.6)
				if absf(float(b.lerp_field(b.sd_pool, x, y)) - 0.1) > 1.1 or fall < 0.06:
					continue
				if _off_walked(x, y) < 1.8:
					continue
				var size := Vector3(0.6, 0.35, 0.45) * rng.randf_range(0.25, 0.8 + fall * 2.2)
				var lies := float(b.h_at(x, y))
				var xf := Transform3D(Basis(Vector3.UP, a), w3(x, y, lies + 0.08))
				bk.hewn(
					st if lies < dry else left_out,
					xf,
					size,
					Color(0.42, 0.39, 0.33).lerp(LIMESTONE_DARK, rng.randf()),
					0.2
				)
	_part(b.zroot.get_node("Props"), st, _cave_rock(), "shore_stones", "ShoreStones")


## Under clear water the limestone goes on as a pale shelf before it drops: whoever
## walks the water's edge stands against that and not against the black.
func _limestone_shelf() -> void:
	for mi: MeshInstance3D in b.zroot.get_node("Water").get_children():
		var old := mi.mesh as ArrayMesh
		var parts := old.surface_get_arrays(0)
		var at: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var rim: PackedColorArray = parts[Mesh.ARRAY_COLOR]
		for i in range(at.size()):
			var p := Vector2(at[i].x, -at[i].z)
			var ragged: float = b.noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * 2.6
			ragged += float(b.noise2.get_noise_2d(p.x * 6.0, p.y * 6.0)) * 0.5
			var out: float = -b.lerp_field(b.sd_pool, p.x, p.y) + ragged
			rim[i] = Color(1.0 - smoothstep(0.3, 4.2, out), 0.0, 0.0)
		parts[Mesh.ARRAY_COLOR] = rim
		var shelf := ArrayMesh.new()
		shelf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
		var m := old.surface_get_material(0) as ShaderMaterial
		m.set_shader_parameter("shallow_color", Color(0.74, 0.76, 0.68))
		b.save_res(m, "water_material")
		shelf.surface_set_material(0, m)
		mi.mesh = b.save_res(shelf, old.resource_path.get_file().get_basename())


func _build_cave_litter(holder: Node) -> void:
	## Rubble and small stalagmites where the cave floor meets the wall.
	var rub := _tool()
	var rub_shade := _tool()
	bk.rng.seed = 3700
	for j in range(9):
		var a: float = bk.rng.randf() * TAU
		var d: float = sqrt(bk.rng.randf()) * 0.8
		var at := Vector3(cos(a) * d, 0.06, sin(a) * d)
		var size: Vector3 = Vector3(0.5, 0.32, 0.4) * bk.rng.randf_range(0.35, 1.1)
		var half := size.y * 0.5
		lathe(rub_shade, [[size.z * 0.5, 0.0], [size.z * 0.42, half * 0.7]], half, at, 4)
		bk.hewn(
			rub,
			Transform3D(Basis(Vector3.UP, a), at),
			size,
			LIMESTONE_DARK.lerp(LIMESTONE, bk.rng.randf() * 0.7),
			0.2
		)
	var drip := _tool()
	rock.rng.seed = 3705
	rock.dripstone(drip, 0.3, 0.95)
	var rubble: Mesh = b.call("_finish", rub, _cave_rock(), "mesh_cave_rubble")
	var spikes: Mesh = b.call("_finish", drip, rock.rock_mat(), "mesh_cave_spikes")
	var rx := []
	var sx := []
	rng.seed = 3710
	for k in range(90000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		if not _roofed(x, y):
			continue
		var s: float = b.lerp_field(b.sd_walk, x, y)
		if s < -3.0 or s > 1.0 or float(b.field_at(b.sd_pool, x, y)) < 0.4:
			continue
		var r := rng.randf()
		# Thick along the walls, thinning out over the first strides of floor.
		r /= maxf(0.04, 1.0 - smoothstep(-0.2, 2.6, -s))
		if s > 0.1:
			r *= 0.45  # the camera's side has no wall: a bank of rubble ends the floor
		if _off_walked(x, y) < 1.3:
			continue  # kicked aside, where everybody walks hard by the wall
		if r < 0.14:
			var sc := rng.randf_range(0.4, 1.0)
			rx.append(b.call("_ground_xf", x, y, sc, rng.randf() * TAU, 0.03))
		elif r < 0.175 and y > 200.0 and s < 0.3:
			var sc := rng.randf_range(0.5, 1.3)
			sx.append(b.call("_ground_xf", x, y, sc, rng.randf() * TAU, 0.05))
	var spike_shade := _tool()
	lathe(spike_shade, [[0.42, -0.05], [0.18, 0.12], [0.1, 0.65]], 0.95, Vector3.ZERO, 6)
	var low_rubble: Mesh = b.call("_finish", rub_shade, shade_mat(), "mesh_cave_rubble_shade")
	var low_spikes: Mesh = b.call("_finish", spike_shade, shade_mat(), "mesh_cave_spikes_shade")
	b.call("_scatter", holder, "CaveRubble", rubble, rx, false)
	b.call("_scatter", holder, "CaveSpikes", spikes, sx, false)
	b.call("_scatter", holder, "ShadeRubble", low_rubble, rx, true)
	b.call("_scatter", holder, "ShadeSpikes", low_spikes, sx, true)
	for n in holder.get_children():
		if String(n.name).begins_with("Shade"):
			(n as GeometryInstance3D).cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			)


# --- roof, ambient and daylight ---------------------------------------------------


func _build_roof() -> void:
	## A roof nobody sees: it only casts shadows, so the sun stays out of the caves
	## and comes in at the mouth, the lower gate and the holes.
	var ug: Dictionary = b.z["underground"]
	var hill: Array = ug["open_hill"]
	var cells := {}
	for y in range(b.by0, b.by1):
		for x in range(b.bx0, b.bx1):
			var i: int = b.idx(x, y)
			if not _roofed(x, y) or b.sd_under[i] > 12.0:
				continue
			var near := Vector2(x, y).distance_to(Vector2(hill[0], hill[1])) < float(hill[2])
			# Under the cairn only the passage itself is roofed, at lintel height,
			# and the robbed chamber not at all.
			if near and (b.sd_under[i] > 0.9 or _in_clearing("robbed_chamber", x, y) < 1.1):
				continue
			cells[Vector2i(x, y)] = 2.7 if near else float(ug["roof"])
	var st := _tool()
	var skirts := {}
	for c in cells:
		var up: float = cells[c]
		var o := Vector2(c)
		var p := [o, o + Vector2(1, 0), o + Vector2(1, 1), o + Vector2(0, 1)]
		var h := []
		for q in p:
			h.append(float(b.field_at(b.floor_h, q.x, q.y)) + up)
		_quad(st, p, h)
		for e in [
			[Vector2i(1, 0), 1, 2],
			[Vector2i(-1, 0), 0, 3],
			[Vector2i(0, 1), 3, 2],
			[Vector2i(0, -1), 0, 1]
		]:
			# A skirt round the outside, open where the floor runs on into daylight.
			var n: Vector2i = c + e[0]
			var step: bool = cells.has(n) and is_equal_approx(cells[n], up)
			if step or float(b.field_at(b.sd_walk, n.x, n.y)) < 1.5:
				continue
			var p0: Vector2 = p[e[1]]
			var p1: Vector2 = p[e[2]]
			var h0: float = h[e[1]]
			var h1: float = h[e[2]]
			var tile := Vector2i(c) / CHUNK
			if not skirts.has(tile):
				skirts[tile] = _tool()
			_quad(skirts[tile], [p0, p1, p1, p0], [h0, h1, h1 - 9.0, h0 - 9.0])
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roof := _part(b.zroot, st, m, "roof_shadow", "RoofShadow")
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# On its own layer, so the daylight spots hung above it can leave it out.
	roof.layers = ROOF_LAYER
	var sides: Node = b.add(b.zroot, Node3D.new(), "RoofSkirts")
	for tile: Vector2i in skirts:
		var id := "%d_%d" % [tile.x, tile.y]
		var skirt := _part(sides, skirts[tile], m, "roof_skirt_" + id, "Skirt_" + id)
		skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		skirt.layers = SKIRT_LAYER


func _quad(st: SurfaceTool, p: Array, h: Array) -> void:
	for k in [0, 2, 1, 0, 3, 2]:
		var q: Vector2 = p[k]
		st.add_vertex(w3(q.x, q.y, h[k]))


func _build_ambient_boxes() -> void:
	var holder: Node = b.add(b.zroot, Node3D.new(), "CaveAmbient")
	var i := 0
	for q in b.z["underground"]["ambient_boxes"]:
		var x := (float(q[0]) + float(q[2])) * 0.5
		var y := (float(q[1]) + float(q[3])) * 0.5
		var p := ReflectionProbe.new()
		p.size = Vector3(float(q[2]) - float(q[0]), 22.0, float(q[3]) - float(q[1]))
		p.position = w3(x, y, float(b.field_at(b.floor_h, x, y)) + 5.0)
		p.origin_offset = Vector3(0, -3.0, 0)
		p.interior = true
		# The lamps in the captured view would glint white on the black water.
		p.intensity = 0.15
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = Color(0.34, 0.41, 0.54)
		p.ambient_color_energy = 1.2
		p.blend_distance = 5.0
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		b.add(holder, p, "Ambient_%02d" % i)
		# The same box is a pocket of cave climate inside the zone's frost.
		var cz := Node3D.new()
		cz.set_script(load(b.CLIMATE_ZONE_SCRIPT))
		cz.set("profile", load(String(b.z["underground"]["climate"])))
		cz.set("priority", 1)
		cz.position = p.position
		b.add(holder, cz, "Climate_%02d" % i)
		var box := BoxShape3D.new()
		box.size = p.size
		var cs := CollisionShape3D.new()
		cs.shape = box
		b.add(cz, cs, "Shape")
		i += 1


func build_atmosphere(builder: Object, holder: Node) -> void:
	super.build_atmosphere(builder, holder)
	var lights: Node = b.zroot.get_node("Lights")
	for l in lights.get_children():
		# A hot spark in every puddle otherwise.
		(l as Light3D).light_specular = 0.08
		if b.zroot.has_node("RoofShadow"):
			# Nothing over the roof to keep dark: it was 35,000 triangles for no shadow.
			(l as Light3D).shadow_caster_mask = 0xFFFFFFFF & ~ROOF_LAYER
	for node in holder.get_children():
		if String(node.name).begins_with("Mist"):
			# The shared pool mist is thick bog mist: here a thin breath off cold water.
			var mist := (node as FogVolume).material as FogMaterial
			mist.density = 0.025
			mist.albedo = Color(0.5, 0.58, 0.7)
			b.save_res(mist, "mist_material")
			break
	var beam := FogMaterial.new()
	beam.density = 0.022
	beam.albedo = Color(0.75, 0.82, 0.92)
	beam.edge_fade = 0.8
	b.save_res(beam, "daylight_beam_material")
	var i := 0
	for d in b.z["daylight"]:
		var x: float = d[0]
		var y: float = d[1]
		var tall: float = d[2]
		var at := w3(x, y, float(b.h_at(x, y)))
		var sp := SpotLight3D.new()
		sp.position = at + Vector3(0, tall, 0)
		sp.rotation_degrees = Vector3(-84.0, -135.0, 0.0)
		sp.light_color = Color(0.72, 0.82, 1.0)
		sp.light_energy = float(d[4]) * (0.5 if String(d[5]) == "crack" else 1.0)
		sp.spot_range = tall * 1.7
		sp.spot_angle = float(d[3])
		sp.spot_attenuation = 0.6
		sp.spot_angle_attenuation = 0.7
		# Always: a projector without shadows is drawn with whatever matrix the last
		# shadow left behind, so the shaft moved or vanished with the route walked.
		sp.shadow_enabled = true
		sp.shadow_caster_mask = 0xFFFFFFFF & ~ROOF_LAYER
		if b.zroot.has_node("RoofSkirts"):
			sp.shadow_caster_mask &= ~SKIRT_LAYER
		sp.light_projector = _daylight_shape(String(d[5]), i)
		sp.light_volumetric_fog_energy = 2.2
		sp.light_specular = 0.08
		sp.set_meta("why", "daylight through a hole in the roof")
		b.add(lights, sp, "Daylight%02d" % i)
		var r := tall * tan(deg_to_rad(float(d[3]))) * (0.7 if String(d[5]) == "open" else 0.35)
		var fv := FogVolume.new()
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_CONE
		fv.size = Vector3(r * 2.0, tall, r * 2.0)
		fv.material = beam
		fv.position = at + Vector3(0, tall * 0.5, 0)
		b.add(holder, fv, "Beam%02d" % i)
		b.call(
			"_particles",
			holder,
			"Motes%02d" % i,
			at + Vector3(0, tall * 0.35, 0),
			Vector3(r * 0.6, tall * 0.35, r * 0.6),
			28,
			Color(0.7, 0.78, 0.9),
			0.5,
			6.0,
			Vector3(0.1, -0.25, 0.05),
			0.035
		)
		i += 1
	for lm in b.z["landmarks"]:
		if lm["kind"] != "fire_basket":
			continue
		var x: float = lm["pos"][0]
		var y: float = lm["pos"][1]
		var p := w3(x, y, float(b.h_at(x, y)) + 1.25)
		_soft(
			holder,
			"Flame_%s" % lm["id"],
			p,
			Vector3(0.16, 0.04, 0.16),
			26,
			Color(2.6, 0.95, 0.25, 0.5),
			0.7,
			Vector3(0, 0.9, 0),
			0.34
		)
		b.call(
			"_particles",
			holder,
			"Embers_%s" % lm["id"],
			p + Vector3(0, 0.3, 0),
			Vector3(0.2, 0.15, 0.2),
			26,
			Color(1.0, 0.5, 0.18),
			6.0,
			2.2,
			Vector3(0.1, 1.1, 0),
			0.03
		)
	# Drips off the roof of the lake cavern.
	var lake := {}
	for pl in b.z["pools"]:
		lake = pl
	var wy: float = b.call("pool_water_y", lake)
	var c: Array = lake["circles"][2]
	b.call(
		"_particles",
		holder,
		"LakeDrips",
		w3(c[0], c[1], wy + 3.0),
		Vector3(14.0, 0.5, 6.0),
		14,
		Color(0.45, 0.52, 0.62),
		0.35,
		1.1,
		Vector3(0, -3.2, 0),
		0.045
	)


func _daylight_shape(kind: String, i: int) -> Texture2D:
	## What the hole lets through, as a light mask: a ragged opening or a long
	## crack, soft at the edges so the pool on the floor is never a stage circle.
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	for py in range(n):
		for px in range(n):
			var u := Vector2(px + 0.5, py + 0.5) / n * 2.0 - Vector2.ONE
			var rag: float = b.noise.get_noise_2d(u.x * 28.0 + i * 50.0, u.y * 28.0)
			var fine: float = b.noise2.get_noise_2d(u.x * 24.0, u.y * 24.0 + i * 50.0)
			var d := u.length()
			if kind == "crack":
				var bend := u.x + 0.2 * sin(u.y * 3.0 + i) + rag * 0.35
				d = Vector2(bend * 3.4, u.y * 1.1).length()
			var v := 1.0 - smoothstep(0.1, 1.05, d + rag * 0.6 + fine * 0.18)
			v *= 1.0 - smoothstep(0.7, 1.0, u.length())
			# Squared: on a pale floor the middle burns out, and a straight ramp then
			# ends in a rim as hard as paint.
			v *= v
			img.set_pixel(px, py, Color(v, v, v))
	var tex := ImageTexture.create_from_image(img)
	return b.save_res(tex, "daylight_shape_%d" % i)


# --- outside: cages, cairns, the mouth ----------------------------------------------


func _lamp_post(holder: Node, id: String, x: float, y: float, lit: bool) -> void:
	## A short ash stake with an arm and an iron cage hung from it (pack 01).
	var wood := _tool()
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 2.45, rng.randf_range(-0.12, 0.12))
	b.call("_tube", wood, [Vector3(0, -0.3, 0), lean], [0.07, 0.055], DARK_WOOD, OAK, 6)
	var tip := lean + Vector3(0.62, -0.02, 0)
	b.call("_tube", wood, [lean - Vector3(0.1, 0.12, 0), tip], [0.045, 0.035], OAK, OAK, 5)
	b.call(
		"_tube",
		wood,
		[lean * 0.76, lean + Vector3(0.36, -0.06, 0)],
		[0.025, 0.025],
		DARK_WOOD,
		OAK,
		4
	)
	var xf := _xf(x, y, 135.0)
	var node := _put(holder, id, wood, _wood(), xf, 0.12, 2.2)
	if lit:
		# The flame hangs a hand from the stake: its shadow would cut the floor in half.
		(node.get_node("Mesh") as MeshInstance3D).cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
	var iron := _tool()
	var glow: SurfaceTool = _tool() if lit else null
	bk.cage(iron, glow, tip - Vector3(0.04, 0.12, 0), 1.0, Basis(Vector3.UP, rng.randf()))
	var im := _part(node, iron, _metal(), "%s_cage" % id, "Cage")
	im.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lit:
		_part(node, glow, _ember_mat(), "%s_flame" % id, "Flame").cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)


func _lamp_down(holder: Node, id: String, x: float, y: float) -> void:
	var wood := _tool()
	b.call(
		"_tube",
		wood,
		[Vector3(-1.2, 0.06, 0.2), Vector3(1.1, 0.14, -0.1)],
		[0.07, 0.055],
		DARK_WOOD,
		OAK,
		6
	)
	var node := _put(holder, id, wood, _wood(), _xf(x, y, 60.0))
	var iron := _tool()
	bk.cage(iron, null, Vector3(1.3, 0.28, -0.1), 1.1, Basis(Vector3(0, 0, 1), 1.35))
	_part(node, iron, _metal(), "%s_cage" % id, "Cage")


func _small_cairn(holder: Node, id: String, x: float, y: float, r: float) -> void:
	var st := _tool()
	for k in range(int(r * r * 11.0)):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var h := 0.42 * r * sqrt(maxf(0.0, 1.0 - d * d / (r * r)))
		h *= lerpf(0.55, 1.0, smoothstep(0.0, r * 0.5, d))  # dished where it was robbed
		var g: float = float(b.h_at(x + cos(a) * d, y + sin(a) * d)) - float(b.h_at(x, y))
		var tip := Basis.from_euler(Vector3(rng.randf() - 0.5, a * 3.0, rng.randf() - 0.5))
		bk.hewn(
			st,
			Transform3D(tip, Vector3(cos(a) * d, g + h * rng.randf_range(0.7, 1.0), -sin(a) * d)),
			Vector3(0.85, 0.5, 0.65) * rng.randf_range(0.6, 1.3),
			LIMESTONE.lerp(LIMESTONE_DARK, rng.randf() * 0.8),
			0.2,
			SNOW_SHADE.lerp(LIMESTONE, 0.45)
		)
	_put(holder, id, st, _dry_rock(), Transform3D(Basis(), w3(x, y, float(b.h_at(x, y)))))


func _kerb(holder: Node, id: String) -> void:
	## The kerb: long low slabs set on edge round the foot of the great cairn.
	var st := _tool()
	var m: Array = b.z["mounds"][0]
	var c := Vector2(m[0], m[1])
	var r := float(m[2]) + 0.35
	var origin := w3(c.x, c.y, float(b.h_at(c.x, c.y)))
	var a := 0.0
	while a < TAU:
		var w := rng.randf_range(1.5, 2.6)
		var am := a + w * 0.5 / r
		a += (w + 0.12) / r
		var p := c + Vector2(cos(am), sin(am)) * r
		if float(b.lerp_field(b.sd_walk, p.x, p.y)) < 0.9 or float(b.rock_over(p.x, p.y)) > 0.3:
			continue
		var h := rng.randf_range(0.75, 1.15)
		var foot := w3(p.x, p.y, float(b.h_at(p.x, p.y)) + h * 0.3) - origin
		var xf := Transform3D(Basis(Vector3.UP, am + PI * 0.5 + rng.randf_range(-0.06, 0.06)), foot)
		var col := LIMESTONE.lerp(LIMESTONE_DARK, rng.randf() * 0.5)
		bk.hewn(st, xf, Vector3(w, h, 0.5), col, 0.12, col.lerp(LICHEN, 0.4))
	_put(holder, id, st, _dry_rock(), Transform3D(Basis(), origin))


func _barrow_mouth(holder: Node, id: String, x: float, y: float) -> void:
	## The tomb's mouth made into a gate (packs 01, 02): portal stones and lintel,
	## oak posts and a beam against them, black cloth torn into tails, the door
	## thrown down on the forecourt. Local +x runs into the hill.
	var st := _tool()
	for side in [-1.0, 1.0]:
		var tip := Basis(Vector3(1, 0, 0), side * 0.06)
		bk.hewn(
			st,
			Transform3D(tip, Vector3(0.35, 1.25, side * 2.05)),
			Vector3(0.85, 3.1, 0.75),
			LIMESTONE,
			0.13
		)
		bk.hewn(
			st,
			Transform3D(tip, Vector3(-0.1, 0.75, side * 3.0)),
			Vector3(0.6, 1.9, 1.15),
			LIMESTONE_DARK.lerp(LIMESTONE, 0.6),
			0.13
		)
	var lintel := Transform3D(Basis(Vector3(1, 0, 0), 0.03), Vector3(0.45, 3.0, 0))
	bk.hewn(st, lintel, Vector3(1.0, 0.6, 5.2), LIMESTONE, 0.1, SNOW_SHADE.lerp(LIMESTONE, 0.4))
	# Two capstones still bridge the passage further in.
	for q in [[4.6, 2.75], [7.2, 2.6]]:
		bk.hewn(
			st,
			Transform3D(Basis(Vector3.UP, 0.08), Vector3(q[0], q[1], 0)),
			Vector3(0.9, 0.42, 4.2),
			LIMESTONE_DARK.lerp(LIMESTONE, 0.4),
			0.12
		)
	var node := _put(holder, id, st, _dry_rock(), _xf(x, y, 315.0))
	var wood := _tool()
	for side in [-1.0, 1.0]:
		var foot := Vector3(-0.35, -0.3, side * 1.62)
		b.call(
			"_tube",
			wood,
			[foot, foot + Vector3(0.05, 3.1, 0)],
			[0.15, 0.13],
			OAK * Color(0.7, 0.7, 0.7),
			OAK * 1.25,
			8
		)
	b.call(
		"_tube",
		wood,
		[Vector3(-0.4, 2.72, -2.5), Vector3(-0.4, 2.8, 2.4)],
		[0.14, 0.13],
		OAK * 1.2,
		OAK,
		8
	)
	# The door leaf, down in the forecourt with its straps still on.
	var leaf := Transform3D(Basis(Vector3.UP, 0.5), Vector3(-4.2, 0.1, -3.3))
	for k in range(5):
		_box(
			wood,
			leaf * Transform3D(Basis(), Vector3(0, 0, -0.68 + k * 0.34)),
			Vector3(2.3, 0.09, 0.31),
			OAK * Color.WHITE.lerp(Color(0.7, 0.7, 0.7), rng.randf())
		)
	for k in [-0.75, 0.75]:
		var strap := leaf * Transform3D(Basis(), Vector3(k, 0.07, 0))
		_box(wood, strap, Vector3(0.12, 0.04, 1.7), IRON)
	_part(node, wood, _wood(), "%s_timber" % id, "Timber")
	var cloth := _tool()
	for k in range(9):
		var z0 := -1.55 + k * 0.2
		var long: float = [2.1, 1.7, 2.3, 1.2, 1.6, 0.8, 1.0, 0.45, 0.6][k]
		_rag(cloth, Vector3(-0.5, 2.72, z0), 0.24, long, COURT_BLACK)
	_part(node, cloth, _cloth(), "%s_cloth" % id, "Cloth")


func _rag(st: SurfaceTool, top: Vector3, w: float, long: float, col: Color) -> void:
	## One torn tail of cloth hanging from `top`, narrowing to a ragged end.
	var prev := [top - Vector3(0, 0, w * 0.5), top + Vector3(0, 0, w * 0.5)]
	var sway := rng.randf_range(-0.12, 0.12)
	for i in range(1, 6):
		var t := i / 5.0
		var c := top + Vector3(sway * t + 0.05 * sin(t * 7.0 + w * 40.0), -long * t, sway * t * 0.6)
		var half := w * 0.5 * (1.0 - 0.7 * t * t)
		var cur := [c - Vector3(0, 0, half), c + Vector3(0, 0, half)]
		st.set_color(col * Color.WHITE.lerp(Color(1.8, 1.8, 1.8), 1.0 - t))
		for v in [prev[0], cur[0], cur[1], prev[0], cur[1], prev[1]]:
			st.add_vertex(v)
		prev = cur


func _threshold(holder: Node, id: String, x: float, y: float) -> void:
	## The carved entrance stone: a long low slab with pecked cups and rings on
	## the face toward the camera (Newgrange K1, pack 02).
	var st := _tool()
	bk.hewn(st, Transform3D(Basis(), Vector3(0, 0.38, 0)), Vector3(2.9, 0.95, 0.8), LIMESTONE, 0.06)
	var cut := LIMESTONE * 1.45
	for q in [[-0.85, 0.42, 0.3], [0.0, 0.46, 0.34], [0.85, 0.4, 0.27]]:
		for r in range(3):
			var rad: float = float(q[2]) * (r + 1) / 3.0
			var ring := []
			for k in range(15):
				var a := TAU * k / 14.0
				ring.append(Vector3(q[0] + cos(a) * rad, q[1] + sin(a) * rad, 0.43))
			var girth := []
			girth.resize(15)
			girth.fill(0.02)
			b.call("_tube", st, ring, girth, cut, cut, 4)
	var node := _put(holder, id, st, _dry_rock(), _xf(x, y, 65.0))
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 1.0, 0.8)
	_add_box(node, box, Vector3(0, 0.45, 0))


func _add_box(node: Node, box: BoxShape3D, at: Vector3, turn := 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	b.add(node, body, "Blocker%d" % node.get_child_count())
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = at
	cs.rotation.y = turn
	b.add(body, cs, "Shape")


func _barricade(holder: Node, id: String, x: float, y: float) -> void:
	var st := _tool()
	b.call(
		"_tube", st, [Vector3(-1.6, 0.6, 0), Vector3(1.6, 0.66, 0)], [0.12, 0.1], DARK_WOOD, OAK, 7
	)
	for k in range(7):
		var at := Vector3(-1.4 + k * 0.46, 0.62, 0)
		for side in [-1.0, 1.0]:
			var d := Vector3(rng.randf_range(-0.12, 0.12), 0.75, side * 0.62)
			b.call(
				"_tube", st, [at - d * 0.95, at, at + d], [0.045, 0.05, 0.008], OAK, OAK * 1.3, 5
			)
	_put(holder, id, st, _wood(), _xf(x, y, 120.0), 1.2, 1.0)


# --- the hold -----------------------------------------------------------------------


func _basin_stone(holder: Node, id: String, x: float, y: float) -> void:
	var st := _tool()
	bk.hewn(st, Transform3D(Basis(), Vector3(0, 0.2, 0)), Vector3(1.7, 0.5, 1.3), LIMESTONE, 0.08)
	b.call("_blob", st, Vector3(0, 0.42, 0), Vector3(0.6, 0.05, 0.45), LIMESTONE_DARK * 0.4, 0.1, 1)
	bk.bones(st, 9, 0.55)
	_put(holder, id, st, _dry_rock(), _xf(x, y, 40.0), 0.8, 0.6)


func _bone_heap(holder: Node, id: String, x: float, y: float) -> void:
	var st := _tool()
	bk.bones(st, 90, 1.5)
	_put(holder, id, st, b.mat("barrow_bone", Color.WHITE, 0.85), _xf(x, y, 0.0))


func _fire_basket(holder: Node, id: String, x: float, y: float) -> void:
	## An iron fire basket on three legs, coals low in it.
	var iron := _tool()
	for k in range(3):
		var a := TAU * k / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		b.call(
			"_tube", iron, [d * 0.5, d * 0.28 + Vector3(0, 0.85, 0)], [0.04, 0.035], IRON, IRON, 5
		)
	for k in range(10):
		var a := TAU * k / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		b.call(
			"_tube",
			iron,
			[d * 0.24 + Vector3(0, 0.78, 0), d * 0.42 + Vector3(0, 1.32, 0)],
			[0.022, 0.018],
			IRON,
			IRON,
			4
		)
	for q in [[0.27, 0.84], [0.36, 1.1], [0.42, 1.32]]:
		var ring := []
		var girth := []
		for k in range(13):
			var a := TAU * k / 12.0
			ring.append(Vector3(cos(a) * q[0], q[1], sin(a) * q[0]))
			girth.append(0.022)
		b.call("_tube", iron, ring, girth, IRON, IRON, 4)
	var node := _put(holder, id, iron, _metal(), _xf(x, y, 0.0), 0.5, 1.3)
	(node.get_node("Mesh") as MeshInstance3D).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	var coals := _tool()
	for k in range(11):
		var a := rng.randf() * TAU
		var d := rng.randf() * 0.24
		b.call(
			"_blob",
			coals,
			Vector3(cos(a) * d, 1.0 + rng.randf() * 0.16, sin(a) * d),
			Vector3(0.11, 0.08, 0.1),
			Color(1.0, 0.45, 0.14) * rng.randf_range(0.25, 1.0),
			0.3,
			0
		)
	_part(node, coals, _ember_mat(), "%s_coals" % id, "Coals").cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)


func _trestle(holder: Node, id: String, x: float, y: float) -> void:
	## The muster table thrown on its side, benches and cups about it.
	var st := _tool()
	var tip := Basis(Vector3(1, 0, 0), 1.2)
	for k in range(3):
		_box(
			st,
			(
				Transform3D(tip, Vector3(0, 0.45, 0))
				* Transform3D(Basis(), Vector3(0, 0, -0.34 + k * 0.34))
			),
			Vector3(3.0, 0.08, 0.32),
			OAK * Color.WHITE.lerp(Color(0.7, 0.68, 0.66), rng.randf())
		)
	for k in [-1.1, 1.1]:
		b.call(
			"_tube",
			st,
			[Vector3(k, 0.4, 0.1), Vector3(k * 1.05, 0.1, 0.95)],
			[0.06, 0.05],
			DARK_WOOD,
			OAK,
			5
		)
	var bench := Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.9, 0.22, 1.7))
	_box(st, bench, Vector3(2.0, 0.08, 0.3), OAK)
	for k in [-0.8, 0.8]:
		_box(
			st,
			bench * Transform3D(Basis(), Vector3(k, -0.12, 0)),
			Vector3(0.1, 0.2, 0.28),
			DARK_WOOD
		)
	for k in range(5):
		var at := Vector3(rng.randf_range(-1.4, 1.4), 0.05, rng.randf_range(0.8, 1.9))
		b.call("_tube", st, [at, at + Vector3(0.12, 0.02, 0.05)], [0.05, 0.06], OAK, OAK * 1.2, 6)
	_put(holder, id, st, _wood(), _xf(x, y, 75.0), 1.2, 0.9)


func _sparth(st: SurfaceTool, xf: Transform3D) -> void:
	## A sparth standing on its butt: 1.9 m ash haft, broad crescent blade.
	b.call(
		"_tube",
		st,
		[xf * Vector3.ZERO, xf * Vector3(0, 1.95, 0)],
		[0.03, 0.026],
		ASH_WOOD,
		ASH_WOOD,
		5
	)
	for k in range(5):
		var t := k / 4.0 - 0.5
		var w := 0.2 + 0.1 * (1.0 - 4.0 * t * t)
		var at := Transform3D(Basis(), Vector3(w * 0.5 + 0.02, 1.7 + t * 0.42, 0))
		_box(st, xf * at, Vector3(w, 0.1, 0.02), STEEL)


func _sparth_rack(holder: Node, id: String, x: float, y: float) -> void:
	var st := _tool()
	for k in [-1.2, 1.2]:
		b.call(
			"_tube", st, [Vector3(k, -0.1, 0), Vector3(k, 1.5, 0)], [0.07, 0.06], DARK_WOOD, OAK, 6
		)
	for h in [0.55, 1.3]:
		b.call("_tube", st, [Vector3(-1.35, h, 0), Vector3(1.35, h, 0)], [0.05, 0.05], OAK, OAK, 5)
	var node := _put(holder, id, st, _wood(), _xf(x, y, 95.0), 0.9, 1.4)
	var arms := _tool()
	for k in [0, 1, 3, 6]:
		var lean := Basis(Vector3(1, 0, 0), -0.16)
		_sparth(arms, Transform3D(lean, Vector3(-1.0 + k * 0.33, 0.0, 0.3)))
	var fallen := Basis(Vector3(0, 1, 0), 0.6) * Basis(Vector3(0, 0, 1), -1.5)
	_sparth(arms, Transform3D(fallen, Vector3(-0.4, 0.08, 1.1)))
	_part(node, arms, _metal(), "%s_arms" % id, "Sparths")


func _banner(holder: Node, id: String, x: float, y: float) -> void:
	## The constable's madder banner, a strip of the court's black sewn down it.
	var st := _tool()
	b.call("_tube", st, [Vector3(0, -0.2, 0), Vector3(0, 3.3, 0)], [0.06, 0.045], DARK_WOOD, OAK, 6)
	b.call(
		"_tube", st, [Vector3(0, 3.1, -0.75), Vector3(0, 3.1, 0.75)], [0.035, 0.035], OAK, OAK, 5
	)
	var node := _put(holder, id, st, _wood(), _xf(x, y, 315.0), 0.2, 3.0)
	var cloth := _tool()
	for k in range(6):
		var long := 1.9 - 0.25 * absf(k - 2.5) + rng.randf_range(-0.15, 0.15)
		_rag(cloth, Vector3(-0.05, 3.08, -0.62 + k * 0.25), 0.3, long, MADDER * 0.8)
	_rag(cloth, Vector3(-0.09, 3.1, 0.0), 0.34, 2.1, COURT_BLACK)
	_part(node, cloth, _cloth(), "%s_cloth" % id, "Cloth")


func _bier(holder: Node, id: String, x: float, y: float) -> void:
	## A stone bier. The first holds a gallowglass laid out in his mail; the second
	## is empty, its shroud dragged off.
	var st := _tool()
	bk.hewn(st, Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(2.5, 0.75, 1.1), LIMESTONE, 0.07)
	var node := _put(holder, id, st, _dry_rock(), _xf(x, y, 80.0), 1.0, 0.8)
	var cloth := _tool()
	if id.ends_with("1"):
		var body := _tool()
		for q in [
			[-0.1, 0.27, 0.13, 0.3],
			[0.32, 0.24, 0.12, 0.28],
			[-0.5, 0.26, 0.1, 0.2],
			[0.75, 0.32, 0.09, 0.2]
		]:
			b.call(
				"_blob",
				body,
				Vector3(q[0], 0.76, 0),
				Vector3(q[1], q[2], q[3]),
				Color(0.2, 0.2, 0.21),
				0.12,
				1
			)
		b.call(
			"_tube",
			body,
			[Vector3(-0.72, 0.78, 0), Vector3(-0.9, 0.8, 0), Vector3(-1.06, 0.8, 0)],
			[0.15, 0.13, 0.02],
			STEEL,
			STEEL,
			8
		)
		_sparth(body, Transform3D(Basis(Vector3(0, 0, 1), 1.57), Vector3(0.95, 0.93, 0.02)))
		_part(node, body, _metal(), "%s_dead" % id, "Dead")
		for k in range(4):
			_rag(cloth, Vector3(1.0 - k * 0.24, 0.72, 0.56), 0.2, 0.55, LINEN * 0.7)
	else:
		for k in range(8):
			var z0 := -0.4 + k * 0.12
			_rag(cloth, Vector3(1.25, 0.7, z0), 0.16, 0.68, LINEN)
		b.call(
			"_blob", cloth, Vector3(1.6, 0.05, 0.1), Vector3(0.6, 0.07, 0.5), LINEN * 0.85, 0.6, 1
		)
	_part(node, cloth, _cloth(), "%s_shroud" % id, "Shroud")


# --- the cage store and the lower gate ---------------------------------------------


func _build_cage_racks(holder: Node) -> void:
	var lanterns := LANTERN.new(b)
	lanterns.rng.seed = 3960
	var i := 0
	for q in b.z["cage_racks"]:
		var n := int(q[3])
		var half := n * 0.375
		var wood := _tool()
		rng.seed = 3900 + i
		for e in [-1.0, 1.0]:
			for s in [-1.0, 1.0]:
				b.call(
					"_tube",
					wood,
					[Vector3(e * half, -0.1, s * 0.4), Vector3(e * half, 2.35, -s * 0.05)],
					[0.065, 0.055],
					DARK_WOOD,
					OAK,
					6
				)
		b.call(
			"_tube",
			wood,
			[Vector3(-half - 0.25, 2.25, 0), Vector3(half + 0.25, 2.25, 0)],
			[0.07, 0.07],
			OAK,
			DARK_WOOD,
			6
		)
		var iron := _tool()
		var glow := _tool()
		var lit := int(q[4])
		for k in range(n):
			var hx := -half + (k + 0.5) * 0.75
			var drop := rng.randf_range(0.15, 0.55)
			var hook := Vector3(hx, 2.2 - drop, 0)
			b.call("_tube", iron, [Vector3(hx, 2.2, 0), hook], [0.014, 0.014], IRON, IRON, 3)
			var on := k >= (n - lit) / 2 and k < (n - lit) / 2 + lit
			var size := rng.randf_range(0.85, 1.1)
			var turn := Basis(Vector3.UP, rng.randf())
			if on:
				bk.cage(iron, glow, hook, size, turn)
			else:
				var hung := Basis.from_scale(Vector3.ONE * size)
				lanterns.dead(iron, Transform3D(turn * hung, hook - Vector3(0, 0.55 * size, 0)))
		var id := "cage_rack_%d" % i
		var node := _put(holder, id, wood, _wood(), _xf(q[0], q[1], q[2]))
		_part(node, iron, _metal(), "%s_cages" % id, "Cages").cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		if lit > 0:
			_part(node, glow, _ember_mat(), "%s_flames" % id, "Flames").cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
		var box := BoxShape3D.new()
		box.size = Vector3(half * 2.0 + 0.2, 2.2, 0.8)
		_add_box(node, box, Vector3(0, 1.1, 0))
		i += 1


func _cage_heaps(holder: Node, id: String) -> void:
	## The dead lanterns of the store, no two heaps alike (the layout's "cage_heaps"
	## says what each one is): thrown in a heap, banked against the wall, trodden flat
	## in the way, brought down with their rack, or set out in rows.
	var iron := _tool()
	var wood := _tool()
	var lanterns := LANTERN.new(b)
	lanterns.rng.seed = 3950
	var origin := w3(81, 303, float(b.h_at(81, 303)))
	var ground := func(p: Vector3) -> float:
		return float(b.h_at(p.x + origin.x, -(p.z + origin.z))) - origin.y
	for h in b.z["cage_heaps"]:
		var how: Dictionary = h.duplicate()
		how["turn"] = deg_to_rad(float(h["yaw"]))
		var at := w3(h["at"][0], h["at"][1], 0.0) - Vector3(origin.x, 0, origin.z)
		if h["kind"] == "ranks":
			lanterns.ranks(iron, at, how, ground)
			continue
		lanterns.heap(iron, at, how, ground)
		if h["kind"] == "rack":
			_fallen_rack(wood, at + Vector3(0, float(ground.call(at)), 0), float(how["turn"]))
	var rusty: Material = b.mat("barrow_rust", Color.WHITE, 0.9)
	var node := _put(holder, id, iron, rusty, Transform3D(Basis(), origin))
	_shadeless(node.get_node("Mesh"))
	_part(node, wood, _wood(), "%s_rack" % id, "FallenRack")
	var i := 0
	for h in b.z["cage_heaps"]:
		var foot := w3(h["at"][0], h["at"][1], float(b.h_at(h["at"][0], h["at"][1]))) - origin
		var tall := float(h.get("tall", 0.3))
		var turn := deg_to_rad(float(h["yaw"]))
		var spread := Vector3(float(h["wide"]), 1.0, float(h["deep"]))
		var box := BoxShape3D.new()
		box.size = Vector3(spread.x * 1.6, tall + 0.4, spread.z * 1.6)
		_add_box(node, box, foot + Vector3(0, box.size.y * 0.5, 0), turn)
		if h["kind"] == "rack":
			# The trestle that still stands, up to its beam.
			var trestle := BoxShape3D.new()
			trestle.size = Vector3(0.6, 1.6, 1.0)
			_add_box(node, trestle, foot + Basis(Vector3.UP, turn) * Vector3(-1.35, 0.8, 0), turn)
		var rows := [[1.05, -0.1], [0.92, tall * 0.55], [0.45, tall + 0.35]]
		if h["kind"] == "ranks":
			rows = [[1.0, -0.1], [1.0, 0.4]]
		var shade := _lathe_shade(node, "cage_heap_%d" % i, rows, rows[-1][1] + 0.1)
		shade.transform = Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(spread), foot)
		i += 1


func _fallen_rack(st: SurfaceTool, at: Vector3, turn: float) -> void:
	## One of the lantern racks gone over: a trestle still up on one leg pair, the beam
	## down across the heap and the other legs flat under it.
	var yaw := Basis(Vector3.UP, turn)
	var sticks := [
		[Vector3(-1.55, 0.0, -0.42), Vector3(-1.2, 1.55, 0.02), 0.06],
		[Vector3(-1.5, 0.0, 0.46), Vector3(-1.17, 1.6, -0.05), 0.06],
		[Vector3(-1.45, 1.52, 0.0), Vector3(1.8, 0.12, 0.3), 0.068],
		[Vector3(0.2, 0.07, -0.9), Vector3(1.8, 0.1, -0.5), 0.06],
		[Vector3(0.5, 0.34, 0.55), Vector3(1.7, 0.06, 0.9), 0.055],
	]
	for q in sticks:
		var line := [at + yaw * (q[0] as Vector3), at + yaw * (q[1] as Vector3)]
		b.call("_tube", st, line, [q[2], q[2] * 0.85], DARK_WOOD, OAK, 6)


func _lower_gate(holder: Node, id: String, x: float, y: float) -> void:
	## A drystone wall across the cave mouth with one way through: jambs, a long
	## lintel and a portcullis jammed half up. Local +x is the way out.
	var st := _tool()
	var xf := _xf(x, y, 338.0)
	for side in [-1.0, 1.0]:
		for c in range(7):
			bk.hewn(
				st,
				Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)),
					Vector3(0, 0.22 + c * 0.48, side * 2.15)
				),
				Vector3(1.25, 0.52, 0.95),
				LIMESTONE.lerp(LIMESTONE_DARK, rng.randf() * 0.5),
				0.07
			)
		var z0 := 2.7
		while z0 < 9.0:
			var w := rng.randf_range(0.6, 1.1)
			var p := xf * Vector3(0, 0, side * (z0 + w * 0.5))
			var g: float = float(b.h_at(p.x, -p.z)) - xf.origin.y
			var courses := int(clampf((3.3 - g) / 0.36, 0.0, 9.0) * (1.0 - 0.06 * (z0 - 2.7)))
			for c in range(courses):
				bk.hewn(
					st,
					Transform3D(
						Basis(),
						Vector3(
							rng.randf_range(-0.06, 0.06), g + 0.15 + c * 0.36, side * (z0 + w * 0.5)
						)
					),
					Vector3(0.9, 0.38, w),
					LIMESTONE.lerp(LIMESTONE_DARK, rng.randf() * 0.7),
					0.09
				)
			z0 += w
	bk.hewn(st, Transform3D(Basis(), Vector3(0, 3.6, 0)), Vector3(1.2, 0.55, 5.4), LIMESTONE, 0.07)
	var node := _put(holder, id, st, _dry_rock(), xf)
	var iron := _tool()
	var jam := Transform3D(Basis(Vector3(1, 0, 0), 0.05), Vector3(0.1, 0, 0))
	for k in range(7):
		var z1 := -1.5 + k * 0.5
		b.call(
			"_tube",
			iron,
			[jam * Vector3(0, 3.5, z1), jam * Vector3(0, 2.35, z1), jam * Vector3(0, 2.1, z1)],
			[0.04, 0.04, 0.005],
			IRON,
			IRON,
			5
		)
	for h in [2.5, 2.95, 3.35]:
		var bar := [jam * Vector3(0, h, -1.65), jam * Vector3(0, h, 1.65)]
		b.call("_tube", iron, bar, [0.035, 0.035], IRON, IRON, 5)
	_part(node, iron, _metal(), "%s_portcullis" % id, "Portcullis")
