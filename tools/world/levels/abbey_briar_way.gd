extends "res://tools/world/levels/abbey_graves.gd"
## The briar way and the thorn gate (World & Levels tool, not shipped): three arches of
## plaited black thorn, each greater than the last, and the keepers' old yard gate with
## the Abbess's two thorn hands drawn back from it. Its numbers are in
## layouts/abbey_briar_way.py; the thorn itself is grown in abbey_briar_thorn.gd.
##
## References: the concept view (bramble canes as thick as limbs, shield-wide blossoms);
## old laid hedges and hollow lanes that close overhead; broken yard gates of Irish
## monasteries, two jambs and no arch. General form only. Original work.

const BRIAR_THORN := preload("res://tools/world/levels/abbey_briar_thorn.gd")
const BRIAR_STONE := Color(0.185, 0.178, 0.182, 0.25)
const BRIAR_LEATHER := Color(0.2, 0.11, 0.06, 0.0)
const BRIAR_BEAD := Color(0.5, 0.36, 0.2, 0.0)
## Where the gate's and the cross's stone opens before the hero: as close as the thorn on it.
const BRIAR_OPENS := Vector2(6.0, 3.6)

var thorn: RefCounted
## Wood (stamen threads), leaves, hearts, petals: as abbey_bower.gd's great_bloom() wants.
var _blown: Array
var _home: Vector3


func build_place(holder: Node, place: Dictionary) -> void:
	thorn = BRIAR_THORN.new(d)
	var kit: Object = d.kit
	_blown = [kit.begin(), kit.begin(), kit.begin(), kit.begin()]
	_home = _spot(place["arches"][1]["at"])
	for i in range(place["arches"].size()):
		_way_arch(holder, place["arches"][i], i)
	_thorn_gate(holder, place["gate"])
	_way_relics(holder, place["relics"])
	_way_cross(holder, place["cross"])
	_way_petals(holder, place["drifts"])
	var mats: Array = thorn.bloom_mats()
	var made := [[_blown[0], thorn.wood_mat()], [_blown[2], mats[0]], [_blown[3], mats[1]]]
	var drawn: Node3D = thorn.save(holder, "Briar_way_blooms", made, Transform3D(Basis(), _home))
	_no_shade(drawn)


func _spot(at: Array, lift := 0.0) -> Vector3:
	return Vector3(at[0], float(b.h_at(at[0], at[1])) + lift, -float(at[1]))


func _no_shade(piece: Node3D) -> void:
	var drawn := piece.get_node("Mesh") as MeshInstance3D
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _way_bloom(at: Vector3, out: Vector3, r: float, kind: String) -> void:
	## One blossom at a place in the world, and the light it gives.
	d.bower.rng.seed = hash("way_bloom_%.2f_%.2f" % [at.x, at.y])
	d.kit.rng.seed = d.bower.rng.seed
	d.bower.great_bloom(_blown, at - _home, out, r)
	if kind != "":
		d.sources.append([kind, at + Vector3(0, 0.5, 0)])


