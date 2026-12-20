extends "res://tests/test_case.gd"
## Checks the headless combat harness used to measure time to kill.

const CombatSim := preload("res://tests/support/combat_sim.gd")

var health: Health
var sim: CombatSim


func before_each() -> void:
	health = Health.new()
	health.base_life = 50.0
	health.life_per_stamina = 5.0
	health.stamina = 10
	health.life_regen_per_second = 0.0
	health.restore_full()
	sim = CombatSim.new()


func after_each() -> void:
	health.free()


func test_time_to_kill_without_regen_matches_closed_form() -> void:
	var result := sim.run(health, 25.0, 1.0)
	assert_true(result.killed, "100 life should die to 25-damage hits")
	assert_eq(result.hits, 4)
	assert_almost_eq(result.seconds, CombatSim.expected_time_to_kill(100.0, 25.0, 1.0), 0.02)
	assert_almost_eq(result.seconds, 3.0, 0.02)


func test_overkill_counts_in_damage_dealt_not_life_lost() -> void:
	var result := sim.run(health, 30.0, 0.5)
	assert_eq(result.hits, 4)
	assert_almost_eq(result.damage_dealt, 120.0)
	assert_almost_eq(result.life_lost, 100.0)


func test_regeneration_adds_hits_needed() -> void:
	health.life_regen_per_second = 8.0
	var result := sim.run(health, 25.0, 1.0)
	assert_true(result.killed)
	# Net loss is 17 per hit (25 damage, 8 regen per second): life before
	# hit five is 32 and before hit six is 15, so hit six kills.
	assert_eq(result.hits, 6, "regen should push the kill two hits later")
	assert_true(result.damage_dealt > result.life_lost)


func test_target_that_out_regenerates_damage_never_dies() -> void:
	health.life_regen_per_second = 30.0
	sim.max_seconds = 20.0
	var result := sim.run(health, 20.0, 1.0)
	assert_false(result.killed)
	assert_almost_eq(result.seconds, 20.0)
	assert_true(health.is_alive())


func test_already_dead_target_takes_no_damage() -> void:
	health.take_damage(1000.0)
	sim.max_seconds = 2.0
	var result := sim.run(health, 10.0, 1.0)
	assert_false(result.killed, "a corpse cannot be killed again")
	assert_almost_eq(result.life_lost, 0.0)
