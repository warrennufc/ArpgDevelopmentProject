extends RefCounted
## Act 4 city dresser for build_zone.gd (World & Levels tool, not shipped).
##
## A layout names it with "dresser"; build_zone.gd then calls terrain_color /
## terrain_uv2 for the ground, tune_environment for the sky, build for the set
## dressing and build_atmosphere for ash, smoke and fire. It turns the layout's
## "city" block into the walled, burned town of Rathsolas:
##   - town walls and mural towers, heights capped so they never hide the floor;
##   - gable-fronted stone houses laid along every street edge (roofed, burned,
##     jettied, tower houses), gutted shells and stubs behind them, all facing the
##     nearest street, all capped by the camera rule (a wall of height H hides
##     1.41 H of ground behind it);
##   - landmarks from the concept packs (city_landmarks.gd) and star-glass;
##   - rubble, debris, winter grass outside the walls.
## Geometry is merged per 40 m chunk (one mesh, three materials) so the camera
## culls whole chunks and a screen costs a handful of draw calls.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const LANDMARKS := preload("res://tools/world/levels/city_landmarks.gd")
const CITY_GROUND := "res://assets/shaders/world/city_ground.gdshader"
const CITY_STONE := "res://assets/shaders/world/city_stone.gdshader"
const STAR_GLASS := "res://assets/shaders/world/star_glass.gdshader"
const CHUNK := 40
const TAN_PITCH := 0.7071  # tan(35.26): height a wall may have per metre of clearance

## Palette (M's rules: orange only for fire, star-glass cold blue-white, no
## hostile green, no telegraph red). Alpha picks the stone shader's pattern.
const STONE := Color(0.43, 0.38, 0.32, 1.0)
const STONE_DARK := Color(0.3, 0.27, 0.24, 1.0)
const RENDERS := [
	Color(0.6, 0.5, 0.34, 0.5),  # ochre lime render
	Color(0.66, 0.62, 0.54, 0.5),  # bone
	Color(0.58, 0.45, 0.41, 0.5),  # faded rose
	Color(0.47, 0.47, 0.45, 0.5),  # grey
]
const SLATE := Color(0.1, 0.1, 0.115, 0.0)
const CHAR := Color(0.06, 0.05, 0.045, 0.0)
const TIMBER := Color(0.17, 0.12, 0.08, 0.0)
const LIMEWASH := Color(0.68, 0.65, 0.57, 0.0)
const OPENING := Color(0.03, 0.028, 0.026, 0.0)
const FIRE_IN := Color(1.0, 0.62, 0.3, 0.0)
const FIRE_OUT := Color(0.85, 0.28, 0.08, 0.0)

var b: Object
var city: Dictionary
var town: Rect2
var crater_c := Vector2.ZERO
var crater_r := Vector2.ONE
var close_c := Vector2.ZERO
var close_r := Vector2.ONE
var paved := PackedFloat32Array()
var occ := PackedByteArray()
var prepared := false
var fire_pts: Array[Vector2] = []
var chunks := {}
var houses := []
var rng := RandomNumberGenerator.new()
var lm: RefCounted
var _sprite: Texture2D


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func terrain_shader() -> Shader:
	return load(CITY_GROUND) as Shader


func _prepare(builder: Object) -> void:
	b = builder
	prepared = true
	var z: Dictionary = b.z
	city = z["city"]
	var t: Array = city["town"]
	town = Rect2(t[0], t[1], t[2] - t[0], t[3] - t[1])
	for cl in z["clearings"]:
		if cl["name"] == "star_glass_crater":
			crater_c = Vector2(cl["center"][0], cl["center"][1])
			crater_r = Vector2(cl["radii"][0], cl["radii"][1])
		elif cl["name"] == "cathedral_close":
			close_c = Vector2(cl["center"][0], cl["center"][1])
			close_r = Vector2(cl["radii"][0], cl["radii"][1])
	for l in z["lights"]:
		if String(l["why"]).contains("fire"):
			fire_pts.append(Vector2(l["pos"][0], l["pos"][1]))
	# Paved ground: every street inside the walls, and the old road outside.
	var segs := []
	for p in z["paths"]:
		if p["name"] in city.get("paved_paths", []):
			var pts: Array = p["points"]
			for i in range(pts.size() - 1):
				segs.append([pts[i], pts[i + 1]])
	var n: int = b.gw * b.gh
	paved.resize(n)
	occ.resize(n)
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			var i: int = b.idx(x, y)
			var s: float = b.sd_walk[i]
			var v := 0.0
			var p := Vector2(x, y)
			if _in_town(p):
				v = smoothstep(0.9, -0.6, s)
				v *= 1.0 - _in_ellipse(p, crater_c, crater_r * 1.1)
				v *= 1.0 - _in_ellipse(p, close_c, close_r * 1.05)
			else:
				for sg in segs:
					var a: Array = sg[0]
					var c: Array = sg[1]
					var dt: Vector2 = b.seg_closest(p, Vector2(a[0], a[1]), Vector2(c[0], c[1]))
					var r: float = lerpf(a[3], c[3], dt.y) * 0.5 - 0.6
					v = maxf(v, smoothstep(0.6, -0.8, dt.x - r) * 0.85)
			paved[i] = v


func _in_town(p: Vector2) -> bool:
	return town.has_point(p) and p.y > town.position.y + 0.3


func _in_ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	var e := Vector2((p.x - c.x) / r.x, (p.y - c.y) / r.y).length()
	return 1.0 - smoothstep(0.85, 1.0, e)


# --- ground -----------------------------------------------------------------


