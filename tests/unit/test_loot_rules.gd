extends "res://tests/test_case.gd"
## What a kill drops (spec 0010, rule 1 and "How to test", Odds and Data).

const HEROES: Array[String] = ["warrior", "ranger", "mage"]
const KILLS := 100000
const ZONE_LEVEL := 40


func _rng(number := 477) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng


func _drops(kills: int, level: int, rank: String, hero: String, number := 477) -> Array[GearItem]:
	var rng := _rng(number)
	var items: Array[GearItem] = []
	for i in kills:
		items.append_array(LootRules.roll_items(rng, level, rank, hero))
	return items


func _percent(items: Array, test: Callable) -> float:
	return 100.0 * items.filter(test).size() / items.size()


func _is_held(item: GearItem) -> bool:
	return item.base.has("class")


func _is_armour(item: GearItem) -> bool:
	return item.base.has("material")


## The class whose armour it is: hybrids belong to the one whose material leads.
func _leads(item: GearItem) -> String:
	return LootRules.OWN_MATERIAL.find_key(item.base.get("main_material", item.base["material"]))


func _has_mod_of_another(item: GearItem, hero: String) -> bool:
	return item.mods.any(
		func(mod: Dictionary) -> bool:
			return GearTables.mods()[mod["id"]]["class"] not in [null, hero]
	)


## Spec 0005: the rarity split; M: three in four for his class.
func test_a_hundred_thousand_normal_kills() -> void:
	var items := _drops(KILLS, ZONE_LEVEL, "normal", "warrior")
	assert_almost_eq(items.size(), 10000, 300, "items")
	var shares := {0: [68.0, 1.5], 1: [25.0, 1.5], 2: [6.5, 0.8], 3: [0.5, 0.3]}
	for rarity: int in shares:
		assert_almost_eq(
			_percent(items, func(item: GearItem) -> bool: return item.rarity == rarity),
			shares[rarity][0],
			shares[rarity][1],
			GearItem.RARITY_NAMES[rarity]
		)
	var held := items.filter(_is_held)
	assert_almost_eq(
		_percent(held, func(item: GearItem) -> bool: return item.base["class"] == "warrior"),
		75.0,
		3.0,
		"weapons for his class"
	)
	for item in items:
		var his := item.for_class == "warrior"
		assert_true(item.for_class in ["", "warrior"] and item.item_level == ZONE_LEVEL)
		if _is_held(item):
			assert_eq(his, item.base["class"] == "warrior", "a weapon says whose it is")
		elif _is_armour(item):
			assert_eq(his, _leads(item) == "warrior", "armour says whose it is")
		elif his:
			assert_false(_has_mod_of_another(item, "warrior"), "his jewellery")
	_check_slots_and_bands(items)


func _check_slots_and_bands(items: Array[GearItem]) -> void:
	var slots: Dictionary = LootRules.numbers()["base"]["slot_weights"]
	var all := 0.0
	for weight: float in slots.values():
		all += weight
	for slot: String in slots:
		var share := _percent(
			items,
			func(item: GearItem) -> bool:
				return _is_held(item) if slot == "weapon" else item.slot() == slot
		)
		assert_almost_eq(share, 100.0 * slots[slot] / all, 1.5, slot)
	var armour := items.filter(_is_armour)
	var pure := _percent(
		armour, func(item: GearItem) -> bool: return item.base["material"] == "plate"
	)
	assert_almost_eq(pure, 50.0, 3.0, "plate")
	var his := _percent(armour, func(item: GearItem) -> bool: return _leads(item) == "warrior")
	assert_almost_eq(his - pure, 30.0, 3.0, "hybrids led by plate")
	var banded := items.filter(func(item: GearItem) -> bool: return item.base.has("band"))
	for band: int in [4, 3]:
		assert_almost_eq(
			_percent(banded, func(item: GearItem) -> bool: return int(item.base["band"]) == band),
			60.0 if band == 4 else 30.0,
			2.5,
			"band %d" % band
		)


func test_a_boss_gives_three_and_two_sure_rares_for_him() -> void:
	var rng := _rng()
	for hero in HEROES:
		var all := 0
		var rares := 0
		for i in 100:
			var items := LootRules.roll_items(rng, ZONE_LEVEL, "boss", hero)
			all += items.size()
			for item in items:
				rares += int(item.rarity == GearItem.Rarity.RARE)
				assert_eq(item.item_level, ZONE_LEVEL + 2)
			for sure: GearItem in items.slice(0, 2):
				assert_eq(sure.rarity, GearItem.Rarity.RARE, "the first two are rare")
				assert_eq(sure.for_class, hero)
				assert_false(_has_mod_of_another(sure, hero), "no other class's mod")
				if _is_held(sure):
					assert_eq(sure.base["class"], hero, "he can hold it")
				elif _is_armour(sure):
					assert_eq(_leads(sure), hero, "his material leads")
		assert_eq(all, 300)
		assert_true(rares >= 200, "%d rares" % rares)


