extends RefCounted
## What people built and left in the Ember Mines (World & Levels tool, not
## shipped; called by dress_mine.gd): the town's timbering, rails and tubs, the
## miners' bridge, the empire's drowned wheel and harvest hall, the legion's Oath
## Gate and its kneeling dead, and the great crystals round the mountain's heart.
##
## References: Agricola's woodcuts (windlass, sorting stones, tubs), the Roman
## drainage wheels of Rio Tinto, Irish tower-house masonry. Original work.

const LEGION := preload("res://tools/world/levels/mine_legion.gd")

const STONE := Color(0.31, 0.305, 0.3)
const STONE_DARK := Color(0.2, 0.2, 0.205)
## Steps scuffed pale by the dead going up and down.
const WORN_TREAD := Color(0.6, 0.55, 0.48)
## Crushed spar from the haul road, trodden into the bridge's boards.
const SPAR_DUST := Color(0.62, 0.53, 0.42)
const BLANKET := Color(0.23, 0.17, 0.13)
const TIN := Color(0.3, 0.29, 0.28)
## The Oath Gate opens before the hero. In metres: how far to each side and how
## deep it opens, how high, how far past him, and how much of its far side stays
## standing behind him.
const GATE_REACH := Vector2(3.0, 0.65)
const GATE_TOP := 4.0
const GATE_WAY := 1.7
const GATE_FAR := 3.2

var d: Object  ## the dresser
var b: Object
var mk: RefCounted
var legion: RefCounted
var rng := RandomNumberGenerator.new()
var dust_rng := RandomNumberGenerator.new()  ## its own, so paint moves no board


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b
	mk = dresser.mk
	legion = LEGION.new(dresser)


func build(holder: Node) -> void:
	_pit_props(holder)
	_rails(holder)
	_tubs(holder)
	_bridge(holder)
	_ore(holder)
	_floor_crystals(holder)
	_great_crystals(holder)
	_frames(holder)
	_kneelers(holder)
	_stair_treads(holder)
	_seam_star(holder)


func landmark(holder: Node, lm: Dictionary) -> bool:
	## Builds a landmark of the mines; false leaves it to the shared dressers.
	var x: float = lm["pos"][0]
	var y: float = lm["pos"][1]
	var id: String = lm["id"]
	rng.seed = hash(id)
	match String(lm["kind"]):
		"iron_door":
			_iron_door(holder, id, x, y)
		"living_seam":
			_living_seam(holder, id, x, y)
		"hung_lamp":
			_hung_lamp(holder, id, x, y)
		"miners_bench":
			_miners_bench(holder, id, x, y)
		"windlass":
			_windlass(holder, id, x, y)
		"sorting_tables":
			_sorting_tables(holder, id, x, y)
		"drowned_wheel":
			_drowned_wheel(holder, id, x, y)
		"harvest_hall":
			_light_channels(holder, id)
		"oath_gate":
			_oath_gate(holder, id, x, y)
		"empty_place":
			_empty_place(holder, id, x, y)
		"marshals_seat":
			_marshals_seat(holder, id, x, y)
		"sky_shaft":
			_sky_stair_head(holder, id, x, y)
		"oath_road":
			pass  # the kneelers are laid out one by one in the layout
		_:
			return false
	return true


func _tube(st: SurfaceTool, pts: Array, radii: Array, col: Color, sides := 6) -> void:
	b.call("_tube", st, pts, radii, col * 0.85, col, sides)


func _ground(x: float, y: float) -> Vector3:
	return d.w3(x, y, float(b.h_at(x, y)))


# --- the town's timbering ---------------------------------------------------------


func _pit_props(holder: Node) -> void:
	## Two posts and a cap, foot-wedged, with laggings over the cap where the rock
	## is bad. Stulls are single timbers jammed across the stope.
	var i := 0
	for q in b.z["sets"]:
		var st: SurfaceTool = d._tool()
		rng.seed = 6100 + i
		mk.rng.seed = 6100 + i
		var half := float(q[3]) * 0.5
		var tops := []
		for s in [-1.0, 1.0]:
			var foot := Vector3(0, -0.2, s * half)
			var head := Vector3(rng.randf_range(-0.07, 0.07), 2.95, s * (half - 0.22))
			mk.beam(st, foot, head, 0.15)
			tops.append(head)
			mk.ashlar(
				st,
				Transform3D(Basis(), foot + Vector3(0, 0.24, 0)),
				Vector3(0.5, 0.1, 0.45),
				mk.PITWOOD_DARK
			)
		var over := Vector3(0, 0.14, 0.4)
		mk.beam(st, tops[0] + Vector3(0, 0.14, -0.4), tops[1] + over, 0.16)
		for k in range(4):
			var z0 := lerpf(-half * 0.85, half * 0.85, k / 3.0) + rng.randf_range(-0.15, 0.15)
			var a := Vector3(-rng.randf_range(0.5, 0.9), 3.3, z0)
			mk.beam(
				st, a, Vector3(rng.randf_range(0.5, 0.9), 3.34, z0 + 0.1), 0.055, mk.PITWOOD_DARK
			)
		var node: Node3D = d._put(
			holder, "pit_set_%02d" % i, st, d._wood(), d._xf(q[0], q[1], q[2])
		)
		for s in [-1.0, 1.0]:
			var box := BoxShape3D.new()
			box.size = Vector3(0.32, 3.0, 0.32)
			d._add_box(node, box, Vector3(0, 1.5, s * half))
		i += 1
	i = 0
	for q in b.z["stulls"]:
		var st: SurfaceTool = d._tool()
		mk.rng.seed = 6200 + i
		var half := float(q[3]) * 0.5 + 0.5
		var tilt := 0.35 * (1.0 if i % 2 == 0 else -1.0)
		mk.beam(st, Vector3(0, 2.75 - tilt, -half), Vector3(0.15, 2.75 + tilt, half), 0.14)
		mk.beam(st, Vector3(0.7, 3.2, -half), Vector3(0.6, 3.05, half), 0.11, mk.PITWOOD_DARK)
		d._put(holder, "stull_%02d" % i, st, d._wood(), d._xf(q[0], q[1], q[2]))
		i += 1