func terrain_color(builder: Object, x: int, y: int) -> Color:
	if not prepared:
		_prepare(builder)
	var i: int = b.idx(x, y)
	var s: float = b.sd_walk[i]
	var pv: float = b.sd_pool[i]
	var n1: float = b.noise2.get_noise_2d(x, y) * 0.5 + 0.5
	var n2: float = b.noise.get_noise_2d(x * 2.3 + 40.0, y * 2.3) * 0.5 + 0.5
	var p := Vector2(x, y)
	var c: Color
	var wet := 0.12
	if _in_town(p):
		var earth := Color(0.29, 0.26, 0.23)
		var ash := Color(0.2, 0.185, 0.17).lerp(Color(0.28, 0.25, 0.21), n2)
		ash = ash.lerp(Color(0.085, 0.08, 0.075), smoothstep(0.62, 0.8, n1) * 0.8)
		c = earth.lerp(ash, smoothstep(-0.3, 1.2, s))
		var close := _in_ellipse(p, close_c, close_r * 1.15)
		if close > 0.0:
			var grass := Color(0.24, 0.25, 0.14).lerp(Color(0.33, 0.29, 0.17), n2)
			c = c.lerp(grass.lerp(Color(0.24, 0.19, 0.14), n1 * 0.4), close)
		var cr := _in_ellipse(p, crater_c, crater_r * 1.25)
		if cr > 0.0:
			var burnt := Color(0.07, 0.07, 0.085).lerp(Color(0.12, 0.12, 0.14), n2)
			c = c.lerp(burnt, cr)
			wet = maxf(wet, cr * 0.45)
		if s < 0.0:
			wet = maxf(wet, 0.22 + 0.15 * n1)
	else:
		var grass := Color(0.4, 0.35, 0.2).lerp(Color(0.27, 0.28, 0.15), n1)
		var bracken := Color(0.36, 0.19, 0.09)
		c = grass.lerp(bracken, smoothstep(0.55, 0.78, n2) * smoothstep(0.0, 2.0, s) * 0.85)
		var trodden := Color(0.27, 0.21, 0.15).lerp(Color(0.21, 0.17, 0.13), n2)
		c = c.lerp(trodden, smoothstep(0.8, -0.8, s))
		if s < 0.0:
			wet = 0.2 + 0.2 * n1
	if pv < 2.0:
		var t := smoothstep(2.0, -0.2, pv)
		c = c.lerp(Color(0.1, 0.085, 0.07), t)
		wet = maxf(wet, t)
	c.a = wet
	return c


func terrain_uv2(builder: Object, x: int, y: int) -> Vector2:
	if not prepared:
		_prepare(builder)
	var i: int = b.idx(x, y)
	var p := Vector2(x, y)
	var scorch := 0.0
	if _in_town(p):
		var s: float = b.sd_walk[i]
		scorch = 0.08 + smoothstep(0.0, 3.0, s) * 0.35
		for f in fire_pts:
			scorch = maxf(scorch, (1.0 - smoothstep(3.0, 10.0, p.distance_to(f))) * 0.85)
		scorch = maxf(scorch, _in_ellipse(p, crater_c, crater_r * 1.3) * 0.9)
	return Vector2(paved[i], scorch)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# Cold, smoky dusk over a burning city: the sky darker and bluer than the
	# wood's, a dull rose-grey band where smoke catches the last light.
	sky.sky_top_color = Color(0.09, 0.1, 0.16)
	sky.sky_horizon_color = Color(0.4, 0.35, 0.37)
	sky.ground_horizon_color = Color(0.24, 0.22, 0.23)
	env.ambient_light_color = Color(0.44, 0.43, 0.5)
	env.ambient_light_energy = 0.8
	env.tonemap_exposure = 1.18
	env.fog_light_color = Color(0.34, 0.33, 0.37)
	env.fog_density = 0.0022
	env.volumetric_fog_density = 0.0075
	env.volumetric_fog_albedo = Color(0.52, 0.51, 0.55)
	env.adjustment_saturation = 0.9
	env.adjustment_contrast = 1.08
	sun.rotation_degrees = Vector3(-17.0, -80.0, 0.0)
	sun.light_color = Color(0.84, 0.78, 0.8)
	sun.light_energy = 0.85


# --- build ------------------------------------------------------------------


func build(builder: Object) -> void:
	if not prepared:
		_prepare(builder)
	rng.seed = int(b.z["seed"]) + 500
	var mats := {
		"stone": _shader_mat(CITY_STONE, "city_stone"),
		"fire": _glow_mat("city_fire", Color(1.0, 0.4, 0.13), 4.0),
		"ember": _glow_mat("city_ember", Color(0.9, 0.3, 0.1), 1.3),
		"glass": _shader_mat(STAR_GLASS, "star_glass"),
	}
	lm = LANDMARKS.new(self, mats)
	var holder: Node = b.add(b.zroot, Node3D.new(), "City")
	var props: Node = b.add(b.zroot, Node3D.new(), "Props")
	_mark_keep_clear()
	_build_walls()
	lm.call("build_all", props)
	_plan_houses()
	for h in houses:
		_build_house(h)
	_scatter_street_debris()
	_scatter_rubble()
	_flush_chunks(holder, mats)
	_build_foliage()
	b.call("_build_waypoint_stone", props)


func _shader_mat(path: String, res_name: String) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	return b.save_res(m, res_name)


func _glow_mat(res_name: String, col: Color, energy: float) -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 1.0
	return b.save_res(m, res_name)


## The SurfaceTool of the 40 m chunk that holds plan point p, for one material.
func st_at(kind: String, p: Vector2) -> SurfaceTool:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not chunks.has(key):
		chunks[key] = {}
	var c: Dictionary = chunks[key]
	if not c.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		c[kind] = st
	return c[kind]


func _flush_chunks(holder: Node, mats: Dictionary) -> void:
	for key in chunks:
		var c: Dictionary = chunks[key]
		var mesh := ArrayMesh.new()
		for kind in ["stone", "fire", "ember", "glass"]:
			if c.has(kind):
				(c[kind] as SurfaceTool).commit(mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, mats[kind])
		b.save_res(mesh, "city_%d_%d" % [key.x, key.y])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		b.add(holder, mi, "Chunk_%d_%d" % [key.x, key.y])


## Most a wall at plan point (x, y) may rise before it hides walkable floor.
func cap_at(x: float, y: float) -> float:
	return float(b.call("_view_clearance", x, y)) * TAN_PITCH - 0.25


func ground(x: float, y: float) -> float:
	return float(b.h_at(x, y))


# --- occupancy (house plots, walls, landmarks never overlap) ---------------


func _occ_get(x: float, y: float) -> bool:
	var xi := roundi(x)
	var yi := roundi(y)
	if xi < b.bx0 or xi > b.bx1 or yi < b.by0 or yi > b.by1:
		return true
	return occ[b.idx(xi, yi)] != 0


func _occ_set(x: float, y: float) -> void:
	var xi := roundi(x)
	var yi := roundi(y)
	if xi >= b.bx0 and xi <= b.bx1 and yi >= b.by0 and yi <= b.by1:
		occ[b.idx(xi, yi)] = 1


func _mark_keep_clear() -> void:
	for kc in city.get("keep_clear", []):
		var r: float = kc[2]
		for yy in range(int(kc[1] - r), int(kc[1] + r) + 1):
			for xx in range(int(kc[0] - r), int(kc[0] + r) + 1):
				if Vector2(xx, yy).distance_to(Vector2(kc[0], kc[1])) <= r:
					_occ_set(xx, yy)


# --- walls and mural towers -------------------------------------------------


