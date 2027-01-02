extends "res://tools/world/levels/abbey_ponds_kit.gd"
## The causeway's stone edges, its sluice and rail, and what the sisters fished with in
## the east pond (World & Levels tool, not shipped). Laid out in layouts/abbey_ponds.py.
##
## References: monastic stew ponds with a dam between and a lifting board in a timber
## frame; eel stages on posts with willow baskets hung to dry. General form only. Original
## work.

const KERB := Color(0.25, 0.243, 0.225, 0.25)
const FOAM := Color(0.27, 0.285, 0.35, 0.0)

var ponds: Dictionary


func edges(holder: Node, place: Dictionary) -> void:
	ponds = place
	_revetment(holder)
	_rail_and_stakes(holder)
	_sluice_gate(holder)
	_stage(holder)
	_cot(holder)


## Where the water begins beside the causeway at plan y, straight from the pool's circles.
func rim(side: String, y: float) -> float:
	var out := -INF
	var s := -1.0 if side == "east" else 1.0
	for pl: Dictionary in b.z["pools"]:
		if pl["name"] != ponds[side]:
			continue
		for c: Array in pl["circles"]:
			var left := float(c[2]) * float(c[2]) - pow(y - float(c[1]), 2.0)
			if left > 0.0:
				out = maxf(out, s * float(c[0]) + sqrt(left))
	return s * out


func _revetment(holder: Node) -> void:
	var from: float = ponds["revetment"][0]
	var to: float = ponds["revetment"][1]
	for side: String in ["west", "east"]:
		var s := 1.0 if side == "east" else -1.0
		float_at(151.7, 199.0, 0.0)
		var y := from
		while y < to:
			var long := 0.42 + 1.1 * pow(rng.randf(), 1.6)
			# Measured along the rim, which swings in under the causeway's foot.
			var slant := (rim(side, y + 0.3) - rim(side, y)) / 0.3
			if is_nan(slant) or is_inf(slant) or absf(slant) > 4.0:
				y += 0.1
				continue
			var step := long / sqrt(1.0 + slant * slant)
			var mid := Vector2(rim(side, y + step * 0.5), y + step * 0.5)
			y += step + 0.03
			if is_inf(mid.x):
				continue
			var along := Vector3(slant, 0, -1.0).normalized()
			var out := Vector3(1, 0, slant).normalized() * s
			var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
			var c := Vector3(mid.x - 151.7, 0, 199.0 - mid.y)
			var land := c - out * 0.45
			var top := maxf(float(b.h_at(land.x + 151.7, 199.0 - land.z)) - level, 0.26) + 0.0
			var slid: bool = ponds["slips"][side].any(
				func(q: Array) -> bool: return mid.y > q[0] and mid.y < q[1]
			)
			if slid:
				_slid_stone(c + out * rng.randf_range(0.35, 0.95), turn, long)
				continue
			_edge_stones(c, out, turn, [long, top])
		close(holder, "Revetment_" + side, side == "east")


func _edge_stones(c: Vector3, out: Vector3, turn: Basis, size: Array) -> void:
	var long: float = size[0]
	var top: float = size[1]
	var tone := vary(KERB.lerp(MOSSED, maxf(0.0, rng.randfn(0.1, 0.3))), 0.2)
	top += rng.randfn(0, 0.035)
	var high := 0.26
	var lean := Basis.from_euler(Vector3(rng.randfn(0, 0.04), 0, rng.randfn(0, 0.03)))
	var at := c + out * rng.randf_range(-0.04, 0.05) + Vector3.UP * (top - high * 0.5)
	_sett(
		Transform3D(turn * lean, at), Vector3(long * 1.13, high, rng.randf_range(0.42, 0.82)), tone
	)
	# The courses under it, each a hand further out, green where they are always wet.
	for k in range(2):
		var y := top - high - 0.13 - k * 0.24
		var shift := Vector3.UP * y + out * (0.14 + 0.12 * k) + turn.x * rng.randfn(0, 0.12)
		var wet := dim(tone.lerp(MOSSED, 0.35 + 0.3 * k), 0.78 - 0.15 * k)
		var span := long * rng.randf_range(0.82, 1.0)
		_sett(Transform3D(turn, c + shift), Vector3(span, 0.25, 0.6), wet)


