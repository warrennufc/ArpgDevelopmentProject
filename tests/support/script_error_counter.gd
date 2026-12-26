extends Logger
## Counts GDScript runtime errors while the test runner is active, so a test
## that stops halfway on a script error is reported as FAIL instead of PASS.
## The built-in assert() counts as a script error. Engine errors and
## push_error() do not: they are ERROR_TYPE_ERROR, which some tests trigger on
## purpose. run_tests.sh only catches a few of those by log scan (load
## failures), so other engine errors still do not fail a test.

var _mutex := Mutex.new()
var _count := 0
var _last_message := ""


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtrace: Array[ScriptBacktrace]
) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	var text := rationale if not rationale.is_empty() else code
	_mutex.lock()
	_count += 1
	_last_message = "%s (%s:%d in %s)" % [text, file, line, function]
	_mutex.unlock()


func count() -> int:
	_mutex.lock()
	var value := _count
	_mutex.unlock()
	return value


func last_message() -> String:
	_mutex.lock()
	var value := _last_message
	_mutex.unlock()
	return value
