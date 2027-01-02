extends RefCounted
## The pilgrim road through Doirewood (World & Levels tool, not shipped): the cut bank
## with its bare roots, the flags that are left of the old paving, the Kern's plashing
## across it, the Thorn Abbess's briar where it comes down to the road, and the rough
## stones that oakwood_well.gd builds with. dress_oakwood.gd places them.
##
## References: concept pack 2026-12-20-act3-doirewood-arrival, view 02 (a sunken road
## between dark banks, the plashing across it, violet blooms on black thorn);
## docs/art/inspiration/reference/act3-doirewood.md (Kern plashing, holy well); Irish
## holloways and paved pilgrim roads (tochar), and the low stone rings a pilgrim walks
## round at a holy well. Original work.

const FLAG := {
	"dark_color": Color(0.32, 0.31, 0.312),
	"light_color": Color(0.4, 0.388, 0.385),
	"moss_dark": Color(0.12, 0.13, 0.08),
	"moss_light": Color(0.24, 0.25, 0.15),
	"grain": Vector2(16.0, 13.0),
	"moss_on_top": 0.25
}
## Toward the top of the screen, on the plan.
const UP_SCREEN := Vector2(-0.7071, 0.7071)
## How far either way from the middle of its gap the plashing reaches.
const FENCE_REACH := 7.0
## Where the Kern hang their lantern: the arm of the post beside the gap.
const LANTERN := Vector3(1.62, 1.72, -0.62)

var b: Object
var kit: RefCounted
var rng := RandomNumberGenerator.new()
## How a cut bank wanders: a few metres to a swell, and the crumbs on it.
var swell := FastNoiseLite.new()
var crumbs := FastNoiseLite.new()


func _init(builder: Object, wood_kit: RefCounted) -> void:
	b = builder
	kit = wood_kit
	swell.seed = 71
	swell.frequency = 0.22
	crumbs.seed = 72
	crumbs.frequency = 0.9


# --- the cut bank -----------------------------------------------------------


## The cut bank as [middle of the stretch, mesh], one for each few metres of the road's
## far side: `edge` gives the distance off the floor, `skip` where nothing may stand.
func cut_banks(edge: Callable, skip: Callable) -> Array:
	var out := []
	for run: Array in _contours(edge, 0.42):
		var points := _resampled(run, 0.36)
		var full: Array[float] = []
		var ways: Array[Vector2] = []
		for p: Vector2 in points:
			var away := Vector2(
				edge.call(p.x + 0.7, p.y) - edge.call(p.x - 0.7, p.y),
				edge.call(p.x, p.y + 0.7) - edge.call(p.x, p.y - 0.7)
			)
			away = away.normalized()
			ways.append(away)
			var behind := p + away * 1.4
			var rise: float = b.h_at(behind.x, behind.y) - b.field_at(b.floor_h, p.x, p.y)
			var stands := smoothstep(0.0, 0.35, away.dot(UP_SCREEN)) * smoothstep(0.6, 1.0, rise)
			full.append(0.0 if skip.call(p.x, p.y) else stands)
		full = _eased(full)
		var from := 0
		while from < points.size() - 2:
			var to := mini(from + 32, points.size() - 1)
			var most := 0.0
			for i in range(from, to + 1):
				most = maxf(most, full[i])
			if most > 0.15:
				out.append(_bank_stretch(points, ways, full, from, to, out.size()))
			from = to
	return out


func bank_mat() -> Material:
	## The zone's own ground, but where it is steep it is earth and not crag.
	if not b.mats.has("bank_earth"):
		var m := (load(b.out_dir + "/terrain_material.res") as ShaderMaterial).duplicate()
		m.resource_name = "bank_earth"
		m.set_shader_parameter("crag_tint", Color(1.0, 0.86, 0.74))
		b.mats["bank_earth"] = m
	return b.mats["bank_earth"]


