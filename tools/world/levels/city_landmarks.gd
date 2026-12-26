extends RefCounted
## Landmarks of the Act 4 city (World & Levels tool, not shipped), one builder
## per layout landmark "kind", matched to the Rathsolas concept packs:
## docs/art/inspiration/2026-12-20-act4-rathsolas-approach and
## 2026-12-21-act4-rathsolas-high-street. Each landmark becomes Props/LM_<id>, a
## node at the landmark's ground point whose mesh is built in local space
## (local +Z faces plan south, toward the camera side). Landmarks with a
## "block" radius get a collider; the navmesh already leaves them a hole.

const KIT := preload("res://tools/world/levels/city_kit.gd")

const STONE := Color(0.4, 0.38, 0.35, 1.0)
const STONE_DARK := Color(0.27, 0.25, 0.23, 1.0)
const CROSS_STONE := Color(0.44, 0.43, 0.39, 1.0)
const IRON := Color(0.1, 0.095, 0.09, 0.0)
const TIMBER := Color(0.2, 0.14, 0.09, 0.0)
const CHAR := Color(0.06, 0.05, 0.045, 0.0)
const OPENING := Color(0.03, 0.028, 0.026, 0.0)
const LINEN := Color(0.6, 0.57, 0.5, 0.0)
const BRONZE := Color(0.36, 0.27, 0.15, 0.0)
const NIGHT_BLUE := Color(0.07, 0.09, 0.2, 0.0)
const GILT := Color(0.52, 0.42, 0.2, 0.0)
const AWNINGS := [
	Color(0.48, 0.14, 0.1, 0.0), Color(0.16, 0.22, 0.38, 0.0), Color(0.6, 0.45, 0.13, 0.0)
]
const FIRE_IN := Color(1.0, 0.62, 0.3, 0.0)
const GLASS_VEIN := Color(1.0, 1.0, 1.0, 1.0)

var d: RefCounted  # the city dresser
var b: Object  # the zone builder
var mats: Dictionary
var rng := RandomNumberGenerator.new()
var st: SurfaceTool
var fire: SurfaceTool
var glass: SurfaceTool
var origin := Vector2.ZERO
var g0 := 0.0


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
	origin = at
	g0 = d.call("ground", at.x, at.y)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	fire = null
	glass = null


func _fire() -> SurfaceTool:
	if fire == null:
		fire = SurfaceTool.new()
		fire.begin(Mesh.PRIMITIVE_TRIANGLES)
	return fire


func _glass() -> SurfaceTool:
	if glass == null:
		glass = SurfaceTool.new()
		glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	return glass


func _end(props: Node, name: String, block: float) -> void:
	var mesh := ArrayMesh.new()
	var parts := [[st, "stone"], [fire, "fire"], [glass, "glass"]]
	for pr in parts:
		if pr[0] != null:
			(pr[0] as SurfaceTool).commit(mesh)
			if mesh.get_surface_count() > 0:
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


func build_all(props: Node) -> void:
	for l in b.z["landmarks"]:
		var at := Vector2(l["pos"][0], l["pos"][1])
		var kind: String = l["kind"]
		if not has_method("_lm_" + kind):
			continue
		_begin(at)
		call("_lm_" + kind)
		_end(props, String(l["id"]), float(l.get("block", 0.0)))
	_crater_rim(props)
	_obstacles(props)


# --- the approach -------------------------------------------------------------


func _lm_wayside_cross() -> void:
	KIT.box(st, Transform3D(), gp(0, 0, 0.2), Vector3(1.0, 0.6, 0.8), STONE_DARK)
	var lean := Transform3D(Basis(Vector3(0, 0, 1), 0.12), gp(0, 0, 0.45))
	KIT.box(st, lean, Vector3(0, 1.5, 0), Vector3(0.36, 3.0, 0.24), CROSS_STONE)
	KIT.box(st, lean, Vector3(0, 2.35, 0), Vector3(1.5, 0.3, 0.24), CROSS_STONE)
	for k in range(10):
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		var p0 := lean * Vector3(cos(a0) * 0.55, 2.35 + sin(a0) * 0.55, 0)
		var p1 := lean * Vector3(cos(a1) * 0.55, 2.35 + sin(a1) * 0.55, 0)
		KIT.beam(st, p0, p1, 0.14, CROSS_STONE)
	KIT.box(st, lean, Vector3(0, 3.1, 0), Vector3(0.5, 0.3, 0.3), CROSS_STONE)


