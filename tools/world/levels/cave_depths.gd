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
const LINES := preload("res://tools/world/levels/cave_ledge_lines.gd")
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
const TOP := [[0.0, 1.0, 1.0], [0.2, 0.9, 0.84], [0.45, 0.72, 0.5], [0.72, 0.45, 0.2]]
## Light on the tops, on their broken edge and on the faces under it. The tops stay near
## the faces: flat and pale beside a path they looked like ground to walk on.
const ON_TOP := 0.64
const ON_EDGE := 1.0
const ON_FACE := 0.44
## A top's back lies no higher over its edge than this (m), or it stands up as a fang.
const BACK_RISE := 0.3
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
## How long the stones of a brink are (m, least and most) and how often each sort comes.
## Uneven on purpose: lengths too much alike read as a row of sacks, or as brick.
const SLAB := Vector2(3.4, 5.2)
const SLAB_SHARE := 0.12
const CHIP := Vector2(0.45, 1.0)
const CHIP_SHARE := 0.34
const STONE := Vector2(1.3, 3.0)
## A stone breaks straight across, and ends where the brink bends from that by this (m).
const STRAIGHT := 0.4
## A stone too near a floor moves out by steps of this (m), so many times, and is left out
## if it still cannot stand at least so tall without hiding any of that floor.
const STEP_OUT := 0.6
const STEPS_OUT := 3
const LEAST_TALL := 0.14
## No edge runs on for more than about this without a bite or a bend (m).
const UNBROKEN := 2.6
## How often two stones stand apart by a clean split, and how wide that is (m).
const SPLIT_SHARE := 0.2
const SPLIT_WIDE := Vector2(0.14, 0.34)
## How often a stone has a bite out of its edge, how wide and how deep that is (m).
const BITE_SHARE := 0.45
const BITE_WIDE := Vector2(0.6, 1.5)
const BITE_DEEP := Vector2(0.35, 0.85)
## The air over the drop thins out where the black sheet climbs this steeply (m up to 1 m
## along): drawn on a cliff it hangs there in streaks.
const AIR_STEEP := Vector2(0.9, 1.9)
## How far up the picture a stone is checked for floor behind it (m of plan).
const LOOKS := 11.0
## How far past a floor's edge the light still lies on the ground (m).
const SHOWN := 2.5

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
	var lines := LINES.new(b, _drop, _may_hold)
	for ledge: Array in LEDGES:
		var line := float(ledge[0]) + float(look["clear"])
		var far := func(p: Vector2) -> float: return _off_line(p, line)
		for run in lines.trace(far, _holds_ledge, 1000.0):
			many += _rib(chunks, run, ledge)
	# And straight across the screen, beside a floor whose edge runs up it.
	for run in lines.trace(_across, _holds_cross, CROSS):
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
		many += _rib(chunks, chain, [0.0, 0.4, LAMP_UP * 1.2, true])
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


func _rib(chunks: Dictionary, chain: PackedVector2Array, ledge: Array) -> int:
	## Builds one stretch of ledge along a traced line: an unbroken rib whose brink has
	## broken off stone by stone. Returns how many stones its brink shows.
	var along := PackedFloat32Array([0.0])
	for k in range(1, chain.size()):
		along.append(along[-1] + chain[k].distance_to(chain[k - 1]))
	if along[-1] < SHORTEST:
		return 0
	var marks: Array[Dictionary] = []  # the brink, two or more to a stone
	var many := 0
	for stone in _stones(chain, along, ledge.size() > 3):
		var mine := _brink(chain, along, stone, ledge)
		if _settle(mine, stone["split"]):
			marks.append_array(mine)
			many += 1
		else:
			_finish_run(chunks, marks)
			marks = []
	_finish_run(chunks, marks)
	return many


