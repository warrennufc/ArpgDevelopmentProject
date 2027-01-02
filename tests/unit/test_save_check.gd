# gdlint: disable=max-public-methods
extends "res://tests/support/save_case.gd"
## Spec 0011, rules 14 to 16: each row of rule 15's table, with every number also as "12",
## -1 and 1e999, and files that are no save at all. What is wrong costs only itself.

const MORNE := "act2_slieve_morne"


## The example with one value changed, as the game would read it. "ENDLESS" stands for 1e999
## and "MINUS" for -1e999, which test_1e999_is_endless sends through JSON.
func _with(way: Array, value: Variant) -> Dictionary:
	var data := example()
	var at: Variant = data
	for step: Variant in way.slice(0, -1):
		at = at[step]
	at[way.back()] = _meant(as_read(value))
	return data


func _meant(value: Variant) -> Variant:
	if value is Dictionary:
		for key: Variant in value:
			value[key] = _meant(value[key])
	elif value is Array:
		return value.map(_meant)
	elif value is String and value in ["ENDLESS", "MINUS"]:
		return INF if value == "ENDLESS" else -INF
	return value


func _without(way: Array) -> Dictionary:
	var data := example()
	var at: Variant = data
	for step: Variant in way.slice(0, -1):
		at = at[step]
	at.erase(way.back())
	return data


## The record as data, so that two can be compared but for one thing.
func _data(record: HeroRecord) -> Dictionary:
	return JSON.parse_string(HeroRecord.as_text(record.photograph()))


## Reads the example with one fault and checks that everything else came through.
func _costs_only(way: Array, value: Variant, becomes: Variant) -> SaveCheck:
	var data := _with(way, value)
	assert_eq(SaveCheck.state_of(data), SaveCheck.State.WHOLE, str(way))
	var check := SaveCheck.read(data)
	var right := example()
	var at: Variant = right
	for step: Variant in way.slice(0, -1):
		at = at[step]
	at[way.back()] = becomes
	assert_eq(_data(check.record), as_read(right), "%s as %s:" % [way, value])
	return check


func test_what_is_no_save_is_quietly_damaged() -> void:
	var rubbish := {
		"empty": PackedByteArray(),
		"zeros": PackedByteArray([0, 0, 0, 0]),
		"list": "[]".to_utf8_buffer(),
		"number": "12".to_utf8_buffer(),
		"nothing": "null".to_utf8_buffer(),
		"half": JSON.stringify(example()).left(900).to_utf8_buffer(),
		"deep list": ("[".repeat(1000) + "]".repeat(1000)).to_utf8_buffer(),
		"very deep": "[".repeat(500000).to_utf8_buffer(),
		"no utf-8": PackedByteArray([0x7b, 0xff, 0xfe, 0xc0, 0x7d]),
		"2 MB": ('{"version": 1, "x": "' + "a".repeat(2097152) + '"}').to_utf8_buffer(),
	}
	for name: String in rubbish:
		var started := Time.get_ticks_msec()
		var data: Variant = SaveCheck.parse(rubbish[name])
		assert_eq(SaveCheck.state_of(data), SaveCheck.State.DAMAGED, name)
		assert_true(Time.get_ticks_msec() - started < 1000, name + " took too long")


func test_1e999_is_endless() -> void:
	var text := JSON.stringify(example()).replace("312.0", "1e999").replace("1180.5", "-1e999")
	var data: Dictionary = SaveCheck.parse(text.to_utf8_buffer())
	assert_eq([data["hero"]["gold"], data["hero"]["xp"]], [INF, -INF])
	assert_eq(SaveCheck.read(data).record.xp, 0.0)


func test_a_save_larger_than_1_mb_is_not_read_even_when_it_is_whole() -> void:
	var data := example()
	data["more"] = "a".repeat(SaveCheck.LARGEST)
	assert_eq(SaveCheck.parse(JSON.stringify(data).to_utf8_buffer()), null)


