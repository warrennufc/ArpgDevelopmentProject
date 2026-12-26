extends RefCounted
## What the Act 1 coast dressers share (World & Levels tool, not shipped): the
## sea, weather and light scripts, the wet-sand ground shader, and the pieces
## more than one zone uses (crossings, the fish weir, the rag tree, the Wrack
## Herald's banner). The zones' own dressers extend it: dress_strand.gd,
## dress_ballywrack.gd and dress_lair.gd. References: the Act 1 concept packs in
## docs/art/inspiration/ and reference/act1-drowned-strand.md. Original work.

const CoastWater := preload("res://tools/world/levels/coast_water.gd")
const CoastWeather := preload("res://tools/world/levels/coast_weather.gd")
const CoastLight := preload("res://tools/world/levels/coast_light.gd")
const GROUND_SHADER := "res://assets/shaders/world/coast_ground.gdshader"

const TAR := Color(0.1, 0.085, 0.07)
const OAK := Color(0.3, 0.24, 0.17)
const SALT := Color(0.42, 0.41, 0.38)

var b: Object
var water := CoastWater.new()
var weather := CoastWeather.new()
var light := CoastLight.new()
var rng := RandomNumberGenerator.new()


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func water_shader() -> Shader:
	return water.shader()


func terrain_uv2(_builder: Object, _x: int, _y: int) -> Vector2:
	return Vector2.ZERO


# --- materials and placing --------------------------------------------------


