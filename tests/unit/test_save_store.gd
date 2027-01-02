# gdlint: disable=max-public-methods
extends "res://tests/support/save_case.gd"
## Spec 0011, rules 4 and 12 to 19: the six heroes' files. The power is cut between any two
## changes of the disk, and the hero must still be there.

const ID := "0123456789abcdef"


## A store whose power can go: after [member left] changes of the disk nothing happens any
## more. A file being written then stays as [member remains]: cut off or filled with zeros.
class Mains:
	extends SaveStore
	var left := -1
	var remains := "half"
	## The highest count that ever lay whole on the disk.
	var best := 0
	var done := 0

	func _on() -> bool:
		if left == 0:
			return false
		left -= 1
		done += 1
		return true

	func _put(path: String, text: String) -> Error:
		if left == 0:
			if remains != "":
				var bytes := text.to_utf8_buffer()
				if remains == "half":
					bytes = bytes.slice(0, bytes.size() / 2)
				else:
					bytes.fill(0)
				var file := FileAccess.open(path, FileAccess.WRITE)
				file.store_buffer(bytes)
				file.close()
				remains = ""
			return ERR_FILE_CANT_WRITE
		_on()
		var result := super(path, text)
		best = maxi(best, int(JSON.parse_string(text)["count"]))
		return result

	func _move(from: String, to: String) -> bool:
		return _on() and super(from, to)

	func _copy(from: String, to: String) -> bool:
		return _on() and super(from, to)

	func _remove(path: String) -> bool:
		return _on() and super(path)


## A store whose disk waits until it is let go, or is full.
class Slow:
	extends SaveStore
	var gate := Semaphore.new()
	var full := false
	var written := 0
	var writing := false

	func _put(path: String, text: String) -> Error:
		writing = true
		gate.wait()
		written += 1
		if full:
			super(path, text.left(text.length() / 2))
			return ERR_FILE_CANT_WRITE
		return super(path, text)


func _hero() -> HeroRecord:
	return SaveCheck.read(example()).record


## A new hero on the disk, saved this often; his XP is the number of the save.
func _saved(store: SaveStore, times: int, slot := 1) -> HeroRecord:
	var record := _hero()
	assert_true(store.start_hero(slot, record))
	for i in times:
		_save(store, record, i + 1, slot)
	return record


func _save(store: SaveStore, record: HeroRecord, xp: int, slot := 1) -> void:
	record.xp = xp
	assert_true(store.save(slot, record))
	assert_true(store.flush())


func test_a_hero_is_saved_loaded_and_saved_again() -> void:
	var record := full_hero()
	var store := SaveStore.new(folder)
	assert_true(store.start_hero(3, record))
	assert_eq(record.id.length(), 16)
	assert_true(store.save(3, record) and store.close())
	assert_eq(store.trouble(3), "")
	var first: Dictionary = data_of("json", 3)
	assert_eq([first["version"], first["count"]], [1.0, 1.0])
	store = SaveStore.new(folder)
	var loaded := store.load_hero(3)
	assert_eq(loaded.state, SaveStore.State.READY)
	assert_eq(loaded.messages.size(), 0)
	assert_false(loaded.fell_back)
	assert_true(store.save(3, loaded.record) and store.close())
	var second: Dictionary = data_of("json", 3)
	assert_eq(second["count"], 2.0)
	for key: String in ["count", "saved_at"]:
		second[key] = first[key]
	assert_eq(JSON.stringify(second, "", false), JSON.stringify(first, "", false))
	assert_false(has("tmp", 3))
	assert_eq(bytes("bak", 3), bytes("start", 3), "both are the save he loaded")
	assert_false(has("repair_1.json", 3))


func test_the_game_writes_to_its_own_folder() -> void:
	assert_eq(SaveStore.FOLDER, "user://saves")
	assert_true(ProjectSettings.get_setting("application/config/use_custom_user_dir"))
	assert_eq(ProjectSettings.get_setting("application/config/custom_user_dir_name"), "Emberfall")
	assert_true(OS.get_user_data_dir().get_file() == "Emberfall", OS.get_user_data_dir())


func test_only_the_hero_played_is_written() -> void:
	var store := SaveStore.new(folder)
	var record := _saved(store, 1)
	assert_false(store.save(2, record), "not his slot")
	assert_false(store.save(1, _hero()), "not this hero")
	assert_false(store.start_hero(1, _hero()), "somebody lives there")
	assert_false(store.start_hero(0, _hero()) or store.start_hero(7, _hero()))
	assert_true(store.close())
	assert_false(store.save(1, record), "the game is closing")


