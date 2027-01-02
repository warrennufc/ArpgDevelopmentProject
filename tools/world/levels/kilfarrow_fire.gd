extends RefCounted
## The pyre outside Kilfarrow's wall (World & Levels tool, not shipped): a low, wide crib
## of oak burnt black, its heart white-hot, a shrouded body on top, and a broad fire of
## many tongues (pyre_flame.gdshader) standing behind it, in it and licking up its front.
## Only Kilfarrow burns this; the fires other zones share are in coast_light.gd.
##
## References: the concept pack's burning stack (2026-12-21, 01), open-air cremation pyres
## (logs laid crosswise so that air reaches the middle). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FLAME := preload("res://assets/shaders/world/pyre_flame.gdshader")
const BARK := Color(0.019, 0.016, 0.017, 0.0)
const ASH := Color(0.085, 0.078, 0.08, 0.0)
const SHROUD := Color(0.3, 0.27, 0.24, 0.0)
const SCORCH := Color(0.07, 0.045, 0.035, 0.0)
const BAND := Color(0.05, 0.036, 0.03, 0.0)
const WHITE_HOT := Color(1.0, 0.8, 0.42, 0.0)
const ORANGE := Color(1.0, 0.34, 0.06, 0.0)
const DULL := Color(0.5, 0.08, 0.02, 0.0)
## The stack lies square to the fixed camera: x runs to the right of the screen, z to it.
const TURN := PI * 0.25
## Top of the logs over the ground.
const TOP := 1.5
## Where the logs of each layer lie: across the screen, then toward it, turn about.
const LAID := [
	[-1.05, -0.3, 0.35, 1.0],
	[-1.5, -0.55, 0.3, 1.45],
	[-0.7, 0.05, 0.75],
	[-0.95, 0.1, 0.95],
	[-0.35, 0.4]
]
## Loose logs: from, to, radius.
const LEANT := [
	[Vector3(-2.2, 0.08, 0.7), Vector3(-0.9, 1.15, 0.2), 0.13],
	[Vector3(-0.5, 0.06, 1.9), Vector3(-0.15, 1.1, 0.5), 0.15],
	[Vector3(1.0, 0.06, 1.75), Vector3(0.55, 1.3, 0.35), 0.11],
	[Vector3(2.25, 0.08, 0.3), Vector3(1.0, 1.35, -0.1), 0.14],
	[Vector3(0.7, 0.12, 1.75), Vector3(2.2, 0.16, 1.15), 0.15],
	[Vector3(-2.1, 0.1, 1.2), Vector3(-1.1, 0.14, 1.75), 0.12]
]

# --- what stands there (kilfarrow_yard._p_pyre) ------------------------------------


static func stack(yard: Object) -> void:
	var t := Transform3D(Basis(Vector3.UP, TURN), yard.on_ground(0, 0))
	_heart(yard, t)
	var rng: RandomNumberGenerator = yard.rng
	var y := 0.2
	for layer in range(5):
		var up := layer / 4.0
		var thick := 0.0
		for side: float in LAID[layer]:
			# Nobody squared them: thick by thin, long by short, each lying as it was thrown.
			var r := lerpf(0.235, 0.165, up) * rng.randf_range(0.72, 1.22)
			var skew := rng.randf_range(-0.16, 0.16)
			var dip := rng.randf_range(-0.07, 0.07)
			var slid := rng.randf_range(-0.22, 0.22)
			var off := side + rng.randf_range(-0.09, 0.09)
			if layer % 2 == 0:  # the long ones, across the screen
				var l := lerpf(2.15, 1.35, up) * rng.randf_range(0.74, 1.08)
				var a := Vector3(slid - l, y + dip, off - skew)
				_log(yard, t, a, Vector3(slid + l, y - dip, off + skew), r)
			else:
				var l := lerpf(1.45, 0.95, up) * rng.randf_range(0.74, 1.1)
				var a := Vector3(off - skew, y + dip, slid - l)
				_log(yard, t, a, Vector3(off + skew, y - dip, slid + l), r)
			thick = maxf(thick, r)
		y += thick * 1.35
	# What has rolled off it, and what was leant on it since to feed the fire.
	for q: Array in LEANT:
		_log(yard, t, q[0], q[1], q[2])
	_body(yard, t)
	_ash(yard)
	yard.source("pyre", yard.on_ground(0, 0, 0.35))


