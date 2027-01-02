class_name SaveStore
extends RefCounted
## The six heroes' files (spec 0011, rules 4 and 12 to 19). The game calls [method heroes]
## for the list, [method start_hero] or [method load_hero] when one is chosen, [method save]
## on the tick of a save point, and [method close] before it quits.
##
## Writing happens on a worker thread and in an order that a power cut can't hurt: at every
## moment one whole save lies on the disk, and the next [method load_hero] finds it.

## Told on the main thread. "why" is for the player: "the disk is full".
signal saved(slot: int)
signal not_saved(slot: int, why: String)

enum State { EMPTY, READY, DAMAGED, NEWER, BUSY }

const FOLDER := "user://saves"
const SLOTS := 6
const CLOSING_SECONDS := 5.0
const REPAIRS_KEPT := 5
const FULL := "the disk is full"
const LOCKED := "the save folder can't be written to"
const FAILED := "the save could not be made"
const LATER_GAME := "this hero belongs to a newer version"
## Bytes in a hero's word.
const ID_BYTES := 8
## The files a hero lives in, the newest first.
const FILES: Array[String] = ["tmp", "json", "bak", "start"]

## The version this game writes, and how old ones are brought to it. Tests play a later game.
var version := SaveCheck.VERSION
var upgrades: Dictionary = SaveCheck.UPGRADES

var _folder: String
## The id of the hero played in each slot: only he is ever written there.
var _playing := {}
## Slots whose .start has been laid down by this session.
var _started := {}

# Shared with the worker, only touched under the lock.
var _lock := Mutex.new()
var _waiting := {}
var _busy := false
var _counts := {}
var _repairs := {}
var _trouble := {}

var _task := -1


## What [method load_hero] found.
class Loaded:
	extends RefCounted
	var state := State.EMPTY
	## Null unless the state is READY.
	var record: HeroRecord
	## What the game has to tell him about things left out or given back.
	var messages: Array[String] = []
	## The newest save could not be read, so he is further back than he thinks.
	var fell_back := false
	## How much earlier this save is, in minutes; -1 when nobody can know.
	var minutes_earlier := -1


func _init(folder := FOLDER) -> void:
	_folder = folder
	# The tables are read here, so that no worker thread has to.
	HeroSheet.max_level()
	SaveZones.all()


## One line for each slot, the last played on top and the empty ones last:
## {"slot", "state"}, and for a READY one "class", "body", "level", "zone", "zone_name",
## "at", "seconds_played", "saved_at" and "story" (his title follows from it). Changes nothing.
func heroes() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var rests := flush()
	for slot in range(1, SLOTS + 1):
		if not rests:
			list.append({"slot": slot, "state": State.BUSY, "saved_at": -1})
			continue
		var files := _look(slot)
		var line := {"slot": slot, "state": _state(files), "saved_at": -1}
		if line["state"] == State.READY:
			var record := SaveCheck.read(files[_choice(files)]["data"]).record
			(
				line
				. merge(
					{
						"class": record.hero_class,
						"body": record.body,
						"level": record.level,
						"zone": record.zone,
						"zone_name": SaveZones.all()[record.zone]["name"],
						"at": record.at,
						"seconds_played": record.seconds_played,
						"saved_at": record.saved_at,
						"story": record.story,
					},
					true
				)
			)
		list.append(line)
	list.sort_custom(_comes_first)
	return list


## The slot "Continue" loads, 0 for none.
func last_played() -> int:
	var first := heroes()[0]
	return first["slot"] if first["state"] == State.READY else 0


## Gives a new hero an empty slot and his word. He is on the disk after his first [method
## save]. False when the slot is not empty.
func start_hero(slot: int, record: HeroRecord) -> bool:
	if not _is_slot(slot) or not flush() or _state(_look(slot)) != State.EMPTY:
		return false
	record.id = Crypto.new().generate_random_bytes(ID_BYTES).hex_encode()
	record.count = 0
	_play(slot, record, [])
	return true


