extends "res://tests/test_case.gd"
## Slieve Morne's two arrival landmarks, the march stones by the spawn and the
## gallowglass's grave on the booley green: they stand tall enough to be seen and light
## enough to draw, they never come between the camera and the hero on his way, and no
## path leads into them. Nor does the road drawn on behind the spawn open new ground.

const ZONE := "res://scenes/zones/act2/slieve_morne.tscn"
## Node, least height in metres of what stands there, most triangles.
const LANDMARKS := [["LM_march_stones", 4.0, 12000], ["LM_grave_cairn", 3.4, 12000]]
## Heights on the hero that must stay in view: shin, belt, head.
const BODY := [0.3, 1.0, 1.7]
const STEP := 0.5
## Plan points down the middle of the road drawn on past its start.
const BEHIND: Array[Vector2] = [Vector2(130.7, -6), Vector2(131.1, -10), Vector2(131.5, -14)]


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _ready_nav(zone: Node3D) -> RID:
	var map := zone.get_world_3d().navigation_map
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, spawn) != Vector3.ZERO:
				break
	return map


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_both_landmarks_stand() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	for want: Array in LANDMARKS:
		var mark := zone.get_node_or_null("Props/%s" % want[0]) as Node3D
		assert_not_null(mark, "%s stands in the zone" % want[0])
		if mark == null:
			continue
		var top := -INF
		var triangles := 0
		for n in mark.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			top = maxf(top, (mi.global_transform * mi.mesh.get_aabb()).end.y)
			triangles += mi.mesh.get_faces().size() / 3
		var tall := top - mark.global_position.y
		assert_true(tall > want[1], "%s is %.1f m tall" % [want[0], tall])
		assert_true(
			triangles > 500 and triangles <= want[2], "%s: %d triangles" % [want[0], triangles]
		)
	zone.free()


func test_they_never_hide_the_hero_on_his_way() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var way := NavigationServer3D.map_get_path(map, spawn, exit, true)
	var sight := ZoneSight.new(zone)
	var ours := []
	for want: Array in LANDMARKS:
		ours.append(zone.get_node("Props/%s" % want[0]))
	sight.walls = sight.walls.filter(
		func(w: Array) -> bool:
			return ours.any(func(mark: Node) -> bool: return mark.is_ancestor_of(w[3]))
	)
	assert_true(sight.walls.size() >= 6, "their meshes are looked through")
	# Behind the tall slab the same look does meet stone, so an empty result means something.
	var behind := (ours[0] as Node3D).global_position - ZoneSight.TO_CAMERA * Vector3(1.5, 0, 1.5)
	assert_not_null(sight.blocker(behind + Vector3.UP), "the slab covers what is behind it")
	var looked := 0
	for i in range(way.size() - 1):
		var steps := maxi(1, int(way[i].distance_to(way[i + 1]) / STEP))
		for k in range(steps):
			var at := way[i].lerp(way[i + 1], float(k) / steps)
			for up: float in BODY:
				var wall := sight.blocker(at + Vector3.UP * up)
				assert_true(wall == null, "%s covers the hero at %s" % [wall, at])
			looked += 1
	assert_true(looked > 600, "the whole way was looked along, %d looks" % looked)
	zone.free()


func test_no_path_leads_into_them() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	for want: Array in LANDMARKS:
		var shapes := zone.get_node("Props/%s" % want[0]).find_children(
			"*", "CollisionShape3D", true, false
		)
		assert_true(shapes.size() >= 1, "%s is solid" % want[0])
		for n in shapes:
			var shape := n as CollisionShape3D
			var at := shape.global_position
			var near := NavigationServer3D.map_get_closest_point(map, Vector3(at.x, 0, at.z))
			var r: float = (shape.shape as CylinderShape3D).radius
			assert_true(
				_flat(at, near) > r, "the navmesh comes %.2f m near %s" % [_flat(at, near), at]
			)
	zone.free()


func test_the_road_behind_the_spawn_is_only_drawn() -> void:
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var grass := MultiMeshPlaces.in_world(zone, "Plants*")
	assert_true(grass.size() > 1000, "the grass was found, %d tufts" % grass.size())
	for q in BEHIND:
		var at := Vector3(q.x, 0, -q.y)
		var near := NavigationServer3D.map_get_closest_point(map, at)
		assert_true(-near.z > -5.0, "the walk still ends at the entrance, not at %s" % near)
		for tuft in grass:
			assert_true(_flat(tuft, at) > 1.5, "grass grows on the road at %s" % tuft)
	zone.free()
