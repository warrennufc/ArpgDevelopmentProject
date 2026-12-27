extends "res://tools/world/levels/dress_lair.gd"
## Dresser for the Drowned Strand, the start of the game (World & Levels tool,
## not shipped). Wet and dry sand, a ragged strandline, marram dunes, wet machair
## turf and the basalt climb (strand_rock.gd), with the wrecks, camp, tower and
## walls of strand_works.gd and strand_crossings.gd. It grows the same grass, gorse,
## wrack and driftwood as Ballywrack and the lair (its parents), so Act 1 is one
## coast. Concept packs: starting-wreck, drowned-strand-living-sea,
## drowned-strand-dunes. Original work.

const STRAND_WORKS := preload("res://tools/world/levels/strand_crossings.gd")
const STRAND_ROCK := preload("res://tools/world/levels/strand_rock.gd")
const SHADE_SHADER := preload("res://assets/shaders/world/contact_shade.gdshader")

const SAND_WET := Color(0.24, 0.21, 0.17)
const SAND_DRY := Color(0.47, 0.41, 0.31)
const SAND_DUNE := Color(0.41, 0.36, 0.265)
const MARRAM := Color(0.235, 0.225, 0.12)
const TRACK := Color(0.3, 0.255, 0.185)
## The climb is worn down to rotten rock and grit, pale between dark walls.
const GRIT := Color(0.44, 0.405, 0.34)
## Machair is blown shell: wherever feet break the turf, it lies bare and pale.
const SHELL_SAND := Color(0.41, 0.388, 0.298)
const WRACK := Color(0.17, 0.14, 0.07)
const BASALT := Color(0.15, 0.15, 0.16)
const TURF_CLEARINGS := ["tower_knoll", "machair", "herald_inlet", "clifftop"]
## Metres past the walkable edge that are still planted.
const PLANTED := 21.0

var rock := STRAND_ROCK.new()


func _init() -> void:
	light = CoastLight.new()
	water = CoastWater.new()


func terrain_shader() -> Shader:
	return load(GROUND_SHADER) as Shader


func terrain_uv2(_builder: Object, _x: int, _y: int) -> Vector2:
	return Vector2.ZERO


# --- ground -------------------------------------------------------------------


## 1 on the knoll, the machair and the cliff; 0 on the strand and in the dunes.
func _turfness(x: float, y: float) -> float:
	var t := 0.0
	for cl in b.z["clearings"]:
		if cl["name"] in TURF_CLEARINGS:
			var c := Vector2(cl["center"][0], cl["center"][1])
			var r := Vector2(cl["radii"][0], cl["radii"][1]) * 1.35
			var e := Vector2((x - c.x) / r.x, (y - c.y) / r.y).length()
			t = maxf(t, 1.0 - smoothstep(0.75, 1.0, e))
	# Tracks over grazed ground ("turf": true on the path) are turf, not beach.
	for path in b.z["paths"]:
		if t >= 1.0 or not path.get("turf", false):
			continue
		var pts: Array = path["points"]
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var c := Vector2(pts[i + 1][0], pts[i + 1][1])
			var off: float = b.seg_closest(Vector2(x, y), a, c).x
			t = maxf(t, 1.0 - smoothstep(13.0, 19.0, off))
	return t


## How well the marram has bound the dune here: 1 in a thicket, 0 in a blow-out.
func _bound(x: float, y: float) -> float:
	var broad: float = b.noise.get_noise_2d(x * 2.0, y * 2.0) * 0.5 + 0.5
	var near: float = b.noise2.get_noise_2d(x * 1.7 + 30.0, y * 1.7) * 0.5 + 0.5
	return broad * 0.6 + near * 0.4


