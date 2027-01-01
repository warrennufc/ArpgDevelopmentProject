extends RefCounted
## What lies past the near edge of a cave's floor (World & Levels tool, not shipped;
## used by dress_mine.gd and dress_barrow.gd). The camera looks in where the rock has
## been taken away, and there the picture used to go flat black over up to half the
## screen. Now the rock steps down from the floor's edge in broken ledges, losing the
## light as it goes, with thin air drifting over the drop, and here and there a lamp
## burns far below ("deep_lamp" landmarks).
##
## The camera never tilts, so a rib of rock standing on the black hilltop looks just like
## the brink of a ledge further down: its top, then its face, then the dark under it. So
## nothing is dug out, and the floor, its walls and the walking map stay as they were.
## A ledge is one unbroken rib along its own line, broken out stone by stone at the brink:
## single blocks side by side read as laid brick. No rock may stand in front of a floor
## (`_covers_floor`). Original work.

const GRAIN_TABLE := preload("res://tools/world/levels/grain_table.gd")
const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const CHUNK := 20
## Plan direction from the floor to the camera.
const TO_CAMERA := Vector2(0.7071, -0.7071)
## Metres of height that climb the picture as far as one metre of ground does.
const VIEW_SLOPE := 0.7071

## Each ledge: metres off the floor where it breaks off, how much light is left, and how
## tall it stands (the first lies low, so the floor's own edge stays the edge).
const LEDGES := [[4.3, 0.5, 0.55], [7.4, 0.46, 1.2], [10.8, 0.36, 1.55], [14.4, 0.22, 1.6]]
## How far a ledge's line wanders in and out (m).
const WANDER := 1.5
## A ledge's top slopes back into the black over this many metres.
const DEEP := 3.1
## That slope: share of the way back, share of the ledge's height, share of its light.
## Close together, for the black sheet under it is not flat and would poke through.
const TOP := [[0.0, 1.0, 1.0], [0.18, 0.97, 0.85], [0.42, 0.84, 0.5], [0.68, 0.55, 0.22]]
## No ledge breaks off nearer to a floor than this, nor reaches back nearer than the
## second number (m): the floor's own edge stones lie there.
const NEAREST := 2.6
const BACK_NEAREST := 2.4
## Metres kept from where the hill over the cave turns to lit turf and bare rock.
const BROW := 11.0
## A ledge that runs up and down the screen shows no face, only a loose top. Where the
## floor's edge faces the camera less squarely than this, the ledges cross the screen
## instead, one every so many metres, and this tall.
const FACES := 0.35
const CROSS := 3.9
## But only where the nearest floor lies up the picture: on its other side the dark is
## the top of its own wall, and nothing drops there.
const DOWN := 0.0
const CROSS_TALL := 1.3
## Their share of the light.
const CROSS_LIGHT := 0.85
## Where the slow noise lies under this, a stretch of ledge has fallen away.
const FALLEN := -0.4
## The shortest stretch worth building, and over how many metres its ends sink away (m).
const SHORTEST := 3.2
const SINKS := 2.2
## How far up the picture a stone is checked for floor behind it (m of plan).
const LOOKS := 7.0
## How far past a floor's edge the light still lies on the ground (m).
const SHOWN := 2.0
## Plan grid the ledges' lines are traced on (m).
const TRACE := 0.5
## Steps of that grid a line runs on past where it should end. It closes small gaps.
const BRIDGED := 3

## Metres off the floor where the drifting air starts and where the last of it is gone.
const FROM := 2.5
const TO := 17.0
## The air's shader brings it this far toward the camera (m of plan).
const AIR_LIFT := 3.27
## A drop hangs under a floor that lies up the picture: looked for along these turns
## from straight up the screen (degrees).
const FAN := [0.0, -20.0, 20.0, -40.0, 40.0, -60.0, 60.0, -80.0, 80.0]
## Passes that even out the distances so found.
const EVEN := 6
## Metres kept from a floor on the far side, where the black is the top of its wall.
const WALL := Vector2(3.5, 5.0)
## The least share of a drop a stone needs.
const SURE := 0.5
## A lamp far below: how wide the stone at its foot is, the room the other ledges leave
## it, how far its own ledge runs to either side, how high it stands over the black, and
## how small it looks from up here.
const LAMP_SHELF := 1.6
const LAMP_ROOM := 2.3
const LAMP_RIB := 4.0
const LAMP_UP := 0.8
const LAMP_SIZE := 0.5
const STAKE := Color(0.24, 0.18, 0.12)

