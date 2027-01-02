extends "res://tools/world/levels/abbey_almonry_yard.gd"
## The almonry of the Thorn Abbey (World & Levels tool, not shipped): a broken stone range
## with its serving hatch still open over the laid table, candles burning inside, her briar
## up through the shingles, its yard wall, and the barred gate's inner face. The queue
## and the carts are in abbey_almonry_yard.gd. Places: layouts/abbey_almonry.py.
##
## References: the alms door and hatch of monastic outer courts, oak-shingled lean roofs,
## the gable bellcotes of small Irish churches. General form only. Original work.

const ALMONRY_STONE := Color(0.36, 0.345, 0.325, 1.0)
const ALMONRY_IN := Color(0.44, 0.38, 0.3, 0.6)
const ALMONRY_DRESSED := Color(0.44, 0.42, 0.385, 0.25)
const ALMONRY_SHINGLE := Color(0.165, 0.138, 0.125, 0.0)
const ALMONRY_MOSS := Color(0.1, 0.108, 0.06, 0.0)
const ALMONRY_EAVES := 3.0
const ALMONRY_RISE := 2.7
const ALMONRY_THICK := 0.55
## The hatch in the south wall, local x and height: left, right, sill, head.
const ALMONRY_HATCH := [-1.0, 3.5, 0.98, 2.4]
const ALMONRY_DOOR := [-3.9, -2.8, 0.0, 2.05]
## West of this the roof has come down.
const ALMONRY_TORN := -1.9
## Where the briar came up through the shingles: local x, share of the slope from the
## ridge, and how wide it tore.
const ALMONRY_HOLE := Vector3(0.1, 0.36, 1.15)


func build_place(holder: Node, place: Dictionary) -> void:
	_almonry_house(holder, place["house"])
	_almonry_briar(holder, place["house"])
	_almonry_yard_wall(holder, place)
	alms_queue(holder, place)
	alms_shelters(holder, place["shelters"])
	_almonry_gate(holder, place["gate"])


# --- the house --------------------------------------------------------------------------


func _almonry_house(holder: Node, q: Array) -> void:
	begin(q[0], q[1])
	var a: float = q[2]
	var c: float = q[3]
	var south := frame(Vector3(0, 0, c), Vector3.BACK)
	var broken := func(x: float) -> float:
		if x > ALMONRY_TORN + 0.3:
			return ALMONRY_EAVES
		var u := (x + a) / (ALMONRY_TORN + 0.3 + a)
		return lerpf(2.75, 2.3, u) - 0.75 * sin(PI * u) + 0.22 * sin(x * 9.0)
	_almonry_wall(south, a, broken, [ALMONRY_DOOR, ALMONRY_HATCH])
	var back := func(x: float) -> float: return 2.6 + 0.3 * sin(x * 5.0) if x > 1.9 else 3.0
	_almonry_wall(frame(Vector3(0, 0, -c), Vector3.FORWARD), a, back, [])
	var gable_top := func(x: float) -> float:
		return ALMONRY_EAVES + ALMONRY_RISE * (1.0 - absf(x) / c) + 0.1
	_almonry_wall(
		frame(Vector3(a, 0, 0), Vector3.RIGHT), c - 0.02, gable_top, [[-0.35, 0.35, 3.2, 4.15]]
	)
	# The west gable stands by itself now, and carries the bell.
	_almonry_wall(frame(Vector3(-a, 0, 0), Vector3.LEFT), c - 0.02, gable_top, [])
	_almonry_bell(Vector3(-a + ALMONRY_THICK * 0.5, ALMONRY_EAVES + ALMONRY_RISE - 0.15, 0))
	_almonry_corners(a, c)
	_almonry_hatch(south)
	_almonry_inside(a, c)
	_almonry_roof(a, c)
	_almonry_rubbish(a, c)
	var tall := ALMONRY_EAVES + ALMONRY_RISE * 0.5
	var lift := Transform3D(Basis(), Vector3(0, tall * 0.5, 0))
	var node := finish(holder, "Almonry", slab(Vector3(a * 2.0, tall, c * 2.0)), lift)
	block(node, "ShapeGoods", on_ground(4.2, c + 0.75, 0.45), Vector3(1.8, 0.9, 1.1))


