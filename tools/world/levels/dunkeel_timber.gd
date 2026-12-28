extends "res://tools/world/levels/dunkeel_piece.gd"
## Dunkeel's big timberwork (World & Levels tool, not shipped): the bridge over
## the gorge, the launder and its frozen wheel, the headframe on the old shaft.
## Extended by dunkeel_yard.gd. References: the concept pack
## docs/art/inspiration/2026-12-26-act2-dunkeel and the mining notes in
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

# --- the bridge ---------------------------------------------------------------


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


# --- water and winding --------------------------------------------------------


func _launder(holder: Node, id: String, pos: Array) -> void:
	## A plank trough that brought the mountain's water over the lane to the
	## wheel. It froze when the beacon went out, and it has grown icicles since.
	begin_out(pos)
	var y := 4.6
	var z1 := 21.2
	var at := func(x: float, up: float, z: float) -> Vector3:
		return Vector3(x, y + up - 0.25 * (z + 2.0) / (z1 + 2.4), z)
	KIT.beam(st, at.call(0.0, -0.1, -2.0), at.call(0.0, -0.1, z1), 0.34, swept(OAK))
	# Its sides are boards, none quite in line, with the snow fallen off half of them.
	for s: float in [-1.0, 1.0]:
		var z0 := -2.0
		while z0 < z1:
			var z2 := minf(z0 + rng.randf_range(1.5, 2.4), z1 + 0.4)
			var x := s * (0.38 + rng.randf_range(-0.02, 0.03))
			var wood := vary(OAK.lerp(GREY_OAK, rng.randf()), 0.25)
			for up: float in [0.0, 0.16]:
				var col := wood if up > 0.1 and rng.randf() < 0.4 else swept(wood)
				KIT.beam(st, at.call(x, up, z0), at.call(x, up, z2 - 0.04), 0.1, col)
			z0 = z2
	# Dark ice in the trough, swollen in places, and drifts lying on it.
	var ice_z := -2.0
	while ice_z < z1:
		var next := minf(ice_z + rng.randf_range(0.5, 1.1), z1)
		var level := rng.randf_range(0.04, 0.1)
		var tone := ICE * rng.randf_range(0.26, 0.5)
		tone.a = ICE.a
		var col := swept(SNOW * 0.8) if rng.randf() < 0.22 else tone
		KIT.quad(
			st,
			at.call(-0.34, level, ice_z),
			at.call(0.34, level, ice_z),
			at.call(0.34, level, next),
			at.call(-0.34, level, next),
			col,
			Vector3.UP
		)
		ice_z = next
	for k in range(13):  # ties across the top
		var z := lerpf(-1.4, z1 - 0.4, k / 12.0)
		KIT.beam(st, at.call(-0.5, 0.25, z), at.call(0.5, 0.25, z), 0.1, vary(GREY_OAK))
	for q in [[1.2, 1.3], [7.4, 1.5], [15.4, 1.5]]:
		var z: float = q[0]
		for s in [-1.0, 1.0]:
			KIT.beam(
				st,
				on_ground(s * float(q[1]), z, -0.3),
				Vector3(s * 0.45, y - 0.2, z),
				0.2,
				vary(OAK)
			)
		KIT.beam(st, Vector3(-0.9, y - 0.4, z), Vector3(0.9, y - 0.4, z), 0.18, OAK)
		KIT.beam(st, Vector3(-1.1, y - 2.4, z), Vector3(1.1, y - 2.4, z), 0.12, GREY_OAK)
	for s in [-1.0, 1.0]:
		icicles(Vector3(s * 0.4, y - 0.1, -1.0), Vector3(s * 0.4, y - 0.3, z1), 4.5, 1.0)
	# It turns along the lip and drops to the wheel.
	KIT.beam(st, Vector3(-0.3, y - 0.35, z1), Vector3(4.0, y - 0.9, z1 + 0.5), 0.36, OAK)
	for s in [-1.0, 1.0]:
		KIT.beam(
			st,
			Vector3(-0.3, y - 0.1, z1 + s * 0.3),
			Vector3(4.0, y - 0.65, z1 + 0.5 + s * 0.3),
			0.12,
			GREY_OAK
		)
	icicles(Vector3(0, y - 0.45, z1 + 0.35), Vector3(4.0, y - 1.0, z1 + 0.85), 7.0, 1.6)
	finish(holder, "LM_%s" % id)


