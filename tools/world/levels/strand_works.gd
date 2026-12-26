extends "res://tools/world/levels/lair_works.gd"
## What stands on the Drowned Strand (World & Levels tool, not shipped): the
## exile galley and her sail, the castaway's camp, the second hulk, older ribs,
## spilled cargo, the round tower, booley ruins and Ballywrack's gate. Called by
## dress_strand.gd; ships, casks, walls and lanterns are shared with Ballywrack
## and the Wrack Mother's lair, so the act's three zones are one place.
## References: the starting-wreck, living-sea and Ballywrack concept packs in
## docs/art/inspiration/. Original work.

const STONE := Color(0.31, 0.31, 0.295, 1.0)
const WOOL := Color(0.43, 0.4, 0.33, 0.0)
const SALT_OAK := Color(0.4, 0.375, 0.33, 0.0)
const BARNACLE := Color(0.5, 0.49, 0.43, 0.0)
## The tower door looks south-east, at the camera (degrees, anticlockwise from east).
const DOOR := -45.0
## Shadow in a cut letter.
const NOTCH := Color(0.09, 0.09, 0.085, 0.0)


func landmark(holder: Node, l: Dictionary) -> void:
	var id: String = l["id"]
	var x: float = l["pos"][0]
	var y: float = l["pos"][1]
	# Layout yaws are compass bearings of the bow; pieces turn from east.
	var yaw := 90.0 - float(l.get("yaw", 0.0))
	match String(l["kind"]):
		"galley_wreck":
			_galley(holder, id, x, y, yaw)
		"hulk":
			_hulk(holder, id, x, y, yaw)
		"campfire":
			begin(x, y)
			_camp()
			finish(holder, "LM_" + id, b.call("_cyl", 0.75, 0.6), _lift(0.3))
		"cargo_trail":
			begin(x, y)
			_cargo()
			finish(holder, "LM_" + id)
		"wrack_heap":
			begin(x, y, null, 20.0)
			_fronds(420, 3.0, 0.55)
			for k in range(22):
				var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 2.4
				var big := rng.randf_range(0.3, 0.6)
				KIT.rock(
					st, on_ground(at.x, at.y * 0.6, 0.08), Vector3(big, 0.16, big), WRACK * 0.6, rng
				)
			finish(holder, "LM_" + id)
		"galley_ribs":
			_ribs(holder, id, x, y, l.get("solid", false))
		"round_tower":
			_round_tower(holder, id, x, y)
		"cairn":
			begin(x, y)
			_cairn()
			finish(holder, "LM_" + id, b.call("_cyl", 0.8, 1.4), _lift(0.7))
		"booley_ruin":
			begin(x, y)
			_booley()
			finish(holder, "LM_" + id, b.call("_cyl", 2.2, 1.0), _lift(0.5))
		"town_gate":
			_gate(holder, id, x, y)


## The yard's props; here a boulder is also solid.
func prop(holder: Node, p: Array, i: int) -> void:
	if p[0] != "outcrop":
		super(holder, p, i)
		return
	var size: float = p[4]
	begin(p[1], p[2], null, p[3])
	_p_outcrop(size)
	var lift := Transform3D(Basis(), Vector3(0, 0.5, 0))
	finish(holder, "P%02d_outcrop" % i, b.call("_cyl", 0.9 * size, 1.0), lift)


## A waist-high field wall ("field_walls" in the layout); it splits a fight into
## lanes, and the layout's "obstacles" circles keep the navmesh off it.
func field_wall(holder: Node, w: Array, i: int) -> void:
	wall(holder, [w[0], w[1], w[2], w[3], 0.95], false, i)
	holder.get_child(-1).name = "Field_wall_%02d" % i


# --- pieces -------------------------------------------------------------------


## A round timber from a to b (mast, oar, log), shaded smooth round its girth.
func spar(a: Vector3, c: Vector3, r0: float, r1: float, col: Color, sides := 9) -> void:
	var fwd := (c - a).normalized()
	var s1 := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := s1.cross(fwd).normalized()
	for k in range(sides):
		var d0 := s1 * cos(TAU * k / sides) + s2 * sin(TAU * k / sides)
		var d1 := s1 * cos(TAU * (k + 1) / sides) + s2 * sin(TAU * (k + 1) / sides)
		var tone := col * (0.88 + 0.2 * absf(sin(k * 2.7)))
		_smooth_quad([a + d0 * r0, a + d1 * r0, c + d1 * r1, c + d0 * r1], [d0, d1, d1, d0], tone)
		KIT.tri(st, c, c + d0 * r1, c + d1 * r1, col * 1.25, fwd)
		KIT.tri(st, a, a + d0 * r0, a + d1 * r0, col * 1.25, -fwd)


func _smooth_quad(p: Array, n: Array, col: Variant) -> void:
	var flat: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	# Godot's front faces wind clockwise as seen from the front.
	for q: int in [0, 2, 1, 0, 3, 2] if flat.dot(n[0]) > 0.0 else [0, 1, 2, 0, 2, 3]:
		st.set_normal(n[q])
		st.set_color(col[q] if col is Array else col)
		st.add_vertex(p[q])


## A bent timber through several points, thinning from w0 to w1.
func _bent(pts: Array, w0: float, w1: float, col: Color) -> void:
	for k in range(pts.size() - 1):
		var w := lerpf(w0, w1, float(k) / maxf(pts.size() - 2, 1.0))
		KIT.beam(st, pts[k], pts[k + 1], w, col * rng.randf_range(0.9, 1.1))