## Three saves in a row with .json whole, damaged or missing at the start, the power cut
## after every change of the disk: loading gives the newest save that was ever whole.
func test_a_power_cut_never_loses_a_whole_save() -> void:
	var cuts := 0
	for start: String in ["whole", "zeros", "half", "missing"]:
		for remains: String in ["half", "zeros"]:
			var left := 0
			while true:
				var store := _three_saves(start, left, remains)
				var still_on := store.left != 0
				_expect_best(store.best, [start, remains, left])
				cuts += 1
				left += 1
				if still_on:
					break
	assert_true(cuts > 100, "%d cuts" % cuts)


func _three_saves(start: String, left: int, remains: String) -> Mains:
	empty_folder()
	var before := SaveStore.new(folder)
	_saved(before, 2)
	var whole := bytes("json")
	if start == "zeros":
		whole.fill(0)
		lay("json", whole)
	elif start == "half":
		lay("json", whole.slice(0, 700))
	elif start == "missing":
		# security-ok: gd-delete a file of the tests' own folder
		DirAccess.remove_absolute(path("json"))
	var store := Mains.new(folder)
	store.left = left
	store.remains = remains
	store.best = 2 if start == "whole" else 1
	var record := store.load_hero(1).record
	for i in 3:
		record.xp = record.count + i + 1
		store.save(1, record)
		store.flush()
	return store


func _expect_best(best: int, what: Variant) -> void:
	var after := SaveStore.new(folder)
	var loaded := after.load_hero(1)
	assert_eq(loaded.state, SaveStore.State.READY, str(what))
	if loaded.record != null:
		assert_eq(loaded.record.count, best, str(what))
		assert_eq(loaded.record.xp, float(best), str(what))
		_save(after, loaded.record, best + 1)
		assert_eq(after.trouble(1), "", "and he can go on")
		assert_eq(data_of("json")["count"], best + 1.0, str(what))


func test_a_second_power_cut_while_the_first_is_mended() -> void:
	for left in 14:
		for again in 4:
			var store := _three_saves("whole", left, "half")
			var mending := Mains.new(folder)
			mending.left = again
			mending.load_hero(1)
			_expect_best(store.best, [left, again])


func test_a_new_heros_first_save_counts_once_tmp_is_whole() -> void:
	for remains: String in ["half", "zeros"]:
		empty_folder()
		var store := Mains.new(folder)
		store.remains = remains
		assert_true(store.start_hero(1, _hero()))
		store.left = 0
		var record := _hero()
		record.id = store._playing[1]
		store.save(1, record)
		store.flush()
		assert_true(has("tmp") and not has("json"))
		assert_eq(SaveStore.new(folder).load_hero(1).state, SaveStore.State.EMPTY, remains)
	lay_data("tmp", small(ID, 1))
	var loaded := SaveStore.new(folder).load_hero(1)
	assert_eq([loaded.state, loaded.record.count], [SaveStore.State.READY, 1])
	assert_true(has("json") and not has("tmp"), "the cut save is finished")


func test_which_file_wins() -> void:
	# tmp, json, bak, start: [id, count], "x" for a damaged one, null for none; then the count.
	var other := "fedcba9876543210"
	var rows := [
		[null, [ID, 5], [ID, 4], [ID, 2], 5],
		[[ID, 6], [ID, 5], [ID, 4], null, 6],
		[[ID, 5], [ID, 5], [ID, 4], null, 5],
		[[ID, 3], [ID, 5], null, null, 5],
		[[ID, 3], [ID, 2], [ID, 9], null, 3],
		["x", [ID, 5], [ID, 4], null, 5],
		[[ID, 6], "x", [ID, 4], null, 6],
		[[ID, 6], null, [ID, 5], null, 6],
		[[ID, 4], "x", [ID, 5], null, 5],
		[null, [ID, 5], [ID, 9], [ID, 9], 5],
		[null, "x", [ID, 4], [ID, 2], 4],
		[null, "x", "x", [ID, 2], 2],
		[[ID, 6], "x", "x", [ID, 2], 6],
		[[ID, 6], null, null, null, 6],
		[[ID, 6], "x", "x", "x", 6],
		[[other, 9], [ID, 5], null, null, 5],
		[[other, 9], "x", [ID, 4], null, 4],
		[[other, 9], "x", "x", [ID, 2], 2],
		[null, [ID, 5], [other, 9], [other, 9], 5],
	]
	for row: Array in rows:
		empty_folder()
		for i in 4:
			var ending: String = ["tmp", "json", "bak", "start"][i]
			if row[i] is Array:
				lay_data(ending, small(row[i][0], row[i][1]))
			elif row[i] == "x":
				lay(ending, PackedByteArray([0, 0, 0]))
		var store := SaveStore.new(folder)
		var listed: Dictionary = store.heroes()[0]
		assert_eq(listed["state"], SaveStore.State.READY, str(row))
		var record := store.load_hero(1).record
		assert_eq([record.id, record.count], [ID, row[4]], str(row))
		assert_false(has("tmp"), str(row))
		_save(store, record, 1)
		assert_eq(data_of("json")["count"], row[4] + 1.0, str(row))


