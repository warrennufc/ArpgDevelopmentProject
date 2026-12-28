extends RefCounted
## The legion's dead and the light their marshal drinks (World & Levels tool, not
## shipped; called by mine_works.gd): the gallowglass kneeling along the oath road,
## and the threads of light drawn out of the heart's last crystal to Fergal's seat.
##
## References: the gallowglass on the tomb of Felim O'Conor at Roscommon (long mail
## coat, pointed bascinet over a mail cape, broad crescent axe), and the light
## streaming into his mouth in docs/art/inspiration/2026-12-26-act2-ember-mines.
## Original work.

const MAIL := Color(0.15, 0.155, 0.17)
const HELM := Color(0.23, 0.235, 0.255)
const LEATHER := Color(0.16, 0.11, 0.075)
const BRAT := Color(0.185, 0.1, 0.085)
## The dust of an age, settled on whatever faces up.
const DUST := Color(0.44, 0.43, 0.42)
const HAFT := Color(0.33, 0.27, 0.2)
const BLADE := Color(0.42, 0.43, 0.46)
const SIDES := 16
## Height of his mouth above the seat's foot.
const MOUTH := 3.1

var d: Object  ## the dresser
var b: Object
var rng := RandomNumberGenerator.new()


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b


# --- the kneeling dead --------------------------------------------------------------


func kneeler(iron: SurfaceTool, cloth: SurfaceTool, seed_i: int) -> void:
	## A gallowglass on his right knee, head bowed, both hands on the haft of his
	## planted sparth. Local +x is the way he faces. Mail and plate go to `iron`.
	rng.seed = 700 + seed_i
	var sway := rng.randf_range(-0.03, 0.03)
	# The mail coat, from the hem that lies over his thighs up to the collar:
	# [forward, height, half depth, half width].
	var coat := [
		[0.04, 0.2, 0.35, 0.31],
		[0.0, 0.36, 0.31, 0.29],
		[-0.05, 0.56, 0.22, 0.225],
		[-0.03, 0.72, 0.16, 0.18],
		[0.04, 0.92, 0.17, 0.21],
		[0.11, 1.07, 0.165, 0.24],
		[0.15, 1.17, 0.12, 0.2],
	]
	_loft(iron, coat, sway, 0.045, MAIL * 0.5, MAIL)
	_loft(
		cloth, [[-0.05, 0.62, 0.215, 0.23], [-0.04, 0.68, 0.19, 0.207]], sway, 0.0, LEATHER, LEATHER
	)
	# Kneeling leg folded under him, standing leg before him.
	var shin := [
		Vector3(0.16, 0.12, -0.17), Vector3(-0.2, 0.09, -0.18), Vector3(-0.52, 0.08, -0.17)
	]
	_tube(iron, shin, [0.1, 0.085, 0.06], LEATHER)
	var thigh := [Vector3(-0.02, 0.5, 0.14), Vector3(0.24, 0.53, 0.17), Vector3(0.44, 0.5, 0.18)]
	_tube(iron, thigh, [0.14, 0.12, 0.085], MAIL * 0.85)
	var calf := [Vector3(0.45, 0.5, 0.18), Vector3(0.4, 0.26, 0.18), Vector3(0.4, 0.05, 0.18)]
	_tube(iron, calf, [0.08, 0.075, 0.05], LEATHER * 1.2)
	_tube(iron, [Vector3(0.36, 0.05, 0.18), Vector3(0.62, 0.035, 0.19)], [0.06, 0.035], LEATHER)
	_lump(iron, Vector3(0.46, 0.53, 0.18), Vector3(0.075, 0.08, 0.08), HELM)
	for s: float in [-1.0, 1.0]:
		var elbow := Vector3(0.27, 0.88, s * 0.3)
		var grip := Vector3(0.53, 1.0 - 0.06 * s, s * 0.03)
		_tube(iron, [Vector3(0.12, 1.12, s * 0.22), elbow], [0.082, 0.062], MAIL)
		_tube(iron, [elbow, grip], [0.07, 0.04], MAIL * 1.1)
		_lump(iron, grip, Vector3(0.055, 0.055, 0.05), LEATHER * 1.4)
		# Two lames and a cup over each shoulder.
		for k in range(3):
			var at := Vector3(0.13 + 0.025 * k, 1.17 - 0.065 * k, s * (0.2 + 0.035 * k))
			_lump(iron, at, Vector3(0.105 - 0.01 * k, 0.05, 0.075), HELM * (1.0 - 0.12 * k))
	# The mail cape, then the pointed helm, both tipped forward with his head.
	var cape := [
		[0.14, 1.12, 0.18, 0.235],
		[0.17, 1.2, 0.145, 0.185],
		[0.24, 1.27, 0.115, 0.115],
		[0.29, 1.33, 0.11, 0.105],
	]
	_loft(iron, cape, sway, 0.03, MAIL * 0.9, MAIL * 1.2)
	var helm := [
		[0.33, 1.29, 0.125, 0.115],
		[0.32, 1.38, 0.13, 0.118],
		[0.28, 1.46, 0.105, 0.095],
		[0.23, 1.52, 0.06, 0.055],
		[0.19, 1.57, 0.008, 0.008],
	]
	_loft(iron, helm, sway, 0.0, HELM, HELM * 1.25)
	_lump(iron, Vector3(0.43, 1.3, sway), Vector3(0.03, 0.035, 0.06), Color(0.012, 0.012, 0.014))
	_brat(cloth, seed_i)


