extends RefCounted
## The ground of the Solasi quarter that nobody walks on (World & Levels tool, not
## shipped): kerbs along the streets, a walled workshop yard behind and between the
## houses with the trade of its street in it, and what is left inside the burned shops.
## The pieces are in solasi_goods.gd. dress_solasi.gd calls plan() once the houses have
## their plots, then build().
##
## Which trade stands where follows the way through: lamps and glass by the furnace,
## carboys and casks round the stills, crucibles by the retort bank, books, herbs and
## lenses round the college. Nothing here stands on walkable ground, and nothing rises
## higher than the camera rule allows (dress_city.cap_at).

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FIELD := preload("res://tools/world/levels/field_kit.gd")
const GOODS := preload("res://tools/world/levels/solasi_goods.gd")

## Farther from the floor than this, the camera never sees the ground.
const OUT_OF_FRAME := 21.0
## How far outside the walkable ground the kerb runs, in metres.
const KERB_AT := 0.42
const KERB := Color(0.41, 0.39, 0.35, 0.25)
const WALL_HIGH := 1.25
const PLOTS := [Vector2(9.0, 8.5), Vector2(7.2, 7.0), Vector2(5.6, 5.6), Vector2(4.2, 4.4)]
## Corners between two houses or behind a landmark: one lot of goods and no walls.
const CORNERS := [Vector2(3.2, 3.0), Vector2(2.2, 2.0)]
const FLAG := Color(0.35, 0.33, 0.3, 0.25)
## The yards' own paving is smaller, browner and trodden into the earth, or it reads as a
## roof that has come down.
const YARD_FLAG := Color(0.27, 0.235, 0.195, 0.25)
## Metres between two rings, so that no view shows a pair of them.
const RINGS_APART := 26.0
## Plan north from which each street's trade begins.
const TRADES := [
	[0.0, ["crate", "cordwood", "rack", "cullet", "pipes", "sand", "cask"]],
	[64.0, ["cordwood", "crate", "cullet", "rack", "pipes", "sand", "bench"]],
	[88.0, ["carboys", "casks", "cordwood", "cloths", "bench", "carboys"]],
	[120.0, ["crucibles", "sand", "cordwood", "crucibles", "carboys", "sacks"]],
	[158.0, ["lenses", "books", "ring", "bench", "books", "casks"]],
	[195.0, ["herbs", "bench", "carboys", "herbs", "sacks", "cordwood"]],
	[222.0, ["lenses", "ring", "books", "crate", "cullet"]],
]
## What may stand in the middle of a yard that is big enough for it.
const MIDDLES := [
	[0.0, ["cart", "cullet_bank", "kiln"]],
	[88.0, ["cart", "casks", "carboys"]],
	[120.0, ["kiln", "cart", "sand"]],
	[158.0, ["ring", "cart", "cullet_bank"]],
	[195.0, ["cart", "ring", "beds"]],
]

var d: Object  # the zone's dresser
var b: Object  # the zone builder
var rng := RandomNumberGenerator.new()
var goods: RefCounted
var field: RefCounted
var plots := []
var _taken := {}
var _rings := []


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.get("b")
	rng.seed = int(b.z["seed"]) + 1700
	goods = GOODS.new(rng)
	field = FIELD.new(b, int(b.z["seed"]) + 1800)


