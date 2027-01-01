extends "res://tests/test_case.gd"
## Every zone's ground sounds like what it shows (GroundSounds).

## What the hero walks on at places taken from the zones' layouts: plan x and y (world z is
## minus y). Each was compared with the picture of that place.
const PLACES := [
	["act1/drowned_strand", 56.0, 34.0, [&"sand", &"wet_sand"], "the beach he wakes on"],
	["act1/ballywrack", 90.0, 40.0, [&"grass"], "turf behind the lane"],
	["act2/barrowdeep", 120.0, 190.0, [&"stone", &"wet_stone"], "inside the hill"],
	["act2/ember_mines", 126.0, 245.0, [&"sand"], "ash in the mountain's heart"],
	["act3/doirewood", 150.0, 60.0, [&"mud"], "the black bog"],
	["act3/doirewood", 87.0, 108.0, [&"earth", &"mud"], "open floor beside the road"],
	["act3/kilfarrow", 64.7, 47.5, [&"earth"], "the worn road in, where its grass thins"],
	["act3/thorn_abbey", 134.0, 182.0, [&"shingle"], "chippings on the worn way"],
	["act2/dunkeel", 76.0, 98.0, [&"stone", &"wet_stone"], "the flagged court"],
	["act2/barrowdeep", 147.0, 212.0, [&"snow"], "under the hole in the roof"],
	["act4/rathsolas", 124.0, 138.0, [&"stone", &"wet_stone"], "the paved High Street"],
]
const ZONES := "res://scenes/zones/"

var zone: Node3D


func after_each() -> void:
	if zone != null:
		zone.free()
		zone = null


func _all_zones() -> PackedStringArray:
	var found := PackedStringArray()
	for act in DirAccess.get_directories_at(ZONES):
		for file in DirAccess.get_files_at(ZONES + act):
			if file.ends_with(".tscn"):
				found.append("%s%s/%s" % [ZONES, act, file])
	return found


func test_every_zone_ground_has_rules() -> void:
	var zones := _all_zones()
	assert_true(zones.size() >= 14, str(zones))
	for path in zones:
		var material: ShaderMaterial = load(path.get_basename() + "/terrain_material.res")
		var shader := StringName(material.shader.resource_path.get_file().get_basename())
		assert_true(
			GroundSounds.surface(shader, Color.BLACK, Vector2.ZERO) != &"",
			"%s: no ground rules for %s, so it all sounds like stone" % [path, shader]
		)


func test_every_surface_it_names_has_recordings() -> void:
	var sfx := CombatSfx.new()
	var numbers := [0.0, 0.3, 0.55, 0.7, 1.0]
	var shaders := [&"coast_ground", &"clachan_ground", &"basalt_shelf", &"moor_ground"]
	shaders += [&"hold_ground", &"barrow_terrain", &"mine_ground", &"wood_floor"]
	shaders += [&"town_ground", &"town_street", &"city_ground"]
	for shader: StringName in shaders:
		for r: float in numbers:
			for b: float in numbers:
				for a: float in numbers:
					for paint: float in [-1.0, 0.0, 0.45, 0.8, 1.5]:
						var c := Color(r, 0.4, b, a)
						var found := GroundSounds.surface(shader, c, Vector2(paint, 1.0 - paint))
						if not SurfaceProbe.SOUND_FOR.has(found):
							assert_true(false, "%s gives %s" % [shader, found])
							return
	for sound: StringName in SurfaceProbe.SOUND_FOR.values():
		for key: String in ["foot_%s_walk", "foot_%s_run", "scuff_%s", "land_%s"]:
			assert_true(sfx.rows.has(StringName(key % sound)), key % sound)


func test_a_way_worn_through_the_grass_is_not_grass() -> void:
	var grass := Color(0.8, 0.02, 0.15, 0.35)
	for shader: StringName in [&"town_street", &"town_ground"]:
		var sounds: Array[StringName] = []
		for wear: float in [0.0, -0.2, -0.299, -0.4, -0.6]:
			sounds.append(GroundSounds.surface(shader, grass, Vector2(0.0, wear)))
		assert_eq(sounds, [&"grass", &"grass", &"earth", &"earth", &"shingle"], shader)


func test_known_places_sound_like_they_look() -> void:
	for place: Array in PLACES:
		zone = load("%s%s.tscn" % [ZONES, place[0]]).instantiate()
		var ground := GroundSounds.around(zone.get_node("Collision/Ground"))
		assert_eq(GroundSounds.around(zone), ground, "read once")
		var found := ground.surface_at(Vector3(place[1], 0.0, -place[2]))
		assert_true(found in place[3], "%s: %s, %s" % [place[0], place[4], found])
		assert_eq(ground.surface_at(Vector3(9999.0, 0.0, 0.0)), &"stone", "off the ground")
		zone.free()
		zone = null


func test_a_step_on_the_strand_is_sand_and_on_its_planks_wood() -> void:
	zone = load(ZONES + "act1/drowned_strand.tscn").instantiate()
	tree.root.add_child(zone)
	var probe := SurfaceProbe.new()
	probe.position = Vector3(56.0, 0.35, -34.0)
	zone.add_child(probe)
	for i in 4:
		await tree.physics_frame
	assert_true(zone.has_meta(GroundSounds.META), "read before the first step")
	assert_eq(probe.surface_at(Vector3(56.0, 0.35, -34.0)), &"sand")
	var planks: Node3D = zone.get_node("Collision/Togher_fish_weir/Deck")
	assert_eq(probe.surface_at(planks.global_position + Vector3.UP * 0.1), &"wood")
	assert_false(probe.is_physics_processing(), "then it only works when asked")
