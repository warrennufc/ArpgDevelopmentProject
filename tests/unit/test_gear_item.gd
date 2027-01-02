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
	assert_eq(GearItem.line_for("skill_level", 1.0, "Ravager"), "+1 to Level of all Ravager Skills")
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


func _rolled(base: StringName, for_class: String, level: int, quality := 2) -> Array:
	var found := []
	for number in 300:
		found.append_array(GearItem.roll(_rng(number), base, quality, level, for_class).mods)
	return found


func _values(mods: Array, id: StringName, key := "value") -> Array:
	return (
		mods
		. filter(func(mod: Dictionary) -> bool: return mod["id"] == id)
		. map(func(mod: Dictionary) -> Variant: return mod[key])
	)


func test_a_staff_doubles_its_spell_damage() -> void:
	var staff := _values(_rolled(&"staff_b1", "mage", 1), &"spell_damage_pct")
	var wand := _values(_rolled(&"wand_b1", "mage", 1), &"spell_damage_pct")
	assert_eq([staff.min(), staff.max()], [8.0, 12.0])
	assert_eq([wand.min(), wand.max()], [4.0, 6.0])


func test_an_attribute_is_at_home_on_what_is_made_for_it() -> void:
	var made_for := {
		&"plate_head_b2": &"strength", &"bow_b2": &"agility", &"runecloth_head_b2": &"intellect"
	}
	for base: StringName in made_for:
		var mods := _rolled(base, "ranger", 18)
		var home := _values(mods, made_for[base]).size()
		for other: StringName in [&"strength", &"agility", &"intellect"]:
			if other != made_for[base]:
				var away := _values(mods, other).size()
				assert_true(home > away * 1.7, "%s: %d against %d" % [base, home, away])


func test_small_things_stop_at_tier_five_attack_speed() -> void:
	assert_eq(_values(_rolled(&"ruby_ring", "warrior", 80), &"attack_speed_pct", "tier").max(), 5)
	var axe := _values(_rolled(&"two_hand_axe_b2", "warrior", 80), &"attack_speed_pct", "tier")
	assert_true(axe.max() > 5, "a weapon goes on")


func test_stamina_comes_a_tier_better_on_the_chest() -> void:
	assert_eq(_values(_rolled(&"plate_chest_b1", "warrior", 1), &"stamina", "tier").min(), 2)
	assert_eq(_values(_rolled(&"plate_head_b1", "warrior", 1), &"stamina", "tier").max(), 1)


func test_only_rare_amulets_lift_skills_and_they_name_the_tree() -> void:
	assert_eq(_values(_rolled(&"iron_torc", "warrior", 80, 1), &"skill_level").size(), 0)
	var trees := _values(_rolled(&"iron_torc", "warrior", 80), &"skill_level", "tree")
	for tree: String in ["bulwark", "ravager", "warcry"]:
		assert_true(tree in trees, tree)
		assert_eq(SkillBook.tree_name(tree), tree.capitalize())


## A tier 6 mod needs item level 45, so its item needs level 36 (spec 0005).
func test_a_good_mod_raises_the_level_he_needs() -> void:
	var coif := _made(&"plate_head_b1")
	assert_eq(coif.level_needed(), 1)
	coif.mods = [{"id": &"strength", "value": 25.0, "tier": 6, "unlocked": 45}]
	assert_eq(coif.level_needed(), 36)
	for number in 40:
		var item := GearItem.roll(_rng(number), &"plate_head_b1", GearItem.Rarity.RARE, 20, "mage")
		assert_true(item.level_needed() <= 16, "never above what 80%% of its level asks")


func test_every_stat_has_a_name_for_when_it_is_lost() -> void:
	var stats := {"damage": 0, "crit_base": 0, "added": 0}
	for base: Dictionary in GearTables.bases().values():
		stats.merge(base["implicit"])
	for id: StringName in GearTables.mods():
		if id not in [&"weapon_damage_pct", &"defence_pct"] and not id.begins_with("added_"):
			stats[String(id).trim_suffix("_flat")] = 0
	for stat: String in stats:
		assert_true(GearItem.NAMES.has(stat), "%s has a name" % stat)
