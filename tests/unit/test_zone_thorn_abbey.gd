extends "res://tests/test_case.gd"
## Smoke test for the Thorn Abbess's abbey (Act 3's boss zone): it loads on its own,
## carries the shared zone markers (docs/world/levels/README.md) and the boss arena
## marker, the hero can walk from the alms gate to the postern, the zone is one way
## through, no wall hides a fight or the hero, and every lamp names a source.

const ZONE := "res://scenes/zones/act3/thorn_abbey.tscn"
const LAYOUT := "res://data/world/levels/act3/thorn_abbey.json"
const LOAD_REPORT := "res://docs/world/levels/act3/thorn_abbey/draw_load.json"
const HERO_REPORT := "res://docs/world/levels/act3/thorn_abbey/hero_contrast.json"
const CONTRAST_REPORT := "res://docs/world/levels/act3/thorn_abbey/mob_contrast.json"
const BOSS := "p25_thorn_abbess"
## Bodies longer than a doorway is wide: their middle says nothing.
const LONG_PIECES := ["Wall", "LM", "Arcade"]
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
## town_stone.gdshaderinc: a wall of the opening kind is gone above this height, once
## it stands this far in front of the hero.
const CUT_ABOVE := 1.15
const CUT_CLEAR := 1.5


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
	var ground := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var on_mesh := Vector3.ZERO
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			# The map may still hold the last test's zone for a frame or two.
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == ground:
				on_mesh = NavigationServer3D.map_get_closest_point(map, spawn)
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
		"Collision/Ground",
		"NavigationRegion3D",
		"Markers/Entrance",
		"Markers/PlayerSpawn",
		"Markers/Waypoint",
		"Markers/Exit",
		"Markers/Packs",
		"Markers/BossArena",
		"Props/LM_alms_gate",
		"Props/LM_postern",
		"Props/Arcade_0",
		"Props/Briar_tower",
		"Props/Briar_garth",
		"Folk",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act3_thorn_abbey")
	assert_eq(zone.get_meta("act", 0), 3)
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act4_"), "the act's last zone leads to act 4, got %s" % next)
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
	assert_true(_walk(map, spawn, _marker(zone, "Waypoint")) > 0.0, "the waypoint is reachable")
	var route := _walk(map, spawn, exit)
	assert_true(route > 0.0, "the exit is reachable")
	var along: Array[float] = []
	var mobs := 0
	for pack in zone.get_node("Markers/Packs").get_children():
		var at: Vector3 = (pack as Node3D).global_position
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
	zone.free()


func test_the_path_keeps_clear_of_solid_things() -> void:
	## Click-to-move must go round a cask or a tomb, never into it.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var seen := 0
	for n in zone.get_node("Props").find_children("*", "StaticBody3D", true, false):
		if String(n.name).split("_")[0] in LONG_PIECES:
			continue  # a wall or an arcade may have a doorway at its middle
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		seen += 1
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, n.name])
	assert_true(seen > 30, "the abbey's solid things are there, got %d" % seen)
	zone.free()


func _walls(zone: Node3D) -> Array:
	## Every solid mesh in the abbey: to its own space, bounds, triangles, and the
	## height above which it opens before the hero (0: it never does).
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
		walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles, opens])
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
			# cutaway.gdshaderinc: gone once it is clear of the hero on the camera's side.
			if w[3] == 0.0 or at.y < w[3] or at.distance_to(a) < CUT_CLEAR:
				return true
			start = at + (b - a).normalized() * 0.02
	return false


func test_no_prop_hides_a_fight() -> void:
	## Rays from each pack's ground, and all over the boss arena, toward the camera.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var walls := _walls(zone)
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
				var from := (f[1] as Vector3) + Vector3(out.x, 0.2, out.y)
				if _blocked(walls, from, from + TO_CAMERA * 60.0):
					hidden += 1
		assert_true(
			hidden <= total * MAX_FIGHT_HIDDEN,
			"props hide %.0f%% of %s" % [100.0 * hidden / total, f[0]]
		)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var walls := _walls(zone)
	var path := NavigationServer3D.map_get_path(
		map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit"), true
	)
	var hidden := 0.0
	for i in range(path.size() - 1):
		var steps := maxi(1, int(path[i].distance_to(path[i + 1]) / 0.5))
		for k in range(steps):
			var at := path[i].lerp(path[i + 1], float(k) / steps)
			var head := at + Vector3.UP * 1.5
			# Head height: the hero's upper body is what a player tracks.
			hidden = hidden + 0.5 if _blocked(walls, head, head + TO_CAMERA * 60.0) else 0.0
			if hidden > MAX_HERO_HIDDEN:
				assert_true(false, "the hero is lost from view for %.1f m at %s" % [hidden, at])
				zone.free()
				return
	assert_true(path.size() > 2, "there is a way through to look along")
	zone.free()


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
	assert_true(lamps >= 20, "the abbey is lit, got %d lamps" % lamps)
	assert_true(shadows <= 8, "at most 8 lamps cast shadows, got %d" % shadows)
	zone.free()


