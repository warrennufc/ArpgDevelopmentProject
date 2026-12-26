extends "res://tests/test_case.gd"
## The Act 4 mesh pieces (tools/world/levels/city_kit.gd) are solid to the game camera:
## nothing it can see is wound inside out, whichever way a piece lies.

const KIT := preload("res://tools/world/levels/city_kit.gd")


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## How many faces look back at `middle`, by their normal or by their winding.
func _inside_out(st: SurfaceTool, middle: Vector3) -> int:
	var arrays := st.commit_to_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var wrong := 0
	for i in range(0, v.size(), 3):
		var out := (v[i] + v[i + 1] + v[i + 2]) / 3.0 - middle
		# Godot's front faces wind clockwise.
		var wound := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
		if n[i].dot(out) < 0.0 or wound.dot(out) < 0.0:
			wrong += 1
	return wrong


func test_a_prism_lying_on_its_side_is_whole() -> void:
	for tilt: float in [0.0, 0.7, 1.32, PI * 0.5]:
		var st := _begin()
		var xf := Transform3D(Basis(Vector3.BACK, tilt), Vector3(3, 1, 2))
		KIT.prism(st, xf, Vector3.ZERO, 0.8, 0.5, 1.6, 12, Color.WHITE, Color.WHITE)
		assert_eq(_inside_out(st, xf * Vector3(0, 0.8, 0)), 0, "tilted by %.2f" % tilt)


func test_rubble_blocks_are_whole_from_above() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(200):
		var st := _begin()
		var at := Vector3(i, 0, 0)
		KIT.rock(st, at, Vector3(0.5, 0.3, 0.4), Color(0.4, 0.4, 0.4, 1.0), rng)
		assert_eq(_inside_out(st, at), 0, "block %d" % i)


func test_crystals_are_whole_and_carry_their_edges() -> void:
	for i in range(60):
		var st := _begin()
		var dir := Vector3(cos(i), 1.2, sin(i)).normalized()
		var base := Vector3(i * 0.7, 0, 0)
		KIT.crystal(st, base, dir, 2.0, 0.3, Color(0.8, 0, 0, 1), i)
		assert_eq(_inside_out(st, base + dir * 0.8), 0, "crystal %d" % i)
		var cols: PackedColorArray = st.commit_to_arrays()[Mesh.ARRAY_COLOR]
		assert_eq(cols.size(), 6 * 9, "six sides, two triangles and a point each")
		for c in cols:
			assert_almost_eq(c.r, 0.8, 0.01, "keeps its light")
			assert_true(c.a < 0.75, "marked as a crystal face, not plain glass")
