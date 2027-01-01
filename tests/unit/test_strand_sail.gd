extends "res://tests/test_case.gd"
## The beached galley in the game's first picture (tools/world/levels/strand_sail.gd): her
## sail is one sheet in two clear colours that nobody walks through, and her stem stands tall.

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const LAYOUT := "res://data/world/levels/act1/drowned_strand.json"


func _points(zone: Node3D, path: String) -> Array:
	var mi := zone.get_node(path + "/Mesh") as MeshInstance3D
	var arrays := mi.mesh.surface_get_arrays(0)
	var at: Array[Vector3] = []
	for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		at.append((zone.get_node(path) as Node3D).transform * p)
	return [at, arrays[Mesh.ARRAY_COLOR]]


func test_the_sail_is_striped_madder_and_pale() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var red := 0
	var tones: PackedColorArray = _points(zone, "Props/LM_galley_wreck_sail")[1]
	for c in tones:
		if c.r > c.g * 2.5:
			red += 1
	var share := float(red) / tones.size()
	assert_true(share > 0.3 and share < 0.7, "madder is %.2f of the cloth" % share)
	zone.free()


func test_raised_cloth_is_kept_clear_of_the_way() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var rounds: Array = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))["obstacles"]
	var bare := 0
	for p: Vector3 in _points(zone, "Props/LM_galley_wreck_sail")[0]:
		if p.y < 1.4:  # the sand lies at 0.3 to 0.7 m here
			continue
		var held := false
		for o: Array in rounds:
			held = held or Vector2(p.x, -p.z).distance_to(Vector2(o[0], o[1])) < float(o[2]) + 0.4
		bare += 0 if held else 1
	assert_eq(bare, 0, "raised cloth with no obstacle round it")
	zone.free()


func test_the_carved_stem_stands_over_the_hull() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var top := 0.0
	for p: Vector3 in _points(zone, "Props/LM_galley_wreck")[0]:
		top = maxf(top, p.y)
	assert_true(top > 6.5, "her stem's head is %.1f m up" % top)
	zone.free()