func _rails(holder: Node) -> void:
	## Oak rails strapped with iron on split sleepers, sunk in the mud, with gaps.
	var wood: SurfaceTool = d._tool()
	var iron: SurfaceTool = d._tool()
	rng.seed = 6300
	mk.rng.seed = 6300
	for line in b.z["rails"]:
		var pts := PackedVector2Array()
		for q in line:
			pts.append(Vector2(q[0], q[1]))
		var curve := Curve2D.new()
		for k in range(pts.size()):
			var along := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]) * 0.17
			curve.add_point(pts[k], -along, along)
		var long := curve.get_baked_length()
		var at := 0.0
		while at < long - 0.8:
			var a := curve.sample_baked(at)
			var c := curve.sample_baked(at + 0.8)
			at += 0.8
			var n: float = b.noise.get_noise_2d(a.x * 2.2, a.y * 2.2)
			var side := (c - a).normalized().orthogonal()
			if n < 0.26:
				var tie := a + side * rng.randf_range(-0.08, 0.08)
				var yaw := rad_to_deg(atan2(side.x, side.y)) + rng.randf_range(-5, 5)
				var xf: Transform3D = d._xf(tie.x, tie.y, yaw, -0.02)
				mk.ashlar(wood, xf, Vector3(rng.randf_range(1.15, 1.4), 0.1, 0.2), mk.PITWOOD_DARK)
			if n > 0.2:
				continue  # torn up, or under the mud
			for s in [-1.0, 1.0]:
				var p0: Vector2 = a + side * 0.36 * s
				var p1: Vector2 = c + side * 0.36 * s
				var lift := Vector3(0, 0.11, 0)
				var g0 := _ground(p0.x, p0.y) + lift
				var g1 := _ground(p1.x, p1.y) + lift
				_tube(wood, [g0, g1], [0.055, 0.055], mk.PITWOOD, 4)
				var up := Vector3(0, 0.05, 0)
				_tube(iron, [g0 + up, g1 + up], [0.028, 0.028], Color(0.33, 0.22, 0.16), 4)
	var node: Node3D = d._put(holder, "rails", wood, d._wood(), Transform3D.IDENTITY)
	d._part(node, iron, d._metal(), "rails_iron", "Straps")


func _tubs(holder: Node) -> void:
	var i := 0
	for q in b.z["tubs"]:
		mk.rng.seed = 6400 + i
		var wood: SurfaceTool = d._tool()
		var iron: SurfaceTool = d._tool()
		var lay := Transform3D(Basis(), Vector3(0, 0.12, 0))
		if q[3] == "tipped":
			lay = Transform3D(Basis(Vector3.RIGHT, 1.35), Vector3(0, 0.5, -0.3))
			for k in range(26):
				var a := Vector3(mk.rng.randf_range(-0.9, 0.9), 0.08, mk.rng.randf_range(0.2, 1.6))
				var r: float = mk.rng.randf_range(0.08, 0.2)
				b.call("_blob", wood, a, Vector3(r, r * 0.7, r), Color(0.12, 0.115, 0.135), 0.5, 0)
		mk.tub(wood, iron, lay, q[3] == "full")
		var id := "tub_%d" % i
		var node: Node3D = d._put(holder, id, wood, d._wood(), d._xf(q[0], q[1], q[2]))
		d._part(node, iron, d._metal(), id + "_iron", "Iron")
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 1.0, 1.0)
		d._add_box(node, box, Vector3(0, 0.5, 0))
		i += 1


