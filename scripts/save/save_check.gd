class_name SaveCheck
extends RefCounted
## Reads a save that may hold anything (spec 0011, rules 14 to 16). [method parse] turns
## bytes into data, [method state_of] says whether it is a save at all, and [method read]
## makes a HeroRecord of it: whatever is wrong costs only itself, by rule 15's table.

## WHOLE can be loaded, NEWER was made by a later game and must not be touched.
enum State { NONE, WHOLE, DAMAGED, NEWER, LOCKED }

const VERSION := 1
## One small function for each old version: it brings a save to the next.
const UPGRADES := {}
const LARGEST := 1024 * 1024
const MOST_MONEY := 999_999_999
## Sixteen digits would no longer fit in a JSON number.
const MOST_COUNT := 999_999_999_999_999
const LONGEST_ID := 64
const MIDDLE := 0.5
## More than this is not worth telling, whatever is in the file.
const MOST_FAULTS := 100
const LONGEST_NAME := 40

var record: HeroRecord
## What was put right: {"what", "says", "silent"}. "says" is for the player and may be
## empty; "silent" faults happen when the world changes and need no copy of the file.
var faults: Array[Dictionary] = []

var _world: Dictionary


## Quiet on anything: null for what is no JSON, holds zeros or is too large.
static func parse(bytes: PackedByteArray) -> Variant:
	if bytes.is_empty() or bytes.size() > LARGEST or bytes.has(0):
		return null
	var json := JSON.new()
	return json.data if json.parse(bytes.get_string_from_utf8()) == OK else null


static func state_of(data: Variant, newest := VERSION) -> State:
	if data is not Dictionary or not _is_whole(data.get("version"), 1, MOST_COUNT):
		return State.DAMAGED
	if data["version"] > newest:
		return State.NEWER
	var hero: Variant = data.get("hero")
	if (
		hero is Dictionary
		and _is_one_of(hero.get("class"), HeroSheet.CLASSES)
		and _is_one_of(hero.get("body"), HeroRecord.BODIES)
		and _is_whole(hero.get("level"), 1, HeroSheet.max_level())
	):
		return State.WHOLE
	return State.DAMAGED


## Brings an older save to this version, step by step. Leaves anything else alone.
static func upgraded(data: Variant, newest := VERSION, upgrades := UPGRADES) -> Variant:
	if data is not Dictionary or not _is_whole(data.get("version"), 1, newest):
		return data
	for version in range(int(data["version"]), newest):
		data = upgrades[version].call(data)
		data["version"] = version + 1
	return data


## The word of a hero, or nothing when there is none.
static func id_of(data: Dictionary) -> String:
	var id: Variant = data.get("id")
	return id if id is String and id.length() <= LONGEST_ID else ""


static func count_of(data: Dictionary) -> int:
	return _nearest(data.get("count"), 0, MOST_COUNT)


## A record of data that [method state_of] calls whole. [param world] is for tests.
static func read(data: Dictionary, world := {}) -> SaveCheck:
	var check := SaveCheck.new()
	check._world = SaveZones.all() if world.is_empty() else world
	check._read(data)
	return check


## What the game tells the player, in his words.
func messages() -> Array[String]:
	var says: Array[String] = []
	for fault in faults:
		if fault["says"] != "":
			says.append(fault["says"])
	return says


## True when the file as it was has to be kept before he saves again.
func needs_copy() -> bool:
	return faults.any(func(fault: Dictionary) -> bool: return not fault["silent"])


func _read(data: Dictionary) -> void:
	var hero: Dictionary = data["hero"]
	record = HeroRecord.new(hero["class"])
	record.id = id_of(data)
	if record.id == "":
		_fault("id")
	record.count = _number(data, "count", MOST_COUNT)
	record.saved_at = _number(data, "saved_at", MOST_COUNT)
	record.body = hero["body"]
	record.gold = _number(hero, "gold", MOST_MONEY)
	if hero.has("silver"):
		record.silver = _number(hero, "silver", MOST_MONEY)
	record.seconds_played = _number(hero, "seconds_played", MOST_MONEY)
	_read_level(hero)
	var skills: Variant = data.get("skills")
	_read_skills(skills if skills is Dictionary else {})
	_read_things(data.get("worn"), data.get("bag"))
	record.story = _known(data.get("story"), SaveZones.steps())
	record.waypoints = _known(
		data.get("waypoints"),
		_world.keys().filter(
			func(zone: String) -> bool: return "waypoint" in _world[zone]["places"]
		)
	)
	_read_zones(data.get("zones"))
	_read_place(data.get("place"))


