extends RefCounted
## Doirewood: the charcoal burners' hollow and the Kern's fire (World & Levels tool, not
## shipped). Everything it places is listed under "burners_camp" in the layout; the
## clamp and the fire themselves are landmarks, so oakwood_landmarks.gd asks for those.
##
## References: charcoal clamps and pitsteads of the Forest of Dean and the Wicklow oakwoods
## (billets stood on end round a pole, sealed with turf, vented by a ring of holes, watched
## from a cone hut of poles and sods); Derricke's woodcuts of Irish kern in the field
## for the life round their fire (hides for shelter, meat on a spit). Original work.

const TURF := {
	"dark_color": Color(0.14, 0.115, 0.09),
	"light_color": Color(0.38, 0.315, 0.24),
	"moss_dark": Color(0.11, 0.13, 0.065),
	"moss_light": Color(0.27, 0.29, 0.15),
	"grain": Vector2(7.0, 6.0),
	"moss_on_top": 0.35,
}
## Turf the heat has dried, cracked and turned to brick.
const BAKED := {
	"dark_color": Color(0.25, 0.175, 0.125),
	"light_color": Color(0.36, 0.26, 0.185),
	"grain": Vector2(11.0, 9.0),
}
const CORDWOOD := {
	"dark_color": Color(0.29, 0.2, 0.135),
	"light_color": Color(0.62, 0.475, 0.33),
	"grain": Vector2(24.0, 1.6),
}
## The burning clamp's coat: wet earth beaten smooth, one dark value.
const BEATEN := {
	"dark_color": Color(0.245, 0.195, 0.15),
	"light_color": Color(0.31, 0.25, 0.195),
	"moss_dark": Color(0.215, 0.24, 0.125),
	"moss_light": Color(0.29, 0.315, 0.17),
	"grain": Vector2(2.6, 2.4),
	"moss_on_top": 0.0,
}
const OLD_POLE := {
	"dark_color": Color(0.27, 0.225, 0.18),
	"light_color": Color(0.55, 0.47, 0.375),
	"grain": Vector2(22.0, 1.4),
}
const CHARRED := {
	"dark_color": Color(0.015, 0.014, 0.015),
	"light_color": Color(0.1, 0.09, 0.09),
	"grain": Vector2(14.0, 9.0),
	"roughness": 0.75,
}
## The dome of the burning clamp, and the way its side burst open (round from the east,
## toward the south): where its light and smoke already come out.
const CLAMP_R := 2.35
const CLAMP_TALL := 2.4
const BURST := 1.05

var b: Object
var wood: RefCounted
var kit: RefCounted
var place: Dictionary
var rng := RandomNumberGenerator.new()
## The layout's own colours: "tones" by name, and the skins of the camp.
var tones := {}
var hides: Array[Color] = []
## The world point the meshes being made are measured from.
var origin := Vector3.ZERO


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	wood = dresser
	kit = dresser.kit
	place = b.z["burners_camp"]
	for key: String in place["tones"]:
		tones[key] = Color(place["tones"][key])
	for skin: String in place["skins"]:
		hides.append(Color(skin))


func build(holder: Node) -> void:
	_burners(holder)
	_kern(holder)


# --- helpers ----------------------------------------------------------------


func _start(x: float, y: float, seed_i: int) -> void:
	origin = b.w3(x, y, b.h_at(x, y))
	rng.seed = seed_i
	kit.rng.seed = seed_i


func _at(x: float, y: float, up := 0.0) -> Vector3:
	## A plan point on the ground, as the mesh being made sees it.
	return b.w3(x, y, float(b.h_at(x, y)) + up) - origin


func _stand(spot: Array, up := 0.0) -> Transform3D:
	## [x, y, yaw]: a place on the ground, its x axis turned yaw from east toward north.
	return Transform3D(Basis(Vector3.UP, spot[2]), _at(spot[0], spot[1], up))


func _grounded(xf: Transform3D, p: Vector3) -> Vector3:
	## A point of a piece that follows the slope: p.y is measured from the ground under it.
	var q := xf * Vector3(p.x, 0.0, p.z) + origin
	return Vector3(q.x, float(b.h_at(q.x, -q.z)) + p.y, q.z) - origin


func _place(holder: Node, name: String, parts: Array, shadow := true, lit := true) -> void:
	## lit: whether the camp fire throws its shade too; leaving it out saves two drawings.
	var mi := MeshInstance3D.new()
	mi.mesh = kit.save(parts, name.to_snake_case())
	mi.position = origin
	if not lit:
		mi.layers = wood.FOLIAGE_LAYER
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, name)


func _shake(size: float) -> Vector3:
	return Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * size


func _goods() -> Material:
	## Hides, sacking, iron, all in their own plain colours.
	var m := b.mat("camp_goods", Color.WHITE, 0.95) as StandardMaterial3D
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _tri(st: SurfaceTool, p: Array, out: Vector3, tone: Variant, solid := true) -> void:
	## One triangle seen from the side `out` points to. tone: a colour, or one a corner.
	## solid: for the wood shader, which also wants metres in UV; else plain cloth.
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	if n.length() < 1e-8:
		return
	n = n.normalized()
	var order := [0, 1, 2]
	if n.dot(out) < 0.0:
		n = -n
		order = [0, 2, 1]
	var flat := n.abs()
	for i: int in order:
		var v: Vector3 = p[i]
		st.set_color(tone[i] if tone is Array else tone)
		if flat.y > maxf(flat.x, flat.z):
			st.set_uv(Vector2(v.x, v.z))
		else:
			st.set_uv(Vector2(v.z if flat.x > flat.z else v.x, v.y))
		if solid:
			st.set_uv2(Vector2.ZERO)
		st.set_normal(n)
		st.add_vertex(v)


func _quad(st: SurfaceTool, p: Array, out: Vector3, tone: Variant, solid := true) -> void:
	for i: Array in [[0, 1, 2], [0, 2, 3]]:
		var dye: Variant = [tone[i[0]], tone[i[1]], tone[i[2]]] if tone is Array else tone
		_tri(st, [p[i[0]], p[i[1]], p[i[2]]], out, dye, solid)


func _box(
	st: SurfaceTool, xf: Transform3D, size: Vector3, tone: Color, solid := true, worn := 0.0
) -> void:
	## A plank, chest or sod: centred on xf, its corners knocked about by `worn`.
	var c := []
	for i in range(8):
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		c.append(xf * (s * size * 0.5 + _shake(worn)))
	for f: Array in [
		[2, 3, 7, 6, Vector3.UP],
		[0, 1, 5, 4, Vector3.DOWN],
		[1, 3, 7, 5, Vector3.RIGHT],
		[0, 2, 6, 4, Vector3.LEFT],
		[4, 5, 7, 6, Vector3.BACK],
		[0, 1, 3, 2, Vector3.FORWARD]
	]:
		_quad(st, [c[f[0]], c[f[1]], c[f[2]], c[f[3]]], xf.basis * (f[4] as Vector3), tone, solid)


