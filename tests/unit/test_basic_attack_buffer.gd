extends "res://tests/unit/basic_attack_case.gd"
## Spec 0003 section 2: the input buffer window and last-press-wins with
## movement, on top of the spec 0002 phase machine.


## Presses again before step `tick` of an axe attack (60 Hz) and reports
## whether a second attack starts. The axe's first legal tick is 51
## (elapsed reaches 0.85 s). A press read before step k is read at elapsed
## (k - 1) ticks, so it is (52 - k) ticks early, as in spec 0003's example.
func _second_press_fires(tick: int) -> bool:
	before_each()
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, tick - 1)
	attack.press(Vector3.LEFT)
	_run(attack, 120)
	return _frame_of("start", 1) != -1


func test_buffered_press_expires_after_the_buffer_window() -> void:
	# Spec 0003 section 2 (Design + QA on PR 44): 0.3 s window, from data.
	assert_true(_second_press_fires(35), "17 ticks (0.283 s) early fires")
	assert_eq(_frame_of("start", 1), 51, "on the first legal tick: %s" % [events])
	assert_true(_second_press_fires(34), "18 ticks (0.300 s) early fires")
	assert_false(_second_press_fires(33), "19 ticks (0.317 s) early is dropped")
	# Design's worked example: a press at 0.10 s, in windup, is 0.75 s early.
	assert_false(_second_press_fires(7), "a press in windup is dropped: %s" % [events])


func test_buffer_window_comes_from_data() -> void:
	var data := _load(&"warrior_axe_basic").duplicate() as AttackData
	data.input_buffer_time = 0.8
	var attack := BasicAttack.new(data)
	attack.press(Vector3.FORWARD)
	_run(attack, 6)
	attack.press(Vector3.LEFT)  # 0.75 s early, inside a 0.8 s window
	_run(attack, 45)
	assert_true(attack.is_busy(), "second attack running")
	assert_almost_eq(attack.elapsed, 0.0, 0.0001, "it started on tick 51")


func test_press_buffered_in_a_dodge_expires_counted_to_the_dodge_end() -> void:
	# A 0.5 s dodge (30 ticks): its attack can start on step 31.
	var attack := _attack(&"ranger_bow_basic")
	attack.request_dodge(0.5)
	_run(attack, 2)
	attack.press(Vector3.LEFT)  # read before step 3: 29 ticks (0.48 s) early
	_run(attack, 40)
	assert_eq(_frame_of("start"), -1, "early press dropped: %s" % [events])
	before_each()
	attack = _attack(&"ranger_bow_basic")
	attack.request_dodge(0.5)
	_run(attack, 20)
	attack.press(Vector3.LEFT)  # before step 21: 11 ticks (0.18 s) early
	_run(attack, 40)
	assert_eq(_frame_of("start"), 31, "late press fires as the dodge ends: %s" % [events])


func test_new_move_input_clears_a_buffered_press() -> void:
	# Spec 0003, one slot and last press wins (Design ruling on PR 44).
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 40)
	attack.press(Vector3.LEFT)
	_run(attack, 2)
	assert_true(attack.request_move(true), "a new move cancels recovery")
	assert_false(attack.has_buffered_press(), "and the older attack press")
	_run(attack, 60)
	assert_eq(_frame_of("start", 1), -1, "no attack overrides the move: %s" % [events])


func test_held_move_keeps_a_buffered_press() -> void:
	# Attack while strafing: a key already held is not a new intent.
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 40)
	attack.press(Vector3.LEFT)
	_run(attack, 2)
	assert_true(attack.request_move(false), "he walks until the attack may start (#230)")
	_run(attack, 8)
	assert_false(attack.request_move(false), "no step of walking on the tick it roots him")
	_run(attack, 1)
	assert_eq(_frame_of("start", 1), 51, "fires on the first legal tick: %s" % [events])


func test_new_move_on_the_press_tick_keeps_the_press() -> void:
	# The order of reads within one tick must not decide it: the press stays.
	# Tick 51 is the axe's first legal one, so the attack starts on it.
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 50)
	attack.press(Vector3.LEFT)
	assert_false(attack.request_move(true), "press then move: attack beats move (QA, #35)")
	assert_true(attack.has_buffered_press(), "press then move: still buffered")
	assert_false(attack.may_move(), "press then move: no walking this tick")
	_run(attack, 1)
	assert_eq(_frame_of("start", 1), frame, "press then move: the press starts: %s" % [events])
	before_each()
	attack = _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 50)
	assert_true(attack.request_move(true), "move then press: advisory true before the press")
	attack.press(Vector3.LEFT)
	assert_false(attack.may_move(), "move then press: no walking this tick")
	_run(attack, 1)
	assert_eq(_frame_of("start", 1), frame, "move then press: the press starts: %s" % [events])