func _slid_stone(at: Vector3, turn: Basis, long: float) -> void:
	var tip := Basis.from_euler(
		Vector3(rng.randf_range(-0.55, 0.5), rng.randfn(0, 0.5), rng.randf_range(-0.35, 0.35))
	)
	at.y = rng.randf_range(-0.02, 0.1)
	var size := Vector3(long * 1.1, 0.24, 0.7)
	_sett(Transform3D(turn * tip, at), size, vary(dim(KERB, 0.9).lerp(MOSSED, 0.25), 0.14))


func _rail_and_stakes(holder: Node) -> void:
	float_at(154.0, 200.0, 0.0)
	var local := func(x: float, y: float, h: float) -> Vector3:
		return Vector3(x - 154.0, h, 200.0 - y)
	# Posts at uneven strides; a rail from each to the next where both still hold.
	var y: float = ponds["rail"][0]
	var last := Vector3.ZERO
	var n := 0
	while y < float(ponds["rail"][1]):
		var x := rim("east", y) + 0.12
		var tall := rng.randf_range(1.02, 1.16)
		var lean := Vector3(rng.randf_range(0.0, 0.16), 0, rng.randfn(0, 0.06))
		if n == 3:
			tall = 0.62  # snapped off
		if n == 6:
			lean = Vector3(0.5, -0.1, 0.12)
		var head: Vector3 = local.call(x, y, tall) + lean
		KIT.beam(st, local.call(x, y, -0.4), head, 0.12, vary(SILVERED, 0.15))
		if n in [1, 2, 5]:
			var droop := Vector3(0, rng.randfn(0, 0.03) - 0.12, 0)
			var over := (head - last).normalized() * 0.16
			KIT.beam(st, last - over - Vector3(0, 0.12, 0), head + over + droop, 0.085, SILVERED)
		last = head
		y += rng.randf_range(1.15, 1.75)
		n += 1
	# One rail hangs by its near end, one floats.
	var hung := ponds["rail"][0] + 4.6 as float
	var x0 := rim("east", hung)
	KIT.beam(
		st, local.call(x0 + 0.1, hung, 0.72), local.call(x0 + 0.9, hung + 1.5, 0.0), 0.085, SILVERED
	)
	KIT.beam(
		st,
		local.call(x0 + 1.1, hung + 2.0, 0.03),
		local.call(x0 + 1.5, hung + 3.8, 0.03),
		0.085,
		SILVERED
	)
	for q: Array in ponds["stakes"]:
		var s := 1.0 if q[0] == "east" else -1.0
		var x := rim(q[0], q[1]) + s * float(q[2])
		var tilt := Vector3(rng.randfn(0, 0.08), 0, rng.randfn(0, 0.08))
		var head: Vector3 = local.call(x, q[1], float(q[3])) + tilt
		KIT.beam(st, local.call(x, q[1], -0.4), head, 0.17, vary(dim(SILVERED, 0.85), 0.15))
		for k in range(3):  # an old rope still round it
			var at := head - Vector3(0, 0.2 + k * 0.055, 0)
			KIT.prism(st, Transform3D(Basis(), at), Vector3.ZERO, 0.13, 0.13, 0.045, 7, ROPE, ROPE)
	close(holder, "Rail")