## A wall of `half` length either way, as thick as an arm is long, its broken top given by
## `top`, with holes [x0, x1, y0, y1] through it.
func _almonry_wall(t: Transform3D, half: float, top: Callable, cuts: Array) -> void:
	var xs := [-half, half]
	var x := -half + 0.45
	while x < half - 0.2:
		xs.append(x)
		x += 0.45
	for q: Array in cuts:
		xs.append_array([q[0], q[1]])
	xs.sort()
	var tone := ALMONRY_STONE
	for i in range(xs.size() - 1):
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.02:
			continue
		var h0: float = top.call(x0)
		var h1: float = top.call(x1)
		var from := -1.2
		for q: Array in cuts:
			if (x0 + x1) * 0.5 > q[0] and (x0 + x1) * 0.5 < q[1]:
				if float(q[2]) > 0.1:
					KIT.column(
						st, t, x0, x1, -ALMONRY_THICK, 0, from, q[2], q[2], tone, ALMONRY_DRESSED
					)
				from = q[3]
		if minf(h0, h1) > from + 0.05:
			KIT.column(
				st, t, x0, x1, -ALMONRY_THICK, 0, from, h0, h1, tone, dim(ALMONRY_DRESSED, 0.62)
			)
			if h0 < ALMONRY_EAVES - 0.05:  # loose stones along the break
				var at := Vector3((x0 + x1) * 0.5, (h0 + h1) * 0.5, -ALMONRY_THICK * 0.5)
				KIT.rock(
					st,
					t * at,
					Vector3(0.24, 0.14, 0.26),
					vary(dim(ALMONRY_DRESSED, 0.75), 0.2),
					rng
				)
	for q: Array in cuts:
		_almonry_jambs(t, q)


## Long and short blocks up both sides of an opening, and a head over it.
func _almonry_jambs(t: Transform3D, q: Array) -> void:
	var tall: float = q[3] - q[2]
	var n := maxi(int(tall / 0.3), 2)
	for k in range(n):
		var wide := 0.42 if k % 2 else 0.24
		var y: float = q[2] + (k + 0.5) * tall / n
		for s: float in [-1.0, 1.0]:
			var x: float = (q[0] if s < 0.0 else q[1]) + s * wide * 0.5
			var size := Vector3(wide, tall / n - 0.02, 0.2)
			box(t, Vector3(x, y, -0.05), size, vary(ALMONRY_DRESSED, 0.13))
	var mid: float = (q[0] + q[1]) * 0.5
	var across: float = q[1] - q[0]
	if across < 2.0:
		box(t, Vector3(mid, q[3] + 0.13, -0.04), Vector3(across + 0.6, 0.26, 0.22), ALMONRY_DRESSED)
		return
	# Over the wide one, an oak beam as thick as a thigh, sagging.
	var ends := [Vector3(q[0] - 0.35, q[3] + 0.16, 0.0), Vector3(q[1] + 0.35, q[3] + 0.12, 0.0)]
	var low := Vector3(mid + 0.3, q[3] + 0.08, 0.02)
	KIT.beam(st, t * ends[0], t * low, 0.32, vary(OAK, 0.1))
	KIT.beam(st, t * low, t * ends[1], 0.32, vary(OAK, 0.1))


func _almonry_corners(a: float, c: float) -> void:
	for q: Array in [[-a, c, 2.5], [a, c, ALMONRY_EAVES], [a, -c, ALMONRY_EAVES]]:
		var y := -0.3
		var k := 0
		while y < float(q[2]) - 0.3:
			var size := Vector3(0.7, 0.34, 0.4) if k % 2 else Vector3(0.4, 0.34, 0.7)
			var at := Vector3(q[0] - signf(q[0]) * (size.x * 0.5 - 0.05), y + 0.17, 0)
			at.z = q[1] - signf(q[1]) * (size.z * 0.5 - 0.05)
			box(Transform3D(), at, size, vary(ALMONRY_DRESSED, 0.14))
			y += 0.36
			k += 1


