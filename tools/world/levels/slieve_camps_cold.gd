extends RefCounted
## What the cold killed on Slieve Morne: the summit's frozen stone and the pack pony by the
## road (World & Levels tool, not shipped), used by slieve_camps.gd, which also borrows the
## shapes at the end of this file. Original work.
##
## Every landmark here is built square to the camera: local +x is the right of the picture
## (the way the wind blows, north-east), +z comes toward the lens, +y is up.
##
## References: act2 slieve-morne-the-cold-beacon packs 01 and 02; rime flags on summit
## cairns, which grow in one direction; icefalls with their hanging curtains; Connemara
## and Kerry bog ponies with a straw mat, pack saddle and creels.

const KIT := preload("res://tools/world/levels/mine_kit.gd")

const STONE := Color(0.5, 0.5, 0.56)
const STONE_DARK := Color(0.33, 0.34, 0.39)
const ICE := Color(0.13, 0.33, 0.6)
const ICE_PALE := Color(0.5, 0.75, 0.98)
const RIME := Color(0.56, 0.74, 0.93)
const COAT := Color(0.21, 0.12, 0.07)
const COAT_LIT := Color(0.4, 0.25, 0.14)
const MEAL := Color(0.5, 0.42, 0.32)
const MANE := Color(0.055, 0.042, 0.038)
const HOOF := Color(0.05, 0.045, 0.04)
const CROW := Color(0.02, 0.021, 0.028)
const STRAW := Color(0.5, 0.4, 0.21)
## How far down the wind the big ice may reach from the middle of the stone.
const REACH := 1.12

var b: Object  ## the zone builder (build_zone.gd)
var d: RefCounted  ## the dresser (dress_slieve.gd)
var rng := RandomNumberGenerator.new()
var facets: RefCounted  ## mine_kit.gd, for its flat faces with crystal edges


func _init(builder: Object, dresser: RefCounted) -> void:
	b = builder
	d = dresser
	facets = KIT.new(builder)


# --- the frozen stone ---------------------------------------------------------


func frost_stone(holder: Node, id: String, x: float, y: float) -> void:
	## A menhir the ice has burst from inside. The ice pours out of the cleft and streams
	## away down the wind; rime rays lie flat on the ground all round it.
	rng.seed = hash(id)
	d.sk.rng.seed = hash(id)
	var at: Transform3D = d.call("_xf", x, y, 45.0)
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		b.call("_finish", _split_menhir(), d.call("_stone"), "mesh_%s" % id),
		at,
		b.call("_cyl", 0.5, 3.0),
		Transform3D(Basis(), Vector3(0, 1.5, 0))
	)
	var ice := tool()
	_burst(ice)
	_curtain(ice)
	_veins(ice)
	_foot_spikes(ice)
	part(node, ice, _ice_mat(), "%s_ice" % id, "Ice")
	var lost := tool()
	_frozen_arms(lost)
	part(node, lost, d.call("_wood"), "%s_arms" % id, "Arms")
	var rime := tool()
	patch(rime, at, Vector2(0.35, 0.05), Vector2(1.7, 1.25), RIME * 0.5, 0.03)
	_rays(rime, at)
	part(node, rime, _rime_mat(), "%s_rime" % id, "Rime", false)
	_wave(holder, id, x, y)


func _split_menhir() -> SurfaceTool:
	var st := tool()
	var halves := [
		[Vector3(-0.47, 1.65, 0.0), Vector3(0.84, 4.5, 0.86), 0.12, 3],
		[Vector3(0.5, 1.15, -0.06), Vector3(0.7, 3.1, 0.8), -0.24, 3],
		[Vector3(0.12, 0.2, -0.3), Vector3(0.8, 0.9, 0.6), 0.3, 2],
		[Vector3(-0.66, 0.1, 0.42), Vector3(0.55, 0.4, 0.42), 0.5, 2],
	]
	for h: Array in halves:
		var lean := Basis(Vector3.BACK, h[2]) * Basis(Vector3.UP, rng.randf_range(0.1, 0.35))
		d.sk.call(
			"stone",
			st,
			Transform3D(lean, h[0]),
			h[1],
			STONE.lerp(STONE_DARK, rng.randf() * 0.5),
			{"block": true, "level": h[3], "cuts": 6, "edge": 42.0, "rough": 0.07, "snow": 0.62}
		)
	# Rime crusted on the weather edge and over the broken top: it draws the outline.
	for k in range(15):
		var t := k / 14.0
		var edge := Vector3(lerpf(-0.74, -1.02, t), lerpf(0.9, 3.5, t), 0.05)
		if k > 10:
			edge = Vector3(lerpf(-1.0, -0.55, (k - 11) / 3.0), 3.74 - 0.05 * (k - 11), 0.05)
		var size := Vector3(0.14, rng.randf_range(0.2, 0.42), rng.randf_range(0.3, 0.44))
		if k > 10:
			size = Vector3(0.28, 0.13, 0.4)
		var tilt := Basis(Vector3.BACK, rng.randf_range(0.0, 0.25))
		var tone := Color(0.6, 0.73, 0.89) * rng.randf_range(0.92, 1.08)
		d.sk.call("stone", st, Transform3D(tilt, edge), size, tone, {"level": 1, "edge": 14.0})
	return st


