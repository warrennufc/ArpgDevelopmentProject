extends "res://tests/test_case.gd"
## Fixtures for tools/ci/check_test_runner.sh. These tests are NOT part of the
## real suite (the runner only scans tests/unit by default). Each one has a
## known outcome that the check asserts: a runner that reports any of the
## error_* tests as PASS hides real failures.


func test_clean_passes() -> void:
	assert_eq(1 + 1, 2, "arithmetic")


func test_error_after_an_assertion() -> void:
	assert_true(true, "first assertion runs")
	var missing: Object = null
	missing.call("no_such_method")
	assert_true(true, "never reached")


func test_error_in_a_helper() -> void:
	assert_true(true, "first assertion runs")
	_broken_helper({})


func test_error_after_an_await() -> void:
	assert_true(true, "first assertion runs")
	await tree.process_frame
	var values: Array = []
	assert_true(values[3] == 0, "out of range read")


func test_error_in_a_deferred_call() -> void:
	assert_true(true, "first assertion runs")
	_broken_helper.call_deferred({})


func _broken_helper(data: Dictionary) -> void:
	var node: Node = data.get("node")
	node.queue_free()