func _stick(st: SurfaceTool, a: Vector3, c: Vector3, r0: float, r1: float, o := {}) -> void:
	## A pole for the wood shader, a little bent.
	var mid := a.lerp(c, 0.5) + _shake(0.02) * a.distance_to(c)
	var full := {"sides": 5, "cap": true}
	full.merge(o, true)
	kit.tube(st, [a, mid, c], [r0, (r0 + r1) * 0.5, r1], full)


func _billet(st: SurfaceTool, a: Vector3, c: Vector3, r: float) -> void:
	## Cordwood, cleft or round, with its pale cut ends.
	var tone := rng.randf_range(0.7, 1.25)
	var sides := rng.randi_range(4, 6)
	var bark := 0.3 if rng.randf() < 0.3 else 0.0
	kit.tube(st, [a, c], [r, r * 0.95], {"sides": sides, "cap": true, "shade": tone, "moss": bark})


func _rod(st: SurfaceTool, a: Vector3, c: Vector3, r0: float, r1: float, tone: Color) -> void:
	## A limb or stick in plain colour, for the cloth surface.
	_sack(st, _along(a, c), [[0.0, r0, tone], [a.distance_to(c), r1, tone]], 5)


func _limbs(st: SurfaceTool, xf: Transform3D, size: float, list: Array) -> void:
	## [x, y, z, to x, y, z, radius, end radius, tone, shade] each; off the middle, twice.
	for l: Array in list:
		for s: float in [1.0, -1.0]:
			if s < 0.0 and is_zero_approx(l[0]) and is_zero_approx(l[3]):
				continue
			var a := xf * (Vector3(l[0] * s, l[1], l[2]) * size)
			var c := xf * (Vector3(l[3] * s, l[4], l[5]) * size)
			_rod(st, a, c, l[6] * size, l[7] * size, (tones[l[8]] as Color) * float(l[9]))


func _boxes(st: SurfaceTool, xf: Transform3D, list: Array) -> void:
	## [x, y, z, pitch, yaw, roll, wide, high, deep, tone, shade] each.
	for l: Array in list:
		var at := Transform3D(
			Basis.from_euler(Vector3(l[3], l[4], l[5])), Vector3(l[0], l[1], l[2])
		)
		var tone: Color = (tones[l[9]] as Color) * float(l[10])
		_box(st, xf * at, Vector3(l[6], l[7], l[8]), tone, false, 0.008)


func _along(a: Vector3, c: Vector3) -> Transform3D:
	var up := (c - a).normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), a)


func _sack(st: SurfaceTool, xf: Transform3D, rings: Array, sides := 9, rough := 0.0) -> void:
	kit.lathe(st, xf, rings, {"sides": sides, "rough": rough})


func _turned(st: SurfaceTool, xf: Transform3D, size: float, shape: String, sides := 9) -> void:
	## A shape the layout gives as rings under "turned": [height, radius, tone, shade].
	var rings: Array = (place["turned"][shape] as Array).map(
		func(r: Array) -> Array: return [r[0], r[1], (tones[r[2]] as Color) * float(r[3])]
	)
	_sack(st, xf.scaled_local(Vector3.ONE * size), rings, sides)


func _full_sack(st: SurfaceTool, xf: Transform3D, size: float, tone: Color) -> void:
	## Packed tight, its neck tied.
	var rings := [[0.0, 0.2, tone * 0.55], [0.1, 0.29, tone * 0.8], [0.42, 0.3, tone]]
	rings.append_array([[0.66, 0.2, tone], [0.74, 0.06, tones.strap], [0.88, 0.12, tone]])
	xf = xf.scaled_local(Vector3.ONE * size)
	_sack(st, xf, rings, 9, 0.25)


func _drape(holder: Node, name: String, spot: Array, tint: Color) -> void:
	## Dust or ash trodden into the floor round a spot [x, y, inner, outer]: it lies on
	## the ground in patches and breaks up outward, so the ground still shows.
	var st: SurfaceTool = kit.begin()
	var sides := 84
	var rows := 15
	var grid := []
	for i in range(rows + 1):
		var row := []
		for k in range(sides + 1):
			var a := TAU * (k % sides) / sides
			var way := Vector2(cos(a), sin(a))
			var p := Vector2(spot[0], spot[1]) + way * lerpf(spot[2], spot[3], float(i) / rows)
			var n: float = b.noise2.get_noise_2d(p.x * 13.0, p.y * 13.0)
			var fine: float = b.noise2.get_noise_2d(p.x * 37.0 + 90.0, p.y * 37.0)
			var tone := tint * (1.0 + 0.5 * fine)
			var here := 1.15 - float(i) / rows * 1.25 + n * 0.9 + fine * 0.5
			tone.a = tint.a * smoothstep(0.1, 0.5, here) if i < rows else 0.0
			tone.a *= smoothstep(0.5, -0.3, wood._floor_sd(p.x, p.y))
			row.append([_at(p.x, p.y, 0.035), tone])
		grid.append(row)
	for i in range(rows):
		for k in range(sides):
			var q := [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]]
			for j: Array in [[0, 1, 2], [0, 2, 3]]:
				var p := j.map(func(m: int) -> Vector3: return q[m][0])
				var t := j.map(func(m: int) -> Color: return q[m][1])
				_tri(st, p, Vector3.UP, t, false)
	var m := b.mat("camp_dust", Color.WHITE, 1.0) as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_is_srgb = true
	m.render_priority = -1
	_place(holder, name, [[st, m]], false)


# --- turf -------------------------------------------------------------------


func _shell(st: SurfaceTool, on: Callable, middle: Vector3, skip: Callable, tone: Color) -> void:
	## The earth behind the sods.
	for i in range(7):
		for k in range(22):
			var a0 := TAU * k / 22.0
			var a1 := TAU * (k + 1) / 22.0
			if skip.call((a0 + a1) * 0.5, (i + 0.5) / 7.0):
				continue
			var q := [[a0, i], [a1, i], [a1, i + 1], [a0, i + 1]].map(
				func(c: Array) -> Vector3: return on.call(c[0], c[1] / 7.0)
			)
			_quad(st, q, (q[0] as Vector3) - middle + Vector3.UP * 0.2, tone)


# --- the charcoal hollow ----------------------------------------------------


