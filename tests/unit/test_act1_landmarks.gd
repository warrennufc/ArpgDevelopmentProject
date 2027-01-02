extends "res://tests/test_case.gd"
## The great pieces beside and over the way in Ballywrack and the Wrack Mother's lair: the
## gate on the beacon stair, the whales, the ship on the slip, the door of wreck and the
## nest (tools/world/levels/beacon_gate.gd, ballywrack_stair.gd and the lair_*.gd chain).

const TOWN := "res://scenes/zones/act1/ballywrack.tscn"
const LAIR := "res://scenes/zones/act1/wrack_mothers_lair.tscn"
## Between his shin and the top of his head nothing may cross the way.
const SHIN := 0.5
const HEAD := 2.2
const SHOULDER := 0.3
const STEP := 0.25
## What one prop may take of a view's 1.4 million.
const MOST_TRIANGLES := 60000


func _load_zone(path: String) -> Node3D:
	var zone := (load_once(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	return zone


func _way(zone: Node3D) -> PackedVector3Array:
	var map := zone.get_world_3d().navigation_map
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var exit: Vector3 = zone.get_node("Markers/Exit").global_position
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == region:
				break
	return NavigationServer3D.map_get_path(map, spawn, exit, true)


func _named(zone: Node3D, kinds: Array) -> Array[Node]:
	return zone.get_node("Props").get_children().filter(
		func(n: Node) -> bool: return kinds.any(func(k: String) -> bool: return n.name.ends_with(k))
	)


## Places on the way where a drawn piece passes through him.
func _in_his_way(piece: Node, way: PackedVector3Array) -> Array[String]:
	var out: Array[String] = []
	var drawn := piece.get_node("Mesh") as MeshInstance3D
	var shape := drawn.mesh.generate_triangle_mesh()
	var into := drawn.global_transform.affine_inverse()
	var box := (drawn.global_transform * drawn.get_aabb()).grow(1.0)
	for i in range(way.size() - 1):
		var steps := maxi(1, ceili(way[i].distance_to(way[i + 1]) / STEP))
		for k in range(steps):
			var at := way[i].lerp(way[i + 1], float(k) / steps)
			if not box.has_point(at + Vector3.UP):
				continue
			for a in range(4):
				var side := at + Vector3(SHOULDER, 0, 0).rotated(Vector3.UP, a * PI / 2.0)
				var low := into * (side + Vector3.UP * SHIN)
				var high := into * (side + Vector3.UP * HEAD)
				if shape.intersect_segment(low, high) or shape.intersect_segment(high, low):
					out.append("%s at %.1v" % [piece.name, at])
					break
	return out


func test_nothing_strikes_him_on_the_way() -> void:
	## He goes under the gate's arch, past the ribs and through the door of wreck.
	for q: Array in [
		[TOWN, ["LM_stair_gate", "_empty_grave"], 4],
		[
			LAIR,
			[
				"LM_stair_gate",
				"_whale",
				"_whale_skull",
				"_rib_stubs",
				"_wreck_door",
				"_wreck_door_low",
				"_slip_hull",
				"_nest_wall",
				"_nest_sail",
				"_nest_prow",
				"_nest_stern",
				"_nest_legs"
			],
			16
		],
	]:
		var zone := _load_zone(q[0])
		var way: PackedVector3Array = await _way(zone)
		assert_true(way.size() > 2, "there is a way through %s" % zone.name)
		var pieces := _named(zone, q[1])
		assert_eq(pieces.size(), q[2], "the great pieces of %s" % zone.name)
		for piece in pieces:
			var struck := _in_his_way(piece, way)
			assert_true(struck.is_empty(), "%d places: %s" % [struck.size(), struck.slice(0, 3)])
		zone.free()


func test_the_gate_on_the_beacon_stair_is_one_gate() -> void:
	## It stands at the stair's head in town and at its foot in the lair: the same size, hung
	## with two lanterns, and solid either side of an open way.
	var tall: Array[float] = []
	for path: String in [TOWN, LAIR]:
		var zone := _load_zone(path)
		await tree.physics_frame
		await tree.physics_frame
		var gate := zone.get_node("Props/LM_stair_gate") as Node3D
		tall.append((gate.get_node("Mesh") as MeshInstance3D).get_aabb().end.y)
		var lamps := zone.get_node("Lights").get_children().filter(
			func(n: Node) -> bool: return String(n.get_meta("why", "")).begins_with("stair lantern")
		)
		assert_eq(lamps.size(), 2, "lanterns lit on the gate in %s" % zone.name)
		var solid := gate.find_children("*", "CollisionShape3D", true, false)
		assert_eq(solid.size(), 7, "two posts and the wreckage either side in %s" % zone.name)
		# The markers stand on the zone's side of it: walk on, out between the two posts.
		var post := [solid[0] as CollisionShape3D, solid[3] as CollisionShape3D]
		var mid: Vector3 = (post[0].global_position + post[1].global_position) * 0.5
		mid.y -= (post[0].shape as CylinderShape3D).height * 0.5
		var mark := "PlayerSpawn" if path == LAIR else "Exit"
		var from := (zone.get_node("Markers/" + mark) as Node3D).global_position
		var out := PackedVector3Array([from, mid + from.direction_to(mid)])
		var struck := _in_his_way(gate, out)
		assert_true(struck.is_empty(), "%d places: %s" % [struck.size(), struck.slice(0, 3)])
		zone.free()
	assert_almost_eq(tall[0], tall[1], 0.3, "as tall at the foot of the stair as at its head")


func test_no_great_piece_is_too_heavy() -> void:
	for path: String in [TOWN, LAIR]:
		var zone := _load_zone(path)
		for piece in zone.get_node("Props").get_children():
			var drawn := piece.get_node_or_null("Mesh") as MeshInstance3D
			if drawn == null:
				continue
			var faces := drawn.mesh.get_faces().size() / 3
			assert_true(faces < MOST_TRIANGLES, "%s takes %d triangles" % [piece.name, faces])
		zone.free()
