extends "res://tests/test_case.gd"
## The Wrack Herald's court on the Drowned Strand (strand_herald.gd) leaves his fight and the
## way through it open, and mobs walk round everything in it.

const LAYOUT := "res://data/world/levels/act1/drowned_strand.json"
const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const HERALD := preload("res://tools/world/levels/strand_herald.gd")
## Metres from the middle of a pack that stay clear of anything standing.
const PACK_CLEAR := 3.0
const MAX_TRIANGLES := 60000


func _layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))


func _standing() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Array in HERALD.COURT + HERALD.OARS + HERALD.SHIELDS:
		out.append(Vector2(q[0], q[1]))
	return out


func test_nothing_of_the_court_stands_in_the_fight() -> void:
	var z := _layout()
	var fight := Vector2.ZERO
	for pack in z["packs"]:
		if pack["id"] == "p20_wrack_herald":
			fight = Vector2(pack["pos"][0], pack["pos"][1])
	assert_eq(fight, HERALD.FLOOR, "the court looks at the fight")
	for at in _standing():
		assert_true(at.distance_to(fight) > PACK_CLEAR, "%s stands in the fight" % at)
		# The camera looks from the south-east: nothing tall stands between it and them.
		var toward_camera := (at - fight).dot(Vector2(0.7071, -0.7071))
		assert_true(toward_camera < 1.5, "%s hides the fight" % at)


func test_mobs_walk_round_the_posts() -> void:
	var z := _layout()
	for q: Array in HERALD.COURT:
		var at := Vector2(q[0], q[1])
		var kept := false
		for o: Array in z["obstacles"]:
			kept = kept or Vector2(o[0], o[1]).distance_to(at) < 0.1
		assert_true(kept, "no obstacle round the post at %s" % at)


func test_the_inlet_is_built_and_stays_cheap() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var triangles := 0
	for id: String in [
		"Herald_hall", "Herald_court_west", "Herald_court_north", "LM_herald_banner"
	]:
		var piece := zone.get_node_or_null("Props/" + id)
		assert_not_null(piece, "the inlet has its %s" % id)
		if piece == null:
			continue
		var arrays := (piece.get_node("Mesh") as MeshInstance3D).mesh.surface_get_arrays(0)
		triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print("herald's inlet: %d triangles" % triangles)
	assert_true(triangles < MAX_TRIANGLES, "%d triangles" % triangles)
	zone.free()
