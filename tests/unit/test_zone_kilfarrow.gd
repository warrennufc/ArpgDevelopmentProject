extends "res://tests/test_case.gd"
## Smoke test for Kilfarrow (Act 3's walled abbey town): it loads on its
## own, carries the shared zone markers and the town markers (docs/world/levels/
## README.md, "Towns"), nothing fights there, every service is a short walk from
## the waypoint, no building hides the people the hero comes to see, and every lamp
## names a source.

const ZONE := "res://scenes/zones/act3/kilfarrow.tscn"
const LAYOUT := "res://data/world/levels/act3/kilfarrow.json"
const LOAD_REPORT := "res://docs/world/levels/act3/kilfarrow/draw_load.json"
const HERO_REPORT := "res://docs/world/levels/act3/kilfarrow/hero_contrast.json"
## Longest walk from the waypoint to a service (README, "Towns", PROPOSED). The
## navmesh cuts corners, so the plan's own check is the stricter one.
const MAX_SERVICE_WALK := 40.0
## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
## town_stone.gdshaderinc: the gate and the town wall open above this height, for
## whatever stands this far or further in front of the hero.
const CUT_ABOVE := 1.15
const CUT_CLEAR := 1.5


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
		"Props/LM_town_gate",
		"Props/LM_market_cross",
		"Props/LM_kings_tower",
		"Props/LM_alms_gate",
		"Props/LM_abbey_church",
		"Props/GateBridge",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act3_kilfarrow")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act3_"), "the way on leads to an act 3 zone, got %s" % next)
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
	# People and the market cross stand in holes in the navmesh, so click-to-move goes round them.
	for path in ["Props/LM_market_cross", "Folk/f08_well_girl", "Folk/mercer"]:
		var at: Vector3 = (zone.get_node(path) as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		assert_true(gap > 0.4, "the path keeps %.1f m from %s" % [gap, path])
	zone.free()


func test_the_path_keeps_clear_of_solid_things() -> void:
	## Click-to-move must go round a cask or a cart, never into it.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	var seen := 0
	for n in zone.get_node("Props").find_children("*", "StaticBody3D", true, false):
		if n.name == "LM_town_gate":
			continue  # one body, two piers: the road runs through its middle
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		seen += 1
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, n.name])
	assert_true(seen > 40, "the town's solid things are there, got %d" % seen)
	zone.free()


func test_nothing_hides_the_people() -> void:
	## Rays from the waypoint, the way out and each service toward the game camera
	## must not meet a wall, a roof or the gate.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := _walls(zone)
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


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	## The gate tower and the town wall cross the route, and open before the hero:
	## walking it must never lose the hero for more than a step or two.
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var walls := _walls(zone)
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


func _walls(zone: Node3D) -> Array:
	## Every solid mesh in the town: to its own space, bounds, triangles, and the
	## height above which it opens before the hero (0: it never does), then the gate's
	## half size, height, half its way through and how high its far side stays.
	var walls := []
	for n in zone.get_node("Props").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if String(mi.get_parent().name).begins_with("Briar"):
			continue  # canes as thin as a wrist
		var triangles := mi.mesh.generate_triangle_mesh()
		if triangles == null:
			continue
		var opens := 0.0
		var m := mi.mesh.surface_get_material(0) as ShaderMaterial
		if m != null and m.shader.resource_path.ends_with("town_stone_open.gdshader"):
			opens = CUT_ABOVE
		var gate := []
		for key in ["gate_half", "gate_height", "gate_way", "gate_far"]:
			gate.append(mi.get_instance_shader_parameter(key))
		walls.append(
			[mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles, opens, gate]
		)
	return walls


func _blocked(walls: Array, from: Vector3, to: Vector3) -> bool:
	for w in walls:
		var into: Transform3D = w[0]
		var a := into * from
		var b := into * to
		if (w[1] as AABB).intersects_segment(a, b) == null:
			continue
		var start := a
		for k in range(12):
			var hit := (w[2] as TriangleMesh).intersect_segment(start, b)
			if hit.is_empty():
				break
			var at: Vector3 = hit["position"]
			if w[3] == 0.0 or at.y < _stands(w, at, a, b):
				return true
			start = at + (b - a).normalized() * 0.02
	return false


