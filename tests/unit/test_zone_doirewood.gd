extends "res://tests/test_case.gd"
## Smoke test for the Doirewood zone (Act 3): it loads on its own, carries the
## shared zone markers (docs/world/levels/README.md), and every marker the hero
## or a pack needs sits on ground the hero can stand on and path across.

const ZONE := "res://scenes/zones/act3/doirewood.tscn"
const LAYOUT := "res://data/world/levels/act3/doirewood.json"


func _load_zone() -> Node3D:
	var scene: PackedScene = load(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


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
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act3_doirewood")
	var exit_marker := zone.get_node("Markers/Exit")
	assert_eq(exit_marker.get_meta("next_zone", ""), "act3_kilfarrow")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	zone.free()


func test_every_layout_pack_has_a_marker_with_roster() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var packs := zone.get_node("Markers/Packs")
	assert_eq(packs.get_child_count(), (layout["packs"] as Array).size(), "one marker per pack")
	var mobs := 0
	for p in layout["packs"]:
		var marker := packs.get_node_or_null(String(p["id"]))
		assert_not_null(marker, "pack marker %s" % p["id"])
		if marker:
			assert_true(marker.is_in_group("pack_spawn"), "%s in pack_spawn group" % p["id"])
			assert_eq(marker.get_meta("roster", ""), p["roster"])
			mobs += int(marker.get_meta("count", 0))
	# M wants dangerous zones with room for a good number of packs.
	assert_true(packs.get_child_count() >= 12, "at least 12 packs")
	assert_true(mobs >= 60, "at least 60 mobs in the zone")
	zone.free()


func test_markers_stand_on_walkable_ground() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var space := zone.get_world_3d().direct_space_state
	var markers: Array[Node] = [
		zone.get_node("Markers/Entrance"),
		zone.get_node("Markers/PlayerSpawn"),
		zone.get_node("Markers/Waypoint"),
		zone.get_node("Markers/Exit"),
	]
	for m in zone.get_node("Markers/Packs").get_children():
		if m.get_meta("tier", "") != "ambusher":  # waits in its pool
			markers.append(m)
	for m in markers:
		var p: Vector3 = (m as Node3D).global_position
		var q := PhysicsRayQueryParameters3D.create(
			p + Vector3.UP * 30.0, p + Vector3.DOWN * 5.0, 1
		)
		var hit := space.intersect_ray(q)
		assert_true(not hit.is_empty(), "%s should have ground under it" % m.name)
		if not hit.is_empty():
			assert_almost_eq(hit["position"].y, p.y, 0.6, "%s sits on the ground" % m.name)
	zone.free()


func test_navmesh_joins_entrance_waypoint_and_exit() -> void:
	var zone := _load_zone()
	var region := zone.get_node("NavigationRegion3D") as NavigationRegion3D
	assert_not_null(region.navigation_mesh, "zone has a baked navmesh")
	var map := zone.get_world_3d().navigation_map
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	# The region joins the map a few iterations after it enters the tree, built
	# in the background: wait until the spawn has navmesh under it.
	var on_mesh := Vector3.ZERO
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			on_mesh = NavigationServer3D.map_get_closest_point(map, spawn)
			if on_mesh != Vector3.ZERO:
				break
	assert_true(
		on_mesh.distance_to(spawn) < 1.0, "spawn should be on the navmesh, got %s" % on_mesh
	)
	for target_name in ["Markers/Waypoint", "Markers/Exit", "Markers/Packs/p17_elk_arena"]:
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
