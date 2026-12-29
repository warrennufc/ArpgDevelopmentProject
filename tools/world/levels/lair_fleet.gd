extends "res://tools/world/levels/strand_wreck.gd"
## The ships the Wrack Mother broke and what people have stripped from them (World &
## Levels tool, not shipped): the queen's ship with her back snapped over the road, the
## Muster's galleys drawn up keel-up, the hull she outgrew and the hoard beside it, and
## Ballywrack's wreckers' landing. Built of the Drowned Strand's timber (strand_timber.gd).
## References: the lair concept packs; Streedagh (three ships of 1588 on one strand);
## the wrecks' carvel upperworks over a lapped bottom. Original work.

## The queen's ship when she was whole: length, beam, depth to the rail.
const SHIP := Vector3(25.0, 7.0, 3.3)
const MAIN_DECK := 1.0
const LOW_DECK := -0.75
const CASTLE := 2.55
## Deck planks with the tar still in the seams.
const DECKING := Color(0.27, 0.235, 0.19, 0.0)
const CASTLE_FROM := 7.3


## A yard prop, and what of it is solid when one box would not do.
func prop(holder: Node, p: Array, i: int) -> void:
	super(holder, p, i)
	var solids := "_solids_" + String(p[0])
	if has_method(solids):
		call(solids, holder.get_node("P%02d_%s" % [i, p[0]]))


func lair_landmark(holder: Node, l: Dictionary) -> void:
	super(holder, l)
	var solids := "_solids_" + String(l["kind"])
	if has_method(solids):
		call(solids, holder.get_node("LM_" + String(l["id"])))


# --- the queen's ship ---------------------------------------------------------


func _stern_lie() -> Transform3D:
	var slew := Transform3D(Basis(Vector3.UP, deg_to_rad(22.0)), Vector3.ZERO)
	return slew * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0.4, 2.7, 0.0))


func _bow_lie() -> Transform3D:
	var low := on_ground(-6.5, 0.0, 1.45).y
	var heel := Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(-0.6, low, 0.0))
	return heel * Transform3D(Basis(Vector3.BACK, 0.07), Vector3.ZERO)


## Local +x runs from the sea to the cliff along her keel. The stern half lies against
## the cliff with its broken end open to the road; the bow half has gone down into the
## surf, stripped to her frames.
func _lm_broken_ship() -> void:
	var stern := _stern_lie()
	timber = Color(1.1, 1.08, 1.04, 1.0)
	var gone := func(side: float, th: float, e: float) -> bool:
		var lane := dice(roundf(th * 24.0), side, 3.0)
		return e < 0.17 + 0.13 * lane * lane or _rotted(SHIP, 0.03, side, th, e)
	_planking(stern, SHIP, 0.17, 1.0, gone, MADDER)
	_frames(stern, SHIP, 0.19, 0.95, 0.62, 0.1)
	_backbone(stern, SHIP, 0.17, 1.0)
	_topsides(stern)
	_decks(stern)
	_castle(stern)
	_fallen_mainmast(stern)
	_bow_half()
	_round_the_break()
	timber = Color.WHITE


## Half her beam inside the skin at `x` metres from midships.
func _half_beam(x: float, inset := 0.94) -> float:
	return absf(_skin_pt(SHIP, clampf(x * 2.0 / SHIP.x, -0.97, 0.97), 1.0, 1.0, inset).z)


## The carvel wall above her lapped bottom, between two heavy wales, red along the band
## between them, a gun still looking out of its port.
func _topsides(stern: Transform3D) -> void:
	var along := func(side: float, x: float, y: float, off: float) -> Vector3:
		var lean := 1.0 - 0.035 * y
		return stern * Vector3(x, y, side * (_half_beam(x, 1.0) * lean + off))
	for side: float in [-1.0, 1.0]:
		for row in range(11):
			var y := 0.1 + row * 0.235
			var from := 2.4 + 2.6 * dice(row, side, 7.0)
			if y > MAIN_DECK + 0.85:
				from = CASTLE_FROM + 0.1 * dice(row, side)
			var x := from
			while x < 11.9:
				var to := minf(x + 2.1 + 1.4 * dice(x, row), 12.0)
				# The gun port.
				if side < 0.0 and row in [5, 6]:
					if x < 5.3 and to > 5.3:
						to = 5.3
					elif x >= 5.29 and x < 6.0:
						x = 6.0
						continue
				var pts := []
				for k in range(5):
					pts.append(along.call(side, lerpf(x, to, k / 4.0), y, 0.02))
				var tone := WET_OAK.lerp(GREY_OAK, 0.25 + 0.3 * dice(x, row, side)) * 1.05
				if row in [4, 5, 6, 7]:
					tone = _painted(tone, MADDER * 0.9, x * 0.13, side, row * 0.09)
				var size := Vector2(0.225, 0.07)
				sweep(pts, stern.basis * Vector3.UP, size, size, tone)
				if x == from:
					var way: Vector3 = (pts[0] - pts[1]).normalized()
					var up := stern.basis * Vector3(0, 0.11, 0)
					var out := stern.basis * Vector3(0, 0, side)
					_tear(pts[0] - up, pts[0] + up, way, out, 0.55, tone)
				x = to + 0.015
		for y: float in [0.0, 0.93, 1.86]:
			var wale := []
			for k in range(11):
				var first := 3.4 if y < 1.8 else 4.6
				wale.append(along.call(side, lerpf(first, 12.0, k / 10.0), y, 0.08))
			var size := Vector2(0.2, 0.15)
			sweep(wale, stern.basis * Vector3.UP, size, size, PAYED * 1.9)
	var port: Vector3 = along.call(-1.0, 5.65, 1.35, -0.35)
	_barrel(port, stern.basis * Vector3(0, 0.02, -1), 1.2)
	KIT.quad(
		st,
		along.call(-1.0, 5.25, 1.1, -0.06),
		along.call(-1.0, 6.05, 1.1, -0.06),
		along.call(-1.0, 6.05, 1.62, -0.06),
		along.call(-1.0, 5.25, 1.62, -0.06),
		DARK,
		stern.basis * Vector3.FORWARD
	)
	# Its lid, triced up on a rope's end.
	var lid := [along.call(-1.0, 5.3, 1.72, 0.36), along.call(-1.0, 6.0, 1.72, 0.36)]
	var flap := Vector2(0.5, 0.06)
	sweep(lid, stern.basis * Vector3(0, 0.35, -1).normalized(), flap, flap, MADDER * 0.8)