func _sluice_gate(holder: Node) -> void:
	## West in, under the causeway's capstones, and out east through a board lifted in its
	## frame. It still runs: the one thing that moves here.
	var y: float = ponds["sluice"]
	begin(151.7, y, null, 0.0)
	opens = false
	for k in range(9):
		var c := on_ground(-2.4 + k * 0.6, 0.0, 0.0)
		box(Transform3D(), c, Vector3(0.56, 0.12, 1.1), vary(dim(DRESSED, 0.72), 0.2))
	close(holder, "SluiceSill", false)
	float_at(rim("east", y), y, 0.0)
	var wet := dim(KERB.lerp(MOSSED, 0.4), 0.72)
	for s: float in [-1.0, 1.0]:
		for k in range(3):
			var c := Vector3(0.1 + 0.1 * (2 - k), -0.1 + k * 0.28, s * (1.02 + rng.randfn(0, 0.02)))
			var size := Vector3(1.35 - 0.14 * k, 0.28, 0.58)
			_sett(Transform3D(Basis(), c), size, vary(wet.lerp(KERB, k * 0.4), 0.1))
		KIT.beam(st, Vector3(0.3, -0.5, s * 0.72), Vector3(0.3, 1.5, s * 0.72), 0.2, SILVERED)
		KIT.beam(st, Vector3(0.95, 0.1, s * 0.78), Vector3(0.34, 1.0, s * 0.72), 0.12, SILVERED)
	# The mouth of the culvert, black, under a long lintel.
	box(Transform3D(), Vector3(-0.1, 0.1, 0), Vector3(0.3, 0.62, 1.5), DARK)
	_sett(Transform3D(Basis(), Vector3(-0.05, 0.5, 0)), Vector3(0.6, 0.24, 1.7), KERB)
	# Head beam, and the board hung from it by a stem full of peg holes.
	KIT.beam(st, Vector3(0.3, 1.46, -1.05), Vector3(0.3, 1.5, 1.05), 0.21, vary(SILVERED, 0.1))
	for k in range(4):
		var c := Vector3(0.42, 0.62 + k * 0.17, rng.randfn(0, 0.015))
		box(Transform3D(), c, Vector3(0.07, 0.16, 1.26), vary(dim(SILVERED, 0.72), 0.14))
	for z: float in [-0.45, 0.45]:
		box(Transform3D(), Vector3(0.47, 0.87, z), Vector3(0.05, 0.62, 0.1), IRON)
	box(Transform3D(), Vector3(0.45, 1.35, 0), Vector3(0.09, 1.2, 0.15), dim(SILVERED, 1.1))
	for k in range(4):
		box(Transform3D(), Vector3(0.5, 1.2 + k * 0.17, 0), Vector3(0.01, 0.05, 0.05), DARK)
	KIT.beam(st, Vector3(0.46, 1.66, -0.24), Vector3(0.46, 1.64, 0.24), 0.05, IRON)
	# Water under the board: a smooth tongue, broken into threads, foam where it lands.
	for k in range(11):
		var z := -0.55 + k * 0.11
		var reach := 0.85 + 0.25 * rng.randf()
		var tone := vary(dim(FOAM, 1.1), 0.25)
		var p := Vector3(0.1, 0.3, z)
		var q := Vector3(reach * 0.7, 0.22, z + rng.randfn(0, 0.02))
		var r := Vector3(reach, -0.02, z * 1.1)
		var w := Vector3(0, 0, 0.05)
		KIT.quad(st, p - w, p + w, q + w, q - w, tone, Vector3.UP)
		KIT.quad(st, q - w, q + w, r + w, r - w, dim(tone, 1.1), Vector3(1, 0.6, 0))
	for k in range(80):
		var a := rng.randfn(0, 0.5)
		var far := 0.95 + absf(rng.randfn(0, 0.75))
		var c := Vector3(0.2 + cos(a) * far, 0.022, sin(a) * far * 1.1)
		var r := rng.randf_range(0.02, 0.062) * (1.3 - 0.3 * far)
		if r > 0.015:
			KIT.prism(st, Transform3D(), c, r * 1.4, r, 0.012, 6, FOAM, vary(FOAM, 0.25))
	close(holder, "SluiceGate")
	# Where it goes in, a rack of bars keeps the weed out.
	float_at(rim("west", y), y, 0.0)
	for s: float in [-1.0, 1.0]:
		_sett(Transform3D(Basis(), Vector3(0, 0.3, s * 0.95)), Vector3(0.9, 0.5, 0.55), KERB)
		KIT.beam(st, Vector3(-0.3, -0.4, s * 0.62), Vector3(-0.3, 0.85, s * 0.62), 0.15, SILVERED)
	KIT.beam(st, Vector3(-0.3, 0.74, -0.8), Vector3(-0.3, 0.72, 0.8), 0.13, SILVERED)
	for k in range(6):
		var z := -0.45 + k * 0.18
		KIT.beam(st, Vector3(-0.32, -0.3, z), Vector3(-0.3, 0.7, z), 0.045, dim(SILVERED, 0.7))
	close(holder, "SluiceRack", false)


