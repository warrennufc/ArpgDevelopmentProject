extends "res://tools/world/levels/dress_kilfarrow.gd"
## Dresser for the Thorn Abbey, Act 3's boss zone (World & Levels tool, not
## shipped): a drowned convent on the hill above Kilfarrow, grown through by the
## Abbess's black briar. Ground, planting, briar and air here; stone in
## abbey_works.gd, props in abbey_yard.gd, the dead in abbey_graves.gd, her flowers and
## roots in abbey_bower.gd, lamps in abbey_light.gd. Concept view:
## docs/art/inspiration/2026-12-26-act3-thorn-abbey. Original work.

const ABBEY_WORKS := preload("res://tools/world/levels/abbey_works.gd")
const ABBEY_YARD := preload("res://tools/world/levels/abbey_graves.gd")
const ABBEY_BOWER := preload("res://tools/world/levels/abbey_bower.gd")
const ABBEY_LIGHT := preload("res://tools/world/levels/abbey_light.gd")
const ABBEY_FOLK := preload("res://tools/world/levels/abbey_folk.gd")
const ALMONRY := preload("res://tools/world/levels/abbey_almonry.gd")
const BRIAR_WAY := preload("res://tools/world/levels/abbey_briar_way.gd")
const PONDS := preload("res://tools/world/levels/abbey_ponds.gd")
const STAND_GROUND := preload("res://tools/world/levels/stand_ground.gd")
## Floors under a roof once: x0, y0, x1, y1, how whole the paving is.
const FLOORS := [
	[93.0, 93.0, 137.0, 107.0, 1.0],
	[125.8, 106.0, 134.4, 112.0, 1.0],
	[98.0, 112.0, 134.2, 146.0, 0.95],
	[72.5, 146.0, 97.6, 166.4, 0.85],
	[92.5, 84.0, 98.0, 93.0, 0.7],
	[156.0, 13.0, 164.0, 26.0, 0.8],
	[58.0, 257.0, 64.0, 270.0, 0.7]
]
## Metres of thorn, dead oak and long grass past the edge of the walk.
const REACH := 26.0
## Half the game camera's frame laid on the ground, across and along, with room for a
## heap's own spread and the camera's lag.
const VIEW_HALF := Vector2(19.0, 18.5)

## The dusk mist that lies in her thicket (wood_haze.gdshaderinc).
const HAZE := Color(0.155, 0.145, 0.23)
## How a cane is thrown again when it would pass through the hero: how far it swings, in
## radians, how much of its reach is left, and how many metres back it roots. One that
## heaves higher than HANGS_FROM may end in the air instead, about HANG_END over the floor.
const SWINGS: Array[float] = [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95]
const SHORTER: Array[float] = [1.0, 0.85, 0.7, 0.55, 0.4, 0.28]
const STEPS_BACK: Array[float] = [0.0, 0.6, 1.2]
const HANGS_FROM := 2.9
const HANG_END := 2.2
## What hangs keeps at least this much of its reach, or it would stand there as a pole.
const HANG_REACH := 0.55
## Metres a barb stands out from the thickest cane.
const BARB := 0.37
## The ways a heap of the thicket is turned before it is made smaller, and its sizes.
const HEAP_TURNS := 16
## Metres from the walk past which no heap can reach it.
const HEAP_REACH := 6.0
## Walls lower than this are garden walls: her thorn may come over them.
const ROOM_WALL := 3.5
const HEAP_SIZES: Array[float] = [1.0, 0.85, 0.7, 0.55, 0.4]

var bower: RefCounted
## Where her thorn would be inside him (stand_ground.gd).
var ground: RefCounted
## Where the hero can stand, on a 2 m grid turned with the camera.
var _stands: Array[Vector2] = []


func _init() -> void:
	light = ABBEY_LIGHT.new()


func _find_gate(builder: Object) -> void:
	b = builder
	_gate = Vector2(b.z["markers"]["entrance"][0], b.z["markers"]["entrance"][1])


# --- ground ----------------------------------------------------------------------


func _paved(x: float, y: float) -> float:
	var out := 0.0
	for f in FLOORS:
		var inside := minf(minf(x - f[0], f[2] - x), minf(y - f[1], f[3] - y))
		out = maxf(out, smoothstep(-0.6, 0.6, inside) * f[4])
	# The beacon-keepers' yard, heaved up by her roots.
	var t: Dictionary = b.z["abbey"]["tower"]
	var far := Vector2(x, y).distance_to(Vector2(t["pos"][0], t["pos"][1]))
	var worn: float = b.noise.get_noise_2d(x * 4.0, y * 4.0) * 3.0
	return maxf(out, 0.8 * smoothstep(11.6, 10.0, far + worn))


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/town_ground.gdshader") as Shader


