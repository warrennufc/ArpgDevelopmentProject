extends RefCounted
## One piece of Dunkeel at a time (World & Levels tool, not shipped): the frame
## a building or prop is made in, the small parts they share (lanterns, icicles,
## barred slits) and how a finished piece goes into the zone. Extended by
## dunkeel_buildings.gd, dunkeel_yard.gd and dunkeel_rock.gd.
##
## Vertex alpha picks the pattern in hold_stone.gdshader. Original work.

## Render layer that the lamps leave out of their shadows: the rock's, in dunkeel_crag.gd.
const LAMPLESS := 2
const KIT := preload("res://tools/world/levels/city_kit.gd")

const RUBBLE := Color(0.36, 0.335, 0.335, 1.0)
const TOWER := Color(0.33, 0.315, 0.325, 1.0)
const BLOCK := Color(0.4, 0.375, 0.37, 0.25)
const ROCK := Color(0.255, 0.24, 0.25, 0.25)
const SLATE := Color(0.17, 0.18, 0.21, 0.4)
const OAK := Color(0.2, 0.145, 0.1, 0.0)
const GREY_OAK := Color(0.3, 0.265, 0.23, 0.0)
const TAR := Color(0.07, 0.06, 0.055, 0.0)
const IRON := Color(0.1, 0.095, 0.1, 0.0)
const RUST := Color(0.2, 0.11, 0.07, 0.0)
const DARK := Color(0.012, 0.012, 0.016, 0.1)
const ICE := Color(0.5, 0.62, 0.74, 0.15)
const SNOW := Color(0.74, 0.79, 0.88, 0.1)
const DEAD_EMBER := Color(0.085, 0.07, 0.09, 0.1)
const PANE := Color(1.0, 0.42, 0.1, 0.0)
const PANE_HOT := Color(1.0, 0.56, 0.2, 0.0)

var d: Object  # the dresser
var b: Object
var rng := RandomNumberGenerator.new()
var st: SurfaceTool
var fire: SurfaceTool
var lit := false
var xf := Transform3D.IDENTITY


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.get("b")


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


## The wood, swept clear of snow (under a roof, or trodden).
static func swept(col: Color) -> Color:
	return Color(col.r, col.g, col.b, 0.1)


## A little lighter or darker, so no two planks match.
func vary(col: Color, amount := 0.2) -> Color:
	var k := rng.randf_range(1.0 - amount, 1.0 + amount)
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## Starts a piece at a plan point; local +z looks at `face`, +x is to its right
## as you stand looking at it. `level`: a fixed height instead of the ground's.
func begin(pos: Array, face: Array, level: Variant = null) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)  # boulder() uses it; see hold_stone.gdshader
	fire = SurfaceTool.new()
	fire.begin(Mesh.PRIMITIVE_TRIANGLES)
	lit = false
	var to := w3(face[0] - pos[0], face[1] - pos[1], 0.0).normalized()
	var h: float = b.h_at(pos[0], pos[1]) if level == null else level
	xf = Transform3D(Basis(Vector3.UP.cross(to), Vector3.UP, to), w3(pos[0], pos[1], h))
	rng.seed = hash("dunkeel_%.1f_%.1f" % [pos[0], pos[1]])


## Starts a piece that faces straight out over the gorge.
func begin_out(pos: Array, level: Variant = null) -> void:
	var out: Vector2 = d.OUT
	begin(pos, [pos[0] + out.x, pos[1] + out.y], level)


## Ground height under a local point, in the piece's own frame.
func ground(x: float, z: float) -> float:
	var p := xf * Vector3(x, 0, z)
	return float(b.h_at(p.x, -p.z)) - xf.origin.y


func on_ground(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, ground(x, z) + lift, z)


## The surface for glowing faces (a pane, coals, a lamp's horn).
func glow() -> SurfaceTool:
	lit = true
	return fire


## Tells the light pass where something burns: kind, local place.
func source(kind: String, at: Vector3) -> void:
	d.sources.append([kind, xf * at])


func finish(holder: Node, id: String, shape: Shape3D = null, shape_xf := Transform3D()) -> Node3D:
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	if lit:
		mesh = fire.commit(mesh)
		mesh.surface_set_material(1, d.call("pane_mat"))
	b.save_res(mesh, "mesh_%s" % id.to_lower())
	return b.call("_prop_body", holder, id, mesh, xf, shape, shape_xf)


## Leaves a finished piece of many stones out of the lamps' shadow pictures, as the rock is
## (dunkeel_light.gd): only for one that no lamp throws a shadow anyone sees from.
func _spare_the_lamps(node: Node3D) -> void:
	(node.get_node("Mesh") as MeshInstance3D).layers = LAMPLESS


