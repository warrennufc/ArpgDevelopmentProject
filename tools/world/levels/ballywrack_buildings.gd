extends RefCounted
## Ballywrack's buildings (World & Levels tool, not shipped): rubble cabins under
## roped thatch, the upturned-hull forge, the bawn gate, the tower house on its
## sea rock, drystone walls and the basalt cliff. Called by dress_ballywrack.gd.
## References: docs/art/inspiration/2026-12-20-ballywrack and
## docs/art/inspiration/reference/act1-drowned-strand.md (clachans, Rockfleet).
##
## Vertex alpha picks the pattern in clachan.gdshader. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")

const RUBBLE := Color(0.33, 0.33, 0.31, 1.0)
const LIMED := Color(0.36, 0.355, 0.33, 0.6)
const TOWER := Color(0.3, 0.305, 0.305, 1.0)
const SLATE := Color(0.2, 0.2, 0.2, 0.4)
const BLOCK := Color(0.32, 0.32, 0.3, 0.25)
const BASALT := Color(0.15, 0.155, 0.17, 0.25)
const THATCH := Color(0.36, 0.29, 0.17, 0.12)
const ROPE := Color(0.33, 0.27, 0.16, 0.0)
const OAK := Color(0.2, 0.15, 0.1, 0.0)
const GREY_OAK := Color(0.33, 0.3, 0.26, 0.0)
const TAR := Color(0.06, 0.052, 0.045, 0.0)
const CHAR := Color(0.03, 0.028, 0.027, 0.0)
const IRON := Color(0.09, 0.085, 0.085, 0.0)
const SAIL := Color(0.36, 0.33, 0.27, 0.0)
const DARK := Color(0.015, 0.014, 0.014, 0.0)
const PANE := Color(1.0, 0.46, 0.14, 0.0)
const PANE_HOT := Color(1.0, 0.7, 0.34, 0.0)

## Eaves height, wall thickness, how far the thatch hangs over.
const EAVES := 2.05
const OVERHANG := 0.42
const THICK := 0.5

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


# --- one piece at a time ------------------------------------------------------


## Starts a piece at a plan point; local +z looks at `face` (or along `yaw`,
## degrees anticlockwise from east for local +x).
func begin(x: float, y: float, face: Variant = null, yaw := 0.0) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	fire = SurfaceTool.new()
	fire.begin(Mesh.PRIMITIVE_TRIANGLES)
	lit = false
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	if face != null:
		var to := w3(face[0] - x, face[1] - y, 0.0).normalized()
		basis = Basis(Vector3.UP.cross(to), Vector3.UP, to)
	xf = Transform3D(basis, w3(x, y, b.h_at(x, y)))
	rng.seed = hash("%s_%.1f_%.1f" % ["ballywrack", x, y])


## Ground height under a local point, in the piece's own frame.
func ground(x: float, z: float) -> float:
	var p := xf * Vector3(x, 0, z)
	return float(b.h_at(p.x, -p.z)) - xf.origin.y


func on_ground(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, ground(x, z) + lift, z)


## A glowing face (hearth light in a window, coals, a lantern's horn).
func glow() -> SurfaceTool:
	lit = true
	return fire


func finish(holder: Node, id: String, shape: Shape3D = null, shape_xf := Transform3D()) -> Node3D:
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("clachan_mat"))
	if lit:
		mesh = fire.commit(mesh)
		mesh.surface_set_material(1, d.call("pane_mat"))
	b.save_res(mesh, "mesh_%s" % id.to_lower())
	return b.call("_prop_body", holder, id, mesh, xf, shape, shape_xf)


# --- cabins -------------------------------------------------------------------


## A closed loop round a rounded rectangle: half size a x c, corner radius r.
func _loop(a: float, c: float, r: float) -> Array:
	r = minf(r, minf(a, c))
	var out := []
	for q in range(4):
		var cx := (a - r) * (1.0 if q in [0, 3] else -1.0)
		var cz := (c - r) * (1.0 if q < 2 else -1.0)
		for k in range(5):
			var ang := PI * 0.5 * (q + k / 4.0)
			out.append(Vector2(cx + cos(ang) * r, cz + sin(ang) * r))
		# Split the straight run to the next corner so the thatch can sag.
		var nx := (a - r) * (1.0 if (q + 1) % 4 in [0, 3] else -1.0)
		var nz := (c - r) * (1.0 if (q + 1) % 4 < 2 else -1.0)
		var ang2 := PI * 0.5 * (q + 1)
		var from: Vector2 = out[out.size() - 1]
		var to := Vector2(nx + cos(ang2) * r, nz + sin(ang2) * r)
		for k in range(1, 6):
			out.append(from.lerp(to, k / 6.0))
	return out


## Height of the thatch over a local point: a hipped roof with a soft belly.
func _roof_y(x: float, z: float, a: float, c: float, tall: float) -> float:
	var inset := minf(a - absf(x), c - absf(z))
	var t := clampf(inset / c, 0.0, 1.0)
	return EAVES + 0.26 + tall * pow(t, 0.86) + _sag(x, z) * t


func _sag(x: float, z: float) -> float:
	var p := xf * Vector3(x, 0, z)
	return float(b.noise2.get_noise_2d(p.x * 1.6, p.z * 1.6)) * 0.2


func cabin(holder: Node, c: Dictionary) -> void:
	begin(c["pos"][0], c["pos"][1], c["face"])
	var a: float = c["size"][0] * 0.5
	var w: float = c["size"][1] * 0.5
	var burnt: bool = c["roof"] == "burnt"
	_cabin_walls(a, w, c["lit"], burnt)
	if burnt:
		_burnt_roof(a, w)
	else:
		_thatch(a + OVERHANG, w + OVERHANG, w * 0.98)
		_rope_net(a + OVERHANG, w + OVERHANG, w * 0.98)
		if c["roof"] == "patched":
			_sail_patch(a + OVERHANG, w + OVERHANG, w * 0.98)
	_doorstep(a, w)
	var box := BoxShape3D.new()
	box.size = Vector3(a * 2.0, 4.0, w * 2.0)
	finish(holder, "Cabin_%s" % c["id"], box, Transform3D(Basis(), Vector3(0, 1.4, 0)))


