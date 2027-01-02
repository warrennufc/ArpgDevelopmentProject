extends RefCounted
## What people left along the drove road: the kerns' fires, the summit's frozen stone,
## the dead pony, the slide-car and the turf clamp (World & Levels tool, not shipped), used by
## dress_slieve.gd. Original work.

## Every landmark is built square to the camera: local +x is the right of the picture, +z
## comes toward the lens, +y is up.
##
## References: act2 slieve-morne-the-gap pack 01 (slide-car, turf, creels); woodcuts of
## kerns in the field (Derricke, 1581: meat and hides over an open fire); Irish and Sami
## bentwood shelters; turf clamps and slide-cars of Ulster folk museums.

const COLD := preload("res://tools/world/levels/slieve_camps_cold.gd")

const HIDES: Array[Color] = [
	Color(0.36, 0.24, 0.145),
	Color(0.2, 0.135, 0.095),
	Color(0.46, 0.37, 0.26),
	Color(0.28, 0.2, 0.15)
]
const ASH := Color(0.33, 0.31, 0.29)
const ROPE := Color(0.5, 0.42, 0.28)
## How far from its fire anything of a camp may stand taller than a step.
const CAMP := 1.25

var b: Object  ## the zone builder (build_zone.gd)
var d: RefCounted  ## the dresser (dress_slieve.gd): its colours, materials and `sk`
var cold: RefCounted  ## the frozen stone, the pony and the shapes used here


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	d = dresser
	cold = COLD.new(builder, dresser)


func build(holder: Node, lm: Dictionary) -> bool:
	## True when this landmark is one of ours and now stands.
	var id := String(lm["id"])
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	match String(lm["kind"]):
		"frost_stone":
			cold.call("frost_stone", holder, id, x, y)
		"dead_pony":
			cold.call("dead_pony", holder, id, x, y)
		"kern_camp":
			if id == "kern_camp":
				_camp_of_hides(holder, id, x, y)
			else:
				_camp_of_stones(holder, id, x, y)
		"slide_car":
			_slide_car(holder, id, x, y)
		"turf_clamp":
			_turf_clamp(holder, id, x, y)
		_:
			return false
	return true


# --- the kerns' fires ---------------------------------------------------------


func _camp_of_hides(holder: Node, id: String, x: float, y: float) -> void:
	## The fire under the birches: a windbreak of raw hides laced to poles round the back of
	## it, a pot on an iron crook, spears against the end pole, the stones they throw.
	var rng: RandomNumberGenerator = _seed(id)
	var at: Transform3D = d.call("_xf", x, y, 45.0)
	var stones: SurfaceTool = cold.call("tool")
	var wood: SurfaceTool = cold.call("tool")
	var iron: SurfaceTool = cold.call("tool")
	_hearth(stones, wood)
	_windbreak(wood, rng)
	_crook(iron)
	_pot(iron, Vector3(-0.42, 0.66, -0.3))
	for k in range(3):
		var lean := Basis(Vector3.BACK, 0.1 - 0.13 * k) * Basis(Vector3.RIGHT, -0.06)
		cold.call("spear", wood, Transform3D(lean, Vector3(1.06, 0, 0.1 - 0.12 * k)), 2.5 - 0.1 * k)
	_throwing_stones(stones, at, Vector3(-1.75, 0, 0.55), 0.55)
	_throwing_stones(stones, at, Vector3(0.95, 0, 0.72), 0.36)
	_log(wood, at, Vector3(-1.3, 0, 1.45), 0.5, 1.5)
	_log(wood, at, Vector3(2.0, 0, 0.55), -1.15, 1.3)
	_stand(holder, id, at, [stones, wood, iron])
	_bender(holder, id, Vector2(x - 2.3, y + 6.85), 0)


func _camp_of_stones(holder: Node, id: String, x: float, y: float) -> void:
	## The watch fire on the shoulder, out in the wind: these kerns built with what they
	## had under their feet. A long low bank of turf with the grass still on it, spears stuck
	## upright in it, the pot on a tripod over the flame.
	var rng: RandomNumberGenerator = _seed(id)
	var at: Transform3D = d.call("_xf", x, y, 45.0)
	var stones: SurfaceTool = cold.call("tool")
	var wood: SurfaceTool = cold.call("tool")
	var iron: SurfaceTool = cold.call("tool")
	_hearth(stones, wood)
	_turf_bank(wood, stones, at, rng)
	_tripod(wood, iron)
	for q: Array in [[-0.85, 0.2], [-0.5, -0.06], [0.85, -0.2]]:
		var foot := Vector3(sin(q[0]) * 1.06, 0.1, -cos(q[0]) * 1.06)
		cold.call("spear", wood, Transform3D(Basis(Vector3.BACK, q[1]), foot), 2.1)
	_throwing_stones(stones, at, Vector3(1.55, 0, 0.75), 0.6)
	_log(wood, at, Vector3(-1.45, 0, 1.0), -0.7, 1.35)
	_stand(holder, id, at, [stones, wood, iron])
	_bender(holder, id, Vector2(x - 4.0, y - 4.35), 1)