var d: Object  ## the dresser
var b: Object
## "tones" (three colours), "mat", "beds" (slabs in a stone's face), "long" (length of a
## stone), "rough" (how unevenly the brink broke), "clear" (metres more between the floor
## and the first ledge).
var look: Dictionary
var top_at: Callable  ## height of whatever black sheet lies over a plan point
var rng := RandomNumberGenerator.new()
var _lamps := PackedVector2Array()
var _off := PackedFloat32Array()
var _drop := PackedFloat32Array()


func _init(dresser: Object, how: Dictionary, black_top: Callable) -> void:
	d = dresser
	b = dresser.b
	look = how
	top_at = black_top
	rng.seed = 9300


func build(holder: Node) -> void:
	_find_drops()
	var node: Node = b.add(holder, Node3D.new(), "Depths")
	_build_ledges(node)
	_build_air(node)


func _find_drops() -> void:
	## Per cell: metres to the floor whose drop this is, and 0 to 1 how sure a drop.
	_off.resize(b.sd_walk.size())
	_off.fill(99.0)
	_drop.resize(b.sd_walk.size())
	var ways: Array = FAN.map(
		func(turn: float) -> Vector2: return (-TO_CAMERA).rotated(deg_to_rad(turn))
	)
	for y in range(b.by0 + 1, b.by1):
		for x in range(b.bx0 + 1, b.bx1):
			var i: int = b.idx(x, y)
			var near: float = b.sd_walk[i]
			if near < 1.0 or near > TO or float(b.rock_over(x, y)) < 0.9:
				continue
			for way: Vector2 in ways:
				var far := near
				while far < minf(TO, _off[i]):
					var left := float(b.field_at(b.sd_walk, x + way.x * far, y + way.y * far))
					if left < 0.3:
						_off[i] = far
						break
					far += maxf(left, 0.5)
			if _off[i] > TO:
				continue
			# Near another floor, it is the top of that one's wall.
			var mine := 1.0 - smoothstep(1.3, 1.9, _off[i] / near)
			_drop[i] = maxf(mine, smoothstep(WALL.x, WALL.y, near))
			_drop[i] *= smoothstep(0.5, 2.5, float(b.sd_pool[i]))
	# The turns of the fan leave seams, and a ledge would break at each of them.
	var w: int = b.bx1 - b.bx0 + 1
	for k in range(EVEN):
		var was := _off.duplicate()
		for i in range(w + 1, _off.size() - w - 1):
			if was[i] > TO:
				continue
			var sum := 0.0
			var many := 0
			for j: int in [i, i - 1, i + 1, i - w, i + w]:
				if was[j] <= TO:
					sum += was[j]
					many += 1
			_off[i] = sum / many


# --- ledges -------------------------------------------------------------------


func _build_ledges(node: Node) -> void:
	var lamps: Array = b.z["landmarks"].filter(
		func(lm: Dictionary) -> bool: return lm["kind"] == "deep_lamp"
	)
	for lm: Dictionary in lamps:
		_lamps.append(Vector2(lm["pos"][0], lm["pos"][1]))
	var chunks := {}
	var many := 0
	for ledge: Array in LEDGES:
		var line := float(ledge[0]) + float(look["clear"])
		var far := func(p: Vector2) -> float: return _off_line(p, line)
		for run in _trace(far, _holds_ledge, 1000.0):
			many += _rib(chunks, run, ledge)
	# And straight across the screen, beside a floor whose edge runs up it.
	for run in _trace(_across, _holds_cross, CROSS):
		var mid := run[run.size() / 2]
		var off := float(b.lerp_field(_off, mid.x, mid.y))
		var left := remap(off, LEDGES[0][0], LEDGES[-1][0], LEDGES[0][1], LEDGES[-1][1])
		many += _rib(chunks, run, [0.0, left * CROSS_LIGHT, CROSS_TALL])
	# Each lamp far below stands on a ledge of its own.
	for lamp in _lamps:
		var chain := PackedVector2Array()
		for k in range(-6, 7):
			var bow := Vector2(k * LAMP_RIB / 6.0, 0.9 - 0.03 * k * k)
			chain.append(lamp + TO_CAMERA.orthogonal() * bow.x + TO_CAMERA * bow.y)
		many += _rib(chunks, chain, [0.0, 0.4, LAMP_UP * 1.1])
	for key: Vector2i in chunks:
		var id := "%d_%d" % [key.x, key.y]
		var part: MeshInstance3D = d._part(
			node, chunks[key], look["mat"], "depths_" + id, "Ledge_" + id
		)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lm: Dictionary in lamps:
		_deep_lamp(node, lm)
	print("depths: %d stones in %d pieces" % [many, chunks.size()])


