extends "res://tests/test_case.gd"
## Smoke test for the Wrack Mother's lair (Act 1's boss zone): it loads on its own,
## carries the shared zone markers (docs/world/levels/README.md) and the boss arena
## marker, the hero can walk from the stair to the way out, the zone is one way
## through, nothing hides a fight or the hero, and every lamp names a source.

const ZONE := "res://scenes/zones/act1/wrack_mothers_lair.tscn"
const LAYOUT := "res://data/world/levels/act1/wrack_mothers_lair.json"
const BOSS := "p18_wrack_mother"
## The linear-route limits of tools/world/levels/zone_plan.py, on the navmesh.
const MAX_DETOUR := 15.0
const MAX_PACK_GAP := 45.0
const MAX_OPENING := 60.0
const MOBS_PER_100M := Vector2(18.0, 40.0)
## Most of a pack's ground that props may hide from the game camera.
const MAX_FIGHT_HIDDEN := 0.15
## Longest stretch of the way through on which something may hide the hero.
const MAX_HERO_HIDDEN := 4.0
## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)


func _load_zone() -> Node3D:
	var scene: PackedScene = load(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


func _marker(zone: Node3D, path: String) -> Vector3:
	return (zone.get_node("Markers/" + path) as Node3D).global_position


func _ready_nav(zone: Node3D) -> RID:
	# The region joins the map a few iterations after it enters the tree.
	var spawn := _marker(zone, "PlayerSpawn")
	var map := zone.get_world_3d().navigation_map
	var on_mesh := Vector3.ZERO
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			on_mesh = NavigationServer3D.map_get_closest_point(map, spawn)
			if on_mesh != Vector3.ZERO:
				break
	assert_true(on_mesh.distance_to(spawn) < 1.0, "spawn is on the navmesh, got %s" % on_mesh)
	return map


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
		"Markers/BossArena",
		"Props/LM_broken_ship",
		"Props/LM_muster_mast",
		"Props/LM_dead_lighthouse",
		"Props/Crossing_wreckers_plank",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act1_wrack_mothers_lair")
	assert_eq(zone.get_meta("act", 0), 1)
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act2_"), "the act's last zone leads to act 2, got %s" % next)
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
	var layout := _layout()
	var zone := _load_zone()
	var packs := zone.get_node("Markers/Packs")
	assert_eq(packs.get_child_count(), (layout["packs"] as Array).size(), "one marker per pack")
	for p in layout["packs"]:
		var marker := packs.get_node_or_null(String(p["id"]))
		assert_not_null(marker, "pack marker %s" % p["id"])
		if marker:
			assert_true(marker.is_in_group("pack_spawn"), "%s in pack_spawn group" % p["id"])
			assert_eq(marker.get_meta("roster", ""), p["roster"])
	zone.free()


func test_markers_stand_on_walkable_ground() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var markers: Array[Node] = []
	for path in ["Entrance", "PlayerSpawn", "Waypoint", "Exit", "BossArena"]:
		markers.append(zone.get_node("Markers/" + path))
	for m in zone.get_node("Markers/Packs").get_children():
		if m.get_meta("tier", "") != "ambusher":  # a seal waits in the water
			markers.append(m)
	var space := zone.get_world_3d().direct_space_state
	for m in markers:
		var p: Vector3 = (m as Node3D).global_position
		var ray := PhysicsRayQueryParameters3D.create(
			p + Vector3.UP * 30.0, p + Vector3.DOWN * 5.0, 1
		)
		var hit := space.intersect_ray(ray)
		assert_true(not hit.is_empty(), "%s should have ground under it" % m.name)
		if not hit.is_empty():
			assert_almost_eq(hit["position"].y, p.y, 0.6, "%s sits on the ground" % m.name)
	zone.free()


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
	## M, 2026-12-21: linear zones, no backtracking, enough mobs.
	var zone := _load_zone()
	var spawn := _marker(zone, "PlayerSpawn")
	var exit := _marker(zone, "Exit")
	var map: RID = await _ready_nav(zone)
	assert_true(_walk(map, spawn, _marker(zone, "Waypoint")) > 0.0, "the waypoint is reachable")
	var route := _walk(map, spawn, exit)
	assert_true(route > 0.0, "the exit is reachable")
	var along: Array[float] = []
	var mobs := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		if pack.get_meta("tier", "") == "ambusher":
			var bank := NavigationServer3D.map_get_closest_point(map, at)
			assert_true(bank.distance_to(at) < 6.0, "%s can reach the route" % pack.name)
			at = bank
		var there := _walk(map, spawn, at)
		var onward := _walk(map, at, exit)
		assert_true(there > 0.0 and onward > 0.0, "%s is reachable" % pack.name)
		var detour := (there + onward - route) * 0.5
		assert_true(detour <= MAX_DETOUR, "%s is %.0f m off the route" % [pack.name, detour])
		if pack.get_meta("tier", "") in ["elite", "boss"]:
			assert_true(detour < 5.0, "%s holds the way on, not a side room" % pack.name)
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


func test_the_path_keeps_clear_of_solid_things() -> void:
	## Click-to-move must go round a cask or a hull, never into it.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var seen := 0
	for n in zone.get_node("Props").find_children("*", "StaticBody3D", true, false):
		if String(n.name).begins_with("Crossing"):
			continue
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		seen += 1
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, n.name])
	assert_true(seen > 30, "the lair's solid things are there, got %d" % seen)
	zone.free()


