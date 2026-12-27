extends "res://tools/world/levels/ballywrack_buildings.gd"
## What lies about in Ballywrack (World & Levels tool, not shipped): fish racks,
## washing, turf, currachs, creels, wreck salvage, and the pitches of the people
## who serve the town. Each prop in the layout's "ballywrack" object is one
## [kind, x, y, yaw, size] entry. Original work.

const CLOTHS := [
	Color(0.42, 0.13, 0.09, 0.0),
	Color(0.14, 0.2, 0.33, 0.0),
	Color(0.5, 0.47, 0.39, 0.0),
	Color(0.5, 0.37, 0.12, 0.0),
	Color(0.24, 0.25, 0.27, 0.0)
]
const WRACK := Color(0.14, 0.1, 0.04, 0.0)
const TURF := Color(0.075, 0.052, 0.036, 0.0)
const CLAY := Color(0.34, 0.22, 0.14, 0.0)
const STRAW := Color(0.4, 0.33, 0.18, 0.0)
const FISH := Color(0.4, 0.38, 0.33, 0.0)
const COAL := Color(1.0, 0.32, 0.06, 0.0)
## Kinds the hero can bump into, with a box (half width, height, half depth).
const SOLID := {
	"fish_rack": Vector3(1.9, 1.8, 0.3),
	"turf_rick": Vector3(1.5, 1.5, 0.8),
	"currach": Vector3(2.4, 0.9, 0.75),
	"creels": Vector3(0.8, 1.0, 0.6),
	"casks": Vector3(0.7, 1.0, 0.7),
	"salvage": Vector3(1.0, 1.0, 0.8),
	"anchor": Vector3(0.9, 0.7, 0.5),
	"figurehead": Vector3(0.4, 2.4, 0.4),
	"lantern_post": Vector3(0.2, 2.4, 0.2),
	"cart": Vector3(1.4, 1.1, 0.8),
	"timber_stack": Vector3(1.8, 1.1, 1.0),
	"wreck_ribs": Vector3(2.4, 1.6, 1.1),
	"sheep": Vector3(0.6, 0.9, 0.35),
}


func prop(holder: Node, p: Array, i: int) -> void:
	var kind: String = p[0]
	begin(p[1], p[2], null, p[3])
	var size: float = p[4] if p.size() > 4 else 0.0
	if size > 0.0:
		call("_p_" + kind, size)
	else:
		call("_p_" + kind)
	var box: BoxShape3D = null
	var lift := Transform3D()
	if SOLID.has(kind):
		var s: Vector3 = SOLID[kind]
		box = BoxShape3D.new()
		box.size = Vector3(s.x * 2.0, s.y, s.z * 2.0)
		lift.origin.y = s.y * 0.5
	finish(holder, "P%02d_%s" % [i, kind], box, lift)


func landmark(holder: Node, l: Dictionary) -> void:
	var id: String = l["id"]
	var x: float = l["pos"][0]
	var y: float = l["pos"][1]
	match String(l["kind"]):
		"bawn_gate", "hull_forge", "tower_house", "stair_gate":
			call(l["kind"], holder, id, x, y)
		"town_rag_tree":
			d.call("_rag_tree", holder, id, x, y)
		"stash_currach":
			begin(x, y, [86.4, 62.0])
			_stash_currach()
			finish(holder, "LM_" + id)
		"salvor_stall":
			begin(x, y, null, 38.0)
			_salvor_stall()
			finish(holder, "LM_" + id)
		_:
			begin(x, y, _faces(id))
			call("_lm_" + String(l["kind"]))
			var r: float = l.get("block", 0.0)
			finish(
				holder,
				"LM_" + id,
				b.call("_cyl", r, 1.4) if r > 0.0 else null,
				Transform3D(Basis(), Vector3(0, 0.7, 0))
			)


## Slabs breaking from the turf along the edges that face away from the camera.
func brink(holder: Node, spots: Array) -> void:
	begin(spots[0].x, spots[0].y)
	for p: Vector2 in spots:
		for k in range(4):
			var q := p + Vector2(rng.randf_range(-1.3, 1.3), rng.randf_range(-1.3, 1.3))
			var big := rng.randf_range(0.45, 1.05)
			var h: float = (
				minf(b.h_at(q.x, q.y), b.h_at(p.x, p.y)) - big * rng.randf_range(0.1, 0.5)
			)
			KIT.rock(
				st,
				w3(q.x, q.y, h) - xf.origin,
				Vector3(big * 1.2, big * 0.75, big),
				BLOCK.lerp(BASALT, rng.randf_range(0.3, 1.0)),
				rng
			)
	xf.basis = Basis()
	finish(holder, "Brink")


func _faces(id: String) -> Array:
	match id:
		"holy_well":
			return [81.0, 66.0]
		"lamp_bench":
			return [92.6, 73.0]
		"forge":
			return [68.0, 60.0]
	return [xf.origin.x + 200.0, -xf.origin.z - 200.0]


# --- shore work ---------------------------------------------------------------


func _p_fish_rack() -> void:
	## Split fish drying by the tail on rails between ash poles.
	for sx in [-1.8, 0.0, 1.8]:
		for sz in [-0.35, 0.35]:
			KIT.beam(st, on_ground(sx, sz, -0.2), on_ground(sx, -sz * 0.25, 1.95), 0.08, GREY_OAK)
	for h in [1.75, 1.2]:
		KIT.beam(st, on_ground(-2.0, 0, h), on_ground(2.0, 0, h), 0.06, GREY_OAK)
		var x := -1.7
		while x < 1.75:
			if rng.randf() < 0.86:
				var at := on_ground(x, 0.03, h)
				var tall := rng.randf_range(0.32, 0.46)
				var w := rng.randf_range(0.06, 0.1)
				var tone := FISH * rng.randf_range(0.6, 1.05)
				var tw := Vector3(w, 0, rng.randf_range(-0.05, 0.05))
				var mid := at - Vector3(0, tall * 0.55, 0)
				var tip := at - Vector3(rng.randf_range(-0.03, 0.03), tall, 0)
				for s in [1.0, -1.0]:
					var o := Vector3(0, 0, s)
					KIT.tri(st, at, mid - tw, mid + tw, tone, o)
					KIT.tri(st, mid - tw, mid + tw, tip, tone * 0.85, o)
			x += rng.randf_range(0.17, 0.25)


