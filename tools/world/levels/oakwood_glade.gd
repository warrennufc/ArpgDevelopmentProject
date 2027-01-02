extends RefCounted
## Doirewood: the moss glade and the Abbess's thorn (World & Levels tool, not shipped).
## Everything it places is listed under "old_glade" in the layout.
##
## - thorn(): a dead oak split and strangled by the Thorn Abbess's canes, with a stag and
##   a Kern caught in them. oakwood_landmarks.gd places it as the landmark "thorn_mass".
## - build(): the veteran oak on the glade's far bank, hung with cast antlers, and the
##   boulders, moss, ferns and beds of the beasts that keep the place.
##
## References: strangler figs round a dead host, old bramble stems, the veteran oaks of
## Charleville and Sherwood, red deer antlers, which are cast each spring, and the concept
## view thorn_abbey_01 (pale lilac blooms with a lit heart on black canes). Original work.
##
## Tall pieces are modelled as the fixed camera sees them: x is screen right, y up, z
## toward the camera. VIEW turns that into the zone's own axes.

const ELK := preload("res://tools/world/levels/oakwood_elk.gd")
const PEOPLE := preload("res://tools/world/levels/kilfarrow_people.gd")
## Turns a standing figure onto its back: head toward +z, face up.
const ON_HIS_BACK := Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3(0, -1, 0))
const VIEW := Basis(
	Vector3(0.70710678, 0, -0.70710678), Vector3(0, 1, 0), Vector3(0.70710678, 0, 0.70710678)
)
## Vertex colours, so in linear light.
const LILAC := Color(0.17, 0.1, 0.285)
const PLUM := Color(0.03, 0.006, 0.08)
const PALE := Color(0.35, 0.28, 0.46)
const SAFFRON := Color(0.21, 0.115, 0.025)
const WOAD := Color(0.025, 0.04, 0.075)
const IRON := Color(0.03, 0.033, 0.042)
## The skin of the dead.
const WAN := Color(0.4, 0.33, 0.27)
## Roots and moss a foot may cross stand no higher than this over the floor.
const WALK_OVER := 0.055
## How far from its middle the thorn may be solid (the layout's "block").
const THORN_BLOCK := 2.5


class Dead:
	extends "res://tools/world/levels/kilfarrow_people.gd"

	func _hands(_does: String, c: Vector3, _pose: String, look: Dictionary) -> Array[Vector3]:
		var held: Array[Vector3] = []
		for p: Array in look["reach"]:
			held.append(c + Vector3(p[0], p[1], p[2]))
		return held


var b: Object
var wood: RefCounted
var kit: RefCounted
var elk: RefCounted
var place: Dictionary
var rng := RandomNumberGenerator.new()
## The plan point the piece in hand stands on, its height, and how its axes lie.
var home := Vector2.ZERO
var base := 0.0
var turn := VIEW


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	wood = dresser
	kit = dresser.kit
	elk = ELK.new(b, kit)
	place = b.z["old_glade"]


func _start(x: float, y: float, seed_i: int, axes := VIEW) -> void:
	home = Vector2(x, y)
	base = b.h_at(x, y)
	turn = axes
	rng.seed = seed_i
	kit.rng.seed = seed_i
	elk.rng.seed = seed_i


func _plan(p: Vector3) -> Vector2:
	var q := turn * p
	return home + Vector2(q.x, -q.z)


func _floor_y(p: Vector3) -> float:
	## The ground under a point of the piece in hand, in its own heights.
	var at := _plan(p)
	return float(b.h_at(at.x, at.y)) - base


func _grounded(p: Vector3, up := 0.0) -> Vector3:
	return Vector3(p.x, _floor_y(p) + up, p.z)


func _turned(parts: Array) -> Array:
	## From the camera's axes to the zone's.
	var out := []
	for part: Array in parts:
		var st: SurfaceTool = part[0]
		st.index()
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		var laid: SurfaceTool = kit.begin()
		laid.append_from(mesh, 0, Transform3D(turn, Vector3.ZERO))
		out.append([laid, part[1]])
	return out


func _paint(name: String) -> Material:
	## A wood_solid material in the layout's own colours ("paints").
	var o := {}
	for key: String in place["paints"][name]:
		var v: Variant = place["paints"][name][key]
		if v is Array:
			o[key] = Vector2(v[0], v[1]) if v.size() == 2 else Color(v[0], v[1], v[2])
		else:
			o[key] = v
	return kit.solid_mat(name, o)


func _fronds() -> Material:
	return kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)


# --- shapes -----------------------------------------------------------------


func _smooth(pts: Array, per: int) -> Array:
	var out := []
	for i in range(pts.size() - 1):
		var before: Vector3 = pts[maxi(i - 1, 0)]
		var after: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in range(per):
			var t := float(k) / per
			out.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], before, after, t))
	out.append(pts[-1])
	return out


func _grow(pts: Array, from: float, to: float) -> Array:
	var radii := []
	for i in range(pts.size()):
		radii.append(lerpf(from, to, i / (pts.size() - 1.0)))
	return radii


func _sheet(st: SurfaceTool, grid: Array, tone: Callable) -> void:
	## A smooth skin over rows of points, wound like oakwood_elk._skin: each row runs
	## against the clock seen from the last row. tone(row, column, normal) -> [moss, shade].
	var rows := grid.size()
	var cols: int = grid[0].size()
	var round: bool = (grid[0][0] as Vector3).is_equal_approx(grid[0][cols - 1])
	var norms := []
	var uvs := []
	var gone := 0.0
	var step := 0.0
	for k in range(1, cols):
		step += (grid[rows / 2][k] as Vector3).distance_to(grid[rows / 2][k - 1]) / (cols - 1)
	for i in range(rows):
		var nr := []
		var ur := []
		if i > 0:
			gone += (grid[i][0] as Vector3).distance_to(grid[i - 1][0])
		for k in range(cols):
			var l := k - 1 if k > 0 else (cols - 2 if round else 0)
			var r := k + 1 if k < cols - 1 else (1 if round else k)
			var across: Vector3 = (grid[i][r] as Vector3) - grid[i][l]
			var along: Vector3 = (
				(grid[mini(i + 1, rows - 1)][k] as Vector3) - grid[maxi(i - 1, 0)][k]
			)
			var n := across.cross(along)
			nr.append(n.normalized() if n.length() > 1e-7 else Vector3.UP)
			ur.append(Vector2(step * k, gone))
		norms.append(nr)
		uvs.append(ur)
	for i in range(rows - 1):
		for k in range(cols - 1):
			for v in [[i, k], [i + 1, k + 1], [i, k + 1], [i, k], [i + 1, k], [i + 1, k + 1]]:
				var n: Vector3 = norms[v[0]][v[1]]
				var t: Array = tone.call(v[0], v[1], n)
				st.set_color(Color(t[0], t[1], 0.0, 0.5))
				st.set_uv(uvs[v[0]][v[1]])
				st.set_uv2(Vector2.ZERO)
				st.set_normal(n)
				st.add_vertex(grid[v[0]][v[1]])


