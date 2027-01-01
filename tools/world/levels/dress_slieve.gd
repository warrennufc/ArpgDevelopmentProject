extends "res://tools/world/levels/dress_mountain.gd"
## Slieve Morne's own dressing (World & Levels tool, not shipped). The mountain
## dresser places everything (its random draws are untouched, so the route, the woods
## and the boulders stand where they stood); this one says what the ground, the rock,
## the trees and the people's works look like. Barrowdeep, Dunkeel and the Ember Mines
## keep the plain mountain dresser.
##
## References: docs/art/inspiration/2026-12-20-act2-slieve-morne-the-gap and
## 2026-12-21-act2-slieve-morne-cold-beacon. Original work.

const SLIEVE := preload("res://tools/world/levels/slieve_kit.gd")
const GRAIN_TABLE := preload("res://tools/world/levels/grain_table.gd")
const ARRIVAL := preload("res://tools/world/levels/slieve_arrival.gd")
const BEACON := preload("res://tools/world/levels/slieve_beacon.gd")
const CAMPS := preload("res://tools/world/levels/slieve_camps.gd")

const TOR := Color(0.38, 0.345, 0.32)
const TOR_DARK := Color(0.215, 0.195, 0.185)
const LING_GROUND := Color(0.15, 0.115, 0.095)
const TURF := Color(0.29, 0.225, 0.13)
## How far the camera stands from the hero along its view, less a little.
const LENS := 38.5
## Turf mould and crushed straw, trodden dry where the cut sods were spread.
const SPREAD := Color(0.56, 0.47, 0.34)
const RIME := Color(0.63, 0.6, 0.56)

var sk: RefCounted
var arrival: RefCounted  # the march stones and the gallowglass's grave
var beacon: RefCounted  # the knoll: tower, fuel crib, watch hut, toll wall
var camps: RefCounted  # kern fires, the frost stone, the pony, the turf cutters' gear
var _stands := PackedVector3Array()  # where the hero may stand: across, into the screen, up


func build(builder: Object) -> void:
	sk = SLIEVE.new(builder)
	b = builder
	arrival = ARRIVAL.new(builder, self)
	beacon = BEACON.new(builder, self)
	camps = CAMPS.new(builder, self)
	_give_the_terrain_its_grain()
	super.build(builder)


func _build_landmark(holder: Node, lm: Dictionary) -> void:
	## Each of these three knows its own kinds; what none of them builds is the
	## mountain dresser's.
	rng.seed = hash(String(lm["id"]))
	for works: RefCounted in [arrival, beacon, camps]:
		if works.call("build", holder, lm):
			return
	super._build_landmark(holder, lm)


# --- ground -------------------------------------------------------------------


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/moor_ground.gdshader") as Shader


func _give_the_terrain_its_grain() -> void:
	## The ground was built and saved before this dresser knew its builder.
	var chunk := b.zroot.get_node("Terrain").get_child(0) as MeshInstance3D
	var m := chunk.mesh.surface_get_material(0) as ShaderMaterial
	m.set_shader_parameter("grain", _grain())
	b.call("save_res", m, "terrain_material")


func _grain() -> Texture2D:
	## The random numbers moor_ground.gdshader reads.
	return GRAIN_TABLE.texture(b)


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	## x: lying snow, y: how trodden the ground is (moor_ground.gdshader).
	b = builder
	var i: int = b.idx(x, y)
	var feet := 1.0 - smoothstep(0.7, 2.0, _off_walked(x, y))
	var snow := _snowiness(x, y, b.height[i], b.sd_walk[i])
	snow *= 1.0 - smoothstep(1.0, 1.7, _slope(x, y)) * 0.5
	snow *= 1.0 - 0.4 * feet
	return Vector2(snow, maxf(smoothstep(0.05, 0.45, b.road[i]), feet * 0.9))


