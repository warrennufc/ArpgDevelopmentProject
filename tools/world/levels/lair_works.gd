extends "res://tools/world/levels/ballywrack_yard.gd"
## What stands in the Wrack Mother's lair (World & Levels tool, not shipped): the
## dead lighthouse, the ships she broke, the figureheads she mustered, her cast
## shells and her hoard, and the monks' skerry. Called by dress_lair.gd; wreck
## salvage, casks and lanterns come from Ballywrack's yard. References: the lair
## concept packs (Hook Head, Streedagh, Rockfleet). Original work.

const SHORE := preload("res://tools/world/levels/shore_kit.gd")

const TOWER_STONE := Color(0.3, 0.3, 0.29, 1.0)
const CORE := Color(0.24, 0.225, 0.2, 0.25)
## Sea-worn basalt: the stones round a post or under a keel.
const BOULDER := Color(0.21, 0.21, 0.205, 0.0)
const BRONZE := Color(0.105, 0.105, 0.075, 0.0)
const BRONZE_LIT := Color(0.13, 0.19, 0.15, 0.0)
const BONE := Color(0.5, 0.47, 0.38, 0.0)
const SHELL := Color(0.15, 0.095, 0.07, 0.0)
const SHELL_PALE := Color(0.33, 0.28, 0.21, 0.0)
const GOLD := Color(0.6, 0.47, 0.14, 0.0)
const INDIGO := Color(0.07, 0.085, 0.16, 0.0)
const MADDER := Color(0.27, 0.075, 0.055, 0.0)
const CORPSE := Color(0.42, 1.0, 0.5, 0.0)
const HIDE := Color(0.11, 0.08, 0.055, 0.0)

## The dead lighthouse's own stone, coursed round its drum.
const ASHLAR := preload("res://assets/shaders/world/tower_ashlar.gdshader")
## Kinds the hero can bump into, with a box (half width, height, half depth).
const LAIR_SOLID := {
	"figure_post": Vector3(0.35, 2.4, 0.35),
	"gun": Vector3(1.2, 0.8, 0.45),
	"bell": Vector3(0.6, 1.3, 0.6),
	"cross_slab": Vector3(0.35, 1.5, 0.2),
	"claw": Vector3(3.0, 1.8, 1.0),
	"beacon_cage": Vector3(1.3, 1.8, 1.3),
}

## Tint on a hull's planks: how long she has lain in the weather.
var timber := Color.WHITE


func prop(holder: Node, p: Array, i: int) -> void:
	var kind: String = p[0]
	var size: float = p[4] if p.size() > 4 else 0.0
	if not has_method("_l_" + kind):
		super(holder, p, i)
		return
	begin(p[1], p[2], null, p[3])
	call("_l_" + kind, size if size > 0.0 else 1.0)
	var shape: Shape3D = null
	var lift := Transform3D()
	if kind in ["crab_shell", "masonry"]:
		shape = b.call("_cyl", 0.85 * size, 1.4)
		lift.origin.y = 0.7
	elif LAIR_SOLID.has(kind):
		var s: Vector3 = LAIR_SOLID[kind]
		var box := BoxShape3D.new()
		box.size = Vector3(s.x * 2.0, s.y, s.z * 2.0)
		shape = box
		lift.origin.y = s.y * 0.5
	finish(holder, "P%02d_%s" % [i, kind], shape, lift)


func landmark(holder: Node, l: Dictionary) -> void:
	lair_landmark(holder, l)


func lair_landmark(holder: Node, l: Dictionary) -> void:
	var id: String = l["id"]
	var x: float = l["pos"][0]
	var y: float = l["pos"][1]
	match String(l["kind"]):
		"lair_stair_gate":
			stair_gate(holder, id, x, y)
		"derrick":
			begin(x, y, [x + 6.0, y - 9.0])
			_lm_derrick()
			finish(holder, "LM_" + id, b.call("_cyl", 0.5, 2.0), _lift(1.0))
		_:
			begin(x, y, null, float(l.get("yaw", 0.0)))
			call("_lm_" + String(l["kind"]))
			var r: float = l.get("block", 0.0)
			var shape: Shape3D = b.call("_cyl", r, 1.8) if r > 0.0 else null
			if l["kind"] == "hoard":
				shape = b.call("_cyl", 1.6, 1.8)
			elif l["kind"] == "moulted_hull":
				var box := BoxShape3D.new()
				box.size = Vector3(6.4, 1.8, 2.2)
				shape = box
			var body := finish(holder, "LM_" + id, shape, _lift(0.9))
			if l["kind"] == "dead_lighthouse":
				_face_in_ashlar(body, id)


func _lift(h: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, h, 0))


# --- ships --------------------------------------------------------------------


## A point on a hull: e runs -1 (stern) to 1 (stem), th 0 (keel) to 1 (gunwale).
func _skin_pt(dim: Vector3, e: float, th: float, side: float, push := 1.0) -> Vector3:
	var fine := pow(maxf(1.0 - pow(absf(e), 2.7), 0.0), 0.62)
	var ang := th * PI * 0.5
	var across := dim.y * 0.5 * fine * pow(sin(ang), 0.72) * push
	var rise := 0.32 * dim.z * pow(absf(e), 2.4)
	var down := dim.z * (1.0 - 0.16 * pow(absf(e), 5.0)) * pow(cos(ang), 1.15) * push
	return Vector3(e * dim.x * 0.5, rise * (0.35 + 0.65 * th) - down, side * across)


## Clinker planking over frames, for the part of a ship between e0 and e1.
## dim: length, beam, depth. rot: how many planks the sea has had (0 to 1).
func hull(at: Transform3D, dim: Vector3, e0: float, e1: float, rot: float, paint: Color) -> void:
	var strakes := int(clampf(dim.z * 4.2, 6.0, 14.0))
	var stations := maxi(4, int((e1 - e0) * dim.x * 0.5 / 0.75))
	for side: float in [-1.0, 1.0]:
		for k in range(strakes):
			var th0 := float(k) / strakes
			var th1 := float(k + 1) / strakes
			var board := (
				OAK.lerp(GREY_OAK, rng.randf_range(0.15, 0.75)) * rng.randf_range(0.65, 1.0)
			)
			board *= timber
			if k == strakes - 2:
				board = paint * rng.randf_range(0.8, 1.1)
			for j in range(stations):
				var a := lerpf(e0, e1, float(j) / stations)
				var c := lerpf(e0, e1, float(j + 1) / stations)
				var edge := minf(a - e0, e1 - c) * dim.x * 0.5
				var lost := rot * (1.0 if edge > 1.8 else 2.2)
				if rng.randf() < lost:
					continue
				if (j + k * 3) % 7 == 0:
					board = board * rng.randf_range(0.82, 1.18)
				var p := [
					at * _skin_pt(dim, a, th0, side, 1.02),
					at * _skin_pt(dim, c, th0, side, 1.02),
					at * _skin_pt(dim, c, th1, side, 0.985),
					at * _skin_pt(dim, a, th1, side, 0.985),
				]
				var mid: Vector3 = at * Vector3((a + c) * dim.x * 0.25, 0.0, 0.0)
				var out: Vector3 = (p[0] + p[2]) * 0.5 - mid
				KIT.quad(st, p[0], p[1], p[2], p[3], board, out)
				# The lap: each board's lower edge stands proud of the one below.
				var under: Vector3 = at * _skin_pt(dim, a, th0, side, 0.95)
				var under2: Vector3 = at * _skin_pt(dim, c, th0, side, 0.95)
				KIT.quad(st, p[0], p[1], under2, under, board * 0.35, at.basis * Vector3.DOWN)
				KIT.quad(st, p[0], p[1], p[2], p[3], board * 0.5, -out)
	for j in range(stations + 1):
		var e := lerpf(e0, e1, float(j) / stations)
		for side: float in [-1.0, 1.0]:
			var prev := at * _skin_pt(dim, e, 0.0, side, 0.94)
			var ends := 9 if rng.randf() > 0.3 else rng.randi_range(5, 8)
			for k in range(1, ends):
				var q := at * _skin_pt(dim, e, k / 8.0, side, 0.94)
				KIT.beam(st, prev, q, 0.15, OAK * rng.randf_range(0.8, 1.2))
				prev = q
	# Keel, and the stem or stern post where that end survives.
	var keel := at * _skin_pt(dim, e0, 0.0, 1.0, 1.04)
	for j in range(1, 9):
		var q := at * _skin_pt(dim, lerpf(e0, e1, j / 8.0), 0.0, 1.0, 1.04)
		KIT.beam(st, keel, q, 0.26, TAR * 1.6)
		keel = q
	for e: float in [-1.0, 1.0]:
		if (e < 0.0 and e0 > -0.99) or (e > 0.0 and e1 < 0.99):
			continue
		var foot := _skin_pt(dim, e, 0.0, 1.0)
		KIT.beam(
			st,
			at * (foot - Vector3(e * 0.4, 0.2, 0)),
			at * (foot + Vector3(e * 0.3, dim.z * 1.5, 0)),
			0.24,
			OAK
		)


