extends "res://tests/test_case.gd"
## Act 4's paving (tools/world/levels/city_streets.gd, city_ground.gdshader) and the stones
## fallen beside it: the gutter follows its street without a jump, the built ground carries
## it, and nothing big lies at the edge of the walked floor.

const STREETS := preload("res://tools/world/levels/city_streets.gd")
const DRESSER := preload("res://tools/world/levels/dress_city.gd")
const KIT := preload("res://tools/world/levels/city_kit.gd")
const GRAIN := preload("res://tools/world/levels/grain_table.gd")
const LAYOUT := "res://data/world/levels/act4/%s.json"
const TERRAIN := "res://scenes/zones/act4/%s/"
const ZONES := ["rathsolas", "solasi_quarter", "hospice_last_lantern", "queens_rath"]
const BENT := [{"name": "lane", "points": [[10, 10, 0, 6], [30, 10, 0, 6], [40, 30, 0, 6]]}]


## Stands in for build_zone.gd: flat ground where stones fall in heaps everywhere.
class Builder:
	extends RefCounted
	var noise2 := self
	var z := {"seed": 1}

	func get_noise_2d(_x: float, _y: float) -> float:
		return 1.0

	func h_at(_x: float, _y: float) -> float:
		return 0.0


func _layout(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))


func _streets(layout: Dictionary) -> RefCounted:
	var city: Dictionary = layout["city"]
	return STREETS.new(layout["paths"], city["kennels"], city.get("drains", []))


func test_a_drain_runs_along_its_own_line() -> void:
	var streets: RefCounted = STREETS.new(BENT, [], [[[10, 10], [30, 10]]])
	assert_almost_eq(streets.at(20, 10).b, 1.0, 0.01, "a gutter without a path")
	assert_almost_eq(streets.at(20, 11).g, 1.0, 0.01, "a metre to the side")


func test_no_gutter_cuts_the_lantern_court_in_two() -> void:
	# People gather round the Last Lantern; the line ran between them (Game Director, #424).
	var layout := _layout("hospice_last_lantern")
	var streets := _streets(layout)
	var court := {}
	for clearing: Dictionary in layout["clearings"]:
		if clearing["name"] == "lantern_court":
			court = clearing
	var middle := Vector2(court["center"][0], court["center"][1])
	var most := 0.0
	for y in range(40, 90):
		for x in range(60, 110):
			var off := (Vector2(x, y) - middle) / Vector2(court["radii"][0], court["radii"][1])
			if off.length() < 1.0:
				most = maxf(most, streets.at(x, y).b)
	assert_almost_eq(most, 0.0, 0.01, "how surely a gutter runs in the court")
	assert_true(middle.x > 70.0 and middle.x < 100.0, "the court is where we looked")
	assert_true(streets.at(114, 76).b > 0.9, "the drain from the kitchen yard is there")


func test_the_gutter_runs_down_the_middle_of_its_street() -> void:
	var streets: RefCounted = STREETS.new(BENT, ["lane"])
	var middle: Color = streets.at(20, 10)
	assert_almost_eq(middle.g, 0.0, 0.01, "on the middle")
	assert_almost_eq(middle.r, 10.0, 0.01, "ten metres along")
	assert_almost_eq(middle.b, 1.0, 0.01, "surely the street")
	assert_almost_eq(streets.at(20, 12).g, -streets.at(20, 8).g, 0.01, "one side is minus")
	assert_almost_eq(streets.at(10, 10).b, 0.0, 0.01, "it breaks up at its end")
	assert_eq(streets.at(20, 20).b, 0.0, "no gutter away from the street")


func test_the_gutter_never_jumps() -> void:
	var streets: RefCounted = STREETS.new(BENT, ["lane"])
	var seen := 0
	for y in range(0, 40):
		for x in range(0, 50):
			for next: Vector2i in [Vector2i(x + 1, y), Vector2i(x, y + 1)]:
				var a: Color = streets.at(x, y)
				var c: Color = streets.at(next.x, next.y)
				if minf(a.b, c.b) < 0.05 or maxf(absf(a.g), absf(c.g)) > 1.6:
					continue
				seen += 1
				assert_true(absf(a.g - c.g) < 1.05, "to the side at %d, %d" % [x, y])
				assert_true(absf(a.r - c.r) < 1.9, "along at %d, %d" % [x, y])
				assert_true(absf(a.a - c.a) < 1.2, "its turn at %d, %d" % [x, y])
	assert_true(seen > 100, "looked at %d pairs" % seen)