func _seed(id: String) -> RandomNumberGenerator:
	cold.rng.seed = hash(id)
	d.sk.rng.seed = hash(id)
	return cold.rng


func _stand(holder: Node, id: String, at: Transform3D, parts: Array) -> void:
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		b.call("_finish", parts[0], d.call("_stone"), "mesh_%s" % id),
		at,
		b.call("_cyl", 0.7, 0.5),
		Transform3D(Basis(), Vector3(0, 0.25, 0))
	)
	cold.call("part", node, parts[1], d.call("_wood"), "%s_wood" % id, "Wood")
	cold.call("part", node, parts[2], d.call("_metal"), "%s_iron" % id, "Iron")


func _hearth(stones: SurfaceTool, wood: SurfaceTool) -> void:
	## A ring of field stones, the near ones low so that they never cover the flame.
	var rng: RandomNumberGenerator = cold.rng
	for k in range(11):
		var a := TAU * (k + rng.randf_range(-0.15, 0.15)) / 11.0
		var size := rng.randf_range(0.15, 0.22)
		var turn := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
		_rock(stones, Transform3D(turn, Vector3(cos(a) * 0.52, 0.07, sin(a) * 0.52)), size)
	b.call("_blob", wood, Vector3(0, 0.0, 0), Vector3(0.44, 0.1, 0.44), ASH * 0.5, 0.3, 1)
	for k in range(6):
		var a := TAU * k / 6.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var line := [out * 0.5 + Vector3(0, 0.1, 0), out * 0.05 + Vector3(0, 0.27, 0)]
		b.call("_tube", wood, line, [0.06, 0.045], d.DARK_WOOD, d.CHAR, 6)


func _rock(st: SurfaceTool, xf: Transform3D, size: float, snow := 0.0) -> void:
	var rng: RandomNumberGenerator = cold.rng
	var half := Vector3(1.0, rng.randf_range(0.6, 0.85), rng.randf_range(0.7, 1.0)) * size
	var tone: Color = d.TOR.lerp(d.TOR_DARK, rng.randf() * 0.8)
	d.sk.call("stone", st, xf, half, tone, {"level": 1, "cuts": 6, "edge": 16.0, "snow": snow})


func _throwing_stones(st: SurfaceTool, at: Transform3D, mid: Vector3, wide: float) -> void:
	## Fist-sized, picked round and heaped by hand; no higher than a step.
	var rng: RandomNumberGenerator = cold.rng
	var count := int(70.0 * wide)
	for k in range(count):
		var t := sqrt(float(k) / count)
		var a := k * 2.4
		var size := rng.randf_range(0.085, 0.125)
		var p: Vector3 = mid + Vector3(cos(a), 0, sin(a)) * wide * t
		var high := (1.0 - t) * 0.17 + 0.03
		p = cold.call("on_ground", at, p, high)
		_rock(st, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), size * 1.15, 0.25)


func _log(st: SurfaceTool, at: Transform3D, mid: Vector3, yaw: float, long: float) -> void:
	## A split birch log to sit on, low enough to step over.
	var way := Vector3(cos(yaw), 0, sin(yaw)) * long * 0.5
	var a: Vector3 = cold.call("on_ground", at, mid - way, 0.11)
	var c: Vector3 = cold.call("on_ground", at, mid + way, 0.11)
	var bark := func(p: Vector3, n: Vector3) -> Color:
		var band: float = b.noise2.get_noise_3dv(p * Vector3(40, 9, 40))
		var tone := Color(0.56, 0.5, 0.43) if band > -0.12 else Color(0.12, 0.1, 0.09)
		return tone * (0.75 + 0.35 * n.y)
	var girths := [[0.125, 0.125], [0.135, 0.13], [0.12, 0.12]]
	cold.call("loft", st, [a, (a + c) * 0.5, c], girths, bark, 10, 4)
	var cut := Color(0.55, 0.42, 0.26)
	for q: Array in [[a, -1.0], [c, 1.0]]:
		var tip: Vector3 = q[0] + way.normalized() * 0.004 * float(q[1])
		b.call("_tube", st, [tip, tip + way * 0.001 * float(q[1])], [0.12, 0.0], cut, cut, 10)


