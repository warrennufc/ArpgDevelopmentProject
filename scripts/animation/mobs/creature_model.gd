class_name CreatureModel
extends RefCounted
## Hangs Art's skinned glb on the skeleton a [ProceduralCreature] makes in code.
##
## The glb is modelled in the creature's own frame, standing in the rest pose of
## that skeleton, and its bones carry the same names. Only the names and weights
## are taken from it: where a bone rests comes from the code-made skeleton, so
## the roll a modelling program gives its bones can never twist the body.

## Bones carry the mesh well outside its rest box.
const CULL_MARGIN := 2.0
## Where an imported material keeps its painted version, so every crab shares one
## and it goes when the model does.
const PAINTED := &"painted"


## Hangs every mesh of model on skeleton, which must stand at rest. Returns the
## new meshes by their name in the glb. Painted as the other characters are:
## tune is a set of painterly.gdshader parameters by material name.
static func dress(skeleton: Skeleton3D, model: PackedScene, tune := {}) -> Dictionary:
	var parts := {}
	var source := model.instantiate()
	for node in source.find_children("*", "MeshInstance3D", true, false):
		var from := node as MeshInstance3D
		if from.skin == null:
			push_error("%s has no skin weights" % from.name)
			continue
		var part := MeshInstance3D.new()
		part.name = from.name
		part.mesh = from.mesh
		part.skin = bind(skeleton, from)
		part.extra_cull_margin = CULL_MARGIN
		for i in from.mesh.get_surface_count():
			part.set_surface_override_material(i, paint(from.get_active_material(i), tune))
		skeleton.add_child(part)
		part.skeleton = part.get_path_to(skeleton)
		parts[StringName(from.name)] = part
	source.free()
	return parts


## The skin of a glb's mesh, tied by bone name to the rests of skeleton.
static func bind(skeleton: Skeleton3D, from: MeshInstance3D) -> Skin:
	var skin := Skin.new()
	for i in from.skin.get_bind_count():
		var bone_name := bone_of(from, i)
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			push_error("%s: the rig has no bone %s" % [from.name, bone_name])
			skin.add_named_bind(bone_name, Transform3D.IDENTITY)
			continue
		skin.add_bind(bone, skeleton.get_bone_global_rest(bone).affine_inverse())
		skin.set_bind_name(i, bone_name)
	return skin


## The bone the i-th bind of an imported mesh hangs on. Imported scenes name it,
## a glb read at runtime numbers it.
static func bone_of(from: MeshInstance3D, i: int) -> StringName:
	var named := from.skin.get_bind_name(i)
	if named != &"":
		return named
	var own := from.get_node_or_null(from.skeleton) as Skeleton3D
	return StringName(own.get_bone_name(from.skin.get_bind_bone(i))) if own else &""


## The painterly version of an imported material, made once and shared. Give a
## part that has to change by itself (eyes going out) a material of its own.
static func paint(source: Material, tune := {}) -> Material:
	var src := source as BaseMaterial3D
	if src == null or not PainterlyLook.should_restyle(src):
		return source
	if not src.has_meta(PAINTED):
		var look := PainterlyLook.restyle(src)
		var own: Dictionary = tune.get(src.resource_name, {})
		for key: String in own:
			look.set_shader_parameter(key, own[key])
		src.set_meta(PAINTED, look)
	return src.get_meta(PAINTED)


## Triangles in a set of parts from dress().
static func triangles(parts: Dictionary) -> int:
	var count := 0
	for part: MeshInstance3D in parts.values():
		for i in part.mesh.get_surface_count():
			count += (part.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
	return count