## Loads the hero of a slot as he was last saved, and finishes a save that was cut short.
func load_hero(slot: int) -> Loaded:
	var loaded := Loaded.new()
	if not _is_slot(slot):
		return loaded
	if not flush():
		loaded.state = State.BUSY
		return loaded
	_settle(slot)
	var files := _look(slot)
	loaded.state = _state(files)
	if loaded.state != State.READY:
		return loaded
	var from := _choice(files)
	var check := SaveCheck.read(files[from]["data"])
	loaded.record = check.record
	loaded.messages = check.messages()
	var to_keep: Array[String] = []
	if from in ["bak", "start"]:
		loaded.fell_back = true
		var newest := FileAccess.get_modified_time(_path(slot, "json"))
		if files["json"]["there"]:
			to_keep.append("json")
			if newest >= check.record.saved_at and check.record.saved_at > 0:
				loaded.minutes_earlier = roundi((newest - check.record.saved_at) / 60.0)
	if check.needs_copy():
		to_keep.append(from)
	if from != "start" and not _started.has(slot):
		_copy(_path(slot, from), _path(slot, "start"))
	_started[slot] = true
	if check.record.id == "":
		check.record.id = Crypto.new().generate_random_bytes(ID_BYTES).hex_encode()
	_play(slot, check.record, to_keep)
	return loaded


## Takes the photograph now and has it written beside the game. One that still waits to be
## written is replaced. False when this hero is not the one played in this slot.
func save(slot: int, record: HeroRecord) -> bool:
	if record.id == "" or _playing.get(slot, "") != record.id:
		return false
	record.saved_at = int(Time.get_unix_time_from_system())
	var photo := record.photograph()
	photo["version"] = version
	_lock.lock()
	_waiting[slot] = photo
	var rests := not _busy
	_busy = true
	_lock.unlock()
	if rests:
		_rest()
		# Bound to itself, so that it lives until the writing is done.
		_task = WorkerThreadPool.add_task(_work.bind(self), false, "Save a hero")
	return true


## Why the last save of a slot failed, in the player's words; empty when it worked.
func trouble(slot: int) -> String:
	_lock.lock()
	var why: String = _trouble.get(slot, "")
	_lock.unlock()
	return why


## Waits until everything is written. False when that takes longer than this.
func flush(seconds := CLOSING_SECONDS) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while _is_writing():
		if Time.get_ticks_msec() >= until:
			return false
		OS.delay_msec(1)
	_rest()
	return true


## Before the game quits: the writing may end, 5 s at most. Afterwards nothing is saved.
func close() -> bool:
	_playing.clear()
	return flush()


## Takes a hero out of his slot. The save that would have loaded stays as .deleted.json
## until the next one is deleted there. False when a file is held by something else, or
## the slot belongs to a newer game.
func delete_hero(slot: int) -> bool:
	if not _is_slot(slot):
		return false
	_playing.erase(slot)
	_lock.lock()
	_waiting.erase(slot)
	_lock.unlock()
	if not flush():
		return false
	var files := _look(slot)
	if _state(files) == State.NEWER:
		return false
	# His own file goes last: until then he is still there, whole, and not half deleted.
	var last := _choice(files)
	for ending: String in ["start", "bak", "tmp", "json"]:
		if ending != last and files[ending]["there"] and not _remove(_path(slot, ending)):
			return false
	if last != "" and not _replace(_path(slot, last), _path(slot, "deleted.json")):
		return false
	_started.erase(slot)
	_lock.lock()
	_counts.erase(slot)
	_repairs.erase(slot)
	_trouble.erase(slot)
	_lock.unlock()
	return true


func _play(slot: int, record: HeroRecord, to_keep: Array[String]) -> void:
	_playing[slot] = record.id
	_lock.lock()
	_counts[slot] = record.count
	_repairs[slot] = to_keep
	_trouble.erase(slot)
	_lock.unlock()


static func _is_slot(slot: int) -> bool:
	return slot >= 1 and slot <= SLOTS


