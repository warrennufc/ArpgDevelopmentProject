extends "res://tests/test_case.gd"
## Data checks for the generated gear tables (spec 0005). They run against the
## JSON so CI catches a bad regeneration before any item loader exists.

const BASES_PATH := "res://data/items/gear_bases.json"
const MODS_PATH := "res://data/items/gear_mods.json"
const GOLD_PATH := "res://data/items/gold.json"
const GENERATOR := "tools/design/gen_gear_tables.py"
const TIER_ITEM_LEVELS := [1, 8, 16, 25, 35, 45, 55, 65, 75, 85]
## Seconds for one basic attack, as the skill tables count it (docs/design/skills/README.md).
const ATTACK_TOTALS := {
	"two_hand_axe": 0.85,
	"one_hand_axe": 0.60,
	"bow": 0.65,
	"dagger": 0.40,
	"staff": 0.70,
	"wand": 0.45,
}
const GOLD_PILE_MULT := {"normal": 1.0, "magic": 1.5, "rare": 2.5, "boss": 4.0}


static func load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	return data if data is Dictionary else {}


func test_all_files_name_their_generator() -> void:
	for path in [BASES_PATH, MODS_PATH, GOLD_PATH]:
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


func test_gold_follows_its_two_straight_lines() -> void:
	var gold := load_json(GOLD_PATH)
	var levels: Array = gold.get("levels", [])
	assert_eq(levels.size(), 100, "gold levels")
	# level: [chance, average pile] from spec 0005 (10% + 0.5 pt/level, cap 50%; 2 + 0.5/level).
	var expected := {1: [0.10, 2.0], 60: [0.395, 31.5], 80: [0.495, 41.5], 81: [0.50, 42.0]}
	expected[100] = [0.50, 51.5]
	for level: int in expected:
		var row: Dictionary = levels[level - 1]
		assert_eq(int(row["level"]), level, "row order")
		assert_almost_eq(float(row["chance"]), expected[level][0], 0.0005, "chance at %d" % level)
		assert_almost_eq(float(row["pile_avg"]), expected[level][1], 0.001, "pile at %d" % level)
	var mult: Dictionary = gold.get("pile_multipliers", {})
	for kind: String in GOLD_PILE_MULT:
		assert_almost_eq(float(mult.get(kind, 0.0)), GOLD_PILE_MULT[kind], 0.001, kind + " pile")


func test_weapons_read_timing_from_attack_data() -> void:
	for base: Dictionary in load_json(BASES_PATH).get("bases", []):
		var id := str(base["id"])
		assert_false(base.has("attack_time"), id + " copies a timing; AttackData owns it")
		if base.has("damage"):
			var path := str(base.get("attack_data", ""))
			assert_true(path.begins_with("res://data/skills/"), id + " attack_data path")
			assert_true(path.ends_with("_basic.tres"), id + " attack_data file")
			assert_eq(base.get("damage_type"), "physical", id + " damage type")


## Every weapon has its AttackData (#115), as long as the skill tables say, and
## its damage is the average of the first band's weapon (spec 0005).
func test_every_weapon_has_its_attack_data() -> void:
	var seen := {}
	for base: Dictionary in load_json(BASES_PATH).get("bases", []):
		if not base.has("damage"):
			continue
		var id := str(base["id"])
		var path := str(base.get("attack_data", ""))
		var attack: AttackData = null
		if ResourceLoader.exists(path):
			attack = load(path) as AttackData
		assert_not_null(attack, "%s: %s is no AttackData" % [id, path])
		if attack == null:
			continue
		var slot := str(base["slot"])
		seen[slot] = true
		assert_eq(String(attack.id), path.get_file().get_basename(), id + " attack id")
		assert_almost_eq(attack.total_time(), ATTACK_TOTALS.get(slot, 0.0), 0.0001, id + " total")
		if int(base["band"]) == 1:
			var average := (float(base["damage"][0]) + float(base["damage"][1])) / 2.0
			assert_almost_eq(attack.damage, average, 0.0001, id + " damage")
	assert_eq(seen.size(), ATTACK_TOTALS.size(), "every weapon type is checked")


