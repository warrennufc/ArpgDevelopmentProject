extends "res://tests/test_case.gd"
## Fixture for tools/ci/check_test_runner.sh: one of three files shared out over parts.


func test_three() -> void:
	assert_true(true)
