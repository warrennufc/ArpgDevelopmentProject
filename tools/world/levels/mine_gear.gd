extends RefCounted
## The working gear of the Ember Mines (World & Levels tool, not shipped; called by
## dress_mine.gd after mine_works.gd). The town's shifts left theirs where they stood:
## a launder on trestles, kibbles, a wheelbarrow on its run of boards, pit props
## stacked to season, ladders up into the old workings, spoil banked against the
## walls. In the empire's halls there are piers of squared stone and racks of the
## glass the light was carried off in. At the last lamp, somebody's camp.
##
## Everything stands at the far walls or lies flat: nothing here hides a fight. Each
## piece is placed in the layout ("gear", "runs", "launders", "spoil"), which also
## makes it a hole in the navmesh (but a ladder leans on the wall, outside the walkable
## outline, and needs none). References: Agricola's woodcuts; "launder" and
## "kibble" in docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

const STONE := Color(0.31, 0.305, 0.3)
const GLASS_JAR := Color(0.075, 0.085, 0.11)
const CANVAS := Color(0.36, 0.31, 0.24)
const WOOL := Color(0.25, 0.17, 0.13)
const TALLOW := Color(0.62, 0.55, 0.42)
const ROPE := Color(0.4, 0.33, 0.22)
## Metres between the empire's piers along a wall, and the lowest wall they stand at.
const PIER_STEP := 5.6
const PIER_WALL := 3.6
## How high a launder's water runs over the floor.
const LAUNDER := 1.25

var d: Object  ## the dresser
var b: Object
var mk: RefCounted
var rng := RandomNumberGenerator.new()


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b
	mk = dresser.mk


func build(holder: Node) -> void:
	_runs(holder)
	_launders(holder)
	_spoil(holder)
	_piers(holder)
	var i := 0
	for q: Array in b.z["gear"]:
		rng.seed = 8300 + i
		mk.rng.seed = 8300 + i
		var id := "%s_%02d" % [q[0], i]
		var xf: Transform3D = d._xf(q[1], q[2], q[3])
		match String(q[0]):
			"kibbles":
				_kibbles(holder, id, xf)
			"timber_stack":
				_timber_stack(holder, id, xf)
			"ladder":
				_ladder(holder, id, xf)
			"barrow":
				_wheelbarrow(holder, id, xf)
			"jars":
				_jars(holder, id, xf)
			"shelter":
				_shelter(holder, id, xf)
			"candles":
				_candles(holder, id, xf)
			_:
				push_error("no such gear: %s" % q[0])
		i += 1


