extends "res://tools/world/levels/solasi_works.gd"
## The Solasi's great pieces (World & Levels tool, not shipped): the Binding Lens
## and its court, the armillary, the college, the star tower, the gates at both
## ends. Workshops and gear are in solasi_works.gd, which this extends. Matched
## to docs/art/inspiration/2026-12-26-act4-solasi-quarter. Original work.

const LENS_SHADER := preload("res://assets/shaders/world/solasi_lens.gdshader")
const LENS_R := 3.9
const LENS_H := 5.2


## A bronze hoop of n bars, radius r, in the local xy plane of xf.
func _hoop(xf: Transform3D, r: float, w: float, n: int, col: Color, studs := 0) -> void:
	for k in range(n):
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		KIT.beam(
			st,
			xf * Vector3(cos(a0) * r, sin(a0) * r, 0),
			xf * Vector3(cos(a1) * r, sin(a1) * r, 0),
			w,
			col
		)
	for k in range(studs):
		var turn := xf * Transform3D(Basis(Vector3.BACK, TAU * k / studs), Vector3.ZERO)
		KIT.box(st, turn, Vector3(r, 0, w * 0.55), Vector3(w * 0.7, 0.07, 0.07), GILT)


func _lm_great_lens() -> void:
	## It faces the court, tipped back to the sky, on worn steps between two piers.
	var face := Basis(Vector3.UP, PI * 0.25)
	var o := Transform3D(face, Vector3.ZERO)
	var y := -0.3
	for s in [[5.4, 0.62], [4.7, 0.32], [4.0, 0.32]]:
		KIT.prism(st, o, Vector3(0, y, 0), s[0], s[0] - 0.05, s[1], 28, ASHLAR, PAVING)
		y += s[1]
	for sx in [-1.0, 1.0]:
		var h := y
		while h < LENS_H - 0.5:
			var f := 1.0 - (h - y) / 9.0
			var l := rng.randf_range(0.46, 0.6)
			var shade := ASHLAR.lerp(STONE_DARK, rng.randf() * 0.35)
			KIT.box(
				st,
				o,
				Vector3(sx * 4.85, h + l * 0.5, 0),
				Vector3(1.3 * f, l - 0.03, 2.1 * f),
				shade
			)
			h += l
		KIT.box(st, o, Vector3(sx * 4.85, h + 0.1, 0), Vector3(1.4, 0.24, 1.8), ASHLAR)
		KIT.box(st, o, Vector3(sx * 4.85, LENS_H + 0.05, 0), Vector3(0.85, 0.7, 0.85), BRASS)
		# A hauling chain left hanging from each bearing.
		for k in range(16):
			var c := o * Vector3(sx * 5.5, LENS_H - 0.3 - k * 0.22, 0.45)
			KIT.box(st, o, o.affine_inverse() * c, Vector3(0.09, 0.16, 0.05), IRON)
	var tilt := Transform3D(face * Basis(Vector3.RIGHT, -0.42), Vector3(0, LENS_H, 0))
	_hoop(tilt, LENS_R + 0.18, 0.4, 44, BRASS, 48)
	_hoop(tilt.translated_local(Vector3(0, 0, 0.12)), LENS_R - 0.04, 0.16, 44, BRONZE)
	var yoke := Transform3D(face * Basis(Vector3.RIGHT, -1.05), Vector3(0, LENS_H, 0))
	_hoop(yoke, LENS_R + 0.62, 0.24, 44, BRONZE, 36)
	KIT.beam(st, o * Vector3(-4.8, LENS_H, 0), o * Vector3(-3.9, LENS_H, 0), 0.36, BRONZE)
	KIT.beam(st, o * Vector3(4.8, LENS_H, 0), o * Vector3(3.9, LENS_H, 0), 0.36, BRONZE)
	# Star-glass has come up through the steps.
	var g := _glass()
	for k in range(26):
		var a := rng.randf_range(-0.5, 1.0)
		var r := rng.randf_range(3.6, 5.6)
		var at := o * Vector3(cos(a) * r, 0.1, sin(a) * r)
		var l := rng.randf_range(0.6, 2.7) * (1.0 - (r - 3.6) * 0.25)
		var out := o.basis * Vector3(cos(a), 0, sin(a))
		KIT.crystal(g, at, out * rng.randf_range(0.2, 0.8) + Vector3.UP, l, l * 0.14, VEIN, a * 5.0)


