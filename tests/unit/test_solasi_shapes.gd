extends "res://tests/test_case.gd"
## The rounded shapes of the Solasi quarter's landmarks (tools/world/levels/solasi_shapes.gd):
## every face must look outwards, or the piece is drawn inside out.

const SHAPES := preload("res://tools/world/levels/solasi_shapes.gd")


func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Faces whose winding or normal looks back at `middle` (a point inside the shape).
func _inside_out(st: SurfaceTool, middle: Callable) -> int:
	var data := st.commit().surface_get_arrays(0)
	var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var wrong := 0
	for i in range(0, at.size(), 3):
		var c := (at[i] + at[i + 1] + at[i + 2]) / 3.0
		var out: Vector3 = c - middle.call(c)
		# Front faces wind clockwise.
		var front := (at[i + 2] - at[i]).cross(at[i + 1] - at[i])
		if front.dot(out) <= 0.0 or normals[i].dot(out) <= 0.0:
			wrong += 1
	return wrong


func test_a_turned_pot_looks_outwards() -> void:
	var st := _tool()
	var profile := PackedVector2Array(
		[Vector2(0, -1), Vector2(0.7, -0.7), Vector2(1, 0), Vector2(0.7, 0.7), Vector2(0, 1)]
	)
	SHAPES.lathe(st, Transform3D(), profile, 12, PackedColorArray([Color.RED]))
	assert_eq(_inside_out(st, func(_c: Vector3) -> Vector3: return Vector3.ZERO), 0)


func test_a_hoop_looks_outwards_and_closes() -> void:
	var st := _tool()
	var points := PackedVector3Array()
	for k in range(16):
		points.append(Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16)) * 2.0)
	SHAPES.tube(st, points, PackedFloat32Array([0.1]), 6, Color.RED, true)
	var middle := func(c: Vector3) -> Vector3: return Vector3(c.x, 0, c.z).normalized() * 1.99
	assert_eq(_inside_out(st, middle), 0)
	assert_eq(st.commit().get_faces().size() / 3, 16 * 6 * 2)


func test_a_ring_of_stones_looks_outwards() -> void:
	var st := _tool()
	SHAPES.block(st, Transform3D(), Vector3(1, 0.5, 0.7), 0.05, Color.RED, Color.RED)
	assert_eq(_inside_out(st, func(_c: Vector3) -> Vector3: return Vector3.ZERO), 0)
	st = _tool()
	var dice := RandomNumberGenerator.new()
	SHAPES.ring_course(
		st, Transform3D(), dice, {"r": 3.0, "deep": 0.5, "tall": 0.4}, Color.RED, Color.RED
	)
	var far := 0.0
	for v in st.commit().get_faces():
		far = maxf(far, Vector2(v.x, v.z).length())
	assert_true(far < 3.1 and far > 2.95, "the stones keep to the ring, %.2f m" % far)
