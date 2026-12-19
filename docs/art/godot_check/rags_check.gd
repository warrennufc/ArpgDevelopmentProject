extends SceneTree
## Renders the castaway rags outfit (weapons hidden) in six run phases and four
## frames around the highest overhead swing, from the game camera, front and
## back. Clips glb: project files vfx/animation/castaway_mocap_clips.glb.
## xvfb-run -a godot --path <tmp project> --rendering-driver opengl3 -s rags_check.gd

var out := "/tmp/rags_check/frames"


func _initialize() -> void:
	_go()


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r:
			return r
	return null


func _go() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(out)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file("/tmp/rags_check/castaway_mocap_clips.glb", st) != OK:
		printerr("load fail"); quit(1); return
	var scene: Node3D = doc.generate_scene(st)
	root.add_child(scene)
	var ap: AnimationPlayer = _find(scene, "AnimationPlayer")
	var sk: Skeleton3D = _find(scene, "Skeleton3D")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.19, 0.24)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.7)
	e.ambient_light_energy = 0.6
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.3
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3
	root.add_child(cam)
	cam.make_current()
	root.size = Vector2i(512, 640)
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var keep := false
		for pre in ["Body", "Chest", "Head", "Legs", "Feet", "Hands"]:
			if m.name.begins_with(pre):
				keep = true
		print(m.name, " ", m.get_parent().name, " keep=", keep)
		m.visible = keep
	var hand := sk.find_bone("RightHand")
	var head := sk.find_bone("Head")
	# Find the overhead peak: the frame where the right hand is highest above the head.
	var best := ["", 0.0, -9.0]
	for clip in ["sword_a", "sword_b", "sword_c", "sword_a_heavy", "sword_b_heavy", "sword_c_heavy", "sword_attack", "sword_attack_heavy", "sword_combo"]:
		if not ap.has_animation(clip):
			continue
		var length := ap.get_animation(clip).length
		ap.play(clip)
		var t := 0.0
		while t < length:
			ap.seek(t, true)
			sk.force_update_all_bone_transforms()
			var h := sk.get_bone_global_pose(hand).origin.y - sk.get_bone_global_pose(head).origin.y
			if h > best[2]:
				best = [clip, t, h]
			t += 1.0 / 30.0
	print("overhead peak: ", best)
	var shots := []
	var run_len := ap.get_animation("run").length
	for i in 6:
		shots.append(["run", run_len * i / 6.0, "run_%d" % i])
	var swing_len := ap.get_animation(best[0]).length
	for dt in [-0.3, -0.15, 0.0, 0.15]:
		shots.append([best[0], clampf(best[1] + dt, 0.0, swing_len - 0.01), "swing_%+.2f" % dt])
	var views := {
		"iso": [deg_to_rad(45.0), deg_to_rad(-35.0)],
		"front": [deg_to_rad(20.0), deg_to_rad(-8.0)],
		"back": [deg_to_rad(200.0), deg_to_rad(-8.0)],
	}
	for s in shots:
		ap.play(s[0])
		ap.seek(s[1], true)
		ap.pause()
		sk.force_update_all_bone_transforms()
		var hips := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Hips")).origin)
		for v in views:
			var yaw: float = views[v][0]
			var pitch: float = views[v][1]
			var b := Basis.from_euler(Vector3(pitch, yaw, 0), EULER_ORDER_YXZ)
			var target := Vector3(hips.x, 0.95, hips.z)
			cam.global_transform = Transform3D(b, target + b.z * 6.0)
			for k in 3:
				await process_frame
			var img := root.get_texture().get_image()
			img.save_png("%s/%s_%s.png" % [out, s[2], v])
	print("clip ", best[0], " len ", swing_len)
	quit(0)