func _lm_cart() -> void:
	## Dropped on its axle where a wheel came off; the load burned to embers.
	var tilt := Transform3D(Basis(Vector3(0, 0, 1), 0.24) * Basis(Vector3.UP, 0.5), gp(0, 0, 0.5))
	KIT.box(st, tilt, Vector3.ZERO, Vector3(1.5, 0.12, 2.8), TIMBER)
	for sx in [-0.72, 0.72]:
		KIT.box(st, tilt, Vector3(sx, 0.25, 0), Vector3(0.08, 0.4, 2.8), TIMBER)
	var wheel := Transform3D(
		tilt.basis * Basis(Vector3(0, 0, 1), PI * 0.5), tilt * Vector3(0.85, 0.05, 0.1)
	)
	KIT.prism(st, wheel, Vector3(0, -0.05, 0), 0.55, 0.55, 0.1, 12, TIMBER, TIMBER)
	KIT.prism(st, Transform3D(), gp(-1.7, -0.9, 0.0), 0.55, 0.55, 0.1, 12, TIMBER, TIMBER)
	KIT.beam(st, tilt * Vector3(-0.5, 0, 1.4), gp(-0.9, -2.9, 0.05), 0.1, TIMBER)
	KIT.beam(st, tilt * Vector3(0.5, 0, 1.4), gp(0.2, -3.0, 0.05), 0.1, TIMBER)
	for k in range(9):
		var v := tilt * Vector3(rng.randf_range(-0.6, 0.6), 0.15, rng.randf_range(-1.2, 1.2))
		KIT.rock(_fire(), v, Vector3(0.22, 0.08, 0.2), FIRE_IN, rng)
		KIT.rock(st, v + Vector3(0, 0.05, 0.2), Vector3(0.2, 0.08, 0.2), CHAR, rng)
	for k in range(4):
		KIT.rock(
			st,
			gp(rng.randf_range(1.0, 2.2), rng.randf_range(-1.5, 1.5), 0.2),
			Vector3(0.32, 0.25, 0.3),
			Color(0.44, 0.37, 0.25, 0.0),
			rng
		)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), gp(2.0, 0.8, 0.3)),
		Vector3.ZERO,
		0.3,
		0.3,
		0.75,
		8,
		TIMBER,
		TIMBER
	)


func _lm_biers() -> void:
	for k in range(2):
		var o := gp(k * 1.4, k * 0.3, 0.05)
		var yaw := Transform3D(Basis(Vector3.UP, 0.3 + k * 0.2), o)
		KIT.box(st, yaw, Vector3.ZERO, Vector3(0.95, 0.08, 2.0), TIMBER)
		var size := Vector3(0.34, 0.22, 0.85) if k == 0 else Vector3(0.24, 0.17, 0.5)
		KIT.rock(st, yaw * Vector3(0, 0.2, 0), size, LINEN, rng)
		KIT.rock(st, yaw * Vector3(0, 0.28, -0.75 if k == 0 else -0.45), size * 0.38, LINEN, rng)


func _lm_gibbet() -> void:
	KIT.box(st, Transform3D(), gp(0, 0, 0.25), Vector3(1.0, 0.5, 1.0), STONE_DARK)
	KIT.beam(st, gp(0, 0, 0.3), gp(0, 0, 4.4), 0.28, TIMBER)
	KIT.beam(st, gp(0, 0, 4.1), gp(1.8, 0, 4.1), 0.22, TIMBER)
	KIT.beam(st, gp(0, 0, 3.2), gp(0.9, 0, 4.1), 0.14, TIMBER)
	var c := gp(1.6, 0, 2.2)
	KIT.beam(st, gp(1.6, 0, 4.0), c + Vector3(0, 1.0, 0), 0.05, IRON)
	for k in range(6):
		var a := TAU * k / 6.0
		var o := Vector3(cos(a) * 0.36, 0, sin(a) * 0.36)
		KIT.beam(st, c + o + Vector3(0, -0.9, 0), c + o + Vector3(0, 1.0, 0), 0.04, IRON)
		var o2 := Vector3(cos(a + TAU / 6.0) * 0.36, 0, sin(a + TAU / 6.0) * 0.36)
		KIT.beam(st, c + o + Vector3(0, -0.9, 0), c + o2 + Vector3(0, -0.9, 0), 0.04, IRON)
		KIT.beam(st, c + o + Vector3(0, 1.0, 0), c + o2 + Vector3(0, 1.0, 0), 0.04, IRON)
	for k in range(4):
		KIT.rock(
			st,
			c + Vector3(rng.randf_range(-0.2, 0.2), -0.8 + k * 0.1, rng.randf_range(-0.2, 0.2)),
			Vector3(0.12, 0.05, 0.08),
			Color(0.62, 0.6, 0.55, 0.0),
			rng
		)


func _lm_burned_camp() -> void:
	for k in range(14):
		var a := TAU * k / 14.0
		KIT.rock(
			st, gp(cos(a) * 1.1, sin(a) * 1.1, 0.05), Vector3(0.22, 0.12, 0.2), STONE_DARK, rng
		)
	for k in range(10):
		KIT.rock(
			_fire(),
			gp(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), 0.04),
			Vector3(0.18, 0.06, 0.16),
			FIRE_IN,
			rng
		)
	for k in range(3):
		var a := 0.6 + k * 0.4
		KIT.beam(st, gp(3.0 + cos(a), 1.8 + sin(a), 0.0), gp(3.4, 2.4, 2.2), 0.12, CHAR)
	KIT.beam(st, gp(2.2, 3.0, 0.1), gp(5.0, 0.8, 0.1), 0.14, CHAR)
	var cloth := [
		Color(0.45, 0.14, 0.1, 0.0), Color(0.16, 0.22, 0.38, 0.0), Color(0.44, 0.37, 0.25, 0.0)
	]
	for k in range(7):
		var p := Vector2(rng.randf_range(-4, 4), rng.randf_range(-3.5, 3.5))
		if p.length() < 1.8:
			continue
		KIT.rock(st, gp(p.x, p.y, 0.15), Vector3(0.35, 0.18, 0.28), cloth[k % 3], rng)
	KIT.prism(st, Transform3D(), gp(-0.2, 0.3, 0.0), 0.32, 0.4, 0.42, 9, IRON, IRON)


# --- the walls ----------------------------------------------------------------


