extends "res://tools/world/levels/dunkeel_buildings.gd"
## Dunkeel's gate at the bridge's end and the parapet on the gorge's lip (World &
## Levels tool, not shipped).
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.


func gatehouse(holder: Node, id: String, pos: Array) -> void:
	## Two drums on the gorge's lip and a timber fighting-gallery between them, the
	## portcullis hauled up. The right-hand drum has lost its top: a whole one would
	## hide the hero for eight metres of the lane behind it. The way through is open
	## to the sky and lies along the camera's line.
	begin_out(pos, 10.0)
	_drum(-4.4, 2.45, 7.6, 3)
	_drum(4.5, 2.3, 2.9, 11)
	for s in [-1.0, 1.0]:
		KIT.beam(st, Vector3(s * 1.95, -0.6, 0.6), Vector3(s * 1.95, 5.0, 0.6), 0.34, OAK)
		KIT.beam(st, Vector3(s * 1.95, -0.6, -0.6), Vector3(s * 1.95, 5.0, -0.6), 0.34, OAK)
		KIT.beam(st, Vector3(s * 1.95, 2.8, 0.6), Vector3(s * 0.9, 4.0, 0.6), 0.2, OAK)
	# The gallery: planked breast, a slit, a snowed pent roof.
	for z in [0.75, -0.75]:
		KIT.beam(st, Vector3(-2.3, 4.05, z), Vector3(2.3, 4.05, z), 0.26, OAK)
	for k in range(13):
		var x := -2.05 + k * 0.342
		var slit: bool = k in [4, 5, 6, 7, 8]
		box(Vector3(x, 4.3, 0.86), Vector3(0.32, 0.5, 0.07), vary(OAK))
		if slit:
			box(Vector3(x, 4.85, 0.86), Vector3(0.32, 0.3, 0.07), vary(OAK))
		else:
			box(Vector3(x, 4.7, 0.86), Vector3(0.32, 0.6, 0.07), vary(OAK))
	KIT.quad(
		glow(),
		Vector3(-0.85, 4.35, 0.78),
		Vector3(0.85, 4.35, 0.78),
		Vector3(0.85, 4.85, 0.78),
		Vector3(-0.85, 4.85, 0.78),
		PANE_HOT,
		Vector3.BACK
	)
	source("slit", Vector3(0, 4.62, 1.0))
	# No roof on it: one would hide the hero stepping into the yard.
	KIT.beam(st, Vector3(-2.3, 5.02, 0.86), Vector3(2.3, 5.02, 0.86), 0.14, OAK)
	KIT.beam(st, Vector3(-2.3, 4.75, -0.75), Vector3(2.3, 4.75, -0.75), 0.1, OAK)
	snow_roll(Vector3(-2.2, 5.1, 0.86), Vector3(2.2, 5.1, 0.86), 0.16)
	icicles(Vector3(-2.3, 3.95, 0.92), Vector3(2.3, 3.95, 0.92), 5.0, 0.4)
	# The portcullis, hauled up under the gallery.
	for k in range(8):
		var x := -1.55 + k * 0.443
		KIT.beam(st, Vector3(x, 3.3, 0.2), Vector3(x, 4.7, 0.2), 0.08, IRON)
		KIT.cone(st, Transform3D(), Vector3(x, 3.3, 0.2), 0.08, -0.24, 4, IRON)
	for y in [3.55, 3.95]:
		KIT.beam(st, Vector3(-1.75, y, 0.2), Vector3(1.75, y, 0.2), 0.09, IRON)
	# On the town side: hung before him it lit the hero as brightly as the ground.
	lantern(Vector3(1.6, 2.66, -1.3), "gate lantern")
	KIT.beam(st, Vector3(1.6, 2.66, -0.6), Vector3(1.6, 2.66, -1.35), 0.06, IRON)
	for s in [-1.0, 1.0]:
		_chain(Vector3(s * 1.8, 4.3, 0.95), Vector3(s * 1.65, 1.05, 5.6), 0.5)
	# The gate's cresset stands on the taller drum.
	_cresset(Vector3(-4.4, 8.0, 0.9))
	source("cresset", Vector3(-4.4, 9.1, 0.9))
	var node := finish(holder, "LM_%s" % id)
	for q in [["Left", -4.4, 2.4], ["Right", 4.5, 2.25]]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(q[1], 2.0, 0)
		b.add(node, body, "%sDrum" % q[0])
		var cs := CollisionShape3D.new()
		cs.shape = b.call("_cyl", q[2], 10.0)
		b.add(body, cs, "Shape")


