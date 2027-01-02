extends RefCounted
## Shares the test files out over several Godot processes (tools/ci/run_unit_tests.sh).
## Each process takes the next file nobody has claimed, so a slow file holds up only the
## process that runs it, and no list of times has to be kept up to date.

## Tests that walk whole levels, play in real time or work out thousands of fights. They go first: a slow file started
## last would leave the other processes with nothing to do.
const SLOW_PREFIXES: Array[String] = [
	"test_zone_",
	"test_act",
	"test_player_",
	"test_dodge_",
	"test_attack_",
	"test_hero_",
	"test_fundamentals",
	"test_locomotion_",
]
## A test file with this line runs in a Godot started with --fixed-fps, whose clock does not
## wait for the real one: a fight of 10 s is over as soon as the machine has worked it out.
## Not for tests of sound that is heard or of level maps: the sound and map threads need
## real time to answer.
const FREE_CLOCK_LINE := "const FREE_CLOCK := true"


static func in_order(paths: PackedStringArray) -> PackedStringArray:
	## The slow ones first, the longest first among each kind.
	var sizes := {}
	for path in paths:
		sizes[path] = FileAccess.get_file_as_bytes(path).size()
	var out := Array(paths)
	out.sort_custom(
		func(a: String, b: String) -> bool:
			if _is_slow(a) != _is_slow(b):
				return _is_slow(a)
			return sizes[a] > sizes[b] if sizes[a] != sizes[b] else a < b
	)
	return PackedStringArray(out)


static func on_clock(paths: PackedStringArray, clock: String) -> PackedStringArray:
	## The files for the "free" clock, for the "real" one, or all of them for "".
	if clock == "":
		return paths
	var out: PackedStringArray = []
	for path in paths:
		var lines := FileAccess.get_file_as_string(path).split("\n")
		if lines.has(FREE_CLOCK_LINE) == (clock == "free"):
			out.append(path)
	return out


static func claim(claims_dir: String, path: String) -> bool:
	## True for the one process that asks first. Making a folder can't succeed twice.
	return DirAccess.make_dir_absolute(claims_dir.path_join(path.get_file())) == OK


static func _is_slow(path: String) -> bool:
	return SLOW_PREFIXES.any(
		func(prefix: String) -> bool: return path.get_file().begins_with(prefix)
	)
