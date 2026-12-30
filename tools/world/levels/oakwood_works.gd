extends RefCounted
## What people built in Doirewood (World & Levels tool, not shipped): the toghers over
## the black pools, the well-house at the holy well and the charcoal burner's clamp.
## The rest of the landmarks are in oakwood_landmarks.gd.
##
## References: concept pack 2026-12-20-act3-doirewood-arrival, view 03 (split planks of
## uneven length on stakes); docs/art/inspiration/reference/act3-doirewood.md (Irish
## bog toghers, holy wells, charcoal platforms). Original work.

const SPLIT_OAK := {
	"dark_color": Color(0.2, 0.18, 0.165),
	"light_color": Color(0.4, 0.375, 0.345),
	"moss_dark": Color(0.1, 0.115, 0.06),
	"moss_light": Color(0.25, 0.27, 0.14),
	"grain": Vector2(15.0, 1.1)
}
const CLAMP_EARTH := {
	"dark_color": Color(0.045, 0.04, 0.036),
	"light_color": Color(0.17, 0.145, 0.115),
	"grain": Vector2(6.0, 6.0),
	"moss_on_top": 0.7
}

var b: Object
var kit: RefCounted
var rng := RandomNumberGenerator.new()


func _init(builder: Object, wood_kit: RefCounted) -> void:
	b = builder
	kit = wood_kit


## A sawn or split piece: x across the grain, y thick, z along it.
func _timber(st: SurfaceTool, xf: Transform3D, size: Vector3, moss: float, shade: float) -> void:
	var h := size * 0.5
	for f: Array in [
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK],
		[Vector3.DOWN, Vector3.LEFT, Vector3.BACK],
		[Vector3.RIGHT, Vector3.DOWN, Vector3.BACK],
		[Vector3.LEFT, Vector3.UP, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.DOWN],
		[Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]
	]:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var q := []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			q.append([(n + u * c.x + v * c.y) * h, c])
		for j in [0, 1, 2, 0, 2, 3]:
			var at: Vector3 = q[j][0]
			var c: Vector2 = q[j][1]
			st.set_color(Color(moss, shade * (1.0 if n.y > 0.5 else 0.6), 0.0, 0.5))
			# The board's own offset, so no two boards share a grain.
			st.set_uv(Vector2((u * h).length() * c.x, (v * h).length() * c.y) + _grain_at(xf))
			st.set_uv2(Vector2.ZERO)
			st.set_normal((xf.basis * n).normalized())
			st.add_vertex(xf * at)


func _grain_at(xf: Transform3D) -> Vector2:
	return Vector2(xf.origin.x * 1.37 + xf.origin.z * 2.11, xf.origin.z * 0.71)


## Every crossing of the pools as one mesh: split oak laid across two bearers, no two
## boards the same length, pinned between stakes driven into the bog.
func toghers(holder: Node) -> void:
	rng.seed = int(b.z["seed"]) + 300
	kit.rng.seed = rng.seed
	var st: SurfaceTool = kit.begin()
	for t in b.z["togher"]:
		_crossing(st, t)
	var mi := MeshInstance3D.new()
	mi.mesh = kit.save([[st, kit.solid_mat("split_oak", SPLIT_OAK)]], "togher")
	b.add(holder, mi, "TogherPlanks")


