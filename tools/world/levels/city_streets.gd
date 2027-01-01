extends RefCounted
## The lie of Act 4's streets (World & Levels tool, not shipped): where the kennel, the open
## gutter of a medieval street, runs down the middle of the paving, and where cart wheels
## wore their two ruts beside it.
##
## The layout names the streets that have one (`city.kennels`, names of its paths), and may
## give others as lines of their own (`city.drains`) where the gutter does not follow a path
## from end to end: through a court where people gather it would cut the scene in two. For
## every grid point near such a street this gives metres along it (x), metres to the side of
## its middle (y), how surely the street runs there (z, 0 to 1) and which way "to the side"
## points (w, an angle on world x, z). build_zone.gd bakes the four into the ground mesh
## (CUSTOM0) and city_ground.gdshader lays the stones by them. Original work.

## Metres to the side of the middle up to which the street is surely this street.
const SURE := 2.0
const LOST := 3.2
## The true distance is carried on this far, with nothing sure about it. The ground's
## triangles blend from corner to corner: next to a corner that said "9 m off" on the wrong
## side, a triangle passed the middle on its way there and drew the gutter again.
const CARRIED := LOST + 2.0
## Two corners of one grid square cannot lie further apart than this across a street.
const LEAP := 1.6
## Metres over which the gutter breaks up at either end of a street.
const ENDS := 2.5
## Nowhere near a street.
const NO_STREET := Color(0.0, 9.0, 0.0, 0.0)

var _field := {}
var _nearest := {}


func _init(paths: Array, names: Array, drains := []) -> void:
	for path: Dictionary in paths:
		if path["name"] in names:
			_lay(_rounded(path["points"]))
	for line: Array in drains:
		_lay(_rounded(line))
	_part()


## What the ground mesh holds at a grid point.
func at(x: int, y: int) -> Color:
	return _field.get(Vector2i(x, y), NO_STREET)


## The middle of a street with its corners cut twice, as wheels and water cut them.
static func _rounded(points: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for p: Array in points:
		line.append(Vector2(p[0], p[1]))
	for round in range(2):
		var cut := PackedVector2Array([line[0]])
		for i in range(line.size() - 1):
			if i > 0:
				cut.append(line[i].lerp(line[i + 1], 0.25))
			if i < line.size() - 2:
				cut.append(line[i].lerp(line[i + 1], 0.75))
		cut.append(line[line.size() - 1])
		line = cut
	return line


func _lay(line: PackedVector2Array) -> void:
	var total := 0.0
	for i in range(line.size() - 1):
		total += line[i].distance_to(line[i + 1])
	var gone := 0.0
	var turn := 0.0
	for i in range(line.size() - 1):
		var from := line[i]
		var step := line[i + 1] - from
		var long := step.length()
		var ahead := step / long
		var side := Vector2(-ahead.y, ahead.x)
		# World z is minus the plan's y. Kept free of jumps of a whole turn, or the ground
		# between two grid points would spin through it.
		var angle := atan2(-side.y, side.x)
		turn = angle if i == 0 else turn + angle_difference(turn, angle)
		var box := Rect2(from, Vector2.ZERO).expand(line[i + 1]).grow(CARRIED)
		for y in range(floori(box.position.y), ceili(box.end.y) + 1):
			for x in range(floori(box.position.x), ceili(box.end.x) + 1):
				var off := Vector2(x, y) - from
				var along := clampf(off.dot(ahead), 0.0, long)
				var away := off.distance_to(ahead * along)
				var key := Vector2i(x, y)
				if away >= float(_nearest.get(key, CARRIED)):
					continue
				_nearest[key] = away
				var s := gone + along
				var sure := 1.0 - smoothstep(SURE, LOST, away)
				sure *= smoothstep(0.0, ENDS, minf(s, total - s))
				var aside := away if off.dot(side) >= 0.0 else -away
				_field[key] = Color(s, aside, sure, turn)
		gone += long


## Where two streets meet, neighbours belong to different ones, and a triangle between them
## would run across a gutter that is not there. No street is sure in such a square.
func _part() -> void:
	var torn := {}
	for key: Vector2i in _field:
		var square: Array[Vector2i] = [
			key, key + Vector2i(1, 0), key + Vector2i(0, 1), key + Vector2i(1, 1)
		]
		var low := INF
		var high := -INF
		for corner in square:
			var aside := at(corner.x, corner.y).g
			low = minf(low, aside)
			high = maxf(high, aside)
		if high - low > LEAP:
			for corner in square:
				torn[corner] = true
	for key: Vector2i in torn:
		if _field.has(key):
			var there: Color = _field[key]
			there.b = 0.0
			_field[key] = there