func _contours(edge: Callable, level: float) -> Array:
	## Lines along which `edge` is `level`, as chains of plan points (marching squares).
	const STEP := 0.75
	var links := {}
	var y: float = b.by0 + 2.0
	while y < b.by1 - 3.0:
		var x: float = b.bx0 + 2.0
		var left: float = edge.call(x, y)
		var left_up: float = edge.call(x, y + STEP)
		while x < b.bx1 - 3.0:
			var right: float = edge.call(x + STEP, y)
			var right_up: float = edge.call(x + STEP, y + STEP)
			var cuts: Array[Vector2] = []
			for side: Array in [
				[left, right, Vector2(x, y), Vector2(x + STEP, y)],
				[right, right_up, Vector2(x + STEP, y), Vector2(x + STEP, y + STEP)],
				[left_up, right_up, Vector2(x, y + STEP), Vector2(x + STEP, y + STEP)],
				[left, left_up, Vector2(x, y), Vector2(x, y + STEP)]
			]:
				if (side[0] < level) != (side[1] < level):
					var t: float = (level - side[0]) / (side[1] - side[0])
					cuts.append((side[2] as Vector2).lerp(side[3], t).snappedf(0.001))
			for i in range(0, cuts.size() - 1, 2):
				if cuts[i] == cuts[i + 1]:
					continue  # it only touches a corner; joined to itself it would end the chain
				links.get_or_add(cuts[i], []).append(cuts[i + 1])
				links.get_or_add(cuts[i + 1], []).append(cuts[i])
			left = right
			left_up = right_up
			x += STEP
		y += STEP
	var chains := []
	while not links.is_empty():
		var start: Vector2 = links.keys()[0]
		for p: Vector2 in links:  # an open end first, if there is one
			if (links[p] as Array).size() == 1:
				start = p
				break
		var chain: Array[Vector2] = [start]
		while links.has(chain[-1]) and not (links[chain[-1]] as Array).is_empty():
			var here := chain[-1]
			var next: Vector2 = (links[here] as Array).pop_back()
			(links[next] as Array).erase(here)
			if (links[here] as Array).is_empty():
				links.erase(here)
			chain.append(next)
		links.erase(chain[-1])
		if chain.size() > 6:
			chains.append(chain)
	return chains


func _resampled(run: Array, step: float) -> Array[Vector2]:
	var out: Array[Vector2] = [run[0]]
	var left := step
	for i in range(run.size() - 1):
		var a: Vector2 = run[i]
		var c: Vector2 = run[i + 1]
		var far := a.distance_to(c)
		var at := left
		while at <= far:
			out.append(a.lerp(c, at / far))
			at += step
		left = at - far
	return out


func _eased(full: Array[float]) -> Array[float]:
	## So a bank rises and dies away over a couple of metres.
	var out: Array[float] = []
	for i in range(full.size()):
		var least := 1.0
		var sum := 0.0
		for k in range(-4, 5):
			var v := full[clampi(i + k, 0, full.size() - 1)]
			sum += v / 9.0
			least = minf(least, v)
		out.append(lerpf(least, sum, 0.4))
	return out


