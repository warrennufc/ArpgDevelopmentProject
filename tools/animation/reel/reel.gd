extends SceneTree
## Films clips on a body with the real game camera, on CPU, in seconds (no Blender, no GPU).
##
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path tools/animation/reel \
##     --resolution 1280x720 --script res://reel.gd -- <reel.json> <out_dir>
## then: ffmpeg -framerate 30 -i <out_dir>/%05d.jpg -pix_fmt yuv420p out.mp4
##
## reel.json: {"camera": "game" | "close" | "side" | "front", "size": 4.0, "fps": 30, "speed": 1.0,
##   "seconds": 2.0, "follow": 0, "lanes": [{"body": "a.glb", "lib": "clips.glb", "label": "old",
##   "at": [x, z], "yaw": 0, "sequence": [{"clip": "leap", "seconds": 0.6, "travel": [[t, metres], ...],
##   "rate": 1.0, "hide": false}]}]}
## "travel" is the metres covered along the lane's facing at time t in that step (linear between points).
## "at" is the lane's start on the ground; "follow" is the lane the camera follows (-1 = stay still).
## The bodies face +Z in Godot (glTF front) at yaw 0; "yaw" turns that front.

const PITCH := -35.264
const YAW := 45.0
## The game's own script: this folder is a project of its own, so it is read from outside it.
var joint_helpers := ProjectSettings.globalize_path("res://").path_join("../../../scripts/art/joint_helpers.gd")

var lanes: Array[Dictionary] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	DirAccess.make_dir_recursive_absolute(args[1])
	_run(spec, args[1])


func _run(spec: Dictionary, out: String) -> void:
	_stage()
	for lane: Dictionary in spec["lanes"]:
		lanes.append(_lane(lane))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = spec.get("size", 18.0 if spec.get("camera", "game") == "game" else 2.6)
	cam.far = 200.0
	root.add_child(cam)
	var angles: Dictionary = {
		"game": Vector3(PITCH, YAW, 0),
		"close": Vector3(PITCH, YAW, 0),
		"side": Vector3(-4, 90, 0),
		"front": Vector3(-4, 0, 0)
	}
	cam.rotation_degrees = angles[spec.get("camera", "game")]
	var fps: float = spec.get("fps", 30)
	var speed: float = spec.get("speed", 1.0)
	var frames := int(float(spec["seconds"]) * fps / speed)
	var follow: int = spec.get("follow", 0)
	await process_frame
	for i in frames:
		var t := i / fps * speed
		for lane in lanes:
			_pose(lane, t)
		var focus := Vector3.ZERO
		if follow >= 0:
			focus = lanes[follow]["root"].position
		var centre: Array = spec.get("centre", [0, 0.9, 0])
		focus += Vector3(centre[0], centre[1], centre[2])
		cam.position = focus + cam.basis.z * 40.0
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out, i], 0.92)
	quit()


func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.78, 0.9)
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 15, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor_mesh.mesh = plane
	# A half-metre grid makes foot sliding easy to see.
	var shader := Shader.new()
	shader.code = """shader_type spatial;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){ vec2 g = abs(fract(w.xz * 2.0) - 0.5); float l = step(0.485, max(g.x, g.y));
ALBEDO = mix(vec3(0.20, 0.21, 0.20), vec3(0.42, 0.43, 0.40), l); ROUGHNESS = 1.0; }"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	floor_mesh.material_override = mat
	root.add_child(floor_mesh)


func _load(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("cannot load " + path)
	return doc.generate_scene(state, 60.0)


func _lane(lane: Dictionary) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var body := _load(lane["body"])
	holder.add_child(body)
	var player := AnimationPlayer.new()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.add_child(load(joint_helpers).new())
	skeleton.get_parent().add_child(player)
	player.root_node = player.get_path_to(skeleton.get_parent())
	var library := AnimationLibrary.new()
	var lib := _load(lane.get("lib", lane["body"]))
	var source: AnimationPlayer = lib.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in source.get_animation_list():
		var anim: Animation = source.get_animation(clip)
		for track in range(anim.get_track_count() - 1, -1, -1):
			var bone := String(anim.track_get_path(track).get_concatenated_subnames())
			if skeleton.find_bone(bone) < 0:
				anim.remove_track(track)
			else:
				anim.track_set_path(track, NodePath("%s:%s" % [skeleton.name, bone]))
		library.add_animation(clip.replace("/", "_"), anim)
	player.add_animation_library("", library)
	lib.free()
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var at: Array = lane.get("at", [0, 0])
	if lane.has("label"):
		var label := Label3D.new()
		label.text = lane["label"]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.004
		label.position = Vector3(0, 2.25, 0)
		holder.add_child(label)
	holder.rotation_degrees.y = lane.get("yaw", 0.0)
	return {
		"root": holder,
		"player": player,
		"skeleton": skeleton,
		"start": Vector3(at[0], 0, at[1]),
		"sequence": lane["sequence"],
	}


func _pose(lane: Dictionary, t: float) -> void:
	var holder: Node3D = lane["root"]
	var done := 0.0
	var start := 0.0
	var steps: Array = lane["sequence"]
	for i in steps.size():
		var step: Dictionary = steps[i]
		var local := t - start
		var length: float = step["seconds"]
		if local < length or i == steps.size() - 1:
			local = minf(local, length)
			var player: AnimationPlayer = lane["player"]
			var anim := player.get_animation(step["clip"])
			if anim == null:
				push_error("no clip " + str(step["clip"]))
				return
			var at := local * float(step.get("rate", 1.0))
			at = fmod(at, anim.length) if step.get("loop", false) else minf(at, anim.length)
			(lane["skeleton"] as Skeleton3D).reset_bone_poses()
			player.play(step["clip"])
			player.seek(at, true)
			done += _travel(step, local)
			holder.visible = not step.get("hide", false)
			break
		done += _travel(step, length)
		start += length
	holder.position = lane["start"] + holder.basis.z * done


func _travel(step: Dictionary, t: float) -> float:
	var points: Array = step.get("travel", [])
	if points.is_empty():
		return 0.0
	for i in range(1, points.size()):
		if t <= points[i][0]:
			return lerpf(points[i - 1][1], points[i][1], inverse_lerp(points[i - 1][0], points[i][0], t))
	return points[-1][1]
