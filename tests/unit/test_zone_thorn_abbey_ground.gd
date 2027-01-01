extends "res://tests/test_case.gd"
## The ground of the Thorn Abbess's abbey, beyond the smoke test in
## test_zone_thorn_abbey.gd: nobody stands inside her thorn, no prop hides a pocket that
## holds the hero, and the lamps beside the way stand where they help him show.

const ZONE := "res://scenes/zones/act3/thorn_abbey.tscn"
const STAND_GROUND := preload("res://tools/world/levels/stand_ground.gd")
const ABBEY := preload("res://tools/world/levels/dress_abbey.gd")
const LAYOUT := "res://data/world/levels/act3/thorn_abbey.json"


func _load_zone() -> Node3D:
	var scene: PackedScene = load(ZONE)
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


func test_he_never_stands_inside_her_thorn() -> void:
	# QA on PR 345: her thickest canes came down on ground he could reach, and he stood in
	# them. Any of them between his shin and his head must be over ground he cannot take.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	for i in range(2):
		await tree.physics_frame  # or nothing is solid yet
	var space := zone.get_world_3d().direct_space_state
	var body := SphereShape3D.new()
	body.radius = 0.35
	var look := PhysicsShapeQueryParameters3D.new()
	look.shape = body
	var looked := 0
	var inside := {}
	for id in ["Briar_crown", "Briar_tower"]:
		var drawn := zone.get_node("Props/%s/Mesh" % id) as MeshInstance3D
		for k in range(drawn.mesh.get_surface_count()):
			var points: PackedVector3Array = drawn.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
			for i in range(0, points.size(), 5):
				var at := drawn.global_transform * points[i]
				var near := NavigationServer3D.map_get_closest_point(map, at)
				var high := at.y - near.y
				if high < 0.35 or high > 1.7:
					continue
				looked += 1
				if Vector2(near.x - at.x, near.z - at.z).length() > 0.05:
					continue
				look.transform.origin = Vector3(at.x, near.y + 1.0, at.z)
				if space.intersect_shape(look, 1).is_empty():
					inside[Vector2(snappedf(at.x, 0.3), snappedf(-at.z, 0.3))] = true
	assert_true(looked > 500, "there are low canes to look at, got %d" % looked)
	assert_true(inside.is_empty(), "he can stand in her thorn at %s" % [inside.keys()])
	zone.free()


func test_no_cane_passes_through_him() -> void:
	# A walk round the abbey found 183 briars and heaps of thicket with thin canes through
	# a hero at the edge of the walk. Every one of them is looked at here, the wood only:
	# leaves and petals may brush him. The builder keeps canes 0.35 m from his middle on a
	# grid of 0.25 m, so 0.25 m is asked for here.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var jobs := []  # [name, mesh, where]
	for n in zone.get_node("Props").get_children():
		if String(n.name).begins_with("Briar_"):
			var drawn := n.get_node("Mesh") as MeshInstance3D
			jobs.append([n.name, drawn.mesh, drawn.global_transform])
	var briars := jobs.size()
	for n in zone.find_children("Thicket*", "MultiMeshInstance3D", true, false):
		var heaps := (n as MultiMeshInstance3D).multimesh
		var row := heaps.buffer.size() / heaps.instance_count
		for i in range(heaps.instance_count):
			# Headless, get_instance_transform() answers with nothing.
			var q := heaps.buffer.slice(i * row, i * row + 12)
			var turn := Basis(
				Vector3(q[0], q[4], q[8]), Vector3(q[1], q[5], q[9]), Vector3(q[2], q[6], q[10])
			)
			var at := Transform3D(turn, Vector3(q[3], q[7], q[11]))
			if (
				NavigationServer3D.map_get_closest_point(map, at.origin).distance_to(at.origin)
				< 7.0
			):
				jobs.append(["%s#%d" % [n.name, i], heaps.mesh, at])
	var keep_off: Array = _layout()["keep_off"]
	var wood := {}
	var through := {}
	var low := 0
	for job in jobs:
		if not wood.has(job[1]):
			wood[job[1]] = STAND_GROUND.edges(job[1])
		for p: Vector3 in wood[job[1]]:
			var at: Vector3 = job[2] * p
			var near := NavigationServer3D.map_get_closest_point(map, at)
			var high := at.y - near.y
			if high < 0.35 or high > 1.75:
				continue
			low += 1
			# He can stand where the way is only kept off, though the navmesh has a hole there.
			var kept := keep_off.any(
				func(q: Array) -> bool:
					return Vector2(at.x - q[0], -at.z - q[1]).length() < float(q[2]) * 0.6
			)
			if kept or Vector2(near.x - at.x, near.z - at.z).length() < 0.25:
				through[job[0]] = Vector2(snappedf(at.x, 0.1), snappedf(-at.z, 0.1))
	assert_true(briars > 40 and jobs.size() > 400, "%d of %d are briars" % [briars, jobs.size()])
	assert_true(low > 10000, "there is thorn at his height, %d points" % low)
	assert_true(through.is_empty(), "%d pass through him: %s" % [through.size(), through])
	zone.free()


