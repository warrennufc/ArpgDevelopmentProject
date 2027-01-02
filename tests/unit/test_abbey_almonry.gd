extends "res://tests/test_case.gd"
## The Thorn Abbey's alms court (tools/world/levels/abbey_almonry.gd): the almonry stands
## lit behind its table, the queue's dead keep off the fights and the way, and the new
## walls leave nowhere to be trapped.

const ZONE := "res://scenes/zones/act3/thorn_abbey.tscn"
const PIECES := [
	"Almonry",
	"Briar_almonry",
	"AlmsYardWall",
	"AlmsQueue",
	"AlmsShelter0",
	"AlmsShelter1",
	"AlmsGateInside"
]
const SOLID := ["Almonry", "AlmsYardWall", "AlmsQueue", "AlmsShelter0", "AlmsGateInside"]
const COURT_PACKS := ["p01_alms_queue", "p02_almonry", "p03_court_west"]
const CLEAR_OF_PACK := 2.5
const MOST_TRIANGLES := 80000


func _zone() -> Node3D:
	var zone: Node3D = (load_once(ZONE) as PackedScene).instantiate()
	tree.root.add_child(zone)
	return zone


func _shapes(zone: Node3D) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for id: String in SOLID:
		for node in zone.get_node("Props/" + id).find_children(
			"*", "CollisionShape3D", true, false
		):
			out.append(node as CollisionShape3D)
	return out


## How far a plan point is from a box collider, seen from above.
func _from_box(cs: CollisionShape3D, p: Vector3) -> float:
	var local := cs.global_transform.affine_inverse() * p
	var half := (cs.shape as BoxShape3D).size * 0.5
	var off := Vector2(maxf(absf(local.x) - half.x, 0), maxf(absf(local.z) - half.z, 0))
	return off.length()


func test_the_court_has_its_almonry_and_its_queue() -> void:
	var zone := _zone()
	var triangles := 0
	for id: String in PIECES:
		var node := zone.get_node_or_null("Props/" + id)
		assert_not_null(node, "the alms court should have %s" % id)
		if node == null:
			continue
		var mesh := (node.get_node("Mesh") as MeshInstance3D).mesh
		triangles += mesh.get_faces().size() / 3
	assert_true(triangles > 10000, "the court is built, %d triangles" % triangles)
	assert_true(triangles < MOST_TRIANGLES, "the court is light enough, %d" % triangles)
	zone.free()


func test_candles_burn_inside_the_hatch() -> void:
	var zone := _zone()
	var house := zone.get_node("Props/Almonry") as Node3D
	var table := zone.get_node("Markers/Packs/p02_almonry") as Node3D
	var inside := 0
	for lamp in zone.get_node("Lights").get_children():
		if lamp is OmniLight3D and String(lamp.name).contains("prickets"):
			var off := house.to_local((lamp as Node3D).global_position)
			if absf(off.x) < 5.5 and absf(off.z) < 3.2:
				inside += 1
	assert_true(inside >= 2, "the hatch is lit from within, got %d lamps" % inside)
	assert_true(table.global_position.z > house.global_position.z + 3.0, "she serves before it")
	zone.free()


func test_nothing_new_stands_in_a_fight() -> void:
	var zone := _zone()
	for id: String in COURT_PACKS:
		var at := (zone.get_node("Markers/Packs/" + id) as Node3D).global_position
		for cs in _shapes(zone):
			var far := _from_box(cs, at)
			var what := "%s/%s is %.1f m from %s" % [cs.get_parent().name, cs.name, far, id]
			assert_true(far > CLEAR_OF_PACK, what)
	zone.free()


func test_the_navmesh_goes_round_every_new_wall() -> void:
	var zone := _zone()
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var points := nav.get_vertices()
	var shapes := _shapes(zone)
	assert_true(shapes.size() >= 8, "the new pieces are solid, got %d shapes" % shapes.size())
	for i in range(nav.get_polygon_count()):
		var middle := Vector3.ZERO
		var poly := nav.get_polygon(i)
		for k in poly:
			middle += points[k] / poly.size()
		for cs in shapes:
			if _from_box(cs, middle) < 0.01:
				assert_true(false, "he can walk into %s at %s" % [cs.get_parent().name, middle])
	zone.free()
