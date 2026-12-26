extends "res://tests/test_case.gd"
## ClimateZone: the hidden per-zone climate layer, and ClimateProfile breath maths.

var _nodes: Array[Node] = []


func after_each() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _zone(temp: float, priority: int, box_at: Variant = null) -> ClimateZone:
	var zone := ClimateZone.new()
	zone.profile = ClimateProfile.new()
	zone.profile.temperature_c = temp
	zone.priority = priority
	if box_at != null:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4, 4, 4)
		shape.shape = box
		zone.add_child(shape)
		zone.position = box_at
	tree.root.add_child(zone)
	_nodes.append(zone)
	return zone


func test_breath_shows_in_cold_and_not_in_warm_air() -> void:
	assert_almost_eq(ClimateProfile.breath_visibility_for(-5.0, 0.6), 1.0, 0.001, "frost")
	assert_eq(ClimateProfile.breath_visibility_for(20.0, 0.9), 0.0, "warm humid")
	assert_eq(ClimateProfile.breath_visibility_for(12.0, 0.5), 0.0, "mild")
	var dry := ClimateProfile.breath_visibility_for(6.0, 0.2)
	var damp := ClimateProfile.breath_visibility_for(6.0, 0.9)
	assert_true(damp > dry, "damp air shows breath sooner than dry air")


func test_whole_zone_climate_covers_everywhere() -> void:
	var zone := _zone(14.0, 0)
	assert_true(zone.covers_whole_zone())
	assert_eq(ClimateZone.profile_at(tree, Vector3(100, 0, -50)), zone.profile)


func test_pocket_overrides_zone_inside_its_shape_only() -> void:
	var base := _zone(14.0, 0)
	var pocket := _zone(-6.0, 1, Vector3(10, 0, 0))
	assert_eq(ClimateZone.profile_at(tree, Vector3(10, 0, 1)), pocket.profile, "inside pocket")
	assert_eq(ClimateZone.profile_at(tree, Vector3(0, 0, 0)), base.profile, "outside pocket")


func test_sphere_pockets_and_fallback() -> void:
	var zone := ClimateZone.new()
	zone.profile = ClimateProfile.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.0
	shape.shape = sphere
	zone.add_child(shape)
	tree.root.add_child(zone)
	_nodes.append(zone)
	assert_true(zone.contains_point(Vector3(1.5, 0, 0)))
	assert_false(zone.contains_point(Vector3(2.5, 0, 0)))
	var fallback := ClimateZone.profile_at(tree, Vector3(9, 0, 9))
	assert_eq(fallback.id, &"temperate", "temperate default when no zone covers a point")


func test_climate_data_files_load_with_expected_breath() -> void:
	var frost: ClimateProfile = load("res://data/climate/frost.tres")
	var heat: ClimateProfile = load("res://data/climate/humid_heat.tres")
	var temperate: ClimateProfile = load("res://data/climate/temperate.tres")
	assert_almost_eq(frost.breath_visibility(), 1.0, 0.001, "frost shows full breath")
	assert_eq(heat.breath_visibility(), 0.0, "jungle heat shows none")
	assert_eq(temperate.breath_visibility(), 0.0, "test floor shows none")
	assert_eq(frost.weather, &"frost", "frost profile names its weather")
