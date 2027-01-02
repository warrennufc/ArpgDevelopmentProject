class_name EachUisceBody
extends RefCounted
## Hangs the modelled each-uisce on the skeleton its script makes: a starved
## horse with a kelp mane and tail and an anchor-chain bridle. Built by
## docs/art/blender/creatures/build_each_uisce.py.

const MODEL := preload("res://assets/models/creatures/each_uisce/each_uisce.glb")
const EYE := Color(0.713, 1.0, 0.227)
## Shader parameter of the flesh by the picture of the imported material.
const PICTURES := {
	&"albedo_tex": BaseMaterial3D.TEXTURE_ALBEDO,
	&"mr_tex": BaseMaterial3D.TEXTURE_ROUGHNESS,
	&"normal_tex": BaseMaterial3D.TEXTURE_NORMAL,
}


func build(horse: EachUisce, flesh: ShaderMaterial) -> void:
	var parts := CreatureModel.dress(horse.skeleton, MODEL)
	var body: MeshInstance3D = parts[&"Body"]
	var painted := body.mesh.surface_get_material(0) as BaseMaterial3D
	for key: StringName in PICTURES:
		flesh.set_shader_parameter(key, painted.get_texture(PICTURES[key]))
	body.set_surface_override_material(0, flesh)
	horse.body_mesh = body
	var glow := StandardMaterial3D.new()
	glow.albedo_color = EYE
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	horse.eyes = parts[&"Eyes"]
	horse.eyes.set_surface_override_material(0, glow)