## A galley drawn up keel-up on the shelf, as crews stored them for winter.
func boat(holder: Node, h: Array) -> void:
	begin(h[1], h[2], null, h[3])
	var dim := Vector3(h[4], h[5], h[6])
	var tip := Basis(Vector3.RIGHT, PI + rng.randf_range(-0.08, 0.08))
	hull(
		Transform3D(tip, Vector3(0, 0.02, 0)),
		dim,
		-1.0,
		1.0,
		0.05,
		[MADDER, INDIGO, SAIL][hash(h[0]) % 3]
	)
	for k in range(9):
		SHORE.stone(
			st,
			on_ground(
				rng.randf_range(-0.5, 0.5) * dim.x, (1 if k % 2 else -1) * dim.y * 0.55, 0.05
			),
			Vector3(0.28, 0.2, 0.24),
			BOULDER * rng.randf_range(0.8, 1.15),
			rng,
			3
		)
	# A net thrown over her, weighted with stones.
	for k in range(7):
		var x := lerpf(-0.3, 0.32, k / 6.0) * dim.x
		var prev := on_ground(x, -dim.y * 0.5, 0.05)
		for j in range(1, 7):
			var u := j / 6.0
			var arch := sin(u * PI)
			var q := Vector3(x + 0.1 * sin(u * 9.0 + k), arch * dim.z * 0.98 + 0.05, 0.0)
			q.z = lerpf(-0.5, 0.5, u) * dim.y * 1.02
			KIT.beam(st, prev, q, 0.03, ROPE * 0.7)
			prev = q
	var box := BoxShape3D.new()
	box.size = Vector3(dim.x * 0.86, 1.4, dim.y * 0.8)
	finish(holder, "Hull_%s" % h[0], box, _lift(0.7))


func _lm_broken_ship() -> void:
	## Local +x runs from the sea to the cliff along her keel. The stern half lies
	## against the cliff with its broken end open to the road; the bow half has
	## gone down into the surf, stripped to her frames.
	var dim := Vector3(25.0, 7.0, 3.3)
	var slew := Transform3D(Basis(Vector3.UP, deg_to_rad(22.0)), Vector3.ZERO)
	var stern := slew * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0.4, 2.7, 0.0))
	hull(stern, dim, 0.17, 1.0, 0.035, MADDER)
	# Decks seen end-on through the break, with a black hold under them.
	for q in [[-0.35, 0.18, 0.86], [1.0, 0.24, 0.9]]:
		var y: float = q[0]
		for k in range(27):
			var z := lerpf(-0.46, 0.46, k / 26.0) * dim.y
			var x0: float = q[1] * dim.x * 0.5 + rng.randf_range(-0.7, 0.9)
			var room := 0.92 * dim.y * 0.5 * (0.86 if y < 0.0 else 1.0)
			if absf(z) > room:
				continue
			KIT.beam(
				st,
				stern * Vector3(x0, y, z),
				stern * Vector3(q[2] * dim.x * 0.4, y + 0.1, z * 0.72),
				0.255,
				GREY_OAK * rng.randf_range(0.45, 0.8)
			)
		for x in [3.2, 5.2, 7.2]:
			KIT.beam(
				st, stern * Vector3(x, y - 0.16, -2.9), stern * Vector3(x, y - 0.16, 2.9), 0.26, OAK
			)
	KIT.quad(
		st,
		stern * Vector3(4.6, -2.9, -2.6),
		stern * Vector3(4.6, -2.9, 2.6),
		stern * Vector3(4.6, 0.95, 3.1),
		stern * Vector3(4.6, 0.95, -3.1),
		DARK,
		stern.basis * Vector3.LEFT
	)
	# The stern castle: a railed fighting deck, half its boards gone.
	for z: float in [-2.4, 2.4]:
		for x in [7.4, 9.0, 10.6]:
			KIT.beam(
				st, stern * Vector3(x, 0.9, z * 0.9), stern * Vector3(x, 3.6, z * 0.86), 0.2, OAK
			)
		for h in [2.4, 3.0, 3.55]:
			if z > 0.0 and h == 3.0:
				continue
			KIT.beam(
				st,
				stern * Vector3(7.2, h, z * 0.88),
				stern * Vector3(11.0, h + 0.15, z * 0.8),
				0.18,
				[GREY_OAK, MADDER, GREY_OAK][int(h * 2.0) % 3]
			)
	for k in range(9):
		if k in [2, 5]:
			continue
		KIT.beam(
			st,
			stern * Vector3(7.3 + k * 0.42, 2.25, -2.2),
			stern * Vector3(7.3 + k * 0.42, 2.25, 2.2),
			0.3,
			GREY_OAK * rng.randf_range(0.6, 1.0)
		)
	# Her mainmast went over the side, down across the shelf toward the cliff.
	var step := stern * Vector3(3.0, 1.2, 0.4)
	var truck := on_ground(5.6, 8.6, 0.5)
	var mast := range(9).map(func(k: int) -> Vector3: return step.lerp(truck, k / 8.0))
	SHORE.tube(
		st, mast, range(9).map(func(k: int) -> float: return 0.27 - 0.013 * k), OAK * 1.6, 12
	)
	for k: int in [1, 3, 5, 7]:
		var at: Vector3 = mast[k]
		var on := (truck - step).normalized()
		SHORE.tube(st, [at, at + on * 0.16], [0.28 - 0.013 * k, 0.28 - 0.013 * k], ROPE * 0.6, 12)
	SHORE.tube(
		st,
		[on_ground(2.2, 6.6, 0.4), on_ground(5.3, 6.1, 0.62), on_ground(8.4, 5.6, 0.9)],
		[0.08, 0.14, 0.08],
		GREY_OAK,
		9
	)
	# The bow half: keel and frames only, heeled and going under.
	var bow := Transform3D(
		Basis(Vector3.RIGHT, 0.3), Vector3(-0.6, on_ground(-6.5, 0.0, 1.45).y, 0.0)
	)
	bow = bow * Transform3D(Basis(Vector3.BACK, 0.07), Vector3.ZERO)
	hull(bow, Vector3(25.0, 5.6, 2.2), -1.0, -0.26, 0.4, MADDER)
	# What the sea has packed into her: her ballast of rolled stones, kelp combed over
	# it, and her own fallen beams.
	for k in range(78):
		var x := rng.randf_range(-11.5, -3.6)
		var half := 2.4 * sqrt(1.0 - pow(absf(x) / 13.0, 2.7))
		var big := 0.12 + 0.34 * pow(rng.randf(), 1.8)
		SHORE.stone(
			st,
			on_ground(x, rng.randf_range(-half, half), big * 0.2),
			Vector3(big * 1.2, big * 0.7, big),
			BOULDER.lerp(BLOCK, rng.randf() * 0.6),
			rng,
			3 if big > 0.25 else 2
		)
	for k in range(64):
		var x := rng.randf_range(-11.0, -3.4)
		var half := 2.3 * sqrt(1.0 - pow(absf(x) / 13.0, 2.7))
		_ribbon(x, rng.randf_range(-half, half), rng.randfn(0.2, 0.5), 0.16)
	for k in range(13):
		var x := rng.randf_range(-11.0, -3.6)
		var p := on_ground(x, rng.randf_range(-1.6, 1.6), 0.1)
		KIT.beam(
			st,
			p,
			p + Vector3(rng.randf_range(-1.9, 1.9), 0.25, rng.randf_range(-1.0, 1.0)),
			rng.randf_range(0.13, 0.24),
			GREY_OAK * rng.randf_range(0.5, 1.0)
		)
	# Splinters and strakes sprung out round the break.
	for k in range(16):
		var from := on_ground(rng.randf_range(1.6, 3.0), rng.randf_range(-3.0, 3.0), 0.1)
		var turn := rng.randf_range(2.2, 4.0)
		KIT.beam(
			st,
			from,
			(
				on_ground(from.x + cos(turn) * 1.3, from.z + sin(turn) * 1.2, 0.0)
				+ Vector3(0, rng.randf_range(0.05, 0.5), 0)
			),
			0.14,
			GREY_OAK * rng.randf_range(0.6, 1.0)
		)