func test_version_class_body_and_level_decide_whether_it_is_a_save() -> void:
	var bad := {
		"version": ["1", 0, -1, 0.5, "ENDLESS", null, [], {}],
		"class": ["Warrior", "monk", "", 1, null, []],
		"body": ["", "Male", 1, null, {}],
		"level": ["12", 0, -1, 101, 16.5, "ENDLESS", null, [16]],
	}
	for key: String in bad:
		for value: Variant in bad[key]:
			var way := [key] if key == "version" else ["hero", key]
			var data := _with(way, value)
			assert_eq(SaveCheck.state_of(data), SaveCheck.State.DAMAGED, "%s %s" % [key, value])
		if key != "version":
			assert_eq(SaveCheck.state_of(_without(["hero", key])), SaveCheck.State.DAMAGED, key)
	for value: Variant in [null, [], "x", 3]:
		assert_eq(SaveCheck.state_of(_with(["hero"], value)), SaveCheck.State.DAMAGED)
	assert_eq(SaveCheck.state_of(_with(["version"], 2)), SaveCheck.State.NEWER)
	assert_eq(SaveCheck.state_of(example()), SaveCheck.State.WHOLE)


func test_gold_count_and_time_take_the_nearest_allowed_value() -> void:
	var most := {
		["count"]: SaveCheck.MOST_COUNT,
		["hero", "gold"]: SaveCheck.MOST_MONEY,
		["hero", "seconds_played"]: SaveCheck.MOST_MONEY,
	}
	for way: Array in most:
		for value: Variant in ["12", -1, null, [], {}, "MINUS"]:
			assert_true(_costs_only(way, value, 0.0).needs_copy(), str(way))
		_costs_only(way, "ENDLESS", float(most[way]))
		_costs_only(way, 1e300, float(most[way]))
	# Silver is spec 0012's; a save without it is as good as any.
	assert_eq(SaveCheck.read(_with(["hero", "silver"], 34)).record.silver, 34)
	assert_eq(SaveCheck.read(_with(["hero", "silver"], -1)).record.silver, 0)
	assert_eq(SaveCheck.read(_with(["hero", "silver"], "12")).record.silver, 0)


func test_xp_below_0_or_no_number_is_0() -> void:
	for value: Variant in ["12", -1, "ENDLESS", "MINUS", null, []]:
		_costs_only(["hero", "xp"], value, 0.0)


func test_more_xp_than_the_level_needs_gives_the_levels() -> void:
	var needs := HeroSheet.new("warrior", 16).xp_to_next()
	var check := SaveCheck.read(_with(["hero", "xp"], needs + 5.0))
	assert_eq(check.record.level, 17)
	assert_almost_eq(check.record.xp, 5.0)
	assert_eq(check.messages(), ["You gained 1 level"] as Array[String])
	check = SaveCheck.read(_with(["hero", "xp"], needs - 0.1))
	assert_eq(check.record.level, 16)
	assert_eq(check.faults.size(), 0)
	check = SaveCheck.read(_with(["hero", "xp"], 1e300))
	assert_eq([check.record.level, check.record.xp], [100, 0.0])


func test_points_he_cannot_have_spent_all_come_back() -> void:
	var bad := {
		"unknown talent": {"cleave": 5, "juggling": 1},
		"another class's": {"ember_bolt": 1},
		"the core skill": {"sundering_strike": 1},
		"over its highest": {"cleave": 6},
		"too many points": {"cleave": 5, "headlong": 5, "blood_up": 3, "shield_bash": 3},
		"tier not opened": {"cleave": 4, "open_veins": 1},
		"open only by its own tier": {"open_veins": 3, "reapers_spin": 2},
		"as text": {"cleave": "5"},
		"below 0": {"cleave": -1},
		"endless": {"cleave": "ENDLESS"},
		"half a point": {"cleave": 1.5},
		"no list": [],
		"nothing": null,
	}
	for name: String in bad:
		var check := SaveCheck.read(_with(["skills", "ranks"], bad[name]))
		assert_eq(check.record.ranks, {}, name)
		assert_eq(check.messages().size(), 1, name + " is said")
		assert_eq(check.record.to_sheet().skills.points_left(), 15, name)
		assert_eq(check.record.slots, ["sundering_strike", "", "", "", ""] as Array[String], name)
		assert_eq(check.record.worn.size(), 3, name + " costs only the points")
	var capstone := {"cleave": 5, "headlong": 5, "blood_up": 3, "reapers_spin": 5, "open_veins": 3}
	capstone["red_harvest"] = 1
	var data := _with(["skills", "ranks"], capstone)
	data["hero"]["level"] = 29
	assert_eq(SaveCheck.read(data).record.ranks, {}, "a capstone needs level 30")
	data["hero"]["level"] = 30
	assert_eq(SaveCheck.read(data).record.ranks.size(), 6)