func terrain_color(builder: Object, x: int, y: int) -> Color:
	## Weights: grass, mud, leaf litter, wetness (town_ground.gdshader).
	_find_gate(builder)
	var i: int = b.idx(x, y)
	var walk: float = b.sd_walk[i]
	var n: float = b.noise.get_noise_2d(x * 1.6 + 40.0, y * 1.6) * 0.5 + 0.5
	var fine: float = b.noise2.get_noise_2d(x * 1.1, y * 1.1) * 0.5 + 0.5
	var trod := smoothstep(0.2, 0.9, float(b.road[i])) * (0.6 + 0.4 * n)
	var paved := _paved(x, y)
	var grass := (1.0 - 0.65 * trod) * (0.95 - 0.35 * n)
	var mud := 0.25 + 0.75 * trod
	var litter := 0.2 + 0.7 * smoothstep(0.5, 0.75, fine)
	if walk > 0.5:
		# Under the briar nothing green is left.
		grass *= 0.45
		litter += 0.5
	var wet := 0.26 + 0.36 * n
	if paved > 0.3:
		grass *= 1.0 - paved * smoothstep(1.2, -0.8, walk)
		mud = 0.7
		wet += 0.12
	var pool: float = b.sd_pool[i]
	if pool < 2.2:
		var t := smoothstep(2.2, 0.2, pool)
		mud = maxf(mud, t * 1.2)
		grass *= 1.0 - t * 0.8
		wet = maxf(wet, 0.55 + 0.45 * t)
	return Color(grass, mud, litter, clampf(wet, 0.0, 1.0))


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	_find_gate(builder)
	var soot := 0.0
	for q in [[80.4, 163.6, 3.0], [106.8, 240.0, 4.6], [163.0, 29.6, 1.6]]:
		var far := Vector2(x, y).distance_to(Vector2(q[0], q[1]))
		soot = maxf(soot, 1.0 - smoothstep(q[2] * 0.4, q[2], far))
	# Nothing lies pale under her thicket: rotted leaf, black and wet.
	soot = maxf(soot, 0.62 * smoothstep(1.4, 5.0, float(b.sd_walk[b.idx(x, y)])))
	return _pack_uv2(_paved(x, y), soot, _worn(x, y))


func _chains() -> Array:
	return b.z["abbey"]["worn"]


func tune_terrain_material(m: ShaderMaterial) -> void:
	super(m)
	# QA: dark mobs were lost on dark ground. Trodden earth and dead grass stay pale
	# in the dusk, and the wet no longer turns whole yards black.
	m.set_shader_parameter("lift", 1.45)
	m.set_shader_parameter("grass_tint", Color(1.12, 0.93, 0.82))
	# Floors of big limestone flags, not street cobbles, rubbed paler down the middle.
	m.set_shader_parameter("sett_size", Vector2(0.98, 0.66))
	m.set_shader_parameter("sett_square", 14.0)
	m.set_shader_parameter("worn_stone", Color(0.48, 0.46, 0.45))
	m.set_shader_parameter("chippings", Color(0.455, 0.432, 0.392))
	m.set_shader_parameter("way_dry", 1.0)
	m.set_shader_parameter("frayed", 0.55)


# --- materials ----------------------------------------------------------------------


func stone_mat(opens: bool) -> Material:
	if not opens:
		return super(false)
	# Wider than the town's: a whole fight must show over a wall, not only the hero.
	var m := _shader_mat("abbey_stone_open_material", "town_stone_open")
	m.set_shader_parameter("open_radius", Vector2(17.0, 11.0))
	return b.save_res(m, "abbey_stone_open_material")


func glass_mat(opens: bool) -> Material:
	var m := super(opens) as ShaderMaterial
	m.set_shader_parameter("open_radius", Vector2(17.0, 11.0))
	return b.save_res(m, "town_pane_%s" % ("open" if opens else "shut"))


# --- build ----------------------------------------------------------------------------