static func _comes_first(a: Dictionary, b: Dictionary) -> bool:
	var rank := [State.READY, State.NEWER, State.DAMAGED, State.BUSY, State.EMPTY]
	if a["state"] != b["state"]:
		return rank.find(a["state"]) < rank.find(b["state"])
	if a["saved_at"] != b["saved_at"]:
		return a["saved_at"] > b["saved_at"]
	return a["slot"] < b["slot"]


# --- The worker thread ---


func _is_writing() -> bool:
	_lock.lock()
	var writing := _busy
	_lock.unlock()
	return writing


## Gives a finished task back to the pool.
func _rest() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _work(_alive: SaveStore) -> void:
	while true:
		_lock.lock()
		if _waiting.is_empty():
			_busy = false
			_lock.unlock()
			return
		var slot: int = _waiting.keys()[0]
		var photo: Dictionary = _waiting[slot]
		_waiting.erase(slot)
		_lock.unlock()
		var why := _write(slot, photo)
		_lock.lock()
		_trouble[slot] = why
		_lock.unlock()
		_tell.call_deferred(slot, why)


func _tell(slot: int, why: String) -> void:
	if not _is_writing():
		_rest()
	if why == "":
		saved.emit(slot)
	else:
		not_saved.emit(slot, why)


## Rule 13, Writing. Returns why it failed, or nothing.
func _write(slot: int, photo: Dictionary) -> String:
	if not DirAccess.dir_exists_absolute(_folder):
		DirAccess.make_dir_recursive_absolute(_folder)
	# A save that failed half-way may have left a whole .tmp, newer than the rest.
	if not _settle(slot):
		return LOCKED
	var files := _look(slot)
	for ending: String in files:
		if files[ending]["state"] == SaveCheck.State.NEWER:
			return LATER_GAME
		if files[ending]["state"] == SaveCheck.State.LOCKED:
			return LOCKED
	if not _keep_as_it_was(slot, files):
		return FULL
	_lock.lock()
	photo["count"] = _counts.get(slot, 0) + 1
	_lock.unlock()
	var why := _put_and_check(slot, HeroRecord.as_text(photo))
	if why != "":
		return why
	_lock.lock()
	_counts[slot] = photo["count"]
	_lock.unlock()
	return "" if _shift(slot, files) else LOCKED


func _put_and_check(slot: int, text: String) -> String:
	var path := _path(slot, "tmp")
	if text.length() > SaveCheck.LARGEST:
		return FAILED
	var wrote := _put(path, text)
	if wrote != OK and wrote != ERR_FILE_CANT_WRITE:
		return LOCKED
	if wrote != OK or FileAccess.get_file_as_string(path) != text:
		_remove(path)
		return FULL
	if _read(slot, "tmp")["state"] != SaveCheck.State.WHOLE:
		_remove(path)
		return FAILED
	return ""


## The renames: a whole .json becomes the .bak, then the .tmp becomes the .json. A damaged
## .json only goes, so that the good .bak stays.
func _shift(slot: int, files: Dictionary) -> bool:
	if files["json"]["state"] == SaveCheck.State.WHOLE:
		if not _replace(_path(slot, "json"), _path(slot, "bak")):
			return false
	return _replace(_path(slot, "tmp"), _path(slot, "json"))


## Ends a save that was cut short, or takes its remains away. False when it can't.
func _settle(slot: int) -> bool:
	var files := _look(slot)
	if not files["tmp"]["there"] or _state(files) == State.NEWER:
		return true
	return _shift(slot, files) if _choice(files) == "tmp" else _remove(_path(slot, "tmp"))


## What the coming save would wipe out: a file that had to be repaired, and the last save
## an older game made.
func _keep_as_it_was(slot: int, files: Dictionary) -> bool:
	_lock.lock()
	var to_keep: Array = _repairs.get(slot, [])
	_lock.unlock()
	for ending: String in to_keep:
		if not _keep_repaired(slot, ending):
			return false
	_lock.lock()
	_repairs.erase(slot)
	_lock.unlock()
	var from := _choice(files)
	if from == "" or files[from]["version"] >= version:
		return true
	return _copy(_path(slot, from), _path(slot, "v%d.json" % files[from]["version"]))