## The lens itself has its own shader, so it is a mesh of its own under the landmark.
func add_lens(props: Node, id: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 8
	var segs := 48
	for i in range(rings):
		for k in range(segs):
			var quad := []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var r := float(c[0]) / rings
				var a: float = TAU * float(c[1]) / segs
				quad.append(Vector3(cos(a) * r, sin(a) * r, 0.42 * sqrt(1.0 - r * r) / LENS_R))
			for j in [0, 2, 1, 0, 3, 2]:
				var v: Vector3 = quad[j]
				tool.set_normal(Vector3(v.x * 0.35, v.y * 0.35, 1.0).normalized())
				tool.set_uv(Vector2(v.x, v.y) * 0.5 + Vector2(0.5, 0.5))
				tool.add_vertex(v * LENS_R)
	# The shard that fell out leans on the steps in front, still lit from within.
	var stand := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, LENS_H, 0))
	stand.basis = stand.basis * Basis(Vector3.RIGHT, -0.42)
	var foot := Basis(Vector3.UP, PI * 0.25)
	var shard := [
		foot * Vector3(1.0, 0.55, 5.0),
		foot * Vector3(2.7, 0.75, 4.5),
		foot * Vector3(2.5, 2.3, 3.5),
		foot * Vector3(1.6, 3.0, 3.3),
	]
	var glow := [Vector2(-0.4, 0.4), Vector2(0.1, 0.5), Vector2(0.15, 0.25), Vector2(-0.1, 0.12)]
	for j in [0, 2, 1, 0, 3, 2]:
		tool.set_normal(Vector3(0, 0.4, 0.9).normalized())
		tool.set_uv((glow[j] as Vector2) * 0.5 + Vector2(0.5, 0.5))
		tool.add_vertex(stand.affine_inverse() * (shard[j] as Vector3))
	tool.index()
	var mesh := tool.commit()
	var m := ShaderMaterial.new()
	m.shader = LENS_SHADER
	mesh.surface_set_material(0, b.save_res(m, "binding_lens"))
	b.save_res(mesh, "mesh_binding_lens")
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var face := Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.RIGHT, -0.42)
	mi.transform = Transform3D(face, Vector3(0, LENS_H, 0))
	b.add(props.get_node("LM_" + id), mi, "BindingLens")


func _lm_binding_floor() -> void:
	## Bronze lines let into the setts, every one of them drawn to the lens, with
	## hour rings across them. Flush with the ground: the hero walks over them.
	var lens := Vector2.ZERO
	for l in b.z["landmarks"]:
		if l["kind"] == "great_lens":
			lens = Vector2(l["pos"][0], l["pos"][1])
	for k in range(15):
		var a := -PI * 0.5 + (k - 7) * 0.17 + 0.1
		var r := 6.2
		while r < 31.0:
			_inlay(lens, a, r, a, r + 0.8, 0.1 if k % 2 else 0.17)
			r += 0.8
	for r in [9.0, 9.5, 16.0, 23.0]:
		for k in range(96):
			var a := -PI * 0.5 + (k - 48) * 0.03
			_inlay(lens, a, r, a + 0.03, r, 0.12)


func _inlay(from: Vector2, a0: float, r0: float, a1: float, r1: float, w: float) -> void:
	var p := from + Vector2(cos(a0), sin(a0)) * r0
	var q := from + Vector2(cos(a1), sin(a1)) * r1
	if b.lerp_field(b.sd_walk, p.x, p.y) > 0.6 or b.lerp_field(b.sd_walk, q.x, q.y) > 0.6:
		return
	if rng.randf() < 0.03:
		return  # prised up, or worn away
	var side := (q - p).orthogonal().normalized() * w * 0.5
	var pts := []
	for v in [p + side, q + side, q - side, p - side]:
		pts.append(gp(v.x - origin.x, v.y - origin.y, 0.045))
	KIT.quad(st, pts[0], pts[1], pts[2], pts[3], INLAY * rng.randf_range(0.55, 1.05), Vector3.UP)


