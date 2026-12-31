extends RefCounted
## Rain, surf spray and mist for the Act 1 coast (World & Levels tool, not
## shipped). Called by dress_coast.gd while build_zone.gd builds the zone.
## Original work.

const RAIN_SHADER := "res://assets/shaders/world/coast_rain.gdshader"
const SPLASH_SHADER := "res://assets/shaders/world/coast_splash.gdshader"
const CHUNK := 40
## Rain leans to the lower left of the game camera, as in the concept paintings.
const RAIN_FALL := Vector3(-0.17, -1.0, 0.17)

var b: Object


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func build(builder: Object, holder: Node) -> void:
	b = builder
	_build_rain(holder)
	_build_spray(holder)


func _build_spray(holder: Node) -> void:
	## Spray thrown up where the breakers fold: fine droplets carried ashore on
	## the wind, from points along the surf in each chunk that has any.
	var rng := RandomNumberGenerator.new()
	rng.seed = 907
	var pts := {}
	for y in range(b.by0, b.by1):
		for x in range(b.bx0, b.bx1):
			var sd: float = b.lerp_field(b.sd_sea, x, y)
			if sd < -6.0 or sd > -0.5 or b.field_at(b.sd_walk, x, y) > 9.0:
				continue
			var key := Vector2i(floori(float(x) / CHUNK), floori(float(y) / CHUNK))
			var list: PackedVector3Array = pts.get(key, PackedVector3Array())
			list.append(w3(x + rng.randf(), y + rng.randf(), 0.12))
			pts[key] = list
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.075)
	q.material = _dot_material(Color(0.7, 0.75, 0.78, 0.5))
	b.save_res(q, "spray_drop")
	for key: Vector2i in pts:
		var pm := _points_process(pts[key], key)
		pm.direction = Vector3(0.75, 1.0, 0.1)
		pm.spread = 22.0
		pm.initial_velocity_min = 0.9
		pm.initial_velocity_max = 2.7
		pm.gravity = Vector3(0.6, -5.0, 0.0)
		pm.scale_min = 0.4
		pm.scale_max = 1.3
		pm.color_ramp = _fade([0.0, 0.15, 1.0], [0.0, 1.0, 0.0])
		var n := mini(pts[key].size(), 140)
		_emitter(holder, "Spray_%d_%d" % [key.x, key.y], key, pm, q, n, 0.8, 1.0)


## A breaker bursting on rock: every wave throws one fan of drops and a breath of white
## spray up at `at`, away from the sea along `out`, then the rock is bare until the next.
## `late` (0 to 1) is how long after the others this one goes.
func burst(
	builder: Object, holder: Node, name: String, at: Vector3, out: Vector3, late: float
) -> void:
	b = builder
	const WAVE := 7.2  # as WAVE_TIME in coast_common.gdshaderinc
	for kind: String in ["Drops", "Mist"]:
		var mist := kind == "Mist"
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.7, 0.1, 1.5)
		pm.direction = (out * (0.25 if mist else 0.4) + Vector3.UP).normalized()
		pm.spread = 24.0 if mist else 27.0
		pm.initial_velocity_min = 1.1 if mist else 1.2
		pm.initial_velocity_max = 2.9 if mist else 5.2
		pm.gravity = Vector3(0.5, -1.1, 0.0) if mist else Vector3(0.5, -8.5, 0.0)
		pm.damping_min = 0.5 if mist else 0.0
		pm.damping_max = 0.9 if mist else 0.1
		pm.scale_min = 0.5
		pm.scale_max = 1.5
		# Each is alive for a whole wave but shows only for the first second or so of it.
		var last := 0.3 if mist else 0.19
		pm.color_ramp = _fade([0.0, 0.025, last * 0.5, last], [0.0, 1.0, 0.6, 0.0])
		var q := QuadMesh.new()
		q.size = Vector2.ONE * (1.0 if mist else 0.04)
		q.material = _dot_material(
			Color(0.56, 0.65, 0.74, 0.2) if mist else Color(0.7, 0.78, 0.85, 0.6)
		)
		b.save_res(q, "burst_%s" % kind.to_lower())
		b.save_res(pm, "%s_%s_process" % [name.to_lower(), kind.to_lower()])
		var p := GPUParticles3D.new()
		p.amount = 30 if mist else 300
		p.lifetime = WAVE
		p.explosiveness = 0.965
		p.preprocess = WAVE * (1.0 + late)
		p.process_material = pm
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = at
		p.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 7, 8))
		b.add(holder, p, "Burst_%s_%s" % [name, kind])