func _body(st: SurfaceTool, pts: Array, radii: Array, moss: float, shade := 1.0) -> void:
	## A beast's or a root's rounded length, closed at both ends, a little uneven.
	var line := _smooth(pts, 3)
	var wide := []
	for i in range(line.size()):
		var at := i / 3.0
		var k := mini(int(at), radii.size() - 2)
		wide.append(lerpf(radii[k], radii[k + 1], smoothstep(0.0, 1.0, at - k)))
	kit.tube(st, line, wide, {"moss": moss, "shade": shade, "sides": 10, "cap": true})


func _braid(st: SurfaceTool, way: Array, r: float, thin: float, o := {}) -> Array:
	## Three canes plaited into one as thick as r, thinning to `thin`, thorned. Returns
	## its middle line. o: twist (turns a metre), thorns (a metre), size (of a thorn).
	var line := _smooth(way, 6)
	var side := Vector3.RIGHT
	var gone := 0.0
	var strands := [[], [], []]
	var thick := [[], [], []]
	var size: float = o.get("size", 0.34)
	for i in range(line.size()):
		var t := i / (line.size() - 1.0)
		var fwd: Vector3 = (
			((line[mini(i + 1, line.size() - 1)] as Vector3) - line[maxi(i - 1, 0)]).normalized()
		)
		side = side - fwd * side.dot(fwd)
		if side.length() < 0.1:
			side = fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.BACK)
		side = side.normalized()
		var other := fwd.cross(side)
		var long: float = 0.0 if i == 0 else (line[i] as Vector3).distance_to(line[i - 1])
		gone += long
		var full := lerpf(r, thin, pow(t, 0.85))
		for s in range(3):
			var a := TAU * (s / 3.0 + gone * float(o.get("twist", 0.55)))
			var out := side * cos(a) + other * sin(a)
			# Each strand keeps its own girth, and they part at the tip.
			var apart := 0.52 + 0.5 * smoothstep(0.8, 1.0, t)
			strands[s].append((line[i] as Vector3) + out * full * apart)
			thick[s].append(full * [0.62, 0.53, 0.46][s] * (1.0 - 0.75 * smoothstep(0.85, 1.0, t)))
			if i > 1 and rng.randf() < long * float(o.get("thorns", 2.6)) / 3.0:
				var tilt := (out + fwd * rng.randf_range(-0.2, 0.9)).normalized()
				var root: Vector3 = strands[s][-1]
				_thorn_on(st, root, tilt, fwd, size * rng.randf_range(0.6, 1.25) * full / r)
	for s in range(3):
		var look := {"moss": -0.4, "sides": 7, "shade": [1.15, 0.95, 0.8][s], "cap": true}
		kit.tube(st, strands[s], thick[s], look)
	return line


func _thorn_on(st: SurfaceTool, at: Vector3, out: Vector3, fwd: Vector3, long: float) -> void:
	## A hooked thorn with a broad foot.
	var line := [at, at + out * long * 0.6, at + out * long + fwd * long * 0.3]
	var wide := [long * 0.2, long * 0.1, 0.003]
	kit.tube(st, line, wide, {"moss": -0.4, "sides": 4, "shade": 1.3})


func _bloom(petals: SurfaceTool, hearts: SurfaceTool, at: Vector3, face: Vector3, r: float) -> void:
	## One of her flowers: whorls of cupped petals, no two alike, torn at the rim, with a
	## throat nearly black and a few lit stamens standing in it. Small ones get one whorl.
	var up := face.normalized()
	var side := up.cross(Vector3(0.3, 0.9, 0.2)).normalized()
	var other := up.cross(side)
	var spin := rng.randf() * TAU
	var large := r > 0.2
	var steps := 7 if large else 3
	var across_n := 6 if large else 2
	# [petals, length, how far they stand up]
	var whorls := [[5, 1.05, 0.25], [5, 0.74, 0.62], [3, 0.45, 1.0]] if large else [[5, 1.0, 0.3]]
	for w: Array in whorls:
		for k in range(int(w[0])):
			var uneven := 1.0 if large else 0.3
			var a: float = spin + TAU * k / float(w[0]) + float(w[1]) * 2.0
			a += rng.randf_range(-0.22, 0.22) * uneven
			var out := side * cos(a) + other * sin(a)
			var across := up.cross(out)
			var long: float = r * float(w[1]) * (1.0 + rng.randf_range(-0.28, 0.14) * uneven)
			var stand: float = float(w[2]) + rng.randf_range(-0.2, 0.3) * uneven
			var broad: float = long * rng.randf_range(0.4, 0.58)
			var twist := rng.randf_range(-0.35, 0.35) * uneven
			var wear := rng.randf_range(0.65, 1.1)
			var torn := []  # how much of its length each strip of the petal has kept
			for c in range(across_n + 1):
				torn.append(1.0 - 0.32 * pow(rng.randf(), 1.8) * uneven)
			var rows := []
			for i in range(steps):
				var t := i / (steps - 1.0)
				var wide := broad * sin(PI * (0.08 + 0.66 * t))
				var row := []
				for c in range(across_n + 1):
					var s := 2.0 * c / across_n - 1.0
					var far := t * lerpf(1.0, torn[c], smoothstep(0.55, 1.0, t))
					var p := out * long * far * (1.0 - stand * 0.4)
					# It rises out of the throat and rolls back at the lip; its sides curl in.
					p += up * long * (stand * sqrt(far) - 0.4 * pow(far, 4.0))
					p += up * wide * (0.42 * s * s + twist * s * t)
					row.append(at + p + across * wide * s * (1.0 - 0.15 * s * s))
				rows.append(row)
			for i in range(steps - 1):
				for c in range(across_n):
					var q := [[i, c], [i, c + 1], [i + 1, c + 1], [i + 1, c]]
					for j in [0, 1, 2, 0, 2, 3]:
						var t := float(q[j][0]) / (steps - 1)
						var tint := PLUM.lerp(LILAC, smoothstep(0.3, 0.8, t))
						tint = tint.lerp(PALE, 0.7 * smoothstep(0.78, 1.0, t))
						var vein := 0.72 if int(q[j][1]) % 2 == 1 else 1.0
						petals.set_color(tint * vein * wear * lerpf(0.3, 1.0, float(w[1])))
						petals.set_normal((up + out * 0.5 + Vector3.UP * 0.3).normalized())
						petals.add_vertex(rows[q[j][0]][q[j][1]])
	for k in range(6 if large else 1):
		var lean := (side * cos(k * 2.4) + other * sin(k * 2.4)) * 0.13 * sqrt(k)
		var size := r * (0.035 if large else 0.16)
		kit.rock(hearts, at + (up * 0.42 + lean) * r, Vector3.ONE * size, 1.0, 3 + k, 1.0, 4)


