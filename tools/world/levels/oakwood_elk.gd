extends RefCounted
## The Bog Elk's ground in Doirewood (World & Levels tool, not shipped): three
## windthrown oaks that each came down their own way, and what the beast leaves round
## them. oakwood_landmarks.gd places them.
##
## - snapped: a hollow veteran broken off its stump, open at the end.
## - smashed: an old log the elk has charged through, its two halves shoved apart.
## - uprooted: thrown last winter with its root plate on edge and its crown still on.
##
## References: concept pack 2026-12-20-act3-doirewood-arrival, views 02 (moss-furred
## oaks, rust leaves) and 03 (bleached timber by black water); how wind really throws
## oaks: a plate of soil 3 to 4 m across lifts with the roots and leaves a wet pit;
## hollow boles snap and leave a torn stump; deer strip bark with their antlers and
## pace one line until it is mud. Original work.

const BARK := {
	"dark_color": Color(0.13, 0.113, 0.102),
	"light_color": Color(0.36, 0.322, 0.283),
	"moss_dark": Color(0.075, 0.09, 0.045),
	"moss_light": Color(0.2, 0.225, 0.11),
	"grain": Vector2(27.0, 2.6),
}
## Wood torn open this week, and heartwood that has been open for years.
const FRESH := {
	"dark_color": Color(0.36, 0.26, 0.165),
	"light_color": Color(0.74, 0.585, 0.4),
	"grain": Vector2(34.0, 2.5),
}
const ROTTEN := {
	"dark_color": Color(0.05, 0.04, 0.033),
	"light_color": Color(0.17, 0.13, 0.1),
	"grain": Vector2(20.0, 3.0),
}
const EARTH := {
	"dark_color": Color(0.045, 0.034, 0.028),
	"light_color": Color(0.3, 0.23, 0.175),
	"grain": Vector2(9.0, 6.0),
	"moss_on_top": 0.3,
}
const BONE := {
	"dark_color": Color(0.27, 0.24, 0.2),
	"light_color": Color(0.56, 0.52, 0.45),
	"grain": Vector2(12.0, 3.0)
}
const PRINT := {
	"dark_color": Color(0.15, 0.134, 0.132),
	"light_color": Color(0.235, 0.215, 0.21),
	"grain": Vector2(9.0, 9.0),
	"roughness": 0.45
}
const SIDES := 24

var b: Object
var kit: RefCounted
var rng := RandomNumberGenerator.new()
var lumps := FastNoiseLite.new()


func _init(builder: Object, wood_kit: RefCounted) -> void:
	b = builder
	kit = wood_kit
	lumps.seed = 71
	lumps.frequency = 0.9
	lumps.fractal_octaves = 3


func windthrow(lm: Dictionary, on_ground: Callable) -> Array:
	## One fallen oak from "pos" (its root end) to "to". Local x is east, z is south.
	rng.seed = hash(String(lm["id"]))
	kit.rng.seed = rng.seed
	var along := Vector3(lm["to"][0] - lm["pos"][0], 0.0, lm["pos"][1] - lm["to"][1])
	var girth: float = lm["girth"]
	match String(lm["how"]):
		"snapped":
			return _snapped(along, girth, on_ground)
		"smashed":
			return _smashed(along, girth, on_ground, lm.get("gap", 2.0))
		_:
			return _uprooted(along, girth, on_ground)


# --- the three oaks ---------------------------------------------------------


