extends "res://tests/test_case.gd"
## Act 4's fights can be read: every pack stands out from the ground it is fought on
## (docs/world/levels/act4/<zone>/mob_contrast.json), and the pale ash that does it in
## the dark ones is really in the built ground, with no dark puddle drawn through it.

const ZONES := ["rathsolas", "solasi_quarter", "queens_rath"]
const SCENE := "res://scenes/zones/act4/%s.tscn"
const LAYOUT := "res://data/world/levels/act4/%s.json"
const CONTRAST := "res://docs/world/levels/act4/%s/mob_contrast.json"


func test_mobs_stand_out_in_every_fight() -> void:
	for id: String in ZONES:
		var zone: Node3D = (load(SCENE % id) as PackedScene).instantiate()
		var problems := MobContrastReport.problems(CONTRAST % id, zone)
		assert_true(problems.is_empty(), "%s: %s" % [id, "; ".join(problems)])
		zone.free()


func test_ash_lies_under_the_fights_that_need_it() -> void:
	for id: String in ZONES:
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))
		var falls: Dictionary = layout["city"]["ash_fall"]
		var left := {}
		for pack in layout["packs"]:
			if falls.has(pack["id"]):
				left[pack["id"]] = Vector2(pack["pos"][0], pack["pos"][1])
		assert_eq(left.size(), falls.size(), "%s: every ash fall names a pack" % id)
		var zone: Node3D = (load(SCENE % id) as PackedScene).instantiate()
		for chunk in zone.get_node("Terrain").get_children():
			if not chunk is MeshInstance3D:
				continue
			var arrays := (chunk as MeshInstance3D).mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ash: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			for pack: String in left.keys():
				for i in range(points.size()):
					var at := chunk.position as Vector3 + points[i]
					if Vector2(at.x, -at.z).distance_to(left[pack]) < 1.0 and ash[i].y < -0.2:
						left.erase(pack)
						break
		assert_true(left.is_empty(), "%s: no ash under %s" % [id, left.keys()])
		zone.free()