func _door_x(a: float) -> float:
	return -a * 0.12


func _cabin_walls(a: float, w: float, is_lit: bool, burnt: bool) -> void:
	var tone := LIMED if rng.randf() < 0.45 and not burnt else RUBBLE
	tone = Color(tone.r, tone.g, tone.b, tone.a)
	if burnt:
		tone = Color(0.17, 0.165, 0.16, 1.0)
	var r := 0.7
	var foot := _loop(a, w, r)
	var top := _loop(a - 0.14, w - 0.14, r)
	var inner := _loop(a - THICK, w - THICK, 0.3)
	var n := foot.size()
	for k in range(n):
		var k2 := (k + 1) % n
		var f0: Vector2 = foot[k]
		var f1: Vector2 = foot[k2]
		var out := Vector3((f0.x + f1.x) / a, 0, (f0.y + f1.y) / w)
		# The straight front is cut for the door and window below.
		if f0.y > w - 0.02 and f1.y > w - 0.02:
			continue
		var h0 := EAVES
		var h1 := EAVES
		if burnt:
			h0 = EAVES * (0.72 + 0.36 * absf(sin(k * 1.7)))
			h1 = EAVES * (0.72 + 0.36 * absf(sin(k2 * 1.7)))
		var t0 := Vector3(top[k].x, h0, top[k].y)
		var t1 := Vector3(top[k2].x, h1, top[k2].y)
		KIT.quad(st, Vector3(f0.x, -1.0, f0.y), Vector3(f1.x, -1.0, f1.y), t1, t0, tone, out)
		if burnt:
			var i0 := Vector3(inner[k].x, h0, inner[k].y)
			var i1 := Vector3(inner[k2].x, h1, inner[k2].y)
			KIT.quad(st, t0, t1, i1, i0, tone, Vector3.UP)
			var b0 := Vector3(i0.x, 0.0, i0.z)
			var b1 := Vector3(i1.x, 0.0, i1.z)
			KIT.quad(st, b0, b1, i1, i0, tone * Color(0.6, 0.6, 0.6, 1), -out)
	_cabin_front(a, w, tone, is_lit, burnt)


## The front wall in strips, with a real door and window let into it.
func _cabin_front(a: float, w: float, tone: Color, is_lit: bool, burnt: bool) -> void:
	var door := _door_x(a)
	var win := a * 0.52
	var x0 := -(a - 0.7)
	var x1 := a - 0.7
	var cuts := [[door - 0.52, door + 0.52, -1.0, 1.78], [win - 0.32, win + 0.32, 0.85, 1.45]]
	var at := x0
	var face := func(xa: float, xb: float, ya: float, yb: float) -> void:
		# The wall leans in 14 cm on its way up.
		var za := w - 0.14 * clampf((ya + 1.0) / (EAVES + 1.0), 0.0, 1.0)
		var zb := w - 0.14 * clampf((yb + 1.0) / (EAVES + 1.0), 0.0, 1.0)
		KIT.quad(
			st,
			Vector3(xa, ya, za),
			Vector3(xb, ya, za),
			Vector3(xb, yb, zb),
			Vector3(xa, yb, zb),
			tone,
			Vector3.BACK
		)
	for cut in cuts:
		face.call(at, cut[0], -1.0, EAVES)
		face.call(cut[0], cut[1], cut[3], EAVES)
		if cut[2] > -0.9:
			face.call(cut[0], cut[1], -1.0, cut[2])
		_opening(cut, w, tone, is_lit, burnt)
		at = cut[1]
	face.call(at, x1, -1.0, EAVES)


func _opening(cut: Array, w: float, tone: Color, is_lit: bool, burnt: bool) -> void:
	var xa: float = cut[0]
	var xb: float = cut[1]
	var ya: float = maxf(cut[2], -0.2)
	var yb: float = cut[3]
	var z1 := w + 0.0
	var z0 := w - THICK
	var jamb := Color(tone.r, tone.g, tone.b, 0.25)
	for s in [[xa, Vector3.RIGHT], [xb, Vector3.LEFT]]:
		var x: float = s[0]
		KIT.quad(
			st,
			Vector3(x, ya, z0),
			Vector3(x, ya, z1),
			Vector3(x, yb, z1),
			Vector3(x, yb, z0),
			jamb,
			s[1]
		)
	if cut[2] > -0.9:
		KIT.quad(
			st,
			Vector3(xa, ya, z0),
			Vector3(xb, ya, z0),
			Vector3(xb, ya, z1),
			Vector3(xa, ya, z1),
			jamb,
			Vector3.UP
		)
	# Lintel: one long stone or a ship's timber.
	KIT.box(
		st,
		Transform3D(),
		Vector3((xa + xb) * 0.5, yb + 0.1, w - 0.16),
		Vector3(xb - xa + 0.5, 0.2, 0.42),
		GREY_OAK
	)
	if burnt:
		return
	var door: bool = cut[2] < -0.9
	if is_lit:
		# Hearth light: hot low in the room, dying toward the lintel.
		var g := glow()
		var rows := 5
		for k in range(rows):
			var t0 := float(k) / rows
			var t1 := float(k + 1) / rows
			var hot := PANE_HOT.lerp(Color(0.5, 0.13, 0.03, 0), pow(t0, 0.8))
			KIT.quad(
				g,
				Vector3(xa, lerpf(ya, yb, t0), z0),
				Vector3(xb, lerpf(ya, yb, t0), z0),
				Vector3(xb, lerpf(ya, yb, t1), z0),
				Vector3(xa, lerpf(ya, yb, t1), z0),
				hot * 0.9,
				Vector3.BACK
			)
	else:
		KIT.quad(
			st,
			Vector3(xa, ya, z0),
			Vector3(xb, ya, z0),
			Vector3(xb, yb, z0),
			Vector3(xa, yb, z0),
			DARK,
			Vector3.BACK
		)
	if door:
		# A half-door: the bottom leaf shut against hens and rain, the top thrown back.
		var top := 0.95 if is_lit else yb
		for k in range(5):
			var px := lerpf(xa, xb, (k + 0.5) / 5.0)
			KIT.box(
				st,
				Transform3D(),
				Vector3(px, (top + ya) * 0.5, w - 0.3),
				Vector3((xb - xa) / 5.0 - 0.02, top - ya, 0.06),
				OAK.lerp(GREY_OAK, rng.randf())
			)
		for y in [ya + 0.35, top - 0.15]:
			KIT.box(
				st,
				Transform3D(),
				Vector3((xa + xb) * 0.5, y, w - 0.25),
				Vector3(xb - xa, 0.1, 0.04),
				OAK
			)
	else:
		KIT.box(
			st,
			Transform3D(),
			Vector3((xa + xb) * 0.5, (ya + yb) * 0.5, w - 0.3),
			Vector3(0.05, yb - ya, 0.05),
			OAK
		)
		KIT.box(
			st,
			Transform3D(),
			Vector3(xb + 0.3, (ya + yb) * 0.5, w - 0.02),
			Vector3(0.56, yb - ya + 0.06, 0.05),
			GREY_OAK
		)


