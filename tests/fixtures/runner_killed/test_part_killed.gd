extends "res://tests/test_case.gd"
## Fixture for tools/ci/check_test_runner.sh: Godot dies half way through a part.


func test_godot_dies() -> void:
	assert_true(true)
	OS.kill(OS.get_process_id())