func test_buffer_window_at_120_hz_matches_spec_examples() -> void:
	# At 120 Hz the axe recovery ends on tick 102. Spec 0003: a press at
	# elapsed 0.60 s is 0.25 s early and fires at 0.85 s; QA: 0.29 s early
	# fires, 0.31 s does not (nearest ticks: 35 and 37 early; 36 is exactly 0.3 s and fires).
	var cases := {72: true, 67: true, 66: true, 65: false}
	for presses_after: int in cases:
		before_each()
		var attack := _attack(&"warrior_axe_basic")
		attack.press(Vector3.FORWARD)
		_run(attack, presses_after, false, 1.0 / 120.0)
		attack.press(Vector3.LEFT)
		_run(attack, 240, false, 1.0 / 120.0)
		var early := (102 - presses_after) / 120.0
		var label := "%.3f s early: %s" % [early, events]
		assert_eq(_frame_of("start", 1) != -1, cases[presses_after], label)
		if cases[presses_after]:
			assert_eq(_frame_of("start", 1), 102, "on the first legal tick, " + label)


func test_new_move_beats_an_earlier_press_whatever_the_call_order() -> void:
	# Reviewer: press, new move and dodge on one tick, with a press buffered
	# on an earlier tick. The move is newer than that press, so every order
	# ends with nothing buffered once the dodge drops this tick's press.
	var orders := [
		["press", "move", "dodge"], ["move", "press", "dodge"], ["move", "dodge", "press"]
	]
	orders.append_array([["dodge", "press", "move"], ["press", "dodge", "move"]])
	for order: Array in orders:
		before_each()
		var attack := _attack(&"warrior_axe_basic")
		attack.press(Vector3.FORWARD)
		_run(attack, 40)
		attack.press(Vector3.BACK)
		_run(attack, 1)
		for call: String in order:
			match call:
				"press":
					attack.press(Vector3.LEFT)
				"move":
					attack.request_move(true)
				"dodge":
					attack.request_dodge(0.1)
		assert_false(attack.has_buffered_press(), "%s" % [order])
		_run(attack, 30)
		assert_eq(_frame_of("start", 1), -1, "%s: %s" % [order, events])


func test_idle_press_and_move_on_one_tick_never_walks() -> void:
	# Spec 0003: attack beats move on the same tick. From idle, in either call
	# order, the hero must not take one step and then root into the windup.
	for press_first: bool in [true, false]:
		before_each()
		var attack := _attack(&"warrior_axe_basic")
		if press_first:
			attack.press(Vector3.FORWARD)
			assert_false(attack.request_move(true), "press then move: rooted")
		else:
			assert_true(attack.request_move(true), "move then press: advisory true")
			attack.press(Vector3.FORWARD)
		assert_false(attack.may_move(), "order %s: no walking on the start tick" % press_first)
		_run(attack, 1)
		assert_eq(_frame_of("start"), 1, "order %s: starts this tick: %s" % [press_first, events])


func test_may_move_is_true_when_nothing_starts() -> void:
	# A move with nothing queued, a stale buffer, or a press lost to a dodge walks.
	var attack := _attack(&"warrior_axe_basic")
	assert_true(attack.request_move(true), "idle with nothing queued")
	attack.press(Vector3.FORWARD)
	attack.request_dodge(0.1)
	assert_true(attack.may_move(), "a same-tick dodge drops the press")
	before_each()
	attack = _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 1)
	attack.press(Vector3.LEFT)
	_run(attack, 30)
	assert_false(attack.has_buffered_press(), "a press 0.5 s early has expired")
	assert_true(attack.may_move(), "recovery with a stale press: the move walks")
	_run(attack, 19)
	attack.press(Vector3.BACK)
	assert_false(attack.may_move(), "a move would cancel recovery and the fresh press wins")
	assert_true(attack.may_move(0.31), "a step longer than the window lets the press expire")
	assert_false(attack.request_move(true), "a new move on the press tick keeps the press")
	_run(attack, 1)
	assert_eq(_frame_of("start", 1), frame, "and it starts on that step: %s" % [events])