func clamp() -> Array:
	## The burning clamp, as a landmark: a dome of turves, holed all round to draw, one
	## side burst in the heat with nobody by to mend it. _burners() lights it and sets the
	## ladder against it.
	origin = Vector3.ZERO
	rng.seed = 4401
	var turf: SurfaceTool = kit.begin()
	var baked: SurfaceTool = kit.begin()
	var burnt: SurfaceTool = kit.begin()
	var middle := Vector3(0, 0.2, 0)
	var open := func(a: float, v: float) -> bool:
		# Torn, not cut: it leans to one side and its edge wanders.
		var off := angle_difference(a, BURST + 0.25 * v)
		var ragged: float = 0.2 * b.noise2.get_noise_2d(a * 90.0, v * 110.0)
		return absf(off) < 0.5 - 0.95 * v * v * v - 0.25 * v + ragged
	_clamp_coat(turf, open)
	var inside := func(a: float, v: float) -> Vector3: return _clamp_wall(a, v * 0.8) * 0.72
	var far := func(a: float, _v: float) -> bool: return absf(angle_difference(a, BURST)) > 1.0
	_shell(burnt, inside, middle, far, Color(0, 0.6, 0, 0.5))
	for hole: Array in place["vents"]:
		_vent(baked, burnt, BURST + float(hole[0]), hole[1])
	for crack: Array in place["cracks"]:  # [round from the burst, up] along each
		for i in range(crack.size() - 1):
			var q := []
			for c: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
				var wide: float = 0.016 * c[1] * (1.0 - float(c[0]) / (crack.size() - 1.0))
				var on := _clamp_wall(
					BURST + float(crack[c[0]][0]) + wide, float(crack[c[0]][1]) + wide
				)
				q.append(on + (on - middle).normalized() * 0.1)
			_quad(burnt, q, q[0] - middle, Color(0, 0.3, 0, 0.5))
	# What was inside has burnt through and slumped: billets at all angles.
	for k in range(17):
		var a := BURST + rng.randf_range(-0.5, 0.5)
		var r := rng.randf_range(1.45, 2.2)
		var foot := Vector3(cos(a) * r, rng.randf_range(0.0, 0.25), sin(a) * r)
		var b2 := BURST + rng.randf_range(-0.62, 0.62)
		var back := rng.randf_range(0.95, 1.5)
		var head := Vector3(cos(b2) * back, rng.randf_range(0.35, 1.25), sin(b2) * back)
		kit.tube(burnt, [foot, head], [0.1, 0.075], {"sides": 5, "cap": true, "shade": 2.4})
	for k in range(26):  # turves and charcoal that slid out with it
		var a := BURST + rng.randf_range(-0.75, 0.75)
		var r := rng.randf_range(2.0, 2.65)
		var turn := Basis.from_euler(_shake(0.6) + Vector3(0, a, 0))
		var at := Transform3D(turn, Vector3(cos(a) * r, 0.06, sin(a) * r))
		var size := Vector3(0.34, 0.16, 0.26) * rng.randf_range(0.5, 1.3)
		var st: SurfaceTool = [baked, burnt, turf][k % 3]
		_box(st, at, size, Color(0, rng.randf_range(0.7, 1.1), 0, 0.5), true, 0.03)
	return [
		[
			[turf, kit.solid_mat("clamp_earth", BEATEN)],
			[baked, kit.solid_mat("baked_turf", BAKED)],
			[burnt, kit.solid_mat("camp_char", CHARRED)]
		],
		b._cyl(2.1, 1.6),
		Vector3(0, 0.8, 0)
	]


func _clamp_coat(st: SurfaceTool, open: Callable) -> void:
	## Earth smoothed on with the back of a shovel, a few big turves left showing.
	var skin := func(k: int, i: int) -> Array:
		var a := TAU * (k % 54) / 54.0
		var v := i / 15.0
		var on := _clamp_wall(a, v)
		var turf := 0.0
		for t: Array in place["turves"]:  # [round from the burst, up, half width]
			var off := Vector2(
				angle_difference(a, BURST + float(t[0])) * (1.0 - 0.7 * v), v - float(t[1])
			)
			turf = maxf(turf, smoothstep(1.15, 0.9, off.length() / float(t[2])))
		var lump: float = 0.06 * b.noise2.get_noise_3d(on.x * 9.0, on.y * 9.0, on.z * 9.0)
		var hot := smoothstep(0.95, 0.45, absf(angle_difference(a, BURST)) + v * 0.3)
		on += (on - Vector3(0, 0.2, 0)).normalized() * (0.06 + 0.07 * turf + lump)
		return [on, Color(turf, 1.0 - 0.45 * hot, 0.0, 0.5)]
	for i in range(15):
		for k in range(54):
			if open.call(TAU * (k + 0.5) / 54.0, (i + 0.5) / 15.0):
				continue
			var q := [
				skin.call(k, i), skin.call(k + 1, i), skin.call(k + 1, i + 1), skin.call(k, i + 1)
			]
			var on := q.map(func(c: Array) -> Vector3: return c[0])
			_quad(st, on, on[0] + Vector3.UP * 0.1, q.map(func(c: Array) -> Color: return c[1]))


func _clamp_wall(a: float, v: float) -> Vector3:
	var r := CLAMP_R * pow(maxf(cos(v * PI * 0.5), 0.0), 0.72) * (1.0 + 0.04 * sin(a * 3.0 + 1.0))
	return Vector3(cos(a) * r, CLAMP_TALL * sin(v * PI * 0.5) - 0.08, sin(a) * r)


func _clamp_embers(glow: SurfaceTool, hub: Vector3) -> void:
	for hole: Array in (place["vents"] as Array).slice(0, 3):
		var p := _clamp_wall(BURST + float(hole[0]), hole[1])
		p += (p - Vector3(0, 0.3, 0)).normalized() * 0.1 - Vector3(0, 0.1, 0)
		kit.rock(glow, hub + p, Vector3(0.06, 0.05, 0.06), 0.0, 3, 1.0, 5)
	for k in range(64):  # deep among the fallen billets, a few spilled out
		var a := BURST + rng.randf_range(-0.5, 0.5) * (1.0 if k < 55 else 1.3)
		var r := rng.randf_range(1.3, 1.95) if k < 55 else rng.randf_range(2.0, 2.5)
		var up := maxf(1.95 - r, 0.0) * rng.randf_range(0.4, 1.5) + 0.05
		var size := Vector3(0.1, 0.045, 0.08) * rng.randf_range(0.5, 1.35)
		kit.rock(glow, hub + Vector3(cos(a) * r, up, sin(a) * r), size, 0.0, k, 1.0, 5)


func _ember() -> Material:
	return b.mat("ember_bed", Color(0.5, 0.12, 0.03), 1.0, Color(1.0, 0.32, 0.07), 3.0)


func _vent(baked: SurfaceTool, burnt: SurfaceTool, a: float, v: float) -> void:
	var p := _clamp_wall(a, v)
	var out := (p - Vector3(0, 0.3, 0)).normalized()
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out).normalized()
	p += out * 0.13
	for k in range(7):
		var t := TAU * k / 7.0
		var lip := p + (side * cos(t) + up * sin(t)) * rng.randf_range(0.25, 0.37)
		var turn := Transform3D(Basis(side, up, -out).rotated(out, t), lip)
		var size := Vector3(rng.randf_range(0.1, 0.31), rng.randf_range(0.17, 0.3), 0.12)
		_box(baked, turn, size, Color(0, rng.randf_range(0.8, 1.0), 0, 0.5), true, 0.04)
	for k in range(6):
		var rim := [p]
		for t: float in [TAU * k / 6.0, TAU * (k + 1) / 6.0]:
			rim.append(p + (side * cos(t) + up * sin(t)) * 0.27)
		_tri(burnt, rim, out, Color(0, 0.5, 0, 0.5))


