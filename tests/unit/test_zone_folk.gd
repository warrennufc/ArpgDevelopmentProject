extends "res://tests/test_case.gd"
## The people of every town must come out when the zone is built again. A script error in
## a dresser does not stop build_zone.gd: it saves the town, only without its people.

const ABBEY := preload("res://tools/world/levels/dress_abbey.gd").ABBEY_FOLK
const LAYOUTS := "res://data/world/levels/%s.json"
## Each town's layout, and the script its own dresser draws people with.
const TOWNS := {
	"act1/ballywrack": preload("res://tools/world/levels/dress_ballywrack.gd").FOLK,
	"act2/dunkeel": preload("res://tools/world/levels/dress_dunkeel.gd").FOLK,
	"act3/kilfarrow": preload("res://tools/world/levels/dress_kilfarrow.gd").FOLK,
	"act4/hospice_last_lantern": preload("res://tools/world/levels/dress_hospice.gd").HOSPICE_FOLK,
}


## As much of build_zone.gd as people need, on flat ground, saving nothing.
class Builder:
	var z: Dictionary

	func h_at(_x: float, _y: float) -> float:
		return 0.0

	func save_res(res: Resource, _name: String) -> Resource:
		return res

	func add(parent: Node, node: Node, node_name: String) -> Node:
		node.name = node_name
		parent.add_child(node)
		return node

	func _cyl(_r: float, _h: float) -> CylinderShape3D:
		return CylinderShape3D.new()

	func _prop_body(
		parent: Node, id: String, mesh: Mesh, xf: Transform3D, shape: Shape3D, _lift: Transform3D
	) -> Node3D:
		var node := add(parent, Node3D.new(), id) as Node3D
		node.transform = xf
		var body := MeshInstance3D.new()
		body.mesh = mesh
		add(node, body, "Mesh")
		var solid := CollisionShape3D.new()
		solid.shape = shape
		add(node, solid, "Shape")
		return node


func _builder(layout: String) -> Builder:
	var b := Builder.new()
	b.z = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS % layout))
	return b


func test_every_town_builds_all_its_people() -> void:
	for town: String in TOWNS:
		var b := _builder(town)
		var holder := Node.new()
		TOWNS[town].new(b).call("build", holder)
		for person in b.z["town"]["folk"]:
			_assert_drawn(holder, person["id"], town)
		assert_true(holder.get_child_count() > b.z["town"]["folk"].size(), town + ": keepers too")
		holder.free()


func test_the_abbey_builds_its_survivors() -> void:
	var b := _builder("act3/thorn_abbey")
	var holder := Node.new()
	ABBEY.new(b).call("build", holder)
	for person in b.z["abbey"]["survivors"]:
		_assert_drawn(holder, person["id"], "the abbey")
		var solid := holder.get_node(person["id"] + "/Shape") as CollisionShape3D
		# Whoever lies on a pallet is no taller than it; the rest stop him like a post.
		assert_eq(solid.shape is BoxShape3D, person["pose"] == "lie", person["id"] + "'s solid")
	holder.free()


func _assert_drawn(holder: Node, id: String, zone: String) -> void:
	var body := holder.get_node_or_null(id + "/Mesh") as MeshInstance3D
	assert_true(body != null and body.mesh.get_surface_count() > 0, "%s: %s" % [zone, id])
