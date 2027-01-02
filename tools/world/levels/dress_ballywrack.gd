extends "res://tools/world/levels/dress_coast.gd"
## Dresser for Ballywrack, the Act 1 town (World & Levels tool, not shipped). The
## same storm-dusk coast as the Drowned Strand (its sea, rain, mist, sky and
## flame), but up on the headland: rough winter turf, a wet trodden lane, cabins
## (ballywrack_buildings.gd), the town's clutter (ballywrack_yard.gd, remade in the
## Drowned Strand's stone and timber by ballywrack_goods.gd), its fires
## (ballywrack_light.gd) and stand-in people (ballywrack_folk.gd). Concept
## pack: docs/art/inspiration/2026-12-20-ballywrack. Original work.

const GOODS := preload("res://tools/world/levels/ballywrack_stair.gd")
const SEA := preload("res://tools/world/levels/ballywrack_water.gd")
const LIGHT := preload("res://tools/world/levels/ballywrack_light.gd")
const WAYSTONE := preload("res://tools/world/levels/coast_waystone.gd")
const ROCK_WORKS := preload("res://tools/world/levels/ballywrack_rock.gd")
const FOLK := preload("res://tools/world/levels/ballywrack_folk.gd")
const KIT := preload("res://tools/world/levels/city_kit.gd")
const TURF_BLADE := preload("res://assets/shaders/world/turf_blade.gdshader")
const CLACHAN := preload("res://assets/shaders/world/clachan.gdshader")

const GROUND := preload("res://assets/shaders/world/clachan_ground.gdshader")

## Mire at the doors and lane edges, and the crushed shell the ways are paved with.
const MUD := Color(0.225, 0.18, 0.12)
const SHELL_GRIT := Color(0.36, 0.305, 0.21)
const GRASS := Color(0.105, 0.13, 0.055)
const GRASS_PALE := Color(0.2, 0.2, 0.095)
const ROCK := Color(0.17, 0.172, 0.18)

var yard: Object
var cliff: Object
var _taken := PackedByteArray()
var _clachan: ShaderMaterial
var _turf: ShaderMaterial
var _pane: StandardMaterial3D


func _init() -> void:
	light = LIGHT.new()
	water = SEA.new()


## A chunk is drawn whole when any of it is in view, and a furze bush is 2,000 triangles.
func chunk_size(mesh: Mesh, _count: int) -> float:
	return 12.0 if mesh.resource_path.contains("furze") else 40.0


# --- ground -------------------------------------------------------------------


func _turfness(x: float, y: float) -> float:
	return smoothstep(-0.4, 1.4, float(b.lerp_field(b.sd_walk, x, y)))


func terrain_shader() -> Shader:
	return GROUND


func terrain_color(builder: Object, x: int, y: int) -> Color:
	b = builder
	var i: int = b.idx(x, y)
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var c := GRASS.lerp(GRASS_PALE, clampf(n2 * 1.3 - 0.25, 0.0, 1.0))
	var worn := _worn(x, y)
	# Shell lies thickest where most feet go; the edges have sunk into the mud.
	var walk: float = b.sd_walk[i]
	var shelled := 1.0 - smoothstep(-2.4, 0.6, walk + (n1 - 0.5) * 1.6)
	# The green is too broad to pave: the shell there thins to mud in wide stretches.
	shelled *= 1.0 - 0.7 * _in_green(x, y) * smoothstep(0.4, 0.62, n2)
	# Darker earth between the treads, but pale enough that his own light stays out (#452).
	shelled *= 1.0 - 0.45 * _under_steps(x, y)
	c = c.lerp(MUD.lerp(SHELL_GRIT, shelled), worn)
	var wet := lerpf(0.25, 0.3 + 0.3 * n1, worn)
	# Bare rock where the headland breaks off, and down its face.
	var brink := 1.0 - smoothstep(0.1, 1.0, float(b.sd_sea[i]) + n2 * 0.6)
	var fall := Vector2(b.h_at(x + 1, y) - b.h_at(x - 1, y), b.h_at(x, y + 1) - b.h_at(x, y - 1))
	brink = maxf(brink, smoothstep(1.4, 2.4, fall.length()))
	c = c.lerp(ROCK, brink * 0.9)
	wet = lerpf(wet, 0.2, brink)
	c.a = clampf(wet, 0.0, 1.0)
	return c


func terrain_uv2(_builder: Object, x: int, y: int) -> Vector2:
	var sunk := _puddle(x, y)
	return Vector2(maxf(_worn(x, y), minf(sunk, 1.0)) + sunk, _cobbled(x, y) * (1.0 - sunk))


