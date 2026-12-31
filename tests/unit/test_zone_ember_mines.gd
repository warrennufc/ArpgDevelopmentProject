# gdlint: disable=max-public-methods
extends "res://tests/test_case.gd"
## Smoke test for the Ember Mines (Act 2's boss zone): it loads on its own, carries
## the shared zone markers (docs/world/levels/README.md) and the boss arena marker,
## the hero can walk from the iron door to the sky, the zone is one way through,
## the four squeezes are real, nothing hides a fight or the hero, every lamp has a
## source, and the ember in the rock dies toward the boss.

const ZONE := "res://scenes/zones/act2/ember_mines.tscn"
const LAYOUT := "res://data/world/levels/act2/ember_mines.json"
const BOSS := "p20_fergal"
## The linear-route limits of tools/world/levels/zone_plan.py, on the navmesh.
const MAX_DETOUR := 15.0
const MAX_PACK_GAP := 45.0
const MAX_OPENING := 60.0
const MOBS_PER_100M := Vector2(18.0, 40.0)
## Most of a pack's ground that props may hide from the game camera.
const MAX_FIGHT_HIDDEN := 0.15
## How deep a stair tread may cover his boots, in metres: a sole, not a boot.
const MAX_BOOT_SUNK := 0.1
## Longest stretch of the way through on which something may hide the hero.
const MAX_HERO_HIDDEN := 4.0
## Lamps and shafts that may cast shadows at once near one fight.
const SHADOWS := 5
const NEAR := 28.0
## Triangles and draw calls per view, measured by tools/world/levels/zone_load.gd.
const LOAD_REPORT := "res://docs/world/levels/act2/ember_mines/draw_load.json"
const MOB_REPORT := "res://docs/world/levels/act2/ember_mines/mob_contrast.json"
const HERO_REPORT := "res://docs/world/levels/act2/ember_mines/hero_contrast.json"
## Looks at the hero along the way through, one every 10 m.
const WAY_SPOTS := 42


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
		"Markers/BossArena",
		"Props/LM_iron_door",
		"Props/LM_drowned_wheel",
		"Props/LM_oath_gate",
		"Props/LM_marshals_seat",
		"Props/CaveWalls",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act2_ember_mines")
	assert_eq(zone.get_meta("act", 0), 2)
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act3_"), "the act's last zone leads to act 3, got %s" % next)
	zone.free()


func test_the_boss_holds_his_arena_and_the_way_out() -> void:
	var zone := _load_zone()
	var arena := zone.get_node("Markers/BossArena") as Marker3D
	var boss := zone.get_node("Markers/Packs/" + BOSS) as Marker3D
	assert_true(arena.is_in_group("zone_boss_arena"), "the arena is in its group")
	assert_eq(arena.get_meta("pack", ""), BOSS)
	assert_eq(boss.get_meta("tier", ""), "boss")
	assert_eq(zone.get_node("Markers/Exit").get_meta("opens_after", ""), BOSS)
	var radii: Vector2 = arena.get_meta("radii", Vector2.ZERO)
	assert_true(minf(radii.x, radii.y) >= 14.0, "room to dodge a boss, got %s" % radii)
	assert_true(boss.position.distance_to(arena.position) < radii.x, "he stands in his arena")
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
			assert_eq(hit["collider"].name, &"Ground", "%s is inside a prop" % m.name)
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
	## Click-to-move must go round a tub or a prop, never into it.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var seen := 0
	# The shape, not its body: a pit prop's body sits in the middle of the set.
	for n in zone.get_node("Props").find_children("*", "CollisionShape3D", true, false):
		if (n as CollisionShape3D).shape is ConcavePolygonShape3D:
			continue
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		seen += 1
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, zone.get_path_to(n)])
	assert_true(seen > 30, "the mine's solid things are there, got %d" % seen)
	zone.free()


