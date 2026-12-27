extends "res://tests/test_case.gd"

const REQUIRED_EVENTS := [
	"hero.level_up",
	"hero.low_life",
	"hero.loot_pickup",
	"hero.loot_unique",
	"chaser.aggro",
	"chaser.death",
]
## Barks show as floating text over a fight, so they must stay short.
const MAX_LINE_LENGTH := 40

var library: BarkLibrary
var rng: RandomNumberGenerator


func before_each() -> void:
	library = BarkLibrary.load_from()
	rng = RandomNumberGenerator.new()
	rng.seed = 30


func test_alpha_file_has_every_required_event() -> void:
	for event: String in REQUIRED_EVENTS:
		assert_true(library.has_event(event), "missing event %s" % event)
		assert_true(library.lines(event).size() >= 3, "%s needs at least 3 lines" % event)
		assert_false(library.speaker(event).is_empty(), "%s has no speaker" % event)
		assert_true(library.cooldown_seconds(event) >= 0.0, "%s cooldown < 0" % event)


func test_line_ids_are_unique_and_named_after_their_event() -> void:
	var seen := {}
	for event: String in library.event_names():
		for line: Dictionary in library.lines(event):
			var id := str(line.get("id", ""))
			assert_true(id.begins_with(event + "."), "%s not prefixed with %s" % [id, event])
			assert_false(seen.has(id), "duplicate line id %s" % id)
			seen[id] = true


func test_lines_are_short_and_not_empty() -> void:
	for event: String in library.event_names():
		for line: Dictionary in library.lines(event):
			var text := str(line.get("text", ""))
			assert_false(text.strip_edges().is_empty(), "%s is empty" % line.get("id"))
			assert_true(text.length() <= MAX_LINE_LENGTH, "%s is too long" % line.get("id"))


func test_pick_never_repeats_the_last_line() -> void:
	var last := ""
	for i in 200:
		var id := str(library.pick("chaser.aggro", rng).get("id"))
		assert_true(id != last, "repeated %s" % id)
		last = id


func test_pick_eventually_uses_every_line() -> void:
	var seen := {}
	for i in 200:
		seen[library.pick("hero.low_life", rng).get("id")] = true
	assert_eq(seen.size(), library.lines("hero.low_life").size())


func test_single_line_event_returns_that_line() -> void:
	var lib := BarkLibrary.from_events({"x": {"lines": [{"id": "x.01", "text": "Only."}]}})
	assert_eq(lib.pick("x", rng).get("id"), "x.01")
	assert_eq(lib.pick("x", rng).get("id"), "x.01")


func test_unknown_event_is_safe() -> void:
	assert_eq(library.pick("nobody.speaks", rng), {})
	assert_eq(library.speaker("nobody.speaks"), "")
	assert_eq(library.cooldown_seconds("nobody.speaks"), 0.0)


func test_next_index_skips_last_index() -> void:
	for i in 100:
		assert_true(BarkLibrary.next_index(2, 0, rng) == 1)
		assert_true(BarkLibrary.next_index(2, 1, rng) == 0)
	assert_eq(BarkLibrary.next_index(1, 0, rng), 0)