func _read_level(hero: Dictionary) -> void:
	record.level = int(hero["level"])
	var xp: Variant = hero.get("xp")
	# 1e999 is no experience anybody earned: it must not make him level 100.
	if not _is_number(xp) or not is_finite(xp) or xp < 0.0:
		_fault("xp")
		return
	record.xp = xp
	var sheet := HeroSheet.new(record.hero_class, record.level)
	while sheet.level < HeroSheet.max_level() and record.xp >= sheet.xp_to_next():
		record.xp -= sheet.xp_to_next()
		sheet.level += 1
	if sheet.level >= HeroSheet.max_level() and record.xp > 0.0:
		record.xp = 0.0
		_fault("xp")
	var gained := sheet.level - record.level
	if gained > 0:
		record.level = sheet.level
		_fault("level", "You gained %d level%s" % [gained, "" if gained == 1 else "s"])


func _read_skills(kept: Dictionary) -> void:
	var book := SkillBook.new(record.hero_class, record.level)
	var ranks: Variant = kept.get("ranks")
	if _could_have_spent(book, ranks):
		for skill: String in ranks:
			book.points[StringName(skill)] = int(ranks[skill])
			record.ranks[skill] = int(ranks[skill])
	else:
		_fault("ranks", "Your skill points came back: spend them again")
	var slots: Variant = kept.get("slots")
	for i in SkillBook.SLOTS:
		var skill: Variant = slots[i] if slots is Array and i < slots.size() else null
		if skill is String and skill == "":
			continue
		if skill is not String or skill in record.slots or not _can_cast(book, skill):
			_fault("slot %d" % (i + 1))
		else:
			record.slots[i] = skill


static func _can_cast(book: SkillBook, skill: String) -> bool:
	return book.skills.has(StringName(skill)) and book.can_go_on_bar(StringName(skill))


## Whether this hero could have put his points like this, one after the other.
static func _could_have_spent(book: SkillBook, ranks: Variant) -> bool:
	if ranks is not Dictionary or ranks.size() > book.skills.size():
		return false
	# Points by tree, and in it by tier.
	var spent := {}
	var sum := 0
	for id: Variant in ranks:
		var skill: Dictionary = book.skills.get(StringName(id), {})
		if skill.is_empty() or skill["kind"] == "core":
			return false
		if not _is_whole(ranks[id], 1, int(skill["ranks"])):
			return false
		if skill["kind"] == "capstone" and book.level < int(SkillBook.data()["capstone_level"]):
			return false
		sum += int(ranks[id])
		var tiers: Dictionary = spent.get_or_add(skill["tree"], {})
		tiers[int(skill["tier"])] = tiers.get(int(skill["tier"]), 0) + int(ranks[id])
	for tiers: Dictionary in spent.values():
		for tier: int in tiers:
			var below := 0
			for lower: int in tiers:
				below += tiers[lower] if lower < tier else 0
			if below < book.points_to_open(tier):
				return false
	return sum <= book.level - 1


func _read_things(worn: Variant, bag: Variant) -> void:
	if worn is not Dictionary:
		_fault("worn", "What you wore could not be read")
		worn = {}
	if bag is not Array:
		_fault("bag", "Your bag could not be read")
		bag = []
	for i: int in bag.size():
		if bag[i] == null:
			continue
		if i >= record.bag.size():
			_leave_out(bag[i])
		else:
			record.bag[i] = _item(bag[i])
	_read_worn(worn)


