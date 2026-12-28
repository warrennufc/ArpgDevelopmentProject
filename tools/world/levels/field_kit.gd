extends RefCounted
## What grows and stands in the fields outside a walled town (World & Levels tool, not
## shipped): winter sward, moor-grass tussocks, rushes, dead bracken, hogweed stalks, ivy
## and brambles as real blades and leaves; wind-bent hawthorns and pollard willows as
## branching trees; drystone walls and a ditch's stone lining laid one stone at a time.
##
## Blades use turf_blade.gdshader: every one takes the light the ground under it does and
## leans in the wind, by its vertex alpha. Trees use the builder's bark material, which
## opens before the hero. Stones go into the caller's SurfaceTool, for city_stone.gdshader
## (alpha 0.25: the bare face of one block).
##
## References: the consumption walls and hawthorn hedges of Co. Kildare and Kilkenny;
## pollard willows on town ditches in 16th-century plans; the Rathsolas approach concept
## pack (long bleached grass and rust bracken under a grey wall). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const TURF_BLADE := preload("res://assets/shaders/world/turf_blade.gdshader")

const FIELDSTONE := Color(0.36, 0.34, 0.3, 0.25)
const LICHEN := Color(0.42, 0.41, 0.32, 0.25)
const BARK := Color(0.085, 0.07, 0.062)
const BARK_PALE := Color(0.175, 0.155, 0.14)
## The way the wind has bent everything that grew here: off the plain, to the north-east.
const WIND := Vector3(0.75, 0.0, -0.45)

var b: Object  # the zone builder
var rng := RandomNumberGenerator.new()
var _blade_mat: Material


func _init(builder: Object, first_seed: int) -> void:
	b = builder
	rng.seed = first_seed


# --- grasses ------------------------------------------------------------------


func _blades_material() -> Material:
	if _blade_mat == null:
		var m := ShaderMaterial.new()
		m.shader = TURF_BLADE
		_blade_mat = b.save_res(m, "turf_blade_material")
	return _blade_mat


func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _keep(st: SurfaceTool, mesh_name: String) -> Mesh:
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, _blades_material())
	return b.save_res(mesh, "mesh_%s" % mesh_name)


## One pointed blade from `foot`, bending over toward `lean`. `parts` 2 makes it curve.
func _blade(
	st: SurfaceTool, foot: Vector3, lean: Vector3, tall: float, w: float, col: Color, parts := 1
) -> void:
	var side := Vector3(-lean.z, 0.0, lean.x)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	# Broad side half toward the camera, or a third of them would be drawn edge-on.
	side = (side.normalized() + Vector3(0.7, 0.0, -0.7) * 0.8).normalized() * w
	var tip := foot + lean + Vector3.UP * tall
	var mid := foot + lean * 0.3 + Vector3.UP * tall * 0.62
	var normal := (Vector3.UP + lean * 0.25).normalized()
	var root := Color(col.r * 0.42, col.g * 0.42, col.b * 0.42, 0.0)
	var waist := Color(col.r * 0.85, col.g * 0.85, col.b * 0.85, 0.35)
	var end := Color(col.r * 1.18, col.g * 1.18, col.b * 1.12, 1.0)
	var corners: Array
	if parts == 1:
		corners = [[foot - side, root], [foot + side, root], [tip, end]]
	else:
		corners = [
			[foot - side, root],
			[foot + side, root],
			[mid + side * 0.8, waist],
			[foot - side, root],
			[mid + side * 0.8, waist],
			[mid - side * 0.8, waist],
			[mid - side * 0.8, waist],
			[mid + side * 0.8, waist],
			[tip, end],
		]
	for c: Array in corners:
		st.set_normal(normal)
		st.set_color(c[1])
		st.add_vertex(c[0])


## A round patch of blades: `spread` metres across its foot, `splay` how far they fall out.
func grass(
	mesh_name: String,
	cols: Array[Color],
	count: int,
	tall: Vector2,
	spread: float,
	splay: float,
	width := 0.018
) -> Mesh:
	var st := _start()
	for k in range(count):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread
		var foot := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var h := rng.randf_range(tall.x, tall.y)
		var lean := Vector3(cos(a), 0.0, sin(a)) * splay * rng.randf_range(0.3, 1.0) * h
		lean += WIND * h * rng.randf_range(0.1, 0.4)
		var col := cols[rng.randi() % cols.size()] * rng.randf_range(0.8, 1.2)
		_blade(st, foot, lean, h, width * rng.randf_range(0.7, 1.4), col, 2 if h > 0.45 else 1)
	return _keep(st, mesh_name)