func _finish_run(chunks: Dictionary, marks: Array[Dictionary]) -> void:
	## Draws stones that lie side by side, with the bare side of the first and the last.
	# A split with no stone on both of its sides would stand there as a thin tooth.
	while not marks.is_empty() and marks[0]["split"]:
		marks.pop_front()
	while not marks.is_empty() and marks[-1]["split"]:
		marks.pop_back()
	if marks.is_empty():
		return
	marks.push_front(_foot(marks[0]))
	marks.append(_foot(marks[-1]))
	_hew(chunks, marks)
	_fallen(chunks, marks)


func _stones(
	chain: PackedVector2Array, along: PackedFloat32Array, level: bool
) -> Array[Dictionary]:
	## Where along the line each stone of a brink starts and ends ("from", "to"), how far
	## its ends slant back ("slant_from", "slant_to") and whether it is only a "split". A
	## `level` ledge has none of those.
	var whole := along[-1]
	var out: Array[Dictionary] = []
	var at := 0.0
	var slabs := false
	while at < whole - 0.05:
		var sort := rng.randf()
		var sizes := STONE
		if sort < SLAB_SHARE and not slabs:
			sizes = SLAB
		elif sort > 1.0 - CHIP_SHARE:
			sizes = CHIP
		slabs = sizes == SLAB
		var to := minf(at + rng.randf_range(sizes.x, sizes.y) * float(look["long"]), whole)
		if whole - to < 0.5:
			to = whole
		while to - at > 0.6 and _bends(chain, along, at, to) > STRAIGHT:
			to -= 0.3
		out.append({"from": at, "to": to, "split": false})
		at = to
		if not level and whole - at > 1.0 and rng.randf() < SPLIT_SHARE:
			to = at + rng.randf_range(SPLIT_WIDE.x, SPLIT_WIDE.y)
			out.append({"from": at, "to": to, "split": true})
			at = to
	for k in range(out.size()):
		out[k]["slant_from"] = out[k - 1]["slant_to"] if k > 0 else 0.0
		var room: float = out[k]["to"] - out[k]["from"]
		if out[k]["split"]:
			out[k]["slant_to"] = out[k]["slant_from"]
			continue
		if k + 1 < out.size() and not out[k + 1]["split"]:
			room = minf(room, out[k + 1]["to"] - out[k + 1]["from"])
		out[k]["slant_to"] = rng.randf_range(-0.7, 0.7) * minf(1.0, room / 2.0)
	return out


func _bends(chain: PackedVector2Array, along: PackedFloat32Array, at: float, to: float) -> float:
	## How far the line strays from the straight way between two of its points,
	## sideways or up and down with the black sheet under it (m).
	var a := _along(chain, along, at)
	var c := _along(chain, along, to)
	var most := 0.0
	for k in range(1, 6):
		var p := _along(chain, along, lerpf(at, to, k / 6.0))
		most = maxf(most, Geometry2D.get_closest_point_to_segment(p, a, c).distance_to(p))
		var level := lerpf(float(top_at.call(a)), float(top_at.call(c)), k / 6.0)
		most = maxf(most, absf(float(top_at.call(p)) - level))
	return most


func _corners(long: float, bitten: bool) -> Array[Vector2]:
	## The corners of a stone's broken edge: metres along it, metres out. Straight breaks
	## lie between them. A long stone has a bite or a bend every few metres.
	var out: Array[Vector2] = [Vector2.ZERO]
	var many := maxi(1, ceili(long / UNBROKEN))
	var room := long / many
	for k in range(many):
		if bitten and room > 1.5 and (k == 0 or rng.randf() < 0.5):
			_bite(out, room * k, room)
		elif room > 1.1:
			var at := room * (k + rng.randf_range(0.25, 0.75))
			var way := 1.0 if out[-1].y <= 0.0 else -1.0
			out.append(Vector2(at, rng.randf_range(0.12, 0.34) * way))
	out.append(Vector2(long, rng.randf_range(-0.15, 0.15)))
	return out