func _bloom_parts(petals: SurfaceTool, hearts: SurfaceTool) -> Array:
	var violet := Color(0.42, 0.31, 0.68)
	var skin: StandardMaterial3D = b.mat("abbess_petal", Color.WHITE, 0.7, violet, 0.05)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pale := Color(0.8, 0.6, 1.0)
	return [[petals, skin], [hearts, b.mat("abbess_heart", pale, 0.6, pale, 1.15)]]


func _antler(st: SurfaceTool, xf: Transform3D, hand: float) -> void:
	## A red stag's antler, one metre of beam from its burr at the origin: it leaves along
	## +y, sweeps to `hand` and back in, with brow, bay and tray tines and a crown.
	var beam := []
	for p: Array in [[0, 0, 0], [0.16, 0.2, -0.05], [0.33, 0.48, -0.1], [0.33, 0.78, -0.05]]:
		beam.append(Vector3(float(p[0]) * hand, p[1], p[2]))
	beam.append(Vector3(0.24 * hand, 1.0, 0.03))
	var line := _smooth(beam, 3)
	kit.tube(st, _seat(xf, line), _grow(line, 0.066, 0.042), {"sides": 7, "cap": true})
	kit.tube(st, _seat(xf, [Vector3.ZERO, Vector3(0, 0.035, 0)]), [0.1, 0.08], {"sides": 8})
	var tines := [[1, 0.34, 0.1], [3, 0.26, 0.1], [7, 0.3, 0.12], [10, 0.26, 0.3], [12, 0.3, 0.5]]
	for t: Array in tines:
		var root: Vector3 = line[int(t[0])]
		var inward := -0.35 if int(t[0]) > 9 else 0.15
		var tip := root + Vector3(inward * hand * 0.5, float(t[2]) + 0.08, float(t[1]))
		var bend := root.lerp(tip, 0.55) - Vector3(0, 0.05, 0)
		kit.tube(st, _seat(xf, [root, bend, tip]), [0.046, 0.034, 0.006], {"sides": 5})
	var fork: Vector3 = line[-1]
	for s: float in [-0.16, 0.14]:
		var tip := fork + Vector3(s, 0.26, 0.05)
		var line_up := _seat(xf, [fork, fork.lerp(tip, 0.5), tip])
		kit.tube(st, line_up, [0.042, 0.03, 0.005], {"sides": 5})


func _seat(xf: Transform3D, pts: Array) -> Array:
	return pts.map(func(p: Vector3) -> Vector3: return xf * p)


# --- the strangled oak ------------------------------------------------------


func thorn(entry: Dictionary) -> Array:
	## What a landmark maker returns: [parts, shape, its place].
	_start(entry["pos"][0], entry["pos"][1], 611)
	var lay: Dictionary = place["thorn"]
	var bole: SurfaceTool = kit.begin()
	var torn: SurfaceTool = kit.begin()
	var cane: SurfaceTool = kit.begin()
	var petals: SurfaceTool = kit.begin()
	var hearts: SurfaceTool = kit.begin()
	var hide: SurfaceTool = kit.begin()
	var bone: SurfaceTool = kit.begin()
	var folk: SurfaceTool = kit.begin()
	var halves := [_leaning(lay["left"]), _leaning(lay["right"])]
	_split_half(bole, torn, halves[0], lay["left"], 1.66, 4.58)
	_split_half(bole, torn, halves[1], lay["right"], -1.36, 1.5)
	_dead_limbs(bole, halves, lay)
	_stag(hide, bone, lay["stag"], lay["stag_body"])
	_hung_kern(folk, lay["kern"])
	var pike: Array = lay["spear"]
	_spear(bole, bone, Vector3(pike[0], pike[1], pike[2]), Vector3(pike[3], pike[4], pike[5]))
	_strangle(cane, halves, lay)
	for root: Array in lay["roots"]:
		_creeping_root(cane, deg_to_rad(root[0]), root[1], root[2])
	for f: Array in lay["blooms"]:
		var at := Vector3(f[0], f[1], f[2])
		var face: Vector3 = Vector3(at.x * 0.35, 0.55, 1.0) + elk._jog(0.45)
		_bloom(petals, hearts, at, face, f[3])
	var parts := [
		[bole, _paint("strangled_oak")],
		[torn, kit.solid_mat("torn_wood", ELK.FRESH)],
		[cane, _paint("abbess_cane")],
		[hide, _paint("caught_hide")],
		[bone, _paint("cast_antler")],
		[folk, kit.cloth_mat()]
	]
	parts.append_array(_bloom_parts(petals, hearts))
	return [_turned(parts), b._cyl(THORN_BLOCK, 2.4), Vector3(0, 1.0, 0)]


func _leaning(half: Dictionary) -> Callable:
	## Where the middle of one half of the split bole is at a height, and how thick.
	var lean: Array = half["lean"]
	var tall: float = half["tall"]
	return func(y: float) -> Array:
		var t := clampf(y / tall, 0.0, 1.2)
		var bend := pow(t, 1.5)
		var at := Vector3(float(lean[0]) * bend, y, -0.3 + float(lean[1]) * bend)
		return [at, 1.16 * lerpf(1.0, 0.64, t) + 0.55 * exp(-maxf(y, 0.0) * 2.2)]


