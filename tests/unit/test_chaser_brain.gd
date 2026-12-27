extends "res://tests/test_case.gd"

var brain: ChaserBrain


func before_each() -> void:
	brain = ChaserBrain.new()
	brain.aggro_range = 10.0
	brain.attack_range = 2.0
	brain.windup_time = 0.5
	brain.recover_time = 0.5
	brain.flinch_time = 0.2


func test_idle_until_target_in_aggro_range() -> void:
	assert_eq(brain.step(0.1, INF), ChaserBrain.State.IDLE)
	assert_eq(brain.step(0.1, 10.5), ChaserBrain.State.IDLE)
	assert_eq(brain.step(0.1, 9.0), ChaserBrain.State.CHASE)
	assert_true(brain.wants_to_move())


func test_winds_up_in_reach_then_strikes_once_and_recovers() -> void:
	var strikes := [0]
	brain.strike.connect(func() -> void: strikes[0] += 1)
	brain.step(0.1, 5.0)
	assert_eq(brain.step(0.1, 1.5), ChaserBrain.State.WINDUP)
	assert_false(brain.wants_to_move(), "it must stand still while telegraphing")
	brain.step(0.3, 1.5)
	assert_eq(strikes[0], 0, "no strike before the wind-up ends")
	assert_eq(brain.step(0.3, 1.5), ChaserBrain.State.RECOVER)
	assert_eq(strikes[0], 1)
	brain.step(0.3, 1.5)
	assert_eq(strikes[0], 1, "one strike per swing")
	assert_eq(brain.step(0.3, 5.0), ChaserBrain.State.CHASE)


func test_flinch_interrupts_windup_without_striking() -> void:
	var strikes := [0]
	brain.strike.connect(func() -> void: strikes[0] += 1)
	brain.step(0.1, 5.0)
	brain.step(0.1, 1.5)
	brain.step(0.4, 1.5)
	brain.flinch()
	assert_eq(brain.state, ChaserBrain.State.FLINCH)
	brain.step(0.3, 1.5)
	assert_eq(strikes[0], 0, "a hit during the wind-up cancels the strike")
	assert_eq(brain.state, ChaserBrain.State.CHASE)


func test_returns_to_idle_if_target_left_during_recovery() -> void:
	brain.step(0.1, 5.0)
	brain.step(0.1, 1.5)
	brain.step(0.6, 1.5)
	assert_eq(brain.step(0.6, 50.0), ChaserBrain.State.IDLE)


func test_dead_brain_ignores_everything() -> void:
	brain.die()
	brain.flinch()
	assert_eq(brain.step(1.0, 1.0), ChaserBrain.State.DEAD)
	assert_false(brain.wants_to_move())