## How high a wall that opens still stands at `at`: section.gdshaderinc in GDScript,
## less the climb past the opening's sides, which no line to the camera crosses.
func _stands(w: Array, at: Vector3, hero: Vector3, camera: Vector3) -> float:
	var gate: Array = w[4]
	var to_cam := camera - hero
	if gate[0] == null:
		var foot := Vector3(at.x, hero.y, at.z)
		return CUT_ABOVE if (foot - hero).dot(to_cam.normalized()) > CUT_CLEAR else INF
	var dir := Vector2(to_cam.x, to_cam.z).normalized()
	var here := Vector2(hero.x, hero.z)
	var off := (here + dir * clampf(-here.dot(dir), 0.0, gate[1] * 1.42)).length()
	var wide: float = (gate[0] as Vector2).length()
	var low := CUT_ABOVE
	if at.x < 0.35 - gate[2]:
		low = lerpf(gate[3], CUT_ABOVE, smoothstep(-0.25, 1.25, -gate[2] - hero.x))
	return lerpf(gate[1], low, 1.0 - smoothstep(wide, wide + 3.0, off))


func test_the_gate_opens_as_one_clean_section() -> void:
	## Under the gate the hero is in full view, the passage wall behind him still
	## stands, and from the bridge the tower is whole.
	var zone := _load_zone()
	var gate := zone.get_node("Props/LM_town_gate/Mesh") as MeshInstance3D
	var numbers := []
	for key in ["gate_half", "gate_height", "gate_way", "gate_far"]:
		numbers.append(gate.get_instance_shader_parameter(key))
		assert_not_null(numbers[-1], "the gate carries %s" % key)
	var top := gate.mesh.get_aabb().end.y
	assert_true(numbers[1] >= top, "the cut starts above the parapet at %.1f m" % top)
	var w := [null, null, null, CUT_ABOVE, numbers]
	var under := Vector3(0, 1.4, 0)
	assert_almost_eq(_stands(w, Vector3(3, 0, 0), under, under + TO_CAMERA), CUT_ABOVE, 0.01)
	assert_almost_eq(_stands(w, Vector3(-3, 0, 0), under, under + TO_CAMERA), numbers[3], 0.01)
	var bridge := Vector3(0, 1.4, 10)
	assert_almost_eq(_stands(w, Vector3(3, 0, 0), bridge, bridge + TO_CAMERA), numbers[1], 0.01)
	zone.free()


func test_the_open_gate_shows_a_whole_bed() -> void:
	## The gate's far walls stand behind the bed of its cut, and are painted as bed. Left
	## out they tore a hole through the west pier (QA on PR 238); drawn as stones they
	## made pale lines on it (#226). The passage's own wall stays a wall.
	var zone := _load_zone()
	var gate := zone.get_node("Props/LM_town_gate/Mesh") as MeshInstance3D
	var numbers := []
	for key in ["gate_half", "gate_height", "gate_way", "gate_far"]:
		numbers.append(gate.get_instance_shader_parameter(key))
	var w := [null, null, null, CUT_ABOVE, numbers]
	var half: Vector2 = numbers[0]
	var way: float = numbers[2]
	var opened := 0
	var shader := FileAccess.get_file_as_string("res://assets/shaders/world/section.gdshaderinc")
	assert_true(shader.contains("0.35 - gate_way + max(stands - gate_far + 0.72, 0.0)"))
	# On the bridge, under the gate, just past it, and further on while it rises again.
	for z: float in [6.4, 6.0, 0.0, -4.0, -6.0, -8.0, -8.4, -9.0, -10.0]:
		var hero := Vector3(0, 1.4, z)
		var wall := Vector3(-way - 0.02, 0.5, -2.0)
		if _stands(w, Vector3(way, 0, 0), hero, hero + TO_CAMERA) < numbers[3]:
			opened += 1
			assert_false(_under_bed(w, wall, hero), "the passage wall stands, hero at %s" % z)
		# Follow the eye down through the bed of the west pier to the walls behind it.
		for x: float in [-3.9, -3.0, -2.2]:
			for deep: float in [-3.2, -1.0, 2.0]:
				var top := _stands(w, Vector3(x, 0, deep), hero, hero + TO_CAMERA)
				if top > numbers[1] - 0.2:
					continue
				var back := minf(x + half.x, deep + half.y)
				var stone := Vector3(x, top, deep) - Vector3.ONE * back
				assert_true(_under_bed(w, stone, hero), "bed at %s %s, hero at %s" % [x, deep, z])
	assert_true(opened >= 7, "the way was open to view, got %d times" % opened)
	zone.free()


