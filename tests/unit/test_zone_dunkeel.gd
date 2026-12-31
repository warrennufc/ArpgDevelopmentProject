extends "res://tests/test_case.gd"
## Smoke test for Dunkeel (Act 2's mountain town): it loads on its
## own, carries the shared zone markers and the town markers (docs/world/levels/
## README.md, "Towns"), nothing fights there, every service is a short walk from
## the waypoint, no building hides the people the hero comes to see, and every lamp
## names a source.

const ZONE := "res://scenes/zones/act2/dunkeel.tscn"
const LAYOUT := "res://data/world/levels/act2/dunkeel.json"
## Longest walk from the waypoint to a service (README, "Towns", PROPOSED). The
## navmesh cuts corners, so the plan's own check is the stricter one.
const MAX_SERVICE_WALK := 40.0
## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
## Triangles and draw calls per view, measured by tools/world/levels/zone_load.gd.
const LOAD_REPORT := "res://docs/world/levels/act2/dunkeel/draw_load.json"
## The hero against the ground, by tools/world/levels/mob_contrast.gd --hero.
const HERO_REPORT := "res://docs/world/levels/act2/dunkeel/hero_contrast.json"


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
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
		"Markers/Services",
		"Markers/Folk",
		"Props/LM_gatehouse",
		"Props/LM_oil_fire",
		"Props/LM_tower_house",
		"Props/LM_adit",
		"Rock/Bridge",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act2_dunkeel")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act2_"), "the way on leads to an act 2 zone, got %s" % next)
	assert_eq(zone.get_node("Markers/Packs").get_child_count(), 0, "nothing fights in a town")
	zone.free()


func test_services_and_folk_match_the_layout() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var open_services := []
	for s in layout["town"]["services"]:
		var m := zone.get_node_or_null("Markers/Services/%s" % s["id"]) as Marker3D
		assert_not_null(m, "service marker %s" % s["id"])
		if m == null:
			continue
		assert_true(m.is_in_group("town_service"), "%s in town_service group" % s["id"])
		assert_eq(m.get_meta("service", ""), s["service"])
		assert_eq(m.get_meta("open", null), s["open"])
		if s["open"]:
			open_services.append(s["service"])
		else:
			assert_true(m.get_meta("unlocked_by", "") != "", "%s says who opens it" % s["id"])
		# The marker looks at the point the layout names.
		var to := Vector3(s["face"][0] - s["pos"][0], 0, s["pos"][1] - s["face"][1]).normalized()
		assert_true((-m.basis.z).dot(to) > 0.99, "%s faces the hero" % s["id"])
	for needed in ["stash", "smith", "vendor", "respec", "story"]:
		assert_true(needed in open_services, "%s is open on arrival" % needed)
	for f in layout["town"]["folk"]:
		var body := zone.get_node_or_null("Folk/%s" % f["id"])
		assert_true(body is StaticBody3D, "%s stands in the town" % f["id"])
	zone.free()


func test_markers_stand_on_walkable_ground() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	for path in ["Entrance", "PlayerSpawn", "Waypoint", "Exit"]:
		var p: Vector3 = zone.get_node("Markers/" + path).global_position
		var ground := _plan(zone, p.x, -p.z)
		assert_almost_eq(ground.y, p.y, 0.6, "%s sits on the ground" % path)
	zone.free()