func _off_line(p: Vector2, line: float) -> float:
	## Metres from a plan point to a ledge's own wandering line, plus outward.
	var sway: float = b.noise.get_noise_2d(p.x * 2.2 + line * 40.0, p.y * 2.2)
	sway += 0.5 * b.noise2.get_noise_2d(p.x * 3.0, p.y * 3.0 + line * 40.0)
	return float(b.lerp_field(_off, p.x, p.y)) - line - sway * WANDER


func _across(p: Vector2) -> float:
	## Metres down the screen, on lines that wander.
	var sway: float = b.noise.get_noise_2d(p.x * 2.2, p.y * 2.2 + 90.0)
	return p.dot(TO_CAMERA) + sway * WANDER * 2.4


func _may_hold(p: Vector2) -> bool:
	## Clear of every floor and lamp, and under the black hill.
	if float(b.lerp_field(b.sd_walk, p.x, p.y)) < NEAREST:
		return false
	var back := p - TO_CAMERA * DEEP
	for lamp in _lamps:
		if Geometry2D.get_closest_point_to_segment(lamp, p, back).distance_to(lamp) < LAMP_ROOM:
			return false
	# Its back ends in black, so the ground there has to be black too.
	for q: Vector2 in [p + TO_CAMERA, p, back]:
		if float(b.rock_over(q.x, q.y)) < 0.98:
			return false
	var hill: Array = b.z["underground"].get("open_hill", [])
	return hill.size() < 3 or p.distance_to(Vector2(hill[0], hill[1])) > hill[2] + BROW


func _holds_rock(p: Vector2) -> bool:
	if _drop[b.idx(roundi(p.x), roundi(p.y))] < SURE or not _may_hold(p):
		return false
	return b.noise2.get_noise_2d(p.x * 2.6 + 50.0, p.y * 2.6) > FALLEN


func _holds_ledge(p: Vector2) -> bool:
	return _faces_us(p) and _holds_rock(p)


func _holds_cross(p: Vector2) -> bool:
	if _faces_us(p):
		return false
	if float(b.lerp_field(b.sd_walk, p.x, p.y)) < WALL.y:
		if float(d.bk.outward(p).dot(TO_CAMERA)) < DOWN:
			return false
	return float(b.lerp_field(_off, p.x, p.y)) < float(LEDGES[-1][0]) and _holds_rock(p)