## Finds room for the yards round what already stands, largest first.
func plan(landmarks: Node) -> void:
	_uncover_landmarks(landmarks)
	var town: Rect2 = d.get("town")
	var spots := []
	for y in range(int(town.position.y) + 3, int(town.end.y) - 3):
		for x in range(int(town.position.x) + 3, int(town.end.x) - 3):
			var s: float = b.field_at(b.sd_walk, x, y)
			if s > 1.2 and s < OUT_OF_FRAME and (x + y) % 2 == 0:
				spots.append(Vector2(x, y))
	if d.get("own_seeds") == true:
		d.call("_shuffle", spots)
	else:
		for i in range(spots.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t: Vector2 = spots[i]
			spots[i] = spots[j]
			spots[j] = t
	for size: Vector2 in PLOTS + CORNERS:
		for p: Vector2 in spots:
			var f: Vector2 = -d.call("_grad", p)
			var ground: Array = d.call("_plot_samples", p, f, size.x, size.y)
			if not _free(ground):
				continue
			var room := 99.0
			for q: Vector2 in ground:
				d.call("_occ_set", q.x, q.y)
				_taken[Vector2i(roundi(q.x), roundi(q.y))] = true
				room = minf(room, float(d.call("cap_at", q.x, q.y)))
			var plot := {"p": p, "f": f, "w": size.x - 0.5, "d": size.y - 0.4, "room": room}
			plot["corner"] = size in CORNERS
			plots.append(plot)
	print("solasi: %d yards and corners" % plots.size())


## Houses keep a wide circle clear round each landmark. A yard only needs to miss what is
## really built there, so inside those circles the ground counts as taken where something
## stands on it.
func _uncover_landmarks(landmarks: Node) -> void:
	var built := {}
	for n in landmarks.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var to_zone := mi.transform
		var up := mi.get_parent() as Node3D
		while up != null and up != landmarks:
			to_zone = up.transform * to_zone
			up = up.get_parent() as Node3D
		var faces := mi.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a := to_zone * faces[i]
			var e1 := to_zone * faces[i + 1] - a
			var e2 := to_zone * faces[i + 2] - a
			var steps := maxi(1, ceili(maxf(e1.length(), e2.length()) / 0.6))
			for j in range(steps + 1):
				for k in range(steps + 1 - j):
					var q := a + e1 * j / steps + e2 * k / steps
					if q.y > float(d.call("ground", q.x, -q.z)) + 0.12:
						built[Vector2i(roundi(q.x), roundi(-q.z))] = true
	var occ: PackedByteArray = d.get("occ")
	for kc: Array in d.get("city").get("keep_clear", []):
		var r := int(kc[2])
		for y in range(int(kc[1]) - r, int(kc[1]) + r + 1):
			for x in range(int(kc[0]) - r, int(kc[0]) + r + 1):
				if Vector2(x, y).distance_to(Vector2(kc[0], kc[1])) <= r:
					occ[b.idx(x, y)] = 1 if built.has(Vector2i(x, y)) else 0
	d.set("occ", occ)


func _free(ground: Array) -> bool:
	var town: Rect2 = d.get("town")
	for q: Vector2 in ground:
		if b.field_at(b.sd_walk, q.x, q.y) < 1.1 or b.field_at(b.sd_pool, q.x, q.y) < 1.8:
			return false
		if d.call("_occ_get", q.x, q.y) or not town.grow(-2.5).has_point(q):
			return false
	return true


## Whether a yard holds this spot, so that loose rubble and star-glass keep out of it.
func holds(p: Vector2) -> bool:
	return _taken.has(Vector2i(roundi(p.x), roundi(p.y)))


func build() -> void:
	_kerbs()
	_footway()
	for plot: Dictionary in plots:
		_yard(plot)
	for h: Dictionary in d.get("houses"):
		_shop(h)


# --- kerbs -----------------------------------------------------------------------


## The outline of the walkable ground, a step outside it, laid with long kerbstones.
func _kerbs() -> void:
	for line: Array in _outlines(KERB_AT):
		var run := []
		for p: Vector2 in line:
			if _kerbed(p):
				run.append(p)
				continue
			_lay_kerb(run)
			run = []
		_lay_kerb(run)


## A footway of worn flags inside the kerb, between it and the houses, broken up where
## carts have crossed it.
func _footway() -> void:
	for level: float in [1.0, 1.72]:
		for line: Array in _outlines(level):
			for i in range(line.size() - 1):
				var a: Vector2 = line[i]
				var z: Vector2 = line[i + 1]
				var n := maxi(1, roundi(a.distance_to(z) / 0.85))
				for k in range(n):
					_foot_flag(a.lerp(z, (k + 0.5) / n), z - a, a.distance_to(z) / n)


func _foot_flag(p: Vector2, along: Vector2, long: float) -> void:
	var gone: float = b.noise2.get_noise_2d(p.x * 1.1 + 200.0, p.y * 1.1)
	if gone < -0.12 or not _kerbed(p) or holds(p) or d.call("_occ_get", p.x, p.y):
		return
	if b.field_at(b.sd_walk, p.x, p.y) < 0.75:
		return
	if d.has_method("deal"):
		d.call("deal", 64, p.x, p.y, rng)
	var turn := atan2(along.y, along.x) + rng.randf_range(-0.05, 0.05)
	var at := Transform3D(
		Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, rng.randf_range(-0.03, 0.03)),
		Vector3(p.x, float(d.call("ground", p.x, p.y)) + rng.randf_range(-0.02, 0.02), -p.y)
	)
	var tone := FLAG * rng.randf_range(0.8, 1.2)
	tone.a = 0.25
	KIT.box(d.call("st_at", "yard", p), at, Vector3.ZERO, Vector3(long - 0.05, 0.12, 0.64), tone)


