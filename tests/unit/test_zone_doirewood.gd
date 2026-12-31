extends "res://tests/test_case.gd"
## Smoke test for the Doirewood zone (Act 3): it loads on its own, carries the
## shared zone markers (docs/world/levels/README.md), and every marker the hero
## or a pack needs sits on ground the hero can stand on and path across.

const ZONE := "res://scenes/zones/act3/doirewood.tscn"
const LAYOUT := "res://data/world/levels/act3/doirewood.json"
const LOAD_REPORT := "res://docs/world/levels/act3/doirewood/draw_load.json"
const CONTRAST_REPORT := "res://docs/world/levels/act3/doirewood/mob_contrast.json"
const HERO_REPORT := "res://docs/world/levels/act3/doirewood/hero_contrast_lit.json"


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
	assert_eq(zone.get_meta("zone_id", ""), "act3_doirewood")
	var exit_marker := zone.get_node("Markers/Exit")
	assert_eq(exit_marker.get_meta("next_zone", ""), "act3_kilfarrow")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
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
		if m.get_meta("tier", "") != "ambusher":  # waits in its pool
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


## The region joins the map a few iterations after it enters the tree, built in
## the background: wait until the spawn has navmesh under it.
func _nav_map_when_ready(zone: Node3D) -> RID:
	var map := zone.get_world_3d().navigation_map
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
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