func test_falling_back_is_told() -> void:
	_saved(SaveStore.new(folder), 2)
	var old: Dictionary = data_of("bak")
	old["saved_at"] = int(Time.get_unix_time_from_system()) - 660
	lay_data("bak", old)
	var monk: Dictionary = data_of("json")
	monk["hero"]["class"] = "monk"
	lay_data("json", monk)
	var damaged := bytes("json")
	var store := SaveStore.new(folder)
	var loaded := store.load_hero(1)
	assert_true(loaded.fell_back)
	assert_eq(loaded.minutes_earlier, 11)
	assert_eq(loaded.record.count, 1)
	assert_eq(bytes("json"), damaged, "still there as it was")
	_save(store, loaded.record, 9)
	assert_eq(bytes("repair_1.json"), damaged, "kept before the first save")
	assert_eq(data_of("bak")["count"], 1.0, "the good one stays")


func test_rubbish_shows_as_damaged_and_can_only_be_deleted() -> void:
	var rubbish := {
		"empty": "",
		"list": "[]",
		"deep": "[".repeat(1000) + "]".repeat(1000),
		"deep inside": '{"version":1,"hero":' + "[".repeat(1000) + "]".repeat(1000) + "}",
		"2 MB": "a".repeat(2097152),
		"level": JSON.stringify(example()).replace('"level":16', '"level":1e999'),
	}
	for name: String in rubbish:
		empty_folder()
		lay("json", rubbish[name].to_utf8_buffer())
		var was := bytes("json")
		var started := Time.get_ticks_msec()
		var store := SaveStore.new(folder)
		assert_eq(store.load_hero(1).state, SaveStore.State.DAMAGED, name)
		assert_true(Time.get_ticks_msec() - started < 1000, name)
		assert_false(store.start_hero(1, _hero()), name)
		assert_eq(bytes("json"), was, name + ": as it was")
		assert_true(store.start_hero(2, _hero()), "the others go on")
		assert_true(store.delete_hero(1), name)
		assert_true(store.start_hero(1, _hero()), name)
	assert_eq(SaveStore.new(folder).load_hero(4).state, SaveStore.State.EMPTY, "no file")


func test_a_repaired_file_is_kept_first_and_the_newest_five() -> void:
	for i in 7:
		var data := small(ID, i + 1)
		data["hero"]["gold"] = -1
		lay_data("json", data)
		var was := bytes("json")
		var store := SaveStore.new(folder)
		var record := store.load_hero(1).record
		assert_eq(bytes("json"), was, "loading leaves it alone")
		assert_false(has("repair_%d.json" % (i + 1)), "not before he saves")
		_save(store, record, 5)
		assert_eq(bytes("repair_%d.json" % (i + 1)), was)
		_save(store, record, 6)
		assert_false(has("repair_%d.json" % (i + 2)), "once is enough")
	assert_false(has("repair_2.json"))
	assert_true(has("repair_3.json") and has("repair_7.json"))
	empty_folder()
	var silent := small(ID, 1)
	silent["story"].append("moon_landing")
	lay_data("json", silent)
	var quiet := SaveStore.new(folder)
	_save(quiet, quiet.load_hero(1).record, 5)
	assert_false(has("repair_1.json"), "the world changed, his file was fine")