func _burst(st: SurfaceTool) -> void:
	## The big blades. The steep ones stand out of the top; the lower they start, the
	## flatter the wind has laid them, and none reaches out over the floor.
	var fan := [
		[0.0, 1.5, 3.5, 7.0, 0.2],
		[0.14, 1.7, 2.9, 15.0, 0.22],
		[0.2, 1.6, 2.5, 24.0, 0.22],
		[-0.08, 1.9, 2.2, -5.0, 0.13],
		[0.3, 1.7, 1.75, 35.0, 0.2],
		[0.4, 1.6, 1.25, 50.0, 0.18],
		[0.42, 1.2, 1.1, 60.0, 0.17],
		[0.45, 0.75, 1.0, 66.0, 0.16],
		[0.02, 0.1, 3.0, 3.0, 0.24],
		[0.12, 0.0, 2.3, 9.0, 0.2],
	]
	for f: Array in fan:
		var lean := deg_to_rad(float(f[3]))
		var way := Vector3(sin(lean), cos(lean), rng.randf_range(0.02, 0.16))
		var root := Vector3(f[0], f[1], rng.randf_range(0.02, 0.2))
		blade(st, root, way, _kept_in(root, way, f[2]), f[4], Vector3(0.22, -0.04, 0.0), 1.0)
		for k in range(2):
			var side := way + Vector3(rng.randf_range(-0.05, 0.3), 0.0, rng.randf_range(-0.2, 0.3))
			var from := root + way * float(f[2]) * rng.randf_range(0.05, 0.35)
			var long := float(f[2]) * rng.randf_range(0.3, 0.5)
			long = _kept_in(from, side, long)
			blade(st, from, side, long, float(f[4]) * 0.5, Vector3(0.1, 0, 0), 0.5)


func _kept_in(root: Vector3, way: Vector3, long: float) -> float:
	## As long as it can be without its tip hanging out over the floor.
	var out := way.normalized().x
	return long if out < 0.05 else minf(long, maxf((REACH - root.x) / out, 0.1))


func _curtain(st: SurfaceTool) -> void:
	## Meltwater that froze as it ran: a curtain down the face to the ground, and icicles
	## under the lee blades, their tips blown away from the stone.
	for k in range(24):
		var u := k / 23.0
		var x := lerpf(-0.42, 0.85, u) + rng.randf_range(-0.03, 0.03)
		var high := rng.randf_range(0.7, 1.9) * (1.15 - 0.6 * absf(u - 0.4))
		var root := Vector3(x, high, 0.42 + 0.06 * sin(u * 9.0))
		var long := high * rng.randf_range(0.8, 1.12)
		var way := Vector3(0.05 + 0.12 * u, -1.0, 0.07)
		blade(st, root, way, long, rng.randf_range(0.07, 0.14), Vector3(0.1, 0.0, 0.03), 0.35)
	for k in range(13):
		var u := k / 12.0
		var root := Vector3(lerpf(0.5, 1.0, u), lerpf(1.15, 2.3, rng.randf()) + 0.25 * u, 0.12)
		var long := rng.randf_range(0.3, 0.75)
		blade(st, root, Vector3(0.16, -1, 0.05), long, 0.055, Vector3(0.14, 0, 0), 0.2)


func _veins(st: SurfaceTool) -> void:
	## Ice in the cracks of the standing half, where it will split next, and rime grown on
	## its weather edge.
	var crack := [
		Vector3(-0.3, 2.9, 0.4),
		Vector3(-0.52, 2.45, 0.42),
		Vector3(-0.38, 2.0, 0.43),
		Vector3(-0.6, 1.5, 0.43),
		Vector3(-0.45, 1.1, 0.44)
	]
	for i in range(crack.size() - 1):
		var way: Vector3 = crack[i + 1] - crack[i]
		blade(st, crack[i], way, way.length() * 1.25, 0.05, Vector3.ZERO, 0.8)
		var fork := way.rotated(Vector3.BACK, rng.randf_range(-1.3, -0.7))
		blade(st, crack[i], fork, rng.randf_range(0.25, 0.5), 0.035, Vector3.ZERO, 0.5)
	for k in range(14):
		var t := rng.randf()
		var root := Vector3(lerpf(-0.62, -0.95, t), lerpf(0.5, 3.5, t), rng.randf_range(0.1, 0.35))
		var way := Vector3(0.9, rng.randf_range(-0.1, 0.5), 0.25)
		blade(st, root, way, rng.randf_range(0.15, 0.34), 0.05, Vector3.ZERO, 0.1)


func _foot_spikes(st: SurfaceTool) -> void:
	for k in range(26):
		var a := TAU * k / 26.0 + rng.randf_range(-0.1, 0.1)
		var out := Vector3(cos(a), 0, sin(a))
		var lee := 0.5 + 0.5 * cos(a)
		var root := out * rng.randf_range(0.42, 0.62) + Vector3(0, -0.08, 0)
		var long := rng.randf_range(0.3, 0.55) + 0.35 * lee
		var way := out * rng.randf_range(0.45, 0.9) + Vector3(0.25, rng.randf_range(0.5, 0.95), 0)
		blade(st, root, way, long, rng.randf_range(0.07, 0.12), Vector3(0.06, -0.03, 0), 0.3)


func _frozen_arms(st: SurfaceTool) -> void:
	## Two who came to the stone before the hero: a gallowglass's sparth and a kern's
	## spear, held where the ice closed on them (PROPOSED for Story).
	sparth(st, Transform3D(Basis(Vector3.BACK, -0.24), Vector3(0.62, 0.15, 0.62)), -1.0)
	var shaft := Transform3D(Basis(Vector3.BACK, 0.36), Vector3(0.42, -0.05, 0.62))
	spear(st, shaft, 2.3)


