extends "res://tests/test_case.gd"
## Smoke test for the Wrack Mother's lair (Act 1's boss zone): it loads on its own,
## carries the shared zone markers (docs/world/levels/README.md) and the boss arena
## marker, the hero can walk from the stair to the way out, the zone is one way
## through, nothing hides a fight or the hero, and every lamp names a source.

const ZONE := "res://scenes/zones/act1/wrack_mothers_lair.tscn"
const LAYOUT := "res://data/world/levels/act1/wrack_mothers_lair.json"
const LOAD_REPORT := "res://docs/world/levels/act1/wrack_mothers_lair/draw_load.json"
const MOB_REPORT := "res://docs/world/levels/act1/wrack_mothers_lair/mob_contrast.json"
const HERO_REPORT := "res://docs/world/levels/act1/wrack_mothers_lair/hero_contrast.json"
## Instanced rock tall enough to stand in front of something.
const ROCK: Array[String] = ["BasaltRock", "Boulders0", "Boulders1", "Boulders2"]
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


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


func _marker(zone: Node3D, path: String) -> Vector3:
	return (zone.get_node("Markers/" + path) as Node3D).global_position


func _ready_nav(zone: Node3D) -> RID:
	## This zone's region joins the map a few iterations after it enters the tree;
	## until then the map may still hold the last test's.
	var map := zone.get_world_3d().navigation_map
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == region:
				break
	var on_mesh := NavigationServer3D.map_get_closest_point(map, spawn)
	assert_true(on_mesh.distance_to(spawn) < 1.0, "spawn is on the navmesh, got %s" % on_mesh)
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


func test_zone_is_one_way_through() -> void:
	## M, 2026-12-21: linear zones, no backtracking, enough mobs.
	var zone := _load_zone()
	var spawn := _marker(zone, "PlayerSpawn")
	var exit := _marker(zone, "Exit")
	var map: RID = await _ready_nav(zone)
	assert_true(
		ZoneRoute.walk(map, spawn, _marker(zone, "Waypoint")) > 0.0, "the waypoint is reachable"
	)
	var route := ZoneRoute.walk(map, spawn, exit)
	assert_true(route > 0.0, "the exit is reachable")
	var along: Array[float] = []
	var mobs := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		if pack.get_meta("tier", "") == "ambusher":
			var bank := NavigationServer3D.map_get_closest_point(map, at)
			assert_true(bank.distance_to(at) < 6.0, "%s can reach the route" % pack.name)
			at = bank
		var there := ZoneRoute.walk(map, spawn, at)
		var onward := ZoneRoute.walk(map, at, exit)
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
	var spur := ZoneRoute.deepest_dead_end(zone, map, spawn, exit)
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


func test_nothing_hides_a_fight() -> void:
	## Rays from each pack's ground, and all over the boss arena, toward the camera, against the
	## props and the instanced rock.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var sight := RockSight.new(zone, "Foliage", ROCK)
	assert_true(sight.walls.size() > 40, "the solid meshes are there, got %d" % sight.walls.size())
	for pack in zone.get_node("Markers/Packs").get_children():
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		var hidden := sight.hidden_share((pack as Node3D).global_position, Vector2(radius, radius))
		assert_true(
			hidden <= MAX_FIGHT_HIDDEN, "%.0f%% of %s is hidden" % [hidden * 100, pack.name]
		)
	var arena := zone.get_node("Markers/BossArena") as Node3D
	var over := sight.hidden_share(arena.global_position, arena.get_meta("radii") * 0.9)
	assert_true(over <= MAX_FIGHT_HIDDEN, "%.0f%% of the arena is hidden" % [over * 100])
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone)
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
	# Between the packs too: every ten metres of the 316 m way.
	for problem in MobContrastReport.way_problems(HERO_REPORT, 32):
		assert_true(false, "hero at " + problem)
	assert_true(FileAccess.file_exists(HERO_REPORT), "the hero was measured")
	zone.free()


func test_the_hero_walks_the_whole_way() -> void:
	## Click to move follows the navmesh; a deck's edge or a prop it does not know
	## about would leave him walking on the spot (#262). Both ways, as he may turn back.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone)
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	assert_eq(ZoneRoute.where_he_sticks(zone, map, spawn, exit), "", "he sticks on the way")
	assert_eq(ZoneRoute.where_he_sticks(zone, map, exit, spawn), "", "he sticks going back")
	var pockets := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(pockets.is_empty(), "no path leads to the ground at %s" % [pockets])
	zone.free()