## One strap of kelp lying over the ground from (x, z), trailing off along `way`.
func _ribbon(x: float, z: float, way: float, lift := 0.03) -> void:
	var bend := rng.randf_range(-0.22, 0.22)
	var pts := []
	for q in range(7):
		pts.append(on_ground(x, z, lift + 0.05 * absf(sin(q * 1.6 + x))))
		way += bend
		x += cos(way) * 0.17
		z += sin(way) * 0.17
	var tone := Color(0.1, 0.075, 0.03, 0.0).lerp(Color(0.21, 0.15, 0.05, 0.0), rng.randf())
	SHORE.strap(st, pts, rng.randf_range(0.09, 0.17), tone * 0.7, tone)


func _lm_moulted_hull() -> void:
	## The smaller ship she wore before the flagship, rolled on its side against
	## the wall, its open deck to the chamber.
	var at := Transform3D(Basis(Vector3.RIGHT, 1.02), Vector3(0, 0.95, 0.0))
	hull(at, Vector3(7.4, 3.0, 1.45), -1.0, 1.0, 0.1, INDIGO)
	for x in [-1.8, 0.0, 1.8]:
		KIT.beam(st, at * Vector3(x, -0.2, -1.3), at * Vector3(x, -0.2, 1.3), 0.2, GREY_OAK)
	_fronds(60, 2.2, 0.35)


# --- the lighthouse -----------------------------------------------------------


## A block of ring wall between two angles (degrees, anticlockwise from east on
## the plan). `faces` lists which sides to draw: o i t b l r (l is the a1 end).
func _arc(a0: float, a1: float, r: Array, y0: float, y1: float, col: Color, faces: String) -> void:
	var d0 := Vector3(cos(deg_to_rad(a0)), 0, -sin(deg_to_rad(a0)))
	var d1 := Vector3(cos(deg_to_rad(a1)), 0, -sin(deg_to_rad(a1)))
	var mid := (d0 + d1).normalized()
	var lo := Vector3(0, y0, 0)
	var hi := Vector3(0, y1, 0)
	# r: outer radius low, outer high, inner
	var o0: float = r[0]
	var o1: float = r[1]
	var i: float = r[2]
	if faces.contains("o"):
		KIT.quad(st, d0 * o0 + lo, d1 * o0 + lo, d1 * o1 + hi, d0 * o1 + hi, col, mid)
	if faces.contains("i"):
		KIT.quad(st, d0 * i + lo, d1 * i + lo, d1 * i + hi, d0 * i + hi, col * 0.8, -mid)
	if faces.contains("t"):
		KIT.quad(st, d0 * i + hi, d1 * i + hi, d1 * o1 + hi, d0 * o1 + hi, CORE, Vector3.UP)
	if faces.contains("b"):
		KIT.quad(st, d0 * i + lo, d1 * i + lo, d1 * o0 + lo, d0 * o0 + lo, CORE * 0.5, Vector3.DOWN)
	if faces.contains("r"):
		var side := (d0 - d1).normalized()
		KIT.quad(st, d0 * i + lo, d0 * o0 + lo, d0 * o1 + hi, d0 * i + hi, CORE, side)
	if faces.contains("l"):
		var side := (d1 - d0).normalized()
		KIT.quad(st, d1 * i + lo, d1 * o0 + lo, d1 * o1 + hi, d1 * i + hi, CORE, side)


func _lm_dead_lighthouse() -> void:
	## A squat round tower of coursed limestone, 3.3 m thick, its seaward foot torn
	## out so wide that the game camera looks straight into the flooded vault.
	var t: Dictionary = b.z["lair"]["tower"]
	xf.origin.y = 0.0
	var ro: float = t["outer"]
	var ri: float = t["inner"]
	var tall: float = t["height"]
	var course := 0.7
	var segs := 90
	var rows := int((tall + 1.4) / course)
	var stands := []
	for row in range(rows):
		var y := -1.4 + (row + 0.5) * course
		var line := []
		for s in range(segs):
			var ang := 360.0 * (s + 0.5) / segs
			var off := absf(wrapf(ang + 45.0, -180.0, 180.0))
			var torn := 0.0
			if y < float(t["gash_top"]):
				torn = (
					float(t["gash_half_angle"])
					* sqrt(1.0 - pow(maxf(y, 0.0) / float(t["gash_top"]), 2.0))
				)
				torn += 7.0 * float(b.noise2.get_noise_2d(s * 2.1, row * 2.9))
			var crown := tall - 1.6 + 2.4 * float(b.noise2.get_noise_2d(s * 1.7 + 70.0, 3.0))
			line.append(off > torn and y < crown)
		stands.append(line)
	for row in range(rows):
		var y0 := -1.4 + row * course
		var r := [
			lerpf(ro, 9.3, maxf(y0, 0.0) / tall), lerpf(ro, 9.3, maxf(y0 + course, 0.0) / tall), ri
		]
		# Tide marks: weed-black foot, a bleached band of barnacles, grey stone.
		var tone := TOWER_STONE
		if y0 < 0.6:
			tone = Color(0.1, 0.1, 0.075, 1.0)
		elif y0 < 1.5:
			tone = Color(0.4, 0.39, 0.35, 1.0)
		elif y0 < 3.0:
			tone = TOWER_STONE * Color(0.8, 0.82, 0.8, 1.0)
		for s in range(segs):
			if not stands[row][s]:
				continue
			var faces := "oi"
			if row + 1 >= rows or not stands[row + 1][s]:
				faces += "t"
			if row > 0 and not stands[row - 1][s]:
				faces += "b"
			if not stands[row][(s + 1) % segs]:
				faces += "l"
			if not stands[row][(s + segs - 1) % segs]:
				faces += "r"
			_arc(360.0 * s / segs, 360.0 * (s + 1) / segs, r, y0, y0 + course, tone, faces)
	_vault(ri)
	_breach_fall(ro, ri)


func _face_in_ashlar(tower: Node3D, id: String) -> void:
	var m := ShaderMaterial.new()
	m.shader = ASHLAR
	m.set_shader_parameter("drum", float(b.z["lair"]["tower"]["outer"]))
	b.save_res(m, "tower_material")
	var mesh := (tower.get_node("Mesh") as MeshInstance3D).mesh
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "mesh_LM_%s".to_lower() % id)