func _split_half(
	st: SurfaceTool, torn: SurfaceTool, middle: Callable, half: Dictionary, a0: float, a1: float
) -> void:
	## Half a hollow bole: bark-bare outside, dark inside, ragged at the head.
	const OUTER := 22
	const INNER := 10
	const ROWS := 15
	var tall: float = half["tall"]
	var heads := []
	for k in range(OUTER):
		var u := k / (OUTER - 1.0)
		var jag: float = elk.lumps.get_noise_2d(k * 1.9 + a0 * 9.0, 3.0)
		heads.append(tall * (1.0 - 0.3 * u * (1.0 - u) * 2.0 + 0.3 * jag))
	var grid := []
	for i in range(ROWS):
		var t := i / (ROWS - 1.0)
		var row := []
		for k in range(OUTER + INNER):
			var inside := k >= OUTER
			var u := (k - OUTER + 0.5) / INNER if inside else k / (OUTER - 1.0)
			if inside:
				u = 1.0 - u
			var a := lerpf(a0, a1, u)
			var head: float = heads[clampi(roundi(u * (OUTER - 1)), 0, OUTER - 1)]
			var y := lerpf(-0.5, head, t)
			var on: Array = middle.call(y)
			var flute := 0.1 * sin(a * 5.0 + y * 0.35) + 0.05 * sin(a * 11.0 - y * 0.8)
			flute += 0.2 * float(elk.lumps.get_noise_3d(cos(a) * 1.6, y * 0.6, sin(a) * 1.6 + a0))
			var r := float(on[1]) * (1.0 + flute)
			if inside:
				r = maxf(r - 0.34, 0.2)
			row.append((on[0] as Vector3) + Vector3(cos(a), 0, -sin(a)) * r)
		row.append(row[0])
		grid.append(row)
	# The head closes over the thickness of the shell.
	var shut := []
	for k in range(OUTER + INNER + 1):
		var u := (k % (OUTER + INNER)) / (OUTER - 1.0)
		if k % (OUTER + INNER) >= OUTER:
			u = 1.0 - (k - OUTER + 0.5) / INNER
		var near: Vector3 = grid[-1][clampi(roundi(u * (OUTER - 1)), 0, OUTER - 1)]
		var back := clampi(OUTER + int((1.0 - u) * INNER), OUTER, OUTER + INNER - 1)
		var far: Vector3 = grid[-1][back]
		shut.append(near.lerp(far, 0.5) - Vector3(0, 0.08, 0))
	grid.append(shut)
	var tone := func(i: int, k: int, n: Vector3) -> Array:
		var inside := k >= OUTER and k < OUTER + INNER
		var low := 1.0 - smoothstep(0.0, 4.0, float(i))
		var edge := k in [0, OUTER - 1, OUTER + INNER]
		var shade := 0.3 if inside else (1.25 if edge else 1.0)
		return [0.62 * low + 0.12 * maxf(n.y, 0.0), shade * (0.8 + 0.2 * (1.0 - low))]
	_sheet(st, grid, tone)
	for k in range(OUTER):
		if rng.randf() < 0.8:
			var p: Vector3 = (grid[ROWS - 1][k] as Vector3).lerp(shut[k], 0.4)
			var tip := p + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.2, 0.85), 0)
			elk._spike(torn if k % 3 == 0 else st, p - Vector3(0, 0.25, 0), tip, 0.085)
	# The long tear down each edge, paler than the weathered face.
	for k: int in [0, OUTER - 1]:
		for i in range(3, ROWS - 1):
			if rng.randf() < 0.7:
				var p: Vector3 = grid[i][k]
				var q: Vector3 = (grid[i + 1][k] as Vector3) + elk._jog(0.16)
				elk._spike(torn, p, q + Vector3(0, 0.25, 0.05), 0.06)


func _dead_limbs(st: SurfaceTool, halves: Array, lay: Dictionary) -> void:
	## The stumps of its great limbs, bare as antlers.
	var none: SurfaceTool = kit.begin()
	var o := {"heart": Vector3.ZERO, "tall": 5.0, "wood": st, "cards": none}
	o.merge({"tints": kit.RUSSET, "leaves": 0.0, "moss": 0.0, "no_twigs": true})
	for limb: Array in lay["limbs"]:
		var on: Array = halves[int(limb[0])].call(float(limb[1]))
		var way := Vector3(limb[2], limb[3], limb[4]).normalized()
		var from: Vector3 = (on[0] as Vector3) + Vector3(way.x, 0, way.z) * float(on[1]) * 0.7
		kit._limb(o, from, way, float(limb[5]), float(limb[6]), 2)


func _strangle(st: SurfaceTool, halves: Array, lay: Dictionary) -> void:
	## Her canes. "coils": [half, from, to, angle, turns, thickness, how far it stands off]
	## wind up the bole; "canes" are lines of their own, [thickness, tip, [x, y, z]s].
	for c: Array in lay["coils"]:
		var half: Callable = halves[int(c[0])]
		var off: float = c[6]
		var steps := 5 + int(absf(c[4]) * 7.0)
		var way := []
		for i in range(steps):
			var t := i / (steps - 1.0)
			var on: Array = half.call(lerpf(c[1], c[2], t))
			var a: float = deg_to_rad(c[3]) + TAU * float(c[4]) * t
			way.append(on[0] + Vector3(cos(a), 0, -sin(a)) * (float(on[1]) * 1.04 + off))
		# It lets go at the head and curls over like a fern.
		var last: Vector3 = way[-1]
		var go := (last - (way[-2] as Vector3)).normalized() + Vector3.UP * 0.7
		way.append(last + go * 0.45)
		way.append(last + go * 0.75 + Vector3(go.x, -0.05, go.z) * 0.3)
		way.append(last + go * 0.7 + Vector3(go.x, -0.5, go.z) * 0.55)
		_braid(st, way, c[5], float(c[5]) * 0.3)
	for c: Array in lay["canes"]:
		var way := []
		for p: Array in c[2]:
			way.append(Vector3(p[0], p[1], p[2]))
		_braid(st, way, c[0], c[1], {"twist": 0.45 + 0.05 / float(c[0])})


func _creeping_root(st: SurfaceTool, a: float, long: float, r: float) -> void:
	## A root of hers: knee high at the bole, a ridge a foot passes over past the block.
	var way := []
	var bend := rng.randf_range(-0.5, 0.5)
	var phase := rng.randf() * TAU
	var steps := 12
	var out := Vector3.ZERO
	for i in range(steps):
		var t := i / (steps - 1.0)
		var far := lerpf(0.95, long, t)
		var heading := a + bend * t + 0.16 * sin(t * 7.0 + phase)
		out = Vector3(cos(heading), 0, -sin(heading)) * far
		var thick := lerpf(r, 0.05, t)
		var high := lerpf(r * 2.6, WALK_OVER, smoothstep(0.95, THORN_BLOCK - 0.15, far))
		way.append(_grounded(out, high * lerpf(1.0, 0.5, t * t) - thick))
	var line := _smooth(way, 2)
	var radii := _grow(line, r, 0.05)
	radii[-1] = 0.01
	kit.tube(st, line, radii, {"moss": -0.3, "sides": 7, "shade": 1.1})
	# A second strand plaited over it as far as the block.
	var wrap := []
	for i in range(int(line.size() * 0.5)):
		var p: Vector3 = line[i]
		var side := p.normalized().cross(Vector3.UP)
		var w := float(radii[i])
		wrap.append(p + side * sin(i * 0.9) * w * 0.9 + Vector3.UP * cos(i * 0.9) * w * 0.35)
	kit.tube(st, wrap, _grow(wrap, r * 0.6, 0.03), {"moss": -0.4, "sides": 6, "shade": 0.9})


func _stag(hide: SurfaceTool, bone: SurfaceTool, at: Array, body: Array) -> void:
	## A moss stag hauled up on its hind legs as it fought her, head thrown back. body:
	## [moss, shade, radii, points] a part, in the beast's own metres, x the way it faces.
	var size: float = at[4]
	var turned := Basis(Vector3.UP, float(at[3])).scaled(Vector3.ONE * size)
	var xf := Transform3D(turned, Vector3(at[0], at[1], at[2]))
	for part: Array in body:
		var pts := []
		for q: Array in part[3]:
			pts.append(xf * Vector3(q[0], q[1], q[2]))
		var radii: Array = part[2].map(func(r: float) -> float: return r * size)
		_body(hide, pts, radii, part[0], part[1])
	for s: float in [-1.0, 1.0]:
		var head := Basis(Vector3(0, 0, 1), 0.5) * Basis(Vector3.UP, PI * 0.5)
		_antler(bone, xf * Transform3D(head, Vector3(0.6, 2.55, s * 0.045)), -s)


