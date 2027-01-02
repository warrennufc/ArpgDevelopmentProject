extends "res://tests/test_case.gd"
## The band 2 weapons keep to docs/design/gear/weapons.md: sizes, sockets, budget, no bones.

const FOLDER := "res://assets/models/weapons/"
## The most triangles in a held mesh.
const BUDGET := 2000
## Metres a size may be off, and a socket.
const SIZE_OFF := 0.01
const SOCKET_OFF := 0.01
## Per model: its mesh, its height along the handle, its width or reach across (the larger of the
## other two sides; the axe with its hammer end) and its sockets.
const MODELS := {
	"woodcutters_axe":
	[
		"MainHand_HandAxe",
		0.74,
		0.258,
		{"grip_main": Vector3(0, 0.07, 0), "tip": Vector3(0, 0.74, 0.18)}
	],
	"hide_targe":
	[
		"OffHand_Targe",
		0.62,
		0.62,
		{"grip_off": Vector3(0.013, 0.2, -0.106), "tip": Vector3(0, 0, 0.0675)}
	],
	"ash_bow":
	[
		"OffHand_Bow",
		1.48,
		0.145,
		{
			"grip_main": Vector3(0, 0.74, 0),
			"grip_off": Vector3(0, 0.74, -0.124),
			"tip": Vector3(0, 0.79, 0)
		}
	],
	"bone_skean":
	[
		"MainHand_Skean",
		0.34,
		0.036,
		{"grip_main": Vector3(0, 0.06, 0), "tip": Vector3(0, 0.34, -0.0095)}
	],
	"ash_staff":
	[
		"MainHand_Staff",
		1.89,
		0.184,
		{
			"grip_main": Vector3(0, 1.07, 0),
			"grip_off": Vector3(0, 0.62, 0),
			"tip": Vector3(0, 1.798, 0)
		}
	],
	"ash_wand":
	["MainHand_Wand", 0.395, 0.05, {"grip_main": Vector3(0, 0.12, 0), "tip": Vector3(0, 0.395, 0)}],
	"horn_lantern":
	["OffHand_Lantern", 0.18, 0.10, {"grip_off": Vector3.ZERO, "tip": Vector3(0, 0.066, 0)}],
}
## Metres from the nock to the full draw.
const DRAW := 0.48

var _made: Array[Node] = []


func after_each() -> void:
	for node in _made:
		node.free()
	_made.clear()


func _model(model: String) -> Node3D:
	var node: Node3D = load(FOLDER + model + ".glb").instantiate()
	_made.append(node)
	return node


func _mesh(model: String) -> MeshInstance3D:
	return _model(model).find_children("*", "MeshInstance3D", true, false)[0]


func _triangles(mesh: Mesh) -> int:
	var count := 0
	for surface in mesh.get_surface_count():
		count += mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX].size() / 3
	return count


func test_names_budget_and_no_bones() -> void:
	for model: String in MODELS:
		var node := _model(model)
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		assert_eq(meshes.size(), 1, model + " is one mesh")
		assert_eq(String(meshes[0].name), MODELS[model][0], model + "'s mesh name")
		assert_true(_triangles(meshes[0].mesh) <= BUDGET, model + " is in the budget")
		assert_eq(
			node.find_children("*", "Skeleton3D", true, false).size(), 0, model + " adds no bone"
		)


## By its points at rest: the box Godot keeps also holds the drawn bow.
func _size(mesh: Mesh) -> Vector3:
	var box := AABB()
	for surface in mesh.get_surface_count():
		var points: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		if surface == 0:
			box.position = points[0]
		for point in points:
			box = box.expand(point)
	return box.size


func test_sizes() -> void:
	for model: String in MODELS:
		var size := _size(_mesh(model).mesh)
		var tall: float = MODELS[model][1]
		assert_true(
			absf(size.y - tall) <= SIZE_OFF, "%s is %.3f tall, not %.3f" % [model, size.y, tall]
		)
		var wide: float = MODELS[model][2]
		var got := Vector2(size.x, size.z)
		if model == "ash_staff":  # its ring is turned about the haft
			got = Vector2(got.length(), 0.0)
		assert_true(
			absf(maxf(got.x, got.y) - wide) <= SIZE_OFF,
			"%s is %.3f across, not %.3f" % [model, maxf(got.x, got.y), wide]
		)


func test_sockets() -> void:
	for model: String in MODELS:
		var node := _model(model)
		var sockets: Dictionary = MODELS[model][3]
		for socket: String in sockets:
			var found := node.find_children(socket, "Node3D", true, false)
			assert_eq(found.size(), 1, "%s has %s" % [model, socket])
			if found.size() == 1:
				var at := _from_root(found[0], node)
				assert_true(
					at.distance_to(sockets[socket]) <= SOCKET_OFF,
					"%s's %s is at %s" % [model, socket, at]
				)


func _from_root(node: Node3D, root: Node3D) -> Vector3:
	var at := Transform3D.IDENTITY
	while node != root:
		at = node.transform * at
		node = node.get_parent()
	return at.origin


func test_the_bow_bends_and_its_string_comes_back() -> void:
	var bow := _mesh("ash_bow")
	assert_eq(bow.get_blend_shape_count(), 2, "two blend shapes")
	assert_true(bow.find_blend_shape_by_name(&"draw_half") >= 0, "draw_half")
	var full := bow.find_blend_shape_by_name(&"draw_full")
	assert_true(full >= 0, "draw_full")
	assert_eq(bow.get_blend_shape_value(full), 0.0, "it rests undrawn")
	var deepest := 0.0
	for surface in bow.mesh.get_surface_count():
		var rest: PackedVector3Array = bow.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var drawn: PackedVector3Array = bow.mesh.surface_get_blend_shape_arrays(surface)[full][
			Mesh.ARRAY_VERTEX
		]
		for i in rest.size():
			# Godot hands back the moved points or the moves themselves, by the mesh's mode.
			var move := drawn[i]
			if bow.mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
				move -= rest[i]
			deepest = minf(deepest, move.z)
	assert_true(absf(deepest + DRAW) <= 0.02, "the string comes back %.3f" % -deepest)