## The trodden way over the turf, 0 to 1: "worn" in the layout is chains of
## [x, y, half width, (how pale)]. Its edges are ragged, with tufts left standing.
func _worn(x: float, y: float) -> float:
	var out := 0.0
	var fray: float = b.noise2.get_noise_2d(x * 3.1 + 11.0, y * 3.1) * 2.6
	fray += b.noise.get_noise_2d(x * 11.0, y * 11.0 + 5.0) * 1.6 + 0.35
	for chain in b.z["strand"].get("worn", []):
		for i in range(chain.size() - 1):
			var a := Vector2(chain[i][0], chain[i][1])
			var c := Vector2(chain[i + 1][0], chain[i + 1][1])
			var near: Vector2 = b.seg_closest(Vector2(x, y), a, c)
			var half := lerpf(chain[i][2], chain[i + 1][2], near.y)
			var pale := 1.0
			if chain[i].size() > 3 and chain[i + 1].size() > 3:
				pale = lerpf(chain[i][3], chain[i + 1][3], near.y)
			out = maxf(out, pale * smoothstep(0.6, -0.6, near.x + fray - half))
	return out


func _slope(x: float, y: float) -> float:
	var hx: float = b.h_at(x + 1, y) - b.h_at(x - 1, y)
	var hy: float = b.h_at(x, y + 1) - b.h_at(x, y - 1)
	return Vector2(hx, hy).length() * 0.5