func _build_walls() -> void:
	var tc := town.get_center()
	for wall in city["walls"]:
		var pts: Array = wall["points"]
		var full: float = wall["height"]
		var thick: float = wall["thickness"]
		var broken: Array = wall.get("broken_ends", [false, false])
		var a := Vector2(pts[0][0], pts[0][1])
		var c := Vector2(pts[pts.size() - 1][0], pts[pts.size() - 1][1])
		for si in range(pts.size() - 1):
			var p0 := Vector2(pts[si][0], pts[si][1])
			var p1 := Vector2(pts[si + 1][0], pts[si + 1][1])
			var dir := (p1 - p0).normalized()
			var side := Vector2(dir.y, -dir.x)
			# Battlements go on the outer edge, away from the town.
			var out_sign := 1.0 if (p0 + side * 4.0).distance_to(tc) > p0.distance_to(tc) else -1.0
			var n := ceili(p0.distance_to(p1) / 2.0)
			for k in range(n):
				var q0 := p0.lerp(p1, float(k) / n)
				var q1 := p0.lerp(p1, float(k + 1) / n)
				_wall_piece(q0, q1, side, thick, full, out_sign, a, c, broken)
				for d in [-thick * 0.5 - 0.6, thick * 0.5 + 0.6]:
					_occ_set((q0.x + q1.x) * 0.5 + side.x * d, (q0.y + q1.y) * 0.5 + side.y * d)
				_occ_set((q0.x + q1.x) * 0.5, (q0.y + q1.y) * 0.5)
	for tw in city.get("towers", []):
		_mural_tower(Vector2(tw[0], tw[1]))


func _wall_piece(
	q0: Vector2,
	q1: Vector2,
	side: Vector2,
	thick: float,
	full: float,
	out_sign: float,
	end_a: Vector2,
	end_b: Vector2,
	broken: Array
) -> void:
	var mid := (q0 + q1) * 0.5
	var cap := 99.0
	for q in [q0, q1]:
		for dd in [-0.5, 0.5]:
			var pp: Vector2 = q + side * thick * dd
			cap = minf(cap, cap_at(pp.x, pp.y))
	var h := minf(full, cap)
	var ruined := h < full - 0.1
	# A breach or a slighted stretch: the wall steps down towards a broken end.
	for e in range(2):
		if broken[e]:
			var dist := mid.distance_to(end_a if e == 0 else end_b)
			h = minf(h, lerpf(1.2, full, smoothstep(0.0, 7.0, dist)))
			ruined = ruined or dist < 7.0
	h = maxf(h, 2.6)
	var g := minf(ground(q0.x, q0.y), ground(q1.x, q1.y))
	var l := q0.distance_to(q1)
	var dir := (q1 - q0) / maxf(l, 0.001)
	var xf := Transform3D(Basis(Vector3.UP, atan2(dir.y, dir.x)), w3(mid.x, mid.y, g))
	var st := st_at("stone", mid)
	var hl := h - (rng.randf() * 1.4 if ruined else 0.0)
	var hr := h - (rng.randf() * 1.4 if ruined else 0.0)
	# A battered base: the bottom metre is a little thicker.
	KIT.column(
		st,
		xf,
		-l * 0.5,
		l * 0.5,
		-thick * 0.5 - 0.25,
		thick * 0.5 + 0.25,
		-1.5,
		0.9,
		0.9,
		STONE_DARK,
		STONE_DARK
	)
	KIT.column(st, xf, -l * 0.5, l * 0.5, -thick * 0.5, thick * 0.5, 0.0, hl, hr, STONE, STONE_DARK)
	if not ruined and h >= full - 0.1:
		# Irish stepped merlons along the outer edge, a wall-walk behind them.
		var zo := out_sign * (thick * 0.5 - 0.3)
		for m in range(2):
			var x0 := -l * 0.5 + m * l * 0.5 + 0.15
			var mh := 0.9 if rng.randf() > 0.15 else 0.35
			KIT.column(st, xf, x0, x0 + 0.65, zo - 0.3, zo + 0.3, h, h + mh, h + mh, STONE, STONE)
			KIT.column(
				st,
				xf,
				x0 + 0.1,
				x0 + 0.55,
				zo - 0.3,
				zo + 0.3,
				h + mh,
				h + mh + 0.3,
				h + mh + 0.3,
				STONE,
				STONE
			)


func _mural_tower(p: Vector2) -> void:
	var cap := 99.0
	for dx in [-3.5, 3.5]:
		for dy in [-3.5, 3.5]:
			cap = minf(cap, cap_at(p.x + dx, p.y + dy))
	var h := clampf(cap, 3.0, 11.5)
	var ruined := cap < 11.0
	var g := ground(p.x, p.y)
	var xf := Transform3D(Basis(), w3(p.x, p.y, g))
	var st := st_at("stone", p)
	for i in range(4):
		var x0 := -3.4 + i * 1.7
		var t := h - (rng.randf() * 2.5 if ruined else 0.0)
		KIT.column(st, xf, x0, x0 + 1.7, -3.4, 3.4, -1.5, t, t, STONE, STONE_DARK)
	# Loops and a doorway on the faces the camera sees (south and east).
	for k in range(int(h / 3.0)):
		var y := 2.0 + k * 3.0
		KIT.quad(
			st,
			xf * Vector3(-0.12, y, 3.42),
			xf * Vector3(0.12, y, 3.42),
			xf * Vector3(0.12, y + 0.9, 3.42),
			xf * Vector3(-0.12, y + 0.9, 3.42),
			OPENING,
			xf.basis * Vector3.BACK
		)
		KIT.quad(
			st,
			xf * Vector3(3.42, y, -0.12),
			xf * Vector3(3.42, y, 0.12),
			xf * Vector3(3.42, y + 0.9, 0.12),
			xf * Vector3(3.42, y + 0.9, -0.12),
			OPENING,
			xf.basis * Vector3.RIGHT
		)
	if not ruined:
		for s in range(4):
			var basis := Basis(Vector3.UP, s * PI * 0.5)
			for m in range(4):
				var x0 := -3.2 + m * 1.7
				KIT.column(
					st,
					Transform3D(basis, xf.origin),
					x0,
					x0 + 0.8,
					2.9,
					3.4,
					h,
					h + 1.0,
					h + 1.0,
					STONE,
					STONE
				)
	for yy in range(-4, 5):
		for xx in range(-4, 5):
			_occ_set(p.x + xx, p.y + yy)


# --- houses -----------------------------------------------------------------


func _grad(p: Vector2) -> Vector2:
	var sx: float = b.field_at(b.sd_walk, p.x + 1, p.y) - b.field_at(b.sd_walk, p.x - 1, p.y)
	var sy: float = b.field_at(b.sd_walk, p.x, p.y + 1) - b.field_at(b.sd_walk, p.x, p.y - 1)
	var g := Vector2(sx, sy)
	return g.normalized() if g.length() > 0.01 else Vector2(0, 1)