## Boards laid fore and aft at height `y`, each running as far aft as she is wide enough
## for it, and forward to wherever it tore.
func _deck(stern: Transform3D, y: float, x0: float, x1: float, ragged: float, col: Color) -> void:
	var wide := 0.25
	for k in range(-14, 15):
		var z := k * wide
		if absf(z) > _half_beam(maxf(x0, 3.0)) - 0.1:
			continue
		var end := x1
		while end > x0 and _half_beam(end) - 0.1 < absf(z):
			end -= 0.25
		var luck := dice(k, y, 5.0)
		var x := x0 + ragged * (luck * luck * 1.4 - 0.2 * dice(k, 9.0))
		var first := true
		while x < end - 0.3:
			var to := minf(x + 2.6 + 1.7 * dice(k, x), end)
			var tone := col * lerpf(0.8, 1.14, dice(k, to, y))
			var fall := 0.1 + 0.14 * luck if first and ragged > 0.0 else 0.0
			var a := stern * Vector3(x, y - fall, z)
			var c := stern * Vector3(to, y, z)
			var size := Vector2(wide - 0.018, 0.06)
			sweep(
				[a, a.lerp(c, 0.4) + stern.basis * Vector3(0, fall * 0.5, 0), c],
				stern.basis * Vector3.BACK,
				size,
				size,
				tone
			)
			if first and ragged > 0.0:
				var half := stern.basis * Vector3(0, 0, wide * 0.48)
				_tear(a - half, a + half, (a - c).normalized(), stern.basis * Vector3.UP, 0.5, tone)
			first = false
			x = to + 0.012


func _decks(stern: Transform3D) -> void:
	_deck(stern, MAIN_DECK, 3.0, CASTLE_FROM + 0.2, 1.3, DECKING)
	_deck(stern, LOW_DECK, 2.7, 6.0, 1.0, DECKING * 0.62)
	# The beams that carry them, with their ends in the break.
	for x: float in [3.5, 4.6, 5.7, 6.8]:
		for y: float in [MAIN_DECK, LOW_DECK]:
			var half := _half_beam(x)
			var a := stern * Vector3(x, y - 0.14, -half)
			var mid := stern * Vector3(x, y - 0.07, 0.0)
			var c := stern * Vector3(x, y - 0.14, half)
			var size := Vector2(0.2, 0.2)
			sweep([a, mid, c], stern.basis * Vector3.RIGHT, size, size, WET_OAK * 1.35)
	for z: float in [-1.5, 1.5]:
		var foot := stern * Vector3(3.7, LOW_DECK, z)
		round_wood([foot, stern * Vector3(3.6, MAIN_DECK - 0.2, z)], [0.09, 0.08], WET_OAK * 1.6, 8)
	# Black behind them, where no light gets.
	for q: Array in [[LOW_DECK, MAIN_DECK - 0.1, 5.6], [-3.1, LOW_DECK - 0.1, 5.0]]:
		var half := _half_beam(q[2])
		var foot := half if q[0] > -1.0 else 0.4  # inside her round bottom
		KIT.quad(
			st,
			stern * Vector3(q[2], q[0], -foot),
			stern * Vector3(q[2], q[0], foot),
			stern * Vector3(q[2], q[1], half),
			stern * Vector3(q[2], q[1], -half),
			DARK,
			stern.basis * Vector3.LEFT
		)
	_bilge(stern)
	for k in range(26):
		var at := stern * Vector3(rng.randf_range(2.5, 4.4), 0.0, rng.randf_range(-1.9, 1.9))
		at = on_ground(at.x, at.z, rng.randf_range(0.05, 0.2))
		var big := rng.randf_range(0.5, 1.2)
		var tone := BOULDER * rng.randf_range(0.25, 0.5)
		SHORE.stone(st, at, Vector3(0.24, 0.17, 0.2) * big, tone, rng, 3)
	# What has slid to her low side and stuck there.
	cask(stern * Vector3(4.3, LOW_DECK + 0.05, 1.9), true, 0.4)
	cask(stern * Vector3(4.6, LOW_DECK + 0.05, 1.1), true, 0.9)
	crate(stern * Vector3(4.6, LOW_DECK + 0.03, -1.0), Vector3(0.8, 0.6, 0.6), 0.5)
	cask(stern * Vector3(6.3, MAIN_DECK + 0.03, 2.4), false, 0.2)
	_line(stern * Vector3(3.7, MAIN_DECK, -1.2), on_ground(2.4, -0.4, 0.05), 0.35, 0.05)
	_line(stern * Vector3(3.9, MAIN_DECK, 2.2), on_ground(2.7, 3.2, 0.05), 0.2, 0.05)


## Black silt over the shelf inside her, from skin to skin, its near edge washed ragged.
func _bilge(stern: Transform3D) -> void:
	var across := func(x: float, z: float) -> Vector3:
		var p := stern * Vector3(x, -2.0, z)
		return on_ground(p.x, p.z, 0.05)
	for k in range(24):
		var z0 := lerpf(-2.35, 3.0, k / 24.0)
		var z1 := lerpf(-2.35, 3.0, (k + 1) / 24.0)
		var near0 := 2.85 + 0.4 * dice(k, 23.0) + 0.04 * z0 * z0
		var near1 := 2.85 + 0.4 * dice(k + 1, 23.0) + 0.04 * z1 * z1
		for q: Array in [[near0, near1, 3.7, 3.7], [3.7, 3.7, 5.2, 5.2]]:
			KIT.quad(
				st,
				across.call(q[0], z0),
				across.call(q[1], z1),
				across.call(q[3], z1),
				across.call(q[2], z0),
				PAYED * (0.75 if q[2] < 4.0 else 0.4),
				Vector3.UP
			)


## The dark inside of a hull between two places along her, so torn planks never show lit
## ground through her. `facing` DOWN is outward for a hull that lies keel-up.
func _lining(
	lie: Transform3D, dim: Vector3, run: Vector2, push: float, col: Color, facing: Vector3
) -> void:
	for i in range(8):
		var e0 := lerpf(run.x, run.y, i / 8.0)
		var e1 := lerpf(run.x, run.y, (i + 1) / 8.0)
		for side: float in [-1.0, 1.0]:
			for k in range(5):
				var out := facing + Vector3(0, 0, -side * facing.y * (k + 0.5) / 5.0)
				KIT.quad(
					st,
					lie * _skin_pt(dim, e0, k / 5.0, side, push),
					lie * _skin_pt(dim, e1, k / 5.0, side, push),
					lie * _skin_pt(dim, e1, (k + 1) / 5.0, side, push),
					lie * _skin_pt(dim, e0, (k + 1) / 5.0, side, push),
					col,
					lie.basis * out
				)


