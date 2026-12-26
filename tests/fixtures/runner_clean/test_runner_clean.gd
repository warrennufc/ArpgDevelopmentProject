extends "res://tests/test_case.gd"
## Fixtures for tools/ci/check_test_runner.sh: a clean directory must pass and
## exit 0. push_error() is an engine error, not a script error, so by design it
## does not fail a test (see tests/support/script_error_counter.gd).


func test_clean_passes() -> void:
	assert_eq("a" + "b", "ab", "string join")


func test_push_error_does_not_fail() -> void:
	push_error("runner self-test: expected push_error, ignore")
	assert_true(true, "ran past push_error")