## Plan corners and inner samples of a plot: front edge centre p, facing f.
func _plot_samples(p: Vector2, f: Vector2, w: float, d: float) -> Array:
	var r := Vector2(-f.y, f.x)
	var out := []
	var nx := maxi(2, ceili(w))
	var nz := maxi(2, ceili(d))
	for i in range(nx + 1):
		for j in range(nz + 1):
			out.append(p + r * (-w * 0.5 + w * i / nx) - f * (d * j / nz))
	return out


func _plot_free(samples: Array) -> bool:
	for q in samples:
		var s: float = b.field_at(b.sd_walk, q.x, q.y)
		if s < 0.4 or b.field_at(b.sd_pool, q.x, q.y) < 1.5:
			return false
		if not _in_town(q) or q.x < town.position.x + 3.0 or q.x > town.end.x - 3.0:
			return false
		if q.y < town.position.y + 2.2 or _occ_get(q.x, q.y):
			return false
	return true


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = t


func _plan_houses() -> void:
	# Street fronts first: every cell just behind a street edge is a candidate.
	var front := []
	var back := []
	for y in range(int(town.position.y) + 2, int(town.end.y) - 1):
		for x in range(int(town.position.x) + 2, int(town.end.x) - 1):
			var s: float = b.field_at(b.sd_walk, x, y)
			if s >= 0.7 and s < 1.7:
				front.append(Vector2(x, y))
			elif s > 5.0 and (x + y) % 3 == 0:
				back.append(Vector2(x + rng.randf_range(-1, 1), y + rng.randf_range(-1, 1)))
	_shuffle(front)
	_shuffle(back)
	for p in front:
		_try_house(p, true)
	for p in back:
		_try_house(p, false)
	print("city: %d houses" % houses.size())


func _try_house(p: Vector2, on_street: bool) -> void:
	var g := _grad(p)
	var f := -g
	var s: float = b.field_at(b.sd_walk, p.x, p.y)
	var fp := p - f * (0.9 - s) if on_street else p
	var w := rng.randf_range(6.0, 8.6) if on_street else rng.randf_range(5.0, 7.5)
	var d := rng.randf_range(7.5, 10.5) if on_street else rng.randf_range(5.0, 8.0)
	var samples := _plot_samples(fp, f, w, d)
	while not _plot_free(samples):
		d -= 1.5
		if d < 4.5:
			w -= 1.2
			d = 7.0
			if w < 4.5:
				return
		samples = _plot_samples(fp, f, w, d)
	var cap := 99.0
	for q in samples:
		cap = minf(cap, cap_at(q.x, q.y))
	for q in _plot_samples(fp, f, w + 1.0, d + 0.6):
		_occ_set(q.x, q.y)
	var h := {
		"p": fp,
		"f": f,
		"w": w,
		"d": d,
		"cap": cap,
		"street": on_street,
		"burning": 0,
		"render": RENDERS[rng.randi() % RENDERS.size()]
	}
	var centre := fp - f * d * 0.5
	for fpt in fire_pts:
		if centre.distance_to(fpt) < 6.5 or fp.distance_to(fpt) < 4.5:
			h["burning"] = 2
	var r := rng.randf()
	if cap < 1.8:
		h["kind"] = "stub"
	elif cap < 5.2 or (not on_street and r < 0.55):
		h["kind"] = "gutted"
	elif on_street and cap > 13.0 and w > 6.8 and r < 0.1 and h["burning"] == 0:
		h["kind"] = "tower"
	elif r < 0.22 and h["burning"] == 0:
		h["kind"] = "roofed"
	elif r < 0.4:
		h["kind"] = "jettied"
	else:
		h["kind"] = "burned"
	if h["kind"] in ["burned", "jettied"] and h["burning"] == 0 and rng.randf() < 0.2:
		h["burning"] = 1
	houses.append(h)


func _build_house(h: Dictionary) -> void:
	var p: Vector2 = h["p"]
	var f: Vector2 = h["f"]
	var w: float = h["w"]
	var d: float = h["d"]
	var cap: float = h["cap"]
	var kind: String = h["kind"]
	var g := ground(p.x, p.y)
	for q in [p - f * d, p + Vector2(-f.y, f.x) * w * 0.5, p - Vector2(-f.y, f.x) * w * 0.5]:
		g = minf(g, ground(q.x, q.y))
	var xf := Transform3D(Basis(Vector3.UP, atan2(f.x, -f.y)), w3(p.x, p.y, g))
	var centre := p - f * d * 0.5
	var st := st_at("stone", centre)
	var glow_kind: String = ["", "ember", "fire"][h["burning"]]
	var glow: SurfaceTool = st_at(glow_kind, centre) if glow_kind != "" else null
	var face: Color = h["render"] if rng.randf() < 0.6 else STONE
	var hw := 0.0
	var ridge := 0.0
	var jag := 0.0
	match kind:
		"stub":
			hw = clampf(cap, 0.5, 1.8) * rng.randf_range(0.5, 1.0)
			jag = hw * 0.6
		"gutted":
			hw = minf(cap, rng.randf_range(2.6, 5.0))
			jag = 1.6
		"tower":
			hw = minf(cap, rng.randf_range(12.0, 14.5))
		_:
			hw = minf(cap - 1.0, rng.randf_range(5.6, 7.2))
			ridge = minf(cap, hw + w * 0.45)
			jag = 0.0 if kind == "roofed" else 0.5
	hw = maxf(hw, 0.4)
	if kind == "tower":
		_tower_house(st, glow, xf, w, d, hw, face)
		return
	var stepped := rng.randf() < 0.3
	var t := 0.55
	_house_wall_front(st, xf, w, 0.0, -t, hw, ridge, jag, stepped, face)
	_house_wall_front(st, xf, w, -d + t, -d, hw, ridge, jag * 1.5 + 0.3, stepped, STONE)
	for sx in [-1.0, 1.0]:
		var nz := maxi(1, ceili(d / 1.6))
		for k in range(nz):
			var z0 := -d + d * k / nz
			var z1 := -d + d * (k + 1) / nz
			var top := hw - rng.randf() * jag
			var x0: float = sx * w * 0.5 - (t if sx > 0 else 0.0)
			KIT.column(st, xf, x0, x0 + t, z0, z1, -1.5, top, top, STONE, STONE_DARK)
	if kind != "stub":
		_house_openings(st, glow, xf, w, d, hw, kind)
		_quoins(st, xf, w, hw)
		if h["street"] and hw > 4.0:
			_street_colour(st, xf, w, hw)
	if kind == "jettied":
		_jetty(st, glow, xf, w, hw, h["burning"] > 0)
	if ridge > hw + 0.3:
		if kind == "roofed":
			_roof(st, xf, w, d, hw, ridge, 1.0)
		else:
			if rng.randf() < 0.3:
				_roof(st, xf, w, d, hw, ridge, rng.randf_range(0.3, 0.55))
			_rafters(st, xf, w, d, hw, ridge)
	if kind != "roofed":
		var inner := []
		for k in range(int(w * d / 6.0)):
			inner.append(
				(
					xf
					* Vector3(
						rng.randf_range(-w * 0.4, w * 0.4), 0.1, rng.randf_range(-d + 0.8, -0.8)
					)
				)
			)
		for v in inner:
			KIT.rock(st, v, Vector3(0.45, 0.3, 0.4) * rng.randf_range(0.6, 1.6), STONE_DARK, rng)
		if h["burning"] == 2:
			for k in range(6):
				var v := (
					xf
					* Vector3(
						rng.randf_range(-w * 0.3, w * 0.3), 0.15, rng.randf_range(-d + 1.0, -1.0)
					)
				)
				KIT.rock(glow, v, Vector3(0.35, 0.15, 0.3), FIRE_OUT, rng)


