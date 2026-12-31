extends "res://tests/test_case.gd"
## The test files are shared out over processes: none lost, none run twice.

const TestParts := preload("res://tests/support/test_parts.gd")
const DIR := "res://tests/unit"


func test_the_order_keeps_every_file() -> void:
	var paths: PackedStringArray = []
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gd"):
			paths.append(DIR.path_join(file))
	var ordered := TestParts.in_order(paths)
	assert_true(ordered[0].get_file().begins_with("test_zone_"), "a long zone test goes first")
	ordered.sort()
	paths.sort()
	assert_eq(ordered, paths, "the same files")


func test_a_file_is_claimed_once() -> void:
	var claims := OS.get_temp_dir().path_join("emberfall_claims_%d" % OS.get_process_id())
	DirAccess.make_dir_absolute(claims)
	assert_true(TestParts.claim(claims, "res://a/test_x.gd"), "the first to ask gets it")
	assert_false(TestParts.claim(claims, "res://a/test_x.gd"), "the second does not")
	assert_true(TestParts.claim(claims, "res://a/test_y.gd"), "another file is free")
	for file in ["test_x.gd", "test_y.gd"]:
		DirAccess.remove_absolute(claims.path_join(file))
	DirAccess.remove_absolute(claims)


func test_without_a_claims_folder_nothing_is_claimed() -> void:
	# Then no part runs the file, and run_unit_tests.sh fails the run for it.
	assert_false(TestParts.claim("/no/such/folder", "res://a/test_x.gd"))


func test_each_file_runs_on_one_clock_only() -> void:
	var paths: PackedStringArray = []
	for file in DirAccess.get_files_at(DIR):
		if file.begins_with("test_") and file.ends_with(".gd"):
			paths.append(DIR.path_join(file))
	var free := TestParts.on_clock(paths, "free")
	var real := TestParts.on_clock(paths, "real")
	assert_true(DIR.path_join("test_player_dodge.gd") in free, "a long fight runs free")
	assert_true(DIR.path_join("test_voice_attack.gd") in real, "a sound that is heard does not")
	var both := free + real
	both.sort()
	paths.sort()
	assert_eq(both, paths, "each file once")
	assert_eq(TestParts.on_clock(paths, ""), paths, "all of them when no clock is asked for")
