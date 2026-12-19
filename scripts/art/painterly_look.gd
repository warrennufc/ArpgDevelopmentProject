class_name PainterlyLook
extends RefCounted
## Puts an imported character or prop into the Emberfall painted look.
##
## Call PainterlyLook.apply(model) once after instancing a glb from the art
## pipeline. Every imported material is swapped for a ShaderMaterial that keeps
## its textures: hair cards (material named "HairCards", alpha cut-out strand
## texture) get hair.gdshader, everything else painterly.gdshader.

const PAINTERLY := preload("res://assets/shaders/painterly.gdshader")
const HAIR := preload("res://assets/shaders/hair.gdshader")
const HAIR_PREFIX := "HairCards"


## Returns how many surfaces were restyled.
static func apply(root: Node) -> int:
	var count := 0
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as BaseMaterial3D
			if src == null:
				continue
			mi.set_surface_override_material(s, restyle(src))
			count += 1
	return count


static func is_hair(src: BaseMaterial3D) -> bool:
	return src.resource_name.begins_with(HAIR_PREFIX)


static func restyle(src: BaseMaterial3D) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.resource_name = src.resource_name
	if is_hair(src):
		sm.shader = HAIR
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
		sm.set_shader_parameter("albedo_color", src.albedo_color)
		sm.set_shader_parameter("alpha_cut", src.alpha_scissor_threshold)
		return sm
	sm.shader = PAINTERLY
	sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	sm.set_shader_parameter("albedo_color", src.albedo_color)
	sm.set_shader_parameter("emission_tex", src.emission_texture)
	sm.set_shader_parameter("emission_energy", 3.0 if src.emission_enabled else 0.0)
	var mr: Texture2D = src.metallic_texture if src.metallic_texture else src.roughness_texture
	sm.set_shader_parameter("mr_tex", mr)
	sm.set_shader_parameter("metallic_scale", 1.0 if src.metallic_texture else src.metallic)
	if src.normal_enabled and src.normal_texture:
		sm.set_shader_parameter("normal_tex", src.normal_texture)
		sm.set_shader_parameter("use_normal", true)
	return sm