## section_under_bed() of section.gdshaderinc: a stone behind the open gate, which the
## eye meets as the bed of its cut.
func _under_bed(w: Array, at: Vector3, hero: Vector3) -> bool:
	var gate: Array = w[4]
	var half: Vector2 = gate[0]
	var stands := _stands(w, at, hero, hero + TO_CAMERA)
	if stands > gate[1] - 0.1:
		return false
	# The near side sinks faster: the way is roofed until it is below the vault's crown.
	var roofed: bool = _stands(w, Vector3(gate[2], 0, 0), hero, hero + TO_CAMERA) > gate[3]
	if not roofed and absf(at.x) < gate[2] + 0.03:
		return false
	var out_at := at + TO_CAMERA * (stands - at.y) / TO_CAMERA.y
	var bed_end: float = 0.35 - gate[2] + maxf(stands - gate[3] + 0.72, 0.0)
	var on_bed: bool = roofed or at.x > 0.0 or out_at.x < bed_end
	return on_bed and absf(out_at.x) < half.x + 0.02 and absf(out_at.z) < half.y + 0.02


func test_every_lamp_has_a_source() -> void:
	## M, 2026-12-21: light comes from a source the player can see. Warm light is
	## fire, hearths and lanterns; violet is the Abbess's thorn; nothing is green.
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
		var violet := c.b > c.r and c.r > c.g
		if why.contains("briar") or why.contains("abbess"):
			assert_true(violet, "%s burns violet" % lamp.name)
		else:
			assert_true(c.r > c.g and c.g > c.b, "%s burns warm" % lamp.name)
	assert_true(lamps >= 20, "the town is lit, got %d lamps" % lamps)
	assert_true(shadows <= 8, "at most 8 lamps cast shadows, got %d" % shadows)
	zone.free()


func _ready_nav(zone: Node3D, spawn: Vector3) -> RID:
	# The region joins the map a few iterations after it enters the tree, built
	# in the background: wait until the spawn has navmesh under it.
	var map := zone.get_world_3d().navigation_map
	var ground := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var on_mesh := Vector3.ZERO
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			# The map may still hold the last test's zone for a frame or two.
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == ground:
				on_mesh = NavigationServer3D.map_get_closest_point(map, spawn)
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


func test_the_zone_is_light_enough_to_draw() -> void:
	# tools/world/levels/zone_load.gd writes the report; re-run it after a rebuild.
	var wrong := ZoneLoadReport.problems(LOAD_REPORT, LAYOUT)
	# In a fight lamps draw their shadows again as soon as someone moves in their light (#362).
	wrong.append_array(ZoneLoadReport.fight_problems(LOAD_REPORT))
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_the_town_wall_stops_at_the_gate_tower() -> void:
	## A wall end inside the tower stands there as a lone stub once the tower opens.
	var zone := _load_zone()
	var gate := zone.get_node("Props/LM_town_gate/Mesh") as MeshInstance3D
	var half: float = (gate.get_instance_shader_parameter("gate_half") as Vector2).x
	var gate_x := (gate.get_parent() as Node3D).position.x
	for n in ["TownWall_0", "TownWall_1"]:
		var wall := zone.get_node("Props/%s/Mesh" % n) as MeshInstance3D
		var at := (wall.get_parent() as Node3D).position.x
		# The run of the wall itself: fallen stones lie off to its side.
		var box := (
			(zone.get_node("Props/%s" % n).get_child(1) as CollisionShape3D).shape as BoxShape3D
		)
		var gap := absf(at - gate_x) - box.size.x * 0.5 - half
		assert_true(gap >= 0.0 and gap < 0.1, "%s ends %.2f m from the tower's side" % [n, gap])
	zone.free()


func test_the_waypoint_ember_burns_inside_its_stone() -> void:
	var zone := _load_zone()
	var stone := zone.get_node("Props/WaypointStone") as Node3D
	var ember := stone.get_node("Ember") as Node3D
	var box := (stone.get_node("Mesh") as MeshInstance3D).mesh.get_aabb()
	assert_true(box.has_point(ember.position), "the ember sits in the pillar")
	assert_almost_eq(Vector2(ember.position.x, ember.position.z).length(), 0.0, 0.05)
	zone.free()


func test_the_hero_stands_out_all_over_town() -> void:
	# mob_contrast.gd --hero --lit writes the report; re-run it after a rebuild (#214).
	# The street stays wet and dark, so his own light (#227) does part of the work here.
	# Ten stops on the 96 m way, and before each of the five open keepers.
	var wrong := MobContrastReport.way_problems(HERO_REPORT, 15)
	assert_true(wrong.is_empty(), "\n".join(wrong))
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERO_REPORT))
	assert_eq(report["zone"], ZONE, "the report is this town's")
	assert_true(report.get("own_light", false), "measured with his own light on")
	var zone := _load_zone()
	for keeper in zone.get_node("Markers/Services").get_children():
		if keeper.get_meta("open", false):
			assert_true(report["way"].has("at_%s" % keeper.name), "measured at %s" % keeper.name)
	zone.free()