func _snapped(along: Vector3, girth: float, on_ground: Callable) -> Array:
	## A hollow bole as thick as a man is tall, off its stump, open toward "to".
	var bark: SurfaceTool = kit.begin()
	var rot: SurfaceTool = kit.begin()
	var fresh: SurfaceTool = kit.begin()
	var ferns: SurfaceTool = kit.begin()
	var dir := along.normalized()
	var start := dir * 2.3
	var pts := _lie(start, along, girth * 0.72, 9, 0.12, on_ground)
	var radii := []
	for i in range(pts.size()):
		radii.append(girth * lerpf(1.08, 0.9, i / (pts.size() - 1.0)))
	var rings := _rings(pts, radii, 0.13)
	_ragged(rings, 0.32)
	_skin(bark, rings, _mossy(0.5))
	# Its own thickness, then the dark inside.
	var inner := []
	for i in range(rings.size()):
		inner.append(_shrunk(rings[i], pts[i], 0.74))
	_skin(rot, [rings[-1], inner[-1]], _plain(0.0), 1.5)
	_skin(rot, [inner[0], rings[0]], _plain(0.0), 1.2)
	inner.reverse()
	_skin(rot, inner, _plain(0.0), 1.1)
	_burrs(bark, rings, 2)
	# Where the elk rubs: bark gone in long strips, at the height of its brow.
	for k in range(9):
		var a := rng.randf_range(0.02, 0.2) if k % 3 else rng.randf_range(0.32, 0.45)
		_stripped(fresh, rings, a, rng.randf_range(0.08, 0.5), rng.randf_range(1.0, 2.4))
	# One great limb went with it and lies broken at its side.
	var side := dir.cross(Vector3.UP)
	_stub(bark, rot, pts[4], side * -0.7 + Vector3.UP * 0.8 + dir * 0.4, girth * 0.42, 1.0)
	_stub(bark, rot, pts[6], side * 0.9 + Vector3.UP * 0.5 + dir * 0.6, girth * 0.3, 0.8)
	_stump(bark, rot, fresh, girth * 1.05, on_ground)
	_brackets(rot, rings, 9)
	_tufts(ferns, rings, 16)
	var solid := [_box(pts[0], pts[-1], girth)]
	var foot := CylinderShape3D.new()
	foot.radius = girth * 1.05
	foot.height = 2.4
	solid.append([foot, Transform3D(Basis(), Vector3(0, 0.8, 0))])
	return _made(
		[
			[bark, kit.solid_mat("fallen_bark", BARK)],
			[rot, kit.solid_mat("rotten_heart", ROTTEN)],
			[fresh, kit.solid_mat("torn_wood", FRESH)],
			[ferns, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]
		],
		solid
	)


func _smashed(along: Vector3, girth: float, on_ground: Callable, gap: float) -> Array:
	## Broken across by a charge: a way through "gap" wide between the halves.
	var bark: SurfaceTool = kit.begin()
	var rot: SurfaceTool = kit.begin()
	var fresh: SurfaceTool = kit.begin()
	var ferns: SurfaceTool = kit.begin()
	var dir := along.normalized()
	var side := dir.cross(Vector3.UP)
	var half := (along.length() - gap) * 0.5
	var solid := []
	var near := _lie(Vector3.ZERO, dir * half, girth * 0.78, 6, 0.05, on_ground)
	# The far half was thrown askew and rocked up on a stub.
	var from := dir * (half + gap)
	var askew := dir.rotated(Vector3.UP, 0.3)
	var far := _lie(from, from + askew * half, girth * 0.7, 6, 0.1, on_ground)
	for piece in [[near, 1.0, true], [far, 0.8, false]]:
		var pts: Array = piece[0]
		var radii := []
		for i in range(pts.size()):
			radii.append(girth * float(piece[1]) * lerpf(1.05, 0.88, i / (pts.size() - 1.0)))
		var rings := _rings(pts, radii, 0.1)
		_skin(bark, rings, _mossy(0.5 if piece[2] else 0.36))
		var torn := -1 if piece[2] else 0
		var old := 0 if piece[2] else -1
		_break(fresh, rings[torn], pts[torn], _out(pts, torn), float(radii[torn]), 34, 1.25)
		_break(rot, rings[old], pts[old], _out(pts, old), float(radii[old]), 14, 0.35)
		_burrs(bark, rings, 1)
		for k in range(3):
			_stripped(
				fresh,
				rings,
				rng.randf_range(0.02, 0.3),
				0.5 * (k % 2) + 0.05,
				rng.randf_range(0.4, 0.8)
			)
		_brackets(rot, rings, 4)
		_tufts(ferns, rings, 7)
		solid.append(_box(pts[0], pts[-1], float(radii[0])))
	_stub(bark, rot, far[2], side * 0.8 + Vector3.UP * 0.75 + askew * 0.5, girth * 0.42, 1.5)
	_stub(bark, fresh, far[4], side * -0.6 + Vector3.UP * 0.6 + askew, girth * 0.34, 1.1)
	_stub(bark, rot, near[2], side * -0.9 + Vector3.UP * 0.7, girth * 0.4, 0.9)
	# Chips and staves thrown on, the way it was going.
	var way := side if rng.randf() < 0.5 else -side
	for k in range(70):
		var far_out := pow(rng.randf(), 1.6) * 4.2
		var p := dir * (half + gap * 0.5) + way * (far_out - 0.7)
		p += dir * rng.randf_range(-1.0, 1.0) * (0.55 + far_out * 0.32)
		_stave(fresh, on_ground.call(p), 0.75 if k < 16 else 0.24)
	return _made(
		[
			[bark, kit.solid_mat("fallen_bark", BARK)],
			[rot, kit.solid_mat("rotten_heart", ROTTEN)],
			[fresh, kit.solid_mat("torn_wood", FRESH)],
			[ferns, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]
		],
		solid
	)


