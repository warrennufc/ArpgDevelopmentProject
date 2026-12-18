extends "res://tests/test_case.gd"

var health: Health


func before_each() -> void:
	health = Health.new()
	health.base_life = 50.0
	health.life_per_stamina = 5.0
	health.stamina = 10
	health.restore_full()


func after_each() -> void:
	health.free()


func test_max_life_comes_from_stamina() -> void:
	assert_eq(Health.compute_max_life(50.0, 10, 5.0), 100.0)
	assert_eq(health.max_life, 100.0)
	assert_eq(health.life, 100.0)


func test_more_stamina_raises_max_life_and_keeps_ratio() -> void:
	health.take_damage(50.0)
	health.stamina = 20
	assert_eq(health.max_life, 150.0)
	assert_almost_eq(health.life, 75.0)


func test_damage_reduces_life_and_death_fires_once() -> void:
	var deaths := [0]
	health.died.connect(func() -> void: deaths[0] += 1)
	health.take_damage(30.0)
	assert_eq(health.life, 70.0)
	health.take_damage(500.0)
	assert_eq(health.life, 0.0)
	assert_false(health.is_alive())
	health.take_damage(10.0)
	assert_eq(deaths[0], 1, "died should only fire once")


func test_regeneration_heals_up_to_max() -> void:
	health.life_regen_per_second = 2.0
	health.take_damage(10.0)
	health.regenerate(3.0)
	assert_almost_eq(health.life, 96.0)
	health.regenerate(100.0)
	assert_eq(health.life, health.max_life)


func test_dead_characters_do_not_regenerate() -> void:
	health.take_damage(1000.0)
	health.regenerate(10.0)
	assert_eq(health.life, 0.0)
	health.restore_full()
	assert_true(health.is_alive())
