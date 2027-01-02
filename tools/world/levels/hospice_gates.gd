extends "res://tools/world/levels/hospice_garth.gd"
## The two gates of the town (World & Levels tool, not shipped): the rath's broken inner
## gate and the Dusk Gate.
## Concept pack: docs/art/inspiration/2026-12-25-act4-hospice-last-lantern. Original work.


func _lm_broken_gate() -> void:
	## The rath's inner gate: the north drum stands, the south drum and the arch
	## came down across each other. The way through is a clear 4.2 m.
	var north := gp(-0.9, 6.0)
	KIT.prism(
		st, Transform3D(), north + Vector3(0, -1.0, 0), 3.05, 2.85, 1.9, 18, STONE_DARK, STONE_DARK
	)
	KIT.prism(st, Transform3D(), north, 2.85, 2.7, 9.4, 18, STONE, STONE_DARK)
	KIT.prism(
		st, Transform3D(), north + Vector3(0, 9.4, 0), 2.95, 2.95, 0.5, 18, ASHLAR, STONE_DARK
	)
	for k in range(9):
		if k in [3, 7]:
			continue
		var turn := Transform3D(Basis(Vector3.UP, TAU * k / 9.0), north + Vector3(0, 9.9, 0))
		KIT.box(st, turn, Vector3(0, 0.4, 2.62), Vector3(1.05, 0.8, 0.5), ASHLAR)
		KIT.box(st, turn, Vector3(0, 0.95, 2.62), Vector3(0.55, 0.35, 0.5), ASHLAR)
	for y in [2.4, 5.6]:
		for a in [0.3, 1.2]:
			var turn := Transform3D(Basis(Vector3.UP, a), north)
			KIT.box(st, turn, Vector3(0, y, 2.78), Vector3(0.14, 1.0, 0.1), OPENING)
	# The springing of the lost arch, still bonded into the drum.
	for k in range(5):
		var t := k * 0.24
		KIT.box(
			st,
			Transform3D(
				Basis(Vector3.RIGHT, -t),
				north + Vector3(0.6, 3.7 + 1.9 * sin(t), 2.7 + 1.9 * (1.0 - cos(t)))
			),
			Vector3.ZERO,
			Vector3(1.6, 0.52, 0.5),
			ASHLAR
		)
	# Pilgrim cloth where the Queen's banner hung.
	for k in range(4):
		var a := 0.55 + k * 0.22
		var turn := Transform3D(Basis(Vector3.UP, a), north + Vector3(0, 6.9, 0))
		var l := rng.randf_range(1.8, 3.0)
		_cloth(
			turn * Vector3(-0.28, 0, 2.86),
			turn * Vector3(0.28, 0, 2.86),
			turn * Vector3(0.22, -l, 2.98),
			turn * Vector3(-0.24, -l * 0.9, 2.96),
			[LINEN, Color(0.42, 0.11, 0.08, 0.0), CLOTHS[0], Color(0.12, 0.17, 0.3, 0.0)][k],
			turn.basis * Vector3.BACK
		)
	var south := Vector2(-0.6, -5.9)
	var stub := minf(2.4, float(d.call("cap_at", origin.x - 0.6, origin.y - 4.0)))
	var tops := []
	for k in range(17):
		tops.append(maxf(0.7, stub * (0.65 + 0.35 * sin(k * 1.9))))
	KIT.prism(
		st,
		Transform3D(),
		gp(south.x, south.y, -0.5),
		2.7,
		2.6,
		1.6,
		16,
		STONE,
		STONE_DARK,
		tops.slice(0, 17)
	)
	for k in range(330):
		var a := rng.randf() * TAU
		var r := 3.9 * sqrt(rng.randf())
		var p := south + Vector2(cos(a) * r * 1.2, sin(a) * r)
		if b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y) < 0.35:
			continue
		var s := rng.randf_range(0.12, 0.38)
		var lift := maxf(0.0, 1.5 * (1.0 - r / 4.0)) * rng.randf_range(0.4, 1.0)
		KIT.rubble(
			st,
			gp(p.x, p.y, lift),
			Vector3(s, s * 0.65, s * 0.8),
			Color(0.42, 0.39, 0.34, 0.25),
			rng
		)
	for k in range(70):
		var p := Vector2(rng.randf_range(-6, 6), rng.randf_range(-4.5, 4.5))
		var walk: float = b.field_at(b.sd_walk, origin.x + p.x, origin.y + p.y)
		if walk < -0.9:
			continue
		var s := rng.randf_range(0.08, 0.22)
		KIT.rubble(
			st, gp(p.x, p.y, 0.03), Vector3(s, s * 0.6, s), Color(0.4, 0.37, 0.32, 0.25), rng
		)


