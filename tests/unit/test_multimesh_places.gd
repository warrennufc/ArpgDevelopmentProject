extends "res://tests/test_case.gd"
## MultiMeshPlaces reads where the pieces of a MultiMesh stand from its buffer, which
## is what zone tests must use: get_instance_transform() is empty without a renderer.


func _many(spots: Array[Vector3], extra: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = extra > 0
	many.instance_count = spots.size()
	var rows := PackedFloat32Array()
	for at in spots:
		# A piece twice as tall as it is wide, so the turn-and-size part is not the identity.
		rows.append_array([1.0, 0.0, 0.0, at.x, 0.0, 2.0, 0.0, at.y, 0.0, 0.0, 1.0, at.z])
		for i in range(extra):
			rows.append(9.0)
	many.buffer = rows
	return many


func test_each_piece_is_read_at_its_own_place() -> void:
	var spots: Array[Vector3] = [Vector3(1, 2, 3), Vector3(-40, 0.5, 12), Vector3(7, 7, -7)]
	var many := _many(spots, 0)
	assert_eq(MultiMeshPlaces.stride(many), 12)
	var read := MultiMeshPlaces.places(many)
	assert_eq(read.size(), 3)
	for i in range(3):
		assert_almost_eq(read[i], spots[i], 0.0001, "piece %d" % i)
		assert_almost_eq(MultiMeshPlaces.place_of(many, i), spots[i], 0.0001, "piece %d" % i)


func test_custom_data_does_not_shift_the_places() -> void:
	var spots: Array[Vector3] = [Vector3(1, 2, 3), Vector3(4, 5, 6)]
	var many := _many(spots, 4)
	assert_eq(MultiMeshPlaces.stride(many), 16)
	assert_almost_eq(MultiMeshPlaces.place_of(many, 1), spots[1], 0.0001)


func test_the_whole_transform_is_read() -> void:
	var spots: Array[Vector3] = [Vector3(3, 0, 0)]
	var at := MultiMeshPlaces.transform_of(_many(spots, 0), 0)
	assert_almost_eq(at * Vector3(1, 1, 1), Vector3(4, 2, 1), 0.0001, "twice as tall, moved")


func test_places_in_the_world_follow_their_holder() -> void:
	var root := Node3D.new()
	tree.root.add_child(root)
	var holder := MultiMeshInstance3D.new()
	holder.name = "Crags_test"
	var spots: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 0, 5)]
	holder.multimesh = _many(spots, 0)
	holder.position = Vector3(100, 0, 0)
	root.add_child(holder)
	var other := MultiMeshInstance3D.new()
	other.name = "Heather_test"
	other.multimesh = _many(spots, 0)
	root.add_child(other)
	var read := MultiMeshPlaces.in_world(root, "Crags*")
	assert_eq(read.size(), 2, "only the crags")
	assert_almost_eq(read[0], Vector3(101, 0, 0), 0.0001)
	assert_almost_eq(read[1], Vector3(100, 0, 5), 0.0001)
	root.free()


func test_a_multimesh_with_no_saved_places_gives_none() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.instance_count = 4
	many.buffer = PackedFloat32Array()
	assert_eq(MultiMeshPlaces.places(many).size(), 0)
