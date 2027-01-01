extends RefCounted
## The houses of the Act 4 city, and the state and helpers every part of the city
## dresser shares (World & Levels tool, not shipped). dress_city.gd extends this
## with the ground, walls, landmarks, rubble and sky. Houses are gable-fronted
## stone, laid along every street edge and facing it: roofed, burned, jettied,
## tower houses, gutted shells and stubs, each capped by the camera rule (a wall
## of height H hides 1.41 H of ground behind it). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const CLOTH := preload("res://tools/world/levels/city_cloth.gd")
const FACADE := preload("res://tools/world/levels/city_facade.gd")
const ROOMS := preload("res://tools/world/levels/city_rooms.gd")
const LANDMARKS := preload("res://tools/world/levels/city_landmarks.gd")
const ARCH_STEPS := 4
const CITY_GROUND := "res://assets/shaders/world/city_ground.gdshader"
const CITY_STONE := "res://assets/shaders/world/city_stone.gdshader"
const CITY_STONE_LIT := "res://assets/shaders/world/city_stone_lit.gdshader"
const CITY_STONE_GATE := "res://assets/shaders/world/city_stone_gate.gdshader"
const CITY_WATER := "res://assets/shaders/world/city_water.gdshader"
const CITY_FIRE := "res://assets/shaders/world/city_fire.gdshader"
const STAR_GLASS := "res://assets/shaders/world/star_glass.gdshader"
## Side of a merged piece of the city, in metres. Every lamp draws each piece it touches
## again for its shadows, so 40 m pieces cost far more than the draws they saved.
const CHUNK := 20
const TAN_PITCH := 0.7071  # tan(35.26): height a wall may have per metre of clearance

## Palette (M's rules: orange only for fire, star-glass cold blue-white, no
## hostile green, no telegraph red). Alpha picks the stone shader's pattern.
const STONE := Color(0.43, 0.38, 0.32, 1.0)
const STONE_DARK := Color(0.3, 0.27, 0.24, 1.0)
const RENDERS := [
	Color(0.6, 0.5, 0.34, 0.5),  # ochre lime render
	Color(0.66, 0.62, 0.54, 0.5),  # bone
	Color(0.58, 0.45, 0.41, 0.5),  # faded rose
	Color(0.47, 0.47, 0.45, 0.5),  # grey
]
const SLATE := Color(0.13, 0.135, 0.155, 0.12)
const CHAR := Color(0.06, 0.05, 0.045, 0.0)
const TIMBER := Color(0.17, 0.12, 0.08, 0.0)
const LIMEWASH := Color(0.68, 0.65, 0.57, 0.0)
## Share of the ground-floor side windows that are walled up.
const WALLED_UP := 0.3
const OPENING := Color(0.03, 0.028, 0.026, 0.0)
const FIRE_IN := Color(1.0, 0.62, 0.3, 0.0)
const FIRE_OUT := Color(0.85, 0.28, 0.08, 0.0)

var b: Object
var city: Dictionary
var town: Rect2
var crater_c := Vector2.ZERO
var crater_r := Vector2.ONE
var close_c := Vector2.ZERO
var close_r := Vector2.ONE
var paved := PackedFloat32Array()
var occ := PackedByteArray()
var prepared := false
var fire_pts: Array[Vector2] = []
var chunks := {}
var houses := []
var rng := RandomNumberGenerator.new()
var lm: RefCounted
## `city.own_seeds` in the layout: every house, yard, stone and fire rolls dice of its
## own, seeded from the zone's seed and its own place. An edit then rebuilds what stands
## near it and nothing else (#346). Without it, one stream deals the whole town in turn.
var own_seeds := false


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func _prepare(builder: Object) -> void:
	b = builder
	prepared = true
	var z: Dictionary = b.z
	city = z["city"]
	own_seeds = bool(city.get("own_seeds", false))
	var t: Array = city["town"]
	town = Rect2(t[0], t[1], t[2] - t[0], t[3] - t[1])
	for cl in z["clearings"]:
		if cl["name"] == "star_glass_crater":
			crater_c = Vector2(cl["center"][0], cl["center"][1])
			crater_r = Vector2(cl["radii"][0], cl["radii"][1])
		elif cl["name"] == "cathedral_close":
			close_c = Vector2(cl["center"][0], cl["center"][1])
			close_r = Vector2(cl["radii"][0], cl["radii"][1])
	for l in z["lights"]:
		if String(l["why"]).contains("fire"):
			fire_pts.append(Vector2(l["pos"][0], l["pos"][1]))
	# Paved ground: every street inside the walls, and the old road outside.
	var segs := []
	for p in z["paths"]:
		if p["name"] in city.get("paved_paths", []):
			var pts: Array = p["points"]
			for i in range(pts.size() - 1):
				segs.append([pts[i], pts[i + 1]])
	var n: int = b.gw * b.gh
	paved.resize(n)
	occ.resize(n)
	for y in range(b.by0, b.by1 + 1):
		for x in range(b.bx0, b.bx1 + 1):
			var i: int = b.idx(x, y)
			var s: float = b.sd_walk[i]
			var v := 0.0
			var p := Vector2(x, y)
			if _in_town(p):
				v = smoothstep(0.9, -0.6, s)
				v *= 1.0 - _in_ellipse(p, crater_c, crater_r * 1.1)
				v *= 1.0 - _in_ellipse(p, close_c, close_r * 1.05)
			else:
				for sg in segs:
					var a: Array = sg[0]
					var c: Array = sg[1]
					var dt: Vector2 = b.seg_closest(p, Vector2(a[0], a[1]), Vector2(c[0], c[1]))
					var r: float = lerpf(a[3], c[3], dt.y) * 0.5 - 0.6
					v = maxf(v, smoothstep(0.6, -0.8, dt.x - r) * 0.85)
			paved[i] = v