func _wood() -> Material:
	var m: StandardMaterial3D = b.mat("coast_wood", Color.WHITE, 0.82)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _cloth() -> Material:
	var m: StandardMaterial3D = b.mat("coast_cloth", Color.WHITE, 0.95)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _xf(x: float, y: float, yaw_deg: float, sink := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	## Plan yaw: 0 points the local +x axis north, 90 east.
	var basis := Basis(Vector3.UP, deg_to_rad(90.0 - yaw_deg))
	basis = (
		basis
		* Basis(Vector3(0, 0, 1), deg_to_rad(tilt.z))
		* Basis(Vector3(1, 0, 0), deg_to_rad(tilt.x))
	)
	return Transform3D(basis, w3(x, y, float(b.h_at(x, y)) - sink))


# --- pieces -----------------------------------------------------------------


func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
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
		st.set_color(col * Color(shades[fi], shades[fi], shades[fi]))
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(xf * (c[f[k]] as Vector3))


func _weir(holder: Node, id: String, x: float, y: float) -> void:
	## Leaning stake rows with sagging wattle, either side of the catwalk, set
	## across the channel's current (living-sea pack 02, Irish intertidal weirs).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t: Dictionary = b.z["togher"][0]
	for tt in b.z["togher"]:
		if tt["kind"] == "weir_catwalk":
			t = tt
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var dir := (c - a).normalized()
	var across := Vector2(-dir.y, dir.x)
	var oy: float = b.h_at(x, y)
	var wl := 0.0
	for pl in b.z["pools"]:
		if pl["name"] == "weir_channel":
			wl = b.pool_water_y(pl)
	for row in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		for k in range(-9, 10):
			if absf(k) < 2:
				continue  # the gap the tide tore, where the catwalk now runs
			var p: Vector2 = Vector2(x, y) + dir * (k * 0.9) + across * (float(row) * 1.35)
			var top := 0.9 + rng.randf_range(-0.3, 0.4)
			var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
			var base := w3(p.x - x, p.y - y, b.h_at(p.x, p.y) - oy - 0.5)
			var tip := Vector3(base.x, wl - oy + top, base.z) + lean
			b.call(
				"_tube", st, [base, tip], [0.07, 0.05], TAR.lerp(SALT, 0.3), OAK.lerp(SALT, 0.5), 5
			)
			if prev != Vector3.ZERO and rng.randf() < 0.75:
				for lvl in [0.0, 0.22, 0.44]:
					var sag := Vector3(0, -0.12 - rng.randf() * 0.1, 0)
					var q0 := prev + Vector3(0, -0.4 + lvl, 0)
					var q1 := Vector3(base.x, wl - oy - 0.1 + lvl, base.z)
					b.call(
						"_tube",
						st,
						[q0, (q0 + q1) * 0.5 + sag, q1],
						[0.03, 0.03, 0.03],
						Color(0.22, 0.17, 0.1),
						Color(0.3, 0.24, 0.14),
						3
					)
			prev = Vector3(tip.x, wl - oy + 0.3, tip.z)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_%s" % id)
	b.call("_prop_body", holder, "LM_%s" % id, mesh, Transform3D(Basis(), w3(x, y, oy)))


func _build_crossing(holder: Node, t: Dictionary) -> void:
	## The deck the hero walks on: weir catwalk planks, or the fallen mast with
	## hatch boards lashed beside it.
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var ends: Vector2 = b.call("togher_ends", t)
	var y := ends.x
	var dir := (c - a).normalized()
	var width := float(t["width"])
	var length := a.distance_to(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := w3(a.x, a.y, y)
	var yaw := atan2(-dir.x, dir.y)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, atan2(ends.y - ends.x, length))
	if t["kind"] == "fallen_mast":
		b.call(
			"_tube",
			st,
			[
				Vector3(0, -0.1, 0.8),
				Vector3(0, -0.05, -length * 0.5),
				Vector3(0, -0.12, -length - 0.8)
			],
			[0.34, 0.32, 0.26],
			TAR.lerp(SALT, 0.35),
			OAK.lerp(SALT, 0.4),
			8
		)
		var n := int(length / 0.7)
		for k in range(n):
			var z := -(k + 0.5) * length / n
			_box(
				st,
				Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(width * 0.25, 0.05, z)
				),
				Vector3(width * 0.7, 0.07, 0.62),
				OAK.lerp(SALT, rng.randf_range(0.1, 0.4))
			)
		for k in range(4):
			var z2 := -length * (k + 0.5) / 4.0
			b.call(
				"_tube",
				st,
				[Vector3(-0.4, 0.1, z2), Vector3(0.3, 0.25, z2), Vector3(width * 0.6, 0.08, z2)],
				[0.03, 0.03, 0.03],
				Color(0.4, 0.36, 0.27),
				Color(0.4, 0.36, 0.27),
				3
			)
	else:
		var n2 := int(length / 0.32)
		for k in range(n2):
			var z3 := -(k + 0.5) * length / n2
			var gap := rng.randf() < 0.07
			if gap:
				continue
			_box(
				st,
				Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)),
					Vector3(rng.randf_range(-0.05, 0.05), 0.0, z3)
				),
				Vector3(width * rng.randf_range(0.92, 1.05), 0.06, 0.27),
				TAR.lerp(OAK, rng.randf_range(0.3, 0.9))
			)
		for sd in [-1.0, 1.0]:
			b.call(
				"_tube",
				st,
				[
					Vector3(sd * width * 0.45, -0.06, 0.3),
					Vector3(sd * width * 0.45, -0.06, -length - 0.3)
				],
				[0.07, 0.07],
				TAR,
				TAR,
				4
			)
			for k in range(4):
				var zz := -length * k / 3.0
				b.call(
					"_tube",
					st,
					[Vector3(sd * width * 0.5, -1.4, zz), Vector3(sd * width * 0.5, 0.45, zz)],
					[0.08, 0.06],
					TAR.lerp(SALT, 0.3),
					OAK.lerp(SALT, 0.4),
					5
				)
	var mesh: Mesh = b.call("_finish", st, _wood(), "mesh_cross_%s" % t["name"])
	b.call("_prop_body", holder, "Crossing_%s" % t["name"], mesh, Transform3D(basis, o))


