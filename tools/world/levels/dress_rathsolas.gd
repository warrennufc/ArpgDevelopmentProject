extends "res://tools/world/levels/dress_city.gd"
## Rathsolas's own dresser for build_zone.gd (World & Levels tool, not shipped): the
## burning city of dress_city.gd, with the country before its gate and the ground behind
## its houses. The layout's city "approach" block says what stands where:
##   - "walls": drystone field walls, as plan points;
##   - "cabins" [x, y, yaw, length, depth]: the burnt suburb (rathsolas_field.gd);
##   - "dropped" [x, y, reach]: baggage the fleeing let fall;
##   - "pollards" [x, y]: willows on the ditch;
##   - "kerbs": kerbstones along the causeway, as plan points;
##   - "lined": how near the town side the wet fosse is lined with stone.
## Plants and walls come from field_kit.gd. Nothing here stands on the walked floor.

const FIELD := preload("res://tools/world/levels/field_kit.gd")
const PEOPLE_LEFT := preload("res://tools/world/levels/rathsolas_field.gd")
const WALL_HIGH := 1.15
## Farther from the floor than this, the camera never sees the ground.
const OUT_OF_FRAME := 23.0

var field: RefCounted
var approach: Dictionary


func _landmarks(mats: Dictionary) -> RefCounted:
	return PEOPLE_LEFT.new(self, mats)


## The old road breaks up toward its edges and ends: there the paving thins out over a few
## metres, stone by stone, instead of ending like a mat. The causeway keeps its kerbs.
func _prepare(builder: Object) -> void:
	super(builder)
	var laid := paved.duplicate()
	for y in range(b.by0 + 2, b.by1 - 1):
		for x in range(b.bx0 + 2, b.bx1 - 1):
			var p := Vector2(x, y)
			if _in_town(p) or p.y > 78.0 or laid[b.idx(x, y)] <= 0.0:
				continue
			var near := 0.0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					near += laid[b.idx(x + dx, y + dy)] / 25.0
			var gone: float = b.noise2.get_noise_2d(p.x * 2.6 + 15.0, p.y * 2.6) * 0.45
			gone *= 1.0 - smoothstep(0.6, 0.8, near)
			var i: int = b.idx(x, y)
			paved[i] = clampf(minf(laid[i], near * 1.15 + gone), 0.0, 1.0)


func _light_crater() -> void:
	super()
	var m := load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial
	m.set_shader_parameter("earth_detail", 1.0)
	b.save_res(m, "terrain_material")


func _scatter_rubble() -> void:
	super()
	approach = city.get("approach", {})
	field = FIELD.new(b, int(b.z["seed"]) + 900)
	for line: Array in approach.get("walls", []):
		field.call("dry_wall", self, line, WALL_HIGH, _wall_stands)
	for line: Array in approach.get("kerbs", []):
		field.call("kerb", self, line)
	_line_fosse()
	_plots()


# --- the fields -----------------------------------------------------------------


## How high a field wall still stands at p: broken down in stretches, never on the floor,
## in the water or before a fight.
func _wall_stands(p: Vector2) -> float:
	if b.field_at(b.sd_walk, p.x, p.y) < 1.0 or b.field_at(b.sd_pool, p.x, p.y) < 1.2:
		return 0.0
	var n: float = b.noise2.get_noise_2d(p.x * 0.8 + 300.0, p.y * 0.8)
	var up := WALL_HIGH * 1.25 * smoothstep(-0.42, 0.05, n) + 0.06
	return minf(up, maxf(cap_at(p.x, p.y), 0.3))


## The wet fosse's stone lining: the whole town side, and the ends by the causeway and
## the breach. The field side is a trodden, rushy bank.
func _line_fosse() -> void:
	var over := float(approach.get("lined", 0.1))
	for pool in b.z["pools"]:
		var c: Array = pool["circles"]
		var first := Vector2(c[0][0], c[0][1])
		var last := Vector2(c[c.size() - 1][0], c[c.size() - 1][1])
		var r := float(c[0][2]) - 0.5
		var line := []
		for k in range(13):  # the west end, from the field side round to the town side
			var a := -PI * 0.5 - PI * k / 12.0
			line.append(first + Vector2(cos(a), sin(a)) * r)
		for k in range(13):
			var a := PI * 0.5 - PI * k / 12.0
			line.append(last + Vector2(cos(a), sin(a)) * r)
		field.call("lining", self, line, over, 1.5)


