extends RefCounted
## Act 2 mountain dresser for build_zone.gd (World & Levels tool, not shipped).
##
## The Slieve Morne layout names this script as its "dresser". It owns the
## mountain's ground colour (straw moor grass, purple-brown heather, black peat,
## snow in the hollows and lanes, pink-grey granite on the shoulders, the rutted
## drove road), moor plants and chest-high purple moor-grass beds, winter trees
## (wind-bent hawthorn, rowan, birch, Scots pine), peat hags, erratics and every
## landmark: the booley hut, the gallowglass grave cairn, the turf cutting, the
## cold beacon tower, the watch hut, the toll wall and the dead pony; and the
## snow shower, peat smoke and low mist. The shared builder keeps terrain,
## collision, navigation, pools, lights and markers.
##
## References: the Slieve Morne concept packs in docs/art/inspiration/
## (2026-12-20-act2-slieve-morne-the-gap, 2026-12-21-act2-slieve-morne-cold-beacon)
## and docs/art/inspiration/reference/act2-slieve-morne.md (Moyry Castle, Mourne
## cols and peat hags, booleying, turf cutting). Original work.

const CHUNK := 40
## Side of the square patches plants and stones are drawn in, metres: small where a
## whole patch is heavy, because it is drawn whole if any of it is in view.
const HEAVY_CHUNK := 8.0
const MIDDLE_CHUNK := 20.0
## Half the game camera's frame in metres, with a margin for its lag and for shade.
const FRAME_HALF := Vector2(17.5, 11.0)
const KIT := preload("res://tools/world/levels/mountain_kit.gd")

const STRAW := Color(0.37, 0.28, 0.14)
const STRAW_PALE := Color(0.47, 0.38, 0.21)
const HEATHER := Color(0.19, 0.13, 0.12)
const LING_SHADE := Color(0.13, 0.075, 0.08)
const BRACKEN := Color(0.4, 0.2, 0.09)
const PEAT := Color(0.08, 0.065, 0.055)
const MUD := Color(0.15, 0.115, 0.085)
## Granite grit trodden dry on the crown of the road, between the ruts.
const CROWN := Color(0.45, 0.375, 0.265)
## The dry grit of the desire line that feet cut across the bends ("walked").
const FOOT_GRIT := Color(0.4, 0.335, 0.24)
const SNOW := Color(0.8, 0.82, 0.86)
const SNOW_SHADE := Color(0.6, 0.64, 0.72)
const GRANITE := Color(0.42, 0.37, 0.36)
const GRANITE_DARK := Color(0.25, 0.23, 0.23)
const LICHEN := Color(0.5, 0.5, 0.36)
const ASH_WOOD := Color(0.42, 0.34, 0.24)
const DARK_WOOD := Color(0.17, 0.13, 0.1)
const CHAR := Color(0.06, 0.05, 0.05)
const IRON := Color(0.16, 0.15, 0.15)
const STEEL := Color(0.45, 0.46, 0.48)
const MADDER := Color(0.33, 0.13, 0.11)
const SOD := Color(0.16, 0.12, 0.09)
const SCRAW := Color(0.33, 0.28, 0.17)
const WICKER := Color(0.36, 0.27, 0.16)

var b: Object
var kit: RefCounted
var rng := RandomNumberGenerator.new()
## World-space spots on top of the peat hags, filled by _build_hags for planting.
var hag_crowns: Array[Vector3] = []
var plant_meshes := {}
var _seen := PackedVector2Array()  # lowest and highest height in frame, per 2 m cell
var _seen_w := 0
var _foot := PackedFloat32Array()  # metres to the walked line, per cell


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


# --- ground -------------------------------------------------------------------


## Metres from a spot to the line the hero really walks (layout key "walked"): the
## shortest way cuts every corner and hugs the walls, where the middle of the road says
## nothing. 99 where the layout has no such line.
func _off_walked(x: float, y: float) -> float:
	if _foot.is_empty():
		_foot.resize(b.sd_walk.size())
		_foot.fill(99.0)
		var line: Array = b.z.get("walked", [])
		for k in range(line.size() - 1):
			var p := Vector2(line[k][0], line[k][1])
			var q := Vector2(line[k + 1][0], line[k + 1][1])
			var lo := p.min(q).floor() - Vector2(5, 5)
			var hi := p.max(q).ceil() + Vector2(5, 5)
			for j in range(maxi(int(lo.y), b.by0), mini(int(hi.y), b.by1) + 1):
				for i in range(maxi(int(lo.x), b.bx0), mini(int(hi.x), b.bx1) + 1):
					var off: float = b.seg_closest(Vector2(i, j), p, q).x
					_foot[b.idx(i, j)] = minf(_foot[b.idx(i, j)], off)
	return b.lerp_field(_foot, x, y)


## 1 on the layout's "worn_spots" [x, y, radius], where he would still be hard to find:
## feet turn there, and have worn the ground finest and palest.
func _worn_spot(x: float, y: float) -> float:
	var most := 0.0
	for q: Array in b.z.get("worn_spots", []):
		var off := Vector2(x - float(q[0]), y - float(q[1])).length()
		most = maxf(most, 1.0 - smoothstep(float(q[2]) * 0.5, float(q[2]), off))
	return most


func _slope(x: int, y: int) -> float:
	var hx: float = b.h_at(x + 1, y) - b.h_at(x - 1, y)
	var hy: float = b.h_at(x, y + 1) - b.h_at(x, y - 1)
	return Vector2(hx, hy).length() * 0.5


func _in_clearing(name: String, x: float, y: float, scale := 1.0) -> float:
	## Ellipse distance (1 at the rim) to a named clearing, 9 if absent.
	for cl in b.z["clearings"]:
		if cl["name"] == name:
			var c := Vector2(cl["center"][0], cl["center"][1])
			var r := Vector2(cl["radii"][0], cl["radii"][1]) * scale
			return Vector2((x - c.x) / r.x, (y - c.y) / r.y).length()
	return 9.0


func _hag_dist(x: float, y: float) -> float:
	var best := 1e9
	for hg in b.z.get("hags", []):
		var dt: Vector2 = b.seg_closest(Vector2(x, y), Vector2(hg[0], hg[1]), Vector2(hg[2], hg[3]))
		best = minf(best, dt.x - float(hg[4]))
	return best


func _snowiness(x: float, y: float, h: float, s: float) -> float:
	## Snow lies with height, in hollows and lanes between hags, and on the
	## shoulders; the valley floor keeps only small patches (concept packs: snow
	## in gullies and on the shoulders while the bog stays straw and brown).
	var n1: float = b.noise.get_noise_2d(x * 1.7 + 11.0, y * 1.7) * 0.5 + 0.5
	var n2: float = b.noise2.get_noise_2d(x * 0.6, y * 0.6 + 30.0) * 0.5 + 0.5
	var high := smoothstep(5.0, 16.0, h)
	var sn := high * (0.35 + 0.65 * n1)
	if s > 0.0:
		# Off the floor: more snow the higher the shoulder.
		sn = maxf(sn, smoothstep(9.0, 22.0, h) * (0.55 + 0.45 * n2))
	else:
		# Snow lanes: the gullies between hags hold drifts.
		# Drifts lie in the lee of each hag, on its north-east side (wind from the SW).
		var lee := _hag_dist(x - 1.6, y - 1.6)
		if lee < 3.5 and _hag_dist(x, y) > 0.3:
			sn = maxf(sn, (1.0 - smoothstep(0.2, 3.2, lee)) * (0.5 + 0.5 * n1))
		# Small lying patches anywhere, more on the col.
		sn = maxf(sn, smoothstep(0.72, 0.86, n1 * 0.7 + n2 * 0.3) * (0.5 + high))
	# Trodden road stays mud.
	sn *= 1.0 - float(b.field_at(b.road, x, y)) * 0.85
	return clampf(sn, 0.0, 1.0)


