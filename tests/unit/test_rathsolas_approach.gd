extends "res://tests/test_case.gd"
## The road to Rathsolas's gate: the gallows, the deserted cabins, the field walls and what
## the refugees dropped (layout `city.approach`, tools/world/levels/rathsolas_field.gd).
## They dress the fields, so they are built, they stay off the way (nothing solid is built
## for them), and the two solid things on the way have their hole in the navmesh.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
const LAYOUT := "res://data/world/levels/act4/rathsolas.json"

## A cabin is about 4 m deep, a field wall 0.7 m thick, a dropped bundle 0.5 m.
const OFF_THE_FLOOR := {"cabins": 2.0, "dropped": 0.5, "pollards": 0.5}
const WALL_OFF_THE_FLOOR := 0.6


func test_the_fields_are_dressed_and_off_the_way() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var approach: Dictionary = layout["city"]["approach"]
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)

	for i in range((approach["cabins"] as Array).size()):
		assert_not_null(zone.get_node_or_null("Props/LM_cabin_%d" % i), "cabin %d stands" % i)
	for i in range((approach["dropped"] as Array).size()):
		assert_not_null(zone.get_node_or_null("Props/LM_dropped_%d" % i), "bundle %d lies" % i)

	for kind: String in OFF_THE_FLOOR:
		for spot: Array in approach[kind]:
			var gap := _to_floor(map, Vector2(spot[0], spot[1]))
			assert_true(
				gap >= OFF_THE_FLOOR[kind],
				"%s at %s stands %.1f m from the floor" % [kind, spot.slice(0, 2), gap]
			)
	for line: Array in approach["walls"]:
		for k in range(line.size() - 1):
			var a := Vector2(line[k][0], line[k][1])
			var b := Vector2(line[k + 1][0], line[k + 1][1])
			for step in range(ceili(a.distance_to(b)) + 1):
				var at := a.move_toward(b, step)
				var gap := _to_floor(map, at)
				assert_true(gap >= WALL_OFF_THE_FLOOR, "field wall on the floor at %s" % at)
	zone.free()


func test_the_gallows_and_the_waypoint_stone_are_not_floor() -> void:
	## The navmesh ran through the waypoint stone, so a click past it led into the stone.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)
	for lm: Dictionary in layout["landmarks"]:
		if lm["id"] == "gallows":
			var gap := _to_floor(map, Vector2(lm["pos"][0], lm["pos"][1]))
			assert_true(gap >= 1.0, "the gallows leave a hole, got %.1f m" % gap)
	var stone := zone.find_child("WaypointStone", true, false) as Node3D
	assert_not_null(stone, "the waypoint has its stone")
	if stone != null:
		var at := stone.global_position
		var gap := _to_floor(map, Vector2(at.x, -at.z))
		assert_true(gap >= 0.5, "the waypoint stone leaves a hole, got %.1f m" % gap)
	zone.free()


func _ready_map(zone: Node3D) -> RID:
	## The zone's ground joins the map a few physics frames after it enters the tree.
	var map := zone.get_world_3d().navigation_map
	var spawn := zone.get_tree().get_first_node_in_group("zone_waypoint") as Node3D
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, spawn.global_position) != Vector3.ZERO:
				break
	return map


func _to_floor(map: RID, at: Vector2) -> float:
	## Metres on the plan from a plan point (x east, y north) to the nearest walkable ground.
	var ground := Vector3(at.x, 0.0, -at.y)
	for i in range(3):  # at the floor's own height, or a slope would pull the point aside
		var level := Vector3(at.x, ground.y, -at.y)
		ground = NavigationServer3D.map_get_closest_point(map, level)
	return Vector2(ground.x, -ground.z).distance_to(at)