func _in_town(p: Vector2) -> bool:
	return town.has_point(p) and p.y > town.position.y + 0.3


func _in_ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	var e := Vector2((p.x - c.x) / r.x, (p.y - c.y) / r.y).length()
	return 1.0 - smoothstep(0.85, 1.0, e)


## The SurfaceTool of the chunk that holds plan point p, for one material.
func st_at(kind: String, p: Vector2) -> SurfaceTool:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not chunks.has(key):
		chunks[key] = {}
	var c: Dictionary = chunks[key]
	if not c.has(kind):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		c[kind] = st
	return c[kind]


## Most a wall at plan point (x, y) may rise before it hides walkable floor.
func cap_at(x: float, y: float) -> float:
	return float(b.call("_view_clearance", x, y)) * TAN_PITCH - 0.25


func ground(x: float, y: float) -> float:
	return float(b.h_at(x, y))


# --- occupancy (house plots, walls, landmarks never overlap) ---------------


func _occ_get(x: float, y: float) -> bool:
	var xi := roundi(x)
	var yi := roundi(y)
	if xi < b.bx0 or xi > b.bx1 or yi < b.by0 or yi > b.by1:
		return true
	return occ[b.idx(xi, yi)] != 0


func _occ_set(x: float, y: float) -> void:
	var xi := roundi(x)
	var yi := roundi(y)
	if xi >= b.bx0 and xi <= b.bx1 and yi >= b.by0 and yi <= b.by1:
		occ[b.idx(xi, yi)] = 1


func _mark_keep_clear() -> void:
	for kc in city.get("keep_clear", []):
		var r: float = kc[2]
		for yy in range(int(kc[1] - r), int(kc[1] + r) + 1):
			for xx in range(int(kc[0] - r), int(kc[0] + r) + 1):
				if Vector2(xx, yy).distance_to(Vector2(kc[0], kc[1])) <= r:
					_occ_set(xx, yy)


# --- houses -----------------------------------------------------------------


func _grad(p: Vector2) -> Vector2:
	var sx: float = b.field_at(b.sd_walk, p.x + 1, p.y) - b.field_at(b.sd_walk, p.x - 1, p.y)
	var sy: float = b.field_at(b.sd_walk, p.x, p.y + 1) - b.field_at(b.sd_walk, p.x, p.y - 1)
	var g := Vector2(sx, sy)
	return g.normalized() if g.length() > 0.01 else Vector2(0, 1)


## Plan corners and inner samples of a plot: front edge centre p, facing f.
func _plot_samples(p: Vector2, f: Vector2, w: float, d: float) -> Array:
	var r := Vector2(-f.y, f.x)
	var out := []
	var nx := maxi(2, ceili(w))
	var nz := maxi(2, ceili(d))
	for i in range(nx + 1):
		for j in range(nz + 1):
			out.append(p + r * (-w * 0.5 + w * i / nx) - f * (d * j / nz))
	return out


func _plot_free(samples: Array) -> bool:
	for q in samples:
		var s: float = b.field_at(b.sd_walk, q.x, q.y)
		if s < 0.4 or b.field_at(b.sd_pool, q.x, q.y) < 1.5:
			return false
		if not _in_town(q) or q.x < town.position.x + 3.0 or q.x > town.end.x - 3.0:
			return false
		if q.y < town.position.y + 2.2 or _occ_get(q.x, q.y):
			return false
	return true


