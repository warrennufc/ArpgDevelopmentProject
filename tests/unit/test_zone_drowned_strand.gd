extends "res://tests/test_case.gd"
## Smoke test for the Drowned Strand zone (Act 1, the start of the game): it loads
## on its own, carries the shared zone markers (docs/world/levels/README.md),
## every marker the hero or a pack needs sits on ground the hero can stand on and
## path across, the channel crossings carry the hero, the shoreline stops the
## hero and the mobs at the surf, and the zone is one way through (README "One way
## through": no pack off the route, no long empty stretch, enough mobs).

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const LAYOUT := "res://data/world/levels/act1/drowned_strand.json"
## The linear-route limits of tools/world/levels/zone_plan.py, on the navmesh.
const MAX_DETOUR := 15.0
const MAX_PACK_GAP := 45.0
const MAX_OPENING := 60.0
const MOBS_PER_100M := Vector2(18.0, 40.0)
## Most of a pack's ground a wall, ruin or wreck may hide from the game camera.
const MAX_FIGHT_HIDDEN := 0.15
## Longest stretch of the way through on which something may hide the hero.
const MAX_HERO_HIDDEN := 4.0
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)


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


func test_navmesh_joins_spawn_to_waypoint_and_exit() -> void:
	var zone := _load_zone()
	var region := zone.get_node("NavigationRegion3D") as NavigationRegion3D
	assert_not_null(region.navigation_mesh, "zone has a baked navmesh")
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var on_mesh := NavigationServer3D.map_get_closest_point(map, spawn)
	assert_true(
		on_mesh.distance_to(spawn) < 1.0, "spawn should be on the navmesh, got %s" % on_mesh
	)
	for target_name in ["Markers/Waypoint", "Markers/Exit"]:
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


func _walk(map: RID, from: Vector3, to: Vector3) -> float:
	## Walking distance over the navmesh, or -1 if the path does not reach `to`.
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 2:
		return -1.0
	var end := path[path.size() - 1]
	if Vector2(end.x, end.z).distance_to(Vector2(to.x, to.z)) > 2.0:
		return -1.0
	var length := 0.0
	for i in range(path.size() - 1):
		length += path[i].distance_to(path[i + 1])
	return length


func _deepest_dead_end(zone: Node3D, map: RID, from: Vector3, to: Vector3) -> Array:
	## Every scrap of walkable ground, packs or not: [metres off the route, where].
	var route := _walk(map, from, to)
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var worst := [0.0, Vector3.ZERO]
	for i in range(nav.get_polygon_count()):
		var centre := Vector3.ZERO
		var poly := nav.get_polygon(i)
		for v in poly:
			centre += verts[v] / poly.size()
		var there := _walk(map, from, centre)
		var onward := _walk(map, centre, to)
		if there < 0.0 or onward < 0.0:
			continue
		var detour := (there + onward - route) * 0.5
		if detour > worst[0]:
			worst = [detour, centre]
	return worst


func test_zone_is_one_way_through() -> void:
	## M, 2026-12-21: linear zones, no backtracking, enough mobs. A side branch
	## put back into the layout, or an empty stretch, fails here (and so in CI).
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var route := _walk(map, spawn, exit)
	assert_true(route > 0.0, "the exit is reachable")
	var along: Array[float] = []
	var mobs := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		if pack.get_meta("tier", "") == "ambusher":
			# A seal waits in its channel: measure from the bank or deck beside it.
			var bank := NavigationServer3D.map_get_closest_point(map, at)
			assert_true(bank.distance_to(at) < 5.0, "%s can reach the route" % pack.name)
			at = bank
		var there := _walk(map, spawn, at)
		var onward := _walk(map, at, exit)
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
	var spur := _deepest_dead_end(zone, map, spawn, exit)
	assert_true(
		spur[0] > 0.0 and spur[0] <= MAX_DETOUR, "dead end %.0f m deep at %s" % [spur[0], spur[1]]
	)
	zone.free()


func test_elites_hold_the_way_on() -> void:
	## Both elites stand on the only way forward, so neither can be skipped by a
	## shortcut: the route to the exit comes within a screen's half of each.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var path := NavigationServer3D.map_get_path(map, spawn, exit, true)
	var elites := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		if pack.get_meta("tier", "") != "elite":
			continue
		elites += 1
		var at: Vector3 = (pack as Node3D).global_position
		var near := INF
		for i in range(path.size() - 1):
			var p := Geometry3D.get_closest_point_to_segment(at, path[i], path[i + 1])
			near = minf(near, p.distance_to(at))
		assert_true(near < 8.0, "the route passes %.1f m from %s" % [near, pack.name])
	assert_eq(elites, 2, "the Barnacle Hulk and the Wrack Herald")
	zone.free()


func test_field_walls_split_the_machair_into_lanes() -> void:
	var layout := _layout()
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	for w in layout["field_walls"]:
		var mid := Vector3((w[0] + w[2]) * 0.5, 0.0, -(w[1] + w[3]) * 0.5)
		var hit := _ray(zone, mid + Vector3.UP * 30.0, mid + Vector3.DOWN * 5.0)
		assert_true(
			not hit.is_empty() and String(hit["collider"].name).begins_with("Field_wall"),
			"a wall stands at %s" % mid
		)
		var on_mesh := NavigationServer3D.map_get_closest_point(map, mid)
		var off := Vector2(on_mesh.x - mid.x, on_mesh.z - mid.z).length()
		assert_true(off > 0.4, "mobs path round the wall at %s, not through it" % mid)
	zone.free()


func test_the_path_keeps_clear_of_solid_props() -> void:
	## Click-to-move must go round a cask or a boulder, never into it.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	var seen := 0
	for n in zone.get_node("Props").find_children("P??_*", "StaticBody3D", true, false):
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		seen += 1
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, n.name])
	assert_true(seen > 20, "the strand's solid props are there, got %d" % seen)
	zone.free()


func _solids(zone: Node3D) -> Array:
	var walls := []
	for n in zone.get_node("Props").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var triangles := mi.mesh.generate_triangle_mesh()
		if triangles != null:
			walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	assert_true(walls.size() > 20, "the props' meshes are there, got %d" % walls.size())
	return walls


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var walls := _solids(zone)
	var path := NavigationServer3D.map_get_path(map, spawn, exit, true)
	assert_true(path.size() > 2, "there is a way through to look along")
	var hidden := 0.0
	var longest := 0.0
	var where := Vector3.ZERO
	for i in range(path.size() - 1):
		var steps := maxi(1, int(path[i].distance_to(path[i + 1]) / 0.5))
		for k in range(steps):
			# Head height: the hero's upper body is what a player tracks.
			var at := path[i].lerp(path[i + 1], float(k) / steps) + Vector3.UP * 1.5
			hidden = hidden + 0.5 if _blocked(walls, at, at + TO_CAMERA * 60.0) else 0.0
			if hidden > longest:
				longest = hidden
				where = at
	assert_true(longest <= MAX_HERO_HIDDEN, "hero hidden for %.1f m at %s" % [longest, where])
	zone.free()


func test_no_prop_hides_a_fight() -> void:
	## Rays from just above each pack's ground toward the game camera must
	## not meet a wall, a ruin or a wreck.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := _solids(zone)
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
			"props hide %.0f%% of %s" % [100.0 * hidden / total, pack.name]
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
