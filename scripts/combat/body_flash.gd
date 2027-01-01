class_name BodyFlash
extends RefCounted
## The white flash of a struck body (spec 0002): one shared see-through layer
## over every mesh for a few frames. Nothing pauses and nothing is allocated
## per hit beyond the timer.

## One paint for each strength and colour, shared by every body.
static var _paints := {}


## strength is how white (or of that colour) the body turns, 0 to 1.
static func on(body: Node3D, strength: float, seconds: float, colour := Color.WHITE) -> void:
	if not body.is_inside_tree():
		return
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	meshes = meshes.filter(func(mesh: Node) -> bool: return not mesh.is_in_group(&"no_flash"))
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = _paint(Color(colour, strength))
	var until: int = body.get_meta(&"flash", 0) + 1
	body.set_meta(&"flash", until)
	await body.get_tree().create_timer(seconds).timeout
	# A newer hit keeps its own flash alight.
	if not is_instance_valid(body) or body.get_meta(&"flash") != until:
		return
	for mesh in meshes:
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).material_overlay = null


## Puts out a flash that is still lit.
static func off(body: Node3D) -> void:
	if not body.has_meta(&"flash"):
		return
	body.set_meta(&"flash", body.get_meta(&"flash") + 1)
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay in _paints.values():
			mesh.material_overlay = null


static func _paint(colour: Color) -> StandardMaterial3D:
	if not _paints.has(colour):
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = colour
		_paints[colour] = paint
	return _paints[colour]