## The hatch's board, let down on chains to serve from; one of its shutters still hangs.
func _almonry_hatch(t: Transform3D) -> void:
	var x0: float = ALMONRY_HATCH[0]
	var x1: float = ALMONRY_HATCH[1]
	var sill: float = ALMONRY_HATCH[2]
	for k in range(6):
		var wide := (x1 - x0) / 6.0
		var at := Vector3(x0 + (k + 0.5) * wide, sill + 0.03, -0.12)
		box(t, at, Vector3(wide - 0.02, 0.07, 0.74), vary(ALMS_DEAL, 0.16))
	KIT.beam(st, t * Vector3(0.6, sill, -0.3), t * Vector3(0.6, 2.5, -0.3), 0.17, OAK)
	# The left shutter, thrown back against the wall; the right, off one hinge.
	for q: Array in [[x0 - 0.62, 0.0, 1.0], [x1 + 0.66, 0.2, 0.92]]:
		var hung := t * Transform3D(Basis(Vector3.BACK, q[1]), Vector3(q[0], 1.66, 0.12))
		for k in range(4):
			var at := Vector3(-0.38 + k * 0.255, rng.randfn(0, 0.03), 0)
			box(hung, at, Vector3(0.235, 1.36 * float(q[2]), 0.07), vary(dim(OAK, 1.25), 0.25))
		for y: float in [-0.42, 0.42]:
			box(hung, Vector3(0, y, 0.05), Vector3(1.0, 0.09, 0.04), IRON * 1.5)
	# What was being handed over: loaves on the board, a ladle, candles in their own wax.
	for q: Array in [[-0.6, 0.0], [-0.25, 0.1], [1.15, 0.05], [1.9, -0.05], [2.2, 0.12]]:
		KIT.rock(st, t * Vector3(q[0], sill + 0.14, q[1]), Vector3(0.19, 0.11, 0.14), BREAD, rng)
	for q: Array in [[0.15, 0.1, 0.2], [0.3, 0.02, 0.12], [2.75, 0.06, 0.24], [3.05, -0.05, 0.14]]:
		_almonry_candle(t * Vector3(q[0], sill + 0.06, q[1]), q[2])


func _almonry_candle(at: Vector3, tall: float) -> void:
	KIT.prism(st, Transform3D(), at, 0.11, 0.05, 0.05, 7, WAX, WAX)
	KIT.prism(st, Transform3D(), at, 0.05, 0.042, tall, 6, WAX, WAX)
	KIT.cone(glow(), Transform3D(), at + Vector3(0, tall, 0), 0.04, 0.17, 5, PANE_HOT)