## The layout's "puddles" [x, y, r]: hollows off the lanes where carts turn and rain
## stands, 0 outside to 1 in the middle, their edges wandering.
func _puddle(x: float, y: float) -> float:
	var most := 0.0
	for q in b.z["ballywrack"].get("puddles", []):
		var off := Vector2(x - q[0], y - q[1]).length() / float(q[2])
		most = maxf(most, 1.0 - smoothstep(0.5, 2.0, off))
	return most


## 1 where feet, hooves and rain have worn the turf away.
func _worn(x: float, y: float) -> float:
	var n: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var walk: float = b.lerp_field(b.sd_walk, x, y)
	var worn := 1.0 - smoothstep(-1.2, 0.9, walk + (n - 0.5) * 1.6)
	for door in _doorsteps():
		worn = maxf(worn, 1.0 - smoothstep(1.2, 3.4, door.distance_to(Vector2(x, y)) + n))
	return worn


## Where flat beach cobbles are set: a causeway down the lanes, the hearth ring on
## the green and every doorstep.
func _cobbled(x: float, y: float) -> float:
	var p := Vector2(x, y)
	var laid := 0.0
	for path in b.z["paths"]:
		var pts: Array = path["points"]
		for i in range(pts.size() - 1):
			var from := Vector2(pts[i][0], pts[i][1])
			var to := Vector2(pts[i + 1][0], pts[i + 1][1])
			laid = maxf(laid, 1.0 - smoothstep(0.7, 2.0, float(b.seg_closest(p, from, to).x)))
	laid *= 1.0 - _under_steps(x, y)
	for lm in b.z["landmarks"]:
		if lm["kind"] == "town_fire":
			var off := p.distance_to(Vector2(lm["pos"][0], lm["pos"][1]))
			laid = maxf(laid, 1.0 - smoothstep(4.2, 6.0, off))
	for door in _doorsteps():
		laid = maxf(laid, 1.0 - smoothstep(0.8, 2.2, door.distance_to(p)))
	return laid


func _under_steps(x: float, y: float) -> float:
	for q in b.z["ballywrack"]["props"]:
		if q[0] == "steps":
			var along := Vector2.from_angle(deg_to_rad(q[3])) * float(q[4]) * 0.5
			var mid := Vector2(q[1], q[2])
			var off: float = b.seg_closest(Vector2(x, y), mid - along, mid + along).x
			return 1.0 - smoothstep(1.6, 2.4, off)
	return 0.0


func _doorsteps() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for cabin in b.z["ballywrack"]["cabins"]:
		var pos := Vector2(cabin["pos"][0], cabin["pos"][1])
		var to := (Vector2(cabin["face"][0], cabin["face"][1]) - pos).normalized()
		out.append(pos + to * (float(cabin["size"][1]) * 0.5 + 1.2))
	return out


func _in_green(x: float, y: float) -> float:
	var v := 0.0
	for cl in b.z["clearings"]:
		var e := Vector2(
			(x - cl["center"][0]) / cl["radii"][0], (y - cl["center"][1]) / cl["radii"][1]
		)
		v = maxf(v, 1.0 - smoothstep(0.55, 1.05, e.length()))
	return v


# --- build --------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 500
	yard = GOODS.new(self)
	var town: Dictionary = b.z["ballywrack"]
	_mark_taken(town)
	_build_sea()
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	for c in town["cabins"]:
		yard.call("cabin", props, c)
	for i in range(town["walls"].size()):
		yard.call("wall", props, town["walls"][i], float(i) in town["wrack_walls"], i)
	for i in range(town["props"].size()):
		yard.call("prop", props, town["props"][i], i)
	for i in range(town["lazy_beds"].size()):
		yard.call("lazy_beds", props, town["lazy_beds"][i], i)
	for lm in b.z["landmarks"]:
		rng.seed = hash(String(lm["id"]))
		if lm["kind"] == "cliff":
			continue  # ground, not a prop: ballywrack_rock.gd stands it below
		yard.call("landmark", props, lm)
	cliff = ROCK_WORKS.new()
	cliff.call("build", b, b.zroot.get_node("Sea"))
	_brink_rocks()
	_build_growth(b.add(b.zroot, Node3D.new(), "Foliage"))
	FOLK.new(b).call("build", b.add(b.zroot, Node3D.new(), "Folk"))
	b.call("_build_waypoint_stone", props)
	WAYSTONE.new().build(b, clachan_mat(), props.get_node("WaypointStone/Mesh"))