func _bridge(holder: Node) -> void:
	## The miners' bridge over the sump: trestles down into the water, planks
	## with a few gone, a rope rail on the camera's far side.
	var st: SurfaceTool = d._tool()
	rng.seed = 6500
	dust_rng.seed = 6501
	mk.rng.seed = 6500
	for t in b.z["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var c := Vector2(t["to"][0], t["to"][1])
		var ends: Vector2 = b.call("togher_ends", t)
		var dir := (c - a).normalized()
		var side := dir.orthogonal()
		var long := a.distance_to(c)
		var half := float(t["width"]) * 0.5
		var yaw := rad_to_deg(atan2(side.x, side.y))
		var n := int(long / 0.3)
		for k in range(n):
			if rng.randf() < 0.035 and k > 3 and k < n - 4:
				continue
			var f := (k + 0.5) / n
			var p := a.lerp(c, f)
			var up := lerpf(ends.x, ends.y, f) - 0.045 + rng.randf_range(-0.02, 0.015)
			var turn := deg_to_rad(90.0 - yaw + rng.randf_range(-3, 3))
			var xf := Transform3D(Basis(Vector3.UP, turn), d.w3(p.x, p.y, up))
			var wide := half * 2.0 * rng.randf_range(0.95, 1.08)
			var tone: Color = mk.PITWOOD.lerp(Color(0.25, 0.235, 0.21), rng.randf())
			mk.ashlar(st, xf, Vector3(wide, 0.09, 0.265), tone)
			_spar_on_board(st, xf, Vector2(wide - 0.07, 0.195), tone)
		for s in [-1.0, 1.0]:
			var q0: Vector2 = a + side * half * 0.75 * s
			var q1: Vector2 = c + side * half * 0.75 * s
			mk.beam(st, d.w3(q0.x, q0.y, ends.x - 0.22), d.w3(q1.x, q1.y, ends.y - 0.22), 0.13)
		var rope := []
		for k in range(6):
			var f := lerpf(0.06, 0.94, k / 5.0)
			var p := a.lerp(c, f)
			var up := lerpf(ends.x, ends.y, f)
			for s in [-1.0, 1.0]:
				var q: Vector2 = p + side * (half + 0.12) * float(s)
				# The rail stands only on the far side, where it hides nobody.
				var far: bool = (side * float(s)).dot(Vector2(-0.707, 0.707)) > 0.0
				var top := up + (1.05 if far else 0.12)
				var foot: Vector2 = q + side * 0.35 * s
				mk.beam(st, d.w3(foot.x, foot.y, up - 2.2), d.w3(q.x, q.y, top), 0.1)
				if far:
					rope.append(d.w3(q.x, q.y, up + 0.98))
		var sag := []
		for k in range(rope.size() - 1):
			for j in range(6):
				var f := j / 6.0
				var dip := Vector3(0, -0.22 * sin(PI * f), 0)
				sag.append((rope[k] as Vector3).lerp(rope[k + 1], f) + dip)
		var girth := []
		girth.resize(sag.size())
		girth.fill(0.028)
		_tube(st, sag, girth, Color(0.38, 0.31, 0.21), 5)
	d._put(holder, "miners_bridge", st, d._wood(), Transform3D.IDENTITY)


## The crushed spar of the haul road comes over on their boots: a board is pale where
## they tread, along the rail that the walked line follows, and dark wood on the open side.
func _spar_on_board(st: SurfaceTool, xf: Transform3D, top: Vector2, tone: Color) -> void:
	var cuts := 14
	var carried := dust_rng.randf_range(-0.22, 0.16)  # some boards hold more than others
	var ends := []
	for k in range(cuts + 1):
		var x := (float(k) / cuts - 0.5) * top.x
		var at := xf * Vector3(x, 0, 0)
		var off: float = d._off_walked(at.x, -at.z) + dust_rng.randf_range(-0.14, 0.14)
		var dust := SPAR_DUST * dust_rng.randf_range(0.86, 1.06)
		ends.append([x, tone.lerp(dust, 1.0 - smoothstep(0.75, 1.75, off - carried))])
	st.set_smooth_group(-1)
	for k in range(cuts):
		for q: Array in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
			var end: Array = ends[k + int(q[0])]
			st.set_color(end[1])
			st.add_vertex(xf * Vector3(end[0], 0.049, q[1] * top.y * 0.5))


# --- ore and crystal --------------------------------------------------------------


func _ore(holder: Node) -> void:
	## Broken ore in heaps: dark rock with splinters of crystal in it.
	var i := 0
	for q in b.z["ore"]:
		var st: SurfaceTool = d._tool()
		var glass: SurfaceTool = d._tool()
		d.bk.rng.seed = 6600 + i
		mk.rng.seed = 6600 + i
		rng.seed = 6600 + i
		var r := float(q[2])
		var tall := float(q[3])
		for k in range(int(r * r * 26.0)):
			var a := rng.randf() * TAU
			var out := sqrt(rng.randf()) * r * 1.08
			var up := tall * pow(maxf(0.0, 1.0 - out / (r * 1.1)), 0.85)
			var at := Vector3(cos(a) * out, up, sin(a) * out)
			var size := Vector3(0.62, 0.44, 0.5) * rng.randf_range(0.45, 1.3)
			var tip := Basis.from_euler(Vector3(rng.randf() - 0.5, a * 3.0, rng.randf() - 0.5))
			var col: Color = d.MINE_ROCK * rng.randf_range(0.55, 1.15)
			d.bk.hewn(st, Transform3D(tip, at), size, col, 0.2)
			if rng.randf() < 0.16:
				var lean := Vector3(cos(a), rng.randf_range(0.5, 1.6), sin(a))
				mk.prism(
					glass,
					at,
					lean,
					rng.randf_range(0.3, 0.75),
					rng.randf_range(0.06, 0.14),
					0.25,
					true
				)
		var id := "ore_%d" % i
		var node: Node3D = d._put(
			holder, id, st, d._dry_rock(), d._xf(q[0], q[1], 0.0), r * 0.95, maxf(tall, 1.0)
		)
		d._part(node, glass, d.crystal_mat(), id + "_glass", "Glass")
		i += 1


func _floor_crystals(holder: Node) -> void:
	var i := 0
	for q in b.z["crystals"]:
		var st: SurfaceTool = d._tool()
		mk.rng.seed = 6700 + i
		var life := 0.8 * float(d.ember_left(q[0], q[1]))
		mk.cluster(st, Vector3(0, -0.15, 0), Vector3(0.12, 1, 0.1), q[2], float(q[3]), life)
		var xf: Transform3D = d._xf(q[0], q[1], i * 53.0)
		d._put(holder, "crystal_%02d" % i, st, d.crystal_mat(), xf, float(q[2]) * 0.85, 1.6)
		i += 1


func _great_crystals(holder: Node) -> void:
	## The heart's great prisms: rooted in the rock behind the floor, leaning over it.
	var i := 0
	for q in b.z["great_crystals"]:
		var st: SurfaceTool = d._tool()
		mk.rng.seed = 6800 + i
		var lean := deg_to_rad(float(q[5]))
		var axis := Vector3(sin(lean), cos(lean), 0)
		var long := float(q[3])
		var r := float(q[4])
		mk.prism(st, Vector3(0, -1.0, 0), axis, long, r)
		for k in range(7):
			var a: float = mk.rng.randf() * TAU
			var foot: Vector3 = Vector3(cos(a), 0, sin(a)) * r * mk.rng.randf_range(0.8, 1.7)
			var out: Vector3 = (
				(axis + Vector3(cos(a), 0.2, sin(a)) * mk.rng.randf_range(0.2, 0.7)).normalized()
			)
			var size: float = mk.rng.randf_range(0.2, 0.6)
			mk.prism(st, foot, out, long * size, r * (0.35 + 0.5 * size), 0.0, mk.rng.randf() < 0.4)
		# Rooted at the floor's height, not on the roof rock behind it.
		var place: Transform3D = d._xf(q[0], q[1], q[2])
		place.origin.y = float(b.field_at(b.floor_h, q[0], q[1]))
		d._put(holder, "great_crystal_%d" % i, st, d.crystal_mat(), place)
		i += 1


func _living_seam(holder: Node, id: String, x: float, y: float) -> void:
	## A seam that still burns: small living prisms bursting from a split in the wall.
	var out: Vector2 = -d.bk.outward(Vector2(x, y))
	var into := Vector3(out.x, 0, -out.y)
	var along := into.cross(Vector3.UP)
	var st: SurfaceTool = d._tool()
	for k in range(26):
		var t := k / 25.0
		var up := 0.15 + 2.3 * t
		var at := along * (1.3 * (t - 0.5) + 0.25 * sin(t * 9.0)) + Vector3(0, up, 0)
		var lean := (
			into + along * rng.randf_range(-0.6, 0.6) + Vector3(0, rng.randf_range(-0.1, 0.8), 0)
		)
		var size := rng.randf_range(0.3, 0.8) * (1.2 - 0.7 * absf(t - 0.4))
		mk.prism(
			st, at - into * 0.25, lean, size, rng.randf_range(0.06, 0.13), 1.0, rng.randf() < 0.3
		)
	var node: Node3D = d._put(holder, id, st, d.crystal_mat(), Transform3D(Basis(), _ground(x, y)))
	# Its own light stands a step in front of it, so it must not shade itself.
	(node.get_node("Mesh") as MeshInstance3D).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)