## Behind the hatch: a plank floor, a limed wall with shelves, sacks nobody opened.
func _almonry_inside(a: float, c: float) -> void:
	var from := ALMONRY_TORN + 0.2
	var to := a - 0.5
	var mid := (from + to) * 0.5
	var back := c - ALMONRY_THICK - 1.75
	box(Transform3D(), Vector3(0, 0.0, 0), Vector3(a * 2 - 0.8, 0.24, c * 2 - 0.8), dim(OAK, 0.8))
	box(Transform3D(), Vector3(mid, 1.5, back - 0.1), Vector3(to - from, 2.9, 0.2), ALMONRY_IN)
	for y: float in [1.05, 1.62]:
		box(
			Transform3D(),
			Vector3(mid, y, back + 0.2),
			Vector3(to - from - 0.3, 0.07, 0.4),
			ALMS_DEAL
		)
		var x := from + 0.4
		while x < to - 0.3:
			var at := Vector3(x, y + 0.04, back + 0.22)
			match rng.randi_range(0, 3):
				0:
					KIT.rock(st, at + Vector3(0, 0.08, 0), Vector3(0.19, 0.11, 0.14), BREAD, rng)
				1:
					KIT.prism(st, Transform3D(), at, 0.1, 0.13, 0.26, 8, vary(CLAY, 0.2), DARK)
				2:
					KIT.prism(st, Transform3D(), at, 0.15, 0.16, 0.1, 9, vary(ALMS_DEAL, 0.2), DARK)
			x += rng.randf_range(0.3, 0.55)
	for x: float in [-0.9, 1.4, 1.62, 3.9]:
		_almonry_candle(Vector3(x, 1.66, back + 0.3), rng.randf_range(0.1, 0.2))
	for q: Array in [[-0.6, 0.75], [-0.1, 0.6], [2.4, 0.65], [2.85, 0.8], [3.3, 0.6]]:
		_sack(Vector3(q[0], 0.12, back + q[1]), LINEN * 0.9)
	# Two lamps for all of them: the hatch is the one warm place in the court.
	source("prickets", Vector3(0.2, 1.75, c - 0.75))
	source("prickets", Vector3(2.9, 1.75, c - 0.75))


# --- the roof ---------------------------------------------------------------------------


## A point of the south slope: along the ridge, share of the slope from ridge to eaves.
func _almonry_slope(x: float, v: float, c: float) -> Vector3:
	var run := c + 0.34
	var sag := 0.16 * sin(PI * clampf((x - ALMONRY_TORN) / 7.4, 0.0, 1.0)) * (1.0 - v)
	return Vector3(x, ALMONRY_EAVES + ALMONRY_RISE * (1.0 - run * v / c) - sag + 0.1, run * v)


## Whether a shingle here was lost, and how near it is to one that was.
func _almonry_lost(x: float, v: float) -> float:
	var edge: float = ALMONRY_TORN + 0.55 + 0.5 * sin(v * 11.0) + 0.35 * sin(v * 23.0 + 1.0)
	var hole := Vector2(x - ALMONRY_HOLE.x, (v - ALMONRY_HOLE.y) * 3.4).length()
	hole -= ALMONRY_HOLE.z * (1.0 + 0.22 * sin(atan2(v - ALMONRY_HOLE.y, x - ALMONRY_HOLE.x) * 5.0))
	var small := Vector2(x - 3.9, (v - 0.72) * 3.4).length() - 0.42
	return minf(minf(x - edge, hole), small)


func _almonry_roof(a: float, c: float) -> void:
	var rows := 12
	var step := 0.28
	var slope := atan2(ALMONRY_RISE, c)
	for j in range(rows):
		var v := (j + 0.5) / rows
		var x := ALMONRY_TORN - 0.2 + (0.5 * step if j % 2 else 0.0)
		while x < a + 0.3:
			var near := _almonry_lost(x, v)
			if near > 0.0 and rng.randf() > 0.3 * smoothstep(0.35, 0.0, near) + 0.015:
				var loose := smoothstep(0.7, 0.0, near)
				var turn := Basis(Vector3.RIGHT, slope - 0.09 - rng.randf() * 0.1 - loose * 0.2)
				turn = turn * Basis(Vector3.UP, rng.randfn(0, 0.035 + 0.16 * loose))
				var at := _almonry_slope(x, v, c) + Vector3(0, 0.05 + rng.randf() * 0.03, 0)
				var tone := vary(ALMONRY_SHINGLE, 0.34)
				var wet: float = b.noise2.get_noise_2d(x * 4.0 + 40.0, v * 16.0)
				tone = tone.lerp(ALMONRY_MOSS, smoothstep(0.0, 0.5, wet) * 0.6)
				var size := Vector3(step * rng.randf_range(0.84, 0.97), 0.05, 0.48)
				box(Transform3D(turn, at), Vector3.ZERO, size, tone)
			x += step
	# The far slope, seen only through what was lost, and as shade.
	for side: float in [1.0, -1.0]:
		KIT.quad(
			st,
			Vector3(ALMONRY_TORN + 0.5, ALMONRY_EAVES + ALMONRY_RISE, 0),
			Vector3(a + 0.2, ALMONRY_EAVES + ALMONRY_RISE, 0),
			Vector3(a + 0.2, ALMONRY_EAVES - 0.3, -c - 0.3),
			Vector3(ALMONRY_TORN + 0.5, ALMONRY_EAVES - 0.3, -c - 0.3),
			dim(ALMONRY_SHINGLE, 0.45),
			Vector3(0, side, -side)
		)
	_almonry_timbers(a, c)