func test_the_hero_gets_onto_the_plank_from_any_side() -> void:
	# One straight way over is not enough: he caught on the deck's raised side and on the end
	# of its rail only when he came at them on a slant.
	var zone := _load_zone()
	for i in range(30):
		await zone.get_tree().physics_frame
	var map := zone.get_world_3d().navigation_map
	var snags := []
	for i in range(8):
		var west := Vector3(121.0 + 1.1 * i, 1.5, -94.0 - 0.5 * i)
		var east := Vector3(150.0 + 0.5 * i, 1.5, -112.0 - 0.3 * i)
		west = NavigationServer3D.map_get_closest_point(map, west)
		east = NavigationServer3D.map_get_closest_point(map, east)
		for way: Array in [[west, east], [east, west]]:
			var stuck := ZoneRoute.where_he_sticks(zone, map, way[0], way[1])
			if stuck != "":
				snags.append(stuck)
	assert_true(snags.is_empty(), "he snags crossing the plank: %s" % [snags])
	zone.free()


func test_no_water_lets_the_hero_in() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	for i in range(2):
		await tree.physics_frame
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var holes := ZoneRoute.holes_in_the_rims(zone, map, layout)
	assert_true(holes.is_empty(), "he can walk into the water at %s" % [holes])
	zone.free()


func test_nothing_traps_the_hero_underfoot() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map := zone.get_world_3d().navigation_map
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for fault in await ZoneRoute.faults_underfoot(zone, map, layout):
		assert_true(false, fault)
	var pockets := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(pockets.is_empty(), "no path leads to the ground at %s" % [pockets])
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(
		inside.is_empty(), "%d spots inside solids: %s" % [inside.size(), inside.slice(0, 3)]
	)
	zone.free()


func test_no_leap_lands_him_in_a_pocket() -> void:
	## A Leap over the currach could drop him behind it, where random keys took up to 23
	## seconds to find the way out.
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var pockets := ZoneRoute.tight_pockets(zone, _layout())
	assert_true(pockets.is_empty(), "he can be shut in: %s" % [pockets])
	zone.free()


func test_the_ships_and_the_landing_are_solid() -> void:
	## Steered by hand the hero ignores the navmesh, so what he walks round must stop him.
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var space := zone.get_world_3d().direct_space_state
	for q: Array in [
		["LM_broken_ship", 112.1, 96.1],
		["LM_broken_ship", 125.3, 87.2],
		["LM_broken_ship", 120.0, 100.7],
		["oars", 111.4, 88.1],
		["LM_wreckers_derrick", 61.4, 62.5],
		["shelter", 74.8, 61.0],
		["sledge", 75.4, 51.4],
		["saw_horse", 65.6, 60.0],
		["Hull_muster_b", 153.6, 117.8],
		["LM_moulted_hull", 181.9, 198.4],
		["egg_cases", 185.1, 195.0],
	]:
		var from := Vector3(q[1], 12.0, -q[2])
		var ask := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 20.0)
		var hit := space.intersect_ray(ask)
		var name := "nothing"
		if hit:
			var body := hit["collider"] as Node
			name = String((body.get_parent() if body.name == &"Body" else body).name)
		assert_true(name.ends_with(q[0]), "%s should be solid, got %s" % [q[0], name])
	zone.free()


func test_the_queens_ship_is_built_of_boards() -> void:
	## Her planks say which way their grain runs, which only the sawn timber of
	## strand_timber.gd does, and she stays light enough for one prop.
	var zone := _load_zone()
	var mesh := (zone.get_node("Props/LM_broken_ship/Mesh") as MeshInstance3D).mesh
	var arrays := mesh.surface_get_arrays(0)
	var along: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var grained := 0
	for uv in along:
		grained += 1 if uv.length_squared() > 0.004 else 0
	assert_true(grained > along.size() * 0.4, "%d of %d have grain" % [grained, along.size()])
	var triangles := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_true(triangles < 60000, "she takes %d triangles" % triangles)
	zone.free()
