extends "res://tools/world/levels/strand_crossings.gd"
## What the sea and the winter have left on the Drowned Strand (World & Levels tool,
## not shipped): the upturned currach, heaps of kelp, a whale's bones, a sea chest
## burst on the sand, and boulders breaking through the machair. Called by
## dress_strand.gd. References: the starting-wreck and drowned-strand-dunes concept
## packs; a west-coast hide currach stored keel up; Laminaria cast up by a storm.
## Original work.

const DRAPE := preload("res://tools/world/levels/cloth_drape.gd")
const TARRED := Color(0.105, 0.09, 0.072, 0.0)
const LATH := Color(0.34, 0.29, 0.21, 0.0)
const KELP_DARK := Color(0.085, 0.066, 0.028, 0.0)
const KELP := Color(0.225, 0.165, 0.052, 0.0)
const KELP_PALE := Color(0.33, 0.275, 0.12, 0.0)
const WHALEBONE := Color(0.47, 0.45, 0.385, 0.0)
## Weathered limestone and dolerite of the machair, paler than the wet reef.
const FIELD := Color(0.31, 0.305, 0.28, 0.0)


func landmark(holder: Node, l: Dictionary) -> void:
	begin(l["pos"][0], l["pos"][1], null, 90.0 - float(l.get("yaw", 0.0)))
	match String(l["kind"]):
		"wrack_heap":
			_kelp_heap(Vector3(3.0, 0.62, 1.9), 330)
		"whale_bones":
			_whale()
		_:
			super(holder, l)
			return
	finish(holder, "LM_" + String(l["id"]))


# --- props the layout names (the parent's prop() finds them by kind) ------------


func _p_outcrop(size: float) -> void:
	## Rock breaking through the turf: one big boulder with smaller ones shouldering out
	## of the sod round it, all sunk to a third.
	var tall := 0.62 * size
	SHORE.stone(
		st,
		on_ground(-0.12 * size, 0.0, tall * 0.22),
		Vector3(0.78, 0.5, 0.6) * size,
		FIELD,
		rng,
		6,
		0.8
	)
	for k in range(int(4 + size * 3)):
		var ang := rng.randf() * TAU
		var far := rng.randf_range(0.55, 1.05) * size
		var big := rng.randf_range(0.16, 0.42) * size * (1.25 - 0.55 * far / size)
		SHORE.stone(
			st,
			on_ground(cos(ang) * far, sin(ang) * far * 0.72, big * 0.1),
			Vector3(big * 1.25, big * 0.72, big),
			FIELD.lerp(BASALT, rng.randf() * 0.35),
			rng,
			4 if big > 0.3 else 3,
			0.7
		)


func _p_wrack_heap() -> void:
	_kelp_heap(Vector3(1.6, 0.55, 1.15), 150)
	# The fork they left standing in it.
	KIT.beam(st, on_ground(0.3, 0, 0.3), on_ground(0.55, 0.1, 1.75), 0.05, GREY_OAK)


