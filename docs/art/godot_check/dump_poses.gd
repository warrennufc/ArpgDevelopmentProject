extends SceneTree
# Writes how far every bone has moved from rest, as the game draws it (JointHelpers included), for
# poses taken through every clip of the given libraries. docs/art/blender/drop_showing_skin.py reads it.
# godot --headless -s res://docs/art/godot_check/dump_poses.gd -- body=res://assets/models/soldier/soldier.glb \
#   out=/tmp/poses.bin clips=res://assets/animation/hero_locomotion.glb,/path/more.glb step=0.12
# drape=1 lays the skirt too, as SkirtDrape does under a piece marked heavy_skirt: for gear/pokes.py.
# out: float32, poses x bones x 4 columns (x, y, z axis, origin) x 3. out.json: names of both.
const MOST_PER_CLIP := 24


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var step := float(args.get("step", "0.12"))
	var body := ClipLibrary.load_scene(args["body"])
	root.add_child(body)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.add_child(JointHelpers.new())
	if args.get("drape", "0") == "1":
		skeleton.add_child(SkirtDrape.new())
	var values := PackedFloat32Array()
	var read := func() -> void:
		for bone in skeleton.get_bone_count():
			var rest := skeleton.get_bone_global_rest(bone)
			var move := skeleton.get_bone_global_pose(bone) * rest.affine_inverse()
			for column: Vector3 in [move.basis.x, move.basis.y, move.basis.z, move.origin]:
				values.append_array([column.x, column.y, column.z])
	var names: Array[String] = []
	for path: String in args["clips"].split(","):
		var library := ClipLibrary.open(path)
		for clip: ClipLibrary.Clip in library.clips.values():
			var count := clampi(int(clip.length / step), 2, MOST_PER_CLIP)
			for i in count:
				var seconds := clip.length * i / count
				_pose(skeleton, clip.animation, seconds)
				# the helpers' turns are only there while the skeleton says it has updated
				await process_frame
				skeleton.skeleton_updated.connect(read, CONNECT_ONE_SHOT)
				await process_frame
				names.append("%s@%.2f" % [clip.name, seconds])
	var bones: Array[String] = []
	for bone in skeleton.get_bone_count():
		bones.append(skeleton.get_bone_name(bone))
	assert(values.size() == names.size() * bones.size() * 12, "one reading a pose")
	FileAccess.open(args["out"], FileAccess.WRITE).store_buffer(values.to_byte_array())
	var about := JSON.stringify({"poses": names, "bones": bones})
	FileAccess.open(args["out"] + ".json", FileAccess.WRITE).store_string(about)
	print("%d poses" % names.size())
	quit()


func _pose(skeleton: Skeleton3D, animation: Animation, seconds: float) -> void:
	skeleton.reset_bone_poses()
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := skeleton.find_bone(animation.track_get_path(track).get_concatenated_subnames())
		if bone >= 0:
			var turn := animation.rotation_track_interpolate(track, seconds)
			skeleton.set_bone_pose_rotation(bone, turn)