func _trace(field: Callable, holds: Callable, every: float) -> Array[PackedVector2Array]:
	## The lines where `field` is a whole multiple of `every`, as chains of plan points half
	## a metre or so apart, cut wherever `holds` says no.
	var wide := int((b.bx1 - b.bx0) / TRACE)
	var high := int((b.by1 - b.by0) / TRACE)
	var spot := func(i: int, j: int) -> Vector2:
		return Vector2(b.bx0, b.by0) + Vector2(i, j) * TRACE
	var here := {}  # grid corner -> value, only where there is a drop at all
	for j in range(4, high - 3):
		for i in range(4, wide - 3):
			var p: Vector2 = spot.call(i, j)
			if _drop[b.idx(roundi(p.x), roundi(p.y))] > 0.0:
				here[Vector2i(i, j)] = float(field.call(p)) / every
	var links := {}  # point key -> the keys beside it on its line
	var places := {}
	for at: Vector2i in here:
		var ring := [at, at + Vector2i(1, 0), at + Vector2i(1, 1), at + Vector2i(0, 1)]
		if not ring.all(func(q: Vector2i) -> bool: return here.has(q)):
			continue
		var found := {}  # level -> keys where it cuts this square's sides
		for k in range(4):
			var q: Vector2i = ring[k]
			var r: Vector2i = ring[(k + 1) % 4]
			if q > r:  # the same side seen from the next square gives the same key
				var held := q
				q = r
				r = held
			var v: float = here[q]
			var w: float = here[r]
			for level in range(ceili(minf(v, w)), floori(maxf(v, w)) + 1):
				if (v >= level) == (w >= level):
					continue
				var key := [q, r, level]
				if not places.has(key):
					places[key] = (spot.call(q.x, q.y) as Vector2).lerp(
						spot.call(r.x, r.y), (level - v) / (w - v)
					)
				found[level] = found.get(level, []) + [key]
		for level: int in found:
			var ends: Array = found[level]
			if ends.size() == 2:
				links[ends[0]] = links.get(ends[0], []) + [ends[1]]
				links[ends[1]] = links.get(ends[1], []) + [ends[0]]
	return _chains(places, links, holds)


func _chains(places: Dictionary, links: Dictionary, holds: Callable) -> Array[PackedVector2Array]:
	var good := {}
	for key: Array in links:
		good[key] = bool(holds.call(places[key]))
	# A gap of a step or two is no gap.
	for k in range(BRIDGED):
		var more := []
		for key: Array in links:
			if not good[key] and links[key].any(func(q: Array) -> bool: return good[q]):
				if _may_hold(places[key]):
					more.append(key)
		for key: Array in more:
			good[key] = true
	var out: Array[PackedVector2Array] = []
	var used := {}
	# From the open ends first; what is left after that are closed rings.
	for closed: bool in [false, true]:
		for first: Array in links:
			if used.has(first) or not good[first]:
				continue
			var beside: Array = links[first].filter(func(k: Array) -> bool: return good[k])
			if not closed and beside.size() > 1:
				continue
			var chain := PackedVector2Array()
			var at: Array = first
			while not at.is_empty():
				used[at] = true
				chain.append(places[at])
				var next := []
				for k: Array in links[at]:
					if good[k] and not used.has(k):
						next = k
						break
				if next.is_empty() and chain.size() > 8 and links[at].has(first):
					chain.append(places[first])  # a ring closes
				at = next
			out.append(chain)
	return out


func _rib(chunks: Dictionary, chain: PackedVector2Array, ledge: Array) -> int:
	## Builds one stretch of ledge along a traced line: an unbroken rib whose brink has
	## broken off stone by stone. Returns how many stones its brink shows.
	var along := PackedFloat32Array([0.0])
	for k in range(1, chain.size()):
		along.append(along[-1] + chain[k].distance_to(chain[k - 1]))
	var whole := along[-1]
	if whole < SHORTEST:
		return 0
	var marks: Array[Dictionary] = []  # the brink, two or more to a stone
	var at := 0.0
	var stones := 0
	while at < whole - 0.05:
		var wide := rng.randf_range(0.35, 1.3) * float(look["long"])
		if rng.randf() < 0.3:
			wide = rng.randf_range(1.4, 2.8) * float(look["long"])
		var to := minf(at + wide, whole)
		if whole - to < 0.4:
			to = whole
		var out := rng.randfn(0.0, float(look["rough"]))
		var tall := rng.randf_range(0.82, 1.15)
		if rng.randf() < 0.16:  # one that has gone over the brink
			out -= rng.randf_range(0.35, 0.8)
			tall *= rng.randf_range(0.45, 0.7)
		var tone := rng.randf()
		var slips := [rng.randf_range(-0.06, 0.12), rng.randf_range(-0.04, 0.22)]
		var lean := rng.randf_range(-0.12, 0.12)
		var parts := maxi(1, roundi((to - at) / 0.6))
		for k in range(parts + 1):
			var t := float(k) / parts
			var s := lerpf(at, to, t)
			var mark := _mark(chain, along, s, ledge)
			var rough := rng.randf_range(-0.09, 0.09) if k > 0 and k < parts else 0.0
			mark["out"] = out + lean * (t - 0.5) * (to - at) + rough
			mark["tall"] *= tall * (1.0 + rng.randf_range(-0.04, 0.04))
			mark["tone"] = tone
			mark["shift"] = rng.randf_range(0.85, 1.15)
			mark["slips"] = slips
			mark["stone"] = stones
			marks.append(mark)
		at = to
		stones += 1
	for mark in marks:
		_settle(mark)
	_hew(chunks, marks)
	_fallen(chunks, marks)
	return stones