func test_points_the_game_lets_him_spend_are_all_right() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 60:
		var sheet := HeroSheet.new(HeroSheet.CLASSES[i % 3], rng.randi_range(1, 100))
		var ids := sheet.skills.skills.keys()
		for attempt in 600:
			sheet.skills.spend(ids[rng.randi_range(0, ids.size() - 1)])
		var record := HeroRecord.new()
		record.take(sheet)
		record.id = "a"
		var check := SaveCheck.read(_data(record))
		assert_eq(check.faults, [] as Array[Dictionary])
		assert_eq(check.record.ranks.size(), sheet.skills.points.size())


func test_a_slot_with_a_skill_he_lacks_is_empty() -> void:
	for value: Variant in ["juggling", "iron_oath", "blood_up", "cleave", 12, null, []]:
		# "cleave" is on the second slot already; "blood_up" is passive.
		_costs_only(["skills", "slots", 2], value, "")
	assert_eq(
		SaveCheck.read(_with(["skills", "slots"], "cleave")).record.slots,
		["", "", "", "", ""] as Array[String]
	)


func test_an_unknown_item_is_left_out_and_named() -> void:
	var axe: Dictionary = example()["bag"][1]
	for change: Array in [
		["base", "moon_helm_b9", "Moon Helm B 9"],
		["base", 12, "An unknown item"],
		["mods", [{"id": "flying", "tier": 1, "roll": 0.5}], _chest_name()],
		["mods", [{"id": "strength", "tier": 99, "roll": 0.5}], _chest_name()],
		["mods", [{"id": "strength", "tier": "1", "roll": 0.5}], _chest_name()],
		["mods", [{"id": "strength", "tier": -1, "roll": 0.5}], _chest_name()],
		["mods", [{"id": "strength", "tier": "ENDLESS", "roll": 0.5}], _chest_name()],
		["mods", ["strength"], _chest_name()],
	]:
		var item := axe.duplicate(true)
		item[change[0]] = change[1]
		var check := SaveCheck.read(_with(["bag", 1], item))
		assert_eq(check.record.bag[1], null, str(change))
		assert_eq(check.record.worn.size(), 3, "the rest stays")
		assert_eq(check.messages(), [change[2] + " could not be kept"] as Array[String])
		assert_true(check.needs_copy())
	for value: Variant in ["x", 12, [], true]:
		assert_eq(SaveCheck.read(_with(["bag", 1], value)).messages().size(), 1)


func _chest_name() -> String:
	return GearTables.bases()[&"plate_chest_b2"]["name"]


func test_past_the_fortieth_place_things_are_left_out() -> void:
	var chest: Dictionary = example()["bag"][1]
	var bag := []
	bag.resize(39)
	bag.append_array([chest, null, chest])
	var check := SaveCheck.read(_with(["bag"], bag))
	assert_eq(check.record.bag.size(), 40)
	assert_not_null(check.record.bag[39])
	assert_eq(check.messages(), [_chest_name() + " could not be kept"] as Array[String])


func test_what_he_cannot_wear_goes_into_the_bag() -> void:
	var chest: Dictionary = example()["bag"][1]
	var bow := chest.duplicate()
	bow["base"] = "bow_b1"
	var targe := chest.duplicate()
	targe["base"] = "shield_b1"
	var late := chest.duplicate()
	late["base"] = "plate_head_b3"
	for wrong: Array in [
		["head", chest], ["tail", chest], ["main_hand", bow], ["off_hand", targe], ["head", late]
	]:
		var data := _with(["worn", wrong[0]], wrong[1])
		var check := SaveCheck.read(data)
		assert_false(check.record.worn.has(wrong[0]) and wrong[0] != "off_hand", str(wrong))
		var moved: GearItem = check.record.bag[0]
		assert_eq(String(moved.base["id"]), wrong[1]["base"], str(wrong))
		assert_eq(check.messages().size(), 1)
		data["bag"] = []
		for i in 40:
			data["bag"].append(chest)
		check = SaveCheck.read(data)
		assert_eq(check.messages(), [moved.title() + " could not be kept"] as Array[String])


func test_a_two_hander_and_a_targe_are_never_worn_together() -> void:
	var targe: Dictionary = example()["bag"][1]
	targe["base"] = "shield_b1"
	var worn := SaveCheck.read(_with(["worn", "off_hand"], targe)).record.worn
	assert_true(worn.has("main_hand"))
	assert_false(worn.has("off_hand"))


