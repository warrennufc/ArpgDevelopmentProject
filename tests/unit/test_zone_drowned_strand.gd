extends "res://tests/test_case.gd"
## Smoke test for the Drowned Strand zone (Act 1, the start of the game): it loads
## on its own, carries the shared zone markers (docs/world/levels/README.md),
## every marker the hero or a pack needs sits on ground the hero can stand on and
## path across, the channel crossings carry the hero, the shoreline stops the
## hero and the mobs at the surf, and the zone is one way through (README "One way
## through": no pack off the route, no long empty stretch, enough mobs).

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const LAYOUT := "res://data/world/levels/act1/drowned_strand.json"
const LOAD_REPORT := "res://docs/world/levels/act1/drowned_strand/draw_load.json"
const MOB_REPORT := "res://docs/world/levels/act1/drowned_strand/mob_contrast.json"
const HERO_REPORT := "res://docs/world/levels/act1/drowned_strand/hero_contrast.json"
## The way through, looked at every 10 m.
const WAY_SPOTS := 44
## Merged and instanced rock tall enough to stand in front of something.
const ROCK: Array[String] = ["BasaltRock", "BasaltDrums"]
## The linear-route limits of tools/world/levels/zone_plan.py, on the navmesh.
const MAX_DETOUR := 15.0
const MAX_PACK_GAP := 45.0
const MAX_OPENING := 60.0
const MOBS_PER_100M := Vector2(18.0, 40.0)
## Most of a pack's ground a wall, ruin or wreck may hide from the game camera.
const MAX_FIGHT_HIDDEN := 0.15
## Longest stretch of the way through on which something may hide the hero.
const MAX_HERO_HIDDEN := 4.0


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


func _ready_nav(zone: Node3D, at: Vector3) -> RID:
	## This zone's region joins the map a few iterations after it enters the tree;
	## until then the map may still hold the last test's.
	var map := zone.get_world_3d().navigation_map
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point_owner(map, at) == region:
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
		if pack.get_meta("tier", "") == "ambusher":
			# A seal waits in its channel: measure from the bank or deck beside it.
			var bank := NavigationServer3D.map_get_closest_point(map, at)
			assert_true(bank.distance_to(at) < 5.0, "%s can reach the route" % pack.name)
			at = bank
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


func test_basalt_columns_fit_together_and_differ() -> void:
	## basalt_field.gd: neighbours never overlap, and no two outlines are alike.
	var field: Object = load("res://tools/world/levels/basalt_field.gd").new(0.92)
	var standing: Array = field.columns(Vector2(0, 0), Vector2(8, 8))
	assert_true(standing.size() > 60, "the ground is covered, got %d" % standing.size())
	var sides := {}
	var covered := 0.0
	var placed: Array[PackedVector2Array] = []
	for column: Array in standing:
		var p: Vector2 = column[0]
		var ring: PackedVector2Array = field.outline(column[1])
		sides[ring.size()] = true
		var area := 0.0
		for k in range(ring.size()):
			area += ring[k].cross(ring[(k + 1) % ring.size()]) * 0.5
			ring[k] += Vector2(p.x, -p.y)
		covered += absf(area)
		for other in placed:
			assert_true(Geometry2D.intersect_polygons(ring, other).is_empty(), "overlap at %s" % p)
		placed.append(ring)
	assert_true(sides.size() >= 3, "columns have different numbers of sides: %s" % [sides.keys()])
	assert_true(covered > 0.85 * 64.0 and covered < 1.15 * 64.0, "%.1f of 64 m2" % covered)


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


func test_nothing_hides_a_fight() -> void:
	## Rays from each pack's ground toward the camera, against the
	## props and the instanced rock.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var sight := RockSight.new(zone, "Foliage", ROCK)
	assert_true(sight.walls.size() > 20, "the solid meshes are there, got %d" % sight.walls.size())
	for pack in zone.get_node("Markers/Packs").get_children():
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		var hidden := sight.hidden_share((pack as Node3D).global_position, Vector2(radius, radius))
		assert_true(
			hidden <= MAX_FIGHT_HIDDEN, "%.0f%% of %s is hidden" % [hidden * 100, pack.name]
		)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var path := NavigationServer3D.map_get_path(map, spawn, exit, true)
	assert_true(path.size() > 2, "there is a way through to look along")
	var lost := RockSight.new(zone, "Foliage", ROCK).longest_loss(path)
	assert_true(lost[0] <= MAX_HERO_HIDDEN, "hero hidden for %.1f m at %s" % lost)
	zone.free()