## Long stones, end to end and sunk nearly to the setts, so the line reads as an edge and
## throws no wide shadow on the street. A short run stands for nothing and is left out.
func _lay_kerb(run: Array) -> void:
	if run.size() < 6:
		return
	for k in range(run.size() - 1):
		var a: Vector2 = run[k]
		var along: Vector2 = run[k + 1] - a
		var n := maxi(1, roundi(along.length() / 0.95))
		for j in range(n):
			var p := a + along * (j + 0.5) / n
			if b.noise2.get_noise_2d(p.x * 1.4 + 520.0, p.y * 1.4) < -0.3:
				continue  # a stretch the carts have broken out
			if d.has_method("deal"):
				d.call("deal", 65, p.x, p.y, rng)
			var turn := Basis(Vector3.UP, atan2(along.y, along.x) + rng.randf_range(-0.02, 0.02))
			# Level with the street: where the ground climbs from it, the kerb is cut in.
			var lies: float = d.call("ground", p.x, p.y)
			var street := _street_by(p)
			var step: float = d.call("ground", street.x, street.y) + 0.17 - lies
			var up := clampf(step, 0.03, rng.randf_range(0.09, 0.13))
			var at := Transform3D(turn, Vector3(p.x, lies, -p.y))
			var tone := KERB * rng.randf_range(0.85, 1.12)
			tone.a = 0.25
			var size := Vector3(along.length() / n - 0.02, up + 0.2, 0.32)
			KIT.box(d.call("st_at", "yard", p), at, Vector3(0, (up - 0.2) * 0.5, 0), size, tone)


## The nearest spot on the street, a step in from its edge.
func _street_by(p: Vector2) -> Vector2:
	var out: Vector2 = d.call("_grad", p)
	return p - out.normalized() * (b.field_at(b.sd_walk, p.x, p.y) + 0.8)


## Kerbs and footways follow the paved streets only: not a dirt spill, a pool or a gate.
func _kerbed(p: Vector2) -> bool:
	var street := _street_by(p)
	if float(b.lerp_field(d.get("paved"), street.x, street.y)) < 0.6:
		return false
	if b.field_at(b.sd_pool, p.x, p.y) < 1.6:
		return false
	for way: String in ["entrance", "exit"]:  # the gate and the stair lie across the line
		var at: Array = b.z["markers"][way]
		if p.distance_to(Vector2(at[0], at[1])) < 5.0:
			return false
	return float(d.call("_in_ellipse", p, d.get("close_c"), d.get("close_r") * 1.15)) < 0.1


## Closed lines along which the walk field holds `level`, joined from grid cell to grid
## cell and smoothed, as plan points about a metre apart.
func _outlines(level: float) -> Array:
	var next := {}
	var at := {}
	for y in range(b.by0, b.by1):
		for x in range(b.bx0, b.bx1):
			var c := [
				Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)
			]
			var enters := []
			var leaves := []
			for k in range(4):
				var a: Vector2i = c[k]
				var z: Vector2i = c[(k + 1) % 4]
				var va: float = b.sd_walk[b.idx(a.x, a.y)] - level
				var vz: float = b.sd_walk[b.idx(z.x, z.y)] - level
				if (va < 0.0) == (vz < 0.0):
					continue
				var key := [mini(a.x, z.x), mini(a.y, z.y), a.x != z.x]
				at[key] = Vector2(a).lerp(Vector2(z), va / (va - vz))
				if va < 0.0:
					leaves.append(key)
				else:
					enters.append(key)
			for k in range(mini(enters.size(), leaves.size())):
				next[leaves[k]] = enters[k]
	var lines := []
	while not next.is_empty():
		var key: Array = next.keys()[0]
		var line := []
		while next.has(key):
			line.append(at[key])
			var on: Array = next[key]
			next.erase(key)
			key = on
		if line.size() > 8:
			line.append(line[0])
			lines.append(_smooth(line))
	return lines