func _ladder(st: SurfaceTool, foot: Vector3, head: Vector3) -> void:
	var up := (head - foot).normalized()
	var side := up.cross(Vector3.UP).normalized()
	var face := side.cross(up)
	if face.y < 0.0:
		face = -face
	for s: float in [-0.3, 0.3]:
		_stick(st, foot + side * s, head + side * s * 0.85 + up * 0.35, 0.06, 0.05, {"shade": 1.7})
	var long := foot.distance_to(head)
	for k in range(8):
		var at := foot + up * long * (k + 0.7) / 8.3 + face * 0.05
		var turn := Basis(side, up, face).orthonormalized()
		turn = turn.rotated(face.normalized(), rng.randf_range(-0.09, 0.09))
		_box(st, Transform3D(turn, at), Vector3(0.8, 0.12, 0.045), Color(0, 1.9, 0, 0.5))


func _rake(st: SurfaceTool, foot: Vector3, head: Vector3) -> void:
	_stick(st, foot, head, 0.022, 0.028, {"shade": 1.35})
	var up := (head - foot).normalized()
	var side := up.cross(Vector3.UP).normalized()
	_stick(st, head - side * 0.36, head + side * 0.36, 0.035, 0.035, {"shade": 1.2})
	for k in range(6):
		var at := head + side * (k - 2.5) * 0.13
		_stick(st, at, at + side.cross(up) * 0.2, 0.014, 0.008, {"sides": 3, "cap": false})


func _burners(holder: Node) -> void:
	_start(102, 44, 4402)
	var turf: SurfaceTool = kit.begin()
	var cords: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var small: SurfaceTool = kit.begin()
	var coal: SurfaceTool = kit.begin()
	_raised_clamp(turf, cords, place["new_clamp"])
	var poles: SurfaceTool = kit.begin()
	_hut(turf, poles, cloth, coal, place["hut"])
	var glow: SurfaceTool = kit.begin()
	var hub := _at(100, 44)
	_clamp_embers(glow, hub)
	_ladder(cords, hub + Vector3(2.68, 0.0, 0.52), hub + Vector3(1.72, 2.75, 0.34))
	_rake(small, hub + Vector3(-1.55, 0.0, 2.35), hub + Vector3(-0.55, 2.2, 0.85))
	for s: Array in place["stacks"]:
		_cord_stack(cords, s)
	_sledge(cords, cloth, _stand(place["sledge"]))
	_horse(cords, small, _stand(place["saw_horse"]))
	for s: Array in place["sacks"]:
		var turn := Basis.from_euler(Vector3(s[4], s[2], 0.0))
		var at := Transform3D(turn, _at(s[0], s[1], 0.02 + 0.22 * absf(sin(s[4]))))
		_full_sack(cloth, at, s[3], tones.sack * rng.randf_range(0.8, 1.15))
	for s: Array in place["baskets"]:
		var at := Transform3D(Basis.from_euler(_shake(0.07)), _at(s[0], s[1]))
		_turned(cloth, at, s[2], "basket", 10)
	for s: Array in place["rakes"]:
		var a := _at(s[0], s[1], 0.05)
		_rake(small, a, _at(s[2], s[3], s[4]))
	_litter(small, coal)
	var cord_mat: Material = kit.solid_mat("cordwood", CORDWOOD)
	_place(holder, "BurnersTurf", [[turf, kit.solid_mat("camp_turf", TURF)]])
	_place(holder, "BurnersHut", [[poles, kit.solid_mat("old_pole", OLD_POLE)]])
	_place(holder, "BurnersCordwood", [[cords, cord_mat]])
	_place(holder, "BurnersSacks", [[cloth, _goods()]])
	_place(
		holder,
		"BurnersChips",
		[[small, cord_mat], [coal, kit.solid_mat("camp_char", CHARRED)], [glow, _ember()]],
		false
	)
	_drape(holder, "BurnersDust", place["dust"], Color(0.235, 0.185, 0.15, 0.85))


func _raised_clamp(turf: SurfaceTool, cords: SurfaceTool, spot: Array) -> void:
	## The next clamp, half stacked: billets on end round a pole in two tiers, one side
	## not closed yet, the first turves laid along its foot.
	var xf := _stand([spot[0], spot[1], 0.0])
	var hub := xf.origin
	var gap: float = spot[2]  # the angle it is still open at
	_stick(cords, hub, hub + Vector3(0.06, 3.75, 0.0), 0.08, 0.055, {"shade": 1.3, "sides": 6})
	# [foot and head from the pole, foot's height, rise, how many, how wide the way in]; the
	# last tier stands on the heads of the others.
	for tier: Array in [
		[1.85, 1.02, 0.0, 1.6, 40, 0.5],
		[1.3, 0.5, 0.0, 1.9, 24, 0.0],
		[0.92, 0.2, 1.45, 1.4, 17, 0.75]
	]:
		for k in range(int(tier[4])):
			var a := TAU * k / float(tier[4]) + rng.randf_range(-0.03, 0.03)
			if absf(angle_difference(a, gap)) < float(tier[5]):
				continue
			var out := Vector3(cos(a), 0, sin(a))
			var foot := hub + out * float(tier[0]) * rng.randf_range(0.97, 1.03)
			foot.y += float(tier[2])
			var head := hub + out * float(tier[1]) * rng.randf_range(0.9, 1.1)
			head.y += float(tier[2]) + float(tier[3]) + rng.randf_range(-0.12, 0.12)
			_billet(cords, foot, head, rng.randf_range(0.08, 0.12))
	for k in range(22):  # the first turves, leaned along its far foot
		var a := gap + 1.0 + (TAU - 2.0) * (k % 13 + 0.5 * (k / 13)) / 13.0
		var out := Vector3(cos(a), 0, sin(a))
		var at := hub + out * (1.95 - 0.17 * (k / 13)) + Vector3.UP * (0.2 + 0.36 * (k / 13))
		var turn := Basis(out.cross(Vector3.UP), Vector3.UP, -out).rotated(
			out.cross(Vector3.UP), 0.4
		)
		var tone := Color(rng.randf_range(0.1, 0.5), rng.randf_range(0.9, 1.1), 0, 0.5)
		_box(turf, Transform3D(turn, at), Vector3(0.78, 0.46, 0.14), tone, true, 0.03)
	for k in range(7):  # billets thrown down where the work stopped
		var at := hub + Vector3(cos(gap), 0, sin(gap)).rotated(Vector3.UP, rng.randf() - 0.5) * 2.2
		var way := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 0.55
		var up := Vector3.UP * (0.09 + 0.05 * k)
		_billet(cords, at - way + up, at + way + up + Vector3.UP * rng.randf() * 0.1, 0.09)