## Front or back wall from z_front..z_back, rising to a gable at the middle.
func _house_wall_front(
	st: SurfaceTool,
	xf: Transform3D,
	w: float,
	z_front: float,
	z_back: float,
	hw: float,
	ridge: float,
	jag: float,
	stepped: bool,
	col: Color
) -> void:
	var n := maxi(4, ceili(w / 0.9))
	for k in range(n):
		var x0 := -w * 0.5 + w * k / n
		var x1 := -w * 0.5 + w * (k + 1) / n
		var hl := hw
		var hr := hw
		if ridge > hw:
			hl = hw + (ridge - hw) * (1.0 - absf(x0) / (w * 0.5))
			hr = hw + (ridge - hw) * (1.0 - absf(x1) / (w * 0.5))
			if stepped:
				hl = maxf(hl, hr)
				hr = hl
		var cut := rng.randf() * jag
		KIT.column(st, xf, x0, x1, z_back, z_front, -1.5, hl - cut, hr - cut, col, STONE_DARK)


func _house_openings(
	st: SurfaceTool, glow: SurfaceTool, xf: Transform3D, w: float, d: float, hw: float, kind: String
) -> void:
	var z := 0.03
	var fwd := xf.basis * Vector3.BACK
	var lit := glow != null
	# Ground floor: a wide arched shop opening and a door.
	var sx := -w * 0.22
	_opening(st, glow, xf, Vector3(sx - 0.95, 0.0, z), 1.9, minf(2.3, hw - 0.4), true, fwd, lit)
	_opening(
		st, glow, xf, Vector3(w * 0.25 - 0.5, 0.0, z), 1.0, minf(2.1, hw - 0.4), true, fwd, lit
	)
	if hw > 4.6:
		var y := 3.4
		while y + 1.2 < hw - 0.2:
			for wx in [-w * 0.24, w * 0.24]:
				_opening(st, glow, xf, Vector3(wx - 0.38, y, z), 0.76, 1.15, false, fwd, lit)
				# Hood moulding over the window.
				KIT.box(
					st,
					xf,
					Vector3(wx, y + 1.25, 0.08),
					Vector3(1.0, 0.1, 0.14),
					Color(0.48, 0.45, 0.4, 0.0)
				)
			y += 2.6
	# One window per storey on each side wall (the camera sees one of them).
	if hw > 3.0 and kind != "gutted":
		for sgn in [-1.0, 1.0]:
			var side := xf.basis * Vector3(sgn, 0, 0)
			var x: float = sgn * (w * 0.5 + 0.03)
			var y2 := 1.0
			while y2 + 1.1 < hw:
				var zc := -d * 0.5
				var a: Vector3 = xf * Vector3(x, y2, zc - 0.35)
				var bb: Vector3 = xf * Vector3(x, y2, zc + 0.35)
				var c: Vector3 = xf * Vector3(x, y2 + 1.0, zc + 0.35)
				var dd: Vector3 = xf * Vector3(x, y2 + 1.0, zc - 0.35)
				KIT.quad(glow if lit else st, a, bb, c, dd, FIRE_IN if lit else OPENING, side)
				y2 += 2.6


func _opening(
	st: SurfaceTool,
	glow: SurfaceTool,
	xf: Transform3D,
	o: Vector3,
	w: float,
	h: float,
	arched: bool,
	fwd: Vector3,
	lit: bool
) -> void:
	var target := glow if lit else st
	var low := FIRE_IN if lit else OPENING
	var high := FIRE_OUT if lit else OPENING
	var a: Vector3 = xf * o
	var b2: Vector3 = xf * (o + Vector3(w, 0, 0))
	var spring := h - (w * 0.45 if arched else 0.0)
	var c: Vector3 = xf * (o + Vector3(w, spring, 0))
	var d: Vector3 = xf * (o + Vector3(0, spring, 0))
	KIT.quad(target, a, b2, c, d, low, fwd)
	if arched:
		KIT.tri(target, d, c, xf * (o + Vector3(w * 0.5, h, 0)), high, fwd)
	# Dressed jambs: lighter stone round the opening.
	var jamb := Color(0.5, 0.47, 0.42, 1.0)
	KIT.box(st, xf, o + Vector3(-0.09, spring * 0.5, 0.02), Vector3(0.18, spring, 0.1), jamb)
	KIT.box(st, xf, o + Vector3(w + 0.09, spring * 0.5, 0.02), Vector3(0.18, spring, 0.1), jamb)


## Colour on the street fronts (concept: madder, woad and saffron awnings, the
## Black Queen's night-blue banners): a cloth pentice over the shop opening on
## some houses, a banner hung from the upper floor on a few.
func _street_colour(st: SurfaceTool, xf: Transform3D, w: float, hw: float) -> void:
	var r := rng.randf()
	if r < 0.3:
		var cloth: Color = [
			Color(0.5, 0.15, 0.1, 0.0), Color(0.17, 0.24, 0.4, 0.0), Color(0.62, 0.46, 0.13, 0.0)
		][rng.randi() % 3]
		var x0 := -w * 0.22 - 1.3
		var x1 := -w * 0.22 + 1.3
		var a := xf * Vector3(x0, 2.75, 0.05)
		var b2 := xf * Vector3(x1, 2.75, 0.05)
		var c := xf * Vector3(x1, 2.3, 1.1)
		var d := xf * Vector3(x0, 2.3, 1.1)
		var up := xf.basis * Vector3(0, 1, 0.4)
		KIT.quad(st, a, b2, c, d, cloth, up)
		KIT.quad(st, a, b2, c, d, cloth * 0.55, -up)
	elif r < 0.42 and hw > 6.0:
		var x := w * 0.24 + 0.9
		var top := hw - 0.6
		var fwd := xf.basis * Vector3.BACK
		var nb := Color(0.07, 0.09, 0.2, 0.0)
		var gilt := Color(0.52, 0.42, 0.2, 0.0)
		KIT.beam(
			st,
			xf * Vector3(x - 0.6, top, 0.12),
			xf * Vector3(x + 0.6, top, 0.12),
			0.06,
			Color(0.1, 0.09, 0.08, 0.0)
		)
		KIT.quad(
			st,
			xf * Vector3(x - 0.5, top, 0.1),
			xf * Vector3(x + 0.5, top, 0.1),
			xf * Vector3(x + 0.5, top - 2.6, 0.1),
			xf * Vector3(x - 0.5, top - 3.0, 0.1),
			nb,
			fwd
		)
		for sx in [-0.5, 0.5]:
			KIT.quad(
				st,
				xf * Vector3(x + sx - 0.05, top, 0.11),
				xf * Vector3(x + sx + 0.05, top, 0.11),
				xf * Vector3(x + sx + 0.05, top - 2.7, 0.11),
				xf * Vector3(x + sx - 0.05, top - 2.7, 0.11),
				gilt,
				fwd
			)


