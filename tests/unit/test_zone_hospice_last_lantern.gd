extends "res://tests/test_case.gd"
## Smoke test for the Hospice of the Last Lantern (Act 4's town): it loads on its
## own, carries the shared zone markers and the town markers (docs/world/levels/
## README.md, "Towns"), nothing fights there, every service is a short walk from
## the waypoint, no building hides the people the hero comes to see, and every lamp
## names a source.

const ZONE := "res://scenes/zones/act4/hospice_last_lantern.tscn"
const LAYOUT := "res://data/world/levels/act4/hospice_last_lantern.json"
## Longest walk from the waypoint to a service (README, "Towns", PROPOSED). The
## navmesh cuts corners, so the plan's own check is the stricter one.
const MAX_SERVICE_WALK := 40.0
## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
## The longest stretch of the way a roof or wall may hide the hero, in metres.
const MAX_LOST := 1.5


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
		"Props/LM_last_lantern",
		"Props/LM_infirmary",
		"Props/LM_broken_gate",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act4_hospice_last_lantern")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act4_"), "the way on leads to an act 4 zone, got %s" % next)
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
	# People and the Lantern stand in holes in the navmesh, so click-to-move goes round them.
	for path in ["Props/LM_last_lantern", "Folk/f03_pilgrim", "Folk/smith"]:
		var at: Vector3 = (zone.get_node(path) as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		assert_true(gap > 0.4, "the path keeps %.1f m from %s" % [gap, path])
	zone.free()


func test_paths_go_round_everything_solid() -> void:
	## A tent, table or person that stops the hero needs a hole in the navmesh, or
	## click to move walks him into it and leaves him there.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var solid := 0
	for holder in ["Props", "Folk"]:
		for n in zone.get_node(holder).find_children("*", "CollisionShape3D", true, false):
			var c := n as CollisionShape3D
			var round_one := c.shape as CylinderShape3D
			if round_one == null:
				continue
			solid += 1
			var at := c.global_position
			var near := NavigationServer3D.map_get_closest_point(map, at)
			var gap := Vector2(near.x - at.x, near.z - at.z).length()
			assert_true(
				gap > round_one.radius - 0.15,
				(
					"paths come %.1f m from the middle of %s, which is %.1f m wide"
					% [gap, c.get_parent().name, round_one.radius]
				)
			)
	assert_true(solid > 45, "the town has solid things in it, got %d" % solid)
	zone.free()


func test_the_people_have_bodies() -> void:
	## Not cones: a neck narrower than the head and the shoulders, at the height the
	## pose gives, and a cheap copy that casts the shadow.
	var tall := {"stand": 1.45, "kneel": 0.95, "sit": 0.9}
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	for f in layout["town"]["folk"]:
		var body := zone.get_node("Folk/%s/Mesh" % f["id"]) as MeshInstance3D
		var box := body.mesh.get_aabb()
		var least: float = tall[f["pose"]]
		assert_true(box.position.y + box.size.y > least, "%s is too short" % f["id"])
		assert_true(absf(box.position.y) < 0.06, "%s stands on the ground" % f["id"])
		assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var shade := zone.get_node("Folk/%s/Shadow" % f["id"]) as MeshInstance3D
		var full := body.mesh.get_faces().size() / 3
		var plain := shade.mesh.get_faces().size() / 3
		assert_true(full > 1500 and full < 4500, "%s has %d triangles" % [f["id"], full])
		assert_true(plain < full * 0.45, "%s casts with %d triangles" % [f["id"], plain])
	zone.free()


func test_nothing_hides_the_people() -> void:
	## Rays from the waypoint, the way out and each service toward the game camera
	## must not meet a wall, roof or tent.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := []
	for holder in ["City", "Props"]:
		for n in zone.get_node(holder).find_children("*", "MeshInstance3D", true, false):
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


func test_nothing_hides_the_hero_on_the_way_through() -> void:
	## Every half metre, there and to each keeper: the kitchen's roof hid him for 4 m, and
	## the ten metre steps of hero_contrast.json walked past it.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var waypoint: Vector3 = zone.get_node("Markers/Waypoint").global_position
	var way_out: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var sight := ZoneSight.new(zone, ["City", "Props"])
	assert_true(sight.walls.size() > 40, "the town's meshes are there")
	var walks := [["the exit", spawn, way_out]]
	for s in zone.get_node("Markers/Services").get_children():
		walks.append([s.name, waypoint, (s as Node3D).global_position])
	for walk: Array in walks:
		var path := NavigationServer3D.map_get_path(map, walk[1], walk[2], true)
		var lost := sight.longest_loss(path)
		assert_true(
			lost[0] <= MAX_LOST,
			"he is out of sight for %.1f m at %s on the way to %s" % [lost[0], lost[1], walk[0]]
		)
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


func test_every_lamp_has_a_source() -> void:
	## M, 2026-12-21: light comes from a source the player can see. Warm light is
	## fire and lamps; the only cold lamps are the star-glass.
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
		if why.begins_with("star-glass"):
			assert_true(c.b > c.r, "%s is cold" % lamp.name)
		else:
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