func _uprooted(along: Vector3, girth: float, on_ground: Callable) -> Array:
	## Whole: the plate of roots on edge over its wet pit, the bole up the bank, the
	## crown broken down over it with last year's leaves on.
	var bark: SurfaceTool = kit.begin()
	var earth: SurfaceTool = kit.begin()
	var rock: SurfaceTool = kit.begin()
	var leaves: SurfaceTool = kit.begin()
	var dir := along.normalized()
	var side := Vector3.UP.cross(dir)
	var pts := _lie(Vector3.ZERO, along, girth * 1.35, 9, 0.14, on_ground)
	var radii := []
	for i in range(pts.size()):
		var t := i / (pts.size() - 1.0)
		radii.append(girth * (lerpf(0.95, 0.55, t) + 0.55 * exp(-t * 12.0)))
	var rings := _rings(pts, radii, 0.1)
	_skin(bark, rings, _mossy(0.42))
	_burrs(bark, rings, 1)
	_root_plate(bark, earth, rock, pts[0], dir, side, 1.65)
	var crown := {
		"heart": pts[-1] + dir * 1.6 + Vector3.UP * 0.6,
		"tall": 6.0,
		"wood": bark,
		"cards": leaves,
		"tints": kit.RUSSET,
		"leaves": 0.55,
		"moss": 0.35
	}
	for k in range(6):
		var at := 5 + k % 4
		var turn := side * (1.0 if k % 2 else -1.0) * rng.randf_range(0.5, 1.0)
		var way := dir * rng.randf_range(0.5, 1.1) + turn + Vector3.UP * rng.randf_range(0.2, 0.7)
		var length := rng.randf_range(2.0, 3.0)
		kit._limb(crown, pts[at], way.normalized(), length, float(radii[at]) * 0.55, 2)
	return _made(
		[
			[bark, kit.solid_mat("fallen_bark", BARK)],
			[earth, kit.solid_mat("root_earth", EARTH)],
			[rock, kit.stone_mat()],
			[leaves, kit.leaf_mat("frond_cards", 0.03, false, 0.85, 0.15)]
		],
		[_box(pts[0], pts[-1], girth), _plate_box(pts[0], dir)]
	)


func _root_plate(
	bark: SurfaceTool,
	earth: SurfaceTool,
	rock: SurfaceTool,
	hub: Vector3,
	dir: Vector3,
	side: Vector3,
	reach: float
) -> void:
	## A disc of soil on edge, domed on its torn face, roots spreading over it and past it.
	var up := dir.cross(side)
	var round := 26
	var edge := []
	for k in range(round):
		var a := TAU * k / round
		edge.append(reach * (0.92 + 0.3 * lumps.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0)))
	var at := func(share: float, k: int) -> Vector3:
		var a := TAU * (k % round) / round
		var r: float = float(edge[k % round]) * share
		var p := hub + (side * cos(a) + up * sin(a)) * r
		var dome := 0.62 * sqrt(maxf(1.0 - share * share, 0.0))
		var rough := 0.5 * lumps.get_noise_3d(p.x * 2.2, p.y * 2.2, p.z * 2.2)
		return p - dir * (dome + rough)
	var face := []
	for i in range(8):
		var ring := []
		for k in range(round + 1):
			ring.append(at.call(i / 7.0, k))
		face.append(ring)
	var back := []
	for i in range(4):
		var ring := []
		for k in range(round + 1):
			var a := TAU * (k % round) / round
			var r: float = float(edge[k % round]) * (0.2 + 0.8 * i / 3.0)
			ring.append(hub + (side * cos(a) + up * sin(a)) * r + dir * 0.32 * (1.0 - i / 3.0))
		back.append(ring)
	back.reverse()
	_skin(earth, face, _plain(0.0), 1.0, true)
	_skin(earth, back, _plain(0.5), 0.9)
	# Main roots run out over the face, fork, and break off in the air.
	for k in range(17):
		var a := TAU * (k + rng.randf_range(-0.35, 0.35)) / 17.0
		var out := side * cos(a) + up * sin(a)
		var swing := out.cross(dir) * rng.randf_range(-0.5, 0.5)
		var long := reach * rng.randf_range(0.95, 1.4)
		var run := []
		var thick := []
		for i in range(6):
			var t := i / 5.0
			var p := hub + (out + swing * t * t) * long * (0.12 + 0.88 * t)
			var dome := 0.62 * sqrt(maxf(1.0 - pow(t * long / reach, 2.0), 0.0))
			p -= dir * (dome + 0.1 + 0.12 * sin(t * 6.0 + k))
			if t > 0.75:
				p += Vector3.DOWN * 0.18 * (t - 0.75) * 4.0 - dir * rng.randf_range(0.0, 0.3)
			run.append(p)
			thick.append(lerpf(0.15, 0.018, pow(t, 0.8)) * rng.randf_range(0.8, 1.2))
		kit.tube(bark, run, thick, {"moss": 0.0, "sides": 6, "shade": 1.25})
		for j in range(2):  # forks, and hair roots hanging from them
			var from: Vector3 = run[2 + j]
			var fork := out + out.cross(dir) * rng.randf_range(-1.1, 1.1) - dir * 0.35
			var tip := from + fork.normalized() * rng.randf_range(0.4, 0.8)
			var bend := from.lerp(tip, 0.5) - dir * 0.08
			var fine := float(thick[2 + j])
			kit.tube(
				bark, [from, bend, tip], [fine * 0.6, fine * 0.35, 0.01], {"sides": 4, "shade": 1.2}
			)
			var hang := tip + Vector3(0, -rng.randf_range(0.25, 0.6), 0) + _jog(0.12)
			kit.tube(bark, [tip, hang], [0.012, 0.004], {"sides": 3, "shade": 1.1})
	for k in range(34):  # clods still held between them
		var clod: Vector3 = at.call(sqrt(rng.randf()) * 0.98, rng.randi_range(0, round - 1))
		var size := rng.randf_range(0.12, 0.3)
		var squat := Vector3(size, size * 0.8, size)
		kit.rock(earth, clod, squat, 0.0, rng.randi(), rng.randf_range(0.7, 1.25), 7)
	for k in range(9):  # stones it lifted with it
		var stone: Vector3 = at.call(rng.randf_range(0.25, 0.85), rng.randi_range(0, round - 1))
		var size := rng.randf_range(0.1, 0.22)
		kit.rock(rock, stone, Vector3(size * 1.3, size, size * 1.1), 0.0, rng.randi(), 1.1, 8)
	for k in range(16):  # crumbs along the lip of the pit
		var p := side * rng.randf_range(-1.9, 1.9) - dir * rng.randf_range(0.5, 1.5)
		var size := rng.randf_range(0.06, 0.17)
		kit.rock(
			earth,
			p + Vector3.UP * size * 0.3,
			Vector3(size * 1.4, size, size),
			0.0,
			rng.randi(),
			1.0,
			7
		)