# --- the shift's things --------------------------------------------------------------


func _hung_lamp(holder: Node, id: String, x: float, y: float) -> void:
	## A cage lamp on a short chain from the stull above it, clear of every head.
	var iron: SurfaceTool = d._tool()
	var glow: SurfaceTool = d._tool()
	_tube(iron, [Vector3(0, 2.75, 0), Vector3(0, 2.4, 0)], [0.016, 0.016], d.IRON, 4)
	d.bk.cage(iron, glow, Vector3(0, 2.4, 0), 1.0, Basis())
	var node: Node3D = d._put(holder, id, iron, d._metal(), d._xf(x, y, 0.0))
	var flame: MeshInstance3D = d._part(node, glow, d._ember_mat(), "%s_flame" % id, "Flame")
	# The light sits inside the cage: its bars would stripe the whole stope.
	for mi in [node.get_node("Mesh"), flame]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _miners_bench(holder: Node, id: String, x: float, y: float) -> void:
	var st: SurfaceTool = d._tool()
	mk.ashlar(st, Transform3D(Basis(), Vector3(0, 0.46, 0)), Vector3(2.3, 0.09, 0.36), mk.PITWOOD)
	for k in [-0.85, 0.85]:
		mk.ashlar(
			st, Transform3D(Basis(), Vector3(k, 0.22, 0)), Vector3(0.12, 0.44, 0.3), mk.PITWOOD_DARK
		)
	# Picks leaning, a shovel down, water cans, a kist with its lid off.
	for k in range(3):
		var foot := Vector3(-0.9 + k * 0.28, 0.0, 0.42)
		var head := foot + Vector3(0.05, 0.95, -0.28)
		_tube(st, [foot, head], [0.022, 0.026], mk.PALE_CUT, 5)
	mk.ashlar(
		st,
		Transform3D(Basis(Vector3.UP, 0.5), Vector3(1.5, 0.22, 0.9)),
		Vector3(0.8, 0.44, 0.5),
		mk.PITWOOD * 0.8
	)
	mk.ashlar(
		st,
		Transform3D(Basis(Vector3(0, 0, 1), 1.1), Vector3(2.05, 0.3, 0.6)),
		Vector3(0.8, 0.05, 0.5),
		mk.PITWOOD
	)
	var node: Node3D = d._put(holder, id, st, d._wood(), d._xf(x, y, 60.0), 0.9, 0.8)
	var iron: SurfaceTool = d._tool()
	for k in range(3):
		var head := Vector3(-0.85 + k * 0.28, 0.95, 0.14)
		var pick := [head + Vector3(-0.26, -0.06, 0), head, head + Vector3(0.26, -0.06, 0)]
		_tube(iron, pick, [0.008, 0.032, 0.008], mk.RUST, 5)
	for q in [[0.1, 0.51, 0.02], [0.42, 0.51, -0.06], [0.75, 0.0, 0.75]]:
		var foot := Vector3(q[0], q[1], q[2])
		var up := [foot, foot + Vector3(0, 0.2, 0), foot + Vector3(0, 0.27, 0)]
		_tube(iron, up, [0.085, 0.08, 0.035], TIN, 9)
	d._part(node, iron, d._metal(), id + "_iron", "Iron")
	var cloth: SurfaceTool = d._tool()
	for q in [[-0.55, 0.56, 0.0, 0.34], [-1.7, 0.1, 0.8, 0.62], [-2.3, 0.08, 1.5, 0.55]]:
		var at := Vector3(q[0], q[1], q[2])
		var tone := BLANKET * rng.randf_range(0.8, 1.4)
		b.call("_blob", cloth, at, Vector3(q[3], 0.11, float(q[3]) * 0.6), tone, 0.25, 2)
	d._part(node, cloth, d._cloth(), id + "_cloth", "Blankets")


func _windlass(holder: Node, id: String, x: float, y: float) -> void:
	## Two forked uprights, a drum of rope and two cranks over a plank-lipped shaft.
	var st: SurfaceTool = d._tool()
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			mk.beam(st, Vector3(s * 1.05, -0.1, t * 0.55), Vector3(s * 0.95, 1.25, t * 0.06), 0.075)
		var pin := Vector3(s * 1.0, 1.2, 0)
		_tube(st, [pin, pin + Vector3(s * 0.35, 0, 0)], [0.05, 0.05], mk.PITWOOD, 6)
		var arm := pin + Vector3(s * 0.35, 0, 0)
		_tube(st, [arm, arm + Vector3(0, 0.36 * s, 0.1)], [0.04, 0.035], mk.PITWOOD, 6)
		var grip := arm + Vector3(0, 0.36 * s, 0.1)
		_tube(st, [grip, grip + Vector3(s * 0.32, 0, 0)], [0.03, 0.03], mk.PALE_CUT, 6)
	mk.beam(st, Vector3(-1.0, 1.2, 0), Vector3(1.0, 1.2, 0), 0.16)
	for k in range(9):
		var at := Vector3(-0.36 + k * 0.09, 1.2, 0)
		_tube(st, [at, at + Vector3(0.075, 0, 0)], [0.205, 0.205], Color(0.4, 0.33, 0.22), 12)
	_tube(
		st, [Vector3(0, 1.2, 0.2), Vector3(0, 0.05, 0.2)], [0.028, 0.028], Color(0.4, 0.33, 0.22), 5
	)
	for q in [
		[0, 0.78, 1.9, 0.2], [0, -0.62, 1.9, 0.2], [0.85, 0.08, 0.2, 1.3], [-0.85, 0.08, 0.2, 1.3]
	]:
		var at := Transform3D(Basis(), Vector3(q[0], 0.08, q[1]))
		mk.ashlar(st, at, Vector3(q[2], 0.16, q[3]), mk.PITWOOD_DARK)
	mk.ashlar(
		st,
		Transform3D(Basis(), Vector3(0, 0.03, 0.08)),
		Vector3(1.5, 0.05, 1.2),
		Color(0.012, 0.012, 0.014)
	)
	d._put(holder, id, st, d._wood(), d._xf(x, y, 75.0), 1.1, 1.2)