func build(builder: Object) -> void:
	_find_gate(builder)
	kit = KIT.new(b)
	drift.seed = int(b.z["seed"]) + 55
	drift.frequency = 0.075
	drift.fractal_octaves = 2
	kit.bramble_from = Color(0.1, 0.105, 0.115)
	kit.bramble_to = Color(0.2, 0.15, 0.17)
	kit.bloom_heart = Color(0.72, 0.5, 0.86)
	kit.bloom_petal = Color(0.3, 0.17, 0.5)
	var glow := kit.bloom_mat() as StandardMaterial3D
	glow.emission = Color(0.34, 0.17, 0.78)
	glow.emission_energy_multiplier = 0.75
	marks = LANDMARKS.new(b, kit)
	bower = ABBEY_BOWER.new(self)
	misty = true
	for m in [kit.thorn_mat(), kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]:
		(m as ShaderMaterial).set_shader_parameter("haze_color", HAZE)
		(m as ShaderMaterial).set_shader_parameter("haze_top", 3.4)
		(m as ShaderMaterial).set_shader_parameter("haze_strength", 0.95)
	var abbey: Dictionary = b.z["abbey"]
	var region := b.zroot.get_node("NavigationRegion3D") as NavigationRegion3D
	ground = STAND_GROUND.new(b, region.navigation_mesh)
	for q: Array in b.z["keep_off"]:
		var on_floor := func(x: float, y: float) -> bool: return _floor_sd(x, y) < 0.0
		ground.hold(Vector2(q[0], q[1]), float(q[2]) + 0.6, on_floor)
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	var works := ABBEY_WORKS.new(self)
	var yard := ABBEY_YARD.new(self)
	for w in abbey["walls"]:
		works.abbey_wall(props, w)
	for i in range(abbey["arcades"].size()):
		works.arcade(props, abbey["arcades"][i], i)
	for i in range(abbey["piers"].size()):
		works.pier(props, abbey["piers"][i], i)
	for lm in b.z["landmarks"]:
		if lm["kind"] in ["alms_gate", "postern"]:
			works.call(lm["kind"], props, lm["id"], lm["pos"])
	works.round_tower(props, abbey["tower"])
	for i in range(abbey["props"].size()):
		yard.prop(props, abbey["props"][i], i)
	yard.gravestones(props, abbey["stones"])
	yard.grave_lights(props, abbey["grave_lights"])
	ALMONRY.new(self).build_place(props, abbey["almonry"])
	BRIAR_WAY.new(self).build_place(props, abbey["briar_way"])
	PONDS.new(self).build_place(props, abbey["ponds"])
	_briar(props, abbey["briar"])
	_garth_thorn(props)
	_tower_thorn(props, abbey["tower"])
	bower.fallen_petals(props)
	bower.thorn_feet(props, abbey["thorn_feet"])
	var foliage: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	_plant_thicket(foliage)
	_plant_ground(foliage)
	_plant_ivy(foliage)
	_float_leaves(foliage)
	# PLACEHOLDER figures: the two the town is waiting for, and those they live with.
	ABBEY_FOLK.new(b).build(b.add(b.zroot, Node3D.new(), "Folk"))
	b.call("_build_waypoint_stone", props)


func build_atmosphere(builder: Object, holder: Node) -> void:
	_find_gate(builder)
	_seat_waypoint_ember()
	light.build_fires(b, holder)
	var rain := WEATHER.new()
	rain.b = b
	rain.call("_build_rain", holder)
	for node in holder.get_children():
		if String(node.name).begins_with("Rain_"):
			(node as GPUParticles3D).amount = 420
	var streak := load(b.out_dir + "/rain_streak.res") as QuadMesh
	(streak.material as ShaderMaterial).set_shader_parameter("strength", 0.34)
	b.save_res(streak, "rain_streak")
	_ground_mist(holder)
	_petal_fall(holder)
	_moths(holder)


func _petal_fall(holder: Node) -> void:
	## Her petals come down on every room and yard, thickest where she is rooted.
	for cl in b.z["clearings"]:
		var c: Array = cl["center"]
		var r: Array = cl["radii"]
		var hers: bool = cl["name"] == "tower_garth"
		_petals(holder, cl["name"], c, r, float(cl["height"]), 60 if hers else 18)
	_petals(holder, "church", [115, 100], [20, 6], 1.2, 26)
	_petals(holder, "cloister", [116, 129], [17, 16], 1.1, 34)