func _mark(
	chain: PackedVector2Array, along: PackedFloat32Array, s: float, ledge: Array
) -> Dictionary:
	## A point `s` metres along the line: where, which way is out, and how tall and light
	## the ledge is there. It sinks into the dark toward both of its ends.
	var p := _along(chain, along, s)
	# Out over a few metres, or a kink in the line folds the rib over itself.
	var run := _along(chain, along, s + 0.9) - _along(chain, along, s - 0.9)
	var n := Vector2(-run.y, run.x).normalized()
	if n.dot(TO_CAMERA) < 0.0:
		n = -n
	var ends := smoothstep(0.0, SINKS, minf(s, along[-1] - s))
	var slow: float = b.noise2.get_noise_2d(p.x * 1.3 + 200.0, p.y * 1.3 + float(ledge[0]) * 9.0)
	var light := clampf(0.8 + slow * 1.1, 0.3, 1.25) * lerpf(0.15, 1.0, ends)
	var high: float = b.noise.get_noise_2d(p.x * 1.9, p.y * 1.9 + 300.0)
	return {
		"p": p,
		"n": n,
		"tall": float(ledge[2]) * (1.0 + 0.45 * high) * lerpf(0.05, 1.0, ends),
		"left": float(ledge[1]) * light,
	}


func _along(chain: PackedVector2Array, along: PackedFloat32Array, s: float) -> Vector2:
	var k := clampi(along.bsearch(s), 1, along.size() - 1)
	var t := clampf(inverse_lerp(along[k - 1], along[k], s), 0.0, 1.0)
	return chain[k - 1].lerp(chain[k], t)


func _settle(mark: Dictionary) -> void:
	## Sets a point of the brink on the black sheet, low enough to hide no floor.
	var n: Vector2 = mark["n"]
	var brink: Vector2 = mark["p"] + n * float(mark["out"])
	mark["p"] = brink
	mark["ground"] = float(top_at.call(brink))
	var deep := minf(DEEP, 0.5 + 2.4 * float(mark["tall"]))
	while deep > 0.3:
		var q := brink - n * deep
		if float(b.lerp_field(b.sd_walk, q.x, q.y)) > BACK_NEAREST:
			break
		deep -= 0.2
	mark["deep"] = deep
	for k in range(8):
		var clear := true
		for cut: Array in TOP:
			var q := brink - n * deep * float(cut[0]) * float(mark["shift"])
			var top := _sheet(q) + float(mark["tall"]) * float(cut[1]) + 0.1
			clear = clear and not _covers_floor(q, top)
		if clear:
			break
		mark["tall"] *= 0.7


