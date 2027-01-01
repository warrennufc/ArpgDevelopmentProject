extends RefCounted
## How a drystone wall is laid (World & Levels tool, not shipped). Nobody who gathers
## stones off a field gets courses out of them: each stone goes into the lowest hollow left
## by the ones before it, a long one where there is room, one on edge where there is not,
## and pins are driven into what is left. So the joints break everywhere and no line runs
## level along the wall. Split stones are planes (split_stone.gd). Original work.
##
## A stone is [x0, x1, foot at x0, foot at x1, top at x0, top at x1] in metres, seen square
## on: x along the wall, height above its foot line.

## Fineness of the line that keeps how high the wall stands so far, metres.
const STEP := 0.04
## A hollow narrower than this takes only a pin.
const PIN := 0.12
## Open joint between two stones, metres.
const JOINT := 0.011


## The stones of a wall `length` long. `top_at` (x -> metres) says how high it stands;
## `longest` keeps out stones too long to follow a round pier. `holes` are the places left
## open for a door, a window or the lintel over it, as [x0, x1, foot, top], lowest first.
## `upright` is the tallest a stone may stand for its length: a mason beds them flat.
## `slope` is how far off level a stone's top may lie.
static func lay(
	length: float,
	top_at: Callable,
	rng: RandomNumberGenerator,
	longest := 9.0,
	holes := [],
	upright := 9.0,
	slope := 0.16
) -> Array:
	var n := maxi(3, roundi(length / STEP))
	var cell := length / n
	var line := PackedFloat32Array()  # how high the wall stands so far at each cell
	var most := PackedFloat32Array()
	var tall := 0.1
	var sunk := 0.0  # the ground is no floor: some of the first stones went in deeper
	for i in range(n):
		if i % 9 == 0:
			sunk = rng.randf_range(-0.2, 0.04)
		line.append(sunk + rng.randf_range(-0.02, 0.02))
		most.append(top_at.call((i + 0.5) * cell))
		tall = maxf(tall, most[i])
	var out := []
	while true:
		for i in range(n if holes else 0):  # over a hole the wall goes on from its top
			line[i] = _past_holes((i + 0.5) * cell, line[i], holes)
		var low := _lowest(line, most)
		if low < 0:
			return out
		var from := low
		var to := low
		while from > 0 and absf(line[from - 1] - line[low]) < 0.055:
			from -= 1
		while to < n - 1 and absf(line[to + 1] - line[low]) < 0.055:
			to += 1
		var brow := INF  # the foot of the nearest hole over it
		for i in range(from, to + 1 if holes else from):
			brow = minf(brow, _hole_over((i + 0.5) * cell, line[i], holes))
		var wide := (to - from + 1) * cell
		var up := clampf(line[low] / tall, 0.0, 1.0)
		if wide < PIN:
			var brim := _brim(line, from, to)
			brim = minf(line[low] + clampf(brim - line[low], 0.03, 0.2), brow)
			if brim - line[low] > 0.05 and wide > 0.05:
				out.append(_stone(from, to, cell, [line[from], line[to], brim, brim]))
			for i in range(from, to + 1):
				line[i] = maxf(line[i], brim)
			continue
		# Most are longer than they are high, a few are great slabs, and no two are a size.
		var long := rng.randf_range(0.16, 0.5) * (1.8 if rng.randf() < 0.32 else 1.0)
		long *= lerpf(1.3, 0.85, up)
		var thick := long * rng.randf_range(0.26, 0.7)
		if rng.randf() < 0.14:  # one set on edge
			long = rng.randf_range(0.13, 0.22)
			thick = long * rng.randf_range(1.4, 2.1)
		thick = clampf(thick, 0.085, lerpf(0.36, 0.24, up))
		if wide - long < PIN and wide < 0.72:
			long = wide
		long = minf(long, minf(wide, longest))
		thick = minf(thick, maxf(long * upright, 0.085))
		var cells := clampi(roundi(long / cell), 1, to - from + 1)
		if rng.randf() < 0.5:
			to = from + cells - 1
		else:
			from = to - cells + 1
		var foot := [line[from], line[to]]
		var tip := rng.randf_range(-slope, slope) * minf(long, 0.45)
		var top0 := maxf(foot[0], lerpf(foot[0], foot[1], 0.5)) + thick - tip
		var top1 := maxf(foot[1], lerpf(foot[0], foot[1], 0.5)) + thick + tip
		if upright < 9.0 and wide < 0.45 and cells == to - from + 1:
			# A mason levels up a narrow hollow, so that the next stone can bridge it.
			var brim := _brim(line, from, to)
			if brim > line[low] + 0.07 and brim < maxf(top0, top1) + 0.07:
				top0 = brim
				top1 = brim
		top0 = minf(top0, brow)
		top1 = minf(top1, brow)
		out.append(_stone(from, to, cell, [foot[0], foot[1], top0, top1]))
		for i in range(from, to + 1):
			line[i] = lerpf(top0, top1, (i - from + 0.5) / cells)
	return out