func _box(node: Node, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	d._add_box(node, box, at)


func _tube(st: SurfaceTool, pts: Array, radii: Array, col: Color, sides := 6) -> void:
	st.set_uv2(Vector2.ZERO)  # no grain: a board drawn before it leaves its own
	b.call("_tube", st, pts, radii, col * 0.85, col, sides)


func _board(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, turn := 0.0) -> void:
	mk.ashlar(st, Transform3D(Basis(Vector3.UP, turn), at), size, col)


# --- the floor ------------------------------------------------------------------


func _runs(holder: Node) -> void:
	## Barrow runs: boards laid two abreast over the spoil, trodden half into it.
	var st: SurfaceTool = d._tool()
	rng.seed = 8200
	mk.rng.seed = 8200
	for line: Array in b.z["runs"]:
		for k in range(line.size() - 1):
			var a := Vector2(line[k][0], line[k][1])
			var c := Vector2(line[k + 1][0], line[k + 1][1])
			var dir := (c - a).normalized()
			var side := dir.orthogonal()
			for lane: float in [-0.17, 0.17]:
				var at := rng.randf() * 0.5
				while at < a.distance_to(c) - 0.6:
					var long := minf(rng.randf_range(1.7, 2.9), a.distance_to(c) - at)
					var p := (
						a + dir * (at + long * 0.5) + side * (lane + rng.randf_range(-0.03, 0.03))
					)
					at += long + 0.05
					if rng.randf() < 0.1:
						continue
					_lay(st, p, dir.rotated(rng.randf_range(-0.03, 0.03)), long)
	d._put(holder, "barrow_runs", st, d._wood(), Transform3D.IDENTITY)


func _lay(st: SurfaceTool, p: Vector2, dir: Vector2, long: float) -> void:
	## One board, lying as the ground lies.
	var a := p - dir * long * 0.5
	var c := p + dir * long * 0.5
	var ga: Vector3 = d.w3(a.x, a.y, float(b.h_at(a.x, a.y)))
	var gc: Vector3 = d.w3(c.x, c.y, float(b.h_at(c.x, c.y)))
	var x := (gc - ga).normalized()
	var z := x.cross(Vector3.UP).normalized()
	var xf := Transform3D(Basis(x, z.cross(x), z), (ga + gc) * 0.5 + Vector3(0, 0.02, 0))
	var tone: Color = mk.PITWOOD.lerp(mk.PALE_CUT, rng.randf_range(0.0, 0.5))
	mk.ashlar(st, xf, Vector3(long, 0.06, rng.randf_range(0.27, 0.32)), tone)


func _spoil(holder: Node) -> void:
	## Spoil shovelled up against a wall: [x, y, metres along it, metres out,
	## height, plan yaw to the wall].
	var i := 0
	for q: Array in b.z["spoil"]:
		rng.seed = 8250 + i
		d.bk.rng.seed = 8250 + i
		var st: SurfaceTool = d._tool()
		var c := Vector2(q[0], q[1])
		var n := Vector2(sin(deg_to_rad(q[5])), cos(deg_to_rad(q[5])))
		var along := n.orthogonal()
		var many := int(float(q[2]) * float(q[3]) * 15.0)
		for k in range(many):
			var u := rng.randf_range(-1.0, 1.0)
			var v := pow(rng.randf(), 0.8)  # 0 at the wall, 1 at the toe
			var edge := sqrt(maxf(0.0, 1.0 - u * u))
			var p: Vector2 = c + along * u * float(q[2]) * 0.5
			p += n * (0.7 - v * edge * (float(q[3]) + 0.7))
			var up := float(q[4]) * pow(1.0 - v, 1.15) * edge
			var big := lerpf(0.28, 0.62, v * rng.randf()) * rng.randf_range(0.7, 1.5)
			var foot := c - n * 0.5
			var ground := minf(float(b.h_at(p.x, p.y)), float(b.h_at(foot.x, foot.y)) + 0.1)
			var turn := Basis.from_euler(Vector3(rng.randf() - 0.5, rng.randf() * TAU, 0.3))
			var tone: Color = d.MINE_ROCK * rng.randf_range(0.6, 1.25)
			d.bk.hewn(
				st,
				Transform3D(turn, d.w3(p.x, p.y, ground + up * 0.9)),
				Vector3(1.0, 0.7, 0.8) * big,
				tone,
				0.2
			)
		var node: Node3D = d._put(holder, "spoil_%02d" % i, st, d._dry_rock(), Transform3D.IDENTITY)
		for at: Array in spoil_circles(q, n):
			_box(node, Vector3(at[2], 1.4, at[2]) * 1.3, d.w3(at[0], at[1], at[3] + 0.5))
		i += 1


func spoil_circles(q: Array, n: Vector2) -> Array:
	## Where a bank is solid: [x, y, radius, floor height].
	var out := []
	var r := float(q[3]) * 0.5
	var steps := maxi(1, roundi((float(q[2]) - 1.2) / 1.2))
	for k in range(steps + 1):
		var u := lerpf(-0.5, 0.5, float(k) / steps) * (float(q[2]) - 1.6)
		var p := Vector2(q[0], q[1]) + n.orthogonal() * u - n * (r - 0.35)
		out.append([p.x, p.y, r, float(b.h_at(p.x, p.y))])
	return out


# --- the town's gear --------------------------------------------------------------


func _launders(holder: Node) -> void:
	## A plank trough on trestles that brought water to the sorters: [x, y, x, y].
	## It still runs a little, and spills where the last length has come down.
	var i := 0
	for q: Array in b.z["launders"]:
		rng.seed = 8270 + i
		mk.rng.seed = 8270 + i
		var st: SurfaceTool = d._tool()
		var wet: SurfaceTool = d._tool()
		var a := Vector2(q[0], q[1])
		var c := Vector2(q[2], q[3])
		var long := a.distance_to(c)
		var dir := (c - a) / long
		var y0 := float(b.h_at(a.x, a.y)) + LAUNDER + 0.25
		var y1 := float(b.h_at(c.x, c.y)) + LAUNDER
		var xf := Transform3D(
			Basis(Vector3(dir.x, 0, -dir.y), Vector3.UP, Vector3(dir.y, 0, dir.x))
		)
		xf.origin = d.w3(a.x, a.y, 0.0)
		var at := 0.0
		while at < long - 0.1:
			var piece := minf(rng.randf_range(2.6, 3.4), long - at)
			var mid := at + piece * 0.5
			var y := lerpf(y0, y1, mid / long)
			var fall := atan2(y1 - y0, long)
			var lay := Transform3D(Basis(Vector3(0, 0, 1), fall), Vector3(mid, y, 0))
			mk.ashlar(st, lay, Vector3(piece + 0.1, 0.05, 0.44), mk.PITWOOD_DARK)
			for s: float in [-1.0, 1.0]:
				var wall := (
					lay * Transform3D(Basis(Vector3.RIGHT, s * 0.16), Vector3(0, 0.15, s * 0.24))
				)
				mk.ashlar(
					st, wall, Vector3(piece, 0.32, 0.045), mk.PITWOOD * rng.randf_range(0.85, 1.2)
				)
				for k in [-0.38, 0.38]:
					var clamp_at := lay * Transform3D(Basis(), Vector3(piece * k, 0.13, s * 0.3))
					mk.ashlar(st, clamp_at, Vector3(0.08, 0.44, 0.06), mk.PITWOOD_DARK)
			var top := []
			for e: Array in [[-0.5, -1], [0.5, -1], [0.5, 1], [-0.5, 1]]:
				top.append(xf * lay * Vector3(e[0] * piece, 0.13, e[1] * 0.2))
			mk.face(wet, top, Color(0.07, 0.085, 0.1), top[0] - Vector3(0, 1, 0))
			at += piece
		for k in range(int(long / 2.3) + 1):
			var x := minf(0.35 + k * 2.3, long - 0.3)
			var p := a + dir * x
			var ground := float(b.h_at(p.x, p.y))
			var y := lerpf(y0, y1, x / long)
			for s: float in [-1.0, 1.0]:
				mk.beam(st, Vector3(x, ground - 0.1, s * 0.5), Vector3(x, y - 0.03, s * 0.2), 0.065)
			mk.beam(
				st, Vector3(x, y - 0.06, -0.4), Vector3(x, y - 0.06, 0.4), 0.06, mk.PITWOOD_DARK
			)
			var brace := lerpf(ground, y, 0.4)
			mk.beam(st, Vector3(x, brace, -0.42), Vector3(x, brace, 0.42), 0.04, mk.PITWOOD_DARK)
		var id := "launder_%d" % i
		var node: Node3D = d._put(holder, id, st, d._wood(), xf)
		# The spill: a thin sheet off the end, and a sawn tub to catch it.
		var end := Vector3(long, y1 + 0.12, 0)
		var land := Vector3(long + 0.42, y1 - LAUNDER + 0.42, 0)
		for k in range(5):
			var f0 := k / 5.0
			var f1 := (k + 1) / 5.0
			var row := []
			for e: Array in [[f0, -1], [f0, 1], [f1, 1], [f1, -1]]:
				var f: float = e[0]
				var drop := Vector3(lerpf(end.x, land.x, f), lerpf(end.y, land.y, f * f), 0)
				row.append(xf * (drop + Vector3(0, 0, e[1] * lerpf(0.16, 0.07, f))))
			mk.face(wet, row, Color(0.32, 0.37, 0.42), row[0] - Vector3(1, 0, 0))
		var tub: SurfaceTool = d._tool()
		_staves(tub, Transform3D(Basis(), land + Vector3(0.1, -0.44, 0)), 0.52, 0.5, true)
		d._part(node, tub, d._wood(), id + "_tub", "Tub")
		var water: MeshInstance3D = d._part(node, wet, _water(), id + "_water", "Water")
		water.transform = xf.affine_inverse()  # its points are already in the zone
		var cut := maxi(1, roundi(long / 1.5))
		for k in range(cut):
			var x := (k + 0.5) * long / cut
			var p := a + dir * x
			_box(node, Vector3(long / cut, 1.6, 0.9), Vector3(x, float(b.h_at(p.x, p.y)) + 0.8, 0))
		_box(node, Vector3(1.0, 0.7, 1.0), land + Vector3(0.1, -0.2, 0))
		i += 1


func _water() -> Material:
	var m: StandardMaterial3D = b.mat("mine_run_water", Color.WHITE, 0.12)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _staves(st: SurfaceTool, xf: Transform3D, r: float, tall: float, water := false) -> void:
	## A coopered bucket or tub: staves a little wider at the top, two iron hoops.
	var n := 13
	for k in range(n):
		var a := TAU * k / n
		var out := Vector3(cos(a), 0, sin(a))
		var turn := Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), -0.12)
		var at := out * r * 0.94 + Vector3(0, tall * 0.5, 0)
		var tone: Color = mk.PITWOOD * rng.randf_range(0.75, 1.3)
		mk.ashlar(st, xf * Transform3D(turn, at), Vector3(0.045, tall, TAU * r / n + 0.03), tone)
	for h: float in [0.2, 0.74]:
		var hoop := []
		var girth := []
		for k in range(n + 1):
			var a := TAU * k / n
			var wide := r * 0.94 + 0.045 + (h - 0.5) * tall * 0.12
			hoop.append(xf * Vector3(cos(a) * wide, h * tall, sin(a) * wide))
			girth.append(0.022)
		_tube(st, hoop, girth, mk.RUST, 4)
	var floor_at := tall * (0.82 if water else 0.12)
	var disc := []
	for k in range(n):
		var a := TAU * k / n
		disc.append(xf * Vector3(cos(a) * r * 0.93, floor_at, sin(a) * r * 0.93))
	var col := Color(0.035, 0.045, 0.055) if water else mk.PITWOOD_DARK * 0.6 as Color
	mk.face(st, disc, col, xf * Vector3(0, -1, 0))


