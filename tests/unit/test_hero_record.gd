extends "res://tests/support/save_case.gd"
## Spec 0011, What a save holds: a hero to plain data and back, and the spec's example.


func _read(data: Dictionary) -> HeroRecord:
	return SaveCheck.read(data).record


func _again(record: HeroRecord) -> Dictionary:
	return JSON.parse_string(HeroRecord.as_text(record.photograph()))


func _trees(item: GearItem) -> Array:
	return item.mods.map(func(mod: Dictionary) -> String: return mod.get("tree", ""))


func test_the_example_is_the_one_in_the_spec() -> void:
	var spec := FileAccess.get_file_as_string("res://docs/design/specs/0011-saving-and-loading.md")
	var text := spec.get_slice("<!-- example:start -->", 1).get_slice("<!-- example:end -->", 0)
	text = text.strip_edges().trim_prefix("```json").trim_suffix("```")
	# Once the shape changes the spec's example does too, and this one stays as version 1.
	if JSON.parse_string(text)["version"] == 1:
		assert_eq(JSON.parse_string(text), example())


func test_the_example_loads_with_the_numbers_the_spec_names() -> void:
	var check := SaveCheck.read(example())
	assert_eq(check.faults, [] as Array[Dictionary], "nothing to put right")
	var record := check.record
	var axe: GearItem = record.worn["main_hand"]
	assert_eq(axe.mods.size(), 2)
	assert_eq(axe.mods[0]["id"], &"added_physical")
	assert_eq(axe.mods[0]["value"], 6.0)
	assert_eq(axe.mods[1]["id"], &"strength")
	assert_eq(axe.mods[1]["value"], 10.0)
	assert_eq(record.worn["ring_1"].implicit, {"fire_res": 27.0})
	assert_eq(record.bag.size(), 40)
	assert_eq(record.bag[0], null)
	assert_eq(record.bag[1].title(), GearTables.bases()[&"plate_chest_b2"]["name"])
	assert_eq([record.zone, record.at], ["act2_slieve_morne", "waypoint"])
	assert_true(record.is_dead("act2_slieve_morne", "p01_road_wolves", 4))
	assert_false(record.is_dead("act2_slieve_morne", "p02_turf_kerns", 0))
	var ground: PackedByteArray = record.zones["act2_slieve_morne"]["explored"]
	assert_eq(ground.size(), 5022)
	assert_eq(ground.count(HeroRecord.SEEN), 6 + 9 + 11)
	assert_eq([ground[29], ground[30], ground[35], ground[36]], [0, 1, 1, 0])


func test_the_example_comes_back_out_in_the_same_shape() -> void:
	assert_eq(_again(_read(example())), example())


func test_a_full_hero_comes_back_the_same() -> void:
	var record := full_hero()
	record.id = "a"
	var first := _again(record)
	assert_eq(first["worn"].size(), 10)
	assert_eq(first["bag"].size(), 40)
	assert_true(first["bag"].all(func(item: Dictionary) -> bool: return item["mods"].size() >= 5))
	assert_true(
		'"tree":"ravager"' in HeroRecord.as_text(record.photograph()), "a skill level's tree"
	)
	var points := 0
	for rank: float in first["skills"]["ranks"].values():
		points += int(rank)
	assert_eq(points, 99)
	assert_eq(first["zones"].size(), 14)
	var check := SaveCheck.read(first)
	assert_eq(check.faults, [] as Array[Dictionary], "his own save needs no repair")
	var back := check.record
	assert_eq(HeroRecord.as_text(back.photograph()), HeroRecord.as_text(record.photograph()))
	for place: String in record.worn:
		assert_eq(_trees(back.worn[place]), _trees(record.worn[place]), place)
		assert_eq(back.worn[place].stats(), record.worn[place].stats(), place)
	for i in 40:
		assert_eq(_trees(back.bag[i]), _trees(record.bag[i]), "bag %d" % i)
		assert_eq(back.bag[i].stats(), record.bag[i].stats(), "bag %d" % i)


func test_a_hero_goes_to_his_sheet_and_back() -> void:
	for hero in HeroSheet.CLASSES:
		var sheet: HeroSheet = HeroSheet.SAMPLE.make(hero)
		var record := HeroRecord.new()
		record.take(sheet)
		var loaded := _read(_again(record))
		var back := loaded.to_sheet()
		assert_eq([back.hero_class, back.level], [hero, sheet.level])
		assert_almost_eq(back.xp, sheet.xp, 0.0001)
		assert_eq([back.gold, back.silver], [sheet.gold, sheet.silver])
		assert_eq(back.skills.points, sheet.skills.points)
		assert_eq(back.skills.bar, sheet.skills.bar)
		assert_eq(back.skills.points_left(), sheet.skills.points_left())
		assert_eq(back.totals().sums, sheet.totals().sums, hero)
		assert_eq(back.get(&"body"), sheet.get(&"body"))
		# The bag of the sheet is his own, not the record's.
		back.bag[0] = null
		assert_not_null(loaded.bag[0])


