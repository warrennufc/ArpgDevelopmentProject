class_name GearItem
extends RefCounted
## One item a hero can hold: a base, its rarity and the mods it rolled (spec 0005).
## Knows what it does, and how to say so; who may wear it is the hero's affair.

enum Rarity { COMMON, MAGIC, RARE, UNIQUE }

const RARITY_NAMES: Array[String] = ["Common", "Magic", "Rare", "Unique"]
const MOST_A_KIND := {Rarity.MAGIC: 1, Rarity.RARE: 3}
## Chance of each number of mods, from the fewest up (spec 0005, Rarity).
const MOD_COUNTS := {Rarity.MAGIC: [1, [0.6, 0.4]], Rarity.RARE: [3, [0.5, 0.35, 0.15]]}
## Share of an "Adds # damage" roll each kind of item gives (notes in gear_mods.json).
const ADDED_SHARE := {
	"bow": 0.75,
	"one_hand_axe": 0.6,
	"dagger": 0.6,
	"wand": 0.6,
	"staff": 0.7,
	"ring": 0.25,
	"gloves": 0.25
}
const WEAPONS: Array[String] = ["two_hand_axe", "one_hand_axe", "bow", "dagger", "staff", "wand"]
const TWO_HANDED: Array[String] = ["two_hand_axe", "bow", "staff"]
const OFF_HAND: Array[String] = ["shield", "focus"]
const DEFENCES: Array[String] = ["armor", "dodge", "mana_barrier"]
## Which mods need which cloth: an item without that defence cannot roll them.
const NEEDS := {
	"armor_flat": "armor",
	"dodge_flat": "dodge",
	"mana_barrier_flat": "mana_barrier",
	"mana_barrier_recharge_pct": "mana_barrier"
}
const KINDS := {
	"head": "Helm",
	"chest": "Body armour",
	"gloves": "Gloves",
	"boots": "Boots",
	"two_hand_axe": "Two-handed axe",
	"one_hand_axe": "Hand axe",
	"shield": "Targe",
	"bow": "Bow",
	"dagger": "Paired skeans",
	"staff": "Staff",
	"wand": "Wand",
	"focus": "Lantern",
	"ring": "Ring",
	"amulet": "Torc",
	"belt": "Belt"
}
## Wording of what has no mod of its own in gear_mods.json.
const WORDS := {
	"damage": "# Damage",
	"armor": "+# Armor",
	"dodge": "+# Dodge rating",
	"mana_barrier": "+# Mana Barrier",
	"armor_pct": "#% more Armor",
	"block_chance": "+# Chance to Block",
	"stagger_pct": "#% stronger Stagger",
	"projectile_speed_pct": "#% faster arrows",
	"all_res": "+#% to all Resistances",
	"all_attributes": "+# to all Attributes"
}
const WHOLE := 0.005

var base: Dictionary
var rarity := Rarity.COMMON
var item_level := 1
## The base's own bonuses, rolled: {stat: value}.
var implicit := {}
## Rolled mods, prefixes first: {"id", "value", "tier"} and "tree" for skill levels.
var mods: Array[Dictionary] = []


## A new item. [param for_class] leaves out mods only another class can use.
static func roll(
	rng: RandomNumberGenerator, base_id: StringName, quality: Rarity, level: int, for_class: String
) -> GearItem:
	var item := GearItem.new()
	item.base = GearTables.bases()[base_id]
	item.rarity = quality
	item.item_level = level
	for stat: String in item.base["implicit"]:
		var value: Variant = item.base["implicit"][stat]
		if value is Array:
			value = _between(rng, value[0], value[1])
		item.implicit[stat] = float(value)
	if MOD_COUNTS.has(quality):
		item._roll_mods(rng, for_class)
	return item


func slot() -> String:
	return base["slot"]


func title() -> String:
	return base["name"]


## "Rare two-handed axe".
func kind_line() -> String:
	return "%s %s" % [RARITY_NAMES[rarity], String(KINDS[slot()]).to_lower()]


func level_needed() -> int:
	return base["level_req"]


func is_weapon() -> bool:
	return slot() in WEAPONS


func is_two_handed() -> bool:
	return slot() in TWO_HANDED


## Lowest and highest hit with its own mods in it, or zero for what is no weapon.
func damage() -> Vector2:
	if not is_weapon():
		return Vector2.ZERO
	var more := 1.0 + _mod_value(&"weapon_damage_pct") / 100.0
	var added := 0.0
	for mod in mods:
		if String(mod["id"]).begins_with("added_"):
			added += mod["value"]
	return Vector2(base["damage"][0], base["damage"][1]) * more + Vector2.ONE * added


## The item's own defence with its own mods in it, 0 for none.
func defence(stat: String) -> float:
	return roundf(implicit.get(stat, 0.0) * (1.0 + _mod_value(&"defence_pct") / 100.0))