## The stern castle: a boarded bulkhead with its door hanging, and a railed fighting deck.
func _castle(stern: Transform3D) -> void:
	var up := stern.basis * Vector3.UP
	var fore := stern.basis * Vector3.LEFT
	var half := _half_beam(CASTLE_FROM) - 0.05
	var n := int(half * 2.0 / 0.27)
	for k in range(n):
		var z := lerpf(-half, half, (k + 0.5) / n)
		var foot := MAIN_DECK
		if absf(z - 0.5) < 0.42:
			foot = CASTLE - 0.35  # the doorway
		var tone := WET_OAK.lerp(GREY_OAK, 0.3 + 0.4 * dice(k, 11.0)) * 1.1
		var size := Vector2(0.262, 0.06)
		var a := stern * Vector3(CASTLE_FROM, foot, z)
		var c := stern * Vector3(CASTLE_FROM, CASTLE, z)
		sweep([a, c], stern.basis * Vector3.BACK, size, size, tone)
	KIT.quad(
		st,
		stern * Vector3(CASTLE_FROM + 0.06, MAIN_DECK, 0.0),
		stern * Vector3(CASTLE_FROM + 0.06, MAIN_DECK, 1.0),
		stern * Vector3(CASTLE_FROM + 0.06, CASTLE, 1.0),
		stern * Vector3(CASTLE_FROM + 0.06, CASTLE, 0.0),
		DARK,
		fore
	)
	# Its door, off the top hinge.
	var hung := (
		stern
		* Transform3D(
			Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, 0.12),
			Vector3(CASTLE_FROM - 0.08, 1.05, 0.98)
		)
	)
	for k in range(3):
		var z := 0.14 + 0.25 * k
		var size := Vector2(0.24, 0.05)
		var ends := [hung * Vector3(0, 0.0, z), hung * Vector3(0, 1.12, z)]
		sweep(ends, hung.basis * Vector3.BACK, size, size, MADDER * 1.15)
	_deck(stern, CASTLE, CASTLE_FROM - 0.15, 11.6, 0.0, DECKING * 1.05)
	var beam := [
		stern * Vector3(CASTLE_FROM - 0.16, CASTLE - 0.05, -half),
		stern * Vector3(CASTLE_FROM - 0.16, CASTLE - 0.05, half)
	]
	var worn := MADDER.lerp(GREY_OAK, 0.45) * 0.85  # red lead, a winter in the salt
	sweep(beam, up, Vector2(0.2, 0.12), Vector2(0.2, 0.12), worn)
	# Rails: turned posts under a cap, one length of it carried away.
	var rail := func(a: Vector3, c: Vector3, broken: float) -> void:
		var posts := maxi(2, roundi(a.distance_to(c) / 0.42))
		for k in range(posts + 1):
			var t := float(k) / posts
			if t > broken and t < broken + 0.3:
				continue
			var foot := a.lerp(c, t)
			var line := [0.0, 0.12, 0.3, 0.5, 0.66, 0.78].map(
				func(h: float) -> Vector3: return foot + up * h
			)
			var girth := [0.05, 0.045, 0.075, 0.05, 0.04, 0.05]
			round_wood(line, girth, GREY_OAK * 0.95, 7)
		var size := Vector2(0.17, 0.09)
		var side := (c - a).cross(up).normalized()
		for q: Vector2 in [Vector2(0.0, broken), Vector2(broken + 0.3, 1.0)]:
			if q.y - q.x > 0.05:
				var cap := [a.lerp(c, q.x) + up * 0.82, a.lerp(c, q.y) + up * 0.82]
				sweep(cap, side, size, size, worn)
	var y := CASTLE + 0.02
	var far := _half_beam(11.0) - 0.1
	rail.call(
		stern * Vector3(CASTLE_FROM - 0.05, y, -half + 0.05),
		stern * Vector3(CASTLE_FROM - 0.05, y, half - 0.05),
		0.55
	)
	for s: float in [-1.0, 1.0]:
		rail.call(
			stern * Vector3(CASTLE_FROM, y, s * (half - 0.05)),
			stern * Vector3(11.0, y, s * far),
			0.2 if s > 0.0 else 0.9
		)


## Her mainmast went over the side, down across the shelf toward the cliff, and a cloth
## of the course is still on it.
func _fallen_mainmast(stern: Transform3D) -> void:
	var step := stern * Vector3(3.6, 1.35, 0.4)
	var truck := on_ground(5.6, 8.6, 0.5)
	var way := (truck - step).normalized()
	var mast := range(9).map(func(k: int) -> Vector3: return step.lerp(truck, k / 8.0))
	var girth := range(9).map(func(k: int) -> float: return 0.27 - 0.013 * k)
	round_wood(mast, girth, WET_OAK * 1.9, 14)
	_snapped(step, -way, 0.26, 0.9)
	for k: int in [1, 2, 4, 6, 7]:
		var turn := Transform3D(Basis(Quaternion(Vector3.UP, way)), mast[k])
		for j in range(5):
			var r: float = girth[k] + 0.012
			KIT.prism(st, turn, Vector3(0, j * 0.055, 0), r, r, 0.045, 12, ROPE * 0.62, ROPE)
	var yard := [on_ground(2.2, 6.6, 0.4), on_ground(5.3, 6.1, 0.62), on_ground(8.4, 5.6, 0.9)]
	round_wood(yard, [0.08, 0.14, 0.08], GREY_OAK, 9)
	_line(mast[6], yard[1], 0.25, 0.05)
	_line(mast[3], on_ground(2.6, 5.4, 0.05), 0.15, 0.045)
	var from: Vector3 = mast[3].lerp(mast[4], 0.35)
	var to: Vector3 = mast[5].lerp(mast[6], 0.6)
	var across := way.cross(Vector3.UP).normalized()
	var noise: FastNoiseLite = b.noise2
	var rag: RefCounted = DRAPE.new(
		44,
		40,
		Vector2(from.distance_to(to) * 1.5, 4.4),
		func(u: float, v: float) -> Vector3:
			# More cloth than spar: it hangs in folds, deepest at the free hems.
			var out := v - 0.44
			var fold := (
				sin(u * TAU * 4.5 + 2.0 * noise.get_noise_2d(u * 60.0, 5.0)) * 0.5 * absf(out)
			)
			var p := from.lerp(to, u) + across * (out * 1.9 + fold)
			var ridge := 0.42 - absf(out) * 0.9
			return p + Vector3(0, ridge + 0.1 * noise.get_noise_2d(u * 40.0, v * 40.0), 0)
	)
	# The gale has had the lee hem and one long split out of it.
	rag.torn = func(u: float, v: float) -> bool:
		var bite := 0.09 + 0.16 * absf(noise.get_noise_2d(u * 90.0, 31.0)) + 0.1 * u * u
		var split := 0.02 + 0.03 * absf(noise.get_noise_2d(v * 80.0, 77.0))
		return minf(v, 1.0 - v) < bite * 0.8 or (absf(u - 0.63) < split and v > 0.66)
	rag.ground = ground
	rag.bars = [[step, truck, 0.3]]
	rag.settle(170)
	rag.draw(st, _sail_dye)