func _stage(holder: Node) -> void:
	## The eel house: a fishing stage on posts, baskets hung to dry, its walk broken.
	var q: Dictionary = ponds["stage"]
	var tilt := Basis(Vector3.BACK, -0.035) * Basis(Vector3.RIGHT, 0.03)
	float_at(q["pos"][0], q["pos"][1], q["yaw"], 0.0, tilt)
	const DECK := 0.78
	for x: float in [-2.0, -0.1, 1.95]:
		for z: float in [-1.35, 1.35]:
			var head := 2.75 if x > -1.0 and z > 0.0 else DECK + 0.05
			var foot := Vector3(x + rng.randfn(0, 0.05), -0.6, z + rng.randfn(0, 0.05))
			KIT.beam(st, foot, Vector3(x, head, z), 0.2, vary(SILVERED, 0.16))
	for z: float in [-1.35, 1.35]:
		KIT.beam(st, Vector3(-2.2, DECK - 0.12, z), Vector3(2.2, DECK - 0.12, z), 0.18, SILVERED)
	KIT.beam(st, Vector3(-2.0, 0.05, 1.35), Vector3(-0.1, DECK - 0.1, 1.35), 0.11, SILVERED)
	KIT.beam(st, Vector3(1.95, 0.05, 1.35), Vector3(1.95, DECK - 0.1, -1.35), 0.11, SILVERED)
	for k in range(17):
		if k == 11:
			continue
		var x := -2.15 + k * 0.27
		var z0 := -1.5 - rng.randf() * 0.16
		var z1 := 1.5 + rng.randf() * 0.2
		plank(Vector3(x, DECK, z0), Vector3(x, DECK, z1), 0.24, 0.07, vary(SILVERED, 0.22))
	_eel_hut(DECK)
	# The drying pole, with five baskets of uneven length, mouths down.
	KIT.beam(st, Vector3(-0.35, 2.62, 1.35), Vector3(2.3, 2.7, 1.35), 0.12, SILVERED)
	for k in range(5):
		var x := 0.2 + k * 0.4 + rng.randfn(0, 0.03)
		var long := rng.randf_range(1.0, 1.35)
		var hang := Vector3(x, 2.5 - long * 0.5 - rng.randf() * 0.15, 1.42)
		var swing := Basis(Vector3.BACK, PI + rng.randfn(0, 0.07))
		eel_basket(Transform3D(swing, hang), long)
		KIT.beam(st, Vector3(x, 2.66, 1.38), hang + Vector3(0, long * 0.5, 0), 0.025, ROPE)
	eel_basket(
		Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 1.57), Vector3(1.4, 1.02, 0.3)),
		1.2
	)
	# The walk to the bank: three strides of it left, one plank trailing.
	for z: float in [-2.9, -4.5]:
		for x: float in [-0.45, 0.45]:
			KIT.beam(st, Vector3(x, -0.5, z), Vector3(x, 0.95, z), 0.14, vary(SILVERED, 0.15))
		KIT.beam(st, Vector3(-0.6, 0.66, z), Vector3(0.6, 0.66, z), 0.12, SILVERED)
	for x: float in [-0.28, 0.02, 0.31]:
		var end := -2.95 if x > 0.2 else -4.6
		plank(Vector3(x, 0.77, -1.3), Vector3(x, 0.76, end), 0.27, 0.06, vary(SILVERED, 0.2))
	plank(Vector3(0.35, 0.7, -3.1), Vector3(0.7, 0.0, -4.9), 0.27, 0.06, SILVERED)
	close(holder, "EelStage")