## Broken rock along every other edge of the headland, so the land never ends in
## a ruled line against the water.
func _brink_rocks() -> void:
	var poly: Array = b.z["sea"]["polygon"]
	var spots := []
	for i in range(poly.size() - 1):
		var p0 := Vector2(poly[i][0], poly[i][1])
		var p1 := Vector2(poly[i + 1][0], poly[i + 1][1])
		var t := 0.0
		while t < p0.distance_to(p1):
			var p := p0.move_toward(p1, t)
			t += 2.3
			if p.x > b.bx0 and p.x < b.bx1 and p.y > b.by0 and p.y < b.by1:
				if float(b.field_at(b.sd_walk, p.x, p.y)) < 30.0:
					spots.append(p)
	yard.call("brink", b.zroot.get_node("Sea"), spots)


func _build_sea() -> void:
	## The sea, the land past the bounds and the mist. No swash film: there is no
	## beach up here, the water ends at the foot of a cliff.
	water.b = b
	var holder: Node = b.add(b.zroot, Node3D.new(), "Sea")
	var lvl := float(b.z["sea"]["level"])
	water.call("_build_open_sea", holder, lvl)
	water.call("_build_apron", holder, lvl)
	water.call("_build_mist", holder, lvl)


func clachan_mat() -> Material:
	if _clachan == null:
		_clachan = ShaderMaterial.new()
		_clachan.shader = CLACHAN
		b.save_res(_clachan, "clachan_material")
	return _clachan


func pane_mat() -> Material:
	if _pane == null:
		_pane = StandardMaterial3D.new()
		_pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pane.vertex_color_use_as_albedo = true
		_pane.albedo_color = Color(1.15, 1.15, 1.15)
		_pane.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.save_res(_pane, "hearth_pane")
	return _pane


func watch_fire_at() -> Vector3:
	for lm in b.z["landmarks"]:
		if lm["kind"] == "tower_house":
			return yard.call("watch_fire", lm["pos"][0], lm["pos"][1])
	return Vector3.ZERO


## Every lantern as [the layout lamp's "why" or "", where its horn hangs]. The
## glowing panes are read off the finished meshes.
func lantern_spots() -> Array:
	var out := []
	var props: Node = b.zroot.get_node("Props")
	for q in [
		["LM_town_gate", ["gate lantern"]],
		["LM_stair_gate", ["stair lantern", "stair lantern"]],
		["LM_salvor_stall", [""]]
	]:
		var spots: Array[Vector3] = _panes(props.get_node(q[0]))
		for i in range(spots.size()):
			out.append([q[1][mini(i, q[1].size() - 1)], spots[i]])
	for n in props.get_children():
		if String(n.name).ends_with("lantern_post"):
			for s in _panes(n):
				out.append(["", s])
	return out