func _solids(zone: Node3D) -> Array:
	var walls := []
	for n in zone.get_node("Props").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var triangles := mi.mesh.generate_triangle_mesh()
		if triangles != null:
			walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles])
	assert_true(walls.size() > 40, "the props' meshes are there, got %d" % walls.size())
	return walls


func _blocked(walls: Array, from: Vector3) -> bool:
	var to := from + TO_CAMERA * 60.0
	for w in walls:
		var into: Transform3D = w[0]
		var a := into * from
		var b := into * to
		if (w[1] as AABB).intersects_segment(a, b) == null:
			continue
		if not (w[2] as TriangleMesh).intersect_segment(a, b).is_empty():
			return true
	return false


func test_no_prop_hides_a_fight() -> void:
	## Rays from each pack's ground, and all over the boss arena, toward the camera.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := _solids(zone)
	var fights := []
	for pack in zone.get_node("Markers/Packs").get_children():
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		fights.append([pack.name, (pack as Node3D).global_position, Vector2(radius, radius)])
	var arena := zone.get_node("Markers/BossArena")
	var radii: Vector2 = arena.get_meta("radii")
	fights.append(["the arena", (arena as Node3D).global_position, radii * 0.9])
	for f in fights:
		var hidden := 0
		var total := 0
		for ring in range(5):
			for k in range(maxi(1, ring * 8)):
				var a := TAU * k / maxi(1, ring * 8)
				var out: Vector2 = Vector2(cos(a), sin(a)) * (f[2] as Vector2) * ring / 4.0
				total += 1
				if _blocked(walls, (f[1] as Vector3) + Vector3(out.x, 0.2, out.y)):
					hidden += 1
		assert_true(
			hidden <= total * MAX_FIGHT_HIDDEN,
			"props hide %.0f%% of %s" % [100.0 * hidden / total, f[0]]
		)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var walls := _solids(zone)
	var path := NavigationServer3D.map_get_path(
		map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit"), true
	)
	var hidden := 0.0
	for i in range(path.size() - 1):
		var steps := maxi(1, int(path[i].distance_to(path[i + 1]) / 0.5))
		for k in range(steps):
			var at := path[i].lerp(path[i + 1], float(k) / steps)
			# Head height: the hero's upper body is what a player tracks.
			hidden = hidden + 0.5 if _blocked(walls, at + Vector3.UP * 1.5) else 0.0
			if hidden > MAX_HERO_HIDDEN:
				assert_true(false, "the hero is lost from view for %.1f m at %s" % [hidden, at])
				zone.free()
				return
	assert_true(path.size() > 2, "there is a way through to look along")
	zone.free()


func test_every_lamp_has_a_source() -> void:
	## M, 2026-12-21: light comes from a source the player can see. Green belongs
	## to the drowned fleet's corpse-lights and to nothing else.
	var zone := _load_zone()
	var shadows := 0
	var green := 0
	for n in zone.get_node("Lights").get_children():
		if not n is OmniLight3D and not n is SpotLight3D:
			continue
		var lamp := n as Light3D
		var why := String(lamp.get_meta("why", ""))
		assert_true(why != "", "%s names its source" % lamp.name)
		shadows += 1 if lamp.shadow_enabled else 0
		var c := lamp.light_color
		if c.g > c.r and c.g > c.b:
			green += 1
			assert_true(why.begins_with("corpse-light"), "%s burns green" % lamp.name)
	assert_eq(green, (_layout()["lair"]["witch_lights"] as Array).size(), "one lamp a corpse-light")
	assert_true(shadows <= 6, "at most 6 lamps cast shadows, got %d" % shadows)
	zone.free()
