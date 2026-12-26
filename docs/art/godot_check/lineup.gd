extends SceneTree
# Three class kits under the game camera, painterly vs PBR (arg style=pbr|painterly).
var frames := 0
var style := "painterly"
var focus := 0.95
var csize := 3.6
var tag := ""
var kits: Array = ["warrior", "ranger", "mage"]
var look := "v1"
var shader: Shader


func _init():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("style="):
			style = a.split("=")[1]
		if a.begins_with("focus="):
			focus = float(a.split("=")[1])
		if a.begins_with("size="):
			csize = float(a.split("=")[1])
		if a.begins_with("kits="):
			kits = Array(a.split("=")[1].split(","))
		if a.begins_with("look="):
			look = a.split("=")[1]
		if a.begins_with("tag="):
			tag = a.split("=")[1]
	shader = load("res://painterly.gdshader")  # copy of assets/shaders/painterly.gdshader
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.6)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.22, 0.26)
	fm.roughness = 1.0
	fl.material_override = fm
	root.add_child(fl)
	if look == "v2":
		_scene_v2(root, env, fl)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.74, 1.0)
	moon.light_energy = 1.3
	moon.rotation_degrees = Vector3(-45, 200, 0)
	if look == "v2":  # soft pale-gold key from low in the sky, the cool fill comes from the shader
		moon.light_color = Color(1.0, 0.9, 0.76)
		moon.light_energy = 1.6
		moon.directional_shadow_max_distance = 40.0
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		moon.rotation_degrees = Vector3(-38, 215, 0)
		moon.shadow_enabled = true
	moon.shadow_enabled = true
	root.add_child(moon)
	var step := 4.5 / kits.size()
	var x := -step * (kits.size() - 1) / 2.0
	for f in kits:
		var kit: Node3D = (
			(load("res://models/emberfall_%s_merged.glb" % f) as PackedScene).instantiate()
		)
		kit.position = Vector3(x, 0, x * -0.3)
		root.add_child(kit)
		var sk: Skeleton3D = kit.find_children("*", "Skeleton3D", true, false)[0]
		for pair in [["LeftUpperArm", 1.0], ["RightUpperArm", -1.0]]:
			var b := sk.find_bone(pair[0])
			var rest := sk.get_bone_rest(b).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(b, rest * Quaternion(Vector3(0, 0, 1), pair[1] * 0.55))
		if style == "painterly":
			for m in kit.find_children("*", "MeshInstance3D", true, false):
				_paint(m)
		var warm := OmniLight3D.new()
		warm.light_color = Color(1.0, 0.62, 0.32)
		warm.light_energy = 0.9
		warm.omni_range = 3.5
		warm.position = Vector3(x + 0.6, 1.3, 1.2)
		root.add_child(warm)
		x += step
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = csize
	cam.rotation_degrees = Vector3(-35, 45, 0)
	cam.position = Vector3(0, focus, 0) + cam.basis.z * 12.0
	root.add_child(cam)
	cam.current = true


func _scene_v2(root: Node3D, env: Environment, fl: MeshInstance3D) -> void:
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.42, 0.62)
	sm.sky_horizon_color = Color(0.72, 0.66, 0.6)
	sm.ground_horizon_color = Color(0.4, 0.38, 0.36)
	sm.ground_bottom_color = Color(0.16, 0.15, 0.15)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.62)
	env.ambient_light_energy = 0.35
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.56, 0.68)
	env.fog_density = 0.012
	env.fog_aerial_perspective = 0.0
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	var gm := ShaderMaterial.new()
	gm.shader = load("res://painted_ground.gdshader")
	fl.material_override = gm
	var rm := ShaderMaterial.new()
	rm.shader = shader
	rm.set_shader_parameter("albedo_color", Color(0.22, 0.22, 0.24))
	rm.set_shader_parameter("metallic_scale", 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		var r := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radial_segments = 10
		sp.rings = 6
		var k := rng.randf_range(0.12, 0.45)
		sp.radius = k
		sp.height = k * rng.randf_range(0.7, 1.2)
		r.mesh = sp
		r.material_override = rm
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(2.6, 5.5)
		r.position = Vector3(cos(ang) * dist, -k * 0.25, sin(ang) * dist)
		r.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf() * 0.5)
		root.add_child(r)


func _paint(mi: MeshInstance3D):
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
		if src == null:
			continue
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
		sm.set_shader_parameter("albedo_color", src.albedo_color)
		sm.set_shader_parameter("emission_tex", src.emission_texture)
		sm.set_shader_parameter("emission_color", Color.WHITE if src.emission_texture else src.emission)
		sm.set_shader_parameter("emission_energy", 3.0 if src.emission_enabled else 0.0)
		sm.set_shader_parameter(
			"mr_tex", src.metallic_texture if src.metallic_texture else src.roughness_texture
		)
		sm.set_shader_parameter("metallic_scale", 1.0 if src.metallic_texture else src.metallic)
		if src.normal_enabled and src.normal_texture:
			sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("use_normal", true)
		mi.set_surface_override_material(s, sm)


func _process(_d):
	frames += 1
	if frames == 30:
		get_root().get_texture().get_image().save_png("res://lineup_%s%s.png" % [style, tag])
		quit()
	return false