func _p_wash_line(span: float) -> void:
	## Dull period dyes on a sagging line: madder, woad, undyed, a saffron shirt.
	var a := on_ground(-span * 0.5, 0, 1.95)
	var c := on_ground(span * 0.5, 0, 1.85)
	for q in [[a, -0.12], [c, 0.12]]:
		var top: Vector3 = q[0]
		KIT.beam(st, on_ground(top.x, 0, -0.3), top + Vector3(0, 0.12, 0), 0.1, GREY_OAK)
	var prev := a
	var n := 28
	var line := []
	for k in range(n + 1):
		var t := float(k) / n
		var p := a.lerp(c, t) - Vector3(0, 0.45 * sin(PI * t), 0)
		if k:
			KIT.beam(st, prev, p, 0.022, ROPE)
		line.append(p)
		prev = p
	var k := 2
	var i := 0
	while k < n - 4:
		var wide := rng.randi_range(3, 5)
		_hung_cloth(line[k], line[mini(k + wide, n)], rng.randf_range(0.7, 1.15), CLOTHS[i % 5])
		k += wide + 1
		i += 1


func _hung_cloth(p: Vector3, q: Vector3, drop: float, col: Color) -> void:
	var nx := 7
	var ny := 4
	var phase := rng.randf() * TAU
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / nx
		var v := float(j) / ny
		var c: Vector3 = p.lerp(q, u * (1.0 - 0.06 * v) + 0.03 * v)
		var fold := sin(u * 15.0 + phase) * 0.05 * (0.3 + v)
		return (
			c
			+ Vector3(0.05 * v, -drop * v * (1.0 + 0.06 * sin(u * 5.0 + phase)), fold + 0.1 * v * v)
		)
	for i in range(nx):
		for j in range(ny):
			var tone := col * (0.78 + 0.3 * (0.5 + 0.5 * sin(float(i) / nx * 15.0 + phase)))
			for s in [1.0, -1.0]:
				KIT.quad(
					st,
					at.call(i, j),
					at.call(i + 1, j),
					at.call(i + 1, j + 1),
					at.call(i, j + 1),
					tone * (1.0 if s > 0 else 0.7),
					Vector3(0, 0, s)
				)


func _p_turf_rick() -> void:
	## Cut turf footed and stacked, a few sods fallen off the end.
	for layer in range(6):
		var len_m := 2.8 - layer * 0.26
		var n := int(len_m / 0.3)
		for side in range(3 if layer < 4 else 2):
			for k in range(n):
				var x := -len_m * 0.5 + (k + 0.5) * 0.3 + rng.randf_range(-0.03, 0.03)
				var z := (side - (1.0 if layer < 4 else 0.5)) * (0.46 - layer * 0.03)
				var turn := Transform3D(
					Basis(Vector3.UP, rng.randf_range(-0.16, 0.16)),
					on_ground(x, z, 0.12 + layer * 0.21)
				)
				KIT.box(
					st,
					turn,
					Vector3.ZERO,
					Vector3(0.24, 0.18, 0.44),
					TURF * rng.randf_range(0.8, 1.7)
				)
	for k in range(9):
		var p := on_ground(rng.randf_range(1.3, 2.2), rng.randf_range(-0.8, 0.8), 0.08)
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, rng.randf() * 3.0), p),
			Vector3.ZERO,
			Vector3(0.24, 0.16, 0.42),
			TURF * 1.3
		)


## A currach's skin: `flip` puts it keel up, tarred hide over laths.
func _currach_shell(at: Transform3D, length: float) -> void:
	var stations := 14
	var ribs := 8
	var grid := []
	for i in range(stations + 1):
		var u := float(i) / stations
		var row := []
		# Pointed, lifted bow at +x, square stern at -x.
		var w := (
			0.66 * minf(1.0, pow((1.0 - u) * 2.6, 0.55)) * lerpf(0.86, 1.0, smoothstep(0.0, 0.3, u))
		)
		var deep := 0.56 * lerpf(1.0, 0.75, smoothstep(0.6, 1.0, u))
		for j in range(ribs + 1):
			var ang := PI * j / ribs
			var y := pow(sin(ang), 0.7) * deep
			row.append(
				at * Vector3((u - 0.5) * length, y - 0.25 * smoothstep(0.65, 1.0, u), cos(ang) * w)
			)
		grid.append(row)
	for i in range(stations):
		for j in range(ribs):
			var mid: Vector3 = (grid[i][j] + grid[i + 1][j + 1]) * 0.5
			var out := mid - at * Vector3(((i + 0.5) / stations - 0.5) * length, 0.0, 0.0)
			var tone := TAR * (1.25 + 0.22 * float(i % 2)) + Color(0.012, 0.01, 0.008, 0)
			KIT.quad(st, grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1], tone, out)
			KIT.quad(st, grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1], OAK, -out)
	for j in [0, ribs]:
		for i in range(stations):
			KIT.beam(st, grid[i][j], grid[i + 1][j], 0.07, GREY_OAK)
	for j in range(ribs):
		KIT.tri(
			st,
			grid[0][j],
			grid[0][j + 1],
			at * Vector3(-length * 0.5, 0, 0),
			OAK,
			at.basis * Vector3.LEFT
		)


