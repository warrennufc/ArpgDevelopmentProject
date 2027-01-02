extends "res://tools/world/levels/lair_gate.gd"
## The wreckers' landing and the shelf way after it (World & Levels tool, not shipped): the
## slip where Ballywrack breaks up what the sea brings in, with a ship's fore half on the
## ways, what they have sorted under a sail, and past it the whale the same gale drove
## ashore. Called by dress_lair.gd. References: the breakers' beaches of the last wooden
## ships (a hull shored upright, planks off from the break forward, frames left standing);
## minke whales stranded on the west coast of Ireland (rolled belly up, the pleated throat
## blown tight, a white band on the flipper). Original work.

## The ship on the slip, had she been whole: length, beam, depth to the rail.
const SLIP_SHIP := Vector3(17.6, 4.4, 2.35)
## Where the breakers have got to: nothing of her is left aft of this.
const SLIP_CUT := -0.02
const SLIP_DECK := -0.42
## Oak freshly stripped of its planks, not yet wet black.
const SLIP_RIB := Color(0.35, 0.285, 0.2, 0.0)
const SLIP_BOARD := Color(0.37, 0.3, 0.205, 0.0)

## The rollers left by the slip: [x, z, turn, half length], from the drag's own place.
const SLIP_ROLLERS := [[2.35, -6.05, 0.5, 0.95], [2.1, -6.7, 0.9, 0.8], [5.1, -7.0, -0.35, 0.75]]

const WHALE_LONG := 10.6
const MINKE_BACK := Color(0.085, 0.094, 0.105, 0.0)
const WHALE_BELLY := Color(0.42, 0.405, 0.36, 0.0)
const WHALE_MEAT := Color(0.075, 0.045, 0.038, 0.0)
const WHALE_FAT := Color(0.33, 0.285, 0.215, 0.0)
## How thick she is from snout to tail stock: [share of her length, radius].
const WHALE_GIRTH := [
	[0.0, 0.12],
	[0.02, 0.33],
	[0.1, 0.64],
	[0.2, 0.86],
	[0.32, 1.08],
	[0.44, 1.14],
	[0.57, 1.02],
	[0.7, 0.82],
	[0.82, 0.6],
	[0.92, 0.43],
	[1.0, 0.33]
]

# --- the slip -----------------------------------------------------------------


func _slip_lie() -> Transform3D:
	# Down a little by the head, and listing toward the landing, so her inside shows.
	var turn := Basis(Vector3.RIGHT, 0.13) * Basis(Vector3.BACK, 0.03)
	return Transform3D(turn, Vector3(-4.3, 2.6, 0.0))


## Half her beam inside the skin, `x` metres from where midships was.
func _slip_half(x: float) -> float:
	return absf(_skin_pt(SLIP_SHIP, clampf(x * 2.0 / SLIP_SHIP.x, -0.97, 0.97), 1.0, 1.0, 0.94).z)


## Local +x runs along her toward her bow, +z down the slip to the landing.
func _l_slip_hull(_size: float) -> void:
	_slip_ways()
	var lie := _slip_lie()
	timber = Color(1.75, 1.65, 1.5, 1.0)
	bottom = PAYED.lerp(GREY_OAK, 0.38)
	var gone := func(side: float, th: float, e: float) -> bool:
		# They strip her from the break forward, the rail first.
		var row := roundf(th * 24.0)
		if side > 0.0:
			return e < 0.13 + 0.33 * th * th + 0.07 * dice(row, 3.0)
		return e < 0.03 + 0.2 * th * th + 0.1 * dice(row, 8.0)
	_planking(lie, SLIP_SHIP, SLIP_CUT, 1.0, gone, MADDER)
	_slip_frames(lie)
	_backbone(lie, SLIP_SHIP, -0.2, 1.0)
	bottom = PAYED
	timber = Color.WHITE
	_slip_deck(lie)
	_slip_rails(lie)
	_slip_shores(lie)
	_slip_work(lie)


## How far down the slope the balk at `x` comes: to the edge of the landing's floor.
func _slip_toe(x: float) -> float:
	return maxf(3.2 + 0.62 * x, 2.1)


## Three greased balks from the foot of the cliff down to the landing, on sleepers, and
## the blocks her keel stands on.
func _slip_ways() -> void:
	for x: float in [-3.0, 0.4, 3.9]:
		var end := _slip_toe(x)
		var head := on_ground(x - 0.1, -3.8, 0.9)
		var toe := on_ground(x + 0.08, end, 0.1)
		var mid := Vector3(x, 0.02, 0.0)
		var size := Vector2(0.44, 0.4)
		var tone := WET_OAK.lerp(GREY_OAK, 0.5 + 0.3 * dice(x, 1.0)) * 1.25
		sweep([head, mid, toe], Vector3.RIGHT, size, size, tone)
		for s: float in [-0.7, 0.7]:
			# A crib under the keel each side of the balk.
			for row in range(2):
				var at := on_ground(x + s, 0.0, 0.0 + 0.16 * row)
				var way := Vector3(0.1 * s, 0, 0.75) if row else Vector3(0.45, 0, 0.1 * s)
				var block := Vector2(0.24, 0.18)
				sweep([at - way, at + way], Vector3.UP.cross(way), block, block, GREY_OAK)
	# Cribs of sawn balk built up under the turn of her bilge.
	for x: float in [-1.5, 2.1]:
		for row in range(5):
			for s: float in [-1.0, 1.0]:
				var at := on_ground(x, 1.55, 0.12 + 0.235 * row)
				var long := 0.62 + 0.14 * dice(x, row, s)
				var way := Vector3(long, 0, 0.0) if row % 2 else Vector3(0.0, 0, long)
				at += Vector3(0, 0, 0.4 * s) if row % 2 else Vector3(0.4 * s, 0, 0)
				var tone := SLIP_RIB * lerpf(0.55, 0.95, dice(x, row, s + 4.0))
				var block := Vector2(0.24, 0.23)
				sweep([at - way, at + way], Vector3.UP.cross(way), block, block, tone)
	for k in range(7):
		var z := -2.9 + 0.95 * k
		var left := -4.1 + maxf(z - 1.6, 0.0) * 1.3
		var a := on_ground(left - 0.3 * dice(k, 4.0), z, 0.03)
		var c := on_ground(5.0 + 0.5 * dice(k, 6.0), z + 0.15, 0.03)
		if k % 2 == 0:
			round_wood([a, a.lerp(c, 0.5), c], [0.13, 0.15, 0.12], DRIFTWOOD * 0.62, 7)