func _smooth(line: Array) -> Array:
	for _k in range(3):
		var out := line.duplicate()
		for i in range(1, line.size() - 1):
			out[i] = (line[i - 1] + line[i] * 2.0 + line[i + 1]) * 0.25
		line = out
	var even := [line[0]]
	for p: Vector2 in line:
		if p.distance_to(even[even.size() - 1]) > 1.6:
			even.append(p)
	return even


# --- yards -----------------------------------------------------------------------


func _pick(table: Array, north: float) -> Array:
	var found: Array = table[0][1]
	for row: Array in table:
		if north >= float(row[0]):
			found = row[1]
	return found


## A place in a yard or a shop: local x across, z back from the front, turned by yaw.
func _on(p: Vector2, f: Vector2, x: float, z: float, yaw := 0.0) -> Transform3D:
	var side := Vector2(-f.y, f.x)
	var q := p + side * x + f * z
	var turn := Basis(Vector3.UP, atan2(f.x, -f.y) + yaw)
	return Transform3D(turn, Vector3(q.x, float(d.call("ground", q.x, q.y)), -q.y))


func _open(at: Transform3D) -> void:
	goods.call("into", d.call("st_at", "yard", Vector2(at.origin.x, -at.origin.z)))


func _yard(plot: Dictionary) -> void:
	var p: Vector2 = plot["p"]
	var f: Vector2 = plot["f"]
	var w: float = plot["w"]
	var deep: float = plot["d"]
	var room: float = plot["room"]
	var trade := _pick(TRADES, p.y)
	if d.has_method("deal"):
		d.call("deal", 60, p.x, p.y, rng)
	var turn := rng.randi() % trade.size()
	_flags(p, f, w, deep)
	if plot["corner"]:
		if room > 0.45:
			# Shelves and rails need a wall behind them, which a corner has not.
			var what: String = {"rack": "crate", "pipes": "cask"}.get(trade[turn], trade[turn])
			_put(what, _on(p, f, 0.0, -deep * 0.6), minf(room, 1.9), true)
		return
	_party_walls(p, f, w, deep, room)
	if room < 0.45:
		return
	# Along the back wall, under a roof where there is height for one.
	var roofed := room > 2.3 and rng.randf() < 0.55
	if roofed:
		var bay := _on(p, f, 0.0, -deep + 1.25)
		_open(bay)
		goods.call("lean_to", bay, w - 1.0, 1.9, minf(room, rng.randf_range(2.4, 2.9)))
	var x := -w * 0.5 + 1.4
	while x < w * 0.5 - 0.9:
		_put(trade[turn % trade.size()], _on(p, f, x, -deep + 1.05), minf(room, 1.9), true)
		turn += 1
		x += 2.1
	# Down one side wall, turned to the middle.
	var hand := 1.0 if rng.randf() < 0.5 else -1.0
	var z := -deep + 3.3
	while z < -1.2:
		var at := _on(p, f, hand * (w * 0.5 - 1.0), z, -hand * PI * 0.5)
		_put(trade[turn % trade.size()], at, minf(room, 1.7), true)
		turn += 1
		z += 2.2
	if w > 6.0:
		var table := _pick(MIDDLES, p.y)
		var at := _on(p, f, -hand * w * 0.16, -deep * 0.42, rng.randf_range(-0.7, 0.7))
		_put(table[rng.randi() % table.size()], at, minf(room, 2.2), false)


