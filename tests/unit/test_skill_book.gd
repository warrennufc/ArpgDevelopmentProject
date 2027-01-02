extends "res://tests/test_case.gd"
## Spending skill points (docs/design/skills/README.md) and the lines skills are told in.


func _spend(book: SkillBook, id: StringName, times: int) -> void:
	for i in times:
		assert_true(book.spend(id), "%s, point %d: %s" % [id, i + 1, book.refusal(id)])


func test_a_row_opens_with_points_in_its_own_tree() -> void:
	var book := SkillBook.new("warrior", 40)
	assert_eq(book.refusal(&"reapers_spin"), "Needs 5 more points in this tree")
	assert_false(book.spend(&"reapers_spin"))
	_spend(book, &"shield_rush", 5)
	assert_eq(book.refusal(&"reapers_spin"), "Needs 5 more points in this tree", "another tree")
	_spend(book, &"cleave", 4)
	assert_eq(book.refusal(&"reapers_spin"), "Needs 1 more point in this tree")
	_spend(book, &"cleave", 1)
	assert_eq(book.refusal(&"cleave"), "Full")
	_spend(book, &"reapers_spin", 1)


func test_a_capstone_also_waits_for_its_level() -> void:
	for level: int in [29, 30]:
		var book := SkillBook.new("warrior", level)
		for id: StringName in [&"cleave", &"headlong", &"reapers_spin", &"bloodrush"]:
			_spend(book, id, 5)
		assert_eq(book.refusal(&"red_harvest"), "Needs level 30" if level < 30 else "")


func test_a_level_is_a_point_and_no_more() -> void:
	var book := SkillBook.new("mage", 3)
	_spend(book, &"ember_bolt", 2)
	assert_eq(book.points_left(), 0)
	assert_eq(book.refusal(&"ember_bolt"), "No points left")


func test_the_core_skill_grows_with_the_level_alone() -> void:
	for pair: Array in [[1, 1], [9, 1], [10, 2], [40, 5], [60, 5]]:
		var book := SkillBook.new("ranger", pair[0])
		assert_eq(book.rank(&"blast_shot"), pair[1])
		assert_false(book.spend(&"blast_shot"))


func test_a_new_skill_takes_a_free_place_and_can_be_moved() -> void:
	var book := SkillBook.new("warrior", 20)
	assert_eq(book.bar[0], &"sundering_strike")
	_spend(book, &"cleave", 1)
	assert_eq(book.bar[1], &"cleave")
	assert_true(book.put_on_bar(&"cleave", 0))
	assert_eq(book.bar[0], &"cleave")
	assert_eq(book.bar[1], &"sundering_strike", "they change places")
	_spend(book, &"blood_up", 1)
	assert_false(book.put_on_bar(&"blood_up", 2), "a passive needs no key")
	assert_false(book.put_on_bar(&"headlong", 2), "not learned")


func test_lines_say_the_numbers_of_the_rank() -> void:
	var book := SkillBook.new("warrior", 1)
	assert_true("6%" in book.line(&"shoulder_first", 1))
	assert_true("14%" in book.line(&"shoulder_first", 3))
	assert_true("256%" in book.line(&"sundering_strike", 1))
	assert_true("333%" in book.line(&"sundering_strike", 5))
	for hero: String in HeroSheet.CLASSES:
		var all := SkillBook.new(hero)
		assert_eq(all.skills.size(), 31)
		for id: StringName in all.skills:
			for rank in range(1, int(all.skills[id]["ranks"]) + 1):
				assert_false("{" in all.line(id, rank), "%s at rank %d" % [id, rank])
