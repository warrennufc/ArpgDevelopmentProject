extends "res://tools/world/levels/kilfarrow_buildings.gd"
## The town's stone works (World & Levels tool, not shipped): Kilfarrow's gate
## tower and walls, the plank bridge, the townsmen's tower house, the burnt house,
## the precinct wall, the barred alms gate and the abbey church. The gate and the
## town wall open while they stand between the camera and the hero (opens = true).
##
## References: Fethard's town wall, Blossom's Gate and the King's Castle at
## Kilmallock, Ross Errilly friary. Original work.

const SILVER_OAK := Color(0.5, 0.47, 0.43, 0.0)
const PALE := Color(0.36, 0.35, 0.345, 1.0)
const DARK_WALL := Color(0.25, 0.245, 0.25, 1.0)
## Alpha 0.05: the shader paints it as the bed of a cut wall (town_stone.gdshaderinc).
const CORE := Color(0.14, 0.13, 0.13, 0.05)
const SECTION_TONE := Color(0.14, 0.13, 0.13, 0.25)
## Half width of the way through the gate, and where its arch springs.
const GATE_HALF := 1.95
const GATE_SPRING := 2.35
const STUMP := 1.12
## Where the cut stops on the far side of the gate's passage: over the vault's spring.
const GATE_FAR := 3.9


## Irish stepped battlements along local x, standing on y.
func battlements(t: Transform3D, long: float, y: float, thick := 0.42, pitch := 1.9) -> void:
	box(t, Vector3(0, y + 0.22, 0), Vector3(long, 0.5, thick), DARK_WALL)
	var n := maxi(int(long / pitch), 2)
	for k in range(n):
		if rng.randf() < 0.07:
			continue
		var x := lerpf(-long * 0.5, long * 0.5, (k + 0.5) / n)
		var w := long / n * 0.62
		box(t, Vector3(x, y + 0.75, 0), Vector3(w, 0.6, thick), vary(DARK_WALL, 0.12))
		if rng.randf() < 0.86:
			box(t, Vector3(x, y + 1.2, 0), Vector3(w * 0.52, 0.34, thick), vary(DARK_WALL, 0.12))
			box(t, Vector3(x, y + 1.4, 0), Vector3(w * 0.58, 0.08, thick + 0.08), DRESSED)
		for s in [-1.0, 1.0]:
			box(
				t,
				Vector3(x + s * w * 0.39, y + 1.08, 0),
				Vector3(w * 0.25, 0.08, thick + 0.08),
				DRESSED
			)


## The curve of a round-headed arch, left to right: points from the wall's foot line.
func arch_line(half: float, spring: float, rise: float, n := 12) -> Array:
	var out := []
	for k in range(n + 1):
		var a := PI * (1.0 - float(k) / n)
		out.append(Vector2(cos(a) * half, spring + sin(a) * rise))
	return out


## A wall face with an archway through it, dressed with voussoirs.
func arch_face(t: Transform3D, size: Array, arch: Array, tone: Color) -> void:
	var wide: float = size[0]
	var y0: float = size[1]
	var y1: float = size[2]
	var first: Vector2 = arch[0]
	var last: Vector2 = arch[arch.size() - 1]
	_patch(t, -wide * 0.5, first.x, y0, y1, tone)
	_patch(t, last.x, wide * 0.5, y0, y1, tone)
	for k in range(arch.size() - 1):
		var p: Vector2 = arch[k]
		var q: Vector2 = arch[k + 1]
		KIT.quad(
			st,
			t * Vector3(p.x, p.y, 0),
			t * Vector3(q.x, q.y, 0),
			t * Vector3(q.x, y1, 0),
			t * Vector3(p.x, y1, 0),
			tone,
			t.basis.z
		)
		var mid := (p + q) * 0.5
		var along := (q - p).normalized()
		var turn := t * Transform3D(Basis(Vector3.BACK, along.angle()), Vector3(mid.x, mid.y, 0.02))
		box(
			turn,
			Vector3(0, 0.2, 0),
			Vector3(p.distance_to(q) + 0.03, 0.4, 0.16),
			vary(DRESSED, 0.14)
		)
	var y := first.y - 0.17
	var i := 0
	while y > maxf(y0, -0.2):
		for s in [-1.0, 1.0]:
			var w := 0.52 if i % 2 else 0.34
			box(
				t,
				Vector3(s * (absf(first.x) + w * 0.5), y, 0.02),
				Vector3(w, 0.32, 0.16),
				vary(DRESSED, 0.14)
			)
		y -= 0.34
		i += 1