func _lm_armillary() -> void:
	var y := -0.2
	for s in [[2.1, 0.5], [1.6, 0.3], [1.1, 0.3]]:
		KIT.prism(st, Transform3D(), Vector3(0, y, 0), s[0], s[0] - 0.04, s[1], 8, ASHLAR, KERB)
		y += s[1]
	KIT.prism(st, Transform3D(), Vector3(0, y, 0), 0.4, 0.26, 0.8, 8, KERB, KERB)
	var c := Vector3(0, y + 2.9, 0)
	for k in range(4):
		# Four bronze arms carry the horizon ring.
		var a := TAU * k / 4.0 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		KIT.beam(
			st, Vector3(0, y + 0.8, 0) + out * 0.2, c + out * 1.4 - Vector3(0, 1.3, 0), 0.13, BRASS
		)
		KIT.beam(st, c + out * 1.4 - Vector3(0, 1.3, 0), c + out * 2.1, 0.13, BRASS)
	var turns := [
		Basis(Vector3.RIGHT, PI * 0.5),
		Basis(Vector3.UP, 1.1),
		Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, 1.05),
		Basis(Vector3.UP, 2.3)
	]
	for i in range(4):
		_hoop(Transform3D(turns[i], c), 2.1 - i * 0.17, 0.17 - i * 0.015, 30, BRASS, 24)
	KIT.beam(st, c + Vector3(-1.1, -2.0, 0.5), c + Vector3(1.1, 2.0, -0.5), 0.09, BRASS)
	for k in range(5):
		var out := Vector3(cos(k * 1.3), 0.7, sin(k * 1.3))
		KIT.crystal(_glass(), c - Vector3(0, 0.25, 0), out, 0.8, 0.17, VEIN, k)


func _lm_mural_quadrant() -> void:
	## A dressed wall with a quarter-circle of graduated bronze: the lane's name.
	for k in range(9):
		var x0 := -4.5 + k
		var h := 5.6 - (0.0 if k < 7 else rng.randf_range(0.4, 1.4))
		KIT.column(st, Transform3D(), x0, x0 + 1.0, -1.1, 0.0, -1.5, h, h, ASHLAR, KERB)
	for x in [-4.6, 4.6]:
		KIT.box(st, Transform3D(), Vector3(x, 2.2, 0.0), Vector3(0.8, 5.4, 1.5), STONE)
	var hub := Vector3(-3.4, 4.9, 0.12)
	for r in [4.2, 3.7]:
		for k in range(18):
			var a0 := -PI * k / 36.0
			var a1 := -PI * (k + 1) / 36.0
			KIT.beam(
				st,
				hub + Vector3(cos(a0) * r, sin(a0) * r, 0),
				hub + Vector3(cos(a1) * r, sin(a1) * r, 0),
				0.14,
				BRASS
			)
	for k in range(19):
		var a := -PI * 0.5 * k / 18.0
		var v := Vector3(cos(a), sin(a), 0)
		KIT.beam(st, hub + v * 3.7, hub + v * (4.2 if k % 3 else 4.45), 0.07, GILT)
	KIT.beam(st, hub, hub + Vector3(4.3, 0, 0), 0.13, BRASS)
	KIT.beam(st, hub, hub - Vector3(0, 4.3, 0), 0.13, BRASS)
	var aim := Vector3(cos(-0.62), sin(-0.62), 0.03)
	var pin := hub + Vector3(0, 0, 0.1)
	KIT.beam(st, pin - aim * 0.5, pin + aim * 4.6, 0.2, BRASS)
	var boss := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub)
	KIT.prism(st, boss, Vector3.ZERO, 0.3, 0.3, 0.25, 12, GILT, GILT)


