extends "res://tests/test_case.gd"
## Smoke test for Ballywrack (Act 1's clifftop town): it loads on its
## own, carries the shared zone markers and the town markers (docs/world/levels/
## README.md, "Towns"), nothing fights there, every service is a short walk from
## the waypoint, no building hides the people the hero comes to see, and every lamp
## names a source.

const ZONE := "res://scenes/zones/act1/ballywrack.tscn"
const LAYOUT := "res://data/world/levels/act1/ballywrack.json"
const LOAD_REPORT := "res://docs/world/levels/act1/ballywrack/draw_load.json"
const HERO_REPORT := "res://docs/world/levels/act1/ballywrack/hero_contrast.json"
## Merged rock tall enough to stand in front of something.
const ROCK: Array[String] = ["BasaltRock"]
## Longest walk from the waypoint to a service (README, "Towns", PROPOSED). The
## navmesh cuts corners, so the plan's own check is the stricter one.
const MAX_SERVICE_WALK := 40.0
## Longest stretch of the way through on which something may hide the hero.
const MAX_HERO_HIDDEN := 1.5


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
		"Props/LM_salvage_fire",
		"Props/LM_tower_house",
		"Props/LM_stair_gate",
		"ClimateZone",
	]:
		assert_not_null(zone.get_node_or_null(path), "zone should have %s" % path)
	assert_eq(zone.get_meta("zone_id", ""), "act1_ballywrack")
	assert_true(zone.get_node("Markers/Waypoint").get_meta("saves", false), "waypoint saves")
	var next: String = zone.get_node("Markers/Exit").get_meta("next_zone", "")
	assert_true(next.begins_with("act1_"), "the way on leads to an act 1 zone, got %s" % next)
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
	assert_true(ZoneRoute.walk(map, spawn, waypoint) > 0.0, "the waypoint is reachable")
	var through := ZoneRoute.walk(map, spawn, zone.get_node("Markers/Exit").global_position)
	assert_true(through > 60.0 and through < 150.0, "straight through is %.0f m" % through)
	for s in zone.get_node("Markers/Services").get_children():
		var walk := ZoneRoute.walk(map, waypoint, (s as Node3D).global_position)
		assert_true(walk > 0.0 and walk <= MAX_SERVICE_WALK, "%s is a %.0f m walk" % [s.name, walk])
	# People and the town's fire stand in holes in the navmesh, so click-to-move goes round them.
	for path in ["Props/LM_salvage_fire", "Folk/f10_castaway", "Folk/smith"]:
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
		var at: Vector3 = (n as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		var gap := Vector2(near.x - at.x, near.z - at.z).length()
		seen += 1
		assert_true(gap > 0.2, "the path runs %.1f m from %s" % [gap, n.name])
	assert_true(seen > 40, "the town's solid things are there, got %d" % seen)
	zone.free()


func test_nothing_hides_the_people() -> void:
	## Rays from the waypoint, the way out and each service toward the game camera
	## must not meet a wall, roof or tent.
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var sight := RockSight.new(zone, "Sea", ROCK)
	assert_true(sight.walls.size() > 40, "the town's meshes are there, got %d" % sight.walls.size())
	var spots: Array[Node] = zone.get_node("Markers/Services").get_children()
	spots.append(zone.get_node("Markers/Waypoint"))
	spots.append(zone.get_node("Markers/PlayerSpawn"))
	spots.append(zone.get_node("Markers/Exit"))
	for spot in spots:
		# Head height of someone standing there.
		var from: Vector3 = (spot as Node3D).global_position + Vector3.UP * 1.5
		assert_true(sight.blocker(from) == null, "%s is in view" % spot.name)
	zone.free()


func test_the_hero_stays_in_view_on_the_way_through() -> void:
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var map: RID = await _ready_nav(zone, spawn)
	var path := NavigationServer3D.map_get_path(map, spawn, exit, true)
	assert_true(path.size() > 2, "there is a way through to look along")
	var lost := RockSight.new(zone, "Sea", ROCK).longest_loss(path)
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


func test_the_hero_stands_out_all_over_town() -> void:
	## Measured with tools/world/levels/mob_contrast.gd --hero, every ten metres of
	## the 124 m way and before the five open keepers; re-run it after a rebuild.
	for problem in MobContrastReport.way_problems(HERO_REPORT, 18):
		assert_true(false, "hero at " + problem)
	assert_true(FileAccess.file_exists(HERO_REPORT), "the hero was measured")


func test_every_lamp_has_a_source() -> void:
	## M, 2026-12-21: light comes from a source the player can see. Warm light is
	## fire, hearths and lanterns; nothing in Ballywrack burns cold.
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
		assert_true(c.r > c.g and c.g > c.b, "%s burns warm" % lamp.name)
	assert_true(lamps >= 20, "the town is lit, got %d lamps" % lamps)
	assert_true(shadows <= 8, "at most 8 lamps cast shadows, got %d" % shadows)
	zone.free()


func _ready_nav(zone: Node3D, spawn: Vector3) -> RID:
	## This zone's region joins the map a few iterations after it enters the tree;
	## until then the map may still hold the last test's.
	var map := zone.get_world_3d().navigation_map
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == region:
				break
	var on_mesh := NavigationServer3D.map_get_closest_point(map, spawn)
	assert_true(on_mesh.distance_to(spawn) < 1.0, "spawn is on the navmesh, got %s" % on_mesh)
	return map


func _plan(zone: Node3D, x: float, y: float) -> Vector3:
	## A plan point (x east, y north) on the zone's ground.
	var space := zone.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, -y), Vector3(x, -20, -y), 1)
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3(x, 0, -y)


