extends "res://tests/test_case.gd"
## Smoke test for Barrowdeep (Act 2, zone 2): it loads on its own, carries the
## shared zone markers (docs/world/levels/README.md), every marker the hero or a
## pack needs sits on open ground, the navmesh joins the spawn to the waypoint
## and the exit, the zone is one way through (README "One way through"), the four
## chokepoints are real, pillars and fallen roof block, and under the roof it is
## dark, cave-cold and lit only by things you can see.

const ZONE := "res://scenes/zones/act2/barrowdeep.tscn"
const LAYOUT := "res://data/world/levels/act2/barrowdeep.json"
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
const LOAD_REPORT := "res://docs/world/levels/act2/barrowdeep/draw_load.json"
const MOB_REPORT := "res://docs/world/levels/act2/barrowdeep/mob_contrast.json"
const HERO_REPORT := "res://docs/world/levels/act2/barrowdeep/hero_contrast.json"
## Looks at the hero along the way through, one every 10 m.
const WAY_SPOTS := 55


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
		"Props/LM_great_cairn",
		"Props/LM_barrow_mouth",
		"Props/LM_sparth_rack",
		"Props/LM_lower_gate",
		"Props/CaveWalls",
		"RoofShadow",
		"Props/WaypointStone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act2_barrowdeep")
	assert_eq(zone.get_meta("act", 0), 2)
	assert_eq(zone.get_node("Markers/Exit").get_meta("next_zone", ""), "act2_dunkeel")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var climate: Resource = zone.get_node("ClimateZone").get("profile")
	assert_not_null(climate, "zone has a climate profile")
	if climate:
		assert_eq(String(climate.get("id")), "frost", "the spur is frost climate")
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
	assert_eq(elites, 1, "the Dunkeel Warden")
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


func test_gates_and_squeeze_are_chokepoints() -> void:
	var layout := _layout()
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	# [x, y, plan direction across the way through, widest the gap may be].
	for q in [
		[107.0, 103.0, Vector2(1, 1), 3.6],
		[73.0, 142.0, Vector2(1, 0.25), 3.4],
		[148.5, 187.5, Vector2(-0.81, 0.58), 3.2],
		[139.0, 334.5, Vector2(0.93, 0.37), 4.0],
	]:
		var across: Vector2 = (q[2] as Vector2).normalized() * 6.0
		var h := _ground_y(zone, q[0], q[1]) + 1.0
		var at := Vector3(q[0], h, -q[1])
		var width := 0.0
		for side in [1.0, -1.0]:
			var to := at + Vector3(across.x, 0.0, -across.y) * float(side)
			var hit := _ray(zone, at, to)
			assert_true(not hit.is_empty(), "a wall should close %s, %s" % [q[0], q[1]])
			if not hit.is_empty():
				width += at.distance_to(hit["position"])
		assert_true(width > 1.8 and width <= q[3], "gap at %s is %.1f m" % [at, width])
	assert_eq((layout["chokepoints"] as Array).size(), 4)
	zone.free()


func test_pillars_and_fallen_roof_block() -> void:
	var layout := _layout()
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	for q in layout["pillars"] + layout["dripstone"] + layout["roof_fall"]:
		var r: float = float(q[2]) + 1.0
		var h := _ground_y(zone, q[0] + r, q[1]) + 0.6
		var hit := _ray(zone, Vector3(q[0] - r, h, -q[1]), Vector3(q[0] + r, h, -q[1]))
		assert_true(not hit.is_empty(), "stone at %s, %s should block" % [q[0], q[1]])
	zone.free()