func _pot(st: SurfaceTool, at: Vector3) -> void:
	## A three-legged iron pot hung by its bail; `at` is the middle of its belly.
	var black := func(p: Vector3, n: Vector3) -> Color:
		return Color(0.055, 0.052, 0.055) * (1.0 + 1.3 * maxf(n.y, 0.0))
	var line := []
	for h: float in [-0.19, -0.14, 0.0, 0.11, 0.15, 0.17]:
		line.append(at + Vector3(h * 0.02, h, 0))
	var sizes := [
		[0.03, 0.03], [0.14, 0.14], [0.215, 0.215], [0.16, 0.16], [0.18, 0.18], [0.14, 0.14]
	]
	cold.call("loft", st, line, sizes, black, 14, 2)
	var bail := []
	for k in range(7):
		var a := PI * k / 6.0
		bail.append(at + Vector3(cos(a) * 0.17, 0.15 + sin(a) * 0.2, 0))
	b.call("_tube", st, bail, [0.015, 0.015, 0.015, 0.015, 0.015, 0.015, 0.015], d.IRON, d.IRON, 4)


func _crook(st: SurfaceTool) -> void:
	## An iron crook driven in beside the hearth, its arm out over the edge of the fire.
	var line := [
		Vector3(-0.98, -0.1, -0.42),
		Vector3(-0.95, 1.1, -0.42),
		Vector3(-0.86, 1.28, -0.4),
		Vector3(-0.6, 1.3, -0.34),
		Vector3(-0.42, 1.2, -0.3),
		Vector3(-0.42, 1.0, -0.3)
	]
	b.call("_tube", st, line, [0.03, 0.03, 0.03, 0.026, 0.022, 0.016], d.IRON, d.IRON * 1.6, 5)


func _tripod(wood: SurfaceTool, iron: SurfaceTool) -> void:
	var top := Vector3(0.02, 1.72, -0.1)
	for a: float in [0.35, 2.6, 4.6]:
		var foot := Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72)
		var over := top + (top - foot).normalized() * 0.28
		b.call("_tube", wood, [foot, top, over], [0.04, 0.032, 0.028], d.DARK_WOOD, d.ASH_WOOD, 6)
	b.call("_blob", wood, top, Vector3(0.07, 0.08, 0.07), ROPE, 0.2, 0)
	b.call("_tube", iron, [top, Vector3(0, 1.36, 0)], [0.016, 0.016], d.IRON, d.IRON, 4)
	_pot(iron, Vector3(0, 1.06, 0))


# --- shelter ------------------------------------------------------------------