func terrain_color(builder: Object, x: int, y: int) -> Color:
	b = builder
	var i: int = b.idx(x, y)
	var walk: float = b.sd_walk[i]
	var sea: float = b.sd_sea[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var turf := _turfness(x, y)
	var c := SAND_DRY.lerp(SAND_DUNE, n1 * 0.6)
	var wet := 0.3
	# Marram has bound the dunes: old straw and roots under it, blown sand in the gaps.
	c = c.lerp(MARRAM, smoothstep(0.2, 2.6, walk) * smoothstep(0.3, 0.55, _bound(x, y)) * 0.9)
	var green := GRASS.lerp(GRASS_PALE, clampf(n2 * 1.3 - 0.25, 0.0, 1.0))
	c = c.lerp(green, turf * (0.86 + 0.14 * n1))
	# Feet and hooves have worn the way through.
	var worn := float(b.road[i]) * smoothstep(0.1, 0.75, float(b.road[i]) * 0.5 + n2 * 0.6)
	# Grass again on the clifftop.
	var climb := smoothstep(1.8, 4.0, b.height[i]) * smoothstep(13.4, 11.8, b.height[i])
	# Between the rock walls the grit has washed from side to side.
	worn = maxf(worn, climb * smoothstep(0.2, -1.4, walk) * 0.85)
	c = c.lerp(TRACK.lerp(MUD, turf * 0.8).lerp(GRIT, climb), worn * (0.4 + 0.5 * turf))
	wet = lerpf(wet, lerpf(0.62, 0.3, climb), worn * turf)
	var shell := _worn(x, y) * (1.0 - climb)
	c = c.lerp(SHELL_SAND.lerp(TRACK, 0.35 * n2), shell * 0.88)
	wet = lerpf(wet, 0.3, shell)
	# The strandline: a ragged band of wrack where the last tide stopped.
	var strand := 1.0 - smoothstep(0.0, 1.2, absf(sea - (3.2 + n2 * 2.2)))
	c = c.lerp(WRACK, strand * 0.75 * (1.0 - turf))
	var tide := minf(b.sd_pool[i], sea)
	if tide < 3.0:
		# Turf holds its colour almost to the brim; only sand goes dark far back.
		var t := smoothstep(lerpf(3.0, 1.1, turf), -0.4, tide)
		# Shell drains: where the way skirts a pool it stays pale to the brim.
		t *= 1.0 - 0.75 * shell * smoothstep(0.2, 1.2, tide)
		c = c.lerp(SAND_WET, t)
		wet = maxf(wet, 0.35 + 0.6 * t)
	var slope := _slope(x, y)
	# Channel and sea banks: steep faces stay dark wet sand, not pale dune.
	var steep := smoothstep(0.3, 0.8, slope) * (1.0 - smoothstep(2.0, 7.0, tide))
	c = c.lerp(SAND_WET.lerp(WRACK, 0.3), steep * 0.85)
	if tide < -0.5:
		c = c.lerp(SAND_WET * 0.6, smoothstep(-0.5, -4.0, tide))
	# Steep faces up on the headland are the rock under the turf.
	c = c.lerp(BASALT, smoothstep(0.55, 1.1, slope) * smoothstep(2.5, 5.0, float(b.height[i])))
	# Steep wet faces would mirror the pale sky at the camera's angle: keep them matt.
	wet *= 1.0 - smoothstep(0.35, 0.9, slope) * 0.8
	c.a = clampf(wet, 0.0, 1.0)
	return c


# --- build --------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 500
	var strand: Dictionary = b.z["strand"]
	yard = STRAND_WORKS.new(self)
	_mark_ground(strand)
	water.build_sea(b)
	var fol: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	rock.build(b, fol)
	for lm in b.z["landmarks"]:
		rng.seed = hash(String(lm["id"]))
		match String(lm["kind"]):
			"fish_weir":
				_weir(props, lm["id"], lm["pos"][0], lm["pos"][1])
			"rag_tree":
				_rag_tree(props, lm["id"], lm["pos"][0], lm["pos"][1])
			"banner_spar":
				_banner(props, lm["id"], lm["pos"][0], lm["pos"][1])
			_:
				yard.landmark(props, lm)
	for t in b.z["togher"]:
		yard.crossing(props, t)
	for i in range(strand["shoals"].size()):
		_shoal(props, strand["shoals"][i], i)
	for i in range(b.z["field_walls"].size()):
		yard.field_wall(props, b.z["field_walls"][i], i)
	for i in range(strand["props"].size()):
		yard.prop(props, strand["props"][i], i)
	for c in strand["cabins"]:
		yard.cabin(props, c)
	_dunes_and_turf(fol)
	_strandline(fol)
	_footprints(fol, strand["footprints"])
	b.call("_build_waypoint_stone", props)
	yard.waypoint(props.get_node("WaypointStone/Mesh"))


## Ground that props stand on, so nothing grows through them.
func _mark_ground(strand: Dictionary) -> void:
	_taken.resize(b.gw * b.gh)
	var rounds := []
	for q in strand["props"]:
		if q[0] != "outcrop":
			rounds.append(Vector3(q[1], q[2], 1.5))
	for lm in b.z["landmarks"]:
		var kind := String(lm["kind"])
		var r: float = {"campfire": 4.2, "round_tower": 3.6, "booley_ruin": 2.7}.get(kind, 1.2)
		if kind in ["cargo_trail", "basalt_cliff", "basalt_reef", "fish_weir", "sandbar"]:
			continue
		rounds.append(Vector3(lm["pos"][0], lm["pos"][1], r))
		if kind in ["galley_wreck", "hulk"]:
			var bow := Vector2.from_angle(deg_to_rad(90.0 - float(lm["yaw"])))
			for k in range(-4, 5):
				var p := Vector2(lm["pos"][0], lm["pos"][1]) + bow * k * 2.0
				rounds.append(Vector3(p.x, p.y, 2.6))
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			var used := false
			for q: Vector3 in rounds:
				used = used or Vector2(x - q.x, y - q.y).length() < q.z
			for w in b.z["field_walls"]:
				var a := Vector2(w[0], w[1])
				used = used or b.seg_closest(Vector2(x, y), a, Vector2(w[2], w[3])).x < 0.8
			_taken[b.idx(x, y)] = 1 if used else 0


## A bar of shell and shingle the tide has left bare in a channel: [x, y, half
## length, half width, heading]. The hero cannot reach it; it breaks the dark water
## behind him where he crosses, so that he shows.
func _shoal(holder: Node, s: Array, i: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var around := 40
	var turn := Basis(Vector3.UP, deg_to_rad(s[4]))
	var level := -1000.0
	for pool in b.z["pools"]:
		for c in pool["circles"]:
			if Vector2(c[0] - s[0], c[1] - s[1]).length() < float(c[2]):
				level = pool["level"]
	var spot := func(r: float, k: int) -> Vector3:
		var way := Vector2.from_angle(TAU * k / around)
		var f := float(r) / rows
		var edge: float = 1.0 + 0.5 * b.noise2.get_noise_2d(way.x * 4.0 + i * 9.0, way.y * 4.0)
		edge += 0.12 * b.noise2.get_noise_2d(way.x * 13.0, way.y * 13.0 + i * 5.0)
		var on := turn * Vector3(way.x * s[2] * f * edge, 0.0, way.y * s[3] * f * edge)
		var bump: float = b.noise2.get_noise_2d(on.x * 9.0 + s[0], on.z * 9.0) * 0.05
		return on + Vector3(0, 0.13 - 0.75 * pow(f, 3.2) + bump, 0)
	for r in range(rows):
		for k in range(around):
			var quad := [[r, k], [r + 1, k], [r + 1, k + 1], [r, k + 1]]
			for q: int in [0, 1, 2, 0, 2, 3]:
				var at: Vector3 = spot.call(quad[q][0], quad[q][1])
				var under := smoothstep(0.075, 0.03, at.y)
				var tone := (SHELL_SAND * 0.9).lerp(SAND_WET * 0.8, under)
				tone.a = lerpf(0.3, 0.95, under)
				st.set_color(tone)
				st.add_vertex(at)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	# Shingle and a little weed along its spine.
	var stones := SurfaceTool.new()
	stones.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(26):
		var at: Vector3 = spot.call(rng.randi_range(1, 6), rng.randi_range(0, around - 1))
		var r := 0.05 + 0.16 * pow(rng.randf(), 2.0)
		var tone := Color(0.3, 0.29, 0.275, 0).lerp(Color(WRACK, 0), rng.randf() * 0.8)
		KIT.rock(stones, at, Vector3(r * 1.3, r * 0.6, r), tone, rng)
	stones.set_material(clachan_mat())
	stones.commit(mesh)
	mesh.surface_set_material(0, load("%s/terrain_material.res" % b.out_dir))
	_lap(mesh, spot, around)
	b.save_res(mesh, "mesh_shoal_%d" % i)
	var place := Transform3D(Basis(), w3(s[0], s[1], level))
	b.call("_prop_body", holder, "Shoal_%d" % i, mesh, place)


## Broken foam where the channel laps the bar: a thin ragged line on the water.
func _lap(mesh: ArrayMesh, spot: Callable, around: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := []
	for k in range(around + 1):
		var brim := 0.62
		for f: float in [0.62, 0.66, 0.7, 0.74, 0.78]:
			if (spot.call(f * 9.0, k) as Vector3).y > 0.0:
				brim = f
		var on: Vector3 = spot.call(brim * 9.0, k)
		var out := Vector3(on.x, 0.0, on.z)
		var thick: float = 0.05 + 0.13 * absf(b.noise.get_noise_2d(out.x * 40.0, out.z * 40.0))
		var there := smoothstep(-0.25, 0.25, float(b.noise2.get_noise_2d(out.x * 9.0, out.z * 9.0)))
		var up := Vector3.UP * 0.025
		line.append([out * 0.99 + up, out + out.normalized() * thick + up, 0.15 + 0.5 * there])
	for k in range(around):
		var a: Array = line[k]
		var c: Array = line[k + 1]
		for q: Array in [[a, 0], [c, 0], [c, 1], [a, 0], [c, 1], [a, 1]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.62, 0.66, 0.68, q[0][2]))
			st.add_vertex(q[0][q[1]])
	var foam := StandardMaterial3D.new()
	foam.vertex_color_use_as_albedo = true
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.cull_mode = BaseMaterial3D.CULL_DISABLED
	foam.render_priority = 2
	st.set_material(foam)
	st.commit(mesh)


# --- growth -------------------------------------------------------------------


func _dunes_and_turf(holder: Node) -> void:
	var straw := Color(0.35, 0.305, 0.185)
	var meshes := {
		"Marram": _tuft_mesh("marram", 40, 0.85, 0.42, Color(0.125, 0.14, 0.07), straw),
		"MarramTall":
		_tuft_mesh("marram_tall", 60, 1.25, 0.5, Color(0.14, 0.145, 0.075), straw * 1.1),
		"MarramShort": _tuft_mesh("marram_short", 26, 0.42, 0.4, Color(0.2, 0.19, 0.09), straw),
		"SeaReeds":
		_tuft_mesh("sea_reeds", 34, 1.55, 0.36, Color(0.16, 0.14, 0.065), Color(0.4, 0.3, 0.15)),
		"Sward":
		_tuft_mesh("sward", 34, 0.26, 0.62, Color(0.11, 0.145, 0.05), Color(0.24, 0.25, 0.11)),
		"Bent": _tuft_mesh("bent", 38, 0.58, 0.4, Color(0.17, 0.18, 0.07), Color(0.38, 0.33, 0.17)),
		"Thrift": _thrift_mesh(),
		"Gorse": _furze_mesh(3),
		"GorseB": _furze_mesh(8),
	}
	var lists := {}
	for k in meshes:
		lists[k] = []
	rng.seed = int(b.z["seed"]) + 610
	for y in range(b.by0 + 1, b.by1):
		for x in range(b.bx0 + 1, b.bx1):
			var walk: float = b.field_at(b.sd_walk, x, y)
			if walk > PLANTED or walk < -16.0:
				continue
			var n := _density(x, y, walk)
			while n > 0.0:
				if rng.randf() < n:
					_sow(lists, x + rng.randf_range(-0.5, 0.5), y + rng.randf_range(-0.5, 0.5))
				n -= 1.0
	_reed_beds(lists["SeaReeds"])
	for k: String in meshes:
		b.call("_scatter", holder, k, meshes[k], lists[k], false)
	print(
		"strand growth: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


## Plants per square metre.
func _density(x: float, y: float, walk: float) -> float:
	var patch: float = b.noise.get_noise_2d(x * 2.0, y * 2.0) * 0.5 + 0.5
	if _turfness(x, y) > 0.45:
		if walk > 0.8:
			return 3.6
		if walk > -1.4:
			return 2.4
		# Out on the floor the grass is cropped, and thins to nothing on the track.
		var worn := _worn(x, y)
		var bare := maxf(float(b.road[b.idx(x, y)]) * (1.0 - worn), worn * 0.96)
		# Coarse tufts hold on along the way's edges.
		var edge := 4.0 * worn * (1.0 - worn) * smoothstep(0.4, 0.55, patch)
		return (1.5 + 2.2 * smoothstep(0.42, 0.62, patch)) * (1.0 - bare) + 2.6 * edge
	var bound := _bound(x, y)
	if walk > 0.5:
		return 0.12 + 3.0 * smoothstep(0.4, 0.58, bound)
	if walk > -1.8:
		return 0.8 * smoothstep(0.46, 0.62, bound)
	return 0.022


func _sow(lists: Dictionary, x: float, y: float) -> void:
	var pool: float = b.lerp_field(b.sd_pool, x, y)
	if pool < 0.35 or taken(x, y) or rock.has(x, y) or b.call("_near_marker", x, y, 0.8):
		return
	var walk: float = b.lerp_field(b.sd_walk, x, y)
	var patch: float = b.noise.get_noise_2d(x * 2.0, y * 2.0) * 0.5 + 0.5
	var sea: float = b.lerp_field(b.sd_sea, x, y)
	var yaw := rng.randf() * 0.7
	var pick := rng.randf()
	var clear: float = b.call("_view_clearance", x, y)
	var kind := "Marram"
	var size := rng.randf_range(0.75, 1.2)
	if _turfness(x, y) + (patch - 0.5) * 0.5 > 0.5:
		kind = "Sward"
		if walk > 2.2 and patch > 0.52 and clear > 3.0 and pick < 0.07:
			kind = "Gorse" if rng.randf() < 0.5 else "GorseB"
			yaw = rng.randf() * TAU
		elif walk > 0.4 and pick < 0.14 + 0.3 * patch or walk < 0.4 and pick < 0.06:
			kind = "Bent"
		elif walk < 0.5 and pick > 0.96:
			kind = "Thrift"
		size = rng.randf_range(0.8, 1.3) if walk > 0.0 else rng.randf_range(0.5, 0.95)
		if kind.begins_with("Gorse"):
			size = rng.randf_range(0.6, 1.25)
	elif pool < 2.4 and sea > 2.0 and pick < 0.5 and walk > -1.0:
		kind = "SeaReeds"
	elif sea < 1.4:
		return
	elif walk < 0.5:
		kind = "MarramShort"
	elif _bound(x, y) < 0.47:
		kind = "MarramShort"
	elif walk > 1.4 and clear > 2.5 and pick < 0.3 * smoothstep(0.5, 0.64, _bound(x, y)) * 2.0:
		kind = "MarramTall"
		size = rng.randf_range(0.85, 1.45)
	lists[kind].append(b.call("_ground_xf", x, y, size, yaw, 0.02))


func _reed_beds(reeds: Array) -> void:
	## Reeds standing in the margin of a pool marked "reeds": thick clumps with
	## gaps, so the pool reads as a slack and not a cut basin.
	for pl in b.z["pools"]:
		if not pl.get("reeds", false):
			continue
		for c in pl["circles"]:
			for k in range(44):
				var r: float = float(c[2]) + rng.randf_range(-1.3, 0.35)
				var p := Vector2(c[0], c[1]) + Vector2.from_angle(rng.randf() * TAU) * r
				var edge: float = b.lerp_field(b.sd_pool, p.x, p.y)
				var clump: float = b.noise.get_noise_2d(p.x * 9.0, p.y * 9.0)
				if edge < -1.3 or edge > 0.5 or clump < -0.12:
					continue
				var size := rng.randf_range(0.5, 0.9)
				reeds.append(b.call("_ground_xf", p.x, p.y, size, rng.randf() * 0.7, 0.05))


func _thrift_mesh() -> Mesh:
	## Sea thrift gone to seed: a tight green cushion with papery heads.
	b.rng.seed = 77
	var st := _piece()
	for k in range(60):
		var a: float = b.rng.randf() * TAU
		var r: float = sqrt(b.rng.randf()) * 0.2
		var out := Vector3(cos(a), 0, sin(a))
		var tone := Color(0.09, 0.12, 0.05).lerp(Color(0.17, 0.2, 0.08), b.rng.randf())
		var tip := out * (r + 0.05) + Vector3(0, 0.15 - r * 0.4, 0)
		_blade(st, out * r, tip, out.cross(Vector3.UP) * 0.02, tone * 0.6, tone, Vector3.UP, 0.02)
	for k in range(9):
		var a: float = b.rng.randf() * TAU
		var p := Vector3(cos(a) * 0.14, 0.25 + 0.1 * b.rng.randf(), sin(a) * 0.14)
		for q in range(3):
			var side := Vector3(cos(q * 1.05), 0, sin(q * 1.05)) * 0.035
			var tone := Color(0.44, 0.33, 0.32)
			_blade(st, p, p + Vector3(0, 0.055, 0), side, tone * 0.7, tone, Vector3.UP, 0.1)
	return _grown(st, "mesh_thrift")


# --- the tide's leavings ------------------------------------------------------


func _strandline(holder: Node) -> void:
	## Wrack, cobbles and driftwood in ragged bands where the tides turned, and a
	## little along the channels.
	var lists := {"Wrack": [], "WrackB": [], "BeachStones": [], "Driftwood": [], "FieldStones": []}
	rng.seed = int(b.z["seed"]) + 620
	for k in range(90000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var walk: float = b.lerp_field(b.sd_walk, x, y)
		var pool: float = b.lerp_field(b.sd_pool, x, y)
		if walk > 5.0 or pool < 0.25 or taken(x, y) or b.call("_near_marker", x, y, 0.8):
			continue
		var sea: float = b.lerp_field(b.sd_sea, x, y)
		var yaw := rng.randf() * TAU
		var pick := rng.randf()
		if _turfness(x, y) > 0.5:
			if pick < 0.012 and walk < 1.0:
				lists["FieldStones"].append(
					b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.5), yaw, 0.05)
				)
			continue
		# Two tide marks: last night's storm high on the beach, today's below it.
		var wander: float = b.noise.get_noise_2d(x * 2.0, y * 2.0) * 3.0
		var band := maxf(
			1.0 - absf(sea - 3.4 - wander) / 1.0, 0.75 * (1.0 - absf(sea - 7.6 - wander) / 0.7)
		)
		if pool < 2.2 and sea > 3.0:
			band = maxf(band, 0.35)
		if pick < band * 0.62:
			var kind := "Wrack" if rng.randf() < 0.5 else "WrackB"
			lists[kind].append(b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.45), yaw, 0.02))
		elif pick < band * 0.74:
			lists["Driftwood"].append(
				b.call("_ground_xf", x, y, rng.randf_range(0.5, 1.1), yaw, 0.03)
			)
		elif pick > 0.955 and sea < 17.0:
			lists["BeachStones"].append(
				b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.2), yaw, 0.02)
			)
	b.call("_scatter", holder, "Wrack", _wrack_mesh(1), lists["Wrack"], false)
	b.call("_scatter", holder, "WrackB", _wrack_mesh(2), lists["WrackB"], false)
	b.call("_scatter", holder, "BeachStones", _beach_stone_mesh(), lists["BeachStones"], false)
	b.call("_scatter", holder, "Driftwood", _drift_mesh(), lists["Driftwood"], true)
	b.call("_scatter", holder, "FieldStones", _field_stone_mesh(), lists["FieldStones"], true)
	print(
		"strand litter: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


func _beach_stone_mesh() -> Mesh:
	## Sea-rounded stones, thrown wide and half sunk; no two hands of them alike.
	b.rng.seed = 914
	var st := _piece()
	for k in range(8):
		var at: Vector2 = Vector2.from_angle(b.rng.randf() * TAU) * b.rng.randf_range(0.1, 1.5)
		var r: float = 0.05 + 0.17 * pow(b.rng.randf(), 2.2)
		var tone: Color = Color(0.27, 0.265, 0.26, 0).lerp(Color(0.44, 0.4, 0.33, 0), b.rng.randf())
		KIT.rock(st, Vector3(at.x, r * 0.1, at.y), Vector3(r * 1.2, r * 0.55, r), tone, b.rng)
	return _litter(st, "mesh_beach_stones")


func _field_stone_mesh() -> Mesh:
	b.rng.seed = 913
	var st := _piece()
	var tone := Color(0.3, 0.3, 0.28, 0.25)
	KIT.rock(st, Vector3(0, 0.08, 0), Vector3(0.5, 0.24, 0.38), tone, b.rng)
	KIT.rock(st, Vector3(0.52, 0.03, 0.2), Vector3(0.2, 0.12, 0.17), tone, b.rng)
	return _litter(st, "mesh_fieldstone")


func _footprints(holder: Node, trails: Array) -> void:
	## Where the castaway has already been ("footprints": lines of plan points):
	## soft dents in the wet sand, a pace apart, left and right.
	var m := ShaderMaterial.new()
	m.shader = SHADE_SHADER
	m.set_shader_parameter("shade", Color(0.1, 0.085, 0.07))
	m.set_shader_parameter("strength", 0.62)
	m.set_shader_parameter("push", 0.05)
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.36)
	q.orientation = PlaneMesh.FACE_Y
	q.material = m
	b.save_res(q, "footprint")
	rng.seed = 33
	var prints := []
	for trail in trails:
		var left := false
		for i in range(trail.size() - 1):
			var a := Vector2(trail[i][0], trail[i][1])
			var c := Vector2(trail[i + 1][0], trail[i + 1][1])
			var way := (c - a).normalized()
			var at := 0.0
			while at < a.distance_to(c):
				var side := Vector2(-way.y, way.x) * (0.13 if left else -0.13)
				var drift := Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
				var p := a + way * at + side + drift
				left = not left
				at += rng.randf_range(0.6, 0.72)
				if float(b.lerp_field(b.sd_pool, p.x, p.y)) < 0.6 or taken(p.x, p.y):
					continue
				var turn := way.angle() - PI * 0.5 + rng.randf_range(-0.12, 0.12)
				var spot := Vector3(p.x, float(b.h_at(p.x, p.y)) + 0.03, -p.y)
				prints.append(Transform3D(Basis(Vector3.UP, turn), spot))
	b.call("_scatter", holder, "Footprints", q, prints, false)
