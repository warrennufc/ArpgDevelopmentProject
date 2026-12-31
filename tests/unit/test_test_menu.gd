extends "res://tests/test_case.gd"
## The test menu of prototype builds: every zone can be walked and measured.


func test_every_zone_in_the_game_is_on_the_menu() -> void:
	var found: Array[String] = []
	for act in DirAccess.get_directories_at("res://scenes/zones"):
		for file in DirAccess.get_files_at("res://scenes/zones/" + act):
			if file.ends_with(".tscn"):
				found.append("%s/%s" % [act, file.get_basename()])
	var listed := TestMenu.ZONES.duplicate()
	found.sort()
	listed.sort()
	assert_eq(listed, found, "the menu lists every zone, and only those")


func test_every_zone_has_spots_to_measure() -> void:
	for zone in TestMenu.ZONES:
		assert_true(TestMenu.zone_spots(zone).size() > 3, "%s has spots" % zone)


func test_zone_title_reads_plainly() -> void:
	assert_eq(TestMenu.zone_title("act1/drowned_strand"), "Act 1: Drowned Strand", "title")


func test_frame_times() -> void:
	var times := FrameTimes.new()
	assert_eq(times.average_fps(), 0.0, "no frames yet")
	for i in 198:
		times.add(10.0)
	times.add(50.0)
	times.add(50.0)
	assert_true(absf(times.average_fps() - 96.15) < 0.01, "average over the time taken")
	assert_true(absf(times.low_fps() - 20.0) < 0.001, "the slowest hundredth: two frames of 50 ms")
	assert_eq(times.worst_ms(), 50.0, "worst frame")
	assert_eq(times.hitches(), 2, "both slow frames count as hitches")
	times.keep_last(1)
	assert_eq(times.count(), 1, "only the newest frame stays")


## Measures without loading zones or touching the disk.
class QuickMenu:
	extends TestMenu
	var opened := 0
	var reports := 0
	var last := ""

	func open_zone(_zone: String) -> void:
		opened += 1
		await get_tree().process_frame

	func _measure_spot(_zone: String, spot: Array) -> String:
		await get_tree().process_frame
		return spot[0]

	func _write(lines: PackedStringArray) -> String:
		reports += 1
		last = "\n".join(lines)
		return "a test"


func test_measuring_again_right_after_a_stop_never_starts_a_second_run() -> void:
	var menu := QuickMenu.new()
	tree.root.add_child(menu)
	var one: Array[String] = ["act1/ballywrack"]
	menu.measure(one)
	menu._stop = true
	menu.measure(one)
	for i in 60:
		await tree.process_frame
	assert_eq(menu.opened, 1, "only the first run opened a zone")
	assert_eq(menu.reports, 1, "and only it wrote a report")
	assert_true(menu.last.contains("STOPPED EARLY"), "the report says it was stopped")
	menu.measure(one)
	for i in 60:
		await tree.process_frame
	assert_eq(menu.opened, 2, "once it has wound down, a new run starts")
	assert_false(menu.last.contains("STOPPED EARLY"), "and goes to its end")
	assert_true(menu.last.contains(TestMenu.CAVEAT), "the report says what it is not")
	menu.free()


func test_the_report_stays_in_the_user_folder() -> void:
	assert_true(TestMenu.REPORT.begins_with("user://"), "security.md: only under user://")