func test_no_ground_is_a_dead_end() -> void:
	# Every scrap of walkable ground, not only where packs stand (QA on PR 188).
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var deepest := ZoneRoute.deepest_dead_end(
		zone, map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit")
	)
	assert_true(deepest[0] <= MAX_DETOUR, "ground %.1f m off the way through at %s" % deepest)
	zone.free()


func test_mobs_stand_out_at_every_pack() -> void:
	# tools/world/levels/mob_contrast.gd writes the report; re-run it after a rebuild.
	var zone := _load_zone()
	var wrong := MobContrastReport.problems(CONTRAST_REPORT, zone)
	assert_true(wrong.is_empty(), "\n".join(wrong))
	zone.free()


func test_the_zone_is_light_enough_to_draw() -> void:
	# tools/world/levels/zone_load.gd writes the report; re-run it after a rebuild.
	var wrong := ZoneLoadReport.problems(LOAD_REPORT, LAYOUT)
	# In a fight lamps draw their shadows again as soon as someone moves in their light (#362).
	wrong.append_array(ZoneLoadReport.fight_problems(LOAD_REPORT))
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_the_hero_stands_out_all_the_way_through() -> void:
	# mob_contrast.gd --hero writes the report; re-run it after a rebuild (#214).
	var zone := _load_zone()
	var wrong := MobContrastReport.hero_problems(HERO_REPORT, zone)
	# Every ten metres of the 420 m the navmesh takes.
	wrong.append_array(MobContrastReport.way_problems(HERO_REPORT, 43))
	# At fights the ground alone must do it (Design on #214): his own light is held off.
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERO_REPORT))
	assert_false(report.get("own_light", true), "measured without his own light")
	assert_true(wrong.is_empty(), "\n".join(wrong))
	zone.free()


func test_every_scrap_of_ground_can_be_reached() -> void:
	# QA on PR 226: props had closed in floor that click-to-move could not path to.
	var zone := _load_zone()
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map: RID = await _ready_nav(zone)
	var closed := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(closed.is_empty(), "no path leads to %s" % [closed])
	zone.free()


func test_the_hero_can_walk_to_every_fight_and_out() -> void:
	# As click to move walks him: against the barred alms gate he used to walk on the spot.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	var spawn := _marker(zone, "PlayerSpawn")
	var goals: Array[Node] = zone.get_node("Markers/Packs").get_children()
	goals.append(zone.get_node("Markers/Waypoint"))
	goals.append(zone.get_node("Markers/Exit"))
	goals.append(zone.get_node("Props/LM_alms_gate"))
	assert_true(goals.size() >= 29, "there is somewhere to go, got %d" % goals.size())
	for goal in goals:
		var to := NavigationServer3D.map_get_closest_point(map, (goal as Node3D).global_position)
		assert_eq(ZoneRoute.where_he_sticks(zone, map, spawn, to), "", "to %s" % goal.name)
	zone.free()


func test_nothing_underfoot_catches_the_hero() -> void:
	# The stew ponds' rims had gaps (#262), and the postern's piers and a turf rick had
	# walkable ground inside them: a path there left him pushing against the stone.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var faults := await ZoneRoute.faults_underfoot(zone, zone.get_world_3d().navigation_map, layout)
	assert_true(faults.is_empty(), "\n".join(faults))
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(inside.is_empty(), "walkable ground inside stone at %s" % [inside.slice(0, 5)])
	zone.free()