func test_a_deleted_hero_never_comes_back() -> void:
	var store := SaveStore.new(folder)
	var record := _saved(store, 10)
	store = SaveStore.new(folder)
	record = store.load_hero(1).record
	_save(store, record, 11)
	lay_data("tmp", small(record.id, 99))
	var last := bytes("tmp")
	assert_true(store.delete_hero(1))
	for ending in ENDINGS:
		assert_false(has(ending), ending)
	assert_eq(bytes("deleted.json"), last, "the one that would have loaded")
	assert_false(store.save(1, record), "nor by a late save")
	assert_eq(store.load_hero(1).state, SaveStore.State.EMPTY)
	store = SaveStore.new(folder)
	assert_eq(store.load_hero(1).state, SaveStore.State.EMPTY, "after a restart")
	var young := _saved(store, 1)
	assert_true(young.id != record.id)
	lay("json", PackedByteArray([0]))
	assert_eq(
		SaveStore.new(folder).load_hero(1).state, SaveStore.State.DAMAGED, "never the old one"
	)
	assert_eq(bytes("deleted.json"), last, "until another is deleted")


func test_deleting_with_a_power_cut_keeps_him_whole_or_gone() -> void:
	for left in 6:
		empty_folder()
		var store := SaveStore.new(folder)
		_saved(store, 3)
		SaveStore.new(folder).load_hero(1)
		var cut := Mains.new(folder)
		cut.left = left
		var gone := cut.delete_hero(1)
		var loaded := SaveStore.new(folder).load_hero(1)
		if gone:
			assert_eq(loaded.state, SaveStore.State.EMPTY)
		else:
			assert_eq(loaded.record.count, 3, "cut %d" % left)


func test_deleting_drops_a_save_that_still_waits() -> void:
	var store := Slow.new(folder)
	var record := _hero()
	store.start_hero(1, record)
	store.save(1, record)
	store.save(1, record)
	for i in 5:
		store.gate.post()
	assert_true(store.delete_hero(1))
	assert_false(has("json") or has("tmp"))
	assert_true(store.written <= 1)


func test_every_old_version_loads() -> void:
	for file: String in ["save_v1_example.json", "save_v1_full.json"]:
		lay("json", FileAccess.get_file_as_bytes("res://tests/data/" + file))
		var loaded := SaveStore.new(folder).load_hero(1)
		assert_eq(loaded.state, SaveStore.State.READY, file)
		assert_eq(loaded.messages.size(), 0, file)
		assert_true(loaded.record.worn.size() >= 3, file)


func test_a_later_game_brings_an_old_save_along_and_keeps_it() -> void:
	lay_data("json", small(ID, 7))
	lay_data("bak", small(ID, 6))
	var old := bytes("json")
	var store := SaveStore.new(folder)
	store.version = 3
	store.upgrades = {
		1:
		func(data: Dictionary) -> Dictionary:
			data["hero"]["gold"] += 1
			return data,
		2:
		func(data: Dictionary) -> Dictionary:
			data["hero"]["gold"] *= 2
			return data,
	}
	var record := store.load_hero(1).record
	assert_eq(record.gold, (312 + 1) * 2, "one step after the other")
	assert_eq(bytes("json"), old)
	assert_false(has("v1.json"), "not before he saves")
	_save(store, record, 8)
	assert_eq(data_of("json")["version"], 3.0)
	assert_eq(bytes("v1.json"), old)
	_save(store, record, 9)
	_save(store, record, 10)
	assert_eq(bytes("v1.json"), old, "only the first time")


func test_a_newer_save_is_grey_and_untouched() -> void:
	for newer in ENDINGS:
		empty_folder()
		for ending in ENDINGS:
			lay_data(ending, small(ID, 5))
		var data := small(ID, 6)
		data["version"] = 2
		data["hero"] = "told quite differently"
		lay_data(newer, data)
		var before := ENDINGS.map(func(ending: String) -> PackedByteArray: return bytes(ending))
		var store := SaveStore.new(folder)
		assert_eq(store.load_hero(1).state, SaveStore.State.NEWER, newer)
		assert_eq(store.heroes()[0]["state"], SaveStore.State.NEWER, newer)
		assert_false(store.start_hero(1, _hero()))
		assert_false(store.delete_hero(1))
		var after := ENDINGS.map(func(ending: String) -> PackedByteArray: return bytes(ending))
		assert_eq(after, before, newer)
		assert_eq(DirAccess.get_files_at(folder).size(), 4, newer)


