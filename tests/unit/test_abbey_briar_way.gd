extends "res://tests/test_case.gd"
## The briar way and the thorn gate of the Thorn Abbess's abbey: the arches truly span the
## way and grow toward the gate, nothing of them hangs as low as the hero, they open before
## him, and the gate's two thorn hands stand drawn back but could close.

const ZONE := "res://scenes/zones/act3/thorn_abbey.tscn"
const LAYOUT := "res://data/world/levels/act3/thorn_abbey.json"
const ISO_CAMERA := preload("res://scripts/camera/isometric_camera.gd")
## Metres over the floor that stay free above the walk (his head is at 1.8).
const HEADROOM := 2.25


func _load_zone() -> Node3D:
	var scene: PackedScene = load(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _place() -> Dictionary:
	var z: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	return z["abbey"]["briar_way"]


func _wood(piece: Node3D, turned := Transform3D()) -> PackedVector3Array:
	## Every point of a piece's wood in the world, the piece first turned by `turned`.
	var mesh := (piece.get_node("Mesh") as MeshInstance3D).mesh
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return (piece.transform * turned) * points


## A frame at a place in the plan: x to his right as he walks, y up, z back the way he came.
func _frame(at: Array, way: Array, level: float) -> Transform3D:
	var back := -Vector3(way[0], 0, -float(way[1])).normalized()
	return Transform3D(
		Basis(Vector3.UP.cross(back), Vector3.UP, back), Vector3(at[0], level, -float(at[1]))
	)


func test_each_arch_spans_the_way_and_is_greater_than_the_last() -> void:
	var zone := _load_zone()
	var arches: Array = _place()["arches"]
	assert_true(arches.size() >= 3, "arch after arch, got %d" % arches.size())
	var last := 0.0
	for i in range(arches.size()):
		var piece := zone.get_node("Props/Briar_way_arch_%d" % i) as Node3D
		var q: Dictionary = arches[i]
		var here := _frame(q["at"], q["way"], piece.position.y).affine_inverse()
		var feet := Vector2(0.0, 0.0)
		var over := {}
		var top := 0.0
		for p in _wood(piece):
			var at := here * p
			top = maxf(top, at.y)
			if at.y < 1.0:
				feet = Vector2(minf(feet.x, at.x), maxf(feet.y, at.x))
			if absf(at.x) < 2.5:
				over[floori(at.x)] = true
				assert_true(at.y > HEADROOM, "arch %d hangs at %.1f m" % [i, at.y])
		assert_true(feet.x < -3.0 and feet.y > 3.0, "arch %d has both feet: %s" % [i, feet])
		assert_eq(over.size(), 6, "arch %d is whole from bank to bank" % i)
		assert_true(top > last, "arch %d, %.1f m, is greater than the last" % [i, top])
		last = top
	var gate := zone.get_node("Props/Briar_way_gate") as Node3D
	var crown := 0.0
	for p in _wood(gate):
		crown = maxf(crown, p.y - gate.position.y)
	assert_true(crown > last, "the gate is the greatest, %.1f m" % crown)
	zone.free()


func test_the_gate_stands_open_and_could_shut() -> void:
	var zone := _load_zone()
	var g: Dictionary = _place()["gate"]
	var wood := zone.get_node("Props/Briar_way_gate") as Node3D
	var here := _frame(g["at"], g["way"], wood.position.y).affine_inverse()
	var in_gap := func(points: PackedVector3Array) -> int:
		var n := 0
		for p in points:
			var at := here * p
			if absf(at.x) < 1.35 and absf(at.z) < 2.0 and at.y > 0.3 and at.y < HEADROOM:
				n += 1
		return n
	assert_eq(in_gap.call(_wood(wood)), 0, "her trunks leave the gate open")
	for side: String in ["north", "south"]:
		assert_true(zone.has_node("Props/ThornGate_jamb_" + side), "the old %s jamb" % side)
		var leaf := zone.get_node("Props/Briar_way_leaf_" + side) as Node3D
		assert_eq(in_gap.call(_wood(leaf)), 0, "the %s leaf is drawn back" % side)
		var back := deg_to_rad(
			float(leaf.get_meta("shut_turn")) - float(leaf.get_meta("open_turn"))
		)
		var shut := Transform3D(Basis(Vector3.BACK, back), Vector3.ZERO)
		assert_true(in_gap.call(_wood(leaf, shut)) > 50, "the %s leaf can bar the way" % side)
	zone.free()


func test_what_hangs_over_him_opens() -> void:
	# The arches are as thick as a man: each must go while it lies over the hero.
	var zone := _load_zone()
	var far: float = ISO_CAMERA.new().distance
	var seen := 0
	for n in zone.get_node("Props").get_children():
		if not String(n.name).begins_with("Briar_way_"):
			continue
		var mesh := (n.get_node("Mesh") as MeshInstance3D).mesh
		for k in range(mesh.get_surface_count()):
			var m := mesh.surface_get_material(k) as ShaderMaterial
			assert_true(m.shader.code.contains("cutaway_shaped("), "%s opens" % n.name)
			assert_almost_eq(float(m.get_shader_parameter("focus_distance")), far, 0.01, n.name)
			seen += 1
	assert_true(seen >= 8, "the thorn is there, got %d" % seen)
	zone.free()
