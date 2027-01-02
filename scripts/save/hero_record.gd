class_name HeroRecord
extends RefCounted
## All that a save keeps of one hero (spec 0011, What a save holds): the hero himself, his
## skills, his things, the story, and how he left each zone. The running game keeps one of
## these: it notes dead mobs, seen ground, waypoints and steps here as they happen, and just
## before a save takes over the HeroSheet with [method take]. SaveStore writes it.

const PLACES_TO_BE: Array[String] = ["start", "far_end", "waypoint", "campfire", "town"]
const BODIES: Array[String] = ["male", "female"]
const HIDDEN := 0
const SEEN := 1

## A random word the hero keeps for good; SaveStore gives it to him.
var id := ""
## Which save of his this was. SaveStore counts.
var count := 0
## Seconds since 1970 when this save was made.
var saved_at := 0
var zone := SaveZones.FIRST
## Where in the zone he comes back, one of PLACES_TO_BE.
var at := "start"
var hero_class: String
var body := "male"
var level := 1
## XP into the level.
var xp := 0.0
var gold := 0
var silver := 0
var seconds_played := 0.0
## Points spent, by skill id.
var ranks := {}
var slots: Array[String] = ["", "", "", "", ""]
## GearItems by place; an empty place is not in here.
var worn := {}
## Forty places, null for an empty one.
var bag: Array = []
var story: Array[String] = []
var waypoints: Array[String] = []
## Each zone he has been in: {"dead": {pack id: [mob numbers]}, "explored": one byte a square}.
var zones := {}


func _init(for_class := "warrior") -> void:
	hero_class = for_class
	bag.resize(HeroSheet.BAG_PLACES)


## Takes over what the windows and fights change: everything on the sheet.
func take(sheet: HeroSheet) -> void:
	hero_class = sheet.hero_class
	# The sheet gets its body with the hero choice (#474); until then the record keeps its own.
	if &"body" in sheet:
		body = sheet.get(&"body")
	level = sheet.level
	xp = sheet.xp
	gold = sheet.gold
	silver = sheet.silver
	ranks = {}
	for skill: StringName in sheet.skills.points:
		if sheet.skills.points[skill] > 0:
			ranks[String(skill)] = sheet.skills.points[skill]
	slots.assign(sheet.skills.bar.map(func(skill: StringName) -> String: return String(skill)))
	worn = {}
	for place in HeroSheet.PLACES:
		if sheet.worn.get(place) != null:
			worn[place] = sheet.worn[place]
	bag = sheet.bag.duplicate()


## A sheet of his own for the loaded hero.
func to_sheet() -> HeroSheet:
	var sheet := HeroSheet.new(hero_class, level)
	sheet.set(&"body", body)
	sheet.xp = xp
	sheet.gold = gold
	sheet.silver = silver
	for skill: String in ranks:
		sheet.skills.points[StringName(skill)] = ranks[skill]
	for i in SkillBook.SLOTS:
		sheet.skills.bar[i] = StringName(slots[i])
	sheet.worn = worn.duplicate()
	sheet.bag = bag.duplicate()
	return sheet


## How he left a zone, which counts as visited from now on.
func in_zone(zone_id: String) -> Dictionary:
	if not zones.has(zone_id):
		var explored := PackedByteArray()
		explored.resize(SaveZones.squares(SaveZones.all()[zone_id]))
		zones[zone_id] = {"dead": {}, "explored": explored}
	return zones[zone_id]


func mark_dead(zone_id: String, pack: String, number: int) -> void:
	var dead: Dictionary = in_zone(zone_id)["dead"]
	if not dead.has(pack):
		dead[pack] = []
	if number not in dead[pack]:
		dead[pack].append(number)


func is_dead(zone_id: String, pack: String, number: int) -> bool:
	return zones.has(zone_id) and number in zones[zone_id]["dead"].get(pack, [])


func anything_dead_in(zone_id: String) -> bool:
	return zones.has(zone_id) and not zones[zone_id]["dead"].is_empty()


## "Fresh": the dead of the zone live again, the explored ground stays.
func start_fresh(zone_id: String) -> void:
	in_zone(zone_id)["dead"].clear()


## Notes a square as seen (SaveZones.square_at); -1 is outside and does nothing.
func see(zone_id: String, square: int) -> void:
	var explored: PackedByteArray = in_zone(zone_id)["explored"]
	if square >= 0 and square < explored.size():
		explored[square] = SEEN
		zones[zone_id]["explored"] = explored


func wake_waypoint(zone_id: String) -> void:
	if zone_id not in waypoints:
		waypoints.append(zone_id)


func do_step(step: String) -> void:
	if step not in story:
		story.append(step)


## The photograph of rule 1: a copy in plain data that shares nothing with the game, so a
## worker thread can have it. Only the explored ground still has to be counted into runs,
## which [method as_text] does there.
func photograph() -> Dictionary:
	var kept_bag := bag.map(_item_data)
	while not kept_bag.is_empty() and kept_bag.back() == null:
		kept_bag.pop_back()
	var kept_worn := {}
	for place: String in worn:
		kept_worn[place] = _item_data(worn[place])
	var hero := {
		"class": hero_class,
		"body": body,
		"level": level,
		"xp": xp,
		"gold": gold,
		"seconds_played": int(seconds_played),
	}
	if silver > 0:
		hero["silver"] = silver
	return {
		"version": SaveCheck.VERSION,
		"id": id,
		"count": count,
		"saved_at": saved_at,
		"place": {"zone": zone, "at": at},
		"hero": hero,
		"skills": {"ranks": ranks.duplicate(), "slots": slots.duplicate()},
		"worn": kept_worn,
		"bag": kept_bag,
		"story": story.duplicate(),
		"waypoints": waypoints.duplicate(),
		"zones": zones.duplicate_deep(),
	}


## The shape of the example in spec 0011. Changes the photograph it is given.
static func finished(photo: Dictionary) -> Dictionary:
	for kept: Dictionary in photo["zones"].values():
		if kept["explored"] is PackedByteArray:
			kept["explored"] = runs_of(kept["explored"])
	return photo


static func as_text(photo: Dictionary) -> String:
	return JSON.stringify(finished(photo), "", false)


## So many hidden, so many seen, so many hidden, and so on.
static func runs_of(explored: PackedByteArray) -> Array:
	var runs := []
	var from := 0
	var now := HIDDEN
	while from < explored.size():
		var to := explored.find(SEEN if now == HIDDEN else HIDDEN, from)
		if to < 0:
			to = explored.size()
		runs.append(to - from)
		from = to
		now = SEEN if now == HIDDEN else HIDDEN
	return runs


static func _item_data(item: GearItem) -> Variant:
	if item == null:
		return null
	var mods := []
	for mod in item.mods:
		var kept := {"id": String(mod["id"]), "tier": mod["tier"], "roll": mod["roll"]}
		if mod.has("tree"):
			kept["tree"] = mod["tree"]
		mods.append(kept)
	var data := {
		"base": String(item.base["id"]),
		"item_level": item.item_level,
		"rarity": GearItem.RARITY_NAMES[item.rarity].to_lower(),
		"for_class": item.for_class,
	}
	if GearItem.has_rolled_base(StringName(item.base["id"])):
		data["base_roll"] = item.base_roll
	data["mods"] = mods
	return data
