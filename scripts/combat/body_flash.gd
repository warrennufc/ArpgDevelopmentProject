class_name BodyFlash
extends RefCounted
## The white flash of a struck body (spec 0002): one shared see-through layer
## over every mesh for a few frames. Nothing pauses and nothing is allocated
## per hit beyond the timer.

const SECONDS := 0.06

static var _paint: StandardMaterial3D


static func on(body: Node3D) -> void:
	if not body.is_inside_tree():
		return
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	meshes = meshes.filter(func(mesh: Node) -> bool: return not mesh.is_in_group(&"no_flash"))
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = _white()
	var until := Time.get_ticks_msec()
	body.set_meta(&"flashed_at", until)
	await body.get_tree().create_timer(SECONDS).timeout
	# A newer hit keeps its own flash alight.
	if not is_instance_valid(body) or body.get_meta(&"flashed_at") != until:
		return
	for mesh in meshes:
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).material_overlay = null


## Puts out a flash that is still lit.
static func off(body: Node3D) -> void:
	if not body.has_meta(&"flashed_at"):
		return
	body.set_meta(&"flashed_at", -1)
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay == _paint:
			mesh.material_overlay = null


static func _white() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.albedo_color = Color(1.0, 1.0, 1.0, 0.45)
	return _paint