func _vault(ri: float) -> void:
	## What is left of the vault: its springing round the landward wall, stepping
	## inward, and the hoist beam with the monks' turf creel still on the hook.
	for ring in range(4):
		var reach: float = ri - 0.62 * (ring + 1) - 0.12 * ring * ring
		for s in range(26):
			var a := 45.0 + s * 7.2
			if float(b.noise2.get_noise_2d(s * 3.0, ring * 5.0 + 20.0)) < -0.28 + ring * 0.2:
				continue
			var y := 7.6 + ring * 0.62
			_arc(a, a + 7.2, [ri + 0.1, ri + 0.1, reach], y, y + 0.66, LIMED, "ibtlr")
	KIT.beam(st, Vector3(-7.0, 10.2, 2.6), Vector3(4.6, 10.2, -5.6), 0.34, OAK)
	var hook := Vector3(-2.6, 10.0, -0.5)
	for k in range(26):
		var link := hook - Vector3(0, k * 0.24, 0)
		var wide := Vector3(0.05, 0, 0) if k % 2 else Vector3(0, 0, 0.05)
		for sgn: float in [-1.0, 1.0]:
			KIT.beam(
				st, link + wide * sgn, link + wide * sgn - Vector3(0, 0.27, 0), 0.035, IRON * 2.4
			)
	var creel := hook - Vector3(0, 26 * 0.24 + 0.95, 0)
	KIT.prism(st, Transform3D(), creel, 0.34, 0.52, 0.72, 10, ROPE * 0.6, DARK)
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(
			st,
			creel + Vector3(cos(a) * 0.5, 0.7, sin(a) * 0.5),
			creel + Vector3(0, 1.0, 0),
			0.03,
			ROPE
		)
	for k in range(7):
		KIT.rock(
			st,
			creel + Vector3(rng.randf_range(-0.3, 0.3), 0.72, rng.randf_range(-0.3, 0.3)),
			Vector3(0.2, 0.12, 0.14),
			TURF * 1.4,
			rng
		)


## A dressed stone out of the tower's wall, lying however it fell.
func _tumbled(p: Vector3, big: float) -> void:
	var lie := Basis.from_euler(
		Vector3(rng.randfn(0.0, 0.3), rng.randf() * TAU, rng.randfn(0.0, 0.3))
	)
	var tone := TOWER_STONE * rng.randf_range(0.5, 0.95)
	tone.a = 0.25 if rng.randf() < 0.7 else SHORE.WORN
	if rng.randf() < 0.3:
		tone = tone.lerp(Color(0.13, 0.125, 0.08, tone.a), 0.6)  # weed has it
	KIT.box(
		st,
		Transform3D(lie, p),
		Vector3.ZERO,
		Vector3(1.0 + 0.7 * rng.randf(), 0.62, 0.8 + 0.4 * rng.randf()) * big,
		tone
	)


func _breach_fall(ro: float, ri: float) -> void:
	## The stone that came out of the breach, heaped both sides of the way in.
	for side: float in [-1.0, 1.0]:
		for k in range(74):
			var ang := deg_to_rad(-45.0 + side * rng.randf_range(30.0, 74.0))
			var r := rng.randf_range(ri + 0.4, ro + 4.2)
			var p := Vector3(cos(ang) * r, 0, -sin(ang) * r)
			var walk: float = b.lerp_field(b.sd_walk, xf.origin.x + p.x, -xf.origin.z - p.z)
			if walk < 0.55:
				continue
			var heap := clampf(walk * 0.3, 0.0, 1.0) * (1.0 - absf(r - ro) / 7.0)
			var big := rng.randf_range(0.35, 0.8) * (0.7 + 0.5 * heap)
			p.y = (
				float(b.h_at(xf.origin.x + p.x, -xf.origin.z - p.z))
				+ heap * rng.randf_range(0.1, 1.3)
			)
			if k % 3 == 0:
				SHORE.stone(st, p, Vector3(big * 0.8, big * 0.5, big * 0.65), BOULDER * 1.4, rng, 3)
			else:
				_tumbled(p, big)


func _lm_mural_stair() -> void:
	## A door in the thickness of the wall with worn steps going up into the dark.
	var out := Vector3(0.7071, 0, 0.7071)  # into the chamber, toward the camera
	var along := Vector3(0.7071, 0, -0.7071)
	var base := Vector3(-0.62, 0, -0.62)
	var face := Transform3D(Basis(along, Vector3.UP, out), base)
	for s: float in [-1.0, 1.0]:
		for k in range(5):
			KIT.box(
				st,
				face,
				Vector3(s * (1.02 + 0.06 * (k % 2)), 0.3 + k * 0.52, 0.25),
				Vector3(0.62, 0.5, 0.7),
				TOWER_STONE * Color(1.15, 1.15, 1.1, 0.25) * rng.randf_range(0.8, 1.05)
			)
	for k in range(7):
		var a := lerpf(0.0, PI, k / 6.0)
		KIT.box(
			st,
			(
				face
				* Transform3D(
					Basis(Vector3.BACK, a - PI * 0.5),
					Vector3(cos(a) * 1.0, 2.72 + sin(a) * 0.62, 0.25)
				)
			),
			Vector3.ZERO,
			Vector3(0.52, 0.5, 0.74),
			TOWER_STONE * Color(1.1, 1.1, 1.05, 0.25) * rng.randf_range(0.8, 1.05)
		)
	KIT.quad(
		st,
		face * Vector3(-0.75, 0.0, 0.02),
		face * Vector3(0.75, 0.0, 0.02),
		face * Vector3(0.75, 3.2, 0.02),
		face * Vector3(-0.75, 3.2, 0.02),
		DARK,
		out
	)
	for k in range(5):
		KIT.box(
			st,
			face,
			Vector3(0, 0.1 + k * 0.21, 1.15 - k * 0.27),
			Vector3(1.5 + 0.1 * (4 - k), 0.24 + k * 0.02, 0.34),
			BLOCK * Color(1.1, 1.08, 1.0, 1.0)
		)


func _lm_hoard() -> void:
	## A bank of wrack against the wall: chests burst open, gold run down it,
	## bronze guns, a bell, the drowned set round its rim.
	for k in range(50):
		var p := on_ground(rng.randf_range(-1.3, 1.6), rng.randf_range(-2.0, 2.3), 0.0)
		var h := maxf(0.0, 0.95 - p.length() * 0.4)
		KIT.rock(
			st, p + Vector3(0, h * 0.6, 0), Vector3(0.45, 0.16 + h * 0.3, 0.36), WRACK * 0.7, rng
		)
	crate(on_ground(-0.4, -0.5, 0.75), Vector3(1.0, 0.55, 0.62), 0.6)
	crate(on_ground(0.5, 0.6, 0.4), Vector3(0.8, 0.45, 0.55), -0.3)
	KIT.box(
		st,
		Transform3D(
			Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -1.1), on_ground(-0.65, -0.85, 1.55)
		),
		Vector3.ZERO,
		Vector3(1.0, 0.07, 0.6),
		OAK
	)
	for k in range(150):
		var u := rng.randf()
		var p := on_ground(
			-0.2 + u * 1.7 + rng.randf_range(-0.3, 0.3), -0.2 + u * 0.9 + rng.randf_range(-0.5, 0.5)
		)
		p.y += maxf(0.05, 1.32 - u * 1.25) + rng.randf_range(-0.04, 0.05)
		KIT.box(
			st,
			Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * 3.0, rng.randf())), p),
			Vector3.ZERO,
			Vector3(0.11, 0.03, 0.11),
			GOLD * rng.randf_range(0.6, 1.25)
		)
	_barrel(on_ground(1.4, -0.9, 0.35), Vector3(0.75, 0.24, 0.62).normalized(), 1.7)
	_bell_at(on_ground(0.7, 1.6, 0.35), 0.5)
	cask(on_ground(-0.8, 1.5, 0.2))
	cask(on_ground(-0.3, 2.2, 0.1), true, 0.7)
	for k in range(9):
		var a := lerpf(-1.3, 1.5, k / 8.0)
		_skull(on_ground(0.2 + cos(a) * 1.75, sin(a) * 2.5, 0.22), 1.0)
	_cloth_over(on_ground(-0.6, -1.7, 0.5), 1.5, INDIGO * 0.75)


# --- her leavings ---------------------------------------------------------------