func _kibbles(holder: Node, id: String, xf: Transform3D) -> void:
	## Ore buckets: two standing, one over on its side with its load run out.
	var st: SurfaceTool = d._tool()
	var iron: SurfaceTool = d._tool()
	var places := [
		Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.5, 0, 0.1)),
		Transform3D(Basis(Vector3.UP, 1.3), Vector3(0.22, 0, -0.25)),
		Transform3D(Basis.from_euler(Vector3(1.45, 0.5, 0)), Vector3(0.55, 0.28, 0.45)),
	]
	for k in range(places.size()):
		var at: Transform3D = places[k]
		_staves(st, at, 0.29, 0.52)
		var bow := []
		var lean := 0.0 if k == 2 else 0.9 - k * 1.7
		for j in range(9):
			var a := PI * j / 8.0
			var arc := Vector3(cos(a) * 0.3, sin(a) * 0.3, 0).rotated(Vector3.RIGHT, lean)
			bow.append(at * (arc + Vector3(0, 0.5, 0)))
		_tube(iron, bow, [0.016, 0.016, 0.016, 0.016, 0.02, 0.016, 0.016, 0.016, 0.016], mk.RUST, 5)
	for k in range(15):
		var spread := Vector3(rng.randf_range(0.3, 0.9), 0.04, rng.randf_range(0.8, 1.5))
		if k < 6:
			var home: Transform3D = places[k % 2]
			spread = (
				home.origin
				+ Vector3(rng.randf_range(-0.14, 0.14), 0.42, rng.randf_range(-0.14, 0.14))
			)
		var r := rng.randf_range(0.06, 0.13)
		st.set_uv2(Vector2.ZERO)
		b.call("_blob", st, spread, Vector3(r, r * 0.75, r), Color(0.1, 0.1, 0.12), 0.5, 0)
	var node: Node3D = d._put(holder, id, st, d._wood(), xf, 0.8, 0.8)
	d._part(node, iron, d._metal(), id + "_iron", "Iron")