func _trunk_foot(holder: Node, id: String, at: Vector3, r: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at + Vector3(0, 1.0, 0)
	b.add(holder, body, id)
	var shape := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = r
	trunk.height = 3.0
	shape.shape = trunk
	b.add(body, shape, "Shape")


# --- the arches ------------------------------------------------------------------------


func _way_arch(holder: Node, q: Dictionary, i: int) -> void:
	## Two plaits spring from the banks, pass each other over his head and fray out.
	thorn.rng.seed = 9100 + int(q["seed"])
	var wood: SurfaceTool = d.kit.begin()
	var mid := _spot(q["at"])
	var way := Vector3(q["way"][0], 0, -float(q["way"][1])).normalized()
	var across := way.cross(Vector3.UP)  # to his right as he walks
	var half: float = q["half"]
	var thick: float = q["thick"]
	var top := across * half * (float(q["meet"]) * 2.0 - 1.0) - way * float(q["lean"])
	top.y = q["peak"]
	var cores := {}
	for s: int in [-1, 1]:
		# The two feet are not abreast, or it would stand there like a croquet hoop.
		var skew := way * 0.45 * s * (1.0 if i % 2 else -1.0)
		var core := []
		for step in range(14):
			var at := across * s * (half + step * 0.2) + skew
			at.y = b.h_at(mid.x + at.x, -(mid.z + at.z)) - mid.y
			core = _half_arch(at, top, way, [i * 2.3 + s, 1.24 if s > 0 else 1.15])
			if thorn.clears(core, mid, thick * 1.5):
				break
			if step == 13:
				print("arch %d still stands in his way, side %d" % [i, s])
		cores[s] = core
		var own := 1.0 if (s > 0) == (i % 2 == 0) else 0.8
		var canes := int(q["canes"]) - (0 if own == 1.0 else 1)
		thorn.plait(
			wood,
			core,
			{"thick": thick * own, "tip": thick * 0.42, "canes": canes, "twist": 1.5 + 0.3 * i}
		)
		thorn.strays(wood, core, mid, across, 5 + i)
		thorn.roots(wood, mid, core[2], across * s, thick)
		_trunk_foot(holder, "ThornFoot_way_%d%s" % [i, "l" if s < 0 else "r"], mid + core[2], 0.45)
	for f: Array in q["blooms"]:
		var core: Array = cores[int(f[0])]
		var p: Vector3 = core[int(float(f[1]) * (core.size() - 1))]
		var turn := Vector3(sin(p.x * 7.0), 0.0, cos(p.y * 9.0)) * 0.45
		var out := Vector3(0.45, 0.6, 0.45) + across * float(f[0]) * 0.3 + turn
		var lit := "bloom" if f == q["blooms"][0] else ""
		_way_bloom(mid + p + out.normalized() * thick * 1.15, out, f[2], lit)
	var id := "Briar_way_arch_%d" % i
	_no_shade(thorn.save(holder, id, [[wood, thorn.wood_mat()]], Transform3D(Basis(), mid)))
	thorn.shade(holder, cores.values(), mid, "Briar_way_shade_%d" % i, thick)


func _half_arch(at: Vector3, top: Vector3, way: Vector3, o: Array) -> Array:
	## From a foot on the bank steeply up, over, and on past the crown. o: its own
	## number, and how far past the crown it goes (1 ends on it).
	var pts := []
	var n := 30
	for i in range(n):
		var u: float = i / (n - 1.0) * PI * 0.5 * float(o[1])
		var up := pow(sin(u), 0.9)
		var p := at.lerp(top, pow(1.0 - cos(u), 1.2))
		p.y = lerpf(at.y - 0.35, top.y, up)
		p += way * 0.2 * sin(u * 3.4 + float(o[0])) * sin(u)
		p += (top - at).normalized() * 0.13 * sin(u * 6.5 + float(o[0]) * 2.0) * sin(u)
		pts.append(p)
	return pts


# --- the gate ----------------------------------------------------------------------------


func _thorn_gate(holder: Node, g: Dictionary) -> void:
	thorn.rng.seed = 9200 + int(g["seed"])
	var mid := _spot(g["at"])
	var out := -Vector3(g["way"][0], 0, -float(g["way"][1])).normalized()  # to who comes
	var north := Vector3.UP.cross(out)  # his right as he walks in
	var gate := Transform3D(Basis(north, Vector3.UP, out), mid)
	var wood: SurfaceTool = d.kit.begin()
	var thick: float = g["thick"]
	# Knots in the gate's own frame: along the wall, up, toward who comes. The greater
	# trunk of each side climbs the jamb's face and leaps from its head; the lesser comes
	# round behind. They pass each other at the crown like the fingers of two hands.
	var trunks := [
		[1, 1.0, [[3.9, -0.4, 0.2], [3.5, 0.7, 1.05], [3.15, 2.0, 1.2], [2.6, 3.4, 1.05]]],
		[1, 0.55, [[3.0, -0.4, -1.3], [2.5, 1.3, -1.1], [3.1, 2.8, -0.9], [2.9, 4.1, 0.1]]],
		[-1, 0.9, [[3.7, -0.4, 0.5], [3.5, 0.6, 1.05], [3.5, 1.8, 1.2], [3.0, 3.2, 0.95]]],
		[-1, 0.5, [[2.9, -0.4, -1.4], [3.2, 1.2, -1.1], [2.6, 2.6, -0.9], [2.4, 3.8, -0.3]]]
	]
	var heads := [
		[[1.6, 4.5, 0.7], [0.9, 5.6, 0.3], [-0.2, 6.3, 0.1], [-1.5, 6.2, 0.1], [-2.3, 5.5, 0.2]],
		[[2.1, 5.1, 0.5], [1.0, 5.7, 0.6], [-0.2, 5.7, 0.6], [-1.1, 5.2, 0.7]],
		[[2.0, 4.3, 0.5], [1.2, 5.3, 0.2], [0.2, 5.95, -0.1], [-1.1, 6.3, -0.2], [-2.0, 6.9, -0.1]],
		[[1.7, 4.8, 0.2], [0.8, 5.3, 0.3], [-0.3, 5.2, 0.4]]
	]
	for k in range(trunks.size()):
		var s: int = trunks[k][0]
		var knots := []
		for p: Array in trunks[k][2] + heads[k]:
			knots.append(gate.basis * Vector3(float(p[0]) * s, p[1], p[2]))
		var core: Array = thorn.smooth(knots, 5)
		var th: float = thick * float(trunks[k][1])
		if not thorn.clears(core, mid, th * 1.2):
			print("gate trunk %d stands in his way" % k)
		var big: bool = th > thick * 0.7
		thorn.plait(
			wood,
			core,
			{"thick": th, "tip": th * 0.4, "canes": 5 if big else 3, "twist": 2.2, "hooks": 6.5}
		)
		thorn.strays(wood, core, mid, north, 6 if big else 2)
		if big:
			thorn.roots(wood, mid, core[3], north * s, th)
	# It throws no shade: a wide dark band would lie where he stands before the Knight.
	var drawn: Node3D = thorn.save(
		holder, "Briar_way_gate", [[wood, thorn.wood_mat()]], Transform3D(Basis(), mid)
	)
	_no_shade(drawn)
	for s: int in [-1, 1]:
		_gate_jamb(holder, gate, s, g)
		_gate_leaf(holder, gate, s, float(g["open_turn"]))
	_way_bloom(gate * Vector3(-0.1, 5.75, 1.05), Vector3(0.45, 0.8, 0.5), 1.15, "")
	for f: Array in [[2.0, 4.3, 1.35, 0.47], [3.4, 2.0, 1.9, 0.4], [-2.75, 3.0, 1.65, 0.49]]:
		var out_of := Vector3(0.6, 0.55, 0.5) + north * signf(f[0]) * 0.5
		_way_bloom(gate * Vector3(f[0], f[1], f[2]), out_of, f[3], "bloom" if f[1] < 2.5 else "")


func _gate_leaf(holder: Node, gate: Transform3D, s: int, turn: float) -> void:
	## One thorn hand. PLACEHOLDER for Gameplay: the mesh is made shut, its fingers across
	## the gap; the node stands turned by its "open_turn" about its own z. Turning it to
	## "shut_turn" closes the gate behind him. It has no collider: nothing closes yet.
	var hand: SurfaceTool = d.kit.begin()
	# The north one stands before the dark of the thicket, the south one before mist.
	var light := 2.2 if s > 0 else 1.35
	var fingers := []
	for k in range(6):
		var a := deg_to_rad(-6.0 + 15.5 * k + thorn.rng.randf_range(-3.0, 3.0))
		var long: float = [2.9, 3.35, 3.6, 3.5, 3.0, 2.4][k] * thorn.rng.randf_range(0.94, 1.06)
		var way := Vector3(cos(a), sin(a), 0)
		var curl := Vector3(sin(a), -cos(a), 0)
		var pts := []
		for j in range(13):
			var t := j / 12.0
			var p := way * long * t + curl * long * (0.3 * t * t * t - 0.16 * sin(t * PI))
			p.z = 0.16 * sin(t * 6.0 + k * 2.1) * (1.0 if k % 2 else -1.0)
			pts.append(p)
		fingers.append(pts)
		thorn.plait(
			hand,
			pts,
			{
				"thick": 0.16,
				"tip": 0.04,
				"canes": 2,
				"twist": 1.6,
				"flare": 0.4,
				"hooks": 7.0,
				"light": light
			}
		)
	# What is woven between them.
	for row: Array in [[4, 0.0], [7, 0.1], [9, -0.08]]:
		var web := []
		for k in range(6):
			web.append(fingers[k][row[0] + (k % 2)] + Vector3(0, 0, 0.12 if k % 2 else -0.12))
		thorn.cane(hand, thorn.smooth(web, 4), 0.045, 0.03)
	# The north one stands further out, clear of the trunk that would hide it.
	var hinge := Vector3(s * (3.8 if s > 0 else 2.75), 0.95, -1.0)
	var shut := Basis(Vector3(-s, 0, 0), Vector3.UP, Vector3(0, 0, -s))
	var at := gate * Transform3D(shut * Basis(Vector3.BACK, deg_to_rad(turn)), hinge)
	var id := "Briar_way_leaf_%s" % ("north" if s > 0 else "south")
	var leaf: Node3D = thorn.save(holder, id, [[hand, thorn.wood_mat()]], at)
	_no_shade(leaf)
	leaf.set_meta("open_turn", turn)
	leaf.set_meta("shut_turn", 0.0)


func _gate_jamb(holder: Node, gate: Transform3D, s: int, g: Dictionary) -> void:
	## What is left of the keepers' yard gate: a jamb of dressed stone, the first stones
	## of its arch, and the stump of the yard wall running off under the thorn.
	var at := gate * Vector3(s * float(g["jamb"]), 0, 0)
	begin(at.x, -at.z)
	opens = true
	xf = Transform3D(gate.basis, _spot([at.x, -at.z]))
	var tall: float = g["north"] if s > 0 else g["south"]
	var y := -0.3
	var k := 0
	while y < tall:
		var high := rng.randf_range(0.36, 0.5)
		var foot := 0.14 if y < 0.35 else 0.0
		var split := 0.16 if k % 2 else -0.16
		var left := (tall - y) / high
		for e: int in [-1, 1]:
			if left < 1.0 and e == s:
				continue  # the top course has lost its outer stone
			var w := 0.55 - e * split + foot
			var c := Vector3(split + e * (w * 0.5 + 0.02), y + high * 0.5, 0)
			c += Vector3(0, 0, rng.randf_range(-0.07, 0.07))
			var turn := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.025, 0.025)), c)
			var size := Vector3(w, high - 0.05, 1.12 + foot * 2.0)
			box(turn, Vector3.ZERO, size, vary(BRIAR_STONE.lerp(MOSSED, 0.5 / (1.0 + y)), 0.3))
		y += high
		k += 1
	if s > 0:
		# The springers, still holding on over nothing.
		for j in range(3):
			var a := deg_to_rad(8.0 + 17.0 * j)
			var c := Vector3(-2.3 + cos(a) * 2.25, tall + 0.1 + sin(a) * 2.25, 0)
			var turn := Transform3D(Basis(Vector3.BACK, a + rng.randf_range(-0.03, 0.03)), c)
			box(turn, Vector3.ZERO, Vector3(0.66, 0.6, 0.9 - 0.08 * j), vary(BRIAR_STONE, 0.12))
	# The yard wall, broken down in steps.
	var x := 0.75
	while x < 3.3:
		var wide := rng.randf_range(0.5, 0.8)
		var high := lerpf(1.7, 0.35, x / 3.3) * rng.randf_range(0.85, 1.15)
		var low := ground(s * (x + wide * 0.5), 0) - 0.3
		var c := Vector3(s * (x + wide * 0.5), low + high * 0.5, 0)
		box(Transform3D(), c, Vector3(wide - 0.02, high, 0.7), vary(dim(WALL, 0.75), 0.14))
		x += wide
	var lift := Transform3D(Basis(), Vector3(0, 1.5, 0))
	var id := "ThornGate_jamb_%s" % ("north" if s > 0 else "south")
	var piece := finish(holder, id, slab(Vector3(1.1, 3.6, 1.1)), lift)
	_way_stone(piece)
	if s < 0:
		_no_shade(piece)  # its shade would lie right across the gate


