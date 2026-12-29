extends RefCounted
## Base class for unit tests. Test files live in tests/unit, are named
## test_*.gd, extend this script, and define methods starting with "test_".
## before_each()/after_each() run around every test. A test may use await
## (for example `await tree.physics_frame`) to run the game for a few frames, and
## so may before_each()/after_each().

var tree: SceneTree
## One physics tick at the project rate (spec 0003: 120 Hz). Tests that step
## physics logic use this, or loop over TICK_RATES, never a literal 1/60.
var tick_delta: float = 1.0 / Engine.physics_ticks_per_second
var failures: PackedStringArray = []
var assertions := 0
## What load_once() has loaded. The runner gives every test of one file the same one,
## and drops it after the file's last test.
var loaded_once: Dictionary = {}


## Physics ticks that cover `seconds` at the project rate (spec convention:
## the first tick whose elapsed time reaches it, input tick counted as 1).
func ticks_for(seconds: float) -> int:
	return ceili(seconds * Engine.physics_ticks_per_second - 0.001)


## Loads a scene or other resource once for the whole test file. A zone scene takes
## most of a second to read, and a plain load() reads it again in every test, because
## nothing holds it between them (#310). Each test still builds its own instance:
## do not change the loaded resource itself in a test.
func load_once(path: String) -> Resource:
	if not loaded_once.has(path):
		loaded_once[path] = load(path)
	return loaded_once[path]


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(message: String) -> void:
	failures.append(message)


func assert_true(condition: bool, message := "expected true") -> void:
	assertions += 1
	if not condition:
		fail(message)


func assert_false(condition: bool, message := "expected false") -> void:
	assert_true(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message := "") -> void:
	assertions += 1
	if actual != expected:
		fail("%s expected %s, got %s" % [message, str(expected), str(actual)])


func assert_not_null(value: Variant, message := "expected a value, got null") -> void:
	assert_true(value != null, message)


func assert_almost_eq(actual: Variant, expected: Variant, epsilon := 0.001, message := "") -> void:
	assertions += 1
	var ok := false
	if actual is float or actual is int:
		ok = absf(float(actual) - float(expected)) <= epsilon
	elif actual is Vector2 or actual is Vector3:
		ok = (actual - expected).length() <= epsilon
	if not ok:
		fail("%s expected ~%s, got %s" % [message, str(expected), str(actual)])