## Thatch as inset rings from a thick, ragged eave to the ridge.
func _thatch(a: float, c: float, tall: float) -> void:
	var rings := []
	var tones := []
	var under := []
	for p: Vector2 in _loop(a - OVERHANG - 0.1, c - OVERHANG - 0.1, 0.6):
		under.append(Vector3(p.x, EAVES + 0.1, p.y))
	var lip := []
	for p: Vector2 in _loop(a - 0.06, c - 0.06, 0.95):
		lip.append(Vector3(p.x, EAVES - 0.1 + 0.05 * sin(p.x * 9.0 + p.y * 7.0), p.y))
	rings.append(under)
	rings.append(lip)
	tones.append(0.25)
	tones.append(0.5)
	var steps := 9
	for k in range(steps + 1):
		var inset := c * 0.985 * float(k) / steps
		var ring := []
		for p: Vector2 in _loop(a - inset, c - inset, maxf(1.0 - inset * 0.5, 0.05)):
			ring.append(Vector3(p.x, _roof_y(p.x, p.y, a, c, tall), p.y))
		rings.append(ring)
		tones.append(lerpf(0.72, 1.12, float(k) / steps))
	_skin(rings, tones, THATCH)
	# The ridge: a twisted straw roll pegged down with scollops.
	var half := a - c
	var prev := Vector3(-half - 0.35, _roof_y(-half - 0.35, 0, a, c, tall) + 0.02, 0)
	for k in range(1, 11):
		var x := lerpf(-half - 0.35, half + 0.35, k / 10.0)
		var p := Vector3(x, _roof_y(x, 0, a, c, tall) + 0.04, 0)
		KIT.beam(st, prev, p, 0.24, THATCH * Color(1.05, 1.0, 0.9, 1.0))
		if k % 2:
			KIT.beam(st, p + Vector3(-0.12, 0.1, -0.2), p + Vector3(0.12, 0.1, 0.2), 0.03, GREY_OAK)
		prev = p


## Smooth sheet through rings of equal length, normals from its own shape.
func _skin(rings: Array, tones: Array, col: Color) -> void:
	var rows := rings.size()
	var cols: int = rings[0].size()
	var normals := []
	for i in range(rows):
		var row := []
		for j in range(cols):
			var across: Vector3 = rings[i][(j + 1) % cols] - rings[i][(j - 1 + cols) % cols]
			var up: Vector3 = rings[mini(i + 1, rows - 1)][j] - rings[maxi(i - 1, 0)][j]
			var nrm := across.cross(up)
			var hint: Vector3 = rings[i][j] - Vector3(rings[i][j].x * 0.6, 1.0, 0)
			if nrm.length_squared() < 1e-9:
				nrm = Vector3.UP
			if nrm.dot(hint) < 0.0:
				nrm = -nrm
			row.append(nrm.normalized())
		normals.append(row)
	for i in range(rows - 1):
		for j in range(cols):
			var j2 := (j + 1) % cols
			var v := [rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j]]
			var nn := [normals[i][j], normals[i][j2], normals[i + 1][j2], normals[i + 1][j]]
			var tt := [tones[i], tones[i], tones[i + 1], tones[i + 1]]
			var flat: Vector3 = (v[1] - v[0]).cross(v[2] - v[0])
			if flat.length_squared() < 1e-10:
				flat = (v[2] - v[0]).cross(v[3] - v[0])
			# Godot's front faces wind clockwise as seen from the front.
			var order := [0, 2, 1, 0, 3, 2] if flat.dot(nn[0]) > 0.0 else [0, 1, 2, 0, 2, 3]
			for q in order:
				st.set_normal(nn[q])
				st.set_color(Color(col.r * tt[q], col.g * tt[q], col.b * tt[q], col.a))
				st.add_vertex(v[q])


## The net of straw rope that holds the roof down in a gale, a stone on each end.
func _rope_net(a: float, c: float, tall: float) -> void:
	var over := func(x: float, z: float) -> Vector3:
		return Vector3(x, _roof_y(x, z, a, c, tall) + 0.03, z)
	var n := int(a * 2.0 / 0.95)
	for k in range(1, n):
		var x := lerpf(-a, a, float(k) / n) + rng.randf_range(-0.08, 0.08)
		var reach := minf(c, a - absf(x) + 0.05)
		if reach < 0.8:
			continue
		var prev: Vector3 = over.call(x, -c + 0.02)
		for j in range(1, 15):
			var z := lerpf(-c + 0.02, c - 0.02, j / 14.0)
			var p: Vector3 = over.call(x, z)
			KIT.beam(st, prev, p, 0.035, ROPE)
			prev = p
		for s in [-1.0, 1.0]:
			var e := Vector3(x, EAVES + 0.22, s * (c + 0.02))
			var low := e - Vector3(0, rng.randf_range(0.42, 0.6), 0)
			KIT.beam(st, e, low, 0.03, ROPE)
			KIT.rock(st, low, Vector3(0.15, 0.12, 0.13), BLOCK, rng)
	for s in [-1.0, 1.0]:
		for frac in [0.3, 0.62]:
			var z: float = s * c * (1.0 - frac)
			var half: float = a - c * frac
			var prev: Vector3 = over.call(-half, z)
			for j in range(1, 13):
				var p: Vector3 = over.call(lerpf(-half, half, j / 12.0), z)
				KIT.beam(st, prev, p, 0.03, ROPE)
				prev = p