func _build_foliage() -> void:
	var holder: Node = b.add(b.zroot, Node3D.new(), "Foliage")
	var straw: Array[Color] = [
		Color(0.46, 0.39, 0.22), Color(0.36, 0.33, 0.18), Color(0.27, 0.28, 0.14)
	]
	var green: Array[Color] = [
		Color(0.25, 0.26, 0.13), Color(0.33, 0.31, 0.16), Color(0.2, 0.22, 0.11)
	]
	var rust: Array[Color] = [
		Color(0.38, 0.17, 0.07), Color(0.29, 0.13, 0.06), Color(0.42, 0.24, 0.1)
	]
	var ashen: Array[Color] = [
		Color(0.27, 0.25, 0.2), Color(0.2, 0.19, 0.13), Color(0.34, 0.3, 0.22)
	]
	var reed: Array[Color] = [Color(0.21, 0.2, 0.1), Color(0.33, 0.27, 0.14)]
	var kinds := {
		"Sward": field.call("grass", "sward", green, 34, Vector2(0.12, 0.3), 0.5, 0.7),
		"SwardPale": field.call("grass", "sward_pale", straw, 34, Vector2(0.14, 0.36), 0.5, 0.8),
		"Tussock": field.call("grass", "tussock", straw, 62, Vector2(0.4, 0.8), 0.2, 0.85),
		"Rushes": field.call("grass", "rushes", reed, 40, Vector2(0.6, 1.15), 0.24, 0.3, 0.014),
		"Bracken": field.call("bracken", "bracken", rust, 6, 0.55),
		"SeedStalks": field.call("seed_stalks", "seed_stalks", Color(0.2, 0.15, 0.1), 3, 1.25),
		"Bramble": field.call("bramble", "bramble", Color(0.16, 0.09, 0.075), 15, 1.15),
		"AshWeeds": field.call("grass", "ash_weeds", ashen, 26, Vector2(0.12, 0.42), 0.38, 0.8),
		"AshDock": field.call("seed_stalks", "ash_dock", Color(0.17, 0.14, 0.12), 4, 0.8),
	}
	var plants := {}
	for k: String in kinds:
		plants[k] = []
	rng.seed = int(b.z["seed"]) + 600
	var y: float = b.by0 + 0.4
	while y < b.by1 - 0.4:
		var x: float = b.bx0 + 0.4
		while x < b.bx1 - 0.4:
			var p := Vector2(x + rng.randf_range(-0.33, 0.33), y + rng.randf_range(-0.33, 0.33))
			var kind := _plant_at(p)
			if kind != "":
				var s := rng.randf_range(0.75, 1.3)
				plants[kind].append(
					b.call("_ground_xf", p.x, p.y, s, rng.randf_range(-0.5, 0.5), 0.03)
				)
			x += 0.66
		y += 0.66
	for k: String in kinds:
		b.call("_scatter", holder, k, kinds[k], plants[k], false)
	_plant_ivy(holder)
	_plant_trees(holder)


## What grows at a spot, or "" for bare ground.
func _plant_at(p: Vector2) -> String:
	var s: float = b.field_at(b.sd_walk, p.x, p.y)
	var pool: float = b.field_at(b.sd_pool, p.x, p.y)
	if s > OUT_OF_FRAME or pool < 0.5:
		return ""
	var roll := rng.randf()
	if _trampled(p):
		return ""
	var patch: float = b.noise2.get_noise_2d(p.x * 0.7, p.y * 0.7 + 60.0) * 0.5 + 0.5
	if _in_ellipse(p, close_c, close_r * 1.08) > 0.25:
		return _close_grass_at(s, roll)
	if _in_town(p):
		return _weed_at(p, s, patch, roll)
	return _field_at(p, s, pool, patch, roll)


## The cathedral close: grazed and trampled between the graves, rank round its edge.
func _close_grass_at(s: float, roll: float) -> String:
	if s < 0.0:
		return "Sward" if roll < 0.3 * smoothstep(-6.0, -0.5, s) + 0.1 else ""
	if roll < 0.12 and s > 0.8:
		return "Tussock"
	return "SwardPale" if roll < 0.75 else ""