func _p_currach() -> void:
	## Keel up on two rows of stones, above the tide and out of the wind.
	for sx in [-1.5, 1.2]:
		for sz in [-0.55, 0.0, 0.55]:
			KIT.rock(st, on_ground(sx, sz, 0.1), Vector3(0.24, 0.2, 0.22), BLOCK, rng)
	_currach_shell(Transform3D(Basis(Vector3.BACK, 0.03), on_ground(0, 0, 0.3)), 5.0)
	for s in [-0.95, 1.1]:
		var o := on_ground(-0.6, s, 0.05)
		KIT.beam(st, o, o + Vector3(2.7, 0.05, 0.15 * s), 0.06, GREY_OAK)


func _p_net_heap() -> void:
	for k in range(26):
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.8)
		var h := 0.42 * (1.0 - r / 0.95)
		var p := on_ground(cos(ang) * r, sin(ang) * r, h * 0.5 + 0.05)
		KIT.rock(
			st,
			p,
			Vector3(0.24, 0.08 + h * 0.4, 0.2),
			Color(0.19, 0.155, 0.1, 0) * rng.randf_range(0.7, 1.2),
			rng
		)
	var prev := on_ground(0.8, 0.0, 0.05)
	for k in range(1, 22):
		var ang := k * 0.5
		var p := on_ground(cos(ang) * (0.9 + 0.03 * k), sin(ang) * (0.8 + 0.02 * k), 0.05)
		KIT.beam(st, prev, p, 0.05, ROPE)
		if k % 3 == 0:
			KIT.rock(st, p, Vector3(0.09, 0.08, 0.09), Color(0.42, 0.34, 0.24, 0), rng)
		prev = p


func _p_creels() -> void:
	## Wicker pots and back-creels, one full of wrack.
	var spots := [[-0.45, 0.0, 0.0], [0.4, 0.15, 0.0], [0.0, -0.45, 0.0], [-0.05, 0.05, 0.55]]
	for q in spots:
		var p := on_ground(q[0], q[1], q[2])
		KIT.prism(st, Transform3D(), p, 0.24, 0.34, 0.52, 10, ROPE * 0.75, DARK)
		for h in [0.1, 0.27, 0.45]:
			KIT.prism(
				st,
				Transform3D(),
				p + Vector3(0, h, 0),
				0.27 + h * 0.18,
				0.27 + h * 0.18,
				0.05,
				10,
				ROPE * 1.05,
				ROPE
			)
	for k in range(9):
		KIT.rock(
			st,
			on_ground(0.4 + rng.randf_range(-0.2, 0.2), 0.15 + rng.randf_range(-0.2, 0.2), 0.55),
			Vector3(0.16, 0.08, 0.12),
			WRACK,
			rng
		)


func cask(p: Vector3, lying := false, turn := 0.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), p)
	if lying:
		t = Transform3D(
			Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI * 0.5), p + Vector3(0, 0.33, 0)
		)
		t.origin += t.basis * Vector3(0, -0.42, 0)
	var tone := OAK.lerp(GREY_OAK, rng.randf_range(0.2, 0.8))
	KIT.prism(st, t, Vector3.ZERO, 0.27, 0.34, 0.42, 12, tone, tone)
	KIT.prism(st, t, Vector3(0, 0.42, 0), 0.34, 0.27, 0.42, 12, tone, tone * 0.7)
	for h in [0.1, 0.32, 0.52, 0.74]:
		var r := lerpf(0.285, 0.345, 1.0 - absf(h - 0.42) / 0.42)
		KIT.prism(st, t, Vector3(0, h - 0.025, 0), r, r, 0.05, 12, IRON * 1.4, IRON)


func _p_casks() -> void:
	cask(on_ground(-0.35, -0.2))
	cask(on_ground(0.38, -0.3))
	cask(on_ground(0.1, 0.5), true, rng.randf() * TAU)
	KIT.box(
		st,
		Transform3D(Basis(Vector3.UP, 0.3), on_ground(-0.35, -0.2, 0.9)),
		Vector3.ZERO,
		Vector3(0.5, 0.1, 0.4),
		GREY_OAK
	)


func crate(p: Vector3, s: Vector3, turn: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), p + Vector3(0, s.y * 0.5, 0))
	KIT.box(st, t, Vector3.ZERO, s * 0.96, OAK)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			KIT.box(
				st,
				t,
				Vector3(sx * s.x * 0.47, 0, sz * s.z * 0.47),
				Vector3(0.09, s.y, 0.09),
				GREY_OAK
			)
	for h in [-0.36, 0.0, 0.36]:
		for sz in [-1.0, 1.0]:
			KIT.box(
				st,
				t,
				Vector3(0, h * s.y, sz * s.z * 0.49),
				Vector3(s.x, s.y * 0.24, 0.05),
				GREY_OAK * rng.randf_range(0.65, 1.0)
			)
		for sx in [-1.0, 1.0]:
			KIT.box(
				st,
				t,
				Vector3(sx * s.x * 0.49, h * s.y, 0),
				Vector3(0.05, s.y * 0.24, s.z),
				GREY_OAK * rng.randf_range(0.65, 1.0)
			)


func _p_salvage() -> void:
	## Cargo off a wreck: crates, a chest, a sack burst open, a ship's block.
	crate(on_ground(-0.45, -0.2), Vector3(0.95, 0.7, 0.75), 0.2)
	crate(on_ground(-0.4, -0.15, 0.7), Vector3(0.6, 0.45, 0.5), 0.7)
	crate(on_ground(0.55, 0.15), Vector3(0.7, 0.5, 0.6), -0.4)
	for k in range(4):
		KIT.rock(
			st,
			on_ground(0.3 + 0.35 * k - 0.4, 0.75, 0.15),
			Vector3(0.27, 0.2, 0.22),
			SAIL * rng.randf_range(0.7, 1.0),
			rng
		)
	KIT.beam(st, on_ground(-1.1, 0.55, 0.06), on_ground(1.5, 0.95, 0.1), 0.12, GREY_OAK)