func _sheet(p: Vector2) -> float:
	## The highest the black sheet lies near a point.
	var most: float = top_at.call(p)
	for q: Vector2 in [Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
		most = maxf(most, float(top_at.call(p + q)))
	return most


func _hew(chunks: Dictionary, marks: Array[Dictionary]) -> void:
	## Draws the rib: for each step along the brink its top, falling back into the black,
	## its worn edge, and its face, bed under bed.
	var beds: int = look["beds"]
	var rows := []
	for mark in marks:
		rows.append(_section(mark, beds))
	for k in range(marks.size() - 1):
		var key := Vector2i((marks[k]["p"] as Vector2) / float(CHUNK))
		if not chunks.has(key):
			chunks[key] = d._tool()
		var n: Vector2 = marks[k]["n"] + marks[k + 1]["n"]
		var out := Vector3(n.x, 0, -n.y).normalized()
		var joint: bool = marks[k]["stone"] != marks[k + 1]["stone"]
		for r in range(rows[k].size() - 1):
			var a: Array = rows[k][r]
			var c: Array = rows[k + 1][r]
			var e: Array = rows[k + 1][r + 1]
			var f: Array = rows[k][r + 1]
			var toward := out + Vector3.UP
			if joint:
				# The bare side of whichever stone stands further out or higher.
				var on := Vector3(_way_along(marks, k).x, 0, -_way_along(marks, k).y)
				var gap: Vector3 = (a[0] as Vector3) + f[0] - c[0] - e[0]
				var ahead := gap.dot(toward)
				toward = on * signf(ahead) + toward * 0.1
			var dim := 0.3 if joint and r >= TOP.size() else 1.0
			_face(
				chunks[key],
				[a[0], c[0], e[0], f[0]],
				[a[1] * dim, c[1] * dim, e[1] * dim, f[1] * dim],
				toward
			)


func _way_along(marks: Array[Dictionary], k: int) -> Vector2:
	## The way the brink runs at one of its points.
	var n: Vector2 = marks[k]["n"]
	var on := Vector2(n.y, -n.x)
	var run: Vector2 = marks[mini(k + 2, marks.size() - 1)]["p"] - marks[maxi(k - 1, 0)]["p"]
	return on if on.dot(run) > 0.0 else -on


func _section(mark: Dictionary, beds: int) -> Array:
	## A cut through the rib at one point of its brink, back to front: [point, colour] each.
	var p: Vector2 = mark["p"]
	var n: Vector2 = mark["n"]
	var ground: float = mark["ground"]
	var tall: float = mark["tall"]
	var deep: float = mark["deep"]
	var tones: Array = look["tones"]
	var tone: Color = (tones[0] as Color).lerp(tones[1], float(mark["tone"]))
	tone = tone.lerp(tones[2], absf(float(mark["tone"]) - 0.5)) * float(mark["left"])
	tone *= 0.88 + 0.24 * float(mark["tone"])
	var spot := func(out: float, up: float) -> Vector3:
		return d.w3(p.x + n.x * out, p.y + n.y * out, ground + up)
	var worn := rng.randf_range(0.05, 0.12)
	# Its top follows the black sheet, which falls toward the floor: held level, it would
	# reach out over the floor's lit edge. Its back runs in under the sheet.
	var back := p - n * deep * 1.1
	var cut := [[d.w3(back.x, back.y, float(top_at.call(back)) - 0.06), d.ROOF_BLACK]]
	for k in range(TOP.size() - 1, 0, -1):
		var q := p - n * deep * float(TOP[k][0]) * float(mark["shift"])
		var up := maxf(0.03, tall * float(TOP[k][1]))
		cut.append([d.w3(q.x, q.y, _sheet(q) + up), tone * float(TOP[k][2])])
	cut.append([spot.call(-worn, tall), tone])
	cut.append([spot.call(0.0, tall - worn * 0.8), tone * 1.35])
	var side := tone * 0.5
	var depth := tall + 0.35
	for k in range(beds):
		# Each bed of the stone is set back or out a little from the one over it.
		var slip: float = mark["slips"][k - 1] if k > 0 else 0.0
		var top := tall - depth * k / beds
		var foot := tall - depth * (k + 1) / beds
		var fade := 1.0 - float(k) / beds
		var next := 1.0 - float(k + 1) / beds
		if k > 0:
			cut.append([spot.call(slip, top - 0.05), _toward_black(side * 1.15, fade)])
		cut.append([spot.call(slip + 0.02, foot + 0.05), _toward_black(side * 0.8, next)])
	return cut


func _toward_black(tone: Color, left: float) -> Color:
	return (d.ROOF_BLACK as Color).lerp(tone, clampf(left, 0.0, 1.0))


func _fallen(chunks: Dictionary, marks: Array[Dictionary]) -> void:
	## Pieces that lie where they came down, below the brink and on top of it.
	for k in range(1, marks.size() - 1):
		if rng.randf() > 0.13 or float(marks[k]["tall"]) < 0.45:
			continue
		var n: Vector2 = marks[k]["n"]
		var size := rng.randf_range(0.14, 0.38)
		var below := rng.randf() < 0.6
		var p: Vector2 = marks[k]["p"] + n * (rng.randf_range(0.5, 1.3) if below else -0.45)
		var up := size * 0.3 + (0.0 if below else float(marks[k]["tall"]) * 0.9)
		var ground: float = top_at.call(p)
		if float(b.lerp_field(b.sd_walk, p.x, p.y)) < NEAREST:
			continue
		if _covers_floor(p, ground + up + size):
			continue
		var key := Vector2i(p / float(CHUNK))
		if not chunks.has(key):
			chunks[key] = d._tool()
		var turn := Basis.from_euler(
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		)
		var half := Vector3(
			size, size * rng.randf_range(0.45, 0.8), size * rng.randf_range(0.6, 1.0)
		)
		var left := float(marks[k]["left"]) * (0.55 if below else 0.9)
		var tone: Color = look["tones"][rng.randi() % 3]
		_rock(chunks[key], Transform3D(turn, d.w3(p.x, p.y, ground + up)), half, tone, left)


func _faces_us(p: Vector2) -> bool:
	var out := Vector2(
		b.lerp_field(_off, p.x + 1.5, p.y) - b.lerp_field(_off, p.x - 1.5, p.y),
		b.lerp_field(_off, p.x, p.y + 1.5) - b.lerp_field(_off, p.x, p.y - 1.5)
	)
	return out.normalized().dot(TO_CAMERA) > FACES


func _covers_floor(p: Vector2, top: float) -> bool:
	## Whether a stone with its top at this height would stand before any floor.
	var back := 0.5
	while back < LOOKS:
		var q := p - TO_CAMERA * back
		if float(b.lerp_field(b.sd_walk, q.x, q.y)) < SHOWN:
			if top > float(b.h_at(q.x, q.y)) + VIEW_SLOPE * back:
				return true
		back += 0.5
	return false


func _rock(st: SurfaceTool, at: Transform3D, half: Vector3, tone: Color, left: float) -> void:
	## One loose stone with split faces, lit from above as far as light reaches here.
	var planes: Array[Plane] = SPLIT.block(half, rng, 0.16, 3, 0.5)
	var sides := SPLIT.faces(planes)
	for k in range(planes.size()):
		var ring: PackedVector3Array = sides[k]
		var up := (at.basis * planes[k].normal).normalized()
		if ring.is_empty() or up.y < -0.5:
			continue
		var col := tone * left * lerpf(0.5, 1.0, clampf(up.y, 0.0, 1.0))
		for j in range(1, ring.size() - 1):
			_face(st, [at * ring[0], at * ring[j], at * ring[j + 1]], [col, col, col], up)


func _face(st: SurfaceTool, pts: Array, tones: Array, toward: Vector3) -> void:
	## A flat face of three or four points, seen from the side `toward` points to.
	st.set_smooth_group(-1)
	for half: Array in [[0, 1, 2], [0, 2, 3]]:
		if half[2] >= pts.size():
			continue
		var q: Vector3 = pts[half[0]]
		var up := ((pts[half[1]] as Vector3) - q).cross((pts[half[2]] as Vector3) - q)
		if up.length() < 0.0002:
			continue
		# Godot's front faces wind clockwise as seen from the front.
		var order := [half[0], half[2], half[1]] if up.dot(toward) > 0.0 else half
		for i: int in order:
			var col: Color = tones[i]
			col.a = 0.0
			st.set_color(col)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(pts[i])


func _deep_lamp(node: Node, lm: Dictionary) -> void:
	## A caged light on a stake, far down where no road of ours goes. Its lamp is one of
	## the layout's "lights", like any other.
	var p := Vector2(lm["pos"][0], lm["pos"][1])
	var ground: float = top_at.call(p)
	# The kit's dice go back as they were, or all that is built later would change.
	var dice := [d.bk.rng.seed, d.bk.rng.state]
	d.bk.rng.seed = hash(lm["id"])
	rng.seed = hash(lm["id"])
	var shelf: SurfaceTool = d._tool()
	var tones: Array = look["tones"]
	var side := Vector3(0.7071, 0, -0.7071)
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP)).rotated(Vector3.UP, 0.25)
	# One flat stone at its foot, on the ledge built for it.
	var half := Vector3(LAMP_SHELF * rng.randf_range(0.35, 0.45), 0.34, 0.5)
	_rock(shelf, Transform3D(turn, d.w3(p.x, p.y, ground + LAMP_UP - 0.34)), half, tones[0], 0.3)
	var root: Node = b.add(node, Node3D.new(), "LM_%s" % lm["id"])
	d._part(root, shelf, look["mat"], "%s_shelf" % lm["id"], "Shelf")
	var post := Node3D.new()
	post.transform = Transform3D(
		Basis(Vector3.UP, rng.randf_range(0.6, 1.0)).scaled(Vector3.ONE * LAMP_SIZE),
		d.w3(p.x, p.y, ground + LAMP_UP)
	)
	b.add(root, post, "Post")
	var wood: SurfaceTool = d._tool()
	b.call(
		"_tube", wood, [Vector3.DOWN * 0.3, Vector3(0.08, 2.3, 0)], [0.08, 0.06], STAKE, STAKE, 6
	)
	var arm := Vector3(0.7, 2.26, 0)
	b.call("_tube", wood, [Vector3(0, 2.1, 0), arm], [0.05, 0.04], STAKE, STAKE, 5)
	d._part(post, wood, d._wood(), "%s_stake" % lm["id"], "Stake")
	var iron: SurfaceTool = d._tool()
	var glow: SurfaceTool = d._tool()
	d.bk.cage(iron, glow, arm - Vector3(0.05, 0.1, 0), 1.25, Basis())
	d.bk.rng.seed = dice[0]
	d.bk.rng.state = dice[1]
	d._part(post, iron, d._metal(), "%s_cage" % lm["id"], "Cage")
	d._part(post, glow, d._ember_mat(), "%s_flame" % lm["id"], "Flame")
	for part in root.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- air ----------------------------------------------------------------------