func _sorting_tables(holder: Node, id: String, x: float, y: float) -> void:
	var st: SurfaceTool = d._tool()
	var glass: SurfaceTool = d._tool()
	for q in [[-1.0, 0.0, 0.1], [1.15, 0.35, -0.25]]:
		var at := Vector3(q[0], 0, q[1])
		var turn := Basis(Vector3.UP, q[2])
		for k in [-0.55, 0.55]:
			var leg := Transform3D(turn, at + turn * Vector3(k, 0.26, 0))
			d.bk.hewn(st, leg, Vector3(0.4, 0.6, 0.6), STONE_DARK, 0.12)
		d.bk.hewn(
			st, Transform3D(turn, at + Vector3(0, 0.66, 0)), Vector3(1.8, 0.24, 1.0), STONE, 0.07
		)
		for k in range(12):
			var bit := at + Vector3(rng.randf_range(-0.75, 0.75), 0.8, rng.randf_range(-0.4, 0.4))
			if k % 3 == 0:
				var lean := Vector3(rng.randf() - 0.5, 0.25, rng.randf() - 0.5)
				mk.prism(glass, bit, lean, rng.randf_range(0.2, 0.42), 0.055, 0.5, true)
			else:
				var r := rng.randf_range(0.05, 0.12)
				b.call("_blob", st, bit, Vector3(r, r * 0.7, r), Color(0.13, 0.12, 0.14), 0.5, 0)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), d._xf(x, y, 95.0), 1.35, 0.9)
	d._part(node, glass, d.crystal_mat(), id + "_glass", "Glass")


# --- the empire's works ----------------------------------------------------------------


func _drowned_wheel(holder: Node, id: String, x: float, y: float) -> void:
	## A bucket wheel 9 m across on squared piers, a third of it under the sump.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 6900
	var r := 4.5
	var hub := Vector3(0, 2.0, 0)
	var n := 24
	for s in [-0.55, 0.55]:
		for ring_r in [r, r - 0.75]:
			var pts := []
			var girth := []
			for k in range(n + 1):
				var a := TAU * k / n
				pts.append(hub + Vector3(cos(a) * ring_r, sin(a) * ring_r, s))
				girth.append(0.1)
			_tube(st, pts, girth, mk.PITWOOD * 0.8, 5)
		for k in range(8):
			var a := TAU * k / 8.0 + 0.1
			var rim := hub + Vector3(cos(a) * r, sin(a) * r, s)
			mk.beam(st, hub + Vector3(0, 0, s), rim, 0.085, mk.PITWOOD * 0.85)
	for k in range(n):
		if k in [5, 6, 13]:
			continue  # buckets rotted off
		var a := TAU * k / n
		var at := hub + Vector3(cos(a), sin(a), 0) * (r - 0.36)
		var turn := Basis(Vector3(0, 0, 1), a + 0.45)
		mk.ashlar(
			st,
			Transform3D(turn, at),
			Vector3(0.8, 0.07, 1.15),
			mk.PITWOOD * rng.randf_range(0.6, 1.0)
		)
	mk.beam(st, hub - Vector3(0, 0, 1.6), hub + Vector3(0, 0, 1.6), 0.24)
	var node: Node3D = d._put(holder, id, st, d._wood(), d._xf(x, y, 65.0))
	node.position.y = float(b.call("pool_water_y", b.z["pools"][0]))
	var stone: SurfaceTool = d._tool()
	for s in [-1.0, 1.0]:
		var foot := Transform3D(Basis(), Vector3(-0.6, -1.4, s * 1.5))
		mk.wall(stone, foot, 1.2, 3.15, 0.8, STONE_DARK)
	d._part(node, stone, d._dry_rock(), id + "_piers", "Piers")


func _seam_star(holder: Node) -> void:
	## The seams of the whole mountain run together under the heart: jagged ribbons
	## of dead glass laid bare in the ash, flush so nothing trips the fight.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7050
	var heart: Dictionary = b.call("_clearing", "the_heart")
	var c := Vector2(heart["center"][0], heart["center"][1])
	var reach := Vector2(heart["radii"][0], heart["radii"][1])
	for k in range(7):
		_ribbon(st, c, reach, TAU * k / 7.0 + mk.rng.randf_range(-0.2, 0.2))
	d._put(holder, "seam_star", st, d.crystal_mat(), Transform3D.IDENTITY)


func _ribbon(st: SurfaceTool, c: Vector2, reach: Vector2, angle: float) -> void:
	## One seam from the middle to the rim: wide and narrow by turns, with a few
	## splinters standing off its edge.
	var a := angle
	var p := c + Vector2(cos(a), sin(a)) * 1.4
	var last := []
	var n := 0
	while Vector2((p.x - c.x) / reach.x, (p.y - c.y) / reach.y).length() < 1.04:
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		var wide: float = mk.rng.randf_range(0.1, 0.34) if n > 0 else 0.03
		var l: Vector2 = p + side * wide
		var r: Vector2 = p - side * wide * mk.rng.randf_range(0.6, 1.3)
		var row := [_ground(l.x, l.y), _ground(p.x, p.y), _ground(r.x, r.y)]
		for i in range(3):
			row[i] += Vector3(0, [0.03, 0.07, 0.03][i], 0)
		if n > 0:
			var below: Vector3 = row[1] - Vector3(0, 3, 0)
			for i in range(2):
				var tone: Color = mk.GLASS * mk.rng.randf_range(0.5, 1.7)
				tone.a = 0.035 * mk.rng.randf()
				mk.face(st, [last[i], last[i + 1], row[i + 1]], tone, below)
				mk.face(st, [last[i], row[i + 1], row[i]], tone * 1.15, below)
		if n % 5 == 3:
			var up := Vector3(side.x, mk.rng.randf_range(0.5, 1.2), -side.y)
			mk.prism(st, row[0], up, mk.rng.randf_range(0.2, 0.45), 0.07, 0.1)
		last = row
		n += 1
		a = angle + clampf(a - angle + mk.rng.randf_range(-0.42, 0.42), -0.5, 0.5)
		p += Vector2(cos(a), sin(a)) * mk.rng.randf_range(0.5, 1.0)