func _skull(p: Vector3, size: float) -> void:
	## Set to look at whoever comes: a round crown, the face narrowing under it, and the
	## sockets black.
	var turn := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4) - xf.basis.get_euler().y + PI * 0.25)
	turn = turn * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.1))
	var at := Transform3D(turn.scaled(Vector3.ONE * size), p)
	var tone := BONE * rng.randf_range(0.72, 1.05)
	tone.a = SHORE.WORN
	SHORE.tube(
		st,
		[
			at * Vector3(0, 0.11, -0.16),
			at * Vector3(0, 0.12, -0.13),
			at * Vector3(0, 0.13, -0.05),
			at * Vector3(0, 0.12, 0.04),
			at * Vector3(0, 0.09, 0.1),
			at * Vector3(0, 0.06, 0.12)
		],
		[0.02, 0.09, 0.135, 0.13, 0.095, 0.05].map(func(r: float) -> float: return r * size),
		tone,
		10
	)
	SHORE.tube(
		st,
		[at * Vector3(0, 0.05, 0.03), at * Vector3(0, -0.02, 0.08), at * Vector3(0, -0.05, 0.09)],
		[0.085 * size, 0.07 * size, 0.045 * size],
		tone * 0.85,
		8
	)
	for s: float in [-1.0, 1.0]:
		var eye: Vector3 = at * Vector3(s * 0.05, 0.075, 0.105)
		SHORE.tube(st, [eye, eye + turn.z * 0.03 * size], [0.036 * size, 0.032 * size], DARK, 7)


func _l_skulls(size: float) -> void:
	## She sets the drowned out in rows, as an admiral musters a crew.
	var n := int(5 * size)
	for row in range(2):
		for k in range(n - row):
			var x := (k - (n - row - 1) * 0.5) * 0.42
			var p := on_ground(x, row * 0.5 + 0.04 * x * x, 0.05)
			SHORE.stone(st, p, Vector3(0.2, 0.12, 0.18), BOULDER, rng)
			_skull(p + Vector3(0, 0.12, 0), 1.25)


func _l_crab_shell(size: float) -> void:
	## A cast carapace: a broad shield, knuckled over the back and toothed along the
	## front, its jointed legs still folded round it and one claw let go in front.
	var rings := 12
	var around := 44
	var base := on_ground(0, 0, 0.16 * size)
	var tilt := Basis(Vector3.RIGHT, 0.16)
	var skin := func(v: float, a: float) -> Vector3:
		var out := 1.0 + 0.05 * sin(a * 5.0) * v
		if sin(a) > 0.05:
			out += 0.09 * pow(v, 6.0) * pow(absf(sin(a * 9.0)), 0.6)  # teeth on her front edge
		var x := cos(a) * v * out
		var z := sin(a) * v * out
		var dome := 0.55 * pow(maxf(0.0, 1.0 - pow(v, 2.4)), 0.6)
		# The back's own furrows: a groove down each side and lumps between them.
		dome -= 0.07 * exp(-pow((absf(x) - 0.34 - 0.12 * z) * 9.0, 2.0)) * (1.0 - v)
		dome += 0.05 * sin(x * 9.0) * sin(z * 8.0 + 1.0) * (1.0 - v * v)
		return tilt * (Vector3(x * 1.1, dome, z * 0.8) * size)
	var grid := []
	for j in range(rings + 1):
		var row := []
		for k in range(around + 1):
			var v := maxf(float(j) / rings, 0.01)
			var a := TAU * k / around
			var p: Vector3 = skin.call(v, a)
			var du: Vector3 = skin.call(minf(v + 0.03, 1.0), a) - skin.call(maxf(v - 0.03, 0.0), a)
			var dv: Vector3 = skin.call(v, a + 0.05) - skin.call(v, a - 0.05)
			var nrm := du.cross(dv).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			var tone := SHELL.lerp(SHELL_PALE, 0.8 * pow(v, 3.0))
			tone *= 1.0 + 0.4 * sin(p.x * 4.0 / size + 0.6) * sin(p.z * 5.0 / size)
			tone.a = SHORE.WORN
			row.append([base + p, nrm, tone])
		grid.append(row)
	for j in range(rings):
		for k in range(around):
			SHORE.face(st, [grid[j][k], grid[j][k + 1], grid[j + 1][k + 1], grid[j + 1][k]])
	# Barnacles in two or three colonies, not an even sprinkle.
	for colony in range(3):
		var a0 := rng.randf() * TAU
		var v0 := rng.randf_range(0.3, 0.75)
		for k in range(9):
			var v := clampf(v0 + rng.randfn(0.0, 0.1), 0.0, 0.95)
			var at: Vector3 = base + skin.call(v, a0 + rng.randfn(0.0, 0.16))
			var r := rng.randf_range(0.025, 0.055) * size
			KIT.cone(st, Transform3D(), at - Vector3(0, r * 0.4, 0), r, r * 1.3, 7, SAIL)
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			var z := (0.36 - k * 0.27) * size
			var sweep := (0.05 - 0.17 * k) * size
			var hip := on_ground(s * 0.78 * size, z, 0.2 * size)
			var knee := on_ground(s * (1.36 - 0.07 * k) * size, z + sweep, 0.46 * size)
			var shin := on_ground(s * (1.66 - 0.08 * k) * size, z + sweep * 1.9, 0.2 * size)
			var foot := on_ground(s * (1.62 - 0.1 * k) * size, z + sweep * 2.9, 0.0)
			var thin := 1.0 - 0.1 * k
			var legs := [hip, hip.lerp(knee, 0.6), knee, shin, foot]
			var girth := [0.075, 0.1, 0.062, 0.05, 0.012].map(
				func(g: float) -> float: return g * thin * size
			)
			SHORE.tube(st, legs, girth, _shell_tone(), 8)
			SHORE.stone(st, knee, Vector3.ONE * 0.075 * thin * size, SHELL_PALE * 0.9, rng, 2)
	var elbow := on_ground(0.9 * size, 0.9 * size, 0.14 * size)
	var wrist := on_ground(0.62 * size, 1.2 * size, 0.15 * size)
	SHORE.tube(st, [elbow, wrist], [0.09 * size, 0.1 * size], _shell_tone(), 8)
	var palm := on_ground(0.3 * size, 1.36 * size, 0.17 * size)
	SHORE.stone(st, palm, Vector3(0.36, 0.17, 0.22) * size, SHELL * 1.35, rng, 5)
	for s: float in [-1.0, 1.0]:
		SHORE.tube(
			st,
			[
				palm + Vector3(-0.1, 0.0, 0.08 * s) * size,
				on_ground(-0.12 * size, (1.36 + 0.17 * s) * size, 0.13 * size),
				on_ground(-0.36 * size, (1.36 + 0.05 * s) * size, 0.08 * size)
			],
			[0.11 * size, 0.075 * size, 0.012 * size],
			SHELL_PALE * 0.8,
			8
		)


func _shell_tone() -> Color:
	var tone := SHELL.lerp(SHELL_PALE, rng.randf_range(0.1, 0.4)) * 1.1
	tone.a = SHORE.WORN
	return tone


func _l_masonry(size: float) -> void:
	## A piece of the tower that rolled: a few courses still bedded together, the
	## rest shaken out of them, with loose stones round it.
	var lie := Transform3D(
		Basis.from_euler(Vector3(0.5, rng.randf() * TAU, 0.24)), on_ground(0, 0, 0.25 * size)
	)
	for row in range(4):
		for k in range(4 - row % 2):
			if row + k > 4 or rng.randf() < 0.12:
				continue
			var slip := 0.02 + 0.05 * row
			var turn := Vector3(
				rng.randf_range(-slip, slip),
				rng.randf_range(-slip, slip),
				rng.randf_range(-slip, slip)
			)
			var at := Vector3((k - 1.5 + 0.5 * (row % 2)) * 0.5, (row - 1.2) * 0.29, 0.0) * size
			at.z = rng.randf_range(-0.12, 0.12) * size
			KIT.box(
				st,
				lie * Transform3D(Basis.from_euler(turn * 2.0), at),
				Vector3.ZERO,
				Vector3(rng.randf_range(0.4, 0.48), 0.265, rng.randf_range(0.5, 0.85)) * size,
				TOWER_STONE * Color(1, 1, 1, 0.25) * rng.randf_range(0.6, 1.2)
			)
	for k in range(int(15 * size)):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.5, 1.25) * size
		var big := rng.randf_range(0.14, 0.36)
		_tumbled(on_ground(cos(a) * r, sin(a) * r, big * 0.3), big * 1.1)