func _lm_barbican() -> void:
	## Two drum towers (the east one broken), a gate block with the portcullis
	## jammed half up, the Black Queen's banner rotting on the west drum.
	var west := Vector2(-5.8, -2.5)
	var east := Vector2(5.8, -2.5)
	var cap_w: float = d.call("cap_at", origin.x + west.x - 3.4, origin.y + west.y + 3.4)
	var hw := clampf(cap_w, 6.0, 12.5)
	KIT.prism(
		st, Transform3D(), lp(west.x, west.y, -1.5), 3.6, 3.3, hw + 1.5, 14, STONE, STONE_DARK
	)
	for k in range(7):
		var a := TAU * (k + 0.5) / 7.0
		var c := lp(west.x + cos(a) * 3.0, west.y + sin(a) * 3.0, hw)
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, -a), c),
			Vector3(0, 0.45, 0),
			Vector3(0.6, 0.9, 1.0),
			STONE
		)
	var tops := []
	for k in range(14):
		tops.append(5.2 + rng.randf() * 2.4 + (1.5 if k in [3, 4, 5] else 0.0))
	KIT.prism(
		st, Transform3D(), lp(east.x, east.y, -1.5), 3.6, 3.4, 8.0, 14, STONE, STONE_DARK, tops
	)
	for k in range(26):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 2.6)
		KIT.rock(
			st,
			lp(east.x + cos(a) * r, east.y + sin(a) * r, 5.0 + rng.randf() * 0.6),
			Vector3(0.5, 0.3, 0.45),
			STONE_DARK,
			rng
		)
	# Gate block: piers either side of the 3.2 m passage, a shallow lintel.
	var gh := minf(hw - 1.5, 8.5)
	KIT.column(st, Transform3D(), -3.5, -1.7, 4.4, -3.2, -1.5, gh, gh, STONE, STONE_DARK)
	KIT.column(st, Transform3D(), 1.7, 3.5, 4.4, -3.2, -1.5, gh, gh, STONE, STONE_DARK)
	KIT.column(st, Transform3D(), -1.7, 1.7, 4.4, 3.2, 4.5, gh, gh, STONE, STONE_DARK)
	KIT.tri(st, lp(-1.7, 3.15, 4.5), lp(1.7, 3.15, 4.5), lp(0, 3.15, 3.6), OPENING, Vector3.BACK)
	# Portcullis jammed at 2.7 m, one bar bent down.
	for k in range(9):
		var x := -1.55 + k * 0.39
		var bot := 2.7 if k != 6 else 1.6
		KIT.beam(st, lp(x, 3.6, bot), lp(x, 3.6, 4.5), 0.07, IRON)
	for y in [2.9, 3.6, 4.3]:
		KIT.beam(st, lp(-1.6, 3.6, y), lp(1.6, 3.6, y), 0.06, IRON)
	KIT.beam(st, lp(0.79, 3.6, 2.7), lp(1.3, 4.6, 1.2), 0.06, IRON)
	# Armorial plaque over the arch and the banner on the west drum.
	KIT.box(
		st,
		Transform3D(),
		lp(0, 4.45, gh - 1.8),
		Vector3(1.2, 1.0, 0.1),
		Color(0.5, 0.47, 0.41, 0.0)
	)
	var bx := west.x
	var by := west.y - 3.55
	KIT.quad(
		st,
		lp(bx - 0.65, by, hw - 0.6),
		lp(bx + 0.65, by, hw - 0.6),
		lp(bx + 0.65, by, hw - 4.0),
		lp(bx - 0.65, by, hw - 4.6),
		NIGHT_BLUE,
		Vector3.BACK
	)
	KIT.beam(st, lp(bx - 0.8, by + 0.05, hw - 0.55), lp(bx + 0.8, by + 0.05, hw - 0.55), 0.08, IRON)
	for sx in [-0.65, 0.65]:
		KIT.quad(
			st,
			lp(bx + sx - 0.06, by - 0.01, hw - 0.6),
			lp(bx + sx + 0.06, by - 0.01, hw - 0.6),
			lp(bx + sx + 0.06, by - 0.01, hw - 4.3),
			lp(bx + sx - 0.06, by - 0.01, hw - 4.3),
			GILT,
			Vector3.BACK
		)
	# The torn-off gate leaf lying on the causeway.
	KIT.box(
		st,
		Transform3D(Basis(Vector3.UP, 0.35), gp(1.6, -10.0, 0.08)),
		Vector3.ZERO,
		Vector3(1.7, 0.12, 3.0),
		TIMBER
	)


func _lm_breach() -> void:
	## A mound of core rubble and earth filling the fosse, dressed blocks in it.
	for k in range(420):
		var dx := rng.randf_range(-8.5, 8.5)
		var dy := rng.randf_range(-12.0, 9.0)
		var wx := origin.x + dx
		var wy := origin.y + dy
		var s: float = b.field_at(b.sd_walk, wx, wy)
		var r := rng.randf_range(0.15, 0.35) if s < -1.0 else rng.randf_range(0.3, 1.1)
		if s > 4.0:
			continue
		var col := STONE_DARK.lerp(STONE, rng.randf())
		if rng.randf() < 0.15:
			KIT.box(
				st,
				Transform3D(
					(
						Basis(Vector3.UP, rng.randf() * TAU)
						* Basis(Vector3(1, 0, 0), rng.randf_range(-0.4, 0.4))
					),
					gp(dx, dy, r * 0.3)
				),
				Vector3.ZERO,
				Vector3(r * 1.6, r * 0.8, r),
				STONE
			)
		else:
			KIT.rock(st, gp(dx, dy, r * 0.25), Vector3(r, r * 0.6, r * 0.85), col, rng)