func test_sure_armour_is_his_own_or_a_hybrid() -> void:
	var counts := {"own": 0, "all": 0}
	var rng := _rng()
	for i in 4000:
		for item: GearItem in LootRules.roll_items(rng, ZONE_LEVEL, "boss", "mage").slice(0, 2):
			if _is_armour(item):
				counts["all"] += 1
				counts["own"] += int(item.base["material"] == "runecloth")
	assert_almost_eq(100.0 * counts["own"] / counts["all"], 62.5, 3.0)
	for item: GearItem in _drops(200, 5, "boss", "mage"):
		assert_true(item.base.get("band", 1) == 1, "no hybrid that low")


func test_without_the_class_switch_a_quarter_is_for_somebody_else() -> void:
	var boss: Dictionary = LootRules.numbers()["items_per_kill"]["boss"]
	boss["sure_rares_for_class"] = false
	var rng := _rng()
	var sure: Array[GearItem] = []
	for i in 1000:
		sure.append_array(LootRules.roll_items(rng, ZONE_LEVEL, "boss", "ranger").slice(0, 2))
	boss["sure_rares_for_class"] = true
	assert_true(sure.all(func(item: GearItem) -> bool: return item.rarity == GearItem.Rarity.RARE))
	assert_almost_eq(
		_percent(sure, func(item: GearItem) -> bool: return item.for_class == ""), 23.0, 3.0
	)


func test_below_level_eleven_the_others_share_grows() -> void:
	var armour := _drops(6000, 5, "rare", "ranger").filter(_is_armour)
	var his := _percent(armour, func(item: GearItem) -> bool: return item.for_class == "ranger")
	assert_almost_eq(his, 100.0 * 50.0 / 70.0, 3.0)


func test_what_has_no_rank_pays_nothing() -> void:
	var rng := _rng()
	for rank: String in ["", "summoned", "dummy"]:
		for i in 100:
			assert_eq(LootRules.roll_items(rng, ZONE_LEVEL, rank, "mage").size(), 0, rank)
			assert_eq(LootRules.roll_gold(rng, ZONE_LEVEL, rank), 0, rank)


func test_rank_sets_number_level_and_rarity() -> void:
	assert_almost_eq(_drops(20000, 20, "magic", "mage").size(), 3000, 200)
	var rng := _rng()
	for rank: String in ["rare", "elite"]:
		var seen := {}
		for i in 200:
			var items := LootRules.roll_items(rng, 20, rank, "mage")
			seen[items.size()] = true
			assert_eq(items[0].item_level, 22)
		assert_eq(seen.size(), 2, "one or two")
		assert_true(seen.has(1) and seen.has(2), rank)
	# 2.5 times the weight of magic, rare and unique, and common as it was.
	var found := _drops(6000, 20, "rare", "mage")
	assert_almost_eq(
		_percent(found, func(item: GearItem) -> bool: return item.rarity == 0), 45.9, 2.0
	)


## PLACEHOLDER (#477): until uniques are written one is a rare with five mods.
func test_a_unique_has_five_mods() -> void:
	for number in 100:
		var item := GearItem.roll(
			_rng(number), &"plate_chest_b4", GearItem.Rarity.UNIQUE, 40, "warrior"
		)
		assert_eq(item.mods.size(), 5)
		assert_eq(item.rarity, GearItem.Rarity.UNIQUE, "it keeps its colour")


func test_mods_keep_to_class_level_and_number() -> void:
	var items: Array[GearItem] = []
	for level: int in [1, 10, 30, 60, 100]:
		items.append_array(_drops(400, level, "rare", "mage"))
	for item in items:
		var kinds := {"prefix": 0, "suffix": 0}
		for mod in item.mods:
			var row: Dictionary = GearTables.mods()[mod["id"]]
			kinds[row["type"]] += 1
			assert_true(item.slot() in row["slots"], "%s on %s" % [mod["id"], item.slot()])
			if _is_held(item):
				assert_true(row["class"] in [null, item.base["class"]], "a weapon's own class")
			assert_eq(mod["id"] == &"skill_level", mod.has("tree"), "a skill level has a tree")
		for kind: String in kinds:
			assert_true(kinds[kind] <= GearItem.MOST_A_KIND.get(item.rarity, 0), kind)
		if item.rarity == GearItem.Rarity.MAGIC:
			assert_true(item.mods.size() in [1, 2], "magic: one or two")
		elif item.rarity == GearItem.Rarity.RARE:
			# The targe runs out of prefixes, so it may stop at three suffixes and one (0005).
			assert_true(item.mods.size() in [3, 4, 5], "rare: three to five")