func _hut(
	turf: SurfaceTool, poles: SurfaceTool, cloth: SurfaceTool, coal: SurfaceTool, spot: Array
) -> void:
	## Where the burner slept by his fires: old grey poles laid close in a cone
	## over sods, and a hide for a door. It backs into the bank.
	var r: float = spot[3]
	var tall: float = spot[4]
	var door: float = spot[2]
	var hub := _at(spot[0], spot[1])
	var ahead := Vector3(cos(door), 0, sin(door))
	var front := Vector2(hub.x + origin.x, -hub.z - origin.z) + Vector2(ahead.x, -ahead.z) * r
	hub.y = float(b.h_at(front.x, front.y)) - origin.y
	var on := func(a: float, v: float) -> Vector3:
		var out := Vector3(cos(a), 0, sin(a))
		return hub + out * r * (1.0 - 0.9 * v) + Vector3.UP * (tall * v - 0.06)
	var open := func(a: float, v: float) -> bool:
		return absf(angle_difference(a, door)) < 0.36 / (1.0 - 0.9 * v) and v < 0.5
	_shell(turf, on, hub, open, Color(0, 0.45, 0, 0.5))
	for k in range(38):
		var a := TAU * (k + rng.randf_range(0.2, 0.8)) / 38.0
		var above := 0.5 if absf(angle_difference(a, door)) < 0.42 else 0.0
		var foot: Vector3 = on.call(a, above)
		var head: Vector3 = on.call(a + 0.1, 0.9)
		var out := Vector3(cos(a), 0.3, sin(a)) * 0.1
		var past := (head - foot).normalized() * rng.randf_range(0.1, 0.9)
		var old := {"shade": rng.randf_range(0.85, 1.2), "moss": 0.0}
		_stick(poles, foot + out, head + out * 0.6 + past, 0.11, 0.05, old)
	# The doorway: black inside, two posts, a lintel, the hide pulled half across.
	var side := ahead.cross(Vector3.UP)
	var base := hub + ahead * (r - 0.02)
	var head := hub + ahead * (r * 0.56) + Vector3.UP * tall * 0.5
	var back := -ahead * 0.35
	var hole := [base - side * 0.55 + back, base + side * 0.55 + back]
	hole.append_array([head + side * 0.5 + back, head - side * 0.5 + back])
	_quad(coal, hole, ahead + Vector3.UP * 0.4, Color(0, 0.12, 0, 0.5))
	for s: float in [-0.62, 0.62]:
		_stick(
			poles, base + side * s + ahead * 0.1, head + side * s * 0.85, 0.1, 0.085, {"shade": 2.0}
		)
	var beam := head + ahead * 0.12
	_stick(poles, beam - side * 0.75, beam + side * 0.75, 0.095, 0.08, {"shade": 2.0})
	var hang := func(p: Vector2) -> Vector3:
		var t := clampf(p.y * 0.5 + 0.5, 0.0, 1.0)
		var along := side * (p.x * 0.38 - 0.25 - 0.18 * t)
		return head.lerp(base, t) + along + ahead * (0.14 + 0.05 * sin(p.x * 7.0))
	_hide(cloth, hang, hides[0], ahead)


func _cord_stack(st: SurfaceTool, s: Array) -> void:
	## [x, y, yaw, length, height]: cordwood laid up neat between stakes, ends to the
	## front (the yaw's right hand), the top course begun at one end.
	var xf := _stand([s[0], s[1], s[2]])
	var long: float = s[3]
	var tall: float = s[4]
	var step := 0.205
	var rows := int(tall / 0.175)
	var low := 99.0
	for e: float in [-0.5, 0.0, 0.5]:
		low = minf(low, _grounded(xf, Vector3(e * long, 0.0, 0.4)).y)
	xf.origin.y = low
	for z: float in [-0.3, 0.3]:
		var half := long * 0.5
		_billet(st, xf * Vector3(-half, 0.04, z), xf * Vector3(half, 0.04, z), 0.07)
	for i in range(rows):
		var n := int(long / step) - i % 2
		if i == rows - 1:
			n = int(n * 0.55)
		for k in range(n):
			var x := -long * 0.5 + step * (k + 0.5 + 0.5 * (i % 2))
			var y := 0.17 + i * 0.172
			var out := rng.randf_range(-0.05, 0.05)
			var a := Vector3(x, y, 0.48 + out)
			var c := Vector3(x + rng.randf_range(-0.03, 0.03), y, -0.48 + out)
			_billet(st, xf * a, xf * c, rng.randf_range(0.085, 0.108))
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.25, 0.25]:
			var foot := Vector3(x * long + 0.1 * signf(x), -0.3, z)
			_stick(st, xf * foot, xf * (foot + Vector3(0.08 * x, tall + 0.65, 0)), 0.05, 0.04)


func _sledge(st: SurfaceTool, cloth: SurfaceTool, xf: Transform3D) -> void:
	## A wood sledge on two runners turned up in front, half loaded with sacks of coal.
	for z: float in [-0.42, 0.42]:
		var run := [
			xf * Vector3(-1.15, 0.08, z), xf * Vector3(0.9, 0.09, z), xf * Vector3(1.42, 0.62, z)
		]
		kit.tube(st, run, [0.06, 0.065, 0.05], {"sides": 6, "cap": true, "shade": 1.2})
		for x: float in [-0.95, 0.75]:
			var foot := Vector3(x, 0.1, z)
			_stick(st, xf * foot, xf * (foot + Vector3(-0.05, 1.05, z * 0.15)), 0.04, 0.035)
	for k in range(7):
		var turn := Basis(Vector3.UP, 0.05 * sin(k * 2.0))
		var at := Transform3D(turn, Vector3(k * 0.3 - 1.0, 0.27, 0))
		var tone := Color(0.0, rng.randf_range(0.9, 1.4), 0, 0.5)
		_box(st, xf * at, Vector3(0.25, 0.045, 1.08), tone)
	var bar := Vector3(1.4, 0.6, 0)
	_stick(st, xf * (bar - Vector3(0, 0, 0.5)), xf * (bar + Vector3(0, 0, 0.5)), 0.045, 0.045)
	for k in range(4):
		var at := Transform3D(
			Basis(Vector3.UP, k * 2.0), Vector3(-0.75 + 0.57 * (k / 2), 0.3, 0.25 - 0.47 * (k % 2))
		)
		_full_sack(cloth, xf * at, 0.95, tones.sack * rng.randf_range(0.8, 1.2))
	var over := Basis.from_euler(Vector3(0, 0.3, PI * 0.5))
	_full_sack(cloth, xf * Transform3D(over, Vector3(0.0, 0.98, 0.05)), 0.9, tones.sack * 1.15)


func _horse(st: SurfaceTool, small: SurfaceTool, xf: Transform3D) -> void:
	## Two crossed trestles, a pole half sawn through, the frame saw left in the cut.
	for x: float in [-0.5, 0.5]:
		for s: float in [-1.0, 1.0]:
			var foot := Vector3(x, 0.0, 0.42 * s)
			_stick(st, xf * foot, xf * Vector3(x, 1.08, -0.3 * s), 0.055, 0.045, {"shade": 1.25})
	_stick(st, xf * Vector3(-0.5, 0.35, 0), xf * Vector3(0.5, 0.35, 0), 0.04, 0.04)
	var log := [xf * Vector3(-1.25, 0.9, 0), xf * Vector3(1.0, 0.86, 0.02)]
	kit.tube(st, log, [0.14, 0.12], {"sides": 8, "cap": true, "moss": 0.35, "shade": 1.1})
	var blade := Color(0, 1.9, 0, 0.5)
	var cut := Transform3D(Basis(Vector3.FORWARD, 0.06), Vector3(0.28, 1.0, 0))
	_box(small, xf * cut, Vector3(0.012, 0.09, 1.15), blade)
	for bar: Array in [
		[-0.06, -0.56, 0.46, -0.56], [-0.06, 0.56, 0.46, 0.56], [0.25, -0.55, 0.25, 0.55]
	]:
		var a := xf * cut * Vector3(0, bar[0], bar[1])
		_stick(small, a, xf * cut * Vector3(0, bar[2], bar[3]), 0.022, 0.018, {"shade": 1.3})
	for k in range(6):  # sawn lengths under it
		var at := Vector3(rng.randf_range(-0.9, 0.9), 0.1, rng.randf_range(-0.35, 0.35))
		var way := Vector3(0.45, 0, rng.randf_range(-0.3, 0.3))
		_billet(st, xf * (at - way), xf * (at + way), 0.1)