func _bank_stretch(
	points: Array[Vector2], ways: Array[Vector2], full: Array[float], from: int, to: int, n: int
) -> Array:
	## Earth face, broken lip and turf running back into the slope, with what hangs off it.
	rng.seed = hash("cut_bank") + n
	kit.rng.seed = rng.seed
	var mid := points[(from + to) / 2]
	var origin: Vector3 = b.w3(mid.x, mid.y, b.h_at(mid.x, mid.y))
	var earth: SurfaceTool = kit.begin()
	var roots: SurfaceTool = kit.begin()
	var stones: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	# Out over the road, share of the height, how raw the earth is, light on it.
	var profile := [
		[0.6, -0.08, 0.0, 1.0],
		[0.27, 0.17, 0.6, 1.5],
		[0.1, 0.45, 1.0, 1.35],
		[0.02, 0.72, 1.0, 1.05],
		[0.12, 0.86, 0.8, 0.9],
		[-0.05, 0.96, 0.2, 1.4],
		[-0.5, 1.0, 0.0, 1.0],
	]
	var grid := []
	for i in range(from, to + 1):
		var p := points[i]
		var away := ways[i]
		var front := p - away * 0.4
		var low: float = b.h_at(front.x, front.y)
		var back := p + away * 1.05
		var behind: float = b.h_at(back.x, back.y)
		# The lip is never higher than the hill it was cut from, and wanders.
		var crumble := swell.get_noise_2d(p.x, p.y) + 0.3 * crumbs.get_noise_2d(p.x, p.y)
		var tall := clampf(behind - low, 0.1, 0.9) * clampf(0.85 + 0.4 * crumble, 0.5, 1.0)
		var bulge := 0.4 * swell.get_noise_2d(p.x + 50.0, p.y * 1.4)
		var row := []
		for j in range(profile.size()):
			var look: Array = profile[j]
			var k := full[i]
			# Where it dies away it sinks into the slope and leaves nothing on show.
			var out := lerpf(-0.5, float(look[0]) + bulge, smoothstep(0.0, 0.7, k))
			var jag := 0.1 * crumbs.get_noise_2d(p.x + j * 13.0, p.y)
			var at := p - away * (out + jag)
			var up := low + float(look[1]) * tall * k - (1.0 - k) * 0.35
			if j == 6:
				up = lerpf(up, behind, 0.55) - (1.0 - k) * 0.2
			row.append(b.w3(at.x, at.y, up) - origin)
		# The turf goes back into the hill.
		row.append(b.w3(back.x, back.y, behind - 0.14 - (1.0 - full[i]) * 0.3) - origin)
		grid.append(row)
	profile.append([-1.05, 1.0, 0.0, 1.0])
	_bank_skin(earth, grid, profile, origin)
	for i in range(from, to):
		var row: Array = grid[i - from]
		if full[i] < 0.55:
			continue
		if rng.randf() < 0.42:
			_root(roots, row, grid[clampi(i - from + rng.randi_range(-2, 2), 0, to - from)])
		if rng.randf() < 0.28:
			# Washed out of the face, and lying at its foot.
			var r := Vector3(0.22, 0.15, 0.2) * rng.randf_range(0.45, 1.3)
			kit.rock(stones, row[0].lerp(row[2], rng.randf()), r, 0.2, rng.randi(), 0.9, 8)
		if rng.randf() < 0.75:
			_overhang(leaves, (row[5] as Vector3).lerp(row[6], rng.randf()), ways[i])
	var parts := [
		[earth, bank_mat()],
		[roots, kit.log_mat()],
		[stones, kit.boulder_mat()],
		[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]
	]
	return [origin, kit.save(parts, "cut_bank_%d" % n)]


func _bank_skin(st: SurfaceTool, grid: Array, profile: Array, origin: Vector3) -> void:
	## Wears the ground's own material, with the ground's own weights where the two meet,
	## so neither the foot nor the turf shows a seam; only the face between is raw earth.
	var looks := []
	for row: Array in grid:
		var line := []
		for j in range(row.size()):
			var at: Vector3 = row[j] + origin
			var x := roundi(at.x)
			var y := roundi(-at.z)
			var col: Color = b.dresser.terrain_color(b, x, y)
			var uv2: Vector2 = b.dresser.terrain_uv2(b, x, y)
			var raw: float = profile[j][2]
			col = col.lerp(Color(0.1, 0.1, 1.0, 0.15), raw)
			line.append([col, uv2.lerp(Vector2(0.0, profile[j][3]), raw)])
		looks.append(line)
	for i in range(grid.size() - 1):
		for j in range(profile.size() - 1):
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			var n: Vector3 = (grid[i + 1][j] - grid[i][j]).cross(grid[i][j + 1] - grid[i][j])
			# Chains run either way round; the skin always faces out of the hill.
			var outward: Vector3 = grid[i][1] - grid[i][6]
			var flip := n.dot(outward.normalized() + Vector3.UP) < 0.0
			for k in [0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]:
				var look: Array = looks[q[k][0]][q[k][1]]
				st.set_color(look[0])
				st.set_uv2(look[1])
				st.add_vertex(grid[q[k][0]][q[k][1]])
	st.index()
	st.generate_normals()