func _rag_tree(holder: Node, id: String, x: float, y: float) -> void:
	var tree: Mesh = b.call("_snag_mesh", 77, 4.2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rag_cols := [
		Color(0.55, 0.52, 0.45),
		Color(0.36, 0.14, 0.11),
		Color(0.17, 0.22, 0.34),
		Color(0.45, 0.4, 0.3)
	]
	for k in range(34):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.4, 1.5)
		var p := Vector3(cos(a) * r + 0.6, rng.randf_range(1.8, 3.6), sin(a) * r)
		var w := Vector3(0.04, 0, 0.03)
		var drop := Vector3(rng.randf_range(0.05, 0.2), -rng.randf_range(0.3, 0.6), 0.02)
		var c: Color = rag_cols[k % rag_cols.size()]
		for v in [p - w, p + w, p + w + drop, p - w, p + w + drop, p - w + drop]:
			st.set_color(c)
			st.add_vertex(v)
	var rags: Mesh = b.call("_finish", st, _cloth(), "mesh_%s_rags" % id)
	var xf := _xf(x, y, 0.0, 0.05)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		tree,
		xf,
		b.call("_cyl", 0.3, 2.0),
		Transform3D(Basis(), Vector3(0, 1, 0))
	)
	b.call("_prop_body", holder, "LM_%s_rags" % id, rags, xf)


func _banner(holder: Node, id: String, x: float, y: float) -> void:
	## The Wrack Herald's fleet banner: a mast-spar planted in the sand, a
	## sodden, torn banner of dark sea-blue with a pale crescent.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_tube",
		st,
		[Vector3(0, -0.3, 0), Vector3(0.1, 4.2, 0)],
		[0.12, 0.08],
		TAR,
		TAR.lerp(SALT, 0.3),
		6
	)
	b.call(
		"_tube", st, [Vector3(-0.1, 3.9, -1.2), Vector3(0.1, 3.95, 1.2)], [0.05, 0.05], TAR, TAR, 4
	)
	var n := 8
	for i in range(n):
		for j in range(6):
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var v0 := float(j) / 6.0
			var v1 := float(j + 1) / 6.0
			if v1 > 0.7 + 0.3 * sin(i * 2.3) and j > 2:
				continue  # torn hem
			var quad := []
			for q in [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]:
				var z: float = -1.1 + q.x * 2.2
				var yy: float = 3.9 - q.y * 2.4
				quad.append(Vector3(0.12 + sin(q.x * 5.0 + q.y * 3.0) * 0.12, yy, z))
			var mark := (
				Vector2(u0 - 0.5, v0 - 0.4).length() < 0.25
				and Vector2(u0 - 0.6, v0 - 0.35).length() > 0.18
			)
			var c := Color(0.48, 0.48, 0.44) if mark else Color(0.08, 0.1, 0.14)
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(c)
				st.add_vertex(quad[k])
	var mesh: Mesh = b.call("_finish", st, _cloth(), "mesh_%s" % id)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		mesh,
		_xf(x, y, 40.0, 0.0),
		b.call("_cyl", 0.2, 3.0),
		Transform3D(Basis(), Vector3(0, 1.5, 0))
	)
	# The witch-light: a small hostile-green flame on the spar top.
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.call(
		"_blob", gst, Vector3(0.1, 4.35, 0), Vector3(0.12, 0.2, 0.12), Color(0.5, 0.9, 0.55), 0.3, 0
	)
	var gm: StandardMaterial3D = b.mat(
		"coast_witchlight", Color.WHITE, 1.0, Color(0.45, 0.9, 0.5), 4.0
	)
	var g: Mesh = b.call("_finish", gst, gm, "mesh_%s_light" % id)
	b.call("_prop_body", holder, "LM_%s_light" % id, g, _xf(x, y, 40.0, 0.0))


func terrain_shader() -> Shader:
	return load(GROUND_SHADER) as Shader


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	light.tune_environment(env, sky, sun)


func build_atmosphere(builder: Object, holder: Node) -> void:
	b = builder
	weather.build(b, holder)
	light.build_fires(b, holder)


