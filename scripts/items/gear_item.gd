class_name GearItem
extends RefCounted
## One item a hero can hold: a base, its rarity and the mods it rolled (spec 0005).
## Knows what it does, and how to say so; who may wear it is the hero's affair.

enum Rarity { COMMON, MAGIC, RARE, UNIQUE }

const RARITY_NAMES: Array[String] = ["Common", "Magic", "Rare", "Unique"]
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
## What the notes in gear_mods.json say of single slots: a staff fills both hands, so its
## spell damage counts twice; these rolls give what the next tier gives; these stop early.
const DOUBLED := {"spell_damage_pct": ["staff"]}
const TIER_UP := {"stamina": ["chest", "shield"], "cast_speed_pct": ["staff"]}
const HIGHEST_TIER := {"attack_speed_pct": {"gloves": 5, "ring": 5}}
## The attribute of a class, which its weapons roll more often.
const MAIN_ATTRIBUTE := {"warrior": "strength", "ranger": "agility", "mage": "intellect"}
## How much likelier an item rolls the attribute it leans to (spec 0005).
const LEANS := 3.0
const WEAPONS: Array[String] = ["two_hand_axe", "one_hand_axe", "bow", "dagger", "staff", "wand"]
const TWO_HANDED: Array[String] = ["two_hand_axe", "bow", "staff"]
const OFF_HAND: Array[String] = ["shield", "focus"]
const DEFENCES: Array[String] = ["armor", "dodge", "mana_barrier"]
## Which mods need which cloth: armour without that defence cannot roll them.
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
## Dice keep four decimals: enough to bring back every value of every table (spec 0011).
const DICE := 0.0001

## Most prefixes, and most suffixes, by rarity. Read from drops.json, so no constant.
# gdlint: ignore=class-variable-name
static var MOST_A_KIND: Dictionary:
	get:
		var most: Dictionary = GearTables.drops()["rarity"]["most_of_a_kind"]
		return {
			Rarity.MAGIC: int(most["magic"]),
			Rarity.RARE: int(most["rare"]),
			Rarity.UNIQUE: int(most["rare"])
		}
## What can roll on one kind of item: the same few come up again and again.
static var _pools := {}

var base: Dictionary
var rarity := Rarity.COMMON
var item_level := 1
## The class it was rolled for, empty when it was rolled for somebody else.
var for_class := ""
## Where in its range the base's own bonus fell, 0 to 1.
var base_roll := 0.0
## The base's own bonuses, rolled: {stat: value}.
var implicit := {}
## Rolled mods, prefixes first: {"id", "value", "tier", "roll"} and "tree" for skill
## levels. "roll" is the dice, 0 to 1; "value" is what today's table makes of it.
var mods: Array[Dictionary] = []


## A new item. [param hero] leaves out mods only another class can use.
static func roll(
	rng: RandomNumberGenerator, base_id: StringName, quality: Rarity, level: int, hero: String
) -> GearItem:
	var item := GearItem.new()
	item.for_class = hero
	item.rarity = quality
	item.item_level = level
	var rolled := has_rolled_base(base_id)
	item.set_base(base_id, snappedf(rng.randf(), DICE) if rolled else 0.0)
	if quality != Rarity.COMMON:
		item._roll_mods(rng, hero)
	return item


## True when the base's own bonus is a range, as on rings, amulets and belts.
static func has_rolled_base(base_id: StringName) -> bool:
	return GearTables.bases()[base_id]["implicit"].values().any(
		func(value: Variant) -> bool: return value is Array
	)


## What a mod gives for its dice, in today's table. An unknown tier gives 0.
static func value_of(id: StringName, tier_number: int, dice: float, item_slot: String) -> float:
	var tier := _tier_for(id, tier_number, item_slot)
	if tier.is_empty():
		return 0.0
	var value := _at(dice, tier["min"], tier["max"])
	return _rounded(value * _share(id, item_slot), tier["max"])