func test_everything_is_a_short_walk_from_the_waypoint() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var waypoint: Vector3 = zone.get_node("Markers/Waypoint").global_position
	var map: RID = await _ready_nav(zone, spawn)
	assert_true(_path_length(map, spawn, waypoint) > 0.0, "the waypoint is reachable")
	var through := _path_length(map, spawn, zone.get_node("Markers/Exit").global_position)
	assert_true(through > 60.0 and through < 150.0, "straight through is %.0f m" % through)
	for s in zone.get_node("Markers/Services").get_children():
		var walk := _path_length(map, waypoint, (s as Node3D).global_position)
		assert_true(walk > 0.0 and walk <= MAX_SERVICE_WALK, "%s is a %.0f m walk" % [s.name, walk])
	# People and the town's fire stand in holes in the navmesh, so click-to-move goes round them.
	for path in ["Props/LM_oil_fire", "Folk/f07_miner", "Folk/smith"]:
		var at: Vector3 = (zone.get_node(path) as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		assert_true(gap > 0.4, "the path keeps %.1f m from %s" % [gap, path])
	zone.free()


func test_the_path_keeps_clear_of_solid_things() -> void:
	## Click-to-move must go round a cask or a cart, never into it.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	var seen := 0
	for n in zone.get_node("Props").find_children("*", "StaticBody3D", true, false):
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		seen += 1
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, n.name])
	assert_true(seen > 40, "the town's solid things are there, got %d" % seen)
	zone.free()


func test_nothing_hides_the_people() -> void:
	## Rays from the waypoint, the way out and each service toward the game camera
	## must not meet a wall, a roof or the gate.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := []
	for n in zone.get_node("Props").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var triangles := mi.mesh.generate_triangle_mesh()
		if triangles != null:
			walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	assert_true(walls.size() > 40, "the town's meshes are there, got %d" % walls.size())
	var spots: Array[Node] = zone.get_node("Markers/Services").get_children()
	spots.append(zone.get_node("Markers/Waypoint"))
	spots.append(zone.get_node("Markers/PlayerSpawn"))
	spots.append(zone.get_node("Markers/Exit"))
	for spot in spots:
		# Head height of someone standing there.
		var from: Vector3 = (spot as Node3D).global_position + Vector3.UP * 1.5
		assert_true(not _blocked(walls, from, from + TO_CAMERA * 60.0), "%s is in view" % spot.name)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	## The gate and the launder cross the route: walking it must never lose the
	## hero for more than a step or two.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var walls := []
	for holder in ["Props", "Rock"]:
		for n in zone.get_node(holder).find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var triangles := mi.mesh.generate_triangle_mesh()
			if triangles != null:
				walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	var way_out: Vector3 = zone.get_node("Markers/Exit").global_position
	var path := NavigationServer3D.map_get_path(map, spawn, way_out, true)
	var lost := 0.0
	var worst := 0.0
	for i in range(path.size() - 1):
		var leg := path[i].distance_to(path[i + 1])
		var steps := maxi(int(leg / 0.5), 1)
		for k in range(steps):
			var at: Vector3 = path[i].lerp(path[i + 1], float(k) / steps) + Vector3.UP * 1.4
			lost = lost + leg / steps if _blocked(walls, at, at + TO_CAMERA * 60.0) else 0.0
			worst = maxf(worst, lost)
	assert_true(worst <= 3.0, "the hero is hidden for %.1f m at a stretch" % worst)
	zone.free()


func _blocked(walls: Array, from: Vector3, to: Vector3) -> bool:
	for w in walls:
		var into: Transform3D = w[0]
		var a := into * from
		var b := into * to
		if (w[1] as AABB).intersects_segment(a, b) == null:
			continue
		if not (w[2] as TriangleMesh).intersect_segment(a, b).is_empty():
			return true
	return false


func test_the_hero_stands_out_all_over_town() -> void:
	## Every ten metres of the way through and before the five open keepers (#214).
	for problem in MobContrastReport.way_problems(HERO_REPORT, 19):
		assert_true(false, "hero at " + problem)
	assert_true(FileAccess.file_exists(HERO_REPORT), "the hero was measured")


func test_the_waypoint_ember_burns_in_its_niche() -> void:
	## The ember sits in a hole cut through the stone, in front of the back slab and
	## facing the camera; a rebuild with the shared stand-in would leave it floating.
	var zone := _load_zone()
	var stone := zone.get_node("Props/WaypointStone") as Node3D
	var ember := stone.get_node("Ember") as Node3D
	var toward := ember.position * Vector3(1, 0, 1)
	assert_true(
		toward.normalized().dot(Vector3(1, 0, 1).normalized()) > 0.99, "it faces the camera"
	)
	assert_true(toward.length() < 0.3, "it is inside the stone, not before it")
	var box: AABB = (stone.get_node("Mesh") as MeshInstance3D).mesh.get_aabb()
	assert_true(box.end.y > ember.position.y + 0.5, "the stone closes over it")
	zone.free()