func _quoins(st: SurfaceTool, xf: Transform3D, w: float, hw: float) -> void:
	var y := 0.0
	var k := 0
	while y < hw - 0.5:
		var long := 0.62 if k % 2 == 0 else 0.34
		for sx in [-1.0, 1.0]:
			var x: float = sx * (w * 0.5 - long * 0.5 + 0.02)
			KIT.box(
				st,
				xf,
				Vector3(x, y + 0.2, 0.02),
				Vector3(long, 0.36, 0.08),
				Color(0.5, 0.48, 0.44, 1.0)
			)
		y += 0.42
		k += 1


func _jetty(
	st: SurfaceTool, glow: SurfaceTool, xf: Transform3D, w: float, hw: float, burnt: bool
) -> void:
	## Timber-framed upper storey jettied 0.5 m over the stone ground floor.
	var y0 := 3.2
	var z := 0.5
	var plaster := LIMEWASH if not burnt else Color(0.3, 0.29, 0.27, 0.0)
	var wood := TIMBER if not burnt else CHAR
	var fwd := xf.basis * Vector3.BACK
	KIT.column(st, xf, -w * 0.5 - 0.1, w * 0.5 + 0.1, 0.0, z, y0, hw, hw, plaster, plaster)
	KIT.beam(
		st,
		xf * Vector3(-w * 0.5 - 0.15, y0, z + 0.06),
		xf * Vector3(w * 0.5 + 0.15, y0, z + 0.06),
		0.24,
		wood
	)
	KIT.beam(
		st, xf * Vector3(-w * 0.5, hw, z + 0.06), xf * Vector3(w * 0.5, hw, z + 0.06), 0.2, wood
	)
	var nposts := maxi(3, int(w / 1.2))
	for k in range(nposts + 1):
		var x := -w * 0.5 + w * k / nposts
		KIT.beam(st, xf * Vector3(x, y0, z + 0.05), xf * Vector3(x, hw, z + 0.05), 0.16, wood)
		if k < nposts and k % 2 == 0:
			var x2 := -w * 0.5 + w * (k + 1) / nposts
			KIT.beam(
				st,
				xf * Vector3(x, y0 + 0.2, z + 0.05),
				xf * Vector3(x2, (y0 + hw) * 0.5, z + 0.05),
				0.12,
				wood
			)
	# Brackets under the jetty and leaded lattice windows.
	for x in [-w * 0.4, 0.0, w * 0.4]:
		KIT.beam(st, xf * Vector3(x, y0 - 0.7, 0.05), xf * Vector3(x, y0, z), 0.14, wood)
	for wx in [-w * 0.25, w * 0.25]:
		_opening(
			st, glow, xf, Vector3(wx - 0.5, y0 + 0.9, z + 0.08), 1.0, 1.0, false, fwd, glow != null
		)


func _roof(
	st: SurfaceTool, xf: Transform3D, w: float, d: float, hw: float, ridge: float, part: float
) -> void:
	## Slate roof, ridge running back from the gable. `part` < 1 leaves only
	## the front of the roof (the rest fell in).
	var z0 := 0.35
	var z1 := -d * part - 0.35
	for sx in [-1.0, 1.0]:
		var e0: Vector3 = xf * Vector3(sx * (w * 0.5 + 0.3), hw - 0.2, z0)
		var e1: Vector3 = xf * Vector3(sx * (w * 0.5 + 0.3), hw - 0.2, z1)
		var r0: Vector3 = xf * Vector3(0, ridge + 0.1, z0)
		var r1: Vector3 = xf * Vector3(0, ridge + 0.1, z1)
		var out := xf.basis * Vector3(sx, 1.0, 0)
		KIT.quad(st, e0, e1, r1, r0, SLATE, out)
		KIT.quad(st, e0, r0, r1, e1, Color(0.1, 0.09, 0.08, 0.0), -out)


func _rafters(
	st: SurfaceTool, xf: Transform3D, w: float, d: float, hw: float, ridge: float
) -> void:
	var z := -0.6
	while z > -d + 0.6:
		for sx in [-1.0, 1.0]:
			if rng.randf() < 0.45:
				continue
			var t := 1.0 if rng.randf() < 0.6 else rng.randf_range(0.3, 0.7)
			var a := Vector3(sx * w * 0.5, hw - 0.1, z)
			var c := a.lerp(Vector3(0, ridge, z), t)
			KIT.beam(st, xf * a, xf * c, 0.16, CHAR)
		z -= 1.1
	if rng.randf() < 0.6:
		KIT.beam(
			st,
			xf * Vector3(0, ridge - 0.1, -0.4),
			xf * Vector3(0, ridge - 0.4, -d * rng.randf_range(0.4, 0.9)),
			0.2,
			CHAR
		)