func _lm_star_dial() -> void:
	## An eight-pointed star and two rings let into the setts, flush with them.
	for r in [3.0, 6.9, 7.4]:
		for k in range(72):
			_inlay(origin, TAU * k / 72.0, r, TAU * (k + 1) / 72.0, r, 0.14)
	for k in range(8):
		var a := TAU * k / 8.0 + PI * 0.5
		var tip := 6.9 if k % 2 == 0 else 4.9
		for s in [-1.0, 1.0]:
			_inlay_line(origin, Vector2(a, tip), Vector2(a + s * PI / 8.0, 2.3), 0.16)
		_inlay_line(origin, Vector2(a, 0.4), Vector2(a, tip), 0.1)
	for k in range(48):
		var a := TAU * k / 48.0
		_inlay(origin, a, 6.9, a, 7.4, 0.08)


## A straight bronze strip between two polar points, in short pieces that follow
## the ground.
func _inlay_line(c: Vector2, from: Vector2, to: Vector2, w: float) -> void:
	var p := Vector2.from_angle(from.x) * from.y
	var q := Vector2.from_angle(to.x) * to.y
	var n := maxi(1, int(p.distance_to(q) / 0.8))
	for i in range(n):
		var u := p.lerp(q, float(i) / n)
		var v := p.lerp(q, float(i + 1) / n)
		_inlay(c, u.angle(), u.length(), v.angle(), v.length(), w)


func _lm_college() -> void:
	## The Solasi college: 26 m of dressed stone along the garth, five tall two-light
	## windows with the library still smouldering behind them, half its roof gone.
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.0, 0, 0))
	var half := 13.0
	var hh := 9.0
	var bays := [-10.0, -5.0, 0.0, 5.0, 10.0]
	for k in range(26):
		var x0 := -half + k
		var cut := rng.randf() * 0.5 if k > 13 else 0.0
		KIT.column(st, xf, x0, x0 + 1.0, -0.9, 0.0, -1.5, hh - cut, hh - cut, ASHLAR, STONE_DARK)
	KIT.column(st, xf, -half, half, -9.0, -8.2, -1.5, hh, hh, STONE, STONE_DARK)
	for sx in [-1.0, 1.0]:
		for k in range(8):
			var z0 := -9.0 + 9.0 * k / 8.0
			var z1 := z0 + 9.0 / 8.0
			var gable := hh + 4.6 * (1.0 - absf((z0 + z1) * 0.5 + 4.5) / 4.5)
			var x0: float = half * sx - (0.9 if sx > 0.0 else 0.0)
			KIT.column(st, xf, x0, x0 + 0.9, z0, z1, -1.5, gable, gable, ASHLAR, STONE_DARK)
	for x: float in bays:
		_tall_window(xf, x, 2.0, 2.5, 5.6)
	for k in range(6):
		var x := -12.5 + k * 5.0
		for s in [[-1.5, 3.4, 1.3], [3.4, 6.0, 0.85], [6.0, 7.9, 0.45]]:
			KIT.column(st, xf, x - 0.45, x + 0.45, 0.0, s[2], s[0], s[1], s[1], ASHLAR, PAVING)
	# Door at the north end, its steps, books spilled down them.
	d.call("_opening", st, null, xf, Vector3(6.6, 0.0, 0.04), 1.7, 2.9, true, xf.basis.z, false)
	for k in range(3):
		KIT.box(
			st,
			xf,
			Vector3(7.45, 0.1 + 0.0 * k, 0.3 + 0.35 * k),
			Vector3(2.6, 0.5 - 0.14 * k, 0.4),
			PAVING
		)
	for k in range(26):
		var x0 := -half + k
		var fallen := k > 11 and k < 22
		if not fallen and rng.randf() > 0.08:
			for s in [[0.3, 1.0], [-9.3, -1.0]]:
				KIT.quad(
					st,
					xf * Vector3(x0, hh - 0.2, s[0]),
					xf * Vector3(x0 + 1.0, hh - 0.2, s[0]),
					xf * Vector3(x0 + 1.0, hh + 4.7, -4.5),
					xf * Vector3(x0, hh + 4.7, -4.5),
					SLATE,
					xf.basis * Vector3(0, 1, s[1])
				)
		elif k % 2 == 0:
			var t := rng.randf_range(0.45, 1.0)
			var a := Vector3(x0, hh - 0.1, -0.3)
			KIT.beam(st, xf * a, xf * a.lerp(Vector3(x0, hh + 4.6, -4.5), t), 0.18, CHAR)
	for k in range(30):
		var at := xf * Vector3(rng.randf_range(-1, 9), 0.2, rng.randf_range(-7.5, -1.5))
		KIT.rubble(_fire(), at, Vector3(0.4, 0.2, 0.35), COAL, rng)
	for k in range(40):
		var at := xf * Vector3(rng.randf_range(-half, half), 0.1, rng.randf_range(0.6, 2.2))
		_book(at, rng.randf() * TAU)


