extends "res://tests/test_case.gd"
## Data checks for the drop table (specs 0005 and 0010).

const PATH := "res://data/items/drops.json"
const FUNDAMENTALS := "res://data/balance/fundamentals.json"
const GOLD_PATH := "res://data/items/gold.json"
const RARITIES := {"common": 68.0, "magic": 25.0, "rare": 6.5, "unique": 0.5}


static func load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func test_every_rank_with_xp_has_a_row_everywhere() -> void:
	var table := load_json(PATH)
	var ranks: Array = (load_json(FUNDAMENTALS)["mobs"]["ranks"] as Dictionary).keys()
	ranks.sort()
	for row: Dictionary in [
		table["items_per_kill"], table["item_level_bonus"], table["rarity"]["rank_multiplier"]
	]:
		var named := row.keys()
		named.sort()
		assert_eq(named, ranks)


func test_a_stronger_rank_never_drops_less_or_worse() -> void:
	var table := load_json(PATH)
	var before := {"items": 0.0, "level": 0.0, "rarity": 0.0}
	for rank: String in ["normal", "magic", "rare", "boss"]:
		var row: Dictionary = table["items_per_kill"][rank]
		assert_true(row["chance"] > 0.0 and row["chance"] <= 1.0, rank)
		assert_true(row["min"] >= 1.0 and row["min"] <= row["max"], rank)
		var now := {
			"items": row["chance"] * (row["min"] + row["max"]) / 2.0,
			"level": table["item_level_bonus"][rank],
			"rarity": table["rarity"]["rank_multiplier"][rank],
		}
		for key: String in now:
			assert_true(now[key] >= before[key], "%s: %s" % [rank, key])
		before = now
	var boss: Dictionary = table["items_per_kill"]["boss"]
	assert_true(boss["sure_rares"] <= boss["min"], "more sure rares than items")


func test_the_numbers_the_specs_state() -> void:
	var table := load_json(PATH)
	var items: Dictionary = table["items_per_kill"]
	assert_almost_eq(float(items["normal"]["chance"]), 0.10, 0.0001)
	assert_almost_eq(float(items["magic"]["chance"]), 0.15, 0.0001)
	assert_eq(int(items["boss"]["min"]), 3)
	assert_eq(int(items["boss"]["sure_rares"]), 2)
	assert_eq(items["boss"].get("sure_rares_for_class"), true)
	var weights: Dictionary = table["rarity"]["weights"]
	assert_eq(weights.size(), RARITIES.size())
	for rarity: String in RARITIES:
		assert_almost_eq(float(weights[rarity]), RARITIES[rarity], 0.0001, rarity)
	assert_almost_eq(float(table["base"]["own_class"]), 0.75, 0.0001, "M's 75%")
	assert_almost_eq(float(table["level_requirement_share"]), 0.8, 0.0001)


func test_shares_add_up_and_mod_counts_fit() -> void:
	var table := load_json(PATH)
	var base: Dictionary = table["base"]
	var bands := 0.0
	for share: float in base["band_weights"]:
		bands += share
	assert_almost_eq(bands, 1.0, 0.0001, "bands")
	assert_true(base["own_material"] + base["own_hybrids"] <= 1.0, "materials")
	for rarity: String in table["rarity"]["mods"]:
		var most := 2 * int(table["rarity"]["most_of_a_kind"][rarity])
		var total := 0.0
		for count: String in table["rarity"]["mods"][rarity]:
			assert_true(int(count) <= most, "%s with %s mods" % [rarity, count])
			total += table["rarity"]["mods"][rarity][count]
		assert_almost_eq(total, 100.0, 0.0001, rarity)


func test_gold_knows_the_same_ranks() -> void:
	var piles: Dictionary = load_json(GOLD_PATH)["pile_multipliers"]
	for rank: String in load_json(PATH)["items_per_kill"]:
		assert_true(piles.has(rank), "gold has no pile for " + rank)


func test_an_item_lands_where_its_key_can_take_it() -> void:
	var table := load_json(PATH)
	var ground: Dictionary = table["ground"]
	var pick_up: Dictionary = table["pick_up"]
	assert_true(ground["nearest_m"] < ground["farthest_m"], "landing ring")
	assert_true(ground["farthest_m"] <= pick_up["key_m"], "out of reach beside the body")
	assert_true(ground["farthest_m"] < ground["farthest_when_full_m"], "the wider search")
	assert_true(pick_up["walk_to_m"] <= pick_up["key_m"], "walks closer than the key needs")
	assert_eq(int(pick_up["bag_places"]), 40)