# --- the High Street and the square -------------------------------------------


func _lm_stall() -> void:
	var awning: Color = AWNINGS[rng.randi() % AWNINGS.size()]
	var yaw := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), gp(0, 0))
	for p in [Vector2(-1.25, 0.7), Vector2(1.25, 0.7), Vector2(-1.25, -0.7), Vector2(1.25, -0.7)]:
		KIT.beam(
			st,
			yaw * Vector3(p.x, 0, p.y),
			yaw * Vector3(p.x, 2.1 if p.y > 0 else 2.45, p.y),
			0.1,
			TIMBER
		)
	KIT.box(st, yaw, Vector3(0, 0.9, 0), Vector3(2.6, 0.08, 1.3), TIMBER)
	KIT.quad(
		st,
		yaw * Vector3(-1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.5, -0.85),
		yaw * Vector3(-1.45, 2.5, -0.85),
		awning,
		yaw.basis * Vector3(0, 1, 0.3)
	)
	KIT.quad(
		st,
		yaw * Vector3(-1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.1, 0.95),
		yaw * Vector3(1.45, 2.5, -0.85),
		yaw * Vector3(-1.45, 2.5, -0.85),
		awning * 0.6,
		-(yaw.basis * Vector3(0, 1, 0.3))
	)
	var goods := [
		Color(0.66, 0.6, 0.48, 0.0),
		Color(0.48, 0.15, 0.1, 0.0),
		Color(0.2, 0.28, 0.14, 0.0),
		Color(0.5, 0.46, 0.36, 0.0)
	]
	for k in range(12):
		KIT.rock(
			st,
			yaw * Vector3(rng.randf_range(-1.1, 1.1), 1.0, rng.randf_range(-0.5, 0.5)),
			Vector3(0.1, 0.08, 0.1),
			goods[rng.randi() % 4],
			rng
		)
	for k in range(2):
		KIT.prism(st, yaw, Vector3(-1.9 + k * 3.8, 0, 0.3), 0.3, 0.27, 0.75, 8, TIMBER, TIMBER)


func _lm_stall_smashed() -> void:
	## Smashed by the death coach: boards scattered along the line of its charge.
	var awning: Color = AWNINGS[rng.randi() % AWNINGS.size()]
	for k in range(9):
		var a := gp(rng.randf_range(-2.2, 2.2), rng.randf_range(-1.5, 1.5), 0.06)
		var yaw := rng.randf() * TAU
		KIT.beam(
			st, a, a + Vector3(cos(yaw), 0.02, sin(yaw)) * rng.randf_range(0.8, 2.2), 0.1, TIMBER
		)
	KIT.quad(
		st,
		gp(-1.4, -0.8, 0.05),
		gp(1.2, -1.1, 0.05),
		gp(1.6, 0.7, 0.35),
		gp(-1.0, 0.9, 0.1),
		awning,
		Vector3.UP
	)
	KIT.beam(st, gp(-1.2, 0.6), gp(-1.2, 0.6, 0.9), 0.1, TIMBER)
	KIT.beam(st, gp(1.2, 0.6), gp(1.4, 0.9, 1.3), 0.1, TIMBER)
	for k in range(10):
		KIT.rock(
			st,
			gp(rng.randf_range(-2.5, 2.5), rng.randf_range(-2, 2), 0.06),
			Vector3(0.1, 0.08, 0.1),
			Color(0.66, 0.6, 0.48, 0.0),
			rng
		)


func _lm_market_cross() -> void:
	## Stepped base of worn blocks, socket stone, chamfered shaft, a little
	## gabled tabernacle head; votive candles all over the steps.
	var radii := [2.6, 2.1, 1.6, 1.1]
	for k in range(4):
		KIT.prism(
			st,
			Transform3D(Basis(Vector3.UP, PI / 8.0)),
			Vector3(0, -0.3 + k * 0.32, 0),
			radii[k],
			radii[k] - 0.05,
			0.32 + (0.3 if k == 0 else 0.0),
			8,
			CROSS_STONE,
			CROSS_STONE
		)
	KIT.box(st, Transform3D(), Vector3(0, 1.3, 0), Vector3(0.85, 0.6, 0.85), CROSS_STONE)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3.UP, PI / 8.0)),
		Vector3(0, 1.6, 0),
		0.2,
		0.15,
		3.6,
		8,
		CROSS_STONE,
		CROSS_STONE
	)
	KIT.box(st, Transform3D(), Vector3(0, 5.55, 0), Vector3(0.62, 0.8, 0.62), CROSS_STONE)
	for k in range(4):
		var basis := Basis(Vector3.UP, k * PI * 0.5)
		KIT.quad(
			st,
			basis * Vector3(-0.18, 5.4, 0.32),
			basis * Vector3(0.18, 5.4, 0.32),
			basis * Vector3(0.18, 5.8, 0.32),
			basis * Vector3(-0.18, 5.8, 0.32),
			OPENING,
			basis * Vector3.BACK
		)
	KIT.cone(
		st, Transform3D(Basis(Vector3.UP, PI / 4.0)), Vector3(0, 5.95, 0), 0.5, 0.55, 4, CROSS_STONE
	)
	KIT.beam(st, Vector3(0, 6.5, 0), Vector3(0, 6.85, 0), 0.08, CROSS_STONE)
	for k in range(46):
		var step := rng.randi_range(0, 3)
		var a := rng.randf() * TAU
		var r: float = float(radii[step]) - rng.randf_range(0.1, 0.35)
		var y := 0.02 + step * 0.32 + (0.3 if step == 0 else 0.0) - 0.3 + 0.32
		var c := Vector3(cos(a) * r, y, sin(a) * r)
		KIT.box(
			st,
			Transform3D(),
			c + Vector3(0, 0.05, 0),
			Vector3(0.05, 0.1, 0.05),
			Color(0.8, 0.76, 0.66, 0.0)
		)
		KIT.box(_fire(), Transform3D(), c + Vector3(0, 0.14, 0), Vector3(0.03, 0.06, 0.03), FIRE_IN)
	var rags := [
		Color(0.48, 0.14, 0.1, 0.0), Color(0.6, 0.45, 0.13, 0.0), Color(0.62, 0.6, 0.55, 0.0)
	]
	for k in range(5):
		var a := TAU * k / 5.0
		var c := Vector3(cos(a) * 0.44, 1.4, sin(a) * 0.44)
		KIT.quad(
			st,
			c,
			c + Vector3(0.06, 0, 0.06),
			c + Vector3(0.08, -0.45, 0.1),
			c + Vector3(0.0, -0.4, 0.02),
			rags[k % 3],
			Vector3(cos(a), 0, sin(a))
		)