func _frames(holder: Node) -> void:
	## The harvest: a dead prism gripped in iron over a stone trough that once
	## ran with its light.
	var i := 0
	for q in b.z["frames"]:
		mk.rng.seed = 7000 + i
		rng.seed = 7000 + i
		var stone: SurfaceTool = d._tool()
		mk.ashlar(
			stone, Transform3D(Basis(), Vector3(0, 0.12, 0)), Vector3(1.5, 0.24, 2.7), STONE_DARK
		)
		for s in [-1.0, 1.0]:
			var long_side := Transform3D(Basis(), Vector3(s * 0.52, 0.42, 0))
			mk.ashlar(stone, long_side, Vector3(0.24, 0.4, 2.4), STONE)
			mk.ashlar(
				stone,
				Transform3D(Basis(), Vector3(0, 0.42, s * 1.1)),
				Vector3(0.8, 0.4, 0.24),
				STONE
			)
		var id := "harvest_frame_%d" % i
		var node: Node3D = d._put(holder, id, stone, d._dry_rock(), d._xf(q[0], q[1], q[2]))
		var glass: SurfaceTool = d._tool()
		var tall := float(q[3])
		var tip := Vector3(rng.randf_range(-0.08, 0.08), 1, rng.randf_range(-0.05, 0.05))
		mk.prism(glass, Vector3(0, 0.35, 0), tip, tall, 0.42, 0.0, i % 3 == 1)
		for k in range(4):
			var chip := Vector3(rng.randf_range(-0.3, 0.3), 0.32, rng.randf_range(-0.9, 0.9))
			var lean := Vector3(rng.randf() - 0.5, 0.2, rng.randf() - 0.5)
			mk.prism(glass, chip, lean, 0.4, 0.07, 0.0, true)
		d._part(node, glass, d.crystal_mat(), id + "_glass", "Glass")
		var iron: SurfaceTool = d._tool()
		for s in [-1.0, 1.0]:
			var post := [Vector3(0, 0.2, s * 1.18), Vector3(0, tall * 0.8, s * 1.12)]
			_tube(iron, post, [0.07, 0.06], mk.IRON, 6)
			for h in [0.42, 0.72]:
				var arm := [Vector3(0, tall * h, s * 1.14), Vector3(0, tall * h, s * 0.46)]
				_tube(iron, arm, [0.04, 0.05], mk.RUST, 5)
		for h in [0.42, 0.72]:
			var hoop := []
			var girth := []
			for k in range(13):
				var a := TAU * k / 12.0
				hoop.append(Vector3(cos(a) * 0.48, tall * h, sin(a) * 0.48))
				girth.append(0.045)
			_tube(iron, hoop, girth, mk.IRON, 5)
		var head := [Vector3(0, tall * 0.8, -1.2), Vector3(0, tall * 0.8, 1.2)]
		if i != 4:  # one head bar has been wrenched off
			_tube(iron, head, [0.06, 0.06], mk.IRON, 6)
		d._part(node, iron, d._metal(), id + "_iron", "Iron")
		var box := BoxShape3D.new()
		box.size = Vector3(1.4, 2.4, 2.6)
		d._add_box(node, box, Vector3(0, 1.2, 0))
		i += 1


func _light_channels(holder: Node, id: String) -> void:
	## Stone gutters let into the floor from every trough to the middle of the hall
	## and out by the gate: the light ran north to the Queen.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7100
	var legs := [[57.5, 136, 57.5, 156.5]]
	for q in b.z["frames"]:
		legs.append([q[0], q[1], 57.5, q[1] + 1.5])
	for leg in legs:
		var a := Vector2(leg[0], leg[1])
		var c := Vector2(leg[2], leg[3])
		var dir := (c - a).normalized()
		var yaw := rad_to_deg(atan2(dir.x, dir.y))
		var at := 1.6 if leg != legs[0] else 0.0
		while at < a.distance_to(c):
			var p := a + dir * at
			at += 0.72
			if rng.randf() < 0.06:
				continue
			var xf: Transform3D = d._xf(p.x, p.y, yaw)
			for s in [-1.0, 1.0]:
				var lip := Transform3D(Basis(), Vector3(0, 0.03, s * 0.2))
				mk.ashlar(st, xf * lip, Vector3(0.68, 0.12, 0.17), STONE * 1.1)
			var bed := Transform3D(Basis(), Vector3(0, -0.01, 0))
			mk.ashlar(st, xf * bed, Vector3(0.7, 0.06, 0.26), Color(0.05, 0.05, 0.07))
	d._put(holder, id, st, d._dry_rock(), Transform3D.IDENTITY)


# --- the legion ---------------------------------------------------------------------------


func _gate_wall(st: SurfaceTool, xf: Transform3D, half: float, reach: float, tall: float) -> void:
	## Masonry from each jamb out to the rock. Local +x is the way through.
	for s in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, -PI * 0.5 * s)
		var from := Transform3D(turn, Vector3(0, -0.2, s * half))
		mk.wall(st, xf * from, reach, tall + 0.2, 0.9, STONE_DARK.lerp(STONE, 0.5), 0.5)