func _litter(chips: SurfaceTool, coal: SurfaceTool) -> void:
	## Chips where wood was cut and crumbs of charcoal where it was raked out.
	for s: Array in place["chips"]:  # [x, y, radius, how many, 1 for charcoal]
		for k in range(int(s[3])):
			var a := rng.randf() * TAU
			var r: float = float(s[2]) * sqrt(rng.randf())
			var black: bool = s[4] > 0
			var size := rng.randf_range(0.05, 0.13)
			var at := _at(s[0] + cos(a) * r, s[1] + sin(a) * r, 0.05)
			var turn := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0))
			var tone := Color(0, rng.randf_range(0.9, 1.5), 0, 0.5)
			var shape := Vector3(size * 1.6, 0.03, size * 0.7)
			if black:
				shape = Vector3(size, size * 0.4, size * 0.6)
			_box(coal if black else chips, Transform3D(turn, at), shape, tone, true, 0.012)


# --- hides ------------------------------------------------------------------


func _hide(st: SurfaceTool, on: Callable, tone: Color, out: Vector3) -> void:
	## A beast's whole skin, legs and neck still on it. on(x, y) lays the flat hide,
	## about -1 to 1 each way, neck toward -y, over whatever it covers.
	var n := 22
	var rim := []
	for k in range(n):
		var a := TAU * k / n
		var reach := 0.8 + rng.randf_range(-0.05, 0.05)
		for leg: float in [0.72, PI - 0.72, PI + 0.75, TAU - 0.75]:
			reach += 0.3 * exp(-pow(angle_difference(a, leg) * 4.6, 2.0))
		reach += 0.16 * exp(-pow(angle_difference(a, -PI * 0.5) * 3.2, 2.0))
		rim.append(Vector2(cos(a), sin(a)) * reach)
	var spine := tone * 0.9
	var pale := tone.lerp(tones.bone, 0.3)
	for k in range(n):
		var p: Vector2 = rim[k]
		var q: Vector2 = rim[(k + 1) % n]
		var rings := []
		for share: float in [0.0, 0.5, 0.86, 1.0]:
			rings.append([on.call(p * share), on.call(q * share)])
		var dyes := [spine, tone * rng.randf_range(0.97, 1.03), tone, pale]
		var heart := [rings[0][0], rings[1][0], rings[1][1]]
		_tri(st, heart, out, [dyes[0], dyes[1], dyes[1]], false)
		for i in [1, 2]:
			var c := [rings[i][0], rings[i][1], rings[i + 1][1], rings[i + 1][0]]
			var t0: Color = dyes[i]
			var t1: Color = dyes[i + 1]
			_tri(st, [c[0], c[1], c[2]], out, [t0, t0, t1], false)
			_tri(st, [c[0], c[2], c[3]], out, [t0, t1, t1], false)


# --- the Kern's fire --------------------------------------------------------


func fire() -> Array:
	## The fire as a landmark: a ring of stones, the logs, a spit with a haunch on it.
	origin = b.w3(0, 0, 0)
	rng.seed = 4411
	var plain: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	for k in range(11):
		var a := TAU * k / 11.0
		var tone := Color(0.25, 0.235, 0.23) * rng.randf_range(0.7, 1.2)
		var turn := Basis.from_euler(Vector3(0, -a, 0) + _shake(0.2))
		var size := Vector3(0.34, 0.3, 0.4) * rng.randf_range(0.8, 1.15)
		var at := Vector3(cos(a) * 0.86, 0.08, sin(a) * 0.86)
		_box(plain, Transform3D(turn, at), size, tone, false, 0.05)
	for k in range(8):
		var a := TAU * k / 8.0 + 0.3
		var foot := Vector3(cos(a) * 0.74, 0.08, sin(a) * 0.74)
		var head := Vector3(cos(a + 0.5) * 0.06, 0.55 + 0.05 * k, sin(a + 0.5) * 0.06)
		_rod(plain, foot, head, 0.085, 0.05, Color(0.1, 0.07, 0.055) * rng.randf_range(0.6, 1.3))
	for k in range(26):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.55
		var ember := Vector3(0.1, 0.06, 0.09)
		kit.rock(glow, Vector3(cos(a) * r, 0.07, sin(a) * r), ember, 0.0, k, 1.0, 5)
	# The spit lies square to the camera, on two forked stakes.
	var along := Vector3(1, 0, -1).normalized()
	var square := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	_limbs(plain, square, 1.0, place["kern"]["spit"])
	var bar := Vector3(0, 1.2, 0)
	_turned(plain, _along(bar - along * 0.5, bar + along * 0.5), 1.0, "haunch")
	return [[[plain, _goods()], [glow, _ember()]], b._cyl(0.9, 0.6), Vector3(0, 0.3, 0)]


func _kern(holder: Node) -> void:
	var fire_lm: Node = holder.get_node_or_null("LM_kern_fire/Mesh")
	if fire_lm != null:
		# It lies in its own light: its shade is a few pixels and cost ten drawings.
		(fire_lm as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var camp: Dictionary = place["kern"]
	_start(214, 81, 4412)
	var poles: SurfaceTool = kit.begin()
	var cloth: SurfaceTool = kit.begin()
	var small: SurfaceTool = kit.begin()
	var boughs: SurfaceTool = kit.begin()
	_shelter(poles, cloth, small, boughs, camp["shelter"])
	_game_tripod(poles, cloth, camp["tripod"], camp["deer"])
	_trophy_pole(poles, small, camp["trophies"])
	_rack(poles, small, camp["rack"])
	_spoils(cloth, small, camp["spoils"])
	for s: Array in camp["seats"]:  # [x, y, yaw, length, radius]
		var xf := _stand(s)
		var half := Vector3(float(s[3]) * 0.5, float(s[4]) * 0.75, 0)
		var ends := [xf * (half * Vector3(-1, 1, 1)), xf * half]
		var o := {"sides": 9, "cap": true, "moss": 0.45, "shade": 0.95}
		kit.tube(poles, ends, [s[4], float(s[4]) * 0.9], o)
	_place(holder, "KernTimber", [[poles, kit.dead_mat()]], true, false)
	_place(holder, "KernHides", [[cloth, _goods()]], true, false)
	_place(holder, "KernThings", [[small, _goods()]], false)
	var leaf: Material = kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)
	_place(holder, "KernBoughs", [[boughs, leaf]], false)
	_drape(holder, "KernAsh", camp["ash"], Color(0.2, 0.175, 0.155, 0.6))


