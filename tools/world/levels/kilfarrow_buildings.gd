extends "res://tools/world/levels/ballywrack_yard.gd"
## The houses of Kilfarrow, the Act 3 town (World & Levels tool, not shipped): two
## storeys of limewashed rubble under steep thatch or stone slate, chimneys on the
## gables, cut-stone windows with candlelight behind leaded panes. The town's stone
## works (gate, walls, abbey) are in kilfarrow_works.gd. Shares its small parts with
## Ballywrack. Vertex alpha picks the pattern in town_stone.gdshader.
##
## Reference: concept pack 2026-12-21-act3-kilfarrow-abbey-town. Original work.

const WASH := {
	"white": Color(0.56, 0.54, 0.5, 0.6),
	"ochre": Color(0.5, 0.36, 0.17, 0.6),
	"rose": Color(0.5, 0.31, 0.25, 0.6),
	"grey": Color(0.36, 0.37, 0.38, 0.6),
	"rubble": Color(0.33, 0.315, 0.305, 1.0),
}
const STRAW_ROOF := Color(0.335, 0.25, 0.14, 0.14)
const SLATES := Color(0.215, 0.215, 0.235, 0.4)
const DRESSED := Color(0.43, 0.415, 0.39, 0.25)
const WALL := Color(0.31, 0.3, 0.3, 1.0)
const CANDLE := Color(1.0, 0.55, 0.19, 0.0)
const CANDLE_LOW := Color(0.62, 0.23, 0.06, 0.0)
const NIGHT := Color(0.03, 0.032, 0.045, 0.0)
const LEAD := Color(0.05, 0.048, 0.05, 0.0)
const TO_CAMERA := Vector3(0.7071, 0.0, 0.7071)
const VIOLET := Color(0.5, 0.26, 1.0, 0.0)

## True while a piece the road runs through is being built (town_stone cut_open).
var opens := false


func begin(x: float, y: float, face: Variant = null, yaw := 0.0) -> void:
	super(x, y, face, yaw)
	opens = false
	rng.seed = hash("kilfarrow_%.1f_%.1f" % [x, y])


func finish(holder: Node, id: String, shape: Shape3D = null, shape_xf := Transform3D()) -> Node3D:
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("stone_mat", opens))
	if lit:
		mesh = fire.commit(mesh)
		mesh.surface_set_material(1, d.call("glass_mat", opens))
	b.save_res(mesh, "mesh_%s" % id.to_lower())
	return b.call("_prop_body", holder, id, mesh, xf, shape, shape_xf)


## Tells the light pass where something burns: kind, local place.
func source(kind: String, at: Vector3) -> void:
	d.sources.append([kind, xf * at])


