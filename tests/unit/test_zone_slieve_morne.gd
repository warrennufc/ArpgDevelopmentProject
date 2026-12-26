extends "res://tests/test_case.gd"
## Smoke test for Slieve Morne (Act 2, zone 1): it loads on its own, carries the
## shared zone markers (docs/world/levels/README.md), every marker the hero or a
## pack needs sits on open ground, the navmesh joins the spawn to the waypoint,
## the exit and both side elites, the toll gate is a real chokepoint, the peat
## hags block, and the purple moor-grass beds are tagged as slow ground.

const ZONE := "res://scenes/zones/act2/slieve_morne.tscn"
const LAYOUT := "res://data/world/levels/act2/slieve_morne.json"


func _load_zone() -> Node3D:
	var scene: PackedScene = load(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


func _ray(zone: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var space := zone.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _ground_y(zone: Node3D, x: float, y: float) -> float:
	var hit := _ray(zone, Vector3(x, 60.0, -y), Vector3(x, -20.0, -y))
	return hit["position"].y if not hit.is_empty() else 0.0


func _ready_nav(zone: Node3D, at: Vector3) -> RID:
	## The region joins the map a few iterations after it enters the tree.
	var map := zone.get_world_3d().navigation_map
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, at) != Vector3.ZERO:
				break
	return map


func test_zone_has_shared_layout_and_markers() -> void:
	var zone := _load_zone()
	for path in [
		"WorldEnvironment",
		"Terrain",
		"Collision/Ground",
		"NavigationRegion3D",
		"Markers/Entrance",
		"Markers/PlayerSpawn",
		"Markers/Waypoint",
		"Markers/Exit",
		"Markers/Packs",
		"ClimateZone",
		"Props/LM_booley_hut",
		"Props/LM_grave_cairn",
		"Props/LM_beacon_tower",
		"Props/LM_watch_hut",
		"Props/LM_toll_wall",
		"Props/WaypointStone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act2_slieve_morne")
	assert_eq(zone.get_meta("act", 0), 2)
	assert_eq(zone.get_node("Markers/Exit").get_meta("next_zone", ""), "act2_barrowdeep")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var climate: Resource = zone.get_node("ClimateZone").get("profile")
	assert_not_null(climate, "zone has a climate profile")
	if climate:
		assert_eq(String(climate.get("id")), "frost", "Act 2 mountains are frost climate")
	zone.free()


func test_every_layout_pack_has_a_marker_with_roster() -> void:
	var layout := _layout()
	var zone := _load_zone()
	var packs := zone.get_node("Markers/Packs")
	assert_eq(packs.get_child_count(), (layout["packs"] as Array).size(), "one marker per pack")
	var mobs := 0
	var elites := 0
	for p in layout["packs"]:
		var marker := packs.get_node_or_null(String(p["id"]))
		assert_not_null(marker, "pack marker %s" % p["id"])
		if marker:
			assert_true(marker.is_in_group("pack_spawn"), "%s in pack_spawn group" % p["id"])
			assert_eq(marker.get_meta("roster", ""), p["roster"])
			mobs += int(marker.get_meta("count", 0))
			if marker.get_meta("tier", "") == "elite":
				elites += 1
	# M wants dangerous zones with room for a good number of packs.
	assert_true(packs.get_child_count() >= 12, "at least 12 packs")
	assert_true(mobs >= 60, "at least 60 mobs in the zone, got %d" % mobs)
	assert_eq(elites, 2, "the Puca and the Cailleach's Daughter")
	zone.free()


func test_markers_stand_on_open_ground() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var markers: Array[Node] = [
		zone.get_node("Markers/Entrance"),
		zone.get_node("Markers/PlayerSpawn"),
		zone.get_node("Markers/Waypoint"),
		zone.get_node("Markers/Exit"),
	]
	markers.append_array(zone.get_node("Markers/Packs").get_children())
	for m in markers:
		var p: Vector3 = (m as Node3D).global_position
		var hit := _ray(zone, p + Vector3.UP * 30.0, p + Vector3.DOWN * 5.0)
		assert_true(not hit.is_empty(), "%s should have ground under it" % m.name)
		if not hit.is_empty():
			# The first thing a ray from the sky meets is the ground, not a prop.
			assert_true(
				hit["collider"] == zone.get_node("Collision/Ground"),
				"%s should not be inside a prop, hit %s" % [m.name, hit["collider"].name]
			)
			assert_almost_eq(hit["position"].y, p.y, 0.6, "%s sits on the ground" % m.name)
	zone.free()


func test_toll_gate_is_a_chokepoint() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	# At the gate (plan 140, 257.5) the walls stand within 2.5 m on each side.
	var h := _ground_y(zone, 140.0, 257.5) + 1.0
	for dir in [1.0, -1.0]:
		var hit := _ray(zone, Vector3(140.0, h, -257.5), Vector3(140.0 + dir * 12.0, h, -257.5))
		assert_true(not hit.is_empty(), "a wall should close the gap on side %s" % dir)
		if not hit.is_empty():
			assert_true(
				absf(hit["position"].x - 140.0) < 2.5,
				"gate is narrow, wall at %s" % hit["position"]
			)
	zone.free()


func test_peat_hags_block_the_hero() -> void:
	var layout := _layout()
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	for hg in layout["hags"]:
		var mid := Vector2((hg[0] + hg[2]) * 0.5, (hg[1] + hg[3]) * 0.5)
		var along := (Vector2(hg[2], hg[3]) - Vector2(hg[0], hg[1])).normalized()
		var across := Vector2(-along.y, along.x)
		var a := mid - across * 4.0
		var c := mid + across * 4.0
		# Probe the ground beside the hag: a probe at its middle lands on its top.
		var h := maxf(_ground_y(zone, a.x, a.y), _ground_y(zone, c.x, c.y)) + 0.6
		var hit := _ray(zone, Vector3(a.x, h, -a.y), Vector3(c.x, h, -c.y))
		assert_true(not hit.is_empty(), "hag at %s should block" % mid)
	zone.free()


func test_tall_grass_beds_are_tagged_slow_ground() -> void:
	var layout := _layout()
	var zone := _load_zone()
	var beds := zone.get_tree().get_nodes_in_group("zone_slow_ground")
	assert_eq(beds.size(), (layout["tall_grass"] as Array).size(), "one area per bed")
	for bed in beds:
		var s: float = bed.get_meta("speed_scale", 1.0)
		assert_true(s > 0.0 and s < 1.0, "%s slows, got %s" % [bed.name, s])
	zone.free()


func test_navmesh_joins_spawn_to_waypoint_exit_and_side_elites() -> void:
	var zone := _load_zone()
	var region := zone.get_node("NavigationRegion3D") as NavigationRegion3D
	assert_not_null(region.navigation_mesh, "zone has a baked navmesh")
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var on_mesh := NavigationServer3D.map_get_closest_point(map, spawn)
	assert_true(on_mesh.distance_to(spawn) < 1.0, "spawn on the navmesh, got %s" % on_mesh)
	for target_name in [
		"Markers/Waypoint",
		"Markers/Exit",
		"Markers/Packs/p04_slide_car_leader",
		"Markers/Packs/p09_puca",
		"Markers/Packs/p15_cailleachs_daughter",
		"Markers/Packs/p20_watch_hut",
	]:
		var target: Vector3 = zone.get_node(target_name).global_position
		var path := NavigationServer3D.map_get_path(map, spawn, target, true)
		assert_true(path.size() > 1, "a path should reach %s" % target_name)
		if path.size() > 1:
			var end: Vector3 = path[path.size() - 1]
			assert_true(
				Vector2(end.x, end.z).distance_to(Vector2(target.x, target.z)) < 2.0,
				"path to %s should end at it, ended %s" % [target_name, end]
			)
	zone.free()