func _root(st: SurfaceTool, top: Array, foot: Array) -> void:
	## Out of the turf, over the lip, down the face and into the road's edge.
	var thick := rng.randf() < 0.3
	var r := rng.randf_range(0.06, 0.085) if thick else rng.randf_range(0.022, 0.042)
	var clear := Vector3.UP * r * 0.6
	var toe: Vector3 = foot[0] + (foot[0] - foot[2]) * rng.randf_range(0.2, 0.9)
	toe.y = foot[0].y - 0.02
	var pts := [
		top[6] - clear * 0.5,
		top[5] + clear,
		top[4] + (top[4] - top[6]).normalized() * r,
		(top[3] as Vector3).lerp(foot[2], 0.5) + (top[1] - top[6]).normalized() * r,
		foot[1] + clear,
		toe
	]
	var radii := [r * 0.9, r * 1.05, r, r * 0.8, r * 0.66, r * 0.25]
	kit.tube(st, pts, radii, {"moss": 0.4, "moss_end": -0.2, "sides": 6 if thick else 4})


func _overhang(st: SurfaceTool, at: Vector3, away: Vector2) -> void:
	## What grows on the lip and hangs over it: ferns, and bracken gone brown.
	var road := Vector3(-away.x, 0, away.y)
	var dead := rng.randf() < 0.55
	for k in range(4):
		var out := (road + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))).normalized()
		var tall := rng.randf_range(0.42, 0.68)
		var tint := Color(0.17, 0.225, 0.115).lerp(Color(0.24, 0.26, 0.13), rng.randf())
		if dead:
			tint = Color(0.26, 0.155, 0.12).lerp(Color(0.36, 0.25, 0.175), rng.randf())
		kit.card(
			st,
			at - Vector3(0, 0.05, 0),
			(out + Vector3.UP * rng.randf_range(0.4, 0.9)).normalized(),
			out.cross(Vector3.UP),
			{
				"cell": kit.BRACKEN[k % 2] if dead else kit.FERN,
				"w": tall * 0.62,
				"h": tall,
				"tint": tint,
				"normal": (Vector3.UP + out * 0.5).normalized(),
				"droop": tall * 0.55,
				"segs": 3,
				"root": 0.4
			}
		)


# --- the old paving ---------------------------------------------------------


func flag_mesh(name: String, seed_i: int) -> Mesh:
	## One worn flagstone, sunk so only its face and a finger of its edge show.
	rng.seed = seed_i
	var st: SurfaceTool = kit.begin()
	var n := rng.randi_range(4, 7)
	var ring := []
	for k in range(n):
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / n
		var r := rng.randf_range(0.42, 0.66)
		ring.append(Vector3(cos(a) * r * 1.15, 0.012, -sin(a) * r * 0.85))
	var off := Vector2(seed_i * 1.7, seed_i * 0.9)
	for k in range(n):
		var p: Vector3 = ring[k]
		var q: Vector3 = ring[(k + 1) % n]
		var pi := p * 0.86 + Vector3.UP * 0.022
		var qi := q * 0.86 + Vector3.UP * 0.022
		var rim := ((p + q) * 0.5).normalized()
		# Face, worn shoulder, buried edge.
		_flag_tri(st, [Vector3(0, 0.035, 0), pi, qi], Vector3.UP, 1.0, off)
		var worn := (Vector3.UP * 2.0 + rim).normalized()
		_flag_tri(st, [pi, p, q], worn, 0.85, off, 0.55)
		_flag_tri(st, [pi, q, qi], worn, 0.85, off, 0.55)
		var low := Vector3.DOWN * 0.16
		_flag_tri(st, [p, p + low, q + low], rim, 0.7, off)
		_flag_tri(st, [p, q + low, q], rim, 0.7, off)
	return kit.save([[st, kit.solid_mat("road_flag", FLAG)]], name)