func terrain_color(builder: Object, x: int, y: int) -> Color:
	## The moor without its snow: the shader lays that, so its edge can be crisp.
	b = builder
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var h: float = b.height[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var n3: float = b.noise.get_noise_2d(x * 0.5 - 70.0, y * 0.5) * 0.5 + 0.5
	var c := STRAW.lerp(STRAW_PALE, n1 * 0.6)
	c = c.lerp(HEATHER, smoothstep(0.45, 0.75, n3) * 0.7)
	c = c.lerp(BRACKEN, smoothstep(0.7, 0.9, n2) * 0.4 * (1.0 - smoothstep(6.0, 12.0, h)))
	var wet := 0.12
	if s > 0.0:
		# The banks take the colour of what grows on them (same noise as _build_plants).
		var under := (STRAW * 0.62).lerp(LING_GROUND, smoothstep(0.44, 0.58, n3))
		c = c.lerp(under, smoothstep(0.3, 2.0, s) * (0.65 + n2 * 0.25))
	# The drove road: two muddy ruts with a trodden crown, water standing in the ruts.
	var rd: float = b.road[i]
	if rd > 0.0:
		var rut := 1.0 - smoothstep(0.08, 0.2, absf(rd - 0.55))
		c = c.lerp(MUD, smoothstep(0.0, 0.45, rd) * 0.62 + rut * 0.3)
		c = c.lerp(MUD * 0.6, rut * smoothstep(0.55, 0.8, n2) * 0.6)
		c = c.lerp(CROWN, smoothstep(0.6, 0.95, rd) * (1.0 - rut) * (0.45 + 0.25 * n1))
		wet = maxf(wet, rut * (0.35 + 0.55 * n2))
	var feet := 1.0 - smoothstep(0.7, 2.0, _off_walked(x, y))
	c = c.lerp(FOOT_GRIT * (0.94 + 0.12 * n1), feet * 0.65)
	# Up on the mountain the trodden line is frozen hard and grey with rime.
	# So is the ground a pack has stood and paced on.
	var paced := 0.0
	for pk in b.z["packs"]:
		var off := Vector2(x, y).distance_to(Vector2(pk["pos"][0], pk["pos"][1]))
		paced = maxf(paced, 1.0 - smoothstep(1.5, 4.5, off - float(pk["radius"])))
	paced *= smoothstep(0.4, -0.6, s)
	var rime := maxf(feet, paced) * smoothstep(5.5, 8.5, h)
	c = c.lerp(RIME * (0.94 + 0.12 * n2), rime * 0.52)
	wet *= 1.0 - 0.85 * feet
	var pv: float = b.sd_pool[i]
	if pv < 2.0:
		var t := smoothstep(2.0, -0.2, pv)
		c = c.lerp(PEAT, t)
		wet = maxf(wet, t)
	var tc := _in_clearing("turf_cutting", x, y)
	if tc < 1.25:
		# Cut-over: bared black peat, dry and brown where the cutters walk.
		var bared := (1.0 - smoothstep(0.7, 1.25, tc)) * 0.7
		bared *= 1.0 - 0.5 * smoothstep(-0.8, -3.0, s)
		c = c.lerp(PEAT.lerp(SOD, n1), bared)
	# Where the cutters spread, turned and carried the sods: dry mould trodden pale.
	var spread := _worn_spot(x, y) * smoothstep(0.2, -1.2, s) * smoothstep(0.4, 2.0, pv)
	c = c.lerp(SPREAD * (0.9 + 0.2 * n2), spread * 0.62)
	wet *= 1.0 - 0.9 * spread
	if _hag_dist(x, y) < 0.6:
		c = c.lerp(PEAT, 0.6)
	wet *= 1.0 - smoothstep(0.35, 0.9, _slope(x, y)) * 0.8
	c.a = clampf(wet, 0.0, 1.0)
	return c


func _plant_meshes() -> Dictionary:
	## Winter ling is a grey-brown scrub with a rust of old flowers, not a purple one.
	var meshes := super._plant_meshes()
	var ling := [
		Color(0.2, 0.135, 0.105),
		Color(0.15, 0.115, 0.08),
		Color(0.27, 0.165, 0.125),
		Color(0.17, 0.155, 0.1)
	]
	meshes["heather"] = kit.call(
		"tuft",
		"mtn_heather",
		Color(0.06, 0.045, 0.035),
		ling,
		{
			"clumps": 7,
			"blades": 18,
			"patch": 0.6,
			"tall": 0.42,
			"arch": 0.45,
			"width": 0.024,
			"seed": 81,
			"sway": 0.05,
			"drift": 0.0
		}
	)
	return meshes


# --- rock ---------------------------------------------------------------------


func _stone() -> Material:
	return sk.call("rock_mat")


func _build_rocks(holder: Node) -> void:
	super._build_rocks(holder)
	_build_crags(holder)


func _boulder_mesh(k: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	sk.rng.seed = 190 + k
	sk.call("boulder", st, TOR, TOR_DARK, 0.8, 1 + k)
	return b.call("_finish", st, _stone(), "mesh_mtn_boulder_%d" % k)


func _build_crags(holder: Node) -> void:
	## Tors standing out of the steep faces beside the walk, where the hill would show
	## its bones: never where one would hide the floor.
	var meshes := []
	var spots := []
	for k in range(3):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sk.rng.seed = 290 + k
		sk.call("crag", st, TOR, TOR_DARK, 2 + k)
		meshes.append(b.call("_finish", st, _stone(), "mesh_mtn_crag_%d" % k))
		spots.append([])
	rng.seed = int(b.z["seed"]) + 820
	var kept: Array[Vector2] = []
	for i in range(9000):
		var x := rng.randf_range(b.bx0 + 2, b.bx1 - 2)
		var y := rng.randf_range(b.by0 + 2, b.by1 - 2)
		var pick := rng.randi_range(0, 2)
		var size := rng.randf_range(0.8, 1.45)
		var s: float = b.lerp_field(b.sd_walk, x, y)
		var h: float = b.h_at(x, y)
		if s < 2.6 * size or s > 24.0 or h < 7.0 or _slope(roundi(x), roundi(y)) < 0.95:
			continue
		var at := Vector2(x, y)
		if kept.any(func(q: Vector2) -> bool: return q.distance_to(at) < 6.5):
			continue
		if _near_landmark(x, y, 2.5) or _hides_floor(x, y, size * (1.2 + 0.8 * pick)):
			continue
		if not _in_frame(x, y, h, h + 2.0):
			continue
		kept.append(at)
		# Its face looks down the slope.
		var down := Vector2(
			b.h_at(x - 1.5, y) - b.h_at(x + 1.5, y), b.h_at(x, y - 1.5) - b.h_at(x, y + 1.5)
		)
		var yaw := atan2(down.x, -down.y) + rng.randf_range(-0.3, 0.3)
		spots[pick].append(b.call("_ground_xf", x, y, size, yaw, 0.25 * size))
	for k in range(3):
		b.call("_scatter", holder, "Crags%d" % k, meshes[k], spots[k], true)
	print("crags: ", kept.size())


func _hag_mesh(i: int, length: float, half: float) -> Dictionary:
	var crown := []
	var made: Dictionary = sk.call(
		"hag",
		length,
		half,
		1300 + i,
		{
			"peat": Color(0.05, 0.04, 0.034),
			"peat_lit": Color(0.135, 0.098, 0.07),
			"root": Color(0.21, 0.15, 0.095),
			"turf": TURF,
			"ling": LING_GROUND,
			"crown": crown
		}
	)
	if not b.mats.has("moor_turf"):
		var m := ShaderMaterial.new()
		m.resource_name = "moor_turf"
		m.shader = terrain_shader()
		m.set_shader_parameter("rock_amount", 0.0)
		m.set_shader_parameter("grain", _grain())
		b.mats["moor_turf"] = m
	var name := "mesh_hag_%02d" % i
	var mesh: ArrayMesh = b.call("_finish", made["face"], _wet_peat(), name)
	var turf: SurfaceTool = made["turf"]
	turf.generate_normals()
	return {"mesh": _keep(turf, b.mats["moor_turf"], name, mesh), "crown": crown}


func _erratic_mesh(i: int, r: float, _col: Color) -> Mesh:
	## A lone boulder the ice left: worn round, split once, with moss and shed pieces.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	sk.rng.seed = 1400 + i
	var tone := TOR.lerp(TOR_DARK, sk.rng.randf() * 0.35)
	sk.call(
		"stone",
		st,
		Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, r * 0.48, 0)),
		Vector3(r, r * 0.88, r * 0.9) * 1.16,
		tone,
		{"level": 3, "cuts": 9, "edge": 24.0, "rough": 0.04, "snow": 0.8}
	)
	for k in range(5):
		var a: float = sk.rng.randf() * TAU
		var size: float = r * sk.rng.randf_range(0.1, 0.3)
		sk.call(
			"stone",
			st,
			Transform3D(
				Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, sk.rng.randf_range(-0.4, 0.4)),
				Vector3(cos(a), 0.0, sin(a)) * r * 0.98 + Vector3(0, 0.25, 0)
			),
			Vector3(1.0, 0.6, 0.75) * size,
			tone.lerp(TOR_DARK, sk.rng.randf() * 0.5),
			{"level": 1, "snow": 0.5, "cuts": 6}
		)
	return b.call("_finish", st, _stone(), "mesh_erratic_%02d" % i)