func _stump(
	bark: SurfaceTool, rot: SurfaceTool, fresh: SurfaceTool, r: float, on_ground: Callable
) -> void:
	## What the hollow oak stood on: root flares, a burnt-dark heart, a torn rim.
	var rings := []
	for i in range(6):
		var t := i / 5.0
		var ring := []
		for k in range(SIDES + 1):
			var a := TAU * (k % SIDES) / SIDES
			var flare := 1.0 + 0.75 * exp(-t * 4.5) * (0.6 + 0.4 * cos(a * 5.0 + 1.0))
			var out := Vector3(cos(a), 0, -sin(a)) * r * flare * lerpf(0.95, 0.85, t)
			var tall := 0.75 + 0.5 * lumps.get_noise_2d(cos(a) * 1.7 + 9.0, sin(a) * 1.7)
			var foot: Vector3 = on_ground.call(out)
			ring.append(Vector3(out.x, foot.y - 0.25 + (tall + 0.25) * t, out.z))
		rings.append(ring)
	_skin(bark, rings, _mossy(0.6))
	var rim: Array = rings[-1]
	var middle := Vector3(0, 0.75, 0)
	var wall := _shrunk(rim, middle, 0.72)
	var deep := []
	for p: Vector3 in wall:
		deep.append(Vector3(p.x * 0.9, 0.12, p.z * 0.9))
	_skin(rot, [rim, wall, deep], _plain(0.0), 1.5)
	var floor_mid: Array = []
	for p in deep:
		floor_mid.append(Vector3(0, 0.1, 0))
	_skin(rot, [deep, floor_mid], _plain(0.0), 0.7)
	for k in range(SIDES):
		if rng.randf() < 0.75:
			var p: Vector3 = (rim[k] as Vector3).lerp(wall[k], rng.randf())
			var tip := p + Vector3(0, rng.randf_range(0.15, 0.7), 0) + _jog(0.1)
			_spike(fresh if k % 4 == 0 else rot, p + Vector3.DOWN * 0.1, tip, 0.07)


# --- what the elk leaves ----------------------------------------------------