func _rays(st: SurfaceTool, at: Transform3D) -> void:
	## Rime the gusts have driven along the ground: thin flat slivers in tongues that
	## start out from the stone and bend away down the wind, longest to the lee.
	for k in range(17):
		var a := TAU * k / 17.0 + rng.randf_range(-0.16, 0.16)
		var lee := 0.5 + 0.5 * cos(a)
		var reach := rng.randf_range(0.5, 1.3) + lee * lee * rng.randf_range(1.0, 3.7)
		for j in range(9):
			var turn := a + rng.randfn() * (0.09 - 0.02 * lee)
			var way := Vector3(cos(turn), 0, sin(turn))
			var start := rng.randf()
			var from := way * (0.7 + start * reach * 0.75)
			var long := reach * rng.randf_range(0.22, 0.5) * (1.15 - 0.5 * start)
			var tone := RIME.lerp(Color(0.84, 0.93, 1.0), rng.randf()) * rng.randf_range(0.6, 1.0)
			_ray(st, at, [from, way, long, rng.randf_range(0.025, 0.075)], tone)


func _ray(st: SurfaceTool, at: Transform3D, r: Array, tone: Color) -> void:
	var way: Vector3 = r[1]
	var across := Vector3(-way.z, 0, way.x)
	var long: float = r[2]
	var rows := []
	for i in range(4):
		var t := i / 3.0
		var mid: Vector3 = r[0] + way * long * t + Vector3(0.3 * long * t * t, 0, 0)
		var w := float(r[3]) * minf(1.0, 0.35 + 3.0 * t) * pow(1.0 - t, 0.8)
		rows.append(
			[
				on_ground(at, mid - across * w, 0.015),
				on_ground(at, mid, 0.05 + 0.25 * w),
				on_ground(at, mid + across * w, 0.015)
			]
		)
	st.set_smooth_group(-1)
	for i in range(3):
		for k in range(2):
			st.set_color(tone * (1.0 if k == 0 else 0.72))
			quad_up(st, rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k])


func _wave(holder: Node, id: String, x: float, y: float) -> void:
	## The ice the wind has dragged out of the stone: one thick root that runs low over the
	## ground to the bank and there, off the floor, throws up a fan of blades in three
	## sizes, the biggest in the middle and the small ones at its foot.
	var at: Transform3D = d.call("_xf", x, y, 45.0)
	var ice := tool()
	# [right, toward the camera, half width, height]; on the floor it stays under a step.
	var line := [
		[0.3, -0.1, 0.72, 0.27],
		[1.3, -0.5, 0.66, 0.26],
		[2.3, -1.3, 0.55, 0.25],
		[3.0, -2.4, 0.5, 0.24],
		[3.45, -3.35, 0.5, 0.26],
		[3.9, -3.85, 0.42, 0.4],
		[4.5, -3.75, 0.05, 0.05]
	]
	_ice_root(ice, at, line)
	for q: Array in [
		[3.75, -3.95, 2.9, 0.16],
		[4.0, -3.85, 1.9, 0.46],
		[3.5, -3.8, 1.8, -0.16],
		[4.2, -3.75, 1.8, 0.78],
		[4.35, -3.6, 1.0, 1.0],
		[3.85, -3.6, 0.95, 0.42],
		[3.35, -3.6, 0.85, -0.05]
	]:
		var root := on_ground(at, Vector3(q[0], 0, q[1]), -0.15)
		var way := Vector3(sin(q[3]), cos(q[3]), 0.05)
		var long: float = q[2]
		blade(ice, root, way, long, 0.1 + long * 0.1, Vector3(0.12 * long, 0, 0), 0.6)
	var mesh: Mesh = b.call("_finish", ice, _ice_mat(), "mesh_%s_wave" % id)
	b.call("_prop_body", holder, "LM_%s_wave" % id, mesh, at)


func _ice_root(st: SurfaceTool, at: Transform3D, line: Array) -> void:
	## A ridge of ice with five broken faces over the ground, its rim sunk in it.
	var section := [[-1.0, -0.06], [-0.62, 0.6], [-0.08, 1.0], [0.5, 0.66], [1.0, -0.06]]
	var rows := []
	var mids := []
	for i in range(line.size() * 2 - 1):
		var a: Array = line[i / 2]
		var c: Array = line[mini((i + 1) / 2, line.size() - 1)]
		var mid := Vector3(a[0] + c[0], 0, a[1] + c[1]) * 0.5
		var ahead: Array = line[mini(i / 2 + 1, line.size() - 1)]
		var back: Array = line[maxi(mini(i / 2 + 1, line.size() - 1) - 1, 0)]
		var way := Vector3(ahead[0] - back[0], 0, ahead[1] - back[1]).normalized()
		var across := Vector3(-way.z, 0, way.x)
		var wide := (float(a[2]) + float(c[2])) * 0.5 * rng.randf_range(0.82, 1.1)
		var high := (float(a[3]) + float(c[3])) * 0.5
		var row := []
		for q: Array in section:
			var p := mid + across * wide * float(q[0]) * rng.randf_range(0.88, 1.1)
			p += way * rng.randf_range(-0.16, 0.16)
			var lift := -0.06 if float(q[1]) < 0.0 else high * float(q[1])
			row.append(on_ground(at, p, lift * rng.randf_range(0.82, 1.0)))
		rows.append(row)
		mids.append(on_ground(at, mid, -0.4))
	for i in range(rows.size() - 1):
		for k in range(4):
			var tone := ICE.lerp(ICE_PALE, [0.25, 0.75, 0.5, 0.15][k] as float)
			tone *= rng.randf_range(0.8, 1.15)
			tone.a = 0.5
			facets.call(
				"face",
				st,
				[rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]],
				tone,
				(mids[i] + mids[i + 1]) * 0.5,
				[
					Vector2(0, i * 0.5),
					Vector2(1, i * 0.5),
					Vector2(1, i * 0.5 + 0.5),
					Vector2(0, i * 0.5 + 0.5)
				]
			)