func _petals(holder: Node, id: String, c: Array, r: Array, floor_y: float, n: int) -> void:
	var at: Vector3 = b.w3(c[0], c[1], floor_y + 4.5)
	var box := Vector3(r[0], 2.6, r[1])
	var way := Vector3(0.28, -0.5, 0.16)
	var tone := Color(0.5, 0.36, 0.62)
	b.call("_particles", holder, "Petals_%s" % id, at, box, n, tone, 0.35, 11.0, way, 0.17)
	var fall := holder.get_node("Petals_%s" % id) as GPUParticles3D
	var turn := fall.process_material as ParticleProcessMaterial
	turn.angle_max = 360.0
	turn.angular_velocity_min = -70.0
	turn.angular_velocity_max = 70.0
	var m := (fall.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	m.albedo_texture = _petal_picture()
	m.emission_texture = m.albedo_texture
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY


# --- briar ---------------------------------------------------------------------------------


func _briar(holder: Node, canes: Array) -> void:
	for i in range(canes.size()):
		var c: Array = canes[i]
		kit.rng.seed = 700 + i
		rng.seed = 900 + i
		var parts := _thorn_parts()
		var foot := Vector3(c[0], b.h_at(c[0], c[1]), -float(c[1]))
		var out := Vector3(c[2], 0, -float(c[3])).normalized()
		var heads := []
		for k in range(8):
			var side := out.cross(Vector3.UP) * rng.randf_range(-1.3, 1.3)
			var turn := out.rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
			var far: float = c[4] * rng.randf_range(0.45, 1.0)
			var pts := _clear_arch(foot, side, turn, far, float(c[5]) * rng.randf_range(0.6, 1.05))
			_thorn(parts[0], parts[1], parts[2] if c[6] else null, pts, rng.randf_range(0.04, 0.12))
			heads.append(foot + pts[4])
		if c[6]:
			for k in range(3):
				bower.great_bloom(parts, heads[k] - foot, out + Vector3(0.6, 0.5, 0.6), 0.32)
			sources.append(["bloom", heads[0]])
		_save_thorn(holder, parts, "Briar_%02d" % i, foot)


func _thorn_parts() -> Array:
	return [kit.begin(), kit.begin(), kit.begin(), kit.begin()]


func _save_thorn(holder: Node, parts: Array, id: String, foot: Vector3) -> void:
	var made := [
		[parts[0], kit.thorn_mat()],
		[parts[1], kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)],
		[parts[2], kit.bloom_mat()]
	]
	if not parts[3].commit_to_arrays()[Mesh.ARRAY_VERTEX] == null:
		made.append([parts[3], _shader_mat("abbess_petal_material", "abbess_petal")])
	var mesh: Mesh = kit.save(made, id.to_lower())
	b.call("_prop_body", holder, id, mesh, Transform3D(Basis(), foot))


func _clear_arch(foot: Vector3, start: Vector3, out: Vector3, reach: float, peak: float) -> Array:
	## The cane as it was thrown if it leaves the walk alone. If it would come down through
	## a standing hero it swings aside; then a tall one hangs from the wall it climbed, over
	## his head, and a low one falls short.
	var knock := rng.randf_range(-0.8, 0.8)
	var best := []
	var least := 1 << 30
	var still := Transform3D(Basis(), foot)
	# [whether it hangs, how much of its reach is left, how far back it roots]
	var throws := [[false, 1.0, 0.0]]
	# A tall one hangs before it falls short: short, it would hide behind its own wall.
	for hangs: bool in [true, false] if peak > HANGS_FROM else [false]:
		for short: float in SHORTER:
			if hangs and short < HANG_REACH:
				continue
			for back: float in STEPS_BACK:
				throws.append([hangs, short, back])
	for q: Array in throws:
		for swing: float in SWINGS:
			var way := out.rotated(Vector3.UP, swing)
			# One that falls short heaves lower too: a hoop, not a stake.
			var high: float = peak if q[0] else peak * sqrt(q[1])
			var pts := _arch(foot, start - out * q[2], way, reach * q[1], [high, knock, q[0]])
			var n: int = ground.in_him(STAND_GROUND.along(pts, 0.12, BARB), still)
			if n < least:
				least = n
				best = pts
			if n == 0:
				return pts
	print("a cane at %s still passes through him, %d points" % [foot, least])
	return best