func _almonry_timbers(a: float, c: float) -> void:
	var tone := dim(OAK, 1.15)
	var x := -a + 1.1
	while x < a:
		var top := _almonry_slope(x, 0.0, c) - Vector3(0, 0.12, 0)
		var foot := _almonry_slope(x, 0.97, c) - Vector3(0, 0.12, 0)
		if x > ALMONRY_TORN - 1.2:
			KIT.beam(st, top, foot, 0.14, vary(tone, 0.2))
			KIT.beam(st, top, foot * Vector3(1, 1, -1), 0.14, vary(tone, 0.2))
		elif x > -a + 1.5:
			# Snapped: the head hangs out of the ridge, the foot has dropped into the room.
			KIT.beam(st, top, top.lerp(foot, 0.42) - Vector3(0.1, 0.1, 0), 0.14, vary(tone, 0.2))
			KIT.beam(
				st, Vector3(x - 0.4, 0.2, 0.4), foot + Vector3(0, 0.05, 0.1), 0.14, vary(tone, 0.2)
			)
		x += 0.95
	for v: float in [0.2, 0.45, 0.7, 0.92]:
		var from := ALMONRY_TORN - 0.1 - rng.randf() * 1.2
		var p := _almonry_slope(from, v, c) - Vector3(0, 0.03, 0)
		var q := _almonry_slope(a + 0.2, v, c) - Vector3(0, 0.03, 0)
		KIT.beam(st, p, q, 0.06, vary(ALMS_DEAL, 0.2))
	var ridge := _almonry_slope(0, 0, c).y
	KIT.beam(st, Vector3(-a + 2.3, ridge - 0.35, 0), Vector3(0.5, ridge, 0), 0.2, tone)
	KIT.beam(st, Vector3(0.5, ridge, 0), Vector3(a + 0.25, ridge + 0.04, 0), 0.2, tone)
	# A split board along the crest, in lengths, one of them gone.
	for k in range(6):
		if k == 1:
			continue
		var at := Vector3(ALMONRY_TORN + 1.0 + k * 1.1, ridge + 0.14, 0.08)
		box(
			Transform3D(Basis(Vector3.RIGHT, 0.5), at),
			Vector3.ZERO,
			Vector3(1.06, 0.07, 0.42),
			vary(dim(ALMS_DEAL, 0.8), 0.2)
		)


## The bell that called them: a cote of two stone cheeks and a cap on the bare gable.
func _almonry_bell(at: Vector3) -> void:
	var tone := dim(ALMONRY_DRESSED, 0.8)
	box(Transform3D(), at + Vector3(0, 0.0, 0), Vector3(0.66, 0.2, 1.8), dim(tone, 0.9))
	for s: float in [-1.0, 1.0]:
		for k in range(4):
			var size := Vector3(0.42, 0.36, 0.34 - 0.02 * (k % 2))
			box(Transform3D(), at + Vector3(0, 0.27 + k * 0.37, s * 0.66), size, vary(tone, 0.12))
		# Two slabs leaning on each other for a roof.
		var lean := Transform3D(Basis(Vector3.RIGHT, s * 0.72), at + Vector3(0, 1.97, s * 0.46))
		box(lean, Vector3.ZERO, Vector3(0.62, 0.13, 1.2), vary(dim(tone, 0.8), 0.08))
	KIT.beam(st, at + Vector3(0, 1.62, -0.6), at + Vector3(0, 1.62, 0.6), 0.13, OAK)
	var swung := Transform3D(Basis(Vector3.RIGHT, 0.3), at + Vector3(0, 1.58, 0))
	var bronze := Color(0.34, 0.25, 0.12, 0.0)
	KIT.prism(st, swung, Vector3(0, -0.98, 0), 0.42, 0.29, 0.28, 12, bronze, bronze)
	KIT.prism(st, swung, Vector3(0, -0.7, 0), 0.29, 0.22, 0.38, 12, dim(bronze, 1.25), bronze)
	KIT.prism(st, swung, Vector3(0, -0.32, 0), 0.22, 0.08, 0.16, 12, dim(bronze, 1.4), bronze)
	_alms_rope(at + Vector3(0.3, 0.6, 0.1), Vector3(at.x + 0.75, 0.9, 0.5), 0.0)


