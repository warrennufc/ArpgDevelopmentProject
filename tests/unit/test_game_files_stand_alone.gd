extends "res://tests/test_case.gd"
## The built game leaves tools/ and tests/ out, so nothing the game runs may load
## from them (#270): an enemy would have no life and no damage.

const GAME_DIRS: Array[String] = ["res://scripts", "res://scenes", "res://data"]
const KINDS: Array[String] = ["gd", "tscn", "tres"]
const LEFT_OUT: Array[String] = ["res://tools/", "res://tests/"]


func test_no_game_file_loads_from_tools_or_tests() -> void:
	var files: Array[String] = ["res://project.godot"]
	for dir in GAME_DIRS:
		_collect(dir, files)
	assert_true(files.size() > 50, "found only %d game files" % files.size())
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for left_out in LEFT_OUT:
			assert_false(text.contains(left_out), "%s loads from %s" % [path, left_out])


func test_enemy_numbers_come_from_the_game_scripts() -> void:
	assert_true(ResourceLoader.exists("res://scripts/combat/combat_math.gd"))
	assert_true(MobNumbers.life(&"chaser", 1) > 0.0, "a chaser has life")
	assert_true(MobNumbers.damage(&"chaser", 1) > 0.0, "a chaser deals damage")


func _collect(dir: String, into: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(sub), into)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in KINDS:
			into.append(dir.path_join(file))