## The way through a wall of depth `deep`: two sides and a vault.
func arch_tunnel(arch: Array, deep: float, tone: Color) -> void:
	var z := deep * 0.5
	var pts := arch.duplicate()
	pts.push_front(Vector2(arch[0].x, -1.0))
	pts.push_back(Vector2(arch[arch.size() - 1].x, -1.0))
	for k in range(pts.size() - 1):
		var p: Vector2 = pts[k]
		var q: Vector2 = pts[k + 1]
		KIT.quad(
			st,
			Vector3(p.x, p.y, z),
			Vector3(q.x, q.y, z),
			Vector3(q.x, q.y, -z),
			Vector3(p.x, p.y, -z),
			tone,
			Vector3(0, 1.4, 0) - Vector3((p.x + q.x) * 0.5, (p.y + q.y) * 0.5, 0)
		)


## Closes a wall that opens, just under the lowest cut, so no ground shows inside it.
func stump(x0: float, x1: float, z0: float, z1: float) -> void:
	KIT.quad(
		st,
		Vector3(x0, STUMP, z0),
		Vector3(x1, STUMP, z0),
		Vector3(x1, STUMP, z1),
		Vector3(x0, STUMP, z1),
		CORE,
		Vector3.UP
	)


func string_course(half: Vector2, y: float) -> void:
	for s in [-1.0, 1.0]:
		box(
			Transform3D(),
			Vector3(0, y, s * half.y),
			Vector3(half.x * 2.0 + 0.2, 0.16, 0.18),
			DRESSED
		)
		box(
			Transform3D(),
			Vector3(s * half.x, y, 0),
			Vector3(0.18, 0.16, half.y * 2.0 + 0.2),
			DRESSED
		)


func parapet_round(half: Vector2, y: float) -> void:
	battlements(Transform3D(Basis(), Vector3(0, 0, half.y - 0.2)), half.x * 2.0, y)
	battlements(Transform3D(Basis(), Vector3(0, 0, -half.y + 0.2)), half.x * 2.0, y)
	for s in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * (half.x - 0.2), 0, 0))
		battlements(t, half.y * 2.0 - 0.8, y)
	KIT.quad(
		st,
		Vector3(-half.x, y, -half.y),
		Vector3(half.x, y, -half.y),
		Vector3(half.x, y, half.y),
		Vector3(-half.x, y, half.y),
		DRESSED * Color(0.6, 0.6, 0.6, 1),
		Vector3.UP
	)


# --- the gate and the town wall --------------------------------------------------


func town_gate(holder: Node, id: String, pos: Array) -> void:
	begin(pos[0], pos[1])
	opens = true
	var half := Vector2(4.2, 3.5)
	var top := 9.6
	var arch := arch_line(GATE_HALF, GATE_SPRING, 1.45)
	var south := frame(Vector3(0, 0, half.y), Vector3.BACK)
	var north := frame(Vector3(0, 0, -half.y), Vector3.FORWARD)
	arch_face(south, [half.x * 2.0, -3.0, top], arch, PALE)
	arch_face(north, [half.x * 2.0, -3.0, top], arch, PALE)
	arch_tunnel(arch, half.y * 2.0, WALL)
	for s in [-1.0, 1.0]:
		var side := frame(Vector3(s * half.x, 0, 0), Vector3(s, 0, 0))
		# Over the town wall only: the wall stands against the tower lower down. None on
		# the west side: nobody sees it, and its slot showed through the bed of the cut.
		var cuts := [[-0.18, 0.18, [[6.2, 7.3, "lit_loop"]]]] if s > 0.0 else []
		face(side, half.y * 2.0, -3.0, top, PALE, cuts)
		stump(minf(s * GATE_HALF, s * half.x), maxf(s * GATE_HALF, s * half.x), -half.y, half.y)
	for spec in [[-2.6, 5.4, "loop"], [2.3, 5.6, "lit_loop"], [0.0, 7.2, "loop"]]:
		for t: Transform3D in [south, north]:
			opening(
				t * Transform3D(Basis(), Vector3(spec[0], 0, 0.31)),
				[-0.15, 0.15, spec[1], spec[1] + 1.05],
				PALE,
				spec[2]
			)
	_quoins(half.x, half.y, top)
	string_course(half, 4.7)
	string_course(half, top)
	parapet_round(half, top)
	_watch_deck(half, top)
	# The machicolation over the arch, on four corbels; the town's stone under it.
	box(south, Vector3(0, top + 0.2, 0.5), Vector3(3.4, 2.0, 0.9), DARK_WALL)
	for x in [-1.4, -0.47, 0.47, 1.4]:
		box(south, Vector3(x, top - 0.95, 0.42), Vector3(0.3, 0.3, 0.8), DRESSED)
		box(south, Vector3(x, top - 1.2, 0.25), Vector3(0.3, 0.3, 0.46), DRESSED)
	box(south, Vector3(-0.0, 5.75, 0.05), Vector3(1.1, 1.15, 0.12), DRESSED)
	box(south, Vector3(0, 5.75, 0.13), Vector3(0.14, 0.8, 0.06), DRESSED * Color(0.7, 0.7, 0.7, 1))
	box(south, Vector3(0, 5.9, 0.13), Vector3(0.6, 0.14, 0.06), DRESSED * Color(0.7, 0.7, 0.7, 1))
	_gate_leaves()
	# The porter's lamp hangs low on the passage wall: it still burns in view when
	# the tower opens above it.
	var hook := Vector3(-GATE_HALF + 0.34, 1.5, 0.6)
	KIT.beam(st, hook - Vector3(0.4, 0, 0), hook, 0.05, IRON * 1.6)
	lantern(hook, "gate_lantern")
	var w := half.x - GATE_HALF
	var centre := Vector3(GATE_HALF + w * 0.5, 2.4, 0)
	var size := Vector3(w, 7.0, half.y * 2.0)
	var node := finish(
		holder, "LM_" + id, slab(size), Transform3D(Basis(), centre * Vector3(-1, 1, 1))
	)
	block(node, "ShapeEast", centre, size)
	open_as_gate(node, half, top + 1.5)
	_gate_cresset(holder, pos, half.y)