func _p_anchor() -> void:
	## A great iron-bound anchor nobody could use and nobody would leave.
	var t := Transform3D(Basis(Vector3.BACK, 0.32), on_ground(0, 0, 0.45))
	KIT.beam(st, t * Vector3(-1.4, 0, 0), t * Vector3(1.2, 0, 0), 0.16, IRON * 1.6)
	var prev := t * Vector3(1.2, 0, -0.85)
	for k in range(1, 9):
		var ang := lerpf(-0.95, 0.95, k / 8.0)
		var p := t * Vector3(1.2 - (1.0 - cos(ang)) * 1.3, 0, sin(ang) * 1.05)
		if k > 0:
			KIT.beam(st, prev, p, 0.15, IRON * 1.6)
		prev = p
	KIT.beam(st, t * Vector3(-1.1, -0.45, 0.35), t * Vector3(-1.1, 0.9, -0.3), 0.2, OAK)


func _p_figurehead() -> void:
	stem_post(0.0, 0.0, 2.9, 1.0)


func _p_wrack_heap() -> void:
	for k in range(16):
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.1
		var h := 0.5 * (1.0 - r / 1.5)
		KIT.rock(
			st,
			on_ground(cos(ang) * r, sin(ang) * r * 0.65, h * 0.4),
			Vector3(0.4, 0.1 + h * 0.4, 0.3),
			WRACK * 0.6,
			rng
		)
	_fronds(150, 1.5, 0.62)
	# The fork they left standing in it.
	KIT.beam(st, on_ground(0.3, 0, 0.3), on_ground(0.55, 0.1, 1.75), 0.05, GREY_OAK)


## Limp straps of kelp thrown every way over a heap `r` metres across.
func _fronds(count: int, r_max: float, tall: float) -> void:
	for k in range(count):
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * r_max
		var h := tall * (1.0 - r / (r_max * 1.12))
		var p := on_ground(cos(ang) * r, sin(ang) * r * 0.65, h + 0.04)
		var turn := ang + rng.randf_range(-1.4, 1.4)
		var reach := rng.randf_range(0.3, 0.75)
		var q := on_ground(
			cos(ang) * r + cos(turn) * reach,
			sin(ang) * r * 0.65 + sin(turn) * reach * 0.8,
			maxf(h - 0.25, 0.03)
		)
		var side := Vector3(-sin(turn), 0, cos(turn)) * rng.randf_range(0.035, 0.09)
		var tone := WRACK.lerp(Color(0.21, 0.165, 0.06, 0), rng.randf() * rng.randf())
		var mid := (p + q) * 0.5 + Vector3(0, 0.07, 0)
		KIT.quad(st, p - side, p + side, mid + side, mid - side, tone, Vector3.UP)
		KIT.quad(st, mid - side, mid + side, q + side * 0.4, q - side * 0.4, tone * 0.8, Vector3.UP)


func _p_midden() -> void:
	for k in range(60):
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.3
		var pale := Color(0.46, 0.44, 0.39, 0) if k % 3 else Color(0.1, 0.11, 0.15, 0)
		KIT.rock(
			st,
			on_ground(cos(ang) * r, sin(ang) * r, 0.2 * (1.0 - r / 1.4)),
			Vector3(0.1, 0.05, 0.08),
			pale,
			rng
		)


func _p_oars() -> void:
	for k in range(5):
		var x := -0.5 + k * 0.26
		var foot := on_ground(x, 0.3)
		var tip := on_ground(x + 0.1, -0.35, 2.9 + rng.randf() * 0.3)
		KIT.beam(st, foot, tip, 0.07, GREY_OAK)
		var blade := foot.lerp(tip, 0.88)
		KIT.box(
			st,
			Transform3D(Basis(Vector3.RIGHT, -0.22), blade),
			Vector3.ZERO,
			Vector3(0.16, 0.75, 0.04),
			OAK
		)


func _p_lantern_post() -> void:
	KIT.beam(st, on_ground(0, 0, -0.3), on_ground(0.04, 0, 2.7), 0.14, GREY_OAK)
	KIT.beam(st, on_ground(0, 0, 2.55), on_ground(0.6, 0, 2.62), 0.09, GREY_OAK)
	KIT.beam(st, on_ground(0.02, 0, 2.05), on_ground(0.44, 0, 2.55), 0.07, GREY_OAK)
	for k in range(5):
		KIT.rock(
			st,
			on_ground(cos(k * 1.3) * 0.24, sin(k * 1.3) * 0.24, 0.04),
			Vector3(0.16, 0.13, 0.14),
			BLOCK,
			rng
		)
	lantern(on_ground(0.55, 0, 2.55))


func _p_sheep() -> void:
	## Small, wet, long-woolled hill sheep with dark faces.
	var wool := Color(0.4, 0.385, 0.34, 0) * rng.randf_range(0.8, 1.05)
	for sx in [-0.28, 0.26]:
		for sz in [-0.12, 0.12]:
			KIT.beam(st, on_ground(sx, sz), on_ground(sx, sz, 0.4), 0.06, TAR)
	for k in range(22):
		var u := rng.randf_range(-0.42, 0.42)
		var ang := rng.randf_range(-0.5, PI + 0.5)
		var r := 0.2 * sqrt(1.0 - pow(u / 0.55, 2.0))
		KIT.rock(
			st,
			on_ground(u, 0, 0.55) + Vector3(0, sin(ang) * r, cos(ang) * r),
			Vector3(0.17, 0.14, 0.14),
			wool * rng.randf_range(0.85, 1.1),
			rng
		)
	var grazing := rng.randf() < 0.6
	var head := on_ground(0.68 if grazing else 0.62, 0.0, 0.2 if grazing else 0.85)
	KIT.beam(st, on_ground(0.4, 0, 0.62), head, 0.16, wool * 0.9)
	KIT.beam(st, head, head + Vector3(0.18, -0.1, 0.0), 0.12, TAR)
	for s in [-1.0, 1.0]:
		KIT.beam(st, head, head + Vector3(-0.06, 0.02, 0.15 * s), 0.05, TAR)


