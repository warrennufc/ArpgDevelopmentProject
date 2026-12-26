extends SceneTree
# Emberfall graphics benchmark: hero + N enemies, skill VFX, dynamic lights, game camera.
# godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s bench.gd -- enemies=50 merged=1 lights=12 vfx=16 shadows=1 shot=0
var cfg := {"enemies": 50, "merged": 1, "lights": 12, "vfx": 16, "shadows": 1, "shot": 0, "style": "pbr"}
var frames := 0
var t0 := 0
var ms: Array[float] = []
var skels: Array[Skeleton3D] = []
var movers: Array[Node3D] = []
var bursts: Array[GPUParticles3D] = []
var last := 0
var toon: Shader


func _init():
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		cfg[kv[0]] = kv[1] if kv[0] == "style" else int(kv[1])
	toon = load("res://painterly.gdshader")  # copy of assets/shaders/painterly.gdshader
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.37, 0.5)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	if cfg.style == "toon":
		env.ambient_light_color = Color(0.42, 0.5, 0.66)
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.25
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.21, 0.24) if cfg.style == "pbr" else Color(0.27, 0.33, 0.3)
	fm.roughness = 0.95
	fl.material_override = fm
	root.add_child(fl)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.6, 0.72, 1.0)
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-50, 150, 0)
	sun.shadow_enabled = cfg.shadows == 1
	root.add_child(sun)
	var suffix := "_merged" if cfg.merged == 1 else ""
	var kits := ["warrior", "ranger", "mage"]
	var hero := _spawn(root, "warrior" + suffix, Vector3.ZERO)
	var ember := OmniLight3D.new()
	ember.light_color = Color(1.0, 0.6, 0.28)
	ember.light_energy = 1.4
	ember.omni_range = 6.5
	ember.position = Vector3(0, 1.4, 0.2)
	hero.add_child(ember)
	for i in cfg.enemies:
		var ang: float = TAU * i / max(1, cfg.enemies)
		var r: float = 2.2 + float(i % 4) * 1.1
		var e := _spawn(root, kits[i % 3] + suffix, Vector3(cos(ang) * r, 0, sin(ang) * r))
		e.look_at(Vector3.ZERO, Vector3.UP, true)
		movers.append(e)
	for i in max(0, cfg.lights - 1):
		var l := OmniLight3D.new()
		l.light_color = [Color(1, 0.5, 0.2), Color(0.4, 0.7, 1), Color(0.7, 1, 0.3)][i % 3]
		l.light_energy = 1.2
		l.omni_range = 3.5
		var ang2: float = TAU * i / max(1, cfg.lights - 1)
		l.position = Vector3(cos(ang2) * 4.5, 0.8, sin(ang2) * 4.5)
		root.add_child(l)
	for i in cfg.vfx:
		var p := GPUParticles3D.new()
		p.amount = 64
		p.lifetime = 0.6
		p.explosiveness = 0.9
		var pp := ParticleProcessMaterial.new()
		pp.direction = Vector3.UP
		pp.spread = 70.0
		pp.initial_velocity_min = 2.0
		pp.initial_velocity_max = 4.0
		pp.gravity = Vector3(0, -6, 0)
		pp.scale_min = 0.6
		pp.scale_max = 1.2
		p.process_material = pp
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var qm := StandardMaterial3D.new()
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qm.albedo_color = [Color(2.5, 1.1, 0.3), Color(0.6, 1.4, 2.5), Color(1.6, 0.6, 2.2)][i % 3]
		q.material = qm
		p.draw_pass_1 = q
		var ang3: float = TAU * i / max(1, cfg.vfx)
		p.position = Vector3(cos(ang3) * 3.0, 1.0, sin(ang3) * 3.0)
		root.add_child(p)
		bursts.append(p)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 14.0 if cfg.shot == 0 else 6.0
	cam.rotation_degrees = Vector3(-35, 45, 0)
	cam.position = Vector3(0, 0.8, 0) + cam.basis.z * 30.0
	cam.far = 80.0
	root.add_child(cam)
	cam.current = true


func _spawn(root: Node3D, name: String, at: Vector3) -> Node3D:
	var n: Node3D = (load("res://models/emberfall_%s.glb" % name) as PackedScene).instantiate()
	n.position = at
	root.add_child(n)
	skels.append(n.find_children("*", "Skeleton3D", true, false)[0])
	if cfg.style == "toon":
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = m
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if src == null:
					continue
				var sm := ShaderMaterial.new()
				sm.shader = toon
				sm.set_shader_parameter("albedo_tex", src.albedo_texture)
				sm.set_shader_parameter("albedo_color", src.albedo_color)
				sm.set_shader_parameter("emission_tex", src.emission_texture)
				sm.set_shader_parameter("emission_color", Color.WHITE if src.emission_texture else src.emission)
				sm.set_shader_parameter("emission_energy", 3.0 if src.emission_enabled else 0.0)
				sm.set_shader_parameter("mr_tex", src.metallic_texture if src.metallic_texture else src.roughness_texture)
				sm.set_shader_parameter("metallic_scale", 1.0 if src.metallic_texture else src.metallic)
				if src.normal_enabled and src.normal_texture:
					sm.set_shader_parameter("normal_tex", src.normal_texture)
					sm.set_shader_parameter("use_normal", true)
				mi.set_surface_override_material(s, sm)
	return n


func _process(delta):
	frames += 1
	var t := Time.get_ticks_msec() / 1000.0
	# procedural walk cycle on every skeleton (stands in for animation playback cost)
	var k := 0
	for sk in skels:
		var ph := t * 6.0 + k
		for pair in [["LeftUpperLeg", 0.5], ["RightUpperLeg", -0.5], ["LeftUpperArm", -0.35], ["RightUpperArm", 0.35], ["Spine", 0.05]]:
			var b := sk.find_bone(pair[0])
			var rest := sk.get_bone_rest(b).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(b, rest * Quaternion(Vector3.RIGHT, sin(ph) * pair[1]))
		k += 1
	for i in movers.size():
		movers[i].rotate_y(delta * 0.2)
	if frames % 20 == 0:
		for b in bursts:
			b.restart()
	var now := Time.get_ticks_usec()
	if frames > 30 and last > 0:
		ms.append((now - last) / 1000.0)
	last = now
	if cfg.shot == 1 and frames == 40:
		get_root().get_texture().get_image().save_png("res://shot_%s.png" % cfg.style)
		quit()
	if frames == 150:
		ms.sort()
		var avg := 0.0
		for m in ms:
			avg += m
		avg /= ms.size()
		print("RESULT ", cfg, " avg_ms=%.1f p50=%.1f draw_calls=%d prims=%d objects=%d"
			% [avg, ms[ms.size() / 2],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		quit()
	return false
