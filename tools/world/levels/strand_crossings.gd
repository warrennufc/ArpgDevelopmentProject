extends "res://tools/world/levels/strand_works.gd"
## The Drowned Strand's two ways over water (World & Levels tool, not shipped), built
## from what the sea sent: ship's strakes on the fish weir's stakes, and the second
## ship's mast laid from bank to bank. Reference: the living-sea concept pack (the low
## at the weir). Original work.

## Strakes the tide has scoured for years.
const BLEACHED := Color(0.62, 0.585, 0.5, 0.0)


## The deck the hero walks on over a channel: the way over the fish weir, or the
## fallen mast. Local z runs back along the deck, x across it, 0 is the deck's top.
func crossing(holder: Node, t: Dictionary) -> void:
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var ends: Vector2 = b.call("togher_ends", t)
	var dir := (c - a).normalized()
	var run := a.distance_to(c)
	begin(a.x, a.y)
	st.set_uv(Vector2.ZERO)  # the first vertex decides that this mesh has them
	xf = Transform3D(
		Basis(Vector3.UP, atan2(-dir.x, dir.y)) * Basis(Vector3.RIGHT, atan2(ends.y - ends.x, run)),
		b.call("w3", a.x, a.y, ends.x)
	)
	if t["kind"] == "fallen_mast":
		_mast_way(run, t["width"])
	else:
		_weir_way(run, t["width"])
	finish(holder, "Crossing_%s" % t["name"])


## A board lying on its flat, end to end, with a little warp and an ash-grey top.
func _board(from: Vector3, to: Vector3, wide: float, col: Color, roll := 0.0) -> void:
	var fwd := (to - from).normalized()
	var side := fwd.cross(Vector3.UP).normalized().rotated(fwd, roll)
	var turn := Basis(side, side.cross(fwd), -fwd)
	# The shader draws the grain along the board (clachan.gdshader).
	var runs := xf.basis * fwd
	st.set_uv(Vector2(runs.x, runs.z).normalized())
	KIT.box(
		st,
		Transform3D(turn, (from + to) * 0.5),
		Vector3.ZERO,
		Vector3(wide, 0.055, from.distance_to(to)),
		col
	)
	st.set_uv(Vector2.ZERO)


## Ship's strakes laid end to end on trestles driven into the channel bed, lapped at
## the bearers, some snapped or slipped.
func _weir_way(run: float, wide: float) -> void:
	var spans := maxi(2, roundi(run / 2.7))
	var step := run / spans
	for k in range(spans + 1):
		var z := -k * step
		for s: float in [-1.0, 1.0]:
			var lean := rng.randf_range(-0.12, 0.12)
			var head := Vector3(s * wide * 0.56 + lean, rng.randf_range(0.3, 0.75), z)
			spar(Vector3(s * wide * 0.52, -1.9, z + lean), head, 0.085, 0.06, OAK * 1.3, 7)
			for turn in range(3):
				var y := -0.16 + turn * 0.045
				KIT.beam(
					st,
					Vector3(s * wide * 0.44, y, z + 0.1),
					Vector3(s * wide * 0.62, y + 0.05, z - 0.02),
					0.04,
					ROPE * 0.8
				)
		spar(
			Vector3(-wide * 0.66, -0.13, z + 0.05),
			Vector3(wide * 0.66, -0.11, z - 0.05),
			0.075,
			0.065,
			OAK * 1.6,
			7
		)
	var lanes := 5
	var each := wide * 1.02 / lanes
	for k in range(spans):
		for i in range(lanes):
			var x := (i - (lanes - 1) * 0.5) * each
			# The outer boards are the ones the sea has had: snapped, or slid out wide.
			# None is missing, since the deck underfoot is solid from edge to edge.
			var slid := signf(x) * rng.randf_range(0.0, 0.16) if i in [0, lanes - 1] else 0.0
			var from := Vector3(
				x + rng.randf_range(-0.05, 0.05), -0.03, -k * step + rng.randf_range(0.05, 0.4)
			)
			var to := Vector3(x + slid, -0.045, -(k + 1) * step - 0.2)
			if i in [0, lanes - 1] and rng.randf() < 0.3:
				# Snapped across; the end has sagged a little.
				var crack := from.lerp(to, rng.randf_range(0.35, 0.7))
				_board(crack + Vector3(slid * 0.5, -0.05, -0.06), to, each * 0.8, SALT_OAK * 0.8)
				to = crack
			# Scrubbed white by the tide down the middle, where feet go: the hero is dark,
			# and the deck is all the ground there is behind him out here.
			var tone := OAK.lerp(SALT_OAK, rng.randf_range(0.3, 1.0)) * rng.randf_range(0.75, 1.12)
			tone = tone.lerp(
				BLEACHED * rng.randf_range(0.88, 1.1), 0.85 if absf(x) < each * 1.5 else 0.6
			)
			_board(from, to, each * rng.randf_range(0.7, 0.92), tone, rng.randf_range(-0.05, 0.05))
	# Wrack caught on the sea side.
	for k in range(int(run * 5.0)):
		var at := Vector3(wide * 0.5 * (1 if k % 3 else -1), -0.05, -rng.randf() * run)
		_hang(at, rng.randf_range(0.25, 0.7))