func terrain_color(builder: Object, x: int, y: int) -> Color:
	b = builder
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var pv: float = b.sd_pool[i]
	var h: float = b.height[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var n3: float = b.noise.get_noise_2d(x * 0.5 - 70.0, y * 0.5) * 0.5 + 0.5
	# Moor: straw grass broken by heather patches and red-brown dead bracken.
	var c := STRAW.lerp(STRAW_PALE, n1 * 0.6)
	c = c.lerp(HEATHER, smoothstep(0.45, 0.75, n3) * 0.85)
	c = c.lerp(BRACKEN, smoothstep(0.7, 0.9, n2) * 0.5 * (1.0 - smoothstep(6.0, 12.0, h)))
	var wet := 0.12
	if s > 0.0:
		# The banks take the colour of what grows on them (same noise as _build_plants),
		# so a gap between tussocks shows more of the same and not bare brown earth.
		var ling := smoothstep(0.44, 0.58, n3)
		var under := (STRAW * 0.62).lerp(LING_SHADE, ling)
		c = c.lerp(under, smoothstep(0.3, 2.0, s) * (0.65 + n2 * 0.25))
	# The drove road: two muddy ruts with a grass crown, puddles in the ruts.
	var rd: float = b.road[i]
	if rd > 0.0:
		var rut := 1.0 - smoothstep(0.08, 0.2, absf(rd - 0.55))
		c = c.lerp(MUD, smoothstep(0.0, 0.45, rd) * 0.62 + rut * 0.3)
		c = c.lerp(MUD * 0.6, rut * smoothstep(0.55, 0.8, n2) * 0.6)
		c = c.lerp(CROWN, smoothstep(0.6, 0.95, rd) * (1.0 - rut) * (0.45 + 0.25 * n1))
		wet = maxf(wet, rut * (0.35 + 0.55 * n2))
	var feet := 1.0 - smoothstep(0.7, 2.0, _off_walked(x, y))
	c = c.lerp(FOOT_GRIT * (0.94 + 0.12 * n1), feet * 0.65)
	wet *= 1.0 - 0.85 * feet
	# Peat pools and the turf cut: black wet peat.
	if pv < 2.0:
		var t := smoothstep(2.0, -0.2, pv)
		c = c.lerp(PEAT, t)
		wet = maxf(wet, t)
	var tc := _in_clearing("turf_cutting", x, y)
	if tc < 1.25:
		# Cut-over: bared black peat with scraw strips, dry and brown where the
		# cutters (and the hero) walk.
		var bared := (1.0 - smoothstep(0.7, 1.25, tc)) * 0.7
		bared *= 1.0 - 0.5 * smoothstep(-0.8, -3.0, s)
		c = c.lerp(PEAT.lerp(SOD, n1), bared)
	# Peat hags: black faces under a heather cap (the meshes add the faces).
	var hd := _hag_dist(x, y)
	if hd < 0.6:
		c = c.lerp(PEAT, 0.6)
	# Granite shoulders: rock shows on steep faces and high up.
	var slope := _slope(x, y)
	var rock := smoothstep(0.5, 1.0, slope) * smoothstep(3.0, 8.0, h)
	rock = maxf(rock, smoothstep(14.0, 26.0, h) * smoothstep(0.55, 0.8, n2))
	c = c.lerp(GRANITE_DARK.lerp(GRANITE, n1), rock * 0.9)
	# Snow on top of everything except steep rock and the road.
	var sn := _snowiness(x, y, h, s) * (1.0 - smoothstep(0.7, 1.3, slope))
	c = c.lerp(SNOW_SHADE.lerp(SNOW, n2), sn)
	wet *= 1.0 - sn
	wet *= 1.0 - smoothstep(0.35, 0.9, slope) * 0.8
	c.a = clampf(wet, 0.0, 1.0)
	return c


func terrain_shader() -> Shader:
	return load("res://assets/shaders/world/mountain_terrain.gdshader") as Shader


func water_shader() -> Shader:
	return load("res://assets/shaders/world/moor_water.gdshader") as Shader


func terrain_uv2(_builder: Object, _x: int, _y: int) -> Vector2:
	return Vector2.ZERO


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# Late winter afternoon in a snow shower (cold-beacon pack): low cloud on the
	# shoulders, cold blue-grey light, a weak low sun from the south-west.
	sky.sky_top_color = Color(0.22, 0.25, 0.3)
	sky.sky_horizon_color = Color(0.55, 0.57, 0.6)
	sky.ground_horizon_color = Color(0.36, 0.37, 0.4)
	sky.ground_bottom_color = Color(0.12, 0.12, 0.14)
	env.ambient_light_color = Color(0.6, 0.63, 0.7)
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 0.7
	env.tonemap_exposure = 0.95
	env.fog_light_color = Color(0.58, 0.6, 0.65)
	env.fog_density = 0.0008
	env.fog_height = -2.0
	env.fog_height_density = 0.02
	env.volumetric_fog_density = 0.002
	env.volumetric_fog_albedo = Color(0.78, 0.8, 0.85)
	env.volumetric_fog_emission = Color(0.035, 0.04, 0.05)
	env.volumetric_fog_ambient_inject = 0.6
	env.adjustment_saturation = 0.86
	env.adjustment_contrast = 1.16
	sun.rotation_degrees = Vector3(-42.0, -135.0, 0.0)
	sun.light_color = Color(0.92, 0.88, 0.82)
	sun.light_energy = 0.6
	sun.shadow_opacity = 0.65
	sun.shadow_blur = 1.3
	sun.light_specular = 0.2
	# One shadow split: the fixed orthographic camera sees one depth band. The ground
	# at the top of the frame is 53 m from it: shade no further.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 57.0
	sun.directional_shadow_fade_start = 0.95


# --- build ----------------------------------------------------------------------


func build(builder: Object) -> void:
	b = builder
	kit = KIT.new(b)
	rng.seed = int(b.z["seed"]) + 500
	var fol: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_build_hags(props)
	_build_plants(fol)
	_build_trees(fol)
	_build_rocks(fol)
	_build_erratics(props)
	for lm in b.z["landmarks"]:
		_build_landmark(props, lm)
	b.call("_build_waypoint_stone", props)
	_build_slow_ground()
	_calm_water()


func _calm_water() -> void:
	## Turf pools: black peat water under a grey snow sky, hardly moving.
	for mi in b.zroot.get_node("Water").get_children():
		var m := (mi as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		m.set_shader_parameter("ripple_strength", 0.1)
		m.set_shader_parameter("sheen_strength", 0.36)
		b.save_res(m, "water_material")


func _stone() -> Material:
	if not b.mats.has("mtn_stone"):
		var m := ShaderMaterial.new()
		m.resource_name = "mtn_stone"
		m.shader = load("res://assets/shaders/world/granite.gdshader") as Shader
		b.mats["mtn_stone"] = m
	return b.mats["mtn_stone"]


func _wet_peat() -> Material:
	var m: StandardMaterial3D = b.mat("mtn_peat", Color.WHITE, 0.62)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _wood() -> Material:
	var m: StandardMaterial3D = b.mat("mtn_wood", Color.WHITE, 0.85)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _metal() -> Material:
	var m: StandardMaterial3D = b.mat("mtn_metal", Color.WHITE, 0.5)
	m.metallic = 0.6
	return m


func _cloth() -> Material:
	var m: StandardMaterial3D = b.mat("mtn_cloth", Color.WHITE, 0.95)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _xf(x: float, y: float, yaw_deg: float, sink := 0.0) -> Transform3D:
	## Plan yaw: 0 points the local +x axis north, 90 east.
	var basis := Basis(Vector3.UP, deg_to_rad(90.0 - yaw_deg))
	return Transform3D(basis, w3(x, y, float(b.h_at(x, y)) - sink))


func _yaw_to(x: float, y: float, tx: float, ty: float) -> float:
	## Plan yaw (degrees, 0 = north, 90 = east) from (x, y) toward (tx, ty).
	return rad_to_deg(atan2(tx - x, ty - y))


func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, snow := 0.0) -> void:
	## A box; its top face goes to snow by `snow` (0..1).
	var h := size * 0.5
	var c := [
		Vector3(-h.x, -h.y, -h.z),
		Vector3(h.x, -h.y, -h.z),
		Vector3(h.x, h.y, -h.z),
		Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z),
		Vector3(h.x, -h.y, h.z),
		Vector3(h.x, h.y, h.z),
		Vector3(-h.x, h.y, h.z)
	]
	var faces := [
		[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]
	]
	var shades := [0.85, 0.9, 0.8, 0.95, 1.1, 0.6]
	for fi in range(6):
		var f: Array = faces[fi]
		var fc: Color = col * Color(shades[fi], shades[fi], shades[fi])
		if fi == 4 and snow > 0.0:
			fc = fc.lerp(SNOW, snow)
		st.set_color(fc)
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(xf * (c[f[k]] as Vector3))


func _stone_blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, snow: float) -> void:
	## An angular granite stone (low subdivision, strong jitter) with a snow cap.
	b.call("_blob", st, c, r, col, 0.35, 0)
	if snow > 0.0:
		b.call(
			"_blob",
			st,
			c + Vector3(0, r.y * 0.7, 0),
			Vector3(r.x * 0.6, r.y * 0.22, r.z * 0.6),
			SNOW_SHADE.lerp(SNOW, 0.4).lerp(col, 1.0 - snow),
			0.25,
			0
		)


func _near_landmark(x: float, y: float, r: float) -> bool:
	for lm in b.z["landmarks"]:
		if lm.has("block"):
			var d := Vector2(x, y).distance_to(Vector2(lm["pos"][0], lm["pos"][1]))
			if d < r + float(lm["block"]) + 0.6:
				return true
	return false


func chunk_size(mesh: Mesh, count: int) -> float:
	## build_zone's _scatter asks: patches sized by what a square of 40 m would draw.
	var corners := 0
	for i in range(mesh.get_surface_count()):
		var made := mesh.surface_get_arrays(i)
		var ids: Variant = made[Mesh.ARRAY_INDEX]
		corners += (made[Mesh.ARRAY_VERTEX] if ids == null else ids).size()
	if corners > 1500 or (corners > 400 and count > 900):
		return HEAVY_CHUNK
	return MIDDLE_CHUNK if corners > 400 else float(CHUNK)


func _in_frame(x: float, y: float, foot: float, top: float) -> bool:
	## True if anything from `foot` to `top` (heights) at (x, y) is on screen while the
	## hero stands anywhere on the floor. What never is, is not planted.
	if _seen.is_empty():
		_find_frame()
	var i := int((x - b.bx0) / 2.0) + int((y - b.by0) / 2.0) * _seen_w
	return i >= 0 and i < _seen.size() and foot < _seen[i].y and top > _seen[i].x


func _find_frame() -> void:
	var spots := PackedVector3Array()
	for y in range(b.by0, b.by1, 3):
		for x in range(b.bx0, b.bx1, 3):
			if b.is_floor(x, y):
				# Along the screen, into the screen, up.
				spots.append(Vector3((x + y) * 0.7071, (y - x) * 0.7071, b.h_at(x, y)))
	_seen_w = int((b.bx1 - b.bx0) / 2.0) + 1
	for y in range(b.by0, b.by1 + 1, 2):
		for x in range(b.bx0, b.bx1 + 1, 2):
			var across := (x + y) * 0.7071
			var away := (y - x) * 0.7071
			var low := INF
			var high := -INF
			for q in spots:
				if absf(across - q.x) > FRAME_HALF.x or absf(away - q.y) > 40.0:
					continue
				# Height on screen = away * sin(pitch) + up * cos(pitch).
				var mid := q.z - (away - q.y) * 0.7071
				low = minf(low, mid - FRAME_HALF.y * 1.2247)
				high = maxf(high, mid + FRAME_HALF.y * 1.2247)
			_seen.append(Vector2(low, high))


func _hides_floor(x: float, y: float, top: float) -> bool:
	## True if something `top` m tall standing at (x, y) would hide walkable floor
	## from the fixed camera (which looks north-west from the south-east). Looks up
	## to 90 m and counts the ground's rise above that floor, so trees on a high
	## shoulder are judged by their real height over the fight.
	var g: float = b.h_at(x, y)
	var d := 1.0
	while d < 90.0:
		var px := x - d * 0.7071
		var py := y + d * 0.7071
		if float(b.field_at(b.sd_walk, px, py)) <= 1.0:
			var over := g + top - float(b.h_at(px, py))
			if over > (d - 2.5) * 0.62:
				return true
		d += 1.0
	return false


# --- plants -------------------------------------------------------------------


func _plant_meshes() -> Dictionary:
	## Wide patches of real blades (mountain_kit.gd `tuft`), so a few thousand
	## instances cover the moor. "low" is for the fighting floor: shin high.
	var straw := [Color(0.5, 0.39, 0.2), Color(0.57, 0.46, 0.26), Color(0.38, 0.28, 0.14)]
	var pale := [Color(0.55, 0.43, 0.27), Color(0.45, 0.32, 0.25), Color(0.6, 0.5, 0.32)]
	var ling := [Color(0.17, 0.1, 0.11), Color(0.15, 0.1, 0.075), Color(0.22, 0.13, 0.13)]
	var rushes := [Color(0.33, 0.34, 0.16), Color(0.42, 0.36, 0.18), Color(0.25, 0.29, 0.14)]
	var fern := [Color(0.36, 0.18, 0.08), Color(0.28, 0.13, 0.06), Color(0.4, 0.24, 0.11)]
	var root := Color(0.13, 0.09, 0.05)
	return {
		"low":
		kit.call(
			"tuft",
			"mtn_low_grass",
			root.lerp(STRAW, 0.45),
			straw,
			{"clumps": 5, "blades": 13, "patch": 0.65, "tall": 0.26, "arch": 1.1, "seed": 50}
		),
		"moor":
		kit.call(
			"tuft",
			"mtn_moorgrass",
			root,
			straw,
			{
				"clumps": 5,
				"blades": 24,
				"patch": 0.75,
				"tall": 0.62,
				"arch": 1.0,
				"width": 0.024,
				"seed": 51
			}
		),
		"tall":
		kit.call(
			"tuft",
			"mtn_purple_moorgrass",
			Color(0.16, 0.09, 0.08),
			pale,
			{
				"clumps": 3,
				"blades": 26,
				"patch": 0.5,
				"tall": 1.35,
				"arch": 0.5,
				"seed": 52,
				"sway": 0.12,
				"drift": 0.12
			}
		),
		"rush":
		kit.call(
			"tuft",
			"mtn_rush",
			Color(0.1, 0.11, 0.05),
			rushes,
			{"clumps": 2, "blades": 26, "patch": 0.3, "tall": 0.95, "arch": 0.35, "seed": 53}
		),
		"bracken":
		kit.call(
			"tuft",
			"mtn_bracken",
			Color(0.16, 0.07, 0.03),
			fern,
			{
				"clumps": 3,
				"blades": 18,
				"patch": 0.5,
				"tall": 0.6,
				"arch": 1.4,
				"width": 0.045,
				"seed": 54,
				"drift": 0.2
			}
		),
		"heather":
		kit.call(
			"tuft",
			"mtn_heather",
			Color(0.07, 0.045, 0.04),
			ling,
			{
				"clumps": 7,
				"blades": 18,
				"patch": 0.6,
				"tall": 0.42,
				"arch": 0.45,
				"width": 0.033,
				"seed": 81,
				"sway": 0.05,
				"drift": 0.0
			}
		),
		"cotton":
		kit.call(
			"tuft",
			"mtn_bog_cotton",
			Color(0.2, 0.17, 0.08),
			[Color(0.85, 0.84, 0.78)],
			{
				"clumps": 3,
				"blades": 6,
				"patch": 0.6,
				"tall": 0.5,
				"arch": 0.5,
				"width": 0.02,
				"seed": 82,
				"drift": 0.0
			}
		),
	}