## One lot of goods, no higher than `room`.
func _put(what: String, at: Transform3D, room: float, walled: bool) -> void:
	_open(at)
	var some := rng.randf_range(0.75, 1.0)
	match what:
		"cordwood":
			goods.call("cordwood", at, 1.8, clampf(room * some, 0.4, 1.45))
		"crate":
			goods.call("crate", _nudge(at, -0.5), 1.0)
			if room > 1.2 and rng.randf() < 0.5:
				goods.call("crate", _nudge(at, -0.4, 0.0, 0.58), 0.85)
			goods.call("crate", _nudge(at, 0.6, 0.15), 0.85)
		"rack":
			goods.call("rack", at, 1.8, clampf(room, 0.9, 1.9))
		"cullet":
			goods.call("cullet", at, rng.randf_range(0.7, 0.95))
		"cullet_bank":
			goods.call("cullet", at, 1.35)
		"sand":
			var c: Color = [GOODS.SAND, GOODS.SAND * 0.55, Color(0.33, 0.31, 0.3)][rng.randi() % 3]
			c.a = 0.0
			goods.call("heap", at, 1.0, minf(room, 0.65), c)
			_shovel(at)
		"pipes":
			goods.call("pipes", at, minf(room, 1.7))
		"cask":
			goods.call("cask", at)
		"casks":
			for k in range(4 if walled else 3):
				var lying := k == 2 or room < 0.8
				goods.call("cask", _nudge(at, -0.8 + k * 0.66, 0.2 * (k % 2)), lying)
		"carboys":
			for k in range(rng.randi_range(2, 5)):
				goods.call(
					"carboy", _nudge(at, -0.8 + 0.8 * (k % 3) + 0.4 * (k / 3), 0.7 * (k / 3))
				)
		"books":
			goods.call("books", at, clampf(room, 0.4, 1.0))
		"crucibles":
			goods.call("crucibles", at, 4 if room > 1.35 else 3)
		"bench":
			goods.call("work_bench", at, 1.8)
		"sacks":
			goods.call("sacks", at, 4)
		"lenses":
			goods.call("lens_rack", at, 4, clampf(room * 0.4, 0.3, 0.62))
		"ring":
			for other: Vector3 in _rings:
				if at.origin.distance_to(other) < RINGS_APART:
					goods.call("books", at, clampf(room, 0.4, 0.8))
					return
			_rings.append(at.origin)
			goods.call("bronze_ring", at, clampf(room * 0.62, 0.5, 1.15))
		"herbs", "cloths":
			if room > 1.3:
				goods.call("drying_rack", at, 1.9, minf(room, 1.85), what == "cloths")
			else:
				goods.call("sacks", at, 3)
		"beds":
			_bed(at)
		"cart":
			if room > 1.1:
				goods.call("cart", at)
			else:
				goods.call("crate", at, 1.0)
		"kiln":
			if room > 1.4:
				goods.call("pot_kiln", at, minf(room, 2.0), null)
			else:
				goods.call("crucibles", at, 3)


func _nudge(at: Transform3D, x: float, z := 0.0, y := 0.0) -> Transform3D:
	var turn := Basis(Vector3.UP, rng.randf_range(-0.16, 0.16))
	return at * Transform3D(turn, Vector3(x, y, z))


func _shovel(at: Transform3D) -> void:
	var st: SurfaceTool = goods.get("st")
	KIT.beam(st, at * Vector3(0.5, 0.25, 0.3), at * Vector3(0.95, 1.15, 0.45), 0.045, GOODS.OAK)


func _bed(at: Transform3D) -> void:
	var st: SurfaceTool = goods.get("st")
	KIT.box(st, at, Vector3(0, 0.14, 0), Vector3(2.6, 0.3, 1.3), Color(0.12, 0.1, 0.085, 0.0))
	for sz: float in [-1.0, 1.0]:
		KIT.box(st, at, Vector3(0, 0.17, sz * 0.68), Vector3(2.75, 0.36, 0.07), GOODS.BOARD)
	for k in range(26):
		var foot := Vector3(rng.randf_range(-1.2, 1.2), 0.28, rng.randf_range(-0.55, 0.55))
		var up := Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.2, 0.6), 0.05)
		KIT.beam(st, at * foot, at * (foot + up), 0.025, Color(0.32, 0.29, 0.22, 0.0))