func _brat(st: SurfaceTool, seed_i: int) -> void:
	## The shaggy cloak: pinned at the shoulders, hanging in deep folds down his
	## back and lying out behind him on the floor, its hem gone to rags.
	var cols := 25
	var rows := []
	var tones := []
	var folds := 5.0 + seed_i
	for r in range(13):
		var t := r / 12.0
		var fall := minf(t / 0.72, 1.0)
		var trail := maxf(t - 0.72, 0.0) / 0.28
		var row := []
		var tone := []
		for k in range(cols):
			var u := k / (cols - 1.0)
			var a := lerpf(deg_to_rad(78.0), deg_to_rad(282.0), u)
			var wave := sin(a * folds + seed_i * 1.7 + 0.5 * sin(t * 4.0))
			var deep := (
				lerpf(0.19, 0.5, pow(fall, 0.8))
				+ trail * (0.42 + 0.1 * sin(k * 2.3)) * maxf(-cos(a), 0.0)
			)
			var wide := lerpf(0.25, 0.42, fall) + trail * 0.1
			deep *= 1.0 + 0.13 * fall * wave
			wide *= 1.0 + 0.1 * fall * wave
			var up := lerpf(1.19, 0.05, pow(fall, 0.92)) + 0.045 * trail * (1.0 + wave)
			if r == 12:
				deep -= rng.randf_range(0.0, 0.16)
			row.append(Vector3(0.08 + cos(a) * deep, maxf(up, 0.03), sin(a) * wide))
			var col := BRAT * (0.72 + 0.34 * wave * fall + 0.2 * rng.randf())
			# Dust keeps to the tops of the folds: a smooth fade reads as a painted cone.
			var held := smoothstep(0.1, 0.9, 0.5 + 0.5 * wave) * rng.randf_range(0.5, 1.0)
			var laid := maxf(1.0 - t * 3.0, 0.0) * 0.34 * held + trail * 0.42 * held
			tone.append(col.lerp(DUST, clampf(laid, 0.0, 1.0)))
		rows.append(row)
		tones.append(tone)
	st.set_smooth_group(0)
	for r in range(rows.size() - 1):
		for k in range(cols - 1):
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.set_color(tones[r + q[0]][k + q[1]])
				st.add_vertex(rows[r + q[0]][k + q[1]])


func sparth(st: SurfaceTool, at: Vector3) -> void:
	## His axe, butt on the floor: a forged crescent a foot and a half long, drawn
	## down into a beard, on a haft as tall as he was. The blade lies out to his side,
	## or from the game camera it stands up beside the helm like a second point.
	_tube(st, [at, at + Vector3(0, 1.98, 0)], [0.026, 0.022], HAFT)
	_tube(st, [at + Vector3(0, 1.62, 0), at + Vector3(0, 1.84, 0)], [0.04, 0.04], BLADE * 0.7)
	var edge := []
	var root := []
	for k in range(9):
		var t := k / 8.0
		var y := lerpf(1.4, 2.08, t)
		edge.append(at + Vector3(0, y, 0.12 + 0.2 * sin(PI * clampf(t * 0.8 + 0.12, 0.0, 1.0))))
		root.append(
			at + Vector3(0, lerpf(1.62, 1.84, t), 0.03 + 0.09 * pow(absf(t - 0.5) * 2.0, 1.6))
		)
	st.set_smooth_group(-1)
	for s: float in [-1.0, 1.0]:
		var thick := Vector3(-0.014 * s, 0, 0)
		for k in range(8):
			var quad := [root[k] + thick, root[k + 1] + thick, edge[k + 1], edge[k]]
			for i in [0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]:
				st.set_color(BLADE * (1.35 if i > 1 else 0.75))
				st.add_vertex(quad[i])


func _loft(
	st: SurfaceTool, rings: Array, side: float, fold: float, low: Color, high: Color
) -> void:
	## Skin over level ovals [forward, height, half depth, half width].
	var last := []
	st.set_smooth_group(0)
	for i in range(rings.size()):
		var q: Array = rings[i]
		var ring := []
		var loose := fold * (1.0 - float(i) / rings.size())
		for k in range(SIDES):
			var a := TAU * k / SIDES
			var w := 1.0 + loose * sin(a * 5.0)
			ring.append(Vector3(q[0] + cos(a) * q[2] * w, q[1], side + sin(a) * q[3] * w))
		if i > 0:
			st.set_color(low.lerp(high, float(i) / (rings.size() - 1)))
			for k in range(SIDES):
				var n := (k + 1) % SIDES
				for v in [last[k], ring[n], ring[k], last[k], last[n], ring[n]]:
					st.add_vertex(v)
		last = ring


