extends SceneTree
# In-engine look check: three kits under the game camera, one arm posed to prove skinning.
var frames := 0

func _init():
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.32, 0.45)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.16, 0.17, 0.2)
	fm.roughness = 0.95
	floor.material_override = fm
	root.add_child(floor)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.55, 0.68, 1.0)
	rim.light_energy = 1.4
	rim.rotation_degrees = Vector3(-35, 160, 0)
	rim.shadow_enabled = true
	root.add_child(rim)
	var x := -1.6
	for f in ["warrior", "ranger", "mage"]:
		var kit: Node3D = (load("res://models/emberfall_%s.glb" % f) as PackedScene).instantiate()
		kit.position = Vector3(x, 0, 0)
		root.add_child(kit)
		var sk: Skeleton3D = kit.find_children("*", "Skeleton3D", true, false)[0]
		var b := sk.find_bone("LeftUpperArm")
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3(0, 0, 1), 0.9))
		var warm := OmniLight3D.new()
		warm.light_color = Color(1.0, 0.62, 0.3)
		warm.light_energy = 0.8
		warm.omni_range = 4.0
		warm.position = Vector3(x + 0.3, 1.5, 0.9)
		root.add_child(warm)
		x += 1.6
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.2
	cam.rotation_degrees = Vector3(-35, 45, 0)
	cam.position = Vector3(0, 1.0, 0) + cam.basis.z * 12.0
	root.add_child(cam)
	cam.current = true

func _process(_d):
	frames += 1
	if frames == 30:
		get_root().get_texture().get_image().save_png("res://ingame.png")
		quit()
	return false
