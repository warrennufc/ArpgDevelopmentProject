extends "res://tools/world/levels/dress_ballywrack.gd"
## Dresser for the Wrack Mother's lair, the Act 1 boss zone (World & Levels tool,
## not shipped): a sea-cut basalt shelf under an organ-pipe cliff (lair_rock.gd),
## the ankle-deep gully and arena (lair_water.gd), the dead lighthouse, wrecks and
## hoard (lair_works.gd, lair_nest.gd), and what light is left (lair_light.gd), under the Act 1
## storm. Concept packs: 2026-12-20-act1-wrack-mothers-lair and
## 2026-12-21-act1-wrack-mothers-lair-the-nest. Original work.

const LAIR_WORKS := preload("res://tools/world/levels/lair_arena.gd")
const CROSSINGS := preload("res://tools/world/levels/strand_crossings.gd")
const LAIR_LIGHT := preload("res://tools/world/levels/lair_light.gd")
const LAIR_WATER := preload("res://tools/world/levels/lair_water.gd")
const SHORE := preload("res://tools/world/levels/shore_kit.gd")
const LAIR_ROCK := preload("res://tools/world/levels/lair_rock.gd")
const SHELF_SHADER := preload("res://assets/shaders/world/basalt_shelf.gdshader")

const SHELF_ROCK := Color(0.33, 0.325, 0.31)
const SHELF_WET := Color(0.185, 0.18, 0.165)
const SHINGLE := Color(0.3, 0.275, 0.235)
## Crushed shell and bone, ground pale under her where she feeds.
const SHELL := Color(0.49, 0.47, 0.415)
const SEA_BED := Color(0.07, 0.072, 0.066)
const SKERRY := "monks_skerry"


func _init() -> void:
	light = LAIR_LIGHT.new()
	water = LAIR_WATER.new()


# --- ground -------------------------------------------------------------------


func terrain_shader() -> Shader:
	return SHELF_SHADER


func terrain_color(builder: Object, x: int, y: int) -> Color:
	b = builder
	var i: int = b.idx(x, y)
	var h: float = b.height[i]
	var n: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var c := SHELF_ROCK.lerp(SHINGLE, _loose(x, y))
	# Wetter and darker the nearer the tide.
	var low := 1.0 - smoothstep(0.15, 1.2, h + (n - 0.5) * 0.5)
	c = c.lerp(SHELF_WET, low * 0.75)
	var under := 1.0 - smoothstep(-0.7, -0.15, h)
	c = c.lerp(SEA_BED, under)
	var shell := _shell(x, y)
	c = c.lerp(SHELL, shell * 0.85)
	c.a = clampf(0.45 + 0.45 * low - 0.15 * n, 0.0, 1.0) * (1.0 - 0.7 * shell)
	return c


func terrain_uv2(_builder: Object, x: int, y: int) -> Vector2:
	# x: 1 bare paving, 0 shingle, down to -1 crushed shell.
	var shell := _shell(x, y)
	return Vector2(1.0 - maxf(_loose(x, y), shell) - shell, _skerry_turf(x, y))


func _loose(x: float, y: float) -> float:
	## Banks of shingle thrown up between the ledges, most along the cliff foot.
	var n: float = b.noise.get_noise_2d(x * 1.7 + 200.0, y * 1.7) * 0.5 + 0.5
	var foot := 1.0 - smoothstep(2.0, 9.0, b.field_at(b.sd_cliff, x, y))
	return clampf(smoothstep(0.52, 0.72, n) * 0.85 + foot * 0.5, 0.0, 1.0)


func _shell(x: float, y: float) -> float:
	## The layout's beds of crushed shell run into one another, and the tide has broken
	## up their edges.
	var near := 0.0
	var n: float = b.noise.get_noise_2d(x * 3.1 + 90.0, y * 3.1) * 0.5 + 0.5
	for bed in b.z["lair"].get("shell_beds", []):
		var off := Vector2(x - bed[0], y - bed[1]).length() / float(bed[2])
		near += exp(-5.0 * off)
	if near < 1e-4:
		return 0.0
	return 1.0 - smoothstep(0.55, 1.0, -log(near) / 5.0 + (n - 0.5) * 0.5)


func _skerry_turf(x: float, y: float) -> float:
	for cl in b.z["clearings"]:
		if cl["name"] == SKERRY:
			var e := Vector2(
				(x - cl["center"][0]) / cl["radii"][0], (y - cl["center"][1]) / cl["radii"][1]
			)
			# Feet have worn it through along the path.
			var worn := smoothstep(0.15, 0.6, _shell(x, y))
			return (1.0 - smoothstep(0.55, 1.2, e.length())) * (1.0 - worn)
	return 0.0


func _skerry_area() -> Rect2:
	for cl in b.z["clearings"]:
		if cl["name"] == SKERRY:
			var half := Vector2(cl["radii"][0], cl["radii"][1]) * 1.2
			return Rect2(Vector2(cl["center"][0], cl["center"][1]) - half, half * 2.0)
	return Rect2()