func test_plate_rolls_strength_three_times_as_often() -> void:
	var count := {&"strength": 0, &"agility": 0, &"intellect": 0}
	var rng := _rng()
	for i in 3000:
		var item := GearItem.roll(
			rng, &"plate_boots_b4", GearItem.Rarity.MAGIC, ZONE_LEVEL, "warrior"
		)
		for mod in item.mods:
			if count.has(mod["id"]):
				count[mod["id"]] += 1
	var rest: float = (count[&"agility"] + count[&"intellect"]) / 2.0
	assert_almost_eq(count[&"strength"] / rest, 3.0, 0.5)


## The notes in gear_mods.json that loot_sim.py follows.
func test_the_notes_of_the_mod_table_hold() -> void:
	assert_eq(GearItem.value_of(&"spell_damage_pct", 1, 1.0, "staff"), 12.0)
	assert_eq(GearItem.value_of(&"spell_damage_pct", 1, 1.0, "wand"), 6.0)
	var second := GearItem.value_of(&"stamina", 2, 1.0, "head")
	assert_eq(GearItem.value_of(&"stamina", 1, 1.0, "chest"), second, "chest: one tier up")
	assert_eq(GearItem.value_of(&"stamina", 1, 1.0, "shield"), second)
	assert_eq(
		GearItem.value_of(&"cast_speed_pct", 1, 0.0, "staff"),
		GearItem.value_of(&"cast_speed_pct", 2, 0.0, "focus")
	)
	var rng := _rng()
	var highest := 0
	for i in 1500:
		var ring := GearItem.roll(rng, &"ruby_ring", GearItem.Rarity.RARE, 100, "warrior")
		for mod in ring.mods:
			if mod["id"] == &"attack_speed_pct":
				highest = maxi(highest, mod["tier"])
		var torc := GearItem.roll(rng, &"cord_torc", GearItem.Rarity.MAGIC, 100, "warrior")
		for mod in torc.mods:
			assert_true(mod["id"] != &"skill_level", "skill levels: rare torcs only")
	assert_eq(highest, 5, "attack speed on a ring")


func test_the_level_it_needs_follows_its_best_tier() -> void:
	var item := GearItem.roll(
		_rng(), &"plate_chest_b4", GearItem.Rarity.COMMON, ZONE_LEVEL, "warrior"
	)
	assert_eq(item.level_needed(), 31, "its base")
	item.add_mod(&"strength", 6, 0.5)
	assert_eq(item.level_needed(), 36, "80% of 45")
	item = GearItem.roll(_rng(), &"ruby_ring", GearItem.Rarity.COMMON, 20, "warrior")
	item.add_mod(&"strength", 3, 0.5)
	assert_eq(item.level_needed(), 13, "80% of 16 is 12.8: he waits for 13")


func test_gold_follows_its_lines() -> void:
	var rng := _rng()
	var piles := 0
	var sum := 0
	for i in 40000:
		var gold := LootRules.roll_gold(rng, ZONE_LEVEL, "normal")
		if gold > 0:
			assert_true(gold >= 11 and gold <= 32, "%d gold" % gold)
			piles += 1
			sum += gold
	assert_almost_eq(piles / 40000.0, 0.295, 0.01)
	assert_almost_eq(float(sum) / piles, 21.5, 0.5)
	for rank: String in ["rare", "elite", "boss"]:
		for i in 300:
			assert_true(LootRules.roll_gold(rng, 100, rank) > 0, "%s always pays" % rank)
	for i in 300:
		assert_true(LootRules.roll_gold(rng, 1, "boss") in [4, 8, 12], "four times 1 to 3")


func test_one_seed_gives_one_hoard() -> void:
	var said := func(item: GearItem) -> String: return str(item.base["id"], item.mods)
	assert_eq(_drops(50, 30, "boss", "mage").map(said), _drops(50, 30, "boss", "mage").map(said))
