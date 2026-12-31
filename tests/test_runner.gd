extends SceneTree
## Minimal headless test runner.
##
## Usage: godot --headless --script res://tests/test_runner.gd
##        [-- --test-dir=res://some/dir --claims=/some/empty/dir --clock=free|real]
## With --claims, runs started together share the files out through that folder, and each
## names the files it ran ("RAN test_x.gd 1.2 s"), so that tools/ci/run_unit_tests.sh can
## check that none is missing. --clock runs only the files marked for the free clock, or
## only the others (tests/support/test_parts.gd).
## Exits with code 1 if any test fails or no tests are found. A test that hits
## a GDScript runtime error fails, even if it made assertions before the error.

const DEFAULT_TEST_DIR := "res://tests/unit"
const ScriptErrorCounter := preload("res://tests/support/script_error_counter.gd")
const TestParts := preload("res://tests/support/test_parts.gd")

var _errors: ScriptErrorCounter
var _errors_in_tests := 0


func _initialize() -> void:
	_errors = ScriptErrorCounter.new()
	OS.add_logger(_errors)
	_run_all()


func _run_all() -> void:
	# Wait one frame so the root viewport is inside the tree and added nodes
	# receive _ready() (and @onready variables are set).
	await process_frame
	var total := 0
	var passed := 0
	var run_errors := 0
	var files := _find_test_files(_test_dir())
	var claims := _argument("--claims=", "")
	if claims != "":
		files = TestParts.on_clock(TestParts.in_order(files), _argument("--clock=", ""))
	for path in files:
		if claims != "" and not TestParts.claim(claims, path):
			continue
		var started := Time.get_ticks_msec()
		# security-ok: gd-dynamic-load test files under res://tests (CI --test-dir fixtures)
		var script: GDScript = load(path)
		# A script with a parse error loads as a broken, non-null GDScript.
		if script == null or not script.can_instantiate():
			printerr("FAIL  could not load %s" % path)
			run_errors += 1
			continue
		# Shared by the tests of this file only (TestCase.load_once), freed after it.
		var loaded_once := {}
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			if await _run_test(script, path, name, loaded_once):
				passed += 1
		if claims != "":
			print("RAN %s %.1f s" % [path.get_file(), (Time.get_ticks_msec() - started) / 1000.0])
	# One more frame, so late errors from the last test are not missed.
	await process_frame
	var stray := _errors.count() - _errors_in_tests
	if stray > 0:
		run_errors += 1
		printerr(
			"FAIL  %d script error(s) outside any test; last: %s" % [stray, _errors.last_message()]
		)
	print("\n%d tests, %d passed, %d failed" % [total, passed, total - passed])
	if run_errors > 0:
		printerr("%d run error(s) outside the tests" % run_errors)
	OS.remove_logger(_errors)
	# With claims, the others may have been quicker and left this one nothing.
	var empty := total == 0 and claims == ""
	quit(1 if passed < total or run_errors > 0 or empty else 0)


func _run_test(script: GDScript, path: String, name: String, loaded_once: Dictionary) -> bool:
	var errors_before := _errors.count()
	var suite = script.new()
	suite.tree = self
	suite.loaded_once = loaded_once
	await suite.before_each()
	await suite.call(name)
	await suite.after_each()
	# Let deferred calls the test queued run now, so their errors count here
	# and not against the next test.
	await process_frame
	var new_errors := _errors.count() - errors_before
	_errors_in_tests += new_errors
	if new_errors > 0:
		suite.failures.append("%d script error(s); last: %s" % [new_errors, _errors.last_message()])
	elif suite.assertions == 0:
		suite.failures.append("no assertions ran")
	if suite.failures.is_empty():
		print("PASS  %s :: %s" % [path.get_file(), name])
		return true
	printerr("FAIL  %s :: %s" % [path.get_file(), name])
	for message in suite.failures:
		printerr("      - %s" % message)
	return false


func _test_dir() -> String:
	return _argument("--test-dir=", DEFAULT_TEST_DIR)


func _argument(prefix: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return fallback


func _find_test_files(test_dir: String) -> PackedStringArray:
	var files: PackedStringArray = []
	var dir := DirAccess.open(test_dir)
	if dir == null:
		printerr("Test directory not found: %s" % test_dir)
		return files
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(test_dir.path_join(file))
	files.sort()
	return files