## Makes it this base, with its own bonus at [param dice] of its range.
func set_base(base_id: StringName, dice := 0.0) -> void:
	base = GearTables.bases()[base_id]
	base_roll = dice
	implicit.clear()
	for stat: String in base["implicit"]:
		var value: Variant = base["implicit"][stat]
		implicit[stat] = float(_at(dice, value[0], value[1]) if value is Array else value)


## Gives it a mod by its dice; [param tree] names whose skills a skill level lifts.
func add_mod(id: StringName, tier: int, dice: float, tree := "") -> void:
	var mod := {"id": id, "tier": tier, "roll": dice, "value": value_of(id, tier, dice, slot())}
	if tree != "":
		mod["tree"] = tree
	mods.append(mod)


func slot() -> String:
	return base["slot"]


func title() -> String:
	return base["name"]


## "Rare two-handed axe".
func kind_line() -> String:
	return "%s %s" % [RARITY_NAMES[rarity], String(KINDS[slot()]).to_lower()]


## The base's own level, or most of the level its best rolled tier opens at (spec 0005).
func level_needed() -> int:
	var opens := 0.0
	for mod in mods:
		for tier: Dictionary in GearTables.mods()[StringName(mod["id"])]["tiers"]:
			if int(tier["tier"]) == int(mod["tier"]):
				opens = maxf(opens, tier["item_level"])
	var share: float = GearTables.drops()["level_requirement_share"]
	return maxi(int(base["level_req"]), ceili(snappedf(opens * share, 0.001)))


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
	# What is added counts before the percentage (spec 0005, worked row).
	return (Vector2(base["damage"][0], base["damage"][1]) + Vector2.ONE * added) * more


## The item's own defence with its own mods in it, 0 for none.
func defence(stat: String) -> float:
	var own: float = implicit.get(stat, 0.0) + _mod_value(StringName(stat + "_flat"))
	return roundf(own * (1.0 + _mod_value(&"defence_pct") / 100.0))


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
		var stat := id.trim_suffix("_flat")
		if stat != id and implicit.has(stat):
			continue  # in the item's own defence above
		_add(sum, stat, mod["value"])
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
	var tier := _tier_for(StringName(mod["id"]), int(mod["tier"]), item_slot)
	if tier.is_empty():
		return Vector2.ZERO
	var share := _share(mod["id"], item_slot)
	return Vector2(
		_rounded(tier["min"] * share, tier["max"]), _rounded(tier["max"] * share, tier["max"])
	)


## The row a rolled tier takes its values from: on some slots the next one up.
static func _tier_for(id: StringName, number_rolled: int, item_slot: String) -> Dictionary:
	var tiers: Array = GearTables.mods()[id]["tiers"]
	for i in tiers.size():
		if int(tiers[i]["tier"]) == number_rolled:
			var up := int(item_slot in TIER_UP.get(String(id), []))
			return tiers[mini(i + up, tiers.size() - 1)]
	return {}


func _roll_mods(rng: RandomNumberGenerator, hero: String) -> void:
	var count := _mod_count(rng)
	var left := {"prefix": MOST_A_KIND[rarity], "suffix": MOST_A_KIND[rarity]}
	var pool := _pool(hero)
	var ids: Array = pool["ids"]
	var weights: PackedFloat32Array = pool["weights"].duplicate()
	var rolled: Array[int] = []
	for i in count:
		# An item whose slot runs out of mods has fewer (spec 0005).
		if not Array(weights).any(func(weight: float) -> bool: return weight > 0.0):
			break
		var at := rng.rand_weighted(weights)
		rolled.append(at)
		weights[at] = 0.0
		var kind: String = pool["kinds"][at]
		left[kind] -= 1
		if left[kind] <= 0:
			for other in ids.size():
				if pool["kinds"][other] == kind:
					weights[other] = 0.0
	# In the order of the table, which has the prefixes first.
	rolled.sort()
	for at in rolled:
		_roll_one(rng, ids[at], hero)


