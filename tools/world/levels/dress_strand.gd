extends "res://tools/world/levels/dress_lair.gd"
## Dresser for the Drowned Strand, the start of the game (World & Levels tool,
## not shipped). Wet and dry sand, a ragged strandline, marram dunes, wet machair
## turf and the basalt climb (strand_rock.gd), with the wreck, sail and camp of
## strand_wreck.gd and the tower, walls and crossings of the scripts it extends. It
## grows the same grass, gorse, wrack and driftwood as Ballywrack and the lair (its
## parents), so Act 1 is one coast. Concept packs: starting-wreck, drowned-strand-living-sea,
## drowned-strand-dunes. Original work.

const STRAND_WORKS := preload("res://tools/world/levels/coast_houses.gd")
const STRAND_ROCK := preload("res://tools/world/levels/strand_rock.gd")
const STRAND_REEDS := preload("res://tools/world/levels/strand_reeds.gd")
const STRAND_HERALD := preload("res://tools/world/levels/strand_herald.gd")
const STRAND_MARKS := preload("res://tools/world/levels/strand_marks.gd")
const SHADE_SHADER := preload("res://assets/shaders/world/contact_shade.gdshader")

const SAND_WET := Color(0.24, 0.21, 0.17)
const SAND_DRY := Color(0.47, 0.41, 0.31)
const SAND_DUNE := Color(0.41, 0.36, 0.265)
const MARRAM := Color(0.235, 0.225, 0.12)
const TRACK := Color(0.3, 0.255, 0.185)
## The climb is worn down to rotten rock and grit, pale between dark walls.
const GRIT := Color(0.465, 0.43, 0.36)
## Machair is blown shell: wherever feet break the turf, it lies bare and pale.
const SHELL_SAND := Color(0.41, 0.388, 0.298)
const SHELL_PALE := Color(0.56, 0.53, 0.44)
const WRACK := Color(0.17, 0.14, 0.07)
const BASALT := Color(0.15, 0.15, 0.16)
const TURF_CLEARINGS := ["tower_knoll", "machair", "herald_inlet", "clifftop"]
## Metres past the walkable edge that are still planted.
const PLANTED := 21.0

var rock := STRAND_ROCK.new()
## _worn() at every metre, as the ground's vertices hold it.
var _way := PackedFloat32Array()


func _init() -> void:
	light = CoastLight.new()
	water = CoastWater.new()


func terrain_shader() -> Shader:
	return load(GROUND_SHADER) as Shader


func tune_terrain_material(m: ShaderMaterial) -> void:
	m.set_shader_parameter("sod_edge", 1.0)


## x: 1 on the climb, where the ground is rotten rock and grit and has no sod to cut.
func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	b = builder
	return Vector2(_climb(b.idx(x, y)), 0.0)


## 1 on the cliff path between the machair and the clifftop's grass.
func _climb(i: int) -> float:
	return smoothstep(1.8, 4.0, b.height[i]) * smoothstep(13.4, 11.8, b.height[i])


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
func _worn(x: float, y: float, key := "worn") -> float:
	var out := 0.0
	var fray: float = b.noise2.get_noise_2d(x * 3.1 + 11.0, y * 3.1) * 2.6
	fray += b.noise.get_noise_2d(x * 11.0, y * 11.0 + 5.0) * 1.6 + 0.35
	for chain in b.z["strand"].get(key, []):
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
	var climb := _climb(i)
	# Between the rock walls the grit has washed from side to side.
	worn = maxf(worn, climb * smoothstep(0.2, -1.4, walk) * 0.85)
	c = c.lerp(TRACK.lerp(MUD, turf * 0.35).lerp(GRIT, climb), worn * (0.4 + 0.5 * turf))
	wet = lerpf(wet, lerpf(0.62, 0.3, climb), worn * turf)
	var shell := _worn(x, y) * (1.0 - climb)
	c = c.lerp(SHELL_SAND.lerp(TRACK, 0.35 * n2), shell * 0.88)
	# In the lee of the rock and the storm wall the way lies in shade: blown shell and
	# crushed grit gather there, and keep it paler than the hero.
	var blown := _worn(x, y, "blown_shell") * smoothstep(1.2, -0.4, walk)
	c = c.lerp(SHELL_PALE.lerp(GRIT, 0.4 * n2), blown)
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
				STRAND_HERALD.new(self).herald(props, lm)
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
	_small_things(fol)
	_lawn(fol)
	_footprints(fol, strand["footprints"])
	STRAND_REEDS.new().build(b, self, fol)
	b.call("_build_waypoint_stone", props)
	WAYSTONE.new().build(b, clachan_mat(), props.get_node("WaypointStone/Mesh"))
	STRAND_MARKS.new(self).build(props)