## A slack line between two points.
func _line(a: Vector3, c: Vector3, sag: float, w := 0.045) -> void:
	var prev := a
	for k in range(1, 11):
		var t := k / 10.0
		var p := a.lerp(c, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		KIT.beam(st, prev, p, w, ROPE * 0.8)
		prev = p


## Rope flaked down on the sand: a few loose turns and a tail.
func _coil(x: float, z: float, r: float) -> void:
	var prev := on_ground(x + r, z, 0.05)
	for k in range(1, 40):
		var ang := k * 0.45
		var rr := r * (1.0 - 0.012 * k) + 0.04 * sin(k * 1.7)
		var p := on_ground(x + cos(ang) * rr, z + sin(ang) * rr, 0.05 + 0.0035 * k)
		KIT.beam(st, prev, p, 0.05, ROPE)
		prev = p
	KIT.beam(st, on_ground(x + r, z, 0.04), on_ground(x + r * 2.6, z + r * 0.7, 0.04), 0.05, ROPE)


## Wet cloth lying over whatever is under it. `bed` gives the height of what is
## there at a local (x, z); folds run across the pull and gather at the middle.
func _cloth(mid: Vector2, size: Vector2, turn: float, bed: Callable, stripe: Color) -> void:
	var nu := 46
	var nv := 38
	var ax := Vector2.from_angle(turn)
	var ay := Vector2(-ax.y, ax.x)
	var grid := []
	var tones := []
	var noise: FastNoiseLite = b.noise2
	for i in range(nu + 1):
		var row := []
		var tone_row := []
		for j in range(nv + 1):
			var u := float(i) / nu - 0.5
			var v := float(j) / nv - 0.5
			# Sodden wool never lies square: every edge wanders in and out.
			var fray := 1.0 + 0.3 * noise.get_noise_2d(u * 14.0 + 7.0, v * 14.0 + turn * 9.0)
			var pull := 1.0 - 0.3 * exp(-pow(u * 3.2, 2.0)) * absf(v) * 2.0
			var p := mid + ax * u * size.x * fray + ay * v * size.y * fray * pull
			var edge := smoothstep(0.5, 0.36, maxf(absf(u), absf(v)))
			var w := noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * 2.4
			var fold := 1.0 - absf(sin(u * 17.0 + w + v * 3.0))
			fold = fold * fold * 0.24 + 0.07 * (1.0 - absf(sin(v * 13.0 - u * 9.0 + w * 1.4)))
			var h: float = bed.call(p.x, p.y) + 0.03 + fold * (0.25 + 0.75 * edge)
			row.append(Vector3(p.x, h, p.y))
			var band := fposmod(v * 5.0 + 0.12 * w, 1.0)
			var dye := smoothstep(0.44, 0.5, band) * smoothstep(1.0, 0.94, band)
			var c := WOOL.lerp(stripe, dye) * (0.62 + 2.0 * fold)
			# Sand has washed over the skirts of it.
			tone_row.append(c.lerp(Color(0.24, 0.215, 0.17, 0.0), 0.55 * (1.0 - edge)))
		grid.append(row)
		tones.append(tone_row)
	for i in range(nu):
		for j in range(nv):
			var pts := []
			var nrm := []
			var cols := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var i1 := i + q.x
				var j1 := j + q.y
				pts.append(grid[i1][j1])
				cols.append(tones[i1][j1])
				var du: Vector3 = grid[mini(i1 + 1, nu)][j1] - grid[maxi(i1 - 1, 0)][j1]
				var dv: Vector3 = grid[i1][mini(j1 + 1, nv)] - grid[i1][maxi(j1 - 1, 0)]
				nrm.append(dv.cross(du).normalized())
			_smooth_quad(pts, nrm, cols)


# --- the exile galley ---------------------------------------------------------


func _galley(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	## 17 m, driven up the beach bow first and heeled off the wind. Her bow is
	## stove in on the landward side, her mast is gone by the board and the sea
	## still runs in and out of her stern (starting-wreck pack 01).
	begin(x, y, null, yaw)
	var dim := Vector3(17.0, 4.5, 2.25)
	var lie := Transform3D(
		Basis(Vector3.BACK, deg_to_rad(5.0)) * Basis(Vector3.RIGHT, deg_to_rad(-12.0)),
		Vector3(0.0, 1.75, 0.0)
	)
	timber = Color(1.5, 1.2, 0.95, 1.0)  # new wood: she sailed last week
	hull(lie, dim, -1.0, 0.5, 0.02, MADDER * 0.8)
	hull(lie, dim, 0.5, 1.0, 0.24, MADDER * 0.8)
	# The keel and forefoot drive on past the planks into the tall stem.
	var stem := []
	for k in range(8):
		var t := k / 7.0
		stem.append(lie * Vector3(8.2 + 1.3 * sin(t * 1.5), lerpf(-1.6, 4.3, t), 0.0))
	_bent(stem, 0.42, 0.26, OAK * 1.2)
	KIT.beam(st, stem[7], stem[7] + lie.basis * Vector3(-0.45, 0.12, 0), 0.24, GREY_OAK)
	# Bottom boards, half floated off, over a dark bilge.
	for k in range(9):
		var z := (k - 4) * 0.33
		for run: Array in [[-6.4, -2.2], [-1.9, 1.7], [2.0, 5.6]]:
			if rng.randf() < 0.22:
				continue
			var lift := -1.5 + 0.05 * absf(k - 4.0)
			KIT.beam(
				st,
				lie * Vector3(run[0] + rng.randf_range(0.0, 0.7), lift + 0.02 * k, z),
				lie * Vector3(run[1] - rng.randf_range(0.0, 0.9), lift + rng.randf() * 0.1, z),
				0.27,
				OAK.lerp(GREY_OAK, rng.randf()) * 0.75
			)
	KIT.quad(
		st,
		lie * Vector3(-7.4, -1.62, -1.3),
		lie * Vector3(6.6, -1.62, -1.3),
		lie * Vector3(6.6, -1.62, 1.3),
		lie * Vector3(-7.4, -1.62, 1.3),
		DARK * 2.0,
		Vector3.UP
	)
	# Rowing benches, two sprung and hanging.
	for k in range(7):
		var u := -5.7 + k * 1.75
		var half := absf(_skin_pt(dim, u * 2.0 / dim.x, 0.86, 1.0, 0.95).z)
		var drop := 0.75 if k in [2, 5] else 0.0
		KIT.box(
			st,
			(
				lie
				* Transform3D(
					Basis(Vector3.RIGHT, -0.24 * signf(drop)), Vector3(u, -0.42 - drop * 0.3, 0)
				)
			),
			Vector3.ZERO,
			Vector3(0.3, 0.08, half * 2.0),
			SALT_OAK * rng.randf_range(0.75, 1.05)
		)
	# The mast broke a man's height above the thwarts and left her in splinters.
	var foot := lie * Vector3(0.5, -1.5, 0.0)
	var broke := lie * Vector3(0.56, 1.15, 0.0)
	spar(foot, broke, 0.23, 0.2, OAK * 1.5)
	for k in range(9):
		var ang := TAU * k / 9.0
		var rim := lie.basis * Vector3(cos(ang) * 0.14, 0, sin(ang) * 0.14)
		KIT.beam(
			st,
			broke + rim - Vector3(0, 0.2, 0),
			broke + rim * 1.5 + Vector3(0, rng.randf_range(0.12, 0.65), 0),
			0.09,
			SALT_OAK * 1.1
		)
	_line(stem[6], broke + Vector3(0, 0.1, 0), 0.75)
	# Shrouds trailing over the side, and shields still lashed along the rail.
	for u: float in [-1.4, -0.4, 1.9]:
		var rail := lie * _skin_pt(dim, u * 2.0 / dim.x, 1.0, 1.0, 1.02)
		_line(broke if u > 0.0 else rail, on_ground(u + 0.6, 3.4 + absf(u) * 0.5, 0.05), 0.2, 0.04)
	for k in range(4):
		_shield(lie, dim, -5.6 + k * 1.05 + (0.35 if k == 3 else 0.0))
	# Casks and ballast that never left her.
	cask(lie * Vector3(-3.1, -1.4, 0.35), true, 0.5)
	cask(lie * Vector3(-4.2, -1.4, -0.3), true, 1.3)
	for k in range(26):
		var at := lie * Vector3(rng.randf_range(-5.5, 5.2), -1.45, rng.randf_range(-0.9, 0.9))
		KIT.rock(st, at, Vector3(0.24, 0.17, 0.2), BASALT.lerp(BLOCK, rng.randf()), rng)
	# Planks out of the breach, thrown up the sand off her bow.
	for k in range(13):
		var u := rng.randf_range(3.2, 8.8)
		var z := rng.randf_range(2.3, 4.6)
		var turn := rng.randf_range(-0.7, 0.7)
		var half := Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(0.5, 1.3)
		var p := on_ground(u, z)
		KIT.beam(
			st,
			on_ground(p.x - half.x, p.z - half.z, 0.05),
			on_ground(p.x + half.x, p.z + half.z, rng.randf_range(0.05, 0.3)),
			rng.randf_range(0.14, 0.26),
			OAK.lerp(GREY_OAK, rng.randf())
		)
	# Sand scoured into a bank along her landward bilge.
	for k in range(20):
		var u := rng.randf_range(-6.5, 6.0)
		KIT.rock(
			st,
			on_ground(u, 1.75 + rng.randf() * 0.5, 0.0),
			Vector3(0.3, 0.2, 0.25),
			WRACK * 0.8,
			rng
		)
	var box := BoxShape3D.new()
	box.size = Vector3(15.5, 2.6, 3.4)
	finish(holder, "LM_" + id, box, _lift(0.9))
	_rigging(holder, id, x, y, yaw)


func _shield(lie: Transform3D, dim: Vector3, u: float) -> void:
	var at := lie * (_skin_pt(dim, u * 2.0 / dim.x, 0.95, 1.0, 1.05) + Vector3(0, 0.05, 0.06))
	var face := lie.basis * Vector3(0.0, 0.1, 1.0).normalized()
	var paint: Color = [MADDER, INDIGO, WOOL * 0.8, MADDER][int(absf(u) * 7.0) % 4]
	var t := Transform3D(Basis(Quaternion(Vector3.UP, face)), at)
	KIT.prism(st, t, Vector3.ZERO, 0.4, 0.38, 0.05, 14, OAK, paint * 1.3)
	KIT.prism(st, t, Vector3(0, 0.05, 0), 0.11, 0.06, 0.07, 8, IRON * 2.0, IRON * 2.6)


func _rigging(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	## Mast and yard lie where they fell, down over the landward rail, with the
	## madder-striped sail across them and across the casks it dragged out.
	begin(x, y, null, yaw)
	var top := Vector3(0.9, 1.75, 1.7)
	var tip := on_ground(2.9, 10.8, 0.16)
	spar(top, tip, 0.2, 0.13, OAK * 1.7, 11)
	for t: float in [0.3, 0.62, 0.93]:
		var p := top.lerp(tip, t)
		var turn := Transform3D(Basis(Quaternion(Vector3.UP, (tip - top).normalized())), p)
		KIT.prism(st, turn, Vector3.ZERO, 0.215, 0.21, 0.16, 9, ROPE * 0.8, ROPE)
	# The yard, still slung on its parrel, one arm dug into the sand.
	var y0 := on_ground(-4.4, 5.7, 0.14)
	var y1 := on_ground(4.9, 7.3, 0.62)
	spar(y0, y1, 0.1, 0.09, SALT_OAK)
	var casks := [Vector3(-2.3, 0, 4.2), Vector3(-3.2, 0, 5.2)]
	for q: Vector3 in casks:
		cask(on_ground(q.x, q.z), true, q.x)
	var bed := func(px: float, pz: float) -> float:
		var h := ground(px, pz)
		var over := h
		# What props it up: yard, mast and the casks under it.
		for bar: Array in [[y0, y1, 0.14, 0.9], [top, tip, 0.2, 1.0]]:
			var near := Geometry3D.get_closest_point_to_segment(Vector3(px, h, pz), bar[0], bar[1])
			var off := Vector2(near.x - px, near.z - pz).length()
			var peak := minf(near.y + float(bar[2]), h + 0.95)
			over = maxf(over, lerpf(h, peak, smoothstep(float(bar[3]), 0.05, off)))
		for q: Vector3 in casks:
			var off := Vector2(q.x - px, q.z - pz).length()
			over = maxf(over, h + 0.68 * smoothstep(0.95, 0.3, off))
		return over
	_cloth(Vector2(-1.2, 5.6), Vector2(6.4, 4.7), 0.18, bed, Color(0.34, 0.085, 0.06, 0.0))
	for k in range(6):
		var u := lerpf(-3.6, 3.6, k / 5.0)
		var p := y0.lerp(y1, (u + 4.4) / 9.3)
		KIT.beam(st, p + Vector3(0, 0.12, -0.12), p + Vector3(0.05, 0.12, 0.14), 0.06, ROPE)
	_line(tip, on_ground(5.4, 8.6, 0.04), 0.0)
	_coil(4.3, 9.0, 0.42)
	_line(y1, on_ground(6.3, 5.3, 0.04), 0.12)
	finish(holder, "LM_%s_mast" % id)


# --- the camp and the cargo ---------------------------------------------------


func _camp() -> void:
	## Driftwood fire in a stone ring, a pot on a tripod, a log to sit on, a
	## lean-to of sail over oars, an open sea chest, a keg and a rolled net.
	for k in range(11):
		var a := TAU * k / 11.0
		KIT.rock(
			st,
			on_ground(cos(a) * 0.68, sin(a) * 0.68, 0.06),
			Vector3(0.2, 0.15, 0.17),
			BASALT.lerp(BLOCK, rng.randf()),
			rng
		)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.0), 0.55, 0.5, 0.05, 11, CHAR, CHAR * 2.0)
	for k in range(6):
		var a := TAU * k / 6.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		spar(
			out * 0.62 + Vector3(0, 0.06, 0),
			out * 0.05 + Vector3(0, 0.36, 0),
			0.07,
			0.05,
			CHAR * 2.4
		)
	for k in range(3):
		var a := TAU * k / 3.0 + 0.5
		spar(
			on_ground(cos(a) * 0.95, sin(a) * 0.95),
			Vector3(-0.04 * cos(a), 1.6, 0),
			0.035,
			0.03,
			SALT_OAK
		)
	KIT.beam(st, Vector3(0, 1.55, 0), Vector3(0, 1.0, 0), 0.03, IRON)
	KIT.prism(st, Transform3D(), Vector3(0, 0.62, 0), 0.13, 0.25, 0.14, 12, IRON, IRON)
	KIT.prism(st, Transform3D(), Vector3(0, 0.76, 0), 0.25, 0.21, 0.19, 12, IRON * 1.2, DARK)
	# Bleached driftwood drawn up to the fire on two sides.
	_bent(
		[
			on_ground(1.1, -1.5, 0.1),
			on_ground(1.55, -0.6, 0.2),
			on_ground(1.5, 0.5, 0.17),
			on_ground(1.2, 1.35, 0.1)
		],
		0.36,
		0.2,
		SALT_OAK * 0.9
	)
	KIT.beam(st, on_ground(1.5, 0.4, 0.25), on_ground(1.95, 0.9, 0.55), 0.1, SALT_OAK)
	# The lean-to: two oars, a ridge spar, wool sail pegged down behind.
	var p0 := on_ground(-2.0, -1.55, 1.75)
	var p1 := on_ground(-2.1, 1.35, 1.7)
	for p: Vector3 in [p0, p1]:
		oar(on_ground(p.x + 0.15, p.z), p + Vector3(-0.05, 0.5, 0))
	spar(p0 + Vector3(0, 0, -0.35), p1 + Vector3(0, 0, 0.35), 0.045, 0.04, SALT_OAK)
	var rows := 9
	var cols := 14
	var sheet := []
	for i in range(rows + 1):
		var row := []
		for j in range(cols + 1):
			var t := float(i) / rows
			var s := float(j) / cols
			var ridge := p0.lerp(p1, s * 1.16 - 0.08)
			var hem := on_ground(-3.75 - 0.2 * sin(s * 7.0), lerpf(-1.95, 1.75, s), 0.04)
			var p := ridge.lerp(hem, t)
			p.y -= 0.2 * sin(t * PI) * (0.6 + 0.4 * absf(sin(s * PI * 2.0)))
			p.y += 0.03 * sin(s * 31.0 + t * 4.0) * t
			row.append(p)
		sheet.append(row)
	for i in range(rows):
		for j in range(cols):
			var dye := MADDER * 0.9 if j in [3, 4, 9, 10] else WOOL * 0.85
			var tone: Color = dye * (0.9 + 0.1 * sin(j * 5.0)) * lerpf(1.05, 0.7, float(i) / rows)
			var q := [sheet[i][j], sheet[i][j + 1], sheet[i + 1][j + 1], sheet[i + 1][j]]
			KIT.quad(st, q[0], q[1], q[2], q[3], tone, Vector3(-0.6, 1, 0))
			KIT.quad(st, q[0], q[1], q[2], q[3], tone * 0.6, Vector3(0.6, -1, 0))
	for z: float in [-1.95, -0.1, 1.75]:
		KIT.rock(st, on_ground(-3.85, z, 0.08), Vector3(0.26, 0.18, 0.22), BLOCK, rng)
	# A bed of dry marram and a cloak under it.
	for k in range(34):
		var p := on_ground(rng.randf_range(-3.1, -2.2), rng.randf_range(-1.1, 1.0), 0.05)
		var turn := rng.randf_range(-0.5, 0.5)
		KIT.beam(
			st,
			p,
			p + Vector3(cos(turn) * 0.6, 0.05, sin(turn) * 0.6),
			0.05,
			STRAW * rng.randf_range(0.6, 1.1)
		)
	KIT.rock(st, on_ground(-2.6, -0.7, 0.13), Vector3(0.36, 0.14, 0.3), INDIGO * 1.5, rng)
	_chest(on_ground(0.3, -2.1), 0.5)
	cask(on_ground(1.7, 1.85))
	_net_roll(on_ground(-0.6, 2.1, 0.16))
	_coil(0.85, 2.35, 0.3)


func oar(foot: Vector3, top: Vector3) -> void:
	## Planted blade up.
	spar(foot, top, 0.04, 0.035, SALT_OAK, 7)
	var up := (top - foot).normalized()
	KIT.box(
		st,
		Transform3D(Basis(Quaternion(Vector3.UP, up)), top + up * 0.35),
		Vector3.ZERO,
		Vector3(0.2, 0.85, 0.045),
		SALT_OAK * 1.1
	)


func _chest(p: Vector3, turn: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), p)
	for side: Array in [
		[0, 0.29, 1.05, 0.05], [0, -0.29, 1.05, 0.05], [0.5, 0, 0.05, 0.6], [-0.5, 0, 0.05, 0.6]
	]:
		KIT.box(st, t, Vector3(side[0], 0.3, side[1]), Vector3(side[2], 0.56, side[3]), OAK * 1.5)
	KIT.box(st, t, Vector3(0, 0.22, 0), Vector3(0.95, 0.1, 0.52), WOOL * 0.6)
	KIT.rock(st, t * Vector3(0.2, 0.34, 0.05), Vector3(0.22, 0.12, 0.18), MADDER, rng)
	var lid := t * Transform3D(Basis(Vector3.RIGHT, -1.25), Vector3(0, 0.6, -0.3))
	KIT.box(st, lid, Vector3(0, 0.03, 0.3), Vector3(1.08, 0.06, 0.6), OAK * 1.7)
	for sx: float in [-0.36, 0.36]:
		KIT.box(st, t, Vector3(sx, 0.3, 0.325), Vector3(0.07, 0.58, 0.02), IRON * 1.6)
		KIT.box(st, lid, Vector3(sx, 0.07, 0.3), Vector3(0.07, 0.02, 0.6), IRON * 1.6)