func _p_currach() -> void:
	## Drawn up above the tide and turned over, as every boat on this coast is: tarred
	## hides over laths, keel up on four stones, her oars slid under her and a stone on
	## a rope over the bow against the wind.
	for sx: float in [-1.75, 1.5]:
		for sz: float in [-0.5, 0.5]:
			SHORE.stone(st, on_ground(sx, sz, 0.06), Vector3(0.27, 0.2, 0.22), FIELD, rng, 3, 0.4)
	var lie := Transform3D(Basis(Vector3.BACK, 0.02), on_ground(0, 0, 0.2))
	var length := 5.8
	var stations := 30
	var round_her := 18
	var grid := []
	for i in range(stations + 1):
		var row := []
		for j in range(round_her + 1):
			row.append(lie * _hide_at(float(i) / stations, float(j) / round_her, length))
		grid.append(row)
	for i in range(stations):
		for j in range(round_her):
			var quad := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var i1 := i + q.x
				var j1 := j + q.y
				var du: Vector3 = grid[mini(i1 + 1, stations)][j1] - grid[maxi(i1 - 1, 0)][j1]
				var dv: Vector3 = grid[i1][mini(j1 + 1, round_her)] - grid[i1][maxi(j1 - 1, 0)]
				var nrm := dv.cross(du).normalized()
				var mid: Vector3 = lie * Vector3((float(i1) / stations - 0.5) * length, 0.0, 0.0)
				if nrm.dot(grid[i1][j1] - mid) < 0.0:
					nrm = -nrm
				quad.append([grid[i1][j1], nrm, _hide_tone(i1, j1, round_her)])
			SHORE.face(st, quad)
	# Gunwales in pale ash, the runner along her keel, and the square stern.
	for j: int in [0, round_her]:
		for i in range(stations):
			KIT.beam(st, grid[i][j], grid[i + 1][j], 0.075, LATH * rng.randf_range(0.85, 1.05))
	var top := round_her / 2
	for i in range(2, stations - 3):
		var up := Vector3(0, 0.02, 0)
		KIT.beam(st, grid[i][top] + up, grid[i + 1][top] + up, 0.06, LATH * 0.8)
	var heel: Vector3 = (grid[0][0] + grid[0][round_her]) * 0.5
	for j in range(round_her):
		KIT.tri(st, grid[0][j], grid[0][j + 1], heel, TARRED * 0.8, lie.basis * Vector3.LEFT)
	# Her oars, blades aft, and the stone that holds her down.
	for s: float in [-0.92, 0.98]:
		spar(on_ground(-2.3, s, 0.07), on_ground(1.4, s * 0.9, 0.1), 0.04, 0.03, SALT_OAK, 6)
		KIT.beam(
			st, on_ground(-2.95, s * 1.02, 0.06), on_ground(-2.2, s, 0.07), 0.13, SALT_OAK * 1.05
		)
	var over := []
	for j in range(1, round_her):
		over.append(lie * (_hide_at(0.74, float(j) / round_her, length) * Vector3(1.0, 1.03, 1.05)))
	over.push_front(on_ground(1.5, 0.95, 0.08))
	over.push_back(on_ground(1.5, -0.95, 0.08))
	SHORE.tube(st, over, over.map(func(_p: Vector3) -> float: return 0.022), ROPE * 1.1, 4)
	for s: float in [-1.0, 1.0]:
		SHORE.stone(
			st, on_ground(1.52, s * 1.05, 0.1), Vector3(0.24, 0.17, 0.2), FIELD * 1.1, rng, 3, 0.3
		)
	_coil(2.7, 0.75, 0.24)


## A point on the currach's skin, keel up: `u` from stern to bow, `v` round her.
func _hide_at(u: float, v: float, length: float) -> Vector3:
	var beam := 0.7 * lerpf(0.8, 1.0, smoothstep(0.0, 0.35, u))
	beam *= pow(maxf(1.0 - pow(u, 5.0), 0.0), 0.62)
	var deep := 0.6 * (1.0 - 0.12 * smoothstep(0.3, 0.0, u) - 0.5 * smoothstep(0.62, 1.0, u))
	# Upside down her bow, which rides high afloat, dips to the sand.
	var gunwale := 0.12 - 0.12 * smoothstep(0.55, 1.0, u)
	var ang := PI * v
	# Hide sags between the ribs and stands proud on the laths.
	var lath := 0.014 * cos(v * PI * 18.0) + 0.022 * cos(u * PI * 26.0)
	var across := signf(cos(ang)) * pow(absf(cos(ang)), 0.8)
	return Vector3(
		(u - 0.5) * length, gunwale + pow(sin(ang), 0.72) * (deep + lath), across * (beam + lath)
	)


func _hide_tone(i: int, j: int, round_her: int) -> Color:
	var tone := TARRED * (0.9 + 0.35 * absf(sin(j * 1.9 + i * 0.13)))
	# Four hides sewn end to end, the seams payed with fresh tar, then a paler patch.
	if i % 7 == 3:
		tone *= 0.55
	elif i in [12, 13, 14] and j in [5, 6, 7]:
		tone = LATH * 0.62
	# Salt has dried white along her turned-up keel.
	tone = tone.lerp(LATH * 0.7, 0.4 * smoothstep(0.75, 1.0, sin(PI * j / round_her)))
	tone.a = 0.0
	return tone