func _way_stone(piece: Node3D) -> void:
	## The shared stone that opens before the hero, but only close round him.
	var m: ShaderMaterial = d._shader_mat("briar_stone_material", "town_stone_open")
	m.set_shader_parameter("open_radius", BRIAR_OPENS)
	var mesh := (piece.get_node("Mesh") as MeshInstance3D).mesh
	mesh.surface_set_material(0, b.save_res(m, "briar_stone_material"))
	b.save_res(mesh, "mesh_%s" % String(piece.name).to_lower())


# --- what pilgrims left --------------------------------------------------------------------


func _way_relics(holder: Node, relics: Array) -> void:
	for i in range(relics.size()):
		var q: Array = relics[i]
		begin(q[1], q[2], null, q[3])
		if q[0] != "lantern":
			xf.basis = xf.basis.scaled(Vector3.ONE * 1.4)  # or nobody would see it
		call("_relic_" + String(q[0]))
		_no_shade(finish(holder, "BriarRelic_%d_%s" % [i, q[0]]))


func _relic_shoe() -> void:
	## One small shoe on its side, its tongue out. The other is not here.
	var t := Transform3D(Basis(Vector3.RIGHT, 0.5), on_ground(0, 0, 0.1))
	KIT.prism(st, t, Vector3(-0.1, 0, 0), 0.1, 0.085, 0.15, 7, BRIAR_LEATHER, dim(CUT, 0.4))
	box(t, Vector3(0.1, 0.045, 0), Vector3(0.28, 0.09, 0.15), BRIAR_LEATHER)
	box(t, Vector3(0.05, -0.015, 0), Vector3(0.44, 0.03, 0.17), dim(BRIAR_LEATHER, 0.5))
	box(t, Vector3(0.02, 0.14, 0), Vector3(0.14, 0.02, 0.08), dim(BRIAR_LEATHER, 1.6))