## Starts the dice afresh for the thing of kind `what` at (x, y). Call it before the first
## roll for anything that may be moved, added or taken away by an edit of the layout.
func deal(what: int, x: float, y: float, dice: RandomNumberGenerator = null) -> void:
	if not own_seeds:
		return
	var place := Vector4i(int(b.z["seed"]), what, roundi(x * 8.0), roundi(y * 8.0))
	(rng if dice == null else dice).seed = hash(place)


## As `deal`, for a thing the layout names: it keeps its dice when it is moved.
func deal_named(what: String, dice: RandomNumberGenerator = null) -> void:
	if own_seeds:
		(rng if dice == null else dice).seed = hash("%d %s" % [int(b.z["seed"]), what])


## The order plots are tried in. With dice of their own each spot has a rank of its own,
## so two spots keep their order whatever else is in the list.
func _shuffle(arr: Array) -> void:
	if own_seeds:
		var ranked := []
		for p: Vector2 in arr:
			var cell := Vector3i(int(b.z["seed"]), roundi(p.x * 8.0), roundi(p.y * 8.0))
			ranked.append([hash(cell), p.x, p.y])
		ranked.sort()
		for i in range(arr.size()):
			arr[i] = Vector2(ranked[i][1], ranked[i][2])
		return
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = t


func _plan_houses() -> void:
	# Street fronts first: every cell just behind a street edge is a candidate.
	var front := []
	var back := []
	for y in range(int(town.position.y) + 2, int(town.end.y) - 1):
		for x in range(int(town.position.x) + 2, int(town.end.x) - 1):
			var s: float = b.field_at(b.sd_walk, x, y)
			if s >= 0.7 and s < 1.7:
				front.append(Vector2(x, y))
			elif s > 5.0 and (x + y) % 3 == 0:
				deal(11, x, y)
				back.append(Vector2(x + rng.randf_range(-1, 1), y + rng.randf_range(-1, 1)))
	_shuffle(front)
	_shuffle(back)
	for p in front:
		_try_house(p, true)
	for p in back:
		_try_house(p, false)
	print("city: %d houses" % houses.size())


func _try_house(p: Vector2, on_street: bool) -> void:
	deal(12, p.x, p.y)
	var g := _grad(p)
	var f := -g
	var s: float = b.field_at(b.sd_walk, p.x, p.y)
	var fp := p - f * (0.9 - s) if on_street else p
	var w := rng.randf_range(6.0, 8.6) if on_street else rng.randf_range(5.0, 7.5)
	var d := rng.randf_range(7.5, 10.5) if on_street else rng.randf_range(5.0, 8.0)
	var samples := _plot_samples(fp, f, w, d)
	while not _plot_free(samples):
		d -= 1.5
		if d < 4.5:
			w -= 1.2
			d = 7.0
			if w < 4.5:
				return
		samples = _plot_samples(fp, f, w, d)
	var cap := 99.0
	for q in samples:
		cap = minf(cap, cap_at(q.x, q.y))
	for q in _plot_samples(fp, f, w + 1.0, d + 0.6):
		_occ_set(q.x, q.y)
	var h := {
		"p": fp,
		"f": f,
		"w": w,
		"d": d,
		"cap": cap,
		"street": on_street,
		"burning": 0,
		"render": RENDERS[rng.randi() % RENDERS.size()]
	}
	var centre := fp - f * d * 0.5
	for fpt in fire_pts:
		if centre.distance_to(fpt) < 6.5 or fp.distance_to(fpt) < 4.5:
			h["burning"] = 2
	var r := rng.randf()
	if cap < 1.8:
		h["kind"] = "stub"
	elif cap < 5.2 or (not on_street and r < 0.55):
		h["kind"] = "gutted"
	elif on_street and cap > 13.0 and w > 6.8 and r < 0.1 and h["burning"] == 0:
		h["kind"] = "tower"
	elif r < 0.22 and h["burning"] == 0:
		h["kind"] = "roofed"
	elif r < 0.4:
		h["kind"] = "jettied"
	else:
		h["kind"] = "burned"
	if h["kind"] in ["burned", "jettied"] and h["burning"] == 0 and rng.randf() < 0.2:
		h["burning"] = 1
	# The layout's "alight" names houses that must burn, whatever the dice say: the street
	# they stand on needs their light. A spot counts within 4 m of the house's front.
	for spot: Array in city.get("alight", []):
		if on_street and cap >= 5.2 and fp.distance_to(Vector2(spot[0], spot[1])) < 4.0:
			h["burning"] = maxi(h["burning"], 1)
			h["alight"] = true
			if h["kind"] != "jettied":
				h["kind"] = "burned"
	houses.append(h)