func test_base_names_fit_one_tooltip_line() -> void:
	var names := {}
	for base: Dictionary in load_json(BASES_PATH).get("bases", []):
		var base_name := str(base["name"])
		assert_true(base_name.length() <= 28, base_name + " is over 28 characters")
		assert_true(base_name.split(" ").size() <= 4, base_name + " is over 4 words")
		assert_false(names.has(base_name), "duplicate name " + base_name)
		names[base_name] = true


## M, 2026-12-26: the targe blocks hits and gives no Armor, base or mod.
func test_targe_blocks_and_gives_no_armor() -> void:
	var targes := 0
	for base: Dictionary in load_json(BASES_PATH).get("bases", []):
		if base["slot"] != "shield":
			continue
		targes += 1
		assert_eq(base["implicit"].keys(), ["block_chance"], str(base["id"]))
	assert_eq(targes, 10, "one targe per band")
	for mod: Dictionary in load_json(MODS_PATH).get("mods", []):
		if mod["id"] in ["armor_flat", "defence_pct"]:
			assert_false("shield" in mod["slots"], "%s rolls on a targe" % mod["id"])


## Crit chance is points and life regen a share of life (#323, #324), so neither
## fades or grows out of hand as the numbers around it grow.
func test_crit_and_regen_mods_are_points_and_shares() -> void:
	var ids := {}
	for mod: Dictionary in load_json(MODS_PATH).get("mods", []):
		ids[mod["id"]] = mod
	assert_false(ids.has("crit_chance_pct"), "crit chance as a percent of the weapon's 5%")
	assert_false(ids.has("life_regen"), "life regen as a flat number")
	var crit: Array = ids["crit_chance"]["tiers"]
	assert_true(str(ids["crit_chance"]["label"]).begins_with("+#%"), "crit chance label")
	assert_true(crit[-1]["max"] <= 15.0, "three crit rolls must stay under the 75% cap")
	var regen: Array = ids["life_regen_pct"]["tiers"]
	assert_true(regen[-1]["max"] * 6.0 <= 2.0, "six regen rolls give 2% of life a second at most")
	assert_true(
		regen[-1]["min"] <= 2.5 * regen[0]["min"], "regen grows little from first tier to last"
	)


## Life on hit is a small share of life healed once per attack (#335). As a flat
## number per enemy hit, one roll healed up to 5.5% of life a second.
func test_life_on_hit_is_a_small_share_of_life() -> void:
	var ids := {}
	for mod: Dictionary in load_json(MODS_PATH).get("mods", []):
		ids[mod["id"]] = mod
	assert_false(ids.has("life_on_hit"), "life on hit as a flat number per enemy")
	var mod: Dictionary = ids["life_on_hit_pct"]
	assert_true(str(mod["label"]).contains("% of Life when an attack hits"), "label")
	var tiers: Array = mod["tiers"]
	# Weapon, gloves and two rings, five places with two skeans.
	assert_true(tiers[-1]["max"] * 5.0 <= 1.25, "five rolls heal 1.25% of life an attack at most")
	assert_true(tiers[-1]["min"] <= 2.0 * tiers[0]["min"], "it grows little from tier to tier")
	for slot: String in ["head", "chest", "belt", "amulet", "boots", "shield", "focus"]:
		assert_false(slot in mod["slots"], "life on hit rolls on %s" % slot)


## A rare has at least three mods, with at most three of each type.
func test_every_slot_can_roll_a_rare() -> void:
	var mods: Array = load_json(MODS_PATH).get("mods", [])
	var slots := {}
	for mod: Dictionary in mods:
		for slot: String in mod["slots"]:
			slots[slot] = true
	assert_true(slots.size() > 0, "no slots")
	for item_level: int in TIER_ITEM_LEVELS:
		for slot: String in slots:
			var count := {"prefix": 0, "suffix": 0}
			for mod: Dictionary in mods:
				if slot in mod["slots"] and mod["tiers"][0]["item_level"] <= item_level:
					count[mod["type"]] += 1
			var most := mini(count["prefix"], 3) + mini(count["suffix"], 3)
			assert_true(most >= 3, "%s at item level %d: %d mods" % [slot, item_level, most])