## Gives a finished piece of many stones a plain shape to throw its shadow: nobody sees a
## stone's edge in it, and the sun would draw every stone once more. Keep the shape a little
## inside the stones, or they shade themselves.
func _shade_with(node: Node3D, shape: SurfaceTool, layer := 1) -> void:
	(node.get_node("Mesh") as MeshInstance3D).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	var mesh := shape.commit()
	mesh.surface_set_material(0, d.call("stone_mat"))
	b.save_res(mesh, "mesh_%s_shade" % String(node.name).to_lower())
	var shade := MeshInstance3D.new()
	shade.mesh = mesh
	shade.layers = layer
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	b.add(node, shade, "Shade")


func _shade_shape() -> SurfaceTool:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	shape.set_uv(Vector2.ZERO)
	return shape


## A rope of ice hanging from `top`: a rounded shoulder, swellings where it ran and froze
## again, and a point.
func ice_rope(top: Vector3, r: float, tall: float, col: Color) -> void:
	var rows := [Vector2(0.0, 0.1), Vector2(0.012, 0.7), Vector2(0.035, 1.0)]
	for t: float in [0.2, 0.4, 0.6, 0.8]:
		rows.append(
			Vector2(t + rng.randf_range(-0.05, 0.05), (1.1 - t) * rng.randf_range(0.8, 1.15))
		)
	rows.append(Vector2(1.0, 0.02))
	var sway := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.06, 0.06))
	for i in range(rows.size() - 1):
		var a := top + Vector3(0, -rows[i].x * tall, 0) + sway * sin(rows[i].x * 5.0)
		var c := top + Vector3(0, -rows[i + 1].x * tall, 0) + sway * sin(rows[i + 1].x * 5.0)
		for k in range(7):
			var o0 := Vector3(cos(TAU * k / 7.0), 0, sin(TAU * k / 7.0)) * r
			var o1 := Vector3(cos(TAU * (k + 1) / 7.0), 0, sin(TAU * (k + 1) / 7.0)) * r
			KIT.quad(
				st,
				a + o0 * rows[i].y,
				a + o1 * rows[i].y,
				c + o1 * rows[i + 1].y,
				c + o0 * rows[i + 1].y,
				col,
				o0 + o1 + (Vector3.UP * r * 2.0 if i < 2 else Vector3.ZERO)
			)


static func box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


## A weathered boulder: a sphere cut by a handful of planes, so it has broad
## worn faces and no two are alike.
func boulder(c: Vector3, r: Vector3, col: Color) -> void:
	var planes := []
	for k in range(9):
		var a := rng.randf() * TAU
		var up := rng.randf_range(-0.3, 1.0)
		var flat := sqrt(maxf(1.0 - up * up, 0.0))
		planes.append([Vector3(cos(a) * flat, up, sin(a) * flat), rng.randf_range(0.55, 0.86)])
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var ring := []
	for i in range(8):
		var lat := lerpf(-0.6, PI * 0.5, i / 7.0)
		var row := []
		for j in range(13):
			var a := TAU * (j % 12) / 12.0
			var v := Vector3(cos(lat) * cos(a), sin(lat), cos(lat) * sin(a))
			for q in planes:
				var over: float = v.dot(q[0]) - float(q[1])
				if over > 0.0:
					v -= (q[0] as Vector3) * over
			row.append(c + turn * (v * r))
		ring.append(row)
	for i in range(7):
		for j in range(12):
			var mid: Vector3 = (ring[i][j] + ring[i + 1][j + 1]) * 0.5
			_worn(ring[i][j], ring[i][j + 1], ring[i + 1][j + 1], col, c, mid - c)
			_worn(ring[i][j], ring[i + 1][j + 1], ring[i + 1][j], col, c, mid - c)
	st.set_uv(Vector2.ZERO)


## One face of a boulder round `c`: half flat, half rounded off, and the snow on it
## follows the round stone, not the face.
func _worn(p: Vector3, q: Vector3, r: Vector3, col: Color, c: Vector3, out: Vector3) -> void:
	var face := (q - p).cross(r - p)
	if face.length_squared() < 1e-10:
		return
	var order := [p, r, q]
	if face.dot(out) < 0.0:
		face = -face
		order = [p, q, r]
	face = face.normalized()
	st.set_color(col)
	for v: Vector3 in order:
		var radial := (v - c).normalized()
		st.set_normal(face.lerp(radial, 0.5).normalized())
		st.set_uv(Vector2(1.8 + clampf(radial.y, 0.0, 1.0), 0.0))
		st.add_vertex(v)