func _net_roll(p: Vector3) -> void:
	spar(p - Vector3(0.75, 0, 0.12), p + Vector3(0.75, 0, 0.12), 0.17, 0.16, SALT_OAK * 0.85)
	for k in range(12):
		var u := lerpf(-0.72, 0.72, k / 11.0)
		var prev := Vector3.ZERO
		for j in range(9):
			var a := PI * j / 8.0
			var q := (
				p
				+ Vector3(u + 0.05 * sin(j + k), sin(a) * 0.2, -cos(a) * (0.2 + 0.5 * absf(cos(a))))
			)
			q.y = maxf(q.y, ground(q.x, q.z) + 0.03)
			if j > 0:
				KIT.beam(st, prev, q, 0.022, ROPE * 0.6)
			prev = q


func _cargo() -> void:
	## What the sea carried out of her, thinning toward the surf. Small, flat or
	## already broken: the solid heaps are props of their own in the layout.
	for k in range(17):
		var p := Vector2(rng.randf_range(-6.5, 6.0), rng.randf_range(-8.5, 5.0))
		var world := Vector2(xf.origin.x + p.x, -xf.origin.z - p.y)
		if (
			float(b.lerp_field(b.sd_pool, world.x, world.y)) < 0.3
			or d.call("taken", world.x, world.y)
		):
			continue
		var at := on_ground(p.x, p.y)
		var turn := rng.randf() * TAU
		var way := Vector3(cos(turn), 0, sin(turn))
		match k % 6:
			0:
				cask(at - Vector3(0, 0.1, 0), true, turn)
			1:
				# A stove cask: its staves fanned on the sand round one hoop.
				for s in range(8):
					var fan := turn + s * 0.36
					var arm := Vector3(cos(fan), 0, sin(fan))
					KIT.beam(
						st, at + arm * 0.12 + Vector3(0, 0.03, 0), at + arm * 0.85, 0.11, OAK * 1.4
					)
			2:
				for s in range(3):
					KIT.rock(
						st,
						at + way * (s * 0.5) + Vector3(0, 0.12, 0),
						Vector3(0.34, 0.2, 0.26),
						WOOL * rng.randf_range(0.55, 0.85),
						rng
					)
			3:
				var end := at + way * 3.0
				spar(
					at + Vector3(0, 0.06, 0),
					on_ground(end.x, end.z, 0.06),
					0.04,
					0.035,
					SALT_OAK,
					6
				)
				KIT.beam(
					st,
					on_ground(end.x, end.z, 0.05),
					on_ground(end.x + way.x * 0.8, end.z + way.z * 0.8, 0.05),
					0.16,
					SALT_OAK
				)
			4:
				_coil(p.x, p.y, 0.34)
			_:
				crate(at - Vector3(0, 0.22, 0), Vector3(0.75, 0.55, 0.6), turn)