func _build_plants(holder: Node) -> void:
	var meshes := _plant_meshes()
	plant_meshes = meshes
	var lists := {}
	for k in meshes:
		lists[k] = []
	rng.seed = int(b.z["seed"]) + 610
	var tg: Array = b.z.get("tall_grass", [])
	for k in range(150000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var s: float = b.lerp_field(b.sd_walk, x, y)
		var pv: float = b.field_at(b.sd_pool, x, y)
		# Past 16 m from the walk the camera only sees the far shoulders: thin out.
		if pv < 0.3 or s > 26.0 or (s > 16.0 and rng.randf() < 0.6):
			continue
		var h: float = b.h_at(x, y)
		var sn := _snowiness(x, y, h, s)
		var yaw := rng.randf() * TAU
		var in_tall := false
		for t in tg:
			if Vector2(x, y).distance_to(Vector2(t[0], t[1])) < float(t[2]):
				in_tall = true
		if in_tall or (sn > 0.6 and rng.randf() < 0.85):
			continue  # deep snow: only a few tips show through
		if pv < 2.2:
			if rng.randf() < 0.55 and s > -14.0:
				_plant(lists["rush"], x, y, rng.randf_range(0.7, 1.15), yaw)
			continue
		var rd: float = b.lerp_field(b.road, x, y)
		if _slope(roundi(x), roundi(y)) > lerpf(2.2, 0.95, smoothstep(5.0, 9.0, h)):
			continue  # bare rock face
		var hn: float = b.noise.get_noise_2d(x * 0.5 - 70.0, y * 0.5) * 0.5 + 0.5
		if s > 0.4:
			var r := rng.randf()
			if r < smoothstep(0.42, 0.62, hn) * 0.75 and sn < 0.35:
				_plant(lists["heather"], x, y, rng.randf_range(0.8, 1.3), yaw)
			elif r < 0.09 and h < 9.0:
				_plant(lists["bracken"], x, y, rng.randf_range(0.8, 1.2), yaw)
			elif r < 0.8:
				_plant(lists["moor"], x, y, rng.randf_range(0.75, 1.25), yaw)
			continue
		if rd > 0.3 or _near_landmark(x, y, 0.3) or _hag_dist(x, y) < 0.2:
			continue
		if _off_walked(x, y) < 1.1:
			continue  # trodden out
		if s > -2.2:
			# The verge: knee-high tussocks break the floor's edge into the banks.
			if rng.randf() < 0.75:
				_plant(lists["moor"], x, y, rng.randf_range(0.5, 0.85), yaw)
		elif rng.randf() < 0.3 + 0.55 * smoothstep(0.4, 0.65, 1.0 - hn):
			# The fighting floor: shin-high sward that never hides a mob, in
			# patches, with bog cotton in the damp hollows.
			_plant(lists["low"], x, y, rng.randf_range(0.7, 1.15), yaw)
			if rng.randf() < 0.05 and h < 6.0:
				_plant(lists["cotton"], x, y, rng.randf_range(0.7, 1.0), yaw)
	# A second pass thickens the banks beside the walk, where the camera looks.
	for k in range(70000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var s: float = b.lerp_field(b.sd_walk, x, y)
		if s < 0.4 or s > 9.0 or float(b.field_at(b.sd_pool, x, y)) < 0.5:
			continue
		var h: float = b.h_at(x, y)
		var steep := _slope(roundi(x), roundi(y)) > lerpf(2.2, 0.95, smoothstep(5.0, 9.0, h))
		if steep or _snowiness(x, y, h, s) > 0.5:
			continue
		var hn: float = b.noise.get_noise_2d(x * 0.5 - 70.0, y * 0.5) * 0.5 + 0.5
		var kind := "heather" if hn > 0.54 else "moor"
		_plant(lists[kind], x, y, rng.randf_range(0.8, 1.2), rng.randf() * TAU)
	for t in tg:
		var area := PI * float(t[2]) * float(t[2])
		for k in range(int(area * 2.0)):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * float(t[2])
			var x: float = t[0] + cos(a) * r
			var y: float = t[1] + sin(a) * r
			if (
				float(b.lerp_field(b.sd_walk, x, y)) > 1.0
				or float(b.lerp_field(b.road, x, y)) > 0.55
				or _near_landmark(x, y, 0.5)
				or _hag_dist(x, y) < 0.3
			):
				continue
			# Ragged bed edges: shorter tufts toward the rim.
			var edge := 1.0 - smoothstep(0.6, 1.0, r / float(t[2])) * 0.45
			_plant(lists["tall"], x, y, rng.randf_range(0.75, 1.1) * edge, rng.randf() * TAU)
	for p in hag_crowns:
		# Heather and moor grass spill over the top of every hag.
		var kind := "heather" if rng.randf() < 0.55 else "low"
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3.ONE * rng.randf_range(0.6, 0.95)
		)
		lists[kind].append(Transform3D(basis, p))
	var report := []
	for k in meshes:
		b.call("_scatter", holder, "Plants_%s" % k.capitalize(), meshes[k], lists[k], false)
		report.append("%s %d" % [k, lists[k].size()])
	print("mountain plants: ", ", ".join(report))


func _plant(list: Array, x: float, y: float, s: float, yaw: float) -> void:
	var h: float = b.h_at(x, y)
	if _in_frame(x, y, h, h + 1.5):
		list.append(b.call("_ground_xf", x, y, s, yaw, 0.03))


# --- trees ----------------------------------------------------------------------


func _tree_mesh(kind: String, seed_i: int, tall: float) -> Array:
	## Winter trees as real branching geometry (cold-beacon pack, trees pass):
	## crowns flagged north-east, away from the south-west wind.
	b.rng.seed = seed_i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lv := SurfaceTool.new()
	lv.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flag := Vector3(0.7, 0, -0.7) * 0.12 * tall  # plan north-east = +x, -z
	var bark_a := Color(0.2, 0.18, 0.16)
	var bark_b := Color(0.3, 0.28, 0.26)
	var twig := Color(0.16, 0.12, 0.105)
	match kind:
		"birch":
			bark_a = Color(0.3, 0.28, 0.26)
			bark_b = Color(0.78, 0.76, 0.72)
			twig = Color(0.2, 0.12, 0.11)
		"rowan":
			bark_a = Color(0.26, 0.26, 0.25)
			bark_b = Color(0.45, 0.45, 0.43)
			twig = Color(0.18, 0.15, 0.14)
		"pine":
			bark_a = Color(0.22, 0.14, 0.1)
			bark_b = Color(0.42, 0.26, 0.17)
		"thorn":
			bark_a = Color(0.13, 0.12, 0.1)
			bark_b = Color(0.24, 0.22, 0.19)
			twig = Color(0.14, 0.11, 0.095)
	var stems := 3 if kind == "thorn" else 1
	for sk in range(stems):
		var lean: Vector3 = Vector3(b.rng.randf_range(-0.4, 0.4), 0, b.rng.randf_range(-0.4, 0.4))
		if kind == "thorn":
			lean += flag * 0.8
		var pts := []
		var rad := []
		var n := 6
		var r0 := (0.05 + 0.022 * tall) * (0.7 if stems > 1 else 1.0)
		for i in range(n):
			var t := float(i) / (n - 1)
			var wob := Vector3(b.rng.randf_range(-0.2, 0.2), 0, b.rng.randf_range(-0.2, 0.2))
			pts.append(Vector3(0, t * tall * 0.95, 0) + (lean + flag) * t * t + wob * t)
			rad.append(lerpf(r0, r0 * 0.25, t))
		b.call("_tube", st, pts, rad, bark_a, bark_b, 6)
		if kind == "pine":
			# Whorled branches carrying dense needle tufts, high on the trunk.
			for wi in range(5):
				var t2 := 0.45 + wi * 0.11
				var base: Vector3 = (pts[0] as Vector3).lerp(pts[n - 1], t2)
				var arms: int = b.rng.randi_range(3, 4)
				for a in range(arms):
					var ang: float = TAU * a / arms + b.rng.randf() * 0.8
					var reach := tall * lerpf(0.26, 0.1, (t2 - 0.45) / 0.5)
					var out := Vector3(cos(ang), 0.05, sin(ang)) * reach + flag * 0.3
					b.call(
						"_tube", st, [base, base + out], [r0 * 0.3, r0 * 0.12], bark_b, bark_b, 4
					)
					for nk in range(4):
						var at := base + out * lerpf(0.45, 1.0, nk / 3.0)
						kit.call("needles", lv, at, reach * 0.42)
			for nk in range(3):
				kit.call("needles", lv, pts[n - 1] + Vector3(0, 0.25 - nk * 0.4, 0), tall * 0.09)
			continue
		# Broadleaves in winter: bare limbs, then a wispy twig crown.
		var limbs: int = b.rng.randi_range(4, 6)
		for li in range(limbs):
			var ang: float = TAU * li / limbs + b.rng.randf_range(-0.4, 0.4)
			var start: Vector3 = pts[b.rng.randi_range(2, n - 2)]
			var up := 0.9 if kind in ["birch", "rowan"] else 0.45
			var reach: float = tall * b.rng.randf_range(0.22, 0.34)
			var e: Vector3 = (
				start + Vector3(cos(ang), up, sin(ang)).normalized() * reach + flag * 0.5
			)
			if kind == "birch":
				e.y -= reach * 0.25  # weeping tips
			var mid := start.lerp(e, 0.5) + Vector3(0, reach * 0.12, 0)
			b.call(
				"_tube", st, [start, mid, e], [r0 * 0.4, r0 * 0.22, r0 * 0.08], bark_b, bark_b, 4
			)
			for tw in range(3):
				kit.call("twigs", lv, start.lerp(mid, 0.6), e, reach, flag.normalized(), twig)
	var trunk: Mesh = b.call(
		"_finish", st, b.mat("mtn_bark", Color.WHITE, 0.9), "mesh_%s_%d" % [kind, seed_i]
	)
	var crown_mat: Material = b.mat("mtn_twigs", Color.WHITE, 0.9)
	(crown_mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var crown: Mesh = b.call("_finish", lv, crown_mat, "mesh_%s_%d_crown" % [kind, seed_i])
	return [trunk, crown]


func _kind_by_lens(kind: String, _x: float, _y: float, _foot: float, _tall: float) -> String:
	## A zone may plant another kind where a tall one would reach the camera itself.
	return kind


func _build_trees(holder: Node) -> void:
	var meshes := {
		"birch": [_tree_mesh("birch", 401, 8.5), _tree_mesh("birch", 402, 7.0)],
		"rowan": [_tree_mesh("rowan", 411, 6.0), _tree_mesh("rowan", 412, 5.0)],
		"pine":
		[
			_tree_mesh("pine", 421, 12.0),
			_tree_mesh("pine", 422, 9.5),
			_tree_mesh("pine", 423, 14.0)
		],
		"thorn": [_tree_mesh("thorn", 431, 3.2), _tree_mesh("thorn", 432, 2.6)],
	}
	var xs := {}
	for k in meshes:
		xs[k] = []
		for m in meshes[k]:
			xs[k].append([])
	var heights := {"birch": 8.5, "rowan": 6.0, "pine": 13.0, "thorn": 3.2}
	rng.seed = int(b.z["seed"]) + 700
	var step := 4.2
	var yy := float(b.by0) + 1.0
	while yy < b.by1 - 1:
		var xx := float(b.bx0) + 1.0
		while xx < b.bx1 - 1:
			var x := xx + rng.randf_range(-1.6, 1.6)
			var y := yy + rng.randf_range(-1.6, 1.6)
			xx += step
			var s: float = b.field_at(b.sd_walk, x, y)
			if s < 1.5 or s > 30.0 or float(b.field_at(b.sd_pool, x, y)) < 1.0:
				continue
			var h: float = b.h_at(x, y)
			# Woods: a birch grove at the shoulder's foot, pines on the shoulders and
			# behind the toll wall, thorn scrub along the col and the road banks.
			var grove := _in_clearing("birch_grove", x, y)
			var kind := ""
			var dens := 0.0
			if grove < 1.9:
				kind = "birch" if rng.randf() < 0.7 else "rowan"
				dens = 0.9
			elif s < 9.0 and h < 12.5:
				# The route's edge: a broken line of trees frames every fight. The
				# line-of-sight test below keeps them off the camera side.
				kind = ["birch", "rowan", "birch", "thorn", "pine"][rng.randi_range(0, 4)]
				dens = 0.5
			elif h > 13.0 and h < 30.0:
				kind = "pine"
				dens = 0.35
			elif y > 262.0 and h > 9.0:
				kind = "pine"
				dens = 0.55
			elif h < 6.0:
				kind = ["rowan", "birch", "thorn"][rng.randi_range(0, 2)]
				dens = 0.35
			else:
				kind = "thorn"
				dens = 0.3
			if rng.randf() > dens:
				continue
			var th: float = heights[kind]
			var hidden := false
			for off in [-4.0, 0.0, 4.0]:
				hidden = hidden or _hides_floor(x + off * 0.7071, y + off * 0.7071, th)
			if hidden:
				kind = "thorn"
				hidden = false
				for off in [-2.0, 0.0, 2.0]:
					hidden = hidden or _hides_floor(x + off * 0.7071, y + off * 0.7071, 3.2)
				if hidden:
					continue
			kind = _kind_by_lens(kind, x, y, h, th * 1.1)
			var arr: Array = meshes[kind]
			var vi := rng.randi_range(0, arr.size() - 1)
			var sc := rng.randf_range(0.85, 1.12)
			var t: Transform3D = b.call("_ground_xf", x, y, sc, rng.randf_range(-0.4, 0.4), 0.25)
			if _in_frame(x, y, h, h + th * 1.1):
				xs[kind][vi].append(t)
		yy += step
	# Trees standing on the floor (layout "standing_trees"), each with a trunk to
	# walk round.
	var trunks: Node = b.add(b.zroot, Node3D.new(), "StandingTrees")
	for q in b.z.get("standing_trees", []):
		var arr: Array = meshes[String(q[2])]
		var vi := rng.randi_range(0, arr.size() - 1)
		var yaw := rng.randf_range(-0.6, 0.6)
		xs[String(q[2])][vi].append(b.call("_ground_xf", q[0], q[1], 1.0, yaw, 0.15))
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = w3(q[0], q[1], float(b.h_at(q[0], q[1])))
		b.add(trunks, body, "Trunk_%d_%d" % [int(q[0]), int(q[1])])
		var cs := CollisionShape3D.new()
		cs.shape = b.call("_cyl", 0.3, 3.0)
		cs.position = Vector3(0, 1.5, 0)
		b.add(body, cs, "Shape")
	var total := 0
	var near := 0
	for k in meshes:
		for vi in range(meshes[k].size()):
			var pair: Array = meshes[k][vi]
			var nm: String = "%s%d" % [k.capitalize(), vi]
			b.call("_scatter", holder, nm, pair[0], xs[k][vi], k != "pine")
			# Crowns cast no shadow: off-screen pines threw flat dark blobs on the
			# fighting floor (QA on PR 142). Broadleaf trunks and limbs still do.
			b.call("_scatter", holder, nm + "Crown", pair[1], xs[k][vi], false)
			for t in xs[k][vi]:
				var o: Vector3 = (t as Transform3D).origin
				near += int(float(b.field_at(b.sd_walk, o.x, -o.z)) < 12.0)
			total += xs[k][vi].size()
	print("mountain trees: %d, within 12 m of the walk: %d" % [total, near])


func _build_rocks(holder: Node) -> void:
	## Granite boulders and tors over the shoulders and moraine banks (snow-capped).
	var boulders := []
	for k in range(3):
		boulders.append(_boulder_mesh(k))
	var xs := [[], [], []]
	rng.seed = int(b.z["seed"]) + 800
	for k in range(5200):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var s: float = b.field_at(b.sd_walk, x, y)
		if s < 1.6 or s > 28.0:
			continue
		var h: float = b.h_at(x, y)
		var p := 0.25 + smoothstep(4.0, 16.0, h) * 0.6
		if rng.randf() > p:
			continue
		var clear: float = b.call("_view_clearance", x, y)
		var sc := rng.randf_range(0.5, 1.6) * (1.0 + 0.5 * smoothstep(8.0, 24.0, h))
		if clear < 7.0:
			sc = minf(sc, 0.35 + clear * 0.08)
		if _hides_floor(x, y, sc * 1.1):
			continue
		var t: Transform3D = b.call("_ground_xf", x, y, sc, rng.randf() * TAU, 0.3 * sc)
		var pick := rng.randi_range(0, 2)
		if _in_frame(x, y, h, h + sc):
			xs[pick].append(t)
	for k in range(3):
		b.call("_scatter", holder, "Boulders%d" % k, boulders[k], xs[k], true)
	_build_road_stones(holder)


func _boulder_mesh(k: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.rng.seed = 90 + k
	kit.rng.seed = 90 + k
	for j in range(2 + k):
		var c := Vector3(
			kit.rng.randf_range(-0.7, 0.7) * float(j > 0), 0.22, kit.rng.randf_range(-0.7, 0.7)
		)
		var size: float = 1.0 if j == 0 else kit.rng.randf_range(0.3, 0.55)
		var col := GRANITE.lerp(GRANITE_DARK, kit.rng.randf() * 0.6)
		kit.call("rock", st, c, Vector3(0.95, 0.75, 0.8) * size, col, SNOW, 0.75, -0.2)
	return b.call("_finish", st, _stone(), "mesh_mtn_boulder_%d" % k)


func _build_road_stones(holder: Node) -> void:
	## Loose cobbles along the drove road's ruts and verges, flush with the ground
	## (no collider: ankle high at most).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	kit.rng.seed = 95
	for j in range(9):
		var a: float = kit.rng.randf() * TAU
		var d: float = sqrt(kit.rng.randf()) * 0.9
		var size: float = kit.rng.randf_range(0.05, 0.17)
		kit.call(
			"rock",
			st,
			Vector3(cos(a) * d, size * 0.15, sin(a) * d),
			Vector3(1.0, 0.6, 0.8) * size,
			GRANITE.lerp(GRANITE_DARK, kit.rng.randf()),
			SNOW,
			0.0,
			-0.03
		)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_mtn_road_stones")
	var xs := []
	rng.seed = int(b.z["seed"]) + 810
	for k in range(60000):
		var x := rng.randf_range(b.bx0 + 1, b.bx1 - 1)
		var y := rng.randf_range(b.by0 + 1, b.by1 - 1)
		var rd: float = b.lerp_field(b.road, x, y)
		if rd < 0.08 or rng.randf() > 0.75 - rd * 0.6 or _near_landmark(x, y, 0.3):
			continue
		if _off_walked(x, y) < 0.9:
			continue  # kicked aside: dark cobbles at his feet break up his outline
		xs.append(b.call("_ground_xf", x, y, rng.randf_range(0.7, 1.4), rng.randf() * TAU, 0.0))
	b.call("_scatter", holder, "RoadStones", mesh, xs, false)


# --- peat hags, erratics ----------------------------------------------------------


func _build_hags(holder: Node) -> void:
	## Each hag: one eroded peat bank ~1.3 m high, wet black cut face, torn turf
	## lip, rough crown, with a box collider along it (mountain_kit.gd `hag`).
	var i := 0
	for hg in b.z.get("hags", []):
		var a := Vector2(hg[0], hg[1])
		var c := Vector2(hg[2], hg[3])
		var hw := float(hg[4])
		var mid := (a + c) * 0.5
		var length := a.distance_to(c) + hw * 2.0
		var yaw := _yaw_to(a.x, a.y, c.x, c.y)
		var made := _hag_mesh(i, length, hw)
		var mesh: Mesh = made["mesh"]
		var box := BoxShape3D.new()
		box.size = Vector3(length - 0.4, 2.0, hw * 1.7)
		var xf := Transform3D(
			Basis(Vector3.UP, deg_to_rad(90.0 - yaw)), w3(mid.x, mid.y, float(b.h_at(mid.x, mid.y)))
		)
		for q in made["crown"]:
			hag_crowns.append(xf * (q as Vector3))
		b.call(
			"_prop_body",
			holder,
			"Hag_%02d" % i,
			mesh,
			xf,
			box,
			Transform3D(Basis(), Vector3(0, 0.8, 0))
		)
		i += 1


func _hag_mesh(i: int, length: float, half: float) -> Dictionary:
	var cols := {
		"peat": Color(0.05, 0.04, 0.035),
		"peat_lit": Color(0.12, 0.085, 0.06),
		"root": Color(0.17, 0.12, 0.08),
		"turf": Color(0.27, 0.2, 0.11)
	}
	var made: Dictionary = kit.call("hag", length, half, 1300 + i, cols)
	made["mesh"] = b.call("_finish", made["st"], _wet_peat(), "mesh_hag_%02d" % i)
	return made


func _build_erratics(holder: Node) -> void:
	var i := 0
	for e in b.z.get("erratics", []):
		var r := float(e[2])
		rng.seed = 1400 + i
		var col := GRANITE.lerp(GRANITE_DARK, rng.randf() * 0.5)
		var mesh := _erratic_mesh(i, r, col)
		b.call(
			"_prop_body",
			holder,
			"Erratic_%02d" % i,
			mesh,
			_xf(e[0], e[1], rng.randf() * 360.0, 0.25),
			b.call("_cyl", r * 0.85, r * 1.6),
			Transform3D(Basis(), Vector3(0, r * 0.6, 0))
		)
		i += 1


func _erratic_mesh(i: int, r: float, col: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	kit.rng.seed = 1400 + i
	kit.call(
		"rock", st, Vector3(0, r * 0.5, 0), Vector3(r, r * 0.9, r * 0.85) * 1.1, col, SNOW, 0.7
	)
	var side := Vector3(r * 0.85, r * 0.15, r * 0.4)
	kit.call("rock", st, side, Vector3(0.45, 0.35, 0.4) * r, col.lerp(LICHEN, 0.25), SNOW, 0.0)
	return b.call("_finish", st, _stone(), "mesh_erratic_%02d" % i)


# --- landmarks ------------------------------------------------------------------


func _build_landmark(holder: Node, lm: Dictionary) -> void:
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	var id: String = lm["id"]
	rng.seed = hash(id)
	match String(lm["kind"]):
		"road_cairn":
			_road_cairn(holder, id, x, y)
		"turf_bank":
			_turf_bank(holder, id)
		"footed_sods":
			_footed_sods(holder, id)
		"turf_clamp":
			_turf_clamp(holder, id, x, y)
		"slide_car":
			_slide_car(holder, id, x, y)
		"booley_hut":
			_booley_hut(holder, id, x, y)
		"grave_cairn":
			_grave_cairn(holder, id, x, y)
		"standing_stone":
			_standing_stone(holder, id, x, y, false)
		"frost_stone":
			_standing_stone(holder, id, x, y, true)
		"kern_camp":
			_kern_camp(holder, id, x, y)
		"beacon_tower":
			_beacon_tower(holder, id, x, y)
		"fuel_crib":
			_fuel_crib(holder, id, x, y)
		"watch_hut":
			_watch_hut(holder, id, x, y)
		"toll_wall":
			_toll_wall(holder, id, x, y)
		"dead_pony":
			_dead_pony(holder, id, x, y)
		_:
			pass  # erratics, moraine and hags are built from their own data


func _road_cairn(holder: Node, id: String, x: float, y: float) -> void:
	var mesh := _road_cairn_mesh(id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, rng.randf() * 360.0, 0.05),
		b.call("_cyl", 0.85, 1.5),
		Transform3D(Basis(), Vector3(0, 0.75, 0))
	)


func _road_cairn_mesh(id: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers := 6
	for l in range(layers):
		var rr := 0.9 * (1.0 - float(l) / layers) + 0.15
		var n := maxi(1, int(rr * 6))
		for k in range(n):
			var a := TAU * k / n + l * 0.7
			var p := Vector3(cos(a) * rr * 0.65, 0.12 + l * 0.24, sin(a) * rr * 0.65)
			_stone_blob(
				st,
				p,
				Vector3(0.28, 0.14, 0.22),
				GRANITE.lerp(GRANITE_DARK, rng.randf() * 0.7),
				0.7 if l >= layers - 2 else 0.0
			)
	return b.call("_finish", st, _stone(), "mesh_%s" % id)


func _turf_bank(holder: Node, id: String) -> void:
	## The cut bank on the turf cutting's north rim: a near-vertical black peat
	## face with sléan slices, the light scraw on top, a sléan left in it.
	var cl := {}
	for c in b.z["clearings"]:
		if c["name"] == "turf_cutting":
			cl = c
	var cx: float = cl["center"][0]
	var cy: float = cl["center"][1]
	var rx: float = cl["radii"][0]
	var ry: float = cl["radii"][1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_h := float(cl["height"])
	var origin := w3(cx, cy, base_h)
	var pts := []
	for k in range(120):
		var a := deg_to_rad(lerpf(8.0, 165.0, k / 119.0))
		var px := cx + cos(a) * rx * 1.03
		var py := cy + sin(a) * ry * 1.03
		if float(b.field_at(b.sd_walk, px + cos(a) * 2.0, py + sin(a) * 2.0)) < 0.6:
			continue  # the road leaves the cutting here
		pts.append([w3(px, py, base_h) - origin, Vector3(cos(a), 0, -sin(a)), a])
	kit.rng.seed = hash(id)
	var cols := {
		"peat": Color(0.045, 0.035, 0.03),
		"peat_lit": Color(0.13, 0.09, 0.06),
		"root": Color(0.2, 0.13, 0.08),
		"turf": Color(0.2, 0.15, 0.085)
	}
	kit.call("cut_bank", st, pts, 1.55, cols)
	# Heather and moor grass hang over the torn lip.
	var lip := []
	for q in pts:
		for j in range(3):
			var at: Vector3 = origin + (q[0] as Vector3)
			at += (q[1] as Vector3) * rng.randf_range(0.4, 2.6) + Vector3.UP * 1.5
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			lip.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.6, 1.0)), at))
	b.call("_scatter", holder, "TurfLip", plant_meshes["moor"], lip.slice(0, lip.size() / 2), false)
	b.call(
		"_scatter", holder, "TurfLipLing", plant_meshes["heather"], lip.slice(lip.size() / 2), false
	)
	# The sléan: a narrow winged spade standing in the face.
	var sa := deg_to_rad(100.0)
	var sp := w3(cx + cos(sa) * rx * 0.98, cy + sin(sa) * ry * 0.98, base_h) - origin
	b.call(
		"_tube",
		st,
		[sp + Vector3(0, 0.4, 0), sp + Vector3(0.1, 1.6, 0.2)],
		[0.03, 0.025],
		ASH_WOOD,
		ASH_WOOD,
		5
	)
	_box(st, Transform3D(Basis(), sp + Vector3(0, 0.3, 0)), Vector3(0.14, 0.3, 0.02), IRON)
	var mesh: Mesh = b.call("_finish", st, _wet_peat(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, Transform3D(Basis(), origin))


func _sod_foot(st: SurfaceTool, p: Vector3, yaw: float) -> void:
	## Four sods leaned together on end: the little pyramids of the cut-over.
	for k in range(4):
		var a := yaw + TAU * k / 4.0
		var xf := Transform3D(
			Basis(Vector3.UP, a) * Basis(Vector3(1, 0, 0), deg_to_rad(18.0)),
			p + Vector3(cos(a) * 0.1, 0.18, sin(a) * 0.1)
		)
		_box(st, xf, Vector3(0.12, 0.36, 0.1), SOD.lerp(PEAT, rng.randf() * 0.5), 0.2)


func _footed_sods(holder: Node, id: String) -> void:
	var cl := {}
	for c in b.z["clearings"]:
		if c["name"] == "turf_cutting":
			cl = c
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed := 0
	var tries := 0
	while placed < 46 and tries < 900:
		tries += 1
		var x: float = cl["center"][0] + rng.randf_range(-1.0, 1.0) * cl["radii"][0] * 0.95
		var y: float = cl["center"][1] + rng.randf_range(-1.0, 1.0) * cl["radii"][1] * 0.95
		if _in_clearing("turf_cutting", x, y) > 0.92 or float(b.field_at(b.sd_pool, x, y)) < 1.0:
			continue
		if _near_landmark(x, y, 0.4) or b.call("_near_marker", x, y, 2.2):
			continue
		_sod_foot(st, w3(x, y, float(b.h_at(x, y)) - 0.03), rng.randf() * TAU)
		placed += 1
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, Transform3D.IDENTITY)


func _turf_clamp(holder: Node, id: String, x: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(5):
		var w := 1.4 - row * 0.24
		var cnt := int(2.8 / 0.34)
		for k in range(cnt):
			for side in [-1, 1]:
				var p := Vector3(
					-1.4 + k * 0.34 + rng.randf_range(-0.03, 0.03),
					0.11 + row * 0.21,
					side * w * 0.3
				)
				_box(
					st,
					Transform3D(Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)), p),
					Vector3(0.32, 0.2, w * 0.55),
					SOD.lerp(PEAT, rng.randf() * 0.6),
					0.5 if row == 4 else 0.0
				)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.1, 1.5)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 70.0, 0.05),
		box,
		Transform3D(Basis(), Vector3(0, 0.55, 0))
	)