func _field_at(p: Vector2, s: float, pool: float, patch: float, roll: float) -> String:
	var drift: float = b.noise.get_noise_2d(p.x * 1.9 + 70.0, p.y * 1.9) * 0.5 + 0.5
	var kind := "SwardPale" if roll < 0.35 + drift * 0.45 else "Sward"
	if s < 0.3:
		# The verge creeps in from the edge of the trodden ground in tongues.
		var creep := smoothstep(-2.6, 0.3, s + (patch - 0.5) * 3.0) * (1.0 - _on_road(p))
		kind = ("SwardPale" if drift > 0.5 else "Sward") if roll < creep * 0.75 else ""
	elif roll < 0.55 * (1.0 - smoothstep(0.8, 3.4, pool + (patch - 0.5) * 2.0)):
		kind = "Rushes"
	elif s > 1.4:
		if roll < 0.1 * smoothstep(0.52, 0.68, drift) + 0.004:
			kind = "Bracken"
		elif patch > 0.6 and roll < 0.2:
			kind = "Tussock"
		elif roll > 0.994:
			kind = "SeedStalks"
		elif roll > 0.989 and s > 3.0:
			kind = "Bramble"
	return kind


func _on_road(p: Vector2) -> float:
	return smoothstep(0.25, 0.7, float(b.lerp_field(paved, p.x, p.y)))


func _weed_at(p: Vector2, s: float, patch: float, roll: float) -> String:
	if s < 0.5 or _occ_get(p.x, p.y) or _in_ellipse(p, crater_c, crater_r * 1.25) > 0.1:
		return "AshWeeds" if s > -0.6 and s < 0.5 and roll < 0.05 else ""
	var thick := smoothstep(0.3, 0.7, patch)
	if roll < 0.62 * thick + 0.2:
		return "AshWeeds"
	if roll > 0.97:
		return "AshDock"
	return "Bramble" if roll > 0.955 and s > 2.0 else ""


## Ivy on the curtain wall's field side, thickest at its foot.
func _plant_ivy(holder: Node) -> void:
	var broad: Mesh = field.call("ivy", "ivy_broad", 3.2, 4.6, 420)
	var narrow: Mesh = field.call("ivy", "ivy_narrow", 1.5, 6.0, 260)
	var at := {broad: [], narrow: []}
	for wall in city["walls"]:
		var pts: Array = wall["points"]
		var a := Vector2(pts[0][0], pts[0][1])
		var z := Vector2(pts[1][0], pts[1][1])
		if absf(a.y - z.y) > 0.5:
			continue  # only the south curtain is seen from outside
		var out: float = float(wall["thickness"]) * 0.5 + 0.03
		var x := a.x + rng.randf_range(2.0, 5.0)
		while x < z.x - 2.0:
			var p := Vector2(x, a.y - out)
			if b.field_at(b.sd_walk, p.x, p.y) > 2.5:
				var kind: Mesh = broad if rng.randf() < 0.45 else narrow
				var size := Vector3(rng.randf_range(0.8, 1.2), rng.randf_range(0.75, 1.1), 1.0)
				at[kind].append(
					Transform3D(Basis().scaled(size), w3(p.x, p.y, ground(p.x, p.y) - 0.2))
				)
			x += rng.randf_range(3.5, 9.0)
	b.call("_scatter", holder, "IvyBroad", broad, at[broad], false)
	b.call("_scatter", holder, "IvyNarrow", narrow, at[narrow], false)