# --- the second hulk and older bones ------------------------------------------


func _hulk(holder: Node, id: String, x: float, y: float, yaw: float) -> void:
	## An older wreck, years down: planks gone in sheets, frames bare, her lee side
	## furred with barnacles and hung with wrack. The flooded hold is a pool.
	begin(x, y, null, yaw)
	xf.origin.y = float(b.lerp_field(b.floor_h, x, y))
	var dim := Vector3(18.0, 5.0, 2.7)
	var lie := Transform3D(
		Basis(Vector3.BACK, deg_to_rad(-3.0)) * Basis(Vector3.RIGHT, deg_to_rad(20.0)),
		Vector3(0.0, 1.55, 0.0)
	)
	timber = Color(1.0, 1.0, 0.8, 1.0)
	hull(lie, dim, -1.0, -0.2, 0.05, WRACK)
	hull(lie, dim, -0.2, 0.35, 0.42, WRACK)
	hull(lie, dim, 0.35, 1.0, 0.1, WRACK)
	for u: float in [-5.2, -3.4, 3.8, 5.6]:
		var half := absf(_skin_pt(dim, u * 2.0 / dim.x, 0.9, 1.0, 0.95).z)
		KIT.beam(st, lie * Vector3(u, -0.3, -half), lie * Vector3(u, -0.35, half), 0.24, OAK * 1.2)
	for k in range(150):
		var e := rng.randf_range(-0.85, 0.85)
		var th := rng.randf_range(0.25, 0.95) * rng.randf_range(0.8, 1.0)
		var side := 1.0 if k % 3 else -1.0
		if float(b.noise2.get_noise_2d(e * 30.0, th * 9.0)) < -0.12:
			continue
		var p := lie * _skin_pt(dim, e, th, side, 1.03)
		var r := rng.randf_range(0.05, 0.13)
		KIT.rock(st, p, Vector3(r, r * 0.8, r), BARNACLE * rng.randf_range(0.6, 1.0), rng)
	for k in range(60):
		var e := rng.randf_range(-0.8, 0.8)
		var rail := lie * _skin_pt(dim, e, rng.randf_range(0.7, 1.0), 1.0 if k % 2 else -1.0, 1.04)
		var wide := Vector3(rng.randf_range(0.04, 0.09), 0, 0)
		var low := rail - Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.4, 1.1), 0)
		var tone := WRACK * rng.randf_range(0.6, 1.3)
		KIT.quad(
			st, rail - wide, rail + wide, low + wide * 0.4, low - wide * 0.4, tone, Vector3.BACK
		)
		KIT.quad(
			st, rail - wide, rail + wide, low + wide * 0.4, low - wide * 0.4, tone, Vector3.FORWARD
		)
	var box := BoxShape3D.new()
	box.size = Vector3(16.5, 2.6, 3.8)
	finish(holder, "LM_" + id, box, _lift(0.6))