func _flag_tri(
	st: SurfaceTool, tri: Array, n: Vector3, light: float, off: Vector2, moss := 0.3
) -> void:
	for p: Vector3 in [tri[0], tri[2], tri[1]]:
		st.set_color(Color(moss, light, 0.0, 0.5))
		st.set_uv(Vector2(p.x, p.z + p.y) + off)
		st.set_uv2(Vector2.ZERO)
		st.set_normal(n)
		st.add_vertex(p)


func lies_on_ground(x: float, y: float, turn: float, s: float) -> Transform3D:
	## A flat thing laid on the drawn ground, tilted with it and settled a little askew.
	var dx: float = (b.h_at(x + 0.5, y) - b.h_at(x - 0.5, y)) / 1.0
	var dy: float = (b.h_at(x, y + 0.5) - b.h_at(x, y - 0.5)) / 1.0
	var askew := Vector3(rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(-0.05, 0.05))
	var up := (Vector3(-dx, 1.0, dy).normalized() + askew).normalized()
	var side := Vector3(cos(turn), 0, -sin(turn))
	side = (side - up * side.dot(up)).normalized()
	var basis := Basis(side, up, side.cross(up)).scaled_local(Vector3(s, 1.0, s))
	return Transform3D(basis, b.w3(x, y, b.h_at(x, y) - rng.randf() * 0.012))


# --- the plashing -----------------------------------------------------------


func off_the_fence(x: float, y: float) -> float:
	## Metres from the plashing's line, so nothing is planted over it.
	for lm in b.z["landmarks"]:
		if lm["kind"] != "plashing":
			continue
		var yaw: float = b._path_yaw("plashing_gap")
		var along := Vector2(cos(yaw), sin(yaw)) * FENCE_REACH
		var mid := Vector2(lm["pos"][0], lm["pos"][1])
		var near := Geometry2D.get_closest_point_to_segment(Vector2(x, y), mid - along, mid + along)
		return near.distance_to(Vector2(x, y))
	return 99.0


func plashing(on_ground: Callable) -> Array:
	## The Kern's barricade: young oaks half cut through at the foot, laid over toward
	## the gap and woven through a row of stakes, bound along the top with twisted
	## hazel. Sharpened poles lean out at whoever comes down the road.
	var bark: SurfaceTool = kit.begin()
	var split: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	for side: float in [-1.0, 1.0]:
		var posts: Array[Vector3] = []
		for k in range(7):
			var x := side * (1.62 + k * 0.86 + (rng.randf_range(-0.1, 0.1) if k else 0.0))
			posts.append(on_ground.call(Vector3(x, 0, rng.randf_range(-0.05, 0.05))))
		for k in range(posts.size()):
			_stake(split, bark, posts[k], 2.35 if k == 0 else rng.randf_range(1.85, 2.15))
		for k in range(9):
			_pleacher(bark, split, leaves, posts, side, k, on_ground)
		_binding(split, posts)
		for k in range(6):
			var x := side * (2.35 + k * 0.78)
			var foot: Vector3 = on_ground.call(Vector3(x, 0, 0.3))
			var tip: Vector3 = on_ground.call(
				Vector3(x + side * rng.randf_range(-0.2, 0.3), 0, 1.55)
			)
			tip.y = maxf(tip.y, foot.y) + rng.randf_range(1.0, 1.3)
			_sharp(split, bark, foot, tip, 0.065)
	_lantern(bark, split, on_ground)
	return [
		[
			[bark, kit.log_mat()],
			[split, kit.cut_wood_mat()],
			[leaves, kit.leaf_mat("oak_leaf_cards", 0.006, true)]
		]
	]


func _stake(split: SurfaceTool, bark: SurfaceTool, foot: Vector3, tall: float) -> void:
	var lean := Vector3(rng.randf_range(-0.07, 0.07), 0, rng.randf_range(-0.07, 0.07))
	_sharp(split, bark, foot - Vector3(0, 0.3, 0), foot + Vector3(0, tall, 0) + lean, 0.085)


