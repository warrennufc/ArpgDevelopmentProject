extends "res://tests/test_case.gd"

var needs: SurvivalNeeds


func before_each() -> void:
	needs = SurvivalNeeds.new()
	needs.hunger_drain_per_minute = 2.0
	needs.thirst_drain_per_minute = 3.0


func after_each() -> void:
	needs.free()


func test_needs_drain_per_minute() -> void:
	needs.tick(60.0)
	assert_almost_eq(needs.hunger, 98.0)
	assert_almost_eq(needs.thirst, 97.0)


func test_activity_multiplier_speeds_drain() -> void:
	needs.activity_multiplier = 2.0
	needs.tick(60.0)
	assert_almost_eq(needs.hunger, 96.0)


func test_needs_clamp_and_signal_depletion() -> void:
	var depleted: Array[StringName] = []
	needs.need_depleted.connect(func(need: StringName) -> void: depleted.append(need))
	needs.tick(60.0 * 60.0)
	assert_eq(needs.hunger, 0.0)
	assert_eq(needs.thirst, 0.0)
	assert_eq(depleted.size(), 2)
	needs.tick(60.0)
	assert_eq(depleted.size(), 2, "depletion should only fire once")


func test_eat_and_drink_restore_up_to_max() -> void:
	needs.tick(60.0 * 10.0)
	needs.eat(5.0)
	assert_almost_eq(needs.hunger, 85.0)
	needs.drink(1000.0)
	assert_eq(needs.thirst, needs.max_value)
