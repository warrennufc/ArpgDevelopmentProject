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
## Whole metres (plan x and y) in and beside water and wet sand, and what a foot on the
## ground there must say. Compared with the picture or with the drawn water over the ground.
const WET_PLACES := [
	["act1/wrack_mothers_lair", 199, 176, &"shallow_water", "the tide in the arena"],
	["act1/wrack_mothers_lair", 193, 169, &"wet_stone", "the dry bar in the middle of it"],
	["act1/wrack_mothers_lair", 224, 152, &"shallow_water", "the gully down to the arena"],
	["act1/wrack_mothers_lair", 216, 117, &"grass", "the monks' skerry over it"],
	["act2/barrowdeep", 88, 232, &"shallow_water", "a pan of rimstone"],
	["act1/drowned_strand", 45, 66, &"wet_sand", "the tide line, where the swash runs"],
	["act1/drowned_strand", 50, 66, &"sand", "the dry beach over it"],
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


## New water needs a shader named like the others, or he walks through it on dry feet.
func test_the_water_of_every_zone_is_known() -> void:
	for path in _all_zones():
		zone = load(path).instantiate()
		for drawn: MeshInstance3D in zone.find_children("*", "MeshInstance3D", true, false):
			if drawn.get_parent().name == &"Water":
				assert_true(GroundSounds.is_water(drawn.mesh), "%s: %s" % [path, drawn.name])
		zone.free()
		zone = null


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


## Thin turf and wrack on dry sand are as dark as wet sand; only the baked wetness tells.
func test_sand_is_wet_where_it_is_baked_wet() -> void:
	var dark := Color(0.2588, 0.2431, 0.1647, 0.42)  # up on the strand's headland
	assert_eq(GroundSounds.surface(&"coast_ground", dark, Vector2.ZERO), &"sand")
	dark = Color(0.2275, 0.1961, 0.1569, 0.93)  # by the tidal channel
	assert_eq(GroundSounds.surface(&"coast_ground", dark, Vector2.ZERO), &"wet_sand")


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


func test_he_wades_only_where_water_stands_over_the_ground() -> void:
	for place: Array in WET_PLACES:
		if zone == null or not zone.scene_file_path.contains(place[0]):
			after_each()
			zone = load("%s%s.tscn" % [ZONES, place[0]]).instantiate()
		var at := Vector3(place[1], 0.0, -place[2])
		at.y = _heights(zone)[Vector2i(place[1], -place[2])]
		var found := GroundSounds.around(zone).surface_at(at)
		assert_eq(found, place[3], "%s: %s" % [place[0], place[4]])
	# A deck over the water keeps him dry.
	var ground := GroundSounds.around(zone)
	assert_eq(ground.surface_at(Vector3(59.0, -1.3, -127.0)), &"shallow_water", "in a channel")
	assert_true(ground.surface_at(Vector3(59.0, 0.6, -127.0)) != &"shallow_water", "over it")


## Nobody wades in Kilfarrow or Ballywrack, though a ditch and the sea lie beside them.
func test_no_street_in_a_town_by_the_water_splashes() -> void:
	for town: String in ["act3/kilfarrow", "act1/ballywrack"]:
		zone = load("%s%s.tscn" % [ZONES, town]).instantiate()
		var ground := GroundSounds.around(zone)
		var heights := _heights(zone)
		var region: NavigationRegion3D = zone.get_node("NavigationRegion3D")
		var tried := 0
		for walked in region.navigation_mesh.get_vertices():
			var metre := Vector2i(roundi(walked.x), roundi(walked.z))
			var at := Vector3(metre.x, heights[metre], metre.y)
			if absf(at.y - walked.y) > 0.5:
				continue  # the bridge over the ditch
			tried += 1
			var found := ground.surface_at(at)
			assert_true(found != &"shallow_water", "%s: water in the street at %s" % [town, at])
		assert_true(tried > 100, "%s: %s places tried" % [town, tried])
		if town == "act3/kilfarrow":
			assert_eq(ground.surface_at(Vector3(126.0, -1.25, -67.0)), &"shallow_water", "ditch")
		zone.free()
		zone = null


## Water and wet sand take the edge off a claw and a hoof.
func test_creatures_step_softly_in_water_and_on_wet_sand() -> void:
	for surface: StringName in [&"shallow_water", &"wet_sand"]:
		var sound := SurfaceProbe.sound_surface(surface)
		assert_eq(sound, surface, "has its own recordings")
		assert_false(sound in CreatureSounds.HARD_GROUND, sound)


## Height of the ground at every whole metre (x and z).
func _heights(of: Node3D) -> Dictionary[Vector2i, float]:
	var found: Dictionary[Vector2i, float] = {}
	for chunk: MeshInstance3D in of.get_node("Terrain").get_children():
		for point: Vector3 in chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			found[Vector2i(roundi(point.x), roundi(point.z))] = point.y
	return found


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