func _bow_half() -> void:
	var bow := _bow_lie()
	var dim := Vector3(25.0, 5.6, 2.2)
	timber = Color(1.0, 0.98, 0.92, 1.0)
	var gone := func(side: float, th: float, e: float) -> bool:
		return e > -0.3 - 0.16 * dice(roundf(th * 24.0), side) or _rotted(dim, 0.34, side, th, e)
	_planking(bow, dim, -1.0, -0.26, gone, MADDER)
	_frames(bow, dim, -0.95, -0.27, 0.6, 0.45)
	_backbone(bow, dim, -1.0, -0.26)
	# What the sea has packed into her: her ballast of rolled stones, kelp combed over
	# it, and her own fallen beams.
	var inside := func(x: float) -> float: return 2.4 * sqrt(1.0 - pow(absf(x) / 13.0, 2.7))
	for k in range(78):
		var x := rng.randf_range(-11.5, -3.6)
		var half: float = inside.call(x)
		var big := 0.12 + 0.34 * pow(rng.randf(), 1.8)
		SHORE.stone(
			st,
			on_ground(x, rng.randf_range(-half, half), big * 0.2),
			Vector3(big * 1.2, big * 0.7, big),
			BOULDER.lerp(BLOCK, rng.randf() * 0.6),
			rng,
			3 if big > 0.25 else 2
		)
	for k in range(64):
		var x := rng.randf_range(-11.0, -3.4)
		var half: float = inside.call(x)
		_ribbon(x, rng.randf_range(-half, half), rng.randfn(0.2, 0.5), 0.16)
	for k in range(15):
		var p := on_ground(rng.randf_range(-11.0, -3.6), rng.randf_range(-1.6, 1.6), 0.12)
		var q := p + Vector3(rng.randf_range(-1.9, 1.9), 0.25, rng.randf_range(-1.0, 1.0))
		var tone := WET_OAK.lerp(GREY_OAK, rng.randf()) * rng.randf_range(1.0, 1.5)
		if k % 3 == 0:
			var size := Vector2(0.2, 0.18)
			sweep([p, q], Vector3.UP.cross(q - p).normalized(), size, size, tone)
		else:
			plank(p, q, rng.randf_range(0.18, 0.26), tone, rng.randf_range(-0.5, 0.5), true)


## Splinters, strakes and a frame or two sprung out round the break.
func _round_the_break() -> void:
	for k in range(18):
		var from := on_ground(rng.randf_range(1.6, 3.2), rng.randf_range(-3.2, 3.4), 0.1)
		var turn := rng.randf_range(2.2, 4.0)
		var reach := rng.randf_range(0.8, 1.5)
		var to := on_ground(from.x + cos(turn) * reach, from.z + sin(turn) * reach, 0.0)
		to.y += rng.randf_range(0.05, 0.4)
		var tone := WET_OAK.lerp(GREY_OAK, rng.randf()) * rng.randf_range(1.1, 1.6)
		plank(from, to, rng.randf_range(0.14, 0.25), tone, rng.randf_range(-0.3, 0.3), true)
	for k in range(26):
		var big := 0.07 + 0.14 * pow(rng.randf(), 2.0)
		var at := on_ground(rng.randf_range(1.2, 3.4), rng.randf_range(-3.0, 3.2), big * 0.2)
		SHORE.stone(st, at, Vector3(big * 1.2, big * 0.7, big), BOULDER * 1.2, rng)


func _solids_broken_ship(node: Node3D) -> void:
	# Between his ankles and her decks: the layout's "wreck_beds" keep the way off both.
	var aft := BoxShape3D.new()
	aft.size = Vector3(9.4, 3.0, 4.6)
	var run := Transform3D(_flat_turn(_stern_lie()), _stern_lie() * Vector3(7.9, -1.2, 0))
	_solid(node, aft, run.translated_local(Vector3(0, 0, 0.6)))
	var fore := BoxShape3D.new()
	fore.size = Vector3(8.0, 2.2, 3.6)
	_solid(node, fore, Transform3D(Basis(), on_ground(-8.2, 0.0, 0.8)))
	# Her mast and the sail on it, from where they hang below his head.
	var spar := BoxShape3D.new()
	spar.size = Vector3(5.6, 2.0, 1.0)
	_solid(node, spar, Transform3D(Basis(Vector3.UP, atan2(-9.6, 1.7)), on_ground(5.1, 5.8, 0.9)))


func _flat_turn(lie: Transform3D) -> Basis:
	var ahead := lie.basis * Vector3.RIGHT
	return Basis(Vector3.UP, atan2(-ahead.z, ahead.x))


# --- the Muster's galleys and the moult ---------------------------------------


## A galley drawn up keel-up on the shelf, as crews stored them for winter: the tar has
## weathered off her bottom, a weighted net holds her down and legs shore her sides.
func boat(holder: Node, h: Array) -> void:
	begin(h[1], h[2], null, h[3])
	var dim := Vector3(h[4], h[5], h[6])
	var over := Basis(Vector3.RIGHT, PI + rng.randf_range(-0.08, 0.08))
	var lie := Transform3D(over, Vector3(0, 0.05, 0))
	bottom = PAYED.lerp(GREY_OAK, 0.42)
	timber = Color(1.15, 1.12, 1.05, 1.0)
	var paint: Color = [MADDER, INDIGO, SAIL][hash(h[0]) % 3]
	var gone := func(side: float, th: float, e: float) -> bool:
		# A strake stove in where she was dropped.
		return th < 0.75 and _rotted(dim, 0.05, side, th, e) and absf(e) < 0.7
	_planking(lie, dim, -1.0, 1.0, gone, paint)
	_frames(lie, dim, -0.9, 0.9, 0.7, 0.0)
	_lining(lie, dim, Vector2(-0.88, 0.88), 0.86, DARK, Vector3.DOWN)
	_backbone(lie, dim, -1.0, 1.0)
	bottom = PAYED
	timber = Color.WHITE
	for k in range(11):
		var at := on_ground(rng.randf_range(-0.5, 0.5) * dim.x, 0.0)
		at = on_ground(at.x, (1 if k % 2 else -1) * dim.y * rng.randf_range(0.5, 0.62), 0.05)
		var big := rng.randf_range(0.7, 1.15)
		var tone := BOULDER * rng.randf_range(0.8, 1.15)
		SHORE.stone(st, at, Vector3(0.28, 0.2, 0.24) * big, tone, rng, 3)
	_net_over(dim)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.24, 0.22]:
			var foot := on_ground(x * dim.x + 0.1 * s, s * dim.y * 0.74, 0.02)
			var head := Vector3(x * dim.x, dim.z * 0.55, s * dim.y * 0.42)
			round_wood([foot, head], [0.055, 0.045], DRIFTWOOD * 0.8, 7)
	var box := BoxShape3D.new()
	box.size = Vector3(dim.x * 0.86, 1.4, dim.y * 0.8)
	finish(holder, "Hull_%s" % h[0], box, _lift(0.7))