func _bite(out: Array[Vector2], from: float, room: float) -> void:
	## A piece gone out of `room` metres of an edge: one side steep, the other runs out.
	var wide := minf(rng.randf_range(BITE_WIDE.x, BITE_WIDE.y), room - 0.7)
	var at := from + rng.randf_range(0.3, room - wide - 0.3)
	var steep := rng.randf_range(0.12, 0.3)
	if rng.randf() < 0.5:
		steep = 1.0 - steep
	out.append(Vector2(at, rng.randf_range(-0.05, 0.1)))
	out.append(Vector2(at + wide * steep, -rng.randf_range(BITE_DEEP.x, BITE_DEEP.y)))
	out.append(Vector2(at + wide, rng.randf_range(-0.1, 0.05)))


func _brink(
	chain: PackedVector2Array, along: PackedFloat32Array, stone: Dictionary, ledge: Array
) -> Array[Dictionary]:
	## The points along one stone's edge. Its top is one flat break, higher at one end.
	var from: float = stone["from"]
	var long: float = stone["to"] - from
	var a := _along(chain, along, from)
	var c := _along(chain, along, stone["to"])
	var on := (c - a).normalized()
	var n := Vector2(-on.y, on.x)
	if n.dot(TO_CAMERA) < 0.0:
		n = -n
	var all := _mark(chain, along, from + long * 0.5, ledge)
	all["n"] = n
	all["on"] = on
	all["stone"] = from
	all["split"] = stone["split"]
	# The ledge a lamp stands on is level and whole (a fourth number), or its stake would
	# sink in or hang over a gap.
	var level := ledge.size() > 3
	all["tall"] = float(ledge[2]) if level else float(all["tall"]) * rng.randf_range(0.7, 1.25)
	all["tone"] = rng.randf()
	all["worn"] = rng.randf_range(0.04, 0.09)
	all["slips"] = [rng.randf_range(-0.06, 0.12), rng.randf_range(-0.04, 0.22)]
	var out := rng.randfn(0.0, float(look["rough"]))
	var corners := _corners(long, not level and (long > UNBROKEN or rng.randf() < BITE_SHARE))
	if stone["split"]:
		corners = [Vector2.ZERO, Vector2(long, 0.0)]
		out = -rng.randf_range(0.7, 1.2)
		all["tall"] *= 0.15
		all["left"] *= 0.4
	elif not level and rng.randf() < 0.14:  # one that has gone over the brink
		out -= rng.randf_range(0.35, 0.8)
		all["tall"] *= rng.randf_range(0.4, 0.65)
	var tilt := 0.0 if level else rng.randf_range(-0.16, 0.16)
	var shifts := [rng.randf_range(0.8, 1.15), rng.randf_range(0.8, 1.15)]
	var marks: Array[Dictionary] = []
	for i in range(corners.size() - 1):
		var run := corners[i + 1] - corners[i]
		var parts := maxi(1, roundi(run.x / 0.7))
		for k in range(parts + 1):
			var spot := corners[i] + run * (float(k) / parts)
			var t := spot.x / long
			var mark := all.duplicate()
			mark["p"] = a.lerp(c, t)
			mark["t"] = t
			mark["out"] = out + spot.y
			mark["tall"] *= 1.0 + tilt * (t * 2.0 - 1.0)
			mark["slant"] = lerpf(stone["slant_from"], stone["slant_to"], t)
			mark["shift"] = lerpf(shifts[0], shifts[1], t)
			# Each break catches the light its own way.
			mark["shade"] = clampf(1.0 + run.y / maxf(run.x, 0.1) * 0.5, 0.55, 1.45)
			marks.append(mark)
	return marks


func _foot(mark: Dictionary) -> Dictionary:
	## The same point of a brink with no stone left on it.
	var out := mark.duplicate()
	out["stone"] = -1.0
	out["tops"] = [0.0, 0.0, 0.0, 0.0].map(func(_up: float) -> float: return out["ground"] + 0.04)
	return out