func _windbreak(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	## Hides laced between leaning poles, in a bow round the back of the fire. Every pole
	## stands its own height and the hides sag between them.
	var poles := [
		[-1.32, 1.35], [-0.78, 1.6], [-0.22, 1.42], [0.34, 1.72], [0.88, 1.4], [1.36, 1.5]
	]
	var feet := []
	var heads := []
	for q: Array in poles:
		var out := Vector3(sin(q[0]), 0, -cos(q[0]))
		feet.append(out * 1.08)
		heads.append(out * (CAMP - 0.02) + Vector3(0, q[1], 0))
		var up: Vector3 = (heads[-1] - feet[-1]).normalized()
		var tip: Vector3 = heads[-1] + up * rng.randf_range(0.12, 0.35)
		b.call("_tube", st, [feet[-1] - up * 0.1, tip], [0.04, 0.028], d.DARK_WOOD, d.ASH_WOOD, 6)
	for i in range(poles.size() - 1):
		var tone: Color = HIDES[[0, 2, 1, 0, 3][i]]
		var sheet := func(u: float, v: float) -> Vector3:
			var low: Vector3 = (feet[i] as Vector3).lerp(feet[i + 1], u)
			var high: Vector3 = (heads[i] as Vector3).lerp(heads[i + 1], u)
			var sag := 0.17 * sin(PI * u)
			var p := low.lerp(high, v * (1.0 - sag) + 0.02)
			var out := Vector3(p.x, 0, p.z).normalized()
			return p - out * (0.03 - 0.1 * sin(PI * u) * sin(PI * v))
		_hide_sheet(st, sheet, tone, 0.06)
		for v: float in [0.1, 0.36, 0.62, 0.88]:
			var p: Vector3 = (feet[i] as Vector3).lerp(heads[i], v)
			var lace := Vector3(0.05, 0.05, 0).rotated(Vector3.UP, -float(poles[i][0]))
			var ends := [p - lace, p + lace]
			b.call("_tube", st, ends, [0.014, 0.014], ROPE, ROPE, 3)


func _hide_sheet(st: SurfaceTool, sheet: Callable, tone: Color, ragged: float) -> void:
	## A hide over the surface `sheet` (u, v 0..1): darker along the spine, pale and ragged
	## at the lower edge, blotched as cattle are.
	var nu := 9
	var nv := 8
	var rows := []
	var tones := []
	var shift: float = cold.rng.randf() * 90.0
	for j in range(nv + 1):
		var row := []
		var paint := []
		for i in range(nu + 1):
			var u := i / float(nu)
			var v := j / float(nv)
			if j == 0:
				v = ragged * absf(b.noise2.get_noise_2d(i * 7.0 + shift, 3.0)) * 3.0
			row.append(sheet.call(u, v))
			var blot: float = b.noise2.get_noise_2d(u * 9.0 + shift, v * 11.0)
			var c := tone * (1.12 - 0.35 * exp(-pow((u - 0.5) * 7.0, 2.0)))
			c *= 1.0 + 0.5 * blot
			paint.append(c * (0.72 + 0.33 * v))
		rows.append(row)
		tones.append(paint)
	st.set_smooth_group(0)
	for j in range(nv):
		for i in range(nu):
			for q: Vector2i in [
				Vector2i(i, j),
				Vector2i(i + 1, j + 1),
				Vector2i(i + 1, j),
				Vector2i(i, j),
				Vector2i(i, j + 1),
				Vector2i(i + 1, j + 1)
			]:
				st.set_color(tones[q.y][q.x])
				st.add_vertex(rows[q.y][q.x])


func _turf_bank(
	st: SurfaceTool, stones: SurfaceTool, at: Transform3D, rng: RandomNumberGenerator
) -> void:
	## Cut turf heaped in a long bow on the weather side and grown over again. Only its
	## middle stands higher than a step; the two arms run out low along the floor.
	var mids: Array[Vector3] = [
		Vector3(-2.7, 0, 0.25), Vector3(-2.1, 0, -0.1), Vector3(-1.5, 0, -0.4)
	]
	var highs: Array[float] = [0.05, 0.19, 0.25]
	for k in range(9):
		var a := lerpf(-0.95, 0.95, k / 8.0)
		mids.append(Vector3(sin(a) * 1.04, 0, -cos(a) * 1.04))
		highs.append(0.68 - 0.22 * absf(a))
	mids.append_array([Vector3(1.5, 0, -0.45), Vector3(2.1, 0, -0.25), Vector3(2.9, 0, 0.0)])
	highs.append_array([0.25, 0.2, 0.05])
	var profile := [
		[-1.0, -0.1], [-0.85, 0.55], [-0.45, 0.95], [0.0, 1.0], [0.5, 0.9], [0.9, 0.5], [1.05, -0.1]
	]
	var rows := []
	for i in range((mids.size() - 1) * 3 + 1):
		var j := mini(i / 3, mids.size() - 2)
		var t := i / 3.0 - j
		var mid := mids[j].lerp(mids[j + 1], t)
		var way := (mids[j + 1] - mids[j]).normalized()
		var across := Vector3(-way.z, 0, way.x)  # toward the fire
		var high := lerpf(highs[j], highs[j + 1], t)
		var row := []
		for q: Array in profile:
			var sway: float = b.noise2.get_noise_2d(i * 2.3 + 9.0, float(q[0]) * 9.0)
			var p := mid + across * (0.17 + 0.05 * high) * float(q[0]) * (1.0 + 0.3 * sway)
			row.append(cold.call("on_ground", at, p, high * float(q[1]) * (0.96 + 0.25 * sway)))
		rows.append(row)
	st.set_smooth_group(0)
	for i in range(rows.size() - 1):
		for k in range(profile.size() - 1):
			for q: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(1, 0),
				Vector2i(0, 0),
				Vector2i(0, 1),
				Vector2i(1, 1)
			]:
				var row := k + q.y
				var tone: Color = d.PEAT.lerp(d.SOD, rng.randf() * 0.5) * 1.1
				if row >= 1 and row <= 4:
					tone = Color(0.2, 0.17, 0.08) * rng.randf_range(0.85, 1.15)
				st.set_color(tone)
				st.add_vertex(rows[i + q.x][row])
	for k in range(330):
		var i := rng.randi_range(1, rows.size() - 2)
		var edge := rng.randi_range(1, 4)
		var root: Vector3 = (rows[i][edge] as Vector3).lerp(rows[i + 1][edge], rng.randf())
		var tip := (
			root
			+ Vector3(rng.randf_range(0.04, 0.2), rng.randf_range(0.02, 0.14), 0.1 * rng.randfn())
		)
		var low: Vector3 = cold.call("on_ground", at, tip, 0.0)
		if Vector2(tip.x, tip.z).length() > 1.2:
			tip.y = minf(tip.y, low.y + 0.28)
		var tone := Color(0.24, 0.19, 0.08).lerp(Color(0.46, 0.36, 0.17), rng.randf())
		cold.call("tuft", st, root, tip, 0.05, tone)
	for k in range(7):
		var i := rng.randi_range(4, rows.size() - 5)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		_rock(
			stones, Transform3D(turn, rows[i][0] + Vector3(0, 0.1, 0)), rng.randf_range(0.1, 0.15)
		)


