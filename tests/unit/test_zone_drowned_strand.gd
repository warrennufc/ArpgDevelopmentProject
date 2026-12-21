extends "res://tests/test_case.gd"
## Smoke test for the Drowned Strand zone (Act 1, the start of the game): it loads
## on its own, carries the shared zone markers (docs/world/levels/README.md),
## every marker the hero or a pack needs sits on ground the hero can stand on and
## path across, the channel crossings carry the hero, and the shoreline stops the
## hero and the mobs at the surf.

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const LAYOUT := "res://data/world/levels/act1/drowned_strand.json"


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
		"Sea",
		"Collision/Ground",
		"NavigationRegion3D",
		"Markers/Entrance",
		"Markers/PlayerSpawn",
		"Markers/Waypoint",
		"Markers/Exit",
		"Markers/Packs",
		"ClimateZone",
		"Props/LM_galley_wreck",
		"Props/LM_round_tower",
		"Props/Crossing_fish_weir",
		"Props/Crossing_fallen_mast",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act1_drowned_strand")
	assert_eq(zone.get_meta("act", 0), 1)
	assert_eq(zone.get_node("Markers/Exit").get_meta("next_zone", ""), "act1_ballywrack")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	zone.free()


func test_every_layout_pack_has_a_marker_with_roster() -> void:
	var layout := _layout()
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
	var markers: Array[Node] = [
		zone.get_node("Markers/Entrance"),
		zone.get_node("Markers/PlayerSpawn"),
		zone.get_node("Markers/Waypoint"),
		zone.get_node("Markers/Exit"),
	]
	for m in zone.get_node("Markers/Packs").get_children():
		if m.get_meta("tier", "") != "ambusher":  # a seal waits in its channel
			markers.append(m)
	for m in markers:
		var p: Vector3 = (m as Node3D).global_position
		var hit := _ray(zone, p + Vector3.UP * 30.0, p + Vector3.DOWN * 5.0)
		assert_true(not hit.is_empty(), "%s should have ground under it" % m.name)
		if not hit.is_empty():
			assert_almost_eq(hit["position"].y, p.y, 0.6, "%s sits on the ground" % m.name)
	zone.free()


func test_crossings_carry_the_hero_over_the_channels() -> void:
	var layout := _layout()
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	for t in layout["togher"]:
		var a := Vector2(t["from"][0], t["from"][1])
		var c := Vector2(t["to"][0], t["to"][1])
		var mid := (a + c) * 0.5
		var hit := _ray(zone, Vector3(mid.x, 30.0, -mid.y), Vector3(mid.x, -10.0, -mid.y))
		assert_true(not hit.is_empty(), "%s should have a deck" % t["name"])
		if not hit.is_empty():
			# The deck sits on the banks' level, above the channel water.
			var water := float(layout["pools"][0]["level"])
			assert_true(hit["position"].y > water, "%s deck above the water" % t["name"])
	zone.free()


func test_shoreline_stops_the_hero_at_the_surf() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	# Walking west off the strand (plan y = 50) runs into the zone edge at the
	# water's edge, about plan x = 44, before the open sea.
	var hit := _ray(zone, Vector3(52.0, 1.0, -50.0), Vector3(20.0, 1.0, -50.0))
	assert_true(not hit.is_empty(), "a wall should stand at the shoreline")
	if not hit.is_empty():
		assert_true(hit["position"].x > 38.0, "the wall is at the surf, got %s" % hit["position"])
	zone.free()


func test_navmesh_joins_spawn_to_waypoint_exit_and_side_elites() -> void:
	var zone := _load_zone()
	var region := zone.get_node("NavigationRegion3D") as NavigationRegion3D
	assert_not_null(region.navigation_mesh, "zone has a baked navmesh")
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var on_mesh := NavigationServer3D.map_get_closest_point(map, spawn)
	assert_true(
		on_mesh.distance_to(spawn) < 1.0, "spawn should be on the navmesh, got %s" % on_mesh
	)
	for target_name in [
		"Markers/Waypoint",
		"Markers/Exit",
		"Markers/Packs/p08_barnacle_hulk",
		"Markers/Packs/p16_wrack_herald",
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
	# Out at sea there is no navmesh: the closest point is back on the strand.
	var at_sea := Vector3(20.0, 0.0, -50.0)
	var closest := NavigationServer3D.map_get_closest_point(map, at_sea)
	assert_true(closest.x > 40.0, "no navmesh at sea, closest was %s" % closest)
	zone.free()