## Two lights under a pointed head: dull coals behind iron bars and a stone mullion.
func _tall_window(xf: Transform3D, x: float, y: float, w: float, h: float) -> void:
	var fwd := xf.basis.z
	d.call("_opening", st, _fire(), xf, Vector3(x - w * 0.5, y, 0.03), w, h, true, fwd, false)
	var spring := h - w * 0.45
	var rows := 9
	for i in range(4):
		for j in range(rows):
			var a := Vector3(x - w * 0.5 + w * i / 4.0, y + spring * j / rows, 0.05)
			var heat := rng.randf_range(0.0, 0.3) + 0.42 * (1.0 - float(j) / rows)
			KIT.quad(
				_fire(),
				xf * a,
				xf * (a + Vector3(w / 4.0, 0, 0)),
				xf * (a + Vector3(w / 4.0, spring / rows, 0)),
				xf * (a + Vector3(0, spring / rows, 0)),
				Color(1.0, heat, 0.1, 0.0),
				fwd
			)
	KIT.beam(st, xf * Vector3(x, y, 0.12), xf * Vector3(x, y + spring, 0.12), 0.2, KERB)
	for s in [-1.0, 1.0]:
		var top := xf * Vector3(x + s * w * 0.3, y + h - 0.35, 0.12)
		KIT.beam(st, xf * Vector3(x, y + spring - 0.1, 0.12), top, 0.17, KERB)
		var arm := xf * Vector3(x + s * w * 0.5, y + spring - 0.3, 0.12)
		KIT.beam(st, arm, xf * Vector3(x + s * w * 0.14, y + spring + 0.5, 0.12), 0.14, KERB)
	for j in range(1, 10):
		var yy := y + spring * j / 10.0
		KIT.beam(
			st,
			xf * Vector3(x - w * 0.5, yy, 0.08),
			xf * Vector3(x + w * 0.5, yy, 0.08),
			0.045,
			IRON
		)
	KIT.box(st, xf, Vector3(x, y - 0.12, 0.12), Vector3(w + 0.5, 0.22, 0.34), KERB)


func _lm_star_tower() -> void:
	KIT.prism(st, Transform3D(), Vector3(0, -1.5, 0), 4.1, 3.4, 16.5, 20, STONE, STONE_DARK)
	KIT.prism(st, Transform3D(), Vector3(0, 6.0, 0), 3.95, 3.95, 0.35, 20, KERB, KERB)
	KIT.prism(st, Transform3D(), Vector3(0, 15.0, 0), 3.5, 3.95, 0.8, 20, KERB, PAVING)
	for k in range(14):
		if k in [3, 4, 9]:
			continue
		var turn := Transform3D(Basis(Vector3.UP, TAU * k / 14.0), Vector3.ZERO)
		KIT.box(st, turn, Vector3(3.65, 16.3, 0), Vector3(0.5, 1.1, 0.95), STONE)
	for k in range(5):
		var a := PI * 0.25 + (k - 2) * 0.55
		var turn := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
		var y := 3.4 + 2.2 * (k % 3)
		d.call(
			"_opening", st, null, turn, Vector3(-0.35, y, 3.8), 0.7, 1.7, true, turn.basis.z, false
		)
	var door := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	d.call(
		"_opening", st, null, door, Vector3(-0.7, 0.0, 4.12), 1.4, 2.4, true, door.basis.z, false
	)
	var ring := Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, -0.75)
	_hoop(Transform3D(ring, Vector3(0.6, 19.6, 0)), 3.7, 0.3, 32, BRASS, 30)
	for k in range(16):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.2, 2.6)
		var out := Vector3(cos(a), 0, sin(a))
		var l := rng.randf_range(2.0, 8.0) * (1.0 - r / 4.5)
		KIT.crystal(
			_glass(), out * r + Vector3(0, 15.4, 0), out * 0.45 + Vector3.UP, l, l * 0.13, VEIN, a
		)