func _arch(foot: Vector3, start: Vector3, out: Vector3, reach: float, o: Array) -> Array:
	## A cane that heaves up, over and down to the ground it reaches. o: how high it
	## heaves, how it wavers, and whether it ends in the air instead.
	var pts := []
	var peak: float = o[0]
	var knock := out.cross(Vector3.UP) * float(o[1])
	for i in range(12):
		var t := i / 11.0
		var p := start + out * reach * t + knock * sin(t * 5.0) * 0.35
		var floor_y: float = b.h_at(foot.x + p.x, -(foot.z + p.z))
		# What hangs climbs the wall steeply first, or it would cross him on its way up.
		var high := peak * pow(sin(PI * minf(t * 1.06, 1.0)), 0.4 if o[2] else 0.8)
		if o[2] and t > 0.5:
			high = lerpf(peak, HANG_END + 0.15, smoothstep(0.45, 1.0, t))
		p.y = floor_y - foot.y - 0.15 + high
		pts.append(p)
	return pts


func _garth_thorn(holder: Node) -> void:
	## Her first thorn, risen out of the black water in the middle of the cloister.
	var foot := Vector3(116, 0.7, -129)
	kit.rng.seed = 1601
	rng.seed = 1602
	var parts := _thorn_parts()
	var crown := []
	for k in range(9):
		var a := TAU * k / 9.0
		var lean := Vector3(cos(a), 0, sin(a))
		var tall := rng.randf_range(3.0, 4.8)
		var pts := []
		for i in range(14):
			var t := i / 13.0
			var wind := a + t * 3.4
			var r := 0.75 * (1.0 - t * 0.5) + pow(t, 3.0) * rng.randf_range(2.0, 3.6)
			var rise := tall * sin(t * PI * 0.62)
			pts.append(Vector3(cos(wind) * r, rise - 0.5, sin(wind) * r) + lean * 0.3)
		_thorn(parts[0], parts[1], parts[2], pts, rng.randf_range(0.16, 0.3))
		crown.append(pts[9])
	for k in range(5):
		var p: Vector3 = crown[k * 2 % 9]
		bower.great_bloom(parts, p, Vector3(p.x, 1.6, p.z) + Vector3(0.9, 0, 0.9), 0.75)
	sources.append(["great_bloom", foot + Vector3(0.5, 3.2, 0.5)])
	_save_thorn(holder, parts, "Briar_garth", foot)


func _tower_thorn(holder: Node, t: Dictionary) -> void:
	## Trunks as thick as a man coil up the dead beacon; where they leave it they lie
	## along the garth's north rim, off the fighting ground.
	var foot := Vector3(t["pos"][0], b.h_at(t["pos"][0], t["pos"][1]), -float(t["pos"][1]))
	kit.rng.seed = 1701
	rng.seed = 1702
	var parts := _thorn_parts()
	for k in range(9):
		var a0 := TAU * k / 9.0 + rng.randf_range(-0.3, 0.3)
		var way := 1.0 if k % 3 else -1.0
		var turns := rng.randf_range(0.8, 1.7)
		var top := rng.randf_range(6.0, float(t["height"]) - 1.0)
		var thick := rng.randf_range(0.16, 0.34)
		var pts := []
		var n := 30
		for i in range(n):
			var u := i / (n - 1.0)
			var a := a0 + way * turns * TAU * u
			var r: float = float(t["r"]) * (1.0 - 0.013 * top * u) + thick * 0.8
			r += 0.7 * smoothstep(0.12, 0.0, u) + 0.15 * sin(u * 21.0 + k)
			pts.append(Vector3(cos(a) * r, -0.3 + top * pow(u, 1.15), sin(a) * r))
		_thorn(parts[0], parts[1], parts[2], pts, thick)
	# Her flowers on the face the camera sees, in one climbing drift.
	for q in [[20, 2.4, 0.95], [58, 3.9, 0.75], [38, 5.3, 1.1], [74, 7.2, 0.8], [30, 8.8, 0.9]]:
		var turn := deg_to_rad(q[0])
		var out := Vector3(cos(turn), 0, sin(turn))
		var skin: float = float(t["r"]) * (1.0 - 0.013 * q[1]) + 0.45
		bower.great_bloom(parts, out * skin + Vector3(0, q[1], 0), out + Vector3(0, 0.45, 0), q[2])
	bower.roots(parts, foot, float(t["r"]))
	var rim := [[6.8, -1.8, 1.5], [10.2, -0.9, 1.25], [-6.6, -0.6, 1.35], [3.6, -4.4, 1.1]]
	for q in rim:
		var at := Vector3(q[0], 0, q[1] - 2.0)
		at.y = b.h_at(foot.x + at.x, -(foot.z + at.z)) - foot.y + 1.3
		bower.great_bloom(parts, at, Vector3(0.5, 0.75, 0.6), q[2])
		for k in range(3):
			var bend := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
			var stem := [
				at + bend * 1.6 - Vector3(0, 1.7, 0), at + bend * 0.7 - Vector3(0, 0.6, 0), at
			]
			kit.tube(parts[0], stem, [0.22, 0.16, 0.1], {"moss": -0.4, "sides": 6})
		sources.append(["great_bloom", foot + at + Vector3(0, 0.5, 0)])
	_save_thorn(holder, parts, "Briar_tower", foot)
	bower.heaved_flags(holder, foot, float(t["r"]))
	bower.crown(holder, foot, b.z["abbey"]["seat"])


