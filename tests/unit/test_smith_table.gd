extends "res://tests/test_case.gd"
## Data checks for the town smith's numbers (spec 0012).

const PATH := "res://data/items/smith.json"
const DROPS := "res://data/items/drops.json"
const BASES := "res://data/items/gear_bases.json"
const MODS := "res://data/items/gear_mods.json"
const DEALS := ["raise_to_magic", "raise_to_rare", "renew", "rework"]
const TWO_HANDED := ["two_hand_axe", "bow", "staff"]


static func load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func test_every_deal_has_a_price_in_gold_and_silver() -> void:
	var deals: Dictionary = load_json(PATH)["deals"]
	var named := deals.keys()
	named.sort()
	assert_eq(named, DEALS)
	for deal: String in deals:
		assert_true(deals[deal]["base_prices"] > 0.0, deal)
		assert_true(deals[deal]["silver"] > 0.0, deal)


func test_a_rarer_item_breaks_into_more_silver_and_a_common_one_into_none() -> void:
	var silver: Dictionary = load_json(PATH)["silver_from_breaking"]
	var before := -1.0
	for rarity: String in load_json(DROPS)["rarity"]["weights"]:
		assert_true(silver.has(rarity), rarity)
		assert_true(silver[rarity] > before, rarity)
		before = silver[rarity]
	assert_eq(int(silver["common"]), 0)


func test_nobody_gains_silver_by_raising_and_breaking_up() -> void:
	var table := load_json(PATH)
	var silver: Dictionary = table["silver_from_breaking"]
	var deals: Dictionary = table["deals"]
	assert_true(deals["raise_to_magic"]["silver"] > silver["magic"])
	assert_true(deals["raise_to_rare"]["silver"] > silver["rare"])


func test_every_weapon_has_its_factor_and_both_hands_cost_the_same() -> void:
	var times: Dictionary = load_json(PATH)["weapon_times"]
	var weapons := {}
	for base: Dictionary in load_json(BASES)["bases"]:
		if base.has("damage"):
			weapons[base["slot"]] = true
	assert_eq(times.size(), weapons.size())
	for slot: String in weapons:
		assert_true(times.has(slot), slot)
	for slot: String in TWO_HANDED:
		assert_almost_eq(float(times[slot]), 3.0, 0.0001, slot)
	# A targe or a lantern costs what armour does, and skeans come in pairs.
	assert_almost_eq(float(times["one_hand_axe"]) + 1.0, 3.0, 0.0001)
	assert_almost_eq(float(times["wand"]) + 1.0, 3.0, 0.0001)
	assert_almost_eq(float(times["dagger"]) * 2.0, 3.0, 0.0001)


func test_the_smith_stays_below_the_best_find() -> void:
	var table := load_json(PATH)
	assert_true(int(table["tiers_below_finds"]) >= 1)
	var known := {}
	for mod: Dictionary in load_json(MODS)["mods"]:
		known[mod["id"]] = true
	for mod: String in table["never_makes"]:
		assert_true(known.has(mod), mod)