# --- parts --------------------------------------------------------------------


func box(c: Vector3, s: Vector3, col: Color, turn := 0.0) -> void:
	KIT.box(st, Transform3D(Basis(Vector3.UP, turn), c), Vector3.ZERO, s, col)


## A lamp of iron and horn hanging with its hook at `at`.
func lantern(at: Vector3, kind := "lantern") -> void:
	KIT.beam(st, at, at + Vector3(0, -0.12, 0), 0.03, IRON)
	KIT.cone(st, Transform3D(), at + Vector3(0, -0.28, 0), 0.22, 0.2, 6, IRON)
	KIT.box(glow(), Transform3D(), at + Vector3(0, -0.43, 0), Vector3(0.19, 0.27, 0.19), PANE_HOT)
	for sx in [-0.115, 0.115]:
		for sz in [-0.115, 0.115]:
			box(at + Vector3(sx, -0.43, sz), Vector3(0.03, 0.32, 0.03), IRON)
	box(at + Vector3(0, -0.6, 0), Vector3(0.27, 0.04, 0.27), IRON)
	source(kind, at + Vector3(0, -0.43, 0))


## Icicles along a line, long and short in clusters.
func icicles(a: Vector3, c: Vector3, per_metre: float, longest: float) -> void:
	var n := int(a.distance_to(c) * per_metre)
	for k in range(n):
		var t := rng.randf()
		var cluster := 0.5 + 0.5 * sin(t * a.distance_to(c) * 2.1 + a.x)
		var tall := longest * rng.randf_range(0.2, 1.0) * lerpf(0.3, 1.0, cluster)
		KIT.cone(st, Transform3D(), a.lerp(c, t), 0.022 + tall * 0.055, -tall, 5, ICE)


## Snow lying along an edge: a lumpy roll.
func snow_roll(a: Vector3, c: Vector3, thick: float) -> void:
	var n := maxi(int(a.distance_to(c) / 0.6), 2)
	var prev := a
	var w := thick
	for k in range(1, n + 1):
		var p := a.lerp(c, float(k) / n)
		if rng.randf() < 0.86:
			KIT.beam(st, prev, p, w * rng.randf_range(0.7, 1.2), SNOW)
		prev = p


## A flight of rough steps up along +z toward the building, topping at z1.
func steps(x: float, wide: float, z0: float, z1: float, rise: float) -> void:
	var n := maxi(int(rise / 0.2), 1)
	for k in range(n):
		var t := float(k) / n
		var zz := lerpf(z0, z1, t)
		KIT.column(
			st,
			Transform3D(),
			x - wide * 0.5,
			x + wide * 0.5,
			z1,
			zz,
			-0.6,
			rise * (t + 1.0 / n),
			rise * (t + 1.0 / n),
			RUBBLE,
			BLOCK
		)