func _bender(holder: Node, id: String, at: Vector2, kind: int) -> void:
	## Where they sleep, on the bank off the floor: bent rods under hides, roped down and
	## weighted with stones, a dark door toward the fire.
	var xf: Transform3D = d.call("_xf", at.x, at.y, 45.0)
	var st: SurfaceTool = cold.call("tool")
	var stones: SurfaceTool = cold.call("tool")
	var wide := 1.3 if kind == 0 else 1.05
	var deep := 1.35 if kind == 0 else 1.05
	var tall := 1.35 if kind == 0 else 1.2
	var low: float = (cold.call("on_ground", xf, Vector3(0, 0, deep * 0.8), 0.0) as Vector3).y
	low += 0.05 * kind
	var dome := func(a: float, t: float) -> Vector3:
		# a: 0 left over the ridge to 1 right; t: 0 the mouth to 1 the back.
		var hoop := PI * (1.0 - a)
		var size := sqrt(maxf(1.0 - t * t * 0.9, 0.02)) * (1.0 - 0.06 * sin(t * 9.0))
		var p := Vector3(cos(hoop) * wide * size, 0, lerpf(deep * 0.8, -deep, t))
		var up := pow(maxf(sin(hoop), 0.0), 0.7 + 0.75 * kind)
		p.y = low - 0.08 + tall * size * up - 0.5 * smoothstep(0.12, 0.0, up)
		# The hides sag and spread where they meet the ground.
		var skirt := pow(1.0 - up, 2.0)
		p.x += signf(p.x) * 0.45 * skirt * kind
		p.z += 0.12 * skirt * sin(a * 31.0 + t * 5.0) * kind
		return p
	for i in range(4):
		for k in range(2):
			var tone: Color = HIDES[(i * 3 + k * 2 + kind) % 4]
			var lap := 0.02 * (2 - k) + 0.012 * (i % 2)
			var sheet := func(u: float, v: float) -> Vector3:
				var t := minf(k * 0.5 + (1.0 - v) * 0.54, 1.0)
				var p: Vector3 = dome.call((i + u) / 4.0, t)
				return p + Vector3(p.x, maxf(p.y - low, 0.0), 0).normalized() * lap
			_hide_sheet(st, sheet, tone, 0.1)
	_bender_front(st, dome, low, kind)
	for t: float in [0.27, 0.62]:
		var rope := []
		var thin := []
		for k in range(15):
			rope.append((dome.call(k / 14.0, t) as Vector3) * Vector3(1.05, 1.06, 1.0))
			thin.append(0.024)
		b.call("_tube", st, rope, thin, ROPE, ROPE, 4)
	for k in range(13):
		var t := floorf(k * 0.5) / 6.0
		var p: Vector3 = dome.call(0.0 if k % 2 == 0 else 1.0, t)
		p = cold.call("on_ground", xf, p * Vector3(1.08, 1, 1), 0.06)
		var size: float = cold.rng.randf_range(0.16, 0.26)
		var spot := xf * p
		if float(b.lerp_field(b.sd_walk, spot.x, -spot.z)) < 0.5:
			continue  # this one would lie on the floor
		_rock(stones, Transform3D(Basis(Vector3.UP, k * 1.3), p), size, 0.5)
	if kind == 1:
		_bender_skirt(st, stones, xf, dome)
	var mesh: Mesh = b.call("_finish", st, d.call("_wood"), "mesh_%s_bender" % id)
	var node: Node3D = b.call("_prop_body", holder, "LM_%s_bender" % id, mesh, xf)
	cold.call("part", node, stones, d.call("_stone"), "%s_bender_stones" % id, "Stones")