## Dead bracken: rust fronds that have arched over and begun to lie down.
func bracken(mesh_name: String, cols: Array[Color], fronds: int, tall: float) -> Mesh:
	var st := _start()
	for k in range(fronds):
		var a := TAU * k / fronds + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var length := tall * rng.randf_range(0.9, 1.5)
		var high := tall * rng.randf_range(0.45, 0.95)
		var col := cols[rng.randi() % cols.size()] * rng.randf_range(0.75, 1.2)
		var at := func(t: float) -> Vector3:
			return out * length * t + Vector3.UP * high * sin(minf(t * 1.25, 1.12) * PI * 0.72)
		var steps := 8
		for i in range(1, steps + 1):
			var t := float(i) / steps
			var p: Vector3 = at.call(t)
			var half := length * 0.34 * sin(clampf(1.12 - t, 0.0, 1.0) * PI * 0.62) + 0.02
			for s: float in [-1.0, 1.0]:
				var tip := p + side * s * half + out * half * 0.35 - Vector3.UP * half * 0.35
				_leaf(st, p, tip, out * length * 0.055, col, t)
		_blade(st, Vector3.ZERO, at.call(0.35) * Vector3(1, 0, 1), high * 0.8, 0.012, col * 0.6)
	return _keep(st, mesh_name)


## A leaflet from its stalk to its tip, `broad` wide where it joins.
func _leaf(
	st: SurfaceTool, from: Vector3, tip: Vector3, broad: Vector3, col: Color, sway: float
) -> void:
	var normal := (Vector3.UP + (tip - from) * 0.5).normalized()
	var shade := rng.randf_range(0.8, 1.15)
	for c: Array in [[from - broad, 0.7], [from + broad, 0.8], [tip, 1.15]]:
		st.set_normal(normal)
		var g: float = shade * float(c[1])
		st.set_color(Color(col.r * g, col.g * g, col.b * g, sway * 0.5))
		st.add_vertex(c[0])


## Hogweed and dock gone to seed: bare stalks with a flat head of rays.
func seed_stalks(mesh_name: String, col: Color, stalks: int, tall: float) -> Mesh:
	var st := _start()
	for k in range(stalks):
		var foot := Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
		var h := tall * rng.randf_range(0.6, 1.1)
		var lean := WIND * h * rng.randf_range(0.05, 0.3)
		var c := col * rng.randf_range(0.8, 1.25)
		_blade(st, foot, lean, h, 0.014, c, 2)
		var head := foot + lean + Vector3.UP * h * 0.97
		for i in range(9):
			var a := TAU * i / 9.0
			var ray := Vector3(cos(a), rng.randf_range(0.25, 0.5), sin(a)) * h * 0.14
			_leaf(st, head, head + ray, Vector3(-ray.z, 0, ray.x) * 0.1, c, 1.0)
			_leaf(st, head + ray, head + ray * 1.25, Vector3(-ray.z, 0, ray.x) * 0.25, c * 1.3, 1.0)
	return _keep(st, mesh_name)


## Bramble: arching canes that root again where they touch, a few winter leaves left.
func bramble(mesh_name: String, col: Color, canes: int, reach: float) -> Mesh:
	var st := _start()
	var rust := Color(0.27, 0.13, 0.08)
	for k in range(canes):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		var foot := out * rng.randf_range(0.0, 0.5)
		var length := reach * rng.randf_range(0.6, 1.2)
		var high := reach * rng.randf_range(0.35, 0.75)
		var last := foot
		for i in range(1, 7):
			var t := i / 6.0
			var p := foot + out * length * t + Vector3.UP * high * sin(t * PI * 0.92)
			var c := Color(col.r, col.g, col.b, 0.1)
			var w := Vector3.UP.cross(p - last).normalized() * 0.013
			for v: Vector3 in [last - w, last + w, p]:
				st.set_normal(Vector3.UP)
				st.set_color(c)
				st.add_vertex(v)
			for j in range(2):
				var spread := Vector3(
					rng.randf_range(-0.15, 0.15),
					rng.randf_range(-0.04, 0.1),
					rng.randf_range(-0.15, 0.15)
				)
				var leaf := rust.lerp(Color(0.13, 0.14, 0.075), rng.randf())
				_leaf(st, p, p + spread, Vector3(-spread.z, 0, spread.x) * 0.4, leaf, 0.3)
			last = p
	return _keep(st, mesh_name)