## Old sailcloth over a hole in the front slope, weighted with stones.
func _sail_patch(a: float, c: float, tall: float) -> void:
	var x0 := rng.randf_range(-0.45, 0.1) * a
	var wide := 1.9
	var n := 6
	var at := func(i: int, j: int) -> Vector3:
		var x := x0 + wide * i / n + 0.08 * sin(j * 2.0)
		var z := lerpf(c * 0.24, c * 0.8, float(j) / n)
		return Vector3(x, _roof_y(x, z, a, c, tall) + 0.07 + 0.03 * sin(i * 2.1 + j), z)
	for i in range(n):
		for j in range(n):
			KIT.quad(
				st,
				at.call(i, j),
				at.call(i + 1, j),
				at.call(i + 1, j + 1),
				at.call(i, j + 1),
				SAIL * rng.randf_range(0.8, 1.0),
				Vector3(0, 1, 0.6)
			)
	for q in [[0, 0], [n, 0], [0, n], [n, n], [3, n]]:
		KIT.rock(st, at.call(q[0], q[1]), Vector3(0.17, 0.12, 0.15), BLOCK, rng)


func _burnt_roof(a: float, w: float) -> void:
	for k in range(6):
		var x := lerpf(-a * 0.7, a * 0.7, k / 5.0)
		var peak := Vector3(x + rng.randf_range(-0.3, 0.3), EAVES + 1.9, rng.randf_range(-0.2, 0.2))
		KIT.beam(st, Vector3(x, EAVES - 0.1, -w + 0.3), peak, 0.12, CHAR)
		if k % 3 != 1:
			KIT.beam(st, Vector3(x, EAVES - 0.1, w - 0.3), peak, 0.12, CHAR)
	KIT.beam(
		st, Vector3(-a * 0.75, EAVES + 1.85, 0), Vector3(a * 0.3, EAVES + 1.8, 0.1), 0.14, CHAR
	)
	KIT.beam(st, Vector3(a * 0.2, 0.2, 0.9), Vector3(a * 0.7, EAVES + 0.6, -0.4), 0.14, CHAR)
	for k in range(46):
		var p := Vector3(
			rng.randf_range(-a + 0.7, a - 0.7), 0.1, rng.randf_range(-w + 0.7, w - 0.7)
		)
		KIT.rock(
			st,
			p,
			Vector3(0.3, 0.16, 0.26) * rng.randf_range(0.6, 1.3),
			CHAR if k % 3 else Color(0.2, 0.19, 0.18, 0.25),
			rng
		)


func _doorstep(a: float, w: float) -> void:
	var x := _door_x(a)
	for k in range(3):
		var p := on_ground(x + rng.randf_range(-0.2, 0.2), w + 0.4 + k * 0.62, 0.0)
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, rng.randf() * 0.5), p),
			Vector3.ZERO,
			Vector3(0.95, 0.14, 0.55),
			BLOCK
		)
	# A bench stone, a pail and a creel by the wall.
	var s := on_ground(x + 1.6, w + 0.34)
	KIT.box(st, Transform3D(), s + Vector3(0, 0.4, 0), Vector3(1.3, 0.12, 0.42), BLOCK)
	for e in [-0.45, 0.45]:
		KIT.box(st, Transform3D(), s + Vector3(e, 0.16, 0), Vector3(0.22, 0.42, 0.34), BLOCK)
	var pail := on_ground(x - 1.0, w + 0.35)
	KIT.prism(st, Transform3D(), pail, 0.17, 0.2, 0.34, 9, GREY_OAK, DARK)
	KIT.prism(st, Transform3D(), on_ground(a * 0.62, w + 0.4), 0.24, 0.3, 0.42, 9, ROPE * 0.8, TAR)


# --- walls --------------------------------------------------------------------


