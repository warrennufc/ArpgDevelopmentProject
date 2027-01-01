extends RefCounted
## Traces the lines the broken ledges under a cave's floor run along (World & Levels tool,
## not shipped; used by cave_depths.gd). Give it a field over the plan and it returns the
## lines where that field is a whole multiple of some number. Original work.

## Plan grid the ledges' lines are traced on (m).
const TRACE := 0.5
## Steps of that grid a line runs on past where it should end. It closes small gaps.
const BRIDGED := 3

var b: Object
var _drop: PackedFloat32Array  ## per cell, 0 where no floor's edge drops
var _may_bridge: Callable  ## plan point -> whether a line may run on there over a gap


func _init(builder: Object, drop: PackedFloat32Array, may_bridge: Callable) -> void:
	b = builder
	_drop = drop
	_may_bridge = may_bridge


func trace(field: Callable, holds: Callable, every: float) -> Array[PackedVector2Array]:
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
				if _may_bridge.call(places[key]):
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