## The watch's deck: big flags laid to fall outward, a hatch, and what the townsmen
## would drop on whoever comes. Nothing stands above the parapet, where the cut starts.
func _watch_deck(half: Vector2, top: float) -> void:
	var inner := half - Vector2(0.62, 0.62)
	var z := -inner.y
	while z < inner.y - 0.2:
		var deep := minf(rng.randf_range(0.7, 1.0), inner.y - z)
		var x := -inner.x - rng.randf_range(0.0, 0.5)
		while x < inner.x:
			var x0 := maxf(x, -inner.x)
			x += rng.randf_range(0.8, 1.5)
			var x1 := minf(x, inner.x)
			if x1 - x0 < 0.12:
				continue
			var t := Transform3D(
				Basis(Vector3.BACK, rng.randf_range(-0.012, 0.012)),
				Vector3((x0 + x1) * 0.5, top + 0.07, z + deep * 0.5)
			)
			var size := Vector3(x1 - x0 - 0.05, rng.randf_range(0.07, 0.11), deep - 0.05)
			box(t, Vector3(), size, vary(dim(DRESSED, 0.62), 0.24))
		z += deep
	var hatch := Transform3D(Basis(Vector3.UP, 0.05), Vector3(1.9, top + 0.12, -1.5))
	box(hatch, Vector3(0, 0.03, 0), Vector3(1.3, 0.14, 1.2), GREY_OAK * Color(0.7, 0.7, 0.7, 1))
	for k in range(5):
		box(hatch, Vector3(-0.46 + k * 0.23, 0.12, 0), Vector3(0.21, 0.06, 1.05), vary(OAK, 0.3))
	for s: float in [-0.35, 0.35]:
		box(hatch, Vector3(0, 0.16, s), Vector3(1.15, 0.03, 0.08), IRON)
	for k in range(26):
		var low := k < 17
		var spread := 0.62 if low else 0.36
		var at := Vector3(-2.7, top + (0.22 if low else 0.44), 1.75)
		at += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * spread
		KIT.rock(st, at, Vector3(0.17, 0.14, 0.16), vary(dim(DRESSED, 0.8), 0.25), rng)
	# Sheaves of darts leaning on the parapet, a pail of pitch, a bench.
	for k in range(9):
		var foot := Vector3(-0.6 + k * 0.09, top + 0.1, -2.35 + rng.randf_range(-0.08, 0.08))
		KIT.beam(st, foot, foot + Vector3(rng.randf_range(-0.12, 0.12), 1.2, -0.42), 0.035, OAK)
	KIT.prism(st, Transform3D(), Vector3(0.6, top + 0.1, 1.9), 0.2, 0.24, 0.42, 9, GREY_OAK, NIGHT)
	box(Transform3D(), Vector3(-2.9, top + 0.42, -1.2), Vector3(0.36, 0.07, 1.7), GREY_OAK)
	for s: float in [-0.65, 0.65]:
		box(Transform3D(), Vector3(-2.9, top + 0.22, -1.2 + s), Vector3(0.3, 0.36, 0.1), OAK)


