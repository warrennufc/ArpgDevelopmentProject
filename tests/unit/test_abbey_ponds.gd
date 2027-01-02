extends "res://tests/test_case.gd"
## The stew ponds of the Thorn Abbey (tools/world/levels/abbey_ponds.gd): the drowned
## cells stand there, each sunk to a depth of its own, the causeway between the ponds is
## open and clear, and the ponds keep their own water and mist to themselves.

const ZONE := "res://scenes/zones/act3/thorn_abbey.tscn"
const WATER := 0.1
## The causeway's middle, walked from the pond shore to the briar way (plan metres).
const WAY: Array[Vector2] = [
	Vector2(150.6, 191.0), Vector2(151.4, 195.0), Vector2(151.4, 202.5), Vector2(150.4, 208.5)
]
## Nothing up-screen of the way may stand higher than this, this near to it.
const BAND := 2.0
const LOW := 0.9


func _zone() -> Node3D:
	var zone: Node3D = (load_once(ZONE) as PackedScene).instantiate()
	tree.root.add_child(zone)
	return zone


func _pieces(zone: Node3D) -> Array[Node]:
	return zone.get_node("Props").get_children().filter(
		func(n: Node) -> bool: return String(n.name).begins_with("Ponds_")
	)


## Every corner of a piece, in the zone.
func _corners(piece: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	var drawn := piece.get_node_or_null("Mesh") as MeshInstance3D
	if drawn == null and piece is MeshInstance3D:
		drawn = piece as MeshInstance3D
	if drawn == null:
		return out
	for s in range(drawn.mesh.get_surface_count()):
		var at: PackedVector3Array = drawn.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		out.append_array(drawn.global_transform * at)
	return out


func _off_way(p: Vector2) -> float:
	var out := INF
	for i in range(WAY.size() - 1):
		var near := Geometry2D.get_closest_point_to_segment(p, WAY[i], WAY[i + 1])
		out = minf(out, near.distance_to(p))
	return out


func test_the_row_has_gone_under_cell_by_cell() -> void:
	var zone := _zone()
	var heads := {}
	for id: String in ["sill", "open", "bow", "ridge"]:
		var cell := zone.get_node_or_null("Props/Ponds_Cell_" + id)
		assert_not_null(cell, "the cell '%s' stands in the pond" % id)
		if cell == null:
			continue
		var low := INF
		var high := -INF
		for p in _corners(cell):
			low = minf(low, p.y)
			high = maxf(high, p.y)
		assert_true(low < WATER - 0.6, "%s is sunk, its foot at %.1f m" % [id, low])
		heads[id] = high - WATER
	if heads.size() == 4:
		assert_true(heads["ridge"] < 2.0, "only a ridge shows, %.1f m" % heads["ridge"])
		assert_true(heads["open"] > 2.4, "the broken cell still reads, %.1f m" % heads["open"])
		assert_true(heads["bow"] > heads["ridge"] + 1.2, "the gable stands over the ridge")
	zone.free()


func test_nothing_stands_on_the_causeway_or_dark_behind_him() -> void:
	var zone := _zone()
	var seen := 0
	for piece in _pieces(zone):
		var worst := 0.0
		for p in _corners(piece):
			seen += 1
			var at := Vector2(p.x, -p.z)
			if at.y < 190.0 or at.y > 208.5 or p.y < WATER + LOW:
				continue
			# The side the camera looks at him from counts too: there it would hide him.
			if _off_way(at) < BAND:
				worst = maxf(worst, p.y)
		assert_eq(worst, 0.0, "%s stands over the way" % piece.name)
	assert_true(seen > 10000, "the ponds are dressed, %d corners" % seen)
	zone.free()


func test_he_can_walk_between_the_ponds_and_not_into_them() -> void:
	var zone := _zone()
	var map := zone.get_world_3d().navigation_map
	var ground := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var from := Vector3(149.0, 0.5, -186.5)
	var to := Vector3(150.0, 0.6, -210.5)
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_closest_point_owner(map, from) == ground:
			break
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	assert_true(path.size() > 1, "there is a way over the causeway")
	var long := 0.0
	for i in range(path.size() - 1):
		long += path[i].distance_to(path[i + 1])
	assert_true(long > 20.0 and long < 32.0, "it runs straight over, %.1f m" % long)
	if path.size() > 1:
		assert_true(path[path.size() - 1].distance_to(to) < 1.0, "and it gets there")
	for id: String in ["Cell_open", "Cell_ridge", "EelStage", "Cot"]:
		var at := (zone.get_node("Props/Ponds_" + id) as Node3D).global_position
		var near := NavigationServer3D.map_get_closest_point(map, at)
		near.y = at.y
		assert_true(near.distance_to(at) > 1.5, "%s stands where no path goes" % id)
	zone.free()


func test_the_ponds_keep_their_water_and_mist_to_themselves() -> void:
	var zone := _zone()
	var waters := {}
	for id: String in ["west_stew", "east_stew", "drowned_garth"]:
		var pool := zone.find_child("Pool_" + id, true, false) as MeshInstance3D
		waters[id] = pool.mesh.surface_get_material(0)
	assert_eq(waters["west_stew"], waters["east_stew"], "the two ponds share their water")
	assert_true(waters["west_stew"] != waters["drowned_garth"], "the cloister keeps its own")
	var mist := zone.get_node("Props/Ponds_Mist") as MeshInstance3D
	var arrays := mist.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var thick: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var most := 0.0
	for i in range(at.size()):
		if _off_way(Vector2(at[i].x, -at[i].z)) < 1.8:
			most = maxf(most, thick[i].r)
	assert_true(most < 0.05, "no mist lies on the causeway, %.2f" % most)
	zone.free()