func build_atmosphere(builder: Object, holder: Node) -> void:
	super(builder, holder)
	# The reef takes the waves: "bursts" in the layout is where along it (the y of each);
	# the spray goes up where the first rock stands as one comes in from the sea.
	var along: Array = b.z["strand"].get("bursts", [])
	var level := float(b.z["sea"]["level"])
	for i in range(along.size()):
		var y := float(along[i])
		var x := float(b.bx0)
		while x < b.bx1 and rock.top_at(x, y) < level + 0.35:
			x += 0.25
		var sea: float = b.lerp_field(b.sd_sea, x, y)
		if x >= b.bx1 or sea > 2.5:
			push_warning("no rock in the surf at y %.1f" % y)
			continue
		var at := w3(x - 0.2, y, level + 0.25)
		weather.burst(b, holder, "reef_%d" % i, at, Vector3.RIGHT, fposmod(i * 0.382, 1.0))


## Ground that props stand on, so nothing grows through them.
func _mark_ground(strand: Dictionary) -> void:
	_taken.resize(b.gw * b.gh)
	var rounds := []
	for q in strand["props"]:
		if q[0] != "outcrop":
			rounds.append(Vector3(q[1], q[2], 1.5))
	for lm in b.z["landmarks"]:
		var kind := String(lm["kind"])
		var r: float = (
			{"campfire": 4.2, "round_tower": 3.6, "booley_ruin": 2.7, "whale_bones": 2.0}
			. get(kind, 1.2)
		)
		if kind in ["cargo_trail", "basalt_cliff", "basalt_reef", "fish_weir", "sandbar"]:
			continue
		if kind == "banner_spar":
			rounds.append_array(STRAND_HERALD.SOWN)
			continue
		rounds.append(Vector3(lm["pos"][0], lm["pos"][1], r))
		if kind == "whale_bones":
			var along := Vector2.from_angle(deg_to_rad(90.0 - float(lm["yaw"])))
			for k in range(-2, 3):
				var p := Vector2(lm["pos"][0], lm["pos"][1]) + along * k * 2.0
				rounds.append(Vector3(p.x, p.y, 1.8))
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


## A bar of shingle and broken shell the tide has left bare in a channel: [x, y, half
## length, half width, heading]. The hero cannot reach it; it breaks the dark water
## behind him where he crosses, so that he shows. It lies low and lumpy, so the water
## cuts its outline into spits and wet hollows, and stones gather where the ebb drops them.
func _shoal(holder: Node, s: Array, i: int) -> void:
	const GRID := 0.16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := SurfaceTool.new()
	foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach := Vector2(s[2], s[3]) * 1.35
	var span := Vector2i((reach / GRID).ceil())
	for zi in range(-span.y, span.y):
		for xi in range(-span.x, span.x):
			var quad: Array[Vector3] = []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				quad.append(_bar_at(Vector2(xi + q.x, zi + q.y) * GRID, s))
			if maxf(maxf(quad[0].y, quad[1].y), maxf(quad[2].y, quad[3].y)) < -0.45:
				continue
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				for q: int in tri:
					st.set_color(_bar_tone(quad[q], s))
					st.add_vertex(quad[q])
				_lap(foam, quad[tri[0]], quad[tri[1]], quad[tri[2]])
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	# Stones in drifts, thickest along the water, and weed the ebb combed over them.
	var stones := SurfaceTool.new()
	stones.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(int(130.0 * s[2] * s[3])):
		var at := _bar_at(reach * Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)), s)
		var drift: float = b.noise2.get_noise_2d(at.x * 14.0 + 40.0, at.z * 14.0) * 0.5 + 0.5
		if at.y < -0.14 or rng.randf() > smoothstep(0.38, 0.62, drift):
			continue
		var r := 0.04 + 0.15 * pow(rng.randf(), 3.0)
		var tone := Color(0.21, 0.21, 0.205, 0).lerp(Color(0.34, 0.31, 0.26, 0), rng.randf())
		if rng.randf() < 0.18:
			tone = Color(WRACK * 0.9, 0)
		SHORE.stone(stones, at, Vector3(r * 1.25, r * 0.7, r), tone, rng, 2, 0.15)
	stones.set_material(clachan_mat())
	stones.commit(mesh)
	mesh.surface_set_material(0, load("%s/terrain_material.res" % b.out_dir))
	var white := StandardMaterial3D.new()
	white.vertex_color_use_as_albedo = true
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	white.render_priority = 2
	foam.set_material(white)
	foam.commit(mesh)
	b.save_res(mesh, "mesh_shoal_%d" % i)
	var level := -1000.0
	for pool in b.z["pools"]:
		for c in pool["circles"]:
			if Vector2(c[0] - s[0], c[1] - s[1]).length() < float(c[2]):
				level = pool["level"]
	b.call("_prop_body", holder, "Shoal_%d" % i, mesh, Transform3D(Basis(), w3(s[0], s[1], level)))