func _sharp(split: SurfaceTool, bark: SurfaceTool, foot: Vector3, tip: Vector3, r: float) -> void:
	## A pole with its bark on, axed to a pale point.
	var neck := foot.lerp(tip, 1.0 - 0.42 / foot.distance_to(tip))
	kit.tube(bark, [foot, foot.lerp(neck, 0.5), neck], [r, r * 0.95, r * 0.88], {"sides": 7})
	kit.tube(split, [neck, neck.lerp(tip, 0.55), tip], [r * 0.9, r * 0.6, 0.006], {"sides": 6})


func _pleacher(
	bark: SurfaceTool,
	split: SurfaceTool,
	leaves: SurfaceTool,
	posts: Array[Vector3],
	side: float,
	k: int,
	on_ground: Callable
) -> void:
	## One laid oak: it leaves its stump behind the row, bends over and runs in and out
	## between the stakes, a little higher than the last.
	var up := 0.2 + k * 0.165
	var r := rng.randf_range(0.075, 0.115) if k < 7 else 0.055
	var weave := 1.0 if k % 2 else -1.0
	# Each starts from its own stump, further along the bank for the higher ones.
	var last := posts.size() - 1 - (k % 3)
	var root: Vector3 = on_ground.call(
		Vector3(posts[last].x + side * rng.randf_range(0.5, 1.0), 0, -0.35 - 0.1 * (k % 4))
	)
	var pts := [root, root.lerp(posts[last], 0.45) + Vector3(0, 0.25 + up * 0.55, -0.1)]
	for i in range(last, -1, -1):
		var in_out := weave * (1.0 if i % 2 else -1.0) * (0.09 + r * 0.6)
		# The stems climb toward the gap, as laid stems do.
		var climb := 0.05 * (last - i)
		pts.append(posts[i] + Vector3(0, up + climb + rng.randf_range(-0.03, 0.03), in_out))
	pts.append(posts[0] + Vector3(-side * rng.randf_range(0.05, 0.3), up + 0.33, weave * 0.08))
	var radii := []
	for i in range(pts.size()):
		radii.append(r * lerpf(1.25, 0.42, float(i) / (pts.size() - 1)))
	var look := {"moss": 0.4, "moss_end": 0.0, "sides": 7, "cap": true}
	kit.tube(bark, pts, radii, look)
	# The cut: a stump, and the pale tongue of heartwood the stem still hangs by.
	kit.tube(
		bark,
		[root - Vector3(0, 0.3, 0), root + Vector3(side * 0.1, 0.2, 0)],
		[r * 1.7, r * 1.45],
		{"moss": 0.5, "sides": 8, "cap": true}
	)
	kit.tube(
		split,
		[root + Vector3(side * 0.08, 0.17, -0.02), pts[1] + Vector3(0, r * 0.9, -0.02)],
		[r * 1.15, r * 0.5],
		{"sides": 5}
	)
	var crown := {
		"heart": Vector3(side * 4.0, -0.5, 0.0),
		"tall": 5.0,
		"wood": bark,
		"cards": leaves,
		"tints": kit.RUSSET,
		"leaves": 0.34,
		"moss": 0.2
	}
	for j in range(2):
		var at: Vector3 = pts[rng.randi_range(2, pts.size() - 3)]
		var dir := Vector3(-side * 0.8, rng.randf_range(0.1, 0.7), rng.randf_range(-0.9, 0.9))
		kit._limb(crown, at, dir.normalized(), rng.randf_range(0.5, 0.9), 0.03, 1)


func _binding(split: SurfaceTool, posts: Array[Vector3]) -> void:
	## Two hazel rods twisted round each other along the heads of the stakes.
	for strand in [0.0, PI]:
		var pts := []
		for i in range((posts.size() - 1) * 5 + 1):
			var t := i / 5.0
			var k := mini(int(t), posts.size() - 2)
			var at := posts[k].lerp(posts[k + 1], t - k) + Vector3(0, 1.72, 0)
			var a := t * PI + float(strand)
			pts.append(at + Vector3(0, sin(a) * 0.055, cos(a) * 0.13))
		var radii := []
		radii.resize(pts.size())
		radii.fill(0.03)
		kit.tube(split, pts, radii, {"moss": 0.1, "sides": 5, "cap": true})