func _shelter(
	poles: SurfaceTool, cloth: SurfaceTool, small: SurfaceTool, boughs: SurfaceTool, s: Dictionary
) -> void:
	## Long and low: a ridge pole on forked posts, hides thrown over it, the front held up
	## on props over a dark bed place, the back down on the bank.
	var xf := _stand(s["at"])
	var half: float = float(s["long"]) * 0.5
	var ridge: float = s["ridge"]
	var eave: float = s["eave"]
	var deep: float = s["front"]
	# Heights from the floor in front of it, not from the bank it backs on.
	xf.origin.y = _grounded(xf, Vector3(0, 0, deep)).y
	var flat := half - 1.05  # the ridge; past it either end comes down to the ground
	var roof := func(x: float, t: float) -> Vector3:
		# t: -1 on the bank behind, 0 the ridge, 1 the eave.
		var fall := clampf((absf(x) - flat) / (half - flat), 0.0, 1.0)
		var y := lerpf(ridge, eave, t) if t > 0.0 else lerpf(ridge, 0.9, -t)
		y -= 0.1 * sin(PI * absf(t)) + 0.1 * sin(PI * absf(x) / flat) ** 2 * (1.0 - fall)
		return xf * Vector3(x, lerpf(y, -0.1, fall ** 1.25), deep * t if t > 0.0 else 1.3 * t)
	var ahead := xf.basis * Vector3(0, 1, 0.6)
	var brush := Color(0.17, 0.125, 0.09)
	var gloom := Color(0.055, 0.045, 0.042)
	var bed := func(x: float, z: float) -> Vector3:
		# A bank of bracken sloping to the fire, clear of the ground wherever that rises.
		var p := xf * Vector3(x, lerpf(0.95, 0.28, (z + 0.7) / (deep + 0.6)), z)
		return p.max(_grounded(xf, Vector3(x, 0.14, z))) if z < deep - 0.2 else p
	for i in range(14):
		var x0 := lerpf(-half, half, i / 14.0)
		var x1 := lerpf(-half, half, (i + 1) / 14.0)
		for t: Array in [[-1.0, 0.0], [0.0, 0.5], [0.5, 1.0]]:
			var q := [roof.call(x0, t[0]), roof.call(x1, t[0]), roof.call(x1, t[1])]
			q.append(roof.call(x0, t[1]))
			_quad(cloth, q, ahead, brush * rng.randf_range(0.9, 1.1), false)
		if absf(x0 + x1) * 0.5 > half - 0.5:
			continue
		var wall := [
			bed.call(x0, -0.7), bed.call(x1, -0.7), roof.call(x1, -0.55), roof.call(x0, -0.55)
		]
		_quad(small, wall, xf.basis.z, gloom, false)
		for j in range(4):
			var z0 := lerpf(-0.7, deep - 0.1, j / 4.0)
			var z1 := lerpf(-0.7, deep - 0.1, (j + 1) / 4.0)
			var q := [bed.call(x0, z0), bed.call(x1, z0), bed.call(x1, z1), bed.call(x0, z1)]
			_quad(small, q, Vector3.UP, gloom.lerp(brush, j * 0.25), false)
	# The skins lie like slates: the lower ones first, the upper over them, all one roof.
	var k := 0
	for h: Array in s["hides"]:  # [along, down (0 ridge, 1 eave), size, turn, skin, shade]
		var lift := 0.05 + 0.016 * k
		var lay := func(p: Vector2) -> Vector3:
			var q := p.rotated(h[3]) * float(h[2])
			var t := clampf(float(h[1]) + q.y / 1.9, -0.06, 1.2)
			var x := clampf(float(h[0]) + q.x, -half - 0.05, half + 0.05)
			var at: Vector3 = roof.call(x, minf(t, 1.0)) + Vector3.DOWN * maxf(t - 1.0, 0.0) * 1.3
			return at + ahead * (lift + 0.02 * sin(x * 5.0 + k))
		_hide(cloth, lay, hides[h[4]] * float(h[5]), ahead)
		k += 1
	var bare := {"sides": 7, "shade": 1.35}
	var over := Vector3.UP * 0.2
	var ends := [roof.call(-flat - 0.35, 0.0) + over * 1.6, roof.call(flat + 0.4, 0.0) + over * 1.6]
	_stick(poles, ends[0], ends[1], 0.12, 0.09, bare)
	for side: float in [-1.0, 1.0]:  # rafters crossed over the ridge, down either end
		for t: float in [-0.25, 0.8]:
			var foot: Vector3 = roof.call(side * half, t) + over * 0.6
			var head: Vector3 = roof.call(side * flat, 0.0) + over
			var mid: Vector3 = roof.call(side * (half - 0.5), t * 0.6) + over
			var run := [foot, mid, head, head + (head - mid).normalized() * 0.55]
			kit.tube(
				poles, run, [0.075, 0.07, 0.06, 0.045], {"sides": 5, "shade": 1.3, "cap": true}
			)
	for x: float in [-flat - 0.1, 0.25, flat + 0.15]:
		var foot := _grounded(xf, Vector3(x + 0.1, -0.1, deep + 0.02))
		_stick(poles, foot, (roof.call(x, 1.0) as Vector3) + Vector3.UP * 0.2, 0.09, 0.07, bare)
	for i in range(18):  # bracken along the front of the beds
		var at: Vector3 = bed.call(
			lerpf(-flat, flat, rng.randf()), deep - rng.randf_range(0.2, 0.5)
		)
		var way := xf.basis * Vector3(rng.randf_range(-1, 1), 0.15, rng.randf_range(-0.1, 0.8))
		_frond(boughs, at, way.normalized(), ahead)
	for r: Array in s["beds"]:  # [along, tone, shade]: a blanket slept in, a roll at its head
		var tone: Color = (tones[r[1]] as Color) * float(r[2])
		var x: float = r[0]
		var head: Vector3 = bed.call(x - 0.1, 0.0) + Vector3.UP * 0.16
		var foot: Vector3 = bed.call(x + 0.1, deep - 0.15) + Vector3.UP * 0.14
		var long := head.distance_to(foot)
		var rings := [[0.0, 0.16, tone * 0.7], [0.1, 0.27, tone], [long * 0.45, 0.32, tone * 1.1]]
		rings.append_array([[long * 0.8, 0.25, tone], [long, 0.12, tone * 0.6]])
		_sack(small, _along(head, foot), rings, 9, 0.2)
		var across := xf.basis.x * 0.36
		_rod(
			small,
			head - across + Vector3.UP * 0.1,
			head + across + Vector3.UP * 0.1,
			0.16,
			0.15,
			tones.pale
		)


func _frond(st: SurfaceTool, at: Vector3, way: Vector3, n: Vector3) -> void:
	var tint: Color = kit.RUSSET[rng.randi_range(0, 3)] * rng.randf_range(0.65, 1.05)
	var o := {"cell": kit.BRACKEN[rng.randi_range(0, 1)], "w": 0.56, "h": 0.8, "tint": tint}
	o["normal"] = n.normalized()
	kit.card(st, at, way, way.cross(n), o)