## Drystone wall between two plan points, following the ground, capped with
## stones on edge. `wrack`: seaweed hung over it to dry for the fields.
func wall(holder: Node, w: Array, wrack: bool, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var tall: float = w[4]
	var mid := (a + c) * 0.5
	var len_m := a.distance_to(c)
	begin(mid.x, mid.y, null, rad_to_deg((c - a).angle()))
	var n := maxi(int(len_m / 0.55), 2)
	for k in range(n):
		var x0 := lerpf(-len_m * 0.5, len_m * 0.5, float(k) / n)
		var x1 := lerpf(-len_m * 0.5, len_m * 0.5, float(k + 1) / n)
		var y0 := ground(x0, 0)
		var y1 := ground(x1, 0)
		var dip := (
			1.0
			- (
				0.28
				* smoothstep(
					0.35, 0.75, float(b.noise2.get_noise_2d((mid.x + x0) * 3.0, mid.y * 3.0)) + 0.4
				)
			)
		)
		var wd := 0.32 + rng.randf_range(-0.03, 0.03)
		KIT.column(
			st,
			Transform3D(),
			x0,
			x1 + 0.02,
			-wd,
			wd,
			minf(y0, y1) - 0.5,
			y0 + tall * dip,
			y1 + tall * dip,
			RUBBLE,
			BLOCK
		)
		var cope := minf(y0, y1) + tall * dip
		for q in range(2):
			KIT.rock(
				st,
				Vector3(lerpf(x0, x1, (q + 0.5) / 2.0), cope + 0.07, rng.randf_range(-0.06, 0.06)),
				Vector3(0.2, 0.15, 0.3),
				BLOCK.lerp(RUBBLE, 0.5) * Color(0.9, 0.9, 0.9, 1),
				rng
			)
		if rng.randf() < 0.3:
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			var z := s * rng.randf_range(0.5, 0.9)
			KIT.rock(st, on_ground(x0, z, 0.05), Vector3(0.2, 0.15, 0.17), BLOCK, rng)
		if wrack and k > 1 and k < n - 2:
			for q in range(5):
				var x := lerpf(x0, x1, rng.randf())
				var side := 1.0 if q % 2 else -1.0
				var top := Vector3(x, cope + 0.22, 0)
				var tip := Vector3(
					x + rng.randf_range(-0.2, 0.2),
					cope - rng.randf_range(0.3, 0.75),
					side * rng.randf_range(0.4, 0.55)
				)
				var tone := Color(0.13, 0.095, 0.035, 0).lerp(
					Color(0.2, 0.17, 0.05, 0), rng.randf()
				)
				var wide := Vector3(rng.randf_range(0.06, 0.13), 0, 0)
				KIT.quad(
					st,
					top - wide,
					top + wide,
					tip + wide * 0.6,
					tip - wide * 0.6,
					tone,
					Vector3(0, 0.4, side)
				)
				KIT.quad(
					st,
					top - wide,
					top + wide,
					tip + wide * 0.6,
					tip - wide * 0.6,
					tone * 0.6,
					Vector3(0, -0.4, -side)
				)
	var box := BoxShape3D.new()
	box.size = Vector3(len_m, tall + 1.2, 0.6)
	finish(holder, "Wall_%02d" % i, box, Transform3D(Basis(), Vector3(0, tall * 0.4, 0)))


# --- landmarks ----------------------------------------------------------------


func lantern(at: Vector3) -> void:
	## An iron-framed horn lantern hanging with its hook at `at`.
	KIT.beam(st, at, at + Vector3(0, -0.12, 0), 0.025, IRON)
	KIT.cone(st, Transform3D(), at + Vector3(0, -0.28, 0), 0.2, 0.18, 6, IRON)
	KIT.box(glow(), Transform3D(), at + Vector3(0, -0.43, 0), Vector3(0.18, 0.27, 0.18), PANE_HOT)
	for sx in [-0.11, 0.11]:
		for sz in [-0.11, 0.11]:
			KIT.box(st, Transform3D(), at + Vector3(sx, -0.43, sz), Vector3(0.03, 0.32, 0.03), IRON)
	KIT.box(st, Transform3D(), at + Vector3(0, -0.6, 0), Vector3(0.26, 0.04, 0.26), IRON)


## A carved ship's stem set up as a gatepost: a horse's or a hound's neck, worn.
func stem_post(x: float, z: float, tall: float, lean: float) -> void:
	var p := on_ground(x, z, -0.4)
	var pts := []
	for k in range(9):
		var t := k / 8.0
		pts.append(p + Vector3(lean * t * t * 0.9, tall * t, 0))
	for k in range(8):
		KIT.beam(st, pts[k], pts[k + 1], lerpf(0.42, 0.24, k / 7.0), OAK.lerp(GREY_OAK, k / 8.0))
	var head: Vector3 = pts[8]
	KIT.box(
		st,
		Transform3D(Basis(Vector3.BACK, -lean * 0.8), head),
		Vector3(lean * 0.22, 0.05, 0),
		Vector3(0.62, 0.26, 0.24),
		GREY_OAK
	)
	KIT.beam(
		st,
		head + Vector3(-lean * 0.1, 0.1, 0.07),
		head + Vector3(-lean * 0.2, 0.36, 0.1),
		0.07,
		GREY_OAK
	)
	KIT.beam(
		st,
		head + Vector3(-lean * 0.1, 0.1, -0.07),
		head + Vector3(-lean * 0.2, 0.36, -0.1),
		0.07,
		GREY_OAK
	)


func bawn_gate(holder: Node, id: String, x: float, y: float) -> void:
	## Seen from inside: rubble piers, a wrecked ship's stem either side, plank
	## leaves standing open, a lantern. The wall runs on from the layout's walls.
	begin(x, y, [57.6, 24.0])
	for s in [-1.0, 1.0]:
		var cx: float = s * 2.9
		KIT.prism(st, Transform3D(), on_ground(cx, 0, -0.8), 0.95, 0.8, 3.3, 9, RUBBLE, BLOCK)
		for k in range(9):
			var ang := TAU * k / 9.0
			KIT.rock(
				st,
				on_ground(cx, 0, 2.55) + Vector3(cos(ang) * 0.6, 0, sin(ang) * 0.6),
				Vector3(0.26, 0.2, 0.22),
				BLOCK,
				rng
			)
		stem_post(s * 1.95, 0.45, 3.3, s)
		# Leaf thrown back against the wall, planks off a hull.
		for k in range(6):
			var u := 0.15 + k * 0.29
			var base := on_ground(s * (2.0 + u * 0.55), 0.95 + u * 0.95, 0.06)
			KIT.beam(
				st,
				base,
				base + Vector3(0, 2.1 + 0.12 * sin(k * 2.3), 0),
				0.26,
				OAK.lerp(GREY_OAK, rng.randf())
			)
	KIT.beam(st, on_ground(1.95, 0.45, 2.35), on_ground(2.7, 1.0, 2.45), 0.09, OAK)
	lantern(on_ground(2.65, 0.95, 2.4))
	for k in range(9):
		KIT.box(
			st,
			Transform3D(
				Basis(Vector3.UP, rng.randf() * 0.4),
				on_ground(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.6, 1.6), 0.02)
			),
			Vector3.ZERO,
			Vector3(0.8, 0.1, 0.5),
			BLOCK
		)
	finish(holder, "LM_%s" % id)


