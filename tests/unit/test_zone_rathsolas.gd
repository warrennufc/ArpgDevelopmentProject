extends "res://tests/test_case.gd"
## Smoke test for the Rathsolas zone (Act 4): it loads on its own, carries the
## shared zone markers (docs/world/levels/README.md), every marker the hero or a
## pack needs sits on ground the hero can stand on and path across, both ways in
## (the gate and the breach) reach the High Street, the route runs one way
## through (docs/world/levels/README.md, "One way through"), and the market cross
## leaves a hole in the navmesh so mobs path round it.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
const LAYOUT := "res://data/world/levels/act4/rathsolas.json"

## "One way through" limits (docs/world/levels/README.md), measured on the baked
## navmesh. Its corners are cut a little tighter than the plan grid's, so the
## detour limit has a metre to spare over the plan's 15 m.
const MAX_DETOUR := 15.0
const MAX_PACK_GAP := 45.0
const MAX_OPENING := 60.0
const MOBS_PER_100M := Vector2(18.0, 40.0)
## Most of a pack's ground that buildings may hide from the game camera (the
## same limit as Doirewood's trees, PROPOSED).
const MAX_FIGHT_HIDDEN := 0.15
## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)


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
		"Markers/Packs",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act4_rathsolas")
	assert_not_null(zone.get_node_or_null("City"), "zone should have the city dressing")
	assert_not_null(zone.get_node_or_null("Props/LM_barbican"), "zone should have the gate")
	assert_not_null(
		zone.get_node_or_null("Props/LM_star_glass_heart"), "zone should have the star-glass"
	)
	var exit_marker := zone.get_node("Markers/Exit")
	assert_eq(exit_marker.get_meta("next_zone", ""), "act4_hospice_last_lantern")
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
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	for target_name in [
		"Markers/Waypoint",
		"Markers/Exit",
		"Markers/Packs/p07_gate_yard",
		"Markers/Packs/p03_burned_camp",
		"Markers/Packs/p14_alchemists_yard",
		"Markers/Packs/p16_bell_yard",
		"Markers/Packs/p20_crater_shardbound",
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

	# The breach is the second way in, a fork that rejoins: from the field
	# outside it, a path reaches Tanners' Lane without going back round through
	# the gate.
	var outside := _plan(zone, 134, 75)
	var lane := _plan(zone, 144, 128)
	var length := _path_length(map, outside, lane)
	assert_true(
		length > 0.0 and length < 70.0,
		"through the breach is short (%.0f m), not round by the gate" % length
	)
	# Both arms of the fork lead on to the same High Street, and neither is more
	# than about a third longer than the other.
	var foot := _plan(zone, 108, 70)
	var join := _plan(zone, 137, 156)
	var via_gate := (
		_path_length(map, foot, _plan(zone, 114, 114))
		+ _path_length(map, _plan(zone, 114, 114), join)
	)
	var via_breach := _path_length(map, foot, outside) + _path_length(map, outside, join)
	assert_true(via_gate > 0.0 and via_breach > 0.0, "both arms reach the High Street")
	assert_true(
		maxf(via_gate, via_breach) <= 1.35 * minf(via_gate, via_breach),
		"gate arm %.0f m and breach arm %.0f m are close in length" % [via_gate, via_breach]
	)
	# The bell yard holds the way to the star-glass: the path from the
	# cathedral close to the crater goes through it.
	var to_crater := NavigationServer3D.map_get_path(
		map, _plan(zone, 204, 244), _plan(zone, 252, 254), true
	)
	var through_yard := false
	for q in to_crater:
		if Vector2(q.x, -q.z).distance_to(Vector2(226, 224)) < 10.0:
			through_yard = true
	assert_true(through_yard, "the way from the close to the crater crosses the bell yard")
	# One way through: the whole route is not much longer than the plan's.
	var route := _path_length(map, spawn, zone.get_node("Markers/Exit").global_position)
	assert_true(route > 380.0 and route < 520.0, "route entrance to exit is %.0f m" % route)
	# The market cross stands in a hole in the navmesh.
	var cross := _plan(zone, 148, 196)
	var nearest := NavigationServer3D.map_get_closest_point(map, cross)
	var flat := Vector2(nearest.x, nearest.z).distance_to(Vector2(cross.x, cross.z))
	assert_true(flat > 2.0, "mobs path round the market cross, nearest navmesh %.1f m" % flat)
	zone.free()


func test_zone_is_one_way_through() -> void:
	## M, 2026-12-21: linear zones, no backtracking, enough mobs. A side branch
	## put back into the layout, or an empty stretch, fails here (and so in CI).
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var route := _path_length(map, spawn, exit)
	assert_true(route > 0.0, "the exit is reachable")
	var along: Array[float] = []
	var mobs := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		var there := _path_length(map, spawn, at)
		var onward := _path_length(map, at, exit)
		assert_true(there > 0.0 and onward > 0.0, "%s is reachable" % pack.name)
		var detour := (there + onward - route) * 0.5
		assert_true(detour <= MAX_DETOUR, "%s is %.0f m off the route" % [pack.name, detour])
		along.append((there - onward + route) * 0.5)
		mobs += int(pack.get_meta("count", 0))
	along.sort()
	assert_true(along[0] <= MAX_OPENING, "first pack at %.0f m" % along[0])
	along.append(route)
	for i in range(along.size() - 1):
		var gap := along[i + 1] - along[i]
		assert_true(gap <= MAX_PACK_GAP, "%.0f m with no pack after %.0f m" % [gap, along[i]])
	var density := 100.0 * mobs / route
	assert_true(
		density >= MOBS_PER_100M.x and density <= MOBS_PER_100M.y,
		"%.0f mobs per 100 m of route" % density
	)
	# Every scrap of walkable ground, packs or not: an empty spur fails too.
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var deepest := 0.0
	var where := Vector3.ZERO
	for i in range(nav.get_polygon_count()):
		var centre := Vector3.ZERO
		var poly := nav.get_polygon(i)
		for v in poly:
			centre += verts[v] / poly.size()
		var there := _path_length(map, spawn, centre)
		var onward := _path_length(map, centre, exit)
		if there < 0.0 or onward < 0.0:
			continue
		var detour := (there + onward - route) * 0.5
		if detour > deepest:
			deepest = detour
			where = centre
	assert_true(
		deepest > 0.0 and deepest <= MAX_DETOUR,
		"dead end %.0f m deep at plan (%.0f, %.0f)" % [deepest, where.x, -where.z]
	)
	zone.free()


func test_no_building_hides_a_fight() -> void:
	## Rays from just above each pack's ground toward the game camera must
	## not meet a wall, roof or landmark (the tholsel once hid half of a pack).
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := []
	for holder in ["City", "Props"]:
		for n in zone.get_node(holder).find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var triangles := mi.mesh.generate_triangle_mesh()
			if triangles != null:
				walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	assert_true(walls.size() > 40, "the city's meshes are there, got %d" % walls.size())
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		var hidden := 0
		var total := 0
		for ring in range(4):
			for k in range(maxi(1, ring * 8)):
				var a := TAU * k / maxi(1, ring * 8)
				var from := at + Vector3(cos(a), 0.0, sin(a)) * radius * ring / 3.0
				from.y += 0.2
				total += 1
				if _blocked(walls, from, from + TO_CAMERA * 60.0):
					hidden += 1
		assert_true(
			hidden <= total * MAX_FIGHT_HIDDEN,
			"buildings hide %.0f%% of %s" % [100.0 * hidden / total, pack.name]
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


func test_every_fire_lights_the_street() -> void:
	## M, 2026-12-21: light comes from a source the player can see, and burning
	## houses throw a warm red glow. Each fire lamp has its flame beside it, and
	## stands in the open, not inside the walls that would swallow it.
	var zone := _load_zone()
	var flames: Array[Vector3] = []
	for n in zone.get_node("Atmosphere").get_children():
		if n.name.begins_with("Flame_"):
			flames.append((n as Node3D).position)
	assert_true(flames.size() >= 30, "open flames in the city, got %d" % flames.size())
	var fires := 0
	var shadows := 0
	for n in zone.get_node("Lights").get_children():
		var lamp := n as OmniLight3D
		if lamp == null:
			continue
		assert_true(String(lamp.get_meta("why", "")) != "", "%s names its source" % lamp.name)
		if lamp.shadow_enabled:
			shadows += 1
		if not lamp.name.begins_with("Fire_"):
			continue
		fires += 1
		var c := lamp.light_color
		assert_true(c.r > c.g and c.g > c.b, "%s burns warm" % lamp.name)
		var nearest := 99.0
		for f in flames:
			nearest = minf(nearest, f.distance_to(lamp.position))
		assert_true(nearest < 10.0, "%s has a flame %.0f m away" % [lamp.name, nearest])
	assert_true(fires >= 20, "fires along the streets, got %d" % fires)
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


func test_landmarks_on_the_floor_block_the_hero() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	for lm in layout["landmarks"]:
		if lm.has("block"):
			var node := zone.get_node_or_null("Props/LM_%s" % lm["id"])
			assert_true(node is StaticBody3D, "%s should have a collider" % lm["id"])
	zone.free()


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