func _ribs(holder: Node, id: String, x: float, y: float, solid: bool) -> void:
	## An older boat again: her keel and what is left of the frames, sunk to the
	## turn of the bilge. "solid" ones stand on the floor as cover.
	begin(x, y, null, 130.0)
	var dim := Vector3(12.5, 3.9, 2.0)
	var sink := 1.15 if solid else 0.75
	var lie := Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0, sink, 0))
	var frames := 13
	for k in range(frames):
		var e := lerpf(-0.86, 0.84, float(k) / (frames - 1))
		for side: float in [-1.0, 1.0]:
			var gone := rng.randf()
			if gone < 0.12:
				continue
			var top := rng.randf_range(0.55, 0.85) if gone < 0.4 else 1.0
			var pts := []
			for j in range(6):
				pts.append(lie * _skin_pt(dim, e, top * j / 5.0, side))
			if top == 1.0:
				# Futtocks run up past where the gunwale was.
				var rise := rng.randf_range(0.3, 1.0)
				pts.append(pts[5] + lie.basis * Vector3(0.1 * sin(k * 2.0), rise, side * 0.12))
			_bent(pts, 0.2, 0.1, SALT_OAK.lerp(OAK, rng.randf() * 0.7))
	KIT.beam(st, lie * Vector3(-6.3, -1.75, 0), lie * Vector3(6.0, -1.75, 0), 0.3, OAK)
	# A few strakes hold on low down, on the landward side.
	for k in range(4):
		var prev := Vector3.ZERO
		var from := rng.randf_range(-0.8, -0.2)
		for j in range(8):
			var p := lie * _skin_pt(dim, from + j * 0.13, 0.5 + 0.13 * k, -1.0, 1.05)
			if j > 0:
				KIT.beam(st, prev, p, 0.2, GREY_OAK * rng.randf_range(0.6, 0.95))
			prev = p
	var stem := []
	for k in range(7):
		var t := k / 6.0
		stem.append(lie * Vector3(6.0 + 0.9 * sin(t * 1.6), lerpf(-1.7, 2.3, t), 0))
	_bent(stem, 0.34, 0.2, SALT_OAK)
	for k in range(26):
		var p := on_ground(rng.randf_range(-6, 6), rng.randf_range(-1.7, 1.7), 0.04)
		KIT.rock(st, p, Vector3(0.24, 0.14, 0.2), [WRACK, BASALT, WRACK][k % 3], rng)
	var box: BoxShape3D = null
	if solid:
		box = BoxShape3D.new()
		box.size = Vector3(12.0, 2.4, 2.4)
	finish(holder, "LM_" + id, box, _lift(0.8))