func _relic_beads() -> void:
	## A string of paternoster beads, a cross at its end, spilled over a stone.
	KIT.rock(st, on_ground(0, 0, 0.05), Vector3(0.32, 0.13, 0.24), MOSSED, rng)
	for k in range(22):
		var a := TAU * k / 22.0
		var x := cos(a) * 0.3
		var z := sin(a) * 0.2 + 0.1
		var up := 0.19 * smoothstep(0.34, 0.1, Vector2(x, z).length()) + 0.05
		var r := 0.045 if k % 5 == 0 else 0.03
		KIT.rock(st, on_ground(x, z, up), Vector3.ONE * r, vary(BRIAR_BEAD, 0.15), rng)
	var t := Transform3D(Basis(Vector3.UP, 0.5), on_ground(0.42, 0.3, 0.04))
	box(t, Vector3.ZERO, Vector3(0.26, 0.035, 0.05), dim(BRIAR_BEAD, 1.3))
	box(t, Vector3(0.05, 0, 0), Vector3(0.05, 0.035, 0.17), dim(BRIAR_BEAD, 1.3))


func _relic_lantern() -> void:
	## Hung on a thorn of the second arch and still burning: who fills it? (PROPOSED for
	## Story: the chandler, as at the graves.)
	lantern(on_ground(0, 0, 3.0), "candle")


