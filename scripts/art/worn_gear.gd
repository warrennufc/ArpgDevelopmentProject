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

## Blended covers pictures kept, 8 MB each: what he wears now and wore just before.
const BLENDS_KEPT := 2

## Beside a piece's glb: which points of the hero lie under it (docs/art/blender/gear/covers.py).
const COVERS := "_covers.png"
const BODY_MESH := "Character"
## The rows of a covers picture, by how the names of the body's materials begin.
const COVERS_ROWS: Array[String] = ["Skin", "Kit"]
const SKIN_ROW := 0
const RAGS_ROW := 1
## The look of what a piece covers so well that it is not drawn at all: rags under the arms and
## in boots, and hands in gloves. Dearer to draw, so only while it is needed.
const UNDER_ARMOUR := preload("res://assets/shaders/painterly_under_armour.gdshader")
## The mark a glb carries on its mesh when SkirtDrape has to lay its skirt (build_hauberk.py).
const HEAVY_SKIRT := "heavy_skirt"

## Covers pictures of pieces worn together, laid over each other. Reading pictures
## back and blending them takes longer than a frame has, so each set is done once.
static var _blended := {}

var _worn := {}
var _covers := {}
## Runs while a piece with a heavy whole skirt is worn, see [method has_heavy_skirt].
var _drape: SkirtDrape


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
	var covers := piece.resource_path.get_basename() + COVERS
	if covers.begins_with("res://") and ResourceLoader.exists(covers):
		_covers[slot] = load(covers)
	_show_hair()
	_press_flat()
	_lay_skirt()
	changed.emit()
	return true


func take_off(slot: Slot) -> void:
	if not _worn.has(slot):
		return
	_remove(slot)
	_show_hair()
	_press_flat()
	_lay_skirt()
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
		# or Godot writes an error for every material that goes before its mesh does
		for i in mesh.get_surface_override_material_count():
			mesh.set_surface_override_material(i, null)
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	_worn.erase(slot)
	_covers.erase(slot)


## Whether the piece asks for its skirt to be laid on the legs. A jerkin or a robe does not: it
## swings on the Skirt chains.
static func has_heavy_skirt(meshes: Array) -> bool:
	return meshes.any(
		func(mesh: Node) -> bool: return mesh.get_meta(&"extras", {}).get(HEAVY_SKIRT, false)
	)


func _show_hair() -> void:
	for hair: MeshInstance3D in get_parent().find_children(
		HAIR_MESH, "MeshInstance3D", true, false
	):
		hair.visible = not _worn.has(Slot.HEAD) or hair.name == SCALP_MESH


func _lay_skirt() -> void:
	var heavy := has_heavy_skirt(_worn.get(Slot.CHEST, []))
	if heavy and _drape == null:
		_drape = SkirtDrape.new()
		get_parent().add_child(_drape)  # last, so after ClothRig
	elif not heavy and _drape != null:
		_drape.queue_free()
		_drape = null


## Tells the body's surfaces what is under the pieces worn now.
func _press_flat() -> void:
	var covers: Texture2D = null
	if _covers.size() == 1:
		covers = _covers.values()[0]
	elif _covers.size() > 1:
		covers = _blend(_covers.values())
	for body: MeshInstance3D in get_parent().find_children(
		BODY_MESH, "MeshInstance3D", true, false
	):
		for i in body.mesh.get_surface_count():
			var look := body.get_active_material(i) as ShaderMaterial
			var made_of := body.mesh.surface_get_material(i).resource_name
			for row in COVERS_ROWS.size():
				if look != null and made_of.begins_with(COVERS_ROWS[row]):
					look.shader = UNDER_ARMOUR if _hides(row) else PainterlyLook.PAINTERLY
					look.set_shader_parameter(&"covers", covers)
					look.set_shader_parameter(&"covers_row", row if covers != null else -1)


## Whether a piece worn now may leave out some of the body's surface in this row.
func _hides(row: int) -> bool:
	return _covers.has(Slot.GLOVES) if row == SKIN_ROW else not _covers.is_empty()


static func _blend(pictures: Array) -> Texture2D:
	# by file: a picture taken off and loaded again is a new resource, but the same picture
	var names := pictures.map(
		func(picture: Texture2D) -> String:
			return picture.resource_path if picture.resource_path else str(picture.get_rid())
	)
	names.sort()
	if not _blended.has(names):
		var all: Image = (pictures[0] as Texture2D).get_image().duplicate()
		for other: Texture2D in pictures.slice(1):
			all.blend_rect(other.get_image(), Rect2i(Vector2i.ZERO, all.get_size()), Vector2i.ZERO)
		if _blended.size() >= BLENDS_KEPT:
			_blended.erase(_blended.keys()[0])
		_blended[names] = ImageTexture.create_from_image(all)
	return _blended[names]