func _timber_stack(holder: Node, id: String, xf: Transform3D) -> void:
	## Pit props stacked to season between two stakes, bark side out. Local x is their
	## length.
	var st: SurfaceTool = d._tool()
	var r := 0.17
	for row in range(4):
		for k in range(5 - row):
			var z := (k - (4 - row) * 0.5) * r * 2.12 + rng.randf_range(-0.02, 0.02)
			var y := r + 0.1 + row * r * 1.8
			var slip := rng.randf_range(-0.22, 0.22)
			var thick := r * rng.randf_range(0.82, 1.06)
			var tone: Color = mk.PITWOOD.lerp(mk.PITWOOD_DARK, rng.randf())
			mk.beam(st, Vector3(-1.55 + slip, y, z), Vector3(1.55 + slip, y, z), thick, tone)
	for x: float in [-1.0, 1.0]:
		_board(st, Vector3(x, 0.05, 0), Vector3(0.16, 0.12, 2.3), mk.PITWOOD_DARK)
		for s: float in [-1.0, 1.0]:
			mk.beam(st, Vector3(x, -0.2, s * 1.02), Vector3(x, 0.85, s * 1.06), 0.05)
	# One left out on the ground, with an adze stuck in it.
	mk.beam(st, Vector3(-1.1, 0.13, 1.5), Vector3(1.7, 0.13, 1.32), 0.14, mk.PALE_CUT * 0.8)
	_tube(st, [Vector3(0.4, 0.26, 1.4), Vector3(0.75, 0.86, 1.62)], [0.022, 0.026], mk.PALE_CUT, 5)
	var node: Node3D = d._put(holder, id, st, d._wood(), xf)
	_box(node, Vector3(3.4, 1.3, 2.2), Vector3(0, 0.65, 0))
	_box(node, Vector3(2.9, 0.5, 0.5), Vector3(0.3, 0.25, 1.4))