func _build_house(h: Dictionary) -> void:
	var p: Vector2 = h["p"]
	var f: Vector2 = h["f"]
	var w: float = h["w"]
	var d: float = h["d"]
	var cap: float = h["cap"]
	var kind: String = h["kind"]
	deal(13, p.x, p.y)
	var g := ground(p.x, p.y)
	for q in [p - f * d, p + Vector2(-f.y, f.x) * w * 0.5, p - Vector2(-f.y, f.x) * w * 0.5]:
		g = minf(g, ground(q.x, q.y))
	var xf := Transform3D(Basis(Vector3.UP, atan2(f.x, -f.y)), w3(p.x, p.y, g))
	var centre := p - f * d * 0.5
	var st := st_at("stone", centre)
	var glow_kind: String = ["", "ember", "fire"][h["burning"]]
	var glow: SurfaceTool = st_at(glow_kind, centre) if glow_kind != "" else null
	var face: Color = h["render"] if rng.randf() < 0.6 else STONE
	var hw := 0.0
	var ridge := 0.0
	var jag := 0.0
	match kind:
		"stub":
			hw = clampf(cap, 0.5, 1.8) * rng.randf_range(0.5, 1.0)
			jag = hw * 0.6
		"gutted":
			hw = minf(cap, rng.randf_range(2.6, 5.0))
			jag = 1.6
		"tower":
			hw = minf(cap, rng.randf_range(12.0, 14.5))
		_:
			hw = minf(cap - 1.0, rng.randf_range(5.6, 7.2))
			ridge = minf(cap, hw + w * 0.45)
			jag = 0.0 if kind == "roofed" else 0.5
	hw = maxf(hw, 0.4)
	h["hw"] = hw
	if kind == "tower":
		_tower_house(st, xf, w, d, hw, face)
		return
	var stepped := rng.randf() < 0.3
	var t := 0.55
	# The front is cut open where its doors and windows are, and so are the sides; the back
	# wall, which nobody sees from the street, is whole.
	var lit: SurfaceTool = st_at("stone_lit", centre) if glow != null else null
	var rooms: RefCounted = ROOMS.new(st, glow, lit, kind, _fall_of(p))
	var holes := _front_openings(w, hw, kind)
	var front: RefCounted = FACADE.new(st, lit, xf, face, STONE_DARK)
	var top := _house_top(w, hw, ridge, jag, stepped)
	front.call("build", top, holes)
	rooms.call("fill", front)
	var rear_xf := xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -d))
	var rear: RefCounted = FACADE.new(st, null, rear_xf, STONE, STONE_DARK)
	rear.call("build", _house_top(w, hw, ridge, jag * 1.5 + 0.3, stepped), [])
	for sx: float in [-1.0, 1.0]:
		var nz := maxi(1, ceili(d / 1.6))
		var tops := []
		for k in range(nz):
			var high := hw - rng.randf() * jag
			var from := maxf(d * k / nz, t)
			var to := minf(d * (k + 1) / nz, d - t)
			if to > from + 0.01:
				tops.append([from - d, to - d, high, high])
		if sx > 0.0:
			tops = _turned(tops)
		var side_xf := Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * w * 0.5, 0, 0))
		var side: RefCounted = FACADE.new(st, lit, xf * side_xf, STONE, STONE_DARK)
		side.call("build", tops, _side_openings(d, hw, kind, sx, _fall_of(p)))
		rooms.call("fill", side)
	var small := st_at("loose", centre)
	if kind != "stub":
		_front_dressings(small, xf, front.get("openings"))
		# Over the ground floor a jetty hides the corner stones, but its windows showed them.
		_quoins(small, xf, w, 3.2 if kind == "jettied" else hw, top)
		if h["street"] and hw > 4.0:
			_street_colour(st, xf, w, hw)
	if kind == "jettied":
		_jetty(st, lit, rooms, xf, w, hw)
	if ridge > hw + 0.3:
		_chimney(st, xf, w, d, ridge, cap)
		if kind == "roofed":
			_roof(st, xf, w, d, hw, ridge, 1.0)
		else:
			if rng.randf() < 0.3:
				_roof(st, xf, w, d, hw, ridge, rng.randf_range(0.3, 0.55))
			_rafters(st, xf, w, d, hw, ridge)
	if kind != "roofed":
		var inner := []
		for k in range(int(w * d / 2.5)):
			inner.append(
				(
					xf
					* Vector3(
						rng.randf_range(-w * 0.4, w * 0.4), 0.1, rng.randf_range(-d + 0.8, -0.8)
					)
				)
			)
		for v in inner:
			# Many small stones and a few blocks: what a wall falls into.
			var r := lerpf(0.09, 0.42, pow(rng.randf(), 2.2))
			var tone := STONE_DARK.lerp(STONE, rng.randf() * 0.5)
			KIT.rubble(small, v, Vector3(1.0, 0.7, 0.85) * r, tone, rng)
		if h["burning"] == 2:
			for k in range(6):
				var v := (
					xf
					* Vector3(
						rng.randf_range(-w * 0.3, w * 0.3), 0.15, rng.randf_range(-d + 1.0, -1.0)
					)
				)
				KIT.rubble(glow, v, Vector3(0.35, 0.15, 0.3), FIRE_OUT, rng)