func test_every_scrap_of_ground_can_be_reached() -> void:
	# QA on PR 226: props had closed in floor that click-to-move could not path to.
	var zone := _load_zone()
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map: RID = await _ready_nav(zone, spawn)
	var closed := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(closed.is_empty(), "no path leads to %s" % [closed])
	zone.free()


func test_the_hero_can_walk_to_everyone() -> void:
	# Past the gate he used to walk on the spot beside its wall, on the way to the lamp
	# maker's pitch and to the watchman (#262).
	var zone := _load_zone()
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map: RID = await _ready_nav(zone, spawn)
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	var goals: Array[Node] = zone.get_node("Markers/Services").get_children()
	goals.append(zone.get_node("Markers/Folk/f02_gate_watch"))
	goals.append(zone.get_node("Markers/Exit"))
	for goal in goals:
		var to := NavigationServer3D.map_get_closest_point(map, (goal as Node3D).global_position)
		assert_eq(ZoneRoute.where_he_sticks(zone, map, spawn, to), "", "to %s" % goal.name)
	zone.free()


func test_the_town_ditch_keeps_the_hero_out() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map: RID = await _ready_nav(zone, spawn)
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	var holes := ZoneRoute.holes_in_the_rims(zone, map, layout)
	assert_true(holes.is_empty(), "he can walk into the ditch at %s" % [holes])
	zone.free()


func test_the_gate_has_no_slot_nobody_sees() -> void:
	## A loop cut through the tower's west wall showed the yard through the bed of the cut
	## while the tower sank. The wall behind the bed is whole from corner to corner.
	var zone := _load_zone()
	var gate := zone.get_node("Props/LM_town_gate/Mesh") as MeshInstance3D
	var half: Vector2 = gate.get_instance_shader_parameter("gate_half")
	var stone := ArrayMesh.new()
	stone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gate.mesh.surface_get_arrays(0))
	var triangles := stone.generate_triangle_mesh()
	for y: float in [5.2, 6.4, 6.8, 7.2, 8.0]:
		for z: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			var from := Vector3(-half.x + 0.05, y, z)
			var hit := triangles.intersect_ray(from, Vector3.LEFT)
			assert_false(hit.is_empty(), "the west wall is whole at %s, %s" % [y, z])
	zone.free()


func test_the_puddles_and_their_mirror_agree() -> void:
	## What shows in the rain is a second pass over the ground: with other numbers than the
	## ground's own, lamps would shine on dry stones beside the water.
	var zone := _load_zone()
	var ground := load("res://scenes/zones/act3/kilfarrow/terrain_material.res") as ShaderMaterial
	var mirror := ground.next_pass as ShaderMaterial
	assert_not_null(mirror, "the street mirrors its lamps")
	for key: String in ["puddle_level", "way_dry"]:
		var numbers := []
		for m: ShaderMaterial in [ground, mirror]:
			var own: Variant = m.get_shader_parameter(key)
			if own == null:
				own = RenderingServer.shader_get_parameter_default(m.shader.get_rid(), key)
			numbers.append(own)
		assert_eq(numbers[0], numbers[1], "%s of the ground and its mirror" % key)
	var pieces := zone.get_node("Terrain").find_children("*", "MeshInstance3D", true, false)
	assert_true(pieces.size() > 0, "the ground is there")
	for piece in pieces:
		var worn := (piece as MeshInstance3D).get_active_material(0)
		assert_eq(worn, ground, "%s wears the wet street" % piece.name)
	zone.free()


func test_puddles_lie_down_the_screen_from_a_light() -> void:
	## Water is asked for where it has a lamp, a fire or the abbess's gate to show: what
	## stands h metres up is mirrored 1.41 h further down the screen (+x, -y).
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	await tree.physics_frame
	var puddles: Array = layout["kilfarrow"]["puddles"]
	assert_true(puddles.size() >= 8, "%d puddles" % puddles.size())
	for q in puddles:
		var at := Vector2(q[0], q[1])
		var shows := false
		for n in zone.get_node("Lights").get_children():
			var lamp := n as OmniLight3D
			if lamp == null:
				continue
			var p := lamp.global_position
			var h := p.y - _plan(zone, p.x, -p.z).y
			var image := Vector2(p.x, -p.z) + Vector2(1, -1) * h
			shows = shows or image.distance_to(at) < float(q[2]) + 0.6
		assert_true(shows, "the puddle at %s has a light to show" % at)
	zone.free()