## The whole piece opens as one (section.gdshaderinc): a level cut sinks through it
## as the hero comes near, and stops at GATE_FAR on the far side of the passage.
func open_as_gate(node: Node, half: Vector2, height: float) -> void:
	var mi := node.get_node("Mesh") as MeshInstance3D
	mi.set_instance_shader_parameter("gate_half", half)
	mi.set_instance_shader_parameter("gate_height", height)
	mi.set_instance_shader_parameter("gate_way", GATE_HALF)
	mi.set_instance_shader_parameter("gate_far", GATE_FAR)


## The town's fire before its gate, the first light a traveller sees. It stands on
## its own foot, so it never hangs in the air when the tower opens behind it.
func _gate_cresset(holder: Node, pos: Array, front: float) -> void:
	begin(pos[0] - 3.1, pos[1] - front - 0.75)
	var fire_at := Vector3(0, 3.1, 0)
	KIT.beam(st, Vector3(0, -0.4, 0), fire_at - Vector3(0, 0.45, 0), 0.13, OAK)
	for a in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var foot := Vector3(cos(a), 0, sin(a)) * 0.5
		KIT.beam(st, foot - Vector3(0, 0.2, 0), Vector3(0, 0.8, 0), 0.09, OAK)
	KIT.prism(st, Transform3D(), fire_at - Vector3(0, 0.5, 0), 0.16, 0.36, 0.5, 8, IRON * 1.5, CHAR)
	source("gate_cresset", fire_at)
	finish(holder, "GateCresset")


## The oak leaves thrown back against the passage walls, and the raised harrow.
func _gate_leaves() -> void:
	for s in [-1.0, 1.0]:
		var x: float = s * (GATE_HALF - 0.12)
		for k in range(8):
			box(
				Transform3D(),
				Vector3(x, 1.5, -2.9 + k * 0.23),
				Vector3(0.1, 2.9, 0.215),
				vary(OAK.lerp(GREY_OAK, 0.35))
			)
		for y in [0.55, 1.5, 2.45]:
			box(Transform3D(), Vector3(x - s * 0.07, y, -2.1), Vector3(0.04, 0.1, 1.8), IRON * 1.4)
	for k in range(9):
		var x := lerpf(-GATE_HALF + 0.2, GATE_HALF - 0.2, k / 8.0)
		box(Transform3D(), Vector3(x, 3.35, 2.9), Vector3(0.1, 0.9, 0.1), IRON * 1.5)
		KIT.cone(
			st,
			Transform3D(Basis(Vector3.RIGHT, PI), Vector3(x, 2.92, 2.9)),
			Vector3(),
			0.07,
			0.2,
			4,
			IRON
		)
	box(Transform3D(), Vector3(0, 3.3, 2.9), Vector3(GATE_HALF * 2.0, 0.1, 0.08), IRON * 1.5)