func _creel(st: SurfaceTool, xf: Transform3D, full: bool) -> void:
	## A wicker creel: ribs round a tapered basket, turf heaped in it.
	var ribs := 10
	for k in range(ribs):
		var a := TAU * k / ribs
		var p0 := Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.2)
		var p1 := Vector3(cos(a) * 0.34, 0.55, sin(a) * 0.27)
		b.call("_tube", st, [xf * p0, xf * p1], [0.02, 0.02], WICKER, WICKER, 3)
	for ring in range(3):
		var pts := []
		var rad := []
		for k in range(ribs + 1):
			var a := TAU * k / ribs
			var t := 0.08 + ring * 0.22
			pts.append(xf * Vector3(cos(a) * (0.26 + t * 0.14), t, sin(a) * (0.2 + t * 0.12)))
			rad.append(0.022)
		b.call("_tube", st, pts, rad, WICKER, WICKER, 3)
	if full:
		for k in range(6):
			_box(
				st,
				(
					xf
					* Transform3D(
						Basis(Vector3.UP, k),
						Vector3(
							rng.randf_range(-0.12, 0.12), 0.5 + k * 0.03, rng.randf_range(-0.1, 0.1)
						)
					)
				),
				Vector3(0.24, 0.1, 0.16),
				SOD
			)