## Where the roof came down, and the goods that never went out.
func _almonry_rubbish(a: float, c: float) -> void:
	for k in range(46):
		var out := absf(rng.randfn(0, 1.0))
		var inside := k < 26
		var p := Vector2(
			rng.randf_range(-a + 0.7, ALMONRY_TORN + 0.4), rng.randf_range(-1.5, c - 0.7)
		)
		if not inside:
			p = Vector2(rng.randf_range(-a, a), c + 0.1 + out * 0.35)
		var tilt := Basis.from_euler(
			Vector3(rng.randfn(0, 0.3), rng.randf() * TAU, rng.randfn(0, 0.3))
		)
		var at := on_ground(p.x, p.y, rng.randf_range(0.15, 0.7) if inside else 0.04)
		box(
			Transform3D(tilt, at),
			Vector3.ZERO,
			Vector3(0.31, 0.05, 0.5),
			vary(ALMONRY_SHINGLE, 0.35)
		)
	for k in range(16):
		var p := on_ground(rng.randf_range(-a - 0.1, -1.6), c + absf(rng.randfn(0.1, 0.35)), 0.06)
		var big := rng.randf_range(0.13, 0.3)
		KIT.rock(
			st, p, Vector3(big * 1.2, big * 0.8, big), vary(dim(ALMONRY_DRESSED, 0.8), 0.2), rng
		)
	var tray := on_ground(4.0, c + 0.55)
	crate(tray, Vector3(0.95, 0.5, 0.65), 0.12)
	crate(on_ground(4.95, c + 0.5), Vector3(0.7, 0.62, 0.6), -0.2)
	crate(on_ground(4.2, c + 0.5, 0.5), Vector3(0.72, 0.36, 0.55), -0.15)
	for k in range(7):
		var at := on_ground(4.0 + 0.13 * (k % 4), c + 0.4 + 0.16 * (k % 3), 0.92 + 0.05 * (k % 2))
		KIT.rock(st, at, Vector3(0.17, 0.1, 0.13), vary(BREAD, 0.2), rng)


# --- her briar --------------------------------------------------------------------------


