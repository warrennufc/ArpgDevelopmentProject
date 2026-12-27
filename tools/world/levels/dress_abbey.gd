extends "res://tools/world/levels/dress_kilfarrow.gd"
## Dresser for the Thorn Abbey, Act 3's boss zone (World & Levels tool, not
## shipped): a drowned convent on the hill above Kilfarrow, grown through by the
## Abbess's black briar. Ground, planting, briar and air here; stone in
## abbey_works.gd, props in abbey_yard.gd, lamps in abbey_light.gd. Concept view:
## docs/art/inspiration/2026-12-26-act3-thorn-abbey. Original work.

const ABBEY_WORKS := preload("res://tools/world/levels/abbey_works.gd")
const ABBEY_YARD := preload("res://tools/world/levels/abbey_yard.gd")
const ABBEY_LIGHT := preload("res://tools/world/levels/abbey_light.gd")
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
	## Paving, then soot.
	_find_gate(builder)
	var soot := 0.0
	for q in [[80.4, 163.6, 3.0], [106.8, 240.0, 4.6], [156.6, 27.6, 1.6]]:
		var far := Vector2(x, y).distance_to(Vector2(q[0], q[1]))
		soot = maxf(soot, 1.0 - smoothstep(q[2] * 0.4, q[2], far))
	return Vector2(_paved(x, y), soot)


func tune_terrain_material(m: ShaderMaterial) -> void:
	super(m)
	# QA: dark mobs were lost on dark ground. Trodden earth and dead grass stay pale
	# in the dusk, and the wet no longer turns whole yards black.
	m.set_shader_parameter("lift", 1.45)
	m.set_shader_parameter("grass_tint", Color(1.12, 0.93, 0.82))


func _petal_picture() -> Texture2D:
	## One fallen petal, soft-edged and notched, so what drifts down is not a square.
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
	var abbey: Dictionary = b.z["abbey"]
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
	_briar(props, abbey["briar"])
	_garth_thorn(props)
	_tower_thorn(props, abbey["tower"])
	_fallen_petals(props)
	var foliage: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	_plant_thicket(foliage)
	_plant_ground(foliage)
	_plant_ivy(foliage)
	_float_leaves(foliage)
	_survivors(b.add(b.zroot, Node3D.new(), "Folk"), abbey["survivors"])
	b.call("_build_waypoint_stone", props)


func _survivors(holder: Node, people: Array) -> void:
	## PLACEHOLDER figures: the two the town is waiting for (issue in plan.md).
	var folk := FOLK.new(b)
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.95
	cloth.metallic_specular = 0.2
	b.save_res(cloth, "folk_cloth")
	for p in people:
		folk.call("_person", holder, p, String(p["cloak"]), String(p["pose"]), cloth, false)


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
			var pts := _arch(foot, side, turn, far, float(c[5]) * rng.randf_range(0.6, 1.05))
			_thorn(parts[0], parts[1], parts[2] if c[6] else null, pts, rng.randf_range(0.04, 0.12))
			heads.append(foot + pts[4])
		if c[6]:
			for k in range(3):
				_great_bloom(parts, heads[k] - foot, out + Vector3(0.6, 0.5, 0.6), 0.32)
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


func _arch(foot: Vector3, start: Vector3, out: Vector3, reach: float, peak: float) -> Array:
	## A cane that heaves up, over and down to the ground it reaches.
	var pts := []
	var knock := out.cross(Vector3.UP) * rng.randf_range(-0.8, 0.8)
	for i in range(12):
		var t := i / 11.0
		var p := start + out * reach * t + knock * sin(t * 5.0) * 0.35
		var ground: float = b.h_at(foot.x + p.x, -(foot.z + p.z))
		p.y = ground - foot.y - 0.15 + peak * pow(sin(PI * minf(t * 1.06, 1.0)), 0.8)
		pts.append(p)
	return pts


