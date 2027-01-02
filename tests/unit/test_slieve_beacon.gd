extends "res://tests/test_case.gd"
## The court's works round the cold beacon on Slieve Morne (slieve_beacon.gd): what they
## are laid on, that they stay off the ground the hero walks, and that the gate is open.

const ZONE := "res://scenes/zones/act2/slieve_morne.tscn"
const GATE := Vector2(160.0, 264.0)
## Half the gap the toll gate must leave open, metres.
const HALF_GAP := 1.6
## Most triangles each may draw. The wall is ninety metres long and never all in view.
const MOST := {"beacon_tower": 35000, "fuel_crib": 12000, "watch_hut": 12000, "toll_wall": 24000}


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _corners(zone: Node3D, path: String) -> PackedVector3Array:
	## Every triangle corner of a mesh, in the world.
	var mi := zone.get_node("Props/" + path) as MeshInstance3D
	return mi.global_transform * mi.mesh.get_faces()


func _ground(zone: Node3D, at: Vector3) -> float:
	## The terrain's own collider, whatever stands on it.
	var from := Vector3(at.x, 80.0, at.z)
	var ask := PhysicsRayQueryParameters3D.create(from, Vector3(at.x, -40.0, at.z), 1)
	var skip: Array[RID] = []
	for k in range(8):
		ask.exclude = skip
		var hit := zone.get_world_3d().direct_space_state.intersect_ray(ask)
		if hit.is_empty():
			return NAN
		if hit["collider"] == zone.get_node("Collision/Ground"):
			return hit["position"].y
		skip.append(hit["rid"])
	return NAN


func _ready_nav(zone: Node3D, at: Vector3) -> RID:
	var map := zone.get_world_3d().navigation_map
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, at) != Vector3.ZERO:
				break
	return map


func _seen_up(points: PackedVector3Array) -> float:
	## How high in the picture the middle of these points is drawn.
	var mid := Vector3.ZERO
	for v in points:
		mid += v / points.size()
	return mid.dot(Vector3(-0.408, 0.816, -0.408))


func _off_walk(map: RID, at: Vector3) -> float:
	var near := NavigationServer3D.map_get_closest_point(map, at)
	return Vector2(at.x - near.x, at.z - near.z).length()


func test_each_is_light_enough() -> void:
	var zone := _load_zone()
	for id: String in MOST:
		var count := 0
		for n in zone.get_node("Props/LM_" + id).find_children("*", "MeshInstance3D", true, false):
			count += (n as MeshInstance3D).mesh.get_faces().size() / 3
		print("  %s: %d triangles" % [id, count])
		assert_true(count > 500 and count <= MOST[id], "%s draws %d triangles" % [id, count])
	zone.free()


func test_the_gate_stands_open() -> void:
	## Nothing of the wall, the piers or the chain may rise in the 3.2 m gap.
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var tall := 0.0
	for part: String in ["Mesh", "Stones", "Iron", "Wood"]:
		for v in _corners(zone, "LM_toll_wall/" + part):
			if absf(v.x - GATE.x) < HALF_GAP and absf(v.z + GATE.y) < 5.5:
				var up := v.y - _ground(zone, v)
				tall = maxf(tall, up)
	assert_true(tall < 0.25, "something stands %.2f m high in the gate" % tall)
	zone.free()


func test_the_toll_wall_rests_on_its_own_ground() -> void:
	## Every metre of wall reaches down to the ground, and none of it stands where the
	## hero walks.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	var lowest := {}
	var highest := {}
	for v in _corners(zone, "LM_toll_wall/Stones"):
		var m := floori(v.x)
		var up := v.y - _ground(zone, v)
		lowest[m] = minf(lowest.get(m, INF), up)
		highest[m] = maxf(highest.get(m, -INF), up)
		if up > 0.3:
			var off := _off_walk(map, v)
			assert_true(off > 0.05, "wall stone on walked ground at (%.1f, %.1f)" % [v.x, -v.z])
			if off <= 0.05:
				break
	assert_true(lowest.size() > 40, "the wall runs on, got %d m of it" % lowest.size())
	# A metre at the very end may hold no more than a stone's corner.
	lowest.erase(lowest.keys().min())
	lowest.erase(lowest.keys().max())
	for m: int in lowest:
		assert_true(lowest[m] < 0.1, "the wall floats %.2f m at x %d" % [lowest[m], m])
	var heights := highest.values()
	heights.sort()
	assert_true(heights[-4] - heights[4] > 0.5, "its top is uneven")
	zone.free()