func _crossing(st: SurfaceTool, t: Dictionary) -> void:
	var a := Vector2(t["from"][0], t["from"][1])
	var c := Vector2(t["to"][0], t["to"][1])
	var deck: float = b.togher_y(t)
	var from: Vector3 = b.w3(a.x, a.y, deck)
	var to: Vector3 = b.w3(c.x, c.y, deck)
	var ahead := (to - from).normalized()
	var across := Vector3.UP.cross(ahead)
	var long := from.distance_to(to)
	var wide: float = t["width"]
	var walk := 0.0
	while walk < long:
		var board := rng.randf_range(0.3, 0.52)
		var mid := from + ahead * (walk + board * 0.5)
		mid.y -= 0.05 * sin(PI * walk / long) + rng.randf_range(0.03, 0.055)
		mid += across * rng.randf_range(-0.13, 0.13)
		# Right-handed, or the boards turn inside out and the sky never lights their tops.
		var turn := Basis(ahead, Vector3.UP, -across)
		turn = Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)) * turn
		turn = Basis(ahead, rng.randf_range(-0.025, 0.025)) * turn
		# Mostly silvered, here and there a dark sodden board or a newer pale one.
		var tone := rng.randf_range(0.62, 1.2) * (0.6 if rng.randf() < 0.14 else 1.0)
		_timber(
			st,
			Transform3D(turn, mid),
			Vector3(board, 0.075, wide * rng.randf_range(1.0, 1.42)),
			rng.randf_range(0.0, 0.42),
			tone
		)
		walk += board + rng.randf_range(0.045, 0.1)
	_lamp_post(st, t)
	for s: float in [-1.0, 1.0]:
		var off := across * wide * 0.36 * s - Vector3(0, 0.19, 0)
		kit.tube(st, [from + off, to + off], [0.1, 0.09], {"moss": 0.4, "sides": 6})
		var at := 0.5
		while at < long:
			var foot := from + ahead * at + across * s * (wide * 0.5 + rng.randf_range(0.2, 0.34))
			var lean := (
				across * s * rng.randf_range(-0.02, 0.14) + ahead * rng.randf_range(-0.1, 0.1)
			)
			var tall := rng.randf_range(0.12, 0.62)
			kit.tube(
				st,
				[foot - Vector3(0, 1.3, 0) - lean, foot + Vector3(0, tall, 0) + lean],
				[0.075, 0.055],
				{"moss": rng.randf_range(0.1, 0.6), "sides": 6, "cap": true}
			)
			at += rng.randf_range(1.5, 2.6)


## The post build_zone.gd hangs this crossing's rushlight on (_build_togher_lamps): it
## stands behind the light and holds it out on an arm.
func _lamp_post(st: SurfaceTool, t: Dictionary) -> void:
	var a := Vector2(t["from"][0], t["from"][1])
	var dir := (Vector2(t["to"][0], t["to"][1]) - a).normalized()
	var at := a + Vector2(-dir.y, dir.x) * 1.2 * float(t.get("lamp_side", 1))
	var light: Vector3 = b.w3(at.x, at.y, b.h_at(a.x, a.y) + 1.2)
	var foot := light + Vector3(-0.28, -1.6, -0.28)
	var head := foot + Vector3(rng.randf_range(-0.06, 0.06), 2.15, rng.randf_range(-0.06, 0.06))
	kit.tube(st, [foot, head], [0.085, 0.06], {"moss": 0.35, "sides": 7, "cap": true})
	var arm := Vector3(light.x, head.y - 0.12, light.z)
	kit.tube(
		st,
		[foot.lerp(head, 0.9), arm + (arm - head) * 0.15],
		[0.04, 0.03],
		{"sides": 5, "cap": true}
	)
	kit.tube(st, [arm, light + Vector3(0, 0.08, 0)], [0.012, 0.012], {"sides": 4})


## A little beehive of corbelled stone over a niche, where the pilgrims' candles burn
## out of the rain. Its mouth looks toward the camera; `at` is the middle of its floor.
func well_house(st: SurfaceTool, glow: SurfaceTool, at: Vector3) -> void:
	var courses := 9
	for i in range(courses):
		var up := float(i) / (courses - 1)
		var r := 1.05 * sqrt(1.0 - 0.94 * up * up)
		var n := maxi(int(TAU * r / 0.52), 4)
		for k in range(n):
			var a := TAU * (k + 0.5 * (i % 2)) / n
			# The mouth: south-east, four courses high, under a lintel.
			var off := absf(angle_difference(a, PI * 0.25))
			if i < 5 and off < 0.52 / r:
				continue
			_stone(
				st,
				at + Vector3(cos(a) * r, 0.1 + i * 0.215, sin(a) * r),
				Vector3(0.33, 0.14, 0.27),
				0.05 + 0.4 * up * rng.randf()
			)
	var out := Vector3(1, 0, 1).normalized()
	var side := Vector3(1, 0, -1).normalized()
	var lintel := Transform3D(Basis(side, Vector3.UP, out), at + out * 0.98 + Vector3(0, 1.2, 0))
	_timber(st, lintel, Vector3(1.35, 0.2, 0.42), 0.35, 1.15)
	_timber(st, lintel.translated(Vector3(0, -1.1, -0.35)), Vector3(1.1, 0.24, 0.9), 0.1, 0.9)
	_stone(st, at + Vector3(0, 2.05, 0), Vector3(0.36, 0.13, 0.32), 0.45)
	# Tallow ends on the sill: a stub each, with its flame.
	for k in range(7):
		var stub := (
			lintel * Vector3(rng.randf_range(-0.42, 0.42), -0.93, rng.randf_range(-0.4, 0.05))
		)
		var tall := rng.randf_range(0.05, 0.16)
		kit.rock(st, stub, Vector3(0.045, tall, 0.045), -1.0, rng.randi(), 2.2, 6)
		kit.rock(
			glow, stub + Vector3(0, tall + 0.06, 0), Vector3(0.022, 0.055, 0.022), 0.0, k, 1.0, 5
		)