func _mark(
	chain: PackedVector2Array, along: PackedFloat32Array, s: float, ledge: Array
) -> Dictionary:
	## How tall and light the ledge is `s` metres along its line. It sinks into the dark
	## toward both of its ends.
	var p := _along(chain, along, s)
	var ends := smoothstep(0.0, SINKS, minf(s, along[-1] - s))
	var slow: float = b.noise2.get_noise_2d(p.x * 1.3 + 200.0, p.y * 1.3 + float(ledge[0]) * 9.0)
	var light := clampf(0.8 + slow * 1.1, 0.3, 1.25) * lerpf(0.3, 1.0, ends)
	var high: float = b.noise.get_noise_2d(p.x * 1.9, p.y * 1.9 + 300.0)
	return {
		"tall": float(ledge[2]) * (1.0 + 0.45 * high) * lerpf(0.3, 1.0, ends),
		"left": float(ledge[1]) * light,
	}


func _along(chain: PackedVector2Array, along: PackedFloat32Array, s: float) -> Vector2:
	var k := clampi(along.bsearch(s), 1, along.size() - 1)
	var t := clampf(inverse_lerp(along[k - 1], along[k], s), 0.0, 1.0)
	return chain[k - 1].lerp(chain[k], t)


func _settle(marks: Array[Dictionary], split: bool) -> bool:
	## Sets one stone on the black sheet, low enough to hide no floor. What one end must
	## give up the whole stone does, or its top would bulge. False if there is no room.
	var tall: Array = marks.map(func(mark: Dictionary) -> float: return mark["tall"])
	for mark in marks:
		mark["p"] += (mark["n"] as Vector2) * float(mark["out"])
	for step in range(STEPS_OUT + 1):
		for k in range(marks.size()):
			marks[k]["tall"] = tall[k]
			marks[k]["ground"] = float(top_at.call(marks[k]["p"]))
		_reach_back(marks)
		for k in range(6):
			_level(marks)
			if not marks.any(_hides_floor):
				if not marks.all(func(m: Dictionary) -> bool: return _lies_low(m, m["deep"])):
					break
				if split or float(marks[0]["tall"]) > LEAST_TALL:
					return step == 0 or marks.all(_stands)
				break
			for mark in marks:
				mark["tall"] *= 0.75
		for mark in marks:
			mark["p"] += (mark["n"] as Vector2) * STEP_OUT
	return false


func _stands(mark: Dictionary) -> bool:
	return _may_hold(mark["p"])


func _reach_back(marks: Array[Dictionary]) -> void:
	## How far a stone's top runs back, clear of the floor's own edge stones.
	var deep := DEEP
	for mark in marks:
		deep = minf(deep, 0.5 + 2.4 * float(mark["tall"]))
	while deep > 0.3:
		if marks.all(func(mark: Dictionary) -> bool: return _clear_behind(mark, deep)):
			break
		deep -= 0.2
	for mark in marks:
		mark["deep"] = deep


func _level(marks: Array[Dictionary]) -> void:
	## Heights of a stone's top at each cut of TOP ("tops"). They run straight from one end
	## to the other, as rock splits, and lie over the black sheet all the way.
	for mark in marks:
		mark["tops"] = []
	for r in range(TOP.size()):
		var lies: Array[float] = []
		for mark in marks:
			var q := _behind(mark, float(TOP[r][0]) * float(mark["shift"]))
			lies.append(float(mark["ground"]) if r == 0 else _sheet(q))
		var from := lies[0] + float(marks[0]["tall"]) * float(TOP[r][1])
		var to := lies[-1] + float(marks[-1]["tall"]) * float(TOP[r][1])
		for k in range(marks.size()):
			var up := lerpf(from, to, float(marks[k]["t"]))
			(marks[k]["tops"] as Array).append(maxf(up, lies[k] + 0.03))


func _clear_behind(mark: Dictionary, deep: float) -> bool:
	var q: Vector2 = mark["p"] - _way_back(mark) * deep
	return float(b.lerp_field(b.sd_walk, q.x, q.y)) > BACK_NEAREST and _lies_low(mark, deep)


