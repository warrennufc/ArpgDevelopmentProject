extends "res://tests/test_case.gd"
## The fallen bell tower and its bell (tools/world/levels/city_bell_tower.gd): nothing of
## them stands or hangs where he walks, they hide no fight from the camera, the bell keeps
## inside its collider, and both stay within their share of triangles.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
const TOWER := "res://scenes/zones/act4/rathsolas/mesh_lm_bell_tower_ruin.res"
const BELL := "res://scenes/zones/act4/rathsolas/mesh_lm_fallen_bell.res"
const TOWER_AT := Vector2(228, 243)
const BELL_ROUND := 1.6
const BUDGET := 35000
## What he steps over without a thought.
const UNDERFOOT := 0.2
## From the south-east, 35 degrees down.
const TO_CAMERA := Vector3(0.579, 0.574, 0.579)


func test_they_stay_within_their_triangles() -> void:
	var count := 0
	for path: String in [TOWER, BELL]:
		count += _points(path).size() / 3
	assert_true(count > 8000, "the tower and the bell are built, %d triangles" % count)
	assert_true(count <= BUDGET, "%d triangles, at most %d" % [count, BUDGET])


func test_the_bell_keeps_inside_its_collider() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)
	var bell := zone.get_node("Props/LM_fallen_bell") as Node3D
	var widest := 0.0
	var highest := 0.0
	for p in _points(BELL):
		highest = maxf(highest, p.y)
		var out := _flat(p)
		if out > widest:
			var at := bell.global_transform * p
			if at.y - _floor_by(map, at).y > UNDERFOOT:
				widest = out
	zone.free()
	assert_true(widest <= BELL_ROUND, "the bell reaches %.2f m from its middle" % widest)
	assert_true(highest <= 2.3, "the bell stands %.2f m high" % highest)
	assert_true(highest >= 1.8, "the bell stands over him, %.2f m" % highest)


func test_nothing_of_the_tower_stands_on_the_floor_or_hides_it() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)
	var tower := zone.get_node("Props/LM_bell_tower_ruin") as Node3D
	assert_true(
		Vector2(tower.position.x, -tower.position.z).distance_to(TOWER_AT) < 0.01, "it is there"
	)
	var seen := {}
	var on_floor := 0.0
	var hides := 0
	for local in _points(TOWER):
		var p := tower.global_transform * local
		var spot := Vector3i((p * 4.0).round())
		if seen.has(spot):
			continue
		seen[spot] = true
		var under := _floor_by(map, p)
		if _flat(p - under) < 0.35:
			on_floor = maxf(on_floor, p.y - under.y)
		# The floor the camera would see through this point, were it not there.
		var behind := p
		for i in range(4):
			var ground := _floor_by(map, behind).y
			behind = p - TO_CAMERA * ((p.y - ground) / TO_CAMERA.y)
		if p.y - under.y > 1.0 and _flat(behind - _floor_by(map, behind)) < 0.05:
			hides += 1
	assert_true(on_floor <= UNDERFOOT, "something stands %.2f m high on the floor" % on_floor)
	assert_eq(hides, 0, "spots of the tower that stand before walked ground")
	zone.free()


func _points(path: String) -> PackedVector3Array:
	var mesh := load_once(path) as ArrayMesh
	var out := PackedVector3Array()
	for i in range(mesh.get_surface_count()):
		out.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return out


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


## The walkable point nearest on the plan, looked for at the floor's own height.
func _floor_by(map: RID, p: Vector3) -> Vector3:
	var at := Vector3(p.x, 2.8, p.z)
	for i in range(3):
		at.y = NavigationServer3D.map_get_closest_point(map, at).y
	return NavigationServer3D.map_get_closest_point(map, at)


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
