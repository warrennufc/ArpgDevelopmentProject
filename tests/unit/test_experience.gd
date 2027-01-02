extends "res://tests/test_case.gd"
## What a kill teaches him, and his bag (spec 0010, rules 11, 12 and 14 to 16; doc 03).

const Maths := preload("res://scripts/combat/combat_math.gd")


func _sheet(level: int) -> HeroSheet:
	return HeroSheet.new("warrior", level)


func _rises(sheet: HeroSheet) -> Array[int]:
	var seen: Array[int] = []
	sheet.levelled.connect(func(levels: int) -> void: seen.append(levels))
	return seen


func _item() -> GearItem:
	var rng := RandomNumberGenerator.new()
	return GearItem.roll(rng, &"rope_belt", GearItem.Rarity.COMMON, 1, "warrior")


func test_the_worked_example() -> void:
	var sheet := _sheet(30)
	assert_almost_eq(sheet.gain_kill(23, "rare", "chaser"), 56.9, 0.1)
	assert_almost_eq(sheet.xp, 56.9, 0.1)
	assert_eq(sheet.level, 30)
	assert_almost_eq(sheet.xp_share, sheet.xp / Maths.xp_to_next(HeroTotals.rules(), 30), 0.0001)


func test_rank_and_role_pay_by_the_table() -> void:
	assert_almost_eq(_sheet(1).gain_kill(1, "normal", "swarmer"), 4.0)
	assert_almost_eq(_sheet(1).gain_kill(1, "magic", "bruiser"), 50.0)
	assert_almost_eq(_sheet(1).gain_kill(1, "elite", "ambusher"), 60.0, 0.001, "rare, chaser")
	assert_almost_eq(_sheet(1).gain_kill(1, "boss", "boss"), 250.0)


func test_what_has_no_rank_teaches_nothing() -> void:
	var sheet := _sheet(5)
	for rank: String in ["", "summoned", "dummy"]:
		assert_eq(sheet.gain_kill(5, rank, "chaser"), 0.0)
	assert_eq(sheet.xp, 0.0)


func test_the_last_kill_of_the_count_gives_the_level() -> void:
	for level: int in [1, 2, 7]:
		var sheet := _sheet(level)
		var rises := _rises(sheet)
		var kills := roundi(Maths.kills_to_next(HeroTotals.rules(), level))
		for i in kills - 1:
			sheet.gain_kill(level, "normal", "chaser")
		assert_eq(sheet.level, level, "one kill short")
		sheet.gain_kill(level, "normal", "chaser")
		assert_eq(sheet.level, level + 1)
		assert_almost_eq(sheet.xp_share, 0.0, 0.0001)
		assert_eq(rises, [1] as Array[int])


func test_several_levels_at_once_say_so_once_and_the_rest_carries_over() -> void:
	var sheet := _sheet(1)
	var rises := _rises(sheet)
	var points := sheet.skills.points_left()
	var paid := sheet.gain_kill(60, "boss", "boss")
	assert_eq(rises.size(), 1, "one flare")
	assert_true(rises[0] > 1, "several levels")
	assert_eq(sheet.level, 1 + rises[0])
	assert_eq(sheet.skills.level, sheet.level)
	assert_eq(sheet.skills.points_left() - points, rises[0], "a skill point a level")
	var used := 0.0
	for level in range(1, sheet.level):
		used += Maths.xp_to_next(HeroTotals.rules(), level)
	assert_almost_eq(used + sheet.xp, paid, 0.01, "nothing is lost")
	assert_true(sheet.xp_share >= 0.0 and sheet.xp_share < 1.0)


func test_it_stops_at_a_hundred() -> void:
	var sheet := _sheet(99)
	sheet.xp = sheet.xp_to_next() - 1.0
	var rises := _rises(sheet)
	assert_true(sheet.gain_kill(100, "boss", "boss") > 0.0)
	assert_eq(sheet.level, 100)
	assert_eq(rises, [1] as Array[int])
	assert_eq(sheet.gain_kill(100, "boss", "boss"), 0.0)
	assert_eq(sheet.xp, 0.0)
	assert_eq(sheet.xp_share, 0.0)
	assert_eq(sheet.level, 100)


func test_the_windows_hear_of_it() -> void:
	var sheet := _sheet(3)
	var heard := [0]
	sheet.changed.connect(func() -> void: heard[0] += 1)
	sheet.gain_kill(3, "normal", "chaser")
	assert_eq(heard[0], 1)


## A level at half life adds to life what it adds to the maximum, and wakes nobody.
func test_a_level_lifts_life_by_what_the_maximum_rose() -> void:
	var before := _sheet(20).totals().life()
	var after := _sheet(21).totals().life()
	assert_true(after > before)
	var now := HeroSheet.life_after_level(before / 2.0, before, after)
	assert_almost_eq(now - before / 2.0, after - before, 0.0001)
	assert_eq(HeroSheet.life_after_level(0.0, before, after), 0.0, "the dead stay dead")


func test_a_swap_keeps_the_share() -> void:
	assert_almost_eq(HeroSheet.keep_share(60.0, 100.0, 150.0), 90.0)
	assert_almost_eq(HeroSheet.keep_share(90.0, 150.0, 100.0), 60.0, 0.001, "and back")
	assert_eq(HeroSheet.keep_share(0.0, 0.0, 40.0), 0.0, "a new barrier starts empty")


func test_the_bag_fills_from_the_front_and_then_refuses() -> void:
	var sheet := _sheet(10)
	var heard := [0]
	sheet.changed.connect(func() -> void: heard[0] += 1)
	assert_eq(sheet.bag.size(), 40)
	sheet.bag[0] = _item()
	var second := _item()
	assert_true(sheet.add_to_bag(second))
	assert_eq(sheet.bag[1], second)
	assert_eq(heard[0], 1)
	for i in 38:
		assert_true(sheet.add_to_bag(_item()))
	assert_false(sheet.add_to_bag(_item()), "the 41st stays on the ground")
	assert_eq(sheet.bag.size(), 40)
	assert_eq(heard[0], 39, "a refusal changes nothing")
	assert_eq(sheet.drop_from_bag(1), second)
	assert_eq(sheet.bag[1], null)
	assert_eq(heard[0], 40)
	assert_eq(sheet.drop_from_bag(1), null, "nothing there")
	assert_eq(heard[0], 40)