func blade(
	st: SurfaceTool, root: Vector3, axis: Vector3, long: float, r: float, bow: Vector3, glow: float
) -> void:
	## One blade of ice: five flat sides, a keel toward the camera, drawn out to a point and
	## bent by `bow` metres at the tip. `glow` 0..1 is the light held in its root.
	var up := axis.normalized()
	var s := up.cross(Vector3.BACK).normalized()
	var t := s.cross(up).normalized()
	var ring := []
	for k in range(5):
		var a := TAU * (k + 0.25 + rng.randf_range(-0.12, 0.12)) / 5.0
		ring.append((s * cos(a) + t * sin(a) * 0.72) * r * rng.randf_range(0.82, 1.15))
	var cuts := [[0.0, 0.85], [0.3, 1.0], [0.68, 0.66], [1.0, 0.02]]
	var tone := ICE.lerp(ICE_PALE, rng.randf() * 0.35)
	for i in range(3):
		var lo: float = cuts[i][0]
		var hi: float = cuts[i + 1][0]
		var c0 := root + up * long * lo + bow * lo * lo
		var c1 := root + up * long * hi + bow * hi * hi
		for k in range(5):
			var p: Vector3 = ring[k]
			var q: Vector3 = ring[(k + 1) % 5]
			var side := tone.lerp(ICE_PALE, 0.5 * lo + [0.0, 0.5, 0.12, 0.0, 0.35][k] as float)
			side *= [0.7, 1.35, 0.9, 0.75, 1.2][k] as float
			side.a = glow * (1.0 - lo)
			var w0: float = cuts[i][1]
			var w1: float = cuts[i + 1][1]
			facets.call(
				"face",
				st,
				[c0 + p * w0, c0 + q * w0, c1 + q * w1, c1 + p * w1],
				side,
				(c0 + c1) * 0.5,
				[
					Vector2(0, lo * long),
					Vector2(1, lo * long),
					Vector2(1, hi * long),
					Vector2(0, hi * long)
				]
			)


func _ice_mat() -> Material:
	if not b.mats.has("slieve_ice"):
		var m := ShaderMaterial.new()
		m.resource_name = "slieve_ice"
		m.shader = load("res://assets/shaders/world/dead_crystal.gdshader") as Shader
		m.set_shader_parameter("veil_color", Color(0.66, 0.84, 1.0))
		m.set_shader_parameter("edge_color", Color(0.9, 0.97, 1.0))
		m.set_shader_parameter("ember_color", Color(0.2, 0.52, 1.0))
		m.set_shader_parameter("ember_energy", 0.9)
		b.mats["slieve_ice"] = m
	return b.mats["slieve_ice"]


func _rime_mat() -> Material:
	return b.mat("slieve_rime", Color.WHITE, 0.55, Color(0.2, 0.45, 0.85), 0.12)


# --- the dead pony ------------------------------------------------------------


func dead_pony(holder: Node, id: String, x: float, y: float) -> void:
	## A shaggy pack pony down on its side in a drift, its belly to the camera: barrel, neck
	## thrown back, long head, the upper legs folded against it. Its saddle has
	## slipped and its creels are flung, snow banked against its back. The crows
	## have found it; the wolves have not fed yet.
	rng.seed = hash(id)
	d.sk.rng.seed = hash(id)
	var at: Transform3D = d.call("_xf", x, y, 62.0)
	var st := tool()
	_pony_body(st)
	_pony_legs(st)
	_pony_hair(st)
	_pony_tack(st)
	for c: Array in [[Vector3(0.5, 0.63, 0.0), 0.2, 0.3], [Vector3(-0.22, 0.02, 1.15), 0.3, 0.0]]:
		crow(st, Transform3D(Basis(Vector3.UP, c[1]).scaled(Vector3.ONE * 1.25), c[0]), c[2])
	creel(
		st,
		Transform3D(Basis(Vector3.UP, -0.4) * Basis(Vector3.BACK, -1.4), Vector3(0.6, 0.34, -0.72)),
		0
	)
	creel(st, Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.3, 0.0, -1.05)), 4)
	_spilled_turf(st, at)
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		"LM_%s" % id,
		b.call("_finish", st, d.call("_wood"), "mesh_%s" % id),
		at,
		b.call("_cyl", 1.0, 0.8),
		Transform3D(Basis(), Vector3(0, 0.4, 0))
	)
	var drift := tool()
	patch(drift, at, Vector2(-0.15, -0.66), Vector2(2.1, 0.85), d.SNOW * 0.5, 0.27, 0.15)
	var snow: StandardMaterial3D = b.mat("slieve_drift", Color.WHITE, 0.95)
	snow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	part(node, drift, snow, "%s_drift" % id, "Drift", false)


func _hide(p: Vector3, n: Vector3) -> Color:
	## Winter coat: brown, mealy under the belly, snow lodged along the back and the rump.
	var fur: float = b.noise2.get_noise_3dv(p * Vector3(9.0, 30.0, 30.0)) * 0.5 + 0.5
	var c := COAT.lerp(COAT_LIT, fur * 0.6 + 0.4 * smoothstep(0.1, 0.9, n.y))
	c = c.lerp(MEAL, 0.5 * smoothstep(0.35, 0.95, n.z) * smoothstep(0.5, 0.15, p.y))
	var lie: float = n.y * 0.7 - 0.95 * n.z + 1.1 * float(b.noise2.get_noise_3dv(p * 9.0))
	lie -= 0.35 * smoothstep(-0.4, -0.9, p.x)
	lie -= smoothstep(0.1, 0.3, p.z)  # none on the legs, or he reads as a piebald
	return c.lerp(d.SNOW, smoothstep(0.74, 0.8, lie))