func _p_sea_chest() -> void:
	## A chest the sea threw high and burst: its lid torn back, sand washed in, and
	## somebody's whole life spilled down the beach, cloth first.
	var box := Transform3D(
		Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.5), on_ground(0, 0, 0.12)
	)
	for side: Array in [
		[0, 0.29, 1.05, 0.05], [0, -0.29, 1.05, 0.05], [0.5, 0, 0.05, 0.6], [-0.5, 0, 0.05, 0.6]
	]:
		KIT.box(
			st, box, Vector3(side[0], 0.26, side[1]), Vector3(side[2], 0.52, side[3]), OAK * 1.6
		)
	for sx: float in [-0.36, 0.36]:
		KIT.box(st, box, Vector3(sx, 0.26, 0.325), Vector3(0.07, 0.54, 0.02), IRON * 1.8)
	# What the sea left in it: a drift of sand over folded linen, and one sleeve hanging out.
	KIT.box(st, box, Vector3(0, 0.2, 0), Vector3(0.96, 0.04, 0.54), OAK * 0.9)
	for fold: Array in [
		[Vector3(-0.24, 0.27, -0.06), Vector3(0.42, 0.06, 0.34), WOOL * 0.55],
		[Vector3(-0.23, 0.33, -0.05), Vector3(0.39, 0.05, 0.31), WOOL * 0.68],
		[Vector3(0.22, 0.25, 0.02), Vector3(0.38, 0.07, 0.36), Color(0.14, 0.12, 0.085, 0.0)],
		[Vector3(0.24, 0.31, 0.0), Vector3(0.31, 0.05, 0.26), Color(0.24, 0.2, 0.14, 0.0)]
	]:
		var lie := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
		KIT.box(st, box * Transform3D(lie, fold[0]), Vector3.ZERO, fold[1], fold[2])
	var lid := Transform3D(
		Basis(Vector3.UP, 1.1) * Basis(Vector3.RIGHT, 0.12), on_ground(-1.2, -0.5, 0.06)
	)
	KIT.box(st, lid, Vector3.ZERO, Vector3(1.08, 0.07, 0.6), OAK * 1.8)
	for sx: float in [-0.36, 0.36]:
		KIT.box(st, lid, Vector3(sx, 0.045, 0), Vector3(0.07, 0.02, 0.6), IRON * 1.8)
	# A mantle, a shirt and a child's shirt, trailing toward the water.
	_dropped_cloth(
		Vector2(0.1, 1.35),
		Vector2(1.7, 1.25),
		0.35,
		INDIGO.lerp(OAK, 0.35).lerp(WOOL, 0.08),
		"mantle"
	)
	_dropped_cloth(Vector2(1.6, 0.9), Vector2(1.7, 1.45), -0.6, WOOL.lerp(OAK, 0.3) * 0.72, "shirt")
	_dropped_cloth(
		Vector2(-1.25, 1.05), Vector2(1.4, 1.2), 0.9, MADDER.lerp(OAK, 0.35) * 0.85, "shirt"
	)
	# A comb, a cup, two spoons and a shoe: flecks at the game camera, but somebody's.
	SHORE.stone(st, on_ground(0.95, 1.95, 0.04), Vector3(0.09, 0.08, 0.09), OAK * 2.0, rng)
	KIT.beam(st, on_ground(-0.45, 2.3, 0.02), on_ground(-0.25, 2.35, 0.02), 0.07, WHALEBONE)
	KIT.beam(st, on_ground(0.55, 2.4, 0.02), on_ground(0.75, 2.25, 0.02), 0.03, WHALEBONE * 0.9)
	SHORE.stone(st, on_ground(-1.35, 1.75, 0.05), Vector3(0.15, 0.07, 0.07), TARRED * 1.6, rng)


## One sodden piece of clothing, let fall where the wave let go of it: "mantle" is a half
## round of wool with a pale border, "shirt" has its two sleeves flung out.
func _dropped_cloth(mid: Vector2, size: Vector2, turn: float, col: Color, cut: String) -> void:
	var ax := Vector2.from_angle(turn)
	var ay := Vector2(-ax.y, ax.x)
	var noise: FastNoiseLite = b.noise2
	var seam := rng.randf() * 50.0
	var cloth: RefCounted = DRAPE.new(
		30,
		24,
		size,
		func(u: float, v: float) -> Vector3:
			# Thrown down short of its full size, so that it has to lie in folds.
			var p := mid + ax * (u - 0.5) * size.x * 0.78 + ay * (v - 0.5) * size.y * 0.8
			p += ax * 0.16 * sin(v * 5.0 + seam)
			var lie := on_ground(p.x, p.y, 0.32)
			lie.y += 0.4 * noise.get_noise_2d(u * 26.0 + seam, v * 26.0)
			return lie
	)
	cloth.ground = func(px: float, pz: float) -> float: return ground(px, pz) + 0.12
	cloth.lift = 0.0
	cloth.ply = 0.002
	if cut == "shirt":
		cloth.torn = func(u: float, v: float) -> bool:
			var off := absf(u - 0.5)
			var neck := Vector2(off * 1.3, v).length() < 0.11
			return neck or (off > 0.29 and v > 0.42 - 0.3 * (off - 0.29))
	else:
		cloth.torn = func(u: float, v: float) -> bool:
			return Vector2((u - 0.5) * 2.0, v).length() > 0.97
	cloth.settle(60)
	cloth.draw(
		st,
		func(u: float, v: float, _p: Vector3, crest: float) -> Color:
			var hem := Vector2((u - 0.5) * 2.0, v).length()
			var band := smoothstep(0.84, 0.86, hem) if cut == "mantle" else 0.0
			var tone := col.lerp(WOOL * 0.7, band * 0.55)
			tone *= 0.95 + 0.25 * noise.get_noise_2d(u * 60.0, v * 60.0)
			return tone * clampf(1.05 + crest * 7.0, 0.55, 1.45)
	)


