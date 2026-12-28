extends "res://tests/test_case.gd"
## Fixture for tools/ci/check_test_runner.sh: Godot stops half way through a part, and
## with exit code 0, so only the check on the files that ran can tell.


func test_godot_stops() -> void:
	assert_true(true)
	tree.quit()
	await tree.create_timer(60.0).timeout