func hull_forge(holder: Node, id: String, x: float, y: float) -> void:
	## An upturned galley hull on low rubble walls, its waist torn open for the
	## smith (art direction panel 4: hull houses).
	begin(x, y, [66.0, 60.0])
	var half := 5.2
	for s in [[-half + 0.6, -half * 0.42], [half * 0.36, half - 0.6]]:
		KIT.column(st, Transform3D(), s[0], s[1], 1.55, 2.05, -1.0, 1.15, 1.15, RUBBLE, BLOCK)
	KIT.column(
		st, Transform3D(), -half + 0.6, half - 0.6, -2.05, -1.55, -1.0, 1.15, 1.15, RUBBLE, BLOCK
	)
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(),
			s * (half - 0.6) - 0.25,
			s * (half - 0.6) + 0.25,
			-1.7,
			1.7,
			-1.0,
			1.3,
			1.3,
			RUBBLE,
			BLOCK
		)
	KIT.quad(
		st,
		on_ground(-4.4, -1.5, 0.03),
		on_ground(4.4, -1.5, 0.03),
		on_ground(4.4, 1.5, 0.03),
		on_ground(-4.4, 1.5, 0.03),
		Color(0.1, 0.08, 0.065, 0),
		Vector3.UP
	)
	# Props, stacked iron and a rack of finished tools inside the mouth.
	for px in [-half * 0.42, half * 0.36]:
		KIT.beam(st, on_ground(px, 1.8), Vector3(px, 1.75, 1.7), 0.2, GREY_OAK)
	for k in range(7):
		KIT.beam(
			st,
			on_ground(-1.6 + k * 0.32, -1.35, 0.0),
			Vector3(-1.6 + k * 0.32, 1.35, -1.45),
			0.05,
			IRON
		)
	finish(holder, "LM_%s" % id)
	var hst := SurfaceTool.new()
	hst.begin(Mesh.PRIMITIVE_TRIANGLES)
	d.call("_hull", hst, 11.4, 4.5, 1.9, [[-1, 0.34, 0.68, 3, 7]], 411)
	var hull: Mesh = b.call("_finish", hst, d.call("_wood"), "mesh_%s_hull" % id)
	var turned := xf * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 1.65, 0))
	var box := BoxShape3D.new()
	box.size = Vector3(10.6, 3.6, 3.6)
	b.call("_prop_body", holder, "LM_%s_hull" % id, hull, turned, box, Transform3D())


func tower_house(holder: Node, id: String, x: float, y: float) -> void:
	## The sea lord's tower house, after Rockfleet: four storeys on a battered
	## foot, stepped battlements, a stone roof inside the wall-walk, a corner
	## turret with the watch fire. It rises from a basalt rock in the sea.
	begin(x, y, [x + 2.4, y - 9.0])
	xf.origin.y = 0.0
	_sea_rock(8.4, 2.4)
	var a := 4.2
	var c := 4.7
	var top := 14.2
	var t := Transform3D()
	# Battered foot, then the shaft, in lifts so the stone never stretches.
	var levels := [[0.6, 0.75], [3.2, 0.15], [8.0, 0.06], [top, 0.0]]
	for k in range(levels.size() - 1):
		var l0: Array = levels[k]
		var l1: Array = levels[k + 1]
		for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var out := Vector3(f[0], 0, f[1])
			var side := Vector3(-f[1], 0, f[0])
			var ext: float = a if f[0] != 0 else c
			var wide: float = c if f[0] != 0 else a
			var p := func(s: float, l: Array) -> Vector3:
				return out * (ext + l[1]) + side * s * (wide + l[1]) + Vector3(0, l[0], 0)
			KIT.quad(
				st, p.call(-1.0, l0), p.call(1.0, l0), p.call(1.0, l1), p.call(-1.0, l1), TOWER, out
			)
	_loops(a, c)
	_battlements(a, c, top)
	# The stone-slated roof inside the wall-walk, a chimney on each gable.
	KIT.quad(
		st,
		Vector3(-a, top, -c),
		Vector3(a, top, -c),
		Vector3(a, top, c),
		Vector3(-a, top, c),
		BLOCK,
		Vector3.UP
	)
	for s in [-1.0, 1.0]:
		KIT.quad(
			st,
			Vector3(s * (a - 1.1), top + 0.1, -c + 1.1),
			Vector3(s * (a - 1.1), top + 0.1, c - 1.1),
			Vector3(0, top + 2.3, c - 1.1),
			Vector3(0, top + 2.3, -c + 1.1),
			SLATE,
			Vector3(s, 1.0, 0)
		)
		var gz: float = s * (c - 1.1)
		KIT.tri(
			st,
			Vector3(-a + 1.1, top, gz),
			Vector3(a - 1.1, top, gz),
			Vector3(0, top + 2.35, gz),
			TOWER,
			Vector3(0, 0, s)
		)
		KIT.column(
			st, t, -0.45, 0.45, gz - 0.35, gz + 0.35, top + 1.4, top + 3.3, top + 3.3, TOWER, DARK
		)
	_turret(a, c, top)
	_barred_bridge(a, c)
	var box := BoxShape3D.new()
	box.size = Vector3(a * 2.2, 15.0, c * 2.2)
	finish(holder, "LM_%s" % id, box, Transform3D(Basis(), Vector3(0, 7.5, 0)))


func _loops(a: float, c: float) -> void:
	## Narrow loops with dressed surrounds; two have someone behind them.
	var spots := [
		[0, 1, 1.2, 11.6, true],
		[0, 1, -1.6, 8.6, false],
		[0, 1, 0.8, 5.4, true],
		[1, 0, -1.4, 11.2, false],
		[1, 0, 1.7, 8.8, true],
		[1, 0, -0.4, 5.6, false]
	]
	for s in spots:
		var out := Vector3(s[0], 0, s[1])
		var side := Vector3(s[1], 0, -s[0])
		var ext: float = (a if s[0] != 0 else c) + 0.13
		var at: Vector3 = out * ext + side * s[2] + Vector3(0, s[3], 0)
		var f := Transform3D(Basis(side, Vector3.UP, out), at)
		for e in [-0.24, 0.24]:
			KIT.box(
				st, f, Vector3(e, 0, 0), Vector3(0.2, 1.4, 0.16), BLOCK * Color(1.25, 1.25, 1.2, 1)
			)
		KIT.box(
			st, f, Vector3(0, 0.78, 0), Vector3(0.7, 0.2, 0.18), BLOCK * Color(1.25, 1.25, 1.2, 1)
		)
		KIT.box(
			st, f, Vector3(0, -0.78, 0), Vector3(0.8, 0.16, 0.24), BLOCK * Color(1.25, 1.25, 1.2, 1)
		)
		KIT.box(
			glow() if s[4] else st,
			f,
			Vector3(0, 0, -0.02),
			Vector3(0.28, 1.35, 0.06),
			PANE_HOT if s[4] else DARK
		)
	# Machicolation: a box on corbels over the door in the sea front.
	var m := Transform3D(Basis(), Vector3(-0.4, 0, c))
	KIT.box(st, m, Vector3(0, 13.6, 0.45), Vector3(2.3, 1.9, 0.9), TOWER)
	for e in [-0.9, -0.3, 0.3, 0.9]:
		KIT.column(st, m, e - 0.14, e + 0.14, 0.0, 0.75, 11.9, 12.7, 12.7, BLOCK, BLOCK)
	KIT.box(st, m, Vector3(0, 3.0, 0.12), Vector3(1.3, 2.4, 0.3), DARK)