func test_every_lamp_has_a_source() -> void:
	## M, 2026-12-21: light comes from a source the player can see. Warm light is
	## fire, hearths and lanterns; nothing in Dunkeel burns cold.
	var zone := _load_zone()
	var shadows := 0
	var lamps := 0
	for n in zone.get_node("Lights").get_children():
		var lamp := n as OmniLight3D
		if lamp == null:
			continue
		lamps += 1
		var why := String(lamp.get_meta("why", ""))
		assert_true(why != "", "%s names its source" % lamp.name)
		if lamp.shadow_enabled:
			shadows += 1
		var c := lamp.light_color
		assert_true(c.r > c.g and c.g > c.b, "%s burns warm" % lamp.name)
	assert_true(lamps >= 20, "the town is lit, got %d lamps" % lamps)
	assert_true(shadows <= 8, "at most 8 lamps cast shadows, got %d" % shadows)
	zone.free()


func _ready_nav(zone: Node3D, spawn: Vector3) -> RID:
	# The region joins the map a few iterations after it enters the tree, built
	# in the background: wait until the spawn has navmesh under it.
	var map := zone.get_world_3d().navigation_map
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
	return map


func _plan(zone: Node3D, x: float, y: float) -> Vector3:
	## A plan point (x east, y north) on the zone's ground.
	var space := zone.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, -y), Vector3(x, -20, -y), 1)
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3(x, 0, -y)


func _path_length(map: RID, from: Vector3, to: Vector3) -> float:
	## Navmesh walking distance between two points, or -1 when no path ends there.
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 2:
		return -1.0
	var end: Vector3 = path[path.size() - 1]
	if Vector2(end.x, end.z).distance_to(Vector2(to.x, to.z)) > 2.0:
		return -1.0
	var length := 0.0
	for i in range(path.size() - 1):
		length += path[i].distance_to(path[i + 1])
	return length


func test_the_zone_is_light_enough_to_draw() -> void:
	# Re-run zone_load.gd after every rebuild.
	var wrong := ZoneLoadReport.problems(LOAD_REPORT, LAYOUT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_the_hero_can_walk_it_all_and_never_off_it() -> void:
	## The edge of the gorge used to wall off both ends of the bridge, so nobody could get
	## into town, and the bridge's rails hung nine metres under its deck.
	var zone := _load_zone()
	var map := zone.get_world_3d().navigation_map
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var faults := await ZoneRoute.faults_underfoot(zone, map, layout)
	assert_true(faults.is_empty(), "\n".join(faults))
	zone.free()


func test_a_fight_is_light_enough_to_draw() -> void:
	## The hero and a crowd make every lamp near them draw its shadows again (#362).
	var wrong := ZoneLoadReport.fight_problems(LOAD_REPORT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_the_mine_doors_sill_lies_low() -> void:
	## He walks on the ground, not on the slabs drawn over it: any higher than this and
	## his feet sink into them.
	var zone := _load_zone()
	await tree.physics_frame
	var door := zone.get_node("Props/LM_adit") as Node3D
	var mesh := (door.get_node("Mesh") as MeshInstance3D).mesh
	var seen := 0
	for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		# In front of the door leaves, between the jambs, where only the sill is low.
		if absf(v.x) > 1.6 or v.z < 0.8 or v.y > 0.6:
			continue
		seen += 1
		var at := door.global_transform * v
		var over := at.y - _plan(zone, at.x, -at.z).y
		assert_true(over < 0.1, "the sill stands %.2f m proud at %s" % [over, v])
	assert_true(seen > 10, "the sill is there, got %d corners" % seen)
	zone.free()