func signs(lm: Dictionary, on_ground: Callable) -> Array:
	## Its tracks along the layout's "tracks" (chains of plan points), and a cast antler.
	rng.seed = hash(String(lm["id"]))
	var prints: SurfaceTool = kit.begin()
	var bone: SurfaceTool = kit.begin()
	var home := Vector2(lm["pos"][0], lm["pos"][1])
	for chain: Array in lm["tracks"]:
		var left := 1.0
		for i in range(chain.size() - 1):
			var p := Vector2(chain[i][0], chain[i][1])
			var q := Vector2(chain[i + 1][0], chain[i + 1][1])
			var go := (q - p).normalized()
			var steps := int(p.distance_to(q) / 0.8)
			for k in range(steps):
				left = -left
				var spot := p + go * (k + rng.randf_range(-0.15, 0.15)) * 0.8
				spot += go.orthogonal() * left * rng.randf_range(0.14, 0.42)
				if rng.randf() < 0.7:
					_hoof(prints, spot - home, go.rotated(rng.randf_range(-0.2, 0.2)), on_ground)
	var at := Vector2(lm["antler"][0], lm["antler"][1]) - home
	_antler(bone, on_ground.call(Vector3(at.x, 0, -at.y)), float(lm["antler"][2]))
	return [[[prints, kit.solid_mat("hoof_print", PRINT)], [bone, kit.solid_mat("old_bone", BONE)]]]


func _hoof(st: SurfaceTool, at: Vector2, go: Vector2, on_ground: Callable) -> void:
	## Two long toes, splayed in the mud, wet at the bottom.
	var fwd := Vector3(go.x, 0, -go.y)
	var side := fwd.cross(Vector3.UP)
	var big := rng.randf_range(0.85, 1.1)
	for toe: float in [-1.0, 1.0]:
		var mid := Vector3(at.x, 0, -at.y) + side * toe * 0.085 * big
		var lean := (fwd + side * toe * 0.16).normalized()
		var across := lean.cross(Vector3.UP)
		var ring := []
		for k in range(8):
			var a := TAU * k / 8.0
			var wide := 0.07 * (1.0 - 0.35 * cos(a))
			var p := mid + (lean * cos(a) * 0.19 + across * sin(a) * wide) * big
			ring.append((on_ground.call(p) as Vector3) + Vector3.UP * 0.014)
		var heart: Vector3 = (on_ground.call(mid) as Vector3) + Vector3.UP * 0.014
		for k in range(8):
			for v: Vector3 in [heart, ring[k], ring[(k + 1) % 8]]:
				st.set_color(Color(0.0, 1.0, 0.0, 0.5))
				st.set_uv(Vector2(v.x, v.z))
				st.set_uv2(Vector2.ZERO)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)


func _antler(st: SurfaceTool, at: Vector3, yaw: float) -> void:
	## A cast antler as long as a man is tall: burr, beam, a broad palm, nine tines.
	var turn := Transform3D(
		Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.35), at + Vector3.UP * 0.08
	)
	var beam := []
	for p in [[0.0, 0.0, 0.0], [0.28, 0.1, 0.1], [0.55, 0.12, 0.05], [0.8, 0.1, -0.08]]:
		beam.append(turn * Vector3(p[0], p[1], p[2]))
	kit.tube(st, beam, [0.075, 0.05, 0.048, 0.06], {"sides": 7, "cap": true})
	kit.tube(
		st,
		[
			turn * Vector3(0.2, 0.08, 0.08),
			turn * Vector3(0.35, 0.16, 0.38),
			turn * Vector3(0.6, 0.34, 0.5)
		],
		[0.04, 0.03, 0.006],
		{"sides": 5}
	)
	# The palm: a dished plate, thin at its edge, a tine from every other point of it.
	var top := []
	var under := []
	for i in range(5):
		var t := i / 4.0
		var wide := lerpf(0.09, 0.44, sqrt(t)) * (1.0 - 0.35 * pow(t, 4.0))
		var row := []
		var low := []
		for k in range(7):
			var s := k / 6.0 * 2.0 - 1.0
			var p := Vector3(0.76 + t * 0.78, 0.09 + 0.24 * s * s * t + 0.16 * t * t, 0.0)
			p.z = -0.1 - 0.25 * t + s * wide
			row.append(turn * p)
			low.append(turn * (p + Vector3.DOWN * 0.03))
		low.reverse()
		top.append(row)
		under.append(low)
	_skin(st, top, _plain(0.0))
	_skin(st, under, _plain(0.0), 0.7)
	for k in range(9):
		var s := k / 8.0 * 2.0 - 1.0
		var root := Vector3(1.5 - 0.42 * absf(s), 0.24 + 0.2 * s * s, -0.34 + s * 0.3)
		var out := Vector3(1.0 - 0.8 * absf(s), 0.45, s).normalized()
		var long := rng.randf_range(0.24, 0.42)
		var bent := root + out * long * 0.55
		var tip := bent + (out + Vector3.UP * 0.5).normalized() * long * 0.5
		kit.tube(
			st,
			[turn * (root - out * 0.12), turn * bent, turn * tip],
			[0.035, 0.024, 0.005],
			{"sides": 5}
		)