func _build_rain(holder: Node) -> void:
	## Constant rain, per 40 m chunk near walkable ground, so the camera only pays
	## for what it sees: one emitter of leaning streaks (the shader sorts them into
	## three depths) and one of splashes that land on the real ground and water.
	var streak := QuadMesh.new()
	streak.size = Vector2.ONE
	streak.material = _shader_material(RAIN_SHADER)
	b.save_res(streak, "rain_streak")
	var splash := QuadMesh.new()
	splash.size = Vector2.ONE
	splash.material = _shader_material(SPLASH_SHADER)
	b.save_res(splash, "rain_splash")
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 0.5, 20)
	pm.direction = RAIN_FALL
	pm.spread = 0.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3.ZERO
	b.save_res(pm, "rain_process")
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	for cy in range(floori(float(b.by0) / CHUNK), ceili(float(b.by1) / CHUNK)):
		for cx in range(floori(float(b.bx0) / CHUNK), ceili(float(b.bx1) / CHUNK)):
			var key := Vector2i(cx, cy)
			var pts := PackedVector3Array()
			for k in range(900):
				var x := (cx + rng.randf()) * CHUNK
				var y := (cy + rng.randf()) * CHUNK
				if x < b.bx0 or x > b.bx1 or y < b.by0 or y > b.by1:
					continue
				if b.field_at(b.sd_walk, x, y) < 12.0:
					pts.append(w3(x, y, maxf(b.h_at(x, y), _water_at(x, y)) + 0.02))
			if pts.size() < 12:
				continue
			var top := 0.0
			for p in pts:
				top += p.y / pts.size()
			var rain := GPUParticles3D.new()
			rain.amount = 1500
			rain.lifetime = 1.1
			rain.preprocess = 1.1
			rain.process_material = pm
			rain.draw_pass_1 = streak
			rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var centre := (Vector2(key) + Vector2(0.5, 0.5)) * CHUNK
			rain.position = w3(centre.x, centre.y, top + 14.0) - RAIN_FALL * Vector3(7, 0, 7)
			rain.visibility_aabb = AABB(Vector3(-24, -20, -24), Vector3(48, 22, 48))
			b.add(holder, rain, "Rain_%d_%d" % [cx, cy])
			var sm := _points_process(pts, key)
			sm.initial_velocity_max = 0.0
			sm.gravity = Vector3.ZERO
			sm.color_ramp = _fade([0.0, 1.0], [1.0, 0.0])
			_emitter(holder, "Splash_%d_%d" % [cx, cy], key, sm, splash, pts.size(), 0.42, 0.6)


func _water_at(x: float, y: float) -> float:
	## The water surface over a point, or far below it on dry land.
	if b.field_at(b.sd_sea, x, y) < 0.0:
		return float(b.z["sea"]["level"])
	if b.field_at(b.sd_pool, x, y) < 0.0:
		for pl in b.z["pools"]:
			for c: Array in pl["circles"]:
				if Vector2(x - c[0], y - c[1]).length() < c[2]:
					return b.pool_water_y(pl)
	return -100.0


func _points_process(pts: PackedVector3Array, key: Vector2i) -> ParticleProcessMaterial:
	## Particles born on a list of points (kept local to the chunk's centre).
	var o := w3((key.x + 0.5) * CHUNK, (key.y + 0.5) * CHUNK, 0.0)
	var img := Image.create_empty(pts.size(), 1, false, Image.FORMAT_RGBF)
	for i in range(pts.size()):
		var p := pts[i] - o
		img.set_pixel(i, 0, Color(p.x, p.y, p.z))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	pm.emission_point_count = pts.size()
	return pm


func _emitter(
	holder: Node,
	name: String,
	key: Vector2i,
	pm: ParticleProcessMaterial,
	mesh: Mesh,
	amount: int,
	life: float,
	random_life: float
) -> void:
	b.save_res(pm, name.to_lower() + "_process")
	var p := GPUParticles3D.new()
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.preprocess = life
	p.randomness = random_life
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = w3((key.x + 0.5) * CHUNK, (key.y + 0.5) * CHUNK, 0.0)
	p.visibility_aabb = AABB(Vector3(-22, -3, -22), Vector3(44, 26, 44))
	b.add(holder, p, name)


static func _shader_material(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	return m


static func _fade(at: Array, alpha: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	var cols := PackedColorArray()
	for a: float in alpha:
		cols.append(Color(1, 1, 1, a))
	g.colors = cols
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _dot_material(col: Color) -> StandardMaterial3D:
	## An unlit soft disc that faces the camera; the particle colour fades it.
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	m.albedo_texture = tex
	return m


static func soft(
	b: Object,
	holder: Node,
	name: String,
	pos: Vector3,
	box: Vector3,
	amount: int,
	col: Color,
	_emit: float,
	life: float,
	vel: Vector3,
	size: float
) -> void:
	## Smoke and spray puffs: unlit soft discs (a radial gradient, so they never
	## read as squares) that grow and fade over their life.
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.position = pos
	p.visibility_aabb = AABB(-box - Vector3(3, 3, 3), box * 2.0 + Vector3(6, 10, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = vel.normalized()
	pm.initial_velocity_min = vel.length() * 0.5
	pm.initial_velocity_max = vel.length() * 1.1
	pm.spread = 25.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _dot_material(col)
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, p, name)
