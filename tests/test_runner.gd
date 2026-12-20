extends SceneTree
## Minimal headless test runner.
##
## Usage: godot --headless --script res://tests/test_runner.gd
## Exits with code 1 if any test fails or no tests are found.

const TEST_DIR := "res://tests/unit"


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	# Wait one frame so the root viewport is inside the tree and added nodes
	# receive _ready() (and @onready variables are set).
	await process_frame
	var total := 0
	var failed := 0
	for path in _find_test_files():
		# security-ok: gd-dynamic-load paths come from listing res://tests/unit only
		var script: GDScript = load(path)
		if script == null:
			printerr("FAIL  could not load %s" % path)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			var suite = script.new()
			suite.tree = self
			suite.before_each()
			await suite.call(name)
			suite.after_each()
			if suite.assertions == 0:
				suite.failures.append("no assertions ran (did the test hit a script error?)")
			if suite.failures.is_empty():
				print("PASS  %s :: %s" % [path.get_file(), name])
			else:
				failed += 1
				printerr("FAIL  %s :: %s" % [path.get_file(), name])
				for message in suite.failures:
					printerr("      - %s" % message)
	print("\n%d tests, %d passed, %d failed" % [total, total - failed, failed])
	quit(1 if failed > 0 or total == 0 else 0)


func _find_test_files() -> PackedStringArray:
	var files: PackedStringArray = []
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		printerr("Test directory not found: %s" % TEST_DIR)
		return files
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(TEST_DIR.path_join(file))
	files.sort()
	return files