func _slide_car(holder: Node, id: String, x: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two shafts that dragged on the ground (no wheels), a crossframe, two creels:
	# one still on, one knocked off with its turf spilled (pack 01).
	for side in [-0.45, 0.45]:
		b.call(
			"_tube",
			st,
			[Vector3(-1.6, 0.05, side), Vector3(1.4, 0.65, side * 0.7)],
			[0.05, 0.04],
			ASH_WOOD,
			DARK_WOOD,
			5
		)
	for u in [-0.9, -0.2, 0.5]:
		b.call(
			"_tube",
			st,
			[Vector3(u, 0.12 + (u + 1.6) * 0.2, -0.45), Vector3(u, 0.12 + (u + 1.6) * 0.2, 0.45)],
			[0.035, 0.035],
			DARK_WOOD,
			DARK_WOOD,
			4
		)
	_creel(st, Transform3D(Basis(), Vector3(-0.6, 0.3, 0.0)), true)
	_creel(
		st, Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(95.0)), Vector3(0.2, 0.25, 1.1)), false
	)
	for k in range(9):
		_box(
			st,
			Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU),
				Vector3(0.3 + rng.randf_range(-0.2, 1.2), 0.05, 1.3 + rng.randf_range(0.0, 1.0))
			),
			Vector3(0.24, 0.1, 0.16),
			SOD.lerp(PEAT, rng.randf() * 0.5),
			0.3
		)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 20.0, 0.02),
		b.call("_cyl", 1.0, 1.0),
		Transform3D(Basis(), Vector3(0, 0.5, 0))
	)


func _booley_hut(holder: Node, id: String, x: float, y: float) -> void:
	## Oval drystone-and-sod herders' hut (booleying), a lintelled door facing
	## the green, a sod roof weighted with ropes and stones, peat smoke out of it.
	var door_to: Array = b.z["markers"]["waypoint"]
	var yaw := _yaw_to(x, y, door_to[0], door_to[1])
	var rx := 3.0
	var rz := 2.2
	var mesh := _hut_mesh(id, rx, rz)
	# As round as its wall: a box had corners that stood out over open ground.
	var ring := PackedVector3Array()
	for k in range(16):
		var a := TAU * k / 16.0
		for up in [0.0, 2.4]:
			ring.append(Vector3(cos(a) * (rx + 0.15), up, sin(a) * (rz + 0.15)))
	var oval := ConvexPolygonShape3D.new()
	oval.points = ring
	b.call("_prop_body", holder, "LM_%s" % id, mesh, _xf(x, y, yaw, 0.05), oval, Transform3D())
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(5):
		b.call(
			"_blob",
			fst,
			Vector3(rx - 0.8 + rng.randf_range(-0.15, 0.15), 0.12, rng.randf_range(-0.2, 0.2)),
			Vector3(0.12, 0.1, 0.12),
			Color(1.0, 0.45, 0.15),
			0.3,
			0
		)
	var fm: Material = b.mat("mtn_peat_fire", Color.WHITE, 1.0, Color(1.0, 0.42, 0.12), 4.0)
	var fmesh: Mesh = b.call("_finish", fst, fm, "mesh_%s_fire" % id)
	b.call("_prop_body", holder, "LM_%s_fire" % id, fmesh, _xf(x, y, yaw, 0.05))


