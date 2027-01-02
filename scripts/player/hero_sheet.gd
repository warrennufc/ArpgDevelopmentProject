class_name HeroSheet
extends RefCounted
## Everything a hero owns apart from his body: class, level, purse, bag, what he wears
## and his skills. The windows show it and change it; the rules are specs 0005 and 0010.
##
## PLACEHOLDER (#8, #18): nothing drops, no kill pays and no skill casts yet, so every
## sheet starts as the same sample hero, who has things in the bag to try the windows with.

signal changed

const BAG_PLACES := 40
const PLACES: Array[String] = [
	"head",
	"amulet",
	"chest",
	"gloves",
	"belt",
	"boots",
	"ring_1",
	"ring_2",
	"main_hand",
	"off_hand"
]
const HANDS := {
	"warrior": ["two_hand_axe", "one_hand_axe", "shield"],
	"ranger": ["bow", "dagger"],
	"mage": ["staff", "wand", "focus"]
}
const CLASSES: Array[String] = ["warrior", "ranger", "mage"]
const SAMPLE := preload("res://scripts/player/sample_hero.gd")

static var _sheets := {}

var hero_class: String
var level := 1
## Share of the way to the next level.
var xp_share := 0.0
var gold := 0
var silver := 0
## Forty places, null for an empty one.
var bag: Array = []
## Worn items by place.
var worn := {}
var skills: SkillBook


func _init(for_class: String, at_level := 1) -> void:
	hero_class = for_class
	level = at_level
	bag.resize(BAG_PLACES)
	skills = SkillBook.new(for_class, at_level)


## The sheet of a class, the same one in every zone until the game ends.
static func of(for_class: String) -> HeroSheet:
	if not _sheets.has(for_class):
		_sheets[for_class] = SAMPLE.make(for_class)
	return _sheets[for_class]


## The class whose dodge this is: Leap, Dash or Blink.
static func class_of(dodge: DodgeData) -> String:
	var file := dodge.resource_path.get_file() if dodge else ""
	for hero in CLASSES:
		if file.begins_with(hero):
			return hero
	return CLASSES[0]


func totals(instead := {}) -> HeroTotals:
	var wearing := worn.merged(instead, true)
	return HeroTotals.new(
		hero_class, level, wearing.values().filter(func(item: Variant) -> bool: return item != null)
	)


## Where an item can go, best first: a free finger before a full one, and of two full
## ones the finger that leaves him strongest, so the weaker ring makes way.
func places_for(item: GearItem) -> Array[String]:
	match item.slot():
		"ring":
			if worn.get("ring_1") != null and worn.get("ring_2") == null:
				return ["ring_2", "ring_1"]
			if worn.get("ring_1") != null and _worth(item, "ring_2") > _worth(item, "ring_1"):
				return ["ring_2", "ring_1"]
			return ["ring_1", "ring_2"]
		"shield", "focus":
			return ["off_hand"]
	return ["main_hand"] if item.is_weapon() else [item.slot()]


func _worth(item: GearItem, place: String) -> float:
	var then := totals(with_item(item, place))
	return then.damage_total() * then.toughness_total()


## Why he can't wear it, in the player's words; empty when he can.
func refusal(item: GearItem) -> String:
	var held := item.is_weapon() or item.slot() in GearItem.OFF_HAND
	if held and item.slot() not in HANDS[hero_class]:
		return "Only a %s can hold this" % String(item.base["class"]).capitalize()
	if item.level_needed() > level:
		return "Needs level %d" % item.level_needed()
	return ""


## What he would wear with this item at a place: both hands count for a two-hander.
func with_item(item: GearItem, place: String) -> Dictionary:
	var change := {place: item}
	if place == "main_hand" and item.is_two_handed():
		change["off_hand"] = null
	var main := worn.get("main_hand") as GearItem
	if place == "off_hand" and main != null and main.is_two_handed():
		change["main_hand"] = null
	return change


## Puts on the item at a bag place; what it replaces takes its place there.
## Returns why not, or nothing.
func wear_from_bag(from: int, place := "") -> String:
	var item := bag[from] as GearItem
	if item == null:
		return ""
	var why := refusal(item)
	if why != "":
		return why
	var to := place if place in places_for(item) else places_for(item)[0]
	var change := with_item(item, to)
	var back: Array = []
	for changing: String in change:
		if worn.get(changing) != null:
			back.append(worn[changing])
	if back.size() > 1 and bag.find(null) < 0:
		return "Bag full"
	bag[from] = null
	for old: GearItem in back:
		bag[from if bag[from] == null else bag.find(null)] = old
	for changing: String in change:
		worn[changing] = change[changing]
	changed.emit()
	return ""


func take_off(place: String, to := -1) -> String:
	if worn.get(place) == null:
		return ""
	var free := to if to >= 0 and bag[to] == null else bag.find(null)
	if free < 0:
		return "Bag full"
	bag[free] = worn[place]
	worn[place] = null
	changed.emit()
	return ""


func move_in_bag(from: int, to: int) -> void:
	var item: Variant = bag[from]
	bag[from] = bag[to]
	bag[to] = item
	changed.emit()


## Best first: rarity, then what it is, then item level. Empty places go last.
func sort_bag() -> void:
	var kinds := GearItem.KINDS.keys()
	var items := bag.filter(func(item: Variant) -> bool: return item != null)
	items.sort_custom(
		func(a: GearItem, b: GearItem) -> bool:
			if a.rarity != b.rarity:
				return a.rarity > b.rarity
			if a.slot() != b.slot():
				return kinds.find(a.slot()) < kinds.find(b.slot())
			return a.item_level > b.item_level
	)
	items.resize(BAG_PLACES)
	bag = items
	changed.emit()
