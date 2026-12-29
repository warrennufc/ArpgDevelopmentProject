extends "res://tests/test_case.gd"
## Smoke test for the Queen's Rath (Act 4's last zone): it loads on its own, carries
## the shared zone markers and the boss arena (docs/world/levels/README.md), runs one
## way through on the baked navmesh, nothing hides a fight, the arena or the walking
## hero from the game camera, its cover blocks, and every lamp has a source.

const ZONE := "res://scenes/zones/act4/queens_rath.tscn"
const BOSS := "p21_iseult"
const LAYOUT := "res://data/world/levels/act4/queens_rath.json"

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
	assert_eq(zone.get_meta("zone_id", ""), "act4_queens_rath")
	assert_not_null(zone.get_node_or_null("City"), "zone should have the city dressing")
	for lm in ["ember_heart", "great_hall", "first_beacon", "death_coach"]:
		assert_not_null(zone.get_node_or_null("Props/LM_" + lm), "the %s is there" % lm)
	assert_eq(zone.get_node("Markers/Exit").get_meta("next_zone", ""), "act4_hospice_last_lantern")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	zone.free()


func test_the_boss_holds_her_arena_and_the_way_out() -> void:
	var zone := _load_zone()
	var arena := zone.get_node("Markers/BossArena") as Marker3D
	var boss := zone.get_node("Markers/Packs/" + BOSS) as Marker3D
	assert_true(arena.is_in_group("zone_boss_arena"), "the arena is in its group")
	assert_eq(arena.get_meta("pack", ""), BOSS)
	assert_eq(boss.get_meta("tier", ""), "boss")
	assert_eq(zone.get_node("Markers/Exit").get_meta("opens_after", ""), BOSS)
	var radii: Vector2 = arena.get_meta("radii", Vector2.ZERO)
	assert_true(minf(radii.x, radii.y) >= 14.0, "room to dodge a boss, got %s" % radii)
	assert_true(boss.position.distance_to(arena.position) < radii.x, "she stands in her arena")
	for pack in zone.get_node("Markers/Packs").get_children():
		if pack != boss:
			var off: Vector3 = (pack as Marker3D).position - arena.position
			var reach := Vector2(off.x / radii.x, off.z / radii.y).length()
			assert_true(reach > 1.0, "%s stays out of the boss fight" % pack.name)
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


func test_the_route_holds_and_cover_is_walked_round() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var route := _path_length(map, spawn, exit)
	assert_true(route > 360.0 and route < 460.0, "route entrance to exit is %.0f m" % route)
	assert_true(
		_path_length(map, spawn, zone.get_node("Markers/Waypoint").global_position) > 0.0,
		"the waypoint is reachable"
	)
	# Glass trees and kneeling courtiers are cover: a navmesh hole and a collider each.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for group in [["trees", "tree"], ["kneelers", "kneelers"]]:
		var i := 0
		for q in layout["rath"][group[0]]:
			var prop_name := "%s_%02d" % [group[1], i]
			assert_true(
				zone.get_node_or_null("Props/LM_" + prop_name) is StaticBody3D,
				"%s has a collider" % prop_name
			)
			var at := _plan(zone, q[0], q[1])
			var near := NavigationServer3D.map_get_closest_point(map, at)
			var flat := Vector2(near.x, near.z).distance_to(Vector2(at.x, at.z))
			assert_true(flat > 0.6, "mobs path round %s, navmesh %.1f m away" % [prop_name, flat])
			i += 1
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
	## not meet a wall, roof or landmark.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	await tree.physics_frame  # and the ground answers no ray
	var walls := []
	for holder in ["City", "Props"]:
		for n in zone.get_node(holder).find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var triangles := mi.mesh.generate_triangle_mesh()
			if triangles != null:
				walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	assert_true(walls.size() > 40, "the city's meshes are there, got %d" % walls.size())
	var fights := []
	for pack in zone.get_node("Markers/Packs").get_children():
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		fights.append([pack.name, (pack as Node3D).global_position, Vector2.ONE * radius])
	var arena := zone.get_node("Markers/BossArena") as Node3D
	fights.append(["the arena", arena.global_position, (arena.get_meta("radii") as Vector2) * 0.9])
	for fight in fights:
		var at: Vector3 = fight[1]
		var radii: Vector2 = fight[2]
		var hidden := 0
		var total := 0
		for ring in range(4):
			for k in range(maxi(1, ring * 8)):
				var a := TAU * k / maxi(1, ring * 8)
				var from := at + Vector3(cos(a) * radii.x, 0.0, sin(a) * radii.y) * ring / 3.0
				from.y = _plan(zone, from.x, -from.z).y + 0.2  # the throne stair climbs
				total += 1
				if _blocked(walls, from, from + TO_CAMERA * 60.0):
					hidden += 1
		assert_true(
			hidden <= total * MAX_FIGHT_HIDDEN,
			"buildings hide %.0f%% of %s" % [100.0 * hidden / total, fight[0]]
		)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	## Walking the route must never lose the hero for more than a step or two.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var walls := []
	for holder in ["City", "Props"]:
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