func _great_bloom(parts: Array, at: Vector3, facing: Vector3, r: float) -> void:
	## A bramble flower as big as a shield: five crumpled petals and five smaller ones
	## inside them, round a heart that burns (abbess_petal.gdshader).
	var up := facing.normalized()
	var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var fwd := side.cross(up)
	for k in range(10):
		var inner := k >= 5
		var a := TAU * (k + (0.5 if inner else 0.0)) / 5.0 + rng.randf_range(-0.12, 0.12)
		var out := side * cos(a) + fwd * sin(a)
		var size := r * (0.58 if inner else 1.0) * rng.randf_range(0.9, 1.08)
		var cup := rng.randf_range(0.5, 0.7) if inner else rng.randf_range(0.16, 0.38)
		_petal(
			parts[3], at + up * (0.05 * r if inner else 0.012 * r * (k % 2)), [out, up], size, cup
		)
	for k in range(14):
		var a := TAU * k / 14.0
		var out := side * cos(a) + fwd * sin(a)
		var far := rng.randf_range(0.1, 0.24)
		kit.flower(parts[2], at + (out * far + up * rng.randf_range(0.2, 0.34)) * r, r * 0.032)


func _petal(st: SurfaceTool, at: Vector3, axes: Array, r: float, cup: float) -> void:
	var out: Vector3 = axes[0]
	var up: Vector3 = axes[1]
	var wide := up.cross(out)
	var n := 8
	var tone := Color(rng.randf(), 0, 0)
	var wave := rng.randf() * TAU
	var grid := []
	for j in range(n + 1):
		var v := float(j) / n
		var row := []
		for i in range(n + 1):
			var u := 2.0 * i / n - 1.0
			# Narrow at the claw, widest past the middle, a round and notched rim.
			var half := 0.64 * pow(sin(PI * (0.1 + 0.62 * v)), 1.2)
			var y := v * (1.0 - 0.2 * u * u * v - 0.07 * exp(-u * u * 30.0) * v * v)
			var lift := cup * v * v + 0.14 * u * u * v
			lift += 0.05 * v * sin(u * 7.0 + wave + v * 4.0) - 0.24 * smoothstep(0.66, 1.0, v)
			row.append(at + (out * y + wide * u * half + up * lift) * r)
		grid.append(row)
	for j in range(n):
		for i in range(n):
			var p: Vector3 = grid[j][i]
			var face: Vector3 = (grid[j + 1][i] - p).cross(grid[j][i + 1] - p)
			face = face.normalized() if face.length() > 1e-7 else up
			if face.dot(up) < 0.0:
				face = -face
			for q in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				st.set_color(tone)
				st.set_uv(Vector2(float(i + q[1]) / n, float(j + q[0]) / n))
				st.set_normal(face)
				st.add_vertex(grid[j + q[0]][i + q[1]])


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
		_great_bloom(parts, p, Vector3(p.x, 1.6, p.z) + Vector3(0.9, 0, 0.9), 0.75)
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
		_great_bloom(parts, out * skin + Vector3(0, q[1], 0), out + Vector3(0, 0.45, 0), q[2])
	_roots(parts, foot, float(t["r"]))
	var rim := [[6.8, -1.8, 1.5], [10.2, -0.9, 1.25], [-6.6, -0.6, 1.35], [3.6, -4.4, 1.1]]
	for q in rim:
		var at := Vector3(q[0], 0, q[1] - 2.0)
		at.y = b.h_at(foot.x + at.x, -(foot.z + at.z)) - foot.y + 1.3
		_great_bloom(parts, at, Vector3(0.5, 0.75, 0.6), q[2])
		for k in range(3):
			var bend := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
			var stem := [
				at + bend * 1.6 - Vector3(0, 1.7, 0), at + bend * 0.7 - Vector3(0, 0.6, 0), at
			]
			kit.tube(parts[0], stem, [0.22, 0.16, 0.1], {"moss": -0.4, "sides": 6})
		sources.append(["great_bloom", foot + at + Vector3(0, 0.5, 0)])
	_save_thorn(holder, parts, "Briar_tower", foot)


