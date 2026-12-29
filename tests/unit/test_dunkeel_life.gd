extends "res://tests/test_case.gd"
## Dunkeel's people, and the ground they and the hero stand on (test_zone_dunkeel.gd has
## the rest of the town).

const FOLK := preload("res://tools/world/levels/dunkeel_folk.gd")
const CRAG := preload("res://tools/world/levels/dunkeel_crag.gd")
const ZONE := "res://scenes/zones/act2/dunkeel.tscn"
const LAYOUT := "res://data/world/levels/act2/dunkeel.json"
const LOAD_REPORT := "res://docs/world/levels/act2/dunkeel/draw_load.json"
## The hero with his gear and all his shadows took the court from 590 thousand triangles to
## 1.41 million when QA measured him (PR 293).
const HERO_COST := 820_000
## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _everyone(layout: Dictionary) -> Array:
	var keepers: Array = layout["town"]["services"].filter(
		func(s: Dictionary) -> bool: return s.has("look")
	)
	return layout["town"]["folk"] + keepers


func test_no_walkable_ground_runs_inside_a_prop() -> void:
	## Four props stood on the navmesh with no hole under them, so a path led into them and
	## a dodge from there could come out on the far side (#273 in Kilfarrow).
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(inside.is_empty(), "walkable ground inside solids at %s" % [inside.slice(0, 5)])
	zone.free()


func test_no_scrap_of_ground_is_closed_in() -> void:
	## People and benches make holes in the navmesh, which can cut a corner off.
	var zone := _load_zone()
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map := zone.get_world_3d().navigation_map
	var ground := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var joined := false
	for i in range(300):  # the map may hold the last test's zone for a frame or two
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			joined = NavigationServer3D.map_get_closest_point_owner(map, spawn) == ground
			if joined:
				break
	assert_true(joined, "the zone's navmesh joined the map")
	var cut_off := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(cut_off.is_empty(), "nobody can reach %s" % [cut_off])
	zone.free()


func test_the_people_are_at_their_work() -> void:
	## Each has a look, a plain copy to cast the shadow, and a trade that few share.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var trades := {}
	var people := _everyone(layout)
	assert_eq(people.size(), 29, "25 townsfolk and four keepers; the strongbox keeps itself")
	for f in people:
		assert_true(FOLK.MINE_LOOKS.has(f["look"]), "%s has a look" % f["id"])
		var does: String = FOLK.MINE_LOOKS[f["look"]]["does"]
		trades[does] = trades.get(does, 0) + 1
		var body := zone.get_node("Folk/%s/Mesh" % f["id"]) as MeshInstance3D
		var shade := zone.get_node("Folk/%s/Shadow" % f["id"]) as MeshInstance3D
		var drawn: int = body.mesh.surface_get_array_index_len(0) / 3
		assert_true(drawn < 9000, "%s is %d triangles" % [f["id"], drawn])
		assert_true(shade.mesh.surface_get_array_index_len(0) / 3 < drawn, "a plainer shadow")
	assert_true(trades.size() >= 18, "%d trades" % trades.size())
	assert_true(trades.values().max() <= 3, "no trade fills the town: %s" % trades)
	zone.free()


func test_everyone_is_in_view() -> void:
	## The gate's tall drum used to hide three of them: nobody is modelled for nothing.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := []
	for n in zone.get_node("Props").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var triangles := mi.mesh.generate_triangle_mesh()
		if triangles != null:
			walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	assert_true(walls.size() > 40, "the town's meshes are there, got %d" % walls.size())
	var chest := {"stand": 1.3, "kneel": 0.8, "sit": 0.8}
	for f in _everyone(layout):
		var who: Dictionary = FOLK.MINE_LOOKS[f["look"]]
		var body := zone.get_node("Folk/%s/Mesh" % f["id"]) as MeshInstance3D
		var at: Vector3 = body.global_transform * Vector3(0, chest[who["pose"]], 0)
		assert_true(not _hidden(walls, at + TO_CAMERA * 0.4), "%s is in view" % f["id"])
	zone.free()


func _hidden(walls: Array, from: Vector3) -> bool:
	for w in walls:
		var into: Transform3D = w[0]
		var a := into * from
		var b := into * (from + TO_CAMERA * 60.0)
		if (w[1] as AABB).intersects_segment(a, b) == null:
			continue
		if not (w[2] as TriangleMesh).intersect_segment(a, b).is_empty():
			return true
	return false


func test_neighbours_do_not_share_a_roof() -> void:
	## Every house used to be the same box with the same roof.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var kinds := {}
	var last := ""
	for house: Dictionary in layout["dunkeel"]["cabins"]:
		var roof: String = house.get("roof", "")
		assert_true(roof != "", "%s has no roof kind" % house["id"])
		assert_true(roof != last, "%s has the roof of the house beside it" % house["id"])
		kinds[roof] = true
		last = roof
	assert_true(kinds.size() >= 5, "only %d kinds of roof" % kinds.size())


func test_lamps_do_not_draw_the_rock_into_their_shadows() -> void:
	## The gorge and the cliff are most of the zone's triangles. Drawn again for every lamp
	## with a shadow they took the court over the drawing limit.
	var zone := _load_zone()
	for kind: String in ["Crag_*", "GorgeCrag_*", "Boulders", "BrinkRocks"]:
		var rocks := zone.find_children(kind, "Node3D", true, false)
		assert_true(rocks.size() > 0, "the zone has rock called %s" % kind)
		for rock: Node in rocks:
			var layers := (rock.get_node("Mesh") as MeshInstance3D).layers
			assert_eq(layers, CRAG.ROCK_LAYER, "%s is on the rock layer" % rock.name)
	var lamps := 0
	for lamp: OmniLight3D in zone.find_children("*", "OmniLight3D", true, false):
		if lamp.shadow_enabled:
			lamps += 1
			var drawn := lamp.shadow_caster_mask & CRAG.ROCK_LAYER
			assert_eq(drawn, 0, "%s draws the rock into its shadow" % lamp.name)
	assert_true(lamps > 0, "some lamp casts shadows")
	zone.free()


func test_every_view_leaves_room_for_the_hero() -> void:
	## The report is measured without him, and he costs up to HERO_COST.
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOAD_REPORT))
	for shot: String in report["shots"]:
		var triangles := int(report["shots"][shot]["triangles"])
		assert_true(triangles + HERO_COST <= 1_400_000, "%s: %d" % [shot, triangles])