func _p_steps(length: float) -> void:
	## Treads of flat beach stone let into the falling path.
	var x := -length * 0.5
	while x < length * 0.5:
		var tread := rng.randf_range(0.62, 0.85)
		# Two or three slabs butt together across each tread, worn and tilted.
		var cut := rng.randf_range(-0.5, 0.5)
		var ends := [-1.55 - rng.randf() * 0.25, cut, 1.55 + rng.randf() * 0.25]
		for q in range(2):
			var z0: float = ends[q]
			var z1: float = ends[q + 1]
			var tilt := Basis.from_euler(
				Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.05, 0.05), 0.0)
			)
			var at := Transform3D(tilt, on_ground(x + tread * 0.5, (z0 + z1) * 0.5, -0.02))
			var tone := (
				# Pale enough that the hero, in dark clothes, stands out on them.
				BLOCK.lerp(Color(0.32, 0.29, 0.245, 0.25), rng.randf_range(0.2, 0.7))
				* Color(1.3, 1.3, 1.3, 1)
			)
			KIT.box(st, at, Vector3.ZERO, Vector3(tread - 0.07, 0.2, z1 - z0 - 0.05), tone)
		for s in [-1.0, 1.0]:
			if rng.randf() < 0.7:
				KIT.rock(
					st,
					on_ground(x, s * rng.randf_range(1.9, 2.2), 0.05),
					Vector3(0.3, 0.2, 0.24),
					BLOCK,
					rng
				)
		x += tread + rng.randf_range(0.0, 0.12)


## Rock breaking through the turf: a bed of lichened slabs, half sunk.
func _p_outcrop(size: float) -> void:
	for k in range(int(4 + size * 4)):
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * size
		var big := rng.randf_range(0.35, 0.75) * (1.2 - 0.5 * r / size)
		KIT.rock(
			st,
			on_ground(cos(ang) * r, sin(ang) * r * 0.6, big * 0.12),
			Vector3(big * 1.3, big * 0.55, big * 0.9),
			BLOCK.lerp(BASALT, rng.randf()) * Color(0.72, 0.7, 0.64, 1.0),
			rng
		)


func _p_timber_stack() -> void:
	## Wreck planks and yards sorted for burning or building.
	for layer in range(4):
		for k in range(6 - layer):
			var z := (k - (5 - layer) * 0.5) * 0.3
			var o := on_ground(rng.randf_range(-0.2, 0.2), z, 0.14 + layer * 0.24)
			var half := Vector3(rng.randf_range(1.2, 1.9), 0, rng.randf_range(-0.06, 0.06))
			KIT.beam(
				st, o - half, o + half, rng.randf_range(0.18, 0.26), OAK.lerp(GREY_OAK, rng.randf())
			)
	for s in [-0.9, 0.9]:
		KIT.beam(st, on_ground(s, -1.0, -0.2), on_ground(s, -0.95, 1.1), 0.11, GREY_OAK)
		KIT.beam(st, on_ground(s, 1.0, -0.2), on_ground(s, 0.95, 1.1), 0.11, GREY_OAK)


func _p_wreck_ribs() -> void:
	## Frames of a broken hull dragged up from the strand, waiting for the saw.
	for k in range(5):
		var x := -1.8 + k * 0.9
		var tall := rng.randf_range(1.1, 2.3)
		for s in [-1.0, 1.0]:
			var prev := on_ground(x, 0, 0.1)
			var top := tall * rng.randf_range(0.6, 1.0)
			for j in range(1, 7):
				var u := j / 6.0
				var p := on_ground(x + 0.05 * j, s * 1.25 * sin(u * 1.35), 0.1 + top * u * u)
				KIT.beam(st, prev, p, 0.2 - 0.05 * u, OAK)
				prev = p
	KIT.beam(st, on_ground(-2.4, 0, 0.12), on_ground(2.6, 0, 0.12), 0.28, GREY_OAK)
	for k in range(3):
		KIT.beam(
			st,
			on_ground(-1.6, 1.0 + 0.1 * k, 0.45 + 0.28 * k),
			on_ground(1.4 - 0.5 * k, 1.1 + 0.1 * k, 0.45 + 0.28 * k),
			0.13,
			GREY_OAK
		)


func _p_cart() -> void:
	## A slide-car with block wheels, loaded with wrack.
	var t := Transform3D(Basis(Vector3.BACK, 0.1), on_ground(0, 0, 0.62))
	KIT.box(st, t, Vector3.ZERO, Vector3(1.9, 0.08, 1.05), GREY_OAK)
	for s in [-1.0, 1.0]:
		KIT.box(st, t, Vector3(0, 0.22, s * 0.52), Vector3(1.9, 0.34, 0.06), OAK)
		KIT.beam(st, t * Vector3(0.9, 0, s * 0.45), t * Vector3(2.4, 0.0, s * 0.36), 0.09, GREY_OAK)
		var hub := Transform3D(
			t.basis * Basis(Vector3.RIGHT, PI * 0.5), t * Vector3(-0.1, -0.12, s * 0.62)
		)
		KIT.prism(st, hub, Vector3(0, -0.05, 0), 0.5, 0.5, 0.1, 14, OAK, GREY_OAK)
	for k in range(26):
		var p := Vector3(
			rng.randf_range(-0.8, 0.8), 0.25 + rng.randf() * 0.25, rng.randf_range(-0.4, 0.4)
		)
		KIT.rock(st, t * p, Vector3(0.28, 0.12, 0.2), WRACK * rng.randf_range(0.6, 1.1), rng)
	for k in range(60):
		var p := Vector3(
			rng.randf_range(-0.85, 0.85), rng.randf_range(0.42, 0.62), rng.randf_range(-0.45, 0.45)
		)
		var q := (
			p
			+ Vector3(
				rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.0), rng.randf_range(-0.35, 0.35)
			)
		)
		var side := (q - p).cross(Vector3.UP).normalized() * 0.05
		KIT.quad(
			st,
			t * (p - side),
			t * (p + side),
			t * (q + side),
			t * (q - side),
			WRACK.lerp(Color(0.21, 0.165, 0.06, 0), rng.randf()),
			Vector3.UP
		)