# --- pieces -----------------------------------------------------------------


func _made(parts: Array, solid: Array) -> Array:
	return [parts, solid[0][0], solid[0][1], solid.slice(1)]


func _box(a: Vector3, c: Vector3, r: float) -> Array:
	## Too thick to walk through: the layout's "obstacles" lead paths round it.
	var shape := BoxShape3D.new()
	var flat := Vector3(c.x - a.x, 0, c.z - a.z)
	shape.size = Vector3(flat.length(), 2.0 + absf(c.y - a.y), r * 1.7)
	var x := flat.normalized()
	var turn := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	return [shape, Transform3D(turn, (a + c) * 0.5)]


func _plate_box(hub: Vector3, dir: Vector3) -> Array:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 3.0, 3.1)
	var turn := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	return [shape, Transform3D(turn, hub - dir * 0.25)]


func _lie(
	from: Vector3, to: Vector3, high: float, count: int, wander: float, on_ground: Callable
) -> Array:
	## The middle line of a bole lying on the ground from one point to the other.
	var side := (to - from).normalized().cross(Vector3.UP)
	var bend := rng.randf() * TAU
	var pts := []
	for i in range(count):
		var t := i / (count - 1.0)
		var p: Vector3 = on_ground.call(from.lerp(to, t))
		p += side * sin(t * 4.2 + bend) * wander + Vector3.UP * high
		pts.append(p)
	# A bole is stiff: it bridges the dips.
	for i in range(1, count - 1):
		var straight: float = lerpf(pts[0].y, pts[-1].y, i / (count - 1.0))
		pts[i].y = lerpf(pts[i].y, straight, 0.7)
	return pts


func _rings(pts: Array, radii: Array, rough: float) -> Array:
	## Cross-sections of a bole: fluted and lumpy, never a round pipe.
	var out := []
	var gone := 0.0
	var turn := rng.randf() * TAU
	for i in range(pts.size()):
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector3.UP.cross(fwd).normalized()
		var up := fwd.cross(side)
		if i > 0:
			gone += (pts[i] as Vector3).distance_to(pts[i - 1])
		var ring := []
		for k in range(SIDES + 1):
			var a := TAU * (k % SIDES) / SIDES
			var lump := lumps.get_noise_3d(cos(a) * 1.3 + turn, sin(a) * 1.3, gone * 0.9)
			var flute := sin(a * 5.0 + turn + gone * 0.35)
			var r := float(radii[i]) * (1.0 + rough * (lump * 1.6 + flute * 0.55))
			ring.append((pts[i] as Vector3) + (side * cos(a) + up * sin(a)) * r)
		out.append(ring)
	return out


func _ragged(rings: Array, deep: float) -> void:
	## The open end broken off unevenly.
	var last: Array = rings[-1]
	var out := ((last[0] as Vector3) - (rings[-2][0] as Vector3)).normalized()
	for k in range(SIDES):
		last[k] += out * deep * (lumps.get_noise_1d(k * 3.1) + 0.25 * sin(k * 2.4))
	last[SIDES] = last[0]


func _shrunk(ring: Array, middle: Vector3, share: float) -> Array:
	var out := []
	for p: Vector3 in ring:
		out.append(p.lerp(middle + (p - middle) * share, 1.0))
	return out


func _mossy(most: float) -> Callable:
	return func(n: Vector3) -> float: return most * smoothstep(-0.2, 0.75, n.y)


func _plain(moss: float) -> Callable:
	return func(_n: Vector3) -> float: return moss