## Her grown frames. Where the boards are off they stand clear and pale.
func _slip_frames(lie: Transform3D) -> void:
	var count := 15
	for j in range(count):
		var e := lerpf(SLIP_CUT + 0.01, 0.93, float(j) / (count - 1))
		for side: float in [-1.0, 1.0]:
			var luck := dice(j, side, 41.0)
			# One or two are already sawn off short for their knees.
			var top := 0.62 if j in [1, 4] and side > 0.0 else 1.0
			var pts := []
			for k in range(10):
				pts.append(lie * _skin_pt(SLIP_SHIP, e, top * k / 9.0, side, 0.93))
			if top == 1.0:
				var rise := 0.28 + 0.4 * luck
				pts.append(pts[9] + lie.basis * Vector3(0, rise, side * 0.04))
			var tone := SLIP_RIB * lerpf(0.72, 1.12, luck)
			sweep(pts, lie.basis * Vector3.RIGHT, Vector2(0.22, 0.22), Vector2(0.16, 0.14), tone)
	# Stringer and beams that still tie the two sides.
	for side: float in [-1.0, 1.0]:
		var run := range(8).map(
			func(k: int) -> Vector3:
				return lie * _skin_pt(SLIP_SHIP, lerpf(SLIP_CUT, 0.9, k / 7.0), 0.7, side, 0.84)
		)
		var size := Vector2(0.13, 0.2)
		sweep(run, lie.basis * Vector3.BACK, size, size, WET_OAK * 2.0)
	for x: float in [0.5, 1.8, 3.1, 4.4]:
		var half := _slip_half(x)
		var ends := [lie * Vector3(x, SLIP_DECK, -half), lie * Vector3(x, SLIP_DECK, half)]
		sweep(
			[ends[0], (ends[0] + ends[1]) * 0.5 + Vector3(0, 0.08, 0), ends[1]],
			lie.basis * Vector3.RIGHT,
			Vector2(0.2, 0.2),
			Vector2(0.2, 0.2),
			SLIP_RIB * 0.85
		)


## What is left of her foredeck, lifted board by board from aft.
func _slip_deck(lie: Transform3D) -> void:
	var wide := 0.27
	for k in range(-8, 9):
		var z := k * wide
		var end := 8.3
		while end > 3.6 and _slip_half(end) - 0.08 < absf(z):
			end -= 0.2
		var from := 3.5 + 1.5 * dice(k, 17.0)
		if end - from < 0.5:
			continue
		var tone := DECKING * lerpf(1.15, 1.6, dice(k, 2.0))
		var a := lie * Vector3(from, SLIP_DECK + 0.13, z)
		var c := lie * Vector3(end, SLIP_DECK + 0.13 + 0.03 * (end - from), z)
		sweep([a, c], lie.basis * Vector3.BACK, Vector2(0.25, 0.06), Vector2(0.25, 0.06), tone)
	# The hatch, black, and the stump of her foremast.
	var hatch := lie * Transform3D(Basis(), Vector3(5.3, SLIP_DECK + 0.2, 0.1))
	KIT.box(st, hatch, Vector3.ZERO, Vector3(0.95, 0.1, 0.95), DARK)
	for s: float in [-1.0, 1.0]:
		KIT.box(st, hatch, Vector3(0, 0.06, 0.5 * s), Vector3(1.15, 0.2, 0.12), SLIP_RIB)
		KIT.box(st, hatch, Vector3(0.52 * s, 0.06, 0), Vector3(0.12, 0.2, 1.1), SLIP_RIB)
	var foot := lie * Vector3(6.7, SLIP_DECK, 0.0)
	var top := lie * Vector3(6.75, 0.95, 0.0)
	round_wood([foot, top], [0.19, 0.18], GREY_OAK * 0.95, 11)
	_snapped(top, lie.basis * Vector3.UP, 0.18, 0.5)