func _hung_kern(folk: SurfaceTool, at: Array) -> void:
	## One of the Kern, lifted off his feet, his face to the sky.
	var hung := Basis(Vector3(0, 0, 1), float(at[4])) * Basis(Vector3.UP, PI + float(at[3]))
	var look := {"hem": 0.68, "nod": -0.45, "hair": "brown", "beard": 0.0, "mantle": WOAD}
	look["reach"] = [[-0.5, 0.4, -0.06], [0.42, 0.5, -0.06], [-0.6, 0.48, -0.1], [0.46, 0.65, -0.1]]
	kern(folk, Transform3D(hung.scaled(Vector3.ONE * 1.15), Vector3(at[0], at[1], at[2])), look, 8)
	# His targe has rolled to the foot of the thorn.
	_targe(folk, Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(at[5], 0.34, at[6])))


func kern(folk: SurfaceTool, at: Transform3D, look: Dictionary, seed_i: int) -> void:
	## A dead man in a saffron tunic, pale in the face and hands. look.reach: both wrists,
	## then where each hand points, from his chest.
	var drawn: SurfaceTool = kit.begin()
	drawn.set_uv(Vector2.ZERO)  # the figures have none, what lies round them does
	look.merge({"pose": "stand", "does": "reach", "kirtle": SAFFRON, "head": "bare"})
	look.merge({"hose": Color(0.16, 0.125, 0.095), "bare_arms": true})
	var who := Dead.new()
	who.frame = at
	who.draw(drawn, look, seed_i)
	var arr := drawn.commit_to_arrays()
	var skin: Color = PEOPLE.SKIN
	for i in range((arr[Mesh.ARRAY_COLOR] as PackedColorArray).size()):
		var c: Color = arr[Mesh.ARRAY_COLOR][i]
		if (
			absf(c.g - c.r * skin.g / skin.r) + absf(c.b - c.r * skin.b / skin.r)
			< 0.012 * c.r + 0.004
		):
			arr[Mesh.ARRAY_COLOR][i] = WAN * (c.r / skin.r)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	folk.append_from(mesh, 0, Transform3D())


func _targe(cloth: SurfaceTool, xf: Transform3D) -> void:
	## A round shield of hide on boards, face along +y: its boss and rim of dull iron.
	var hide := Color(0.075, 0.038, 0.02)
	var rings := [[0.0, 0.42, IRON], [0.03, 0.42, IRON], [0.035, 0.38, IRON]]
	rings.append_array([[0.035, 0.375, hide], [0.07, 0.24, hide * 1.35]])
	rings.append_array([[0.08, 0.1, hide * 1.5], [0.085, 0.095, IRON], [0.12, 0.06, IRON * 1.5]])
	rings.append([0.13, 0.005, IRON * 2.0])
	kit.lathe(cloth, xf, rings, {"sides": 22})


func _spear(pole: SurfaceTool, metal: SurfaceTool, foot: Vector3, tip: Vector3) -> void:
	## A light ash shaft and a leaf of iron worn bright.
	kit.tube(pole, [foot, foot.lerp(tip, 0.5), tip], [0.034, 0.034, 0.027], {"sides": 6})
	var way := (tip - foot).normalized()
	var leaf := [tip, tip + way * 0.16, tip + way * 0.5]
	kit.tube(metal, leaf, [0.035, 0.075, 0.004], {"sides": 4, "shade": 1.1})


# --- the glade --------------------------------------------------------------


func build(holder: Node) -> void:
	_veteran(holder)
	_floor(holder)
	_glow(holder)


func _stand(holder: Node, name: String, parts: Array, shapes: Array, shadows := true) -> void:
	var at := Transform3D(Basis(), b.w3(home.x, home.y, base))
	var mesh: Mesh = kit.save(_turned(parts), name.to_snake_case())
	var first: Shape3D = null if shapes.is_empty() else shapes[0][0]
	var where := Transform3D() if shapes.is_empty() else Transform3D(Basis(), shapes[0][1])
	var node: Node3D = b._prop_body(holder, name, mesh, at, first, where)
	for more: Array in shapes.slice(1):
		var cs := CollisionShape3D.new()
		cs.shape = more[0]
		cs.position = more[1]
		b.add(node, cs, "Shape%d" % node.get_child_count())
	if not shadows:
		(node.get_node("Mesh") as GeometryInstance3D).cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)


func _veteran(holder: Node) -> void:
	## Squat, hollow and alive: thicker through than a man is tall, bossed like poured wax.
	var lay: Dictionary = place["oak"]
	_start(lay["pos"][0], lay["pos"][1], 340)
	var bark: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var bone: SurfaceTool = kit.begin()
	var girth: float = lay["girth"]
	var tall: float = lay["tall"]
	_hollow_bole(bark, girth, tall, lay["hollow"])
	for r: Array in lay["roots"]:
		_great_root(bark, leaves, deg_to_rad(r[0]), r[1], r[2], girth)
	var crown := {"heart": Vector3(0, tall + 0.6, 0), "tall": 9.0, "wood": bark, "cards": leaves}
	crown.merge({"tints": [Color(0.3, 0.33, 0.14), Color(0.38, 0.35, 0.16)], "leaves": 0.8})
	(crown["tints"] as Array).append_array([Color(0.24, 0.28, 0.13), Color(0.42, 0.31, 0.18)])
	crown["moss"] = 0.75
	for l: Array in lay["limbs"]:
		var a := deg_to_rad(l[0])
		var way := Vector3(cos(a), l[1], -sin(a)).normalized()
		var from := Vector3(cos(a), 0, -sin(a)) * girth * 0.55 + Vector3.UP * (tall - float(l[4]))
		# A knuckle where it was lopped long ago, and what has grown from it since.
		kit.rock(bark, from + way * 0.3, Vector3.ONE * float(l[3]) * 1.7, 0.6, rng.randi(), 1.0, 12)
		kit._limb(crown, from, way, l[2], l[3], 2)
		kit._limb(crown, from + way * 0.3, (way + elk._jog(0.8)).normalized(), l[2] * 0.6, 0.12, 2)
	for a: Array in lay["antlers"]:
		_trophy(bone, a, girth)
	var parts := [[bark, _paint("veteran_bark")], [bone, _paint("old_antler")], [leaves, _fronds()]]
	_stand(holder, "VeteranOak", parts, [[b._cyl(girth * 1.25, 4.0), Vector3(0, 1.4, 0)]])


