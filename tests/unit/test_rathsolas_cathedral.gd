extends "res://tests/test_case.gd"
## The cathedral of Rathsolas and its round tower (tools/world/levels/city_cathedral.gd).
## They stand at the head of the close, where a pack is fought: no stone of them may lie or
## hang where he walks, nor stand between that floor and the camera, and they keep to their
## share of triangles.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
const PIECES: Array[String] = ["LM_cathedral", "LM_round_tower"]
## The most triangles the two may have together.
const BUDGET := 45000
## How high each may stand over its own ground: as high as the first rough one did.
const TOPS := {"LM_cathedral": 19.95, "LM_round_tower": 25.65}
const OFF_THE_FLOOR := 0.4
## Metres of ground, toward the north-west, that one metre of height hides from the camera.
const HIDES := 1.428


func test_they_keep_to_their_triangles() -> void:
	var zone := _zone()
	var count := 0
	for piece in PIECES:
		var faces := _mesh(zone, piece).get_faces().size() / 3
		assert_true(faces > 2000, "%s is the modelled one, not its stand-in: %d" % [piece, faces])
		count += faces
	assert_true(count <= BUDGET, "%d triangles, at most %d" % [count, BUDGET])
	zone.free()


func test_they_stand_no_higher_than_before() -> void:
	var zone := _zone()
	for piece in PIECES:
		var top := _mesh(zone, piece).get_aabb().end.y
		assert_true(top <= TOPS[piece], "%s rises %.2f m, at most %.2f" % [piece, top, TOPS[piece]])
	zone.free()


func test_they_bring_no_lights() -> void:
	## The embers inside are painted surfaces: the zone has no light to spare for them.
	var zone := _zone()
	for piece in PIECES:
		var node := zone.get_node("Props/" + piece)
		assert_eq(node.find_children("*", "Light3D", true, false).size(), 0, piece)
	zone.free()


func test_he_walks_past_them_and_the_camera_sees_him() -> void:
	var zone := _zone()
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)
	for piece in PIECES:
		var node := zone.get_node("Props/" + piece) as Node3D
		var tops := _tops(_mesh(zone, piece), node.position)
		var nearest := INF
		var hidden := 0
		for cell: Vector3 in tops.values():
			nearest = minf(nearest, _to_floor(map, Vector2(cell.x, -cell.z)))
			var high := cell.y - node.position.y - 0.5
			var back := 1.0
			while back < high * HIDES:
				var at := Vector2(cell.x, -cell.z) + Vector2(-1, 1).normalized() * back
				hidden += 1 if _to_floor(map, at) < 0.05 else 0
				back += 1.0
		assert_true(nearest >= OFF_THE_FLOOR, "%s is %.2f m from the floor" % [piece, nearest])
		assert_eq(hidden, 0, "%s hides floor at so many places:" % piece)
	zone.free()


func _zone() -> Node3D:
	return (load_once(ZONE) as PackedScene).instantiate() as Node3D


func _mesh(zone: Node3D, piece: String) -> Mesh:
	var found := zone.get_node("Props/" + piece).find_children("*", "MeshInstance3D", true, false)
	return (found[0] as MeshInstance3D).mesh


func _tops(mesh: Mesh, at: Vector3) -> Dictionary:
	## The highest corner of the mesh in every half metre of the plan, in the zone's space.
	var out := {}
	for v: Vector3 in mesh.get_faces():
		var key := Vector2i(roundi(v.x * 2.0), roundi(v.z * 2.0))
		if not out.has(key) or (out[key] as Vector3).y < v.y + at.y:
			out[key] = v + at
	return out


func _ready_map(zone: Node3D) -> RID:
	## The zone's ground joins the map a few physics frames after it enters the tree.
	var map := zone.get_world_3d().navigation_map
	var spawn := zone.get_tree().get_first_node_in_group("zone_waypoint") as Node3D
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, spawn.global_position) != Vector3.ZERO:
				break
	return map


func _to_floor(map: RID, at: Vector2) -> float:
	## Metres on the plan from a plan point (x east, y north) to the nearest walkable ground.
	var ground := Vector3(at.x, 3.5, -at.y)
	for i in range(2):  # at the floor's own height, or a slope would pull the point aside
		var level := Vector3(at.x, ground.y, -at.y)
		ground = NavigationServer3D.map_get_closest_point(map, level)
	return Vector2(ground.x, -ground.z).distance_to(at)