func _hut_mesh(id: String, rx: float, rz: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var courses := 6
	for c in range(courses):
		var n := 26
		for k in range(n):
			var a := TAU * (k + (c % 2) * 0.5) / n
			# local +x is the door direction
			if absf(wrapf(a, -PI, PI)) < 0.3 and c < 4:
				continue  # the door
			var p := Vector3(cos(a) * rx, 0.12 + c * 0.24, sin(a) * rz)
			var col := GRANITE.lerp(GRANITE_DARK, rng.randf() * 0.7).lerp(
				LICHEN, rng.randf() * 0.15
			)
			b.call(
				"_blob", st, p, Vector3(0.36, 0.14, 0.26) * rng.randf_range(0.8, 1.2), col, 0.3, 0
			)
	# Lintel over the door, door jambs.
	_box(st, Transform3D(Basis(), Vector3(rx, 1.0, 0)), Vector3(0.5, 0.22, 1.3), GRANITE_DARK)
	# Sod roof: a low dome of turf, rope bands weighted with stones, snow on top.
	for k in range(5):
		var t := float(k) / 4.0
		b.call(
			"_blob",
			st,
			Vector3(0, 1.45 + t * 0.85, 0),
			Vector3(rx * (1.05 - t * 0.75), 0.28, rz * (1.05 - t * 0.75)),
			SOD.lerp(SCRAW, rng.randf() * 0.5),
			0.35,
			1
		)
	b.call("_blob", st, Vector3(0, 2.25, 0), Vector3(rx * 0.55, 0.2, rz * 0.55), SNOW, 0.4, 0)
	for k in range(4):
		var a := TAU * k / 4.0 + 0.4
		var pts := []
		var rad := []
		for j in range(7):
			var t := (float(j) / 6.0 - 0.5) * PI
			pts.append(
				Vector3(
					cos(a) * sin(t) * rx * 0.95, 1.35 + cos(t) * 1.0, sin(a) * sin(t) * rz * 0.95
				)
			)
			rad.append(0.025)
		b.call("_tube", st, pts, rad, WICKER, WICKER, 3)
		b.call(
			"_blob", st, pts[0] + Vector3(0, -0.15, 0), Vector3(0.18, 0.18, 0.18), GRANITE, 0.3, 0
		)
		b.call(
			"_blob", st, pts[6] + Vector3(0, -0.15, 0), Vector3(0.18, 0.18, 0.18), GRANITE, 0.3, 0
		)
	# Dark interior behind the door, then the peat fire glimpsed inside.
	_box(st, Transform3D(Basis(), Vector3(rx - 0.35, 0.5, 0)), Vector3(0.1, 0.95, 0.85), CHAR)
	return b.call("_finish", st, _stone(), "mesh_%s" % id)


func _grave_cairn(holder: Node, id: String, x: float, y: float) -> void:
	## The gallowglass's grave cairn (packs 01, 02): angular, joint-split granite
	## heaped over him, his sparth planted in the stones with a faded madder strip
	## tied under the head, his bascinet laid on the stones, two ravens.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_grave_heap(st)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 90.0, 0.05),
		b.call("_cyl", 1.25, 1.4),
		Transform3D(Basis(), Vector3(0, 0.7, 0))
	)
	# The sparth: a 2.4 m ash haft standing out of the stones, a broad blade high up.
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot := Vector3(0.05, 0.6, 0.0)
	var top := Vector3(0.18, 3.0, -0.08)
	b.call("_tube", ms, [foot, top], [0.035, 0.03], ASH_WOOD, ASH_WOOD, 6)
	var dirv := (top - foot).normalized()
	var head := foot.lerp(top, 0.86)
	var bx := Basis(Vector3(0, 0, 1), -0.05)
	# Blade: a crescent of boxes either side of the socket.
	for k in range(7):
		var t := float(k) / 6.0 - 0.5
		var p := head + Vector3(0.22 + 0.05 * (1.0 - 4.0 * t * t), t * 0.5, 0)
		_box(ms, Transform3D(bx, p), Vector3(0.34 + 0.12 * (1.0 - 4.0 * t * t), 0.09, 0.015), STEEL)
	_box(ms, Transform3D(Basis(), head), Vector3(0.08, 0.22, 0.08), IRON)  # socket
	# Madder strip tied under the head, lifting in the wind (north-east).
	var cs := SurfaceTool.new()
	cs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tie := head - dirv * 0.2
	var prev_a := tie + Vector3(0, 0.04, 0)
	var prev_b := tie - Vector3(0, 0.04, 0)
	for k in range(1, 7):
		var t := float(k) / 6.0
		var off := Vector3(0.55 * t, -0.25 * t * t + 0.05 * sin(t * 6.0), -0.4 * t)
		var na := tie + off + Vector3(0, 0.045, 0)
		var nb := tie + off - Vector3(0, 0.045, 0)
		for v in [prev_a, na, nb, prev_a, nb, prev_b]:
			cs.set_color(MADDER)
			cs.add_vertex(v)
		prev_a = na
		prev_b = nb
	var strip: Mesh = b.call("_finish", cs, _cloth(), "mesh_%s_strip" % id)
	# Bascinet: a pointed steel helmet laid on the stones, with a mail aventail.
	var hp := Vector3(-0.55, 0.95, 0.35)
	b.call(
		"_tube",
		ms,
		[hp, hp + Vector3(0, 0.22, 0), hp + Vector3(0.05, 0.36, 0)],
		[0.15, 0.12, 0.01],
		STEEL,
		STEEL,
		8
	)
	b.call(
		"_blob",
		ms,
		hp + Vector3(0, -0.04, 0),
		Vector3(0.18, 0.06, 0.18),
		Color(0.3, 0.3, 0.3),
		0.4,
		0
	)
	# Ravens: one on the blade's back, one on the stones.
	for rp in [head + Vector3(0.45, 0.1, 0), Vector3(0.5, 1.15, -0.45)]:
		var r: Vector3 = rp
		b.call(
			"_blob",
			ms,
			r + Vector3(0, 0.1, 0),
			Vector3(0.13, 0.09, 0.07),
			Color(0.04, 0.04, 0.05),
			0.15,
			0
		)
		b.call(
			"_blob",
			ms,
			r + Vector3(0.12, 0.17, 0),
			Vector3(0.06, 0.055, 0.05),
			Color(0.04, 0.04, 0.05),
			0.1,
			0
		)
		b.call(
			"_tube",
			ms,
			[r + Vector3(0.17, 0.17, 0), r + Vector3(0.25, 0.15, 0)],
			[0.018, 0.004],
			Color(0.1, 0.1, 0.1),
			Color(0.1, 0.1, 0.1),
			3
		)
		b.call(
			"_tube",
			ms,
			[r + Vector3(-0.1, 0.1, 0), r + Vector3(-0.26, 0.06, 0)],
			[0.05, 0.01],
			Color(0.04, 0.04, 0.05),
			Color(0.04, 0.04, 0.05),
			4
		)
	var mmesh: Mesh = b.call("_finish", ms, _metal(), "mesh_%s_sparth" % id)
	var mi := MeshInstance3D.new()
	mi.mesh = mmesh
	b.add(node, mi, "Sparth")
	var smi := MeshInstance3D.new()
	smi.mesh = strip
	b.add(node, smi, "MadderStrip")


func _grave_heap(st: SurfaceTool) -> void:
	for l in range(6):
		var rr := 1.25 * (1.0 - float(l) / 6.0) + 0.1
		var n := maxi(1, int(rr * 8))
		for k in range(n):
			var a := TAU * k / n + l * 0.5
			var p := Vector3(cos(a) * rr * 0.7, 0.1 + l * 0.19, sin(a) * rr * 0.7)
			var col := GRANITE_DARK.lerp(GRANITE, rng.randf() * 0.6)
			_stone_blob(
				st,
				p,
				Vector3(0.3, 0.13, 0.24) * rng.randf_range(0.8, 1.25),
				col,
				0.5 if l > 3 else 0.0
			)
			if rng.randf() < 0.25:
				b.call(
					"_blob", st, p + Vector3(0, 0.12, 0), Vector3(0.1, 0.02, 0.1), LICHEN, 0.2, 0
				)


func _standing_stone(holder: Node, id: String, x: float, y: float, frost: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := 2.6 if frost else 3.1
	kit.rng.seed = hash(id)
	kit.call("menhir", st, tall, 0.55, GRANITE.lerp(GRANITE_DARK, 0.25), SNOW)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, rng.randf() * 360.0, 0.2),
		b.call("_cyl", 0.5, tall),
		Transform3D(Basis(), Vector3(0, tall * 0.5, 0))
	)
	if frost:
		# Ice crust on the stone: pale blue frost light (not hostile green).
		var ist := SurfaceTool.new()
		ist.begin(Mesh.PRIMITIVE_TRIANGLES)
		kit.call("ice_crust", ist, tall, 0.55)
		var im: Material = b.mat("mtn_frost", Color.WHITE, 0.2, Color(0.4, 0.62, 0.95), 0.55)
		var imesh: Mesh = b.call("_finish", ist, im, "mesh_%s_ice" % id)
		var mi := MeshInstance3D.new()
		mi.mesh = imesh
		b.add(node, mi, "Ice")


func _kern_camp(holder: Node, id: String, x: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(9):
		var a := TAU * k / 9.0
		b.call(
			"_blob",
			st,
			Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55),
			Vector3(0.16, 0.1, 0.13),
			GRANITE_DARK,
			0.3,
			0
		)
	for k in range(4):
		var a := TAU * k / 4.0 + 0.3
		b.call(
			"_tube",
			st,
			[
				Vector3(cos(a) * 0.35, 0.05, sin(a) * 0.35),
				Vector3(cos(a) * 0.05, 0.25, sin(a) * 0.05)
			],
			[0.05, 0.03],
			CHAR,
			DARK_WOOD,
			4
		)
	# The heap of throwing stones and a hide stretched on two stakes.
	for k in range(14):
		b.call(
			"_blob",
			st,
			Vector3(
				1.4 + rng.randf_range(-0.35, 0.35),
				0.1 + rng.randf() * 0.25,
				-0.6 + rng.randf_range(-0.3, 0.3)
			),
			Vector3(0.12, 0.1, 0.1),
			GRANITE.lerp(GRANITE_DARK, rng.randf()),
			0.3,
			0
		)
	for side in [-0.8, 0.8]:
		b.call(
			"_tube",
			st,
			[Vector3(-1.2, 0, side), Vector3(-1.1, 1.3, side)],
			[0.04, 0.03],
			DARK_WOOD,
			DARK_WOOD,
			4
		)
	_box(
		st,
		Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(35.0)), Vector3(-1.45, 0.75, 0)),
		Vector3(0.05, 1.3, 1.7),
		Color(0.3, 0.24, 0.18)
	)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 30.0, 0.02),
		b.call("_cyl", 0.7, 0.5),
		Transform3D(Basis(), Vector3(0, 0.25, 0))
	)