## A slide-car with solid wheels, heaped with wrack to feed somebody's field over the winter.
func _p_cart() -> void:
	var t := Transform3D(Basis(Vector3.BACK, 0.1), on_ground(0, 0, 0.62))
	for k in range(6):
		var tone := GREY_OAK * rng.randf_range(0.75, 1.05)
		KIT.box(st, t, Vector3(0, 0, -0.44 + k * 0.176), Vector3(1.9, 0.07, 0.165), tone)
	for s: float in [-1.0, 1.0]:
		# A hurdle side: two rails on stakes.
		for k in range(5):
			var foot := Vector3(-0.88 + k * 0.44, 0.0, s * 0.53)
			var top := foot + Vector3(rng.randf_range(-0.03, 0.03), 0.5, s * 0.06)
			SHORE.tube(st, [t * foot, t * top], [0.032, 0.026], OAK * 1.5, 6)
		for h: float in [0.2, 0.4]:
			var rail := [
				Vector3(-0.98, h, s * 0.55),
				Vector3(0, h + 0.02, s * 0.58),
				Vector3(0.98, h, s * 0.55)
			]
			SHORE.tube(
				st,
				rail.map(func(p: Vector3) -> Vector3: return t * p),
				[0.03, 0.034, 0.028],
				GREY_OAK,
				6
			)
		var shaft := [
			Vector3(0.9, 0, s * 0.45), Vector3(1.7, 0.03, s * 0.42), Vector3(2.5, -0.02, s * 0.36)
		]
		SHORE.tube(
			st,
			shaft.map(func(p: Vector3) -> Vector3: return t * p),
			[0.055, 0.05, 0.04],
			GREY_OAK * 1.05,
			7
		)
		_block_wheel(t, Vector3(-0.1, -0.12, s * 0.68), s)
	SHORE.tube(
		st, [t * Vector3(-0.1, -0.12, -0.86), t * Vector3(-0.1, -0.12, 0.86)], [0.05, 0.05], OAK, 7
	)
	# The load: a dark mound, and straps slung over it and down the sides.
	SHORE.stone(st, t * Vector3(0, 0.22, 0), Vector3(0.95, 0.36, 0.5), KELP_DARK * 1.1, rng, 5)
	for k in range(150):
		var p := Vector3(rng.randf_range(-0.95, 0.95), 0.0, rng.randf_range(-0.6, 0.6))
		var way := rng.randf() * TAU
		var pts := []
		for q in range(6):
			var out := Vector2(p.x / 1.0, p.z / 0.62).length()
			var h := 0.2 + 0.42 * sqrt(maxf(1.0 - out * out, 0.0))
			if out > 1.0:
				h = maxf(0.2 - (out - 1.0) * 1.3, -0.08)  # it hangs over the rail
			pts.append(t * Vector3(p.x, h + 0.02 * (k % 3), p.z))
			way += rng.randf_range(-0.5, 0.5)
			p += Vector3(cos(way), 0, sin(way)) * 0.12
		var tone := KELP_DARK.lerp(KELP, 0.3 + 0.7 * rng.randf())
		if rng.randf() < 0.1:
			tone = KELP_PALE * 0.9
		SHORE.strap(st, pts, rng.randf_range(0.05, 0.12), tone * 0.75, tone)