func _lm_dusk_gate() -> void:
	## The way on: a postern in the hall yard's wall, its leaves gone, half shut
	## with carts' timber and pales; watch lanterns this side, star-glass beyond.
	var z := -4.0
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(),
			s * 3.0 - 1.15,
			s * 3.0 + 1.15,
			z - 1.5,
			z + 1.5,
			-1.5,
			6.6,
			6.6,
			STONE,
			STONE_DARK
		)
		KIT.column(
			st,
			Transform3D(),
			s * 3.0 - 1.3,
			s * 3.0 + 1.3,
			z - 1.65,
			z + 1.65,
			6.6,
			6.9,
			6.9,
			ASHLAR,
			STONE_DARK
		)
		for m in [-0.8, 0.8]:
			KIT.box(
				st,
				Transform3D(),
				Vector3(s * 3.0 + m, 7.3, z + 1.2),
				Vector3(0.6, 0.8, 0.5),
				ASHLAR
			)
			KIT.box(
				st,
				Transform3D(),
				Vector3(s * 3.0 + m, 7.3, z - 1.2),
				Vector3(0.6, 0.8, 0.5),
				ASHLAR
			)
	# A pointed arch of voussoirs carrying a wall-walk.
	for s in [-1.0, 1.0]:
		for k in range(6):
			var t0 := k / 6.0
			var t1 := (k + 1) / 6.0
			var p := Vector3(s * 1.9 * (1.0 - t0 * t0), 3.1 + 1.7 * sin(t0 * PI * 0.5), z)
			var q := Vector3(s * 1.9 * (1.0 - t1 * t1), 3.1 + 1.7 * sin(t1 * PI * 0.5), z)
			for dz in [-1.1, -0.35, 0.4, 1.15]:
				KIT.beam(
					st,
					p + Vector3(0, 0.2, dz),
					q + Vector3(0, 0.2, dz),
					0.76,
					ASHLAR if dz > 1 else STONE
				)
	KIT.box(st, Transform3D(), Vector3(0, 5.75, z), Vector3(3.8, 0.9, 2.6), STONE)
	# The barricade, pulled aside: a stake horse each side of the way, and what else the
	# watch had to hand leaning on the gate.
	_stake_horse(Vector2(-3.0, -0.9), Vector2(-5.2, 0.5))
	_stake_horse(Vector2(2.4, 0.3), Vector2(4.6, -1.1))
	for k in range(3):
		var x := 2.45 + k * 0.42
		KIT.beam(st, gp(x, 1.7), gp(x + 0.12, 2.28, 2.3 - k * 0.35), 0.14, TIMBER)
	for s in [-1.0, 1.0]:
		# The watch lantern's post: its lamp is in the layout's lights.
		var px := -4.4 if s < 0 else 3.4
		KIT.beam(st, gp(px - s * 0.35, -2.4), gp(px - s * 0.35, -2.4, 2.85), 0.13, TIMBER)
		KIT.beam(st, gp(px - s * 0.4, -2.4, 2.75), gp(px + 0.1, -2.4, 2.78), 0.09, TIMBER)
		_lantern(gp(px, -2.4, 2.76))
	var wheel := Transform3D(Basis(Vector3.RIGHT, 1.25), gp(-2.75, 2.1, 0.62))
	for k in range(12):
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		KIT.beam(
			st,
			wheel * Vector3(cos(a0) * 0.6, 0, sin(a0) * 0.6),
			wheel * Vector3(cos(a1) * 0.6, 0, sin(a1) * 0.6),
			0.09,
			TIMBER
		)
		if k % 2 == 0:
			KIT.beam(
				st,
				wheel * Vector3.ZERO,
				wheel * Vector3(cos(a0) * 0.6, 0, sin(a0) * 0.6),
				0.05,
				TIMBER
			)


## Crossed, sharpened stakes through a beam: they stand on their own feet, so the horse can
## be dragged across the way. `from` and `to` are the beam's ends in local metres.
func _stake_horse(from: Vector2, to: Vector2) -> void:
	const BEAM_UP := 0.72
	var along := (to - from).normalized()
	var across := along.orthogonal()
	KIT.beam(st, gp(from.x, from.y, BEAM_UP), gp(to.x, to.y, BEAM_UP), 0.17, TIMBER)
	for k in range(6):
		var mid := from.lerp(to, 0.08 + k * 0.168)
		var side := across * (0.62 if k % 2 == 0 else -0.62)
		var foot := gp(mid.x + side.x, mid.y + side.y, -0.05)
		var through := gp(mid.x, mid.y, BEAM_UP) - foot
		var tip := foot + through * rng.randf_range(1.75, 2.1)
		KIT.beam(st, foot, tip, 0.11, TIMBER)
		KIT.beam(st, tip, tip + through.normalized() * 0.14, 0.05, STRAW)
