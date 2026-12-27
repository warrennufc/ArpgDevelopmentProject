class_name Painterly
extends RefCounted
## Puts the game's painterly shader (assets/shaders/painterly.gdshader, chosen
## by M 2026-12-18) on imported models, keeping each surface's own textures.

const SHADER := preload("res://assets/shaders/painterly.gdshader")


## Replaces every StandardMaterial3D surface under root with the painterly
## shader. Overlays (hit flash, status tints) keep working on top.
static func apply(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as BaseMaterial3D
			if source != null:
				mesh.set_surface_override_material(surface, material_from(source))


static func material_from(source: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("albedo_tex", source.albedo_texture)
	material.set_shader_parameter("albedo_color", source.albedo_color)
	var metal_map := source.metallic_texture
	material.set_shader_parameter("mr_tex", metal_map if metal_map else source.roughness_texture)
	material.set_shader_parameter("metallic_scale", 1.0 if metal_map else source.metallic)
	if source.normal_enabled and source.normal_texture != null:
		material.set_shader_parameter("normal_tex", source.normal_texture)
		material.set_shader_parameter("use_normal", true)
	if source.emission_enabled:
		var glow := source.emission_texture
		if glow == null:
			# Flat emissive parts (Sluagh eyes): a 1x1 swatch of the colour.
			var image := Image.create(1, 1, false, Image.FORMAT_RGB8)
			image.fill(source.emission)
			glow = ImageTexture.create_from_image(image)
		material.set_shader_parameter("emission_tex", glow)
		material.set_shader_parameter("emission_energy", 3.0 * source.emission_energy_multiplier)
	else:
		material.set_shader_parameter("emission_energy", 0.0)
	return material