func _ladder(holder: Node, id: String, xf: Transform3D) -> void:
	## Two poles and split rungs up the wall into the old workings. Local +x is the wall.
	var st: SurfaceTool = d._tool()
	for s: float in [-1.0, 1.0]:
		mk.beam(st, Vector3(0, -0.15, s * 0.27), Vector3(0.95, 5.4, s * 0.23), 0.05)
	for k in range(15):
		if k in [4, 11]:
			continue  # trodden through
		var f := (k + 0.6) / 15.6
		var at := Vector3(0.95 * f, 5.4 * f, 0)
		var tilt := rng.randf_range(-0.03, 0.03)
		mk.beam(
			st, at + Vector3(0, tilt, -0.34), at + Vector3(0, -tilt, 0.34), 0.026, mk.PALE_CUT * 0.8
		)
	d._put(holder, id, st, d._wood(), xf)


func _wheelbarrow(holder: Node, id: String, xf: Transform3D) -> void:
	## A miner's barrow: a deep box on one iron-shod wheel, left loaded.
	var st: SurfaceTool = d._tool()
	var iron: SurfaceTool = d._tool()
	for s: float in [-1.0, 1.0]:
		mk.beam(st, Vector3(-1.25, 0.52, s * 0.33), Vector3(0.85, 0.3, s * 0.2), 0.035)
		mk.beam(st, Vector3(-0.45, 0.45, s * 0.3), Vector3(-0.5, 0.0, s * 0.36), 0.035)
		_board(st, Vector3(-0.1, 0.62, s * 0.34), Vector3(1.0, 0.34, 0.04), mk.PITWOOD, -s * 0.12)
	_board(st, Vector3(-0.1, 0.44, 0), Vector3(1.0, 0.05, 0.62), mk.PITWOOD_DARK)
	for x: float in [-0.6, 0.4]:
		_board(st, Vector3(x, 0.62, 0), Vector3(0.04, 0.34, 0.66), mk.PITWOOD)
	var rim := []
	var girth := []
	for k in range(15):
		var a := TAU * k / 14.0
		rim.append(Vector3(0.8 + cos(a) * 0.27, 0.27 + sin(a) * 0.27, 0))
		girth.append(0.035)
	_tube(iron, rim, girth, mk.RUST, 5)
	for k in range(3):
		var a := PI * k / 3.0
		var spoke := Vector3(cos(a), sin(a), 0) * 0.26
		var hub := Vector3(0.8, 0.27, 0)
		mk.beam(st, hub - spoke, hub + spoke, 0.03, mk.PITWOOD_DARK)
	for k in range(17):
		var at := Vector3(rng.randf_range(-0.5, 0.3), 0.72, rng.randf_range(-0.25, 0.25))
		var r := rng.randf_range(0.08, 0.17)
		st.set_uv2(Vector2.ZERO)
		b.call("_blob", st, at, Vector3(r, r * 0.8, r), Color(0.1, 0.1, 0.12), 0.5, 0)
	var node: Node3D = d._put(holder, id, st, d._wood(), xf)
	d._part(node, iron, d._metal(), id + "_iron", "Iron")
	_box(node, Vector3(2.2, 0.9, 0.8), Vector3(-0.1, 0.45, 0))


# --- the empire's halls --------------------------------------------------------------