## A point of the bar's surface: `q` runs along and across it in metres; the height is
## above the channel's water.
func _bar_at(q: Vector2, s: Array) -> Vector3:
	var on := Basis(Vector3.UP, deg_to_rad(s[4])) * Vector3(q.x, 0.0, q.y)
	var x := on.x + float(s[0])
	var z := on.z - float(s[1])
	var out := Vector2(q.x / float(s[2]), q.y / float(s[3])).length()
	var broad: float = b.noise2.get_noise_2d(x * 5.0, z * 5.0)
	var small: float = b.noise.get_noise_2d(x * 17.0, z * 17.0)
	return on + Vector3(0, 0.2 - 0.27 * out * out + broad * 0.2 + small * 0.03, 0)


## The bar's ground: grey shingle with streaks of broken shell on the crests, soaked
## dark in a narrow band along the water. Alpha is how wet it is.
func _bar_tone(at: Vector3, s: Array) -> Color:
	var streak: float = b.noise.get_noise_2d(at.x * 14.0 + s[1], at.z * 14.0) * 0.5 + 0.5
	var dry := Color(0.2, 0.19, 0.165).lerp(SHELL_SAND * 0.72, smoothstep(0.42, 0.66, streak))
	var soaked := smoothstep(0.08, 0.035, at.y + (streak - 0.5) * 0.05)
	var tone := dry.lerp(SAND_WET * 0.62, soaked)
	tone.a = lerpf(0.35, 0.95, soaked)
	return tone