func _lies_low(mark: Dictionary, deep: float) -> bool:
	## Whether the black sheet stays down behind a point of the brink, `deep` metres back.
	var most := float(mark["ground"]) + float(mark["tall"]) + BACK_RISE
	for share: float in [0.35, 0.6, 0.85, 1.1]:
		if _sheet(mark["p"] - _way_back(mark) * deep * share) > most:
			return false
	return true


func _hides_floor(mark: Dictionary) -> bool:
	for r in range(TOP.size()):
		var q := _behind(mark, float(TOP[r][0]) * float(mark["shift"]))
		if _covers_floor(q, float(mark["tops"][r]) + 0.1):
			return true
	return false


func _way_back(mark: Dictionary) -> Vector2:
	## The way a stone's top runs back from its edge, aslant at its ends.
	return (mark["n"] as Vector2) - (mark["on"] as Vector2) * float(mark["slant"])


func _behind(mark: Dictionary, share: float) -> Vector2:
	return (mark["p"] as Vector2) - _way_back(mark) * float(mark["deep"]) * share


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
				var run: Vector2 = marks[k]["on"]
				var on := Vector3(run.x, 0, -run.y)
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


func _section(mark: Dictionary, beds: int) -> Array:
	## A cut through the rib at one point of its brink, back to front: [point, colour] each.
	var p: Vector2 = mark["p"]
	var n: Vector2 = mark["n"]
	var ground: float = mark["ground"]
	var tall: float = float(mark["tops"][0]) - ground
	var tones: Array = look["tones"]
	var tone: Color = (tones[0] as Color).lerp(tones[1], float(mark["tone"]))
	tone = tone.lerp(tones[2], absf(float(mark["tone"]) - 0.5)) * float(mark["left"])
	tone *= 0.88 + 0.24 * float(mark["tone"])
	var spot := func(out: float, up: float) -> Vector3:
		return d.w3(p.x + n.x * out, p.y + n.y * out, ground + up)
	var worn: float = mark["worn"]
	# Its top follows the black sheet, which falls toward the floor: held level, it would
	# reach out over the floor's lit edge. Its back runs in under the sheet.
	var back := _behind(mark, 1.1)
	# Never higher than the top before it, or it stands up in a black peak.
	var under := minf(float(top_at.call(back)) - 0.06, float(mark["tops"][-1]))
	var cut := [[d.w3(back.x, back.y, under), d.ROOF_BLACK]]
	for k in range(TOP.size() - 1, 0, -1):
		var q := _behind(mark, float(TOP[k][0]) * float(mark["shift"]))
		cut.append([d.w3(q.x, q.y, float(mark["tops"][k])), tone * float(TOP[k][2]) * ON_TOP])
	cut.append([spot.call(-worn, tall), tone * ON_TOP])
	cut.append([spot.call(0.0, tall - worn * 0.8), tone * ON_EDGE])
	var side := tone * ON_FACE * float(mark["shade"])
	# The face starts dark at the very edge: a tone that ran over it would look round.
	cut.append([spot.call(0.0, tall - worn * 0.8), _toward_black(side * 1.3, 1.0)])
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
		var left := float(marks[k]["left"]) * (0.45 if below else ON_TOP)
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
	st.set_uv(Vector2(minf(_off[i], TO), _drop[i] * _in_sight(Vector2(q)) * _lies_flat(Vector2(q))))
	st.add_vertex(d.w3(q.x, q.y, float(top_at.call(Vector2(q))) + 0.05))


func _lies_flat(p: Vector2) -> float:
	## 1 where the black sheet lies flat round a point, 0 on and beside a cliff.
	var here: float = top_at.call(p)
	var most := 0.0
	for k in range(8):
		var off := Vector2.from_angle(k * TAU / 8.0)
		var near := float(top_at.call(p + off))
		most = maxf(most, maxf(absf(near - here), absf(float(top_at.call(p + off * 2.0)) - near)))
	return 1.0 - smoothstep(AIR_STEEP.x, AIR_STEEP.y, most)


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