func _lm_tholsel() -> void:
	## Arcade of five pointed arches under a burned hall; the west half of the
	## roof still on, the east half fallen in; an empty bellcote.
	var w := 20.0
	var dd := 9.0
	var hh := 8.0
	var piers := 6
	var arch_w := (w - piers * 1.0) / 5.0
	var x := -w * 0.5
	for k in range(piers):
		KIT.column(st, Transform3D(), x, x + 1.0, -0.8, 0.0, -1.5, hh, hh, STONE, STONE_DARK)
		x += 1.0
		if k < 5:
			KIT.column(st, Transform3D(), x, x + arch_w, -0.8, 0.0, 3.7, hh, hh, STONE, STONE_DARK)
			KIT.tri(
				st,
				Vector3(x, 2.7, 0.01),
				Vector3(x, 3.7, 0.01),
				Vector3(x + arch_w * 0.5, 3.7, 0.01),
				STONE,
				Vector3.BACK
			)
			KIT.tri(
				st,
				Vector3(x + arch_w, 2.7, 0.01),
				Vector3(x + arch_w * 0.5, 3.7, 0.01),
				Vector3(x + arch_w, 3.7, 0.01),
				STONE,
				Vector3.BACK
			)
			# Hall window above, burned out; the two east ones glow.
			var lit := k >= 3
			var wt := _fire() if lit else st
			KIT.quad(
				wt,
				Vector3(x + arch_w * 0.3, 5.0, 0.02),
				Vector3(x + arch_w * 0.7, 5.0, 0.02),
				Vector3(x + arch_w * 0.7, 6.6, 0.02),
				Vector3(x + arch_w * 0.3, 6.6, 0.02),
				FIRE_IN if lit else OPENING,
				Vector3.BACK
			)
			x += arch_w
	KIT.column(
		st, Transform3D(), -w * 0.5, w * 0.5, -0.8, -3.4, 3.6, 4.1, 4.1, STONE_DARK, STONE_DARK
	)
	KIT.quad(
		st,
		Vector3(-w * 0.5, 0, -3.3),
		Vector3(w * 0.5, 0, -3.3),
		Vector3(w * 0.5, 3.6, -3.3),
		Vector3(-w * 0.5, 3.6, -3.3),
		OPENING,
		Vector3.BACK
	)
	KIT.column(
		st, Transform3D(), -w * 0.5, w * 0.5, -dd, -dd + 0.8, -1.5, hh, hh, STONE, STONE_DARK
	)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5 - (0.8 if sx > 0 else 0.0)
		for k in range(6):
			var z0 := -dd + dd * k / 6.0
			var z1 := -dd + dd * (k + 1) / 6.0
			var gl := hh + 3.0 * (1.0 - absf(z0 + dd * 0.5) / (dd * 0.5))
			var gr := hh + 3.0 * (1.0 - absf(z1 + dd * 0.5) / (dd * 0.5))
			KIT.column(
				st,
				Transform3D(Basis(Vector3.UP, 0)),
				x0,
				x0 + 0.8,
				z0,
				z1,
				-1.5,
				minf(gl, gr),
				minf(gl, gr),
				STONE,
				STONE_DARK
			)
	# West half roof, east half charred rafters.
	for side in [1.0, -1.0]:
		var e0 := (
			Vector3(-w * 0.5 - 0.3, hh - 0.2, 0.4)
			if side > 0
			else Vector3(-w * 0.5 - 0.3, hh - 0.2, -dd - 0.4)
		)
		var e1 := Vector3(-0.5, hh - 0.2, e0.z)
		var r0 := Vector3(-w * 0.5 - 0.3, hh + 3.1, -dd * 0.5)
		var r1 := Vector3(-0.5, hh + 3.1, -dd * 0.5)
		KIT.quad(st, e0, e1, r1, r0, Color(0.15, 0.16, 0.19, 0.0), Vector3(0, 1, side))
	for k in range(8):
		var xr := 0.6 + k * 1.15
		if k % 3 == 2:
			continue
		KIT.beam(
			st,
			Vector3(xr, hh - 0.1, 0.0),
			Vector3(
				xr, hh + 3.0 * rng.randf_range(0.5, 1.0), -dd * 0.5 * rng.randf_range(0.6, 1.0)
			),
			0.18,
			CHAR
		)
		KIT.beam(st, Vector3(xr, hh - 0.1, -dd), Vector3(xr, hh + 2.8, -dd * 0.5), 0.18, CHAR)
	# Bellcote on the west gable, its bell fallen into the arcade.
	KIT.column(
		st,
		Transform3D(),
		-w * 0.5 - 0.1,
		-w * 0.5 + 0.9,
		-dd * 0.5 - 0.7,
		-dd * 0.5 + 0.7,
		hh + 2.8,
		hh + 4.4,
		hh + 4.4,
		STONE,
		STONE
	)
	KIT.prism(
		st,
		Transform3D(Basis(Vector3(0, 0, 1), 1.5)),
		Vector3(4.0, -0.4, -1.8),
		0.55,
		0.3,
		0.8,
		10,
		BRONZE,
		BRONZE
	)
	for k in range(8):
		KIT.rock(
			_fire(),
			Vector3(-4.0 + rng.randf_range(-0.7, 0.7), 0.1, -2.0 + rng.randf_range(-0.6, 0.6)),
			Vector3(0.25, 0.1, 0.2),
			FIRE_IN,
			rng
		)


