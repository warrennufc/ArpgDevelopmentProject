extends "res://tests/test_case.gd"
## BreathCycle: the breathing clock behind visible breath (climate effects).

## One render frame at 60 fps: breath runs in _process, not on the physics tick.
const FRAME_DT := 1.0 / 60.0


func _run(cycle: BreathCycle, seconds: float, effort: float) -> void:
	for i in int(seconds / FRAME_DT):
		cycle.step(FRAME_DT, effort)


func test_rests_at_about_fourteen_breaths_a_minute_through_the_nose() -> void:
	var cycle := BreathCycle.new()
	_run(cycle, 10.0, 0.0)
	assert_almost_eq(cycle.rate_bpm(), 14.0, 0.01, "resting rate")
	assert_false(cycle.through_mouth, "a resting hero breathes through the nose")


func test_running_speeds_breathing_up_and_switches_to_the_mouth() -> void:
	var cycle := BreathCycle.new()
	_run(cycle, 8.0, 0.6)
	assert_true(cycle.rate_bpm() > 28.0, "running should push past 28 breaths/min")
	assert_true(cycle.through_mouth, "hard breathing goes through the mouth")


func test_breathing_stays_fast_for_a_while_after_stopping() -> void:
	var cycle := BreathCycle.new()
	_run(cycle, 8.0, 0.6)
	var spent := cycle.exertion
	_run(cycle, 2.0, 0.0)
	assert_true(cycle.exertion > spent * 0.6, "recovery is slower than the climb")
	_run(cycle, 30.0, 0.0)
	assert_true(cycle.exertion < 0.05, "fully recovered after 30 s")
	assert_false(cycle.through_mouth, "back to the nose once recovered")


func test_mouth_switch_has_hysteresis() -> void:
	var cycle := BreathCycle.new()
	cycle.exertion = 0.5
	cycle.step(FRAME_DT, 0.5)
	assert_true(cycle.through_mouth)
	cycle.exertion = 0.4
	cycle.step(FRAME_DT, 0.4)
	assert_true(cycle.through_mouth, "stays on the mouth between the two thresholds")


func test_one_exhale_signal_per_breath() -> void:
	var cycle := BreathCycle.new()
	var count := [0]
	cycle.exhale_started.connect(func(_m: bool, _d: float) -> void: count[0] += 1)
	_run(cycle, 60.0, 0.0)
	assert_true(absi(count[0] - 14) <= 1, "14 breaths in a resting minute, got %d" % count[0])


func test_flow_only_on_the_out_breath_and_chest_full_at_exhale() -> void:
	var cycle := BreathCycle.new()
	cycle.phase = 0.2
	assert_eq(cycle.exhale_flow(), 0.0, "no breath leaves on the in-breath")
	cycle.phase = cycle.exhale_start() + 0.1
	assert_true(cycle.exhale_flow() > 0.0, "breath leaves on the out-breath")
	cycle.phase = cycle.exhale_start()
	assert_almost_eq(cycle.chest_fill(), cycle.depth(), 0.001, "chest full as exhale starts")


func test_bursts_add_exertion_and_cap_at_one() -> void:
	var cycle := BreathCycle.new()
	cycle.add_burst(0.3)
	assert_almost_eq(cycle.exertion, 0.3)
	cycle.add_burst(5.0)
	assert_almost_eq(cycle.exertion, 1.0)
	cycle.add_burst(-1.0)
	assert_almost_eq(cycle.exertion, 1.0, 0.001, "negative bursts are ignored")


func test_one_inhale_signal_between_two_exhales() -> void:
	var cycle := BreathCycle.new()
	var order: Array[String] = []
	cycle.exhale_started.connect(func(_m: bool, _d: float) -> void: order.append("out"))
	cycle.inhale_started.connect(func(_m: bool, _d: float) -> void: order.append("in"))
	_run(cycle, 20.0, 0.5)
	assert_true(order.size() > 10)
	for i in order.size():
		assert_eq(order[i], "out" if i % 2 == 0 else "in", "breath %d" % i)


func test_a_held_breath_stands_still_and_rest_starts_afresh() -> void:
	var cycle := BreathCycle.new()
	_run(cycle, 6.0, 0.9)
	cycle.phase = cycle.exhale_start() + 0.1
	var before := cycle.exertion
	cycle.held = true
	_run(cycle, 3.0, 0.0)
	assert_eq(cycle.exertion, before)
	assert_eq(cycle.exhale_flow(), 0.0, "no air flows")
	cycle.rest()
	assert_false(cycle.held)
	assert_false(cycle.through_mouth)
	assert_eq(cycle.exertion, 0.0)
	assert_eq(cycle.phase, 0.0)