## Two sets of cords crossing over her back, a stone tied into the hem at every knot.
func _net_over(dim: Vector3) -> void:
	var skin := func(x: float, u: float) -> Vector3:
		var arch := pow(maxf(sin(u * PI), 0.0), 0.75)
		var z := -cos(u * PI) * dim.y * 0.53
		return Vector3(x, maxf(arch * dim.z * 1.06 + 0.08, ground(x, z) + 0.04), z)
	for lean: float in [-1.0, 1.0]:
		for k in range(-3, 10):
			var pts := []
			var thick := []
			for j in range(13):
				var u := j / 12.0
				var x := (lerpf(-0.24, 0.26, k / 6.0) + lean * (u - 0.5) * 0.24) * dim.x
				if x < -0.27 * dim.x or x > 0.28 * dim.x:
					continue
				pts.append(skin.call(x, u))
				thick.append(0.014)
			if pts.size() > 2:
				SHORE.tube(st, pts, thick, ROPE * 0.72, 4)
	for side: float in [0.0, 1.0]:
		var hem := []
		var thick := []
		for k in range(12):
			hem.append(skin.call(lerpf(-0.27, 0.28, k / 11.0) * dim.x, side))
			thick.append(0.022)
			if k % 2:
				var at: Vector3 = hem[k] + Vector3(0, 0.05, 0)
				SHORE.stone(st, at, Vector3(0.12, 0.09, 0.1), BOULDER * 1.2, rng, 2)
		SHORE.tube(st, hem, thick, ROPE * 0.8, 5)


## The smaller ship she wore before the flagship, rolled on her side along the wall with
## her open deck to the chamber: sound planking, thwarts, the stump of a mast, and what
## the tide has left in her.
func _lm_moulted_hull() -> void:
	var lie := Transform3D(Basis(Vector3.RIGHT, 0.76), Vector3(0, 1.32, -0.2))
	var dim := Vector3(6.6, 3.1, 1.5)
	timber = Color(1.35, 1.3, 1.2, 1.0)
	var gone := func(_side: float, _th: float, _e: float) -> bool: return false
	_planking(lie, dim, -1.0, 1.0, gone, INDIGO)
	_lining(lie, dim, Vector2(-0.95, 0.95), 0.965, WET_OAK * 0.8, Vector3.UP)
	_frames(lie, dim, -0.92, 0.92, 0.52, 0.12)
	_backbone(lie, dim, -1.0, 1.0)
	# Boards laid inside the frames, over her bilge.
	for side: float in [-1.0, 1.0]:
		for k in range(3):
			var th := 0.12 + 0.17 * k
			var reach := 0.84 - 0.05 * k - 0.2 * dice(k, side, 9.0)
			var run := range(9).map(
				func(j: int) -> Vector3:
					return lie * _skin_pt(dim, lerpf(-reach, reach, j / 8.0), th, side, 0.86)
			)
			var out: Vector3 = lie.basis * Vector3(0, 0.8, side * th).normalized()
			var tone := WET_OAK.lerp(GREY_OAK, 0.05 + 0.3 * dice(k, side)) * 1.1
			sweep(
				run,
				out.cross(lie.basis * Vector3.RIGHT),
				Vector2(0.21, 0.04),
				Vector2(0.21, 0.04),
				tone
			)
	timber = Color.WHITE
	for x: float in [-1.75, -0.35, 1.15]:
		var half := absf(_skin_pt(dim, x * 2.0 / dim.x, 0.86, 1.0, 0.92).z)
		var bench := [lie * Vector3(x, -0.32, -half), lie * Vector3(x, -0.32, half)]
		sweep(
			bench,
			lie.basis * Vector3.RIGHT,
			Vector2(0.27, 0.07),
			Vector2(0.27, 0.07),
			GREY_OAK * (0.7 + 0.2 * dice(x, 1.0))
		)
	# The mast went by the board; its foot is still stepped.
	var foot := lie * Vector3(-0.72, -1.2, 0)
	var top := lie * Vector3(-0.64, 0.42, 0.05)
	round_wood([foot, foot.lerp(top, 0.5), top], [0.15, 0.145, 0.14], WET_OAK * 1.9, 12)
	_snapped(top, (top - foot).normalized(), 0.14, 0.5)
	_line(lie * Vector3(-0.7, 0.2, 0.1), lie * Vector3(1.7, -0.1, 1.35), 0.35, 0.04)
	# Shingle, wrack and one of her crew in the low side of her.
	for k in range(34):
		var x := rng.randf_range(-2.3, 2.4)
		var at := lie * _skin_pt(dim, x * 2.0 / dim.x, rng.randf_range(0.35, 0.75), 1.0, 0.78)
		var big := rng.randf_range(0.07, 0.17)
		SHORE.stone(
			st, at, Vector3(big * 1.2, big * 0.7, big), BOULDER * rng.randf_range(0.9, 1.4), rng
		)
	for k in range(46):
		var x := rng.randf_range(-2.7, 2.7)
		_ribbon(x, rng.randf_range(0.2, 1.75), rng.randfn(0.3, 0.6), rng.randf_range(0.05, 0.3))
	_skull(lie * _skin_pt(dim, 0.2, 0.62, 1.0, 0.74), 1.0)