func _relic_staff() -> void:
	## A pilgrim's staff and scrip, let fall against the bank.
	var foot := on_ground(-0.6, 0.2, 0.06)
	var head := on_ground(0.7, -0.25, 0.14)
	KIT.beam(st, foot, head, 0.06, GREY_OAK)
	KIT.rock(st, head, Vector3(0.07, 0.07, 0.07), GREY_OAK, rng)
	KIT.rock(st, on_ground(0.35, 0.16, 0.14), Vector3(0.24, 0.16, 0.17), dim(SHROUD, 0.7), rng)
	KIT.beam(st, on_ground(0.5, 0.12, 0.26), head.lerp(foot, 0.3), 0.025, BRIAR_LEATHER)


func _way_cross(holder: Node, q: Array) -> void:
	## A wayside cross the last arch has grown round: it will not let it go.
	begin(q[0], q[1], null, q[2])
	opens = true
	xf.basis = xf.basis * Basis(Vector3.BACK, 0.16).scaled(Vector3.ONE * float(q[3]))
	xf.origin.y -= 0.25
	_p_high_cross()
	var at := xf.origin
	var shape := slab(Vector3(0.9, 3.0, 0.8))
	var lift := Transform3D(Basis(), Vector3(0, 1.5, 0))
	_way_stone(finish(holder, "BriarWay_cross", shape, lift))
	var wood: SurfaceTool = d.kit.begin()
	thorn.rng.seed = 9311
	for k in range(3):
		var pts := []
		for i in range(26):
			var t := i / 25.0
			var a := k * 2.2 + t * TAU * (1.3 + 0.25 * k) * (1.0 if k < 2 else -1.0)
			var r := lerpf(0.75, 0.34, smoothstep(0.0, 0.35, t)) + 0.3 * smoothstep(0.8, 1.0, t)
			var lean := Vector3(-0.16, 0, 0) * t * 2.0
			pts.append(lean + Vector3(cos(a) * r, -0.2 + 2.9 * t - 0.25 * k * t, sin(a) * r))
		thorn.plait(
			wood,
			pts,
			{"thick": 0.12 - 0.02 * k, "tip": 0.04, "canes": 2, "twist": 2.0, "hooks": 5.0}
		)
	thorn.save(holder, "Briar_way_cross", [[wood, thorn.wood_mat()]], Transform3D(Basis(), at))


func _way_petals(holder: Node, drifts: Array) -> void:
	## Blown along the verges, thick at the foot of the bank and thin toward the way.
	d.bower.rng.seed = 9401
	var dice: RandomNumberGenerator = d.bower.rng
	var heap: SurfaceTool = d.kit.begin()
	for q: Array in drifts:
		for k in range(int(q[4])):
			var p := Vector2(q[0], q[1]).lerp(Vector2(q[2], q[3]), pow(dice.randf(), 0.7))
			p += Vector2(dice.randfn(0.0, 0.3), dice.randfn(0.0, 0.3))
			d.bower._fallen(heap, p, _home)
	var id := "Petals_briar_way"
	var made := [[heap, d.bower._fallen_mat()]]
	_no_shade(thorn.save(holder, id, made, Transform3D(Basis(), _home)))