## Rail and wale of the part that is still whole, a worn red band between them.
func _slip_rails(lie: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		for q: Array in [[1.0, 1.02, 0.46, 0.17, 1.0], [0.72, 1.05, 0.38, 0.13, 0.0]]:
			var run := range(10).map(
				func(k: int) -> Vector3:
					var e := lerpf(q[2], 0.985, k / 9.0)
					return lie * _skin_pt(SLIP_SHIP, e, q[0], side, q[1])
			)
			var size := Vector2(0.2, q[3])
			var tone := MADDER.lerp(GREY_OAK, 0.5) * 0.9 if q[4] > 0.5 else PAYED * 1.9
			sweep(run, lie.basis * Vector3.UP, size, size, tone)


## Legs set against her side all the way along, wedged at the foot.
func _slip_shores(lie: Transform3D) -> void:
	for q: Array in [[0.16, 1.9, 0.86], [0.52, 2.2, 0.9], [0.79, 2.1, 0.92]]:
		var head := lie * _skin_pt(SLIP_SHIP, q[0], q[2], 1.0, 1.07)
		var foot := on_ground(head.x + 0.35 * sin(float(q[0]) * 9.0), head.z + q[1], 0.0)
		round_wood([foot, foot.lerp(head, 0.5), head], [0.12, 0.125, 0.1], DRIFTWOOD * 0.95, 8)
		var chock := Vector2(0.3, 0.16)
		var half := Vector3(0.45, 0, 0.05)
		sweep([foot - half, foot + half], Vector3.BACK, chock, chock, WET_OAK * 1.8)
	for e: float in [0.1, 0.45, 0.75]:
		var head := lie * _skin_pt(SLIP_SHIP, e, 0.9, -1.0, 1.06)
		round_wood([on_ground(head.x, head.z - 1.5), head], [0.11, 0.1], DRIFTWOOD * 0.7, 7)


## The day's work, dropped: staging along the stripped side with the saw in the cut, a
## ladder to the deck, the boards off her stacked against the frames.
func _slip_work(lie: Transform3D) -> void:
	# The pit saw, its blade half through the planks it was parting.
	var cut := lie * _skin_pt(SLIP_SHIP, 0.4, 0.66, 1.0, 1.0)
	var blade := [cut + Vector3(0.1, -0.75, 0.5), cut + Vector3(-0.1, 0.95, 0.1)]
	sweep(
		blade, Vector3.BACK, Vector2(0.13, 0.03), Vector2(0.26, 0.03), Color(0.3, 0.31, 0.31, 0.0)
	)
	for p: Vector3 in blade:
		round_wood([p - Vector3(0.24, 0, 0), p + Vector3(0.24, 0, 0)], [0.035, 0.035], TORN, 6)
	# Staging: two trestles and three boards.
	var deck_y := 0.72
	for x: float in [-1.6, 0.9]:
		for s: float in [-1.0, 1.0]:
			var foot := on_ground(x + 0.16 * s, 2.55 + 0.42 * s)
			round_wood([foot, Vector3(x, deck_y, 2.55 + 0.16 * s)], [0.06, 0.055], GREY_OAK, 7)
		var bar := Vector3(0, 0, 0.5)
		var at := Vector3(x, deck_y, 2.55)
		sweep(
			[at - bar, at + bar], Vector3.RIGHT, Vector2(0.14, 0.12), Vector2(0.14, 0.12), SLIP_RIB
		)
	for k in range(3):
		var z := 2.3 + 0.27 * k
		var a := Vector3(-2.3 - 0.4 * dice(k, 1.0), deck_y + 0.09, z)
		var c := Vector3(1.5 + 0.5 * dice(k, 2.0), deck_y + 0.09, z + 0.04)
		plank(a, c, 0.25, SLIP_BOARD * lerpf(0.75, 1.05, dice(k, 3.0)))
	# The ladder.
	var top := lie * _skin_pt(SLIP_SHIP, 0.66, 1.0, 1.0, 1.06) + Vector3(0, 0.55, -0.12)
	var foot := on_ground(top.x + 0.5, top.z + 1.35, 0.0)
	var side := Vector3(0.24, 0, 0.02)
	for s: float in [-1.0, 1.0]:
		round_wood([foot + side * s, top + side * s * 0.85], [0.05, 0.045], SLIP_BOARD, 6)
	for k in range(9):
		var at := foot.lerp(top, (k + 0.6) / 9.6)
		round_wood([at - side, at + side], [0.032, 0.032], SLIP_BOARD * 1.05, 5)
	# Strakes off her, leant up against the frames and slid down in a fan.
	for k in range(7):
		var x := -3.7 + 0.33 * k + 0.2 * dice(k, 7.0)
		var low := on_ground(x - 0.5 - 0.1 * k, 2.15 + 0.35 * dice(k, 8.0), 0.03)
		var high := lie * Vector3(x + 4.5, -0.25 + 0.5 * dice(k, 9.0), 2.15)
		var sag := low.lerp(high, 0.5) + Vector3(0, -0.07, 0.1)
		var size := Vector2(0.27, 0.06)
		var tone := SLIP_BOARD * lerpf(0.55, 1.05, dice(k, 10.0))
		if k == 3:
			tone = tone.lerp(MADDER, 0.6)
		sweep([low, sag, high], Vector3.RIGHT, size, size, tone)
	# Chips and sawdust round the work.
	for k in range(150):
		var x := rng.randfn(-0.4, 1.5)
		var z := 2.9 + absf(rng.randfn(0.0, 0.7))
		var chip := Vector3(0.09, 0.02, 0.06) * rng.randf_range(0.6, 1.7)
		SHORE.stone(st, on_ground(x, z, 0.03), chip, TORN * rng.randf_range(0.6, 0.95), rng, 1)
	_coil(4.9, 3.6, 0.42)
	# A fall from the derrick's head to the heel of her keel: that end is lifted next.
	var heel := lie * _skin_pt(SLIP_SHIP, -0.17, 0.0, 1.0, 1.0)
	var top_of_derrick := Vector3(60.8, float(b.h_at(60.6, 61.6)) + 4.85, -61.3)
	var head := xf.affine_inverse() * top_of_derrick
	var block := heel.lerp(head, 0.3)
	_line(head, block, 0.04, 0.06)
	_block(block)
	for s: float in [-0.14, 0.14]:
		_line(block, heel + Vector3(s, 0.1, 0), 0.0, 0.055)
	for k in range(4):
		var turn := heel + Vector3(-0.15 + 0.08 * k, 0.02, 0)
		var loop := []
		var thick := []
		for j in range(9):
			var a := TAU * j / 8.0
			loop.append(turn + Vector3(0, cos(a) * 0.24, sin(a) * 0.2))
			thick.append(0.035)
		SHORE.tube(st, loop, thick, ROPE, 5)


func _solids_slip_hull(node: Node3D) -> void:
	var side := BoxShape3D.new()
	side.size = Vector3(9.4, 3.4, 3.6)
	_solid(node, side, Transform3D(Basis(), Vector3(0.2, 1.5, 0.0)))
	for x: float in [-3.0, 0.4, 3.9]:
		var end := _slip_toe(x)
		var balk := BoxShape3D.new()
		balk.size = Vector3(0.5, 1.0, maxf(end - 1.5, 0.4))
		_solid(node, balk, Transform3D(Basis(), on_ground(x, (end + 1.5) * 0.5, 0.2)))


# --- what they have sorted ----------------------------------------------------


## Chests, casks and crates in one stack, a striped sail hauled over the best of it.
func _l_slip_plunder(_size: float) -> void:
	var boxes := [
		[-0.95, -0.25, 1.05, 0.85, 0.95, 0.08],
		[0.2, -0.3, 1.1, 1.05, 1.0, -0.06],
		[-0.35, -0.3, 0.95, 0.62, 0.8, 0.2],
	]
	crate(on_ground(-0.95, -0.25), Vector3(1.05, 0.85, 0.95), 0.08)
	crate(on_ground(0.2, -0.3), Vector3(1.1, 1.05, 1.0), -0.06)
	crate(on_ground(-0.3, -0.3, 0.98), Vector3(0.95, 0.62, 0.8), 0.2)
	crate(on_ground(1.35, 0.35), Vector3(0.8, 0.6, 0.7), 0.35)
	cask(on_ground(1.25, -0.6))
	cask(on_ground(1.95, -0.15))
	cask(on_ground(2.1, 1.0), true, 0.5)
	_chest(on_ground(2.35, -0.95), -0.25)
	_bell_at(on_ground(1.35, 1.75, 0.1), 0.62)
	for k in range(3):
		_sack(on_ground(2.45, 0.55 - 0.5 * k), 0.3 + 0.5 * k, SACKING * 1.1)
	var top := func(x: float, z: float) -> float:
		# The cloth is stiff with salt: it stands off the boxes and comes down in a slope.
		var h := 0.0
		for q: Array in boxes:
			var high: float = q[3] + (0.98 if q[3] < 0.7 else 0.0)
			var off := Vector2(
				maxf(absf(x - float(q[0])) - q[2] * 0.5, 0.0),
				maxf(absf(z - float(q[1])) - q[4] * 0.5, 0.0)
			)
			h = maxf(h, high - 1.7 * off.length() - 0.5 * off.length_squared())
		var fold := 0.5 + 0.5 * sin(x * 5.2 + 1.4 * z)
		return ground(x, z) + h + 0.16 * fold * smoothstep(1.6, 0.5, h)
	var noise: FastNoiseLite = b.noise2
	var sheet: RefCounted = DRAPE.new(
		44,
		34,
		Vector2(5.0, 3.9),
		func(u: float, v: float) -> Vector3:
			var x := lerpf(-3.1, 1.15, u)
			var z := lerpf(-1.5, 1.95, v)
			var wave := 0.08 * noise.get_noise_2d(u * 50.0, v * 50.0)
			return Vector3(x, 2.0 + wave, z)
	)
	sheet.ground = top
	sheet.lift = 0.05
	sheet.settle(130)
	sheet.draw(st, _slip_bark)
	# A stone on the hem.
	for q: Vector2 in [Vector2(-2.7, 1.3), Vector2(-2.8, -0.5), Vector2(-1.1, 1.65)]:
		var big := Vector3(0.26, 0.19, 0.22)
		SHORE.stone(st, on_ground(q.x, q.y, 0.14), big, BOULDER * 1.3, rng, 3)


## A working sail, steeped in oak bark against the rot, with two newer cloths let into it.
func _slip_bark(u: float, v: float, _p: Vector3, crest: float) -> Color:
	var noise: FastNoiseLite = b.noise2
	var worn := 0.5 + 0.5 * noise.get_noise_2d(u * 40.0, v * 34.0)
	var c := Color(0.27, 0.165, 0.09, 0.0).lerp(Color(0.38, 0.28, 0.17, 0.0), worn * 0.7)
	if (u > 0.3 and u < 0.48 and v > 0.5 and v < 0.78) or (u > 0.72 and u < 0.84 and v < 0.35):
		c = SAILCLOTH * 0.95
	c *= 1.0 - 0.3 * smoothstep(0.07, 0.0, absf(fposmod(u * 5.0, 1.0) - 0.5))
	return c * clampf(0.9 + crest * 5.5, 0.4, 1.35)


func _solids_slip_plunder(node: Node3D) -> void:
	var heap := BoxShape3D.new()
	heap.size = Vector3(4.2, 1.5, 2.4)
	_solid(node, heap, Transform3D(Basis(), on_ground(0.0, 0.1, 0.7)))


# --- the whale on the shelf way -----------------------------------------------


func _minke_girth(t: float) -> float:
	for k in range(WHALE_GIRTH.size() - 1):
		if t <= WHALE_GIRTH[k + 1][0]:
			var from: Array = WHALE_GIRTH[k]
			var to: Array = WHALE_GIRTH[k + 1]
			var u: float = (t - from[0]) / (to[0] - from[0])
			return lerpf(from[1], to[1], u if k == 0 else lerpf(u, smoothstep(0.0, 1.0, u), 0.3))
	return WHALE_GIRTH[-1][1]


func _whale_axis(t: float) -> Vector3:
	var x := (t - 0.5) * WHALE_LONG
	var z := 0.55 * sin(t * PI) - 0.15 + 1.1 * pow(maxf(t - 0.6, 0.0) / 0.4, 2.0)
	return on_ground(x, z, _minke_girth(t) * 0.6)


## A point of her, `a` round from the middle of her belly (which she shows to the way),
## `share` of the way out from her spine to her skin.
func _whale_pt(t: float, a: float, share := 1.0) -> Vector3:
	var r := _minke_girth(t) * share
	var throat := smoothstep(0.03, 0.18, t) * (1.0 - smoothstep(0.34, 0.5, t))
	var near := clampf(cos(a * 0.9), 0.0, 1.0) if absf(a) < 1.7 else 0.0
	r *= 1.0 + 0.2 * throat * near
	var belly := Vector3(0, -0.16, 0.987)
	var flank := Vector3(0, 0.987, 0.16)
	var p := _whale_axis(t) + (belly * cos(a) + flank * sin(a)) * r
	p.y = maxf(p.y, ground(p.x, p.z) - 0.05)
	return p


## How deep in a pleat of her throat, 0 to 1.
func _whale_pleat(t: float, a: float) -> float:
	var on := smoothstep(0.035, 0.07, t) * (1.0 - smoothstep(0.5, 0.58, t + 0.05 * cos(a * 7.0)))
	on *= 1.0 - smoothstep(1.15, 1.3, absf(a))
	return on * pow(absf(cos(a * 9.0)), 5.0)


## Where something with jaws has been at her: below 0 inside the wound.
func _whale_bite(t: float, a: float) -> float:
	var noise: FastNoiseLite = b.noise2
	var rag := 0.55 * noise.get_noise_2d(t * 105.0 + 9.0, a * 13.0)
	rag += 0.13 * noise.get_noise_2d(t * 210.0, a * 24.0)
	var hole := Vector2((t - 0.66) / 0.115, (a - 0.9 + 1.5 * (t - 0.66)) / 0.95).length() + rag
	# Where it ripped on: forward along her flank, and down toward the ground.
	var flank := Vector2((t - 0.53) / 0.085, (a - 1.12 - 1.2 * (t - 0.53)) / 0.17).length()
	var down := Vector2((t - 0.715 - 0.03 * a) / 0.021, (a + 0.05) / 0.55).length()
	return minf(hole, minf(flank, down) + 0.6 * rag) - 1.0


func _whale_tone(t: float, a: float) -> Color:
	var noise: FastNoiseLite = b.noise2
	var n := noise.get_noise_2d(t * 60.0, a * 9.0)
	var side := smoothstep(1.2, 1.5, absf(a) + 0.3 * n + 0.25 * maxf(0.12 - t, 0.0))
	var tone := WHALE_BELLY * (1.0 + 0.16 * noise.get_noise_2d(t * 130.0, a * 22.0))
	# Stained where the weather has got under her skin.
	var stain := smoothstep(0.05, 0.45, noise.get_noise_2d(t * 34.0 + 50.0, a * 6.0))
	tone = tone.lerp(Color(0.235, 0.205, 0.165, 0.0), 0.6 * stain)
	tone = tone.lerp(MINKE_BACK * (1.0 + 0.5 * n), side)
	tone = tone.lerp(Color(0.07, 0.066, 0.064, 0.0), 0.85 * _whale_pleat(t, a))
	# The line of her shut jaw.
	if t < 0.235:
		tone *= 1.0 - 0.8 * smoothstep(0.13, 0.05, absf(absf(a) - 1.28 - 0.5 * t))
	tone.a = SHORE.WORN
	return tone


func _l_shelf_whale(_size: float) -> void:
	var rows := 96
	var round_her := 108
	var skin := []
	for i in range(rows + 1):
		# Cut finer where the wound is than along the rest of her.
		var u := float(i) / rows
		var t := u * 1.1
		if u > 0.85:
			t = lerpf(0.79, 1.0, (u - 0.85) / 0.15)
		elif u > 0.4:
			t = lerpf(0.44, 0.79, (u - 0.4) / 0.45)
		var ring := []
		for k in range(round_her + 1):
			var at := Vector2(t, lerpf(-PI, PI, float(k) / round_her))
			ring.append([at, _whale_bite(at.x, at.y), _whale_knot(at)])
		skin.append(ring)
	for i in range(rows):
		for k in range(round_her):
			if absf(k + 0.5 - round_her * 0.5) > round_her * 0.4:
				continue  # she lies on that
			_whale_patch([skin[i][k], skin[i][k + 1], skin[i + 1][k + 1], skin[i + 1][k]])
	_whale_ribs()
	_whale_flaps()
	_whale_bed()
	_whale_limbs()
	_whale_moored()


## A corner of her skin: point, normal, colour.
func _whale_knot(at: Vector2) -> Array:
	var p := _whale_pt(at.x, at.y, 1.0 - 0.07 * _whale_pleat(at.x, at.y))
	var du := _whale_pt(minf(at.x + 0.008, 1.0), at.y) - _whale_pt(maxf(at.x - 0.008, 0.0), at.y)
	var dv := _whale_pt(at.x, at.y + 0.04) - _whale_pt(at.x, at.y - 0.04)
	var out := du.cross(dv).normalized()
	if out.dot(p - _whale_axis(at.x)) < 0.0:
		out = -out
	return [p, out, _whale_tone(at.x, at.y)]


## One small square of her: skin where she is whole, the hollow where she is bitten, and
## where the wound's edge crosses it, both, cut along that edge with the fat showing.
func _whale_patch(q: Array) -> void:
	var whole := []
	var hollow := []
	var edge := []
	for c in range(4):
		var here: Array = q[c]
		var next: Array = q[(c + 1) % 4]
		if here[1] >= 0.0:
			whole.append(here[2])
		else:
			hollow.append(here[0])
		if (here[1] >= 0.0) != (next[1] >= 0.0):
			var at: Vector2 = here[0].lerp(next[0], here[1] / (here[1] - next[1]))
			whole.append(_whale_knot(at))
			hollow.append(at)
			edge.append(at)
	_whale_fan(whole)
	if hollow.is_empty():
		return
	var tone := WHALE_MEAT * (0.8 + 0.4 * dice(q[0][0].x * 90.0, q[0][0].y * 17.0))
	_whale_fan(
		hollow.map(
			func(at: Vector2) -> Array: return [_whale_pt(at.x, at.y, 0.6), q[0][2][1], tone]
		)
	)
	if edge.size() == 2:
		_whale_lip(edge[0], edge[1], _whale_axis(q[0][0].x) + Vector3(0, 0.4, 0.4))


func _whale_fan(ring: Array) -> void:
	if ring.size() == 4:
		SHORE.face(st, ring)
		return
	for k in range(1, ring.size() - 1):
		SHORE.face(st, [ring[0], ring[k], ring[k + 1], ring[k + 1]])


## One stretch of the wound's edge: fat, then meat, going in.
func _whale_lip(a: Vector2, c: Vector2, heart: Vector3) -> void:
	for band: Array in [[1.0, 0.84, WHALE_FAT], [0.84, 0.58, WHALE_MEAT * 1.9]]:
		KIT.quad(
			st,
			_whale_pt(a.x, a.y, band[0]),
			_whale_pt(c.x, c.y, band[0]),
			_whale_pt(c.x, c.y, band[1]),
			_whale_pt(a.x, a.y, band[1]),
			band[2],
			heart - _whale_pt(a.x, a.y)
		)


## [place along her, where it starts and ends round her, lean, how deep it lies, paleness]
## The third and the fifth are snapped.
func _whale_ribs() -> void:
	for q: Array in [
		[0.578, -0.5, 2.0, 0.012, 0.86, 0.62],
		[0.604, -0.6, 2.0, 0.026, 0.9, 0.85],
		[0.645, -0.6, 1.05, 0.03, 0.87, 0.75],
		[0.675, -0.6, 2.0, 0.008, 0.84, 0.55],
		[0.7, -0.6, 0.8, -0.012, 0.92, 0.8],
		[0.728, -0.5, 1.9, 0.022, 0.84, 0.6],
		[0.642, 1.5, 2.0, -0.01, 0.86, 0.6]
	]:
		var pts := []
		var thick := []
		for j in range(10):
			var u := j / 9.0
			pts.append(_whale_pt(q[0] + q[3] * sin(u * PI), lerpf(q[1], q[2], u), q[4]))
			thick.append(lerpf(0.085, 0.06, u) * (1.0 + 0.12 * sin(j * 2.3 + q[0] * 90.0)))
		var tone: Color = BONE.lerp(Color(0.22, 0.15, 0.1, 0.0), 0.5) * q[5]
		tone.a = SHORE.WORN
		SHORE.tube(st, pts, thick, tone, 7)
		if q[2] < 1.0:
			# The broken end: two long splinters and a dark heart.
			var way: Vector3 = (pts[9] - pts[8]).normalized()
			for s: float in [-1.0, 1.0]:
				var tip: Vector3 = pts[9] + way * (0.24 + 0.1 * s) + Vector3(0.05 * s, 0, 0)
				SHORE.tube(st, [pts[9], tip], [0.045, 0.008], tone * 1.15, 5)
	# One broken length has dropped out on the shingle.
	var lost := [_whale_bank(1.15, 0.35), _whale_bank(1.5, 0.5), _whale_bank(1.95, 0.45)]
	lost = lost.map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0.06, 0))
	SHORE.tube(st, lost, [0.07, 0.065, 0.03], BONE * 0.6, 7)