func _hull(
	st: SurfaceTool, length: float, beam: float, depth: float, breach: Array, seed_i: int
) -> void:
	## A clinker-built Gaelic galley hull (birlinn), bow toward local +x: eight
	## overlapping tarred strakes a side, frames inside, a high stem and stern post
	## and a gunwale rail. breach = [[side, u0, u1, k0, k1], ...] leaves planks out
	## so the frames show (the stove-in side in the starting-wreck pack).
	b.rng.seed = seed_i
	var strakes := 8
	var stations := 26
	for side in [-1, 1]:
		for k in range(strakes):
			var tone := TAR.lerp(OAK, b.rng.randf_range(0.0, 0.35))
			for j in range(stations):
				var u0 := float(j) / stations
				var u1 := float(j + 1) / stations
				var skip := false
				for br in breach:
					if (
						int(br[0]) == side
						and u0 >= br[1]
						and u1 <= br[2]
						and k >= br[3]
						and k <= br[4]
					):
						skip = true
				if skip:
					continue
				var th0 := PI * 0.5 * k / strakes
				var th1 := PI * 0.5 * (k + 1) / strakes
				# Clinker: each strake's lower edge stands proud of the one below.
				var p00 := _hull_pt(u0, th0, length, beam, depth, side, 1.025)
				var p10 := _hull_pt(u1, th0, length, beam, depth, side, 1.025)
				var p11 := _hull_pt(u1, th1, length, beam, depth, side, 1.0)
				var p01 := _hull_pt(u0, th1, length, beam, depth, side, 1.0)
				var low := TAR.lerp(SALT, 0.55) if k <= 1 else tone
				var hi := tone.lerp(SALT, 0.35 if k >= strakes - 2 else 0.12)
				var cs := [low, low, hi, hi]
				var vs := [p00, p10, p11, p01]
				var order := [0, 2, 1, 0, 3, 2] if side > 0 else [0, 1, 2, 0, 2, 3]
				for q in order:
					st.set_color(cs[q])
					st.add_vertex(vs[q])
	# Frames (ribs) every ~0.85 m, inside the planking.
	var nframes := int(length / 0.85)
	for f in range(1, nframes):
		var u := float(f) / nframes
		var pts := []
		var rad := []
		for k in range(9):
			var th := -PI * 0.5 + PI * k / 8.0
			var sgn := -1.0 if th < 0.0 else 1.0
			pts.append(_hull_pt(u, absf(th), length, beam, depth, int(sgn), 0.95))
			rad.append(0.06)
		b.call("_tube", st, pts, rad, TAR.lerp(OAK, 0.5), OAK, 4)
	# Gunwale rails, keel, stem and stern posts.
	for side in [-1, 1]:
		var rail := []
		var rr := []
		for j in range(stations + 1):
			rail.append(_hull_pt(float(j) / stations, PI * 0.5, length, beam, depth, side, 1.02))
			rr.append(0.07)
		b.call("_tube", st, rail, rr, TAR.lerp(SALT, 0.3), TAR.lerp(SALT, 0.3), 4)
	var keel := []
	var kr := []
	for j in range(stations + 1):
		keel.append(_hull_pt(float(j) / stations, 0.0, length, beam, depth, 1, 1.03))
		kr.append(0.12)
	b.call("_tube", st, keel, kr, TAR, TAR, 5)
	for e in [-1.0, 1.0]:
		var end := Vector3(e * length * 0.5, 0.0, 0.0)
		var post := [
			end + Vector3(0, -depth * 0.3, 0),
			end + Vector3(e * 0.45, depth * 0.55, 0),
			end + Vector3(e * 0.55, depth * 1.25, 0),
			end + Vector3(e * 0.3, depth * 1.75, 0)
		]
		b.call("_tube", st, post, [0.16, 0.14, 0.12, 0.08], TAR, TAR.lerp(SALT, 0.4), 5)


func _hull_pt(
	u: float, th: float, length: float, beam: float, depth: float, side: int, push: float
) -> Vector3:
	var e := 2.0 * u - 1.0
	var w := beam * 0.5 * pow(maxf(1.0 - e * e, 0.0), 0.55)
	var d := depth * pow(maxf(1.0 - pow(absf(e), 4.0), 0.0), 0.5)
	var sheer := 0.55 * pow(absf(e), 3.0)
	var y := -d * cos(th) * push + sheer * sin(th)
	return Vector3(e * length * 0.5, y + depth * 0.25, float(side) * w * sin(th) * push)