func test_the_zone_stays_inside_its_draw_load() -> void:
	## Measured with tools/world/levels/zone_load.gd; re-run it after a rebuild.
	for problem in ZoneLoadReport.problems(LOAD_REPORT, LAYOUT):
		assert_true(false, problem)
	# And with the hero and 40 mobs moving, when every lamp draws its shadows again (#362).
	for problem in ZoneLoadReport.fight_problems(LOAD_REPORT):
		assert_true(false, problem)
	assert_true(FileAccess.file_exists(LOAD_REPORT), "the draw load was measured")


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


func test_the_hero_walks_the_whole_way() -> void:
	## Click to move follows the navmesh; a deck's edge or a prop it does not know
	## about would leave him walking on the spot (#262). Both ways, as he may turn back.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	assert_eq(ZoneRoute.where_he_sticks(zone, map, spawn, exit), "", "he sticks on the way")
	assert_eq(ZoneRoute.where_he_sticks(zone, map, exit, spawn), "", "he sticks going back")
	var pockets := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(pockets.is_empty(), "no path leads to the ground at %s" % [pockets])
	zone.free()


func test_no_water_lets_the_hero_in() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	for i in range(2):
		await tree.physics_frame
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var holes := ZoneRoute.holes_in_the_rims(zone, map, layout)
	assert_true(holes.is_empty(), "he can walk into the water at %s" % [holes])
	zone.free()


func test_nothing_traps_the_hero_underfoot() -> void:
	## The navmesh used to run on inside the piers and wall of Ballywrack's gate, as it
	## did in Kilfarrow, where a dodge put the hero behind the houses for good (#273).
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map := zone.get_world_3d().navigation_map
	for fault in await ZoneRoute.faults_underfoot(zone, map, _layout()):
		assert_true(false, fault)
	var pockets := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(pockets.is_empty(), "no path leads to the ground at %s" % [pockets])
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(
		inside.is_empty(), "%d spots inside solids: %s" % [inside.size(), inside.slice(0, 3)]
	)
	zone.free()


func test_the_shore_dressing_is_there_and_the_chest_is_solid() -> void:
	var zone := _load_zone()
	var chest := zone.get_node("Props").find_children("P*_sea_chest", "", true, false)
	assert_eq(chest.size(), 1, "one burst sea chest")
	if chest.size() == 1:
		var bodies := chest[0].find_children("*", "CollisionShape3D", true, false)
		assert_true(bodies.size() == 1, "the hero walks round the chest")
	var bones := zone.get_node_or_null("Props/LM_whale_bones") as Node3D
	assert_not_null(bones, "the whale's bones")
	if bones != null:
		var tall := 0.0
		for n in bones.find_children("*", "MeshInstance3D", true, false):
			tall = maxf(tall, (n as MeshInstance3D).get_aabb().size.y)
		assert_true(tall > 0.5 and tall < 3.0, "the bones hide nobody, %.1f m" % tall)
	zone.free()


func test_the_machair_is_grass_and_its_way_is_bare() -> void:
	## The turf is grown, not painted: a lawn on the grazed floor and tufts along its torn
	## edge. The worn way through it stays bare, for the hero is read against that sand.
	var zone := _load_zone()
	var counts := {"Lawn": 0, "SodLip": 0}
	var on_the_way := 0
	var chain: Array = _layout()["strand"]["worn"][3]
	for n in zone.get_node("Foliage").get_children():
		var kind := String(n.name).get_slice("_", 0)
		if kind == "LawnPale":
			kind = "Lawn"
		if not counts.has(kind):
			continue
		# Headless, instance transforms read as identity; the raw buffer does not.
		var mm := (n as MultiMeshInstance3D).multimesh
		var stands := MultiMeshPlaces.places(mm)
		assert_eq(stands.size(), mm.instance_count, "%s has its places" % n.name)
		counts[kind] += mm.instance_count
		for foot in stands:
			var at := Vector2(foot.x, -foot.z)
			for k in range(chain.size() - 1):
				var a := Vector2(chain[k][0], chain[k][1])
				var c := Vector2(chain[k + 1][0], chain[k + 1][1])
				if Geometry2D.get_closest_point_to_segment(at, a, c).distance_to(at) < 0.6:
					on_the_way += 1
					break
	assert_true(counts["Lawn"] > 6000, "the floor is grown over, %d tufts" % counts["Lawn"])
	assert_true(counts["SodLip"] > 500, "the edge is tufted, %d tufts" % counts["SodLip"])
	assert_true(on_the_way < 40, "the middle of the way is bare, %d tufts" % on_the_way)
	zone.free()