func test_the_gate_leaf_and_the_chain_are_off_the_road() -> void:
	## The leaf leans on the eastern pier at a slant and the chain lies by the western one.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	for part: String in ["Wood", "Iron"]:
		var least := INF
		for v in _corners(zone, "LM_toll_wall/" + part):
			least = minf(least, _off_walk(map, v))
			assert_true(absf(v.x - GATE.x) > HALF_GAP, "%s in the gap at %s" % [part, v])
		assert_true(least > 0.05, "%s of the gate lies on walked ground" % part)
	var box := AABB(_corners(zone, "LM_toll_wall/Wood")[0], Vector3.ZERO)
	for v in _corners(zone, "LM_toll_wall/Wood"):
		box = box.expand(v)
	assert_true(box.position.x > GATE.x, "the leaf is at the eastern pier")
	assert_true(box.size.y > 1.2, "it stands up, %.1f m high" % box.size.y)
	zone.free()


func test_the_lamp_hangs_where_its_light_is() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	var glass := AABB(_corners(zone, "LM_toll_wall/Lantern")[0], Vector3.ZERO)
	for v in _corners(zone, "LM_toll_wall/Lantern"):
		glass = glass.expand(v)
	var iron := INF  # how near the bracket comes to the western pier
	for v in _corners(zone, "LM_toll_wall/Bracket"):
		iron = minf(iron, absf(v.x - (GATE.x - 2.6)))
	assert_true(iron < 0.3, "the bracket reaches the pier, %.2f m short" % iron)
	var near := INF
	for n in zone.find_children("*", "OmniLight3D", true, false):
		near = minf(near, (n as Node3D).global_position.distance_to(glass.get_center()))
	assert_true(near < 0.35, "the lantern's light is %.2f m from its glass" % near)
	zone.free()


func test_the_eyes_look_out_of_the_dark_door() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	var hut := zone.get_node("Props/LM_watch_hut") as Node3D
	var eyes := _corners(zone, "LM_watch_hut/SluaghEyes")
	var sight := ZoneSight.new(zone)
	assert_true(sight.walls.size() > 20, "the props' meshes are there")
	for v in eyes:
		var at := hut.to_local(v)
		assert_true(at.x > -2.8 and at.x < -2.3, "the eyes are in the west wall, got %s" % at)
		assert_true(absf(at.z) < 0.45 and at.y > 1.0 and at.y < 1.65, "in the doorway, got %s" % at)
	var half := eyes.size() / 2
	var level := _seen_up(eyes.slice(0, half)) - _seen_up(eyes.slice(half))
	assert_almost_eq(level, 0.0, 0.01, "the eyes lie level in the picture")
	# The camera looks in over the broken corner and sees both of them.
	var stones := TriangleMesh.new()
	stones.create_from_faces(_corners(zone, "LM_watch_hut/Stones"))
	for side: float in [-0.056, 0.056]:
		var from := hut.to_global(Vector3(-2.52 + side, 1.37, -side))
		var hit := stones.intersect_ray(from, ZoneSight.TO_CAMERA)
		assert_true(hit.is_empty(), "a wall hides an eye from the camera: %s" % hit)
	zone.free()


func test_the_works_keep_to_their_ground() -> void:
	## Tower, crib and hut: what the hero could run into is inside their colliders.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone, zone.get_node("Markers/PlayerSpawn").global_position)
	for id: String in ["beacon_tower", "fuel_crib", "watch_hut"]:
		var node := zone.get_node("Props/LM_" + id) as Node3D
		var low := INF
		for n in node.find_children("*", "MeshInstance3D", true, false):
			for v in _corners(zone, "LM_%s/%s" % [id, n.name]):
				var up := v.y - _ground(zone, v)
				low = minf(low, up)
				if up > 0.35 and up < 2.0 and _off_walk(map, v) < 0.05:
					assert_true(false, "%s of %s stands on walked ground at %s" % [n.name, id, v])
					break
		assert_true(low < 0.0, "%s goes into the ground, got %.2f" % [id, low])
	zone.free()


func test_the_cloth_hangs_clear_of_the_tower() -> void:
	## The black cloth is beside the door: it neither covers it nor sinks into the wall.
	var zone := _load_zone()
	await tree.physics_frame
	var tower := zone.get_node("Props/LM_beacon_tower") as Node3D
	var stones := TriangleMesh.new()
	stones.create_from_faces(_corners(zone, "LM_beacon_tower/Stones"))
	var hidden := 0
	var all := 0
	var over := 0
	for v in _corners(zone, "LM_beacon_tower/Cloth"):
		var at := tower.to_local(v)
		if at.y > 7.0:
			continue  # the pennon
		all += 1
		if absf(at.x) < 0.85 and at.y < 3.2:
			over += 1
		if not stones.intersect_ray(v + ZoneSight.TO_CAMERA * 0.01, ZoneSight.TO_CAMERA).is_empty():
			hidden += 1
	assert_true(all > 500, "the cloth is there")
	assert_eq(over, 0, "the cloth hangs over the door")
	assert_true(hidden < all * 0.06, "%d of %d points are inside the wall" % [hidden, all])
	zone.free()
