extends "res://tests/test_case.gd"
## The reed beds and marram tussocks of the Drowned Strand (strand_reeds.gd): they are
## there, off the walkable ground, and never tall enough to hide it from the camera,
## which looks from the south-east: a thing of height H hides 1.41 H of ground behind it.

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const KINDS: Array[String] = ["ReedStand", "Bulrush", "ReedStray", "MarramTussock"]
## Grass up to the knee may stand in front of the hero.
const KNEE := 0.7


func test_reeds_stand_off_the_way_and_hide_none_of_it() -> void:
	var scene: PackedScene = load_once(ZONE)
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	var spawn: Vector3 = zone.get_node("Markers/PlayerSpawn").global_position
	var map := zone.get_world_3d().navigation_map
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == region:
				break
	var tall := 0
	var faults: Array[String] = []
	for n in zone.get_node("Foliage").get_children():
		if not KINDS.any(func(k: String) -> bool: return n.name.begins_with(k)):
			continue
		var many := (n as MultiMeshInstance3D).multimesh
		for i in range(many.instance_count):
			var at := MultiMeshPlaces.transform_of(many, i)
			var high := many.mesh.get_aabb().end.y * at.basis.y.length()
			tall += 1 if high > 1.5 and not n.name.begins_with("Marram") else 0
			var reach := high * 1.41 - 0.4 if high > KNEE else 0.0
			var far := 0.0
			while far <= reach:
				var p := at.origin + Vector3(-0.7071, 0, -0.7071) * far
				var near := NavigationServer3D.map_get_closest_point(map, p)
				if Vector2(near.x - p.x, near.z - p.z).length() < 0.1:
					faults.append("%s at %s, %.1f m high" % [n.name, at.origin, high])
					break
				far += 0.3
	assert_true(tall > 30, "there are tall reeds, got %d" % tall)
	assert_true(faults.is_empty(), "%d in the way: %s" % [faults.size(), faults.slice(0, 4)])
	zone.free()