## The top edge of a front or back wall, in lengths of about 0.9 m, rising to a gable at
## the middle and broken off by up to `jag` (see city_facade.gd).
func _house_top(w: float, hw: float, ridge: float, jag: float, stepped: bool) -> Array:
	var out := []
	var n := maxi(4, ceili(w / 0.9))
	for k in range(n):
		var x0 := -w * 0.5 + w * k / n
		var x1 := -w * 0.5 + w * (k + 1) / n
		var hl := hw
		var hr := hw
		if ridge > hw:
			hl = hw + (ridge - hw) * (1.0 - absf(x0) / (w * 0.5))
			hr = hw + (ridge - hw) * (1.0 - absf(x1) / (w * 0.5))
			if stepped:
				hl = maxf(hl, hr)
				hr = hl
		var cut := rng.randf() * jag
		out.append([x0, x1, hl - cut, hr - cut])
	return out


## The same top edge seen from the other side of the house.
func _turned(tops: Array) -> Array:
	var out := []
	for k in range(tops.size() - 1, -1, -1):
		var part: Array = tops[k]
		out.append([-part[1], -part[0], part[3], part[2]])
	return out


## A number of a house's own for what the shared dice must not be spent on.
func _fall_of(p: Vector2) -> int:
	return hash(Vector3i(int(b.z["seed"]), roundi(p.x * 8.0), roundi(p.y * 8.0)))


## Doors and windows of a street front: a wide arched shop opening and a door, and a pair
## of windows on each floor over them.
func _front_openings(w: float, hw: float, kind: String) -> Array:
	if kind == "stub":
		return []
	var shop := -w * 0.22
	var out := [
		[shop - 0.95, shop + 0.95, 0.0, minf(2.3, hw - 0.4), true],
		[w * 0.25 - 0.5, w * 0.25 + 0.5, 0.0, minf(2.1, hw - 0.4), true],
	]
	var y := 3.4
	# Behind a jetty the upper floor's stone front is not seen.
	while y + 1.2 < hw - 0.2 and kind != "jettied":
		for wx: float in [-w * 0.24, w * 0.24]:
			out.append([wx - 0.38, wx + 0.38, y, y + 1.15, false])
		y += 2.6
	return out


## One window per storey in each side wall (the camera sees one of them). No two are alike:
## a squat one lights the store below, a tall one the room over it, not quite in line, and
## some were walled up. `its_seed` is the house's own (_fall_of), not the shared dice.
func _side_openings(d: float, hw: float, kind: String, sx: float, its_seed: int) -> Array:
	var out := []
	if kind == "gutted" or kind == "stub" or hw <= 3.0:
		return out
	var own := RandomNumberGenerator.new()
	own.seed = hash(Vector2i(its_seed, int(sx)))
	var y := 1.0
	while y + 1.1 < hw:
		var low := out.is_empty()
		var x := d * 0.5 * sx + own.randf_range(0.2, 0.9) * (-1.0 if low == (sx > 0.0) else 1.0)
		var half := own.randf_range(0.26, 0.34) if low else own.randf_range(0.34, 0.42)
		var sill := y + (own.randf_range(0.1, 0.35) if low else own.randf_range(-0.35, 0.0))
		var tall := own.randf_range(0.55, 0.72) if low else own.randf_range(1.05, 1.3)
		var head := minf(sill + tall, hw - 0.15)
		var opening := [x - half, x + half, sill, head, false]
		if low and own.randf() < WALLED_UP:
			opening.append(false)
		out.append(opening)
		y += 2.6
	return out