## A bank of wrack against the wall: chests burst open, gold run down it, bronze guns, a
## bell, the drowned set round its rim, and the admiral's cloth over the best of it.
func _lm_hoard() -> void:
	_kelp_heap(Vector3(1.5, 0.75, 1.9), 150)
	_chest(on_ground(-0.45, -0.55, 0.55), 0.6)
	crate(on_ground(0.45, 0.75, 0.3), Vector3(0.8, 0.45, 0.55), -0.3)
	# The plate has slid out of the chest in one long tongue.
	for k in range(26):
		var t := pow(rng.randf(), 0.8)
		var mid := Vector2(-0.15 + 1.55 * t, -0.25 + 0.55 * t)
		mid += Vector2(rng.randfn(0.0, 0.16), rng.randfn(0.0, 0.16)) * (0.6 + t)
		var at := on_ground(mid.x, mid.y, lerpf(0.72, 0.04, t))
		SHORE.stone(st, at, Vector3(0.2, 0.06, 0.16), GOLD * rng.randf_range(0.5, 0.75), rng, 3)
	for k in range(260):
		var t := pow(rng.randf(), 0.7)
		var mid := Vector2(-0.15 + 1.6 * t, -0.25 + 0.6 * t)
		mid += Vector2(rng.randfn(0.0, 0.2), rng.randfn(0.0, 0.2)) * (0.6 + t)
		var at := on_ground(mid.x, mid.y, lerpf(0.78, 0.07, t) + rng.randf_range(0.0, 0.03))
		var tip := Basis.from_euler(
			Vector3(rng.randfn(0.0, 0.3), rng.randf() * TAU, rng.randfn(0.0, 0.3))
		)
		var tone := GOLD * rng.randf_range(0.6, 1.2)
		KIT.prism(st, Transform3D(tip, at), Vector3.ZERO, 0.038, 0.038, 0.012, 7, tone, tone)
	for q: Array in [[0.75, 0.2, 0.2, 0.4], [1.15, 0.55, 0.16, -0.5], [0.35, -0.55, 0.13, 0.7]]:
		# Dishes and a standing cup.
		var tip := Basis.from_euler(Vector3(q[3], 0, q[3] * 0.6))
		var at := Transform3D(tip, on_ground(q[0], q[1], 0.42 - 0.25 * float(q[0])))
		KIT.prism(st, at, Vector3.ZERO, q[2] * 0.6, q[2], 0.05, 14, GOLD * 0.8, GOLD * 0.55)
	var cup := on_ground(1.25, 0.05, 0.1)
	var line := [0.0, 0.02, 0.05, 0.14, 0.18, 0.3].map(
		func(h: float) -> Vector3: return cup + Vector3(h * 0.25, h, 0)
	)
	SHORE.tube(st, line, [0.08, 0.075, 0.022, 0.022, 0.07, 0.095], GOLD, 12)
	_barrel(on_ground(1.4, -0.9, 0.35), Vector3(0.75, 0.24, 0.62).normalized(), 1.7)
	_bell_at(on_ground(0.7, 1.6, 0.35), 0.5)
	cask(on_ground(-0.8, 1.5, 0.2))
	cask(on_ground(-0.3, 2.2, 0.1), true, 0.7)
	for k in range(9):
		var a := lerpf(-1.3, 1.5, k / 8.0)
		_skull(on_ground(0.2 + cos(a) * 1.75, sin(a) * 2.5, 0.22), 1.0)
	var hem := on_ground(-0.55, -1.7, 0.0)
	var cloth: RefCounted = DRAPE.new(
		26,
		22,
		Vector2(1.9, 1.5),
		func(u: float, v: float) -> Vector3:
			return hem + Vector3((u - 0.5) * 1.6, 1.25 + 0.1 * sin(u * 9.0), (v - 0.4) * 1.3)
	)
	cloth.ground = func(x: float, z: float) -> float:
		return ground(x, z) + 0.55 * maxf(0.0, 1.0 - Vector2(x, z + 0.6).length() / 1.9)
	cloth.bars = [[hem + Vector3(-0.45, 0.62, 0.55), hem + Vector3(0.5, 0.62, 0.5), 0.3]]
	cloth.settle(110)
	cloth.draw(
		st,
		func(_u: float, v: float, _p: Vector3, crest: float) -> Color:
			var tone := SAIL * 0.8 if absf(v - 0.5) < 0.05 else INDIGO * 0.9
			return tone * clampf(1.0 + crest * 7.0, 0.5, 1.5),
		false
	)


# --- the wreckers' landing ----------------------------------------------------


## Two of a galley's spars lashed at the head for legs, a third for a boom, and a
## windlass: enough to lift a ship's gun up fifteen metres of cliff.
func _lm_derrick() -> void:
	var head := Vector3(0.0, 5.0, 0.35)
	for s: float in [-1.0, 1.0]:
		var foot := on_ground(s * 1.35, -0.5, -0.3)
		var way := (head - foot).normalized()
		var top := head + way * 0.45
		round_wood([foot, foot.lerp(top, 0.5), top], [0.15, 0.135, 0.1], WET_OAK * 1.9, 10)
		for k in range(3):
			var at := on_ground(s * 1.35 + 0.25 * cos(k * 2.1), -0.5 + 0.25 * sin(k * 2.1), 0.05)
			SHORE.stone(st, at, Vector3(0.24, 0.17, 0.2), BOULDER * 1.1, rng, 3)
	for k in range(5):
		_loop_round(head + Vector3(0, 0.07 * k - 0.16, 0), Vector2(0.24, 0.17), 0.028)
	# The spreader and the windlass on it, its bars left standing.
	var low := 1.0
	var a := Vector3(-1.12, low, -0.33)
	var c := Vector3(1.12, low, -0.33)
	round_wood([a, c], [0.12, 0.12], GREY_OAK * 0.9, 10)
	for k in range(13):
		var x := lerpf(-0.42, 0.42, k / 12.0)
		var r := 0.15 + (0.03 if k % 4 else 0.0)
		var turn := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, low, -0.33))
		KIT.prism(st, turn, Vector3.ZERO, r, r, 0.055, 11, ROPE * 0.75, ROPE)
	for x: float in [-0.75, 0.75]:
		for turn: float in [0.5, 2.07]:
			var out := Vector3(0, sin(turn), cos(turn)) * 0.72
			var hub := Vector3(x, low, -0.33)
			round_wood([hub - out, hub + out], [0.032, 0.032], DRIFTWOOD * 0.8, 6)
	# The boom, topped up, with its blocks.
	var heel := Vector3(0.0, 1.35, -0.1)
	var tip := Vector3(0.55, 4.7, 3.3)
	round_wood([heel, heel.lerp(tip, 0.5), tip], [0.1, 0.12, 0.07], GREY_OAK, 9)
	for side: float in [-0.05, 0.05]:
		_line(head + Vector3(side, 0.1, 0), tip + Vector3(side, 0, 0), 0.05, 0.035)
	_block(head + Vector3(0, -0.28, 0.12))
	_block(tip - Vector3(0, 0.22, 0))
	_line(head + Vector3(0, -0.4, 0.1), Vector3(0.0, low + 0.1, -0.2), 0.0, 0.035)
	for s: float in [-1.0, 1.0]:
		var hold := on_ground(s * 2.5, -2.2, 0.15)
		_line(head + Vector3(0, 0.2, 0), hold, 0.12, 0.045)
		SHORE.stone(st, hold, Vector3(0.42, 0.32, 0.36), BOULDER, rng, 4)
	_hanging_load(tip - Vector3(0, 3.0, 0), tip - Vector3(0, 0.45, 0))


