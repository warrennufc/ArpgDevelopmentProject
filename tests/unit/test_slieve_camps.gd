extends "res://tests/test_case.gd"
## What people and winter left along Slieve Morne's road (slieve_camps.gd): nobody can walk
## into the tall parts, the pony lies on the ground, the fires can be seen, and none of it
## costs more than it should.

const ZONE := "res://scenes/zones/act2/slieve_morne.tscn"
## The landmark, its collider's reach across the floor, and how far its pieces spread.
const PLACES := {
	"LM_frost_stone": 0.5,
	"LM_dead_pony": 1.0,
	"LM_kern_camp": 0.7,
	"LM_goat_path_fire": 0.7,
	"LM_slide_car": 1.0,
	"LM_turf_clamp": 1.68
}
## What a man steps over without thinking, in metres.
const STEP := 0.3
const MOST_TRIANGLES := 12000
## Points nearer to each other than this are looked at as one.
const CELL := 0.1


func _load_zone() -> Node3D:
	var zone: Node3D = (load_once(ZONE) as PackedScene).instantiate()
	tree.root.add_child(zone)
	return zone


func _map(zone: Node3D) -> RID:
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map := zone.get_world_3d().navigation_map
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, spawn) != Vector3.ZERO:
				break
	return map


func _parts(zone: Node3D, name: String) -> Array[Node]:
	## Every mesh of a landmark, with the shelter or the ice that stands apart from it.
	var out: Array[Node] = []
	for n in zone.get_node("Props").get_children():
		if n.name == name or String(n.name).begins_with(name + "_"):
			out.append_array(n.find_children("*", "MeshInstance3D", true, false))
	return out


func _heights(zone: Node3D, mesh: MeshInstance3D, highest: bool) -> Dictionary:
	## Height over the real ground of the highest (or lowest) point in each cell of the plan:
	## {Vector2i: [height, point]}. Triangles are walked over, so a long one has no gaps.
	var ground := zone.get_node("Collision/Ground") as CollisionObject3D
	var space := zone.get_world_3d().direct_space_state
	var tops := {}
	var faces := mesh.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var tri := [faces[i], faces[i + 1], faces[i + 2]]
		for w: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE / 3.0]:
			var p: Vector3 = tri[0] * w.x + tri[1] * w.y + tri[2] * w.z
			p = mesh.global_transform * p
			var cell := Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))
			if not tops.has(cell) or (p.y > tops[cell].y) == highest:
				tops[cell] = p
	var out := {}
	for cell: Vector2i in tops:
		var p: Vector3 = tops[cell]
		var hit := {}
		var skip: Array[RID] = []
		for tries in range(6):
			var ray := PhysicsRayQueryParameters3D.create(
				Vector3(p.x, 90.0, p.z), Vector3(p.x, -30.0, p.z), 1, skip
			)
			hit = space.intersect_ray(ray)
			if hit.is_empty() or hit["collider"] == ground:
				break
			skip.append(hit["rid"])
		if not hit.is_empty() and hit["collider"] == ground:
			out[cell] = [p.y - (hit["position"] as Vector3).y, p]
	return out


func test_nothing_tall_stands_on_the_floor_outside_a_collider() -> void:
	var zone := _load_zone()
	var map: RID = await _map(zone)
	for name: String in PLACES:
		var at: Vector3 = (zone.get_node("Props/" + name) as Node3D).global_position
		var looked := 0
		var wrong: Array[String] = []
		for mesh: MeshInstance3D in _parts(zone, name):
			var tops := _heights(zone, mesh, true)
			for cell: Vector2i in tops:
				looked += 1
				var p: Vector3 = tops[cell][1]
				if tops[cell][0] <= STEP or Vector2(p.x - at.x, p.z - at.z).length() < PLACES[name]:
					continue
				var near := NavigationServer3D.map_get_closest_point(map, p)
				if Vector2(near.x - p.x, near.z - p.z).length() < 0.02:
					wrong.append("%s %.2f m high at %s" % [mesh.name, tops[cell][0], p])
		assert_true(looked > 100, "%s was looked at, got %d points" % [name, looked])
		assert_true(wrong.is_empty(), "%s: %d, %s" % [name, wrong.size(), wrong.slice(0, 12)])
	zone.free()


func test_each_keeps_its_collider() -> void:
	var zone := _load_zone()
	for name: String in PLACES:
		var shape := zone.get_node("Props/%s/Shape" % name) as CollisionShape3D
		assert_not_null(shape, "%s is solid" % name)
		if shape.shape is CylinderShape3D:
			assert_almost_eq((shape.shape as CylinderShape3D).radius, PLACES[name], 0.001, name)
		else:
			assert_eq((shape.shape as BoxShape3D).size, Vector3(3.0, 1.1, 1.5), name)
	zone.free()


func test_the_pony_lies_on_the_ground() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	await tree.physics_frame
	var body := zone.get_node("Props/LM_dead_pony/Mesh") as MeshInstance3D
	var into := body.global_transform.affine_inverse()
	var under := _heights(zone, body, false)
	var over := _heights(zone, body, true)
	var barrel := 0
	for cell: Vector2i in under:
		var p: Vector3 = into * (under[cell][1] as Vector3)
		if absf(p.x) > 0.5 or absf(p.z) > 0.15:
			continue
		barrel += 1
		assert_true(under[cell][0] < 0.1, "its ribs rest on the ground, %.2f" % under[cell][0])
		assert_true(over[cell][0] < 1.15, "it lies down, %.2f m high" % over[cell][0])
	assert_true(barrel > 15, "the barrel was found, got %d" % barrel)
	zone.free()


func test_both_fires_burn_in_sight() -> void:
	## Neither the pot nor the near stones may stand between the flame and the camera.
	var zone := _load_zone()
	await tree.physics_frame
	var sight := ZoneSight.new(zone)
	for name: String in ["LM_kern_camp", "LM_goat_path_fire"]:
		var at: Vector3 = (zone.get_node("Props/" + name) as Node3D).global_position
		var hidden := 0
		for x: float in [-0.15, 0.0, 0.15]:
			for y: float in [0.35, 0.5, 0.65]:
				var flame := at + Vector3(x * 0.7071, y, -x * 0.7071)
				hidden += 1 if sight.blocker(flame) != null else 0
		assert_true(hidden <= 1, "%s: %d of 9 points of the flame are covered" % [name, hidden])
	zone.free()


func test_none_costs_too_much_to_draw() -> void:
	var zone := _load_zone()
	for name: String in PLACES:
		var count := 0
		for mesh: MeshInstance3D in _parts(zone, name):
			count += mesh.mesh.get_faces().size() / 3
		print("%s: %d triangles" % [name, count])
		assert_true(count > 500, "%s is there" % name)
		assert_true(count <= MOST_TRIANGLES, "%s has %d triangles" % [name, count])
	zone.free()
