extends SceneTree
# Checks each character glb against Godot's humanoid profile.
func _init():
	var prof := SkeletonProfileHumanoid.new()
	var want := {}
	for i in prof.bone_size:
		want[prof.get_bone_name(i)] = true
	for f in ["base_body", "warrior", "ranger", "mage", "weapons"]:
		var ps: PackedScene = load("res://models/emberfall_%s.glb" % f)
		var root := ps.instantiate()
		var skels := root.find_children("*", "Skeleton3D", true, false)
		var meshes := root.find_children("*", "MeshInstance3D", true, false)
		var line := "%s: skeletons=%d meshes=%d" % [f, skels.size(), meshes.size()]
		if skels.size() > 0:
			var sk: Skeleton3D = skels[0]
			var have := {}
			for b in sk.get_bone_count():
				have[sk.get_bone_name(b)] = true
			var missing := []
			for n in want:
				if not have.has(n):
					missing.append(n)
			var extra := []
			for n in have:
				if not want.has(n):
					extra.append(n)
			line += " bones=%d missing=%s extra=%s" % [sk.get_bone_count(), missing, extra]
		var tris := 0
		var unskinned := []
		var mats := {}
		for m in meshes:
			var mi: MeshInstance3D = m
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				tris += idx.size() / 3
				var mat := mi.mesh.surface_get_material(s)
				if mat:
					mats[mat.resource_name] = true
			if mi.skin == null and not mi.get_parent() is BoneAttachment3D:
				unskinned.append(mi.name)
		line += " tris=%d mats=%s unskinned/unattached=%s" % [tris, mats.keys(), unskinned]
		print(line)
		root.free()
	quit()
