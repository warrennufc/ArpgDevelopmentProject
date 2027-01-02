class_name FxFactory
extends RefCounted
## Builds the placeholder VFX pieces from code: additive glow sprites,
## one-shot particle bursts, flashing lights, shockwave rings, floor decals
## and damage numbers. Everything frees itself when done.
##
## Particles use CPUParticles3D so they render the same on every renderer
## (including Compatibility and headless clip capture).

static var _glow_texture: Texture2D
static var _materials := {}


## A soft round additive texture shared by every glow and particle.
static func glow_texture() -> Texture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.25, Color(1, 1, 1, 0.7))
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_glow_texture = tex
	return _glow_texture


## Unshaded material; additive for light, mixed for smoke, dust and ichor.
static func sprite_material(additive := true, billboard := true) -> StandardMaterial3D:
	var key := "%s_%s" % [additive, billboard]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if additive:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_texture = glow_texture()
		mat.vertex_color_use_as_albedo = true
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if billboard:
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_materials[key] = mat
	return _materials[key]


static func free_after(node: Node, seconds: float) -> void:
	var timer := node.get_tree().create_timer(seconds, false)
	timer.timeout.connect(node.queue_free)


static func fade_ramp(color: Color) -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color.darkened(0.4), 0.0))
	return ramp


## Particle emitter. One-shot bursts free themselves; continuous ones
## (one_shot false) keep emitting until the caller frees them.
static func particles(
	parent: Node,
	at: Vector3,
	color: Color,
	options := {},
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	# CPUParticles3D starts emitting the moment it enters the tree; with world
	# coordinates the first particles would spawn wherever the node sits then
	# (the parent's origin). Hold it until it stands where it was aimed.
	p.emitting = false
	var quad := QuadMesh.new()
	var size: float = options.get("size", 0.12)
	quad.size = Vector2(size, size)
	quad.material = sprite_material(options.get("additive", true))
	p.mesh = quad
	p.amount = options.get("amount", 16)
	p.lifetime = options.get("lifetime", 0.4)
	p.one_shot = options.get("one_shot", true)
	p.explosiveness = options.get("explosiveness", 1.0 if p.one_shot else 0.0)
	p.direction = options.get("direction", Vector3.UP)
	p.spread = options.get("spread", 180.0)
	p.initial_velocity_min = options.get("speed_min", 1.0)
	p.initial_velocity_max = options.get("speed_max", 4.0)
	p.gravity = options.get("gravity", Vector3(0, -6, 0))
	p.damping_min = options.get("damping", 0.0)
	p.damping_max = options.get("damping", 0.0)
	p.scale_amount_min = options.get("scale_min", 0.5)
	p.scale_amount_max = options.get("scale_max", 1.2)
	p.color_ramp = fade_ramp(color)
	p.local_coords = options.get("local", false)
	var box: Vector3 = options.get("box", Vector3.ZERO)
	var radius: float = options.get("ring", 0.0)
	if box != Vector3.ZERO:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = box
	elif radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = radius
		p.emission_ring_inner_radius = radius * 0.8
		p.emission_ring_height = 0.05
	parent.add_child(p)
	p.global_position = at
	p.restart()
	if p.one_shot and not options.get("kept", false):
		free_after(p, p.lifetime + 0.2)
	return p


## A glowing billboard sprite (cast glow, projectile core, impact flash).
static func glow(parent: Node, at: Vector3, color: Color, size: float) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var mat := sprite_material(true).duplicate() as StandardMaterial3D
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = false
	mat.albedo_color = color
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.global_position = at
	return node


static func light(
	parent: Node, at: Vector3, color: Color, energy: float, reach := 5.0
) -> OmniLight3D:
	var omni := OmniLight3D.new()
	omni.light_color = color
	omni.light_energy = energy
	omni.omni_range = reach
	omni.omni_attenuation = 1.2
	parent.add_child(omni)
	omni.global_position = at
	return omni


## A light that flares to energy and fades out, freeing itself.
static func flash_light(
	parent: Node, at: Vector3, color: Color, energy: float, seconds := 0.35, reach := 6.0
) -> OmniLight3D:
	var omni := light(parent, at, color, energy, reach)
	var tween := omni.create_tween()
	tween.tween_property(omni, "light_energy", 0.0, seconds).set_ease(Tween.EASE_OUT)
	tween.tween_callback(omni.queue_free)
	return omni


## A flat ring on the floor that expands to radius and fades (shockwaves, splash).
static func ring(parent: Node, at: Vector3, color: Color, radius: float, seconds := 0.35) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.85
	mesh.outer_radius = 1.0
	mesh.rings = 48
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.global_position = at + Vector3(0, 0.03, 0)
	node.scale = Vector3(0.1, 0.02, 0.1)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(radius, 0.02, radius), seconds).set_ease(
		Tween.EASE_OUT
	)
	tween.tween_property(mat, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)


## A floor mark (cracks, scorch) that fades after hold seconds.
static func floor_mark(
	parent: Node, at: Vector3, color: Color, radius: float, hold := 2.0, rough := 0.0
) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(radius * 2.0, radius * 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _crack_texture(rough)
	mat.albedo_color = color
	mesh.material = mat
	var mark := MeshInstance3D.new()
	mark.mesh = mesh
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mark)
	mark.global_position = at + Vector3(0, 0.015, 0)
	mark.rotation.y = randf() * TAU
	var tween := mark.create_tween()
	tween.tween_interval(hold)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.8)
	tween.tween_callback(mark.queue_free)


static func _crack_texture(rough: float) -> Texture2D:
	var key := "crack_%s" % rough
	if not _materials.has(key):
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.035 + rough * 0.04
		var tex := NoiseTexture2D.new()
		tex.noise = noise
		tex.width = 128
		tex.height = 128
		tex.invert = true
		tex.as_normal_map = false
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0, 0, 0, 0))
		ramp.set_color(1, Color(0.05, 0.05, 0.06, 1))
		ramp.add_point(0.86, Color(0, 0, 0, 0))
		tex.color_ramp = ramp
		_materials[key] = tex
	return _materials[key]


## Damage number: rises, scales up 20% then settles, fades in 0.6 s.
static func damage_number(parent: Node, at: Vector3, amount: int, crit := false) -> void:
	var label := Label3D.new()
	label.text = str(amount)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 64 if crit else 44
	label.outline_size = 10
	label.pixel_size = 0.006
	label.modulate = Color(1.0, 0.86, 0.3) if crit else Color(1, 1, 1)
	label.outline_modulate = Color(0.05, 0.04, 0.03, 0.9)
	parent.add_child(label)
	label.global_position = at
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector3.ONE * 1.2, 0.1)
	tween.parallel().tween_property(label, "global_position:y", at.y + 0.6, 0.3)
	tween.tween_property(label, "scale", Vector3.ONE, 0.1)
	tween.parallel().tween_property(label, "global_position:y", at.y + 0.9, 0.3)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)