## Lazy beds: spade ridges of turf and wrack, with last year's stalks.
func lazy_beds(holder: Node, r: Array, i: int) -> void:
	var c := Vector2(r[0] + r[2], r[1] + r[3]) * 0.5
	begin(c.x, c.y, null, r[4])
	var half := Vector2(r[2] - r[0], r[3] - r[1]) * 0.5
	var z := -half.y
	while z < half.y:
		for k in range(int(half.x * 2.0 / 0.7)):
			var x := -half.x + (k + 0.5) * 0.7
			var w := xf * Vector3(x, 0, z)
			if (
				d.call("taken", w.x, -w.z)
				or float(b.field_at(b.sd_sea, w.x, -w.z)) < 2.0
				or float(b.field_at(b.sd_walk, w.x, -w.z)) < 0.8
			):
				continue
			var tone := Color(0.1, 0.075, 0.05, 0).lerp(
				Color(0.13, 0.15, 0.06, 0), rng.randf() * 0.7
			)
			var g := ground(x, z)
			var ridge := 0.26 + 0.05 * sin(x * 3.0)
			for s in [-1.0, 1.0]:
				KIT.quad(
					st,
					Vector3(x - 0.36, g - 0.1, z + s * 0.55),
					Vector3(x + 0.36, g - 0.1, z + s * 0.55),
					Vector3(x + 0.36, g + ridge, z + s * 0.16),
					Vector3(x - 0.36, g + ridge, z + s * 0.16),
					tone,
					Vector3(0, 0.6, s)
				)
			KIT.quad(
				st,
				Vector3(x - 0.36, g + ridge, z - 0.16),
				Vector3(x + 0.36, g + ridge, z - 0.16),
				Vector3(x + 0.36, g + ridge, z + 0.16),
				Vector3(x - 0.36, g + ridge, z + 0.16),
				tone * 1.15,
				Vector3.UP
			)
			for q in range(3):
				var p := Vector3(
					x + rng.randf_range(-0.3, 0.3), g + ridge, z + rng.randf_range(-0.15, 0.15)
				)
				KIT.beam(
					st,
					p,
					(
						p
						+ Vector3(
							rng.randf_range(-0.15, 0.15),
							rng.randf_range(0.15, 0.4),
							rng.randf_range(-0.1, 0.1)
						)
					),
					0.03,
					Color(0.24, 0.24, 0.1, 0).lerp(STRAW, rng.randf())
				)
		z += 1.45
	finish(holder, "LazyBeds_%02d" % i)


# --- pitches ------------------------------------------------------------------


func _lm_town_fire() -> void:
	for k in range(13):
		var a := TAU * k / 13.0
		KIT.rock(
			st, on_ground(cos(a) * 0.95, sin(a) * 0.95, 0.07), Vector3(0.24, 0.18, 0.2), BLOCK, rng
		)
	for k in range(9):
		var a := TAU * k / 9.0 + 0.2
		KIT.beam(
			st,
			on_ground(cos(a) * 0.8, sin(a) * 0.8, 0.05),
			on_ground(-cos(a) * 0.08, -sin(a) * 0.08, 0.72),
			0.13,
			CHAR if k % 2 else OAK
		)
	for k in range(16):
		KIT.rock(
			glow(),
			on_ground(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.45, 0.45), 0.1),
			Vector3(0.13, 0.08, 0.12),
			COAL * rng.randf_range(0.5, 1.0),
			rng
		)
	# Settles made of thwarts and a snapped yard, drawn up round it.
	for q in [[-2.3, 0.6, 1.25], [0.6, 2.4, 0.15], [2.3, -0.8, 1.9], [-1.0, -2.3, 2.9]]:
		var t := Transform3D(Basis(Vector3.UP, q[2]), on_ground(q[0], q[1]))
		KIT.box(st, t, Vector3(0, 0.36, 0), Vector3(1.7, 0.1, 0.36), GREY_OAK)
		for e in [-0.6, 0.6]:
			KIT.box(st, t, Vector3(e, 0.16, 0), Vector3(0.16, 0.34, 0.3), OAK)
	for k in range(12):
		KIT.beam(
			st,
			on_ground(-1.9 + 0.13 * (k % 4), -1.4 - 0.5, 0.08 + 0.13 * (k / 4)),
			on_ground(-1.8 + 0.13 * (k % 4), -0.7, 0.08 + 0.13 * (k / 4)),
			0.12,
			GREY_OAK
		)