func _lm_well() -> void:
	KIT.prism(st, Transform3D(), Vector3(0, -0.2, 0), 1.1, 1.05, 1.0, 12, STONE, OPENING)
	for sx in [-1.0, 1.0]:
		KIT.beam(st, Vector3(sx, 0.7, 0), Vector3(sx, 2.0, 0), 0.14, TIMBER)
	KIT.beam(st, Vector3(-1.1, 1.85, 0), Vector3(1.1, 1.85, 0), 0.12, TIMBER)
	KIT.beam(st, Vector3(0.2, 1.85, 0), Vector3(0.2, 1.1, 0), 0.03, Color(0.4, 0.34, 0.24, 0.0))
	KIT.prism(st, Transform3D(), Vector3(0.2, 0.85, 0), 0.16, 0.19, 0.28, 8, TIMBER, TIMBER)


func _lm_pillory() -> void:
	KIT.box(st, Transform3D(), Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), STONE_DARK)
	KIT.beam(st, Vector3(0, 0.3, 0), Vector3(0, 2.1, 0), 0.2, TIMBER)
	KIT.box(st, Transform3D(), Vector3(0, 1.55, 0), Vector3(1.5, 0.32, 0.12), TIMBER)
	for x in [-0.45, 0.0, 0.45]:
		KIT.quad(
			st,
			Vector3(x - 0.07, 1.48, 0.07),
			Vector3(x + 0.07, 1.48, 0.07),
			Vector3(x + 0.07, 1.62, 0.07),
			Vector3(x - 0.07, 1.62, 0.07),
			OPENING,
			Vector3.BACK
		)


func _lm_brazier() -> void:
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(
			st,
			Vector3(cos(a) * 0.45, 0, sin(a) * 0.45),
			Vector3(cos(a) * 0.2, 0.95, sin(a) * 0.2),
			0.05,
			IRON
		)
	KIT.prism(st, Transform3D(), Vector3(0, 0.85, 0), 0.22, 0.45, 0.32, 10, IRON, IRON)
	for k in range(9):
		KIT.rock(
			_fire(),
			Vector3(rng.randf_range(-0.25, 0.25), 1.15, rng.randf_range(-0.25, 0.25)),
			Vector3(0.13, 0.07, 0.11),
			FIRE_IN,
			rng
		)


func _lm_slip() -> void:
	## Worn steps across the narrow slip (low: the hero walks over them).
	var dir := Vector2(-11.0, 4.0).normalized()
	var side := Vector2(-dir.y, dir.x)
	for k in range(4):
		var c := dir * (k * 1.6 - 2.4)
		var a := gp(c.x + side.x * 1.4, c.y + side.y * 1.4, 0.05)
		var e := gp(c.x - side.x * 1.4, c.y - side.y * 1.4, 0.05)
		KIT.beam(st, a, e, 0.16, STONE_DARK)