func _almonry_briar(holder: Node, q: Array) -> void:
	begin(q[0], q[1])
	d.kit.rng.seed = 1811
	d.rng.seed = 1812
	rng.seed = 1813
	var parts: Array = d.call("_thorn_parts")
	var c: float = q[3]
	var mouth := _almonry_slope(ALMONRY_HOLE.x, ALMONRY_HOLE.y, c)
	# Up out of the room through the torn place in one knot, then wherever there is roof:
	# low along the shingles to the east, over the bare rafters, a few heaving high.
	# [which way it runs along x and z, how high it heaves, how thick]
	for w: Array in [
		[4.6, 1.3, 0.55, 0.19],
		[3.4, 2.5, 0.4, 0.13],
		[2.5, 0.2, 1.7, 0.15],
		[1.2, 2.3, 0.35, 0.1],
		[0.3, 2.6, 0.9, 0.12],
		[-1.2, 2.2, 0.5, 0.15],
		[-2.6, 1.5, 1.25, 0.17],
		[-3.6, 0.5, 0.6, 0.12],
		[-2.1, 0.2, 2.5, 0.11],
		[4.9, 0.2, 0.3, 0.1]
	]:
		var phase := rng.randf() * TAU
		var pts := []
		for i in range(13):
			var u := i / 12.0
			var x := mouth.x + float(w[0]) * u + 0.3 * sin(u * 8.0 + phase) * u
			var z := mouth.z - 0.35 + float(w[1]) * u + 0.25 * sin(u * 6.0 + phase * 2.0) * u
			var skin := _almonry_slope(x, clampf(z / (c + 0.34), 0.0, 1.0), c).y + 0.12
			var high := skin + float(w[2]) * sin(PI * pow(u, 0.7))
			pts.append(Vector3(x, lerpf(skin - 1.4, high, smoothstep(0.0, 0.2, u)), z))
		d.call("_thorn", parts[0], parts[1], parts[2], pts, w[3])
	# And down the ruined end, hugging the gable.
	for k in range(4):
		var pts := []
		for i in range(10):
			var u := i / 9.0
			var x := -3.9 + 0.5 * k + 0.5 * sin(u * 5.0 + k * 2.0)
			pts.append(Vector3(x, 0.3 + (3.5 - 0.4 * k) * sin(PI * 0.62 * u), -1.4 + 2.5 * u))
		d.call("_thorn", parts[0], parts[1], parts[2], pts, rng.randf_range(0.06, 0.12))
	var out := Vector3(0.5, 0.8, 0.75)
	d.bower.great_bloom(parts, mouth + Vector3(-0.1, 0.6, 0.5), out, 0.92)
	for w: Array in [[2.1, 0.45, 0.75, 0.4], [3.6, 0.35, 0.3, 0.27], [-2.3, 1.0, 0.9, 0.34]]:
		var way := Vector3(rng.randf_range(0.0, 0.9), 0.8, rng.randf_range(0.1, 0.9))
		var at := mouth + Vector3(w[0], float(w[1]) - float(w[2]) * 0.95, w[2])
		d.bower.great_bloom(parts, at, way, w[3])
	d.sources.append(["bloom", xf * (mouth + Vector3(0, 1.1, 0.5))])
	d.call("_save_thorn", holder, parts, "Briar_almonry", xf.origin)


# --- the yard wall ------------------------------------------------------------------------


## It falls away to the west. The dead sit along its foot, out of the wind.
func _almonry_yard_wall(holder: Node, place: Dictionary) -> void:
	var q: Array = place["yard"]
	var mid := Vector2(float(q[0]) + float(q[2]), float(q[1]) + float(q[3])) * 0.5
	begin(mid.x, mid.y)
	var a := alms_at(q[2], q[3])
	var c := alms_at(q[0], q[1])
	var way := (c - a).normalized()
	var half := a.distance_to(c) * 0.5
	var t := Transform3D(Basis(Vector3.UP, -way.angle()), Vector3(0, 0, 0))
	var top := func(x: float) -> float:
		var u := (x + half) / (2.0 * half)
		var bite := 0.75 * exp(-pow((u - 0.42) * 9.0, 2.0))
		return lerpf(1.35, 2.45, smoothstep(0.0, 0.5, u)) - bite + 0.1 * sin(x * 7.0)
	_almonry_wall(t, half, top, [])
	alms_sitters(place["wall_dead"])
	for k in range(9):
		var p := Vector2(rng.randf_range(-half, half), 1.25 + rng.randf() * 0.5)
		var at := t * Vector3(p.x, 0, p.y)
		alms_bowl(on_ground(at.x, at.z, 0.04), 1.3 if k % 3 == 0 else 0.0)
		if k % 3 == 0:
			alms_staff(Vector2(at.x, at.z), rng.randf() * TAU, k == 3)
	# Crutches stood against the stones by those who would not need them.
	for x: float in [-1.35, -1.1, 3.4, 3.6]:
		var foot := t * Vector3(x, 0, 0.55)
		var head := t * Vector3(x + 0.15, 1.45, 0.06)
		KIT.beam(st, on_ground(foot.x, foot.z), head, 0.06, vary(ALMS_DEAL, 0.2))
	# One lit stub where somebody still comes.
	var at := t * Vector3(-0.55, 0, 0.65)
	for s: float in [0.0, 0.2, 0.33]:
		_almonry_candle(on_ground(at.x + s, at.z + 0.1 * sin(s * 20.0)), 0.12 + s * 0.3)
	source("grave_candles", on_ground(at.x + 0.15, at.z, 0.35))
	var size := Vector3(half * 2.0, 2.0, 1.2)
	finish(holder, "AlmsYardWall", slab(size), t * Transform3D(Basis(), Vector3(0, 1.0, 0.2)))


