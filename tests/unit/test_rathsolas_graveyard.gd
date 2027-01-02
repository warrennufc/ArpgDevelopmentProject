extends "res://tests/test_case.gd"
## The graves of the cathedral close (tools/world/levels/city_graveyard.gd): the ledgers he
## fights on lie flush, everything that stands is off the floor and hides none of it from
## the camera, and the whole churchyard stays within its share of triangles.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
const MESH := "res://scenes/zones/act4/rathsolas/mesh_lm_graveyard.res"
const BUDGET := 30000
## The highest a ledger may rise out of the grass he walks on.
const FLUSH := 0.1
## From the south-east, 35 degrees down.
const TO_CAMERA := Vector3(0.579, 0.574, 0.579)


func test_it_stays_within_its_triangles() -> void:
	var count := _points().size() / 3
	assert_true(count > 8000, "the churchyard is built, %d triangles" % count)
	assert_true(count <= BUDGET, "%d triangles, at most %d" % [count, BUDGET])


func test_graves_lie_flush_or_stand_off_the_floor_and_hide_nothing() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)
	var close := zone.get_node("Props/LM_graveyard") as Node3D
	var seen := {}
	var on_floor := 0.0
	var where := Vector3.ZERO
	var hides := 0
	for local in _points():
		var p := close.global_transform * local
		var spot := Vector3i((p * 5.0).round())
		if seen.has(spot):
			continue
		seen[spot] = true
		var under := _floor_by(map, p)
		var up := p.y - under.y
		if _flat(p - under) < 0.3 and up > on_floor:
			on_floor = up
			where = p
		# The floor the camera would see through this point, were it not there.
		var behind := p - TO_CAMERA * (up / TO_CAMERA.y)
		if up > 1.0 and _flat(behind - _floor_by(map, behind)) < 0.05:
			hides += 1
	zone.free()
	assert_true(on_floor <= FLUSH, "%.2f m high on the floor at %s" % [on_floor, where])
	assert_eq(hides, 0, "spots of the graves that stand before walked ground")


func _points() -> PackedVector3Array:
	var mesh := load_once(MESH) as ArrayMesh
	var out := PackedVector3Array()
	for i in range(mesh.get_surface_count()):
		out.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return out


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


## The walkable point nearest on the plan, looked for at the floor's own height.
func _floor_by(map: RID, p: Vector3) -> Vector3:
	var at := Vector3(p.x, 3.5, p.z)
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