func _lantern(bark: SurfaceTool, split: SurfaceTool, on_ground: Callable) -> void:
	## A horn lantern on an arm of the post beside the gap: somebody still keeps watch.
	var light := lantern_at(on_ground)
	var foot: Vector3 = on_ground.call(Vector3(1.62, 0, 0))
	var arm := light + Vector3(0, 0.34, -0.12)
	kit.tube(bark, [foot + Vector3(0, 1.85, 0), arm], [0.045, 0.03], {"sides": 5, "cap": true})
	kit.tube(bark, [arm, light + Vector3(0, 0.17, 0)], [0.012, 0.012], {"sides": 4})
	for up: float in [-0.15, 0.15]:
		var c := light + Vector3(0, up, 0)
		kit.tube(
			split,
			[c - Vector3(0, 0.02, 0), c + Vector3(0, 0.02, 0)],
			[0.12, 0.1],
			{"sides": 8, "cap": true}
		)
	for k in range(4):
		var a := TAU * k / 4.0
		var rib := Vector3(cos(a), 0, sin(a)) * 0.1
		kit.tube(
			bark,
			[light + rib - Vector3(0, 0.15, 0), light + rib + Vector3(0, 0.15, 0)],
			[0.01, 0.01],
			{"sides": 3}
		)


func lantern_at(on_ground: Callable) -> Vector3:
	var foot: Vector3 = on_ground.call(Vector3(LANTERN.x, 0, 0))
	return Vector3(LANTERN.x, foot.y + LANTERN.y, LANTERN.z)


# --- laid stones ------------------------------------------------------------


func facing(at: Vector3, out: Vector3, askew: float) -> Transform3D:
	## A stone at `at` with its face toward `out`, never quite true.
	var turn := Basis(Vector3.UP, atan2(out.x, out.z) + rng.randf_range(-askew, askew))
	turn = turn * Basis(Vector3.RIGHT, rng.randf_range(-askew, askew))
	return Transform3D(turn * Basis(Vector3.BACK, rng.randf_range(-askew, askew)), at)


func block(st: SurfaceTool, xf: Transform3D, size: Vector3, moss: float, light: float) -> void:
	## A field stone: a box with no two corners alike, worn off round its top.
	var low := []
	var mid := []
	var top := []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var w := Vector3(c.x * size.x, 0, c.y * size.z) * 0.5
		w = w * Vector3(rng.randf_range(0.78, 1.05), 1, rng.randf_range(0.78, 1.05))
		var h := size.y * rng.randf_range(0.42, 0.56)
		low.append(xf * (w * 0.94 - Vector3.UP * size.y * 0.5))
		mid.append(xf * (w + Vector3.UP * h * 0.45))
		top.append(xf * (w * 0.8 + Vector3.UP * h))
	face(st, top, xf.basis.y, moss, light * 1.08)
	for k in range(4):
		var j := (k + 1) % 4
		var out: Vector3 = (((mid[k] + mid[j]) * 0.5) - xf.origin).normalized()
		face(st, [mid[k], mid[j], top[j], top[k]], out + xf.basis.y, moss, light)
		face(st, [low[k], low[j], mid[j], mid[k]], out, moss * 0.6, light * 0.85)


func face(st: SurfaceTool, p: Array, out: Vector3, moss: float, light: float) -> void:
	var n: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[1] - p[0]).normalized()
	var order := [0, 1, 2, 0, 2, 3]
	if n.dot(out) < 0.0:
		n = -n
		order = [0, 2, 1, 0, 3, 2]
	var along := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var over := n.cross(along)
	for i: int in order:
		var v: Vector3 = p[i]
		st.set_color(Color(moss, light, 0.0, 0.5))
		st.set_uv(Vector2(v.dot(along), v.dot(over)))
		st.set_uv2(Vector2.ZERO)
		st.set_normal(n)
		st.add_vertex(v)
