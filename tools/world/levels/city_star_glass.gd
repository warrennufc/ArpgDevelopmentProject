extends RefCounted
## Star-glass and crater set pieces for the Act 4 city, and the mesh helpers every
## landmark shares (World & Levels tool, not shipped). city_landmarks.gd extends
## this with the landmarks of the road, the walls and the town. Original work.

const FACADE := preload("res://tools/world/levels/city_facade.gd")
const ROOMS := preload("res://tools/world/levels/city_rooms.gd")
const KIT := preload("res://tools/world/levels/city_kit.gd")

const CITY_STONE_LIT := "res://assets/shaders/world/city_stone_lit.gdshader"
const STONE := Color(0.4, 0.38, 0.35, 1.0)
const STONE_DARK := Color(0.27, 0.25, 0.23, 1.0)
const RUBBLE_CORE := Color(0.17, 0.155, 0.145, 1.0)
const CROSS_STONE := Color(0.44, 0.43, 0.39, 1.0)
const IRON := Color(0.1, 0.095, 0.09, 0.0)
const TIMBER := Color(0.2, 0.14, 0.09, 0.0)
const CHAR := Color(0.06, 0.05, 0.045, 0.0)
const OPENING := Color(0.03, 0.028, 0.026, 0.0)
const LINEN := Color(0.6, 0.57, 0.5, 0.0)
const BRONZE := Color(0.15, 0.125, 0.08, 0.0)
const NIGHT_BLUE := Color(0.07, 0.09, 0.2, 0.0)
const GILT := Color(0.52, 0.42, 0.2, 0.0)
const AWNINGS := [
	Color(0.48, 0.14, 0.1, 0.0), Color(0.16, 0.22, 0.38, 0.0), Color(0.6, 0.45, 0.13, 0.0)
]
const FIRE_IN := Color(1.0, 0.62, 0.3, 0.0)
const COAL := Color(1.0, 0.4, 0.1, 0.0)
const GLASS_VEIN := Color(1.0, 1.0, 1.0, 1.0)

var d: RefCounted  # the city dresser
var b: Object  # the zone builder
var mats: Dictionary
var rng := RandomNumberGenerator.new()
var st: SurfaceTool
var fire: SurfaceTool
var glass: SurfaceTool
var lit: SurfaceTool
var origin := Vector2.ZERO
var g0 := 0.0
## This landmark's stone opens before the hero (city_stone_gate.gdshader).
var opens := false


func _init(dresser: RefCounted, materials: Dictionary) -> void:
	d = dresser
	b = dresser.get("b")
	mats = materials
	rng.seed = int(b.z["seed"]) + 700


## Local point for plan offset (dx, dy) from the landmark, h above its ground.
func lp(dx: float, dy: float, h: float) -> Vector3:
	return Vector3(dx, h, -dy)


## Local point standing on the ground at plan offset (dx, dy).
func gp(dx: float, dy: float, h := 0.0) -> Vector3:
	return Vector3(dx, d.call("ground", origin.x + dx, origin.y + dy) - g0 + h, -dy)


func _begin(at: Vector2) -> void:
	# Each landmark, tent, post and crystal rolls its own dice (see `deal`).
	if d.has_method("deal"):
		d.call("deal", 20, at.x, at.y, rng)
	origin = at
	g0 = d.call("ground", at.x, at.y)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	fire = null
	glass = null
	lit = null
	opens = false


func _fire() -> SurfaceTool:
	if fire == null:
		fire = SurfaceTool.new()
		fire.begin(Mesh.PRIMITIVE_TRIANGLES)
	return fire


## Stone that a fire inside shines on (city_facade.gd).
func _lit() -> SurfaceTool:
	if lit == null:
		lit = SurfaceTool.new()
		lit.begin(Mesh.PRIMITIVE_TRIANGLES)
		if not mats.has("stone_lit"):
			mats["stone_lit"] = d.call("_shader_mat", CITY_STONE_LIT, "city_stone_lit")
	return lit