# --- planting -----------------------------------------------------------------------------------


func _solid_near(x: float, y: float, r: float) -> bool:
	## Inside or against a wall, the tower or a floor that once had a roof.
	if _paved(x, y) > 0.3:
		return true
	var p := Vector2(x, y)
	for w in b.z["abbey"]["walls"]:
		var l: Array = w["line"]
		var near := Geometry2D.get_closest_point_to_segment(
			p, Vector2(l[0], l[1]), Vector2(l[2], l[3])
		)
		if near.distance_to(p) < 0.7 + r:
			return true
	var t: Dictionary = b.z["abbey"]["tower"]
	return p.distance_to(Vector2(t["pos"][0], t["pos"][1])) < float(t["r"]) + 0.8 + r


func _in_any_view(x: float, y: float) -> bool:
	## Whether the fixed camera can ever frame a plant here, from anywhere on the walk.
	if _stands.is_empty():
		for gy in range(b.by0, b.by1, 2):
			for gx in range(b.bx0, b.bx1, 2):
				if _floor_sd(gx, gy) <= 0.0:
					_stands.append(Vector2(gx - gy, gx + gy) * 0.7071)
	# Turned with the camera: x across the screen, y away along the ground. Half the
	# frame is 16 m wide and 15.6 m deep; a tall plant shows from below.
	var p := Vector2(x + y, y - x) * 0.7071
	for stand in _stands:
		var away := p.y + stand.x
		if absf(p.x - stand.y) < VIEW_HALF.x and away < VIEW_HALF.y and away > -VIEW_HALF.y - 5.0:
			return true
	return false


func _plant_thicket(holder: Node) -> void:
	## What walls the way in: her briar in heaps, dead oaks standing in it.
	# The last is what stands deep in, where nobody sees a barb.
	var heaps := [
		kit.thicket("thicket_a", 51, {"canes": 15, "mothers": 3, "reach": 2.5}),
		kit.thicket("thicket_b", 52, {"canes": 13, "mothers": 3, "reach": 2.1, "blooms": 2}),
		kit.thicket("thicket_c", 53, {"canes": 17, "mothers": 4, "reach": 3.0}),
		kit.thicket(
			"thicket_deep",
			54,
			{"canes": 11, "mothers": 4, "reach": 3.0, "barbs": false, "casts": false}
		)
	]
	var dead := [
		kit.oak("oak_dead", 13, 8.5, {"tints": KIT.RUSSET, "leaves": 0.1, "moss": 0.7}),
		kit.snag("snag_a", 81, 6.0)
	]
	var fern: Mesh = kit.fronds(
		"bracken_b",
		42,
		{
			"cells": KIT.BRACKEN,
			"tints": [Color(0.25, 0.2, 0.15), Color(0.17, 0.15, 0.13)],
			"count": 7,
			"length": 0.95,
			"rise": 0.6,
			"flat": 0.5
		}
	)
	var heap_x := [[], [], [], []]
	var shade_x := [[], [], [], []]
	var dead_x := [[], []]
	var fern_x := []
	var stood: Array[Vector2] = []
	var canes := heaps.map(func(q: Array) -> PackedVector3Array: return STAND_GROUND.edges(q[0]))
	rng.seed = int(b.z["seed"]) + 100
	var spots := _spread(
		1.7,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s < 1.2 or s > REACH or not _dry(x, y, 0.6) or _solid_near(x, y, 0.9):
				return 0.0
			if not _in_any_view(x, y):
				return 0.0
			return 0.88 if s < 9.0 else 0.6
	)
	for p in spots:
		var tree_top := _sight_top(p.x, p.y, 2.5)
		var crowded := stood.any(func(q: Vector2) -> bool: return q.distance_to(p) < 5.5)
		if not crowded and tree_top > 9.0 and rng.randf() < 0.3:
			stood.append(p)
			_put(dead_x[rng.randi_range(0, 1)], p.x, p.y, rng.randf_range(0.75, 1.1), 0.1, tree_top)
		var top := _sight_top(p.x, p.y, 1.0)
		var size := clampf(top / 1.6, 0.0, 1.25) * rng.randf_range(0.75, 1.1)
		if size > 0.35:
			# It flowers in drifts, not everywhere.
			var flowering := drift.get_noise_2d(p.x * 0.9 + 300.0, p.y * 0.9) > 0.24
			var inland := _floor_sd(p.x, p.y)
			var kind := 1 if flowering else (3 if inland > 7.0 else rng.randi_range(0, 1) * 2)
			_put(heap_x[kind], p.x, p.y, size)
			var at: Transform3D = heap_x[kind][-1][0]
			var walls := _walls_beside(at.origin)
			if inland < HEAP_REACH or walls:
				heap_x[kind][-1][0] = _clear_heap(at, canes[kind], walls)
			# Only what overhangs the floor needs to throw its shade there.
			if inland < 4.0:
				shade_x[kind].append(heap_x[kind][-1])
		if rng.randf() < 0.4:
			_put(fern_x, p.x + rng.randf(), p.y + rng.randf(), rng.randf_range(0.6, 1.1))
	for k in range(heaps.size()):
		var casts := [heap_x[k], shade_x[k]]
		_scatter_shaded(holder, "Thicket%d" % k, heaps[k][0], heaps[k][1], casts)
	for k in range(2):
		_scatter(holder, "DeadOak%d" % k, dead[k], dead_x[k])
	_scatter(holder, "Bracken", fern, fern_x, false)
	var heaped := heap_x.map(func(list: Array) -> int: return list.size())
	print("thicket %s, dead oaks %d" % [heaped, stood.size()])