func _panes(node: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var mesh := (node.get_node("Mesh") as MeshInstance3D).mesh
	if mesh.get_surface_count() < 2:
		return out
	var boxes: Array[AABB] = []
	for v: Vector3 in mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
		var found := false
		for i in range(boxes.size()):
			if boxes[i].grow(0.5).has_point(v):
				boxes[i] = boxes[i].expand(v)
				found = true
				break
		if not found:
			boxes.append(AABB(v, Vector3.ZERO))
	for box in boxes:
		out.append(node.transform * box.get_center())
	return out


## The skerries off the headland take the swell: spray goes up on the side it comes from.
func build_atmosphere(builder: Object, holder: Node) -> void:
	super(builder, holder)
	var rocks: Array = b.z.get("ballywrack", {}).get("skerries", [])
	for i in range(rocks.size()):
		var q: Array = rocks[i]
		var seaward: Vector2 = water.call("seaward", q[0], q[1])
		var at := Vector2(q[0], q[1]) + seaward * float(q[2]) * 0.9
		var level := float(b.z["sea"]["level"])
		var back := w3(-seaward.x, -seaward.y, 0.0)
		weather.burst(b, holder, "skerry_%d" % i, w3(at.x, at.y, level + 0.3), back, i * 0.382)


# --- ground that is spoken for -------------------------------------------------


func taken(x: float, y: float) -> bool:
	return _taken[b.idx(clampi(roundi(x), b.bx0, b.bx1), clampi(roundi(y), b.by0, b.by1))] > 0


func _mark_taken(town: Dictionary) -> void:
	_taken.resize(b.gw * b.gh)
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			var p := Vector2(x, y)
			var used := false
			for c in town["cabins"]:
				var pos := Vector2(c["pos"][0], c["pos"][1])
				var to := (Vector2(c["face"][0], c["face"][1]) - pos).normalized()
				var off := p - pos
				var along := absf(off.dot(Vector2(-to.y, to.x)))
				if (
					along < float(c["size"][0]) * 0.5 + 0.6
					and absf(off.dot(to)) < float(c["size"][1]) * 0.5 + 0.7
				):
					used = true
			for w in town["walls"]:
				if b.seg_closest(p, Vector2(w[0], w[1]), Vector2(w[2], w[3])).x < 0.8:
					used = true
			for q in town["props"]:
				if q[0] == "wash_line":
					# No furze in the clean washing.
					var line := Vector2.from_angle(deg_to_rad(q[3])) * float(q[4]) * 0.5
					var mid := Vector2(q[1], q[2])
					used = used or b.seg_closest(p, mid - line, mid + line).x < 1.4
				if not q[0] in ["steps", "outcrop"] and p.distance_to(Vector2(q[1], q[2])) < 1.5:
					used = true
			for lm in b.z["landmarks"]:
				var r: float = 5.6 if lm["kind"] == "hull_forge" else 2.2
				if p.distance_to(Vector2(lm["pos"][0], lm["pos"][1])) < r:
					used = true
			_taken[b.idx(x, y)] = 1 if used else 0


# --- growth --------------------------------------------------------------------


func _furze_mesh(seed_i: int) -> Mesh:
	## Wind-cut gorse: low domes run together, each a dark heart under hundreds of
	## short green spines, with yellow flower in patches on the tops.
	b.rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m in range(6):
		var a: float = TAU * m / 5.0 + b.rng.randf() * 0.6
		var away: float = 0.0 if m == 5 else b.rng.randf_range(0.45, 0.75)
		var r: float = b.rng.randf_range(0.36, 0.55) if m < 5 else 0.62
		var c := Vector3(cos(a) * away, r * 0.35, sin(a) * away)
		var bloom: float = b.rng.randf()
		KIT.rock(st, c, Vector3.ONE * r * 0.68, Color(0.024, 0.032, 0.014, 0), b.rng)
		for k in range(300):
			var up: float = b.rng.randf_range(-0.15, 1.0)
			var t: float = b.rng.randf() * TAU
			var dir := Vector3(cos(t) * sqrt(1.0 - up * up), up, sin(t) * sqrt(1.0 - up * up))
			var root: Vector3 = c + dir * r * b.rng.randf_range(0.62, 0.84)
			var bend := Vector3(
				b.rng.randf_range(-0.5, 0.5),
				b.rng.randf_range(0.0, 0.5),
				b.rng.randf_range(-0.5, 0.5)
			)
			var tip: Vector3 = root + (dir + bend).normalized() * b.rng.randf_range(0.13, 0.25)
			var side := dir.cross(bend + Vector3(0.1, 0, 0.1)).normalized() * 0.036
			var tone := Color(0.03, 0.042, 0.018).lerp(
				Color(0.15, 0.19, 0.07), clampf(up, 0.0, 1.0) * b.rng.randf_range(0.5, 1.1)
			)
			_blade(st, root, tip, side, tone, tone * 1.5, dir, 0.15)
			if up > 0.25 and b.rng.randf() < 0.26 * bloom:
				var f: Vector3 = tip - dir * 0.02
				var w := side * 1.3
				_blade(
					st,
					f - w,
					f + dir.cross(side).normalized() * 0.055 + dir * 0.03,
					w * 0.8,
					Color(0.5, 0.38, 0.045),
					Color(0.66, 0.53, 0.08),
					dir,
					0.15
				)
	return _grown(st, "mesh_furze_%d" % seed_i)


func _tuft_mesh(id: String, count: int, tall: float, spread: float, lo: Color, hi: Color) -> Mesh:
	## Winter grass: bent blades with normals that point up, so a field of them
	## takes the light like ground and never flickers black.
	b.rng.seed = hash(id)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(count):
		var a: float = b.rng.randf() * TAU
		var r: float = sqrt(b.rng.randf()) * spread
		var root := Vector3(cos(a) * r, -0.04, sin(a) * r)
		var h: float = tall * b.rng.randf_range(0.55, 1.1)
		# The wind off the sea lays it all one way.
		var lean: Vector3 = (
			Vector3(0.34, 0, 0.1) * h + Vector3(cos(a), 0, sin(a)) * h * b.rng.randf_range(0.1, 0.4)
		)
		var side: Vector3 = Vector3(-sin(a), 0, cos(a)) * b.rng.randf_range(0.016, 0.03)
		var tone := lo.lerp(hi, b.rng.randf())
		_blade(
			st, root, root + lean + Vector3(0, h, 0), side, tone * 0.62, tone * 1.15, Vector3.UP, h
		)
	return _grown(st, "mesh_" + id)


func _blade(
	st: SurfaceTool,
	root: Vector3,
	tip: Vector3,
	side: Vector3,
	lo: Color,
	hi: Color,
	up: Vector3,
	free: float
) -> void:
	lo.a = 0.0
	hi.a = free
	for v in [[root - side, lo], [root + side, lo], [tip, hi]]:
		st.set_normal(up)
		st.set_color(v[1])
		st.add_vertex(v[0])


func _grown(st: SurfaceTool, id: String) -> Mesh:
	if _turf == null:
		_turf = ShaderMaterial.new()
		_turf.shader = TURF_BLADE
		b.save_res(_turf, "turf_blade_material")
	var mesh := st.commit()
	mesh.surface_set_material(0, _turf)
	return b.save_res(mesh, id)


## Grass and thrift on the ledges below the brink, where no sheep comes.
func _green_ledges(lists: Dictionary) -> void:
	for ledge: Array in cliff.ledges:
		var reach: float = ledge[2]
		if reach < 0.24:
			continue  # too slim to hold a sod
		for k in range(2):
			var off := Vector2.from_angle(rng.randf() * TAU) * reach * 0.45 * rng.randf()
			var p: Vector2 = ledge[0] + off
			var size := clampf(reach * rng.randf_range(1.0, 1.5), 0.3, 0.8)
			var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size)
			var kind := "Sward" if rng.randf() < 0.75 else "Bent"
			lists[kind].append(Transform3D(turn, w3(p.x, p.y, float(ledge[1]))))