func town_wall(holder: Node, w: Array, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var long := a.distance_to(c)
	var mid := (a + c) * 0.5
	begin(mid.x, mid.y)
	opens = true
	var top: float = w[4]
	var half := Vector2(long * 0.5, 0.9)
	for s in [-1.0, 1.0]:
		# Cut into bays, so the top line wanders as old walls do.
		var t := frame(Vector3(0, 0, s * half.y), Vector3(0, 0, s))
		face(t, long, -3.0, top, DARK_WALL)
		face(frame(Vector3(s * half.x, 0, 0), Vector3(s, 0, 0)), 1.8, -3.0, top, DARK_WALL)
	stump(-half.x, half.x, -half.y, half.y)
	battlements(Transform3D(Basis(), Vector3(0, 0, half.y - 0.2)), long, top)
	KIT.quad(
		st,
		Vector3(-half.x, top, -half.y),
		Vector3(half.x, top, -half.y),
		Vector3(half.x, top, half.y),
		Vector3(-half.x, top, half.y),
		DRESSED * Color(0.6, 0.6, 0.6, 1),
		Vector3.UP
	)
	# A sloping foot, and stones the frost has thrown down.
	KIT.quad(
		st,
		Vector3(-half.x, -2.4, half.y + 0.7),
		Vector3(half.x, -2.4, half.y + 0.7),
		Vector3(half.x, 0.7, half.y),
		Vector3(-half.x, 0.7, half.y),
		DARK_WALL,
		Vector3(0, 0.3, 1)
	)
	for k in range(int(long * 0.8)):
		var x := rng.randf_range(-half.x, half.x)
		var z := half.y + rng.randf_range(0.5, 1.8)
		KIT.rock(st, on_ground(x, z, 0.03), Vector3(0.25, 0.17, 0.22), dim(DRESSED, 0.8), rng)
	finish(
		holder,
		"TownWall_%d" % i,
		slab(Vector3(long, 8.0, 1.8)),
		Transform3D(Basis(), Vector3(0, 1.5, 0))
	)


func wall_tower(holder: Node, p: Array, i: int) -> void:
	begin(p[0], p[1])
	opens = true
	var half := Vector2(2.7, 2.7)
	for q in [[Vector3.BACK, 0], [Vector3.FORWARD, 1], [Vector3.RIGHT, 2], [Vector3.LEFT, 3]]:
		var out: Vector3 = q[0]
		var kind := "lit_loop" if q[1] == 2 else "loop"
		face(frame(out * 2.7, out), 5.4, -3.0, 7.8, PALE, [[-0.15, 0.15, [[4.6, 5.7, kind]]]])
	_quoins(half.x, half.y, 7.8)
	stump(-2.7, 2.7, -2.7, 2.7)
	parapet_round(half, 7.8)
	finish(
		holder,
		"WallTower_%d" % i,
		slab(Vector3(5.4, 10, 5.4)),
		Transform3D(Basis(), Vector3(0, 2, 0))
	)


## Tarred trestles, silvered planks, and a rail the last carts broke.
func bridge(holder: Node, t: Dictionary) -> void:
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var mid := (a + c) * 0.5
	begin(mid.x, mid.y)
	var ends: Vector2 = b.call("togher_ends", t)
	var long := a.distance_to(c)
	var half: float = float(t["width"]) * 0.5
	var y_at := func(z: float) -> float: return lerpf(ends.y, ends.x, z / long + 0.5) - xf.origin.y
	var n := int(long / 0.3)
	for k in range(n):
		var z := lerpf(-long * 0.5, long * 0.5, (k + 0.5) / n)
		var turn := Basis(Vector3.UP, rng.randf_range(-0.02, 0.02))
		turn = turn * Basis(Vector3.BACK, rng.randf_range(-0.01, 0.01))
		var at := Transform3D(turn, Vector3(rng.randf_range(-0.07, 0.07), y_at.call(z) - 0.04, z))
		# Wet, dark oak, so he is the paler one on it (#214), but never darker than this:
		# on darker planks his own light goes down, and he runs into the lamplit gate without it.
		var wear := lerpf(0.2, 0.15, smoothstep(-long * 0.3, long * 0.3, z))
		var tone := dim(SILVER_OAK.lerp(GREY_OAK, rng.randf() * 0.7), wear)
		box(
			at,
			Vector3.ZERO,
			Vector3(half * 2.0 + rng.randf_range(0.1, 0.45), 0.09, 0.27),
			vary(tone)
		)
	for s in [-1.0, 1.0]:
		var x: float = s * (half - 0.2)
		KIT.beam(
			st,
			Vector3(x, y_at.call(-long * 0.5) - 0.2, -long * 0.5),
			Vector3(x, y_at.call(long * 0.5) - 0.2, long * 0.5),
			0.24,
			TAR
		)
	var posts := 5
	for k in range(posts):
		var z := lerpf(-long * 0.5 + 0.3, long * 0.5 - 0.3, k / (posts - 1.0))
		var y: float = y_at.call(z)
		for s in [-1.0, 1.0]:
			var x: float = s * (half + 0.08)
			KIT.beam(st, Vector3(x * 1.12, -1.2, z), Vector3(x, y - 0.05, z), 0.24, TAR * 1.4)
			var broken: bool = s > 0.0 and k in [2, 3]
			var up := 0.45 if broken else 1.0
			KIT.beam(
				st,
				Vector3(x, y - 0.1, z),
				Vector3(x + rng.randf_range(-0.04, 0.04), y + up, z),
				0.13,
				OAK
			)
			if k == posts - 1 or broken or (s > 0.0 and k == 1):
				continue
			var z2 := lerpf(-long * 0.5 + 0.3, long * 0.5 - 0.3, (k + 1) / (posts - 1.0))
			var y2: float = y_at.call(z2)
			for h in [0.5, 0.95]:
				KIT.beam(st, Vector3(x, y + h, z), Vector3(x, y2 + h, z2), 0.09, GREY_OAK)
	# The snapped rail hanging in the water.
	var x := half + 0.1
	KIT.beam(
		st, Vector3(x, y_at.call(-1.6) + 0.9, -1.9), Vector3(x + 0.9, -0.2, 0.6), 0.09, GREY_OAK
	)
	finish(holder, "GateBridge")


# --- the market --------------------------------------------------------------------


func urban_tower(holder: Node, id: String, pos: Array) -> void:
	begin(pos[0], pos[1])
	var half := Vector2(4.0, 3.6)
	var top := 11.6
	var south := [
		[-2.6, -1.5, [[0.0, 2.2, "door"], [4.2, 5.2, "lit"]]],
		[0.8, 2.0, [[4.2, 5.4, "lit"], [8.0, 9.0, "dark"]]]
	]
	face(frame(Vector3(0, 0, half.y), Vector3.BACK), 8.0, -1.0, top, PALE, south)
	var east := [
		[-1.6, -1.25, [[2.4, 3.4, "loop"], [7.4, 8.4, "lit_loop"]]],
		[0.6, 1.7, [[4.4, 5.6, "lit"], [8.2, 9.2, "lit"]]]
	]
	face(frame(Vector3(half.x, 0, 0), Vector3.RIGHT), 7.2, -1.0, top, PALE, east)
	face(frame(Vector3(0, 0, -half.y), Vector3.FORWARD), 8.0, -1.0, top, PALE)
	face(frame(Vector3(-half.x, 0, 0), Vector3.LEFT), 7.2, -1.0, top, PALE)
	_quoins(half.x, half.y, top)
	string_course(half, 3.5)
	string_course(half, top)
	parapet_round(half, top)
	# A bartizan on the market corner.
	var c := Vector3(half.x - 0.1, top - 1.6, half.y - 0.1)
	KIT.prism(st, Transform3D(), c - Vector3(0, 1.0, 0), 0.25, 0.95, 1.0, 9, DRESSED, DRESSED)
	KIT.prism(st, Transform3D(), c, 0.95, 0.95, 2.4, 9, PALE, DRESSED)
	KIT.cone(st, Transform3D(), c + Vector3(0, 2.4, 0), 1.15, 1.7, 9, SLATES)
	source("smoke", Vector3(-1.4, top + 1.6, -1.0))
	finish(holder, "LM_" + id, slab(Vector3(8, 12, 7.2)), Transform3D(Basis(), Vector3(0, 6, 0)))


## Burnt out in the first week: walls no higher than a man, rafters lying in them.
func burnt_house(holder: Node, id: String, pos: Array) -> void:
	begin(pos[0], pos[1])
	var soot := Color(0.15, 0.14, 0.14, 1.0)
	var long := 6.8
	var deep := 6.2
	var runs := [
		[Vector3(0, 0, deep * 0.5), Vector3.BACK, long, 0.9],
		[Vector3(0, 0, -deep * 0.5), Vector3.FORWARD, long, 2.0],
		[Vector3(long * 0.5, 0, 0), Vector3.RIGHT, deep, 1.1],
		[Vector3(-long * 0.5, 0, 0), Vector3.LEFT, deep, 1.7]
	]
	for r in runs:
		var t := frame(r[0], r[1])
		var n := int(float(r[2]) / 0.55)
		var h0: float = r[3]
		for k in range(n):
			var x0 := lerpf(-r[2] * 0.5, r[2] * 0.5, float(k) / n)
			var x1 := lerpf(-r[2] * 0.5, r[2] * 0.5, float(k + 1) / n)
			var h1: float = clampf(h0 + rng.randf_range(-0.42, 0.42), r[3] * 0.45, r[3] * 1.1)
			# The street door, its jambs still standing.
			if r[1] == Vector3.LEFT and k in [5, 6]:
				h1 = 0.1
			KIT.column(st, t, x0, x1, -0.55, 0.0, -0.8, h0, h1, soot.lerp(WALL, 0.3), SECTION_TONE)
			h0 = h1
	for k in range(13):
		var p := on_ground(rng.randf_range(-2.8, 2.8), rng.randf_range(-2.4, 2.4), 0.15)
		var a := rng.randf() * PI
		var q := p + Vector3(cos(a) * 1.8, rng.randf_range(0.0, 1.1), sin(a) * 1.6)
		KIT.beam(st, p, q, rng.randf_range(0.12, 0.22), CHAR * rng.randf_range(1.0, 2.2))
	for k in range(46):
		var p := on_ground(rng.randf_range(-3, 3), rng.randf_range(-2.7, 2.7), 0.06)
		KIT.rock(st, p, Vector3(0.24, 0.15, 0.2), [soot, dim(DRESSED, 0.5), CHAR][k % 3], rng)
	for k in range(7):
		var p := on_ground(rng.randf_range(-1.6, 1.4), rng.randf_range(-1.4, 1.2), 0.1)
		KIT.rock(glow(), p, Vector3(0.1, 0.05, 0.08), COAL * 0.35, rng)
	source("ashes", on_ground(0, 0, 0.4))
	finish(
		holder, "LM_" + id, slab(Vector3(long, 2.4, deep)), Transform3D(Basis(), Vector3(0, 0.8, 0))
	)


# --- the abbey ----------------------------------------------------------------------


func precinct_wall(holder: Node, w: Array, i: int) -> void:
	var long := absf(float(w[2]) - float(w[0]))
	begin((float(w[0]) + float(w[2])) * 0.5, w[1])
	var top: float = w[4]
	face(frame(Vector3(0, 0, 0.55), Vector3.BACK), long, -2.0, top, WALL)
	face(frame(Vector3(0, 0, -0.55), Vector3.FORWARD), long, -2.0, top, WALL)
	var n := int(long / 0.8)
	for k in range(n):
		var x := lerpf(-long * 0.5, long * 0.5, (k + 0.5) / n)
		var tilt := Transform3D(
			Basis(Vector3.BACK, rng.randf_range(-0.03, 0.03)), Vector3(x, top, 0)
		)
		box(tilt, Vector3(0, 0.08, 0), Vector3(0.78, 0.2, 1.4), vary(DRESSED, 0.16))
	for k in range(int(long / 6.5)):
		var x := lerpf(-long * 0.5, long * 0.5, (k + 0.5) / int(long / 6.5))
		KIT.column(st, Transform3D(), x - 0.45, x + 0.45, 0.5, 1.15, -1.0, 3.0, 3.0, WALL, DRESSED)
	finish(
		holder,
		"PrecinctWall_%d" % i,
		slab(Vector3(long, 6, 1.1)),
		Transform3D(Basis(), Vector3(0, 2, 0))
	)


func alms_gate(holder: Node, id: String, pos: Array) -> void:
	begin(pos[0], pos[1])
	var half := Vector2(3.5, 1.3)
	var top := 5.6
	var arch := arch_line(1.75, 2.1, 1.5)
	arch_face(frame(Vector3(0, 0, half.y), Vector3.BACK), [7.0, -1.0, top], arch, PALE)
	arch_face(frame(Vector3(0, 0, -half.y), Vector3.FORWARD), [7.0, -1.0, top], arch, PALE)
	arch_tunnel(arch, half.y * 2.0, WALL)
	for s in [-1.0, 1.0]:
		face(frame(Vector3(s * half.x, 0, 0), Vector3(s, 0, 0)), 2.6, -1.0, top, PALE)
	gable(frame(Vector3(0, 0, half.y), Vector3.BACK), 7.0, top, 2.6, PALE)
	gable(frame(Vector3(0, 0, -half.y), Vector3.FORWARD), 7.0, top, 2.6, PALE)
	roof(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3()), 2.6, 7.0, top, 2.6, "slate")
	_quoins(half.x, half.y, top)
	# An empty niche and the box where alms were left.
	opening(
		Transform3D(Basis(), Vector3(0, 0, half.y + 0.31)), [-0.35, 0.35, 4.5, 5.7], PALE, "loop"
	)
	# The leaves, shut; violet light finds the cracks.
	for k in range(13):
		var x := lerpf(-1.62, 1.62, k / 12.0)
		var tall := 2.05 + 1.5 * sqrt(maxf(1.0 - pow(x / 1.75, 2.0), 0.0))
		box(Transform3D(), Vector3(x, tall * 0.5, 0.35), Vector3(0.235, tall, 0.1), vary(OAK, 0.3))
	KIT.quad(
		glow(),
		Vector3(-1.7, 0, 0.27),
		Vector3(1.7, 0, 0.27),
		Vector3(1.7, 3.1, 0.27),
		Vector3(-1.7, 3.1, 0.27),
		VIOLET * 1.2,
		Vector3.BACK
	)
	# Barred with whatever was to hand: beams, a bed frame, a ladder.
	for q in [
		[-1.9, 0.7, 1.9, 0.95], [-1.9, 1.75, 1.9, 1.5], [-1.5, 0.2, 1.3, 2.7], [1.7, 0.3, -1.1, 2.9]
	]:
		KIT.beam(st, Vector3(q[0], q[1], 0.52), Vector3(q[2], q[3], 0.6), 0.2, vary(GREY_OAK))
	for s in [-1.0, 1.0]:
		KIT.beam(st, on_ground(s * 1.1, 2.6), Vector3(s * 0.7, 1.9, 0.6), 0.2, OAK)
	source("violet_door", Vector3(0, 1.3, 1.7))
	finish(holder, "LM_" + id, slab(Vector3(7, 7, 2.6)), Transform3D(Basis(), Vector3(0, 3, 0)))


