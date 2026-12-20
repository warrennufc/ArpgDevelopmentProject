extends SceneTree
# Hero look check in the real project: the castaway as imported vs PainterlyLook (painterly + hair
# shaders), under a dusk key light, at the game camera (45/35.264 ortho) and close up.
# xvfb-run godot --rendering-driver opengl3 -s res://docs/art/godot_check/hero_look.gd -- look=painted
#   size=18 focus=1.0 out=/tmp/hero_painted_game.png
var frames := 0
var look := "painted"
var csize := 18.0
var focus := 1.0
var out := "/tmp/hero_look.png"
var yaw := 45.0
var pitch := 35.264
var ember_on := true


func _init():
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"look":
				look = kv[1]
			"size":
				csize = float(kv[1])
			"focus":
				focus = float(kv[1])
			"out":
				out = kv[1]
			"yaw":
				yaw = float(kv[1])
			"pitch":
				pitch = float(kv[1])
			"ember":
				ember_on = kv[1] != "0"
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.42, 0.62)
	sm.sky_horizon_color = Color(0.72, 0.66, 0.6)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.62)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	fl.mesh = pm
	var gm := ShaderMaterial.new()
	gm.shader = load("res://assets/shaders/painted_ground.gdshader")
	fl.material_override = gm
	root.add_child(fl)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.76)
	key.light_energy = 1.6
	key.rotation_degrees = Vector3(-38, 215, 0)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 40.0
	root.add_child(key)
	var ember := OmniLight3D.new()  # the hero's chest ember: the warm safe circle
	ember.light_color = Color(1.0, 0.62, 0.32)
	ember.light_energy = 0.9
	ember.omni_range = 3.5
	ember.position = Vector3(0.5, 1.3, 1.0)
	if ember_on:
		root.add_child(ember)
	# docs/ is not imported by the project, so read the glb at runtime
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(
		ProjectSettings.globalize_path("res://docs/art/blender/export/emberfall_castaway_merged.glb"), state
	)
	var hero: Node3D = doc.generate_scene(state)
	root.add_child(hero)
	if look == "painted":
		print("RESTYLED ", PainterlyLook.apply(hero))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = csize
	cam.rotation_degrees = Vector3(-pitch, yaw, 0)
	cam.position = Vector3(0, focus, 0) + cam.basis.z * 40.0
	cam.far = 160.0
	root.add_child(cam)
	cam.current = true


func _process(_d):
	frames += 1
	if frames == 20:
		get_root().get_texture().get_image().save_png(out)
		quit()
	return false