# --- trees --------------------------------------------------------------------


func _kind_by_lens(kind: String, x: float, y: float, foot: float, tall: float) -> String:
	## A tree tall enough to reach the camera would be cut by the lens, and a sawn stump
	## would stand in the picture: a thorn grows there instead.
	return "thorn" if kind != "thorn" and _meets_lens(x, y, foot, foot + tall) else kind


func _meets_lens(x: float, y: float, foot: float, top: float) -> bool:
	if _stands.is_empty():
		for j in range(b.by0, b.by1, 4):
			for i in range(b.bx0, b.bx1, 4):
				if b.is_floor(i, j):
					_stands.append(Vector3((i + j) * 0.7071, (j - i) * 0.7071, b.h_at(i, j)))
	var across := (x + y) * 0.7071
	var away := (y - x) * 0.7071
	for q in _stands:
		if absf(across - q.x) > FRAME_HALF.x + 3.0:
			continue
		var near := q.y - away
		var up := (LENS - near * 0.8165) / 0.5774  # where the lens would cut it
		if q.z + up > foot and q.z + up < top:
			if absf(up * 0.8165 - near * 0.5774) < FRAME_HALF.y + 1.0:
				return true
	return false


func _tree_mesh(kind: String, seed_i: int, tall: float) -> Array:
	if kind == "thorn":
		return super._tree_mesh(kind, seed_i, tall)
	var flag := Vector3(0.7071, 0, -0.7071)
	var made := []
	var bark: Material = b.mat("mtn_bark", Color.WHITE, 0.9)
	var crown: Material = b.mat("mtn_twigs", Color.WHITE, 0.9)
	(crown as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	match kind:
		"pine":
			made = (sk.call(
				"pine",
				seed_i,
				tall,
				flag * tall * 0.07,
				{
					"bark": Color(0.2, 0.145, 0.115),
					"bark_high": Color(0.29, 0.185, 0.13),
					"shade": Color(0.03, 0.04, 0.03),
					"lit": Color(0.135, 0.155, 0.09),
					"snow": Color(0.62, 0.66, 0.68)
				}
			))
			crown = sk.call("shader_mat", "pine_spray", sk.NEEDLE_SHADER)
		"birch":
			made = (sk.call(
				"broadleaf",
				seed_i,
				tall,
				flag,
				{
					"bark": Color(0.75, 0.7, 0.64),
					"limb": Color(0.42, 0.36, 0.32),
					"twig": Color(0.2, 0.125, 0.105),
					"tips": Color(0.33, 0.19, 0.15),
					"droop": 0.85,
					"limbs": 13,
					"from": 0.36,
					"sprays": 5
				}
			))
			bark = sk.call("shader_mat", "birch_bark", sk.BIRCH_SHADER)
		_:
			made = (sk.call(
				"broadleaf",
				seed_i,
				tall,
				flag,
				{
					"bark": Color(0.3, 0.285, 0.26),
					"limb": Color(0.24, 0.215, 0.19),
					"twig": Color(0.17, 0.135, 0.115),
					"tips": Color(0.29, 0.21, 0.16),
					"droop": 0.25,
					"limbs": 11,
					"from": 0.3,
					"sprays": 5
				}
			))
	var name := "mesh_%s_%d" % [kind, seed_i]
	var trunk: Mesh = b.call("_finish", made[0], bark, name)
	return [trunk, _keep(made[1], crown, name + "_crown")]


func _keep(st: SurfaceTool, m: Material, name: String, onto: ArrayMesh = null) -> Mesh:
	## Saves a mesh whose normals were set by hand (build_zone's _finish makes new ones).
	st.index()
	var mesh: ArrayMesh = st.commit(onto) if onto != null else st.commit()
	mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return b.call("save_res", mesh, name)


func _sod_foot(st: SurfaceTool, p: Vector3, yaw: float) -> void:
	## They were footed round the ground where he fights, not on it: as dark as he is
	## and half his height, they hid him among them.
	var at := Vector2(p.x, -p.z)
	for q: Array in b.z.get("worn_spots", []):
		var spot := Vector2(q[0], q[1])
		var clear := float(q[2]) * 0.95
		if at.distance_to(spot) < clear:
			at = spot + (at - spot).normalized() * (clear + 0.12 * at.distance_to(spot))
	if at != Vector2(p.x, -p.z):
		if float(b.field_at(b.sd_pool, at.x, at.y)) < 1.0 or _near_landmark(at.x, at.y, 0.4):
			return
		if _worn_spot(at.x, at.y) > 0.5 or b.call("_near_marker", at.x, at.y, 2.2):
			return
		p = w3(at.x, at.y, float(b.h_at(at.x, at.y)) - 0.03)
	super._sod_foot(st, p, yaw)


# --- people's works -----------------------------------------------------------


func waypoint_mesh() -> Mesh:
	## PLACEHOLDER (issue #125) until World & Levels has one waypoint scene: a leaning
	## hewn pillar in a worn ring of kerb stones.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	kit.rng.seed = 77
	kit.call("menhir", st, 2.3, 0.42, TOR, SNOW)
	sk.rng.seed = 77
	for k in range(11):
		if k == 4:
			continue  # one kerb stone is long gone
		var a: float = TAU * k / 11.0 + sk.rng.randf_range(-0.1, 0.1)
		var d: float = 2.1 + sk.rng.randf_range(-0.15, 0.2)
		sk.call(
			"stone",
			st,
			Transform3D(
				Basis(Vector3.UP, -a) * Basis(Vector3.BACK, sk.rng.randf_range(-0.25, 0.25)),
				Vector3(cos(a) * d, 0.08, sin(a) * d)
			),
			Vector3(0.26, sk.rng.randf_range(0.2, 0.34), sk.rng.randf_range(0.34, 0.5)),
			TOR.lerp(TOR_DARK, sk.rng.randf() * 0.7),
			{"level": 1, "snow": 0.4, "cuts": 5}
		)
	return b.call("_finish", st, _stone(), "mesh_waypoint_stone")


func _road_cairn_mesh(id: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	sk.rng.seed = hash(id)
	sk.call("heap", st, 0.95, 1.35, TOR, TOR_DARK, {"size": 0.3})
	return b.call("_finish", st, _stone(), "mesh_%s" % id)


func _grave_heap(st: SurfaceTool) -> void:
	sk.rng.seed = 5151
	sk.call("heap", st, 1.45, 1.05, TOR.lerp(TOR_DARK, 0.15), TOR_DARK, {"size": 0.36})


func _hut_mesh(id: String, rx: float, rz: float) -> Mesh:
	## The booley hut of the road pack: a low battered ring of field stone under a deep
	## shaggy thatch, tied down with straw rope and weighted stones. Local +x is the door.
	sk.rng.seed = hash(id)
	var r: RandomNumberGenerator = sk.rng
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.0
	while y < 1.35:
		var tall := r.randf_range(0.17, 0.27)
		var a := r.randf() * 0.3
		var end := a + TAU
		while a < end:
			var w := r.randf_range(0.34, 0.8)
			var at := Vector3(cos(a) * rx, y + tall * 0.5, sin(a) * rz)
			var step := w / Vector2(sin(a) * rx, cos(a) * rz).length()
			a += step
			if absf(wrapf(a - step * 0.5, -PI, PI)) < 0.27 and y < 1.0:
				continue  # the door
			var batter := 1.05 - y * 0.05
			sk.call(
				"stone",
				st,
				Transform3D(
					Basis(Vector3.UP, atan2(cos(a) * rz, -sin(a) * rx) - PI * 0.5),
					at * Vector3(batter, 1, batter)
				),
				Vector3(0.42, tall * 0.86, w * 0.84),
				TOR.lerp(TOR_DARK, r.randf() * 0.75),
				{"level": 1, "block": true, "cuts": 2, "edge": 15.0}
			)
		y += tall * 0.93
	for s in [-1.0, 1.0]:
		var jamb := Transform3D(Basis(), Vector3(rx + 0.05, 0.5, s * 0.62))
		sk.call("walling", st, jamb, Vector3(0.5, 1.05, 0.26), TOR_DARK)
	sk.call(
		"walling",
		st,
		Transform3D(Basis(), Vector3(rx + 0.08, 1.12, 0)),
		Vector3(0.62, 0.24, 1.85),
		TOR,
		0.5
	)
	_box(st, Transform3D(Basis(), Vector3(rx - 0.45, 0.5, 0)), Vector3(0.1, 1.0, 1.0), CHAR)
	# Stones hung round the eave, one at each rope's end.
	var roof := func(a: float, t: float) -> Vector3:
		var sag: float = 0.07 * b.noise2.get_noise_2d(cos(a) * 60.0, sin(a) * 60.0 + t * 40.0)
		var wide := pow(clampf(1.0 - t, 0.0, 1.3), 0.86)
		return Vector3(
			cos(a) * (rx * 1.17 - 1.5) * wide + cos(a) * 1.5 * minf(wide * 2.0, 1.0),
			1.22 + 1.75 * t - 0.25 * t * t + sag,
			sin(a) * rz * 1.2 * wide
		)
	var ropes := SurfaceTool.new()
	ropes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(10):
		var a := TAU * (k + 0.5) / 10.0
		var pts := []
		var rad := []
		for j in range(8):
			var t := j / 7.0
			pts.append((roof.call(a, t * 0.97) as Vector3) + Vector3(cos(a), 1.6, sin(a)) * 0.09)
			rad.append(0.022)
		b.call("_tube", ropes, pts, rad, Color(0.42, 0.34, 0.2), Color(0.42, 0.34, 0.2), 4)
		var low: Vector3 = roof.call(a, -0.02)
		if absf(wrapf(a, -PI, PI)) < 0.6:
			continue  # not over the door
		var hung := low + Vector3(cos(a) * 0.1, -0.2, sin(a) * 0.1)
		sk.call(
			"stone",
			st,
			Transform3D(Basis(Vector3.UP, a), hung),
			Vector3(0.13, 0.15, 0.13),
			TOR,
			{"level": 1}
		)
	# Scraws laid along the ridge, grass side up, snow lying on them.
	for k in range(9):
		var along := lerpf(-1.55, 1.55, k / 8.0)
		sk.call(
			"stone",
			st,
			Transform3D(
				(
					Basis(Vector3.UP, r.randf_range(-0.2, 0.2))
					* Basis(Vector3.BACK, r.randfn() * 0.06)
				),
				Vector3(along, 2.72, r.randf_range(-0.05, 0.05))
			),
			Vector3(0.46, 0.12, 0.36),
			SOD.lerp(SCRAW, r.randf_range(0.1, 0.6)),
			{"level": 1, "rough": 0.12, "snow": 0.7 if k in [2, 3, 6, 7] else 0.3}
		)
	# The thatch's underside and body: a dark shell the straw lies on.
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(28):
		for j in range(7):
			var a0 := TAU * i / 28.0
			var a1 := TAU * (i + 1) / 28.0
			var q := [
				roof.call(a0, j / 7.0),
				roof.call(a1, j / 7.0),
				roof.call(a1, (j + 1) / 7.0),
				roof.call(a0, (j + 1) / 7.0)
			]
			shell.set_color(Color(0.17, 0.135, 0.09))
			for v in [0, 1, 2, 0, 2, 3]:
				shell.add_vertex(q[v])
	shell.index()
	shell.generate_normals()
	var mesh: ArrayMesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var dull: StandardMaterial3D = b.mat("mtn_thatch", Color.WHITE, 0.95)
	dull.cull_mode = BaseMaterial3D.CULL_DISABLED
	shell.commit(mesh)
	mesh.surface_set_material(1, dull)
	ropes.index()
	ropes.generate_normals()
	ropes.commit(mesh)
	mesh.surface_set_material(2, dull)
	var straw := SurfaceTool.new()
	straw.begin(Mesh.PRIMITIVE_TRIANGLES)
	sk.call(
		"thatch",
		straw,
		roof,
		5200,
		{
			"old": Color(0.2, 0.145, 0.085),
			"straw": Color(0.43, 0.31, 0.155),
			"moss": Color(0.21, 0.22, 0.1)
		}
	)
	return _keep(straw, dull, "mesh_%s" % id, mesh)


func _toll_courses(st: SurfaceTool, origin: Vector3, gx: float, gy: float) -> void:
	## Drystone that climbs the slope as a mason builds it: level courses that step up
	## with the ground, under a rough cope of stones set on edge. It gives out where the
	## ground is a cliff.
	const COURSE := 0.225
	sk.rng.seed = 6060
	var r: RandomNumberGenerator = sk.rng
	var foot := func(x: float) -> float:
		return float(b.h_at(x, gy + sin((x - gx) * 0.07) * 1.2)) - origin.y
	var low := INF
	var high := -INF
	for i in range(-44, 51):
		low = minf(low, foot.call(gx + i))
		high = maxf(high, foot.call(gx + i))
	for c in range(floori(low / COURSE) - 1, ceili((high + 1.6) / COURSE)):
		var x := gx - 44.0 + r.randf() * 0.4
		while x < gx + 50.0:
			var w := r.randf_range(0.36, 0.8)
			var mid := x + w * 0.5
			x += w * 0.97
			var ground: float = foot.call(mid)
			var rise := float(foot.call(mid + 0.6) - foot.call(mid - 0.6)) / 1.2
			if absf(mid - gx) < 2.35 + w * 0.5 or absf(rise) > 1.7:
				continue
			var y := c * COURSE - ground
			var tumble: float = 0.66 + 0.34 * (b.noise.get_noise_2d(mid * 3.0, 9.0) * 0.5 + 0.5)
			var top := 1.55 * tumble
			if y > top or y < -0.35 - absf(rise) * w:
				continue
			var yy := gy + sin((mid - gx) * 0.07) * 1.2
			var at := w3(mid, yy, c * COURSE + origin.y) - origin
			var turn := Basis(Vector3.UP, r.randf_range(-0.07, 0.07))
			turn = turn * Basis(Vector3.BACK, r.randf_range(-0.03, 0.03))
			var col := TOR.lerp(TOR_DARK, r.randf() * 0.75)
			var deep := 0.76 - clampf(y, 0.0, 1.6) * 0.17
			sk.call("walling", st, Transform3D(turn, at), Vector3(w, 0.25, deep), col, 0.0)
			if y + COURSE > top:
				for k in range(maxi(1, int(w / 0.24))):
					var u := (k + 0.5) * 0.24 - w * 0.5
					var tall := r.randf_range(0.24, 0.38)
					var tip := turn * Basis(Vector3.BACK, r.randf_range(-0.25, 0.25))
					var cap := Transform3D(tip, at + turn * Vector3(u, 0.1 + tall * 0.4, 0))
					sk.call("walling", st, cap, Vector3(0.21, tall, 0.5), col, 0.8)


func _toll_post(st: SurfaceTool, at: Vector3) -> void:
	## A gate post of roughly squared blocks, no two courses alike, with a flat capstone.
	var r: RandomNumberGenerator = sk.rng
	var y := -0.2
	while y < 1.85:
		var tall := r.randf_range(0.2, 0.36)
		var turn := Basis(Vector3.UP, r.randf_range(-0.13, 0.13))
		var size := Vector3(r.randf_range(0.66, 0.8), tall + 0.02, r.randf_range(0.76, 0.92))
		var slip := Vector3(r.randf_range(-0.04, 0.04), y + tall * 0.5, r.randf_range(-0.04, 0.04))
		var col := TOR.lerp(TOR_DARK, r.randf() * 0.7)
		sk.call("walling", st, Transform3D(turn, at + slip), size, col, 0.0)
		y += tall
	var lid := Transform3D(Basis(Vector3.UP, 0.1), at + Vector3(0, y + 0.08, 0))
	sk.call("walling", st, lid, Vector3(0.95, 0.18, 1.08), TOR, 0.8)