func _glass() -> SurfaceTool:
	if glass == null:
		glass = SurfaceTool.new()
		glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	return glass


func _end(props: Node, name: String, block: float) -> void:
	var mesh := ArrayMesh.new()
	var parts := [[st, "stone_gate" if opens else "stone"], [fire, "fire"], [glass, "glass"]]
	parts.append([lit, "stone_lit"])
	for pr in parts:
		if pr[0] != null:
			var before := mesh.get_surface_count()
			(pr[0] as SurfaceTool).commit(mesh)
			# A tool nothing was drawn with adds no surface: leave the last one its own.
			if mesh.get_surface_count() > before:
				mesh.surface_set_material(mesh.get_surface_count() - 1, mats[pr[1]])
	if mesh.get_surface_count() == 0:
		return
	b.save_res(mesh, "mesh_lm_%s" % name)
	var shape: Shape3D = null
	var sxf := Transform3D.IDENTITY
	if block > 0.0:
		shape = b.call("_cyl", block, 3.0)
		sxf = Transform3D(Basis(), Vector3(0, 1.5, 0))
	var xf := Transform3D(Basis(), Vector3(origin.x, g0, -origin.y))
	b.call("_prop_body", props, "LM_%s" % name, mesh, xf, shape, sxf)


func _crystal_capped(
	t: SurfaceTool, base: Vector3, dir: Vector3, length: float, radius: float, vein: float
) -> void:
	dir = dir.normalized()
	var tip := base + dir * length
	var cap: float = d.call("cap_at", origin.x + tip.x, origin.y - tip.z)
	var rise := tip.y - base.y
	if rise > cap and rise > 0.01:
		length *= maxf(cap, 0.4) / rise
	KIT.crystal(
		t, base, dir, length, minf(radius, length * 0.22), Color(vein, 0, 0, 1), rng.randf() * TAU
	)


func _lm_star_glass_mass() -> void:
	## The star-glass grown where the star fell: huge dark crystals leaning out
	## from one heart, the tallest at the back so they hide nothing.
	for k in range(22):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 9.0)
		var p := Vector2(cos(a), sin(a)) * r
		var out := Vector3(p.x, 0, -p.y).normalized() if r > 0.5 else Vector3.ZERO
		var dir := out * rng.randf_range(0.25, 0.8) + Vector3.UP
		if dir.z > 0.35:
			dir.z = 0.35
		var length := rng.randf_range(9.0, 26.0) * (1.0 - r / 14.0)
		_crystal_capped(
			_glass(),
			gp(p.x, p.y, -0.5),
			dir,
			length,
			rng.randf_range(1.4, 3.4),
			rng.randf_range(0.5, 1.0)
		)
	for k in range(30):
		var a := rng.randf() * TAU
		var r := rng.randf_range(6.0, 14.0)
		var p := Vector2(cos(a), sin(a)) * r
		var dir := Vector3(p.x, 0, -p.y).normalized() * rng.randf_range(0.4, 1.2) + Vector3.UP
		_crystal_capped(
			_glass(),
			gp(p.x, p.y, -0.2),
			dir,
			rng.randf_range(1.5, 6.0),
			rng.randf_range(0.3, 0.9),
			rng.randf_range(0.3, 1.0)
		)


func _lm_shard_field() -> void:
	for k in range(90):
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.5, 15.0)
		var p := Vector2(cos(a) * r, sin(a) * r * 0.75)
		var dir := Vector3(p.x, 0, -p.y).normalized() * rng.randf_range(0.2, 0.8) + Vector3.UP
		_crystal_capped(
			_glass(),
			gp(p.x, p.y, -0.05),
			dir,
			rng.randf_range(0.25, 1.1),
			0.12,
			rng.randf_range(0.5, 1.0)
		)
	# Heaved, blackened ground round the shards.
	for k in range(60):
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.0, 15.0)
		KIT.rubble(
			st,
			gp(cos(a) * r, sin(a) * r * 0.75, 0.05),
			Vector3(0.3, 0.12, 0.25),
			Color(0.12, 0.12, 0.14, 1.0),
			rng
		)


