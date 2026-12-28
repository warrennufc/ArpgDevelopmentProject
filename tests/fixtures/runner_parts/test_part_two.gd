extends "res://tests/test_case.gd"
## Fixture for tools/ci/check_test_runner.sh: one of three files shared out over parts.


func test_two() -> void:
	assert_true(true)