## Hide and fat hanging off the edge of the wound, each strip its own width and length:
## from the upper edge in across the hole, from the lower one out and down.
func _whale_flaps() -> void:
	for q: Array in [
		[0.588, 1.0, 0.3, 0.55],
		[0.625, 1.0, 0.5, 0.95],
		[0.69, 1.0, 0.36, 0.6],
		[0.735, 1.0, 0.22, 0.42],
		[0.6, -1.0, 0.34, 0.5],
		[0.66, -1.0, 0.5, 0.62],
		[0.7, -1.0, 0.26, 0.4]
	]:
		var t: float = q[0]
		var a := 0.9
		while _whale_bite(t, a) < 0.02 and absf(a) < 2.2:
			a += 0.03 * float(q[1])
		var root := _whale_pt(t, a + 0.05 * float(q[1]), 1.01)
		var rows := []
		for j in range(6):
			var u := j / 5.0
			var drop := float(q[3]) * u
			var p := root + Vector3(0.14 * u * sin(t * 97.0), -drop, 0.0)
			# It hangs clear of her, and curls at the end.
			p.z += (0.16 if q[1] > 0.0 else 0.22) * sin(u * 2.4) + 0.05 * u
			p.y = maxf(p.y, _whale_bank(p.x, 0.5).y + 0.03)
			var wide := float(q[2]) * (1.0 - 0.75 * u * u) * (0.85 + 0.3 * dice(j, t))
			var half := Vector3(wide * 0.5, 0.05 * sin(j * 1.7 + t * 40.0), 0.0)
			var tone := WHALE_FAT * (0.8 if q[1] > 0.0 else 1.05)
			tone = tone.lerp(WHALE_MEAT, 0.1 + 0.45 * u)
			tone.a = SHORE.WORN
			rows.append([p - half, p + half, tone])
		for j in range(5):
			var r: Array = rows[j]
			var n: Array = rows[j + 1]
			var out := Vector3(0, 0.45, 0.9)
			for turn: float in [1.0, -1.0]:
				SHORE.face(
					st,
					[
						[r[0], (out - Vector3(0.4, 0, 0)).normalized() * turn, r[2]],
						[r[1], (out + Vector3(0.4, 0, 0)).normalized() * turn, r[2]],
						[n[1], (out + Vector3(0.4, 0, 0)).normalized() * turn, n[2]],
						[n[0], (out - Vector3(0.4, 0, 0)).normalized() * turn, n[2]]
					]
				)