func _lm_forge() -> void:
	KIT.box(
		st, Transform3D(), Vector3(0, 0.35, 0), Vector3(1.6, 0.95, 1.1), Color(0.3, 0.3, 0.28, 1.0)
	)
	KIT.box(
		st,
		Transform3D(),
		Vector3(0, 1.2, -0.5),
		Vector3(1.6, 0.9, 0.2),
		Color(0.22, 0.215, 0.21, 1.0)
	)
	for k in range(18):
		KIT.rock(
			glow(),
			Vector3(rng.randf_range(-0.5, 0.5), 0.86, rng.randf_range(-0.3, 0.3)),
			Vector3(0.12, 0.07, 0.11),
			COAL * rng.randf_range(0.6, 1.0),
			rng
		)
	var t := Transform3D()
	KIT.prism(
		st,
		Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.9, 0.85, 0)),
		Vector3.ZERO,
		0.18,
		0.4,
		0.95,
		8,
		Color(0.2, 0.12, 0.075, 0),
		OAK
	)
	KIT.prism(st, t, on_ground(1.25, 0.7), 0.27, 0.24, 0.55, 9, OAK, GREY_OAK)
	KIT.box(st, t, on_ground(1.25, 0.7, 0.66), Vector3(0.3, 0.2, 0.2), IRON)
	KIT.box(st, t, on_ground(1.3, 0.7, 0.8), Vector3(0.62, 0.12, 0.22), IRON * 1.8)
	KIT.box(st, t, on_ground(-1.35, 0.8, 0.22), Vector3(1.0, 0.45, 0.5), OAK)
	KIT.box(
		st, t, on_ground(-1.35, 0.8, 0.43), Vector3(0.86, 0.04, 0.38), Color(0.03, 0.035, 0.045, 0)
	)


func _lm_holy_well() -> void:
	## A corbelled drystone hood over the spring, open to the green; offerings.
	var n := 13
	for layer in range(7):
		var r := 1.0 * sqrt(maxf(1.0 - pow(layer / 7.4, 2.0), 0.05))
		for k in range(n):
			var a := TAU * (k + 0.5 * (layer % 2)) / n
			if layer < 4 and sin(a) > 0.72:
				continue
			KIT.rock(
				st,
				on_ground(cos(a) * r, sin(a) * r, 0.12 + layer * 0.23),
				Vector3(0.3, 0.17, 0.26),
				BLOCK * rng.randf_range(0.85, 1.2),
				rng
			)
	KIT.box(st, Transform3D(), on_ground(0, 0.85, 1.05), Vector3(1.3, 0.2, 0.4), BLOCK * 1.2)
	KIT.quad(
		st,
		on_ground(-0.75, -0.6, 0.16),
		on_ground(0.75, -0.6, 0.16),
		on_ground(0.75, 0.95, 0.16),
		on_ground(-0.75, 0.95, 0.16),
		Color(0.03, 0.045, 0.06, 0),
		Vector3.UP
	)
	KIT.box(st, Transform3D(), on_ground(0, 1.12, 0.1), Vector3(1.5, 0.3, 0.25), BLOCK)
	for k in range(7):
		var p := on_ground(rng.randf_range(-1.0, 1.0), rng.randf_range(1.35, 1.75))
		if k % 2:
			KIT.prism(st, Transform3D(), p, 0.07, 0.1, 0.14, 7, CLAY, DARK)
		else:
			KIT.prism(st, Transform3D(), p, 0.035, 0.03, 0.16, 5, FISH, FISH)
			KIT.cone(glow(), Transform3D(), p + Vector3(0, 0.16, 0), 0.03, 0.12, 5, PANE_HOT)


func _stash_currach() -> void:
	## The town's wreck chest, out of the rain under a currach propped on oars.
	var tip := Transform3D(Basis(Vector3.RIGHT, -0.95), on_ground(0, -0.75, 0.95))
	_currach_shell(tip, 4.4)
	for x in [-1.6, 1.4]:
		KIT.beam(st, on_ground(x, 0.35), on_ground(x, -0.45, 1.75), 0.08, GREY_OAK)
	var t := Transform3D(Basis(Vector3.UP, 0.08), on_ground(0, 0.35))
	KIT.box(st, t, Vector3(0, 0.36, 0), Vector3(1.35, 0.6, 0.72), OAK)
	KIT.prism(
		st,
		Transform3D(t.basis * Basis(Vector3.BACK, PI * 0.5), t * Vector3(0.675, 0.64, 0)),
		Vector3.ZERO,
		0.36,
		0.36,
		1.35,
		10,
		OAK,
		OAK
	)
	for x in [-0.55, 0.0, 0.55]:
		KIT.box(st, t, Vector3(x, 0.5, 0), Vector3(0.09, 1.05, 0.77), IRON * 1.7)
	KIT.box(st, t, Vector3(0, 0.6, 0.4), Vector3(0.2, 0.24, 0.06), Color(0.42, 0.31, 0.13, 0))
	crate(on_ground(-1.25, -0.1), Vector3(0.6, 0.45, 0.5), 0.2)
	cask(on_ground(1.15, 0.05))


func _salvor_stall() -> void:
	## A trestle under striped sailcloth, wreck goods laid out for sale. The hero
	## comes from the north-west (local -z); the salvor stands behind.
	for q in [[-1.3, -0.7, 1.75], [1.3, -0.7, 1.75], [-1.3, 0.75, 2.2], [1.3, 0.75, 2.2]]:
		KIT.beam(st, on_ground(q[0], q[1], -0.2), on_ground(q[0], q[1], q[2]), 0.1, GREY_OAK)
	KIT.box(st, Transform3D(), on_ground(0, -0.35, 0.85), Vector3(2.7, 0.08, 1.0), GREY_OAK)
	for k in range(6):
		var u0 := -1.45 + k * 0.483
		var tone: Color = SAIL if k % 2 == 0 else CLOTHS[0] * 0.7
		var f0 := on_ground(u0, -0.1, 2.0)
		var g0 := on_ground(u0, 0.95, 2.3)
		var w := Vector3(0.483, 0, 0)
		KIT.quad(st, f0, f0 + w, g0 + w, g0, tone, Vector3(0, 1, 0.2))
		KIT.quad(st, f0, f0 + w, g0 + w, g0, tone * 0.5, Vector3(0, -1, 0))
	for k in range(7):
		var at := on_ground(-1.1 + k * 0.36, -0.35, 0.92)
		if k % 3 == 0:
			KIT.beam(st, at + Vector3(0, 0, -0.35), at + Vector3(0.06, 0, 0.35), 0.05, IRON * 2.6)
			KIT.beam(
				st,
				at + Vector3(-0.1, 0, 0.18),
				at + Vector3(0.14, 0, 0.16),
				0.045,
				Color(0.42, 0.31, 0.13, 0)
			)
		elif k % 3 == 1:
			KIT.prism(st, Transform3D(), at, 0.14, 0.2, 0.18, 9, Color(0.4, 0.3, 0.13, 0), DARK)
		else:
			KIT.rock(st, at + Vector3(0, 0.08, 0), Vector3(0.18, 0.11, 0.2), CLOTHS[k % 5], rng)
	lantern(on_ground(-1.25, -0.8, 1.85))