# --- build --------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 500
	var lair: Dictionary = b.z["lair"]
	yard = LAIR_WORKS.new(self)
	water.build_sea(b)
	var fol: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	LAIR_ROCK.new().build(b, fol)
	for lm in b.z["landmarks"]:
		yard.landmark(props, lm)
	for h in lair["hulls"]:
		yard.boat(props, h)
	for i in range(lair["props"].size()):
		yard.prop(props, lair["props"][i], i)
	for q in lair["witch_lights"]:
		yard.corpse_post(props, q)
	var ways := CROSSINGS.new(self)
	for t in b.z["togher"]:
		ways.crossing(props, t)
	_shore_litter(fol)
	b.call("_build_waypoint_stone", props)
	WAYSTONE.new().build(b, clachan_mat(), props.get_node("WaypointStone/Mesh"))


func _shore_litter(holder: Node) -> void:
	## Wrack, cobbles and driftwood along every edge the tide leaves, and winter
	## grass on the skerry.
	var wrack: Array[Mesh] = [_wrack_mesh(1), _wrack_mesh(2)]
	var strap: Array[Mesh] = [_kelp_strap_mesh(1), _kelp_strap_mesh(2)]
	var cobble := _cobble_mesh()
	var drift := _drift_mesh()
	var sward := _tuft_mesh(
		"sward", 30, 0.26, 0.6, Color(0.11, 0.135, 0.05), Color(0.25, 0.24, 0.11)
	)
	var bent := _tuft_mesh("bent", 34, 0.55, 0.4, Color(0.17, 0.17, 0.07), Color(0.38, 0.33, 0.17))
	var lists := {
		"Wrack": [],
		"Wrack_B": [],
		"Kelp": [],
		"Kelp_B": [],
		"Cobbles": [],
		"Driftwood": [],
		"Sward": [],
		"Bent": []
	}
	rng.seed = int(b.z["seed"]) + 620
	var skerry := _skerry_area()
	for k in range(110000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		if k % 20 == 0:
			x = rng.randf_range(skerry.position.x, skerry.end.x)
			y = rng.randf_range(skerry.position.y, skerry.end.y)
		var walk: float = b.lerp_field(b.sd_walk, x, y)
		if walk > 1.6 or float(b.lerp_field(b.sd_pool, x, y)) < 0.4:
			continue
		if _solid_near(x, y):
			continue
		var edge := smoothstep(-3.2, 0.4, walk)
		var patch: float = b.noise2.get_noise_2d(x * 0.9 + 60.0, y * 0.9) * 0.5 + 0.5
		var yaw := rng.randf() * TAU
		var turf := _skerry_turf(x, y) * 0.9 + (patch - 0.5) * 0.9
		if turf > 0.45:
			if rng.randf() < 0.75:
				var tall := rng.randf() < 0.25 + 0.4 * edge
				var size := rng.randf_range(0.6, 1.1)
				lists["Bent" if tall else "Sward"].append(
					b.call("_ground_xf", x, y, size, rng.randf() * 0.7, 0.02)
				)
			continue
		var pick := rng.randf()
		var chance := (0.05 + 0.5 * edge) * smoothstep(0.42, 0.66, patch)
		if pick < chance * 0.62:
			var kind := "Wrack" if rng.randf() < 0.5 else "Wrack_B"
			# Whole plants of oarweed among it, thickest where the tide turns.
			if hash(Vector2i(roundi(x * 10.0), roundi(y * 10.0))) % 100 < int(18 + 30 * edge):
				kind = kind.replace("Wrack", "Kelp")
			lists[kind].append(b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.25), yaw, 0.02))
		elif pick < chance * 0.62 + 0.13 * edge + 0.02:
			lists["Cobbles"].append(
				b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.3), yaw, 0.02)
			)
		elif pick > 0.988 and walk > -1.5:
			lists["Driftwood"].append(
				b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.1), yaw, 0.03)
			)
	# Her trail is trodden clear, so the hero shows on it.
	var off_trail := func(at: Transform3D) -> bool: return _shell(at.origin.x, -at.origin.z) < 0.5
	for kind: String in ["Wrack", "Wrack_B", "Kelp", "Kelp_B", "Cobbles", "Driftwood"]:
		lists[kind] = lists[kind].filter(off_trail)
	b.call("_scatter", holder, "Wrack", wrack[0], lists["Wrack"], false)
	b.call("_scatter", holder, "WrackB", wrack[1], lists["Wrack_B"], false)
	b.call("_scatter", holder, "Kelp", strap[0], lists["Kelp"], false)
	b.call("_scatter", holder, "KelpB", strap[1], lists["Kelp_B"], false)
	b.call("_scatter", holder, "Cobbles", cobble, lists["Cobbles"], false)
	b.call("_scatter", holder, "Driftwood", drift, lists["Driftwood"], true)
	b.call("_scatter", holder, "Sward", sward, lists["Sward"], false)
	b.call("_scatter", holder, "Bent", bent, lists["Bent"], false)
	print(
		"lair litter: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


func _solid_near(x: float, y: float) -> bool:
	for o in b.z["obstacles"]:
		if Vector2(x - o[0], y - o[1]).length() < float(o[2]) * 0.8:
			return true
	return b.call("_near_marker", x, y, 0.6)


func _piece() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _wrack_mesh(n: int) -> Mesh:
	## Bladder wrack as the ebb leaves it: forking straps combed over one another, not a
	## star. Dark where it is thick, amber where a frond lies single on the sand.
	b.rng.seed = 900 + n
	var st := _piece()
	var combed := 0.4 * n
	for k in range(17):
		var at := Vector3(b.rng.randfn(0.0, 0.34), 0.02, b.rng.randfn(0.0, 0.2))
		var way: float = combed + b.rng.randfn(0.0, 0.35) + (PI if k % 4 == 0 else 0.0)
		var tone := Color(0.1, 0.075, 0.03, 0).lerp(Color(0.21, 0.155, 0.055, 0), b.rng.randf())
		var fork := [[at, way, 0.0]]
		for limb in range(3):
			var from: Array = fork[limb / 2]
			var bend: float = b.rng.randf_range(-0.3, 0.3)
			var p: Vector3 = from[0]
			var a: float = from[1] + (0.0 if limb == 0 else (0.35 if limb == 1 else -0.3))
			var pts := [p]
			for q in range(5):
				a += bend
				p += Vector3(cos(a), 0, sin(a)) * b.rng.randf_range(0.07, 0.12)
				p.y = 0.02 + 0.05 * absf(sin(q * 1.9 + k))
				pts.append(p)
			fork.append([pts[3], a, 0.0])
			SHORE.strap(st, pts, b.rng.randf_range(0.08, 0.13), tone * 0.75, tone * 1.1)
	return _litter(st, "mesh_wrack_%d" % n)


func _kelp_strap_mesh(n: int) -> Mesh:
	## One plant of oarweed torn up whole: holdfast, stalk, and the blade split into
	## fingers that all trail the way the wave ran out.
	b.rng.seed = 930 + n
	var st := _piece()
	var dark := Color(0.12, 0.085, 0.03, 0)
	var pale := Color(0.24, 0.175, 0.06, 0)
	var stalk := [Vector3(-0.95, 0.05, 0.1), Vector3(-0.6, 0.05, -0.05), Vector3(-0.2, 0.04, 0.0)]
	SHORE.tube(st, stalk, [0.035, 0.03, 0.022], pale * 1.15, 5)
	SHORE.stone(st, stalk[0], Vector3(0.09, 0.07, 0.09), dark * 1.3, b.rng)
	var bend: float = [0.05, -0.07][n % 2]
	for k in range(9):
		var off := k / 8.0 - 0.5
		var a := off * 0.9
		var own: float = b.rng.randf_range(-0.035, 0.035)
		var p := Vector3(-0.22, 0.03, 0.0)
		var pts := [p]
		for q in range(b.rng.randi_range(7, 11)):
			# They leave the palm fanned out, then the backwash lays them side by side.
			a = lerpf(a, off * 0.25 + bend * q, 0.4) + own
			p += Vector3(cos(a), 0, sin(a)) * 0.13
			p.y = 0.015 + 0.03 * absf(sin(q * 1.4 + k))
			pts.append(p)
		SHORE.strap(st, pts, b.rng.randf_range(0.1, 0.15), dark, dark.lerp(pale, b.rng.randf()))
	return _litter(st, "mesh_kelp_strap_%d" % n)


func _cobble_mesh() -> Mesh:
	## Rolled basalt and a few paler stones the sea has carried in, thrown wide.
	b.rng.seed = 911
	var st := _piece()
	for k in range(11):
		var at: Vector2 = Vector2.from_angle(b.rng.randf() * TAU) * b.rng.randf_range(0.05, 1.1)
		var r: float = 0.05 + 0.16 * pow(b.rng.randf(), 2.0)
		var tone := Color(0.2, 0.2, 0.205, 0.0).lerp(Color(0.38, 0.35, 0.3, 0.0), b.rng.randf())
		SHORE.stone(st, Vector3(at.x, r * 0.15, at.y), Vector3(r * 1.2, r * 0.65, r), tone, b.rng)
	return _litter(st, "mesh_cobbles")


func _drift_mesh() -> Mesh:
	b.rng.seed = 912
	var st := _piece()
	KIT.beam(
		st, Vector3(-1.1, 0.08, 0.1), Vector3(1.0, 0.12, -0.1), 0.17, Color(0.3, 0.27, 0.23, 0)
	)
	KIT.beam(
		st, Vector3(-0.6, 0.06, -0.4), Vector3(0.9, 0.16, 0.3), 0.11, Color(0.22, 0.19, 0.15, 0)
	)
	KIT.beam(st, Vector3(0.2, 0.06, 0.5), Vector3(0.7, 0.05, -0.5), 0.09, Color(0.33, 0.3, 0.26, 0))
	return _litter(st, "mesh_driftwood")


func _litter(st: SurfaceTool, id: String) -> Mesh:
	var mesh := st.commit()
	mesh.surface_set_material(0, clachan_mat())
	return b.save_res(mesh, id)