## Ivy on a wall whose face is local +Z: it climbs from the foot in a few fingers.
func ivy(mesh_name: String, wide: float, high: float, leaves: int) -> Mesh:
	var st := _start()
	var dark := Color(0.075, 0.095, 0.055)
	var worn := Color(0.17, 0.15, 0.085)
	var fingers := []
	for k in range(5):
		fingers.append([lerpf(-wide, wide, k / 4.0) * 0.5, high * rng.randf_range(0.45, 1.0)])
	for k in range(leaves):
		var f: Array = fingers[rng.randi() % 5]
		var t := pow(rng.randf(), 1.4)
		var x := float(f[0]) * (1.0 - 0.2 * t) + rng.randfn(0.0, wide * 0.13) * (1.1 - t * 0.8)
		var p := Vector3(x, float(f[1]) * t, rng.randf_range(0.02, 0.12))
		var hang := Vector3(rng.randf_range(-0.7, 0.7), -1.0, 0.35).normalized()
		var size := rng.randf_range(0.09, 0.17)
		var broad := Vector3(-hang.y, hang.x, 0.0) * size * 0.55
		var shade := rng.randf_range(0.7, 1.4)
		var c := dark.lerp(worn, pow(rng.randf(), 3.0)) * shade
		for v: Array in [[-broad, 0.8], [broad, 0.9], [hang * size, 1.2]]:
			st.set_normal(Vector3(0.1, 0.55, 0.83).normalized())
			st.set_color(Color(c.r * v[1], c.g * v[1], c.b * v[1], 0.05))
			st.add_vertex(p + v[0])
	return _keep(st, mesh_name)


# --- trees --------------------------------------------------------------------


func _bark() -> Material:
	return b.call("bark_mat", "snag_bark", 0.8)


## A hawthorn the wind has combed all one way: a short twisted trunk, crooked limbs and a
## flat, dense crown of twigs.
func thorn(mesh_name: String, tall: float) -> Mesh:
	var st := _start()
	var fork := Vector3(0.1, tall * 0.34, 0.05) + WIND * tall * 0.08
	var knee := fork * Vector3(-0.6, 0.55, 1.4)
	b.call("_tube", st, [Vector3.ZERO, knee, fork], [0.2, 0.15, 0.13], BARK, BARK_PALE, 6)
	for i in range(5):  # roots that clutch the bank
		var a := TAU * i / 5.0 + rng.randf()
		var toe := Vector3(cos(a), -0.12, sin(a)) * rng.randf_range(0.35, 0.6)
		b.call("_tube", st, [knee * 0.35, toe], [0.11, 0.02], BARK, BARK, 4)
	for i in range(6):
		var a := TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0.0, sin(a)) * 0.6 + WIND * 0.75
		var end := fork + out * tall * 0.42 + Vector3.UP * tall * rng.randf_range(0.28, 0.5)
		_branch(st, fork, end, 0.085, 2, tall)
	return b.call("_finish", st, _bark(), "mesh_%s" % mesh_name)


func _branch(
	st: SurfaceTool, from: Vector3, to: Vector3, thick: float, depth: int, tall: float
) -> void:
	var crook := from.lerp(to, 0.5) + _any_way() * from.distance_to(to) * 0.16
	var tip_r := thick * 0.45
	var tone := BARK.lerp(BARK_PALE, 0.35 * depth)
	b.call(
		"_tube", st, [from, crook, to], [thick, thick * 0.75, tip_r], tone, BARK, 4 if depth else 3
	)
	if depth == 0:
		return
	var n := 4 if depth == 2 else 5
	for i in range(n):
		var t := lerpf(0.35, 1.0, float(i) / (n - 1))
		var s := from.lerp(crook, t * 2.0) if t < 0.5 else crook.lerp(to, t * 2.0 - 1.0)
		var way := (to - from).normalized() * 0.5 + _any_way() * 0.8 + WIND * 0.55
		way.y = absf(way.y) * 0.55 + 0.12
		var length := tall * (0.2 if depth == 2 else 0.115) * rng.randf_range(0.7, 1.25)
		_branch(st, s, s + way.normalized() * length, maxf(tip_r * 0.75, 0.012), depth - 1, tall)


func _any_way() -> Vector3:
	return Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))