func test_a_changed_table_changes_old_items_at_the_same_place_in_the_range() -> void:
	var data := example()
	data["worn"]["main_hand"]["mods"] = [{"id": "strength", "tier": 3, "roll": 0.5}]
	var tier: Dictionary = GearTables.mods()[&"strength"]["tiers"][2]
	var old := [tier["min"], tier["max"]]
	var before: float = _read(data).worn["main_hand"].mods[0]["value"]
	tier["min"] = old[0] * 10
	tier["max"] = old[1] * 10
	var after := _read(data)
	assert_eq(before, roundf((old[0] + old[1]) / 2.0))
	assert_almost_eq(after.worn["main_hand"].mods[0]["value"], (old[0] + old[1]) * 5.0, 0.5)
	assert_eq(_again(after)["worn"], as_read(data["worn"]), "the file keeps the dice")
	tier["min"] = old[0]
	tier["max"] = old[1]


func test_runs_start_with_the_hidden_and_add_up() -> void:
	assert_eq(HeroRecord.runs_of(PackedByteArray([0, 0, 1, 1, 1, 0])), [2, 3, 1])
	assert_eq(HeroRecord.runs_of(PackedByteArray([1, 0])), [0, 1, 1])
	assert_eq(HeroRecord.runs_of(PackedByteArray([0, 0])), [2])
	assert_eq(HeroRecord.runs_of(PackedByteArray([1, 1])), [0, 2])


func test_zones_know_their_squares_packs_and_places() -> void:
	var zones := SaveZones.all()
	var files := 0
	for act in DirAccess.get_directories_at("res://data/world/levels"):
		files += DirAccess.get_files_at("res://data/world/levels/" + act).size()
	assert_eq(zones.size(), files, "the story walks through every layout")
	var morne: Dictionary = zones["act2_slieve_morne"]
	assert_eq(SaveZones.squares(morne), 5022)
	assert_eq(SaveZones.square_at(morne, 0.0, -28.0), 0)
	assert_eq(SaveZones.square_at(morne, 5.0, -27.0), 1, "along x first")
	assert_eq(SaveZones.square_at(morne, 1.0, -23.0), 54)
	assert_eq(SaveZones.square_at(morne, 215.9, 343.9), 5021)
	assert_eq(SaveZones.square_at(morne, -0.1, 0.0), -1)
	assert_eq(SaveZones.square_at(morne, 216.0, 0.0), -1)
	assert_true("town" in zones["act2_dunkeel"]["places"])
	assert_false("town" in morne["places"])
	# Sizes that are no multiple of 4 m are rounded up: 215 x 295.
	assert_eq(SaveZones.squares(zones["act4_solasi_quarter"]), 54 * 74)


func test_fresh_forgets_the_dead_and_keeps_the_ground() -> void:
	var record := HeroRecord.new()
	record.mark_dead("act2_slieve_morne", "p01_road_wolves", 2)
	record.mark_dead("act2_slieve_morne", "p01_road_wolves", 2)
	record.see("act2_slieve_morne", 7)
	record.see("act2_slieve_morne", -1)
	assert_true(record.anything_dead_in("act2_slieve_morne"))
	assert_eq(record.zones["act2_slieve_morne"]["dead"], {"p01_road_wolves": [2]})
	record.start_fresh("act2_slieve_morne")
	assert_false(record.anything_dead_in("act2_slieve_morne"))
	assert_eq(record.zones["act2_slieve_morne"]["explored"][7], HeroRecord.SEEN)


func test_a_photograph_shares_nothing_with_the_game() -> void:
	var record := full_hero()
	var photo := record.photograph()
	var before := HeroRecord.as_text(photo.duplicate_deep())
	record.mark_dead("act2_slieve_morne", "p01_road_wolves", 0)
	record.start_fresh("act1_drowned_strand")
	for square in 200:
		record.see("act1_drowned_strand", square)
	record.worn["head"].add_mod(&"strength", 1, 0.5)
	record.bag[0].mods[0]["roll"] = 0.123
	record.story.clear()
	record.ranks.clear()
	record.slots[0] = ""
	assert_eq(HeroRecord.as_text(photo), before)


func test_taking_the_photograph_fits_in_a_tick() -> void:
	var record := full_hero()
	var times: Array[int] = []
	for i in 50:
		var started := Time.get_ticks_usec()
		record.photograph()
		times.append(Time.get_ticks_usec() - started)
	times.sort()
	var text := HeroRecord.as_text(record.photograph())
	print(
		(
			"Photograph of a full hero: %d us (slowest %d), %d bytes"
			% [times[25], times[49], text.length()]
		)
	)
	# A tick is 8,333 us. The fastest counts, so that a busy machine can't fail this.
	assert_true(times[0] < 4000, "took %d us" % times[0])