func test_dice_beyond_their_range_take_the_nearer_end() -> void:
	for way: Array in [["worn", "main_hand", "mods", 0, "roll"], ["worn", "ring_1", "base_roll"]]:
		for pair: Array in [[-1, 0.0], [1.5, 1.0], ["ENDLESS", 1.0], ["MINUS", 0.0]]:
			assert_true(_costs_only(way, pair[0], pair[1]).needs_copy())


func test_missing_dice_are_the_middle_and_nobody_is_told() -> void:
	var ring := SaveCheck.read(_without(["worn", "ring_1", "base_roll"]))
	assert_eq(ring.record.worn["ring_1"].implicit, {"fire_res": 25.0})
	assert_false(ring.needs_copy())
	assert_eq(ring.messages().size(), 0)
	var axe := SaveCheck.read(_without(["worn", "main_hand", "mods", 1, "roll"]))
	assert_eq(axe.record.worn["main_hand"].mods[1]["roll"], 0.5)
	assert_false(axe.needs_copy())
	_costs_only(["worn", "ring_1", "base_roll"], "12", 0.5)
	# On a base without a range it means nothing.
	var helm := _with(["worn", "head", "base_roll"], 0.9)
	assert_eq(_data(SaveCheck.read(helm).record), example())
	assert_eq(SaveCheck.read(helm).faults.size(), 0)


func test_the_small_things_of_an_item() -> void:
	_costs_only(["bag", 1, "item_level"], "12", 1.0)
	_costs_only(["bag", 1, "item_level"], -1, 1.0)
	_costs_only(["bag", 1, "item_level"], "ENDLESS", 100.0)
	_costs_only(["bag", 1, "rarity"], "shiny", "common")
	_costs_only(["worn", "main_hand", "rarity"], 3, "magic")
	_costs_only(["bag", 1, "for_class"], "monk", "")
	_costs_only(["bag", 1, "mods"], null, [])
	var mods := []
	for i in 500:
		mods.append({"id": "strength", "tier": 1, "roll": 0.5})
	assert_eq(SaveCheck.read(_with(["bag", 1, "mods"], mods)).record.bag[1].mods.size(), 6)


func test_a_skill_level_keeps_its_tree() -> void:
	var mod := {"id": "skill_level", "tier": 6, "roll": 0.5, "tree": "ravager"}
	_costs_only(["bag", 1, "mods"], [mod], [mod])
	var right := mod.duplicate()
	right.erase("tree")
	for unknown: Variant in ["gardening", "", 12, null, ["ravager"]]:
		mod["tree"] = unknown
		var check := _costs_only(["bag", 1, "mods"], [mod], [right])
		assert_true(check.needs_copy(), "the file with the old tree is kept")
		assert_eq(check.record.bag[1].mods[0]["value"], 1.0, "the item stays")


func test_what_the_world_no_longer_has_is_forgotten_silently() -> void:
	var hidden := [5022.0]
	var dead := ["zones", MORNE, "dead"]
	var cases := [
		[["story", 1], "moon_landing", ["washed_ashore"], ["story"]],
		[["story"], 12, [], ["story"]],
		[["waypoints", 1], "act9_moon", null, ["waypoints"]],
		[dead + ["p99_gone"], [0], {"p01_road_wolves": [0, 1, 2, 3, 4]}, dead],
		[
			dead + ["p01_road_wolves"],
			[0, 5, -1, "1", "ENDLESS", 2.5],
			{"p01_road_wolves": [0]},
			dead
		],
		[dead, "x", {}, dead],
		[["zones", MORNE, "explored"], [5021], hidden, ["zones", MORNE, "explored"]],
		[["zones", MORNE, "explored"], [5021, 2], hidden, ["zones", MORNE, "explored"]],
		[["zones", MORNE, "explored"], [-1, 5023], hidden, ["zones", MORNE, "explored"]],
		[["zones", MORNE, "explored"], ["5022"], hidden, ["zones", MORNE, "explored"]],
		[["zones", MORNE, "explored"], ["ENDLESS"], hidden, ["zones", MORNE, "explored"]],
		[["zones", "act9_moon"], {"dead": {}, "explored": [1]}, example()["zones"], ["zones"]],
		[["zones"], [], {}, ["zones"]],
	]
	for row: Array in cases:
		var check := SaveCheck.read(_with(row[0], row[1]))
		assert_false(check.needs_copy(), str(row[0]))
		assert_eq(check.messages().size(), 0, str(row[0]))
		assert_true(check.faults.size() > 0, str(row[0]))
		var right := example()
		var at: Variant = right
		for step: String in row[3].slice(0, -1):
			at = at[step]
		if row[2] == null:
			at[row[3].back()].remove_at(1)
		else:
			at[row[3].back()] = as_read(row[2])
		assert_eq(_data(check.record), right, str(row[0]))