func _plant_trees(holder: Node) -> void:
	# The thorns stand far apart, so only one that is truly in the way needs cutting.
	var bark := b.call("bark_mat", "snag_bark", 0.8) as ShaderMaterial
	bark.set_shader_parameter("cutaway_radius", THORN_CUT)
	var thorns := [field.call("thorn", "thorn_tall", 5.2), field.call("thorn", "thorn_low", 3.6)]
	var willow: Mesh = field.call("pollard", "pollard", 4.6)
	var stands := [[], []]
	var willows := []
	for w: Array in approach.get("pollards", []):
		willows.append(
			b.call("_ground_xf", w[0], w[1], rng.randf_range(0.85, 1.1), rng.randf() * TAU, 0.1)
		)
	var y: float = b.by0 + 2.0
	while y < town.position.y - 3.0:
		var x: float = b.bx0 + 2.0
		while x < b.bx1 - 2.0:
			var p := Vector2(x + rng.randf_range(-3, 3), y + rng.randf_range(-3, 3))
			x += 8.0
			var s: float = b.field_at(b.sd_walk, p.x, p.y)
			if s < 3.5 or s > OUT_OF_FRAME or b.field_at(b.sd_pool, p.x, p.y) < 2.5:
				continue
			if _occ_get(p.x, p.y) or rng.randf() > 0.4:
				continue
			var room := cap_at(p.x, p.y)
			var low := 0 if rng.randf() < 0.6 else 1
			if room > 8.5:  # or the camera is always cutting it down
				var turn := rng.randf_range(-0.45, 0.45)  # all combed by the same wind
				stands[low].append(
					b.call("_ground_xf", p.x, p.y, rng.randf_range(0.85, 1.15), turn, 0.1)
				)
		y += 8.0
	b.call("_scatter", holder, "ThornTree", thorns[0], stands[0])
	b.call("_scatter", holder, "ThornTreeSmall", thorns[1], stands[1])
	b.call("_scatter", holder, "Pollard", willow, willows)


# --- behind the houses -------------------------------------------------------------


## Burgage plots: the long gardens behind the town's houses, inside low party walls, gone
## to cinders and dead kale, with a wrecked lean-to or a heap where the shed stood.
func _plots() -> void:
	var spots := []
	for y in range(int(town.position.y) + 3, int(town.end.y) - 2, 2):
		for x in range(int(town.position.x) + 3, int(town.end.x) - 2, 2):
			var s: float = b.field_at(b.sd_walk, x, y)
			if s > 2.0 and s < OUT_OF_FRAME:
				spots.append(Vector2(x, y))
	_shuffle(spots)
	var made := 0
	for size: Vector2 in [
		Vector2(8.5, 9.5), Vector2(6.5, 7.5), Vector2(5.0, 5.5), Vector2(3.6, 4.2)
	]:
		for p: Vector2 in spots:
			var f := -_grad(p)
			if _garden_free(p, f, size.x, size.y):
				for q in _plot_samples(p, f, size.x, size.y):
					_occ_set(q.x, q.y)
				_garden(p, f, size.x - 0.6, size.y - 0.4)
				made += 1
	print("approach: %d plots" % made)


func _garden_free(p: Vector2, f: Vector2, w: float, d: float) -> bool:
	if _occ_get(p.x, p.y) or _in_ellipse(p, close_c, close_r * 1.3) > 0.0:
		return false
	for q in _plot_samples(p, f, w, d):
		if b.field_at(b.sd_walk, q.x, q.y) < 1.4 or _occ_get(q.x, q.y) or not _in_town(q):
			return false
		if q.y < town.position.y + 2.5 or _in_ellipse(q, crater_c, crater_r * 1.35) > 0.0:
			return false
	return true


func _garden(p: Vector2, f: Vector2, w: float, d: float) -> void:
	var r := Vector2(-f.y, f.x) * w * 0.5
	var corners := [p + r, p + r - f * d, p - r - f * d, p - r]
	var line := []
	for c: Vector2 in corners:
		line.append([c.x, c.y])
	var high := rng.randf_range(0.7, 1.15)
	var stands := func(q: Vector2) -> float:
		var n: float = b.noise2.get_noise_2d(q.x * 1.1 + 500.0, q.y * 1.1)
		return minf(high * 1.3 * smoothstep(-0.5, 0.1, n), maxf(cap_at(q.x, q.y), 0.3))
	field.call("dry_wall", self, line, high, stands)
	var mid := p - f * d * 0.5
	var room := cap_at(mid.x, mid.y)
	if rng.randf() < 0.6 or room < 1.4:
		_kale_beds(p, f, w, d)
	else:
		_wrecked_shed(p, f, w, d, minf(room, 2.3))