## Low walls on three sides, broken down in stretches; the front stands open.
func _party_walls(p: Vector2, f: Vector2, w: float, deep: float, room: float) -> void:
	var r := Vector2(-f.y, f.x) * w * 0.5
	var line := []
	for c: Vector2 in [p + r, p + r - f * deep, p - r - f * deep, p - r]:
		line.append([c.x, c.y])
	# Where the camera looks over it at the street, only its lowest courses are left.
	var high := clampf(rng.randf_range(0.8, WALL_HIGH), 0.4, maxf(room, 0.4))
	var stands := func(q: Vector2) -> float:
		var n: float = b.noise2.get_noise_2d(q.x * 1.1 + 700.0, q.y * 1.1)
		return minf(
			high * 1.3 * smoothstep(-0.55, -0.1, n), maxf(float(d.call("cap_at", q.x, q.y)), 0.42)
		)
	field.call("dry_wall", d, line, high, stands)


## Big worn flags, laid by hand and lost toward the front, earth and ash between them.
func _flags(p: Vector2, f: Vector2, w: float, deep: float) -> void:
	var z := -0.7
	var row := 0
	while z > -deep + 0.6:
		var x := -w * 0.5 + 0.7 + (row % 2) * 0.35
		var long := rng.randf_range(0.42, 0.56)
		while x < w * 0.5 - 0.6:
			var wide := rng.randf_range(0.42, 0.82)
			var at := _on(p, f, x + wide * 0.5, z)
			var n: float = b.noise2.get_noise_2d(at.origin.x * 1.6, at.origin.z * 1.6 + 90.0)
			if n > -0.14 and rng.randf() < 0.92 and x + wide < w * 0.5 - 0.35:
				var sunk := rng.randf_range(-0.045, -0.015)
				var lie := Basis(Vector3.UP, rng.randf_range(-0.09, 0.09))
				var tone := YARD_FLAG * rng.randf_range(0.75, 1.15)
				tone.a = 0.25
				var st: SurfaceTool = d.call("st_at", "yard", Vector2(at.origin.x, -at.origin.z))
				var on := at * Transform3D(lie, Vector3(0, sunk, 0))
				KIT.box(st, on, Vector3(0, 0, 0), Vector3(wide - 0.09, 0.12, long - 0.09), tone)
			x += wide
		z -= long
		row += 1


# --- shops -------------------------------------------------------------------------


## What stands in and before a house: a step at the door, a trade sign, shutters, and in
## the ones that lost their roof the hearth, the floor and the goods.
func _shop(h: Dictionary) -> void:
	var p: Vector2 = h["p"]
	var f: Vector2 = h["f"]
	var w: float = h["w"]
	var deep: float = h["d"]
	var hw: float = h["hw"]
	var kind: String = h["kind"]
	if b.field_at(b.sd_walk, p.x, p.y) > OUT_OF_FRAME:
		return
	if d.has_method("deal"):
		d.call("deal", 61, p.x, p.y, rng)
	if h["street"] and kind != "stub":
		_front(h)
	if kind in ["roofed", "tower"] or h["burning"] == 2:
		return
	_flags(p - f * 0.4, f, w - 0.6, deep - 1.0)
	var room := minf(maxf(hw - 0.2, 0.4), 2.4)
	var back := _on(p, f, rng.randf_range(-0.15, 0.15) * w, -deep + 0.6)
	_open(back)
	if hw > 1.0:
		goods.call("hearth", back, minf(hw + 0.2, maxf(float(h["cap"]), 0.8)))
	var trade := _pick(TRADES, p.y)
	var turn := rng.randi() % trade.size()
	for hand: float in [-1.0, 1.0]:
		var z := -deep + 1.9
		while z < -1.6:
			if rng.randf() < 0.75:
				var at := _on(p, f, hand * (w * 0.5 - 1.1), z, -hand * PI * 0.5)
				_put(trade[turn % trade.size()], at, room, true)
			turn += 1
			z += 2.2


