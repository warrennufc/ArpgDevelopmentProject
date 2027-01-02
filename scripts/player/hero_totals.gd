class_name HeroTotals
extends RefCounted
## What everything a hero wears comes to (spec 0010, rule 13): his attributes, defences
## and the two totals, Damage and Toughness, against a plain enemy of his own level.
## Built from the formulas of scripts/combat/combat_math.gd; it holds none of its own.

const Maths := preload("res://scripts/combat/combat_math.gd")
const ATTRIBUTES: Array[String] = ["strength", "agility", "intellect", "stamina"]
const RESISTANCES: Array[String] = ["fire_res", "frost_res", "lightning_res", "chaos_res"]

static var _rules := {}

var hero_class: String
var level: int
## Sums over the worn items, see [method GearItem.stats].
var sums := {}
## The weapon in his hand, null for none.
var weapon: GearItem


func _init(for_class: String, at_level: int, worn: Array) -> void:
	hero_class = for_class
	level = at_level
	for item: GearItem in worn:
		if item.is_weapon():
			weapon = item
		var stats := item.stats()
		for stat: String in stats:
			sums[stat] = sums.get(stat, 0.0) + stats[stat]


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = Maths.load_tunables()
	return _rules


func attribute(id: String) -> float:
	return (
		rules()["attributes"]["start_value"] + sums.get(id, 0.0) + sums.get("all_attributes", 0.0)
	)


func main_attribute() -> String:
	return rules()["attributes"]["main_attribute"][hero_class]


func life() -> float:
	return Maths.max_life(rules(), level, attribute("stamina"))


## Armor, Dodge rating or Mana Barrier with the attribute that lifts it.
func defence(id: String) -> float:
	var from_gear: float = sums.get(id, 0.0) * (1.0 + sums.get(id + "_pct", 0.0) / 100.0)
	var lifted_by: String = rules()["attributes"]["defence_attribute"][id]
	return Maths.defence_with_attribute(rules(), from_gear, attribute(lifted_by))


## No more of a Mana Barrier counts than the hero has life.
func barrier() -> float:
	return minf(defence("mana_barrier"), life())


func resistance(id: String) -> float:
	var cap: float = rules()["defences"]["resistance_cap_pct"]
	return minf(sums.get(id, 0.0) + sums.get("all_res", 0.0), cap)


func crit_chance() -> float:
	var own: float = sums.get("crit_base", rules()["offence"]["crit_chance_base_pct"])
	return Maths.crit_chance(rules(), own, 0.0, sums.get("crit_chance", 0.0))


func crit_damage_pct() -> float:
	return rules()["offence"]["crit_damage_base_pct"] + sums.get("crit_damage", 0.0)


func speed_pct() -> float:
	return sums.get("cast_speed_pct" if hero_class == "mage" else "attack_speed_pct", 0.0)


## Attacks a second with the basic attack of the weapon in his hand.
func attacks_a_second() -> float:
	return 1.0 / Maths.attack_time(rules(), _basic_seconds(), speed_pct())


## PLACEHOLDER (#474): hand axes, skeans and wands have no attack data until PR 476, so
## they, and an empty hand, still swing at the pace of the class's first weapon.
func _basic_seconds() -> float:
	var path: String = weapon.base["attack_data"] if weapon else ""
	if path != "" and ResourceLoader.exists(path):
		return (load(path) as AttackData).total_time()
	var basic: Dictionary = rules()["basic_attacks"][hero_class]
	return basic["windup_seconds"] + basic["recovery_seconds"]


func armor_share() -> float:
	return Maths.armor_reduction(rules(), defence("armor"), Maths.mob_hit(rules(), level, "chaser"))


func dodge_share() -> float:
	return Maths.dodge_chance(rules(), defence("dodge"), level)


func block_share() -> float:
	return Maths.block_chance(rules(), sums.get("block_chance", 0.0))


## Damage a second with the basic attack.
func damage_total() -> float:
	var hit: float = sums.get("damage", 0.0) + sums.get("added", 0.0)
	var more := Maths.main_attribute_bonus_pct(rules(), attribute(main_attribute()))
	if hero_class == "mage":
		more += sums.get("spell_damage_pct", 0.0)
	var crits := Maths.average_crit_multiplier(crit_chance(), crit_damage_pct())
	return hit * (1.0 + more / 100.0) * crits * attacks_a_second()


## Damage a plain enemy of his level must deal to bring him down.
func toughness_total() -> float:
	var through := 1.0 - dodge_share()
	through *= 1.0 - block_share() * (1.0 - Maths.blocked_hit_multiplier(rules()))
	var elemental := _elemental_share()
	through *= (1.0 - elemental) * (1.0 - armor_share()) + elemental * (1.0 - _average_resistance())
	return (life() + barrier()) / through


func _average_resistance() -> float:
	# Chaos counts only once enemies use it.
	var chaos_from: int = rules()["defences"]["chaos_counts_from_level"]
	var kinds := RESISTANCES.slice(0, 4 if level >= chaos_from else 3)
	var sum := 0.0
	for id: String in kinds:
		sum += resistance(id)
	return sum / kinds.size() / 100.0


func _elemental_share() -> float:
	var acts: Dictionary = rules()["acts"]
	var share := 0.0
	for act: String in acts:
		share = acts[act]["elemental_share_pct"] / 100.0
		if level <= int(acts[act]["levels"][1]):
			break
	return share
