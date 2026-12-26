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


func test_stagger_interrupts_windup_without_striking() -> void:
	var strikes := [0]
	brain.strike.connect(func() -> void: strikes[0] += 1)
	brain.step(0.1, 5.0)
	brain.step(0.1, 1.5)
	brain.step(0.4, 1.5)
	brain.stagger()
	assert_eq(brain.state, ChaserBrain.State.FLINCH)
	brain.step(0.3, 1.5)
	assert_eq(strikes[0], 0, "a stagger during the wind-up cancels the strike")
	assert_eq(brain.state, ChaserBrain.State.CHASE)


func test_plain_hits_never_delay_a_windup_but_stop_everything_else() -> void:
	var strikes := [0]
	brain.strike.connect(func() -> void: strikes[0] += 1)
	brain.step(0.1, 5.0)
	brain.flinch()
	assert_eq(brain.state, ChaserBrain.State.FLINCH, "a hit stops a chase")
	brain.step(0.3, 1.5)
	brain.step(0.1, 1.5)
	assert_eq(brain.state, ChaserBrain.State.WINDUP)
	for i in 4:
		brain.step(0.1, 1.5)
		brain.flinch()
		assert_eq(brain.state, ChaserBrain.State.WINDUP)
	assert_almost_eq(brain.windup_share(), 0.8, 0.001)
	assert_eq(strikes[0], 0)
	brain.step(0.11, 1.5)
	assert_eq(strikes[0], 1, "the strike comes on time, whatever hit it")
	assert_eq(brain.windup_share(), 0.0)
	brain.flinch()
	assert_eq(brain.state, ChaserBrain.State.FLINCH, "a hit stops a recovery")


func test_returns_to_idle_if_target_left_during_recovery() -> void:
	brain.step(0.1, 5.0)
	brain.step(0.1, 1.5)
	brain.step(0.6, 1.5)
	assert_eq(brain.step(0.6, 50.0), ChaserBrain.State.IDLE)


func test_dead_brain_ignores_everything() -> void:
	brain.die()
	brain.flinch()
	brain.stagger()
	assert_eq(brain.step(1.0, 1.0), ChaserBrain.State.DEAD)
	assert_false(brain.wants_to_move())
