extends SceneTree
# Hero look check in the real project: the castaway as imported vs PainterlyLook (painterly + hair
# shaders), under a dusk key light, at the game camera (45/35.264 ortho) and close up.
# Judge colour in the renderer the game ships with (Forward+): hair and skin look different in
# opengl3. In the cloud that needs lavapipe (apt install mesa-vulkan-drivers):
# xvfb-run godot --rendering-method forward_plus --rendering-driver vulkan -s res://docs/art/godot_check/hero_look.gd -- look=painted
#   size=18 focus=1.0 out=/tmp/hero_painted_game.png
# light=game (default): the dusk key, sky and painted floor of the game. light=portrait: a review
# rig for close-ups (soft warm key, cool fill, cool rim, neutral dark backdrop, no floor); its
# lights turn with yaw, so every turntable view is lit the same way relative to the camera.
# glb=/path/to.glb shows another export (default: the merged castaway).
# hide=Head_Hair,Other hides meshes by node name (what a hood or helmet does to the hair).
# clips=/path/castaway_mocap_clips_halfjoints.glb clip=roll t=0.35 poses the hero with a mocap clip
# (same bone names); the camera then follows the head when follow=1.
var frames := 0
var look := "painted"
var csize := 18.0
var focus := 1.0
var out := "/tmp/hero_look.png"
var yaw := 45.0
var pitch := 35.264
var ember_on := true
var light := "game"
var glb := "res://docs/art/blender/export/emberfall_castaway_merged.glb"
var hidden := PackedStringArray()
var clips_path := ""
var clip := ""
var clip_time := 0.0
var follow := false
var _hero: Node3D
var _cam: Camera3D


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
			"light":
				light = kv[1]
			"glb":
				glb = kv[1]
			"hide":
				hidden = kv[1].split(",")
			"clips":
				clips_path = kv[1]
			"clip":
				clip = kv[1]
			"t":
				clip_time = float(kv[1])
			"follow":
				follow = kv[1] != "0"
	var root := Node3D.new()
	get_root().add_child(root)
	if light == "portrait":
		_portrait_rig(root)
	else:
		_game_rig(root)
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
	doc.append_from_file(ProjectSettings.globalize_path(glb), state)
	var hero: Node3D = doc.generate_scene(state)
	root.add_child(hero)
	for mesh_name in hidden:
		var mesh := hero.find_child(mesh_name, true, false) as MeshInstance3D
		if mesh == null:
			push_error("hide: no mesh called %s in %s" % [mesh_name, glb])
			continue
		mesh.visible = false
	hero.find_children("*", "Skeleton3D", true, false)[0].add_child(JointHelpers.new())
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
	_hero = hero
	_cam = cam


## The game's dusk setup: sky, painted floor and one warm key light with shadows.
func _game_rig(root: Node3D) -> void:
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


## Review rig for close-ups: soft warm key 40 degrees off the camera, cool fill from the other side,
## cool rim from behind, a dark neutral backdrop and no floor or sky to tint the face.
func _portrait_rig(root: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.12, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.53, 0.6)
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.86)
	key.light_energy = 1.35
	key.rotation_degrees = Vector3(-32, yaw + 40, 0)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 10.0
	key.shadow_blur = 2.0
	root.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.7, 0.78, 0.95)
	fill.light_energy = 0.45
	fill.rotation_degrees = Vector3(-10, yaw - 55, 0)
	root.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.78, 0.86, 1.0)
	rim.light_energy = 0.8
	rim.rotation_degrees = Vector3(-20, yaw + 155, 0)
	root.add_child(rim)


## Poses the hero at clip_time of a clip read from another glb, matching bones by name.
func _pose_hero() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(clips_path, state) != OK:
		push_error("hero_look: cannot read " + clips_path)
		return
	var src := doc.generate_scene(state)
	var players := src.find_children("*", "AnimationPlayer", true, false)
	var anim := (players[0] as AnimationPlayer).get_animation(clip)
	var skel := _hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i in anim.get_track_count():
		var bone := skel.find_bone(anim.track_get_path(i).get_concatenated_subnames())
		if bone < 0:
			continue
		match anim.track_get_type(i):
			Animation.TYPE_POSITION_3D:
				skel.set_bone_pose_position(bone, anim.position_track_interpolate(i, clip_time))
			Animation.TYPE_ROTATION_3D:
				skel.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(i, clip_time))
	if follow:
		var head := skel.get_bone_global_pose(skel.find_bone("Head")).origin
		_cam.position = skel.global_transform * head + _cam.basis.z * 40.0
	src.free()


func _process(_d):
	frames += 1
	if frames == 2 and clip != "":
		_pose_hero()
	if frames == 20:
		get_root().get_texture().get_image().save_png(out)
		quit()
	return false
