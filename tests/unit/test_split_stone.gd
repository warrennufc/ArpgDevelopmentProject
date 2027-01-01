extends "res://tests/test_case.gd"
## Rock cut out by planes (tools/world/levels/split_stone.gd): its faces close up with no
## hole, look outward, and stay inside the planes that cut them.

const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const WHITE := Color(1, 1, 1, 1)


func _rng(from: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = from
	return rng


func _drawn(planes: Array[Plane], step := 0.0) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := func(_p: Vector3, _n: Vector3, _i: int) -> Color: return WHITE
	SPLIT.draw(st, Transform3D(), planes, skin, step)
	return st.commit_to_arrays()


func test_a_plain_block_has_six_square_faces() -> void:
	var planes := SPLIT.block(Vector3.ONE, _rng(1), 0.0, 0, 0.0)
	var sides := SPLIT.faces(planes)
	assert_eq(sides.size(), 6)
	for ring: PackedVector3Array in sides:
		assert_eq(ring.size(), 4, "a side of a box has four corners")


func test_every_edge_belongs_to_two_faces() -> void:
	# That is what closes a solid: an edge only one face uses is a hole in the rock.
	for from in range(12):
		var whole := SPLIT.block(Vector3(1.2, 0.7, 0.9), _rng(from), 0.15, 6, 0.42)
		var edges := []
		for ring: PackedVector3Array in SPLIT.faces(SPLIT.weathered(whole, 0.05, _rng(from))):
			for k in range(ring.size()):
				edges.append([ring[k], ring[(k + 1) % ring.size()]])
		var open := 0
		for e: Array in edges:
			# The face next door runs along the same edge the other way.
			var twin := func(o: Array) -> bool:
				return e[0].distance_to(o[1]) < 0.02 and e[1].distance_to(o[0]) < 0.02
			if e[0].distance_to(e[1]) > 0.02 and not edges.any(twin):
				open += 1
		assert_eq(open, 0, "edges of stone %d with nothing beside them" % from)


func test_a_stone_stays_inside_its_block_and_faces_outward() -> void:
	for from in range(12):
		var planes := SPLIT.block(Vector3(1.2, 0.7, 0.9), _rng(from), 0.15, 6, 0.42)
		var made := _drawn(planes, 0.3)
		var at: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
		var out: PackedVector3Array = made[Mesh.ARRAY_NORMAL]
		assert_true(at.size() >= 30, "stone %d has a body" % from)
		for i in range(0, at.size(), 3):
			for plane in planes:
				assert_true(plane.distance_to(at[i]) < 0.001, "stone %d leaves its block" % from)
			var wound := (at[i + 2] - at[i]).cross(at[i + 1] - at[i])
			assert_true(wound.dot(out[i]) >= 0.0, "stone %d is wound inside out" % from)


func test_weathering_only_takes_rock_away() -> void:
	var planes := SPLIT.block(Vector3.ONE, _rng(4), 0.1, 3, 0.3)
	var worn := SPLIT.weathered(planes, 0.05, _rng(4))
	assert_true(worn.size() > planes.size(), "edges were taken off")
	for ring: PackedVector3Array in SPLIT.faces(worn):
		for p in ring:
			for plane in planes:
				assert_true(plane.distance_to(p) < 0.001, "a worn stone is no bigger")


func test_a_stone_drawn_for_the_camera_has_only_the_sides_it_sees() -> void:
	var eye := Vector3(1, 1, 1).normalized()
	var planes := SPLIT.block(Vector3.ONE, _rng(2), 0.1, 4, 0.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := func(_p: Vector3, _n: Vector3, _i: int) -> Color: return WHITE
	SPLIT.draw(st, Transform3D(), planes, skin, 0.0, 0.0, eye)
	var seen: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_NORMAL]
	var whole: PackedVector3Array = _drawn(planes)[Mesh.ARRAY_NORMAL]
	var facing := 0
	for n in seen:
		assert_true(n.dot(eye) > -0.03, "a side turned from the camera: %s" % n)
	for n in whole:
		facing += 1 if n.dot(eye) > 0.0 else 0
	assert_true(seen.size() >= facing, "no side that is seen is missing")
	assert_true(seen.size() < whole.size(), "the back is left out")