func _beacon_tower(holder: Node, id: String, x: float, y: float) -> void:
	## The court's beacon tower on the Gap (cold-beacon pack 01, Moyry Castle):
	## squat drystone of pink-grey granite, 10.5 m, battered at the foot, damp
	## darker foot, soot under the cresset, a gap fallen out of the parapet, the
	## cold iron cresset with charred billets, a black pennon, door to the knoll.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 2.9
	var tall := 8.6
	kit.rng.seed = hash(id)
	var box_fn := func(t: SurfaceTool, xf: Transform3D, size: Vector3, c: Color, sn: float) -> void:
		_box(t, xf, size, c, sn)
	kit.call(
		"round_tower",
		st,
		{
			"radius": half,
			"tall": tall,
			"box": box_fn,
			"stone": GRANITE,
			"stone_dark": GRANITE_DARK,
			"damp": Color(0.17, 0.16, 0.14),
			"soot": CHAR,
			"lichen": LICHEN,
			"snow": SNOW
		}
	)
	# Fallen parapet stones in the drift at the foot, on the weather side.
	for k in range(9):
		var a := rng.randf_range(-0.5, 0.7) - PI * 0.5
		var p := (
			Vector3(cos(a), 0, sin(a)) * (half + rng.randf_range(0.9, 2.2)) + Vector3(0, 0.4, 0)
		)
		_box(
			st,
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p),
			Vector3(0.7, 0.3, 0.45),
			GRANITE,
			0.6
		)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var box: CylinderShape3D = b.call("_cyl", half + 0.5, tall)
	# The door (local +z) faces the knoll, down the camera's side.
	var knoll: Array = b.call("_clearing", "beacon_knoll")["center"]
	var door_yaw := _yaw_to(x, y, knoll[0], knoll[1])
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, door_yaw - 90.0, 0.3),
		box,
		Transform3D(Basis(), Vector3(0, tall * 0.5, 0))
	)
	# Cold cresset: an iron fire basket of straps and hoops on a post, charred
	# billets and a crust of ash and snow; a black pennon of the court.
	var ms := SurfaceTool.new()
	ms.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c0 := Vector3(0, tall + 0.4, 0)
	b.call("_tube", ms, [c0, c0 + Vector3(0, 1.4, 0)], [0.07, 0.06], IRON, IRON, 6)
	for hoop in range(3):
		var r := 0.45 + hoop * 0.12
		var pts := []
		var rad := []
		for k in range(13):
			var a := TAU * k / 12.0
			pts.append(c0 + Vector3(cos(a) * r, 1.4 + hoop * 0.3, sin(a) * r))
			rad.append(0.03)
		b.call("_tube", ms, pts, rad, IRON, IRON, 4)
	for k in range(8):
		var a := TAU * k / 8.0
		b.call(
			"_tube",
			ms,
			[
				c0 + Vector3(cos(a) * 0.4, 1.35, sin(a) * 0.4),
				c0 + Vector3(cos(a) * 0.72, 2.1, sin(a) * 0.72)
			],
			[0.025, 0.025],
			IRON,
			IRON,
			3
		)
	for k in range(7):
		var a := rng.randf() * TAU
		b.call(
			"_tube",
			ms,
			[
				c0 + Vector3(cos(a) * 0.4, 1.55, sin(a) * 0.4),
				c0 + Vector3(-cos(a) * 0.35, 1.85, -sin(a) * 0.35)
			],
			[0.06, 0.05],
			CHAR,
			CHAR,
			4
		)
	b.call(
		"_blob",
		ms,
		c0 + Vector3(0, 1.95, 0),
		Vector3(0.45, 0.12, 0.45),
		Color(0.55, 0.55, 0.56),
		0.3,
		0
	)
	# Pennon pole at the north-east corner and a stiff black pennon to the north-east.
	var pp := Vector3(half - 0.9, tall, -half + 0.9)
	b.call("_tube", ms, [pp, pp + Vector3(0, 3.0, 0)], [0.04, 0.03], DARK_WOOD, DARK_WOOD, 4)
	var mmesh: Mesh = b.call("_finish", ms, _metal(), "mesh_%s_cresset" % id)
	var mi := MeshInstance3D.new()
	mi.mesh = mmesh
	b.add(node, mi, "Cresset")
	var cs := SurfaceTool.new()
	cs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := pp + Vector3(0, 2.95, 0)
	var dirv := Vector3(0.7, 0, -0.7)
	for k in range(6):
		var t0 := float(k) / 6.0
		var t1 := float(k + 1) / 6.0
		var h0 := lerpf(0.6, 0.12, t0)
		var h1 := lerpf(0.6, 0.12, t1)
		var p0 := top + dirv * t0 * 1.8 + Vector3(0, -0.1 * sin(t0 * 5.0), 0)
		var p1 := top + dirv * t1 * 1.8 + Vector3(0, -0.1 * sin(t1 * 5.0), 0)
		for v in [
			p0, p1, p1 - Vector3(0, h1, 0), p0, p1 - Vector3(0, h1, 0), p0 - Vector3(0, h0, 0)
		]:
			cs.set_color(Color(0.05, 0.05, 0.06))
			cs.add_vertex(v)
	var pmesh: Mesh = b.call("_finish", cs, _cloth(), "mesh_%s_pennon" % id)
	var pmi := MeshInstance3D.new()
	pmi.mesh = pmesh
	b.add(node, pmi, "Pennon")


func _fuel_crib(holder: Node, id: String, x: float, y: float) -> void:
	## A criss-cross crib of split bog-deal stacked for the beacon, never lit.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in range(7):
		var along_x := l % 2 == 0
		for k in range(4):
			var u := -0.75 + k * 0.5
			var p := Vector3(u, 0.1 + l * 0.17, 0) if not along_x else Vector3(0, 0.1 + l * 0.17, u)
			var size := Vector3(0.16, 0.15, 1.9) if not along_x else Vector3(1.9, 0.15, 0.16)
			_box(
				st,
				Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), p),
				size,
				Color(0.3, 0.22, 0.15).lerp(DARK_WOOD, rng.randf()),
				0.55 if l == 6 else 0.0
			)
	for k in range(4):
		_box(
			st,
			Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU),
				Vector3(rng.randf_range(-1.6, 1.6), 0.08, 1.3 + rng.randf())
			),
			Vector3(1.4, 0.14, 0.16),
			Color(0.3, 0.22, 0.15)
		)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.3, 2.0)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 15.0, 0.03),
		box,
		Transform3D(Basis(), Vector3(0, 0.65, 0))
	)


func _watch_hut(holder: Node, id: String, x: float, y: float) -> void:
	## The court's watch hut, roofless, its charred ridge beam sagging into it,
	## two hostile-green Sluagh eyes in the dark doorway (cold-beacon pack 01).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := 2.6
	var hz := 2.0
	for c in range(7):
		var yb := 0.14 + c * 0.26
		for side in range(4):
			var length := hx * 2.0 if side % 2 == 0 else hz * 2.0
			var u := -length * 0.5
			while u < length * 0.5:
				var w := minf(rng.randf_range(0.4, 0.9), length * 0.5 - u)
				var skip := side == 3 and c < 6 and absf(u + w * 0.5) < 0.5
				var ruin := side == 0 and c > 4 and u > 0.6  # tumbled corner
				if not skip and not ruin:
					var off := hz if side % 2 == 0 else hx
					var rot := Basis(Vector3.UP, side * PI * 0.5)
					_box(
						st,
						Transform3D(rot, rot * Vector3(u + w * 0.5, yb, off)),
						Vector3(w - 0.04, 0.24, 0.5),
						GRANITE.lerp(GRANITE_DARK, rng.randf() * 0.6),
						0.4 if c == 6 else 0.0
					)
				u += w
	# Gables and the charred ridge beam sagging into the hut.
	b.call(
		"_tube",
		st,
		[Vector3(-hx, 2.0, 0), Vector3(0, 1.3, 0.2), Vector3(hx, 1.9, 0)],
		[0.1, 0.09, 0.1],
		CHAR,
		CHAR,
		5
	)
	for k in range(5):
		var u := -hx + 0.5 + k * 1.05
		b.call(
			"_tube",
			st,
			[Vector3(u, 1.7 - absf(u) * 0.1, 0), Vector3(u + 0.2, 0.3, hz - 0.3)],
			[0.05, 0.04],
			CHAR,
			DARK_WOOD,
			4
		)
	# Dark doorway on the west side (local -x).
	_box(st, Transform3D(Basis(), Vector3(-hx + 0.1, 0.85, 0)), Vector3(0.08, 1.6, 0.95), CHAR)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var box := BoxShape3D.new()
	box.size = Vector3(hx * 2.0 + 0.5, 2.0, hz * 2.0 + 0.5)
	var xf := Transform3D(Basis(), w3(x, y, float(b.h_at(x - hx, y)) - 0.1))
	var node: Node3D = b.call(
		"_prop_body", holder, "LM_%s" % id, mesh, xf, box, Transform3D(Basis(), Vector3(0, 1.0, 0))
	)
	var eyes := SurfaceTool.new()
	eyes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dz in [-0.11, 0.11]:
		b.call(
			"_blob",
			eyes,
			Vector3(-hx + 0.22, 1.35, dz),
			Vector3(0.035, 0.022, 0.035),
			Color(0.5, 1.0, 0.45),
			0.0,
			0
		)
	var em: Material = b.mat("mtn_sluagh_eyes", Color.WHITE, 1.0, Color(0.45, 1.0, 0.4), 6.0)
	var emesh: Mesh = b.call("_finish", eyes, em, "mesh_%s_eyes" % id)
	var mi := MeshInstance3D.new()
	mi.mesh = emesh
	b.add(node, mi, "SluaghEyes")


func _toll_wall(holder: Node, id: String, gx: float, gy: float) -> void:
	## The toll wall across the Gap: tumbled drystone about 1.6 m high running
	## from shoulder to shoulder, open only at the gate; the broken gate thrown
	## down on the road (cold-beacon pack 01). It stands off the walk mask, so the
	## zone edge walls (not this mesh) stop the hero; the gate is the chokepoint.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := w3(gx, gy, float(b.h_at(gx, gy)))
	_toll_courses(st, origin, gx, gy)
	# Gate posts, then the broken gate lying on the road just north of the gap.
	for px in [gx - 2.1, gx + 2.1]:
		_toll_post(st, w3(px, gy, float(b.h_at(px, gy))) - origin)
	var gate_c := w3(gx + 1.2, gy + 4.2, float(b.h_at(gx + 1.2, gy + 4.2)) + 0.06) - origin
	var gb := Basis(Vector3.UP, 0.5)
	for k in range(5):
		_box(
			st,
			Transform3D(gb, gate_c + gb * Vector3(-1.2 + k * 0.6, 0, 0)),
			Vector3(0.14, 0.06, 2.2),
			DARK_WOOD,
			0.3
		)
	for v in [-0.8, 0.8]:
		_box(
			st,
			Transform3D(gb, gate_c + gb * Vector3(0, 0.06, v)),
			Vector3(2.8, 0.06, 0.16),
			DARK_WOOD
		)
	var mesh: Mesh = b.call("_finish", st, _stone(), "mesh_%s" % id)
	var node: Node3D = b.call(
		"_prop_body", holder, "LM_%s" % id, mesh, Transform3D(Basis(), origin)
	)
	# A guttering lantern hung on the west gate post (its light is in the layout).
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lp := w3(gx - 2.8, gy - 0.1, float(b.h_at(gx - 2.1, gy)) + 2.2) - origin
	b.call(
		"_tube",
		lst,
		[lp + Vector3(0.7, 0.3, 0), lp + Vector3(0, 0.3, 0), lp + Vector3(0, 0.1, 0)],
		[0.02, 0.02, 0.02],
		IRON,
		IRON,
		3
	)
	b.call(
		"_blob",
		lst,
		lp - Vector3(0, 0.08, 0),
		Vector3(0.07, 0.1, 0.07),
		Color(1.0, 0.55, 0.2),
		0.1,
		0
	)
	var lm: Material = b.mat("mtn_lantern", Color.WHITE, 1.0, Color(1.0, 0.5, 0.18), 3.0)
	var lmesh: Mesh = b.call("_finish", lst, lm, "mesh_%s_lantern" % id)
	var mi := MeshInstance3D.new()
	mi.mesh = lmesh
	b.add(node, mi, "Lantern")