func _clear_heap(at: Transform3D, canes: PackedVector3Array, walls: Array) -> Transform3D:
	## The heap turned, and if need be made smaller, until none of it is where he stands
	## and none has come through the wall it grows behind.
	var best := at
	var least := 1 << 30
	for size in HEAP_SIZES:
		for k in range(HEAP_TURNS):
			var turn := Basis(Vector3.UP, TAU * k / HEAP_TURNS).scaled(Vector3.ONE * size)
			var tried := Transform3D(at.basis * turn, at.origin)
			var n: int = ground.in_him(canes, tried)
			for w: Array in walls if n < least else []:
				n += _through(w, canes, tried)
			if n < least:
				least = n
				best = tried
			if n == 0:
				return tried
	print("a heap at %s still passes through him or a wall, %d points" % [at.origin, least])
	return best


func _walls_beside(at: Vector3) -> Array:
	## The walls of rooms a heap rooted here could reach: both ends in the plan, and the top.
	var out := []
	var p := Vector2(at.x, -at.z)
	for w in b.z["abbey"]["walls"]:
		if float(w["height"]) < ROOM_WALL:
			continue
		var from := Vector2(w["line"][0], w["line"][1])
		var to := Vector2(w["line"][2], w["line"][3])
		if Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) < HEAP_REACH:
			out.append([from, to, b.h_at(p.x, p.y) + float(w["height"])])
	return out


static func _through(wall: Array, canes: PackedVector3Array, at: Transform3D) -> int:
	## How many points of a heap stand on the far side of this wall, lower than its top.
	var root := Vector2(at.origin.x, -at.origin.z)
	var n := 0
	for q in canes:
		var p := at * q
		if p.y < wall[2]:
			if Geometry2D.segment_intersects_segment(root, Vector2(p.x, -p.z), wall[0], wall[1]):
				n += 1
	return n