func _front(h: Dictionary) -> void:
	var p: Vector2 = h["p"]
	var f: Vector2 = h["f"]
	var w: float = h["w"]
	var hw: float = h["hw"]
	var at := _on(p, f, 0.0, 0.0)
	_open(at)
	var st: SurfaceTool = goods.get("st")
	var worn := Color(0.44, 0.42, 0.38, 0.25)
	KIT.box(st, at, Vector3(w * 0.25, 0.04, 0.2), Vector3(1.35, 0.22, 0.4), worn)
	if hw < 3.6 or h["kind"] == "tower":
		return
	if rng.randf() < 0.6 and not d.call("has_panes", at.origin):
		# Head room over the street, which may lie higher than the house does.
		var tip := at * Vector3(w * 0.02, 0.0, 0.8)
		var climb := maxf(float(d.call("ground", tip.x, -tip.z)) - at.origin.y, 0.0)
		_sign(at * Transform3D(Basis(), Vector3(w * 0.02, 3.35 + climb, 0.0)), p.y)
	if hw > 4.6 and h["kind"] != "jettied" and h["burning"] == 0:
		_shutters(st, at, w, hw)


## Faded board shutters on the upper windows, one here and there hanging by a hinge.
func _shutters(st: SurfaceTool, at: Transform3D, w: float, hw: float) -> void:
	var dyes := [
		Color(0.17, 0.165, 0.16, 0.0), Color(0.25, 0.13, 0.1, 0.0), Color(0.4, 0.33, 0.19, 0.0)
	]
	var dye: Color = dyes[rng.randi() % 3]
	var y := 3.4
	while y + 1.2 < hw - 0.2:
		for wx: float in [-w * 0.24, w * 0.24]:
			for sx: float in [-1.0, 1.0]:
				if rng.randf() < 0.2:
					continue
				var slip := rng.randf_range(0.12, 0.3) if rng.randf() < 0.2 else 0.0
				var hung := Basis(Vector3.BACK, slip * sx)
				var on := (
					at * Transform3D(hung, Vector3(wx + sx * 0.6, y + 0.58 - slip * 0.4, 0.08))
				)
				var tone := dye * rng.randf_range(0.8, 1.15)
				tone.a = 0.0
				KIT.box(st, on, Vector3.ZERO, Vector3(0.38, 1.16, 0.05), tone)
				for by: float in [-0.38, 0.38]:
					KIT.box(st, on, Vector3(0, by, 0.035), Vector3(0.38, 0.09, 0.03), tone * 0.7)
		y += 2.6


## A trade sign on an iron bracket: a globe, a still, a star or a lens.
func _sign(at: Transform3D, north: float) -> void:
	var st: SurfaceTool = goods.get("st")
	var iron: Color = GOODS.IRON
	KIT.beam(st, at * Vector3(0, 0, 0), at * Vector3(0, 0, 1.05), 0.06, iron)
	KIT.beam(st, at * Vector3(0, -0.5, 0.02), at * Vector3(0, -0.02, 0.6), 0.045, iron)
	var hang := at * Transform3D(Basis(), Vector3(0, -0.12, 0.78))
	KIT.beam(st, hang * Vector3(0, 0.12, 0), hang.origin, 0.03, iron)
	if north < 88.0:
		goods.call("globe", hang * Transform3D(Basis(), Vector3(0, -0.52, 0)), 0.24, GOODS.GLASS[0])
	elif north < 158.0:
		var still := hang * Transform3D(Basis(), Vector3(0, -0.6, 0))
		goods.call(
			"turned",
			still,
			[[0.12, 0.0], [0.24, 0.12], [0.17, 0.3], [0.05, 0.42], [0.11, 0.5], [0.02, 0.6]],
			GOODS.COPPER
		)
		KIT.beam(
			st, still * Vector3(0, 0.48, 0.08), still * Vector3(0, 0.1, 0.42), 0.05, GOODS.COPPER
		)
	elif north < 215.0:
		for k in range(4):
			var a := PI * k / 4.0
			var arm := Vector3(0, sin(a), cos(a)) * (0.34 if k % 2 == 0 else 0.22)
			var mid := Vector3(0, -0.36, 0)
			KIT.beam(st, hang * (mid - arm), hang * (mid + arm), 0.07, GOODS.BRONZE * 1.25)
	else:
		var on := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, -0.36, 0))
		goods.call("blank", hang * on, 0.32)


# --- what has grown ------------------------------------------------------------------


