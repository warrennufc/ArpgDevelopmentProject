extends "res://tests/test_case.gd"
## Act 1's houses, the smithy, both towers, the holy well and the herds' huts are laid a
## stone at a time like the yard walls beside them, and cost the lamps nothing (coast_houses.gd).

const BALLYWRACK := "res://scenes/zones/act1/ballywrack.tscn"
const STRAND := "res://scenes/zones/act1/drowned_strand.tscn"


func _props(path: String) -> Node:
	var zone := (load_once(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	return zone


func test_ballywracks_houses_are_laid_stone_by_stone() -> void:
	var zone := _props(BALLYWRACK)
	await tree.physics_frame  # until then a node has no global transform
	var houses := zone.find_children("Cabin_*", "StaticBody3D", true, false)
	assert_eq(houses.size(), 8, "every cabin in the layout")
	houses.append(zone.get_node("Props/LM_hull_forge"))
	houses.append(zone.get_node("Props/LM_forge"))
	houses.append(zone.get_node("Props/LM_tower_house"))
	houses.append(zone.get_node("Props/LM_holy_well"))
	for house: Node3D in houses:
		for fault in LaidStone.faults(house):
			assert_true(false, fault)
	zone.free()


func test_the_strands_ruins_are_laid_stone_by_stone() -> void:
	var zone := _props(STRAND)
	await tree.physics_frame
	for id: String in ["LM_round_tower", "LM_booley_west", "LM_booley_east"]:
		var ruin := zone.get_node_or_null("Props/" + id) as Node3D
		assert_not_null(ruin, "the strand has its %s" % id)
		if ruin != null:
			for fault in LaidStone.faults(ruin):
				assert_true(false, fault)
	zone.free()