func _drum(x: float, r: float, tall: float, seed_i: int) -> void:
	var t := Transform3D()
	KIT.prism(st, t, Vector3(x, -7.0, 0), r + 0.3, r + 0.25, 5.8, 18, TOWER, BLOCK)
	KIT.prism(st, t, Vector3(x, -1.2, 0), r + 0.25, r, tall + 1.2, 18, TOWER, BLOCK)
	KIT.prism(st, t, Vector3(x, tall - 0.35, 0), r + 0.02, r + 0.24, 0.35, 18, BLOCK, BLOCK)
	for k in range(18):
		var ang := TAU * (k + 0.5) / 18.0
		var out := Vector3(cos(ang), 0, sin(ang))
		var m := Transform3D(
			Basis(out.cross(Vector3.UP), Vector3.UP, -out), Vector3(x, tall, 0) + out * r
		)
		var tooth := 1.05 if k % 3 else 0.42
		if (k + seed_i) % 7 == 0:
			tooth = 0.55
		KIT.column(st, m, -0.45, 0.45, -0.22, 0.24, -0.02, tooth, tooth, TOWER, BLOCK)
	# Arrow loops with a watcher's light behind, looking down the bridge.
	for q in [[1.15, 1.7 if tall < 4.0 else 2.6, true], [1.75, 4.4, false], [0.75, 0.6, false]]:
		if float(q[1]) > tall - 1.0:
			continue
		var ang: float = q[0] if x < 0 else PI - float(q[0])
		var out := Vector3(cos(ang), 0, sin(ang))
		var m := Transform3D(
			Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(x, q[1], 0) + out * (r + 0.1)
		)
		_loop(m, q[2])


## The parapet on the gorge's lip: a rubble wall with a cope of flat stones, a
## little tumbled, following the ground.
func parapet(holder: Node, w: Array, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var tall: float = w[4]
	var mid := (a + c) * 0.5
	var len_m := a.distance_to(c)
	var out := Vector2((c - a).y, -(c - a).x).normalized()
	begin([mid.x, mid.y], [mid.x + out.x, mid.y + out.y])
	var n := maxi(int(len_m / 0.8), 2)
	for k in range(n):
		var x0 := lerpf(-len_m * 0.5, len_m * 0.5, float(k) / n)
		var x1 := lerpf(-len_m * 0.5, len_m * 0.5, float(k + 1) / n)
		var dip := (
			1.0
			- (
				0.3
				* smoothstep(
					0.5, 0.8, float(b.noise2.get_noise_2d((mid.x + x0) * 3.0, mid.y * 3.0)) + 0.4
				)
			)
		)
		var y0 := ground(x0, 0)
		var y1 := ground(x1, 0)
		KIT.column(
			st,
			Transform3D(),
			x0,
			x1 + 0.02,
			-0.3,
			0.3,
			minf(y0, y1) - 0.6,
			y0 + tall * dip,
			y1 + tall * dip,
			RUBBLE,
			BLOCK
		)
		if rng.randf() < 0.9:
			box(
				Vector3(
					(x0 + x1) * 0.5,
					(y0 + y1) * 0.5 + tall * dip + 0.07,
					rng.randf_range(-0.05, 0.05)
				),
				Vector3((x1 - x0) * rng.randf_range(0.8, 0.98), 0.16, 0.78),
				vary(BLOCK, 0.15),
				rng.randf_range(-0.06, 0.06)
			)
	finish(
		holder,
		"Wall_%02d" % i,
		box_shape(Vector3(len_m, tall + 1.2, 0.6)),
		Transform3D(Basis(), Vector3(0, tall * 0.4, 0))
	)
