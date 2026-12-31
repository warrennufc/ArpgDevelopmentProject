extends "res://tests/test_case.gd"
## Smoke test for Slieve Morne (Act 2, zone 1): it loads on its own, carries the
## shared zone markers (docs/world/levels/README.md), every marker the hero or a
## pack needs sits on open ground, the navmesh joins the spawn to the waypoint
## and the exit, the zone is one way through (README "One way through": no pack
## off the route, no long empty stretch, enough mobs), the toll gate is a real
## chokepoint, the peat hags and standing trees block, and the purple moor-grass
## beds are tagged as slow ground.

const ZONE := "res://scenes/zones/act2/slieve_morne.tscn"
const LAYOUT := "res://data/world/levels/act2/slieve_morne.json"
## The linear-route limits of tools/world/levels/zone_plan.py, on the navmesh.
const MAX_DETOUR := 15.0
const MAX_PACK_GAP := 45.0
const MAX_OPENING := 60.0
const MOBS_PER_100M := Vector2(18.0, 40.0)
## Most of a pack's ground that props may hide from the game camera.
const MAX_FIGHT_HIDDEN := 0.15
## Longest stretch of the way through on which something may hide the hero.
const MAX_HERO_HIDDEN := 4.0
## Triangles and draw calls per view, measured by tools/world/levels/zone_load.gd.
const LOAD_REPORT := "res://docs/world/levels/act2/slieve_morne/draw_load.json"
const MOB_REPORT := "res://docs/world/levels/act2/slieve_morne/mob_contrast.json"
const HERO_REPORT := "res://docs/world/levels/act2/slieve_morne/hero_contrast.json"
## Looks at the hero along the way through, one every 10 m.
const WAY_SPOTS := 53


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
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
	# At the gate (plan 160, 264) the walls stand within 2.5 m on each side.
	var h := _ground_y(zone, 160.0, 264.0) + 1.0
	for dir in [1.0, -1.0]:
		var hit := _ray(zone, Vector3(160.0, h, -264.0), Vector3(160.0 + dir * 12.0, h, -264.0))
		assert_true(not hit.is_empty(), "a wall should close the gap on side %s" % dir)
		if not hit.is_empty():
			assert_true(
				absf(hit["position"].x - 160.0) < 2.5,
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


func test_standing_trees_have_a_trunk_to_walk_round() -> void:
	var layout := _layout()
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var trees: Array = layout["standing_trees"]
	# M, 2026-12-21: Act 2 is the dense act, with more trees.
	assert_true(trees.size() >= 24, "trees stand along the route, got %d" % trees.size())
	for t in trees:
		var h := _ground_y(zone, t[0] + 1.0, t[1]) + 1.0
		var hit := _ray(zone, Vector3(t[0] - 1.0, h, -t[1]), Vector3(t[0] + 1.0, h, -t[1]))
		assert_true(not hit.is_empty(), "trunk at %s, %s should block" % [t[0], t[1]])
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


func test_navmesh_joins_spawn_to_waypoint_and_exit() -> void:
	var zone := _load_zone()
	var region := zone.get_node("NavigationRegion3D") as NavigationRegion3D
	assert_not_null(region.navigation_mesh, "zone has a baked navmesh")
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var on_mesh := NavigationServer3D.map_get_closest_point(map, spawn)
	assert_true(on_mesh.distance_to(spawn) < 1.0, "spawn on the navmesh, got %s" % on_mesh)
	for target_name in ["Markers/Waypoint", "Markers/Exit"]:
		var target: Vector3 = zone.get_node(target_name).global_position
		assert_true(
			ZoneRoute.walk(map, spawn, target) > 0.0, "a path should reach %s" % target_name
		)
	zone.free()


func test_zone_is_one_way_through() -> void:
	## M, 2026-12-21: linear zones, no backtracking, enough mobs. A side branch
	## put back into the layout, or an empty stretch, fails here (and so in CI).
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var route := ZoneRoute.walk(map, spawn, exit)
	assert_true(route > 0.0, "the exit is reachable")
	var along: Array[float] = []
	var mobs := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		var there := ZoneRoute.walk(map, spawn, at)
		var onward := ZoneRoute.walk(map, at, exit)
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
	var spur := ZoneRoute.deepest_dead_end(zone, map, spawn, exit)
	assert_true(
		spur[0] > 0.0 and spur[0] <= MAX_DETOUR, "dead end %.0f m deep at %s" % [spur[0], spur[1]]
	)
	zone.free()


func test_no_prop_hides_a_fight() -> void:
	## Rays from each pack's ground toward the camera (QA on PR 166: a wall hid
	## two thirds of the bats in the souterrain).
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var sight := ZoneSight.new(zone)
	assert_true(sight.walls.size() > 20, "the props' meshes are there")
	for pack in zone.get_node("Markers/Packs").get_children():
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		var share := sight.hidden_share((pack as Node3D).global_position, Vector2(radius, radius))
		assert_true(
			share <= MAX_FIGHT_HIDDEN, "props hide %.0f%% of %s" % [100.0 * share, pack.name]
		)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var path := NavigationServer3D.map_get_path(map, spawn, exit, true)
	assert_true(path.size() > 2, "there is a way through to look along")
	var loss := ZoneSight.new(zone).longest_loss(path)
	assert_true(loss[0] <= MAX_HERO_HIDDEN, "the hero is lost from view for %.1f m at %s" % loss)
	zone.free()


func test_the_zone_is_light_enough_to_draw() -> void:
	# Re-run zone_load.gd after every rebuild.
	var wrong := ZoneLoadReport.problems(LOAD_REPORT, LAYOUT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_mobs_and_the_hero_stand_out() -> void:
	## Measured with tools/world/levels/mob_contrast.gd (once more with --hero);
	## re-run both after a rebuild.
	var zone := _load_zone()
	for problem in MobContrastReport.problems(MOB_REPORT, zone):
		assert_true(false, problem)
	for problem in MobContrastReport.hero_problems(HERO_REPORT, zone):
		assert_true(false, "hero at " + problem)
	for problem in MobContrastReport.way_problems(HERO_REPORT, WAY_SPOTS):
		assert_true(false, "hero at " + problem)
	assert_true(FileAccess.file_exists(HERO_REPORT), "the hero was measured")
	zone.free()


func test_the_worn_ground_lies_where_the_hero_walks() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	var way := ZoneWay.path(zone, map)
	assert_true(way.size() > 2, "there is a way through")
	var strays := ZoneWay.strays(way, _layout()["walked"])
	assert_true(strays.is_empty(), "\n".join(strays.slice(0, 5)))
	var closed := ZoneRoute.closed_in_ground(
		zone, map, zone.get_node("Markers/PlayerSpawn").global_position
	)
	assert_true(closed.is_empty(), "no path reaches the ground at %s" % [closed])
	zone.free()


func test_the_hero_can_walk_it_all_and_never_off_it() -> void:
	## The rims of the bog pool stood at sea level, metres under his feet.
	var zone := _load_zone()
	var map := zone.get_world_3d().navigation_map
	var layout: Dictionary = _layout()
	var faults := await ZoneRoute.faults_underfoot(zone, map, layout)
	assert_true(faults.is_empty(), "\n".join(faults))
	zone.free()


func test_no_ground_runs_on_inside_a_solid() -> void:
	## The navmesh went on inside the waypoint's pillar and under the booley hut's wall.
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(inside.is_empty(), "he can stand at " + "\n".join(inside.slice(0, 6)))
	zone.free()


func _where_each_stands(many: MultiMesh) -> PackedVector3Array:
	## Read from the buffer: headless, get_instance_transform() answers with zeros.
	var out := PackedVector3Array()
	var each := many.buffer.size() / maxi(many.instance_count, 1)
	for i in range(many.instance_count):
		var k := i * each
		out.append(Vector3(many.buffer[k + 3], many.buffer[k + 7], many.buffer[k + 11]))
	return out


func _stands(zone: Node3D, pattern: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in zone.find_children(pattern, "MultiMeshInstance3D", true, false):
		var frame := (n as Node3D).global_transform
		for at in _where_each_stands((n as MultiMeshInstance3D).multimesh):
			out.append(frame * at)
	return out


func test_no_tree_covers_a_pack() -> void:
	## Game Director on PR 284: keep the birches off the line to any pack. A tall tree
	## between a pack and the camera (which looks from the south-east) draws its crown
	## over the fight.
	var zone := _load_zone()
	await tree.physics_frame
	var trees := _stands(zone, "Birch*Crown*")
	assert_true(trees.size() >= 60, "the birches were found, got %d" % trees.size())
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		var reach: float = pack.get_meta("radius", 0.0) + 0.6  # to the outermost fighter's side
		for foot in trees:
			var off := at - foot
			var across := (off.x - off.z) * 0.7071
			var away := (-off.x - off.z) * 0.7071 + (at.y - foot.y) * 1.4142
			# The crown hangs from a third of the way up; the camera looks down at 35 degrees.
			var covered := away > 3.0 * 1.4142 - reach and away < 8.0 * 1.4142 + reach
			assert_true(
				not covered or absf(across) > reach,
				"the birch at (%.0f, %.0f) covers %s" % [foot.x, -foot.z, pack.name]
			)
	zone.free()


func test_the_crags_stand_off_the_walk() -> void:
	## Tors have no colliders of their own, so none may stand where the hero can go.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var crags := MultiMeshPlaces.in_world(zone, "Crags*")
	assert_true(crags.size() >= 40, "the steep faces carry crags, got %d" % crags.size())
	for at in crags:
		assert_true(at.length() > 10.0, "a crag's place was read, got %s" % at)
		var floor_at := NavigationServer3D.map_get_closest_point(map, at)
		var off := Vector2(at.x - floor_at.x, at.z - floor_at.z).length()
		assert_true(off > 1.5, "a crag at %s stands %.1f m off the walk" % [at, off])
	zone.free()


func test_a_fight_is_light_enough_to_draw() -> void:
	## The hero and a crowd make every lamp near them draw its shadows again (#362).
	var wrong := ZoneLoadReport.fight_problems(LOAD_REPORT)
	assert_true(wrong.is_empty(), "\n".join(wrong))