func _read_worn(worn: Dictionary) -> void:
	var sheet := HeroSheet.new(record.hero_class, record.level)
	var places: Array = HeroSheet.PLACES.filter(func(place: String) -> bool: return worn.has(place))
	places.append_array(
		worn.keys().filter(func(place: String) -> bool: return place not in HeroSheet.PLACES)
	)
	for place: String in places:
		if worn[place] == null:
			continue
		var free := record.bag.find(null)
		if free < 0 and place not in HeroSheet.PLACES:
			_leave_out(worn[place])
			continue
		var item := _item(worn[place])
		if item == null:
			continue
		if _can_wear(sheet, item, place):
			sheet.worn[place] = item
		elif free >= 0:
			record.bag[free] = item
			_fault("worn " + place, "%s went into the bag" % item.title())
		else:
			_leave_out(worn[place])
	record.worn = sheet.worn


static func _can_wear(sheet: HeroSheet, item: GearItem, place: String) -> bool:
	return (
		place in sheet.places_for(item)
		and sheet.refusal(item) == ""
		and sheet.with_item(item, place).size() == (2 if item.is_two_handed() else 1)
	)


## Null, and a word to the player, when it can't be made.
func _item(kept: Variant) -> GearItem:
	if kept is not Dictionary or not _is_known(kept.get("base"), GearTables.bases()):
		return _leave_out(kept)
	var base := StringName(kept["base"])
	var mods: Variant = kept.get("mods")
	if mods is not Array:
		_fault("mods")
		mods = []
	var most: int = 2 * GearItem.MOST_A_KIND[GearItem.Rarity.RARE]
	if mods.size() > most:
		_fault("mods")
		mods = mods.slice(0, most)
	if not mods.all(_is_mod):
		return _leave_out(kept)
	var item := GearItem.new()
	item.rarity = _rarity(kept.get("rarity"), mods.size())
	item.item_level = maxi(1, _number(kept, "item_level", HeroSheet.max_level(), 1))
	if _is_one_of(kept.get("for_class"), HeroSheet.CLASSES):
		item.for_class = kept["for_class"]
	elif kept.get("for_class") is not String or kept["for_class"] != "":
		_fault("for_class")
	var rolled := GearItem.has_rolled_base(base)
	item.set_base(base, _roll(kept, "base_roll") if rolled else 0.0)
	for mod: Dictionary in mods:
		var tree := ""
		if mod.has("tree"):
			tree = mod["tree"] if _is_tree(mod["tree"]) else ""
			if tree == "":
				_fault("tree")
		item.add_mod(StringName(mod["id"]), int(mod["tier"]), _roll(mod, "roll"), tree)
	return item


static func _is_mod(mod: Variant) -> bool:
	if mod is not Dictionary or not _is_known(mod.get("id"), GearTables.mods()):
		return false
	var tier: Variant = mod.get("tier")
	return (
		_is_number(tier)
		and GearTables.mods()[StringName(mod["id"])]["tiers"].any(
			func(row: Dictionary) -> bool: return row["tier"] == tier
		)
	)


static func _is_tree(tree: Variant) -> bool:
	for hero: Dictionary in SkillBook.data()["classes"].values():
		if hero["trees"].any(func(one: Dictionary) -> bool: return is_same(one["id"], tree)):
			return true
	return false


func _rarity(kept: Variant, mods: int) -> GearItem.Rarity:
	for i in GearItem.RARITY_NAMES.size():
		if kept is String and kept == GearItem.RARITY_NAMES[i].to_lower():
			return i as GearItem.Rarity
	_fault("rarity")
	if mods == 0:
		return GearItem.Rarity.COMMON
	var magic: int = 2 * GearItem.MOST_A_KIND[GearItem.Rarity.MAGIC]
	return GearItem.Rarity.MAGIC if mods <= magic else GearItem.Rarity.RARE


## The middle for a die that is missing, the nearer end for one beyond its range.
func _roll(from: Dictionary, key: String) -> float:
	var kept: Variant = from.get(key)
	if not _is_number(kept) or is_nan(kept):
		_fault(key, "", true)
		return MIDDLE
	if kept < 0.0 or kept > 1.0:
		_fault(key)
	return clampf(kept, 0.0, 1.0)


func _leave_out(kept: Variant) -> GearItem:
	var title := "An unknown item"
	if kept is Dictionary and kept.get("base") is String:
		var id: String = kept["base"]
		if _is_known(id, GearTables.bases()):
			title = GearTables.bases()[StringName(id)]["name"]
		else:
			title = id.left(LONGEST_NAME).capitalize()
	_fault("item", "%s could not be kept" % title)
	return null