# --- stone --------------------------------------------------------------------


func _round_tower(holder: Node, id: String, x: float, y: float) -> void:
	## A broken round tower of coursed rubble, tapering, its door a ladder's height
	## up with someone's fire behind it. Built in bands so the door is a real hole.
	begin(x, y)
	var around := 20
	var step := 360.0 / around
	var radius := func(h: float) -> float: return lerpf(2.75, 2.1, h / 15.0)
	var bands := [-0.6, 3.0, 5.0, 8.0, 11.0]
	for k in range(around):
		var mid := DOOR + k * step
		var a0 := mid - step * 0.5
		var a1 := mid + step * 0.5
		for j in range(bands.size() - 1):
			var lo: float = bands[j]
			var hi: float = bands[j + 1]
			var r := [radius.call(lo), radius.call(hi), 1.75]
			if j == 1 and k == 0:
				continue
			var faces := "o" + ("i" if j <= 1 else "")
			if j == 1 and k == 1:
				faces += "r"
			elif j == 1 and k == around - 1:
				faces += "l"
			elif j == 0 and k == 0:
				faces += "t"
			_arc(a0, a1, r, lo, hi, STONE, faces)
		# The broken head: the shaft was split by lightning, highest at the back.
		var back := 0.5 - 0.5 * cos(deg_to_rad(mid - DOOR))
		var jag := 11.4 + 2.6 * back + 1.1 * sin(k * 2.7)
		var beside := [0, 0]
		for s in range(2):
			var k2 := k + (1 if s else -1)
			beside[s] = 11.4 + 2.6 * (0.5 - 0.5 * cos(deg_to_rad(k2 * step))) + 1.1 * sin(k2 * 2.7)
		var sides := ("r" if beside[0] < jag else "") + ("l" if beside[1] < jag else "")
		_arc(a0, a1, [radius.call(11.0), radius.call(jag), 1.6], 11.0, jag, STONE, "oit" + sides)
	KIT.prism(
		st, Transform3D(), Vector3(0, 2.9, 0), 1.8, 1.8, 0.1, 14, CORE, Color(0.05, 0.04, 0.035, 0)
	)
	var out := Vector3(cos(deg_to_rad(DOOR)), 0, -sin(deg_to_rad(DOOR)))
	var face := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3.ZERO)
	# Dressed jambs, sill and lintel round the door.
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			KIT.box(
				st,
				face,
				Vector3(s * (0.5 + 0.05 * (k % 2)), 3.25 + k * 0.5, 2.5),
				Vector3(0.24 + 0.1 * (k % 2), 0.47, 0.36),
				BLOCK * Color(1.15, 1.15, 1.1, 1)
			)
	KIT.box(
		st,
		face,
		Vector3(0, 5.12, 2.45),
		Vector3(1.55, 0.34, 0.45),
		BLOCK * Color(1.2, 1.2, 1.15, 1)
	)
	KIT.box(
		st, face, Vector3(0, 2.94, 2.6), Vector3(1.5, 0.18, 0.5), BLOCK * Color(1.1, 1.1, 1.05, 1)
	)
	for q: Array in [[7.2, 62.0], [9.4, -118.0], [8.8, 20.0]]:
		var a := deg_to_rad(DOOR + float(q[1]) * 0.5)
		var o := Vector3(cos(a), 0, -sin(a))
		var slit := Transform3D(Basis(Vector3.UP.cross(o), Vector3.UP, o), Vector3.ZERO)
		KIT.box(
			st, slit, Vector3(0, q[0], radius.call(q[0]) - 0.08), Vector3(0.2, 0.95, 0.22), DARK
		)
	# The ladder: two spars off a wreck and what rungs could be found.
	var foot := face * Vector3(0.0, 0.0, 4.1)
	foot.y = ground(foot.x, foot.z)
	var head := face * Vector3(0, 3.35, 2.75)
	var wide := face.basis * Vector3(0.27, 0, 0)
	for s: float in [-1.0, 1.0]:
		spar(foot + wide * s * 1.15, head + wide * s, 0.05, 0.04, SALT_OAK)
	for k in range(1, 9):
		if k == 6:
			continue
		var p := foot.lerp(head, k / 9.0)
		KIT.beam(st, p - wide * 1.2, p + wide * 1.2, 0.06, OAK * 1.4)
	# What has come down lies where it rolled, thickest under the split.
	for k in range(46):
		var a := rng.randf() * TAU
		var r := 2.7 + 2.6 * pow(rng.randf(), 1.6)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.normalized().dot(out) > 0.72:
			continue  # the way to the ladder is clear
		var big := rng.randf_range(0.18, 0.5)
		KIT.rock(
			st, on_ground(p.x, p.z, big * 0.2), Vector3(big * 1.2, big * 0.75, big), BLOCK, rng
		)
	finish(holder, "LM_" + id, b.call("_cyl", 2.8, 8.0), _lift(4.0))
	# coast_light.gd finds the fire by this mesh, then draws its own flames.
	begin(x, y)
	KIT.box(st, face, Vector3(0, 3.25, 1.75), Vector3(0.6, 0.4, 0.4), COAL)
	finish(holder, "LM_%s_fire" % id)