func _lm_queens_stair() -> void:
	## Steps climb to an arch in the rath wall between two drums. The Queen's
	## banners still hang. Beyond it there is only cold light.
	_worn_steps()
	for sx in [-1.0, 1.0]:
		KIT.prism(
			st, Transform3D(), Vector3(sx * 5.6, -1.5, -2.6), 2.7, 2.45, 13.0, 16, STONE, STONE_DARK
		)
		KIT.prism(st, Transform3D(), Vector3(sx * 5.6, 10.6, -2.6), 2.5, 2.8, 0.7, 16, KERB, PAVING)
		for k in range(10):
			var turn := Transform3D(
				Basis(Vector3.UP, TAU * k / 10.0), Vector3(sx * 5.6, 11.8, -2.6)
			)
			KIT.box(st, turn, Vector3(2.5, 0, 0), Vector3(0.45, 1.1, 0.9), STONE)
		# A dead lamp-pillar beside the steps, a crystal grown where its globe was.
		var foot := gp(sx * 3.3, -2.4)
		KIT.box(st, Transform3D(), foot + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.9), ASHLAR)
		KIT.prism(st, Transform3D(), foot + Vector3(0, 1.0, 0), 0.32, 0.26, 2.0, 8, ASHLAR, ASHLAR)
		KIT.box(st, Transform3D(), foot + Vector3(0, 3.08, 0), Vector3(0.75, 0.16, 0.75), KERB)
		KIT.crystal(
			_glass(), foot + Vector3(0, 3.1, 0), Vector3(0.1 * sx, 1, 0), 0.95, 0.22, VEIN, 0.4
		)
		_banner(Vector3(sx * 5.6 - sx * 0.6, 9.4, 0.08), 1.5, 5.4)
	for k in range(9):
		var x0 := -3.3 + k * 6.6 / 9.0
		var x1 := x0 + 6.6 / 9.0
		var m := (x0 + x1) * 0.5
		var arch := 3.2 + 2.6 * sqrt(maxf(0.0, 1.0 - pow(m / 2.5, 2.0))) if absf(m) < 2.5 else -1.5
		KIT.column(st, Transform3D(), x0, x1, -4.0, -1.6, arch, 9.4, 9.4, ASHLAR, STONE_DARK)
		KIT.box(st, Transform3D(), Vector3(m, 9.8, -1.9), Vector3(0.45, 0.8, 0.5), STONE)
	KIT.quad(
		st,
		Vector3(-2.6, 0.8, -3.9),
		Vector3(2.6, 0.8, -3.9),
		Vector3(2.6, 6.2, -3.9),
		Vector3(-2.6, 6.2, -3.9),
		Color(0.3, 0.38, 0.6, 0.0),
		Vector3.BACK
	)
	for k in range(9):
		# Star-glass has rooted either side of the way through.
		var side := -1.0 if k % 2 else 1.0
		var at := Vector3(side * rng.randf_range(2.0, 2.9), 0.7, -1.5 + rng.randf() * 0.8)
		var l := rng.randf_range(0.8, 2.3)
		KIT.crystal(_glass(), at, Vector3(-side * 0.25, 1, 0.2), l, l * 0.14, VEIN, k * 0.7)
	for x in [-1.9, -0.95, 0.0, 0.95, 1.9]:
		# The portcullis is drawn up; its teeth show under the arch.
		KIT.beam(st, Vector3(x, 6.1, -2.4), Vector3(x, 4.5, -2.4), 0.13, IRON)