## The church: nave and chancel along the ridge, a transept toward the town with
## the last great window, a slender crossing tower.
func abbey_church(holder: Node, id: String, pos: Array) -> void:
	begin(pos[0], pos[1])
	var stone := Color(0.29, 0.29, 0.31, 1.0)
	var nave := Transform3D(Basis(), Vector3(-1.0, 0, 0))
	var cuts := []
	for x in [-16.0, -11.5, -7.0, 8.0, 12.5]:
		cuts.append([x, x + 1.3, [[3.4, 6.2, "violet"]]])
	face(nave * frame(Vector3(0, 0, 4.4), Vector3.BACK), 38.0, -1.0, 7.8, stone, cuts)
	for s in [-1.0, 1.0]:
		var end := nave * frame(Vector3(s * 19.0, 0, 0), Vector3(s, 0, 0))
		face(end, 8.8, -1.0, 7.8, stone, [[-1.3, 1.3, [[3.0, 7.2, "violet"]]]])
		gable(end, 8.8, 7.8, 5.0, stone)
	face(nave * frame(Vector3(0, 0, -4.4), Vector3.FORWARD), 38.0, -1.0, 7.8, stone)
	roof(nave, 38.0, 8.8, 7.8, 5.0, "slate")
	for x in [-18.6, -13.6, -9.0, 6.6, 10.6, 15.0]:
		KIT.column(st, nave, x - 0.4, x + 0.4, 4.3, 5.6, -1.0, 5.4, 5.4, WALL, DRESSED)
	# Transept.
	var tr := Transform3D(Basis(), Vector3(1.0, 0, 7.0))
	var front := tr * frame(Vector3(0, 0, 2.8), Vector3.BACK)
	face(front, 8.0, -1.0, 7.0, stone, [[-1.7, 1.7, [[3.0, 7.0, "violet"]]]])
	gable(front, 8.0, 7.0, 4.6, stone)
	for s in [-1.0, 1.0]:
		face(tr * frame(Vector3(s * 4.0, 0, 0), Vector3(s, 0, 0)), 5.6, -1.0, 7.0, stone)
	roof(tr * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3()), 5.6, 8.0, 7.0, 4.6, "slate")
	# Switchline heads over the three lights.
	for x in [-1.13, 0.0, 1.13]:
		KIT.beam(
			st, front * Vector3(x - 0.55, 6.1, 0.0), front * Vector3(x, 6.95, 0.0), 0.12, DRESSED
		)
		KIT.beam(
			st, front * Vector3(x + 0.55, 6.1, 0.0), front * Vector3(x, 6.95, 0.0), 0.12, DRESSED
		)
	source("violet_window", front * Vector3(0, 4.6, 1.2))
	for x in [-14.0, 10.0]:
		source("violet_window", nave * Vector3(x, 4.6, 5.6))
	# Crossing tower, with its Irish crown.
	var tw := Transform3D(Basis(), Vector3(1.0, 0, 0))
	for out: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
		var slit := [[-0.7, 0.7, [[15.0, 17.6, "dark"]]]]
		face(tw * frame(out * 2.9, out), 5.8, 8.0, 21.0, stone, slit)
		battlements(tw * frame(out * 2.7, out), 5.8, 21.0, 0.42, 1.7)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for k in range(18):
				var s := Vector3(0.6, 0.34, 0.36) if k % 2 else Vector3(0.36, 0.34, 0.6)
				var p := Vector3(sx * (2.94 - s.x * 0.5), 9.0 + k * 0.68, sz * (2.94 - s.z * 0.5))
				box(tw, p, s, vary(DRESSED, 0.14))
	finish(holder, "LM_" + id, slab(Vector3(38, 10, 8.8)), Transform3D(Basis(), Vector3(-1, 4, 0)))