func _solids_derrick(node: Node3D) -> void:
	var legs := BoxShape3D.new()
	legs.size = Vector3(3.0, 2.0, 0.6)
	_solid(node, legs, _lift(1.0).translated(Vector3(0, 0, -0.4)))


## Rope passed round something about `size` across.
func _loop_round(at: Vector3, size: Vector2, r: float) -> void:
	var pts := []
	var thick := []
	for k in range(13):
		var a := TAU * k / 12.0
		pts.append(at + Vector3(cos(a) * size.x, 0.03 * sin(a * 2.0), sin(a) * size.y))
		thick.append(r)
	SHORE.tube(st, pts, thick, ROPE * 0.85, 5)


## A wooden pulley block in its strop.
func _block(at: Vector3) -> void:
	var tone := WET_OAK * 1.7
	SHORE.stone(st, at, Vector3(0.09, 0.15, 0.12), tone, rng, 3)
	var pin := Vector3(0.1, 0, 0)
	SHORE.tube(st, [at - pin, at + pin], [0.035, 0.035], IRON * 2.2, 7)


## Casks and a chest slung in a cargo net: whoever was hoisting let go of the rope.
func _hanging_load(at: Vector3, hook: Vector3) -> void:
	cask(at + Vector3(-0.25, -0.32, -0.12), false, 0.4)
	cask(at + Vector3(0.26, -0.36, 0.14), false, 1.1)
	var ring := hook - Vector3(0, 0.25, 0)
	_line(hook, ring, 0.0, 0.05)
	var skin := func(a: float, v: float) -> Vector3:
		# From the ring, out over the load, and in again under it.
		var p := at + Vector3(0, lerpf(0.75, -0.5, v), 0)
		var r := 0.72 * pow(sin(PI * clampf(0.12 + v * 0.82, 0.0, 1.0)), 0.6)
		return p + Vector3(cos(a) * r, 0, sin(a) * r)
	for lean: float in [-1.0, 1.0]:
		for k in range(10):
			var pts := [ring]
			var thick := [0.014]
			for j in range(11):
				var v := j / 10.0
				pts.append(skin.call(TAU * k / 10.0 + lean * v * 1.5, v))
				thick.append(0.014)
			SHORE.tube(st, pts, thick, ROPE * 0.9, 4)


## Wreck timber sorted for burning or building: strakes on bearers, spars on top, stakes
## to hold them.
func _p_timber_stack() -> void:
	for x: float in [-1.1, 0.0, 1.1]:
		var size := Vector2(0.16, 0.14)
		sweep(
			[on_ground(x, -0.95, 0.08), on_ground(x, 0.95, 0.08)],
			Vector3.RIGHT,
			size,
			size,
			PAYED * 2
		)
	for layer in range(6):
		for k in range(6):
			var z := (k - 2.5) * 0.29 + rng.randf_range(-0.03, 0.03)
			var y := 0.19 + layer * 0.075
			var a := Vector3(-rng.randf_range(1.3, 2.0), y, z)
			var c := Vector3(rng.randf_range(1.3, 2.0), y + rng.randf_range(0.0, 0.02), z)
			var tone := WET_OAK.lerp(GREY_OAK, rng.randf()) * rng.randf_range(0.95, 1.3)
			if rng.randf() < 0.12:
				tone = tone.lerp(MADDER, 0.65)
			plank(a, c, 0.26, tone, rng.randf_range(-0.05, 0.05), rng.randf() < 0.35)
	for k in range(4):
		var z := (k - 1.5) * 0.27
		var a := Vector3(-rng.randf_range(1.4, 2.1), 0.74, z)
		var c := Vector3(rng.randf_range(1.5, 2.2), 0.76, z + rng.randf_range(-0.05, 0.05))
		round_wood([a, c], [0.125, 0.09], DRIFTWOOD * rng.randf_range(0.6, 0.95), 9)
	for x: float in [-0.95, 0.95]:
		for s: float in [-1.0, 1.0]:
			var foot := on_ground(x, s * 1.0, -0.2)
			round_wood([foot, foot + Vector3(0, 1.4, 0.06 * s)], [0.055, 0.045], GREY_OAK, 7)
		_line(Vector3(x, 1.08, -1.0), Vector3(x, 1.08, 1.0), -0.02, 0.04)


## Frames of a small hull dragged up from the strand, most of her strakes gone.
func _p_wreck_ribs() -> void:
	var dim := Vector3(5.2, 2.5, 1.25)
	var lie := Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 1.22, 0))
	timber = Color(1.25, 1.2, 1.12, 1.0)
	hull(lie, dim, -0.94, 1.0, 0.62, MADDER)
	timber = Color.WHITE


## Her sweeps, stood blade up against a rail between two posts.
func _p_oars() -> void:
	for x: float in [-1.0, 1.0]:
		var foot := on_ground(x, 0.0, -0.2)
		round_wood([foot, foot + Vector3(0, 1.8, 0)], [0.09, 0.07], WET_OAK * 1.7, 8)
	var bar := on_ground(0, 0, 1.4).y
	round_wood([Vector3(-1.2, bar, 0), Vector3(1.2, bar + 0.05, 0)], [0.06, 0.06], WET_OAK * 1.9, 8)
	for k in range(5):
		var x := -0.72 + 0.35 * k + rng.randf_range(-0.05, 0.05)
		var foot := on_ground(x + rng.randf_range(-0.12, 0.12), 0.75, 0.0)
		var way := (Vector3(x, bar + 0.1, 0.0) - foot).normalized()
		var neck := foot + way * rng.randf_range(1.9, 2.15)
		var tone := WET_OAK.lerp(GREY_OAK, rng.randf_range(0.2, 0.7)) * 1.35
		round_wood([foot, neck], [0.05, 0.045], tone, 8)
		var flat := Vector3.RIGHT
		sweep([neck, neck + way * 0.3], flat, Vector2(0.09, 0.07), Vector2(0.22, 0.05), tone)
		var blade := [neck + way * 0.3, neck + way * 0.85, neck + way * 1.1]
		sweep(blade, flat, Vector2(0.22, 0.05), Vector2(0.2, 0.035), MADDER.lerp(tone, 0.35))


