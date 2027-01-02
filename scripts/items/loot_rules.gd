class_name LootRules
extends RefCounted
## What a kill pays in items and gold (spec 0010, rule 1, and spec 0005). Only the dice:
## where things land and who picks them up is somebody else's affair. Every number comes
## from data/items/; tools/design/loot_sim.py draws from the same table in the same way.

const GOLD := "res://data/items/gold.json"
## Elites use the rare row until they get their own (spec 0010, PROPOSED).
const SAME_ROW := {"elite": "rare"}
const OWN_MATERIAL := {"warrior": "plate", "ranger": "leather", "mage": "runecloth"}
const ARMOUR: Array[String] = ["head", "chest", "gloves", "boots"]

static var _gold := {}
## Lists worked out from the bases once, each under its own kind of key.
static var _found := {}


## The drop numbers, drops.json as read.
static func numbers() -> Dictionary:
	return GearTables.drops()


## The row of the tables a rank uses. Empty for what pays nothing: training dummies,
## summoned mobs and neutral animals have no rank the tables know ("" or "summoned").
static func row_of(rank: String) -> String:
	var row: String = SAME_ROW.get(rank, rank)
	return row if numbers()["items_per_kill"].has(row) else ""


## What a dead mob drops for a hero of a class. A boss's sure rares come first.
static func roll_items(
	rng: RandomNumberGenerator, mob_level: int, rank: String, hero_class: String
) -> Array[GearItem]:
	var items: Array[GearItem] = []
	var row := row_of(rank)
	if row == "":
		return items
	var kill: Dictionary = numbers()["items_per_kill"][row]
	if not _happens(rng, kill["chance"]):
		return items
	var sure := int(kill.get("sure_rares", 0))
	var sure_class: bool = kill.get("sure_rares_for_class", false)
	var level := mob_level + int(numbers()["item_level_bonus"][row])
	for i in rng.randi_range(int(kill["min"]), int(kill["max"])):
		var found := _roll_base(rng, level, hero_class, i < sure and sure_class)
		var rarity := GearItem.Rarity.RARE if i < sure else _roll_rarity(rng, row)
		var item := GearItem.roll(rng, found["base"], rarity, level, found["maker"])
		item.for_class = hero_class if found["his"] else ""
		items.append(item)
	return items


## The gold a dead mob drops, 0 for none (gold.json).
static func roll_gold(rng: RandomNumberGenerator, mob_level: int, rank: String) -> int:
	if _gold.is_empty():
		_gold = JSON.parse_string(FileAccess.get_file_as_string(GOLD))
	var row := row_of(rank)
	if row == "":
		return 0
	var levels: Array = _gold["levels"]
	var at: Dictionary = levels[clampi(mob_level, 1, levels.size()) - 1]
	if row not in _gold["guaranteed"] and not _happens(rng, at["chance"]):
		return 0
	var pile := rng.randi_range(int(at["pile_min"]), int(at["pile_max"]))
	return roundi(pile * float(_gold["pile_multipliers"][row]))


## randf() can give 1.0, which must not take a sure thing away.
static func _happens(rng: RandomNumberGenerator, chance: float) -> bool:
	return chance >= 1.0 or rng.randf() < chance


## A better rank makes everything above common likelier, and common stays as it is.
static func _roll_rarity(rng: RandomNumberGenerator, row: String) -> GearItem.Rarity:
	var rules: Dictionary = numbers()["rarity"]
	var more: float = rules["rank_multiplier"][row]
	var weights := PackedFloat32Array()
	for title in GearItem.RARITY_NAMES:
		weights.append(rules["weights"][title.to_lower()] * (1.0 if weights.is_empty() else more))
	return rng.rand_weighted(weights) as GearItem.Rarity