## Three planks pegged edge to edge and cut round, worn at the rim.
func _block_wheel(t: Transform3D, hub: Vector3, s: float) -> void:
	const R := 0.52
	for face: float in [-1.0, 1.0]:
		for k in range(20):
			var a0 := TAU * k / 20.0
			var a1 := TAU * (k + 1) / 20.0
			var rim := func(a: float, z: float) -> Vector3:
				return t * (hub + Vector3(cos(a) * R, sin(a) * R, z * 0.05))
			var mid: float = sin((a0 + a1) * 0.5)
			var plank: float = [0.8, 1.05, 0.88][clampi(int((mid + 1.0) * 1.5), 0, 2)]
			var out := (t.basis * Vector3(0, 0, face)).normalized()
			var tone := GREY_OAK * plank
			var hold := [[t * (hub + Vector3(0, 0, face * 0.06)), out, tone * 0.9]]
			for q: float in [a0, a1, a1]:
				hold.append([rim.call(q, face), out, tone])
			SHORE.face(st, hold)
			if face > 0.0:
				var n0 := t.basis * Vector3(cos(a0), sin(a0), 0)
				var n1 := t.basis * Vector3(cos(a1), sin(a1), 0)
				var worn := GREY_OAK * 0.7
				SHORE.face(
					st,
					[
						[rim.call(a0, 1.0), n0, worn],
						[rim.call(a1, 1.0), n1, worn],
						[rim.call(a1, -1.0), n1, worn],
						[rim.call(a0, -1.0), n0, worn]
					]
				)
	for h: float in [-0.18, 0.18]:
		KIT.box(st, t, hub + Vector3(0, h, s * 0.065), Vector3(0.62, 0.06, 0.03), OAK * 1.2)
	SHORE.stone(st, t * (hub + Vector3(0, 0, s * 0.08)), Vector3(0.1, 0.1, 0.09), OAK, rng, 3)


# --- the tide's work ------------------------------------------------------------


## A bank of storm-cast kelp `size` (half length, height, half width): a dark rotting
## mound with the last tide's straps still limp and shining over it, all combed one way.
func _kelp_heap(size: Vector3, straps: int) -> void:
	const N := 22
	var noise: FastNoiseLite = b.noise2
	var top := func(x: float, z: float) -> float:
		var out := Vector2(x / size.x, z / size.z).length()
		out += 0.3 * noise.get_noise_2d(x * 7.0, z * 7.0)
		var h := size.y * pow(maxf(1.0 - out * out, 0.0), 0.8)
		return ground(x, z) + h * (0.8 + 0.5 * noise.get_noise_2d(x * 16.0 + 9.0, z * 16.0)) - 0.03
	var skin := func(x: float, z: float) -> Array:
		var p := Vector3(x, top.call(x, z), z)
		var dx: float = float(top.call(x + 0.15, z)) - float(top.call(x - 0.15, z))
		var dz: float = float(top.call(x, z + 0.15)) - float(top.call(x, z - 0.15))
		return [p, Vector3(-dx / 0.3, 1.0, -dz / 0.3).normalized()]
	for i in range(N):
		for j in range(N):
			var quad := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x := (float(i + q.x) / N * 2.0 - 1.0) * size.x * 1.15
				var z := (float(j + q.y) / N * 2.0 - 1.0) * size.z * 1.15
				var at: Array = skin.call(x, z)
				at.append(KELP_DARK * (0.8 + 0.5 * noise.get_noise_2d(x * 30.0, z * 30.0)))
				quad.append(at)
			SHORE.face(st, quad)
	for k in range(straps):
		var ang := rng.randf() * TAU
		var far := sqrt(rng.randf()) * 1.08
		var x := cos(ang) * far * size.x
		var z := sin(ang) * far * size.z
		var way := rng.randfn(0.5, 0.55) + (PI if rng.randf() < 0.3 else 0.0)
		var bend := rng.randf_range(-0.35, 0.35)
		var step := rng.randf_range(0.1, 0.22)
		var pts := []
		var lay := []
		for q in range(7):
			var at: Array = skin.call(x, z)
			var over := maxf((at[0] as Vector3).y, ground(x, z) + 0.01)
			pts.append(Vector3(x, over + 0.03 + 0.025 * absf(sin(q * 1.7 + k)), z))
			lay.append(at[1])
			way += bend
			x += cos(way) * step
			z += sin(way) * step
		var tone := KELP_DARK.lerp(KELP, 0.35 + 0.65 * rng.randf())
		if rng.randf() < 0.14:
			tone = KELP_PALE
		SHORE.strap(st, pts, rng.randf_range(0.06, 0.15), tone * 0.7, tone, lay)
	# Stalks with their holdfasts, bleached like antlers.
	for k in range(straps / 22):
		var ang := rng.randf() * TAU
		var a := on_ground(cos(ang) * size.x * 0.8, sin(ang) * size.z * 0.8, 0.0)
		a.y = float(top.call(a.x, a.z)) + 0.08
		var way := Vector3(cos(ang + 0.6), 0.1, sin(ang + 0.6))
		var end := a + way * rng.randf_range(0.6, 1.0)
		end.y = maxf(ground(end.x, end.z) + 0.04, end.y - 0.35)
		var mid := (a + end) * 0.5 + Vector3(0, 0.08, 0)
		SHORE.tube(st, [a, mid, end], [0.035, 0.028, 0.02], KELP_PALE * 1.1, 5)
		SHORE.stone(st, a, Vector3(0.1, 0.09, 0.1), KELP * 0.8, rng)