func test_caves_are_dark_and_every_light_has_a_source() -> void:
	## M, 2026-12-21: lighting comes from a visible source. The unseen roof keeps
	## the sun out, so each light under it needs a fire, a cage or a hole.
	var zone := _load_zone()
	var roof := zone.get_node("RoofShadow") as MeshInstance3D
	assert_eq(roof.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_true(zone.get_node("CaveAmbient").get_child_count() >= 5, "caves have own ambient")
	var sources: Array[Vector3] = [zone.get_node("Markers/Waypoint").position]
	for lm in zone.get_node("Markers/Landmarks").get_children():
		if lm.get_meta("kind") in ["fire_basket", "lamp_post", "kern_camp", "deep_lamp"]:
			sources.append((lm as Node3D).position)
	for rack in _layout()["cage_racks"]:
		sources.append(Vector3(rack[0], 0.0, -float(rack[1])))
	for light in zone.get_node("Lights").get_children():
		assert_true(String(light.get_meta("why", "")) != "", "%s says why" % light.name)
		if light is SpotLight3D:
			var at: Vector3 = light.position
			var sun_free := (light as SpotLight3D).shadow_caster_mask & roof.layers == 0
			assert_true(sun_free, "%s falls through the roof" % light.name)
			assert_true(
				at.y > zone.get_node("Markers/Exit").position.y, "%s hangs high" % light.name
			)
			continue
		var near := 1e9
		for s in sources:
			near = minf(near, Vector2(s.x - light.position.x, s.z - light.position.z).length())
		assert_true(near < 4.0, "%s is %.1f m from its source" % [light.name, near])
	zone.free()


func test_climate_is_frost_outside_and_cave_below() -> void:
	var zone := _load_zone()
	var outside: Vector3 = zone.get_node("Markers/PlayerSpawn").position
	var hall: Vector3 = zone.get_node("Markers/Packs/p10_constables_guard").position
	var ids := []
	for at in [outside, hall]:
		var best: Node = null
		for cz in zone.find_children("*", "Node3D", true, false):
			if cz is ClimateZone and cz.contains_point(at + Vector3.UP):
				if best == null or cz.priority > best.priority:
					best = cz
		ids.append(String(best.profile.id) if best else "")
	assert_eq(ids, ["frost", "cave"])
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


func test_a_full_fight_stays_light_enough_to_draw() -> void:
	# With the hero and 40 mobs moving, every lamp near them draws its shadows again on
	# every frame, and that is when the frame is dearest (#362).
	var wrong := ZoneLoadReport.fight_problems(LOAD_REPORT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_lamps_leave_out_what_throws_no_shadow() -> void:
	# The unseen roof and the flat rimstone are most of what a lamp used to draw again.
	# The roof's hanging sides stay in: they end a lamp's light at its own cave.
	var zone := _load_zone()
	var roof := zone.get_node("RoofShadow") as MeshInstance3D
	var lamps := 0
	for n in zone.get_node("Lights").get_children():
		if n is OmniLight3D and (n as OmniLight3D).shadow_enabled:
			lamps += 1
			var seen := (n as OmniLight3D).shadow_caster_mask
			assert_true(seen & roof.layers == 0, "%s draws the roof" % n.name)
			for s in zone.get_node("RoofSkirts").get_children():
				var skirt := s as MeshInstance3D
				assert_true(seen & skirt.layers != 0, "%s leaks past %s" % [n.name, s.name])
	assert_true(lamps >= 8, "the caves keep their lamps, found %d" % lamps)
	var flat := 0
	for n in zone.get_node("Props").get_children():
		if String(n.name).begins_with("GourLips"):
			flat += 1
			var casts := (n as MeshInstance3D).cast_shadow
			var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			assert_eq(casts, off, "%s casts no shadow" % n.name)
	assert_true(flat >= 5, "found the rimstone, %d terraces" % flat)
	zone.free()


func test_every_shaft_of_daylight_casts_shadows() -> void:
	# A light projector takes its aim from the shadow pass: without one the shaft
	# wanders or goes out, depending on which way the hero came.
	var zone := _load_zone()
	var shafts := 0
	for n in zone.find_children("*", "SpotLight3D", true, false):
		var lamp := n as SpotLight3D
		if lamp.light_projector != null:
			shafts += 1
			assert_true(lamp.shadow_enabled, "%s projects without a shadow" % lamp.name)
	assert_true(shafts >= 5, "the caves keep their daylight, found %d shafts" % shafts)
	zone.free()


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
	var lost := ZoneWay.metres_behind_rock(zone, way)
	assert_true(lost <= MAX_HERO_HIDDEN, "the cave walls cover him for %.1f m" % lost)
	zone.free()


func test_the_hero_can_walk_it_all_and_never_off_it() -> void:
	## The rim of the black water stood at sea level, ten metres over his head.
	var zone := _load_zone()
	var map := zone.get_world_3d().navigation_map
	var layout: Dictionary = _layout()
	var faults := await ZoneRoute.faults_underfoot(zone, map, layout)
	assert_true(faults.is_empty(), "\n".join(faults))
	zone.free()


func test_no_path_runs_through_anything_solid() -> void:
	## Ground that can be walked inside a stone or a tub traps whoever lands there (#273).
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(inside.is_empty(), "\n".join(inside.slice(0, 8)))
	zone.free()


func test_the_floor_edge_stays_low_and_flags_lie_flat() -> void:
	## The broken rock along the camera's side ends the floor; it must never stand
	## in front of whoever walks beside it. Paving and rimstone are walked over.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	var way := ZoneWay.path(zone, map)
	assert_true(way.size() > 2, "there is a way through")
	var sight := ZoneSight.new(zone, ["Props/FloorLips"])
	assert_true(sight.walls.size() >= 4, "the floors' edges are there")
	for at in way:
		assert_true(sight.blocker(at + Vector3.UP * 0.45) == null, "the edge hides him at %s" % at)
	var looked := 0
	for mi: MeshInstance3D in zone.get_node("Props").find_children(
		"*", "MeshInstance3D", true, false
	):
		var name := String(mi.name)
		if not (name.begins_with("Flags_") or name.begins_with("GourLips")):
			continue
		var corners := mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for i in range(0, corners.size(), 97):
			var v := corners[i]
			looked += 1
			var over := v.y - _ground_y(zone, v.x, -v.z)
			assert_true(over < 0.22, "%s stands %.2f m proud at %s" % [mi.name, over, v])
	assert_true(looked > 200, "found the paving and the rimstone, %d corners" % looked)
	zone.free()