func _oath_gate(holder: Node, id: String, x: float, y: float) -> void:
	## The legion's gate: squared jambs, a long lintel with the oath cut in it, a
	## portcullis hauled up, and a madder strip on either side.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7200
	_gate_wall(st, Transform3D.IDENTITY, 2.25, 4.2, 3.1)
	for s in [-1.0, 1.0]:
		for k in range(7):
			var w := 1.25 if k % 2 == 0 else 1.05
			var at := Transform3D(Basis(), Vector3(0, 0.22 + k * 0.46, s * 2.08))
			mk.ashlar(st, at, Vector3(w, 0.45, 0.66), STONE)
	mk.ashlar(st, Transform3D(Basis(), Vector3(0, 3.55, 0)), Vector3(1.15, 0.6, 5.3), STONE * 1.05)
	var cut := STONE * 0.35
	for k in range(22):  # ogham strokes along the lintel's edge
		var z0 := -2.2 + k * 0.2
		var long := 0.16 + 0.1 * (k % 3)
		var at := Transform3D(Basis(Vector3.RIGHT, 0.25 * (k % 2)), Vector3(-0.585, 3.5, z0))
		mk.ashlar(st, at, Vector3(0.03, long, 0.045), cut)
	# The gate opens before the hero, and section.gdshaderinc wants the way through
	# along z with the far side at -x, so everything is turned a quarter.
	var turn := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var at: Transform3D = d._xf(x, y, 354.0) * turn.inverse()
	var node: Node3D = d._put(holder, id, _turned(st, turn), d.open_mat("stone"), at)
	_opens(node.get_node("Mesh") as MeshInstance3D)
	for s in [-1.0, 1.0]:
		var box := BoxShape3D.new()
		box.size = Vector3(4.6, 3.0, 1.1)
		d._add_box(node, box, Vector3(s * 4.05, 1.5, 0))
	var iron: SurfaceTool = d._tool()
	for k in range(8):
		var z0 := -1.55 + k * 0.443
		_tube(
			iron,
			[Vector3(0.3, 3.4, z0), Vector3(0.3, 2.62, z0), Vector3(0.3, 2.4, z0)],
			[0.04, 0.04, 0.004],
			mk.IRON,
			5
		)
	for h in [2.75, 3.1]:
		_tube(iron, [Vector3(0.3, h, -1.7), Vector3(0.3, h, 1.7)], [0.035, 0.035], mk.IRON, 5)
	_opens(d._part(node, _turned(iron, turn), d.open_mat("iron"), id + "_portcullis", "Portcullis"))
	var cloth: SurfaceTool = d._tool()
	d.rng.seed = 7210
	for s in [-1.0, 1.0]:
		for k in range(3):
			var top := Vector3(-0.66, 3.0, s * (2.6 + k * 0.24))
			d._rag(cloth, top, 0.26, rng.randf_range(1.5, 2.2), d.MADDER * 0.85)
	_opens(d._part(node, _turned(cloth, turn), d.open_mat("cloth"), id + "_cloth", "Cloth"))


func _turned(st: SurfaceTool, turn: Transform3D) -> SurfaceTool:
	var out: SurfaceTool = d._tool()
	out.append_from(st.commit(), 0, turn)
	return out


## The Oath Gate opens as one piece: it hid the hero for four metres.
func _opens(mi: MeshInstance3D) -> void:
	mi.set_instance_shader_parameter("gate_half", GATE_REACH)
	mi.set_instance_shader_parameter("gate_height", GATE_TOP)
	mi.set_instance_shader_parameter("gate_way", GATE_WAY)
	mi.set_instance_shader_parameter("gate_far", GATE_FAR)


func _kneelers(holder: Node) -> void:
	var meshes := []
	for k in range(3):
		var iron: SurfaceTool = d._tool()
		var cloth: SurfaceTool = d._tool()
		legion.kneeler(iron, cloth, k)
		meshes.append(
			[
				b.call("_finish", iron, d._metal(), "mesh_kneeler_%d" % k),
				b.call("_finish", cloth, d._cloth(), "mesh_kneeler_cloak_%d" % k)
			]
		)
	var arm: SurfaceTool = d._tool()
	legion.sparth(arm, Vector3(0.54, 0.0, 0.0))
	var sparth: Mesh = b.call("_finish", arm, d._metal(), "mesh_kneeler_sparth")
	var i := 0
	for q in b.z["kneelers"]:
		rng.seed = 7300 + i
		var xf: Transform3D = d._xf(q[0], q[1], float(q[2]) + rng.randf_range(-8, 8))
		xf.basis = xf.basis.scaled(Vector3.ONE * rng.randf_range(1.06, 1.18))
		var k := i % 3
		var node: Node3D = b.call(
			"_prop_body",
			holder,
			"LM_kneeler_%02d" % i,
			meshes[k][0],
			xf,
			b.call("_cyl", 0.5, 1.6),
			Transform3D(Basis(), Vector3(0.1, 0.8, 0))
		)
		for part in [["Cloak", meshes[k][1]], ["Sparth", sparth]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[1]
			b.add(node, mi, part[0])
		i += 1


func _empty_place(holder: Node, id: String, x: float, y: float) -> void:
	## Where one of them got up again: his sparth on the ground, a dropped cloak.
	var arm: SurfaceTool = d._tool()
	var flat := Basis(Vector3.UP, 0.5) * Basis(Vector3(0, 0, 1), -1.53)
	d._sparth(arm, Transform3D(flat, Vector3(-0.8, 0.09, 0.2)))
	var node: Node3D = d._put(holder, id, arm, d._metal(), d._xf(x, y, 335.0))
	var cloth: SurfaceTool = d._tool()
	b.call(
		"_blob",
		cloth,
		Vector3(-0.2, 0.05, -0.5),
		Vector3(0.6, 0.09, 0.42),
		Color(0.13, 0.07, 0.065),
		0.8,
		2
	)
	d._part(node, cloth, d._cloth(), id + "_cloak", "Cloak")


func _marshals_seat(holder: Node, id: String, x: float, y: float) -> void:
	## Snapped prisms heaped into a seat for something three times a man's size.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7400
	# Local +x faces the fight.
	for k in range(30):
		var a: float = mk.rng.randf_range(0.6, TAU - 0.6)
		var out: float = mk.rng.randf_range(1.0, 2.3)
		var foot := Vector3(cos(a) * out * 0.9, -0.3, sin(a) * out)
		var behind := clampf(-cos(a), 0.0, 1.0)
		var lean := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.4)
		var tall: float = mk.rng.randf_range(0.9, 1.7) + 3.0 * behind * mk.rng.randf_range(0.5, 1.0)
		mk.prism(st, foot, lean, tall, mk.rng.randf_range(0.18, 0.36), 0.0, mk.rng.randf() < 0.6)
	for k in range(9):
		var foot := Vector3(-0.9 + (k % 3) * 0.6, 0.75, -0.7 + (k / 3) * 0.7)
		mk.prism(st, foot, Vector3(1, 0.06 * (k % 2), 0.1), 1.6, 0.34, 0.0, true)
	d._put(holder, id, st, d.crystal_mat(), d._xf(x, y, 160.0), 1.9, 2.0)