func test_no_prop_hides_a_fight() -> void:
	## Rays from each pack's ground, and all over the boss arena, toward the camera.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var sight := ZoneSight.new(zone)
	assert_true(sight.walls.size() > 40, "the props' meshes are there")
	# The stair's treads are the floor on a climb: a ray that starts at the marker's own
	# height begins inside the next step up. test_the_sky_stair_has_steps keeps them low.
	var treads := zone.get_node("Props/LM_sky_stair/Mesh")
	sight.walls = sight.walls.filter(func(w: Array) -> bool: return w[3] != treads)
	var fights := []
	for pack in zone.get_node("Markers/Packs").get_children():
		var radius: float = maxf(pack.get_meta("radius", 0.0), 1.0)
		fights.append([pack.name, (pack as Node3D).global_position, Vector2(radius, radius)])
	var arena := zone.get_node("Markers/BossArena")
	var radii: Vector2 = arena.get_meta("radii")
	fights.append(["the arena", (arena as Node3D).global_position, radii * 0.9])
	for f in fights:
		var share := sight.hidden_share(f[1], f[2])
		assert_true(share <= MAX_FIGHT_HIDDEN, "props hide %.0f%% of %s" % [100.0 * share, f[0]])
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var path := NavigationServer3D.map_get_path(
		map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit"), true
	)
	assert_true(path.size() > 2, "there is a way through to look along")
	var loss := ZoneSight.new(zone).longest_loss(path)
	assert_true(loss[0] <= MAX_HERO_HIDDEN, "the hero is lost from view for %.1f m at %s" % loss)
	zone.free()


func test_the_squeezes_are_chokepoints() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var space := zone.get_world_3d().direct_space_state
	var walls := [
		# [x, y, plan direction across the way through, widest the gap may be].
		[87.5, 54.5, Vector2(0.87, 0.49), 3.6],
		[55.5, 168.5, Vector2(1, 0.1), 4.0],
		[142.0, 283.0, Vector2(1, 0), 5.4],
	]
	for q in walls:
		var sky := Vector3(q[0], 60.0, -float(q[1]))
		var down := PhysicsRayQueryParameters3D.create(sky, sky + Vector3.DOWN * 90.0, 1)
		var at: Vector3 = space.intersect_ray(down)["position"] + Vector3.UP
		var across: Vector2 = (q[2] as Vector2).normalized() * 6.0
		var width := 0.0
		for side in [1.0, -1.0]:
			var to: Vector3 = at + Vector3(across.x, 0.0, -across.y) * float(side)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, to, 1))
			assert_true(not hit.is_empty(), "a wall should close %s, %s" % [q[0], q[1]])
			if not hit.is_empty():
				width += at.distance_to(hit["position"])
		assert_true(width > 1.8 and width <= q[3], "gap at %s is %.1f m" % [at, width])
	assert_eq((_layout()["chokepoints"] as Array).size(), walls.size() + 1, "and the bridge")
	zone.free()


func test_every_lamp_has_a_source() -> void:
	## M, 2026-12-21: light comes from a source the player can see. No sun gets in,
	## and green light would mean a creature, so no lamp may burn green.
	var zone := _load_zone()
	assert_true(not (zone.get_node("DuskLight") as Light3D).visible, "no sun under the mountain")
	var landmarks := {"waypoint": Vector2(58, 191)}
	for lm in _layout()["landmarks"]:
		landmarks[lm["id"]] = Vector2(lm["pos"][0], lm["pos"][1])
	for light in _layout()["lights"]:
		assert_true(landmarks.has(light["source"]), "%s has a source" % light["why"])
		var at := Vector2(light["pos"][0], light["pos"][1])
		var off := at.distance_to(landmarks.get(light["source"], Vector2.ZERO))
		assert_true(off < 4.0, "%s is %.1f m from its source" % [light["why"], off])
	var casters: Array[Vector3] = []
	for n in zone.get_node("Lights").get_children():
		if not n is Light3D:
			continue
		var lamp := n as Light3D
		assert_true(String(lamp.get_meta("why", "")) != "", "%s names its source" % lamp.name)
		if lamp.shadow_enabled:
			casters.append(lamp.global_position)
		var c := lamp.light_color
		assert_true(c.g <= maxf(c.r, c.b), "%s burns green" % lamp.name)
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
		var near := 0
		for c in casters:
			near += 1 if Vector2(c.x - at.x, c.z - at.z).length() < NEAR else 0
		assert_true(near <= SHADOWS, "%d lamps cast shadows at %s" % [near, pack.name])
	zone.free()


func test_the_ember_dies_toward_the_boss() -> void:
	## The story in the rock: Fergal eats light, so the crystal is living at the
	## door and dead glass by the oath road. Vertex alpha is the ember left in it.
	var zone := _load_zone()
	var crystals: Array = _layout()["crystals"]
	var life := []
	for i in range(crystals.size()):
		var holder := zone.get_node_or_null("Props/LM_crystal_%02d" % i)
		assert_not_null(holder, "crystal %d stands in the zone" % i)
		if holder:
			var mesh: Mesh = (holder.get_node("Mesh") as MeshInstance3D).mesh
			var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var most := 0.0
			for c in colors:
				most = maxf(most, c.a)
			life.append(most)
	if life.size() == crystals.size():
		assert_true(life[0] > 0.5, "the first crystal still burns, got %.2f" % life[0])
		assert_true(life[-1] < 0.05, "the heart's crystal is dead, got %.2f" % life[-1])
	zone.free()


