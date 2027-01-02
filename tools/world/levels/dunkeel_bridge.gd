extends "res://tools/world/levels/dunkeel_piece.gd"
## Dunkeel's bridge over the gorge (World & Levels tool, not shipped).
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.


func bridge(holder: Node, t: Dictionary) -> void:
	## Twenty metres of trestle over the gorge: raking legs on the river's rocks,
	## split-log planks trodden clear down the middle, rails, no walls.
	var from := Vector2(t["from"][0], t["from"][1])
	var to := Vector2(t["to"][0], t["to"][1])
	var ends: Vector2 = b.call("togher_ends", t)
	var mid := (from + to) * 0.5
	begin_out([mid.x, mid.y], 0.0)
	var half := from.distance_to(to) * 0.5
	# Local z runs from the town (-half) to the far bank (+half).
	var deck := func(z: float) -> float: return lerpf(ends.y, ends.x, (z + half) / (half * 2.0))
	var w: float = float(t["width"]) * 0.5
	for x in [-w + 0.25, 0.0, w - 0.25]:
		KIT.beam(
			st,
			Vector3(x, deck.call(-half) - 0.32, -half - 0.6),
			Vector3(x, deck.call(half) - 0.32, half + 0.6),
			0.32,
			OAK
		)
	var z := -half - 0.4
	while z < half + 0.4:
		var broad := rng.randf_range(0.24, 0.34)
		var col := vary(GREY_OAK.lerp(OAK, rng.randf() * 0.6), 0.22)
		var y: float = deck.call(z)
		var j := rng.randf_range(-0.09, 0.09)
		var turn := rng.randf_range(-0.02, 0.02)
		box(
			Vector3(j, y - 0.06, z + broad * 0.5),
			Vector3(w * 2.0 + 0.3, 0.1, broad - 0.035),
			col,
			turn
		)
		var clear := 0.95 + 0.25 * sin(z * 1.3) + rng.randf_range(-0.12, 0.12)
		box(
			Vector3(0.15 * sin(z * 0.6), y - 0.045, z + broad * 0.5),
			Vector3(clear * 2.0, 0.1, broad - 0.03),
			swept(col * 0.8),
			turn
		)
		z += broad
	for s in [-1.0, 1.0]:
		var n := 9
		var prev := Vector3.ZERO
		for k in range(n + 1):
			var pz := lerpf(-half + 1.4, half - 0.2, float(k) / n)
			var foot := Vector3(s * (w + 0.02), deck.call(pz) - 0.35, pz)
			var head := foot + Vector3(s * 0.08, 1.42 + rng.randf_range(-0.05, 0.05), 0)
			KIT.beam(st, foot, head, 0.15, vary(OAK))
			if k > 0:
				KIT.beam(
					st, prev - Vector3(0, 0.08, 0), head - Vector3(0, 0.08, 0), 0.11, vary(GREY_OAK)
				)
				KIT.beam(
					st, prev - Vector3(0, 0.6, 0), head - Vector3(0, 0.6, 0), 0.08, vary(GREY_OAK)
				)
				snow_roll(prev, head, 0.1)
			prev = head
	for tz in [-half + 5.0, 0.6, half - 4.6]:
		var y: float = deck.call(tz)
		KIT.beam(st, Vector3(-w - 0.5, y - 0.6, tz), Vector3(w + 0.5, y - 0.6, tz), 0.34, OAK)
		for s in [-1.0, 1.0]:
			KIT.beam(
				st, Vector3(s * (w - 0.2), y - 0.6, tz), Vector3(s * (w + 2.0), -1.2, tz), 0.36, OAK
			)
			KIT.beam(
				st,
				Vector3(s * (w + 0.4), y - 0.7, tz),
				Vector3(-s * (w + 1.3), y - 6.0, tz),
				0.2,
				vary(OAK)
			)
		KIT.beam(st, Vector3(-w - 1.0, y - 3.6, tz), Vector3(w + 1.0, y - 3.6, tz), 0.26, OAK)
		icicles(
			Vector3(-w - 0.4, y - 0.75, tz + 0.1), Vector3(w + 0.4, y - 0.75, tz + 0.1), 4.0, 0.9
		)
		# The rocks the legs stand on.
		for s in [-1.0, 1.0]:
			boulder(Vector3(s * (w + 2.0), 0.2, tz), Vector3(1.7, 1.2, 1.5), ROCK)
	for s in [-1.0, 1.0]:
		KIT.beam(
			st,
			Vector3(s * (w - 0.3), 4.6, -half - 1.2),
			Vector3(s * (w - 0.3), deck.call(-half + 5.0) - 0.6, -half + 4.9),
			0.28,
			OAK
		)
	finish(holder, "Bridge")
