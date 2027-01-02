extends "res://tests/test_case.gd"
## Rolling an item and what it says and gives (spec 0005).


func _rng(number := 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng


func _made(base: StringName, mods: Array[Dictionary] = []) -> GearItem:
	var item := GearItem.roll(_rng(), base, GearItem.Rarity.COMMON, 1, "warrior")
	item.mods = mods
	return item


func test_rarity_sets_how_many_mods_and_of_which_kind() -> void:
	for number in 60:
		var magic := GearItem.roll(
			_rng(number), &"plate_chest_b2", GearItem.Rarity.MAGIC, 40, "warrior"
		)
		assert_true(magic.mods.size() in [1, 2], "magic: 1 or 2")
		var rare := GearItem.roll(
			_rng(number), &"two_hand_axe_b2", GearItem.Rarity.RARE, 40, "warrior"
		)
		assert_true(rare.mods.size() in [3, 4, 5], "rare: 3 to 5")
		for item: GearItem in [magic, rare]:
			var prefixes := item.mods.filter(
				func(mod: Dictionary) -> bool:
					return GearTables.mods()[mod["id"]]["type"] == "prefix"
			)
			var most: int = GearItem.MOST_A_KIND[item.rarity]
			assert_true(prefixes.size() <= most, "prefixes")
			assert_true(item.mods.size() - prefixes.size() <= most, "suffixes")


func test_rolls_keep_to_slot_level_class_and_cloth() -> void:
	for number in 80:
		var item := GearItem.roll(
			_rng(number), &"leather_head_b2", GearItem.Rarity.RARE, 18, "ranger"
		)
		var seen := []
		for mod in item.mods:
			var row: Dictionary = GearTables.mods()[mod["id"]]
			assert_true("head" in row["slots"], "%s rolls on a helm" % mod["id"])
			assert_true(row["class"] in [null, "ranger"], "%s is for his class" % mod["id"])
			assert_true(mod["id"] not in [&"armor_flat", &"mana_barrier_flat"], "no other defence")
			assert_true(mod["id"] not in seen, "each mod once")
			seen.append(mod["id"])
			var reach := GearItem.range_of(mod, "head")
			assert_true(
				mod["value"] > reach.x - 0.001 and mod["value"] < reach.y + 0.001, "in its tier"
			)
			for tier: Dictionary in row["tiers"]:
				if int(tier["tier"]) == mod["tier"]:
					assert_true(int(tier["item_level"]) <= 18, "a tier of its level")


func test_a_weapon_counts_its_own_mods_in_its_damage() -> void:
	var axe := _made(
		&"two_hand_axe_b1",
		[
			{"id": &"added_fire", "value": 4.0, "tier": 1},
			{"id": &"weapon_damage_pct", "value": 50.0, "tier": 5}
		]
	)
	assert_eq(axe.damage(), Vector2((15 + 4) * 1.5, (21 + 4) * 1.5))
	assert_almost_eq(axe.stats()["damage"], 33.0, 0.001)
	assert_false(axe.stats().has("added"), "already in the damage")


func test_armour_counts_its_own_mods_in_its_defence() -> void:
	var coif := _made(
		&"plate_head_b1",
		[
			{"id": &"armor_flat", "value": 5.0, "tier": 1},
			{"id": &"defence_pct", "value": 20.0, "tier": 1}
		]
	)
	assert_almost_eq(coif.stats()["armor"], 18.0, 0.001)


func test_lines_read_as_words_with_their_number() -> void:
	assert_eq(GearItem.line_for("strength", 7.0), "+7 Strength")
	assert_eq(GearItem.line_for("added_fire", 4.0), "Adds 4 Fire damage")
	assert_eq(GearItem.line_for("life_regen_pct", 0.15), "Regenerate 0.15% of Life per second")
	for base: Dictionary in GearTables.bases().values():
		for stat: String in base["implicit"]:
			assert_false("# " in GearItem.line_for(stat, 1.0), "%s has words" % stat)
			assert_true(
				GearItem.WORDS.has(stat) or GearTables.mods().has(StringName(stat)),
				"%s has words of its own" % stat
			)


func test_every_base_has_a_picture_and_a_kind() -> void:
	for id: StringName in GearTables.bases():
		var item := _made(id)
		assert_true(ItemCell.picture_of(item) != null, "%s has a picture" % id)
		assert_true(GearItem.KINDS.has(item.slot()), "%s has a kind" % id)