func test_no_room_keeps_the_old_save_and_says_so() -> void:
	var store := Slow.new(folder)
	var told: Array[String] = []
	store.not_saved.connect(func(_slot: int, why: String) -> void: told.append(why))
	store.gate.post()
	var record := _saved(store, 1)
	var old := bytes("json")
	store.full = true
	store.gate.post()
	_save(store, record, 2)
	assert_eq(store.trouble(1), "the disk is full")
	assert_eq(bytes("json"), old, "untouched")
	assert_false(has("tmp"), "no remains take the last room")
	await tree.process_frame
	assert_eq(told, ["the disk is full"] as Array[String])
	store.full = false
	store.gate.post()
	_save(store, record, 3)
	assert_eq(store.trouble(1), "")
	assert_eq(data_of("json")["hero"]["xp"], 3.0)
	assert_eq(data_of("json")["count"], 2.0)


func test_a_locked_folder_keeps_the_old_save_and_says_so() -> void:
	var store := SaveStore.new(folder)
	var record := _saved(store, 1)
	var old := bytes("json")
	# Nobody can write a file where a folder stands.
	DirAccess.make_dir_absolute(path("tmp"))
	_save(store, record, 2)
	assert_eq(store.trouble(1), SaveStore.LOCKED)
	assert_eq(bytes("json"), old)
	# security-ok: gd-delete a folder in the tests' own folder
	DirAccess.remove_absolute(path("tmp"))
	_save(store, record, 3)
	assert_eq(store.trouble(1), "")
	assert_eq(data_of("json")["hero"]["xp"], 3.0)


func test_the_last_of_three_saves_replaces_the_second() -> void:
	var store := Slow.new(folder)
	var told: Array[int] = []
	store.saved.connect(func(slot: int) -> void: told.append(slot))
	var record := _hero()
	store.start_hero(1, record)
	# The first is being written, the disk waits.
	record.xp = 1
	var started := Time.get_ticks_msec()
	store.save(1, record)
	while not store.writing:
		OS.delay_msec(1)
	record.xp = 2
	store.save(1, record)
	record.xp = 3
	store.save(1, record)
	# What happens after the tick of the save is not in it.
	record.xp = 4
	assert_true(Time.get_ticks_msec() - started < 1000, "the game does not wait")
	assert_false(store.flush(0.05), "nor longer than it is told")
	for i in 3:
		store.gate.post()
	assert_true(store.close())
	assert_eq(store.written, 2)
	assert_eq(data_of("json")["hero"]["xp"], 3.0)
	assert_eq(data_of("bak")["hero"]["xp"], 1.0)
	assert_eq([data_of("bak")["count"], data_of("json")["count"]], [1.0, 2.0])
	await tree.process_frame
	assert_eq(told, [1, 1] as Array[int])


func test_closing_waits_for_a_slow_disk() -> void:
	var store := Slow.new(folder)
	var record := _hero()
	store.start_hero(1, record)
	store.save(1, record)
	var later := Thread.new()
	later.start(
		func() -> void:
			OS.delay_msec(200)
			store.gate.post()
	)
	assert_true(store.close())
	later.wait_to_finish()
	assert_eq(SaveStore.new(folder).load_hero(1).state, SaveStore.State.READY)
	assert_eq(SaveStore.CLOSING_SECONDS, 5.0)


func test_the_list_has_the_last_played_on_top() -> void:
	for row: Array in [[2, 100], [4, 300], [5, 200]]:
		var data := small("hero%d" % row[0], 1)
		data["saved_at"] = row[1]
		lay_data("json", data, row[0])
	lay("json", PackedByteArray([0]), 1)
	var newer := small("newer", 1)
	newer["version"] = 2
	lay_data("json", newer, 3)
	var store := SaveStore.new(folder)
	var list := store.heroes()
	assert_eq(list.map(func(line: Dictionary) -> int: return line["slot"]), [4, 5, 2, 3, 1, 6])
	assert_eq(store.last_played(), 4)
	var first := list[0]
	assert_eq(
		[first["class"], first["level"], first["zone_name"], first["at"]],
		["warrior", 16, SaveZones.all()["act2_slieve_morne"]["name"], "waypoint"]
	)
	assert_eq([first["seconds_played"], first["saved_at"]], [7560.0, 300])


## Rule 20: copying one .json moves one hero.
func test_a_copied_json_is_a_hero() -> void:
	_saved(SaveStore.new(folder), 2)
	lay("json", bytes("json"), 5)
	var store := SaveStore.new(folder)
	var loaded := store.load_hero(5)
	assert_eq(loaded.record.count, 2)
	_save(store, loaded.record, 3, 5)
	assert_eq(data_of("json", 1)["count"], 2.0)
	assert_eq(data_of("json", 5)["count"], 3.0)