## The bank the tides have thrown up against her belly: `v` 0 under her, 1 out on the rock.
func _whale_bank(x: float, v: float) -> Vector3:
	var noise: FastNoiseLite = b.noise2
	var t := clampf(x / WHALE_LONG + 0.5, 0.02, 1.0)
	var girth := _minke_girth(t)
	var wide := 1.0 + 0.45 * noise.get_noise_2d(x * 15.0, 71.0)
	var z := _whale_axis(t).z + girth * 0.66 + v * (girth * 0.5 + 0.55) * wide
	var ends := smoothstep(5.9, 4.6, absf(x))
	var high := (0.3 + 0.28 * girth) * (1.0 + 0.7 * noise.get_noise_2d(x * 19.0, 30.0)) * ends
	var fall := 1.0 - smoothstep(0.25, 1.0, v)
	return on_ground(x, z, high * fall - 0.05 * v + 0.05 * noise.get_noise_2d(x * 60.0, v * 50.0))


func _whale_bed() -> void:
	var cols := 56
	var tones := [Color(0.25, 0.235, 0.205, 0.0), Color(0.17, 0.165, 0.15, 0.0)]
	var knot := func(i: int, j: int) -> Array:
		var x := lerpf(-5.8, 5.6, float(i) / cols)
		var v := j / 6.0
		var along := _whale_bank(x + 0.1, v) - _whale_bank(x - 0.1, v)
		var off := _whale_bank(x, v + 0.08) - _whale_bank(x, v - 0.08)
		var tone: Color = tones[0].lerp(tones[1], clampf(dice(i, j) * 0.5 + 0.5 * v, 0.0, 1.0))
		tone.a = SHORE.WORN
		return [_whale_bank(x, v), off.cross(along).normalized(), tone]
	for i in range(cols):
		for j in range(6):
			SHORE.face(
				st,
				[knot.call(i, j), knot.call(i + 1, j), knot.call(i + 1, j + 1), knot.call(i, j + 1)]
			)
	for k in range(170):
		var x := rng.randf_range(-5.5, 5.2)
		var at := _whale_bank(x, rng.randf_range(0.08, 1.15))
		var big := 0.06 + 0.17 * pow(rng.randf(), 2.5)
		var tone := BOULDER.lerp(Color(0.34, 0.31, 0.26, 0.0), rng.randf() * 0.8)
		SHORE.stone(st, at, Vector3(big * 1.3, big * 0.75, big), tone, rng, 2)
	# Wrack in the line where the last tide stopped, thick in some places, none in others.
	for k in range(130):
		var x := rng.randf_range(-5.2, 4.9)
		if b.noise2.get_noise_2d(x * 17.0, 12.0) < -0.12:
			continue
		var at := _whale_bank(x, clampf(rng.randfn(0.3, 0.16), 0.02, 0.9))
		var pts := []
		var way := rng.randfn(0.2, 0.5)
		for j in range(6):
			pts.append(at + Vector3(0, 0.05 + 0.03 * sin(j * 1.9 + k), 0))
			way += rng.randf_range(-0.35, 0.35)
			var next := at + Vector3(cos(way), 0, sin(way)) * 0.17
			var mid := _whale_axis(clampf(next.x / WHALE_LONG + 0.5, 0.02, 1.0)).z
			var girth := _minke_girth(clampf(next.x / WHALE_LONG + 0.5, 0.02, 1.0))
			next.y = _whale_bank(next.x, (next.z - mid - girth * 0.66) / (girth * 0.5 + 0.55)).y
			at = next
		var tone := KELP_DARK.lerp(KELP * 0.8, rng.randf())
		SHORE.strap(st, pts, rng.randf_range(0.12, 0.2), tone * 0.8, tone)


