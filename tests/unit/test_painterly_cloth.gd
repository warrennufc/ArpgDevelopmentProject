extends "res://tests/test_case.gd"
## PainterlyLook gives worn cloth softer shading bands than hard surfaces.


func _single(material_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.resource_name = material_name
	mi.mesh.surface_set_material(0, m)
	return mi


## A fold in cloth shades off; with the hard bands of steel the armpit showed a toothed dark
## patch at the end of the axe swing (#101). Anything else keeps the shader's own bands.
func test_rags_get_softer_bands_than_hard_surfaces() -> void:
	var rags := _single("Kit_castaway")
	PainterlyLook.apply(rags)
	var soft := rags.get_surface_override_material(0) as ShaderMaterial
	assert_almost_eq(soft.get_shader_parameter("band_softness"), 0.2)
	var steel := _single("Sparth")
	PainterlyLook.apply(steel)
	var hard := steel.get_surface_override_material(0) as ShaderMaterial
	assert_eq(hard.get_shader_parameter("band_softness"), null)
	rags.free()
	steel.free()