func _roots(parts: Array, foot: Vector3, r: float) -> void:
	## Out of the tower's foot and across the fighting ground, sunk to their backs in
	## it: nothing to trip a hero, but every one leads the eye to her.
	for k in range(13):
		var a := deg_to_rad(-62.0 + 19.0 * k + rng.randf_range(-6.0, 6.0))
		var long := rng.randf_range(7.0, 17.0)
		var thick := rng.randf_range(0.2, 0.36)
		var wave := rng.randf() * TAU
		var pts := []
		var radii := []
		for i in range(18):
			var u := i / 17.0
			var way := a + 0.3 * sin(u * 5.0 + wave) * u
			var at := Vector3(cos(way), 0, sin(way)) * (r - 0.3 + long * u)
			var ground: float = b.h_at(foot.x + at.x, -(foot.z + at.z)) - foot.y
			var size := thick * (1.0 - 0.85 * u)
			at.y = ground + size * 0.1 + 0.5 * smoothstep(0.14, 0.0, u)
			at.y -= 0.07 * maxf(sin(u * 23.0 + wave), 0.0)
			pts.append(at)
			radii.append(size)
			if i > 4 and rng.randf() < 0.3:
				kit.flower(parts[2], at + Vector3(0, size, 0), rng.randf_range(0.05, 0.09))
		kit.tube(parts[0], pts, radii, {"moss": -0.4, "sides": 7})


func _fallen_petals(holder: Node) -> void:
	## Dropped petals drifted over the garth and the cloister walk, thin on the floor.
	kit.rng.seed = 1801
	rng.seed = 1802
	var spots := [
		[97, 233, 17, 13, 170],
		[116, 129, 17, 16, 260],
		[116, 100, 20, 6, 60],
		[138, 224, 14, 7, 60]
	]
	for s in range(spots.size()):
		var q: Array = spots[s]
		var foot: Vector3 = b.w3(q[0], q[1], 0.0)
		var st: SurfaceTool = kit.begin()
		for k in range(q[4]):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf())
			var x: float = q[0] + cos(a) * r * q[2]
			var y: float = q[1] + sin(a) * r * q[3]
			var afloat := s == 1 and not _dry(x, y, -0.5)
			if not afloat and (_floor_sd(x, y) > 0.6 or not _dry(x, y, 0.3)):
				continue
			var size := rng.randf_range(0.08, 0.3)
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			var c: Vector3 = b.w3(x, y, 0.74 if afloat else b.h_at(x, y) + 0.09) - foot
			var tone := Color(0.3, 0.2, 0.38).lerp(Color(0.2, 0.13, 0.16), rng.randf())
			var rimmed := []
			for j in range(7):
				var u := TAU * j / 7.0
				var o := Vector3(cos(u) * 0.7, 0.05 + 0.18 * rng.randf(), sin(u))
				rimmed.append(c + turn * o * size)
			for j in range(7):
				for p: Vector3 in [c, rimmed[j], rimmed[(j + 1) % 7]]:
					st.set_color(tone if p != c else tone * 1.3)
					st.set_normal(Vector3.UP)
					st.add_vertex(p)
		var mesh: Mesh = kit.save([[st, _petal_mat()]], "petals_%d" % s)
		b.call("_prop_body", holder, "Petals_%d" % s, mesh, Transform3D(Basis(), foot))


func _petal_mat() -> Material:
	if not _mats.has("petal"):
		var m := StandardMaterial3D.new()
		m.resource_name = "petal"
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.7
		_mats["petal"] = b.save_res(m, "petal_material")
	return _mats["petal"]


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
			if _paved(x, y) > 0.3:
				return smoothstep(1.6, 0.0, absf(s)) * 0.35 + 0.05 * patch
			if s > 1.5:
				return 0.3 * patch
			return (1.0 - 0.85 * smoothstep(0.2, 0.7, road)) * (0.3 + 0.8 * patch)
	)
	for p in spots:
		var pool: float = b.field_at(b.sd_pool, p.x, p.y)
		var roll := rng.randf()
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