# --- the gate, from inside --------------------------------------------------------------


## The barred leaves the stone opens round: two doors of oak with one great bar across,
## and what was dragged against them from this side too.
func _almonry_gate(holder: Node, pos: Array) -> void:
	begin(pos[0], float(pos[1]) + 1.5)
	for s: float in [-1.0, 1.0]:
		for k in range(6):
			var x := s * (0.17 + k * 0.29)
			var tall := 2.95 - 0.05 * k * k + rng.randf_range(-0.12, 0.05)
			box(
				Transform3D(), Vector3(x, tall * 0.5, 0), Vector3(0.27, tall, 0.12), vary(OAK, 0.25)
			)
		for y: float in [0.5, 2.0]:
			for z: float in [-0.09, 0.09]:
				box(Transform3D(), Vector3(s * 0.95, y, z), Vector3(1.6, 0.13, 0.05), IRON * 1.9)
		# The jambs it hangs on, the east one robbed of its head.
		for k in range(5 if s < 0.0 else 4):
			var size := Vector3(0.62 if k % 2 else 0.46, 0.46, 0.7)
			box(
				Transform3D(),
				Vector3(s * 2.1, 0.2 + k * 0.48, 0),
				size,
				vary(ALMONRY_DRESSED, 0.12)
			)
	# The ring of its arch still springs from the west jamb.
	for k in range(4):
		var ang := PI - 0.15 - k * 0.24
		var at := Vector3(cos(ang) * 2.02, 2.15 + sin(ang) * 1.45, 0)
		var turn := Transform3D(Basis(Vector3.BACK, ang), at)
		box(turn, Vector3.ZERO, Vector3(0.46, 0.43, 0.66), vary(ALMONRY_DRESSED, 0.14))
	# The porter's lantern on its iron.
	KIT.beam(st, Vector3(-2.1, 2.1, 0.3), Vector3(-2.1, 2.2, 1.0), 0.06, IRON * 1.6)
	lantern(Vector3(-2.1, 2.15, 0.95), "gate_lantern")
	for q: Array in [[-2.2, 1.18, 2.2, 1.12, -0.22], [-1.9, 1.2, 1.9, 1.16, 0.22]]:
		KIT.beam(
			st, Vector3(q[0], q[1], q[4]), Vector3(q[2], q[3], q[4]), 0.22, vary(ALMS_DEAL, 0.1)
		)
	for s: float in [-1.0, 1.0]:
		KIT.beam(st, on_ground(s * 0.9, -1.15), Vector3(s * 0.7, 1.6, -0.1), 0.17, OAK)
	# The ones who got this far.
	alms_sitters([[162.6, 15.1, 20, 0.2, 1], [157.35, 15.2, -14, -0.2, 0]])
	alms_bundle(Vector2(2.9, -0.9), ALMS_WOOL[2])
	alms_staff(Vector2(2.2, -1.0), 0.5, true)
	var size := Vector3(4.8, 2.2, 1.0)
	finish(holder, "AlmsGateInside", slab(size), Transform3D(Basis(), Vector3(0, 1.1, 0)))
