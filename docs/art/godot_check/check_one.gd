extends SceneTree
# Loads one glb at runtime (no import step) and checks it against the game's rules.
# godot --headless -s check_one.gd -- PATH.glb KIND
# Prints RESULT ok|fail followed by the details.
const MAX_TRIS := {"mob": 22000, "prop": 8000, "gear": 7000, "character": 31000, "hero": 110000}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0]
	var kind: String = args[1] if args.size() > 1 else "mob"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		print("RESULT fail cannot read ", path)
		quit(1)
		return
	var root := doc.generate_scene(state)
	var problems := []
	var tris := 0
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		for s in mi.mesh.get_surface_count():
			var idx: PackedInt32Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3
		if kind != "prop" and mi.skin == null and not mi.get_parent() is BoneAttachment3D:
			problems.append("unskinned mesh " + mi.name)
	if tris > MAX_TRIS.get(kind.split(":")[0], 22000):
		problems.append("over budget: %d tris" % tris)
	var skels := root.find_children("*", "Skeleton3D", true, false)
	if kind != "prop":
		if skels.is_empty():
			problems.append("no skeleton")
		else:
			var sk: Skeleton3D = skels[0]
			var prof := SkeletonProfileHumanoid.new()
			for i in prof.bone_size:
				if sk.find_bone(prof.get_bone_name(i)) < 0:
					problems.append("missing bone " + prof.get_bone_name(i))
	var aabb := AABB()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		aabb = aabb.merge((m as MeshInstance3D).get_aabb())
	var status := "ok" if problems.is_empty() else "fail"
	print("RESULT %s tris=%d size=%s problems=%s" % [status, tris, aabb.size, problems])
	root.free()
	quit(0 if problems.is_empty() else 1)
