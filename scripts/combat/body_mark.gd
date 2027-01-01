class_name BodyMark
extends RefCounted
## Marks every pixel of a hero or an enemy in the picture's stencil, so that what is
## painted on the ground can leave bodies out (AttackRing, #444).
##
## The heroes' and the water-horse's own shaders write the mark themselves:
## `stencil_mode write, 1;`. Everything else on a body gets it from here.

## The same number stands in each of those shaders and in attack_ring.gdshader.
const BODY := 1


## Marks every plain material under [param body].
static func on(body: Node) -> void:
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		put(part.material_override as BaseMaterial3D)
		for surface in part.get_surface_override_material_count():
			put(part.get_active_material(surface) as BaseMaterial3D)


## Takes the mark off a body that fades away, so that the circle shows through it. Its
## paint may be shared with living ones, so it gets a copy of its own.
static func off(body: Node) -> void:
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if part.material_override is BaseMaterial3D:
			part.material_override = _plain(part.material_override)
			continue
		for surface in part.get_surface_override_material_count():
			if part.get_active_material(surface) is BaseMaterial3D:
				var paint := _plain(part.get_active_material(surface))
				part.set_surface_override_material(surface, paint)


static func _plain(marked: BaseMaterial3D) -> BaseMaterial3D:
	var paint := marked.duplicate() as BaseMaterial3D
	paint.stencil_mode = BaseMaterial3D.STENCIL_MODE_DISABLED
	return paint


## See-through paint is left alone: it would hide the circle that shows through it.
static func put(paint: BaseMaterial3D) -> void:
	if paint == null or paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		return
	paint.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	paint.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	paint.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	paint.stencil_reference = BODY