## An opening in a wall whose face stands at z: jambs, lintel, sill, and either a
## shuttered slit ("slit"), a shut one ("shut"), a door ("door", "cold_door") or
## a barred hatch ("hatch"). Rect: [x0, x1, y0, y1].
func opening(rect: Array, z: float, tone: Color, kind: String) -> void:
	var x0: float = rect[0]
	var x1: float = rect[1]
	var y0: float = rect[2]
	var y1: float = rect[3]
	var back := z - 0.42
	var mid := (x0 + x1) * 0.5
	var wide := x1 - x0
	for s in [[x0, Vector3.RIGHT], [x1, Vector3.LEFT]]:
		KIT.quad(
			st,
			Vector3(s[0], y0, back),
			Vector3(s[0], y0, z),
			Vector3(s[0], y1, z),
			Vector3(s[0], y1, back),
			Color(tone.r, tone.g, tone.b, 0.25),
			s[1]
		)
	box(Vector3(mid, y1 + 0.11, z - 0.12), Vector3(wide + 0.55, 0.24, 0.36), BLOCK)
	var hot: bool = kind in ["slit", "door", "hatch"]
	var pane := glow() if hot else st
	KIT.quad(
		pane,
		Vector3(x0, y0, back),
		Vector3(x1, y0, back),
		Vector3(x1, y1, back),
		Vector3(x0, y1, back),
		PANE_HOT if hot else DARK,
		Vector3.BACK
	)
	if hot:
		source("slit" if kind == "slit" else kind, Vector3(mid, (y0 + y1) * 0.5, z + 0.1))
	if kind.ends_with("door"):
		_door(x0, x1, y0, y1, z - 0.2, hot)
		return
	box(Vector3(mid, y0 - 0.08, z - 0.08), Vector3(wide + 0.4, 0.16, 0.42), BLOCK)
	if kind == "hatch":
		for k in range(6):
			var x := lerpf(x0, x1, (k + 0.5) / 6.0)
			KIT.beam(st, Vector3(x, y0, z - 0.14), Vector3(x, y1, z - 0.14), 0.045, IRON)
		KIT.beam(st, Vector3(x0, y1 - 0.4, z - 0.12), Vector3(x1, y1 - 0.4, z - 0.12), 0.05, IRON)
		box(Vector3(mid, y0 + 0.02, z + 0.2), Vector3(wide + 0.3, 0.07, 0.6), GREY_OAK)
		return
	# Shutters pulled to: planks with a gap or two, and one slit left to watch by.
	var gap := (y0 + y1) * 0.5 + 0.1
	var n := 3
	for k in range(n):
		var x := lerpf(x0, x1, (k + 0.5) / n)
		var w := wide / n - (0.035 if hot else 0.0)
		var col := vary(OAK.lerp(GREY_OAK, rng.randf()))
		if hot:
			box(
				Vector3(x, (y0 + gap - 0.06) * 0.5, z - 0.12),
				Vector3(w, gap - 0.06 - y0, 0.06),
				col
			)
			box(
				Vector3(x, (y1 + gap + 0.07) * 0.5, z - 0.12),
				Vector3(w, y1 - gap - 0.07, 0.06),
				col
			)
		else:
			box(Vector3(x, (y0 + y1) * 0.5, z - 0.12), Vector3(w, y1 - y0, 0.06), col)
	for y in [y0 + 0.14, y1 - 0.14]:
		box(Vector3(mid, y, z - 0.07), Vector3(wide, 0.08, 0.04), IRON)


func _door(x0: float, x1: float, y0: float, y1: float, z: float, hot: bool) -> void:
	var n := 5
	var grille := y0 + (y1 - y0) * 0.72
	for k in range(n):
		var x := lerpf(x0, x1, (k + 0.5) / n)
		var w := (x1 - x0) / n - 0.015
		var col := vary(OAK)
		if hot and k in [1, 2, 3]:
			box(Vector3(x, (y0 + grille) * 0.5, z), Vector3(w, grille - y0, 0.07), col)
			box(
				Vector3(x, (y1 + grille + 0.24) * 0.5, z), Vector3(w, y1 - grille - 0.24, 0.07), col
			)
			KIT.beam(st, Vector3(x, grille, z), Vector3(x, grille + 0.24, z), 0.03, IRON)
		else:
			box(Vector3(x, (y0 + y1) * 0.5, z), Vector3(w, y1 - y0, 0.07), col)
	for y in [y0 + 0.35, y1 - 0.3]:
		box(Vector3((x0 + x1) * 0.5, y, z + 0.05), Vector3(x1 - x0, 0.1, 0.03), IRON)
	if not hot:
		# Nailed shut: two boards across.
		var m := (x0 + x1) * 0.5
		var h := (y0 + y1) * 0.5
		KIT.beam(
			st, Vector3(x0 - 0.2, h - 0.4, z + 0.24), Vector3(x1 + 0.2, h, z + 0.24), 0.13, GREY_OAK
		)
		KIT.beam(
			st,
			Vector3(m - 0.8, h + 0.55, z + 0.24),
			Vector3(m + 0.8, h + 0.25, z + 0.24),
			0.13,
			GREY_OAK
		)


## A wall face at z from x0 to x1, y0 to y1, with openings cut out of it:
## columns of [x0, x1, [[y0, y1, kind], ...]], left to right.
func pierced(
	x0: float, x1: float, y0: float, y1: float, z: float, tone: Color, cuts: Array
) -> void:
	var patch := func(xa: float, xb: float, ya: float, yb: float) -> void:
		if xb - xa > 0.01 and yb - ya > 0.01:
			KIT.quad(
				st,
				Vector3(xa, ya, z),
				Vector3(xb, ya, z),
				Vector3(xb, yb, z),
				Vector3(xa, yb, z),
				tone,
				Vector3.BACK
			)
	var at := x0
	for cut in cuts:
		patch.call(at, cut[0], y0, y1)
		var from := y0
		for q in cut[2]:
			patch.call(cut[0], cut[1], from, q[0])
			opening([cut[0], cut[1], q[0], q[1]], z, tone, q[2])
			from = q[1]
		patch.call(cut[0], cut[1], from, y1)
		at = cut[1]
	patch.call(at, x1, y0, y1)