func _tower_house(
	st: SurfaceTool, glow: SurfaceTool, xf: Transform3D, w: float, d: float, h: float, face: Color
) -> void:
	var t := 0.8
	KIT.column(st, xf, -w * 0.5, w * 0.5, -t, 0.0, -1.5, h, h, face, STONE_DARK)
	KIT.column(st, xf, -w * 0.5, w * 0.5, -d, -d + t, -1.5, h, h, STONE, STONE_DARK)
	KIT.column(st, xf, -w * 0.5, -w * 0.5 + t, -d, 0.0, -1.5, h, h, STONE, STONE_DARK)
	KIT.column(st, xf, w * 0.5 - t, w * 0.5, -d, 0.0, -1.5, h, h, STONE, STONE_DARK)
	var fwd := xf.basis * Vector3.BACK
	_opening(st, glow, xf, Vector3(-0.5, 0.0, 0.03), 1.0, 2.2, true, fwd, false)
	var y := 4.0
	while y < h - 2.0:
		_opening(st, glow, xf, Vector3(-0.3, y, 0.03), 0.6, 1.0, false, fwd, false)
		y += 3.2
	# Irish stepped battlements on all four sides and a corner bartizan.
	for s in range(4):
		var basis := xf.basis * Basis(Vector3.UP, s * PI * 0.5)
		var half := w * 0.5 if s % 2 == 0 else d * 0.5
		var o := xf.origin + xf.basis * Vector3(0, 0, -d * 0.5)
		var nm := int(half * 2.0 / 1.4)
		for m in range(nm):
			var x0 := -half + m * 1.4 + 0.2
			var mxf := Transform3D(basis, o)
			KIT.column(st, mxf, x0, x0 + 0.7, half - 0.5, half, h, h + 0.8, h + 0.8, STONE, STONE)
			KIT.column(
				st,
				mxf,
				x0 + 0.12,
				x0 + 0.58,
				half - 0.5,
				half,
				h + 0.8,
				h + 1.1,
				h + 1.1,
				STONE,
				STONE
			)
	KIT.prism(st, xf, Vector3(w * 0.5, h - 2.2, 0.0), 0.5, 0.9, 2.2, 8, STONE, STONE)
	KIT.prism(st, xf, Vector3(w * 0.5, h, 0.0), 0.9, 0.9, 1.4, 8, STONE, STONE)


# --- rubble, debris and foliage ---------------------------------------------


func _scatter_rubble() -> void:
	## Fallen stone along the house fronts and in the plots, charred beams.
	var step := 1.6
	var y := town.position.y + 1.0
	while y < town.end.y - 1.0:
		var x := town.position.x + 1.0
		while x < town.end.x - 1.0:
			var px := x + rng.randf_range(-0.7, 0.7)
			var py := y + rng.randf_range(-0.7, 0.7)
			x += step
			var s: float = b.field_at(b.sd_walk, px, py)
			if s < -0.6 or s > 6.0 or b.field_at(b.sd_pool, px, py) < 1.0:
				continue
			var near_edge := s < 1.2
			if rng.randf() > (0.55 if near_edge else 0.25):
				continue
			var st := st_at("stone", Vector2(px, py))
			var c := w3(px, py, ground(px, py))
			var size := rng.randf_range(0.15, 0.45) if s < 0.2 else rng.randf_range(0.25, 0.8)
			for k in range(rng.randi_range(1, 4)):
				var o := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
				var col := STONE_DARK.lerp(STONE, rng.randf())
				if rng.randf() < 0.12:
					col = RENDERS[rng.randi() % RENDERS.size()]
				KIT.rock(st, c + o, Vector3(size, size * 0.6, size * 0.8), col, rng)
			if s > 0.4 and rng.randf() < 0.12:
				var a := c + Vector3(rng.randf_range(-1, 1), 0.15, rng.randf_range(-1, 1))
				var yaw := rng.randf() * TAU
				var e := (
					a
					+ (
						Vector3(cos(yaw), rng.randf_range(0.0, 0.8), sin(yaw))
						* rng.randf_range(1.5, 3.5)
					)
				)
				KIT.beam(st, a, e, 0.2, CHAR)
		y += step


func _scatter_street_debris() -> void:
	## What the townsfolk dropped: casks, crocks, sacks, baskets, boards, by the
	## house fronts, never in the middle of a street.
	var cloth := [
		Color(0.45, 0.14, 0.1, 0.0),
		Color(0.16, 0.22, 0.38, 0.0),
		Color(0.6, 0.45, 0.14, 0.0),
		Color(0.44, 0.37, 0.25, 0.0),
	]
	for k in range(500):
		var px := rng.randf_range(town.position.x, town.end.x)
		var py := rng.randf_range(town.position.y, town.end.y)
		var s: float = b.field_at(b.sd_walk, px, py)
		if s < -1.4 or s > -0.2:
			continue
		var st := st_at("stone", Vector2(px, py))
		var c := w3(px, py, ground(px, py))
		var r := rng.randf()
		if r < 0.35:
			KIT.prism(
				st,
				Transform3D(Basis(), c),
				Vector3.ZERO,
				0.3,
				0.27,
				0.75,
				8,
				TIMBER,
				Color(0.32, 0.24, 0.16, 0.0)
			)
		elif r < 0.6:
			KIT.rock(
				st, c + Vector3(0, 0.2, 0), Vector3(0.32, 0.25, 0.28), cloth[rng.randi() % 4], rng
			)
		elif r < 0.8:
			var crock := Color(0.42, 0.28, 0.18, 0.0)
			KIT.prism(st, Transform3D(Basis(), c), Vector3.ZERO, 0.16, 0.12, 0.35, 7, crock, crock)
		else:
			var yaw := rng.randf() * TAU
			var e := c + Vector3(cos(yaw), 0.05, sin(yaw)) * rng.randf_range(0.8, 1.8)
			KIT.beam(st, c + Vector3(0, 0.05, 0), e, 0.12, TIMBER)


func _build_foliage() -> void:
	## Outside the walls: winter grass, dead bracken and a few bare thorn trees,
	## each kept below the camera rule. Inside: weeds on the burned plots.
	var holder: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var grass: Mesh = b.call(
		"_blades_mesh",
		"winter_grass",
		Color(0.36, 0.32, 0.18),
		Color(0.27, 0.26, 0.15),
		26,
		0.55,
		0.35,
		4201
	)
	var bracken: Mesh = b.call(
		"_blades_mesh",
		"dead_bracken",
		Color(0.36, 0.17, 0.07),
		Color(0.26, 0.13, 0.06),
		20,
		0.8,
		0.45,
		4202
	)
	var weeds: Mesh = b.call(
		"_blades_mesh",
		"ash_weeds",
		Color(0.24, 0.24, 0.14),
		Color(0.3, 0.27, 0.16),
		14,
		0.4,
		0.25,
		4203
	)
	var thorn: Mesh = b.call("_snag_mesh", 4204, 5.5)
	var thorn2: Mesh = b.call("_snag_mesh", 4205, 4.0)
	rng.seed = int(b.z["seed"]) + 600
	var gx := []
	var bx := []
	var wx := []
	var tx := []
	var t2 := []
	var y: float = b.by0 + 0.5
	while y < b.by1 - 0.5:
		var x: float = b.bx0 + 0.5
		while x < b.bx1 - 0.5:
			var px := x + rng.randf_range(-0.6, 0.6)
			var py := y + rng.randf_range(-0.6, 0.6)
			x += 1.3
			var s: float = b.field_at(b.sd_walk, px, py)
			if (
				b.field_at(b.sd_pool, px, py) < 0.6
				or _occ_get(px, py) and _in_town(Vector2(px, py))
			):
				continue
			var xf: Transform3D = b.call(
				"_ground_xf", px, py, rng.randf_range(0.7, 1.3), rng.randf() * TAU, 0.05
			)
			if _in_town(Vector2(px, py)):
				if s > -0.5 and rng.randf() < 0.18:
					wx.append(xf)
				continue
			if s > 0.2:
				if rng.randf() < 0.55:
					gx.append(xf)
				elif rng.randf() < 0.5:
					bx.append(xf)
				if s > 4.0 and rng.randf() < 0.012:
					var clear := cap_at(px, py)
					if clear > 6.0:
						tx.append(xf)
					elif clear > 4.4:
						t2.append(xf)
			elif s > -1.2 and rng.randf() < 0.25:
				gx.append(xf)
		y += 1.3
	b.call("_scatter", holder, "WinterGrass", grass, gx, false)
	b.call("_scatter", holder, "DeadBracken", bracken, bx, false)
	b.call("_scatter", holder, "AshWeeds", weeds, wx, false)
	b.call("_scatter", holder, "ThornTree", thorn, tx)
	b.call("_scatter", holder, "ThornTreeSmall", thorn2, t2)