func _mod_count(rng: RandomNumberGenerator) -> int:
	var table: Dictionary = GearTables.drops()["rarity"]["mods"]
	# PLACEHOLDER (#477): until uniques are written, one is a rare with the most mods.
	if rarity == Rarity.UNIQUE:
		return table["rare"].keys().map(func(count: String) -> int: return int(count)).max()
	var chances: Dictionary = table[RARITY_NAMES[rarity].to_lower()]
	return int(chances.keys()[rng.rand_weighted(PackedFloat32Array(chances.values()))])


## Every mod this item can roll for a class: its id, its kind and its weight.
func _pool(hero: String) -> Dictionary:
	var key := [slot(), base.get("material", ""), item_level, hero, rarity == Rarity.MAGIC]
	if not _pools.has(key):
		var ids: Array[StringName] = []
		var kinds: Array[String] = []
		var weights := PackedFloat32Array()
		for id: StringName in GearTables.mods():
			if _can_roll(id, hero):
				ids.append(id)
				kinds.append(GearTables.mods()[id]["type"])
				weights.append(LEANS if _leans_to(id) else 1.0)
		_pools[key] = {"ids": ids, "kinds": kinds, "weights": weights}
	return _pools[key]


func _can_roll(id: StringName, hero: String) -> bool:
	var mod: Dictionary = GearTables.mods()[id]
	var needs: String = NEEDS.get(String(id), "")
	return (
		slot() in mod["slots"]
		and mod["class"] in [null, hero]
		and int(mod["tiers"][0]["item_level"]) <= item_level
		and (needs == "" or not base.has("material") or implicit.has(needs))
		and not (id == &"skill_level" and slot() == "amulet" and rarity == Rarity.MAGIC)
	)


func _leans_to(id: StringName) -> bool:
	var tag: Variant = base.get("attribute_tag", MAIN_ATTRIBUTE.get(base.get("class", ""), ""))
	return String(id) in (tag if tag is Array else [tag])


func _roll_one(rng: RandomNumberGenerator, id: StringName, hero: String) -> void:
	var highest: int = HIGHEST_TIER.get(String(id), {}).get(slot(), 99)
	var weights := PackedFloat32Array()
	var tiers: Array = GearTables.mods()[id]["tiers"]
	for tier: Dictionary in tiers:
		if int(tier["item_level"]) <= item_level and int(tier["tier"]) <= highest:
			weights.append(tier["weight"])
	var tier: Dictionary = tiers[rng.rand_weighted(weights)]
	var tree := ""
	if id == &"skill_level" and hero != "":
		var trees: Array = SkillBook.data()["classes"][hero]["trees"]
		tree = trees[rng.randi_range(0, trees.size() - 1)]["id"]
	add_mod(id, int(tier["tier"]), snappedf(rng.randf(), DICE), tree)


func _mod_value(id: StringName) -> float:
	for mod in mods:
		if mod["id"] == id:
			return mod["value"]
	return 0.0


static func _share(id: String, item_slot: String) -> float:
	if id.begins_with("added_"):
		return ADDED_SHARE.get(item_slot, 1.0)
	return 2.0 if item_slot in DOUBLED.get(id, []) else 1.0


## A place in a range, rounded as the table is.
static func _at(dice: float, low: float, high: float) -> float:
	var value := lerpf(low, high, dice)
	return snappedf(value, 0.01) if high < 1.0 else roundf(value)


## Small shares keep their hundredths, everything else is whole and at least 1.
static func _rounded(value: float, high: float) -> float:
	return snappedf(value, 0.01) if high < 1.0 else maxf(roundf(value), 1.0)


static func _add(sum: Dictionary, stat: String, value: float) -> void:
	sum[stat] = sum.get(stat, 0.0) + value