func _barrel(p: Vector3, dir: Vector3, length: float) -> void:
	## A bronze gun barrel gone green and brown, from its breech at p: cascabel, rings
	## where the founder put them, and the swell of the muzzle.
	var stops := [
		[-0.09, 0.03],
		[-0.06, 0.06],
		[-0.03, 0.045],
		[0.0, 0.16],
		[0.03, 0.195],
		[0.06, 0.19],
		[0.07, 0.17],
		[0.3, 0.155],
		[0.31, 0.17],
		[0.34, 0.17],
		[0.35, 0.15],
		[0.6, 0.135],
		[0.61, 0.15],
		[0.64, 0.15],
		[0.65, 0.13],
		[0.9, 0.11],
		[0.95, 0.125],
		[0.985, 0.155],
		[1.0, 0.145]
	]
	var pts := stops.map(func(q: Array) -> Vector3: return p + dir * float(q[0]) * length)
	var radii := stops.map(func(q: Array) -> float: return q[1])
	var tone := BRONZE.lerp(BRONZE_LIT, rng.randf_range(0.0, 0.6))
	tone.a = SHORE.WORN
	SHORE.tube(st, pts, radii, tone, 16)
	var mouth := p + dir * length * 1.004
	SHORE.tube(st, [mouth, mouth + dir * 0.006], [0.085, 0.085], DARK, 12)
	var side := dir.cross(Vector3.UP).normalized()
	var mid := p + dir * length * 0.48
	SHORE.tube(st, [mid - side * 0.27, mid + side * 0.27], [0.055, 0.055], tone, 8)
	# The two lifting handles, cast as leaping fish.
	for s: float in [-1.0, 1.0]:
		var a := p + dir * length * 0.4 + side * 0.06 * s + Vector3(0, 0.12, 0)
		var c := p + dir * length * 0.52 + side * 0.06 * s + Vector3(0, 0.12, 0)
		var top := (a + c) * 0.5 + Vector3(0, 0.12, 0)
		SHORE.tube(st, [a, top, c], [0.022, 0.03, 0.022], tone, 6)


func _l_gun(_size: float) -> void:
	## A ship's gun thrown off its carriage: the stepped cheeks tipped over beside it,
	## one truck still on its axle, and shot rolled into a hollow.
	_barrel(on_ground(-0.95, 0.05, 0.3), Vector3(1.0, 0.09, 0.05).normalized(), 1.95)
	SHORE.stone(st, on_ground(0.75, 0.1, 0.1), Vector3(0.3, 0.2, 0.26), BOULDER, rng, 3)
	var bed := Transform3D(
		Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 1.05), on_ground(-0.1, 0.72, 0.28)
	)
	for s: float in [-1.0, 1.0]:
		for step in range(3):
			var long := 1.25 - 0.33 * step
			KIT.box(
				st,
				bed,
				Vector3(-0.1 - 0.16 * step, 0.06 + 0.13 * step, 0.21 * s),
				Vector3(long, 0.13, 0.1),
				OAK * rng.randf_range(0.9, 1.25)
			)
	for x: float in [-0.5, 0.4]:
		KIT.box(st, bed, Vector3(x, -0.02, 0), Vector3(0.13, 0.11, 0.78), OAK * 1.2)
	for truck: Array in [[-0.5, 0.42], [0.4, 0.42], [-0.5, -0.42]]:
		var hub: Vector3 = bed * Vector3(truck[0], -0.03, truck[1])
		var axle := bed.basis.z.normalized() * 0.05
		SHORE.tube(st, [hub - axle, hub + axle], [0.17, 0.17], GREY_OAK * 0.75, 14)
		SHORE.tube(st, [hub - axle * 1.5, hub + axle * 1.5], [0.05, 0.05], IRON * 2.0, 8)
	var loose := on_ground(0.95, 0.75, 0.05)
	SHORE.tube(st, [loose, loose + Vector3(0.02, 0.1, 0.02)], [0.17, 0.17], GREY_OAK * 0.75, 14)
	for k in range(6):
		SHORE.stone(
			st,
			on_ground(
				-0.6 + 0.17 * (k % 4) + 0.05 * sin(k * 3.0), -0.55 - 0.15 * int(k / 4.0), 0.06
			),
			Vector3.ONE * 0.085,
			IRON * 2.4,
			rng,
			3
		)


func _bell_at(p: Vector3, size: float) -> void:
	var up := Vector3(-sin(0.5), cos(0.5), 0.0)
	var stops := [
		[0.0, 0.62],
		[0.04, 0.62],
		[0.1, 0.55],
		[0.3, 0.42],
		[0.36, 0.42],
		[0.4, 0.39],
		[0.75, 0.33],
		[0.9, 0.27],
		[0.98, 0.14],
		[1.0, 0.07],
		[1.12, 0.07],
		[1.15, 0.03]
	]
	var tone := BRONZE.lerp(BRONZE_LIT, 0.45)
	tone.a = SHORE.WORN
	SHORE.tube(
		st,
		stops.map(func(q: Array) -> Vector3: return p + up * float(q[0]) * size),
		stops.map(func(q: Array) -> float: return float(q[1]) * size),
		tone,
		20
	)
	SHORE.tube(st, [p + up * 0.012, p - up * 0.004], [0.5 * size, 0.5 * size], DARK, 16)


func _l_bell(_size: float) -> void:
	## A ship's bell hung in a frame of ribs: she still sounds the watches.
	for s: float in [-1.0, 1.0]:
		KIT.beam(st, on_ground(s * 0.95, 0.3, -0.3), on_ground(s * 0.6, 0.0, 2.1), 0.2, OAK)
		KIT.beam(st, on_ground(s * 0.95, -0.4, -0.3), on_ground(s * 0.6, 0.0, 2.1), 0.16, GREY_OAK)
	KIT.beam(st, on_ground(-0.95, 0, 2.05), on_ground(0.95, 0, 2.12), 0.22, GREY_OAK)
	var keep := rng.seed
	_bell_at(on_ground(0.0, 0.0, 1.05), 0.82)
	rng.seed = keep
	KIT.beam(st, on_ground(-0.4, 0, 1.85), on_ground(0.1, 0, 2.05), 0.08, IRON * 2.0)