func _pony_body(st: SurfaceTool) -> void:
	# Rump, loins, ribs, chest. Radii are [across the picture's depth, upward].
	loft(
		st,
		[
			Vector3(0.86, 0.25, -0.1),
			Vector3(0.74, 0.28, -0.08),
			Vector3(0.5, 0.31, -0.03),
			Vector3(0.15, 0.32, 0.03),
			Vector3(-0.2, 0.32, 0.02),
			Vector3(-0.48, 0.28, -0.04),
			Vector3(-0.64, 0.24, -0.1)
		],
		[
			[0.1, 0.1],
			[0.27, 0.24],
			[0.35, 0.3],
			[0.38, 0.33],
			[0.36, 0.32],
			[0.3, 0.26],
			[0.16, 0.16]
		],
		_hide,
		18,
		3
	)
	# The neck thrown back, the head stretched along the ground.
	loft(
		st,
		[
			Vector3(-0.38, 0.27, -0.08),
			Vector3(-0.72, 0.25, -0.32),
			Vector3(-1.02, 0.2, -0.54),
			Vector3(-1.24, 0.17, -0.62)
		],
		[[0.34, 0.27], [0.27, 0.22], [0.205, 0.17], [0.14, 0.13]],
		_hide,
		12,
		3
	)
	loft(
		st,
		[
			Vector3(-1.05, 0.18, -0.7),
			Vector3(-1.2, 0.18, -0.6),
			Vector3(-1.45, 0.11, -0.58),
			Vector3(-1.65, 0.1, -0.58),
			Vector3(-1.78, 0.1, -0.58),
			Vector3(-1.83, 0.09, -0.58)
		],
		[[0.09, 0.1], [0.23, 0.17], [0.19, 0.12], [0.125, 0.1], [0.13, 0.1], [0.03, 0.03]],
		func(p: Vector3, n: Vector3) -> Color:
			return _hide(p, n).lerp(MEAL, smoothstep(-1.56, -1.74, p.x) * 0.85),
		12,
		3
	)
	for ear: Vector3 in [Vector3(-1.1, 0.44, -1.0), Vector3(-0.94, 0.32, -0.98)]:
		tuft(st, Vector3(-1.14, 0.28, -0.74), ear, 0.13, COAT * 0.7)
	# The eye and the nostril, or a head this far off is only a wedge.
	for q: Vector3 in [Vector3(-1.26, 0.27, -0.52), Vector3(-1.75, 0.19, -0.54)]:
		b.call("_blob", st, q, Vector3(0.036, 0.024, 0.036), HOOF, 0.0, 0)


func _pony_legs(st: SurfaceTool) -> void:
	# The upper two folded up against the body, the under two lying out.
	for l: Array in [
		[Vector3(-0.42, 0.36, 0.08), Vector3(-0.66, 0.35, 0.4), Vector3(-0.3, 0.3, 0.44)],
		[Vector3(-0.34, 0.14, 0.12), Vector3(-0.5, 0.09, 0.6), Vector3(-0.72, 0.07, 1.04)],
		[Vector3(0.62, 0.36, 0.06), Vector3(0.38, 0.38, 0.4), Vector3(0.72, 0.3, 0.46)],
		[Vector3(0.56, 0.14, 0.12), Vector3(0.44, 0.09, 0.64), Vector3(0.24, 0.07, 1.1)]
	]:
		var hip: Vector3 = l[0]
		var knee: Vector3 = l[1]
		var hoof: Vector3 = l[2]
		loft(
			st,
			[hip, hip.lerp(knee, 0.5), knee, knee.lerp(hoof, 0.5), knee.lerp(hoof, 0.86), hoof],
			[
				[0.17, 0.14],
				[0.115, 0.1],
				[0.072, 0.066],
				[0.046, 0.046],
				[0.066, 0.06],
				[0.055, 0.055]
			],
			func(p: Vector3, n: Vector3) -> Color:
				return _hide(p, n).lerp(MANE, smoothstep(0.45, 0.8, p.z) * 0.6),
			8,
			2
		)
		var way := (hoof - knee).normalized()
		var toe := hoof + way * 0.13
		var hoof_tone := func(_p: Vector3, _n: Vector3) -> Color: return HOOF
		var sizes := [[0.06, 0.06], [0.1, 0.09], [0.09, 0.08], [0.0, 0.0]]
		loft(st, [hoof, toe, toe + way * 0.01, toe + way * 0.012], sizes, hoof_tone, 8, 1)
		for k in range(9):
			var a := TAU * k / 9.0
			var lock := hoof - way * 0.12 + Vector3(cos(a), sin(a), 0) * 0.05
			tuft(st, lock, lock + way * 0.14 + Vector3(cos(a), sin(a), 0) * 0.05, 0.06, MEAL)