## The kind of item first, then whose it is, then the band. Returns its "base", "maker",
## the class whose mods it rolls, and "his": whether it was rolled for this hero.
static func _roll_base(
	rng: RandomNumberGenerator, level: int, hero: String, sure: bool
) -> Dictionary:
	var kinds: Dictionary = numbers()["base"]["slot_weights"]
	var kind: String = kinds.keys()[rng.rand_weighted(PackedFloat32Array(kinds.values()))]
	if kind in ARMOUR:
		var material := _roll_material(rng, level, hero, sure)
		var his: bool = _led_by(OWN_MATERIAL[hero]).has(material)
		return {"base": _roll_band(rng, kind, material, level), "maker": hero, "his": his}
	var own := sure or _happens(rng, numbers()["base"]["own_class"])
	if kind == "weapon":
		var held: String = _pick(rng, _weapons(hero, own))
		var id := _roll_band(rng, held, "", level)
		return {"base": id, "maker": GearTables.bases()[id]["class"], "his": own}
	# Jewellery fits everybody; one made for another class rolls that class's mods.
	var others := OWN_MATERIAL.keys().filter(func(other: String) -> bool: return other != hero)
	var maker: String = hero if own else _pick(rng, others)
	return {"base": _roll_band(rng, kind, "", level), "maker": maker, "his": own}


## His own material, a hybrid led by it, or anybody else's. While no hybrid can drop, their
## share goes to the other two by their own weights.
static func _roll_material(
	rng: RandomNumberGenerator, level: int, hero: String, sure: bool
) -> String:
	var rules: Dictionary = numbers()["base"]
	var mine: String = OWN_MATERIAL[hero]
	var can := _materials(level)
	var led := _led_by(mine)
	var hybrids := can.filter(func(one: String) -> bool: return one != mine and led.has(one))
	var others := can.filter(func(one: String) -> bool: return not led.has(one))
	var own: float = rules["own_material"]
	var second: float = rules["own_hybrids"]
	var shares := PackedFloat32Array(
		[own, 0.0 if hybrids.is_empty() else second, 0.0 if sure else 1.0 - own - second]
	)
	return _pick(rng, [[mine], hybrids, others][rng.rand_weighted(shares)])


## A base of a kind: mostly the newest band that can drop, sometimes the one below, seldom
## an older one. Jewellery has no bands, each that can drop is as likely.
static func _roll_band(
	rng: RandomNumberGenerator, slot: String, material: String, level: int
) -> StringName:
	var key := [slot, material, level]
	if not _found.has(key):
		_found[key] = _bands(slot, material, level)
	var groups: Array = _found[key]
	var weights := PackedFloat32Array(numbers()["base"]["band_weights"])
	for i in weights.size():
		if groups[i].is_empty():
			weights[i] = 0.0
	return _pick(rng, groups[rng.rand_weighted(weights)])


static func _bands(slot: String, material: String, level: int) -> Array:
	var can := GearTables.bases().values().filter(
		func(base: Dictionary) -> bool:
			return (
				base["slot"] == slot
				and base.get("material", "") == material
				and int(base["drop_level"]) <= level
			)
	)
	var newest := 0
	for base: Dictionary in can:
		newest = maxi(newest, int(base.get("band", 0)))
	var groups: Array = [[], [], []]
	for base: Dictionary in can:
		groups[mini(newest - int(base.get("band", 0)), 2)].append(StringName(base["id"]))
	return groups


## The armour materials that can drop at an item level.
static func _materials(level: int) -> Array:
	if not _found.has(level):
		var can := {}
		for base: Dictionary in GearTables.bases().values():
			if base.has("material") and int(base["drop_level"]) <= level:
				can[base["material"]] = true
		_found[level] = can.keys()
	return _found[level]


## A material and the hybrids it leads, as a set.
static func _led_by(material: String) -> Dictionary:
	if not _found.has(material):
		var led := {}
		for base: Dictionary in GearTables.bases().values():
			if base.get("main_material", base.get("material", "")) == material:
				led[base["material"]] = true
		_found[material] = led
	return _found[material]


## The kinds of weapon and off hand his class can hold, or the kinds it can't.
static func _weapons(hero: String, own: bool) -> Array:
	var key := [hero, own]
	if not _found.has(key):
		var held := {}
		for base: Dictionary in GearTables.bases().values():
			if base.has("class") and (base["class"] == hero) == own:
				held[base["slot"]] = true
		_found[key] = held.keys()
	return _found[key]


static func _pick(rng: RandomNumberGenerator, from: Array) -> Variant:
	return from[rng.randi_range(0, from.size() - 1)]