## A burnt log: black and cracked, grey ash along its top, its underside still alight in
## the middle of the stack, its sawn ends glowing.
static func _log(yard: Object, t: Transform3D, a: Vector3, c: Vector3, r: float) -> void:
	const SIDES := 7
	const PARTS := 5
	var rng: RandomNumberGenerator = yard.rng
	var way := (c - a).normalized()
	var across := way.cross(Vector3.UP).normalized()
	var up := across.cross(way)
	var rings := []
	for i in range(PARTS + 1):
		var ring := []
		var mid := a.lerp(c, float(i) / PARTS)
		mid += (across * rng.randf_range(-0.3, 0.3) + up * rng.randf_range(-0.2, 0.2)) * r
		for k in range(SIDES):
			var ang := TAU * k / SIDES
			var wide := r * rng.randf_range(0.82, 1.12)
			ring.append(mid + (across * cos(ang) + up * sin(ang)) * wide)
		rings.append(ring)
	for i in range(PARTS):
		for k in range(SIDES):
			var n := (k + 1) % SIDES
			var p: Array = [rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]]
			var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
			var out := across * cos(TAU * (k + 0.5) / SIDES) + up * sin(TAU * (k + 0.5) / SIDES)
			var near := Vector2(mid.x / 1.7, mid.z / 1.1).length()
			var tone: Color = BARK.lerp(
				ASH, smoothstep(0.5, 1.0, out.y) * rng.randf_range(0.0, 0.9)
			)
			var into: SurfaceTool = yard.st
			if out.y < 0.25 and near < 0.95 and rng.randf() < 0.75 - 0.4 * near:
				into = yard.glow()
				tone = ORANGE.lerp(DULL, clampf(near + rng.randf_range(-0.3, 0.3), 0.0, 1.0))
			KIT.quad(into, t * p[0], t * p[1], t * p[2], t * p[3], tone, t.basis * out)
	for e: Array in [[rings[0], -way], [rings[PARTS], way]]:
		var heart := Vector3.ZERO
		for p: Vector3 in e[0]:
			heart += p / SIDES
		for k in range(SIDES):
			KIT.tri(
				yard.st,
				t * e[0][k],
				t * e[0][(k + 1) % SIDES],
				t * (heart as Vector3),
				BARK * rng.randf_range(0.8, 1.7),
				t.basis * (e[1] as Vector3)
			)


## What shows between the logs: coals banked up to white heat in the middle.
static func _heart(yard: Object, t: Transform3D) -> void:
	var rng: RandomNumberGenerator = yard.rng
	for k in range(64):
		var p := Vector3(rng.randfn() * 0.62, 0.0, rng.randfn() * 0.42)
		p = Vector3(clampf(p.x, -1.35, 1.35), 0, clampf(p.z, -0.85, 0.85))
		var far := Vector2(p.x / 1.35, p.z / 0.85).length()
		p.y = rng.randf_range(0.1, 1.0) * (1.05 - 0.6 * far)
		var tone := WHITE_HOT.lerp(ORANGE, clampf(far * 1.3 + rng.randf_range(-0.2, 0.3), 0.0, 1.0))
		KIT.rock(yard.glow(), t * p, Vector3(0.22, 0.15, 0.2), tone, rng)


## One of the dead, wrapped and bound, on boards at the top of the stack.
static func _body(yard: Object, t: Transform3D) -> void:
	const ROUND := 8
	const FINE := 3
	var rng: RandomNumberGenerator = yard.rng
	for z: float in [-0.24, 0.08, 0.36]:
		yard.box(t, Vector3(0.05, TOP, z), Vector3(2.7, 0.08, 0.24), BARK)
	var lying := t * Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0.0, TOP + 0.04, 0.08))
	# Feet, shins, knees, hips, chest, shoulders, neck, brow, crown: x, half width, height.
	var spine: Array[Vector3] = [
		Vector3(-1.22, 0.06, 0.16),
		Vector3(-1.14, 0.17, 0.42),
		Vector3(-0.92, 0.15, 0.24),
		Vector3(-0.5, 0.21, 0.31),
		Vector3(-0.05, 0.28, 0.31),
		Vector3(0.35, 0.33, 0.42),
		Vector3(0.66, 0.35, 0.37),
		Vector3(0.84, 0.13, 0.2),
		Vector3(1.03, 0.2, 0.42),
		Vector3(1.22, 0.07, 0.2)
	]
	var rings := []
	for i in range((spine.size() - 1) * FINE + 1):
		var k := mini(i / FINE, spine.size() - 2)
		var u := smoothstep(0.0, 1.0, float(i) / FINE - k) if i % FINE else float(i / FINE - k)
		var s := spine[k].lerp(spine[k + 1], u)
		s.x = lerpf(spine[k].x, spine[k + 1].x, float(i) / FINE - k)
		var ring := []
		for j in range(ROUND + 1):
			var a := PI * j / ROUND
			var fold := rng.randf_range(0.96, 1.04)
			ring.append(lying * Vector3(s.x, sin(a) * s.z * fold, cos(a) * s.y * fold))
		rings.append(ring)
	for i in range(rings.size() - 1):
		var x := (i + 0.5) / (rings.size() - 1)
		var bound := i % 6 == 3  # cords round shins, hips and shoulders
		for j in range(ROUND):
			var a := PI * (j + 0.5) / ROUND
			# It has caught along the underside.
			var burnt := clampf(absf(cos(a)) * 1.1 - 0.35 + rng.randf_range(-0.1, 0.2), 0.0, 1.0)
			var tone := BAND if bound else SHROUD.lerp(SCORCH, burnt)
			var out := Vector3(lerpf(-0.2, 0.2, x), sin(a), cos(a))
			var q := [rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]]
			KIT.quad(yard.st, q[0], q[1], q[2], q[3], tone, lying.basis * out)