static func _stone(from: int, to: int, cell: float, h: Array) -> Array:
	return [from * cell, (to + 1) * cell, h[0], h[1], h[2], h[3]]


## How high the lower of the two sides of a hollow stands.
static func _brim(line: PackedFloat32Array, from: int, to: int) -> float:
	var brim := INF
	for i: int in [from - 1, to + 1]:
		if i >= 0 and i < line.size():
			brim = minf(brim, line[i])
	return brim


## How high the wall stands at x once any hole it has reached is passed.
static func _past_holes(x: float, h: float, holes: Array) -> float:
	for hole: Array in holes:
		if x > hole[0] and x < hole[1] and h > float(hole[2]) - 0.06 and h < hole[3]:
			h = hole[3]
	return h


## The foot of the first hole over height h at x.
static func _hole_over(x: float, h: float, holes: Array) -> float:
	for hole: Array in holes:
		if x > hole[0] and x < hole[1] and h < hole[2]:
			return hole[2]
	return INF


## The lowest cell the wall has not reached its top at, or -1 when it is finished.
static func _lowest(line: PackedFloat32Array, most: PackedFloat32Array) -> int:
	var low := -1
	for i in range(line.size()):
		if line[i] < most[i] - 0.06 and (low < 0 or line[i] < line[low]):
			low = i
	return low


## The planes of a laid stone round its own middle, `deep` through the wall: joints that
## follow its neighbours, a face that is never flat and corners knocked off.
## `rough` from 1, a field stone, toward 0, one dressed to a flat face.
static func planes(s: Array, deep: float, rng: RandomNumberGenerator, rough := 1.0) -> Array[Plane]:
	var half := (float(s[1]) - float(s[0])) * 0.5 - JOINT
	var mid := heart(s).y
	var out: Array[Plane] = []
	for side: float in [-1.0, 1.0]:
		var i := 0 if side < 0.0 else 1
		out.append(Plane(Vector3(side, rng.randf_range(-0.13, 0.13), 0).normalized(), half))
		var h0: float = s[2 + (1 + int(side))]
		var h1: float = s[3 + (1 + int(side))]
		var n := Vector3(-(h1 - h0), s[1] - s[0], 0).normalized() * side
		out.append(Plane(n, n.dot(Vector3(0, (h0 + h1) * 0.5 - mid, 0)) - JOINT))
		var face := Vector3(rng.randfn() * 0.09, rng.randfn() * 0.09 + 0.05, 0) * rough
		face = (face + Vector3(0, 0, side)).normalized()
		out.append(
			Plane(face, deep * 0.5 * lerpf(1.0, rng.randf_range(0.88, 1.04), rough) - 0.01 * i)
		)
	var tall := (float(s[4]) + float(s[5]) - float(s[2]) - float(s[3])) * 0.25
	var size := Vector3(half, maxf(tall, 0.02), deep * 0.5)
	for k in range(5):
		var way := Vector3(
			signf(rng.randf() - 0.5) * rng.randf_range(0.2, 1.0),
			signf(rng.randf() - 0.4) * rng.randf_range(0.2, 1.0),
			signf(rng.randf() - 0.5) * rng.randf_range(0.5, 1.0)
		)
		var n := (way / size).normalized()
		out.append(
			Plane(n, (size * way.sign()).dot(n) * lerpf(0.94, rng.randf_range(0.68, 0.86), rough))
		)
	return out


## The middle of a laid stone, seen square on.
static func heart(s: Array) -> Vector2:
	var tall := float(s[2]) + float(s[3]) + float(s[4]) + float(s[5])
	return Vector2((float(s[0]) + float(s[1])) * 0.5, tall * 0.25)