func test_no_heap_pokes_through_a_wall() -> void:
	# A lone cane of the thicket outside stood like a stick against the inside of a room.
	var zone := _load_zone()
	var rooms: Array = _layout()["abbey"]["walls"].filter(
		func(w: Dictionary) -> bool: return float(w["height"]) >= ABBEY.ROOM_WALL
	)
	var wood := {}
	var beside := 0
	var through := {}
	for n in zone.find_children("Thicket*", "MultiMeshInstance3D", true, false):
		var heaps := (n as MultiMeshInstance3D).multimesh
		for i in range(heaps.instance_count):
			var at := MultiMeshPlaces.transform_of(heaps, i)
			var root := Vector2(at.origin.x, -at.origin.z)
			for w: Dictionary in rooms:
				var from := Vector2(w["line"][0], w["line"][1])
				var to := Vector2(w["line"][2], w["line"][3])
				var near := Geometry2D.get_closest_point_to_segment(root, from, to)
				if near.distance_to(root) > ABBEY.HEAP_REACH:
					continue
				if not wood.has(heaps.mesh):
					wood[heaps.mesh] = STAND_GROUND.edges(heaps.mesh)
				beside += 1
				# Half a metre of grace: the wall is that thick, and its foot is uneven.
				var wall := [from, to, at.origin.y + float(w["height"]) - 0.5]
				if ABBEY._through(wall, wood[heaps.mesh], at) > 0:
					through["%s#%d" % [n.name, i]] = [w["id"], root.round()]
	assert_true(beside > 100, "heaps grow beside the rooms, %d" % beside)
	assert_true(through.is_empty(), "%d poke through: %s" % [through.size(), through])
	zone.free()


func test_what_counts_as_through_a_wall() -> void:
	# A wall 3 m high along x, a plant rooted a metre south of it.
	var wall := [Vector2(0, 0), Vector2(10, 0), 3.0]
	var root := Transform3D(Basis(), Vector3(5, 0, 1))
	var near := PackedVector3Array([Vector3(0, 1, 0), Vector3(0, 1, -0.9)])
	assert_eq(ABBEY._through(wall, near, root), 0, "it stays on its own side")
	var far := PackedVector3Array([Vector3(0, 1, -1.5), Vector3(0, 3.5, -1.5), Vector3(8, 1, -1.5)])
	assert_eq(ABBEY._through(wall, far, root), 1, "over the top and round the end are free")


func test_the_way_keeps_off_the_black_water() -> void:
	# On the run he was lost against the ponds, whose west shore the shortest way hugged.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var way := ZoneRoute.stations(map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit"), 1.0)
	assert_true(way.size() > 300, "there is a way through, %d m" % way.size())
	var closest := INF
	for pool: Dictionary in _layout()["pools"]:
		for at in way:
			for c: Array in pool["circles"]:
				var gap := Vector2(at.x, -at.z).distance_to(Vector2(c[0], c[1])) - float(c[2])
				closest = minf(closest, gap)
	assert_true(closest > 1.3, "the way stays %.1f m off the water" % closest)
	zone.free()


func test_no_pocket_behind_a_prop_holds_him() -> void:
	# A dodge must never land him where the only way out is narrower than he expects.
	var zone := _load_zone()
	for i in range(2):
		await tree.physics_frame
	var pockets := ZoneRoute.tight_pockets(zone, _layout())
	assert_true(pockets.is_empty(), "pockets: %s" % [pockets])
	zone.free()


func test_the_lamp_by_the_garden_gate_stands_behind_the_way() -> void:
	# Down the screen from him its glow lay over his body (Design on PR 345); up the
	# screen it lights the ground he is seen against. Up is (-x, -z) under this camera.
	var zone := _load_zone()
	var map: RID = await _ready_nav(zone)
	var path := NavigationServer3D.map_get_path(
		map, _marker(zone, "PlayerSpawn"), _marker(zone, "Exit"), true
	)
	var beside := 0
	for prop in _layout()["abbey"]["props"]:
		if prop[0] != "lantern_post":
			continue
		var at := Vector3(prop[1], 0, -float(prop[2]))
		for k in range(path.size() - 1):
			var near := Geometry3D.get_closest_point_to_segment(
				Vector3(at.x, path[k].y, at.z), path[k], path[k + 1]
			)
			var off := Vector2(at.x - near.x, at.z - near.z)
			if off.length() > 2.0:
				continue
			beside += 1
			assert_true(off.dot(Vector2(-1, -1)) > 0.0, "a lamp hides the way at %s" % near)
	assert_true(path.size() > 2, "there is a way through, %d lamps beside it" % beside)
	zone.free()


func test_no_loose_ring_hangs_in_the_open_church_door() -> void:
	## When the wall opens before the hero, the far arch's stones must not show inside its
	## broken core: whatever of them lies in the wall has no face toward the camera.
	var zone := _load_zone()
	await tree.physics_frame
	var wall := zone.get_node("Props/Wall_nave_south/Mesh") as MeshInstance3D
	var cut := []
	for w in _layout()["abbey"]["walls"]:
		cut = w["cuts"][0] if w["id"] == "nave_south" else cut
	var line_half := 22.0
	var near := signf(wall.global_basis.z.dot(Vector3(1, 1, 1)))
	var arrays := wall.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var far := 0
	var loose := 0
	for i in range(0, points.size(), 3):
		var at := (points[i] + points[i + 1] + points[i + 2]) / 3.0
		if absf(paint[i].a - 0.25) > 0.02 or absf(at.x - cut[0] + line_half) > cut[1] + 0.6:
			continue
		if at.z * near > -0.35 or at.y > cut[3] + 0.4:
			continue
		far += 1
		loose += 1 if normals[i].z * near > 0.7 else 0
	assert_true(far > 20, "the far arch's stones were found: %d" % far)
	assert_eq(loose, 0, "faces of the far arch inside the wall")
	zone.free()