## Ash-dulled weeds in the cracks and corners, dock and bramble in the forsaken yards, ivy
## up the walls. Nothing on the floor, so nothing hides a foot.
func grow(holder: Node) -> void:
	var ashen: Array[Color] = [
		Color(0.25, 0.24, 0.19), Color(0.19, 0.2, 0.13), Color(0.33, 0.3, 0.21)
	]
	var straw: Array[Color] = [Color(0.4, 0.35, 0.22), Color(0.3, 0.28, 0.17)]
	var kinds := {
		"YardWeeds": field.call("grass", "yard_weeds", ashen, 26, Vector2(0.14, 0.44), 0.36, 0.8),
		"YardTussock": field.call("grass", "yard_tussock", straw, 40, Vector2(0.3, 0.62), 0.2, 0.8),
		"YardDock": field.call("seed_stalks", "yard_dock", Color(0.19, 0.145, 0.11), 4, 0.95),
		"YardBramble": field.call("bramble", "yard_bramble", Color(0.16, 0.09, 0.075), 14, 1.0),
	}
	var at := {}
	for k: String in kinds:
		at[k] = []
	var town: Rect2 = d.get("town")
	var y := town.position.y + 2.0
	while y < town.end.y - 2.0:
		var x := town.position.x + 2.0
		while x < town.end.x - 2.0:
			if d.has_method("deal"):
				d.call("deal", 62, x, y, rng)
			var p := Vector2(x + rng.randf_range(-0.35, 0.35), y + rng.randf_range(-0.35, 0.35))
			var kind := _weed(p)
			if kind != "":
				var size := rng.randf_range(0.7, 1.25)
				at[kind].append(b.call("_ground_xf", p.x, p.y, size, rng.randf() * TAU, 0.03))
			x += 0.72
		y += 0.72
	for k: String in kinds:
		b.call("_scatter", holder, k, kinds[k], at[k], false)
	_ivy(holder)


func _weed(p: Vector2) -> String:
	var s: float = b.field_at(b.sd_walk, p.x, p.y)
	if s < 0.55 or s > OUT_OF_FRAME or b.field_at(b.sd_pool, p.x, p.y) < 1.2:
		return ""
	var yard := holds(p)
	if d.call("_occ_get", p.x, p.y) and not yard:
		return ""
	var patch: float = b.noise2.get_noise_2d(p.x * 0.8 + 30.0, p.y * 0.8) * 0.5 + 0.5
	var roll := rng.randf()
	if roll < (0.1 if yard else 0.2) + 0.5 * smoothstep(0.42, 0.72, patch):
		return "YardWeeds"
	if roll > 0.985:
		return "YardDock"
	if roll > 0.975 and s > 2.0:
		return "YardBramble"
	return "YardTussock" if roll > 0.95 else ""


## Ivy on the street fronts of houses that did not burn, up the corner past the door: it
## never hangs across an opening.
func _ivy(holder: Node) -> void:
	var meshes := [
		field.call("ivy", "yard_ivy_broad", 1.5, 4.4, 280),
		field.call("ivy", "yard_ivy_narrow", 1.0, 5.4, 200),
	]
	var at := [[], []]
	for h: Dictionary in d.get("houses"):
		var p: Vector2 = h["p"]
		if d.has_method("deal"):
			d.call("deal", 63, p.x, p.y, rng)
		if h["burning"] > 0 or float(h["hw"]) < 4.4 or h["kind"] == "jettied" or rng.randf() > 0.4:
			continue
		if b.field_at(b.sd_walk, p.x, p.y) > OUT_OF_FRAME:
			continue
		var pier := float(h["w"]) * 0.25 - 0.5  # wall between the door and the corner
		if pier < 0.9:
			continue
		var on := _on(p, h["f"], float(h["w"]) * 0.5 - pier * 0.42, 0.05)
		var size := Vector3.ONE * rng.randf_range(0.8, 1.0)
		at[0 if pier > 1.5 else 1].append(on.scaled_local(size))
	b.call("_scatter", holder, "YardIvyBroad", meshes[0], at[0], false)
	b.call("_scatter", holder, "YardIvyNarrow", meshes[1], at[1], false)