## A rag of weed hanging from a timber.
func _hang(at: Vector3, drop: float) -> void:
	var across := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(0.04, 0.09))
	var low := at + Vector3(rng.randf_range(-0.05, 0.05), -drop, rng.randf_range(-0.1, 0.1))
	var tone := WRACK * rng.randf_range(0.7, 1.4)
	for out: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		KIT.quad(st, at - across, at + across, low + across * 0.3, low - across * 0.3, tone, out)


## The second ship's mast, down from bank to bank, with her yard beside it and hatch
## boards and broken strakes thrown over the two, lashed where they were wanted.
func _mast_way(run: float, wide: float) -> void:
	var mast_x := -wide * 0.5
	var yard_x := wide * 0.42
	spar(
		Vector3(mast_x - 0.1, -0.12, 1.5),
		Vector3(mast_x + 0.06, -0.16, -run - 1.1),
		0.31,
		0.2,
		OAK * 1.75,
		12
	)
	spar(
		Vector3(yard_x + 0.05, -0.17, 0.7), Vector3(yard_x, -0.17, -run - 0.8), 0.13, 0.1, SALT_OAK
	)
	# Iron and rope bands on the mast, and a splintered butt.
	for k in range(5):
		var z := -run * (k + 0.4) / 5.0
		var r := lerpf(0.31, 0.2, (1.5 - z) / (run + 2.6))
		var middle := Vector3(mast_x, -0.13, z)
		var ring := Basis(Vector3.RIGHT, -PI * 0.5)
		var band := ROPE * 0.85 if k % 2 else IRON * 1.5
		KIT.prism(
			st, Transform3D(ring, middle), Vector3.ZERO, r + 0.03, r + 0.03, 0.2, 12, band, band
		)
	for k in range(8):
		var a := TAU * k / 8.0
		var rim := Vector3(mast_x - 0.1 + cos(a) * 0.2, -0.12 + sin(a) * 0.2, 1.4)
		KIT.beam(st, rim, rim + Vector3(0, 0.02, rng.randf_range(0.2, 0.75)), 0.1, SALT_OAK * 1.1)
	var z := -0.05
	while z > -run + 0.1:
		var broad := rng.randf_range(0.17, 0.36)
		if rng.randf() < 0.07:
			z -= broad  # a board has gone through
			continue
		var skew := rng.randf_range(-0.07, 0.07)
		var left := mast_x + rng.randf_range(0.02, 0.3)
		var right := yard_x + rng.randf_range(0.08, 0.5)
		var at := z - broad * 0.5
		var tone := SALT_OAK.lerp(BLEACHED, rng.randf_range(0.1, 0.55)) * rng.randf_range(0.8, 1.12)
		_board(
			Vector3(left, -0.02, at + skew),
			Vector3(right, -0.05, at - skew),
			broad,
			tone,
			rng.randf_range(-0.05, 0.05)
		)
		if rng.randf() < 0.3:
			KIT.beam(
				st,
				Vector3(yard_x - 0.12, 0.0, at),
				Vector3(yard_x + 0.16, -0.02, at + 0.03),
				0.045,
				ROPE
			)
		z -= broad + rng.randf_range(0.02, 0.07)
	for k in range(18):
		_hang(Vector3(yard_x + 0.1, -0.2, -rng.randf() * run), rng.randf_range(0.2, 0.6))