func _lm_splinters() -> void:
	## Splinters breaking up through the setts, the stones heaved round them.
	for k in range(14):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 2.6)
		var p := Vector2(cos(a), sin(a)) * r
		var dir := Vector3(p.x, 0, -p.y).normalized() * 0.6 + Vector3.UP
		_crystal_capped(
			_glass(),
			gp(p.x, p.y, -0.05),
			dir,
			rng.randf_range(0.25, 1.0),
			0.12,
			rng.randf_range(0.2, 0.8)
		)
	for k in range(18):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.4, 3.2)
		KIT.rubble(
			st,
			gp(cos(a) * r, sin(a) * r, 0.05),
			Vector3(0.18, 0.1, 0.14),
			Color(0.3, 0.28, 0.25, 1.0),
			rng
		)


func _crater_rim(props: Node) -> void:
	## Crystals round the crater's edge, off the walkable floor, leaning out.
	var cc: Vector2 = d.get("crater_c")
	var cr: Vector2 = d.get("crater_r")
	_begin(cc)
	for k in range(70):
		var a := rng.randf() * TAU
		var e := rng.randf_range(1.12, 1.6)
		var p := Vector2(cos(a) * cr.x * e, sin(a) * cr.y * e)
		if b.field_at(b.sd_walk, cc.x + p.x, cc.y + p.y) < 0.8:
			continue
		var dir := Vector3(p.x, 0, -p.y).normalized() * rng.randf_range(0.3, 0.9) + Vector3.UP
		_crystal_capped(
			_glass(),
			gp(p.x, p.y, -0.3),
			dir,
			rng.randf_range(1.5, 11.0),
			rng.randf_range(0.3, 1.4),
			rng.randf_range(0.3, 1.0)
		)
	_end(props, "crater_rim", 0.0)


func _obstacles(props: Node) -> void:
	## Cover crystals standing on the crater floor; each has a collider and a
	## navmesh hole (layout "obstacles").
	var i := 0
	for o in b.z.get("obstacles", []):
		_begin(Vector2(o[0], o[1]))
		var r: float = o[2]
		for k in range(4):
			var a := TAU * k / 4.0 + rng.randf()
			var p := Vector2(cos(a), sin(a)) * r * 0.45
			var dir := Vector3(p.x, 0, -p.y).normalized() * 0.35 + Vector3.UP
			KIT.crystal(
				_glass(),
				gp(p.x, p.y, -0.2),
				dir,
				rng.randf_range(1.4, 2.8),
				r * 0.4,
				Color(rng.randf_range(0.5, 1.0), 0, 0, 1),
				rng.randf() * TAU
			)
		_end(props, "shard_cover_%02d" % i, r)
		i += 1


## The front of a hall, in the plane z = 0, with real openings (city_facade.gd) and what is
## left in them; `burning` puts the fire inside.
func _front(
	tops: Array, holes: Array, face: Color, burning: bool, foot: float, thick: float
) -> void:
	var lit_stone := _lit() if burning else null
	var wall: RefCounted = FACADE.new(st, lit_stone, Transform3D(), face, STONE_DARK)
	wall.set("foot", foot)
	wall.set("thick", thick)
	wall.call("build", tops, holes)
	var its_seed := hash(Vector2(origin.x + float(tops[0][0]), origin.y))
	ROOMS.new(st, _fire() if burning else null, lit_stone, "hall", its_seed).fill(wall)
	for cut: Array in wall.get("openings"):
		var spring: float = FACADE.springing(cut)
		if spring - float(cut[2]) < 0.3:
			continue  # too low for jambs: they lay beside it like crumbs
		var middle := (spring + float(cut[2])) * 0.5
		for x: float in [cut[0] - 0.09, cut[1] + 0.09]:
			var jamb := Vector3(0.18, spring - float(cut[2]), 0.1)
			KIT.box(st, Transform3D(), Vector3(x, middle, 0.02), jamb, Color(0.5, 0.47, 0.42, 1.0))