func _l_figure_post(tall: float) -> void:
	## A figurehead sawn off a drowned ship with the stem she stood on, and wedged upright
	## in the rock to face the lane: a woman leaning out from the post, her paint worn off
	## wherever the sea could reach.
	var paint: Color = [MADDER * 1.35, INDIGO * 1.15, SAIL, GOLD * 0.6][rng.randi() % 4]
	var bare := GREY_OAK * rng.randf_range(0.8, 1.0)
	var worn := func(share: float) -> Color:
		var c := paint.lerp(bare, clampf(share + rng.randf_range(-0.12, 0.12), 0.0, 1.0))
		c.a = 0.0
		return c
	var stem := []
	for k in range(7):
		var u := k / 6.0
		stem.append(on_ground(0.5 * u * u - 0.12, 0.0, -0.3 + tall * 0.66 * u))
	SHORE.tube(st, stem, [0.21, 0.2, 0.19, 0.175, 0.16, 0.14, 0.09], OAK * 1.5, 8)
	for k: int in [1, 2]:  # iron straps that held her to the ship
		var mid: Vector3 = stem[k]
		var up: Vector3 = (stem[k + 1] - mid).normalized()
		SHORE.tube(st, [mid, mid + up * 0.09], [0.225, 0.225], IRON * 2.0, 8)
	# She stands on the stem's head and leans over the lane.
	var hip: Vector3 = stem[5] + Vector3(0.17, 0.05, 0)
	var lean := Vector3(0.42, 0.9, 0.0).normalized()
	var ahead := Vector3(0.9, -0.42, 0.0)
	var big := 0.62 + 0.17 * tall
	SHORE.tube(
		st,
		[
			hip - Vector3(0.1, 0.95, 0) * big,
			hip - Vector3(0.02, 0.5, 0) * big,
			hip,
			hip + lean * 0.3 * big,
			hip + lean * 0.62 * big,
			hip + lean * 0.86 * big,
			hip + lean * 0.98 * big
		],
		[0.07, 0.24, 0.3, 0.215, 0.29, 0.22, 0.09].map(func(r: float) -> float: return r * big),
		worn.call(0.15),
		12
	)
	var neck := hip + lean * 0.95 * big
	var head := neck + (lean * 0.27 + ahead * 0.09) * big
	SHORE.tube(st, [neck, head], [0.09 * big, 0.08 * big], worn.call(0.8), 8)
	SHORE.stone(st, head, Vector3(0.155, 0.19, 0.15) * big, SAIL * 0.95, rng, 4)
	# Hair carved in one heavy fall down her back.
	var back := -ahead
	SHORE.tube(
		st,
		[
			head + (lean * 0.16 + ahead * 0.06) * big,
			head + (lean * 0.1 + back * 0.12) * big,
			head + (lean * -0.2 + back * 0.17) * big,
			head + (lean * -0.62 + back * 0.2) * big
		],
		[0.05 * big, 0.17 * big, 0.15 * big, 0.05 * big],
		worn.call(0.65) * 0.75,
		9
	)
	# One arm across her breast; most have lost the other.
	for s: float in [-1.0, 1.0]:
		var shoulder := hip + (lean * 0.8 + Vector3(0, 0, 0.24 * s)) * big
		var elbow := shoulder + (lean * -0.36 + ahead * 0.1 + Vector3(0, 0, 0.1 * s)) * big
		if s > 0.0 and rng.randf() < 0.6:
			SHORE.tube(
				st, [shoulder, shoulder.lerp(elbow, 0.35)], [0.085 * big, 0.08 * big], bare, 7
			)
			continue
		var hand := hip + (lean * 0.62 + ahead * 0.32 + Vector3(0, 0, 0.02 * s)) * big
		SHORE.tube(
			st, [shoulder, elbow, hand], [0.09 * big, 0.075 * big, 0.055 * big], worn.call(0.4), 7
		)
	for k in range(9):
		var a := TAU * k / 9.0
		var boulder := rng.randf_range(0.17, 0.3)
		SHORE.stone(
			st,
			on_ground(cos(a) * 0.5, sin(a) * 0.5, boulder * 0.3),
			Vector3(boulder * 1.15, boulder * 0.85, boulder),
			BOULDER * rng.randf_range(0.8, 1.15),
			rng,
			3
		)
	for k in range(3):
		var a := 1.0 + k * 2.0
		KIT.beam(
			st,
			on_ground(0.05, 0, 0.9 + 0.1 * k),
			on_ground(cos(a) * 0.4, sin(a) * 0.3, 0.1),
			0.05,
			ROPE
		)


func _cloth_over(p: Vector3, wide: float, col: Color) -> void:
	var n := 9
	var grid := []
	for i in range(n + 1):
		var line := []
		for j in range(n + 1):
			var u := (i / float(n) - 0.5) * wide * 1.4
			var v := (j / float(n) - 0.5) * wide
			var fold := 0.1 * sin(u * 7.0 + v * 2.0) + 0.06 * sin(v * 11.0 - u * 3.0)
			line.append(p + Vector3(u, 0.12 + fold - 0.35 * (u * u + v * v), v))
		grid.append(line)
	for i in range(n):
		for j in range(n):
			var tone := col * (0.8 + 0.5 * rng.randf())
			if j in [2, 6]:
				tone = SAIL * 0.8
			KIT.quad(
				st, grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1], tone, Vector3.UP
			)


func _lm_admiral_mast() -> void:
	## The flagship's topmast stepped among the figureheads, with what is left of
	## the Lord Admiral's banner: a tower and its beacon over three waves.
	var foot := on_ground(0, 0, -0.6)
	KIT.beam(st, foot, foot + Vector3(0.2, 4.0, 0.1), 0.34, OAK)
	KIT.beam(st, foot + Vector3(0.2, 4.0, 0.1), foot + Vector3(0.35, 6.4, 0.1), 0.24, GREY_OAK)
	# The yard and its cloth hang square to the game camera.
	var along := Vector3(0.7071, 0, -0.7071)
	var out := Vector3(0.7071, 0, 0.7071)
	var yard := foot + Vector3(0.3, 5.2, 0.1) + out * 0.25
	KIT.beam(st, yard - along * 2.3, yard + along * 2.3 + Vector3(0, 0.25, 0), 0.17, GREY_OAK)
	for s: float in [-1.0, 1.0]:
		KIT.beam(st, yard + along * 2.2 * s, on_ground(s * 2.6, -s * 2.6, 0.2), 0.035, ROPE)
	var cols := 22
	var rows := 26
	for i in range(cols):
		var torn := 0.62 + 0.34 * absf(float(b.noise2.get_noise_2d(i * 3.1, 7.0))) * 2.0
		for j in range(rows):
			var u0 := float(i) / cols
			var v0 := float(j) / rows
			if v0 > torn or (i in [5, 6] and v0 > 0.5) or (i in [16] and v0 > 0.34):
				continue
			var p := []
			for q in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var u: float = (i + q[0]) / float(cols)
				var v: float = (j + q[1]) / float(rows)
				var fold := 0.17 * sin(u * 15.0 + v * 1.7) * (0.3 + v) + 0.1 * sin(u * 31.0)
				p.append(
					(
						yard
						+ along * (u - 0.5) * 4.0
						+ Vector3(0, -0.1 - v * 3.5 + 0.25 * u, 0)
						+ out * fold
					)
				)
			var tone := (
				INDIGO.lerp(BLOCK, 0.12)
				* Color(0.72, 0.62, 0.5, 0.0)
				* (1.1 - 0.35 * v0)
				* (0.9 + 0.2 * rng.randf())
			)
			if _device(u0 + 0.5 / cols, v0 + 0.5 / rows):
				tone = BONE * 0.62
			var n := out
			KIT.quad(st, p[0], p[1], p[2], p[3], tone, n)
			KIT.quad(st, p[0], p[1], p[2], p[3], tone * 0.6, -n)


func _device(u: float, v: float) -> bool:
	## An invented mark, upright and wavy shapes only (never a real flag).
	var x := absf(u - 0.5)
	if v > 0.16 and v < 0.52 and x < 0.07 + 0.05 * v:
		return true
	if v > 0.08 and v < 0.16 and x < 0.12:
		return true
	for k in range(3):
		if absf(v - (0.6 + 0.09 * k) - 0.018 * sin(u * 26.0)) < 0.018:
			return true
	return false