## What wearing it gives, by stat. The damage and defence it boosts itself are already
## in, so these sums can simply be added up over everything worn.
func stats() -> Dictionary:
	var sum := {}
	if is_weapon():
		var hit := damage()
		sum["damage"] = (hit.x + hit.y) / 2.0
		sum["crit_base"] = float(base["base_crit_pct"])
	for stat: String in implicit:
		_add(sum, stat, defence(stat) if stat in DEFENCES else float(implicit[stat]))
	for mod in mods:
		var id: String = mod["id"]
		if id in ["weapon_damage_pct", "defence_pct"] or (is_weapon() and id.begins_with("added_")):
			continue
		if id.begins_with("added_"):
			id = "added"
		_add(sum, id.trim_suffix("_flat"), mod["value"])
	return sum


## The line a player reads for a mod or a base's own bonus.
static func line_for(stat: String, value: float, tree := "") -> String:
	var words: String
	if GearTables.mods().has(StringName(stat)):
		words = GearTables.mods()[StringName(stat)]["label"]
	else:
		words = WORDS.get(stat, "# " + stat.capitalize())
	return words.replace("[Tree]", tree).replace("#", number(value))


## Whole numbers plain, small shares with as many digits as they need.
static func number(value: float) -> String:
	if absf(value - roundf(value)) < WHOLE:
		return "%d" % roundi(value)
	return ("%.2f" % value).rstrip("0")


## The range a mod could have rolled in its tier, for the Alt key.
static func range_of(mod: Dictionary, item_slot: String) -> Vector2:
	for tier: Dictionary in GearTables.mods()[StringName(mod["id"])]["tiers"]:
		if int(tier["tier"]) == int(mod["tier"]):
			var share := _share(mod["id"], item_slot)
			return Vector2(
				_rounded(tier["min"] * share, tier["max"]),
				_rounded(tier["max"] * share, tier["max"])
			)
	return Vector2.ZERO


func _roll_mods(rng: RandomNumberGenerator, for_class: String) -> void:
	var counts: Array = MOD_COUNTS[rarity]
	var count: int = counts[0] + rng.rand_weighted(PackedFloat32Array(counts[1]))
	var left := {"prefix": MOST_A_KIND[rarity], "suffix": MOST_A_KIND[rarity]}
	for i in count:
		var choices := _open_mods(left, for_class)
		if choices.is_empty():
			break
		var mod: Dictionary = choices[rng.randi_range(0, choices.size() - 1)]
		left[mod["type"]] -= 1
		mods.append(_roll_one(rng, mod))
	mods.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return GearTables.mods().keys().find(a["id"]) < GearTables.mods().keys().find(b["id"])
	)


func _open_mods(left: Dictionary, for_class: String) -> Array[Dictionary]:
	var taken := mods.map(func(mod: Dictionary) -> StringName: return mod["id"])
	var open: Array[Dictionary] = []
	for id: StringName in GearTables.mods():
		var mod: Dictionary = GearTables.mods()[id]
		var fits: bool = (
			slot() in mod["slots"]
			and left[mod["type"]] > 0
			and id not in taken
			and mod["class"] in [null, for_class]
			and int(mod["tiers"][0]["item_level"]) <= item_level
			and (not NEEDS.has(String(id)) or slot() == "belt" or implicit.has(NEEDS[String(id)]))
		)
		if fits:
			open.append(mod)
	return open


func _roll_one(rng: RandomNumberGenerator, mod: Dictionary) -> Dictionary:
	var tiers: Array = mod["tiers"].filter(
		func(tier: Dictionary) -> bool: return int(tier["item_level"]) <= item_level
	)
	var weights := PackedFloat32Array(
		tiers.map(func(tier: Dictionary) -> float: return tier["weight"])
	)
	var tier: Dictionary = tiers[rng.rand_weighted(weights)]
	var share := _share(mod["id"], slot())
	var value := _rounded(_between(rng, tier["min"], tier["max"]) * share, tier["max"])
	return {"id": StringName(mod["id"]), "value": value, "tier": int(tier["tier"])}


func _mod_value(id: StringName) -> float:
	for mod in mods:
		if mod["id"] == id:
			return mod["value"]
	return 0.0


static func _share(id: String, item_slot: String) -> float:
	return ADDED_SHARE.get(item_slot, 1.0) if id.begins_with("added_") else 1.0


static func _between(rng: RandomNumberGenerator, low: float, high: float) -> float:
	var value := rng.randf_range(low, high)
	return snappedf(value, 0.01) if high < 1.0 else roundf(value)


## Small shares keep their hundredths, everything else is whole and at least 1.
static func _rounded(value: float, high: float) -> float:
	return snappedf(value, 0.01) if high < 1.0 else maxf(roundf(value), 1.0)


static func _add(sum: Dictionary, stat: String, value: float) -> void:
	sum[stat] = sum.get(stat, 0.0) + value