# --- atmosphere ---------------------------------------------------------------


func build_atmosphere(builder: Object, holder: Node) -> void:
	if not prepared:
		_prepare(builder)
	for l in b.z["lights"]:
		var why := String(l["why"])
		var x: float = l["pos"][0]
		var y: float = l["pos"][1]
		var g := ground(x, y)
		var name := why.replace(" ", "_").replace(",", "").replace("-", "_")
		if why.begins_with("house fire") or why.contains("arcade"):
			var top := g + 6.5
			_p(
				holder,
				"Flame_" + name,
				w3(x, y, g + 1.5),
				Vector3(1.4, 0.8, 1.4),
				70,
				Color(1.0, 0.42, 0.12),
				5.0,
				0.9,
				Vector3(0, 1.6, 0),
				0.7
			)
			_p(
				holder,
				"Embers_" + name,
				w3(x, y, g + 2.5),
				Vector3(1.6, 0.6, 1.6),
				40,
				Color(1.0, 0.5, 0.18),
				6.0,
				3.5,
				Vector3(0.2, 1.6, 0),
				0.05
			)
			_p(
				holder,
				"SmokeGlow_" + name,
				w3(x, y, top),
				Vector3(1.4, 0.6, 1.4),
				14,
				Color(0.6, 0.22, 0.08, 0.35),
				1.4,
				2.4,
				Vector3(0, 1.4, 0),
				2.4
			)
			_p(
				holder,
				"Smoke_" + name,
				w3(x, y, top + 2.0),
				Vector3(1.6, 0.8, 1.6),
				22,
				Color(0.12, 0.11, 0.11, 0.5),
				0.1,
				8.0,
				Vector3(0.5, 1.6, 0),
				3.4
			)
		elif why.contains("embers") or why.begins_with("brazier"):
			_p(
				holder,
				"Embers_" + name,
				w3(x, y, g + 0.6),
				Vector3(0.5, 0.2, 0.5),
				30,
				Color(1.0, 0.5, 0.18),
				6.0,
				2.5,
				Vector3(0, 1.2, 0),
				0.04
			)
			if why.begins_with("brazier"):
				_p(
					holder,
					"Flame_" + name,
					w3(x, y, g + 1.15),
					Vector3(0.22, 0.05, 0.22),
					50,
					Color(1.0, 0.42, 0.12),
					8.0,
					0.6,
					Vector3(0, 1.0, 0),
					0.2
				)
	# Star-glass motes rising from the crater and round the great mass.
	_p(
		holder,
		"StarMotes_crater",
		w3(crater_c.x, crater_c.y, ground(crater_c.x, crater_c.y) + 1.5),
		Vector3(crater_r.x, 1.5, crater_r.y),
		140,
		Color(0.62, 0.76, 1.0),
		3.0,
		6.0,
		Vector3(0, 0.35, 0),
		0.05
	)
	for lmk in b.z["landmarks"]:
		var px: float = lmk["pos"][0]
		var py: float = lmk["pos"][1]
		if lmk["kind"] == "star_glass_mass":
			_p(
				holder,
				"StarMotes_" + lmk["id"],
				w3(px, py, ground(px, py) + 8.0),
				Vector3(9, 8, 6),
				160,
				Color(0.62, 0.76, 1.0),
				3.0,
				7.0,
				Vector3(0, 0.4, 0),
				0.07
			)
		elif lmk["kind"] in ["splinters", "shard_field"]:
			# Lantern Moths (neutral, VFX only) drawn to the shards.
			_p(
				holder,
				"Moths_" + lmk["id"],
				w3(px, py, ground(px, py) + 1.2),
				Vector3(2.2, 0.8, 2.2),
				12,
				Color(0.86, 0.84, 0.74),
				1.4,
				4.0,
				Vector3(0.5, 0.2, 0.4),
				0.07
			)
	# Falling ash over every chunk with streets in it.
	var done := {}
	var y: float = b.by0
	while y < b.by1:
		var x: float = b.bx0
		while x < b.bx1:
			if b.field_at(b.sd_walk, x, y) <= 0.0:
				var key := Vector2i(floori(x / 20.0), floori(y / 20.0))
				if not done.has(key):
					done[key] = true
					var cx := key.x * 20.0 + 10.0
					var cy := key.y * 20.0 + 10.0
					_p(
						holder,
						"Ash_%d_%d" % [key.x, key.y],
						w3(cx, cy, ground(cx, cy) + 6.0),
						Vector3(11, 5, 11),
						90,
						Color(0.6, 0.58, 0.55, 0.85),
						0.35,
						9.0,
						Vector3(0.35, -0.55, 0.15),
						0.05
					)
			x += 4.0
		y += 4.0


func _p(
	holder: Node,
	name: String,
	pos: Vector3,
	box: Vector3,
	amount: int,
	col: Color,
	emit: float,
	life: float,
	vel: Vector3,
	size: float
) -> void:
	## Like build_zone.gd's _particles, but with a soft round sprite, so flames,
	## smoke and ash read as puffs and flakes, never as square blocks.
	b.call("_particles", holder, name, pos, box, amount, col, emit, life, vel, size)
	var p := holder.get_node(name) as GPUParticles3D
	var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	m.albedo_texture = _soft_sprite()
	var pm := p.process_material as ParticleProcessMaterial
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft


func _soft_sprite() -> Texture2D:
	if _sprite == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_sprite = b.save_res(t, "soft_sprite")
	return _sprite