func _whale() -> void:
	## A whale the winter before last, picked clean: the sunk line of her back, ribs
	## standing out of the sand on the one side and fallen on the other, and the long
	## jawbones the wreckers have not yet carried off for a lintel. 9 m, all below the
	## hero's shoulder. PROPOSED for Story.
	for k in range(15):
		var t := k / 14.0
		var x := lerpf(-4.4, 2.4, t)
		var z := 0.35 * sin(t * 3.4)
		var big := 0.17 + 0.13 * sin(PI * clampf(t * 0.8 + 0.2, 0.0, 1.0))
		var lift := 0.1 + 0.06 * sin(k * 2.3)
		SHORE.stone(st, on_ground(x, z, lift), Vector3(big * 0.8, big, big), WHALEBONE, rng, 3)
		if k % 4 == 1:
			continue  # sand has it
		var spine := on_ground(x, z, lift + big * 0.6)
		var lean := Vector3(-0.12, 0.3 + big, 0.06 * sin(k * 1.3))
		SHORE.tube(st, [spine, spine + lean], [0.07, 0.035], WHALEBONE * 0.95, 5)
		for s: float in [-1.0, 1.0]:
			var tip := on_ground(x - 0.08, z + s * (0.42 + big), 0.05)
			SHORE.tube(st, [on_ground(x, z, lift), tip], [0.07, 0.035], WHALEBONE * 0.9, 5)
	for k in range(8):
		var t := k / 7.0
		var x := lerpf(-1.7, 2.1, t)
		var z := 0.35 * sin((x + 4.4) / 6.8 * 3.4)
		var span := 1.0 + 0.5 * sin(PI * (0.25 + 0.6 * t))
		for s: float in [-1.0, 1.0]:
			if (s > 0.0 and k in [2, 5]) or (s < 0.0 and k == 6):
				continue
			var pts := []
			if s > 0.0 and k in [1, 3, 6]:
				# Fallen: it lies on its side, half silted over.
				for q in range(7):
					var u := q / 6.0
					var out := 0.5 + span * 1.2 * u
					pts.append(
						on_ground(x + 0.7 * sin(u * 2.2), z + out, 0.04 + 0.03 * sin(u * PI))
					)
			else:
				for q in range(8):
					var a := lerpf(0.25, 2.15, q / 7.0)
					var h := sin(a) * span * 0.78
					pts.append(
						(
							on_ground(x - 0.35 * q / 7.0, z, 0.0)
							+ Vector3(0, h, s * (1.0 - cos(a)) * span * 0.72)
						)
					)
			var thick := []
			for q in range(pts.size()):
				thick.append(lerpf(0.075, 0.045, float(q) / pts.size()))
			SHORE.tube(st, pts, thick, WHALEBONE * rng.randf_range(0.8, 1.05), 6)
	# The skull, broken down to a wedge, and the two jaws bowed out in front of it.
	SHORE.stone(st, on_ground(3.1, 0.1, 0.16), Vector3(0.62, 0.42, 0.7), WHALEBONE * 0.9, rng, 5)
	SHORE.stone(st, on_ground(3.75, 0.05, 0.1), Vector3(0.6, 0.22, 0.32), WHALEBONE * 0.95, rng, 4)
	for s: float in [-1.0, 1.0]:
		var pts := []
		var thick := []
		for q in range(9):
			var u := q / 8.0
			var lift := (0.12 if s > 0.0 else 0.2 + 0.55 * u * u) + 0.05
			pts.append(on_ground(3.0 + 2.9 * u, s * (0.75 + 0.55 * sin(u * 2.6)), lift))
			thick.append(lerpf(0.15, 0.07, u))
		SHORE.tube(st, pts, thick, WHALEBONE, 7)