## Nine steps of long stones, hollowed down the middle by feet. The risers are turned from
## the light: laid as dark as the treads they read as planks.
func _worn_steps() -> void:
	var dice := RandomNumberGenerator.new()  # its own, so nothing after it moves
	dice.seed = 77
	for k in range(9):
		var half := 2.7 + 0.06 * k
		var x := -half
		while x < half - 0.05:
			var x1 := minf(x + dice.randf_range(0.8, 1.5), half)
			if half - x1 < 0.4:
				x1 = half
			var worn := 0.05 * (1.0 - smoothstep(0.4, 2.0, absf((x + x1) * 0.5)))
			var top := 0.52 + k * 0.17 - worn - dice.randf_range(0.0, 0.02)
			var z := 1.85 - k * 0.45 + dice.randf_range(-0.03, 0.03)
			var tone := dice.randf_range(0.82, 1.12)
			var riser := Color(0.62 * tone, 0.6 * tone, 0.56 * tone, 0.25)
			var tread := Color(0.4 * tone, 0.385 * tone, 0.35 * tone, 0.25)
			KIT.column(st, Transform3D(), x, x1 - 0.025, z - 0.55, z, -0.5, top, top, riser, tread)
			x = x1


func _banner(top: Vector3, w: float, h: float) -> void:
	_banner_on(Transform3D(Basis(), top), w, h)


## One of the Queen's banners hung from o, its face toward o's +Z.
func _banner_on(o: Transform3D, w: float, h: float) -> void:
	KIT.beam(st, o * Vector3(-w * 0.6, 0, 0.3), o * Vector3(w * 0.6, 0, 0.3), 0.08, IRON)
	var prev := [o * Vector3(-w * 0.5, 0, 0.3), o * Vector3(w * 0.5, 0, 0.3)]
	for k in range(1, 7):
		var t := k / 6.0
		var z := 0.3 + 0.13 * sin(t * 5.0)
		var tear := 0.35 if k == 6 else 0.0
		var l := o * Vector3(-w * 0.5, -h * t, z)
		var r := o * Vector3(w * 0.5, -h * t + tear, z)
		KIT.quad(st, prev[0], prev[1], r, l, NIGHT_BLUE, o.basis.z)
		for e in [[0.0, 0.1], [0.9, 1.0]]:
			KIT.quad(
				st,
				prev[0].lerp(prev[1], e[0]) + o.basis.z * 0.02,
				prev[0].lerp(prev[1], e[1]) + o.basis.z * 0.02,
				l.lerp(r, e[1]) + o.basis.z * 0.02,
				l.lerp(r, e[0]) + o.basis.z * 0.02,
				GILT,
				o.basis.z
			)
		prev = [l, r]
	# Her device: a crown over a broken star.
	for k in range(8):
		var a := TAU * k / 8.0
		var c := o * Vector3(0, -h * 0.42, 0.47)
		var out := o.basis * Vector3(cos(a), sin(a), 0)
		var tip := c + out * w * (0.32 if k % 2 == 0 else 0.18)
		KIT.beam(st, c + out * 0.08, tip, 0.06, GILT)


func _lm_postern() -> void:
	## The Dusk Gate from outside: low from here, a lantern still tended beside it.
	for sx in [-1.0, 1.0]:
		var cap: float = d.call("cap_at", origin.x + sx * 3.2, origin.y - 2.0)
		var h := clampf(cap, 1.4, 6.0)
		KIT.box(
			st,
			Transform3D(),
			Vector3(sx * 3.2, h * 0.5 - 0.4, 2.6),
			Vector3(2.0, h + 0.8, 2.2),
			STONE
		)
		KIT.box(st, Transform3D(), Vector3(sx * 3.2, h + 0.08, 2.6), Vector3(2.2, 0.18, 2.4), KERB)
	for k in range(7):
		# Its leaves stand open, barred stakes shoved aside.
		var a := gp(-4.6 + k * 0.35, -0.6 - 0.1 * k)
		KIT.beam(st, a, a + Vector3(0.5, 1.3, -0.5), 0.12, TIMBER)
	var at := gp(-1.8, 7.5)
	KIT.beam(st, at, at + Vector3(0, 2.6, 0), 0.13, TIMBER)
	KIT.beam(st, at + Vector3(0, 2.45, 0), at + Vector3(0.5, 2.45, 0.2), 0.08, TIMBER)
	KIT.box(_fire(), Transform3D(), at + Vector3(0.5, 2.1, 0.2), Vector3(0.18, 0.28, 0.18), FIRE_IN)
	for y in [1.92, 2.28]:
		KIT.box(st, Transform3D(), at + Vector3(0.5, y, 0.2), Vector3(0.28, 0.05, 0.28), IRON)