func _bole_radius(a: float, y: float, girth: float, tall: float) -> float:
	## Waisted, buttressed where it meets the ground, swollen under the crown, bossed.
	var over := maxf(y - _floor_y(Vector3(cos(a), 0, -sin(a)) * girth * 1.3), -0.3)
	var ridge := pow(absf(sin(a * 3.5 + 0.6)), 1.6)
	var flare := 0.62 * exp(-over * 1.3) * (0.35 + 0.85 * ridge)
	var r := 1.0 + flare + 0.16 * smoothstep(0.6, 1.0, y / tall)
	r += 0.07 * sin(a * 9.0 + y * 0.5) * exp(-over * 0.4)
	var boss: float = elk.lumps.get_noise_3d(cos(a) * 1.9, y * 0.75, sin(a) * 1.9 + 5.0)
	r += 0.3 * maxf(boss, 0.0) + 0.12 * boss
	r += 0.1 * float(elk.lumps.get_noise_3d(cos(a) * 5.0, y * 2.2, sin(a) * 5.0))
	return girth * r


func _hollow_bole(st: SurfaceTool, girth: float, tall: float, hollow: Array) -> void:
	## hollow: [angle in degrees, height of its middle over the ground, half width, half
	## height].
	const ROWS := 30
	const ROUND := 72
	var facing := deg_to_rad(hollow[0])
	var sill := _floor_y(Vector3(cos(facing), 0, -sin(facing)) * girth * 1.3)
	var mouth := func(a: float, y: float) -> float:
		var across := angle_difference(facing, a) * girth / float(hollow[2])
		var up := (y - sill - float(hollow[1])) / float(hollow[3])
		across *= 1.0 + 0.3 * maxf(up, -0.3)  # narrower toward its head
		up *= 1.0 if up > 0.0 else 0.55  # and open to the ground
		return sqrt(across * across + up * up)
	var grid := []
	var deep := []
	for i in range(ROWS + 1):
		var t := float(i) / ROWS
		var row := []
		var dark := []
		for k in range(ROUND + 1):
			var a := TAU * (k % ROUND) / ROUND
			var low := _floor_y(Vector3(cos(a), 0, -sin(a)) * girth * 1.5) - 0.5
			var y := lerpf(low, tall, t)
			var r := _bole_radius(a, y, girth, tall)
			var d: float = mouth.call(a, y)
			r += 0.2 * exp(-pow((d - 1.2) / 0.28, 2.0))  # the callus it has rolled round the wound
			r *= lerpf(0.6, 1.0, smoothstep(0.72, 1.0, d))
			row.append(Vector3(cos(a) * r, y, -sin(a) * r))
			dark.append(Vector2(smoothstep(0.7, 1.08, d), smoothstep(1.2, 2.3, d)))
		grid.append(row)
		deep.append(dark)
	# A broken, sunken crown between the limbs.
	for share: float in [0.7, 0.3, 0.0]:
		var row := []
		var dark := []
		for p: Vector3 in grid[ROWS]:
			row.append(Vector3(p.x * share, tall + 0.25 * sin(share * 4.0), p.z * share))
			dark.append(Vector2(0.5 + 0.5 * share, 1.0))
		grid.append(row)
		deep.append(dark)
	_sheet(
		st,
		grid,
		func(i: int, k: int, n: Vector3) -> Array:
			var open: Vector2 = deep[i][k]  # out of the hollow, and clear of its lip
			var damp := 1.0 - smoothstep(3.0, 14.0, float(i))
			var moss := 0.27 + 0.06 * damp + 0.34 * maxf(n.y, 0.0) + 0.14 * sin(k * 0.45 + i * 0.3)
			return [moss * open.y, lerpf(0.02, 1.0, open.x * open.x)]
	)
	# The root it grew across its own doorway.
	var step := []
	for k in range(7):
		var a := facing + lerpf(-0.62, 0.62, k / 6.0)
		var p := Vector3(cos(a), 0, -sin(a)) * girth * (1.62 + 0.05 * sin(k * 2.0))
		step.append(_grounded(p, 0.1 + 0.05 * sin(k * 1.7)))
	_body(st, step, [0.24, 0.17, 0.19, 0.25], 0.35)


func _great_root(
	st: SurfaceTool, ferns: SurfaceTool, a: float, long: float, r: float, girth: float
) -> void:
	## Spills down the bank like a slow river and dives at the edge of the floor.
	var way := []
	var thick := []
	var phase := rng.randf() * TAU
	const STEPS := 15
	for i in range(STEPS):
		var t := i / (STEPS - 1.0)
		var heading := a + 0.2 * sin(t * 5.5 + phase) * smoothstep(0.1, 0.5, t)
		var p := Vector3(cos(heading), 0, -sin(heading)) * lerpf(girth * 0.85, long, t)
		var w := lerpf(r, r * 0.26, pow(t, 0.8)) * (1.0 + 0.13 * sin(i * 2.3 + phase))
		var high := w * lerpf(1.9, 0.9, t) + 0.65 * r * exp(-t * 9.0)
		var at := _plan(p)
		# Low enough to step over by the time it reaches the floor.
		high = lerpf(WALK_OVER, high, smoothstep(0.1, 1.3, wood._floor_sd(at.x, at.y)))
		way.append(_grounded(p, high - w))
		thick.append(w)
	var line := _smooth(way, 3)
	var wide := []
	for i in range(line.size()):
		wide.append(lerpf(thick[i / 3], thick[mini(i / 3 + 1, STEPS - 1)], (i % 3) / 3.0))
	kit.tube(st, line, wide, {"moss": 0.5, "moss_end": 0.4, "sides": 11})
	for k in range(3):  # lesser roots leave it
		var i := 9 + k * 7
		var from: Vector3 = line[i]
		var go := ((line[i + 2] as Vector3) - from) * Vector3(1, 0, 1)
		go = go.normalized().rotated(Vector3.UP, 0.75 if k % 2 == 0 else -0.75)
		var fork := [from]
		for j in range(1, 5):
			var p := from + go.rotated(Vector3.UP, 0.12 * j) * j * 0.45
			var at := _plan(p)
			var high := lerpf(0.03, 0.12, smoothstep(0.1, 1.0, wood._floor_sd(at.x, at.y)))
			fork.append(_grounded(p, high * (1.0 - j * 0.24) - 0.03))
		var w := float(wide[i]) * 0.55
		kit.tube(st, fork, [w, w * 0.8, w * 0.55, w * 0.35, 0.015], {"moss": 0.65, "sides": 6})
	for k in range(5):
		var p: Vector3 = line[rng.randi_range(3, 26)]
		var off := Vector3(rng.randf_range(-0.3, 0.3), -0.05, rng.randf_range(-0.3, 0.3))
		_fern(ferns, p + off, 0.5)