## The names of a list that still exist, each once.
func _known(kept: Variant, names: Array) -> Array[String]:
	var found: Array[String] = []
	if kept is not Array:
		_fault("list", "", true)
		return found
	for name: Variant in kept:
		if name is String and name in names and name not in found:
			found.append(name)
		else:
			_fault("name", "", true)
	return found


func _read_zones(kept: Variant) -> void:
	if kept is not Dictionary:
		_fault("zones", "", true)
		return
	for id: String in kept:
		if not _world.has(id) or kept[id] is not Dictionary:
			_fault("zone", "", true)
			continue
		var zone: Dictionary = _world[id]
		var squares := SaveZones.squares(zone)
		var explored := _ground(kept[id].get("explored"), squares)
		if explored.is_empty():
			_fault("explored", "", true)
			explored.resize(squares)
		record.zones[id] = {
			"dead": _dead(kept[id].get("dead"), zone["packs"]), "explored": explored
		}


func _dead(kept: Variant, packs: Dictionary) -> Dictionary:
	var dead := {}
	if kept is not Dictionary:
		_fault("dead", "", true)
		return dead
	for pack: String in kept:
		if not packs.has(pack) or kept[pack] is not Array:
			_fault("pack", "", true)
			continue
		var numbers := {}
		for number: Variant in kept[pack]:
			if _is_whole(number, 0, packs[pack] - 1):
				numbers[int(number)] = true
			else:
				_fault("mob", "", true)
		if not numbers.is_empty():
			dead[pack] = numbers.keys()
	return dead


## One byte a square out of the runs, or nothing when they don't fit the zone.
static func _ground(runs: Variant, squares: int) -> PackedByteArray:
	var explored := PackedByteArray()
	if runs is not Array:
		return explored
	explored.resize(squares)
	var at := 0
	var now := HeroRecord.HIDDEN
	for run: Variant in runs:
		if not _is_whole(run, 0, squares - at):
			return PackedByteArray()
		var end := at + int(run)
		if now == HeroRecord.SEEN:
			for square in range(at, end):
				explored[square] = HeroRecord.SEEN
		at = end
		now = HeroRecord.SEEN if now == HeroRecord.HIDDEN else HeroRecord.HIDDEN
	return explored if at == squares else PackedByteArray()


## Where he stood; else the start of that zone; else the last town he reached.
func _read_place(kept: Variant) -> void:
	var place: Dictionary = kept if kept is Dictionary else {}
	var zone: Variant = place.get("zone")
	if zone is String and _world.has(zone):
		record.zone = zone
		if _is_one_of(place.get("at"), _world[zone]["places"]):
			record.at = place["at"]
		else:
			_fault("at", "", true)
		return
	_fault("place", "", true)
	record.zone = _world.keys()[0]
	for known: String in record.waypoints:
		if _world[known]["town"]:
			record.zone = known
			record.at = "town"


func _fault(what: String, says := "", silent := false) -> void:
	if faults.size() < MOST_FAULTS:
		faults.append({"what": what, "says": says, "silent": silent})


## The nearest whole number that is allowed, and a fault when that is another one.
func _number(from: Dictionary, key: String, high: int, low := 0) -> int:
	var near := _nearest(from.get(key), low, high)
	if not _is_number(from.get(key)) or from[key] != near:
		_fault(key)
	return near


static func _nearest(kept: Variant, low: int, high: int) -> int:
	if not _is_number(kept) or is_nan(kept):
		return clampi(0, low, high)
	return int(clampf(kept, low, high))


static func _is_number(kept: Variant) -> bool:
	return kept is float or kept is int


static func _is_whole(kept: Variant, low: int, high: int) -> bool:
	return _is_number(kept) and kept >= low and kept <= high and kept == floorf(kept)


static func _is_one_of(kept: Variant, names: Array) -> bool:
	return kept is String and kept in names


static func _is_known(kept: Variant, table: Dictionary) -> bool:
	return kept is String and table.has(StringName(kept))