func corpse_post(holder: Node, q: Array) -> void:
	## A drowned ship's stern lantern on a leaning rib, burning the wrong colour.
	begin(q[1], q[2], [float(q[1]) + 5.0, float(q[2]) - 5.0])
	var prev := on_ground(0, 0, -0.4)
	for k in range(1, 9):
		var u := k / 8.0
		var p := on_ground(0.5 * u * u, 0.9 * u * u * u, 2.7 * u - 0.1 * u)
		KIT.beam(st, prev, p, 0.2 - 0.07 * u, OAK.lerp(GREY_OAK, u))
		prev = p
	var at := prev + Vector3(0, -0.75, 0.12)
	KIT.beam(st, prev, at + Vector3(0, 0.55, 0), 0.04, IRON * 2.0)
	KIT.cone(st, Transform3D(), at + Vector3(0, 0.36, 0), 0.3, 0.26, 6, IRON * 2.0)
	KIT.prism(glow(), Transform3D(), at + Vector3(0, -0.1, 0), 0.13, 0.19, 0.46, 6, CORPSE, CORPSE)
	KIT.prism(st, Transform3D(), at + Vector3(0, -0.2, 0), 0.12, 0.2, 0.1, 6, IRON * 2.0, IRON)
	for k in range(6):
		var a := TAU * k / 6.0
		var d1 := Vector3(cos(a), 0, sin(a))
		KIT.beam(
			st,
			at + d1 * 0.15 + Vector3(0, -0.12, 0),
			at + d1 * 0.22 + Vector3(0, 0.38, 0),
			0.035,
			IRON * 2.0
		)
	for k in range(7):
		var a := TAU * k / 7.0
		KIT.rock(
			st, on_ground(cos(a) * 0.35, sin(a) * 0.35, 0.05), Vector3(0.22, 0.18, 0.2), BASALT, rng
		)
	finish(holder, "Corpse_%s" % q[0], b.call("_cyl", 0.3, 2.4), _lift(1.2))


# --- the monks' skerry ----------------------------------------------------------


func _lm_monks_cell() -> void:
	## A corbelled stone cell, dry inside for eight hundred years, with a rushlight
	## burning on the floor behind its low door.
	xf.basis = Basis()
	var rows := 15
	var tall := 3.9
	var course := tall / rows
	for row in range(rows):
		var u := float(row) / rows
		var r0 := 2.75 * pow(1.0 - pow(u, 1.9), 0.62)
		var r1 := 2.75 * pow(1.0 - pow(minf(u + 1.0 / rows, 0.999), 1.9), 0.62)
		var y0 := -0.25 + row * course
		for s in range(26):
			var a0 := 360.0 * (s + 0.5 * (row % 2)) / 26.0
			var off := absf(wrapf(a0 + 6.9 + 45.0, -180.0, 180.0))
			if off < 14.0 and row < 6:
				continue
			var jut := rng.randf_range(-0.05, 0.07)
			var tone := RUBBLE * rng.randf_range(0.7, 1.12)
			tone.a = 0.25
			_arc(
				a0,
				a0 + 13.85,
				[r0 + jut, r0 + jut, maxf(r1 - 0.45, 0.0)],
				y0,
				y0 + course,
				tone,
				"otlr"
			)
	KIT.box(
		st,
		Transform3D(Basis(), Vector3(0, tall - 0.3, 0)),
		Vector3.ZERO,
		Vector3(0.8, 0.2, 0.7),
		BLOCK
	)
	var out := Vector3(0.7071, 0, 0.7071)
	var along := Vector3(0.7071, 0, -0.7071)
	var face := Transform3D(Basis(along, Vector3.UP, out), out * 2.25)
	KIT.quad(
		glow(),
		face * Vector3(-0.62, -0.2, 0),
		face * Vector3(0.62, -0.2, 0),
		face * Vector3(0.62, 1.4, 0),
		face * Vector3(-0.62, 1.4, 0),
		PANE * 0.75,
		out
	)
	KIT.box(st, face, Vector3(0, 1.5, 0.35), Vector3(1.9, 0.24, 0.6), BLOCK * 1.1)
	for s: float in [-1.0, 1.0]:
		KIT.box(st, face, Vector3(s * 0.74, 0.55, 0.36), Vector3(0.26, 1.7, 0.5), BLOCK)


func _l_cross_slab(size: float) -> void:
	## A grave slab with a ringed cross cut on it, leaning in the turf.
	var lean := Transform3D(Basis.from_euler(Vector3(-0.12, 0, 0.07)), on_ground(0, 0, 0))
	var s := size if size > 0.0 else 1.0
	KIT.box(st, lean, Vector3(0, 0.75, 0) * s, Vector3(0.72, 1.9, 0.18) * s, BLOCK)
	KIT.box(st, lean, Vector3(0, 0.95, 0.1) * s, Vector3(0.12, 1.25, 0.06) * s, BLOCK * 1.45)
	KIT.box(st, lean, Vector3(0, 1.2, 0.1) * s, Vector3(0.58, 0.12, 0.06) * s, BLOCK * 1.45)
	for k in range(12):
		var a := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		var c := Vector3(0, 1.2, 0.11)
		KIT.beam(
			st,
			lean * ((c + Vector3(cos(a), sin(a), 0) * 0.23) * s),
			lean * ((c + Vector3(cos(a1), sin(a1), 0) * 0.23) * s),
			0.06 * s,
			BLOCK * 1.45
		)


func _lm_cresset() -> void:
	## An iron basket on a drystone drum: the size of fire the lighthouse once had
	## a hundred times over.
	KIT.prism(st, Transform3D(), on_ground(0, 0, -0.2), 0.85, 0.7, 0.95, 11, BLOCK, BLOCK * 1.1)
	for k in range(22):
		var a := TAU * k / 11.0
		var y := 0.15 if k < 11 else 0.48
		KIT.rock(st, Vector3(cos(a) * 0.76, y, sin(a) * 0.76), Vector3(0.27, 0.19, 0.2), BLOCK, rng)
	KIT.beam(st, Vector3(0, 0.6, 0), Vector3(0, 1.25, 0), 0.14, IRON * 2.0)
	for k in range(8):
		var a := TAU * k / 8.0
		var d1 := Vector3(cos(a), 0, sin(a))
		KIT.beam(
			st, Vector3(0, 1.2, 0) + d1 * 0.12, Vector3(0, 1.42, 0) + d1 * 0.38, 0.05, IRON * 2.0
		)
		KIT.beam(
			st, Vector3(0, 1.42, 0) + d1 * 0.38, Vector3(0, 1.88, 0) + d1 * 0.46, 0.05, IRON * 2.0
		)
	for h in [1.46, 1.82]:
		var r := 0.4 if h < 1.6 else 0.46
		for k in range(12):
			var a := TAU * k / 12.0
			var a1 := TAU * (k + 1) / 12.0
			KIT.beam(
				st,
				Vector3(cos(a) * r, h, sin(a) * r),
				Vector3(cos(a1) * r, h, sin(a1) * r),
				0.05,
				IRON * 2.0
			)
	for k in range(14):
		KIT.rock(
			glow() if k % 3 == 0 else st,
			Vector3(
				rng.randf_range(-0.27, 0.27),
				1.46 + rng.randf() * 0.16,
				rng.randf_range(-0.27, 0.27)
			),
			Vector3(0.14, 0.1, 0.12),
			COAL if k % 3 == 0 else TURF,
			rng
		)


func _lm_sea_cave() -> void:
	## The cliff over the gully's mouth: columns snapped off high, hanging over a
	## black opening the tide breathes in and out of.
	xf.basis = Basis(Vector3.UP, deg_to_rad(-45.0 + 90.0))  # local +z faces the camera
	xf.origin.y = 0.0
	KIT.quad(
		st,
		Vector3(-4, -1.5, -1.9),
		Vector3(4, -1.5, -1.9),
		Vector3(4, 6.5, -1.9),
		Vector3(-4, 6.5, -1.9),
		DARK,
		Vector3.BACK
	)
	for row in range(3):
		for k in range(8):
			var x := (k - 3.5 + 0.5 * (row % 2)) * 0.98
			var hang := (
				3.0 + 1.5 * (1.0 - pow(x / 4.0, 2.0)) - 0.7 * row + rng.randf_range(-0.35, 0.35)
			)
			if row == 0:
				hang -= 0.3
			var tall := 15.0 - 3.2 * row + rng.randf_range(-0.8, 0.8)
			KIT.prism(
				st,
				Transform3D(Basis(Vector3.UP, PI / 6.0), Vector3(x, 0, -1.4 + row * 0.95)),
				Vector3(0, hang, 0),
				0.6,
				0.6,
				tall - hang,
				6,
				BASALT * Color(1.25, 1.25, 1.25, 1) * rng.randf_range(0.7, 1.2),
				BLOCK
			)