## Her upper flipper fallen across her throat with its white band, and her flukes, one
## lobe standing and fallen over at the tip.
func _whale_limbs() -> void:
	var dark := MINKE_BACK * 0.75
	# Her eye, just behind the corner of the jaw.
	var eye := _whale_pt(0.245, 1.55, 0.985)
	SHORE.stone(st, eye, Vector3(0.1, 0.07, 0.07), MINKE_BACK * 0.3, rng, 3)
	var lies := [[0.285, 1.5, 0.95], [0.315, 1.2, 1.07], [0.36, 0.75, 1.08], [0.4, 0.3, 1.06]]
	lies.append([0.435, -0.1, 1.05])
	var line := lies.map(func(q: Array) -> Vector3: return _whale_pt(q[0], q[1], q[2]))
	var wide := [
		Vector2(0.2, 0.14),
		Vector2(0.27, 0.1),
		Vector2(0.26, 0.08),
		Vector2(0.17, 0.06),
		Vector2(0.03, 0.03)
	]
	var white := WHALE_BELLY * 1.15
	_limb(line, wide, [dark, dark, white, dark, dark * 0.8], 14)
	var tail := _whale_axis(0.985)
	for s: float in [-1.0, 1.0]:
		var lobe := [
			Vector3(-0.35, 0.0, 0.0),
			Vector3(0.3, 0.42, -0.3),
			Vector3(0.62, 0.92, -0.72),
			Vector3(1.0, 1.12, -1.25),
			Vector3(1.3, 1.0, -1.65)
		]
		if s < 0.0:
			lobe = [
				Vector3(-0.35, 0.0, 0.0),
				Vector3(0.3, -0.05, 0.35),
				Vector3(0.62, -0.12, 0.85),
				Vector3(1.0, -0.14, 1.3),
				Vector3(1.3, -0.15, 1.6)
			]
		var at := lobe.map(
			func(q: Vector3) -> Vector3:
				var p := tail + q
				p.y = maxf(p.y, ground(p.x, p.z) + 0.07)
				return p
		)
		var broad := [
			Vector2(0.33, 0.3),
			Vector2(0.56, 0.17),
			Vector2(0.46, 0.07),
			Vector2(0.26, 0.05),
			Vector2(0.03, 0.02)
		]
		_limb(at, broad, [dark, dark, dark * 1.6, dark, dark * 0.8], 16)


