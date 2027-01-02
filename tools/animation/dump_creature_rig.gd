extends SceneTree
## Writes the skeleton a procedural creature makes in code to a json, for the
## Blender script that models its body:
##   godot --headless --script res://tools/animation/dump_creature_rig.gd -- shellback_crab OUT.json
## Bones are flat, so each rest is in the creature's frame: origin, then the x, y
## and z axes. Legs and arms list hip, foot and bone lengths.


func _initialize() -> void:
	await process_frame
	var given := OS.get_cmdline_user_args()
	var path := "res://scenes/world/mobs/%s.tscn" % given[0]
	var creature: ProceduralCreature = (load(path) as PackedScene).instantiate()
	root.add_child(creature)
	var skeleton := creature.skeleton
	var bones := []
	for i in skeleton.get_bone_count():
		var rest := skeleton.get_bone_global_rest(i)
		var axes := [rest.origin, rest.basis.x, rest.basis.y, rest.basis.z]
		bones.append({"name": skeleton.get_bone_name(i), "rest": axes.map(_list)})
	var made := {
		"creature": given[0],
		"bones": bones,
		"legs": creature.data.legs.map(_limb),
		"arms": creature.data.arms.map(_limb),
	}
	var file := FileAccess.open(given[1], FileAccess.WRITE)
	file.store_string(JSON.stringify(made, "\t") + "\n")
	file.close()
	print("%d bones to %s" % [bones.size(), given[1]])
	quit()


func _limb(leg: LegSpec) -> Dictionary:
	return {
		"hip": _list(leg.hip),
		"foot": _list(leg.foot),
		"lengths": [leg.upper, leg.middle, leg.lower, leg.tip],
	}


func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.000001), snappedf(v.y, 0.000001), snappedf(v.z, 0.000001)]