func _pony_hair(st: SurfaceTool) -> void:
	## Hair breaks every outline: a fringe under the belly, mane, forelock, tail, feather.
	for k in range(60):
		var x := rng.randf_range(-0.5, 0.72)
		var root := Vector3(x, rng.randf_range(0.1, 0.32), 0.33 + rng.randf_range(-0.05, 0.03))
		var tip := root + Vector3(rng.randf_range(0.0, 0.1), -0.06, rng.randf_range(0.06, 0.15))
		tuft(st, root, tip, 0.05, COAT.lerp(MEAL, rng.randf() * 0.6))
	for k in range(190):
		# Locks lying along the barrel and the quarters.
		var a := rng.randf_range(0.15, 2.4)
		var x := rng.randf_range(-0.5, 0.78)
		var out := Vector3(0, sin(a) * 0.325, cos(a) * 0.37) * (1.0 - 0.3 * pow(absf(x), 3.0))
		var root := Vector3(x, 0.31, 0.01) + out
		var tip := root + Vector3(rng.randf_range(0.08, 0.17), 0.0, 0.05) + out * 0.03
		if _hide(root, out.normalized()).b < 0.3:
			tuft(st, root, tip, 0.05, COAT.lerp(COAT_LIT, rng.randf() * 1.5))
	for k in range(95):
		var t := rng.randf()
		var crest := Vector3(-0.42, 0.52, -0.2).lerp(Vector3(-1.2, 0.37, -0.64), t)
		# Blown back over the neck by the wind.
		var fall := Vector3(rng.randf_range(0.04, 0.3), rng.randf_range(-0.16, 0.02), 0.0)
		fall.z = rng.randf_range(-0.42, 0.16)
		tuft(st, crest, crest + fall, 0.11, MANE.lerp(COAT, rng.randf() * 0.45))
	for k in range(34):
		var root := Vector3(0.88, 0.27, -0.12)
		var t := rng.randf_range(-1.0, 1.0)
		var long := rng.randf_range(0.35, 0.62)
		var tip := root + Vector3(long * (0.45 + 0.3 * t), -0.24, long * (0.85 - 0.2 * t))
		tuft(st, root, tip, 0.075, MANE.lerp(COAT_LIT, rng.randf() * 0.6))


func _pony_tack(st: SurfaceTool) -> void:
	## A plaited straw mat and girth still on the barrel, the saddle's two wooden crosses
	## slipped off behind the back.
	var band := func(p: Vector3, _n: Vector3) -> Color:
		var plait := (
			0.72 if int(floor(p.x * 22.0) + floor(atan2(p.y - 0.3, p.z) * 9.0)) % 2 else 1.0
		)
		return STRAW * plait
	loft(
		st,
		[
			Vector3(0.28, 0.32, 0.0),
			Vector3(0.24, 0.32, 0.0),
			Vector3(-0.14, 0.32, 0.0),
			Vector3(-0.18, 0.32, 0.0)
		],
		[[0.3, 0.26], [0.395, 0.35], [0.385, 0.345], [0.3, 0.26]],
		band,
		22,
		2,
		Vector2(0.07, 0.5)
	)
	var girth := func(_p: Vector3, _n: Vector3) -> Color: return STRAW * 0.45
	loft(
		st,
		[Vector3(0.08, 0.32, 0.03), Vector3(0.02, 0.32, 0.03)],
		[[0.405, 0.355], [0.405, 0.355]],
		girth,
		20,
		1
	)
	for x in [-0.45, -0.05]:
		for s in [-1.0, 1.0]:
			var a := Vector3(x, 0.1 if s > 0 else 0.62, -0.42)
			var c := Vector3(x + 0.05, 0.72 if s > 0 else 0.16, -0.82)
			b.call("_tube", st, [a, c], [0.045, 0.04], d.ASH_WOOD * 1.5, d.ASH_WOOD * 1.5, 5)
	for h in [0.3, 0.5]:
		var a := Vector3(-0.6, h, -0.62)
		b.call("_tube", st, [a, a + Vector3(0.75, 0, 0)], [0.03, 0.03], d.ASH_WOOD, d.DARK_WOOD, 5)


func _spilled_turf(st: SurfaceTool, at: Transform3D) -> void:
	for k in range(22):
		var t := rng.randf()
		var p := Vector3(1.5 + 1.5 * t, 0, -0.95 + rng.randfn() * (0.12 + 0.3 * t) + 0.5 * t)
		sod(st, on_ground(at, p, 0.07), rng.randf() * TAU, 0.12)


# --- shapes both files use ----------------------------------------------------


func tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func part(
	node: Node, st: SurfaceTool, m: Material, mesh_name: String, name: String, shadow := true
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = b.call("_finish", st, m, "mesh_%s" % mesh_name)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.call("add", node, mi, name)


func on_ground(at: Transform3D, p: Vector3, lift: float) -> Vector3:
	## `p`, in the landmark's own axes, dropped to `lift` metres over the real ground.
	var w := at * p
	w.y = float(b.h_at(w.x, -w.z)) + lift
	return at.affine_inverse() * w


func quad_up(st: SurfaceTool, a: Vector3, c: Vector3, e: Vector3, g: Vector3) -> void:
	## Four corners in a ring, turned to face the sky.
	var ids := [a, c, e, a, e, g]
	if (e - a).cross(c - a).y < 0.0:
		ids = [a, e, c, a, g, e]
	for v: Vector3 in ids:
		st.add_vertex(v)


func patch(
	st: SurfaceTool,
	at: Transform3D,
	mid: Vector2,
	size: Vector2,
	tone: Color,
	thick: float,
	lobes := 1.0
) -> void:
	## Lying snow or rime with a ragged lobed edge, thinned to nothing at the rim. With a
	## small `lobes` it is a smooth drift that fades out, on a material that blends.
	var seat := Vector3(mid.x, 0, mid.y)
	var around := 72
	var rows := []
	for i in range(5):
		var t: float = [0.0, 0.4, 0.75, 0.93, 1.0][i]
		var row := []
		for k in range(around):
			var a := TAU * k / around
			var out := Vector3(cos(a), 0, sin(a))
			var q := at.origin + out * 2.0
			var ragged: float = 0.95 + _lobes(q) * lobes
			var p := seat + out * Vector3(size.x, 0, size.y) * t * ragged
			row.append(on_ground(at, p, thick * (1.0 - t * t) + lerpf(0.03, -0.015, t)))
		rows.append(row)
	st.set_smooth_group(0)
	for i in range(4):
		for k in range(around):
			var k2 := (k + 1) % around
			var c := tone * (0.97 + 0.03 * sin(k * 1.7))
			if lobes >= 1.0:
				st.set_color(c)
				quad_up(st, rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k])
				continue
			var near := Color(c, [1.0, 1.0, 0.6, 0.15, 0.0][i])
			var far := Color(c, [1.0, 1.0, 0.6, 0.15, 0.0][i + 1])
			for q: Array in [
				[0, k, near], [1, k2, far], [0, k2, near], [0, k, near], [1, k, far], [1, k2, far]
			]:
				st.set_color(q[2])
				st.add_vertex(rows[i + int(q[0])][q[1]])