## Walking distance over the navmesh, or INF when the path stops short.
func _walk(map: RID, from: Vector3, to: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 1:
		return INF
	var end := path[path.size() - 1]
	if Vector2(end.x, end.z).distance_to(Vector2(to.x, to.z)) > 2.0:
		return INF
	var length := 0.0
	for i in range(path.size() - 1):
		length += path[i].distance_to(path[i + 1])
	return length


func test_navmesh_joins_entrance_waypoint_and_exit() -> void:
	var zone := _load_zone()
	var region := zone.get_node("NavigationRegion3D") as NavigationRegion3D
	assert_not_null(region.navigation_mesh, "zone has a baked navmesh")
	var map := await _nav_map_when_ready(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	for target_name in ["Markers/Waypoint", "Markers/Exit", "Markers/Packs/p17_elk_arena"]:
		var target: Vector3 = zone.get_node(target_name).global_position
		assert_true(_walk(map, spawn, target) < INF, "a path should reach %s" % target_name)
	zone.free()


func test_zone_is_one_way_through() -> void:
	# M, 2026-12-21: linear, no backtracking. The same limits as "One way
	# through" in docs/world/levels/README.md, measured on the built navmesh, so
	# a dead end or a starved stretch turns CI red. Detour is how far a place
	# lies off the shortest route, as one-way walking.
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit_pos: Vector3 = zone.get_node("Markers/Exit").global_position
	var route := _walk(map, spawn, exit_pos)
	assert_true(route > 300.0 and route < INF, "route length %.0f m" % route)

	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var worst := 0.0
	var worst_at := Vector3.ZERO
	for i in range(nav.get_polygon_count()):
		var centre := Vector3.ZERO
		var poly := nav.get_polygon(i)
		for v in poly:
			centre += verts[v] / poly.size()
		var detour := (_walk(map, spawn, centre) + _walk(map, centre, exit_pos) - route) / 2.0
		if detour > worst:
			worst = detour
			worst_at = centre
	assert_true(worst <= 15.0, "dead end: %.1f m off the route at %s" % [worst, worst_at])

	var along: Array[float] = []
	var mobs := 0
	for m in zone.get_node("Markers/Packs").get_children():
		mobs += int(m.get_meta("count", 0))
		if m.get_meta("tier", "") == "ambusher":  # waits in its pool, off the navmesh
			continue
		var at: Vector3 = (m as Node3D).global_position
		var there := _walk(map, spawn, at)
		var onward := _walk(map, at, exit_pos)
		assert_true((there + onward - route) / 2.0 <= 15.0, "%s is off the route" % m.name)
		along.append((there - onward + route) / 2.0)
	along.sort()
	assert_true(along[0] <= 60.0, "first pack %.0f m from the spawn" % along[0])
	along.append(route)
	for i in range(along.size() - 1):
		var gap := along[i + 1] - along[i]
		assert_true(gap <= 45.0, "%.0f m with no pack after %.0f m" % [gap, along[i]])
	var density := 100.0 * mobs / route
	assert_true(density >= 18.0 and density <= 40.0, "%.0f mobs per 100 m" % density)

	var share := _walk(map, spawn, zone.get_node("Markers/Waypoint").global_position) / route
	assert_true(share > 0.4 and share < 0.65, "waypoint %.0f%% along the route" % (share * 100))
	zone.free()


func test_nothing_underfoot_catches_the_hero() -> void:
	# To the exit and back, to every fight and the waypoint, at the black pools and round
	# every edge: he stuck on a thorn, then on the rails at both ends of the south-east
	# togher, and holes in the rims let him down into the water (#262).
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var faults := await ZoneRoute.faults_underfoot(zone, zone.get_world_3d().navigation_map, layout)
	assert_true(faults.is_empty(), "\n".join(faults))
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(inside.is_empty(), "walkable ground inside stone at %s" % [inside.slice(0, 5)])
	zone.free()


func test_every_scrap_of_ground_can_be_reached() -> void:
	# A Mage can Blink into a closed-in pocket, and click to move finds no way out (#236).
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var pockets := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(pockets.is_empty(), "no path reaches %s" % [pockets])
	zone.free()


func test_the_hero_stands_out_all_the_way() -> void:
	# At every fight and every 10 m of the way, as in play, with his own light on: re-run
	# mob_contrast.gd --hero --lit after a rebuild. On this dark ground he does not stand
	# out without his light; paler ground was tried and hid him in play (plan.md, #214).
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit_pos: Vector3 = zone.get_node("Markers/Exit").global_position
	var spots := int(ZoneRoute.walk(map, spawn, exit_pos) / 10.0)
	var wrong := MobContrastReport.hero_problems(HERO_REPORT, zone)
	wrong.append_array(MobContrastReport.way_problems(HERO_REPORT, spots))
	assert_true(wrong.is_empty(), "\n".join(wrong))
	zone.free()


func test_tree_cutaway_uses_the_game_camera_distance() -> void:
	# The foliage and bark shaders find the hero at the camera's look-at
	# distance; if the camera moves back, the cutaway must move with it.
	var rig: Node3D = (load("res://scripts/camera/isometric_camera.gd") as GDScript).new()
	var distance: float = rig.get("distance")
	rig.free()
	var zone := _load_zone()
	var checked := 0
	for mmi in zone.get_node("Foliage").get_children():
		var name := String(mmi.name)
		if not (name.begins_with("Oak") or name.begins_with("Holly") or name.begins_with("Snag")):
			continue
		var mesh: Mesh = (mmi as MultiMeshInstance3D).multimesh.mesh
		for i in range(mesh.get_surface_count()):
			var m := mesh.surface_get_material(i) as ShaderMaterial
			assert_not_null(m, "%s surface %d should use a cutaway shader" % [name, i])
			if m:
				assert_almost_eq(float(m.get_shader_parameter("focus_distance")), distance, 0.01)
				checked += 1
	assert_true(checked > 0, "tall foliage should carry the cutaway")
	zone.free()


func test_foliage_cover_report_meets_its_limits() -> void:
	# tools/world/levels/foliage_cover.gd writes this report; re-run it after any
	# rebuild of the zone. Every pack must be measured and under the limits.
	var path := "res://docs/world/levels/act3/doirewood/foliage_cover.json"
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_eq(report.get("zone", ""), "act3_doirewood")
	assert_eq(
		report.get("layout_sha256", ""),
		FileAccess.get_sha256(LAYOUT),
		"layout changed since the cover report: rebuild the zone and re-run foliage_cover.gd"
	)
	var limits: Dictionary = report["limits"]
	var names := {}
	for s in report["samples"]:
		names[s["name"]] = true
		for k in limits:
			assert_true(
				float(s["on"][k]) <= float(limits[k]),
				"%s %s cover %.3f over limit %.3f" % [s["name"], k, s["on"][k], limits[k]]
			)
	var zone := _load_zone()
	for m in zone.get_node("Markers/Packs").get_children():
		assert_true(names.has(String(m.name)), "pack %s should be in the cover report" % m.name)
	for n in ["Entrance", "Waypoint", "Exit"]:
		assert_true(names.has(n), "%s should be in the cover report" % n)
	zone.free()


func test_every_togher_has_a_rushlight_and_clear_air() -> void:
	# The toghers are the bog's chokepoints: each has a light one can see the source of, and
	# the mist lies on the water, never over the planks, so the way across reads (QA on PR 126).
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	for t in layout["togher"]:
		var light := zone.find_child("LampLight_%s" % t["name"], true, false)
		assert_true(light is OmniLight3D, "%s should have a rushlight" % t["name"])
	# Fog boxes on the pools stood in the picture as pale upright bands.
	assert_eq(zone.find_children("Mist*", "FogVolume", true, false).size(), 0, "no fog boxes")
	var mist := zone.find_child("BogMist", true, false) as MeshInstance3D
	assert_not_null(mist, "mist lies on the black pools")
	if mist:
		var arrays := mist.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var thick: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var misty := 0
		var wrong: Array[String] = []
		for i in range(at.size()):
			misty += 1 if thick[i].r > 0.8 else 0
			var gap := _from_planks(layout, Vector2(at[i].x, -at[i].z))
			if gap < 0.0 and thick[i].r > 0.15:
				wrong.append("mist %.2f over the planks at %s" % [thick[i].r, at[i]])
		assert_true(misty > 500, "mist on open water at %d points" % misty)
		assert_true(wrong.is_empty(), "\n".join(wrong.slice(0, 5)))
	zone.free()


## Metres from a point on the plan to the nearest edge of a plank road, less than 0 on it.
func _from_planks(layout: Dictionary, p: Vector2) -> float:
	var best := INF
	for t: Dictionary in layout["togher"]:
		var from := Vector2(t["from"][0], t["from"][1])
		var to := Vector2(t["to"][0], t["to"][1])
		var near := Geometry2D.get_closest_point_to_segment(p, from, to)
		best = minf(best, p.distance_to(near) - float(t["width"]) / 2.0)
	return best


func test_the_black_pools_stand_between_banks_of_peat() -> void:
	# The bog is a raised one: turf that ends in a cut face of peat all round the water.
	# The drowned oaks stand in the pools, where no one walks into them.
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var foliage := zone.get_node("Foliage")
	var banks := foliage.find_children("PeatBank*", "MeshInstance3D", true, false)
	assert_true(banks.size() >= 20, "%d stretches of peat bank" % banks.size())
	var drowned := 0
	var wrong: Array[String] = []
	for kind: String in ["Snag", "BogStump", "BogOak"]:
		for node in foliage.find_children(kind + "*", "MultiMeshInstance3D", true, false):
			var mm := (node as MultiMeshInstance3D).multimesh
			for i in range(mm.instance_count):
				drowned += 1
				var at := MultiMeshPlaces.place_of(mm, i)
				var near := NavigationServer3D.map_get_closest_point(map, at)
				var gap := Vector2(at.x - near.x, at.z - near.z).length()
				if gap < 0.5:
					wrong.append("%s %.1f m from the floor at %s" % [node.name, gap, at])
	assert_true(drowned >= 30, "%d drowned oaks and stumps" % drowned)
	assert_true(wrong.is_empty(), "\n".join(wrong))
	zone.free()


## Its INSTANCE_CUSTOM: the height it is cut at, and how deep in the mist it stands.
func _wood_data(mm: MultiMesh, i: int) -> Vector2:
	var at := (i + 1) * MultiMeshPlaces.stride(mm) - 4
	return Vector2(mm.buffer[at], mm.buffer[at + 1])


func test_trees_stand_off_the_floor_and_know_what_they_hide() -> void:
	# The wood is dense because each tree carries the height above which it would
	# cover walkable ground (the cutaway's INSTANCE_CUSTOM.x); a tree that lost it
	# would stand in front of the fight. No trunk may stand where the hero walks.
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var trees := 0
	var carrying := 0
	for node in zone.get_node("Foliage").get_children():
		if not String(node.name).begins_with("Oak"):
			continue
		var mm := (node as MultiMeshInstance3D).multimesh
		for i in range(mm.instance_count):
			trees += 1
			var at := MultiMeshPlaces.place_of(mm, i)
			var near := NavigationServer3D.map_get_closest_point(map, at)
			var gap := Vector2(at.x - near.x, at.z - near.z).length()
			assert_true(gap > 1.5, "%s trunk %.1f m from the floor at %s" % [node.name, gap, at])
			if mm.use_custom_data and _wood_data(mm, i).x < 90.0:
				carrying += 1
	assert_true(trees > 400, "a wood, not a park: %d oaks" % trees)
	assert_true(carrying > 100, "%d camera-side oaks carry a cutaway height" % carrying)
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
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_a_fight_is_light_enough_to_draw() -> void:
	# Lamps draw their shadows again as soon as someone moves in their light (#362).
	var wrong := ZoneLoadReport.fight_problems(LOAD_REPORT)
	assert_true(wrong.is_empty(), "\n".join(wrong))


func test_the_black_pools_are_darker_than_their_banks() -> void:
	# The water glows by itself, so nothing round it can darken it. The trodden peat reads
	# L* 28 at the game camera, and mist adds a little to the water: brighter pools draw the
	# eye first and swallow the pale hero on the planks (Game Director on #391).
	var m := load("res://scenes/zones/act3/doirewood/water_material.res") as ShaderMaterial
	var sky: Color = m.get_shader_parameter("sky_color")
	var rose: Color = m.get_shader_parameter("gleam_color")
	# still_water.gdshader: the sheen's brightest band, under a lane at its middle.
	var glow := sky.srgb_to_linear() * float(m.get_shader_parameter("sheen_strength")) * 1.2
	var lane := glow + rose.srgb_to_linear() * float(m.get_shader_parameter("gleam"))
	assert_true(_lightness(glow) < 6.5, "black water shines at L* %.1f" % _lightness(glow))
	assert_true(_lightness(lane) < 26.0, "a lane of rose shines at L* %.1f" % _lightness(lane))


## CIE L* of a linear colour.
func _lightness(c: Color) -> float:
	var y := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return 116.0 * pow(y, 1.0 / 3.0) - 16.0 if y > 0.008856 else 903.3 * y


func test_the_deep_wood_stands_in_mist_and_the_road_does_not() -> void:
	# The camera is orthographic, so ordinary fog lies evenly over the whole picture. Each
	# tree instead carries how deep in the wood it stands (INSTANCE_CUSTOM.y, read by
	# wood_haze.gdshaderinc): without it the wood goes flat, or the mist covers the road.
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var misty := 0
	var wrong: Array[String] = []
	for node in zone.get_node("Foliage").get_children():
		if not String(node.name).begins_with("Oak"):
			continue
		var mm := (node as MultiMeshInstance3D).multimesh
		for i in range(mm.instance_count):
			var deep := _wood_data(mm, i).y
			var at := MultiMeshPlaces.place_of(mm, i)
			var near := NavigationServer3D.map_get_closest_point(map, at)
			var gap := Vector2(at.x - near.x, at.z - near.z).length()
			if deep > 0.5:
				misty += 1
				if gap < 4.0:
					wrong.append("mist %.2f only %.1f m from the floor at %s" % [deep, gap, at])
	assert_true(misty > 150, "only %d oaks stand in the mist" % misty)
	assert_true(wrong.is_empty(), "\n".join(wrong.slice(0, 5)))
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	# Neither the woven barrier, the stations nor the cut banks may come between him and
	# the camera. The banks are under Foliage because the wood's dresser builds them.
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit_pos: Vector3 = zone.get_node("Markers/Exit").global_position
	var path := NavigationServer3D.map_get_path(map, spawn, exit_pos, true)
	var banks := zone.get_node("Foliage").find_children("CutBank*", "MeshInstance3D", true, false)
	assert_true(banks.size() > 20, "the road runs between cut banks, found %d" % banks.size())
	var loss := ZoneSight.new(zone, ["Props", "Foliage"]).longest_loss(path)
	assert_true(loss[0] <= 1.5, "he is out of sight for %.1f m at %s" % loss)
	zone.free()


func test_the_elk_has_broken_a_way_through_its_log() -> void:
	# The smashed oak lies in two halves with a lane between them, the other two are whole,
	# and each is a body of its own, so a charge can break one and leave the rest (#125).
	var zone := _load_zone()
	var map := await _nav_map_when_ready(zone)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var oaks := {}
	for lm: Dictionary in layout["landmarks"]:
		if lm["kind"] == "windthrow":
			oaks[lm["how"]] = lm
	assert_eq(oaks.size(), 3, "three oaks, each down in its own way")
	for how: String in oaks:
		var lm: Dictionary = oaks[how]
		assert_true(zone.has_node("Props/LM_" + String(lm["id"])), "%s stands alone" % lm["id"])
		var a := Vector2(lm["pos"][0], lm["pos"][1])
		var c := Vector2(lm["to"][0], lm["to"][1])
		var along := (c - a).normalized()
		# Halfway along the broken one; well up the bole of the others.
		var mid := a.lerp(c, 0.5) if how == "smashed" else a + along * 3.2
		var over := along.orthogonal() * 1.8
		var from := Vector3(mid.x - over.x, 0.0, -(mid.y - over.y))
		var to := Vector3(mid.x + over.x, 0.0, -(mid.y + over.y))
		var there := _walk(map, from, to)
		if how == "smashed":
			assert_true(there < 5.0, "straight through the gap, took %.1f m" % there)
		else:
			assert_true(there > 6.0, "round the %s oak, took %.1f m" % [how, there])
	zone.free()