func _toll_post(st: SurfaceTool, at: Vector3) -> void:
	for c in range(9):
		_box(
			st,
			Transform3D(Basis(), at + Vector3(0, 0.13 + c * 0.26, 0)),
			Vector3(0.8, 0.25, 0.8),
			GRANITE_DARK.lerp(GRANITE, rng.randf() * 0.4),
			0.7 if c == 8 else 0.0
		)


func _toll_courses(st: SurfaceTool, origin: Vector3, gx: float, gy: float) -> void:
	var x := gx - 44.0
	while x < gx + 50.0:
		var w := rng.randf_range(0.5, 1.0)
		if absf(x + w * 0.5 - gx) < 1.9:
			x += w
			continue
		var yy := gy + sin((x - gx) * 0.07) * 1.2
		var g: float = b.h_at(x + w * 0.5, yy)
		var tumble: float = 0.55 + 0.45 * (b.noise.get_noise_2d(x * 3.0, 9.0) * 0.5 + 0.5)
		var courses := int(6 * tumble)
		for c in range(courses):
			var col := GRANITE.lerp(GRANITE_DARK, rng.randf() * 0.6)
			var p := (
				w3(x + w * 0.5 + rng.randf_range(-0.05, 0.05), yy, g + 0.12 + c * 0.26) - origin
			)
			_box(
				st,
				Transform3D(Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), p),
				Vector3(w - 0.04, 0.25, 0.7 - c * 0.04),
				col,
				0.6 if c == courses - 1 else 0.0
			)
		x += w


func _dead_pony(holder: Node, id: String, x: float, y: float) -> void:
	## A pony on its side where the wolves had it, legs stiff, a few bared ribs,
	## its creels' turf spilled on the snow (cold-beacon pack 02).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color(0.28, 0.22, 0.17)
	b.call("_blob", st, Vector3(0, 0.38, 0), Vector3(0.75, 0.38, 0.42), coat, 0.15, 1)  # barrel
	# quarters
	b.call("_blob", st, Vector3(-0.75, 0.35, 0.02), Vector3(0.35, 0.33, 0.36), coat, 0.15, 0)
	b.call(
		"_tube",
		st,
		[Vector3(0.7, 0.4, 0), Vector3(1.1, 0.35, 0.15), Vector3(1.45, 0.22, 0.25)],
		[0.18, 0.14, 0.11],
		coat,
		coat,
		6
	)
	# head
	b.call("_blob", st, Vector3(1.6, 0.18, 0.28), Vector3(0.25, 0.12, 0.12), coat * 0.9, 0.15, 0)
	b.call(
		"_tube",
		st,
		[Vector3(0.75, 0.62, -0.05), Vector3(1.35, 0.4, 0.15)],
		[0.05, 0.03],
		Color(0.1, 0.08, 0.07),
		Color(0.1, 0.08, 0.07),
		4
	)  # mane
	for lg in [[0.45, 0.15], [0.3, -0.15], [-0.75, 0.15], [-0.85, -0.12]]:
		var p0 := Vector3(lg[0], 0.3, lg[1])
		b.call(
			"_tube",
			st,
			[p0, p0 + Vector3(0.15, 0.05, 0.75 * signf(lg[1] + 0.01))],
			[0.06, 0.04],
			coat,
			Color(0.1, 0.08, 0.06),
			4
		)
	for k in range(5):
		var u := -0.25 + k * 0.13
		b.call(
			"_tube",
			st,
			[Vector3(u, 0.72, 0.1), Vector3(u + 0.02, 0.55, 0.42)],
			[0.022, 0.02],
			Color(0.75, 0.7, 0.62),
			Color(0.75, 0.7, 0.62),
			3
		)
	b.call(
		"_blob",
		st,
		Vector3(-0.05, 0.62, 0.32),
		Vector3(0.32, 0.12, 0.12),
		Color(0.22, 0.08, 0.07),
		0.2,
		0
	)  # old dark blood
	b.call("_blob", st, Vector3(0.1, 0.72, -0.1), Vector3(0.5, 0.08, 0.3), SNOW, 0.3, 0)
	for k in range(12):
		_box(
			st,
			Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU),
				Vector3(rng.randf_range(-1.0, 1.4), 0.05, -0.9 - rng.randf() * 1.2)
			),
			Vector3(0.24, 0.1, 0.16),
			SOD.lerp(PEAT, rng.randf() * 0.5),
			0.4
		)
	_creel(
		st, Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(80.0)), Vector3(0.6, 0.25, -1.1)), false
	)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 75.0, 0.05),
		b.call("_cyl", 1.0, 0.8),
		Transform3D(Basis(), Vector3(0, 0.4, 0))
	)


# --- slow ground --------------------------------------------------------------------


func _build_slow_ground() -> void:
	## PLACEHOLDER (issue #141): chest-high purple moor-grass beds should slow
	## the hero and hide mobs (M, 2026-12-21). Movement code is not World's to
	## change, so each bed is an Area3D in group "zone_slow_ground" with a
	## speed_scale meta that the player controller can read later.
	var holder: Node = b.add(b.zroot, Node3D.new(), "SlowGround")
	var i := 0
	for t in b.z.get("tall_grass", []):
		var a := Area3D.new()
		a.collision_layer = 0
		a.collision_mask = 0
		a.monitoring = false
		a.monitorable = false
		a.position = w3(t[0], t[1], float(b.h_at(t[0], t[1])))
		a.set_meta("speed_scale", 0.7)
		a.set_meta("hides_mobs", true)
		b.add(holder, a, "TallGrass_%02d" % i)
		a.add_to_group("zone_slow_ground", true)
		var cs := CollisionShape3D.new()
		cs.shape = b.call("_cyl", float(t[2]), 2.0)
		cs.position = Vector3(0, 1.0, 0)
		b.add(a, cs, "Shape")
		i += 1


# --- atmosphere ---------------------------------------------------------------------


func build_atmosphere(builder: Object, holder: Node) -> void:
	b = builder
	_build_snowfall(holder)
	for lm in b.z["landmarks"]:
		var x: float = lm["pos"][0]
		var y: float = lm["pos"][1]
		var p := w3(x, y, float(b.h_at(x, y)))
		match String(lm["kind"]):
			"booley_hut":
				_soft(
					holder,
					"Smoke_%s" % lm["id"],
					p + Vector3(0, 2.6, 0),
					Vector3(0.5, 0.3, 0.5),
					36,
					Color(0.36, 0.35, 0.35, 0.32),
					6.0,
					Vector3(0.8, 0.7, -0.6),
					1.6
				)
				var wp: Array = b.z["markers"]["waypoint"]
				var d := Vector2(wp[0] - x, wp[1] - y).normalized()
				var dp := w3(x + d.x * 2.4, y + d.y * 2.4, float(b.h_at(x, y)) + 0.4)
				b.call(
					"_particles",
					holder,
					"Embers_%s" % lm["id"],
					dp,
					Vector3(0.25, 0.15, 0.25),
					18,
					Color(1.0, 0.5, 0.18),
					6.0,
					2.0,
					Vector3(0, 0.9, 0),
					0.03
				)
			"kern_camp":
				b.call(
					"_particles",
					holder,
					"Flame_%s" % lm["id"],
					p + Vector3(0, 0.3, 0),
					Vector3(0.2, 0.05, 0.2),
					55,
					Color(1.0, 0.45, 0.14),
					7.0,
					0.55,
					Vector3(0, 1.0, 0),
					0.15
				)
				b.call(
					"_particles",
					holder,
					"Embers_%s" % lm["id"],
					p + Vector3(0, 0.5, 0),
					Vector3(0.3, 0.2, 0.3),
					40,
					Color(1.0, 0.5, 0.18),
					6.0,
					2.2,
					Vector3(0.3, 1.2, -0.2),
					0.035
				)
				_soft(
					holder,
					"Smoke_%s" % lm["id"],
					p + Vector3(0, 1.4, 0),
					Vector3(0.3, 0.4, 0.3),
					30,
					Color(0.36, 0.35, 0.35, 0.3),
					5.0,
					Vector3(0.6, 0.9, -0.4),
					1.2
				)
			"frost_stone":
				b.call(
					"_particles",
					holder,
					"FrostMotes_%s" % lm["id"],
					p + Vector3(0, 1.8, 0),
					Vector3(3.0, 1.5, 3.0),
					60,
					Color(0.7, 0.85, 1.0),
					2.5,
					3.0,
					Vector3(0.4, 0.2, 0),
					0.05
				)
			"peat_hags":
				# Ground mist lying in the snow lanes of the col.
				var mist := FogMaterial.new()
				mist.density = 0.12
				mist.albedo = Color(0.8, 0.82, 0.86)
				mist.height_falloff = 1.4
				mist.edge_fade = 0.7
				b.save_res(mist, "col_mist_material")
				for k in range(6):
					var fv := FogVolume.new()
					fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
					fv.size = Vector3(16.0, 1.4, 12.0)
					fv.material = mist
					fv.position = w3(
						x - 20.0 + k * 8.0,
						y + (8.0 if k % 2 == 0 else -8.0),
						float(b.h_at(x, y)) + 0.4
					)
					b.add(holder, fv, "ColMist%02d" % k)


func _build_snowfall(holder: Node) -> void:
	## A steady snow shower blown from the south-west: one emitter per 40 m chunk
	## that holds walkable ground, so the camera only draws what it can see.
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.92, 0.94, 0.98, 0.75)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 16
	tex.height = 16
	m.albedo_texture = tex
	q.material = m
	b.save_res(q, "snow_flake")
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(21, 0.5, 21)
	pm.direction = Vector3(0.45, -1, -0.3)
	pm.spread = 12.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, -0.4, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 4.0
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	b.save_res(pm, "snow_process")
	for cy in range(b.by0, b.by1, CHUNK):
		for cx in range(b.bx0, b.bx1, CHUNK):
			var hsum := 0.0
			var hn := 0
			for yy in range(cy, mini(cy + CHUNK, b.by1), 4):
				for xx in range(cx, mini(cx + CHUNK, b.bx1), 4):
					if b.field_at(b.sd_walk, xx, yy) < 10.0:
						hsum += float(b.h_at(xx, yy))
						hn += 1
			if hn == 0:
				continue
			var p := GPUParticles3D.new()
			p.amount = 1100
			p.lifetime = 7.0
			p.preprocess = 7.0
			p.process_material = pm
			p.draw_pass_1 = q
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.position = w3(cx + CHUNK * 0.5, cy + CHUNK * 0.5, hsum / hn + 12.0)
			p.visibility_aabb = AABB(Vector3(-26, -20, -26), Vector3(52, 22, 52))
			b.add(holder, p, "Snow_%d_%d" % [cx, cy])


func _soft(
	holder: Node,
	name: String,
	pos: Vector3,
	box: Vector3,
	amount: int,
	col: Color,
	life: float,
	vel: Vector3,
	size: float
) -> void:
	## Smoke: unlit soft discs (a radial gradient, so never squares) that grow and fade.
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.position = pos
	p.visibility_aabb = AABB(-box - Vector3(3, 3, 3), box * 2.0 + Vector3(8, 10, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = vel.normalized()
	pm.initial_velocity_min = vel.length() * 0.5
	pm.initial_velocity_max = vel.length() * 1.1
	pm.spread = 22.0
	pm.gravity = Vector3.ZERO
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	m.albedo_texture = tex
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, p, name)