func test_the_throne_stair_carries_the_hero() -> void:
	## Real steps on a smooth slope: his feet follow the slope, so no tread may stand far
	## out of it, and no earth may come up through the stone.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var flight: Array = layout["rath"]["stair"]
	var foot := Vector2(flight[0][0], flight[0][1])
	var head := Vector2(flight[1][0], flight[1][1])
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var stair := zone.get_node("Props/LM_throne_lamps") as Node3D
	var stones := (stair.get_node("Mesh") as MeshInstance3D).mesh.generate_triangle_mesh()
	var into := stair.global_transform.affine_inverse()
	var side := (head - foot).normalized().orthogonal()
	for k in range(41):
		for across: float in [-1.8, 0.0, 1.8]:
			var p := foot.lerp(head, k / 40.0) + side * across
			var ground := _plan(zone, p.x, p.y)
			var hit := stones.intersect_segment(
				into * (ground + Vector3.UP * 3.0), into * (ground + Vector3.DOWN)
			)
			if hit.is_empty():
				continue  # a joint between two stones
			var over: float = (stair.global_transform * (hit["position"] as Vector3)).y - ground.y
			assert_true(
				over > -0.02 and over < 0.2, "tread %.2f m over the ground at %s" % [over, p]
			)
	zone.free()


func test_courtiers_cast_a_plain_shadow() -> void:
	## Drawn again by every light, a hall of finely cut people cost more than the walls.
	var zone := _load_zone()
	var courts := 0
	for n in zone.get_node("Props").find_children("Court", "MeshInstance3D", true, false):
		var people := n as MeshInstance3D
		var plain := n.get_parent().get_node("CourtShade") as MeshInstance3D
		courts += 1
		assert_eq(people.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq(plain.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		var cost := plain.mesh.get_faces().size() / float(people.mesh.get_faces().size())
		assert_true(cost < 0.2, "%s: its shadow costs %.2f of it" % [n.get_parent().name, cost])
	assert_true(courts >= 15, "the court is there, %d groups" % courts)
	zone.free()


func test_every_lamp_has_a_source_and_its_colour() -> void:
	## M, 2026-12-21: light comes from a source the player can see. Fire burns
	## warm; star-glass and the lamps' cold sparks burn blue; nothing burns green.
	var zone := _load_zone()
	var warm := 0
	var cold := 0
	var shadows := 0
	for n in zone.get_node("Lights").get_children():
		var lamp := n as OmniLight3D
		if lamp == null:
			continue
		assert_true(String(lamp.get_meta("why", "")) != "", "%s names its source" % lamp.name)
		if lamp.shadow_enabled:
			shadows += 1
		var c := lamp.light_color
		assert_true(c.g < maxf(c.r, c.b), "%s is not green" % lamp.name)
		if c.r > c.b:
			warm += 1
			assert_true(c.r > c.g and c.g > c.b, "%s burns warm" % lamp.name)
		else:
			cold += 1
	assert_true(warm >= 12, "fires in the rath, got %d" % warm)
	assert_true(cold >= 15, "cold lamps and star-glass, got %d" % cold)
	assert_true(shadows <= 8, "at most 8 lamps cast shadows, got %d" % shadows)
	zone.free()


func test_landmarks_on_the_floor_block_the_hero() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	for lm in layout["landmarks"]:
		if lm.has("block"):
			var node := zone.get_node_or_null("Props/LM_%s" % lm["id"])
			assert_true(node is StaticBody3D, "%s should have a collider" % lm["id"])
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