func _keep_repaired(slot: int, ending: String) -> bool:
	if not FileAccess.file_exists(_path(slot, ending)):
		return true
	var numbers: Array[int] = []
	var start := "slot_%d.repair_" % slot
	for file in DirAccess.get_files_at(_folder):
		if file.begins_with(start) and file.ends_with(".json"):
			numbers.append(file.trim_prefix(start).trim_suffix(".json").to_int())
	numbers.sort()
	var next: int = 1 if numbers.is_empty() else numbers.back() + 1
	if not _copy(_path(slot, ending), _path(slot, "repair_%d.json" % next)):
		return false
	while numbers.size() >= REPAIRS_KEPT:
		_remove(_path(slot, "repair_%d.json" % numbers.pop_front()))
	return true


# --- The files ---


func _path(slot: int, ending: String) -> String:
	return "%s/slot_%d.%s" % [_folder, slot, ending]


## Every file of a slot as it lies there.
func _look(slot: int) -> Dictionary:
	var files := {}
	for ending in FILES:
		files[ending] = _read(slot, ending)
	return files


## {"there", "state", "data" brought to this version, "version" it has on the disk}.
func _read(slot: int, ending: String) -> Dictionary:
	var path := _path(slot, ending)
	var found := {"there": false, "state": SaveCheck.State.NONE, "data": null, "version": 0}
	if not FileAccess.file_exists(path):
		return found
	found["there"] = true
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		found["state"] = SaveCheck.State.LOCKED
		return found
	found["state"] = SaveCheck.State.DAMAGED
	if file.get_length() > SaveCheck.LARGEST:
		return found
	var data: Variant = SaveCheck.parse(file.get_buffer(file.get_length()))
	file.close()
	if data is Dictionary:
		found["version"] = data.get("version")
		data = SaveCheck.upgraded(data, version, upgrades)
	found["state"] = SaveCheck.state_of(data, version)
	found["data"] = data
	return found


static func _state(files: Dictionary) -> State:
	for ending: String in files:
		if files[ending]["state"] == SaveCheck.State.NEWER:
			return State.NEWER
	if _choice(files) != "":
		return State.READY
	# Half a .tmp alone is a hero whose first save never was one.
	for ending: String in ["json", "bak", "start"]:
		if files[ending]["there"]:
			return State.DAMAGED
	return State.EMPTY


## Rule 13, Loading: the file that holds the hero, or nothing.
static func _choice(files: Dictionary) -> String:
	var whole := FILES.filter(
		func(ending: String) -> bool: return files[ending]["state"] == SaveCheck.State.WHOLE
	)
	if "tmp" not in whole:
		return "" if whole.is_empty() else whole[0]
	if whole.size() == 1:
		return "tmp"
	# The newest whole one of the others has to be an earlier save of the same hero.
	var tmp: Dictionary = files["tmp"]["data"]
	var other: Dictionary = files[whole[1]]["data"]
	var same := SaveCheck.id_of(tmp) != "" and SaveCheck.id_of(tmp) == SaveCheck.id_of(other)
	if same and SaveCheck.count_of(tmp) > SaveCheck.count_of(other):
		return "tmp"
	return whole[1]


## Moves a file over another. Windows deletes the old one first and then moves, so this does
## the same everywhere, and the order of rule 13 allows for it.
func _replace(from: String, to: String) -> bool:
	return (not FileAccess.file_exists(to) or _remove(to)) and _move(from, to)


# The four things that change the disk. Tests cut the power between any two of them.


func _put(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var done := file.store_string(text)
	file.flush()
	done = done and file.get_error() == OK
	file.close()
	return OK if done else ERR_FILE_CANT_WRITE


func _move(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(from, to) == OK


func _copy(from: String, to: String) -> bool:
	if DirAccess.copy_absolute(from, to) == OK:
		return true
	_remove(to)
	return false


func _remove(path: String) -> bool:
	# security-ok: gd-delete every path is the save folder, a slot from 1 to 6 and a fixed ending
	return DirAccess.remove_absolute(path) == OK