func _lobes(q: Vector3) -> float:
	## Slow swells for the outline and a little fray on them.
	var slow: float = b.noise2.get_noise_2d(q.x * 2.4 + 40.0, q.z * 2.4)
	var fray: float = b.noise2.get_noise_2d(q.x * 11.0, q.z * 11.0)
	return 0.75 * slow + 0.1 * fray


func loft(
	st: SurfaceTool,
	spine: Array,
	girths: Array,
	tone: Callable,
	sides := 10,
	fine := 1,
	arc := Vector2(0.0, 1.0)
) -> void:
	## A smooth skin round a spine, each station an oval of [across, upward] half sizes.
	## `fine` is how many rings lie between two stations, `arc` the part of the way round
	## that is drawn (0 to 1, from the side nearest the camera over the top).
	## `tone` gives the colour at (point, way out).
	var rings := []
	var steps := (spine.size() - 1) * fine
	for i in range(steps + 1):
		var at := i / float(fine)
		var j := mini(int(at), spine.size() - 2)
		var t := smoothstep(0.0, 1.0, at - j) if fine > 1 else at - j
		var mid: Vector3 = (spine[j] as Vector3).lerp(spine[j + 1], at - j)
		var fwd: Vector3 = ((spine[j + 1] as Vector3) - spine[j]).normalized()
		var side := fwd.cross(Vector3.UP).normalized()
		if absf(fwd.y) > 0.97:
			side = Vector3.BACK
		if side.z < 0.0 or (absf(side.z) < 0.2 and side.x > 0.0):
			side = -side
		var up := side.cross(fwd).normalized()
		if up.y < 0.0:
			up = -up
		var w: float = lerpf(girths[j][0], girths[j + 1][0], t)
		var h: float = lerpf(girths[j][1], girths[j + 1][1], t)
		var ring := []
		for k in range(sides + 1):
			var a := TAU * lerpf(arc.x, arc.y, float(k) / sides)
			var out := side * cos(a) + up * sin(a)
			ring.append([mid + side * cos(a) * w + up * sin(a) * h, out])
		rings.append(ring)
	st.set_smooth_group(0)
	for i in range(steps):
		for k in range(sides):
			var a: Array = rings[i][k]
			var c: Array = rings[i][k + 1]
			var e: Array = rings[i + 1][k + 1]
			var g: Array = rings[i + 1][k]
			var flat: Vector3 = (c[0] - a[0]).cross(e[0] - a[0])
			var turn: bool = flat.dot(a[1]) > 0.0
			for v: Array in [a, e, c, a, g, e] if turn else [a, c, e, a, e, g]:
				st.set_color(tone.call(v[0], v[1]))
				st.add_vertex(v[0])


func tuft(st: SurfaceTool, root: Vector3, tip: Vector3, wide: float, tone: Color) -> void:
	## A lock of hair or a wisp of straw.
	var side := (tip - root).cross(Vector3(1, 1, 1)).normalized() * wide * 0.5
	st.set_smooth_group(-1)
	st.set_color(tone)
	for v: Vector3 in [root - side, root + side, tip]:
		st.add_vertex(v)


func sod(st: SurfaceTool, p: Vector3, yaw: float, snow: float) -> void:
	## One brick of cut turf, lying as it fell.
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
	var tone: Color = d.SOD.lerp(d.PEAT, rng.randf() * 0.6) * rng.randf_range(0.9, 1.9)
	d.call("_box", st, Transform3D(turn, p), Vector3(0.3, 0.12, 0.17), tone, snow)