## Irish battlements: each merlon steps up in the middle.
func _battlements(a: float, c: float, top: float) -> void:
	for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var out := Vector3(f[0], 0, f[1])
		var side := Vector3(-f[1], 0, f[0])
		var ext: float = a if f[0] != 0 else c
		var wide: float = c if f[0] != 0 else a
		var m := Transform3D(Basis(side, Vector3.UP, out), out * ext + Vector3(0, top, 0))
		KIT.column(st, m, -wide, wide, -0.42, 0.06, -0.1, 0.62, 0.62, TOWER, BLOCK)
		var n := 3
		for k in range(n):
			var u := lerpf(-wide, wide, (k + 0.5) / n)
			var gone := rng.randf() < 0.12
			KIT.column(st, m, u - 0.8, u + 0.8, -0.42, 0.06, 0.6, 1.15, 1.15, TOWER, BLOCK)
			if not gone:
				KIT.column(st, m, u - 0.38, u + 0.38, -0.42, 0.06, 1.1, 1.72, 1.72, TOWER, BLOCK)


func _turret(a: float, c: float, top: float) -> void:
	## The north-west corner turret, and the iron basket the watch fire burns in.
	var at := Vector3(-a + 0.2, 0, -c + 0.2)
	KIT.prism(st, Transform3D(), at + Vector3(0, top - 2.6, 0), 0.5, 1.35, 1.2, 10, TOWER, TOWER)
	KIT.prism(st, Transform3D(), at + Vector3(0, top - 1.4, 0), 1.35, 1.35, 3.0, 10, TOWER, BLOCK)
	for k in range(8):
		var ang := TAU * k / 8.0
		var o := Vector3(cos(ang), 0, sin(ang))
		KIT.beam(
			st,
			at + o * 0.32 + Vector3(0, top + 1.6, 0),
			at + o * 0.62 + Vector3(0, top + 2.5, 0),
			0.06,
			IRON
		)
	for k in range(14):
		KIT.rock(
			glow(),
			(
				at
				+ Vector3(
					rng.randf_range(-0.35, 0.35),
					top + 1.95 + rng.randf() * 0.25,
					rng.randf_range(-0.35, 0.35)
				)
			),
			Vector3(0.16, 0.12, 0.15),
			PANE,
			rng
		)


## Where the watch fire burns, in the zone.
func watch_fire(x: float, y: float) -> Vector3:
	begin(x, y, [x + 2.4, y - 9.0])
	xf.origin.y = 0.0
	return xf * Vector3(-4.0, 16.3, -4.5)


func _sea_rock(r: float, tall: float) -> void:
	var n := 0
	for ix in range(-11, 12):
		for iz in range(-11, 12):
			var p := Vector2(ix * 0.92 + (0.46 if iz % 2 else 0.0), iz * 0.8)
			var edge := r * (1.0 + 0.2 * sin(p.angle() * 3.0 + 1.0) + 0.1 * sin(p.angle() * 7.0))
			if p.length() > edge or (absf(p.x) < 3.4 and absf(p.y) < 3.9):
				continue
			var fall := 1.0 - p.length() / edge
			var h := lerpf(0.4, tall, clampf(fall * 2.4, 0.0, 1.0)) * rng.randf_range(0.65, 1.15)
			KIT.prism(
				st,
				Transform3D(Basis(Vector3.UP, rng.randf() * 0.2), Vector3(p.x, -2.0, p.y)),
				Vector3.ZERO,
				0.56,
				0.53,
				h + 2.0,
				6,
				BASALT * Color(1, 1, 1, 1),
				Color(0.24, 0.25, 0.22, 0.25)
			)
			n += 1


func _barred_bridge(_a: float, c: float) -> void:
	## A plank gangway from the cliff to the first-floor door, barred at this end.
	var y := 11.7
	var z0 := -c - 0.1
	var z1 := z0 - 3.4
	KIT.box(st, Transform3D(), Vector3(0.6, y + 1.1, -c - 0.02), Vector3(1.4, 2.2, 0.2), OAK)
	var n := 11
	for k in range(n):
		var z := lerpf(z0, z1, (k + 0.5) / n)
		if k == 6:
			continue
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), Vector3(0.6, y - 0.03, z)),
			Vector3.ZERO,
			Vector3(1.5, 0.07, 0.27),
			GREY_OAK * rng.randf_range(0.7, 1.05)
		)
	for s in [-0.1, 1.3]:
		KIT.beam(st, Vector3(s, y - 0.14, z0), Vector3(s, y - 0.14, z1 - 0.6), 0.14, TAR)
		KIT.beam(st, Vector3(s, y - 0.2, z1), Vector3(s, y + 1.15, z1), 0.12, OAK)
		KIT.beam(st, Vector3(s, y + 1.0, z0), Vector3(s, y + 0.86, (z0 + z1) * 0.5), 0.035, ROPE)
		KIT.beam(st, Vector3(s, y + 0.86, (z0 + z1) * 0.5), Vector3(s, y + 1.05, z1), 0.035, ROPE)
	for k in range(3):
		KIT.beam(
			st,
			Vector3(-0.5, y + 0.35 + k * 0.35, z1 - 0.1),
			Vector3(1.8, y + 0.55 + k * 0.28, z1 - 0.12),
			0.16,
			GREY_OAK
		)