func _piers(holder: Node) -> void:
	## Squared piers against the far walls of the empire's halls, going up into the
	## dark: a plinth, a shaft, and one carved band with the ring a cage hung from.
	var st: SurfaceTool = d._tool()
	var iron: SurfaceTool = d._tool()
	mk.rng.seed = 8290
	var many := 0
	for chain: Array in d.bk.wall_chains(0.15):
		var since := PIER_STEP * 0.6
		for i in range(1, chain.size()):
			var p: Vector2 = chain[i]
			since += p.distance_to(chain[i - 1])
			var n: Vector2 = d.bk.outward(p)
			if since < PIER_STEP or not _takes_pier(p, n):
				continue
			since = 0.0
			many += 1
			_pier(st, iron, p, n)
	var node: Node3D = d._put(holder, "piers", st, d.wall_mat(), Transform3D.IDENTITY)
	d._part(node, iron, d._metal(), "piers_iron", "Rings")
	print("mine piers: %d" % many)


func _takes_pier(p: Vector2, n: Vector2) -> bool:
	var q := p - n * 0.6
	var low := float(b.field_at(b.floor_h, q.x, q.y))
	if low > -8.15 or n.dot(Vector2(-0.7071, 0.7071)) < 0.2:
		return false
	if float(d.bk.wall_top(p, n)) < PIER_WALL:
		return false
	# Not where the wall bends hard, at the gate, on the stair or in the heart's crystal.
	var bend := minf(
		n.dot(d.bk.outward(p + n.orthogonal() * 1.2)), n.dot(d.bk.outward(p - n.orthogonal() * 1.2))
	)
	if bend < 0.93:
		return false
	for clear: Array in b.z["no_piers"]:
		if p.distance_to(Vector2(clear[0], clear[1])) < float(clear[2]):
			return false
	return true


func _pier(st: SurfaceTool, iron: SurfaceTool, p: Vector2, n: Vector2) -> void:
	var foot := p - n * 0.4
	var base := float(b.h_at(foot.x, foot.y))
	# Local +x is into the wall, whose face leans away as it rises.
	var xf := Transform3D(Basis(Vector3(n.x, 0, -n.y), Vector3.UP, Vector3(n.y, 0, n.x)))
	xf.origin = d.w3(p.x, p.y, base)
	var tall := minf(float(d.bk.wall_top(p, n)) + 0.3, 5.6)
	var y := -0.2
	var row := 0
	while y < tall:
		var h: float = [0.5, 0.34, 0.58, 0.52][row % 4]
		var plinth := row < 2
		var wide := 1.35 if plinth else 1.02
		var back := 0.02 if plinth else 0.1
		var tone := STONE * lerpf(0.75, 1.0, smoothstep(-0.2, 0.9, y))
		tone = tone.lerp(d.ROOF_BLACK, smoothstep(0.42, 0.9, (y + h) / tall))
		tone.a = 0.15
		var halves := (
			[[0.0, wide]] if row % 2 else [[-wide * 0.26, wide * 0.48], [wide * 0.26, wide * 0.48]]
		)
		for k: Array in halves:
			var slip: float = mk.rng.randf_range(-0.02, 0.025)
			var at := Vector3(back + 0.45 + slip, y + h * 0.5, k[0])
			mk.ashlar(st, xf * Transform3D(Basis(), at), Vector3(0.9, h - 0.015, k[1]), tone)
		if row == 5:
			_band(st, iron, xf * Transform3D(Basis(), Vector3(back, y + h * 0.5, 0)), wide, tone)
		y += h
		row += 1


func _band(st: SurfaceTool, iron: SurfaceTool, xf: Transform3D, wide: float, tone: Color) -> void:
	## The carved course: a row of notches, light side and dark, and an iron ring.
	for k in range(6):
		var z := (k - 2.5) * wide / 6.4
		var notch := Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-0.03, 0, z))
		mk.ashlar(st, xf * notch, Vector3(0.08, 0.34, 0.07), tone * 1.35)
	var ring := []
	var girth := []
	for k in range(11):
		var a := TAU * k / 10.0
		ring.append(xf * Vector3(-0.14, -0.5 + cos(a) * 0.13, sin(a) * 0.13))
		girth.append(0.022)
	_tube(iron, ring, girth, mk.RUST, 5)
	var pin := [xf * Vector3(0.05, -0.36, 0), xf * Vector3(-0.17, -0.36, 0)]
	_tube(iron, pin, [0.03, 0.03], mk.IRON, 5)