# --- doors and stairs ------------------------------------------------------------------------


func _iron_door(holder: Node, id: String, x: float, y: float) -> void:
	## Dunkeel's iron door seen from the inside. Local +x is the way in, south.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7500
	_gate_wall(st, Transform3D.IDENTITY, 2.2, 3.0, 3.3)
	for s in [-1.0, 1.0]:
		for k in range(7):
			var at := Transform3D(Basis(), Vector3(0.05, 0.22 + k * 0.46, s * 2.0))
			mk.ashlar(st, at, Vector3(1.0 + 0.15 * (k % 2), 0.45, 0.6), STONE)
	mk.ashlar(st, Transform3D(Basis(), Vector3(0.05, 3.5, 0)), Vector3(1.1, 0.55, 5.0), STONE)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), d._xf(x, y, 176.0))
	var iron: SurfaceTool = d._tool()
	for s in [-1.0, 1.0]:
		var hinge := Vector3(0.35, 0, s * 1.68)
		var swing := 0.0 if s < 0.0 else -1.15
		var leaf := Transform3D(Basis(Vector3.UP, swing), hinge)
		mk.ashlar(
			iron,
			leaf * Transform3D(Basis(), Vector3(0, 1.6, -s * 0.82)),
			Vector3(0.1, 3.15, 1.62),
			mk.IRON * 1.2
		)
		for h in [0.45, 1.6, 2.8]:
			var strap := Transform3D(Basis(), Vector3(0.08, h, -s * 0.82))
			mk.ashlar(iron, leaf * strap, Vector3(0.05, 0.15, 1.6), mk.RUST)
			for k in range(6):
				var stud := leaf * Vector3(0.12, h, -s * (0.12 + k * 0.28))
				b.call("_blob", iron, stud, Vector3(0.045, 0.045, 0.045), mk.IRON * 1.6, 0.0, 0)
	_tube(iron, [Vector3(0.55, 1.35, -1.75), Vector3(0.55, 1.35, 0.0)], [0.055, 0.055], mk.RUST, 6)
	d._part(node, iron, d._metal(), id + "_leaves", "Leaves")
	var dark: SurfaceTool = d._tool()
	mk.ashlar(
		dark,
		Transform3D(Basis(), Vector3(-0.7, 1.6, 0)),
		Vector3(0.1, 3.4, 3.8),
		Color(0.006, 0.007, 0.01)
	)
	d._part(node, dark, d._cloth(), id + "_dark", "Dark")
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 3.2, 10.0)
	d._add_box(node, box, Vector3(-0.1, 1.6, 0))


func _stair_treads(holder: Node) -> void:
	## Worn treads let into the slope of the sky stair, one to a stride.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7600
	for p in b.z["paths"]:
		if p["name"] != "sky_stair":
			continue
		var pts: Array = p["points"]
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var c := Vector2(pts[i + 1][0], pts[i + 1][1])
			var dir := (c - a).normalized()
			var yaw := rad_to_deg(atan2(dir.x, dir.y))
			var at := 0.0
			while at < a.distance_to(c):
				var f := at / a.distance_to(c)
				var q := a.lerp(c, f)
				var wide := lerpf(pts[i][3], pts[i + 1][3], f) * 0.8
				at += 0.64
				var xf: Transform3D = d._xf(q.x, q.y, yaw)
				var x0 := -wide * 0.5
				while x0 < wide * 0.5:
					var w: float = mk.rng.randf_range(0.7, 1.3)
					var tread := Transform3D(Basis(), Vector3(0, -0.02, x0 + w * 0.5))
					mk.ashlar(st, xf * tread, Vector3(0.62, 0.17, w), WORN_TREAD)
					x0 += w + 0.02
	d._put(holder, "sky_stair", st, d._dry_rock(), Transform3D.IDENTITY)


func _sky_stair_head(holder: Node, id: String, x: float, y: float) -> void:
	## The foot of the last flight: steps cut round the back of the smoke shaft,
	## climbing out of the frame toward the beacon, with drifted snow at the foot.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7700
	for k in range(17):
		var a := deg_to_rad(20.0 + k * 9.5)
		var out := 6.6
		var at := Vector3(cos(a) * out, 0.15 + k * 0.32, -sin(a) * out)
		var turn := Basis(Vector3.UP, a)
		var tall := 0.4 + k * 0.32
		var place := Transform3D(turn, at - Vector3(0, tall * 0.5 - 0.2, 0))
		mk.ashlar(st, place, Vector3(1.9, tall, 1.2), STONE)
	var node: Node3D = d._put(holder, id, st, d._dry_rock(), d._xf(x, y - 1.0, 90.0))
	var snow: SurfaceTool = d._tool()
	for k in range(9):
		var a := mk.rng.randf() * TAU as float
		var out := mk.rng.randf_range(2.5, 5.5) as float
		var r := mk.rng.randf_range(0.7, 1.5) as float
		var at := Vector3(cos(a) * out, -0.06, sin(a) * out)
		b.call("_blob", snow, at, Vector3(r, 0.16, r * 0.8), d.SNOW_SHADE, 0.5, 2)
	d._part(node, snow, b.mat("shaft_snow", Color.WHITE, 0.9), id + "_snow", "Snow")