## The ground round it: dead charcoal and grey ash, no red, or it would read as a warning
## circle.
static func _ash(yard: Object) -> void:
	var rng: RandomNumberGenerator = yard.rng
	for k in range(46):
		var ang := rng.randf() * TAU
		var r := rng.randf_range(1.9, 2.5)
		var p: Vector3 = yard.on_ground(cos(ang) * r, sin(ang) * r, 0.03)
		var size := Vector3(0.15, 0.06, 0.11) * rng.randf_range(0.5, 1.5)
		KIT.rock(yard.st, p, size, BARK if k % 3 else ASH * 0.6, rng)


# --- what burns (kilfarrow_light._source) ------------------------------------------


## `at` is the source the stack named, 0.35 m over the ground. The lamp is the one the
## town always had here: the road is lit as it was.
static func burn(light: Object, id: String, at: Vector3) -> void:
	var eye: Vector3 = light.TO_CAMERA
	var right := Vector3(0.7071, 0, -0.7071)
	# A tall one behind the body, which lies dark against it; one that has the far end of
	# the stack; and low ones that lick out between the logs. All clear of the keeper.
	var up := Vector3.UP
	_sheet(light, "Flame_%s_back" % id, at + up * 0.3 - eye * 0.75, Vector2(3.9, 4.5), 0.0)
	_sheet(
		light,
		"Flame_%s_far" % id,
		at + up * 0.35 - eye * 1.0 + right * 0.25,
		Vector2(3.0, 5.2),
		4.4
	)
	_sheet(
		light, "Flame_%s_end" % id, at + up * 0.3 + eye * 0.5 + right * 1.25, Vector2(1.7, 2.3), 7.3
	)
	_sheet(light, "Flame_%s_low" % id, at + eye * 1.15 - right * 0.35, Vector2(2.7, 1.25), 3.1)
	light.call("_glow", "Halo_" + id, at + up * 1.5, 11.0, light.FIRE_FAR, 0.13)
	light.call("_glow", "Heart_" + id, at + up * 0.9, 4.6, light.FIRE, 0.05)
	light.call("_sparks", "Embers_" + id, at + up * 1.5, 1.0, 90, light.EMBER)
	_sheet(
		light,
		"Flame_%s_lick" % id,
		at + up * 0.62 + eye * 1.0 + right * 0.1,
		Vector2(2.9, 0.95),
		5.7
	)
	var sparks: GPUParticles3D = light.get("_fx").get_node("Embers_" + id)
	sparks.lifetime = 3.6
	(sparks.draw_pass_1 as QuadMesh).size = Vector2(0.13, 0.13)
	var rise := sparks.process_material as ParticleProcessMaterial
	rise.initial_velocity_min = 0.8
	rise.initial_velocity_max = 2.2
	_smoke(light, "Smoke_" + id, at + up * 3.1)
	var lamp: OmniLight3D = light.call(
		"_one_lamp", id, "the dead burning on the pyre", at + up * 2.65, 4.2, 17.0
	)
	lamp.shadow_enabled = true
	lamp.shadow_opacity = 0.8
	lamp.shadow_blur = 2.0


static func _sheet(light: Object, id: String, at: Vector3, size: Vector2, own: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = FLAME
	m.set_shader_parameter("own", own)
	m.render_priority = 1
	light.call("_quad", id, at, size, size.y * 0.5, m)


## A dark column that leans with the wind, its foot lit from below.
static func _smoke(light: Object, id: String, at: Vector3) -> void:
	light.call("_smoke", id, at, 0.6, 34, 2.0, true)
	var puffs: GPUParticles3D = light.get("_fx").get_node(id)
	puffs.lifetime = 6.5
	puffs.preprocess = 6.5
	var pm := puffs.process_material as ParticleProcessMaterial
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.5
	pm.color_ramp = (
		light
		. call(
			"_ramp",
			{
				0.0: Color(0.5, 0.2, 0.08, 0.0),
				0.1: Color(0.42, 0.17, 0.08, 0.4),
				0.32: Color(0.1, 0.085, 0.095, 0.62),
				0.7: Color(0.07, 0.07, 0.09, 0.4),
				1.0: Color(0.07, 0.07, 0.1, 0.0),
			}
		)
	)