## A strake on two horses, half ripped down its length, and the saw left in the cut.
func _l_saw_horse(_size: float) -> void:
	for x: float in [-1.0, 1.0]:
		var top := on_ground(x, 0.0, 0.78)
		for s: float in [-1.0, 1.0]:
			for off: float in [-0.14, 0.14]:
				var foot := on_ground(x + off * 1.5, s * 0.42)
				round_wood(
					[foot, top + Vector3(off * 0.5, 0.02, -s * 0.06)], [0.045, 0.04], GREY_OAK, 6
				)
		sweep(
			[top + Vector3(0, 0, -0.42), top + Vector3(0, 0, 0.42)],
			Vector3.RIGHT,
			Vector2(0.14, 0.12),
			Vector2(0.14, 0.12),
			WET_OAK * 1.6
		)
	var y := on_ground(0, 0, 0.86).y
	var tone := WET_OAK * 1.9
	for s: float in [-1.0, 1.0]:
		# The two halves have begun to spring apart.
		var pts := [
			Vector3(-1.75, y, s * 0.085), Vector3(0.1, y, s * 0.085), Vector3(1.7, y, s * 0.13)
		]
		sweep(pts, Vector3.BACK, Vector2(0.155, 0.1), Vector2(0.155, 0.1), tone)
	var at := Vector3(0.15, y + 0.12, 0.0)
	var blade := [at + Vector3(-0.42, -0.4, 0), at + Vector3(0.36, 0.62, 0)]
	sweep(blade, Vector3(0.8, -0.6, 0), Vector2(0.1, 0.012), Vector2(0.17, 0.012), IRON * 3.0)
	for p: Vector3 in blade:
		round_wood([p - Vector3(0, 0, 0.17), p + Vector3(0, 0, 0.17)], [0.022, 0.022], TORN, 6)
	for k in range(90):
		# Sawdust in the wet, and offcuts.
		var p := Vector2(rng.randfn(-0.1, 0.3), rng.randfn(0.0, 0.16))
		var chip := Vector3(0.05, 0.012, 0.04) * rng.randf_range(0.5, 1.4)
		SHORE.stone(st, on_ground(p.x, p.y, 0.125), chip, TORN * rng.randf_range(0.45, 0.7), rng)
	for k in range(4):
		var p := on_ground(-1.1 + 0.6 * k, 0.75 + 0.1 * (k % 2), 0.14)
		plank(
			p, p + Vector3(0.7, 0.01, 0.2), 0.16, tone * rng.randf_range(0.7, 1.0), 0.0, k % 2 == 0
		)


## A slide car: two bent runners and some rungs, a ship's gun lashed on it, and the
## traces lying where the men dropped them.
func _l_sledge(_size: float) -> void:
	for s: float in [-1.0, 1.0]:
		var pts := []
		for k in range(9):
			var x := lerpf(-1.35, 1.5, k / 8.0)
			pts.append(on_ground(x, s * 0.42, 0.1 + 0.42 * pow(maxf(x - 0.55, 0.0), 1.6)))
		sweep(pts, Vector3.BACK, Vector2(0.11, 0.15), Vector2(0.08, 0.1), WET_OAK * 1.8)
	for x: float in [-1.1, -0.6, -0.1, 0.4, 0.85]:
		var a := on_ground(x, -0.52, 0.25 + 0.42 * pow(maxf(x - 0.55, 0.0), 1.6))
		round_wood([a, Vector3(a.x, a.y, 0.52)], [0.045, 0.045], GREY_OAK, 6)
	var rest := on_ground(0, 0, 0.47).y
	_barrel(Vector3(-1.15, rest, 0.05), Vector3(1.0, 0.02, -0.04).normalized(), 2.0)
	for x: float in [-0.62, 0.38]:
		var girt := []
		var thick := []
		for k in range(11):
			var a := PI * k / 10.0
			girt.append(Vector3(x, rest - 0.2 + sin(a) * 0.41, -cos(a) * 0.42))
			thick.append(0.026)
		SHORE.tube(st, girt, thick, ROPE, 5)
	for s: float in [-1.0, 1.0]:
		var hitch := on_ground(1.42, s * 0.42, 0.42)
		var trace := []
		var thick := []
		for k in range(12):
			var t := k / 11.0
			var p := on_ground(1.42 + 0.8 * sin(t * 2.4), s * (0.42 - 0.55 * t * t), 0.1)
			p.y = lerpf(hitch.y, p.y, minf(t * 5.0, 1.0))
			trace.append(p)
			thick.append(0.024)
		SHORE.tube(st, trace, thick, ROPE * 0.95, 5)


## Where they slept: a tilt of sail over two oars, bedding of cut marram, their chest and
## keg, and a fire gone cold. The strand's lean-to, set down here in its own frame.
func _l_shelter(_size: float) -> void:
	var home := xf
	var off := Vector3(2.75, 0, 0)
	xf = home.translated_local(off)
	_lean_to()
	var cloth := st.commit()
	xf = home
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(cloth, 0, Transform3D(Basis(), off))
	_chest(on_ground(0.55, 1.95), 0.3)
	cask(on_ground(0.75, -1.95))
	for k in range(9):
		var a := TAU * k / 9.0
		var at := on_ground(2.2 + cos(a) * 0.45, sin(a) * 0.45, 0.05)
		SHORE.stone(st, at, Vector3(0.17, 0.12, 0.14), BOULDER * 1.1, rng, 3)
	KIT.prism(
		st, Transform3D(), on_ground(2.2, 0, 0.0), 0.4, 0.32, 0.13, 11, CHAR * 2.0, CHAR * 4.0
	)
	for k in range(5):
		var a := TAU * k / 5.0 + 0.4
		var out := on_ground(2.2 + cos(a) * 0.4, sin(a) * 0.4, 0.14)
		round_wood([out, on_ground(2.2, 0, 0.2)], [0.05, 0.03], CHAR * 2.2, 6)


## Nobody left a cloak here: the tilt lies too close over the bed for one.
func _bed_cloak() -> void:
	pass


func _solids_oars(node: Node3D) -> void:
	var rack := BoxShape3D.new()
	rack.size = Vector3(2.4, 1.8, 0.9)
	_solid(node, rack, _lift(0.9).translated(Vector3(0, 0, 0.35)))


func _solids_shelter(node: Node3D) -> void:
	var tilt := BoxShape3D.new()
	tilt.size = Vector3(2.0, 1.7, 3.3)
	_solid(node, tilt, _lift(0.85))
	var chest := BoxShape3D.new()
	chest.size = Vector3(1.05, 1.0, 0.8)
	_solid(node, chest, Transform3D(Basis(Vector3.UP, 0.3), on_ground(0.55, 1.95, 0.5)))
	_solid(node, b.call("_cyl", 0.36, 0.9), Transform3D(Basis(), on_ground(0.75, -1.95, 0.45)))
	_solid(node, b.call("_cyl", 0.55, 0.5), Transform3D(Basis(), on_ground(2.2, 0.0, 0.25)))