func test_the_ground_holds_the_hero() -> void:
	## Click to move follows the navmesh, so nothing may stop him on it: to the exit and
	## back, to the waypoint and every keeper, and no way off the cliff (#262).
	var zone := _load_zone()
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map := zone.get_world_3d().navigation_map
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for fault in await ZoneRoute.faults_underfoot(zone, map, layout):
		assert_true(false, fault)
	var pockets := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(pockets.is_empty(), "no path leads to the ground at %s" % [pockets])
	zone.free()


func test_the_people_have_bodies() -> void:
	## Not cones: as tall as the pose says, a cheap copy that casts the shadow, and a
	## mantle the wind can lift (vertex alpha below 1, folk_cloth.gdshader).
	var tall := {"stand": 1.45, "kneel": 0.95, "sit": 0.9}
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var blown := 0
	for f in layout["town"]["folk"]:
		var body := zone.get_node("Folk/%s/Mesh" % f["id"]) as MeshInstance3D
		var box := body.mesh.get_aabb()
		assert_true(box.end.y > tall[f["pose"]], "%s is too short" % f["id"])
		assert_true(absf(box.position.y) < 0.06, "%s stands on the ground" % f["id"])
		if f.get("on_settle", false):
			var seat := body.position.y + 0.34 * body.scale.y
			assert_almost_eq(seat, 0.41, 0.02, "%s sits on the settle" % f["id"])
		assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var shade := zone.get_node("Folk/%s/Shadow" % f["id"]) as MeshInstance3D
		var full := body.mesh.get_faces().size() / 3
		var plain := shade.mesh.get_faces().size() / 3
		assert_true(full > 1500 and full < 4500, "%s has %d triangles" % [f["id"], full])
		assert_true(plain < full * 0.45, "%s casts with %d triangles" % [f["id"], plain])
		var tones: PackedColorArray = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		for c in tones:
			if c.a < 0.9:
				blown += 1
				break
	assert_true(blown >= 12, "the wind has something to lift on %d people" % blown)
	zone.free()


func test_every_person_is_in_view() -> void:
	## A figure behind a post or a wall is work the player never sees.
	var zone := _load_zone()
	await tree.physics_frame
	var sight := RockSight.new(zone, "Sea", ROCK)
	for n in zone.get_node("Folk").get_children():
		var body := n.get_node("Mesh") as MeshInstance3D
		var head := body.global_position + Vector3.UP * (body.mesh.get_aabb().end.y * body.scale.y)
		var chest := body.global_position + Vector3.UP * 0.8
		var hidden := (
			sight.blocker(head - Vector3.UP * 0.15) != null and sight.blocker(chest) != null
		)
		assert_true(not hidden, "something stands before %s" % n.name)
	zone.free()


func test_nobody_works_in_front_of_the_way() -> void:
	## The camera looks from the south-east, so whoever stands just down-screen of the
	## lane covers the hero as he walks it. The washing line hung across it once. The hero
	## is taken at five places across the middle three metres of every lane, half a metre
	## apart along it; at the very edge a passer-by may still cross him.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var spots: Array[Vector2] = []
	for path in layout["paths"]:
		var pts: Array = path["points"]
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var c := Vector2(pts[i + 1][0], pts[i + 1][1])
			var side := (c - a).orthogonal().normalized()
			for k in range(int(a.distance_to(c) / 0.5) + 1):
				for off: float in [-1.5, -0.75, 0.0, 0.75, 1.5]:
					spots.append(a.move_toward(c, k * 0.5) + side * off)
	assert_true(spots.size() > 500, "the lanes were walked, got %d spots" % spots.size())
	var stands := {}
	for f in layout["town"]["folk"]:
		stands[String(f["id"])] = [Vector2(f["pos"][0], f["pos"][1])]
	var lines := 0
	for q in layout["ballywrack"]["props"]:
		if q[0] != "wash_line":
			continue
		lines += 1
		var hung: Array[Vector2] = []
		for k in range(-4, 5):
			var along := Vector2.from_angle(deg_to_rad(q[3])) * float(q[4]) * k / 8.0
			hung.append(Vector2(q[1], q[2]) + along)
		stands["washing line %d" % lines] = hung
	assert_eq(lines, 2, "two lines of washing")
	# A person reaches about his own height down the screen from the hero's feet; a lamp
	# post or a figurehead, 2.4 m tall, covers him from twice as far off.
	var posts := 0
	var tall := {}
	for q in layout["ballywrack"]["props"]:
		if q[0] in ["lantern_post", "figurehead"]:
			posts += 1 if q[0] == "lantern_post" else 0
			tall["%s at %s, %s" % [q[0], q[1], q[2]]] = true
			stands["%s at %s, %s" % [q[0], q[1], q[2]]] = [Vector2(q[1], q[2])]
	assert_true(posts >= 6, "the lanes have their lamps, got %d posts" % posts)
	for id: String in stands:
		var far := 3.2 if tall.has(id) else 1.8
		var covers := false
		for at: Vector2 in stands[id]:
			for p in spots:
				# Down the screen is south-east; across it is north-east.
				var down := (at - p).dot(Vector2(1, -1).normalized())
				var across := (at - p).dot(Vector2(1, 1).normalized())
				covers = covers or (down > 0.3 and down < far and absf(across) < 0.5)
		assert_false(covers, "%s stands in front of the hero on the lane" % id)