func _stone(st: SurfaceTool, at: Vector3, r: Vector3, moss: float) -> void:
	kit.rock(
		st, at, r * rng.randf_range(0.88, 1.14), moss, rng.randi(), rng.randf_range(0.85, 1.2), 10
	)


## A burner's clamp: cordwood stacked on end in a dome and sealed with turf. One side
## has fallen in, and it still smoulders there. The scorched ground round it is the
## floor's own (dress_oakwood.gd terrain_uv2).
func clamp_parts() -> Array:
	var turf: SurfaceTool = kit.begin()
	var burnt: SurfaceTool = kit.begin()
	var glow: SurfaceTool = kit.begin()
	var wood: SurfaceTool = kit.begin()
	var rise := 1.75
	var round := 2.0
	# Turf sods laid like slates, each its own lump, but for the broken side.
	for i in range(9):
		var up := (i + 0.3) / 9.0
		var r := round * cos(up * PI * 0.48)
		var n := maxi(int(TAU * r / 0.42), 3)
		for k in range(n):
			var a := TAU * (k + 0.5 * (i % 2) + rng.randf_range(-0.1, 0.1)) / n
			var off := absf(angle_difference(a, 1.05))
			if off < 0.62 - 0.35 * up + rng.randf_range(-0.08, 0.08):
				continue
			kit.rock(
				turf,
				Vector3(cos(a) * r, rise * sin(up * PI * 0.5), sin(a) * r),
				Vector3(0.36, 0.17, 0.33) * rng.randf_range(0.85, 1.2),
				0.55 * smoothstep(0.1, 0.8, up) * rng.randf(),
				rng.randi(),
				rng.randf_range(0.75, 1.25),
				8
			)
	# The stack inside, charred through, seen where the turf is gone.
	for ring in range(3):
		for k in range(12 - ring * 3):
			var a := 0.35 + 1.4 * k / (11.0 - ring * 3) + rng.randf_range(-0.04, 0.04)
			var r := 1.72 - ring * 0.42
			var foot := Vector3(cos(a) * r, 0.05, sin(a) * r)
			var head := Vector3(cos(a) * (r - 0.62), 0.85 + ring * 0.32, sin(a) * (r - 0.62))
			head += Vector3(0, rng.randf_range(-0.2, 0.1), 0)
			kit.tube(burnt, [foot, head], [0.095, 0.08], {"sides": 6, "cap": true})
	for k in range(34):
		var a := rng.randf_range(0.4, 1.7)
		var r := rng.randf_range(1.05, 1.85)
		var at := Vector3(cos(a) * r, 0.1 + maxf(1.6 - r, 0.0) * 0.8, sin(a) * r)
		kit.rock(glow, at, Vector3(0.07, 0.035, 0.05) * rng.randf_range(0.5, 1.2), 0.0, k, 1.0, 5)
	# Cordwood waiting beside it, cut to length and stacked between two stakes.
	for k in range(26):
		var row := k / 7
		var at := Vector3(-2.75, 0.12 + row * 0.19, -1.0 + (k % 7) * 0.22 + 0.11 * (row % 2))
		kit.tube(
			wood,
			[
				at,
				at + Vector3(1.05 + rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.03, 0.03))
			],
			[0.1, 0.095],
			{"moss": 0.25, "sides": 7, "cap": true}
		)
	for z in [-1.18, 0.62]:
		kit.tube(
			wood, [Vector3(-2.25, -0.3, z), Vector3(-2.25, 1.15, z)], [0.06, 0.05], {"cap": true}
		)
	return [turf, burnt, glow, wood]