func _skin(st: SurfaceTool, rings: Array, moss: Callable, shade := 1.0, flat := false) -> void:
	## A smooth surface through rows of points. flat lays the grain on it as on earth.
	var rows := rings.size()
	var cols: int = rings[0].size()
	var closed: bool = (rings[0][0] as Vector3).is_equal_approx(rings[0][cols - 1])
	var norms := []
	var uvs := []
	var gone := 0.0
	# The grain runs true along the bole: one measure round for every row.
	var step := 0.0
	for k in range(1, cols):
		step += (rings[0][k] as Vector3).distance_to(rings[0][k - 1]) * 0.5 / (cols - 1)
		step += (rings[-1][k] as Vector3).distance_to(rings[-1][k - 1]) * 0.5 / (cols - 1)
	for i in range(rows):
		var nr := []
		var ur := []
		if i > 0:
			gone += (rings[i][0] as Vector3).distance_to(rings[i - 1][0])
		for k in range(cols):
			var before := k - 1 if k > 0 else (cols - 2 if closed else 0)
			var after := k + 1 if k < cols - 1 else (1 if closed else k)
			var dk: Vector3 = (rings[i][after] as Vector3) - rings[i][before]
			var di: Vector3 = (
				(rings[mini(i + 1, rows - 1)][k] as Vector3) - rings[maxi(i - 1, 0)][k]
			)
			var n := dk.cross(di)
			nr.append(n.normalized() if n.length() > 1e-6 else Vector3.UP)
			var p: Vector3 = rings[i][k]
			ur.append(Vector2(p.x - p.z * 0.6, p.y) if flat else Vector2(step * k, gone))
		norms.append(nr)
		uvs.append(ur)
	for i in range(rows - 1):
		for k in range(cols - 1):
			for v in [[i, k], [i + 1, k + 1], [i, k + 1], [i, k], [i + 1, k], [i + 1, k + 1]]:
				var n: Vector3 = norms[v[0]][v[1]]
				st.set_color(Color(moss.call(n), shade, 0.0, 0.5))
				st.set_uv(uvs[v[0]][v[1]])
				st.set_uv2(Vector2.ZERO)
				st.set_normal(n)
				st.add_vertex(rings[v[0]][v[1]])


func _on_skin(rings: Array, round: float, along: float) -> Array:
	## [point, normal] on a bole: round 0 to 1 from its right side over the top, along 0 to 1.
	var i := clampi(int(along * (rings.size() - 1)), 0, rings.size() - 2)
	var t := along * (rings.size() - 1) - i
	var k := int(round * SIDES) % SIDES
	var s := round * SIDES - floorf(round * SIDES)
	var a: Vector3 = (rings[i][k] as Vector3).lerp(rings[i][k + 1], s)
	var c: Vector3 = (rings[i + 1][k] as Vector3).lerp(rings[i + 1][k + 1], s)
	var n: Vector3 = ((rings[i][k + 1] as Vector3) - rings[i][k]).cross(c - a).normalized()
	return [a.lerp(c, t), n]


func _stripped(st: SurfaceTool, rings: Array, round: float, along: float, metres: float) -> void:
	## A strip of bark torn away: bare wood, ragged at its edges, a finger's depth proud.
	var long: float = (rings[0][0] as Vector3).distance_to(rings[-1][0])
	var rows := []
	for i in range(7):
		var t := i / 6.0
		var wide := 0.017 * sin(PI * clampf(t, 0.04, 0.96)) * rng.randf_range(0.6, 1.3)
		var here := clampf(along + t * metres / long, 0.0, 0.99)
		var sway := round + 0.01 * sin(t * 5.0 + along * 30.0)
		var row := []
		for s in [-1.0, -0.4, 0.4, 1.0]:
			var on := _on_skin(rings, fposmod(sway + wide * s, 1.0), here)
			row.append(
				(on[0] as Vector3) + (on[1] as Vector3) * (0.018 if absf(s) < 0.9 else -0.01)
			)
		rows.append(row)
	_skin(st, rows, _plain(0.0), rng.randf_range(0.7, 1.0))


func _burrs(st: SurfaceTool, rings: Array, count: int) -> void:
	for k in range(count):
		var on := _on_skin(rings, rng.randf_range(0.0, 0.5), rng.randf_range(0.1, 0.9))
		var r := rng.randf_range(0.12, 0.26)
		kit.rock(st, on[0], Vector3(r * 1.3, r, r * 1.2), 0.4, rng.randi(), 0.85, 8)


func _brackets(st: SurfaceTool, rings: Array, count: int) -> void:
	## Shelves of dead bracket fungus, in steps up the shaded side.
	for k in range(count):
		var on := _on_skin(rings, rng.randf_range(0.0, 0.12), rng.randf_range(0.1, 0.9))
		var out := on[1] as Vector3
		out = Vector3(out.x, 0, out.z).normalized()
		var side := out.cross(Vector3.UP)
		var r := rng.randf_range(0.07, 0.17)
		var tip := []
		var root := []
		var under := []
		for j in range(7):
			var a := PI * j / 6.0
			tip.append((on[0] as Vector3) + (side * -cos(a) + out * sin(a)) * r)
			root.append((on[0] as Vector3) + Vector3.UP * 0.05)
			under.append((on[0] as Vector3) + Vector3.DOWN * 0.05)
		_skin(st, [tip, root], _plain(0.0), 2.6)
		_skin(st, [under, tip], _plain(0.0), 1.4)


