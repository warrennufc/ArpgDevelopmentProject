extends "res://tests/test_case.gd"
## Shared by the tests of spec 0011: a folder of their own under user://, never the
## player's, a hero who has everything, and the spec's example save.

const EXAMPLE := "res://tests/data/save_v1_example.json"
const ENDINGS: Array[String] = ["json", "bak", "start", "tmp"]

var folder: String


func before_each() -> void:
	folder = "user://test_saves_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	empty_folder()


func after_each() -> void:
	empty_folder()
	# security-ok: gd-delete the tests' own folder, named here
	DirAccess.remove_absolute(folder)


func empty_folder() -> void:
	for file in DirAccess.get_files_at(folder):
		# security-ok: gd-delete files of the tests' own folder
		DirAccess.remove_absolute(folder + "/" + file)


func path(ending: String, slot := 1) -> String:
	return "%s/slot_%d.%s" % [folder, slot, ending]


func has(ending: String, slot := 1) -> bool:
	return FileAccess.file_exists(path(ending, slot))


func bytes(ending: String, slot := 1) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path(ending, slot))


func lay(ending: String, what: PackedByteArray, slot := 1) -> void:
	var file := FileAccess.open(path(ending, slot), FileAccess.WRITE)
	file.store_buffer(what)
	file.close()


func lay_data(ending: String, data: Variant, slot := 1) -> void:
	lay(ending, JSON.stringify(data).to_utf8_buffer(), slot)


## What a file holds, or null.
func data_of(ending: String, slot := 1) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path(ending, slot)))


## As it comes back from a file: every number a decimal.
func as_read(data: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(data))


func example() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE))


## A save of a hero with no more than a name, its XP telling which one it is.
func small(id: String, count: int) -> Dictionary:
	var data := example()
	data["id"] = id
	data["count"] = count
	data["hero"]["xp"] = count
	return data


## Level 100, all 99 points spent, ten worn items, a bag full of five-mod rares, and every
## zone half explored with half its mobs dead.
func full_hero() -> HeroRecord:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var sheet := HeroSheet.new("warrior", 100)
	sheet.gold = 123456
	sheet.silver = 789
	while sheet.skills.points_left() > 0:
		for skill: StringName in sheet.skills.skills:
			sheet.skills.spend(skill)
	var worn := {
		"head": &"plate_head_b2",
		"amulet": &"iron_torc",
		"chest": &"plate_chest_b2",
		"gloves": &"plate_gloves_b2",
		"belt": &"rope_belt",
		"boots": &"plate_boots_b2",
		"ring_1": &"ruby_ring",
		"ring_2": &"sapphire_ring",
		"main_hand": &"one_hand_axe_b2",
		"off_hand": &"shield_b2",
	}
	for place: String in worn:
		sheet.worn[place] = _rare(rng, worn[place], 1)
	var bases := [&"ruby_ring", &"iron_torc", &"plate_chest_b2", &"one_hand_axe_b2", &"rope_belt"]
	for i in HeroSheet.BAG_PLACES:
		sheet.bag[i] = _rare(rng, bases[i % bases.size()], 5)
	var record := HeroRecord.new()
	record.take(sheet)
	record.seconds_played = 400000
	record.body = "female"
	for step: String in SaveZones.steps():
		record.do_step(step)
	for zone: String in SaveZones.all():
		record.wake_waypoint(zone)
		for square in SaveZones.squares(SaveZones.all()[zone]):
			if rng.randf() < 0.5:
				record.see(zone, square)
		for pack: String in SaveZones.all()[zone]["packs"]:
			for number in int(SaveZones.all()[zone]["packs"][pack]):
				if rng.randf() < 0.5:
					record.mark_dead(zone, pack, number)
	record.zone = "act4_queens_rath"
	record.at = "waypoint"
	return record


func _rare(rng: RandomNumberGenerator, base: StringName, least_mods: int) -> GearItem:
	while true:
		var item := GearItem.roll(rng, base, GearItem.Rarity.RARE, 100, "warrior")
		if item.mods.size() >= least_mods:
			return item
	return null