## Spade ridges with the stumps of last year's kale.
func _kale_beds(p: Vector2, f: Vector2, w: float, d: float) -> void:
	var side := Vector2(-f.y, f.x)
	var beds := int((w - 1.2) / 1.25)
	var earth := Color(0.135, 0.105, 0.08, 0.0)
	for k in range(beds):
		var x := (k - (beds - 1) * 0.5) * 1.25
		var parts := int((d - 1.2) / 0.8)
		for i in range(parts):
			var q := p + side * (x + rng.randf_range(-0.04, 0.04)) - f * (0.9 + i * 0.8)
			var st := st_at("stone", q)
			var lie := Basis(Vector3.UP, atan2(-f.y, f.x) + rng.randf_range(-0.05, 0.05))
			var at := Transform3D(lie, w3(q.x, q.y, ground(q.x, q.y)))
			var h := rng.randf_range(0.17, 0.24)
			for s: float in [-1.0, 1.0]:  # a ridge: two slopes to a rounded crown
				KIT.quad(
					st,
					at * Vector3(-0.41, -0.05, s * 0.42),
					at * Vector3(0.41, -0.05, s * 0.42),
					at * Vector3(0.41, h, s * 0.16),
					at * Vector3(-0.41, h, s * 0.16),
					earth * rng.randf_range(0.85, 1.2),
					at.basis * Vector3(0, 0.6, s)
				)
			KIT.quad(
				st,
				at * Vector3(-0.41, h, -0.16),
				at * Vector3(0.41, h, -0.16),
				at * Vector3(0.41, h, 0.16),
				at * Vector3(-0.41, h, 0.16),
				earth * rng.randf_range(1.05, 1.35),
				Vector3.UP
			)
			if rng.randf() < 0.6:
				_kale_stump(st, at * Vector3(0, h, 0))


func _kale_stump(st: SurfaceTool, at: Vector3) -> void:
	var h := rng.randf_range(0.18, 0.42)
	var top := at + Vector3(rng.randf_range(-0.05, 0.05), h, rng.randf_range(-0.05, 0.05))
	KIT.beam(st, at, top, 0.045, Color(0.27, 0.24, 0.15, 0.0))
	var leaf := Color(0.15, 0.155, 0.1, 0.0).lerp(Color(0.24, 0.17, 0.1, 0.0), rng.randf())
	for i in range(4):
		var a := TAU * i / 4.0 + rng.randf()
		var out := Vector3(cos(a), 0, sin(a))
		var wide := Vector3(-out.z, 0, out.x) * 0.075
		var tip := top + out * 0.2 - Vector3.UP * rng.randf_range(0.05, 0.16)
		KIT.tri(st, top - wide, top + wide, tip, leaf, Vector3.UP)


## A lean-to that burned: posts, one plate still up, a slipped roof of charred poles.
func _wrecked_shed(p: Vector2, f: Vector2, w: float, d: float, high: float) -> void:
	var side := Vector2(-f.y, f.x)
	var c := p - f * minf(d * 0.5, 2.6)
	var hw := minf(w * 0.5 - 0.9, 2.2)
	var st := st_at("stone", c)
	var at := func(x: float, z: float, h: float) -> Vector3:
		var q: Vector2 = c + side * x + f * z
		return w3(q.x, q.y, ground(q.x, q.y) + h)
	for x: float in [-hw, 0.0, hw]:
		KIT.beam(st, at.call(x, 1.2, -0.2), at.call(x + 0.06, 1.2, high), 0.17, CHAR)
		KIT.beam(
			st,
			at.call(x, -1.1, -0.2),
			at.call(x, -1.1, high * rng.randf_range(0.3, 0.7)),
			0.17,
			CHAR
		)
	KIT.beam(st, at.call(-hw - 0.2, 1.2, high), at.call(hw * 0.4, 1.2, high), 0.15, CHAR)
	for k in range(int(hw * 4.0)):
		var x := lerpf(-hw, hw, k / (hw * 4.0)) + rng.randf_range(-0.1, 0.1)
		var up := high if x < hw * 0.4 else 0.3
		KIT.beam(
			st, at.call(x, 1.3, up), at.call(x + 0.2, -1.4, rng.randf_range(0.08, 0.5)), 0.09, CHAR
		)
	for k in range(7):
		var x := rng.randf_range(-hw, hw)
		var z := rng.randf_range(-1.4, 1.2)
		var turn := rng.randf() * TAU
		var log_end := Vector2(cos(turn), sin(turn)) * 0.7
		var tone := TIMBER * rng.randf_range(0.6, 1.1)
		KIT.beam(st, at.call(x, z, 0.09), at.call(x + log_end.x, z + log_end.y, 0.12), 0.15, tone)