## Dressed stone laid round the openings of the front: jambs, and hoods over the windows.
## An opening broken open to the sky has lost its own.
func _front_dressings(st: SurfaceTool, xf: Transform3D, openings: Array) -> void:
	var jamb := Color(0.5, 0.47, 0.42, 1.0)
	for cut: Array in openings:
		if is_inf(cut[3]):
			continue
		var spring: float = FACADE.springing(cut)
		var tall := spring - float(cut[2])
		var y := (spring + float(cut[2])) * 0.5
		for x: float in [cut[0] - 0.09, cut[1] + 0.09]:
			KIT.box(st, xf, Vector3(x, y, 0.02), Vector3(0.18, tall, 0.1), jamb)
		if not cut[4]:
			# Hood moulding over the window.
			var over := Vector3((cut[0] + cut[1]) * 0.5, float(cut[3]) + 0.1, 0.08)
			KIT.box(st, xf, over, Vector3(1.0, 0.1, 0.14), Color(0.48, 0.45, 0.4, 0.0))


## An opening laid flat on a face, for landmarks whose walls are too thick or too round to
## cut (furnace mouths, tower doors). Houses have real ones: see city_facade.gd.
func _opening(
	st: SurfaceTool,
	glow: SurfaceTool,
	xf: Transform3D,
	o: Vector3,
	w: float,
	h: float,
	arched: bool,
	fwd: Vector3,
	lit: bool
) -> void:
	var target := glow if lit else st
	var low := FIRE_IN if lit else OPENING
	var high := FIRE_OUT if lit else OPENING
	var a: Vector3 = xf * o
	var b2: Vector3 = xf * (o + Vector3(w, 0, 0))
	var spring := h - (w * 0.45 if arched else 0.0)
	var c: Vector3 = xf * (o + Vector3(w, spring, 0))
	var d: Vector3 = xf * (o + Vector3(0, spring, 0))
	KIT.quad(target, a, b2, c, d, low, fwd)
	if arched:
		# A two-centred arch, each side struck from the opposite springing.
		var rise := h - spring
		var prev := [d, c]
		for k in range(1, ARCH_STEPS + 1):
			var t := float(k) / ARCH_STEPS
			var y := spring + rise * sin(t * PI * 0.5)
			var half := w * 0.5 * (1.0 - t * t)
			var l: Vector3 = xf * (o + Vector3(w * 0.5 - half, y, 0))
			var r: Vector3 = xf * (o + Vector3(w * 0.5 + half, y, 0))
			KIT.quad(target, prev[0], prev[1], r, l, high, fwd)
			prev = [l, r]
	# Dressed jambs: lighter stone round the opening.
	var jamb := Color(0.5, 0.47, 0.42, 1.0)
	KIT.box(st, xf, o + Vector3(-0.09, spring * 0.5, 0.02), Vector3(0.18, spring, 0.1), jamb)
	KIT.box(st, xf, o + Vector3(w + 0.09, spring * 0.5, 0.02), Vector3(0.18, spring, 0.1), jamb)


## Colour on the street fronts (concept: madder, woad and saffron awnings, the
## Black Queen's night-blue banners): a cloth pentice over the shop opening on
## some houses, a banner hung from the upper floor on a few.
func _street_colour(st: SurfaceTool, xf: Transform3D, w: float, hw: float) -> void:
	var r := rng.randf()
	if r < 0.3:
		var cloth: Color = [
			Color(0.5, 0.15, 0.1, 0.0), Color(0.17, 0.24, 0.4, 0.0), Color(0.6, 0.35, 0.12, 0.0)
		][rng.randi() % 3]
		var x0 := -w * 0.22 - 1.3
		var x1 := -w * 0.22 + 1.3
		var back := [Vector3(x0, 2.85, 0.05), Vector3(x1, 2.85, 0.05)]
		var front := [Vector3(x0, 2.45, 1.1), Vector3(x1, 2.45, 1.1)]
		CLOTH.awning(st, xf, back, front, cloth, hash(Vector2i(xf.origin.x, xf.origin.z)))
		CLOTH.struts(st, xf, back, front)
	elif r < 0.42 and hw > 6.0:
		var x := w * 0.24 + 0.9
		var top := hw - 0.6
		var fwd := xf.basis * Vector3.BACK
		var nb := Color(0.07, 0.09, 0.2, 0.0)
		var gilt := Color(0.52, 0.42, 0.2, 0.0)
		KIT.beam(
			st,
			xf * Vector3(x - 0.6, top, 0.12),
			xf * Vector3(x + 0.6, top, 0.12),
			0.06,
			Color(0.1, 0.09, 0.08, 0.0)
		)
		KIT.quad(
			st,
			xf * Vector3(x - 0.5, top, 0.1),
			xf * Vector3(x + 0.5, top, 0.1),
			xf * Vector3(x + 0.5, top - 2.6, 0.1),
			xf * Vector3(x - 0.5, top - 3.0, 0.1),
			nb,
			fwd
		)
		for sx in [-0.5, 0.5]:
			KIT.quad(
				st,
				xf * Vector3(x + sx - 0.05, top, 0.11),
				xf * Vector3(x + sx + 0.05, top, 0.11),
				xf * Vector3(x + sx + 0.05, top - 2.7, 0.11),
				xf * Vector3(x + sx - 0.05, top - 2.7, 0.11),
				gilt,
				fwd
			)