func test_the_zone_is_light_enough_to_draw() -> void:
	# Re-run zone_load.gd after every rebuild.
	var wrong := ZoneLoadReport.problems(LOAD_REPORT, LAYOUT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_a_full_fight_stays_light_enough_to_draw() -> void:
	## The count above has nobody in it. With the hero and 40 mobs moving, every lamp near
	## them draws its shadows again, and that is when the frame is dearest (#362).
	var wrong := ZoneLoadReport.fight_problems(LOAD_REPORT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_the_rock_is_drawn_once_not_for_every_lamp() -> void:
	## The walls and the edge stones are most of the mine's triangles. Coarse sheets throw
	## the walls' shadows, each no dearer than a fifth of the wall it stands in for.
	var zone := _load_zone()
	var walls := zone.get_node("Props/CaveWalls")
	var shades := zone.get_node_or_null("Props/WallShades")
	assert_not_null(shades, "the walls still throw a shadow")
	if shades:
		var drawn := 0
		var cast := 0
		for mi: MeshInstance3D in walls.find_children("*", "MeshInstance3D", true, false):
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, mi.name)
			drawn += mi.mesh.get_faces().size() / 3
		for mi: MeshInstance3D in shades.get_children():
			assert_eq(
				mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, mi.name
			)
			cast += mi.mesh.get_faces().size() / 3
		assert_true(cast > 500 and cast * 5 < drawn, "%d cast for %d drawn" % [cast, drawn])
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


func test_the_light_he_drinks_stays_out_of_the_fight() -> void:
	## The threads run to the seat behind the arena, and Gameplay can find them to
	## put them out when Fergal stands up.
	var zone := _load_zone()
	var threads := zone.get_node_or_null("Atmosphere/LightThreads") as MeshInstance3D
	assert_not_null(threads, "light streams to the marshal's seat")
	if threads:
		assert_true(threads.is_in_group("zone_light_threads"), "Gameplay can find them")
		assert_eq(threads.get_meta("pack", ""), BOSS)
		var boss := _marker(zone, "Packs/" + BOSS)
		var seat := (zone.get_node("Props/LM_marshals_seat") as Node3D).global_position
		var from_boss := INF
		var from_seat := INF
		for v in threads.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			from_boss = minf(from_boss, Vector2(v.x - boss.x, v.z - boss.z).length())
			from_seat = minf(from_seat, Vector2(v.x - seat.x, v.z - seat.z).length())
		assert_true(from_boss > 4.0, "a thread passes %.1f m from the boss" % from_boss)
		assert_true(from_seat < 0.5, "the threads end %.1f m from the seat" % from_seat)
	zone.free()


func test_the_worn_ground_lies_where_the_hero_walks() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var way := ZoneWay.path(zone, map)
	assert_true(way.size() > 2, "there is a way through")
	var strays := ZoneWay.strays(way, _layout()["walked"])
	assert_true(strays.is_empty(), "\n".join(strays.slice(0, 5)))
	var lost := ZoneWay.metres_behind_rock(zone, way)
	assert_true(lost <= MAX_HERO_HIDDEN, "the cave walls cover him for %.1f m" % lost)
	zone.free()


func test_the_oath_gate_opens_before_the_hero() -> void:
	## It hid him for four metres. The cut finds him by the camera's distance.
	var zone := _load_zone()
	var parts := zone.get_node("Props/LM_oath_gate").find_children(
		"*", "MeshInstance3D", true, false
	)
	assert_eq(parts.size(), 3, "stone, portcullis and cloth")
	for part: MeshInstance3D in parts:
		var tall: float = part.get_instance_shader_parameter("gate_height")
		assert_true(tall > part.mesh.get_aabb().end.y - 0.3, "%s sinks from its top" % part.name)
		var m := part.mesh.surface_get_material(0) as ShaderMaterial
		assert_true(m.shader.code.contains("section") or m.shader.code.contains("CUT_OPEN"))
	zone.free()


func test_the_hero_can_walk_it_all_and_never_off_it() -> void:
	## The rim of the sump and the bridge's rails stood at sea level, six metres over him.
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


func test_the_walls_are_rock_in_the_workings_and_masonry_in_the_halls() -> void:
	## The story in the walls: the town follows the joints, the empire squared its stone.
	## UV.y marks the squared blocks for the shader.
	var zone := _load_zone()
	await tree.physics_frame
	var natural := 0
	var squared := 0
	for mi: MeshInstance3D in zone.get_node("Props/CaveWalls").get_children():
		var arrays := mi.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in range(0, at.size(), 60):
			# The stope and the sump, well above the empire's halls; the last lamp below.
			if at[i].z > -90.0:
				natural += 1 if uv[i].y < 0.5 else -1000000
			elif at[i].z < -150.0 and at[i].z > -260.0:
				squared += 1 if uv[i].y > 0.5 else -1000000
	assert_true(natural > 100, "the town's workings are natural rock")
	assert_true(squared > 100, "the empire's halls are squared stone")
	zone.free()


func test_a_leap_leaves_no_trap_behind_the_gear() -> void:
	## Every place he can land in has a way out wider than he is (tight_pockets).
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var pockets := ZoneRoute.tight_pockets(zone, _layout())
	assert_true(pockets.is_empty(), "\n".join(pockets))
	zone.free()


func test_the_floors_end_in_broken_rock() -> void:
	## The camera's side used to end like cut paper. Every 40 m of floor has its stones,
	## they need no colliders, and none stands high enough to hide a fight behind it.
	var zone := _load_zone()
	await tree.physics_frame
	var edges := zone.get_node_or_null("Props/FloorEdges")
	assert_not_null(edges, "the cut edge is built")
	if edges:
		var stones := 0
		for mi: MeshInstance3D in edges.get_children():
			stones += mi.mesh.get_faces().size() / 54  # 18 triangles a stone
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(stones > 1000, "along every floor, got %d stones" % stones)
		assert_true(edges.get_child_count() >= 15, "%d stretches" % edges.get_child_count())
		assert_true(edges.find_children("*", "CollisionShape3D", true, false).is_empty())
	zone.free()


func test_the_shifts_left_their_gear() -> void:
	## Every piece in the layout is in the zone, and all but the ladders are solid.
	var zone := _load_zone()
	var i := 0
	for q: Array in _layout()["gear"]:
		var id := "%s_%02d" % [q[0], i]
		var piece := zone.get_node_or_null("Props/LM_" + id)
		assert_not_null(piece, id + " is built")
		if piece and q[0] != "ladder":
			var solid := piece.find_children("*", "CollisionShape3D", true, false)
			assert_true(not solid.is_empty(), id + " is solid")
		i += 1
	assert_true(i > 10, "got %d pieces" % i)
	zone.free()


func test_the_sky_stair_has_steps() -> void:
	## Its treads were slabs lying on a ramp. On three lines up the stair the drawn stone
	## must climb in steps, the ramp must not show through, and no step may bury his feet.
	var zone := _load_zone()
	await tree.physics_frame
	var stair := (zone.get_node("Props/LM_sky_stair/Mesh") as MeshInstance3D).mesh
	var stone := stair.generate_triangle_mesh()
	var space := zone.get_world_3d().direct_space_state
	var a := Vector2(139.0, 272.0)
	var c := Vector2(142.0, 283.0)
	for side: float in [-1.2, 0.0, 1.2]:
		var over := (c - a).normalized().orthogonal() * side
		var risers := 0
		var bare := 0
		var last := INF
		for i in range(200):  # 5 cm at a time
			var p := a.lerp(c, i / 200.0) + over
			var hit := stone.intersect_ray(Vector3(p.x, 5, -p.y), Vector3.DOWN)
			if hit.is_empty():  # in the 2 cm joint between two stones: look beside it
				hit = stone.intersect_ray(Vector3(p.x + 0.05, 5, -p.y), Vector3.DOWN)
			var from := Vector3(p.x, 5, -p.y)
			var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 25.0)
			var ground: float = space.intersect_ray(ray)["position"].y
			var up: float = (hit["position"] as Vector3).y if not hit.is_empty() else -INF
			if up < ground - 0.01:
				bare += 1
				continue
			if up - last > 0.025:
				risers += 1
			last = up
			var deep := up - ground
			assert_true(deep < MAX_BOOT_SUNK, "his boots sink %.2f m at %s" % [deep, p])
		assert_true(risers >= 16, "a flight of steps, got %d risers in 11 m" % risers)
		assert_true(bare <= 10, "the ramp shows through on %d of 200 spots" % bare)
	zone.free()