func _plant_ground(holder: Node) -> void:
	## Rank grass over the graves and the garth, weeds in every joint, rushes at the ponds.
	var pale := [Color(0.23, 0.25, 0.14), Color(0.33, 0.3, 0.2), Color(0.17, 0.2, 0.12)]
	var tall := {"cells": KIT.GRASS, "tints": pale, "count": 5, "size": 0.6, "spread": 0.22}
	var low := {"cells": KIT.GRASS, "tints": pale, "count": 4, "size": 0.32, "spread": 0.16}
	var reed := {
		"cells": [KIT.RUSH, KIT.GRASS[0]], "tints": pale, "count": 4, "size": 1.05, "spread": 0.14
	}
	tall["wide"] = 1.3
	low["wide"] = 1.3
	reed["wide"] = 0.8
	var meshes := {
		"LongGrass": kit.grass("pasture_grass", 72, tall),
		"LowGrass": kit.grass("town_grass", 61, low),
		"Rushes": kit.grass("rushes", 71, reed),
		"Weeds":
		kit.low_shrub(
			"yard_weeds", 44, KIT.IVY, [Color(0.15, 0.19, 0.1), Color(0.22, 0.2, 0.13)], 0.5
		)
	}
	var out := {"LongGrass": [], "LowGrass": [], "Rushes": [], "Weeds": []}
	rng.seed = int(b.z["seed"]) + 300
	var spots := _spread(
		0.55,
		func(x: float, y: float) -> float:
			var s := _floor_sd(x, y)
			if s > 11.0 or not _dry(x, y, -0.4):
				return 0.0
			var road: float = b.field_at(b.road, x, y)
			var patch := 0.5 + 0.5 * drift.get_noise_2d(x * 2.0, y * 2.0)
			var trod := _worn(x, y)
			if s < 0.5 and trod > 0.1 and trod < 0.7 and _paved(x, y) < 0.3:
				return 0.3 + 0.5 * patch  # tufts break the edge of the worn way
			if _paved(x, y) > 0.3:
				return smoothstep(1.6, 0.0, absf(s)) * 0.35 + 0.05 * patch
			if s > 1.5:
				return 0.3 * patch
			return (1.0 - 0.85 * smoothstep(0.2, 0.7, road)) * (0.3 + 0.8 * patch)
	)
	for p in spots:
		var pool: float = b.field_at(b.sd_pool, p.x, p.y)
		var roll := rng.randf()
		if _worn(p.x, p.y) > 0.3 + 0.5 * roll:
			continue
		if pool < 1.1:
			if roll < 0.6:
				_put(out["Rushes"], p.x, p.y, rng.randf_range(0.5, 1.15))
			continue
		if _paved(p.x, p.y) > 0.3:
			_put(out["Weeds" if roll < 0.45 else "LowGrass"], p.x, p.y, rng.randf_range(0.5, 1.0))
			continue
		var drifted := smoothstep(-0.2, 0.4, drift.get_noise_2d(p.x * 1.3 + 90.0, p.y * 1.3))
		if roll < 0.08:
			_put(out["Weeds"], p.x, p.y, rng.randf_range(0.5, 1.0))
		else:
			var kind := "LongGrass" if drifted > 0.35 else "LowGrass"
			_put(out[kind], p.x, p.y, lerpf(0.7, 1.35, drifted) * rng.randf_range(0.75, 1.2))
	for k in out:
		_scatter(holder, k, meshes[k], out[k], false)


func _plant_ivy(holder: Node) -> void:
	## Sheets of ivy on every wall face the camera sees, thickest on the ruins.
	var mesh := _ivy_sheet()
	var list := []
	rng.seed = 96
	for w in b.z["abbey"]["walls"]:
		var a := Vector2(w["line"][0], w["line"][1])
		var c := Vector2(w["line"][2], w["line"][3])
		var out := (c - a).orthogonal().normalized()
		if out.dot(Vector2(1, -1)) < 0.0:
			out = -out
		var long := a.distance_to(c)
		var at := rng.randf() * 2.0
		while at < long:
			var blocked: bool = w["cuts"].any(
				func(q: Array) -> bool: return absf(at - q[0]) < float(q[1]) + 0.9
			)
			if not blocked and rng.randf() < 0.55:
				var p := a.lerp(c, at / long) + out * 0.56
				var face := Vector3(out.x, 0, -out.y)
				var turn := Basis(Vector3.UP.cross(face), Vector3.UP, face)
				var tall := rng.randf_range(0.5, 1.0) * float(w["height"]) / 3.6
				turn = turn * Basis.from_scale(Vector3(rng.randf_range(0.6, 1.1), tall, 1.0))
				list.append([Transform3D(turn, b.w3(p.x, p.y, b.h_at(p.x, p.y) - 0.1)), 1.1])
			at += rng.randf_range(1.2, 2.8)
	_scatter(holder, "Ivy", mesh, list, false)


func _ivy_sheet() -> Mesh:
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
				"tint": Color(0.11, 0.15, 0.09).lerp(Color(0.2, 0.11, 0.12), kit.rng.randf() * 0.7),
				"normal": (Vector3.BACK + Vector3.UP * 0.5).normalized()
			}
		)
	return kit.save([[leaves, kit.leaf_mat("ivy_cut", 0.01, true, 0.85, 0.12)]], "ivy_sheet")
