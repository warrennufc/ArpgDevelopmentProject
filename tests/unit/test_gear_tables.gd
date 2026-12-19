extends "res://tests/test_case.gd"
## Data checks for the generated gear tables (spec 0005). They run against the
## JSON so CI catches a bad regeneration before any item loader exists.

const BASES_PATH := "res://data/items/gear_bases.json"
const MODS_PATH := "res://data/items/gear_mods.json"
const GENERATOR := "tools/design/gen_gear_tables.py"
const TIER_ITEM_LEVELS := [1, 8, 16, 25, 35, 45, 55, 65, 75, 85]


static func load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	return data if data is Dictionary else {}


func test_both_files_name_their_generator() -> void:
	for path in [BASES_PATH, MODS_PATH]:
		var data := load_json(path)
		assert_eq(data.get("generated_by"), GENERATOR, path)
		assert_true(
			str(data.get("do_not_edit", "")).contains(GENERATOR), path + " lacks do_not_edit"
		)


func test_tier_item_levels_match_spec() -> void:
	var levels: Array = load_json(MODS_PATH).get("tier_item_levels", [])
	assert_eq(levels.size(), TIER_ITEM_LEVELS.size(), "tier count")
	for i in mini(levels.size(), TIER_ITEM_LEVELS.size()):
		assert_eq(int(levels[i]), TIER_ITEM_LEVELS[i], "tier %d item level" % (i + 1))


func test_mod_tiers_rise_without_overlap() -> void:
	var mods: Array = load_json(MODS_PATH).get("mods", [])
	assert_eq(mods.size(), 35, "mod count")
	for mod: Dictionary in mods:
		var prev: Dictionary = {}
		for tier: Dictionary in mod["tiers"]:
			var label := "%s T%d" % [mod["id"], int(tier["tier"])]
			assert_eq(int(tier["item_level"]), TIER_ITEM_LEVELS[int(tier["tier"]) - 1], label)
			assert_true(tier["min"] <= tier["max"], label + " min above max")
			var weight := 1000.0 * pow(0.8, int(tier["tier"]) - 1)
			assert_almost_eq(float(tier["weight"]), weight, 1.0, label + " weight")
			if not prev.is_empty():
				assert_true(int(tier["tier"]) > int(prev["tier"]), label + " tier order")
				assert_true(tier["min"] > prev["max"], label + " overlaps the tier below")
			prev = tier


func test_mod_types_are_prefix_or_suffix() -> void:
	for mod: Dictionary in load_json(MODS_PATH).get("mods", []):
		assert_true(mod["type"] in ["prefix", "suffix"], str(mod["id"]))


func test_bases_drop_at_their_band_level() -> void:
	var bases: Array = load_json(BASES_PATH).get("bases", [])
	assert_true(bases.size() > 0, "no bases")
	var ids := {}
	for base: Dictionary in bases:
		var id := str(base["id"])
		assert_false(ids.has(id), "duplicate base " + id)
		ids[id] = true
		if base.has("band"):
			assert_eq(int(base["drop_level"]), 10 * int(base["band"]) - 9, id + " drop level")
		assert_true(int(base["level_req"]) >= int(base["drop_level"]), id + " level req")
