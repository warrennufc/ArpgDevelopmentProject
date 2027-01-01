extends "res://tests/test_case.gd"
## The map drawn from walkable ground, and what of it is known (spec 0013).


func _chart() -> ZoneChart:
	var region := NavigationRegion3D.new()
	region.navigation_mesh = WalkArea.build_square(40.0)
	var chart := ZoneChart.of(region, "test %d" % region.get_instance_id())
	region.free()
	return chart


func test_the_ground_and_its_edge() -> void:
	var chart := _chart()
	assert_true(chart.bounds.encloses(Rect2(-40, -40, 80, 80)))
	assert_eq(chart.ground.surface_get_array_len(0), 6, "two triangles")
	assert_eq(chart.edges.surface_get_array_len(0), 24, "four sides, none across the middle")


func test_only_what_he_was_near_is_known() -> void:
	var chart := _chart()
	assert_false(chart.is_seen(Vector2.ZERO))
	chart.see_from(Vector2.ZERO)
	assert_true(chart.is_seen(Vector2(3, 3)))
	assert_false(chart.is_seen(Vector2(30, 0)))
	chart.see_from(Vector2(25, 0))
	assert_true(chart.is_seen(Vector2(30, 0)))
	assert_true(chart.is_seen(Vector2(3, 3)), "the first place stays known")
	assert_false(chart.is_seen(Vector2(500, 0)), "off the map")


func test_no_ground_no_map() -> void:
	var bare := Node3D.new()
	assert_eq(ZoneChart.of(bare, "bare"), null)
	bare.free()


## Up on the map is up on the screen, whatever way the camera is turned.
func test_the_map_is_turned_as_the_world_is_seen() -> void:
	var view := ChartView.new()
	view.size = Vector2(200, 200)
	view.pixels_a_metre = 4.0
	var up := IsometricCamera.screen_to_world_direction(Vector2(0, -1), 45.0)
	var at := view.to_screen() * Vector2(up.x, up.z)
	assert_almost_eq(at.x, 100.0, 0.01)
	assert_almost_eq(at.y, 96.0, 0.01)
	var faces_up := atan2(-up.x, -up.z)
	assert_almost_eq(view.turned_way(faces_up).y, -1.0, 0.01)
	view.free()
