extends "res://tests/test_case.gd"
## Kilfarrow's three landmarks underfoot and on the way in: the worn kennel down the
## street, the pyre in the pasture, and the ogham stone that is the waypoint.

const ZONE := "res://scenes/zones/act3/kilfarrow.tscn"
const LAYOUT := "res://data/world/levels/act3/kilfarrow.json"
## The ground's own tone for a lamplit sett is about 0.2: a paler kerb reads as paint.
const PALEST_KERB := 0.21
## Nothing in the street stands higher than a foot steps over.
const UNDERFOOT := 0.14


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _prop(zone: Node3D, kind: String) -> Node3D:
	for n in zone.get_node("Props").get_children():
		if String(n.name).ends_with("_" + kind):
			return n as Node3D
	return null


func test_the_kennel_is_worn_stone_and_not_a_painted_line() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var town: Dictionary = layout["kilfarrow"]
	var zone := _load_zone()
	var kennel := _prop(zone, "gutter")
	assert_not_null(kennel, "the street has its kennel")
	assert_true(kennel.find_children("*", "CollisionShape3D", true, false).is_empty(), "no kerb")
	var arrays := (kennel.get_node("Mesh") as MeshInstance3D).mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var run: Array = town["gutter"]
	var mouth := Vector2(run[-1][0], run[-1][1])
	var stones := 0
	for i in range(at.size()):
		var p := kennel.transform * at[i]
		if Vector2(p.x, -p.z).distance_to(mouth) < 1.2:
			continue  # the drain's own stones, in the foot of the wall
		stones += 1
		if tones[i].get_luminance() > PALEST_KERB:
			fail("a kerb of %.2f at %s" % [tones[i].get_luminance(), p])
			break
	assert_true(stones > 2000, "%d corners of stone" % stones)
	# It comes and goes: carts have crossed it, and its water stands only here and there.
	var wet := 0.0
	for q: Array in town["gutter_water"]:
		wet += float(q[1]) - float(q[0])
	assert_true(wet > 5.0 and wet < 14.0, "water in %.1f m of it" % wet)
	assert_true(town["gutter_gone"].size() >= 2, "gone where the carts cross")
	zone.free()


func test_the_pyre_is_the_pastures_landmark() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	var pyre := _prop(zone, "pyre")
	assert_not_null(pyre, "the dead are burnt outside the wall")
	var box := (pyre.get_node("Mesh") as MeshInstance3D).mesh.get_aabb()
	assert_true(box.size.y > 1.7 and box.size.x > 3.2, "a great stack, got %s" % box.size)
	var sheets := zone.find_children("Flame_pyre*", "MeshInstance3D", true, false)
	assert_true(sheets.size() >= 4, "%d sheets of flame" % sheets.size())
	# The one who tends it is seen beside the flames, not through them.
	var keeper := zone.get_node("Folk/f03_pyre_keeper") as Node3D
	var right := Vector3(1, 0, -1).normalized()
	for n in sheets:
		var sheet := n as MeshInstance3D
		var wide := (sheet.mesh as QuadMesh).size.x * 0.5
		var off := (keeper.global_position - sheet.global_position).dot(right)
		assert_true(absf(off) > wide + 0.3, "%s burns over the keeper" % sheet.name)
	zone.free()


func test_the_waypoint_is_a_pale_stone_cut_with_ogham() -> void:
	var zone := _load_zone()
	await tree.physics_frame
	var stone := zone.get_node("Props/WaypointStone") as Node3D
	var mesh := (stone.get_node("Mesh") as MeshInstance3D).mesh
	assert_true(mesh.get_aabb().end.y > 2.6, "it stands over the people")
	assert_eq(mesh.get_surface_count(), 2, "stone, and the lit back of the niche")
	var arrays := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var pale := 0
	var cuts := 0
	for i in range(at.size()):
		if at[i].y > 1.0:
			pale += int(tones[i].get_luminance() > 0.35)
			cuts += int(tones[i].get_luminance() < 0.1)
	assert_true(pale > 100, "pale limestone, %d corners" % pale)
	assert_true(cuts >= 20 * 6, "its strokes show, %d corners" % cuts)
	# The ring lies flat in the street: the hero walks over it to the stone.
	for p in at:
		if Vector2(p.x, p.z).length() > 1.0:
			assert_true(p.y < UNDERFOOT, "a flag %.2f m high" % p.y)
			if p.y >= UNDERFOOT:
				break
	zone.free()