## Corner stones, up to where the wall `top` broke off.
func _quoins(st: SurfaceTool, xf: Transform3D, w: float, hw: float, top: Array) -> void:
	var y := 0.0
	var k := 0
	while y < hw - 0.5:
		var long := 0.62 if k % 2 == 0 else 0.34
		for sx in [-1.0, 1.0]:
			var x: float = sx * (w * 0.5 - long * 0.5 + 0.02)
			if y + 0.38 > FACADE.top_over(top, x - long * 0.4, x + long * 0.4):
				continue
			KIT.box(
				st,
				xf,
				Vector3(x, y + 0.2, 0.02),
				Vector3(long, 0.36, 0.08),
				Color(0.5, 0.48, 0.44, 1.0)
			)
		y += 0.42
		k += 1


## A timber-framed upper storey jettied 0.5 m over the stone ground floor.
func _jetty(
	st: SurfaceTool, lit: SurfaceTool, rooms: RefCounted, xf: Transform3D, w: float, hw: float
) -> void:
	var y0 := 3.2
	var z := 0.5
	var plaster := LIMEWASH if lit == null else Color(0.3, 0.29, 0.27, 0.0)
	var wood := TIMBER if lit == null else CHAR
	var half := w * 0.5 + 0.1
	var out_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0, y0, z))
	var front: RefCounted = FACADE.new(st, lit, out_xf, plaster, plaster)
	front.set("foot", 0.0)
	front.set("thick", z - 0.02)
	# Every other bay between the posts has a brace; the windows stand in the bays without
	# one, clear of the timbers that used to run across them.
	var nposts := maxi(3, int(w / 1.2))
	var bay := w / nposts
	var last := nposts - 1 if nposts % 2 == 0 else nposts - 2
	var windows := []
	for k: int in [1] if last == 1 else [1, last]:
		var middle := -w * 0.5 + bay * (k + 0.5)
		var half_wide := minf(0.4, bay * 0.5 - 0.16)
		windows.append([middle - half_wide, middle + half_wide, 0.85, 1.85, false])
		KIT.box(st, out_xf, Vector3(middle, 0.81, 0.05), Vector3(half_wide * 2.0, 0.08, 0.14), wood)
	front.call("build", [[-half, half, hw - y0, hw - y0]], windows)
	rooms.call("fill", front, false)
	KIT.beam(
		st,
		xf * Vector3(-w * 0.5 - 0.15, y0, z + 0.06),
		xf * Vector3(w * 0.5 + 0.15, y0, z + 0.06),
		0.24,
		wood
	)
	KIT.beam(
		st, xf * Vector3(-w * 0.5, hw, z + 0.06), xf * Vector3(w * 0.5, hw, z + 0.06), 0.2, wood
	)
	for k in range(nposts + 1):
		var x := -w * 0.5 + w * k / nposts
		KIT.beam(st, xf * Vector3(x, y0, z + 0.05), xf * Vector3(x, hw, z + 0.05), 0.16, wood)
		if k < nposts and k % 2 == 0:
			var x2 := -w * 0.5 + w * (k + 1) / nposts
			KIT.beam(
				st,
				xf * Vector3(x, y0 + 0.2, z + 0.05),
				xf * Vector3(x2, (y0 + hw) * 0.5, z + 0.05),
				0.12,
				wood
			)
	# Brackets under the jetty.
	for x: float in [-w * 0.4, 0.0, w * 0.4]:
		KIT.beam(st, xf * Vector3(x, y0 - 0.7, 0.05), xf * Vector3(x, y0, z), 0.14, wood)


func _roof(
	st: SurfaceTool, xf: Transform3D, w: float, d: float, hw: float, ridge: float, part: float
) -> void:
	## Slate roof, ridge running back from the gable. `part` < 1 leaves only
	## the front of the roof (the rest fell in).
	var z0 := 0.35
	var z1 := -d * part - 0.35
	for sx in [-1.0, 1.0]:
		var e0: Vector3 = xf * Vector3(sx * (w * 0.5 + 0.3), hw - 0.2, z0)
		var e1: Vector3 = xf * Vector3(sx * (w * 0.5 + 0.3), hw - 0.2, z1)
		var r0: Vector3 = xf * Vector3(0, ridge + 0.1, z0)
		var r1: Vector3 = xf * Vector3(0, ridge + 0.1, z1)
		var out := xf.basis * Vector3(sx, 1.0, 0)
		KIT.quad(st, e0, e1, r1, r0, SLATE, out)
		KIT.quad(st, e0, r0, r1, e1, Color(0.1, 0.09, 0.08, 0.0), -out)


