extends "res://tests/test_case.gd"
## The ground of every Act 4 zone holds the hero (#262): he sticks nowhere on the way
## through, back, or to a pack, the waypoint or a keeper, he can walk neither into the
## water nor off the ground, and no walkable scrap is closed in. One test per zone, as
## each walks the whole zone.

const SCENE := "res://scenes/zones/act4/%s.tscn"
const LAYOUT := "res://data/world/levels/act4/%s.json"


func test_rathsolas_holds_the_hero() -> void:
	await _holds("rathsolas")


func test_the_hospice_holds_the_hero() -> void:
	await _holds("hospice_last_lantern")


func test_the_solasi_quarter_holds_the_hero() -> void:
	await _holds("solasi_quarter")


func test_the_queens_rath_holds_the_hero() -> void:
	await _holds("queens_rath", true)


func _holds(id: String, dry := false) -> void:
	## `dry`: the zone's water lies wholly behind walls, with no shore he could stand on.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))
	var zone: Node3D = (load_once(SCENE % id) as PackedScene).instantiate()
	tree.root.add_child(zone)
	var map := zone.get_world_3d().navigation_map
	var faults := await ZoneRoute.faults_underfoot(zone, map, layout)
	if dry:
		# The one thing it reports is that it found no shore to try. The day a shore comes
		# within reach that line goes, and this fails: then drop `dry`.
		assert_eq(faults.size(), 1, "%s: %s" % [id, "\n".join(faults)])
		var shores := ZoneRoute.holes_in_the_rims(zone, map, layout)
		assert_eq(shores, [Vector2.INF] as Array[Vector2], "%s: no shore within reach" % id)
	else:
		assert_true(faults.is_empty(), "%s: %s" % [id, "\n".join(faults)])
	var spawn := (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var scraps := ZoneRoute.closed_in_ground(zone, map, spawn)
	assert_true(scraps.is_empty(), "%s: no path joins %s" % [id, scraps])
	zone.free()