func _bender_skirt(st: SurfaceTool, stones: SurfaceTool, xf: Transform3D, dome: Callable) -> void:
	## The loose edge of the hides on the open side: pulled out over the ground in a slack
	## apron, held with ropes to pegs and a row of stones.
	var rng: RandomNumberGenerator = cold.rng
	var apron := func(u: float, v: float) -> Vector3:
		# u round the corner from the front to the side, v from the ground up the wall.
		var top: Vector3 = dome.call(
			lerpf(0.66, 0.93, minf(u * 2.0, 1.0)), maxf(u - 0.35, 0.0) * 0.9
		)
		var out := Vector3(0.1 + 0.2 * u, 0, 0.3 * (1.0 - u) + 0.05 * sin(u * 23.0))
		var hem: Vector3 = cold.call("on_ground", xf, top + out, 0.03)
		var p := hem.lerp(top + Vector3(0.02, 0.02, 0.03), v)
		p.y -= 0.16 * sin(PI * v) * (0.7 + 0.3 * sin(u * 17.0))
		return p
	_hide_sheet(st, apron, HIDES[0] * 0.9, 0.0)
	for k in range(7):
		var hem: Vector3 = apron.call(k / 6.0, 0.0)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		_rock(
			stones, Transform3D(turn, hem + Vector3(0, 0.05, 0)), rng.randf_range(0.17, 0.25), 0.3
		)
	for u: float in [0.1, 0.5, 0.9]:
		var from: Vector3 = apron.call(u, 0.85)
		var away := Vector3(0.45 - 0.35 * u, 0, 0.5 - 0.2 * u)
		var peg: Vector3 = cold.call(
			"on_ground", xf, (apron.call(u, 0.0) as Vector3) + away * 0.5, 0.0
		)
		var head := peg + Vector3(0.05, 0.2, 0)
		b.call("_tube", st, [from, head], [0.018, 0.018], ROPE, ROPE, 4)
		b.call(
			"_tube",
			st,
			[peg - Vector3(0.03, 0.1, 0), head],
			[0.035, 0.03],
			d.ASH_WOOD,
			d.ASH_WOOD,
			5
		)


func _bender_front(st: SurfaceTool, dome: Callable, low: float, kind: int) -> void:
	## The front closed with two hides that part over a dark door, and the first rod.
	var back := Vector3(0, 0, 0.12)
	st.set_smooth_group(-1)
	st.set_color(Color(0.012, 0.01, 0.01))
	var heart := (dome.call(0.5, 0.0) as Vector3) * Vector3(1, 0, 1) + Vector3(0, low - 0.4, 0)
	for k in range(14):
		var p0: Vector3 = dome.call(k / 14.0, 0.0)
		var p1: Vector3 = dome.call((k + 1) / 14.0, 0.0)
		for v: Vector3 in [heart, p0, p1]:
			st.add_vertex(v - back)
	for s in [0.0, 1.0]:
		var flap := func(u: float, v: float) -> Vector3:
			# u from the rod inward to the door's edge, v from the ground up to the ridge.
			var rim: Vector3 = dome.call(absf(s - 0.5 * v), 0.0)
			var door := Vector3(lerpf(0.3, 0.02, v) * (2.0 * s - 1.0), rim.y, rim.z + 0.04)
			door.y = lerpf(low - 0.35, rim.y, v)
			return rim.lerp(door, u) + Vector3(0, 0, 0.05 * sin(u * 8.0))
		_hide_sheet(st, flap, HIDES[(int(s) * 2 + kind) % 4] * 0.85, 0.0)
	var hoop := []
	var thick := []
	for k in range(15):
		hoop.append((dome.call(k / 14.0, 0.0) as Vector3) * Vector3(1.03, 1.03, 1.0))
		thick.append(0.045)
	b.call("_tube", st, hoop, thick, d.ASH_WOOD, d.ASH_WOOD, 6)


# --- the turf cutting ---------------------------------------------------------