func _cairn() -> void:
	## Flat beach stones, laid up by everyone who got this far.
	var y := 0.0
	var r := 0.95
	for layer in range(9):
		var n := maxi(1, int(r * 8.0))
		for k in range(n):
			var a := TAU * k / n + layer * 0.7
			var at := on_ground(0, 0) + Vector3(cos(a) * r * 0.72, y + 0.05, sin(a) * r * 0.72)
			var big := rng.randf_range(0.22, 0.36)
			var tone := BLOCK.lerp(BASALT, rng.randf() * 0.7)
			KIT.rock(st, at, Vector3(big * 1.2, 0.12, big), tone, rng)
		y += 0.15
		r *= 0.82
	for k in range(7):
		var a := rng.randf() * TAU
		KIT.rock(
			st, on_ground(cos(a) * 1.2, sin(a) * 1.2, 0.03), Vector3(0.2, 0.1, 0.17), BLOCK, rng
		)


## The waypoint: an ogham stone in a kerb of split field stones, trodden bare
## in the middle. Replaces only the look of build_zone's stand-in stone.
func waypoint(stone: MeshInstance3D) -> void:
	var mark: Array = b.z["markers"]["waypoint"]
	begin(mark[0], mark[1] + 3.4)
	for k in range(17):
		var a := TAU * k / 17.0 + rng.randf_range(-0.07, 0.07)
		if absf(angle_difference(a, PI * 0.5)) < 0.42:
			continue  # the way in, where the hero stands
		var at := on_ground(cos(a) * 2.2, sin(a) * 2.2, rng.randf_range(-0.04, 0.05))
		var tone := BLOCK.lerp(STONE, rng.randf()) * Color(1.1, 1.1, 1.1, 1.0)
		var r := Vector3(rng.randf_range(0.3, 0.46), rng.randf_range(0.14, 0.3), 0.27)
		KIT.rock(st, at, r, tone, rng)
	for k in range(6):
		var a := rng.randf() * TAU
		var far := rng.randf_range(0.7, 1.5)
		var at := on_ground(cos(a) * far, sin(a) * far, -0.03)
		KIT.rock(st, at, Vector3(0.36, 0.08, 0.3), BLOCK, rng)
	# Four-square, tapering, leaning a little; notches run up its near edges.
	var y := -0.3
	var lean := Transform3D(Basis.from_euler(Vector3(-0.03, 0.12, 0.05)), Vector3.ZERO)
	for part: Vector3 in [
		Vector3(0.6, 0.9, 0.46), Vector3(0.55, 0.9, 0.42), Vector3(0.47, 0.75, 0.36)
	]:
		KIT.box(
			st, lean, Vector3(0, y + part.y * 0.5, 0), part, BLOCK * Color(1.25, 1.25, 1.2, 1.0)
		)
		y += part.y - 0.02
	KIT.rock(st, lean * Vector3(0, y, 0), Vector3(0.22, 0.17, 0.17), BLOCK, rng)
	for k in range(15):
		if k % 5 == 4:
			continue
		var side := -1.0 if k < 8 else 1.0
		var cut := lean * Vector3(side * 0.2, 0.3 + 0.115 * k, 0.215 - 0.002 * k)
		KIT.box(st, Transform3D(lean.basis, cut), Vector3.ZERO, Vector3(0.13, 0.03, 0.03), NOTCH)
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("clachan_mat"))
	stone.mesh = b.save_res(mesh, "mesh_waypoint_stone")


