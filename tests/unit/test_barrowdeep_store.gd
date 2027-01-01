extends "res://tests/test_case.gd"
## Barrowdeep's cage store: the heaps of dead lanterns are each their own kind and
## shape, and each is solid where the lanterns lie thick; no path runs through one.

const ZONE := "res://scenes/zones/act2/barrowdeep.tscn"
const LAYOUT := "res://data/world/levels/act2/barrowdeep.json"
## Least share by which two heaps' length, depth or height must differ.
const APART := 0.1


func _heaps() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))["cage_heaps"]


func test_no_two_heaps_are_alike() -> void:
	var heaps := _heaps()
	assert_true(heaps.size() >= 5, "the store is full of heaps")
	for i in range(heaps.size()):
		for j in range(i):
			var a: Dictionary = heaps[i]
			var c: Dictionary = heaps[j]
			assert_true(a["kind"] != c["kind"], "heaps %d and %d are both %s" % [i, j, a["kind"]])
			var differ := false
			for key in ["wide", "deep", "tall"]:
				var one := float(a.get(key, 0.0))
				var two := float(c.get(key, 0.0))
				differ = differ or absf(one - two) > APART * maxf(one, two)
			assert_true(differ, "heaps %d and %d have one size" % [i, j])


func test_he_walks_round_every_heap() -> void:
	var scene: PackedScene = load_once(ZONE)
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	await tree.physics_frame
	await tree.physics_frame
	var space := zone.get_world_3d().direct_space_state
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var corners := nav.get_vertices()
	var polygons := []
	for i in range(nav.get_polygon_count()):
		var ring := PackedVector2Array()
		for k in nav.get_polygon(i):
			ring.append(Vector2(corners[k].x, corners[k].z))
		polygons.append(ring)
	for h in _heaps():
		var turn := Basis(Vector3.UP, deg_to_rad(float(h["yaw"])))
		var middle := Vector3(h["at"][0], 0, -float(h["at"][1]))
		for on: Vector2 in [
			Vector2.ZERO, Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)
		]:
			var spread := Vector3(on.x * float(h["wide"]), 0, on.y * float(h["deep"]))
			var at := middle + turn * spread
			var from := Vector3(at.x, 20.0, at.z)
			var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, 1)
			var hit := space.intersect_ray(ray)
			assert_true(
				not hit.is_empty() and String(hit["collider"].name).begins_with("Blocker"),
				"the %s is solid at %s" % [h["kind"], at]
			)
			var spot := Vector2(at.x, at.z)
			var open := false
			for ring: PackedVector2Array in polygons:
				open = open or Geometry2D.is_point_in_polygon(spot, ring)
			assert_true(not open, "a path runs through the %s at %s" % [h["kind"], at])
	zone.free()