func _slide_car(holder: Node, id: String, x: float, y: float) -> void:
	## A cart with no wheels, as the pony left it: the heavy runners flat in the mud at the
	## end of the two ruts they cut, the shafts propped on one trestle. One creel stands on
	## it; the other lies where it fell, its turf run out of the mouth.
	var rng: RandomNumberGenerator = _seed(id)
	var at: Transform3D = d.call("_xf", x, y, 58.0)
	var st: SurfaceTool = cold.call("tool")
	var wood: Color = d.ASH_WOOD * 0.95
	for side: float in [-0.5, 0.5]:
		var runner := [
			Vector3(-1.6, 0.05, side * 1.06),
			Vector3(-0.75, 0.07, side),
			Vector3(-0.3, 0.16, side * 0.98),
			Vector3(0.5, 0.4, side * 0.9),
			Vector3(1.6, 0.74, side * 0.74)
		]
		b.call("_tube", st, runner, [0.1, 0.1, 0.085, 0.065, 0.045], wood * 0.8, wood * 1.25, 8)
		var leg := [Vector3(1.1, -0.06, side * 1.25), Vector3(1.02, 0.7, side * 0.72)]
		b.call("_tube", st, leg, [0.055, 0.045], d.DARK_WOOD * 1.3, d.DARK_WOOD * 1.3, 6)
		_rut(st, at, side * 1.06, rng)
	var bar := [Vector3(1.03, 0.5, -0.56), Vector3(1.03, 0.52, 0.56)]
	b.call("_tube", st, bar, [0.05, 0.045], d.DARK_WOOD * 1.3, d.DARK_WOOD * 1.3, 6)
	for q: Array in [
		[-1.25, 0.17, 0.05, 1.3],
		[-0.85, 0.24, -0.06, 1.18],
		[-0.42, 0.2, 0.03, 1.36],
		[-0.02, 0.26, -0.1, 1.2],
		[0.42, 0.16, 0.08, 1.24]
	]:
		var u: float = q[0]
		var h := 0.17 + 0.3 * maxf(u + 0.6, 0.0)
		var turn := Basis(Vector3.BACK, 0.05 if u < -0.6 else 0.26) * Basis(Vector3.UP, q[2])
		var tone: Color = d.ASH_WOOD.lerp(d.DARK_WOOD, rng.randf_range(0.35, 0.8))
		var size := Vector3(q[1], 0.05, q[3])
		d.call("_box", st, Transform3D(turn, Vector3(u, h, 0.03)), size, tone)
	var seat := Basis(Vector3.BACK, 0.1).scaled(Vector3.ONE * 1.25)
	cold.call("creel", st, Transform3D(seat, Vector3(-0.68, 0.2, 0)), 7)
	# Lying on its side, its mouth to the right and toward the camera.
	var turned := Basis(Vector3.UP, -0.55)
	var base := Vector3(-0.1, 0.4, 1.0)
	var flung := (turned * Basis(Vector3.BACK, -1.5)).scaled(Vector3.ONE * 1.25)
	cold.call("creel", st, Transform3D(flung, base), 0)
	var out := turned * Vector3.RIGHT
	var beside := turned * Vector3.BACK
	for k in range(26):
		var t := pow(rng.randf(), 1.4)
		var p := base + out * (0.66 + 1.15 * t) + beside * rng.randfn() * (0.1 + 0.22 * t)
		var lift := 0.06 + 0.17 * rng.randf() * (1.0 - t)
		cold.call("sod", st, cold.call("on_ground", at, p, lift), rng.randf() * TAU, 0.05)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		b.call("_finish", st, d.call("_wood"), "mesh_%s" % id),
		at,
		b.call("_cyl", 1.0, 1.0),
		Transform3D(Basis(), Vector3(0, 0.5, 0))
	)


func _rut(st: SurfaceTool, at: Transform3D, z: float, rng: RandomNumberGenerator) -> void:
	## The track a runner dragged through the mud, wet in the bottom, with a pushed-up lip.
	var rows := []
	for i in range(15):
		var t := i / 14.0
		var sway := 0.22 * t * t + 0.03 * sin(i * 1.9)
		var wide := (0.13 + 0.03 * rng.randf()) * (1.0 - 0.85 * t * t)
		var row := []
		for q: Array in [
			[-1.9, 0.005], [-1.1, 0.055], [-0.9, 0.02], [0.9, 0.02], [1.1, 0.055], [1.9, 0.005]
		]:
			var p := Vector3(-1.3 - 2.7 * t, 0, z + sway + wide * float(q[0]))
			row.append(cold.call("on_ground", at, p, float(q[1]) + 0.01))
		rows.append(row)
	st.set_smooth_group(-1)
	for i in range(14):
		for k in range(5):
			var tone: Color = d.PEAT * 0.55 if k == 2 else d.MUD * (1.25 if k % 2 else 1.0)
			st.set_color(tone)
			cold.call("quad_up", st, rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k])