func _jars(holder: Node, id: String, xf: Transform3D) -> void:
	## A stone bench with the jars the light was carried away in: iron-bound glass as
	## tall as a child, half of them broken. All dead. Local z runs along the bench.
	var stone: SurfaceTool = d._tool()
	var glass: SurfaceTool = d._tool()
	var iron: SurfaceTool = d._tool()
	for k in range(3):
		var z := (k - 1) * 1.25
		mk.ashlar(stone, Transform3D(Basis(), Vector3(0, 0.2, z)), Vector3(0.9, 0.42, 1.22), STONE)
	for k in range(6):
		if k == 3:
			continue  # one is gone
		var z := (k - 2.5) * 0.62
		var at := Vector3(rng.randf_range(-0.08, 0.08), 0.42, z)
		var broken := k in [1, 4]
		var tall := rng.randf_range(0.3, 0.5) if broken else rng.randf_range(0.86, 1.02)
		_jar(glass, at, 0.22, tall, broken)
		for h: float in [0.06, 0.62]:
			if h > tall:
				continue
			var hoop := []
			var girth := []
			for j in range(11):
				var a := TAU * j / 10.0
				hoop.append(at + Vector3(cos(a) * 0.235, h, sin(a) * 0.235))
				girth.append(0.02)
			_tube(iron, hoop, girth, mk.IRON, 4)
	for k in range(9):  # shards at its foot
		var at := Vector3(rng.randf_range(-1.0, -0.5), 0.02, rng.randf_range(-1.6, 1.6))
		var lean := Vector3(rng.randf() - 0.5, 0.2, rng.randf() - 0.5)
		mk.prism(glass, at, lean, rng.randf_range(0.12, 0.3), 0.04, 0.0, true)
	var node: Node3D = d._put(holder, id, stone, d._dry_rock(), xf)
	d._part(node, glass, d.crystal_mat(), id + "_glass", "Glass")
	d._part(node, iron, d._metal(), id + "_iron", "Iron")
	_box(node, Vector3(1.0, 1.4, 3.8), Vector3(0, 0.7, 0))


func _jar(st: SurfaceTool, at: Vector3, r: float, tall: float, broken: bool) -> void:
	## Ten flat panes, a shoulder and a stopped neck; or a jagged stump.
	var n := 10
	var tops := []
	for k in range(n):
		tops.append(tall * (rng.randf_range(0.45, 1.1) if broken else 1.0))
	for k in range(n):
		var j := (k + 1) % n
		var p := Vector3(cos(TAU * k / n), 0, sin(TAU * k / n))
		var q := Vector3(cos(TAU * j / n), 0, sin(TAU * j / n))
		var up := Vector3.UP
		var tone: Color = GLASS_JAR * [0.7, 1.6, 1.0, 2.1, 0.8][k % 5]
		tone.a = 0.0
		var pane := [at + p * r, at + q * r, at + q * r + up * tops[j], at + p * r + up * tops[k]]
		var strip := [Vector2(0, 0), Vector2(1, 0), Vector2(1, tall), Vector2(0, tall)]
		mk.face(st, pane, tone, at + up * tall * 0.4, strip)
		if broken:
			continue
		var neck := [
			pane[3],
			pane[2],
			at + q * r * 0.4 + up * (tall + 0.13),
			at + p * r * 0.4 + up * (tall + 0.13)
		]
		mk.face(st, neck, tone * 1.3, at)
		var lid := [neck[3], neck[2], at + up * (tall + 0.2)]
		mk.face(st, lid, Color(0.16, 0.12, 0.09, 0.0), at)


# --- the last lamp -------------------------------------------------------------------