func test_a_place_that_is_gone() -> void:
	# No town square and no campfire on the mountain.
	for at: Variant in ["town", "campfire", "moon", 3, null]:
		_costs_only(["place", "at"], at, "start")
	for place: Variant in [{"zone": "act9_moon", "at": "waypoint"}, {}, 12, null]:
		var check := _costs_only(["place"], place, {"zone": "act1_ballywrack", "at": "town"})
		assert_false(check.needs_copy())
	var data := _with(["place", "zone"], "act9_moon")
	data["waypoints"] = ["act1_drowned_strand"]
	var record := SaveCheck.read(data).record
	assert_eq([record.zone, record.at], ["act1_drowned_strand", "start"], "no town yet")


func test_a_missing_word_or_part_costs_only_itself() -> void:
	for key: String in ["id", "count", "saved_at", "place", "skills", "worn", "bag", "story"]:
		var check := SaveCheck.read(_without([key]))
		assert_eq(check.record.level, 16, key)
		assert_true(check.faults.size() > 0, key)
	assert_eq(SaveCheck.id_of({"id": "a".repeat(5000)}), "")
	assert_eq(SaveCheck.id_of({"id": 12}), "")


## Every value of the example, one after the other, as every kind of rubbish: no script
## error, and always something the game can show.
func test_any_value_as_any_rubbish() -> void:
	var deep: Variant = JSON.parse_string("[".repeat(1000) + "]".repeat(1000))
	assert_true(deep is Array)
	var ways: Array = []
	_collect(example(), [], ways)
	assert_true(ways.size() > 80)
	var started := Time.get_ticks_msec()
	for way: Array in ways:
		for value: Variant in [
			"12", -1, "ENDLESS", null, true, [], {}, [[]], {"a": 1}, "DEEP", 0.5
		]:
			var data := _with(way, value)
			if value is String and value == "DEEP":
				_put_at(data, way, deep)
			if SaveCheck.state_of(data) != SaveCheck.State.WHOLE:
				continue
			var record := SaveCheck.read(data).record
			var sheet := record.to_sheet()
			sheet.totals()
			var again := SaveCheck.read(_data(record))
			again.faults = again.faults.filter(
				func(fault: Dictionary) -> bool: return fault["what"] != "id"
			)
			assert_eq(again.faults, [] as Array[Dictionary], "%s %s" % [way, value])
	print("Rubbish in %d values: %d ms" % [ways.size(), Time.get_ticks_msec() - started])


func _put_at(data: Variant, way: Array, value: Variant) -> void:
	for step: Variant in way.slice(0, -1):
		data = data[step]
	data[way.back()] = value


func _collect(from: Variant, way: Array, into: Array) -> void:
	if from is Dictionary or from is Array:
		for key: Variant in from.size() if from is Array else from:
			into.append(way + [key])
			_collect(from[key], way + [key], into)


func test_the_largest_file_of_rubbish_is_read_in_time() -> void:
	var data := example()
	data["bag"] = []
	for i in 9000:
		data["bag"].append({"base": "ruby_ring", "mods": []})
	data["worn"] = {}
	for i in 9000:
		data["worn"]["x%d" % i] = {"base": "ruby_ring"}
	data["zones"][MORNE]["explored"] = []
	for i in 100000:
		data["zones"][MORNE]["explored"].append(0)
	var bytes_now := JSON.stringify(data).to_utf8_buffer()
	assert_true(bytes_now.size() > 600000 and bytes_now.size() < SaveCheck.LARGEST)
	var started := Time.get_ticks_msec()
	var check := SaveCheck.read(SaveCheck.parse(bytes_now))
	var took := Time.get_ticks_msec() - started
	assert_true(took < 1000, "%d bytes took %d ms" % [bytes_now.size(), took])
	assert_eq(check.faults.size(), SaveCheck.MOST_FAULTS)


func test_every_boss_step_of_the_story_is_known() -> void:
	for step: String in ["washed_ashore", "wrack_mother_dead"]:
		assert_true(step in SaveZones.steps())