func _eel_hut(deck: float) -> void:
	var home := xf
	# Woven walls: rods in and out of stakes.
	for w: Array in [
		[Vector3(-2.05, deck, -1.3), Vector3(-0.2, deck, -1.3)],
		[Vector3(-2.05, deck, -1.3), Vector3(-2.05, deck, 0.45)],
		[Vector3(-0.2, deck, -1.3), Vector3(-0.2, deck, 0.45)],
		[Vector3(-2.05, deck, 0.45), Vector3(-1.35, deck, 0.45)]
	]:
		var a: Vector3 = w[0]
		var c: Vector3 = w[1]
		var out := (c - a).normalized().cross(Vector3.UP)
		for k in range(5):
			var p := a.lerp(c, k / 4.0)
			KIT.beam(st, p, p + Vector3(0, 1.5, 0), 0.07, OAK)
		for k in range(11):
			var lift := Vector3(0, 0.08 + k * 0.135, 0) + out * (0.03 if k % 2 else -0.03)
			KIT.beam(st, a + lift, c + lift, 0.12, vary(dim(REED, 0.95), 0.22))
	box(Transform3D(), Vector3(-1.1, deck + 0.7, -0.4), Vector3(1.6, 1.4, 1.4), DARK)
	xf = home * Transform3D(Basis(), Vector3(-1.12, 0, -0.42))
	# old_thatch works in the piece's own frame, so the roof is drawn and then carried over.
	var whole := st
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var holes := [[0.3, 0.8, 0.09]] if s > 0.0 else []
		var o := {"half": 1.2, "deep": 0.95, "low": deck + 1.5, "high": deck + 2.55}
		o.merge({"side": s, "holes": holes})
		old_thatch(o)
	ridge_roll(1.2, deck + 2.55)
	whole.append_from(st.commit(), 0, Transform3D(Basis(), Vector3(-1.12, 0, -0.42)))
	st = whole
	xf = home


func _cot(holder: Node) -> void:
	## The sisters' flat-bowed cot, sunk by the stern, still tied to the causeway.
	var q: Dictionary = ponds["boat"]
	var tilt := Basis(Vector3.BACK, 0.17) * Basis(Vector3.RIGHT, 0.16)
	float_at(q["pos"][0], q["pos"][1], q["yaw"], 0.1, tilt)
	const HALF := 2.3
	var lines := []  # from the keel up: three strakes a side
	for k in range(11):
		var u := k / 5.0 - 1.0
		var wide := 0.78 * (1.0 - 0.72 * pow(absf(u), 2.4))
		var rise := 0.28 * u * u
		var row := []
		for j: Array in [[0.0, 0.0], [0.62, 0.02], [0.84, 0.24], [0.95, 0.44], [1.0, 0.64]]:
			row.append(Vector3(u * HALF, j[1] + rise, j[0] * wide))
		lines.append(row)
	for k in range(10):
		for j in range(4):
			if k in [6, 7] and j == 3:
				continue  # stove in
			for s: float in [-1.0, 1.0]:
				var f := Vector3(1, 1, s)
				var p: Vector3 = lines[k][j] * f
				var r: Vector3 = lines[k + 1][j] * f
				var r1: Vector3 = lines[k + 1][j + 1] * f
				var p1: Vector3 = lines[k][j + 1] * f
				var tone := vary(dim(SILVERED, 1.0 + 0.16 * (j % 2)), 0.1)
				var out := Vector3(0, -0.6, s)
				KIT.quad(st, p, r, r1, p1, tone, out)
				var inner := Vector3(0, 0.015, -0.04 * s)
				KIT.quad(st, p + inner, r + inner, r1 + inner, p1 + inner, dim(tone, 0.85), -out)
	for k in range(10):
		for s: float in [-1.0, 1.0]:
			if k in [6, 7]:
				continue
			var f := Vector3(1, 1, s)
			KIT.beam(st, lines[k][4] * f, lines[k + 1][4] * f, 0.09, dim(SILVERED, 1.12))
	for k: int in [2, 5, 8]:
		var half: float = lines[k][3].z
		var at: Vector3 = lines[k][3]
		plank(Vector3(at.x, at.y, -half), Vector3(at.x, at.y, half), 0.26, 0.06, SILVERED)
	for s: float in [-1.0, 1.0]:
		var wide: float = lines[0][4].z
		box(Transform3D(), Vector3(s * HALF, 0.62, 0), Vector3(0.07, 0.62, wide * 2.0), SILVERED)
	# Her oar, half out over the side.
	KIT.beam(st, Vector3(-0.7, 0.45, -0.2), Vector3(0.9, 0.95, 1.5), 0.07, dim(SILVERED, 1.1))
	close(holder, "Cot")