func _tufts(st: SurfaceTool, rings: Array, count: int) -> void:
	## Polypody along the top, where moss holds the wet.
	for k in range(count):
		var on := _on_skin(rings, rng.randf_range(0.17, 0.33), rng.randf_range(0.04, 0.94))
		for j in range(3):
			var out := _jog(1.0)
			out = Vector3(out.x, 0, out.z).normalized()
			var size := rng.randf_range(0.2, 0.36)
			kit.card(
				st,
				(on[0] as Vector3) - Vector3.UP * 0.03,
				(out + Vector3.UP * 0.8).normalized(),
				out.cross(Vector3.UP),
				{
					"cell": kit.FERN,
					"w": size * 0.55,
					"h": size,
					"tint": Color(0.17, 0.225, 0.1),
					"normal": Vector3.UP,
					"droop": 0.12,
					"segs": 2,
					"root": 0.4,
					"rand": rng.randf()
				}
			)


func _break(
	st: SurfaceTool, ring: Array, middle: Vector3, out: Vector3, r: float, count: int, long: float
) -> void:
	## Where a bole broke: a sunk, torn face with staves of wood standing out of it.
	var rows := [ring]
	for s in [0.72, 0.4, 0.0]:
		var row := []
		for k in range(SIDES + 1):
			var jag := lumps.get_noise_2d((k % SIDES) * 2.3, s * 9.0) * r * 0.7
			var p: Vector3 = middle + ((ring[k] as Vector3) - middle) * s
			row.append(p + out * (jag - r * 0.12 * (1.0 - s)))
		rows.append(row)
	# Rows must run the way the face looks, or it is wound inside out.
	var way: Vector3 = ((ring[1] as Vector3) - ring[0]).cross((rows[1][0] as Vector3) - ring[0])
	if way.dot(out) < 0.0:
		for row: Array in rows:
			row.reverse()
	_skin(st, rows, _plain(0.0), 0.75)
	for k in range(count):
		var a := rng.randf() * TAU
		var spoke: Vector3 = (ring[int(a / TAU * SIDES)] as Vector3) - middle
		var p := middle + spoke * sqrt(rng.randf()) * 0.95
		var reach := long * pow(rng.randf_range(0.25, 1.0), 1.5)
		_spike(st, p - out * 0.12, p + out * reach + _jog(0.09), r * rng.randf_range(0.08, 0.19))


func _out(pts: Array, end: int) -> Vector3:
	var inward := 1 if end == 0 else -2
	return ((pts[end] as Vector3) - pts[inward]).normalized()


func _spike(st: SurfaceTool, from: Vector3, to: Vector3, r: float) -> void:
	## A flat stave, split along the grain to a point.
	var way := (to - from).normalized()
	var side := way.cross(_jog(1.0)).normalized()
	var thin := way.cross(side)
	var foot := [
		from + side * r, from + thin * r * 0.4, from - side * r * 0.9, from - thin * r * 0.35
	]
	for k in range(4):
		var p: Vector3 = foot[k]
		var q: Vector3 = foot[(k + 1) % 4]
		var n := (to - p).cross(q - p).normalized()
		if n.dot((p + q) * 0.5 - from) < 0.0:
			n = -n
		var shade := rng.randf_range(0.75, 1.1)
		for v: Vector3 in [p, to, q] if (to - p).cross(q - p).dot(n) < 0.0 else [p, q, to]:
			st.set_color(Color(0.0, shade, 0.0, 0.5))
			st.set_uv(Vector2((v - from).dot(side) + k, (v - from).dot(way)))
			st.set_uv2(Vector2.ZERO)
			st.set_normal(n)
			st.add_vertex(v)


func _stave(st: SurfaceTool, at: Vector3, long: float) -> void:
	## A splinter lying where it fell.
	var a := rng.randf() * TAU
	var way := Vector3(cos(a), rng.randf_range(0.0, 0.12), sin(a))
	var length := long * rng.randf_range(0.6, 1.4)
	var from := at + Vector3.UP * 0.03
	_spike(st, from, from + way * length, length * rng.randf_range(0.08, 0.16))


func _stub(
	bark: SurfaceTool, torn: SurfaceTool, from: Vector3, way: Vector3, r: float, long: float
) -> void:
	## A limb broken off short, with its torn end.
	var d := way.normalized()
	var pts := [from]
	for i in range(3):
		d = (d + _jog(0.22)).normalized()
		pts.append((pts[-1] as Vector3) + d * long / 3.0)
	var radii := [r * 1.25, r, r * 0.86, r * 0.74]
	var rings := _rings(pts, radii, 0.09)
	_skin(bark, rings, _mossy(0.45))
	_break(torn, rings[-1], pts[-1], d, r * 0.74, 7, 0.4)


func _jog(far: float) -> Vector3:
	return (
		Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		* far
	)