func creel(st: SurfaceTool, xf: Transform3D, full: int) -> void:
	## A woven creel 0.6 m tall, standing on `xf`, `full` sods heaped in its mouth.
	var rows := 9
	var around := 22
	st.set_smooth_group(-1)
	for i in range(rows):
		for k in range(around):
			var corner := []
			for q: Vector2i in [
				Vector2i(k, i), Vector2i(k + 1, i), Vector2i(k + 1, i + 1), Vector2i(k, i + 1)
			]:
				var t := q.y / float(rows)
				var girth := Vector2(0.25, 0.22).lerp(Vector2(0.35, 0.31), t)
				var a := TAU * q.x / around
				corner.append(xf * Vector3(cos(a) * girth.x, t * 0.6, sin(a) * girth.y))
			var weave := 1.7 if (i + k) % 2 == 0 else 0.95
			var tone: Color = d.WICKER * weave
			if i == rows - 1:
				tone = d.WICKER * 2.0
			st.set_color(tone)
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(corner[j])
	# The dark inside, just under the rim.
	var deep := 0.5
	st.set_color(Color(0.03, 0.024, 0.02))
	for k in range(around):
		for a: float in [-1.0, TAU * k / around, TAU * (k + 1) / around]:
			var out := Vector3(cos(a) * 0.32, 0, sin(a) * 0.28) if a >= 0.0 else Vector3.ZERO
			st.add_vertex(xf * (out + Vector3(0, deep, 0)))
	for s in [-1.0, 1.0]:
		var loop := []
		for k in range(5):
			var a := PI * k / 4.0
			loop.append(xf * Vector3(cos(a) * 0.11, 0.57 + 0.13 * sin(a), s * 0.3))
		b.call("_tube", st, loop, [0.018, 0.018, 0.018, 0.018, 0.018], STRAW, STRAW, 4)
	for k in range(full):
		var p := Vector3(
			rng.randf_range(-0.16, 0.16), 0.56 + 0.045 * k, rng.randf_range(-0.12, 0.12)
		)
		sod(st, xf * p, rng.randf() * TAU, 0.15)


func crow(st: SurfaceTool, xf: Transform3D, stoop: float) -> void:
	## `stoop` is how far its head is down, 0 upright to 1 at its feet.
	var head := Vector3(0.17, 0.3 - 0.2 * stoop, 0)
	var black := func(p: Vector3, _n: Vector3) -> Color:
		return CROW * (1.0 + 2.0 * clampf((xf.affine_inverse() * p).y - 0.12, 0.0, 0.3))
	var hull := [Vector3(-0.3, 0.1, 0), Vector3(-0.15, 0.15, 0), Vector3(0.0, 0.18, 0)]
	hull.append_array([Vector3(0.1, 0.22 - 0.06 * stoop, 0), head])
	var size := [[0.03, 0.01], [0.06, 0.045], [0.08, 0.075], [0.055, 0.06], [0.05, 0.05]]
	loft(st, hull.map(func(p: Vector3) -> Vector3: return xf * p), size, black, 8, 2)
	var beak := head + Vector3(0.14, -0.03 - 0.05 * stoop, 0)
	b.call("_tube", st, [xf * head, xf * beak], [0.035, 0.005], CROW, CROW * 2.0, 4)
	for s in [-0.035, 0.035]:
		var leg := [xf * Vector3(0.0, 0.14, s), xf * Vector3(0.02, 0.0, s)]
		b.call("_tube", st, leg, [0.01, 0.01], CROW, CROW, 3)


func spear(st: SurfaceTool, xf: Transform3D, long: float) -> void:
	## A kern's spear standing on its butt along the local +y of `xf`.
	var line := [xf * Vector3.ZERO, xf * Vector3(0, long - 0.3, 0)]
	b.call("_tube", st, line, [0.024, 0.02], d.DARK_WOOD, d.ASH_WOOD, 5)
	var leaf := [[0.0, 0.02], [0.06, 0.025], [0.14, 0.065], [0.36, 0.0]]
	st.set_smooth_group(-1)
	for i in range(3):
		for s in [-1.0, 1.0]:
			var y0 := long - 0.34 + float(leaf[i][0])
			var y1 := long - 0.34 + float(leaf[i + 1][0])
			var ridge := 0.016
			var edge := [
				xf * Vector3(0, y0, ridge),
				xf * Vector3(float(leaf[i][1]) * s, y0, 0),
				xf * Vector3(float(leaf[i + 1][1]) * s, y1, 0),
				xf * Vector3(0, y1, ridge)
			]
			st.set_color(d.STEEL * (1.25 if s < 0.0 else 0.8))
			for j: int in [0, 1, 2, 0, 2, 3] if s < 0.0 else [0, 2, 1, 0, 3, 2]:
				st.add_vertex(edge[j])


func sparth(st: SurfaceTool, xf: Transform3D, hand := 1.0) -> void:
	## A gallowglass's axe standing on its butt, seen flat on: a long haft and a crescent
	## blade with a pale ground edge, to the right for `hand` 1, to the left for -1.
	var line := [xf * Vector3.ZERO, xf * Vector3(0, 1.95, 0)]
	b.call("_tube", st, line, [0.036, 0.03], d.ASH_WOOD, d.ASH_WOOD, 6)
	var eye := Transform3D(Basis(), Vector3(0, 1.66, 0))
	d.call("_box", st, xf * eye, Vector3(0.11, 0.22, 0.09), d.IRON)
	st.set_smooth_group(-1)
	for k in range(8):
		var band := []
		for t: float in [k / 8.0, (k + 1) / 8.0]:
			var a := lerpf(-1.05, 1.2, t)
			var rim := Vector3(0.03 + 0.44 * cos(a * 0.9), 0.45 * sin(a), 0.03)
			var root := Vector3(0.05, 0.18 * (t - 0.5), 0.05)
			for q: Vector3 in [root, root.lerp(rim, 0.84), rim]:
				band.append(xf * (Vector3(q.x * hand, q.y + 1.67, q.z)))
		var faces := [[0, 1, 4, 0, 4, 3], [1, 2, 5, 1, 5, 4]]
		for f in range(2):
			st.set_color(d.STEEL * (1.05 if f == 0 else 1.7))
			var ids: Array = faces[f]
			for j in range(0, 6, 3):
				var tri := [ids[j], ids[j + 1], ids[j + 2]]
				if hand > 0.0:
					tri = [ids[j], ids[j + 2], ids[j + 1]]
				for v: int in tri:
					st.add_vertex(band[v])