func _shelter(holder: Node, id: String, xf: Transform3D) -> void:
	## Where the trapped shift slept: canvas off a ridge rope to the rock behind, two
	## beds of boards and blankets under it. Local +x is the wall.
	var st: SurfaceTool = d._tool()
	var cloth: SurfaceTool = d._tool()
	for s: float in [-1.0, 1.0]:
		mk.beam(st, Vector3(-0.9, -0.1, s * 1.75), Vector3(-0.72, 1.72, s * 1.65), 0.055)
	_tube(
		st,
		[Vector3(-0.72, 1.7, -1.7), Vector3(-0.72, 1.62, 0), Vector3(-0.72, 1.7, 1.7)],
		[0.02, 0.02, 0.02],
		ROPE,
		5
	)
	# The canvas: tied along the rope, sagging, its back edge pegged to the rock.
	var across := 14
	var deep := 9
	var grid := []
	for i in range(deep + 1):
		var row := []
		for k in range(across + 1):
			var u := float(k) / across
			var v := float(i) / deep
			var sag := 0.2 * sin(PI * v) * (0.6 + 0.4 * sin(PI * u))
			var fold := 0.045 * sin(u * 31.0 + 2.0 * sin(v * 3.0)) * (0.35 + v)
			var y := lerpf(1.68, 2.3, v) - sag + fold - 0.08 * sin(PI * u) * (1.0 - v)
			var x := lerpf(-0.74, 0.85, v)
			if i == 0:  # the hem hangs over the rope
				y -= 0.26 + 0.05 * sin(u * 17.0)
				x -= 0.06
			row.append(Vector3(x, y, lerpf(-1.75, 1.75, u) * (1.0 - 0.05 * sin(PI * v))))
		grid.append(row)
	cloth.set_smooth_group(0)
	for i in range(deep):
		for k in range(across):
			for j: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var u := float(k + j[1]) / across
				var v := float(i + j[0]) / deep
				# Smoke and water have got into it, most along the wall.
				var stain := 0.95 + 0.14 * float(b.noise2.get_noise_2d(u * 60.0, v * 34.0))
				cloth.set_color(CANVAS * stain * lerpf(1.1, 0.62, v * v))
				cloth.add_vertex(grid[i + j[0]][k + j[1]])
	for q: Array in [[-0.85, 0.1], [0.85, -0.12]]:
		for k in range(4):
			var plank := Vector3(-0.35 + 0.2 * k, 0.09, q[0])
			_board(st, plank, Vector3(0.18, 0.05, 1.45), mk.PITWOOD_DARK, float(q[1]) * 0.3)
		_blanket(cloth, Vector3(-0.05, 0.14, q[0]), float(q[1]))
	var node: Node3D = d._put(holder, id, st, d._wood(), xf)
	d._part(node, cloth, d._cloth(), id + "_cloth", "Canvas")
	_box(node, Vector3(1.9, 1.7, 3.8), Vector3(0, 0.85, 0))


func _blanket(st: SurfaceTool, at: Vector3, turn: float) -> void:
	## A blanket thrown back off a bed, in folds, and a rolled coat for a pillow.
	var n := 10
	var grid := []
	for i in range(n + 1):
		var row := []
		for k in range(n + 1):
			var u := float(k) / n - 0.5
			var v := float(i) / n - 0.5
			var over := maxf(0.0, absf(u) * 2.0 - 0.72) * 0.5
			var y := 0.07 + 0.05 * sin(v * 17.0 + u * 7.0) + 0.04 * sin(u * 13.0) - over
			row.append(at + Vector3(u * 0.95, maxf(y, -0.12), v * 1.15).rotated(Vector3.UP, turn))
		grid.append(row)
	st.set_smooth_group(0)
	var tone := WOOL * rng.randf_range(0.85, 1.5)
	for i in range(n):
		for k in range(n):
			var pts := [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]]
			var stripe := 1.5 if i in [7, 8] else 1.0
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(tone * stripe)
				st.add_vertex(pts[j])
	var roll := at + Vector3(0.1, 0.1, 0.72)
	b.call("_blob", st, roll, Vector3(0.3, 0.11, 0.13), WOOL * 0.7, 0.2, 2)


func _candles(holder: Node, id: String, xf: Transform3D) -> void:
	## Tallow stubs on a flat stone, run together. Their light is in the layout.
	var st: SurfaceTool = d._tool()
	var glow: SurfaceTool = d._tool()
	d.bk.rng.seed = rng.seed
	d.bk.hewn(
		st, Transform3D(Basis(), Vector3(0, 0.14, 0)), Vector3(1.0, 0.36, 0.75), STONE * 0.62, 0.2
	)
	for k in range(7):
		var a := rng.randf() * TAU
		var out := sqrt(rng.randf()) * 0.24
		var h := rng.randf_range(0.05, 0.17)
		var foot := Vector3(cos(a) * out * 1.2, 0.3, sin(a) * out)
		_tube(st, [foot, foot + Vector3(0, h, 0)], [0.042, 0.03], TALLOW, 7)
		if k < 5:
			var wick := foot + Vector3(0, h, 0)
			var flame := [wick, wick + Vector3(0, 0.03, 0), wick + Vector3(0.004, 0.1, 0)]
			_tube(glow, flame, [0.006, 0.016, 0.001], Color(1.0, 0.75, 0.4), 6)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), xf, 0.5, 0.6)
	var flames: MeshInstance3D = d._part(node, glow, d._ember_mat(), id + "_flames", "Flames")
	for mi in [node.get_node("Mesh"), flames]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
