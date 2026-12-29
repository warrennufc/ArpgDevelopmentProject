extends "res://tests/test_case.gd"
## The body that walks the zones in tests goes round a corner as the hero does (#358):
## it does not freeze there by chance, and a real obstacle still stops it.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
## A corner of the pool's wall that the shortest way brushes past, a few steps before
## it and a few after. move_and_slide() alone froze there in one walk of about forty.
const BEFORE := Vector3(220.9, 3.4, -234.0)
const AFTER := Vector3(209.0, 3.7, -236.8)
const WALKS := 120


func test_he_rounds_a_corner_and_is_stopped_by_a_wall() -> void:
	var zone: Node3D = (load(ZONE) as PackedScene).instantiate()
	tree.root.add_child(zone)
	var map := zone.get_world_3d().navigation_map
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var joined := false
	for i in range(300):  # the map may still hold the last test's zone for a frame or two
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			joined = NavigationServer3D.map_get_closest_point_owner(map, BEFORE) == region
		if joined:
			break
	assert_true(joined, "the zone's navmesh joined the map")
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	var to := NavigationServer3D.map_get_closest_point(map, AFTER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 358
	var stuck: Array[String] = []
	for i in range(WALKS):
		var aside := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		var from := NavigationServer3D.map_get_closest_point(map, BEFORE + aside)
		var where := ZoneRoute.where_he_sticks(zone, map, from, to)
		if where != "":
			stuck.append(where)
	assert_true(stuck.is_empty(), "%d of %d walks stick: %s" % [stuck.size(), WALKS, stuck])

	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 4, 12)
	var shape := CollisionShape3D.new()
	shape.shape = box
	var wall := StaticBody3D.new()
	wall.name = "TestWall"
	wall.add_child(shape)
	zone.add_child(wall)
	wall.global_position = Vector3(216, 4, -235)
	for i in range(2):
		await tree.physics_frame
	var from := NavigationServer3D.map_get_closest_point(map, BEFORE)
	var held := ZoneRoute.where_he_sticks(zone, map, from, to)
	assert_true(held.contains("TestWall"), "a wall across the way stops him: '%s'" % held)
	zone.free()