func _build_air(node: Node) -> void:
	## Thin dust hanging over the drop, drawn as light added to the dark.
	var chunks := {}
	for y in range(b.by0 + 2, b.by1 - 2):
		for x in range(b.bx0 + 2, b.bx1 - 2):
			var quad := [
				Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)
			]
			if not quad.any(_shows):
				continue
			var key := Vector2i(Vector2(x, y) / (CHUNK * 2.0))
			if not chunks.has(key):
				chunks[key] = SurfaceTool.new()
				(chunks[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			for k: int in [0, 2, 1, 0, 3, 2]:
				_corner(chunks[key], quad[k])
	for key: Vector2i in chunks:
		var id := "%d_%d" % [key.x, key.y]
		var part: MeshInstance3D = d._part(
			node, chunks[key], _air_mat(), "depths_air_" + id, "Air_" + id
		)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _shows(q: Vector2i) -> bool:
	var i: int = b.idx(q.x, q.y)
	return _drop[i] > 0.02 and _off[i] > FROM and _off[i] < TO


func _corner(st: SurfaceTool, q: Vector2i) -> void:
	var i: int = b.idx(q.x, q.y)
	st.set_uv(Vector2(minf(_off[i], TO), _drop[i] * _in_sight(Vector2(q))))
	st.add_vertex(d.w3(q.x, q.y, float(top_at.call(Vector2(q))) + 0.05))


func _in_sight(p: Vector2) -> float:
	## 1 where nothing stands before the air, sinking to 0 toward the line where a hill or
	## a wall begins to hide it: cut off there, the air would end in a hard edge.
	var ground: float = top_at.call(p)
	var least := 1.0
	var back := AIR_LIFT
	while back < 14.0:
		var q := p + TO_CAMERA * back
		var over := float(top_at.call(q)) - ground
		least = minf(least, 1.0 - over / (VIEW_SLOPE * back))
		back += 1.0
	return smoothstep(0.1, 0.75, least)


func _air_mat() -> Material:
	if not b.mats.has("cave_depths"):
		var m := ShaderMaterial.new()
		m.resource_name = "cave_depths"
		m.shader = load("res://assets/shaders/world/cave_depths.gdshader") as Shader
		m.set_shader_parameter("grain", GRAIN_TABLE.texture(b))
		b.mats["cave_depths"] = m
	return b.mats["cave_depths"]