func _water_wheel(holder: Node, id: String, pos: Array) -> void:
	## Six metres of wheel hung over the gorge, one side of it a frozen fall.
	begin_out(pos, 10.6)
	var r := 3.1
	var y0 := -0.1
	var n := 24
	for z in [-0.42, 0.42]:
		for k in range(n):
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var p0 := Vector3(cos(a0) * r, y0 + sin(a0) * r, z)
			var p1 := Vector3(cos(a1) * r, y0 + sin(a1) * r, z)
			KIT.beam(st, p0, p1, 0.24, vary(OAK))
			KIT.beam(st, p0 * Vector3(0.86, 0.86, 1), p1 * Vector3(0.86, 0.86, 1), 0.1, vary(OAK))
		for k in range(8):
			var a := TAU * k / 8.0 + 0.1
			KIT.beam(
				st, Vector3(0, y0, z), Vector3(cos(a) * r, y0 + sin(a) * r, z), 0.17, vary(GREY_OAK)
			)
	for k in range(n):
		var a := TAU * (k + 0.5) / n
		var o := Vector3(cos(a), sin(a), 0)
		var c := Vector3(0, y0, 0) + o * (r - 0.18)
		var m := Transform3D(Basis(Vector3.BACK, a + 0.5), c)
		KIT.box(st, m, Vector3.ZERO, Vector3(0.5, 0.06, 0.86), vary(GREY_OAK))
		if a < PI:
			icicles(c + Vector3(0, 0, -0.4), c + Vector3(0, 0, 0.5), 5.0, 0.9)
	KIT.beam(st, Vector3(0, y0, -3.6), Vector3(0, y0, 0.9), 0.46, OAK)
	for s in [-1.0, 1.0]:
		KIT.beam(st, Vector3(s * 1.0, -6.0, 0.9), Vector3(0, y0 + 0.1, 0.9), 0.3, OAK)
		KIT.beam(st, Vector3(s * 0.8, -1.2, -1.7), Vector3(0, y0 + 0.1, -1.7), 0.3, OAK)
	# The frozen fall: ropes of ice down the left of the wheel into the gorge.
	for k in range(34):
		var x := -r * 0.7 + rng.randf_range(-1.1, 1.0)
		var top := Vector3(
			x, 2.2 - absf(x + 2.0) * 0.9 + rng.randf_range(-0.5, 0.3), rng.randf_range(-0.3, 0.7)
		)
		ice_rope(top, rng.randf_range(0.16, 0.36), rng.randf_range(3.0, 8.5), vary(ICE, 0.25))
	finish(holder, "LM_%s" % id)


func _headframe(holder: Node, id: String, pos: Array) -> void:
	## Four raking legs over the old shaft, a sheave wheel at the top and a
	## two-man windlass: how the ore, and the dead, came up.
	begin(pos, [pos[0] + 4.0, pos[1] - 7.0])
	var top := 5.4
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			KIT.beam(
				st,
				on_ground(sx * 1.6, sz * 1.5, -0.3),
				Vector3(sx * 0.42, top, sz * 0.4),
				0.26,
				vary(OAK)
			)
	for y in [1.9, 3.7]:
		var k: float = 1.6 - 1.18 * y / top
		var q: float = 1.5 - 1.1 * y / top
		for s in [-1.0, 1.0]:
			KIT.beam(st, Vector3(-k, y, s * q), Vector3(k, y, s * q), 0.15, vary(GREY_OAK))
			KIT.beam(st, Vector3(s * k, y, -q), Vector3(s * k, y, q), 0.15, vary(GREY_OAK))
	KIT.beam(st, Vector3(-0.9, top, 0), Vector3(0.9, top, 0), 0.3, OAK)
	for k in range(14):
		var a0 := TAU * k / 14.0
		var a1 := TAU * (k + 1) / 14.0
		KIT.beam(
			st,
			Vector3(0, top - 0.35 + sin(a0) * 0.62, cos(a0) * 0.62),
			Vector3(0, top - 0.35 + sin(a1) * 0.62, cos(a1) * 0.62),
			0.12,
			RUST
		)
	# Timbered collar round the hole, planks half across it.
	KIT.prism(
		st,
		Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO),
		Vector3(0, -0.1, 0),
		1.35,
		1.35,
		0.16,
		4,
		DARK,
		DARK
	)
	for s in [-1.0, 1.0]:
		KIT.beam(st, Vector3(-1.25, 0.2, s * 1.0), Vector3(1.25, 0.2, s * 1.0), 0.32, GREY_OAK)
		KIT.beam(st, Vector3(s * 1.0, 0.2, -1.25), Vector3(s * 1.0, 0.2, 1.25), 0.32, GREY_OAK)
	for k in range(3):
		box(
			Vector3(-0.72 + k * 0.28, 0.36, 0),
			Vector3(0.25, 0.07, 2.3),
			vary(GREY_OAK),
			rng.randf_range(-0.1, 0.1)
		)
	KIT.beam(st, Vector3(0.35, 1.3, 0.62), Vector3(0.35, top - 0.35, 0.62), 0.06, GREY_OAK)
	KIT.prism(st, Transform3D(), Vector3(0.35, 0.75, 0.62), 0.24, 0.31, 0.55, 10, OAK, DARK)
	# The windlass stands to the right.
	for z in [-0.7, 0.7]:
		KIT.beam(st, on_ground(2.5, z - 0.35, -0.2), Vector3(2.5, 1.15, z), 0.16, OAK)
		KIT.beam(st, on_ground(2.5, z + 0.35, -0.2), Vector3(2.5, 1.15, z), 0.16, OAK)
		KIT.beam(st, Vector3(2.5, 1.15, z * 1.1), Vector3(2.5, 1.15, z * 1.5), 0.08, IRON)
		KIT.beam(st, Vector3(2.5, 1.15, z * 1.5), Vector3(2.85, 1.5, z * 1.5), 0.08, IRON)
	KIT.beam(st, Vector3(2.5, 1.15, -0.78), Vector3(2.5, 1.15, 0.78), 0.3, GREY_OAK)
	for k in range(6):
		KIT.beam(
			st,
			Vector3(2.5, 1.15, -0.35 + k * 0.12),
			Vector3(2.5, 1.15, -0.3 + k * 0.12),
			0.4,
			vary(GREY_OAK)
		)
	KIT.beam(st, Vector3(2.35, 1.3, 0), Vector3(0.2, top - 0.2, 0.2), 0.05, GREY_OAK)
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(3.2, 3.0, 3.0)),
		Transform3D(Basis(), Vector3(0, 1.4, 0))
	)
