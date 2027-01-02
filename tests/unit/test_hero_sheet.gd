extends "res://tests/test_case.gd"
## What a hero wears, carries and comes to (spec 0010, rules 11 to 14).


func _item(base: StringName, mods: Array[Dictionary] = []) -> GearItem:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var item := GearItem.roll(rng, base, GearItem.Rarity.COMMON, 1, "warrior")
	item.mods = mods
	return item


func _sheet(level := 12) -> HeroSheet:
	return HeroSheet.new("warrior", level)


func test_wearing_swaps_the_two_places() -> void:
	var sheet := _sheet()
	var old := _item(&"plate_chest_b1")
	var new := _item(&"plate_chest_b2")
	sheet.worn["chest"] = old
	sheet.bag[7] = new
	assert_eq(sheet.wear_from_bag(7), "")
	assert_eq(sheet.worn["chest"], new)
	assert_eq(sheet.bag[7], old)


func test_a_two_hander_sends_both_hands_to_the_bag_or_stays_out() -> void:
	var sheet := _sheet()
	sheet.worn["main_hand"] = _item(&"one_hand_axe_b1")
	sheet.worn["off_hand"] = _item(&"shield_b1")
	for i in sheet.bag.size():
		sheet.bag[i] = _item(&"rope_belt")
	var sparth := _item(&"two_hand_axe_b1")
	sheet.bag[0] = sparth
	assert_eq(sheet.wear_from_bag(0), "Bag full")
	assert_eq(sheet.bag[0], sparth, "nothing changed")
	sheet.bag[5] = null
	assert_eq(sheet.wear_from_bag(0), "")
	assert_eq(sheet.worn["main_hand"], sparth)
	assert_eq(sheet.worn["off_hand"], null)
	assert_eq(sheet.bag.find(null), -1, "both old hands have a place")


func test_an_off_hand_puts_a_two_hander_away() -> void:
	var sheet := _sheet()
	sheet.worn["main_hand"] = _item(&"two_hand_axe_b1")
	sheet.bag[0] = _item(&"shield_b1")
	sheet.wear_from_bag(0)
	assert_eq(sheet.worn["main_hand"], null)
	assert_eq(sheet.worn["off_hand"].slot(), "shield")


func test_he_cannot_wear_what_is_too_high_or_not_his() -> void:
	var sheet := _sheet()
	assert_eq(sheet.refusal(_item(&"plate_head_b3")), "Needs level 21")
	assert_eq(sheet.refusal(_item(&"bow_b1")), "Only a Ranger can hold this")
	assert_eq(sheet.refusal(_item(&"runecloth_head_b1")), "", "any cloth is anyone's")
	sheet.bag[0] = _item(&"bow_b1")
	assert_true(sheet.wear_from_bag(0) != "")
	assert_true(sheet.bag[0] != null, "it stays in the bag")


func test_a_ring_takes_the_free_finger_first() -> void:
	var sheet := _sheet()
	var ring := _item(&"ruby_ring")
	assert_eq(sheet.places_for(ring)[0], "ring_1")
	sheet.worn["ring_1"] = ring
	assert_eq(sheet.places_for(ring)[0], "ring_2")


func test_sorting_loses_nothing_and_puts_the_best_first() -> void:
	var sheet := HeroSheet.SAMPLE.make("warrior")
	var before := sheet.bag.filter(func(item: Variant) -> bool: return item != null)
	sheet.sort_bag()
	assert_eq(sheet.bag.size(), HeroSheet.BAG_PLACES)
	for item: GearItem in before:
		assert_true(item in sheet.bag, "%s is still there" % item.title())
	assert_eq(sheet.bag[0].rarity, GearItem.Rarity.RARE)
	assert_eq(sheet.bag[before.size()], null)


## The worked example of spec 0010: more Armor on the line, but worse in both totals. The
## spec's hero also has what the average hero's skill points give, so his own numbers differ.
func test_the_totals_see_what_the_lines_hide() -> void:
	var sheet := _sheet(12)
	sheet.worn["main_hand"] = _item(&"two_hand_axe_b1")
	sheet.worn["chest"] = _item(
		&"plate_chest_b1",
		[{"id": &"stamina", "value": 6.0, "tier": 2}, {"id": &"strength", "value": 8.0, "tier": 2}]
	)
	for place: String in ["head", "gloves", "boots"]:
		sheet.worn[place] = _item(StringName("plate_%s_b1" % place))
	var new := _item(&"plate_chest_b2")
	var change := ItemTip.changes_from(sheet, new, "chest")
	assert_almost_eq(change["armor"], 9.0, 0.001)
	assert_almost_eq(change["strength"], -8.0, 0.001)
	var now := sheet.totals()
	var then := sheet.totals(sheet.with_item(new, "chest"))
	assert_almost_eq(now.defence("armor"), 47.0 * 1.02, 0.01)
	assert_eq(ItemTip.percent_change(then.damage_total(), now.damage_total()), -4)
	assert_true(ItemTip.percent_change(then.toughness_total(), now.toughness_total()) in [-1, -2])