func stair_gate(holder: Node, id: String, x: float, y: float) -> void:
	## The way down to the dead lighthouse: a barricade of ship's timbers with a
	## gap, sharpened stakes outward, a lantern each side.
	begin(x, y, [122.0, 100.4])
	for s in [-1.0, 1.0]:
		for k in range(7):
			var u: float = s * (1.55 + k * 0.42)
			var p := on_ground(u, rng.randf_range(-0.12, 0.12), -0.5)
			KIT.beam(
				st,
				p,
				p + Vector3(rng.randf_range(-0.12, 0.12), 2.3 + rng.randf() * 0.7, 0),
				rng.randf_range(0.22, 0.34),
				OAK.lerp(GREY_OAK, rng.randf())
			)
		for h in [0.7, 1.5]:
			KIT.beam(st, on_ground(s * 1.35, 0.25, h), on_ground(s * 4.4, 0.25, h + 0.1), 0.17, TAR)
		for k in range(5):
			var q := on_ground(s * (1.9 + k * 0.6), -0.4, 0.2)
			KIT.beam(st, q, q + Vector3(s * 0.2, 1.1, -1.4), 0.1, GREY_OAK)
		KIT.beam(st, on_ground(s * 1.55, 0.05, 2.5), on_ground(s * 1.55, 0.7, 2.75), 0.09, OAK)
		lantern(on_ground(s * 1.55, 0.66, 2.74))
	for k in range(8):
		KIT.rock(
			st,
			on_ground(
				rng.randf_range(2.0, 4.6) * (1 if k % 2 else -1), rng.randf_range(0.4, 0.9), 0.1
			),
			Vector3(0.34, 0.24, 0.28),
			BLOCK,
			rng
		)
	finish(holder, "LM_%s" % id)


## Columnar basalt under every stretch of edge the camera can see, with fallen
## blocks at its foot. One mesh per 24 m so the camera culls the rest.
func cliffs(holder: Node) -> void:
	var poly: Array = b.z["sea"]["polygon"]
	var run := 0.0
	var chunk := -1
	for i in range(poly.size() - 1):
		var a := Vector2(poly[i][0], poly[i][1])
		var c := Vector2(poly[i + 1][0], poly[i + 1][1])
		var along := (c - a).normalized()
		# The land is on this side; out points to sea.
		var out := Vector2(-along.y, along.x)
		var probe := (a + c) * 0.5 + out * 1.5
		if float(b.field_at(b.sd_sea, probe.x, probe.y)) > 0.0:
			out = -out
		if out.dot(Vector2(0.7071, -0.7071)) < 0.2 or a.length() > 210.0 or c.length() > 210.0:
			continue
		var t := 0.0
		while t < a.distance_to(c):
			var p := a + along * t
			t += 0.8
			run += 0.8
			if p.y < b.by0 or p.x > b.bx1:
				continue
			if int(run / 24.0) != chunk or st == null:
				if chunk >= 0:
					finish(holder, "Cliff_%02d" % chunk)
				chunk = int(run / 24.0)
				begin(p.x, p.y)
				xf = Transform3D(Basis(), w3(p.x, p.y, 0.0))
			_cliff_step(p, out)
		# Round the corner to the next stretch, or a strip of bare slope shows.
		if i + 2 < poly.size() and chunk >= 0 and st != null:
			var c2 := (Vector2(poly[i + 2][0], poly[i + 2][1]) - c).normalized()
			var out2 := Vector2(-c2.y, c2.x) * signf(out.dot(Vector2(-along.y, along.x)))
			for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
				_cliff_step(c, out.lerp(out2, f).normalized())
	finish(holder, "Cliff_%02d" % chunk)


func _cliff_step(p: Vector2, out: Vector2) -> void:
	var brow := 0.0
	for back in [1.6, 2.4, 3.2]:
		brow = maxf(brow, b.h_at(p.x - out.x * back, p.y - out.y * back))
	# Only ever outward: pulled in, a column vanishes inside the ground's own slope.
	var bulge: float = 0.2 + absf(b.noise.get_noise_2d(p.x * 3.0, p.y * 3.0)) * 1.2
	# Whole stacks have slipped here and there, so the face steps and breaks.
	var slip := clampf(float(b.noise2.get_noise_2d(p.x * 2.6 + 90.0, p.y * 2.6)) * 1.6, -0.35, 0.3)
	for row in range(-1, 5):
		var q := (
			p
			+ out * (-0.9 + row * 0.74 + bulge)
			+ Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))
		)
		var share: float = [1.0, 0.985, 0.78 + slip, 0.42 + slip * 0.8, 0.16][maxi(row, 0)]
		var h := (
			brow * share * (1.0 - (0.0 if row < 2 else 0.24 * rng.randf()))
			- (0.12 + 0.25 * rng.randf())
		)
		if row <= 0:
			h = maxf(
				float(b.h_at(q.x, q.y)) + 0.05,
				brow - rng.randf_range(0.12, 0.5) - (0.25 if row == 0 else 0.0)
			)
		var top := Color(0.13, 0.135, 0.075, 0.25) if row < 2 else Color(0.27, 0.28, 0.25, 0.25)
		var tone := BASALT * Color(1, 1, 1, 1)
		tone = tone.lerp(Color(0.24, 0.22, 0.2, 0.25), rng.randf() * 0.45)
		var at := w3(q.x, q.y, -1.6) - xf.origin
		var turn := Transform3D(Basis(Vector3.UP, rng.randf() * 0.3), at)
		KIT.prism(st, turn, Vector3.ZERO, 0.6, 0.56, h + 1.6, 6, tone, top)
	if rng.randf() < 0.55:
		var f := p + out * rng.randf_range(3.0, 6.0) + Vector2(rng.randf(), rng.randf())
		KIT.rock(
			st,
			w3(f.x, f.y, rng.randf_range(-0.2, 0.25)) - xf.origin,
			Vector3(0.9, 0.7, 0.8) * rng.randf_range(0.5, 1.3),
			BASALT,
			rng
		)