## A stone stack on the back gable, where the camera rule leaves room for it.
func _chimney(
	st: SurfaceTool, xf: Transform3D, w: float, d: float, ridge: float, cap: float
) -> void:
	var top := minf(ridge + rng.randf_range(0.9, 1.5), cap)
	if top < ridge + 0.5 or rng.randf() < 0.25:
		return
	var x := rng.randf_range(-0.08, 0.08) * w
	KIT.column(
		st, xf, x - 0.55, x + 0.55, -d + 0.02, -d + 0.85, ridge - 1.6, top, top, STONE, STONE_DARK
	)
	KIT.box(st, xf, Vector3(x, top, -d + 0.43), Vector3(1.3, 0.16, 1.02), STONE_DARK)
	for k in [-0.26, 0.26]:
		KIT.box(st, xf, Vector3(x + k, top + 0.1, -d + 0.43), Vector3(0.24, 0.06, 0.4), CHAR)


func _rafters(
	st: SurfaceTool, xf: Transform3D, w: float, d: float, hw: float, ridge: float
) -> void:
	var z := -0.6
	while z > -d + 0.6:
		for sx in [-1.0, 1.0]:
			if rng.randf() < 0.45:
				continue
			var t := 1.0 if rng.randf() < 0.6 else rng.randf_range(0.3, 0.7)
			var a := Vector3(sx * w * 0.5, hw - 0.1, z)
			var c := a.lerp(Vector3(0, ridge, z), t)
			KIT.beam(st, xf * a, xf * c, 0.16, CHAR)
		z -= 1.1
	if rng.randf() < 0.6:
		KIT.beam(
			st,
			xf * Vector3(0, ridge - 0.1, -0.4),
			xf * Vector3(0, ridge - 0.4, -d * rng.randf_range(0.4, 0.9)),
			0.2,
			CHAR
		)


func _tower_house(
	st: SurfaceTool, xf: Transform3D, w: float, d: float, h: float, face: Color
) -> void:
	var t := 0.8
	KIT.column(st, xf, -w * 0.5, w * 0.5, -d, -d + t, -1.5, h, h, STONE, STONE_DARK)
	KIT.column(st, xf, -w * 0.5, -w * 0.5 + t, -d + t, -t, -1.5, h, h, STONE, STONE_DARK)
	KIT.column(st, xf, w * 0.5 - t, w * 0.5, -d + t, -t, -1.5, h, h, STONE, STONE_DARK)
	var holes := [[-0.5, 0.5, 0.0, 2.2, true]]
	var y := 4.0
	while y < h - 2.0:
		holes.append([-0.3, 0.3, y, y + 1.0, false])
		y += 3.2
	var front: RefCounted = FACADE.new(st, null, xf, face, STONE_DARK)
	front.set("thick", t)
	front.call("build", [[-w * 0.5, w * 0.5, h, h]], holes)
	ROOMS.new(st, null, null, "tower", _fall_of(Vector2(xf.origin.x, xf.origin.z))).fill(front)
	# Irish stepped battlements on all four sides and a corner bartizan.
	for s in range(4):
		var basis := xf.basis * Basis(Vector3.UP, s * PI * 0.5)
		var half := w * 0.5 if s % 2 == 0 else d * 0.5
		var o := xf.origin + xf.basis * Vector3(0, 0, -d * 0.5)
		var nm := int(half * 2.0 / 1.4)
		for m in range(nm):
			var x0 := -half + m * 1.4 + 0.2
			var mxf := Transform3D(basis, o)
			KIT.column(st, mxf, x0, x0 + 0.7, half - 0.5, half, h, h + 0.8, h + 0.8, STONE, STONE)
			KIT.column(
				st,
				mxf,
				x0 + 0.12,
				x0 + 0.58,
				half - 0.5,
				half,
				h + 0.8,
				h + 1.1,
				h + 1.1,
				STONE,
				STONE
			)
	KIT.prism(st, xf, Vector3(w * 0.5, h - 2.2, 0.0), 0.5, 0.9, 2.2, 8, STONE, STONE)
	KIT.prism(st, xf, Vector3(w * 0.5, h, 0.0), 0.9, 0.9, 1.4, 8, STONE, STONE)