func _turf_clamp(holder: Node, id: String, x: float, y: float) -> void:
	## The season's turf built up for the winter: courses of sods with a batter and rounded
	## ends, a hump of rushes over them roped down with stones.
	var rng: RandomNumberGenerator = _seed(id)
	var at: Transform3D = d.call("_xf", x, y, 70.0)
	var st: SurfaceTool = cold.call("tool")
	var ring := func(a: float, out: float) -> Vector3:
		# A long oval, square in the shoulders.
		var p := Vector2(cos(a), sin(a))
		var q := Vector2(signf(p.x) * pow(absf(p.x), 0.5), signf(p.y) * pow(absf(p.y), 0.5))
		return Vector3(q.x * (1.5 + out), 0, q.y * (0.72 + out))
	for row in range(7):
		var batter := -0.035 * row
		var a := rng.randf() * 0.2
		while a < TAU:
			var p: Vector3 = ring.call(a, batter)
			var next: Vector3 = ring.call(a + 0.02, batter)
			var along := (next - p).normalized()
			a += 0.02 * 0.3 / maxf(next.distance_to(p), 0.001)
			var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP)).orthonormalized()
			turn = turn * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
			p += Vector3(
				rng.randf_range(-0.03, 0.03), 0.06 + row * 0.155, rng.randf_range(-0.03, 0.03)
			)
			var tone: Color = d.SOD.lerp(d.PEAT, rng.randf()) * rng.randf_range(1.3, 3.0)
			d.call("_box", st, Transform3D(turn, p), Vector3(0.28, 0.145, 0.34), tone)
	_clamp_roof(st, rng)
	for k in range(14):
		var p := Vector3(-0.9 + rng.randfn() * 0.35, 0, 1.15 + rng.randfn() * 0.16)
		cold.call("sod", st, cold.call("on_ground", at, p, 0.07), rng.randf() * TAU, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.1, 1.5)
	b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		b.call("_finish", st, d.call("_wood"), "mesh_%s" % id),
		at,
		box,
		Transform3D(Basis(), Vector3(0, 0.55, 0))
	)


func _clamp_roof(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var skin := func(u: float, a: float) -> Vector3:
		# u along the ridge -1..1, a over it from the near eave (0) to the far one (PI).
		var end := pow(maxf(1.0 - pow(absf(u), 4.0), 0.0), 0.5)
		var droop: float = 0.05 * b.noise2.get_noise_2d(u * 20.0, a * 6.0)
		return Vector3(u * 1.62, 1.0 + (0.56 * sin(a) + droop) * end, cos(a) * (0.32 + 0.44 * end))
	var thatch := func(p: Vector3, _n: Vector3) -> Color:
		var drift: float = b.noise2.get_noise_2d(p.x * 6.0, p.z * 9.0)
		var tone := Color(0.3, 0.23, 0.13).lerp(Color(0.5, 0.4, 0.22), drift + 0.5)
		return tone.lerp(d.SNOW * 0.85, smoothstep(0.1, 0.16, drift * 0.8 + (p.y - 1.47) * 1.6))
	var nu := 26
	var nv := 14
	st.set_smooth_group(0)
	for i in range(nu):
		for j in range(nv):
			var q := []
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				q.append(skin.call((i + o.x) * 2.0 / nu - 1.0, PI * (j + o.y) / nv))
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(thatch.call(q[k], Vector3.UP))
				st.add_vertex(q[k])
	for k in range(420):
		var u := rng.randf_range(-0.97, 0.97)
		var a := rng.randf_range(0.0, 1.5) if k % 3 else rng.randf_range(0.0, 0.25)
		var root: Vector3 = skin.call(u, a)
		var tip: Vector3 = skin.call(u + rng.randfn() * 0.02, maxf(a - 0.3, 0.0))
		tip += Vector3(0, -0.1 if a < 0.3 else 0.02, 0.05)
		var tone := Color(0.34, 0.26, 0.14).lerp(Color(0.62, 0.5, 0.29), rng.randf())
		if (thatch.call(root, Vector3.UP) as Color).b < 0.4:
			cold.call("tuft", st, root, tip, 0.05, tone)
	for u: float in [-0.7, -0.24, 0.24, 0.7]:
		var rope := []
		var thin := []
		for k in range(11):
			rope.append((skin.call(u, PI * k / 10.0) as Vector3) * Vector3(1, 1.02, 1.05))
			thin.append(0.026)
		var drop: Vector3 = rope[0]
		rope.push_front(drop - Vector3(0, 0.22, -0.02))
		thin.append(0.026)
		b.call("_tube", st, rope, thin, ROPE, ROPE, 4)
		b.call("_blob", st, rope[0], Vector3(0.12, 0.1, 0.1), d.GRANITE, 0.3, 0)