## Broken foam where the channel laps the bar: a thin ragged strip along the line on
## which this triangle of the bar goes under.
func _lap(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3) -> void:
	var cut: Array[Vector3] = []
	for e: Array in [[p, q], [q, r], [r, p]]:
		if (e[0].y > 0.0) != (e[1].y > 0.0):
			cut.append((e[0] as Vector3).lerp(e[1], e[0].y / (e[0].y - e[1].y)))
	if cut.size() < 2:
		return
	var low := p if p.y < minf(q.y, r.y) else (q if q.y < r.y else r)
	var out := Vector3.UP.cross(cut[1] - cut[0]).normalized()
	if out.dot(low - cut[0]) < 0.0:
		out = -out
	var strip := []
	for at in cut:
		var there: float = smoothstep(-0.05, 0.3, b.noise2.get_noise_2d(at.x * 30.0, at.z * 30.0))
		var thick: float = 0.04 + 0.1 * absf(b.noise.get_noise_2d(at.x * 60.0, at.z * 60.0))
		var tone := Color(0.55, 0.6, 0.62, 0.45 * there)
		strip.append([at - out * 0.02 + Vector3.UP * 0.02, tone])
		strip.append([at + out * thick + Vector3.UP * 0.02, tone])
	for k: int in [0, 2, 3, 0, 3, 1]:
		st.set_normal(Vector3.UP)
		st.set_color(strip[k][1])
		st.add_vertex(strip[k][0])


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
	# Which piece lies where is read off its place, so nothing sown later moves.
	var wood := [[], [], []]
	for at: Transform3D in lists["Driftwood"]:
		wood[posmod(floori(at.origin.x * 7.0) + floori(at.origin.z * 3.0), 3)].append(at)
	for k in range(3):
		b.call("_scatter", holder, "Driftwood%s" % "ABC"[k], _drift_piece(k), wood[k], true)
	b.call("_scatter", holder, "FieldStones", _field_stone_mesh(), lists["FieldStones"], true)
	print(
		"strand litter: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


## Wood the sea has had for years: a bough with the stumps of its branches, a root, and a
## ship's rib with its trenail holes worn wide. Bark gone, silver, and nowhere straight.
func _drift_piece(n: int) -> Mesh:
	b.rng.seed = 940 + n
	var st := _piece()
	var silver := Color(0.34, 0.315, 0.27, 0)
	var bend: float = [0.16, 0.3, 0.09][n]
	var run := []
	var girth := []
	for k in range(9):
		var t := k / 8.0
		var side: float = bend * sin(t * PI * [1.0, 1.7, 0.9][n]) + b.rng.randf_range(-0.03, 0.03)
		var thick: float = [0.12, 0.1, 0.085][n] * (1.0 - 0.6 * t)
		run.append(Vector3(lerpf(-1.15, 1.1, t), 0.05 + thick * 0.45, side))
		girth.append(thick)
	SHORE.tube(st, run, girth, silver, 8)
	if n == 2:
		SHORE.tube(
			st, [Vector3(-0.2, 0.07, 0.45), Vector3(0.5, 0.05, 0.62)], [0.05, 0.03], silver * 0.8
		)
	for k in range([4, 7, 0][n]):
		# Branches leave the bough forward; a root's arms splay from its thick end.
		var from: Vector3 = run[2 + k if n == 0 else k / 4]
		var way: float = b.rng.randf_range(0.5, 1.0) * (1.0 if k % 2 == 0 else -1.0)
		if n == 1:
			way = PI + (k - 3.0) * 0.42
		var long: float = b.rng.randf_range(0.2, 0.55)
		var knee := from + Vector3(cos(way), 0.28, sin(way)) * long * 0.55
		var tip := knee + Vector3(cos(way * 1.25), 0.05, sin(way * 1.25)) * long * 0.6
		var root: float = 0.055 if n == 1 else 0.042
		SHORE.tube(st, [from, knee, tip], [root, root * 0.7, root * 0.25], silver * 0.92, 6)
	return _litter(st, "mesh_drift_%d" % n)


## Oarweed torn up whole, never twice the same: how long the stalk is and how it lies, how
## many fingers the blade has kept, and which way the backwash swept them.
func _kelp_strap_mesh(n: int) -> Mesh:
	b.rng.seed = 930 + n
	var st := _piece()
	var dark := Color(0.12, 0.085, 0.03, 0)
	var pale := Color(0.24, 0.175, 0.06, 0)
	# stalk length, its bend, fingers, their sweep, how wide they fan
	var plant: Array = [
		[0.75, 0.25, 8, 0.13, 0.9],
		[0.2, 0.0, 12, -0.17, 1.7],
		[1.05, -0.45, 6, -0.1, 0.6],
		[0.0, 0.0, 5, 0.24, 0.5]
	][n - 1]
	var palm := Vector3(-0.22, 0.03, 0.0)
	if plant[0] > 0.0:
		var stalk := []
		for k in range(6):
			var t := k / 5.0
			stalk.append(
				palm + Vector3(-t * plant[0], 0.02 + 0.02 * sin(t * 5.0), plant[1] * t * t)
			)
		SHORE.tube(st, stalk, [0.02, 0.023, 0.026, 0.03, 0.033, 0.036], pale * 1.1, 6)
		SHORE.stone(st, stalk[5], Vector3(0.085, 0.06, 0.08), dark * 1.3, b.rng)
		for k in range(6):
			# The claw that held it to its rock.
			var out := Vector3.LEFT.rotated(Vector3.UP, plant[1] + (k - 2.5) * 0.5)
			var claw: Vector3 = stalk[5] + out * b.rng.randf_range(0.12, 0.19)
			SHORE.tube(st, [stalk[5], claw - Vector3(0, 0.02, 0)], [0.022, 0.008], pale * 0.8, 4)
	for k in range(plant[2]):
		var off: float = k / maxf(plant[2] - 1.0, 1.0) - 0.5
		var a: float = off * plant[4]
		var p := palm
		var pts := [p]
		var turn: float = plant[3] * b.rng.randf_range(0.5, 1.5)
		for q in range(b.rng.randi_range(6, 14)):
			a += turn * 0.6 + b.rng.randf_range(-0.16, 0.16)
			p += Vector3(cos(a), 0, sin(a)) * 0.12
			p.y = 0.015 + 0.012 * (k % 4) + 0.025 * absf(sin(q * 1.4 + k))
			pts.append(p)
		var tone := dark.lerp(pale, b.rng.randf())
		SHORE.strap(st, pts, b.rng.randf_range(0.07, 0.15), dark.lerp(tone, 0.4), tone)
	return _litter(st, "mesh_kelp_strap_%d" % n)


func _beach_stone_mesh() -> Mesh:
	## Sea-rounded stones, thrown wide and half sunk; no two hands of them alike.
	b.rng.seed = 914
	var st := _piece()
	for k in range(8):
		var at: Vector2 = Vector2.from_angle(b.rng.randf() * TAU) * b.rng.randf_range(0.1, 1.5)
		var r: float = 0.05 + 0.17 * pow(b.rng.randf(), 2.2)
		var tone: Color = Color(0.27, 0.265, 0.26, 0).lerp(Color(0.44, 0.4, 0.33, 0), b.rng.randf())
		SHORE.stone(st, Vector3(at.x, r * 0.1, at.y), Vector3(r * 1.2, r * 0.6, r), tone, b.rng)
	return _litter(st, "mesh_beach_stones")


func _field_stone_mesh() -> Mesh:
	## Stones the frost has lifted out of the machair: sunk, rounded, crusted with lichen.
	b.rng.seed = 913
	var st := _piece()
	var tone := Color(0.32, 0.315, 0.29, 0.0)
	SHORE.stone(st, Vector3(0, 0.02, 0), Vector3(0.46, 0.27, 0.36), tone, b.rng, 4, 0.8)
	SHORE.stone(st, Vector3(0.56, 0.0, 0.2), Vector3(0.2, 0.13, 0.17), tone, b.rng, 3, 0.6)
	SHORE.stone(st, Vector3(-0.35, 0.0, 0.42), Vector3(0.13, 0.08, 0.1), tone * 0.9, b.rng)
	return _litter(st, "mesh_fieldstone")


# --- small things under foot ----------------------------------------------------


## Flecks a player sees without looking for them: shells and single straps of kelp on the
## sand, and on the machair silverweed, late daisies and the dry stalks of ragwort. All
## lie flat or thin, so nothing here can hide a fight. It has its own dice, so the dunes
## and the tide marks stay where they were.
func _small_things(holder: Node) -> void:
	var meshes := {
		"Shells": _shell_mesh(),
		"KelpStrap": _kelp_strap_mesh(1),
		"KelpStrapB": _kelp_strap_mesh(2),
		"KelpStrapC": _kelp_strap_mesh(3),
		"KelpStrapD": _kelp_strap_mesh(4),
		"Shingle": _shingle_mesh(),
		"Silverweed": _silverweed_mesh(),
		"Daisies": _daisy_mesh(),
		"Ragwort": _ragwort_mesh(),
	}
	var lists := {}
	for k in meshes:
		lists[k] = []
	rng.seed = int(b.z["seed"]) + 640
	for k in range(60000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var pick := rng.randf()
		var yaw := rng.randf() * TAU
		var size := rng.randf_range(0.7, 1.25)
		var walk: float = b.lerp_field(b.sd_walk, x, y)
		if walk > 7.0 or float(b.lerp_field(b.sd_pool, x, y)) < 0.4:
			continue
		if taken(x, y) or rock.has(x, y) or b.call("_near_marker", x, y, 0.7):
			continue
		var kind := ""
		var turf := _turfness(x, y)
		# Drifts and bare ground between them, never an even sprinkle.
		var drift: float = b.noise.get_noise_2d(x * 5.0 + 60.0, y * 5.0) * 0.5 + 0.5
		if turf > 0.6:
			var worn := maxf(_worn(x, y), float(b.road[b.idx(roundi(x), roundi(y))]))
			var edge := smoothstep(0.75, 0.2, worn)
			if pick < 0.17 * edge * smoothstep(0.45, 0.6, drift):
				kind = "Silverweed"
			elif pick < 0.3 * edge * smoothstep(0.55, 0.4, drift):
				kind = "Daisies"
			elif pick > 0.965 and worn < 0.15 and walk > -2.5:
				kind = "Ragwort"
		elif turf < 0.3 and float(b.height[b.idx(roundi(x), roundi(y))]) < 2.2:
			var sea: float = b.lerp_field(b.sd_sea, x, y)
			var shore := smoothstep(19.0, 6.0, sea) * smoothstep(1.2, 2.6, sea)
			if walk > 0.6 and shore < 0.2:
				continue
			if pick < 0.1 + 0.3 * shore * smoothstep(0.42, 0.6, drift):
				kind = "Shells" if pick < 0.07 + 0.2 * shore else "Shingle"
			elif pick > 1.0 - 0.035 * shore - 0.003:
				kind = ["KelpStrap", "KelpStrapC", "KelpStrapB", "KelpStrapD"][int(
					rng.randf() * 3.99
				)]
		if kind != "":
			lists[kind].append(b.call("_ground_xf", x, y, size, yaw, 0.01))
	for k: String in meshes:
		b.call("_scatter", holder, k, meshes[k], lists[k], false)
	print(
		"strand small things: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


## The grazed floor of the machair, seen from above as grass and not as green paint: a
## close lawn, and longer tufts leaning out over the sand along the torn edge of the turf,
## with a few islands of it left standing on the way. All of it is under the knee and has
## its own dice, so nothing sown before it moves.
func _lawn(holder: Node) -> void:
	var meshes := {
		"Lawn":
		_tuft_mesh("lawn", 30, 0.17, 0.55, Color(0.12, 0.16, 0.055), Color(0.27, 0.285, 0.12)),
		"LawnPale":
		_tuft_mesh("lawn_pale", 26, 0.21, 0.5, Color(0.2, 0.2, 0.085), Color(0.37, 0.34, 0.18)),
		"SodLip":
		_tuft_mesh("sod_lip", 26, 0.34, 0.27, Color(0.13, 0.155, 0.06), Color(0.33, 0.31, 0.15)),
	}
	var lists := {"Lawn": [], "LawnPale": [], "SodLip": []}
	_way.resize(b.gw * b.gh)
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			_way[b.idx(x, y)] = _worn(x, y) if _turfness(x, y) > 0.3 else 0.0
	rng.seed = int(b.z["seed"]) + 650
	for y in range(b.by0 + 1, b.by1):
		for x in range(b.bx0 + 1, b.bx1):
			var walk: float = b.field_at(b.sd_walk, x, y)
			if walk > 1.6 or _turfness(x, y) < 0.5 or _climb(b.idx(x, y)) > 0.5:
				continue
			for k in range(9):
				_sow_lawn(
					lists,
					x + rng.randf_range(-0.5, 0.5),
					y + rng.randf_range(-0.5, 0.5),
					rng.randf()
				)
	for k: String in meshes:
		b.call("_scatter", holder, k, meshes[k], lists[k], false)
	print(
		"strand lawn: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


func _sow_lawn(lists: Dictionary, x: float, y: float, pick: float) -> void:
	if float(b.lerp_field(b.sd_pool, x, y)) < 0.5 or taken(x, y) or rock.has(x, y):
		return
	var bare: float = b.lerp_field(_way, x, y)
	var track: float = b.lerp_field(b.road, x, y) * (1.0 - bare)
	var drift: float = b.noise2.get_noise_2d(x * 6.0 + 9.0, y * 6.0) * 0.5 + 0.5
	var size := rng.randf_range(0.75, 1.25)
	var yaw := rng.randf() * 0.8 - 0.1
	var kind := ""
	if bare > 0.3 and bare < 0.62:
		# Tufts hold the lip in clumps, with gaps where the sand has run through.
		if pick < 0.9 * smoothstep(0.3, 0.5, drift):
			kind = "SodLip"
	elif bare <= 0.3:
		if pick < (0.45 + 0.5 * smoothstep(0.3, 0.6, drift)) * (1.0 - 0.8 * track):
			kind = "LawnPale" if drift > 0.56 and pick < 0.4 else "Lawn"
	elif pick < 0.035 * smoothstep(0.55, 0.7, drift):
		kind = "SodLip"
		size *= 0.8
	if kind != "":
		lists[kind].append(b.call("_ground_xf", x, y, size, yaw, 0.01))


func _shell_mesh() -> Mesh:
	## Scallop, cockle, limpet and razor, a loose handful across a couple of metres.
	b.rng.seed = 921
	var st := _piece()
	for k in range(15):
		var at := Vector3(b.rng.randfn(0.0, 0.6), 0.0, b.rng.randfn(0.0, 0.45))
		var tone: Color = [
			Color(0.6, 0.57, 0.5, 0), Color(0.55, 0.42, 0.36, 0), Color(0.36, 0.37, 0.43, 0)
		][k % 3]
		var a: float = b.rng.randf() * TAU
		var way := Vector3(cos(a), 0, sin(a))
		if k % 4 == 3:
			# Razor: a long narrow blade of a shell.
			var end: Vector3 = at + way * b.rng.randf_range(0.14, 0.2) + Vector3(0, 0.02, 0)
			SHORE.strap(st, [at + Vector3(0, 0.02, 0), (at + end) * 0.5, end], 0.045, tone, tone)
			continue
		var r: float = b.rng.randf_range(0.04, 0.075)
		var peak := at + Vector3(0, r * 0.75, 0)
		for q in range(7):
			var d0 := Vector3(cos(TAU * q / 7.0), 0, sin(TAU * q / 7.0))
			var d1 := Vector3(cos(TAU * (q + 1) / 7.0), 0, sin(TAU * (q + 1) / 7.0))
			var rib := tone * (1.05 if q % 2 else 0.82)
			KIT.tri(st, at + d0 * r, at + d1 * r, peak, rib, d0 + d1 + Vector3.UP)
	return _litter(st, "mesh_shells")


func _shingle_mesh() -> Mesh:
	## A scatter of small smooth stones, the sort that gathers in a hollow.
	b.rng.seed = 922
	var st := _piece()
	for k in range(12):
		var at := Vector3(b.rng.randfn(0.0, 0.42), 0.0, b.rng.randfn(0.0, 0.3))
		var r: float = b.rng.randf_range(0.03, 0.085)
		var tone: Color = Color(0.2, 0.2, 0.205, 0).lerp(Color(0.46, 0.41, 0.34, 0), b.rng.randf())
		SHORE.stone(st, at, Vector3(r * 1.2, r * 0.6, r), tone, b.rng)
	return _litter(st, "mesh_shingle")


func _silverweed_mesh() -> Mesh:
	## Mats of silverweed: feathered grey-green leaves flat on the ground, joined by rust
	## red runners, turning yellow where the frost has been.
	b.rng.seed = 941
	var st := _piece()
	var knots := []
	for k in range(6):
		knots.append(Vector3(b.rng.randfn(0.0, 0.4), 0.02, b.rng.randfn(0.0, 0.35)))
	for at: Vector3 in knots:
		for q in range(2):
			# A runner bends as it feels its way over the ground.
			var a: float = b.rng.randf() * TAU
			var red := Color(0.17, 0.075, 0.04)
			for w in range(3):
				var way := Vector3(cos(a), 0, sin(a))
				var next: Vector3 = at + way * 0.12
				_blade(st, at, next, way.cross(Vector3.UP) * 0.008, red, red, Vector3.UP, 0.0)
				at = next
				a += b.rng.randf_range(-0.7, 0.7)
	for at: Vector3 in knots:
		for q in range(7):
			var a: float = TAU * q / 7.0 + b.rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(a), 0, sin(a))
			var long: float = b.rng.randf_range(0.13, 0.24)
			var tone := Color(0.19, 0.215, 0.135).lerp(Color(0.33, 0.35, 0.27), b.rng.randf())
			if b.rng.randf() < 0.16:
				tone = Color(0.4, 0.29, 0.08)
			# Each leaf is a midrib with pairs of leaflets.
			for w in range(4):
				var on := at + out * long * (0.3 + 0.23 * w)
				var across := out.cross(Vector3.UP) * (0.05 - 0.006 * w)
				for s: float in [-1.0, 1.0]:
					var tip := on + across * s + out * 0.03 + Vector3(0, 0.025, 0)
					_blade(st, on, tip, out * 0.016, tone * 0.7, tone, Vector3.UP, 0.0)
	return _grown(st, "mesh_silverweed")


func _daisy_mesh() -> Mesh:
	## Daisies hold on through the winter here: white flecks, wide apart, some shut.
	b.rng.seed = 942
	var st := _piece()
	for k in range(9):
		var at := Vector3(b.rng.randfn(0.0, 0.5), 0.0, b.rng.randfn(0.0, 0.5))
		var up: Vector3 = at + Vector3(0.02, b.rng.randf_range(0.06, 0.11), 0.0)
		var green := Color(0.1, 0.13, 0.05)
		_blade(st, at, up, Vector3(0.008, 0, 0), green, green, Vector3.UP, 0.02)
		var r: float = b.rng.randf_range(0.022, 0.038)
		for q in range(3):
			var d := Vector3(cos(q * 1.05), 0, sin(q * 1.05))
			var white := Color(0.56, 0.56, 0.52)
			_blade(
				st, up, up + d * r, d.cross(Vector3.UP) * r * 0.6, white, white, Vector3.UP, 0.02
			)
			_blade(
				st, up, up - d * r, d.cross(Vector3.UP) * r * 0.6, white, white, Vector3.UP, 0.02
			)
	return _grown(st, "mesh_daisies")


func _ragwort_mesh() -> Mesh:
	## Ragwort gone over: stiff brown stalks to the knee, seed heads, a last few in flower.
	b.rng.seed = 943
	var st := _piece()
	for k in range(6):
		var at := Vector3(b.rng.randfn(0.0, 0.16), -0.02, b.rng.randfn(0.0, 0.16))
		var tall: float = b.rng.randf_range(0.35, 0.62)
		var top := at + Vector3(0.14 * tall + b.rng.randfn(0.0, 0.05), tall, 0.05)
		var brown := Color(0.17, 0.12, 0.06)
		_blade(st, at, top, Vector3(0.014, 0, 0), brown, brown * 1.3, Vector3.UP, tall * 0.4)
		_blade(st, at, top, Vector3(0, 0, 0.014), brown, brown * 1.3, Vector3.UP, tall * 0.4)
		for q in range(9):
			var a: float = b.rng.randf() * TAU
			var head: Vector3 = top + Vector3(cos(a), 0.0, sin(a)) * b.rng.randf_range(0.02, 0.13)
			head.y += b.rng.randf_range(-0.05, 0.05)
			var tone := Color(0.46, 0.34, 0.06) if k < 2 else Color(0.36, 0.31, 0.22)
			var side := Vector3(cos(a + 1.2), 0, sin(a + 1.2)) * 0.022
			_blade(st, top, head, side * 0.3, brown, tone, Vector3.UP, tall * 0.4)
			_blade(
				st,
				head,
				head + Vector3(0.0, 0.045, 0.0),
				side,
				tone * 0.8,
				tone,
				Vector3.UP,
				tall * 0.4
			)
	return _grown(st, "mesh_ragwort")


func _footprints(holder: Node, trails: Array) -> void:
	## Where the castaway has already been ("footprints": lines of plan points):
	## soft dents in the wet sand, a pace apart, left and right.
	var m := ShaderMaterial.new()
	m.shader = SHADE_SHADER
	m.set_shader_parameter("shade", Color(0.1, 0.085, 0.07))
	m.set_shader_parameter("strength", 0.5)
	m.set_shader_parameter("push", 0.05)
	var q := _print_mesh(m)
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


## One bare foot pressed into wet sand: the ball and toes, the outer edge, the heel.
func _print_mesh(m: Material) -> Mesh:
	var pst := SurfaceTool.new()
	pst.begin(Mesh.PRIMITIVE_TRIANGLES)
	# centre across, centre along (forward is -z), width, length
	for q: Array in [[0.0, -0.075, 0.12, 0.15], [0.012, 0.03, 0.07, 0.17], [0.0, 0.11, 0.09, 0.1]]:
		for k: int in [0, 1, 2, 0, 2, 3]:
			var uv: Vector2 = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k]
			pst.set_normal(Vector3.UP)
			pst.set_uv(uv)
			pst.add_vertex(Vector3(q[0] + (uv.x - 0.5) * q[2], 0.0, q[1] + (uv.y - 0.5) * q[3]))
	pst.set_material(m)
	return pst.commit()
