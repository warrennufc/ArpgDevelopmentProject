extends "res://tests/test_case.gd"
## What a player sees of a hero is painted all over, and the hero stays within budget.

const CEILING := 110000  # triangles a hero


func _count_and_check(hero: String) -> int:
	var path := "res://assets/models/%s/%s.glb" % [hero, hero]
	var model := (load(path) as PackedScene).instantiate()
	PainterlyLook.apply(model)
	var corners := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var painted := mi.get_active_material(s) is ShaderMaterial
			assert_true(painted, "%s: %s surface %d is not painted" % [hero, mi.name, s])
			corners += (mi.mesh as ArrayMesh).surface_get_array_index_len(s)
	model.free()
	return roundi(corners / 3.0)


## The rags are opaque and torn in the mesh, so none of them is left in the stock look (#70).
func test_heroes_are_painted_all_over_and_within_budget() -> void:
	for hero: String in ["soldier", "shieldmaiden"]:
		var triangles := _count_and_check(hero)
		assert_true(triangles > 0, "%s has no triangles" % hero)
		assert_true(triangles <= CEILING, "%s has %d triangles" % [hero, triangles])