func _trophy(bone: SurfaceTool, a: Array, girth: float) -> void:
	## [angle, height, size, tilt]: a stag's skull plate nailed to the bole, both antlers
	## still on it and lying back against the bark.
	var round := deg_to_rad(a[0])
	var out := Vector3(cos(round), 0, -sin(round))
	var bole := _bole_radius(round, a[1], girth, place["oak"]["tall"])
	var lie := Basis(Vector3.UP.cross(out), Vector3.UP, out).rotated(out, float(a[3]))
	var xf := Transform3D(
		lie.scaled(Vector3.ONE * float(a[2])), out * (bole + 0.06) + Vector3.UP * float(a[1])
	)
	# Brow, face and muzzle.
	var skull := _seat(xf, [Vector3(0, 0.06, 0), Vector3(0, -0.16, 0.06), Vector3(0, -0.42, 0.05)])
	kit.tube(bone, skull, [0.13 * a[2], 0.11 * a[2], 0.05 * a[2]], {"sides": 7, "cap": true})
	for hand: float in [-1.0, 1.0]:
		var flat := Basis(Vector3(0, 0, 1), -0.42 * hand) * Basis.from_scale(Vector3(1, 1, 0.3))
		_antler(bone, xf * Transform3D(flat, Vector3(0.08 * hand, 0.04, 0.04)), hand)


func _fern(st: SurfaceTool, at: Vector3, size: float) -> void:
	for k in range(7):
		var a := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var long := size * rng.randf_range(0.75, 1.15)
		var look := {"cell": kit.FERN, "w": long * 0.6, "h": long, "droop": long * 0.35, "segs": 3}
		look["tint"] = Color(0.25, 0.33, 0.13).lerp(Color(0.34, 0.35, 0.16), rng.randf())
		look.merge({"normal": (Vector3.UP + out * 0.4).normalized(), "root": 0.35})
		var up := (out + Vector3.UP * rng.randf_range(0.6, 1.0)).normalized()
		kit.card(st, at, up, out.cross(Vector3.UP), look)


func _boulders(holder: Node, greens: SurfaceTool) -> void:
	## One great stone and its litter, close enough together to be walked round as one.
	var stone: SurfaceTool = kit.begin()
	var shapes := []
	for s: Array in place["boulders"]:
		var at := _local(s[0], s[1])
		var size := Vector3(s[2], s[3], s[2] * 0.82)
		_split_stone(stone, at + Vector3.UP * size.y * 0.1, size, float(s[4]), int(s[5]))
		if s[2] > 0.5:
			shapes.append([b._cyl(float(s[2]) * 0.93, 2.0), at + Vector3.UP * 0.6])
		for k in range(3 if s[2] > 0.5 else 1):
			var a := rng.randf() * TAU
			var p := at + Vector3(cos(a), 0, sin(a)) * float(s[2]) * 0.98
			_fern(greens, _grounded(p), rng.randf_range(0.35, 0.6))
	_stand(holder, "GladeBoulders", [[stone, _paint("split_stone")]], shapes)


func _split_stone(st: SurfaceTool, at: Vector3, r: Vector3, moss: float, seed_i: int) -> void:
	## Hard faces: bare grey flanks, the upper ones lit, moss only where it can lie. The
	## great one has one broad calm face toward the camera, and the carving on it.
	var raw: SurfaceTool = kit.begin()
	kit.rock(raw, at, r, 0.0, seed_i, 1.0, 20, true)
	var arr := raw.commit_to_arrays()
	var great := r.x > 1.2
	var out := Vector3(0.66, 0.42, 0.66).normalized()
	var right := Vector3.UP.cross(out).normalized()
	var face := Transform3D(Basis(right, out.cross(right), out), at + out * 0.72)
	var spots: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var tones := PackedColorArray()
	for i in range(0, spots.size(), 3):
		var on_face := great
		for j in range(i, i + 3):
			var over := face.affine_inverse() * spots[j]
			if great and over.z > -0.03:
				spots[j] -= out * over.z
			on_face = on_face and over.z > -0.03
		var n := (spots[i + 2] - spots[i]).cross(spots[i + 1] - spots[i]).normalized()
		for j in range(i, i + 3):
			var p := spots[j]
			arr[Mesh.ARRAY_NORMAL][j] = n
			var up := smoothstep(0.45, 0.85, n.y)
			# The west is where the last light comes from; damp darkens the foot.
			var light := 0.6 + 0.4 * up + 0.25 * maxf(-n.x, 0.0)
			if on_face:
				var q := face.affine_inverse() * p
				arr[Mesh.ARRAY_TEX_UV][j] = Vector2(q.x, q.y)
				light = 0.9
				up = 0.9 * smoothstep(0.62, 0.95, q.y)  # moss hangs over its brow
			light *= lerpf(0.6, 1.0, smoothstep(0.0, 0.5 * r.y, p.y - at.y + 0.3 * r.y))
			tones.append(Color(moss * up, light, 0.0, 0.5))
	arr[Mesh.ARRAY_VERTEX] = spots
	arr[Mesh.ARRAY_COLOR] = tones
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.append_from(mesh, 0, Transform3D())
	if great:
		for cut: Array in place["carving"]:
			# The lit lower lip of the groove, then the groove.
			_carve(st, face * Transform3D(Basis(), Vector3(0.012, -0.028, 0.006)), cut, 1.0)
			_carve(st, face * Transform3D(Basis(), Vector3(0, 0, 0.012)), cut, 0.16)


func _carve(st: SurfaceTool, face: Transform3D, cut: Array, shade: float) -> void:
	## cut: [width, [x, y], ...] in metres on the stone's face; a single point is a cup.
	st.set_color(Color(0.0, shade, 0.0, 0.5))
	st.set_normal(face.basis.z)
	st.set_uv2(Vector2.ZERO)
	var wide: float = float(cut[0]) * 0.5
	for i in range(1, cut.size()):
		var p := Vector2(cut[i][0], cut[i][1])
		var q := Vector2(cut[mini(i + 1, cut.size() - 1)][0], cut[mini(i + 1, cut.size() - 1)][1])
		var side := (q - p).normalized().orthogonal() * wide
		var flat := [p + side, q + side, q - side, p + side, q - side, p - side]
		for k in range(8):
			flat.append_array([p, p + Vector2.from_angle(-k * TAU / 8) * wide])
			flat.append(p + Vector2.from_angle(-(k + 1) * TAU / 8) * wide)
		for v: Vector2 in flat:
			st.set_uv(v)
			st.add_vertex(face * Vector3(v.x, v.y, 0))


func _local(x: float, y: float) -> Vector3:
	return _grounded(Vector3(x - home.x, 0, home.y - y))