## The wreckers got a rope on her before the tide could have her back, and a flensing
## spade or two into her.
func _whale_moored() -> void:
	var stock := _whale_axis(0.93)
	for k in range(4):
		var loop := []
		var thick := []
		for j in range(13):
			var a := TAU * j / 12.0
			loop.append(stock + Vector3(0.07 * k - 0.1, cos(a) * 0.45, sin(a) * 0.45))
			thick.append(0.035)
		SHORE.tube(st, loop, thick, ROPE, 5)
	var stake := on_ground(stock.x - 1.6, stock.z + 1.7)
	round_wood(
		[stake - Vector3(0, 0.3, 0), stake + Vector3(-0.2, 0.75, 0.1)],
		[0.1, 0.09],
		GREY_OAK * 1.1,
		8
	)
	_line(stock + Vector3(0, 0.15, 0.42), stake + Vector3(-0.1, 0.45, 0.05), 0.16, 0.06)
	for q: Array in [[0.5, 0.25, 0.35], [0.54, -0.35, -0.25]]:
		var bite := _whale_pt(q[0], q[1], 0.97)
		var top := bite + Vector3(q[2], 1.35, 0.75)
		round_wood([bite, top], [0.035, 0.04], DRIFTWOOD * 1.1, 7)
		var neck := bite.lerp(top, 0.16)
		sweep([bite, neck], Vector3.RIGHT, Vector2(0.2, 0.03), Vector2(0.09, 0.05), IRON * 3.5)
	# The rock she broke lies round her.
	for k in range(9):
		var big := rng.randf_range(0.18, 0.4)
		var at := _whale_bank(rng.randf_range(-5.2, 4.6), rng.randf_range(0.7, 1.1))
		SHORE.stone(st, at, Vector3(big * 1.2, big * 0.75, big), BOULDER * 1.1, rng, 3)


