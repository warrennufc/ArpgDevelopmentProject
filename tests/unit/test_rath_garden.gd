extends "res://tests/test_case.gd"
## The Queen's lamp trees and the dawn terrace (tools/world/levels/rath_garden.gd): the
## hero walks under the boughs and not through them, what lies on the floor is flat, and
## the balustrade stands where he cannot walk into it.

const ZONE := "res://scenes/zones/act4/queens_rath.tscn"
## The kerb round a tree, which its collider holds him off.
const KERB := 0.95
const HEAD := 1.85
const FLAT := 0.15


func test_he_walks_under_the_boughs() -> void:
	var zone := _zone()
	for i in range(4):
		var tree := zone.get_node("Props/LM_tree_%02d" % i)
		var low := 0
		var high := 0.0
		for at: Vector3 in _points(tree):
			if Vector2(at.x, at.z).length() > KERB:
				low += int(at.y > FLAT and at.y < HEAD)
			high = maxf(high, at.y)
		assert_eq(low, 0, "nothing of tree %d hangs where his head is" % i)
		assert_true(high > 2.8 and high < 3.7, "tree %d stands %.1f m tall" % [i, high])
	zone.free()


func test_stone_is_not_painted_as_glass() -> void:
	## A landmark that asked for a glass tool and drew nothing with it came out with its
	## stone in star-glass.
	var zone := _zone()
	for name: String in ["LM_dawn_terrace", "LM_rose_bed_0", "LM_rose_bed_1"]:
		for mi: MeshInstance3D in _meshes(zone.get_node("Props/" + name)):
			for k in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(k) as ShaderMaterial
				var path := mat.shader.resource_path
				assert_true(path.ends_with("city_stone.gdshader"), "%s is stone: %s" % [name, path])
	zone.free()


func test_only_flat_bronze_lies_where_he_walks() -> void:
	## Every point of the terrace and the rose beds over the walking map lies on the floor.
	var zone := _zone()
	var nav := zone.find_children("*", "NavigationRegion3D", true, false)[0] as NavigationRegion3D
	var map := nav.navigation_mesh
	var floor_points := map.get_vertices()
	for name: String in ["LM_dawn_terrace", "LM_rose_bed_0", "LM_rose_bed_1"]:
		var thing := zone.get_node("Props/" + name) as Node3D
		var near: Array[PackedVector3Array] = []
		for i in range(map.get_polygon_count()):
			var poly := PackedVector3Array()
			for k in map.get_polygon(i):
				poly.append(floor_points[k])
			if poly[0].distance_to(thing.position) < 20.0:
				near.append(poly)
		var in_the_way := 0
		var inlaid := 0
		for at: Vector3 in _points(thing):
			var here := at + thing.position
			for poly in near:
				if not _over(here, poly):
					continue
				if here.y - poly[0].y > 0.6:
					in_the_way += 1
				else:
					inlaid += 1
				break
		assert_eq(in_the_way, 0, "%s stands clear of the walking map" % name)
		if name == "LM_dawn_terrace":
			assert_true(inlaid > 300, "the road is drawn in the floor, got %d" % inlaid)
	zone.free()


func _zone() -> Node3D:
	return (load(ZONE) as PackedScene).instantiate() as Node3D


func _meshes(under: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	out.assign(under.find_children("*", "MeshInstance3D", true, false))
	return out


func _points(under: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in _meshes(under):
		out.append_array(mi.mesh.get_faces())
	return out


func _over(at: Vector3, poly: PackedVector3Array) -> bool:
	var flat := PackedVector2Array()
	for p in poly:
		flat.append(Vector2(p.x, p.z))
	return Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), flat)