func _lm_lamp_bench() -> void:
	## Seal-oil crocks and iron cressets, no oil and no flame yet.
	KIT.box(st, Transform3D(), on_ground(0, 0, 0.8), Vector3(2.4, 0.08, 0.65), GREY_OAK)
	for sx in [-1.05, 1.05]:
		for sz in [-0.22, 0.22]:
			KIT.beam(st, on_ground(sx, sz), on_ground(sx, sz, 0.78), 0.1, OAK)
	for k in range(6):
		var at := on_ground(-1.0 + k * 0.38, 0.06 * (k % 2), 0.84)
		if k % 2:
			KIT.prism(st, Transform3D(), at, 0.1, 0.13, 0.26, 9, CLAY, DARK)
		else:
			KIT.box(
				st,
				Transform3D(),
				at + Vector3(0, 0.15, 0),
				Vector3(0.17, 0.26, 0.17),
				Color(0.3, 0.27, 0.2, 0)
			)
			KIT.cone(st, Transform3D(), at + Vector3(0, 0.28, 0), 0.15, 0.14, 6, IRON)
	for k in range(3):
		KIT.prism(
			st, Transform3D(), on_ground(-0.7 + k * 0.6, 0.0), 0.2, 0.26, 0.42, 10, CLAY * 0.9, DARK
		)
	KIT.beam(st, on_ground(1.5, -0.2), on_ground(1.5, -0.2, 2.2), 0.09, GREY_OAK)
	KIT.beam(st, on_ground(1.5, -0.2, 2.1), on_ground(-0.6, -0.2, 2.15), 0.07, GREY_OAK)
	for k in range(4):
		var hook := on_ground(1.2 - k * 0.5, -0.2, 2.1)
		KIT.beam(st, hook, hook - Vector3(0, 0.25, 0), 0.02, IRON)
		KIT.box(
			st,
			Transform3D(),
			hook - Vector3(0, 0.4, 0),
			Vector3(0.18, 0.27, 0.18),
			Color(0.22, 0.2, 0.15, 0)
		)


func _lm_beacon_pile() -> void:
	for k in range(30):
		var a := TAU * k / 15.0 + (0.2 if k > 14 else 0.0)
		var r := 1.15 if k < 15 else 0.75
		KIT.beam(
			st,
			on_ground(cos(a) * r, sin(a) * r),
			on_ground(-cos(a) * 0.12, -sin(a) * 0.12, 2.0 + rng.randf() * 0.5),
			rng.randf_range(0.1, 0.18),
			GREY_OAK * rng.randf_range(0.6, 1.1)
		)
	for k in range(16):
		KIT.beam(
			st,
			on_ground(1.75 + (k % 5) * 0.2, -0.6, 0.1 + (k / 5) * 0.18),
			on_ground(1.75 + (k % 5) * 0.2, 0.6, 0.1 + (k / 5) * 0.18),
			0.17,
			GREY_OAK * 0.9
		)


func _lm_derrick() -> void:
	## A galley's yard stepped on the cliff edge as a crane: guys back to
	## boulders, a net of cargo hanging over the drop.
	var foot := on_ground(0, 0, -0.4)
	var head := foot + Vector3(0.0, 4.6, 0.9)
	KIT.beam(st, foot, head, 0.24, OAK)
	var root := foot.lerp(head, 0.3)
	var tip := Vector3(1.0, 4.4, 4.2)
	KIT.beam(st, root, tip, 0.17, GREY_OAK)
	KIT.beam(st, head, tip, 0.04, ROPE)
	for s in [-1.0, 1.0]:
		var hold := on_ground(s * 2.4, -2.0, 0.2)
		KIT.beam(st, head, hold, 0.035, ROPE)
		KIT.rock(st, hold, Vector3(0.4, 0.3, 0.36), BLOCK, rng)
	KIT.beam(st, on_ground(-0.7, -0.6, 0.7), on_ground(0.7, -0.6, 0.7), 0.26, OAK)
	for s in [-0.6, 0.6]:
		KIT.beam(st, on_ground(s, -0.6), on_ground(s, -0.6, 1.0), 0.14, OAK)
		KIT.beam(st, on_ground(s * 1.2, -0.9, 0.5), on_ground(s * 1.2, -0.3, 0.9), 0.06, GREY_OAK)
	var load_at := tip - Vector3(0, 3.0, 0)
	KIT.beam(st, tip, load_at + Vector3(0, 0.8, 0), 0.04, ROPE)
	for k in range(7):
		KIT.rock(
			st,
			(
				load_at
				+ Vector3(
					rng.randf_range(-0.4, 0.4),
					rng.randf_range(-0.3, 0.3),
					rng.randf_range(-0.4, 0.4)
				)
			),
			Vector3(0.32, 0.28, 0.3),
			[OAK, SAIL * 0.8, GREY_OAK][k % 3],
			rng
		)
	for k in range(8):
		var a := TAU * k / 8.0
		KIT.beam(
			st,
			load_at + Vector3(0, 0.85, 0),
			load_at + Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72),
			0.03,
			ROPE
		)
		KIT.beam(
			st,
			load_at + Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72),
			load_at + Vector3(0, -0.62, 0),
			0.03,
			ROPE
		)