func _solids_shelf_whale(node: Node3D) -> void:
	var bulk := BoxShape3D.new()
	bulk.size = Vector3(8.6, 2.0, 2.1)
	_solid(node, bulk, Transform3D(Basis(), on_ground(-0.6, 0.35, 0.8)))


# --- the drag from the sea ----------------------------------------------------


## Where the hulls come up: two runs of bruised, scraped rock from the sea's edge to the foot
## of the slip, west of the fight, and the rollers left behind the saw horse. Local x is
## east, -z north.
func _l_slip_drag(_size: float) -> void:
	# Two rollers, and a third split, where the men kicked them out of the way.
	for q: Array in SLIP_ROLLERS:
		var mid := on_ground(q[0], q[1], 0.15)
		var half := Vector3(cos(q[2]), 0, -sin(q[2])) * float(q[3])
		var girth := [0.13, 0.165, 0.15, 0.16, 0.12]
		var pts := range(5).map(
			func(k: int) -> Vector3: return mid + half * (k / 2.0 - 1.0) * Vector3(1, 1, 1)
		)
		round_wood(pts, girth, DRIFTWOOD * lerpf(0.55, 0.8, dice(q[0], q[1])), 10)
	# Offcuts and chips trodden out from the saw.
	for k in range(60):
		var at := on_ground(rng.randfn(3.6, 1.0), rng.randfn(-6.5, 0.55), 0.03)
		var chip := Vector3(0.1, 0.02, 0.06) * rng.randf_range(0.6, 1.8)
		SHORE.stone(st, at, chip, TORN * rng.randf_range(0.55, 0.9), rng, 1)


## The scraped runs are a mesh of their own, with no shadow: as part of the prop they would
## get its contact shade, and turn a pale scar into a dark road.
func _slip_scars(node: Node3D) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	var way := Curve3D.new()
	for q: Array in [
		[Vector3(-3.4, 0, 8.6), Vector3(0.3, 0, -2.2)],
		[Vector3(-2.0, 0, 1.6), Vector3(0.7, 0, -2.2)],
		[Vector3(0.9, 0, -4.2), Vector3(1.0, 0, -1.4)],
		[Vector3(3.0, 0, -7.2), Vector3(0.9, 0, -0.8)]
	]:
		way.add_point(q[0], -q[1], q[1])
	var long := way.get_baked_length()
	var noise: FastNoiseLite = b.noise2
	for run: Array in [[-0.95, 0.34, 0.0], [0.0, 0.16, 40.0], [0.9, 0.3, 80.0]]:
		for groove in range(4):
			var steps := int(long / 0.3)
			var last := []
			for k in range(steps + 1):
				var at := way.sample_baked(long * k / steps)
				var ahead := way.sample_baked(minf(long * k / steps + 0.1, long))
				var back := way.sample_baked(maxf(long * k / steps - 0.1, 0.0))
				var side := (ahead - back).normalized().cross(Vector3.UP)
				var sway := 0.12 * noise.get_noise_2d(k * 4.0, run[2])
				var off: float = run[0] + run[1] * (groove - 1.5) * 0.7 + sway
				var bite := noise.get_noise_2d(k * 2.6 + run[2], groove * 31.0)
				var wide := 0.07 * smoothstep(-0.02, 0.3, bite) * (0.8 + 0.4 * dice(groove, run[2]))
				var p := at + side * off
				var edge := [
					on_ground(p.x - side.x * wide, p.z - side.z * wide, 0.045),
					on_ground(p.x + side.x * wide, p.z + side.z * wide, 0.045),
					wide
				]
				if not last.is_empty() and maxf(wide, last[2]) > 0.02:
					var tone := (
						Color(0.43, 0.42, 0.385, 0.0)
						* lerpf(0.82, 1.08, dice(groove, run[2] + 3.0))
					)
					tone.a = SHORE.WORN
					KIT.quad(st, last[0], last[1], edge[1], edge[0], tone, Vector3.UP)
				last = edge
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("clachan_mat"))
	var scars := MeshInstance3D.new()
	scars.mesh = b.save_res(mesh, "mesh_slip_scars")
	scars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.call("add", node, scars, "Scars")


func _solids_slip_drag(node: Node3D) -> void:
	_slip_scars(node)
	for q: Array in SLIP_ROLLERS:
		var log := BoxShape3D.new()
		log.size = Vector3(float(q[3]) * 2.0, 0.6, 0.36)
		_solid(node, log, Transform3D(Basis(Vector3.UP, q[2]), on_ground(q[0], q[1], 0.2)))