func _game_tripod(poles: SurfaceTool, cloth: SurfaceTool, spot: Array, deer: Array) -> void:
	## Three poles lashed at the head, a red deer hung from them by the hocks.
	var xf := _stand(spot)
	var size: float = spot[4]
	var peak := xf * Vector3(0, spot[3], 0)
	for k in range(3):
		var a := TAU * k / 3.0 + 0.5
		var foot := _grounded(xf, Vector3(cos(a) * 1.25, -0.1, sin(a) * 1.25))
		var head := peak + (peak - foot).normalized() * 0.45
		_stick(poles, foot, head, 0.085, 0.055, {"shade": 1.35})
	var hip := Transform3D(xf.basis, peak - Vector3.UP * 0.95 * size)
	_limbs(cloth, hip, size, deer)
	_turned(cloth, _along(hip.origin, hip.origin - Vector3.UP), size, "deer", 10)


func _trophy_pole(poles: SurfaceTool, small: SurfaceTool, spot: Array) -> void:
	## A mast by the road hung with what they took from pilgrims: crosses, lanterns, rags.
	var xf := _stand(spot)
	var tall: float = spot[3]
	var mast := [
		xf * Vector3(0, -0.4, 0), xf * Vector3(0.12, tall * 0.55, 0), xf * Vector3(-0.1, tall, 0)
	]
	kit.tube(poles, mast, [0.14, 0.11, 0.07], {"sides": 7, "cap": true, "shade": 1.2, "moss": 0.3})
	var stub := xf * Vector3(0.62, tall * 0.85, 0.1)
	_stick(poles, xf * Vector3(0.05, tall * 0.7, 0), stub, 0.06, 0.04)
	_rod(small, stub, stub - Vector3.UP * 0.2, 0.012, 0.012, tones.sack)
	_turned(small, Transform3D(Basis(), stub - Vector3.UP * 0.75), 1.7, "lantern", 7)
	for c: Array in spot.slice(4):  # [across, up, height, lean, shade], lashed on askew
		var turn := Transform3D(
			xf.basis * Basis(Vector3.BACK, c[3]), xf * Vector3(c[0], c[1], 0.17)
		)
		var size: float = c[2]
		var tree := [0, 0, 0, 0, 0, 0, size * 0.12, size, 0.07, "pale", c[4]]
		var arm := [0, size * 0.2, 0.02, 0, 0, 0.06, size * 0.6, size * 0.12, 0.07, "pale", c[4]]
		_boxes(small, turn, [tree, arm])
		if size > 1.2:  # the one from some altar, ringed
			var hoop := (
				turn * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, size * 0.2, 0))
			)
			_turned(small, hoop, size * 0.2, "ring", 14)
		_box(small, turn, Vector3(size * 0.2, 0.07, 0.12), tones.strap, false)


func _rack(poles: SurfaceTool, small: SurfaceTool, spot: Array) -> void:
	## A rail on two forks: spears leaned along it, two targes propped one over the other
	## and a third fallen on its face.
	var xf := _stand(spot)
	var bare := {"shade": 1.25}
	for x: float in [-1.2, 1.2]:
		_stick(poles, _grounded(xf, Vector3(x, -0.2, 0)), xf * Vector3(x, 1.5, 0), 0.08, 0.06, bare)
	_stick(poles, xf * Vector3(-1.45, 1.22, 0), xf * Vector3(1.45, 1.3, 0), 0.06, 0.05, bare)
	for x: float in [-1.0, -0.82, -0.3, 0.2, 0.38, 0.95]:
		var foot := _grounded(xf, Vector3(x, 0.0, rng.randf_range(0.4, 0.75)))
		var rest := xf * Vector3(x + rng.randf_range(-0.25, 0.25), 1.3, 0.03)
		var way := (rest - foot).normalized()
		var tip := foot + way * rng.randf_range(2.1, 2.6)
		_stick(poles, foot, tip, 0.032, 0.026, {"shade": 1.7, "sides": 4})
		var side := xf.basis.x * 0.07
		for s: float in [1.0, -1.0]:
			var head := [tip - way * 0.04, tip + way * 0.14 + side * s, tip + way * 0.42]
			_tri(small, head, xf.basis.z, tones.iron * (2.0 + 0.3 * s), false)
	for t: Array in [
		[0.35, 0.47, 0.62, -0.35, 0.2, 0],
		[0.92, 0.42, 0.8, -0.5, -0.5, 3],
		[-0.75, 0.07, 1.05, -1.45, 0.0, 1]
	]:  # along, up, out, lean, roll, hide
		var turn := Basis(Vector3.BACK, t[4]) * Basis(Vector3.RIGHT, t[3])
		var at := _grounded(xf, Vector3(t[0], t[1], t[2]))
		_targe(small, Transform3D(xf.basis * turn, at), 0.46, hides[t[5]])


func _targe(st: SurfaceTool, xf: Transform3D, r: float, tone: Color) -> void:
	## Round boards under one plain skin.
	var face := xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	var rings := [[-0.03, r, tone * 0.5], [0.02, r, tone * 0.62], [0.06, r * 0.6, tone * 0.7]]
	rings.append([0.1, 0.01, tone * 0.72])
	_sack(st, face, rings, 13, 0.12)


func _spoils(cloth: SurfaceTool, small: SurfaceTool, s: Dictionary) -> void:
	## Pilgrims' goods tipped out in a heap: a coffer, packs, bolts of cloth, a cross from
	## some altar stuck in the top, plate about its foot.
	var xf := _stand(s["at"])
	_boxes(cloth, xf, s["boxes"])
	for k: Array in s["packs"]:  # [x, y, z, lean, size, tone, shade]
		var turn := Basis.from_euler(Vector3(k[3], float(k[0]) * 5.0, 0))
		var at := Vector3(k[0], float(k[1]) + 0.2 * sin(k[3]), k[2])
		_full_sack(cloth, xf * Transform3D(turn, at), k[4], (tones[k[5]] as Color) * float(k[6]))
	for k in range(3):  # bolts of cloth
		var a := xf * Vector3(-0.1 + k * 0.1, 0.12 + 0.13 * k, 0.62 - k * 0.1)
		var c := a + xf.basis * Vector3(0.85, 0.02, 0.12 * k)
		_rod(small, a, c, 0.1, 0.1, [tones.weld * 0.8, tones.woad, tones.madder][k])
	for k in range(9):  # plate, rolled where it fell
		var a := rng.randf_range(0.1, PI - 0.1)
		var at := _grounded(xf, Vector3(cos(a) * 1.15, 0.03, 0.15 + sin(a) * 0.8))
		var tone: Color = (tones.brass if k % 2 else tones.iron) * rng.randf_range(0.7, 1.1)
		var r := rng.randf_range(0.07, 0.15)
		var dish := [[0.0, r * 0.5, tone * 0.7], [0.03, r, tone], [0.02, 0.01, tone * 0.7]]
		_sack(small, Transform3D(Basis.from_euler(_shake(0.35)), at), dish, 8)