func _tube(st: SurfaceTool, pts: Array, radii: Array, col: Color) -> void:
	b.call("_tube", st, pts, radii, col * 0.85, col, 8)


func _lump(st: SurfaceTool, at: Vector3, r: Vector3, col: Color) -> void:
	b.call("_blob", st, at, r, col, 0.0, 1)


# --- the light he drinks ---------------------------------------------------------------


func light_threads(holder: Node, seat: Dictionary) -> void:
	## Threads of light pulled out of the last crystal round the heart, arching over
	## the floor into the mouth of whoever sits in the seat. One mesh, no shadow, so
	## Gameplay can hide it or fade it (`strength`) the moment he stands up.
	rng.seed = 7450
	var heart: Dictionary = b.call("_clearing", "the_heart")
	var c := Vector2(heart["center"][0], heart["center"][1])
	var reach := Vector2(heart["radii"][0], heart["radii"][1])
	var foot: Vector3 = d.w3(
		seat["pos"][0], seat["pos"][1], float(b.h_at(seat["pos"][0], seat["pos"][1]))
	)
	var mouth := foot + Vector3(0, MOUTH, 0)
	var roots := []
	for lm in b.z["landmarks"]:
		if lm["kind"] == "living_seam" and _in_heart(lm["pos"], c, reach):
			roots.append([lm["pos"], 10, 1.4])
	for q in b.z["great_crystals"]:
		if _behind(q, c):
			roots.append([q, 4, float(q[3]) * 0.35])
	for q in b.z["crystals"]:
		if _behind(q, c) and _in_heart(q, c, reach):
			roots.append([q, 3, float(q[3]) * 0.7])
	var st: SurfaceTool = d._tool()
	st.set_smooth_group(-1)
	for root in roots:
		var x := float(root[0][0])
		var y := float(root[0][1])
		var from: Vector3 = d.w3(x, y, float(b.field_at(b.floor_h, x, y)))
		for k in range(int(root[1])):
			var start := (
				from
				+ Vector3(rng.randf_range(-0.7, 0.7), float(root[2]), rng.randf_range(-0.7, 0.7))
				+ Vector3(0, rng.randf_range(-0.4, 0.5), 0)
			)
			_thread(st, start, mouth, rng.randf())
	var m := ShaderMaterial.new()
	m.resource_name = "light_thread"
	m.shader = load("res://assets/shaders/world/light_thread.gdshader") as Shader
	var mi := MeshInstance3D.new()
	mi.mesh = b.call("_finish", st, m, "mesh_light_threads")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("zone_light_threads", true)
	mi.set_meta("pack", b.z["boss_arena"]["pack"])
	b.add(holder, mi, "LightThreads")


func _behind(at: Array, c: Vector2) -> bool:
	## On the far rim from the camera: nothing may cross in front of the fight.
	return Vector2(at[0] - c.x, at[1] - c.y).dot(Vector2(-0.707, 0.707)) > -1.0


func _in_heart(at: Array, c: Vector2, reach: Vector2) -> bool:
	return Vector2((at[0] - c.x) / reach.x, (at[1] - c.y) / reach.y).length() < 1.35


func _thread(st: SurfaceTool, a: Vector3, mouth: Vector3, id: float) -> void:
	## A hair of light: up out of the stone, over in a long arch, and in.
	var far := a.distance_to(mouth)
	var side := (mouth - a).cross(Vector3.UP).normalized() * rng.randf_range(-0.16, 0.16) * far
	var lift := 0.8 + far * rng.randf_range(0.1, 0.24)
	var p1 := a.lerp(mouth, 0.25) + Vector3(0, lift, 0) + side
	var p2 := a.lerp(mouth, 0.72) + Vector3(0, lift * 0.75, 0) + side * 0.6
	var last := []
	var n := 26
	for i in range(n + 1):
		var t := float(i) / n
		var p := a.bezier_interpolate(p1, p2, mouth, t)
		var ahead := a.bezier_interpolate(p1, p2, mouth, minf(t + 0.02, 1.0))
		var along := (ahead - p).normalized() if t < 1.0 else (mouth - p2).normalized()
		var u := along.cross(Vector3.UP).normalized()
		var v := u.cross(along)
		var r := lerpf(0.011, 0.02, t)
		var ring := []
		for k in range(3):
			var turn := TAU * k / 3.0
			ring.append(p + (u * cos(turn) + v * sin(turn)) * r)
		if i > 0:
			for k in range(3):
				var k2 := (k + 1) % 3
				for q in [
					[last[k], -1],
					[ring[k2], 0],
					[ring[k], 0],
					[last[k], -1],
					[last[k2], -1],
					[ring[k2], 0]
				]:
					st.set_uv(Vector2(float(i + int(q[1])) / n, id))
					st.add_vertex(q[0])
		last = ring