func test_candles_burn_at_the_graves() -> void:
	# The concept view's candles in the dark grass: each lamp sits over its own cluster.
	var zone := _load_zone()
	var lit := 0
	var candles := zone.get_node("Props/GraveCandles") as Node3D
	var home := candles.position
	var mesh := (candles.get_node("Mesh") as MeshInstance3D).mesh
	var flames: Array = Array(mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX])  # the lit panes
	var lamps := zone.get_node("Lights").get_children().filter(
		func(n: Node) -> bool:
			return n is OmniLight3D and String(n.get_meta("why", "")).contains("graves")
	)
	for q in _layout()["abbey"]["grave_lights"]:
		var near := lamps.filter(
			func(n: Node) -> bool:
				var at: Vector3 = (n as Node3D).position
				return Vector2(at.x, -at.z).distance_to(Vector2(q[0], q[1])) < 1.5
		)
		assert_eq(near.size(), 1, "one lamp at the grave at %s, %s" % [q[0], q[1]])
		lit += near.size()
		var flame := flames.any(
			func(v: Vector3) -> bool:
				return Vector2(home.x + v.x, -home.z - v.z).distance_to(Vector2(q[0], q[1])) < 1.5
		)
		assert_true(flame, "candles burn at the grave at %s, %s" % [q[0], q[1]])
	assert_true(lit >= 12, "the graves are lit, got %d" % lit)
	zone.free()


func test_the_crown_bloom_hides_none_of_the_fight() -> void:
	# The great bloom behind the Abbess is as solid as a wall to the camera, and the
	# prop test above skips briars: look past it from all over her fighting ground.
	var zone := _load_zone()
	await tree.physics_frame
	var crown := zone.get_node("Props/Briar_crown").find_children(
		"*", "MeshInstance3D", true, false
	)
	assert_true(not crown.is_empty(), "the crown has grown")
	var solid := []
	for n in crown:
		var mi := n as MeshInstance3D
		solid.append(
			[
				mi.global_transform.affine_inverse(),
				mi.mesh.get_aabb(),
				mi.mesh.generate_triangle_mesh(),
				0.0
			]
		)
	var arena := zone.get_node("Markers/BossArena") as Node3D
	var radii: Vector2 = arena.get_meta("radii")
	var hidden := 0
	var total := 0
	for ring in range(1, 9):
		for k in range(ring * 8):
			var a := TAU * k / (ring * 8.0)
			var out := Vector2(cos(a), sin(a)) * radii * ring / 8.0
			var from := arena.global_position + Vector3(out.x, 1.0, out.y)
			total += 1
			hidden += int(_blocked(solid, from, from + TO_CAMERA * 60.0))
	assert_true(hidden <= total * 0.05, "the crown hides %d of %d spots" % [hidden, total])
	zone.free()


func test_petals_lie_thin_where_people_walk() -> void:
	# Violet petals under a fight are noise: they are swept to the sides.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var path := NavigationServer3D.map_get_path(
		map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit"), true
	)
	var fallen := 0
	var under := 0
	for n in zone.get_node("Props").get_children():
		if not String(n.name).begins_with("Petals_"):
			continue
		var mesh := (n.get_node("Mesh") as MeshInstance3D).mesh
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 97):  # a sample; a petal is far more points than that
			var at := (n as Node3D).position + points[i]
			fallen += 1
			for k in range(path.size() - 1):
				var near := Geometry3D.get_closest_point_to_segment(at, path[k], path[k + 1])
				if Vector2(near.x - at.x, near.z - at.z).length() < 1.0:
					under += 1
					break
	assert_true(fallen > 200, "petals have fallen, sampled %d" % fallen)
	assert_true(under <= fallen * 0.1, "%d of %d petals lie on the way" % [under, fallen])
	zone.free()


func test_the_worn_way_has_no_ruled_edge() -> void:
	# The edge is roughened in the shared ground shader, off unless a zone asks for it.
	var zone := _load_zone()
	var frayed := 0.0
	for n in zone.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for m in [mi.material_override, mi.mesh.surface_get_material(0) if mi.mesh else null]:
			if m is ShaderMaterial:
				var value: Variant = (m as ShaderMaterial).get_shader_parameter("frayed")
				frayed = maxf(frayed, float(value) if value != null else 0.0)
	assert_true(frayed > 0.3, "the built ground is frayed, got %.2f" % frayed)
	zone.free()