func _booley() -> void:
	## A summer herd's hut with the roof long gone: a ring of rubble banked with
	## sod, broken down on one side, the door gap toward the camera.
	var around := 18
	var step := 360.0 / around
	var tops := []
	for k in range(around):
		tops.append(0.72 + 0.4 * sin(k * 0.9 + xf.origin.x) + 0.14 * sin(k * 2.9))
	for k in range(around):
		if k in [0, 1]:
			continue
		var a0 := DOOR + 20.0 + (k - 1) * step
		var hi := maxf(tops[k], 0.34)
		var left: float = 0.0 if k == around - 1 else maxf(tops[k + 1], 0.34)
		var right: float = 0.0 if k == 2 else maxf(tops[k - 1], 0.34)
		var ends := ("r" if right < hi else "") + ("l" if left < hi else "")
		_arc(a0, a0 + step, [2.3, 2.12, 1.55], -0.4, hi, RUBBLE, "oit" + ends)
		var a := deg_to_rad(a0 + step * 0.5)
		for q in range(2):
			var r := 1.66 + 0.4 * q
			KIT.rock(
				st,
				Vector3(cos(a) * r, hi + 0.06, -sin(a) * r),
				Vector3(0.28, 0.13, 0.24),
				[TURF * 1.6, BLOCK, BLOCK][rng.randi() % 3],
				rng
			)
		if hi < 0.75:
			for q in range(3):
				var r := rng.randf_range(2.3, 3.1)
				KIT.rock(
					st,
					on_ground(cos(a) * r, -sin(a) * r, 0.05),
					Vector3(0.26, 0.16, 0.22),
					BLOCK,
					rng
				)
	# Couples and wattles fallen in, and the hearthstone nobody has lit.
	spar(Vector3(-1.5, 0.75, 0.7), on_ground(1.1, -0.5, 0.1), 0.09, 0.07, SALT_OAK * 0.8)
	spar(Vector3(-1.1, 0.85, -1.2), on_ground(0.5, 1.0, 0.1), 0.08, 0.06, SALT_OAK * 0.7)
	for k in range(11):
		var p := on_ground(rng.randf_range(-1.1, 1.0), rng.randf_range(-1.0, 1.0), 0.08)
		var turn := rng.randf() * TAU
		KIT.beam(st, p, p + Vector3(cos(turn), 0.06, sin(turn)) * 0.7, 0.05, OAK * 1.3)
	KIT.box(
		st,
		Transform3D(Basis(Vector3.UP, 0.4), on_ground(0.1, 0.1, 0.04)),
		Vector3.ZERO,
		Vector3(0.8, 0.1, 0.6),
		BASALT
	)


func _gate(holder: Node, id: String, x: float, y: float) -> void:
	## Ballywrack's bawn wall and gate from outside, the same rubble, ship's stems
	## and lantern as the gate the hero comes out of in the town, with the first
	## cabin's thatch and lit window over the wall.
	begin(x, y, [x - 10.0, y - 10.0])
	for s: float in [-1.0, 1.0]:
		var n := 18
		for k in range(n):
			var x0 := s * (2.5 + k * 0.6)
			var x1 := x0 + s * 0.63
			var bow := -0.02 * x0 * x0 * 0.55
			var g := ground(x0, bow)
			var h := g + 2.05 + 0.16 * sin(k * 1.9 + s) - (0.7 if s < 0.0 and k in [9, 10] else 0.0)
			KIT.column(
				st,
				Transform3D(),
				minf(x0, x1),
				maxf(x0, x1),
				bow - 0.42,
				bow + 0.42,
				g - 0.8,
				h,
				h,
				RUBBLE,
				BLOCK
			)
			for q in range(2):
				KIT.rock(
					st,
					Vector3(lerpf(x0, x1, q * 0.5 + 0.25), h + 0.08, bow),
					Vector3(0.22, 0.17, 0.4),
					BLOCK,
					rng
				)
			if rng.randf() < 0.35:
				KIT.rock(
					st,
					on_ground(x0, bow + rng.randf_range(0.6, 1.1), 0.06),
					Vector3(0.25, 0.18, 0.2),
					BLOCK,
					rng
				)
		KIT.prism(st, Transform3D(), on_ground(s * 2.1, 0, -0.8), 0.75, 0.62, 3.2, 9, RUBBLE, BLOCK)
		for k in range(7):
			var a := TAU * k / 7.0
			KIT.rock(
				st,
				on_ground(s * 2.1, 0, 2.45) + Vector3(cos(a) * 0.44, 0, sin(a) * 0.44),
				Vector3(0.26, 0.2, 0.22),
				BLOCK,
				rng
			)
		stem_post(s * 1.25, 0.3, 3.2, s)
		# Leaves of hull plank, thrown back inside.
		for k in range(5):
			var at := on_ground(s * (1.35 + k * 0.1), -0.5 - k * 0.27, 0.06)
			KIT.beam(
				st,
				at,
				at + Vector3(0, 2.1 + 0.1 * sin(k * 2.3), 0),
				0.25,
				OAK.lerp(GREY_OAK, rng.randf())
			)
	for k in range(10):
		var turn := Transform3D(
			Basis(Vector3.UP, rng.randf() * 0.5),
			on_ground(rng.randf_range(-0.9, 0.9), rng.randf_range(-1.2, 2.4), 0.02)
		)
		KIT.box(st, turn, Vector3.ZERO, Vector3(0.75, 0.1, 0.5), BLOCK)
	KIT.beam(st, on_ground(1.3, 0.3, 2.45), on_ground(1.55, 1.15, 2.6), 0.09, OAK * 1.4)
	lantern(on_ground(1.55, 1.12, 2.55))
	var lamp_faces := fire
	fire = SurfaceTool.new()
	fire.begin(Mesh.PRIMITIVE_TRIANGLES)
	lit = false
	var box := BoxShape3D.new()
	box.size = Vector3(24.0, 3.0, 1.2)
	finish(holder, "LM_" + id, box, Transform3D(Basis(), Vector3(0, 1.0, -0.6)))
	# coast_light.gd hangs the gate's lamp and halo on this mesh.
	st = lamp_faces
	finish(holder, "LM_%s_lantern" % id)