func _floor(holder: Node) -> void:
	## The boulders, and in one mesh that casts no shade all that is flat or ankle high.
	var mid: Array = place["boulders"][0]
	_start(mid[0], mid[1], 515, Basis())
	var earth: SurfaceTool = kit.begin()
	var water: SurfaceTool = kit.begin()
	var greens: SurfaceTool = kit.begin()
	_boulders(holder, greens)
	_wallow(earth, water, greens)
	for m: Array in place["moss"]:
		# Cushions of every size grown into one another, fewer toward the rim.
		for k in range(int(16.0 * float(m[2]))):
			var a := rng.randf() * TAU
			var far := pow(rng.randf(), 0.7) * 1.2
			var p := _local(m[0], m[1]) + Vector3(cos(a) * m[2], 0, sin(a) * m[3]) * far
			var size := rng.randf_range(0.14, 0.5) * (1.25 - 0.75 * far)
			_moss_mat(earth, p, Vector3(size, rng.randf_range(0.045, 0.06), size * 0.8), 1.0)
	for m: Array in place["beds"]:
		_moss_mat(earth, _local(m[0], m[1]), Vector3(m[2], WALK_OVER, m[2] * 0.72), 1.0, true)
	for f: Array in place["ferns"]:
		for k in range(int(f[2])):
			var p: Vector3 = _local(f[0], f[1]) + elk._jog(float(f[3]) * sqrt(rng.randf()))
			_fern(greens, _grounded(p), rng.randf_range(0.35, 0.8))
	var parts := [[earth, _paint("glade_earth")], [water, _paint("wallow_water")]]
	parts.append([greens, _fronds()])
	_stand(holder, "GladeFloor", parts, [], false)


func _wallow(mud: SurfaceTool, water: SurfaceTool, reeds: SurfaceTool) -> void:
	## Where the stags roll: a skin of black water in a kneaded lip of mud, no deeper than
	## a hoof. "wallow": puddles [x, y, r] run together; reeds [x, y, blades, spread]; tracks.
	var lay: Dictionary = place["wallow"]
	var mid := _local(lay["puddles"][0][0], lay["puddles"][0][1])
	const ROUND := 56
	# From the dry ground in: [share of the way out, height over the ground, shade].
	var bank := [[1.5, -0.04, 0.8], [1.36, 0.02, 0.85], [1.2, 0.058, 1.0], [1.08, 0.05, 0.75]]
	bank.append_array([[1.0, 0.02, 0.3], [0.9, -0.01, 0.2]])
	var lip := []
	var pool := []
	for ring: Array in bank + [[0.99, 0.02], [0.5, 0.02], [0.0, 0.02]]:
		var row := []
		for k in range(ROUND + 1):
			var a := TAU * (k % ROUND) / ROUND
			var way := Vector2(cos(a), sin(a))
			var far := 0.0
			for c: Array in lay["puddles"]:  # where a ray leaves the last puddle it crosses
				var to := Vector2(float(c[0]) - home.x - mid.x, float(c[1]) - home.y + mid.z)
				var miss: float = float(c[2]) * float(c[2]) - pow(to.cross(way), 2.0)
				if miss > 0.0:
					far = maxf(far, to.dot(way) + sqrt(miss))
			far *= 1.0 + 0.3 * float(elk.lumps.get_noise_2d(way.x * 3.0, way.y * 3.0))
			var p := mid + Vector3(way.x, 0, -way.y) * (far * float(ring[0]))
			var clod: float = elk.lumps.get_noise_2d(p.x * 6.0, p.z * 6.0) * 0.022
			row.append(_grounded(p, float(ring[1]) + (clod if ring.size() > 2 else 0.0)))
		(lip if ring.size() > 2 else pool).append(row)
	_sheet(mud, lip, func(i: int, _k: int, _n: Vector3) -> Array: return [0.0, bank[i][2]])
	_sheet(water, pool, func(_i: int, _k: int, _n: Vector3) -> Array: return [-0.5, 1.0])
	# The sky lies in it in a few bright slivers, level across the view.
	for g: Array in lay["glints"]:
		var size := Vector3(g[2], 0.04, float(g[2]) * 0.2)
		_moss_mat(water, _local(g[0], g[1]), size, 1.0, false, PI * 0.25)
	for t: Array in lay["tracks"]:
		var from := Vector2(t[0], t[1])
		var go := (Vector2(t[2], t[3]) - from).normalized()
		for k in range(int(from.distance_to(Vector2(t[2], t[3])) / 0.42)):
			var aside := (0.17 if k % 2 else -0.17) * rng.randf_range(0.5, 1.5)
			var spot := from + go * (k * 0.42) - home + go.orthogonal() * aside
			elk._hoof(water, spot, go.rotated(rng.randf_range(-0.4, 0.4)), _grounded.bind(0.045))
	for t: Array in lay["reeds"]:
		for k in range(int(t[2])):
			var at: Vector3 = _local(t[0], t[1]) + elk._jog(float(t[3]) * rng.randf())
			var size := rng.randf_range(0.45, 1.15)
			var look := {"cell": kit.RUSH, "w": size * 0.75, "h": size, "normal": Vector3.UP}
			look["tint"] = Color(0.22, 0.235, 0.13).lerp(Color(0.33, 0.28, 0.18), rng.randf())
			look["root"] = 0.3
			var up: Vector3 = (Vector3.UP * 3.0 + elk._jog(1.0)).normalized()
			kit.card(reeds, _grounded(at, -0.05), up, elk._jog(1.0) * Vector3(1, 0, 1), look)


func _moss_mat(
	st: SurfaceTool, at: Vector3, r: Vector3, shade: float, bed := false, yaw := -1.0
) -> void:
	## A low cushion whose edge sinks into the ground, r.y high; a bed is pressed in at its middle.
	var steps := 3 if r.x < 0.5 else 6
	var round := 8 if r.x < 0.5 else 26
	yaw = rng.randf() * TAU if yaw < 0.0 else yaw
	var grid := []
	for i in range(steps + 1):
		var t := 1.0 - float(i) / steps
		var row := []
		for k in range(round + 1):
			var a := TAU * (k % round) / round
			var edge := 1.0 + 0.4 * float(elk.lumps.get_noise_2d(cos(a) * 1.5 + at.x, sin(a) * 1.5))
			var p := Vector3(cos(a) * r.x, 0, -sin(a) * r.z).rotated(Vector3.UP, yaw) * t * edge
			var up := r.y * (1.0 - pow(t, 4.0) * 1.5)
			if bed:
				up = r.y * (sin(PI * minf(t * 1.25, 1.0)) * 0.9 + 0.1) - 0.05 * pow(t, 6.0)
			else:
				up *= 0.8 + 0.5 * float(elk.lumps.get_noise_2d(p.x * 3.0 + at.x, p.z * 3.0))
			row.append(_grounded(at + p, up))
		grid.append(row)
	_sheet(
		st,
		grid,
		func(i: int, _k: int, _n: Vector3) -> Array:
			var pressed := 0.72 if bed and i > 2 else 1.0
			return [0.62 + 0.3 * i / steps, shade * pressed]
	)


func _glow(holder: Node) -> void:
	## The light her heart throws out of the split, and Dusk fungus in the hollow oak.
	for l: Array in place["glows"]:
		var lamp := OmniLight3D.new()
		lamp.position = b.w3(l[1], l[2], float(b.h_at(l[1], l[2])) + float(l[3]))
		lamp.light_color = Color(l[4][0], l[4][1], l[4][2])
		lamp.light_energy = l[5]
		lamp.omni_range = l[6]
		lamp.light_specular = 0.1
		lamp.shadow_enabled = false
		b.add(holder, lamp, String(l[0]))