func test_every_class_starts_as_a_hero_who_can_wear_his_things() -> void:
	for hero: String in HeroSheet.CLASSES:
		var sheet := HeroSheet.SAMPLE.make(hero)
		for place: String in sheet.worn:
			if sheet.worn[place] != null:
				assert_eq(sheet.refusal(sheet.worn[place]), "", "%s: %s" % [hero, place])
		assert_eq(sheet.skills.points_left(), 3, "%s has points to spend" % hero)
		assert_true(sheet.totals().damage_total() > 0.0)


func test_the_dodge_tells_the_class() -> void:
	for i in 3:
		assert_eq(HeroSheet.class_of(SandboxControls.DODGES[i]), HeroSheet.CLASSES[i])


func test_only_the_riveted_pieces_dress_him() -> void:
	assert_eq(Wardrobe.model_of(_item(&"plate_head_b1")), "")
	assert_eq(Wardrobe.model_of(null), "")
	for base: StringName in Wardrobe.MODELS:
		assert_true(ResourceLoader.exists(Wardrobe.model_of(_item(base))), "%s has a model" % base)


func _hero(worn: Array, level := 12, hero := "warrior") -> HeroTotals:
	return HeroTotals.new(hero, level, worn)


func _with(id: StringName, value: float, base := &"cord_torc") -> GearItem:
	return _item(base, [{"id": id, "value": value, "tier": 1}])


func test_each_weapon_swings_at_its_own_pace() -> void:
	var classes := {"two_hand_axe": "warrior", "bow": "ranger", "staff": "mage"}
	classes.merge({"one_hand_axe": "warrior", "dagger": "ranger", "wand": "mage"})
	for kind: String in classes:
		var weapon := _item(StringName(kind + "_b1"))
		var path: String = weapon.base["attack_data"]
		var basic: Dictionary = HeroTotals.rules()["basic_attacks"][classes[kind]]
		var seconds: float = basic["windup_seconds"] + basic["recovery_seconds"]
		if ResourceLoader.exists(path):
			seconds = (load(path) as AttackData).total_time()
		else:
			assert_true(kind in ["one_hand_axe", "dagger", "wand"], "%s has its data" % kind)
		var hero := _hero([weapon], 12, classes[kind])
		var pace := (1.0 + hero.speed_pct() / 100.0) / seconds
		assert_almost_eq(hero.attacks_a_second(), pace, 0.001)


func test_speed_and_crits_count_in_damage() -> void:
	var axe := _item(&"two_hand_axe_b1")
	var plain := _hero([axe]).damage_total()
	var fast := _hero([axe, _with(&"attack_speed_pct", 20.0)]).damage_total()
	assert_almost_eq(fast / plain, 1.2, 0.001)
	# 5% crits for half as much again are 1.025; 15% of them 1.075.
	var sharp := _hero([axe, _with(&"crit_chance", 10.0)]).damage_total()
	assert_almost_eq(sharp / plain, 1.075 / 1.025, 0.001)
	var hard := _hero([axe, _with(&"crit_damage", 100.0)]).damage_total()
	assert_almost_eq(hard / plain, 1.075 / 1.025, 0.001)


func test_block_and_resistance_count_in_toughness() -> void:
	var plain := _hero([]).toughness_total()
	var targe := _item(&"shield_b1")
	var behind := _hero([targe])
	assert_true(behind.block_share() > 0.0)
	assert_almost_eq(
		behind.toughness_total() / plain, 1.0 / (1.0 - behind.block_share() * 0.7), 0.01
	)
	var bare := _hero([_item(&"cord_torc")]).toughness_total()
	for id in HeroTotals.RESISTANCES:
		var counts := id != "chaos_res"
		var early := _hero([_with(StringName(id), 60.0)]).toughness_total()
		assert_eq(early > bare * 1.001, counts, "%s at level 12" % id)


func test_chaos_counts_from_the_level_the_balance_is_built_on() -> void:
	var from: int = HeroTotals.rules()["defences"]["chaos_counts_from_level"]
	assert_eq(from, 30)
	for level: int in [from - 1, from]:
		var with_it := _hero([_with(&"chaos_res", 60.0)], level).toughness_total()
		var without := _hero([_item(&"cord_torc")], level).toughness_total()
		assert_eq(with_it > without * 1.001, level == from, "level %d" % level)


func test_a_new_ring_takes_the_place_of_the_weaker_one() -> void:
	var sheet := _sheet()
	sheet.worn["main_hand"] = _item(&"two_hand_axe_b1")
	var strong := _with(&"strength", 30.0, &"ruby_ring")
	var weak := _with(&"strength", 1.0, &"ruby_ring")
	var new := _with(&"strength", 15.0, &"ruby_ring")
	for weak_at: String in ["ring_1", "ring_2"]:
		sheet.worn["ring_1"] = weak if weak_at == "ring_1" else strong
		sheet.worn["ring_2"] = weak if weak_at == "ring_2" else strong
		assert_eq(sheet.places_for(new)[0], weak_at)


func test_a_first_weapon_is_not_a_share_of_nothing() -> void:
	var then := _hero([_item(&"two_hand_axe_b1")])
	var words := ItemTip.damage_change(then, _hero([]))
	assert_true(words.begins_with("+") and not words.ends_with("%"), words)
	assert_eq(ItemTip.damage_change(then, then), ItemTip.NO_CHANGE)