func _build_growth(holder: Node) -> void:
	var meshes := {
		"Sward":
		_tuft_mesh("sward", 34, 0.26, 0.62, Color(0.11, 0.145, 0.05), Color(0.24, 0.25, 0.11)),
		"Bent": _tuft_mesh("bent", 38, 0.58, 0.4, Color(0.17, 0.18, 0.07), Color(0.38, 0.33, 0.17)),
		"Rushes":
		_tuft_mesh("rushes", 30, 0.85, 0.22, Color(0.09, 0.13, 0.05), Color(0.2, 0.23, 0.1)),
		"Gorse": _furze_mesh(3),
		"Gorse_B": _furze_mesh(8),
	}
	var lists := {}
	for k in meshes:
		lists[k] = []
	rng.seed = int(b.z["seed"]) + 610
	for y in range(b.by0 + 1, b.by1):
		for x in range(b.bx0 + 1, b.bx1):
			var walk: float = b.field_at(b.sd_walk, x, y)
			var sea: float = b.field_at(b.sd_sea, x, y)
			if sea < 0.7 or walk > 26.0 or taken(x, y):
				continue
			var patch: float = b.noise.get_noise_2d(x * 2.0, y * 2.0) * 0.5 + 0.5
			var n := 0.0
			if sea < 1.6:
				n = 3.0  # coarse grass hangs over the brink
			elif walk > 1.2:
				n = 4.2
			elif walk > -0.9:
				n = 2.4
			elif _in_green(x, y) > 0.2 and patch > 0.52:
				n = 1.0
			while n > 0.0:
				if rng.randf() < n:
					_plant(
						lists,
						x + rng.randf_range(-0.5, 0.5),
						y + rng.randf_range(-0.5, 0.5),
						walk,
						sea,
						patch
					)
				n -= 1.0
	_green_ledges(lists)
	for k: String in meshes:
		b.call("_scatter", holder, k, meshes[k], lists[k], false)
	print(
		"ballywrack growth: ",
		lists.keys().map(func(k: String) -> String: return "%s %d" % [k, lists[k].size()])
	)


func _plant(lists: Dictionary, x: float, y: float, walk: float, sea: float, patch: float) -> void:
	var yaw := rng.randf() * 0.7
	var pick := rng.randf()
	var clear: float = b.call("_view_clearance", x, y)
	if walk > 2.6 and patch > 0.55 and clear > 3.0 and pick < 0.075 and sea > 2.0:
		var kind := "Gorse" if rng.randf() < 0.5 else "Gorse_B"
		lists[kind].append(
			b.call("_ground_xf", x, y, rng.randf_range(0.6, 1.25), rng.randf() * TAU, 0.12)
		)
	elif sea < 1.6 or walk > 0.6 and pick < 0.12 + 0.3 * patch:
		lists["Bent"].append(b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.25), yaw, 0.02))
	elif walk > -0.6 and patch < 0.4 and pick > 0.86:
		lists["Rushes"].append(b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.15), yaw, 0.02))
	else:
		var s := rng.randf_range(0.8, 1.3) if walk > 0.0 else rng.randf_range(0.45, 0.8)
		lists["Sward"].append(b.call("_ground_xf", x, y, s, yaw, 0.0))