## The ground blends over each grid square: from one side of a street to the other it must
## pass the real middle, or a second gutter is drawn as a zigzag line.
func _false_middles(streets: RefCounted, wide: int, high: int) -> Array:
	var out := []
	for y in range(-1, high):
		for x in range(-1, wide):
			var sides := []
			var sure := 0.0
			for corner: Vector2i in [
				Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)
			]:
				var there: Color = streets.at(corner.x, corner.y)
				sides.append(there.g)
				sure = maxf(sure, there.b)
			if sure > 0.0 and sides.min() < 0.0 and sides.max() - sides.min() > 1.6:
				out.append(Vector2i(x, y))
	return out


func test_no_second_gutter_beside_the_real_one() -> void:
	assert_eq(_false_middles(STREETS.new(BENT, ["lane"]), 50, 40), [], "a bent lane")
	for id: String in ZONES:
		var layout := _layout(id)
		var streets: RefCounted = _streets(layout)
		var bounds: Array = layout["bounds"]
		var found := _false_middles(streets, int(bounds[2]), int(bounds[3]))
		assert_eq(found, [], "%s: a gutter is drawn twice" % id)


func test_every_gutter_belongs_to_a_street_and_is_in_the_ground() -> void:
	for id: String in ZONES:
		var layout := _layout(id)
		var names: Array = layout["city"].get("kennels", [])
		assert_false(names.is_empty(), "%s has a street with a gutter" % id)
		var paths := {}
		for path: Dictionary in layout["paths"]:
			paths[path["name"]] = path["points"]
		for called: String in names:
			assert_true(paths.has(called), "%s: %s is a path" % [id, called])
			var way: Array = paths[called]
			var from := Vector2(way[0][0], way[0][1])
			var to := Vector2(way[1][0], way[1][1])
			var most := _surest_near(id, from.lerp(to, 0.5))
			assert_true(most > 0.8, "%s: %s in the built ground, %.2f" % [id, called, most])


## The most a street is a street among the ground's corners within 2 m of p.
func _surest_near(id: String, p: Vector2) -> float:
	var most := 0.0
	for file in DirAccess.get_files_at(TERRAIN % id):
		if not file.begins_with("terrain_") or not file.get_basename()[-1].is_valid_int():
			continue
		var mesh := load_once((TERRAIN % id) + file) as ArrayMesh
		var at := Vector3(p.x, 0.0, -p.y)
		if not mesh.get_aabb().grow(1.0).abs().has_point(
			at + Vector3.UP * mesh.get_aabb().position.y
		):
			continue
		var arrays := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var lies: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		for i in range(v.size()):
			if Vector2(v[i].x - at.x, v[i].z - at.z).length() < 2.0:
				most = maxf(most, lies[i * 4 + 2])
	return most


func test_the_ground_has_its_table_of_numbers() -> void:
	for id: String in ZONES:
		var m := load_once((TERRAIN % id) + "terrain_material.res") as ShaderMaterial
		assert_not_null(m.get_shader_parameter("grain"), "%s: without it the setts are a grid" % id)


func test_the_table_is_one_file_for_all_zones() -> void:
	var made: Image = GRAIN.numbers()
	var shared := (load(GRAIN.SHARED) as Texture2D).get_image()
	assert_eq(shared.get_data(), made.get_data(), "the shared file holds the same numbers")
	for id: String in ZONES:
		var m := load_once((TERRAIN % id) + "terrain_material.res") as ShaderMaterial
		var grain := m.get_shader_parameter("grain") as Texture2D
		assert_eq(grain.resource_path, GRAIN.SHARED, "%s reads it" % id)


func test_only_small_stones_lie_beside_the_walked_floor() -> void:
	var city: RefCounted = DRESSER.new()
	city.b = Builder.new()
	for k in range(60):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		city.rng.seed = k
		city._drop_stones(st, Vector2(k, 0), 0.0)
		var top := st.commit().get_aabb().end.y
		assert_true(top < 0.45, "heap %d is %.2f m high" % [k, top])


func test_a_fallen_block_is_whole_and_darker_at_its_foot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var foot := PackedFloat32Array()
	var head := PackedFloat32Array()
	for i in range(100):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var at := Vector3(i, 0, 0)
		KIT.rubble(st, at, Vector3(0.5, 0.3, 0.4), Color(0.4, 0.4, 0.4, 1.0), rng)
		var arrays := st.commit_to_arrays()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for k in range(0, v.size(), 3):
			var out := (v[k] + v[k + 1] + v[k + 2]) / 3.0 - at
			var wound := (v[k + 2] - v[k]).cross(v[k + 1] - v[k])
			assert_true(wound.dot(out) > 0.0, "block %d shows its face" % i)
		for k in range(v.size()):
			(foot if v[k].y < at.y else head).append(c[k].r)
	# Together: a block that leans has part of its foot in the air.
	assert_true(_mean(foot) < _mean(head) * 0.8, "%.2f, %.2f above" % [_mean(foot), _mean(head)])


func _mean(of: PackedFloat32Array) -> float:
	var sum := 0.0
	for x in of:
		sum += x
	return sum / maxf(of.size(), 1.0)