func _lm_alchemists_hall() -> void:
	## The Solasi alchemists' hall: a burned stone hall with a furnace stack, its
	## yard strewn with crucibles, an alembic and star-glass vials (cold light).
	var w := 15.0
	var dd := 9.0
	var hh := 7.5
	for k in range(int(w / 1.0)):
		var x0 := -w * 0.5 + k
		var top := hh + 2.5 * (1.0 - absf(x0 + 0.5) / (w * 0.5)) - rng.randf() * 0.6
		KIT.column(
			st,
			Transform3D(),
			x0,
			x0 + 1.0,
			-0.7,
			0.0,
			-1.5,
			top,
			top,
			Color(0.58, 0.45, 0.41, 0.5),
			STONE_DARK
		)
	KIT.column(
		st, Transform3D(), -w * 0.5, w * 0.5, -dd, -dd + 0.7, -1.5, hh, hh, STONE, STONE_DARK
	)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5 - (0.7 if sx > 0 else 0.0)
		KIT.column(st, Transform3D(), x0, x0 + 0.7, -dd, 0.0, -1.5, hh, hh, STONE, STONE_DARK)
	for x in [-5.0, -1.5, 2.0, 5.5]:
		KIT.quad(
			st,
			Vector3(x - 0.5, 0, 0.02),
			Vector3(x + 0.5, 0, 0.02),
			Vector3(x + 0.5, 2.4, 0.02),
			Vector3(x - 0.5, 2.4, 0.02),
			OPENING,
			Vector3.BACK
		)
		KIT.quad(
			st,
			Vector3(x - 0.4, 3.8, 0.02),
			Vector3(x + 0.4, 3.8, 0.02),
			Vector3(x + 0.4, 5.4, 0.02),
			Vector3(x - 0.4, 5.4, 0.02),
			OPENING,
			Vector3.BACK
		)
	KIT.prism(
		st,
		Transform3D(),
		Vector3(-w * 0.5 + 1.4, -1.0, -dd + 1.4),
		1.3,
		0.9,
		14.0,
		10,
		STONE,
		STONE_DARK
	)
	for k in range(6):
		KIT.beam(
			st,
			Vector3(-6.0 + k * 2.2, hh, 0.0),
			Vector3(-6.0 + k * 2.2, hh + rng.randf_range(0.8, 2.4), -dd * 0.5),
			0.16,
			CHAR
		)
	# Yard: 13 m south of the hall front.
	var copper := Color(0.45, 0.28, 0.15, 0.0)
	for k in range(9):
		var p := gp(rng.randf_range(-8, 8), rng.randf_range(-20, -6), 0.0)
		KIT.prism(
			st,
			Transform3D(),
			p,
			0.18,
			0.25,
			0.3,
			8,
			Color(0.3, 0.26, 0.22, 0.0),
			Color(0.08, 0.07, 0.06, 0.0)
		)
	var al := gp(-3.0, -10.0, 0.0)
	KIT.rock(st, al + Vector3(0, 0.35, 0), Vector3(0.35, 0.35, 0.35), copper, rng)
	KIT.beam(st, al + Vector3(0, 0.6, 0), al + Vector3(0.9, 0.3, 0.2), 0.06, copper)
	for k in range(14):
		var p := gp(rng.randf_range(-7, 7), rng.randf_range(-19, -5), 0.0)
		KIT.crystal(
			_glass(),
			p,
			Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3)),
			rng.randf_range(0.15, 0.35),
			0.05,
			GLASS_VEIN,
			rng.randf()
		)
	for k in range(16):
		var p := gp(rng.randf_range(-7, 7), rng.randf_range(-19, -5), 0.02)
		var yaw := rng.randf() * TAU
		var a := p + Vector3(cos(yaw), 0, sin(yaw)) * 0.15
		var c := p + Vector3(cos(yaw + 1.6), 0, sin(yaw + 1.6)) * 0.12
		KIT.quad(st, p, a, a + c - p, c, Color(0.7, 0.66, 0.56, 0.0), Vector3.UP)


func _lm_bell_tower_ruin() -> void:
	var tops := [7.5, 5.5, 8.6, 6.2]
	for s in range(4):
		var basis := Basis(Vector3.UP, s * PI * 0.5)
		for k in range(4):
			var x0 := -3.0 + k * 1.5
			var t: float = float(tops[s]) - rng.randf() * 2.0 - k * 0.4
			KIT.column(
				st, Transform3D(basis), x0, x0 + 1.5, 2.3, 3.0, -1.5, t, t, STONE, STONE_DARK
			)
	KIT.beam(st, Vector3(-2.5, 5.0, 0), Vector3(1.5, 3.2, 2.6), 0.24, CHAR)
	KIT.beam(st, Vector3(2.0, 4.6, -1.0), Vector3(-0.5, 0.4, 3.6), 0.24, CHAR)
	for k in range(60):
		var p := gp(rng.randf_range(-5, 5), rng.randf_range(-7, -2), 0.0)
		var r := rng.randf_range(0.2, 0.7)
		KIT.rock(
			st,
			p + Vector3(0, r * 0.25, 0),
			Vector3(r, r * 0.6, r),
			STONE_DARK.lerp(STONE, rng.randf()),
			rng
		)


func _lm_fallen_bell() -> void:
	var xf := Transform3D(
		Basis(Vector3.UP, 0.6) * Basis(Vector3(0, 0, 1), 1.35), Vector3(0, 0.95, 0)
	)
	KIT.prism(st, xf, Vector3(0, -0.8, 0), 1.15, 0.55, 1.7, 14, BRONZE, BRONZE)
	KIT.prism(st, xf, Vector3(0, 0.9, 0), 0.55, 0.3, 0.25, 10, BRONZE, BRONZE)
	KIT.beam(st, xf * Vector3(1.14, -0.8, 0.1), xf * Vector3(0.75, 0.2, 0.08), 0.06, OPENING)


func _lm_round_tower() -> void:
	KIT.prism(
		st,
		Transform3D(),
		Vector3(0, -1.5, 0),
		2.7,
		2.25,
		23.5,
		16,
		Color(0.46, 0.44, 0.4, 1.0),
		STONE_DARK
	)
	KIT.cone(st, Transform3D(), Vector3(0, 22.0, 0), 2.45, 3.6, 16, Color(0.36, 0.35, 0.33, 1.0))
	var door := Vector3(0, 3.2, 2.62)
	KIT.quad(
		st,
		door + Vector3(-0.4, 0, 0),
		door + Vector3(0.4, 0, 0),
		door + Vector3(0.4, 1.8, 0),
		door + Vector3(-0.4, 1.8, 0),
		OPENING,
		Vector3.BACK
	)
	for k in range(4):
		var a := TAU * k / 4.0 + 0.4
		var n := Vector3(cos(a), 0, sin(a))
		var c := n * 2.32 + Vector3(0, 19.8, 0)
		var sd := Vector3(-n.z, 0, n.x) * 0.25
		KIT.quad(
			st, c - sd, c + sd, c + sd + Vector3(0, 1.0, 0), c - sd + Vector3(0, 1.0, 0), OPENING, n
		)