## A second, third... collider on a finished piece.
func block(node: Node, id: String, centre: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = centre
	b.add(node, cs, id)


static func slab(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


func lantern(at: Vector3, kind := "lantern") -> void:
	super(at)
	source(kind, at + Vector3(0, -0.43, 0))


func box(t: Transform3D, c: Vector3, s: Vector3, col: Color) -> void:
	KIT.box(st, t, c, s, col)


## Darker or lighter by `k` with the pattern (alpha) kept.
static func dim(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## One set stone with worn shoulders: a flat crown a little smaller than its foot.
func _sett(t: Transform3D, size: Vector3, col: Color) -> void:
	var foot := []
	var crown := []
	for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var off := Vector3(q.x * size.x * 0.5, 0, q.y * size.z * 0.5)
		off *= rng.randf_range(0.92, 1.02)
		foot.append(t * (off + Vector3(0, -size.y * 0.5, 0)))
		crown.append(t * (off * Vector3(0.82, 0, 0.74) + Vector3(0, size.y * 0.5, 0)))
	KIT.quad(st, crown[0], crown[1], crown[2], crown[3], col, t.basis.y)
	for k in range(4):
		var n := (k + 1) % 4
		var out: Vector3 = (foot[k] + foot[n]) * 0.5 - t.origin + t.basis.y * 0.1
		KIT.quad(st, foot[k], foot[n], crown[n], crown[k], dim(col, 0.8), out)


## A yard wall's coping: rough slabs set on edge, close as books and leaning on each
## other, not lumps laid on top.
func _cope_stone(at: Vector3, half: Vector3) -> void:
	var x := -half.x * 0.72
	while x < half.x * 0.85:
		var thick := rng.randf_range(0.075, 0.13)
		var size := Vector3(thick, half.y * rng.randf_range(1.5, 2.3), half.z * 2.05)
		size.z *= rng.randf_range(0.86, 1.08)
		var lean := Basis(Vector3.BACK, rng.randf_range(-0.05, 0.2))
		lean = Basis(Vector3.UP, rng.randf_range(-0.09, 0.09)) * lean
		var spot := at + Vector3(x + thick * 0.5, size.y * 0.32 - half.y * 0.5, 0)
		_sett(Transform3D(lean, spot), size, vary(dim(DRESSED, 0.72), 0.26))
		x += thick + 0.012


func vary(col: Color, amount := 0.2) -> Color:
	var k := rng.randf_range(1.0 - amount, 1.0 + amount)
	return Color(col.r * k, col.g * k, col.b * k, col.a)


# --- walls and openings -------------------------------------------------------


## A frame standing on a wall: its middle at the foot, +z pointing out of it.
static func frame(centre: Vector3, out: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), centre)


## A wall face with openings: columns of [x0, x1, [[y0, y1, kind], ...]], from left
## to right as seen from outside.
func face(t: Transform3D, wide: float, y0: float, y1: float, tone: Color, cuts := []) -> void:
	var at := -wide * 0.5
	for cut in cuts:
		_patch(t, at, cut[0], y0, y1, tone)
		var from := y0
		for q in cut[2]:
			_patch(t, cut[0], cut[1], from, q[0], tone)
			opening(t, [cut[0], cut[1], q[0], q[1]], tone, q[2])
			from = q[1]
		_patch(t, cut[0], cut[1], from, y1, tone)
		at = cut[1]
	_patch(t, at, wide * 0.5, y0, y1, tone)


func _patch(t: Transform3D, x0: float, x1: float, y0: float, y1: float, tone: Color) -> void:
	if x1 - x0 < 0.01 or y1 - y0 < 0.01:
		return
	KIT.quad(
		st,
		t * Vector3(x0, y0, 0),
		t * Vector3(x1, y0, 0),
		t * Vector3(x1, y1, 0),
		t * Vector3(x0, y1, 0),
		tone,
		t.basis.z
	)


## kind: "lit", "dark" (glass), "shut" (boards), "door", "hall" (an open, lit door),
## "violet" (the abbey's glass), "loop", "lit_loop".
func opening(t: Transform3D, r: Array, tone: Color, kind: String) -> void:
	var x0: float = r[0]
	var x1: float = r[1]
	var y0: float = r[2]
	var y1: float = r[3]
	var wide := x1 - x0
	var tall := y1 - y0
	var mid := (x0 + x1) * 0.5
	var deep := -0.3
	var jamb := Color(tone.r, tone.g, tone.b, 0.25)
	for s in [[x0, 1.0], [x1, -1.0]]:
		KIT.quad(
			st,
			t * Vector3(s[0], y0, deep),
			t * Vector3(s[0], y0, 0),
			t * Vector3(s[0], y1, 0),
			t * Vector3(s[0], y1, deep),
			jamb,
			t.basis.x * float(s[1])
		)
	KIT.quad(
		st,
		t * Vector3(x0, y0, deep),
		t * Vector3(x1, y0, deep),
		t * Vector3(x1, y0, 0),
		t * Vector3(x0, y0, 0),
		jamb,
		t.basis.y
	)
	_surround(t, r, kind)
	var hot := kind in ["lit", "hall", "violet", "lit_loop"]
	var rows := 4
	for k in range(rows):
		var k0 := float(k) / rows
		var k1 := float(k + 1) / rows
		var glass := NIGHT
		if kind == "violet":
			glass = VIOLET * lerpf(0.55, 0.16, k0)
		elif hot:
			glass = CANDLE.lerp(CANDLE_LOW, k0 * 0.8)
		KIT.quad(
			glow() if hot else st,
			t * Vector3(x0, lerpf(y0, y1, k0), deep),
			t * Vector3(x1, lerpf(y0, y1, k0), deep),
			t * Vector3(x1, lerpf(y0, y1, k1), deep),
			t * Vector3(x0, lerpf(y0, y1, k1), deep),
			glass,
			t.basis.z
		)
	match kind:
		"lit", "dark", "violet":
			_leading(t, r, deep + 0.03)
			# Only a window the camera can see is worth a lamp.
			if kind == "lit" and (xf.basis * t.basis.z).dot(TO_CAMERA) > 0.3:
				source("window", t * Vector3(mid, y0 + tall * 0.45, 0.1))
		"door", "shut":
			var n := maxi(int(wide / 0.2), 3)
			for k in range(n):
				box(
					t,
					Vector3(lerpf(x0, x1, (k + 0.5) / n), (y0 + y1) * 0.5, deep + 0.1),
					Vector3(wide / n - 0.015, tall, 0.06),
					vary(OAK.lerp(GREY_OAK, 0.3))
				)
			for y in [y0 + tall * 0.18, y1 - tall * 0.18]:
				box(t, Vector3(mid, y, deep + 0.15), Vector3(wide, 0.08, 0.03), IRON)
		"hall":
			# The leaf thrown back against the wall, and what stands in the light.
			box(
				t,
				Vector3(x1 + wide * 0.42, (y0 + y1) * 0.5, 0.09),
				Vector3(wide * 0.86, tall - 0.06, 0.07),
				OAK
			)
			source("hall", t * Vector3(mid, y0 + tall * 0.5, 0.3))
		"lit_loop":
			# No halo on a wall that opens: it would hang in the air.
			if not opens:
				source("loop", t * Vector3(mid, (y0 + y1) * 0.5, 0.1))


## Cut stone round an opening: alternate long and short blocks, a sill, a lintel
## (a hood mould over the grander windows).
func _surround(t: Transform3D, r: Array, kind: String) -> void:
	var x0: float = r[0]
	var x1: float = r[1]
	var y0: float = r[2]
	var y1: float = r[3]
	var mid := (x0 + x1) * 0.5
	var wide := x1 - x0
	var h := 0.27
	var n := maxi(int(round((y1 - y0) / h)), 1)
	h = (y1 - y0) / n
	for k in range(n):
		var w := 0.3 if k % 2 == 0 else 0.17
		var y := y0 + (k + 0.5) * h
		box(t, Vector3(x0 - w * 0.5, y, -0.05), Vector3(w, h - 0.015, 0.15), vary(DRESSED, 0.12))
		box(t, Vector3(x1 + w * 0.5, y, -0.05), Vector3(w, h - 0.015, 0.15), vary(DRESSED, 0.12))
	box(t, Vector3(mid, y1 + 0.12, -0.04), Vector3(wide + 0.5, 0.24, 0.18), vary(DRESSED, 0.1))
	if kind in ["lit", "dark", "shut", "violet"]:
		box(t, Vector3(mid, y0 - 0.06, 0.0), Vector3(wide + 0.44, 0.13, 0.26), DRESSED)
	if kind in ["lit", "dark"] and wide > 0.9:
		box(t, Vector3(mid, y1 + 0.28, 0.05), Vector3(wide + 0.66, 0.08, 0.2), DRESSED)


## Mullions of stone and a lattice of lead.
func _leading(t: Transform3D, r: Array, z: float) -> void:
	var x0: float = r[0]
	var x1: float = r[1]
	var y0: float = r[2]
	var y1: float = r[3]
	var lights := maxi(int(round((x1 - x0) / 0.5)), 1)
	for k in range(1, lights):
		var x := lerpf(x0, x1, float(k) / lights)
		box(t, Vector3(x, (y0 + y1) * 0.5, z + 0.08), Vector3(0.1, y1 - y0, 0.14), DRESSED)
	var step := 0.24
	var x := x0 - (y1 - y0)
	while x < x1:
		for s in [1.0, -1.0]:
			var a := Vector2(x, y0) if s > 0.0 else Vector2(x, y1)
			var c := Vector2(x + (y1 - y0), y1) if s > 0.0 else Vector2(x + (y1 - y0), y0)
			var ta := clampf((x0 - a.x) / (c.x - a.x), 0.0, 1.0)
			var tc := clampf((x1 - a.x) / (c.x - a.x), 0.0, 1.0)
			if tc - ta > 0.05:
				var p := a.lerp(c, ta)
				var q := a.lerp(c, tc)
				KIT.beam(st, t * Vector3(p.x, p.y, z), t * Vector3(q.x, q.y, z), 0.022, LEAD)
		x += step


# --- roofs ----------------------------------------------------------------------


## A gabled roof over a box `long` (local x, along the ridge) by `span` (z), its
## walls ending at `eaves`. `t` places it.
func roof(
	t: Transform3D, long: float, span: float, eaves: float, rise: float, kind: String
) -> void:
	var straw := kind == "thatch"
	var col := STRAW_ROOF if straw else SLATES
	var thick := 0.34 if straw else 0.12
	var over := 0.48 if straw else 0.3
	var verge := 0.34 if straw else 0.12
	var half := span * 0.5
	var run := half + over
	var nx := maxi(int(long / 0.9), 4)
	var nz := 5
	var seed_at := rng.randf() * 50.0
	var top := func(i: int, j: int, s: float) -> Vector3:
		var u := float(i) / nx
		var v := float(j) / nz
		var x := lerpf(-long * 0.5 - verge, long * 0.5 + verge, u)
		var out := run * v
		var y := eaves + rise * (1.0 - out / half)
		# Old rafters: the ridge dips in the middle, the coat swells and thins.
		y -= 0.2 * sin(PI * u) * (1.0 - v)
		var soft: float = b.noise2.get_noise_2d(x * 3.0 + seed_at, out * 3.0 + s * 20.0)
		y += soft * (0.13 if straw else 0.05)
		if straw:
			y += 0.12 * sin(PI * v)
		return Vector3(x, y + thick, s * out)
	for s in [1.0, -1.0]:
		for i in range(nx):
			for j in range(nz):
				var a: Vector3 = top.call(i, j, s)
				var c: Vector3 = top.call(i + 1, j, s)
				var e: Vector3 = top.call(i + 1, j + 1, s)
				var f: Vector3 = top.call(i, j + 1, s)
				KIT.quad(st, t * a, t * c, t * e, t * f, col, t.basis * Vector3(0, 1, s))
			# The cut edge along the eaves.
			var p: Vector3 = top.call(i, nz, s)
			var q: Vector3 = top.call(i + 1, nz, s)
			var drop := Vector3(0, -thick * rng.randf_range(1.0, 1.25), -s * 0.12)
			KIT.quad(
				st,
				t * p,
				t * q,
				t * (q + drop),
				t * (p + drop),
				col * Color(0.62, 0.6, 0.58, 1.0),
				t.basis * Vector3(0, 0, s)
			)
		for e in [[0, -1.0], [nx, 1.0]]:
			for j in range(nz):
				var p: Vector3 = top.call(e[0], j, s)
				var q: Vector3 = top.call(e[0], j + 1, s)
				var down := Vector3(0, -thick * 1.15, 0)
				KIT.quad(
					st,
					t * p,
					t * q,
					t * (q + down),
					t * (p + down),
					col * Color(0.7, 0.68, 0.66, 1.0),
					t.basis.x * float(e[1])
				)
	_ridge(t, top, nx, straw)


func _ridge(t: Transform3D, top: Callable, nx: int, straw: bool) -> void:
	for i in range(nx):
		var a: Vector3 = top.call(i, 0, 1.0)
		var c: Vector3 = top.call(i + 1, 0, 1.0)
		if not straw:
			var m := (a + c) * 0.5
			box(
				t,
				m + Vector3(0, 0.02, 0),
				Vector3((c - a).x - 0.03, 0.14, 0.3),
				vary(DRESSED, 0.15)
			)
			continue
		# A saddle of new straw pegged over the ridge with bent rods.
		for s in [1.0, -1.0]:
			var lo0: Vector3 = top.call(i, 1, s)
			var lo1: Vector3 = top.call(i + 1, 1, s)
			var lift := Vector3(0, 0.07, s * 0.02)
			var fresh := Color(0.4, 0.325, 0.19, 0.14)
			KIT.quad(
				st,
				t * (a + Vector3(0, 0.1, 0)),
				t * (c + Vector3(0, 0.1, 0)),
				t * (c.lerp(lo1, 0.85) + lift),
				t * (a.lerp(lo0, 0.85) + lift),
				fresh,
				t.basis * Vector3(0, 1, s)
			)
			var rod := Vector3(0, 0.12, 0)
			var p := a.lerp(lo0, 0.18) + rod
			var q := (a.lerp(lo0, 0.7) + c.lerp(lo1, 0.7)) * 0.5 + rod
			var r := c.lerp(lo1, 0.18) + rod
			KIT.beam(st, t * p, t * q, 0.035, ROPE)
			KIT.beam(st, t * q, t * r, 0.035, ROPE)


## A gable: the triangle of wall under the roof's end.
func gable(t: Transform3D, span: float, eaves: float, rise: float, tone: Color) -> void:
	KIT.tri(
		st,
		t * Vector3(-span * 0.5, eaves, 0),
		t * Vector3(span * 0.5, eaves, 0),
		t * Vector3(0, eaves + rise, 0),
		tone,
		t.basis.z
	)


func chimney(t: Transform3D, x: float, y0: float, top: float, smoke: bool) -> void:
	box(t, Vector3(x, (y0 + top) * 0.5, 0), Vector3(0.8, top - y0, 1.15), WALL)
	box(t, Vector3(x, top + 0.02, 0), Vector3(0.98, 0.14, 1.33), DRESSED)
	for z in [-0.28, 0.28]:
		KIT.prism(st, t, Vector3(x, top + 0.08, z), 0.17, 0.14, 0.34, 8, CLAY * 0.8, NIGHT)
	if smoke:
		source("smoke", t * Vector3(x, top + 0.6, -0.28))


# --- a house --------------------------------------------------------------------


func house(holder: Node, h: Dictionary) -> void:
	begin(h["pos"][0], h["pos"][1], h["face"])
	var front: float = h["size"][0]
	var depth: float = h["size"][1]
	var eaves: float = h["eaves"]
	var tone: Color = WASH[h["wash"]]
	var straw: bool = h["roof"] == "thatch"
	var gabled: bool = h["front"] == "gable"
	var foot := -1.2
	var half_f := front * 0.5
	var half_d := depth * 0.5
	var spare := [int(h["panes"])]
	var win := func() -> String:
		spare[0] -= 1
		return "lit" if spare[0] >= 0 else ("dark" if rng.randf() < 0.55 else "shut")
	# Two storeys if the eaves allow, else one with a loft.
	var upper := eaves > 4.0
	var hall := "hall" if h["id"] in b.z["kilfarrow"].get("open_doors", []) else "door"
	var up := func() -> Array: return [[2.95, 3.85, win.call()]] if upper else []
	var south: bool = xf.basis.z.z > 0.5 or xf.basis.z.x > 0.5
	var a := -half_f + 0.9
	var col_a := [a, a + 1.05, [[0.0, 2.05, hall]] + up.call()]
	var col_b := [a + 2.0, a + 3.0, [[0.95, 1.95, win.call()]] + up.call()]
	var cuts := [col_a, col_b]
	if front > 6.7:
		cuts.append([half_f - 1.75, half_f - 0.85, [[0.95, 1.95, win.call()]] + up.call()])
	face(frame(Vector3(0, 0, half_d), Vector3.BACK), front, foot, eaves, tone, cuts)
	var side := [[-0.55, 0.45, [[1.0, 1.9, win.call()]] + up.call()]]
	face(frame(Vector3(half_f, 0, 0), Vector3.RIGHT), depth, foot, eaves, tone, side)
	side = [[-0.4, 0.5, [[1.0, 1.9, win.call()]] + up.call()]]
	face(frame(Vector3(-half_f, 0, 0), Vector3.LEFT), depth, foot, eaves, tone, side)
	var back := [[-1.4, -0.5, [[1.0, 1.9, win.call()]]], [1.0, 1.9, up.call()]]
	face(frame(Vector3(0, 0, -half_d), Vector3.FORWARD), front, foot, eaves, tone, back)
	_quoins(half_f, half_d, eaves)
	var t := Transform3D() if not gabled else Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3())
	var long := front if not gabled else depth
	var span := depth if not gabled else front
	var rise := span * (0.56 if straw else 0.5)
	for s in [1.0, -1.0]:
		var end := t * frame(Vector3(s * long * 0.5, 0, 0), Vector3(s, 0, 0))
		gable(end, span, eaves, rise, tone)
		if s < 0.0 or gabled:
			# A loft light in the gable.
			var g := end * Transform3D(Basis(), Vector3(0, 0, 0.32))
			opening(g, [-0.3, 0.3, eaves + rise * 0.25, eaves + rise * 0.25 + 0.7], tone, "dark")
	roof(t, long, span, eaves, rise, h["roof"])
	chimney(t, -long * 0.5 + 0.55, eaves, eaves + rise + 0.95, h["smoke"])
	if h.get("jetty", false):
		_jetty(front, half_d, eaves, tone)
	if upper and south:
		_house_foot(front, half_d)
	var tall := eaves + rise * 0.6
	finish(
		holder,
		"House_%s" % h["id"],
		slab(Vector3(front, tall, depth)),
		Transform3D(Basis(), Vector3(0, tall * 0.5, 0))
	)


func _quoins(half_f: float, half_d: float, eaves: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var y := -0.3
			var k := 0
			while y < eaves - 0.2:
				var size := Vector3(0.62, 0.3, 0.34) if k % 2 == 0 else Vector3(0.34, 0.3, 0.62)
				var c := Vector3(
					sx * (half_f - size.x * 0.5 + 0.035),
					y + 0.16,
					sz * (half_d - size.z * 0.5 + 0.035)
				)
				box(Transform3D(), c, size, vary(DRESSED * Color(0.86, 0.86, 0.86, 1.0), 0.14))
				y += 0.33
				k += 1


## An upper room leaning out over the street on oak brackets: frame and limed panel.
func _jetty(front: float, half_d: float, eaves: float, tone: Color) -> void:
	var out := 0.75
	var lo := 2.5
	var w := front - 0.7
	var t := Transform3D(Basis(), Vector3(0, 0, half_d))
	box(t, Vector3(0, (lo + eaves) * 0.5, out * 0.5), Vector3(w, eaves - lo, out), tone)
	var z := out + 0.03
	for y in [lo + 0.08, (lo + eaves) * 0.5 + 0.35, eaves - 0.08]:
		box(t, Vector3(0, y, z), Vector3(w + 0.1, 0.17, 0.1), OAK)
	for k in range(7):
		var x := lerpf(-w * 0.5 + 0.06, w * 0.5 - 0.06, k / 6.0)
		box(t, Vector3(x, (lo + eaves) * 0.5, z), Vector3(0.15, eaves - lo, 0.09), vary(OAK, 0.25))
	for s in [1.0, -1.0]:
		KIT.beam(
			st,
			t * Vector3(s * w * 0.46, lo + 0.1, z),
			t * Vector3(s * w * 0.18, eaves - 0.1, z),
			0.13,
			OAK
		)
	for x in [-w * 0.42, 0.0, w * 0.42]:
		KIT.beam(
			st, t * Vector3(x, lo - 0.85, 0.0), t * Vector3(x, lo + 0.02, out - 0.1), 0.17, OAK
		)
	opening(
		t * Transform3D(Basis(), Vector3(0, 0, out + 0.34)), [-0.7, 0.7, 3.25, 4.15], OAK, "lit"
	)


## What gathers along a house front: a step, a butt under the eaves, a stone or two.
func _house_foot(front: float, half_d: float) -> void:
	var z := half_d + 0.32
	box(
		Transform3D(),
		on_ground(-front * 0.5 + 1.42, z, 0.02),
		Vector3(1.4, 0.24, 0.6),
		vary(DRESSED)
	)
	cask(on_ground(front * 0.5 - 0.45, half_d + 0.42))
	for k in range(5):
		KIT.rock(
			st,
			on_ground(
				rng.randf_range(-0.4, 0.5) * front, half_d + rng.randf_range(0.1, 0.35), 0.03
			),
			Vector3(0.17, 0.12, 0.14),
			DRESSED,
			rng
		)
