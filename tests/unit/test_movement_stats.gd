extends "res://tests/test_case.gd"


func test_bonuses_add_and_remove_by_source() -> void:
	var stats := MovementStats.new()
	stats.set_bonus(&"boots", 0.2)
	stats.set_bonus(&"boots", 0.25)
	stats.set_bonus(&"chill", -0.3)
	assert_almost_eq(stats.total_bonus(), -0.05)
	stats.remove_bonus(&"chill")
	assert_almost_eq(stats.total_bonus(), 0.25)


func test_effective_speed_clamps_the_sum_before_multiplying() -> void:
	assert_almost_eq(MovementStats.effective_speed(6.0, 2.0, -0.7, 0.5), 9.0)
	assert_almost_eq(MovementStats.effective_speed(6.0, -2.0, -0.7, 0.5), 1.8)
	assert_almost_eq(MovementStats.effective_speed(6.0, 0.0, -0.7, 0.5), 6.0)