func _lm_cathedral() -> void:
	## Roofless great church: lancet windows and buttresses along the south wall
	## (the side the camera sees), a squat crossing tower, the east gable.
	var w := 36.0
	var dd := 12.0
	var hh := 11.0
	var n := 12
	for k in range(n):
		var x0 := -w * 0.5 + w * k / n
		var x1 := -w * 0.5 + w * (k + 1) / n
		var t := hh - (rng.randf() * 2.5 if k > 8 else rng.randf() * 0.5)
		KIT.column(st, Transform3D(), x0, x1, -1.0, 0.0, -1.5, t, t, STONE, STONE_DARK)
		KIT.column(st, Transform3D(), x0, x1, -dd, -dd + 1.0, -1.5, hh, hh, STONE, STONE_DARK)
		if k % 2 == 1 and k < n - 1:
			var xc := x1
			KIT.column(
				st, Transform3D(), xc - 0.6, xc + 0.6, 0.0, 1.2, -1.5, 6.5, 5.5, STONE, STONE
			)
		else:
			var xc := (x0 + x1) * 0.5
			KIT.quad(
				st,
				Vector3(xc - 0.55, 2.6, 0.02),
				Vector3(xc + 0.55, 2.6, 0.02),
				Vector3(xc + 0.55, 7.6, 0.02),
				Vector3(xc - 0.55, 7.6, 0.02),
				OPENING,
				Vector3.BACK
			)
			KIT.tri(
				st,
				Vector3(xc - 0.55, 7.6, 0.02),
				Vector3(xc + 0.55, 7.6, 0.02),
				Vector3(xc, 8.7, 0.02),
				OPENING,
				Vector3.BACK
			)
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.5 - (1.0 if sx > 0 else 0.0)
		for k in range(6):
			var z0 := -dd + dd * k / 6.0
			var z1 := -dd + dd * (k + 1) / 6.0
			var g := hh + 5.0 * (1.0 - absf((z0 + z1) * 0.5 + dd * 0.5) / (dd * 0.5))
			KIT.column(st, Transform3D(), x0, x0 + 1.0, z0, z1, -1.5, g, g, STONE, STONE_DARK)
	for k in range(3):
		var zc := -dd * 0.5 + (k - 1) * 2.0
		var ht := 9.0 if k == 1 else 7.5
		KIT.quad(
			st,
			Vector3(w * 0.5 + 0.02, 2.5, zc - 0.5),
			Vector3(w * 0.5 + 0.02, 2.5, zc + 0.5),
			Vector3(w * 0.5 + 0.02, ht, zc + 0.5),
			Vector3(w * 0.5 + 0.02, ht, zc - 0.5),
			OPENING,
			Vector3.RIGHT
		)
	# Crossing tower.
	var tx := 5.0
	var th := 19.0
	for s in range(4):
		var basis := Basis(Vector3.UP, s * PI * 0.5)
		var o := Vector3(tx, 0, -dd * 0.5)
		KIT.column(
			st, Transform3D(basis, o), -4.2, 4.2, 3.4, 4.2, hh - 1.0, th, th, STONE, STONE_DARK
		)
		for m in range(5):
			var x0 := -4.0 + m * 1.7
			KIT.column(
				st,
				Transform3D(basis, o),
				x0,
				x0 + 0.85,
				3.6,
				4.2,
				th,
				th + 0.9,
				th + 0.9,
				STONE,
				STONE
			)
		KIT.quad(
			st,
			o + basis * Vector3(-0.5, 14.5, 4.22),
			o + basis * Vector3(0.5, 14.5, 4.22),
			o + basis * Vector3(0.5, 17.0, 4.22),
			o + basis * Vector3(-0.5, 17.0, 4.22),
			OPENING,
			basis * Vector3.BACK
		)
	for k in range(70):
		var p := Vector3(
			rng.randf_range(-w * 0.45, w * 0.45), 0.0, rng.randf_range(-dd + 1.5, -1.5)
		)
		var r := rng.randf_range(0.3, 0.9)
		KIT.rock(
			st,
			p + Vector3(0, r * 0.2, 0),
			Vector3(r, r * 0.55, r),
			STONE_DARK.lerp(STONE, rng.randf()),
			rng
		)


func _lm_graveyard() -> void:
	for k in range(26):
		var p := Vector2(rng.randf_range(-15, 15), rng.randf_range(-6, 14))
		var s: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if s < -2.5:
			continue
		var tilt := (
			Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
			* Basis(Vector3(1, 0, 0), rng.randf_range(-0.12, 0.12))
		)
		if rng.randf() < 0.65:
			KIT.box(
				st,
				Transform3D(tilt, gp(p.x, p.y, 0.05)),
				Vector3.ZERO,
				Vector3(0.7, 0.12, 1.6),
				Color(0.42, 0.41, 0.38, 1.0)
			)
		else:
			var lean := tilt * Basis(Vector3(0, 0, 1), rng.randf_range(-0.2, 0.2))
			KIT.box(
				st,
				Transform3D(lean, gp(p.x, p.y, 0.0)),
				Vector3(0, 0.45, 0),
				Vector3(0.6, 0.9, 0.14),
				Color(0.42, 0.41, 0.38, 1.0)
			)


# --- star-glass -----------------------------------------------------------------


## A crystal, shortened if its tip would hide walkable floor from the camera.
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
		KIT.rock(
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
		KIT.rock(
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