## The skerries stand in the sea off the headland, clear of the surf's foot, and the
## swell breaks on every one of them.
func test_the_sea_stacks_stand_in_the_surf() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var skerries: Array = layout["ballywrack"]["skerries"]
	var zone := _load_zone()
	var tops := []
	tops.resize(skerries.size())
	tops.fill(-100.0)
	for node: Node in zone.find_children("BasaltRock*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for corner: Vector3 in mesh.get_faces():
			for i in range(skerries.size()):
				var off := Vector2(corner.x - skerries[i][0], -corner.z - skerries[i][1])
				if off.length() < float(skerries[i][2]):
					tops[i] = maxf(tops[i], corner.y)
	var sea := float(layout["sea"]["level"])
	for i in range(skerries.size()):
		assert_true(
			tops[i] > sea + 1.0 and tops[i] < sea + float(skerries[i][3]) + 1.0,
			"skerry %d should stand out of the sea, its top is at %.1f" % [i, tops[i]]
		)
	var bursts := zone.find_children("*skerry_*_Drops", "GPUParticles3D", true, false)
	assert_eq(bursts.size(), skerries.size(), "spray breaks on every skerry")
	zone.free()


## A wall you can see is a wall you can bump into, all along it.
func test_the_yard_walls_are_solid() -> void:
	var zone := _load_zone()
	var walls := zone.find_children("Wall_*", "StaticBody3D", true, false)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	assert_eq(walls.size(), layout["ballywrack"]["walls"].size(), "every wall in the layout")
	for wall: Node in walls:
		var seen: AABB = (wall.get_node("Mesh") as MeshInstance3D).get_aabb()
		seen = seen.merge((wall.get_node("Stones") as MeshInstance3D).get_aabb())
		var solid: Node = wall.find_children("*", "CollisionShape3D", true, false)[0]
		var long: float = ((solid as CollisionShape3D).shape as BoxShape3D).size.x
		assert_almost_eq(long, seen.size.x, 1.0, "%s is solid along its length" % wall.name)
		var over := maxf(seen.end.x - long * 0.5, -long * 0.5 - seen.position.x)
		assert_true(over < 0.12, "%s: stone hangs %.2f m past its body" % [wall.name, over])
	zone.free()


## The outcrops have no body of their own, so none may reach over ground he can walk on.
func test_no_outcrop_leans_over_the_floor() -> void:
	var zone := _load_zone()
	var map := await _ready_nav(zone, (zone.get_node("Markers/PlayerSpawn") as Marker3D).position)
	var rocks := zone.find_children("*_outcrop", "", true, false)
	assert_true(rocks.size() >= 15, "found the outcrops")
	for rock: Node in rocks:
		var body := rock.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var over := 0
		for p: Vector3 in body.mesh.get_faces():
			var at := body.global_transform * p
			var floor_at := NavigationServer3D.map_get_closest_point(map, at)
			var aside := Vector2(at.x - floor_at.x, at.z - floor_at.z).length()
			if aside < 0.1 and at.y - floor_at.y > 0.35:
				over += 1
		assert_eq(over, 0, "%s stands on the floor" % rock.name)
	zone.free()


## Nor has the cliff: its columns keep to the brink, and none comes up through the lanes.
func test_no_basalt_stands_on_the_walkable_floor() -> void:
	var zone := _load_zone()
	var map := await _ready_nav(zone, (zone.get_node("Markers/PlayerSpawn") as Marker3D).position)
	var rocks := zone.find_children("BasaltRock_*", "MeshInstance3D", true, false)
	assert_true(rocks.size() > 5, "found the cliff")
	var seen := {}
	var over := 0
	for rock: MeshInstance3D in rocks:
		for p: Vector3 in rock.mesh.get_faces():
			var key := Vector3i((p * 3.0).round())
			if seen.has(key):
				continue
			seen[key] = true
			var floor_at := NavigationServer3D.map_get_closest_point(map, p)
			var aside := Vector2(p.x - floor_at.x, p.z - floor_at.z).length()
			if aside < 0.05 and p.y - floor_at.y > -0.3:
				over += 1
	assert_eq(over, 0, "corners of columns on the floor people walk on")
	zone.free()
