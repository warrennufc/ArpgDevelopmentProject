extends "res://tests/test_case.gd"
## Ballywrack's tower house and the brink of its cliff, as the game camera sees them from
## every place the hero can stand (tools/world/levels/ballywrack_tower.gd, basalt_field.gd).

const ZONE := "res://scenes/zones/act1/ballywrack.tscn"
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
const UP_SCREEN := Vector3(-0.40825, 0.8165, -0.40825)
const RIGHT := Vector3(0.70711, 0.0, -0.70711)
## Half the picture, metres: the camera is 18 m tall, and a very wide window is 21:9.
const HALF_PICTURE := Vector2(21.0, 9.0)
## A face this far from level is the turf's own sheer edge.
const SHEER := 0.35
## Rows of points looked at on each face of it.
const FINE := 14
## Points that still show, each down a true joint between two columns (19 when built; 46
## before the columns were raised over the turf's edge).
const CRACKS := 24


func _load_zone() -> Node3D:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	return zone


## The corners of the walkable ground: the picture reaches furthest from one of them.
func _stands(zone: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for region: NavigationRegion3D in zone.find_children("*", "NavigationRegion3D", true, false):
		for p in region.navigation_mesh.get_vertices():
			out.append(region.global_transform * p)
	return out


func _in_picture(p: Vector3, stands: PackedVector3Array) -> bool:
	for at in stands:
		var off := p - at
		if absf(off.dot(UP_SCREEN)) < HALF_PICTURE.y and absf(off.dot(RIGHT)) < HALF_PICTURE.x:
			return true
	return false


## Only the top of the tower is laid in stone. The plain wall under it must never show.
func test_the_towers_plain_foot_is_never_in_the_picture() -> void:
	var zone := _load_zone()
	await tree.physics_frame  # until then a node has no global transform
	var stands := _stands(zone)
	assert_true(stands.size() > 50, "found the walkable ground")
	var stones := zone.get_node("Props/LM_tower_house/Stones") as MeshInstance3D
	var box := stones.global_transform * stones.get_aabb()
	var seen := 0
	for k in range(41):
		var share := k / 40.0
		for p: Vector3 in [
			Vector3(box.position.x + box.size.x * share, box.position.y, box.end.z),
			Vector3(box.end.x, box.position.y, box.position.z + box.size.z * share),
		]:
			seen += 1 if _in_picture(p, stands) else 0
	assert_eq(seen, 0, "places where the plain foot of the tower shows")
	zone.free()


## The turf ends in a sheer edge where the cliff begins. Where a corner of it comes up
## between the columns it shows as a black slot, so the columns must stand in front of it.
func test_no_sheer_turf_shows_between_the_columns() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	var stands := _stands(zone)
	var rocks: Array[TriangleMesh] = []
	for rock: MeshInstance3D in zone.find_children("BasaltRock_*", "MeshInstance3D", true, false):
		rocks.append(rock.mesh.generate_triangle_mesh())
	assert_true(rocks.size() > 5, "found the cliff")
	var bare: Array[Vector3] = []
	var looked := 0
	for chunk: MeshInstance3D in zone.find_children("Chunk_*", "MeshInstance3D", true, false):
		var faces := chunk.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var n := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
			if n.y > SHEER or n.dot(TO_CAMERA) < 0.1:
				continue
			var mid := chunk.global_transform * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
			# z over 0 is past the edge of the layout.
			if mid.y < 2.0 or mid.z > 0.0 or not _in_picture(mid, stands):
				continue
			looked += 1
			# Finely, for it is the top hand's breadth of a face that comes up.
			for k in range(FINE * (FINE + 1) / 2):
				var row := int((sqrt(8.0 * k + 1.0) - 1.0) / 2.0)
				var u := (row + 0.67) / (FINE + 0.34)
				var v := u * (k - row * (row + 1) / 2 + 0.5) / (row + 1)
				var p := faces[i] + (faces[i + 1] - faces[i]) * (u - v)
				p = chunk.global_transform * (p + (faces[i + 2] - faces[i]) * v)
				if _open_to_camera(p, rocks):
					bare.append(p)
	assert_true(looked > 20, "found the turf's edge")
	assert_true(bare.size() <= CRACKS, "%d places where the turf's sheer side shows" % bare.size())
	zone.free()


func _open_to_camera(p: Vector3, rocks: Array[TriangleMesh]) -> bool:
	for rock in rocks:
		if not rock.intersect_ray(p + TO_CAMERA * 0.01, TO_CAMERA).is_empty():
			return false
	return true
