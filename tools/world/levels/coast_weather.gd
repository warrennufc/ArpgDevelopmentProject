extends RefCounted
## Rain, surf spray and mist for the Act 1 coast (World & Levels tool, not
## shipped). Called by dress_coast.gd while build_zone.gd builds the zone.
## Original work.

const CHUNK := 40

var b: Object


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func build(builder: Object, holder: Node) -> void:
	b = builder
	_build_rain(holder)
	_build_spray(holder)


func _build_spray(holder: Node) -> void:
	# Sea spray off the surf along the shore beside the strand.
	var k := 0
	var y := float(b.by0) + 4.0
	while y < b.by1:
		var x := float(b.bx0)
		while x < b.bx1:
			var sd: float = b.field_at(b.sd_sea, x, y)
			if sd > -3.0 and sd < 0.0 and b.field_at(b.sd_walk, x, y) < 4.0:
				soft(
					b,
					holder,
					"Spray%02d" % k,
					w3(x, y, 0.5),
					Vector3(5.0, 0.3, 5.0),
					14,
					Color(0.75, 0.78, 0.8, 0.14),
					0.0,
					3.0,
					Vector3(0.8, 0.4, 0.0),
					2.2
				)
				k += 1
				x += 14.0
			x += 2.0
		y += 14.0


func _build_rain(holder: Node) -> void:
	## Constant rain: one emitter per 40 m chunk that holds walkable ground, so
	## the camera only draws what it can see. Thin streaks that keep upright.
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.74, 0.8, 0.18)
	q.material = m
	b.save_res(q, "rain_streak")
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 0.5, 20)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0, -2, 0)
	b.save_res(pm, "rain_process")
	for cy in range(b.by0, b.by1, CHUNK):
		for cx in range(b.bx0, b.bx1, CHUNK):
			var any := false
			var hsum := 0.0
			var hn := 0
			for yy in range(cy, mini(cy + CHUNK, b.by1), 4):
				for xx in range(cx, mini(cx + CHUNK, b.bx1), 4):
					if b.field_at(b.sd_walk, xx, yy) < 10.0:
						any = true
						hsum += float(b.h_at(xx, yy))
						hn += 1
			if not any:
				continue
			var p := GPUParticles3D.new()
			p.amount = 1400
			p.lifetime = 1.1
			p.preprocess = 1.1
			p.process_material = pm
			p.draw_pass_1 = q
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.position = w3(cx + CHUNK * 0.5, cy + CHUNK * 0.5, hsum / hn + 14.0)
			p.visibility_aabb = AABB(Vector3(-22, -20, -22), Vector3(44, 22, 44))
			b.add(holder, p, "Rain_%d_%d" % [cx, cy])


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
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, p, name)
