class_name WornGear
extends Node
## Puts armour from the gear pipeline on a hero and takes it off again.
##
## Add as a child of the hero's Skeleton3D. Every piece is a glb skinned to the
## same bones as the body (docs/art/character-rig-standard.md), so its meshes are
## moved onto the hero's skeleton and follow every pose, helper bones included.
## Decides no rules: who may wear what belongs to the item and its owner.

## The meshes worn now are not the same as a moment ago.
signal changed

enum Slot { HEAD, CHEST, GLOVES, BOOTS, BELT }

## Hair is hidden under every head piece; the short scalp shell stays (armour.md section 9).
const HAIR_MESH := "Head_Hair*"
const SCALP_MESH := "Head_HairBase"
## How far a bone may rest from where the piece was made for it, in metres and in the
## length its axes may differ by.
const SAME_REST := 0.002
const SAME_TURN := 0.01

var _worn := {}


## Wears [param piece], taking off what was in that slot. Returns false, and changes
## nothing, when the piece is made for another skeleton.
func wear(slot: Slot, piece: PackedScene) -> bool:
	var skeleton := get_parent() as Skeleton3D
	if not fits(piece, skeleton):
		push_error("%s does not fit this skeleton" % piece.resource_path)
		return false
	_remove(slot)
	var made := piece.instantiate()
	_worn[slot] = _meshes_of(made)
	for mesh: MeshInstance3D in _worn[slot]:
		mesh.owner = null
		mesh.get_parent().remove_child(mesh)
		skeleton.add_child(mesh)
		mesh.transform = Transform3D.IDENTITY
		mesh.skeleton = mesh.get_path_to(skeleton)
		PainterlyLook.apply(mesh)
	made.free()
	_show_hair()
	changed.emit()
	return true


func take_off(slot: Slot) -> void:
	if not _worn.has(slot):
		return
	_remove(slot)
	_show_hair()
	changed.emit()


func is_wearing(slot: Slot) -> bool:
	return _worn.has(slot)


## Whether every bone the piece hangs on is there and rests where it rested when the
## piece was made: the other hero has bones of the same names in other places.
static func fits(piece: PackedScene, skeleton: Skeleton3D) -> bool:
	var made := piece.instantiate()
	var meshes := _meshes_of(made)
	var all := not meshes.is_empty()
	for mesh in meshes:
		all = all and mesh.skin != null and _rests_on(mesh.skin, skeleton)
	made.free()
	return all


static func _rests_on(skin: Skin, skeleton: Skeleton3D) -> bool:
	for bind in skin.get_bind_count():
		var bone := skeleton.find_bone(skin.get_bind_name(bind))
		if bone < 0:
			return false
		var off := skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(bind)
		if off.origin.length() > SAME_REST:
			return false
		if (
			maxf((off.basis.x - Vector3.RIGHT).length(), (off.basis.y - Vector3.UP).length())
			> SAME_TURN
		):
			return false
	return true


static func _meshes_of(node: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mesh as MeshInstance3D)
	return meshes


func _remove(slot: Slot) -> void:
	for mesh: MeshInstance3D in _worn.get(slot, []):
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	_worn.erase(slot)


func _show_hair() -> void:
	for hair: MeshInstance3D in get_parent().find_children(
		HAIR_MESH, "MeshInstance3D", true, false
	):
		hair.visible = not _worn.has(Slot.HEAD) or hair.name == SCALP_MESH