## A willow cut back to its head every few winters: a fat hollow bole, knuckles, and a
## mop of straight wands.
func pollard(mesh_name: String, tall: float) -> Mesh:
	var st := _start()
	var lean := Vector3(0.18, 0.0, 0.1) * tall * 0.3
	var bole := []
	var radii := [0.52, 0.4, 0.34, 0.37, 0.48, 0.34]
	for i in range(6):
		var t := i / 5.0
		bole.append(
			lean * t * t + Vector3(sin(i * 1.7) * 0.05, t * tall * 0.52, cos(i * 2.1) * 0.05)
		)
	b.call("_tube", st, bole, radii, BARK, BARK_PALE, 9)
	var head: Vector3 = bole[5]
	for i in range(8):
		var a := TAU * i / 8.0
		var knob := head + Vector3(cos(a) * 0.36, rng.randf_range(-0.2, 0.05), sin(a) * 0.36)
		b.call(
			"_tube",
			st,
			[head - Vector3.UP * 0.25, knob, knob * 1.02],
			[0.2, 0.15, 0.03],
			BARK_PALE,
			BARK,
			5
		)
		for j in range(4):
			var out := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.15, 0.6) + _any_way() * 0.12
			var end := knob + out * tall * 0.36 + Vector3.UP * tall * rng.randf_range(0.28, 0.48)
			end += WIND * tall * 0.08
			var mid := knob.lerp(end, 0.45) + out * 0.18
			var wand := Color(0.27, 0.19, 0.1).lerp(BARK, rng.randf() * 0.6)
			b.call("_tube", st, [knob, mid, end], [0.032, 0.022, 0.006], BARK, wand, 3)
	return b.call("_finish", st, _bark(), "mesh_%s" % mesh_name)


# --- stone --------------------------------------------------------------------


## In courses: most stones fill theirs, a few stand up into the next one.
func _stone_height() -> float:
	return rng.randf_range(1.6, 1.95) if rng.randf() < 0.14 else rng.randf_range(0.86, 1.1)


func _stone_tone(low: float) -> Color:
	var c := FIELDSTONE.lerp(LICHEN, pow(rng.randf(), 2.5)) * rng.randf_range(0.72, 1.2)
	c = c.lerp(Color(0.2, 0.2, 0.14), low * 0.45)
	c.a = 0.25
	return c


## A drystone wall along plan points, one stone at a time, with a coping of stones set on
## edge. `stands` (a plan point) says how high it may stand there: under a third of
## `high`, only its spill of stones is left.
func dry_wall(d: Object, line: Array, high: float, stands: Callable) -> void:
	var ends := [
		Vector2(line[0][0], line[0][1]),
		Vector2(line[line.size() - 1][0], line[line.size() - 1][1]),
	]
	# It runs down to its footing over its last metres instead of ending like a cut loaf.
	var left := func(p: Vector2) -> float:
		var to_end := minf(p.distance_to(ends[0]), p.distance_to(ends[1]))
		return float(stands.call(p)) * smoothstep(-0.8, 2.6, to_end)
	for k in range(line.size() - 1):
		var a := Vector2(line[k][0], line[k][1])
		var z := Vector2(line[k + 1][0], line[k + 1][1])
		var length := a.distance_to(z)
		var dir := (z - a) / length
		var side := Vector2(-dir.y, dir.x)
		var courses := maxi(2, roundi(high / 0.25))
		var rise := high / courses
		for c in range(courses + 1):
			var x := rng.randf_range(0.0, 0.3)
			while x < length:
				var coping := c == courses
				var w := rng.randf_range(0.12, 0.22) if coping else rng.randf_range(0.2, 0.75)
				var p := a + dir * (x + w * 0.5)
				x += w + 0.015
				var up: float = left.call(p)
				if up < high * 0.33 or c * rise > up - rise * 0.5 or (coping and rng.randf() < 0.3):
					continue
				var thick := lerpf(0.62, 0.42, float(c) / courses)
				var h := rng.randf_range(0.13, 0.36) if coping else rise * _stone_height()
				p += side * rng.randf_range(-0.035, 0.035)
				var g: float = d.call("ground", p.x, p.y)
				var yaw := atan2(dir.y, dir.x) + rng.randf_range(-0.07, 0.07)
				var lie := Basis(Vector3.UP, yaw)
				lie = lie * Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5) if coping else 0.0)
				lie = lie * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
				var at := Transform3D(lie, Vector3(p.x, g + c * rise - 0.08, -p.y))
				var st: SurfaceTool = d.call("st_at", "stone", p)
				var size := Vector3(w, h, thick * rng.randf_range(0.92, 1.08))
				KIT.box(st, at, Vector3(0, h * 0.5, 0), size, _stone_tone(1.0 - float(c) / courses))
		_spill(d, a, dir, side, length, high, left)


func _spill(
	d: Object, a: Vector2, dir: Vector2, side: Vector2, length: float, high: float, stands: Callable
) -> void:
	for k in range(int(length * 2.2)):
		var p := a + dir * rng.randf() * length
		var lost := 1.0 - clampf(float(stands.call(p)) / high, 0.0, 1.0)
		if rng.randf() > lost + 0.05:
			continue
		p += side * rng.randfn(0.0, 0.55)
		var r := rng.randf_range(0.12, 0.27)
		var g: float = d.call("ground", p.x, p.y)
		var st: SurfaceTool = d.call("st_at", "stone", p)
		var tone := _stone_tone(0.4)
		tone.a = 1.0  # rubble() gives each block its own bare face
		KIT.rubble(st, Vector3(p.x, g + r * 0.25, -p.y), Vector3(r, r * 0.6, r * 0.8), tone, rng)


## The stone lining of a wet ditch along plan points, given with the bank on the line's left:
## level courses standing in the water under a broad coping bedded in the bank. Where the
## bank has pushed it in, the coping is gone and its stones lie at the foot.
func lining(d: Object, line: Array, top_over: float, deep: float) -> void:
	for k in range(line.size() - 1):
		var a: Vector2 = line[k]
		var z: Vector2 = line[k + 1]
		var length := a.distance_to(z)
		var dir := (z - a) / length
		var bank := Vector2(-dir.y, dir.x)
		var yaw := atan2(dir.y, dir.x)
		var x := 0.0
		while x < length:
			var w := minf(rng.randf_range(0.5, 0.95), length - x + 0.12)
			var p := a + dir * (x + w * 0.5)
			x += w - 0.02
			var lost := float(b.noise2.get_noise_2d(p.x * 1.4 + 90.0, p.y * 1.4)) > 0.42
			var behind := p + bank * 1.3
			var top: float = float(d.call("ground", behind.x, behind.y)) + top_over
			top += rng.randf_range(-0.05, 0.05) - (0.34 if lost else 0.0)
			var st: SurfaceTool = d.call("st_at", "stone", p)
			var h := 0.34
			var level := top
			while level > top - deep:
				var lie := Basis(Vector3.UP, yaw + rng.randf_range(-0.02, 0.02))
				var at := Transform3D(lie, Vector3(p.x, level - h, -p.y))
				# The coping reaches back into the bank, the courses under it less.
				var back := rng.randf_range(0.5, 0.72) if level == top else 0.55
				KIT.box(
					st,
					at,
					Vector3(0, h * 0.5, 0.2 - back * 0.5),
					Vector3(w, h, back),
					_stone_tone(0.5)
				)
				level -= h
			if lost:
				var fell := p - bank * rng.randf_range(0.4, 1.1)
				var g: float = d.call("ground", fell.x, fell.y)
				var r := rng.randf_range(0.25, 0.42)
				var tone := _stone_tone(0.4)
				tone.a = 1.0
				KIT.rubble(
					st, Vector3(fell.x, g + 0.45, -fell.y), Vector3(r, r * 0.7, r), tone, rng
				)


## Kerbstones along a causeway's edge: long blocks on their beds, a few gone or pushed out.
func kerb(d: Object, line: Array) -> void:
	for k in range(line.size() - 1):
		var a := Vector2(line[k][0], line[k][1])
		var z := Vector2(line[k + 1][0], line[k + 1][1])
		var length := a.distance_to(z)
		var dir := (z - a) / length
		var x := 0.0
		while x < length:
			var w := rng.randf_range(0.6, 1.15)
			var p := a + dir * (x + w * 0.5)
			x += w + 0.03
			if rng.randf() < 0.13:
				continue
			var pushed := rng.randf() < 0.2
			p += Vector2(-dir.y, dir.x) * (rng.randfn(0.0, 0.1) if pushed else 0.0)
			var turn := (
				atan2(dir.y, dir.x) + rng.randf_range(-0.03, 0.03) * (6.0 if pushed else 1.0)
			)
			var lie := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.12 if pushed else 0.0)
			var at := Transform3D(lie, Vector3(p.x, d.call("ground", p.x, p.y), -p.y))
			var h := rng.randf_range(0.26, 0.34)
			var st: SurfaceTool = d.call("st_at", "stone", p)
			KIT.box(st, at, Vector3(0, h * 0.5 - 0.06, 0), Vector3(w, h, 0.36), _stone_tone(0.3))
