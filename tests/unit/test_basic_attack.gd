extends "res://tests/unit/basic_attack_case.gd"
## Spec 0002: basic attack phases, buffering and cancels.


func test_data_matches_spec_table() -> void:
	for id: StringName in ATTACKS:
		var data := _load(id)
		assert_not_null(data, "missing %s" % id)
		assert_eq(data.id, id)
		assert_almost_eq(data.windup, ATTACKS[id][0], 0.0001, "%s windup" % id)
		assert_almost_eq(data.recovery, ATTACKS[id][1], 0.0001, "%s recovery" % id)
		assert_almost_eq(data.damage, ATTACKS[id][2], 0.0001, "%s damage" % id)
	assert_almost_eq(_load(&"warrior_axe_basic").single_target_dps(), 21.18, 0.01)
	assert_almost_eq(_load(&"ranger_bow_basic").single_target_dps(), 20.0, 0.01)
	assert_almost_eq(_load(&"mage_staff_basic").single_target_dps(), 17.14, 0.01)
	# M 2026-12-20: the two-handed axe reaches 2.5 m (spec 0004 section 5a).
	assert_almost_eq(_load(&"warrior_axe_basic").attack_range, 2.5, 0.0001)
	for id: StringName in ATTACKS:
		assert_almost_eq(_load(id).input_buffer_time, 0.3, 0.0001, "%s buffer window" % id)


func test_phases_land_on_time_for_each_class() -> void:
	# Spec 0003 moves physics to 120 Hz, so pin both rates. A phase ends on
	# the first tick whose elapsed time reaches it (the start tick counts):
	# the staff's 0.32 s windup is 38.4 ticks at 120 Hz, so contact is tick
	# 39; the axe's 0.25 s is exactly 30 ticks, the EPSILON edge case.
	for hz: int in [60, 120]:
		var delta := 1.0 / hz
		for id: StringName in ATTACKS:
			before_each()
			var attack := _attack(id)
			attack.press(Vector3.FORWARD)
			_run(attack, hz * 2, false, delta)
			var windup: float = ATTACKS[id][0]
			var total: float = windup + ATTACKS[id][1]
			var label := "%s at %d Hz: %s" % [id, hz, events]
			# press() is read before step() on the same physics tick, so frame
			# 1 (the first step) is the input tick.
			assert_eq(_frame_of("start"), 1, "starts on the input tick, " + label)
			assert_eq(_frame_of("contact"), ceili(windup * hz - 0.001), "contact, " + label)
			assert_eq(_frame_of("end"), ceili(total * hz - 0.001), "end, " + label)
			assert_eq(events.size(), 3, "fires once, " + label)
	assert_eq(ceili(0.32 * 120 - 0.001), 39)
	assert_eq(ceili(0.25 * 120 - 0.001), 30)


func test_holding_repeats_with_no_idle_frames() -> void:
	var attack := _attack(&"ranger_bow_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 80, true)
	assert_eq(_frame_of("start", 1), _frame_of("end", 0), "next windup starts as recovery ends")
	assert_true(attack.is_busy())


func test_held_chain_lands_second_contact_on_time() -> void:
	# Spec 0002 chain rule: the chained attack starts on the first attack's
	# end tick and counts from the tick after it, so its contact lands
	# ceil(windup * hz) ticks after that end tick. Expected ticks come from
	# the AttackData files, so a one-tick slip in the cadence fails here.
	var spec_second_contact := {
		&"warrior_axe_basic": {60: 66, 120: 132},
		&"ranger_bow_basic": {60: 60, 120: 120},
		&"mage_staff_basic": {60: 62, 120: 123},
	}
	for hz: int in [60, 120]:
		var delta := 1.0 / hz
		for id: StringName in ATTACKS:
			before_each()
			var data := _load(id)
			var attack := _attack(id)
			attack.press(Vector3.FORWARD)
			_run(attack, hz * 3, true, delta)
			var end_tick := ceili(data.total_time() * hz - 0.001)
			var expected := end_tick + ceili(data.windup * hz - 0.001)
			var label := "%s at %d Hz: %s" % [id, hz, events]
			assert_eq(_frame_of("end", 0), end_tick, "first end, " + label)
			assert_eq(_frame_of("start", 1), end_tick, "chained start, " + label)
			assert_eq(_frame_of("contact", 1), expected, "second contact, " + label)
			assert_eq(expected, spec_second_contact[id][hz], "data vs spec 0002, " + label)


func test_press_during_recovery_fires_once_on_first_legal_frame() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 40)  # 0.67 s: in recovery, 0.18 s before the first legal tick
	assert_eq(attack.phase, BasicAttack.Phase.RECOVERY)
	attack.press(Vector3.LEFT)
	attack.press(Vector3.RIGHT)
	_run(attack, 120)
	assert_eq(_frame_of("start", 1), _frame_of("end", 0))
	assert_eq(_frame_of("start", 2), -1, "buffered press fired twice: %s" % [events])


func test_later_press_replaces_buffered_aim() -> void:
	var attack := _attack(&"mage_staff_basic")
	var aims: Array[Vector3] = []
	attack.started.connect(func(aim: Vector3) -> void: aims.append(aim))
	attack.press(Vector3.FORWARD)
	_run(attack, 30)  # 0.5 s of 0.70: inside the 0.3 s buffer window
	attack.press(Vector3.LEFT)
	_run(attack, 1)
	attack.press(Vector3.RIGHT)
	_run(attack, 60)
	assert_eq(aims, [Vector3.FORWARD, Vector3.RIGHT] as Array[Vector3])


func test_movement_cancels_recovery_but_not_windup() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 5)
	assert_false(attack.request_move(), "rooted in windup")
	assert_eq(attack.phase, BasicAttack.Phase.WINDUP)
	_run(attack, 25)
	assert_eq(attack.phase, BasicAttack.Phase.RECOVERY)
	assert_true(attack.request_move(), "movement cancels recovery")
	assert_eq(attack.phase, BasicAttack.Phase.IDLE)


func test_dodge_cancels_windup_without_contact() -> void:
	var attack := _attack(&"warrior_axe_basic")
	var damage := [0]
	attack.contact.connect(func(_aim: Vector3) -> void: damage[0] += 1)
	attack.press(Vector3.FORWARD)
	_run(attack, 2)
	assert_eq(attack.phase, BasicAttack.Phase.WINDUP)
	assert_true(attack.request_dodge(), "dodge cancels windup at once")
	_run(attack, 1)
	assert_eq(attack.phase, BasicAttack.Phase.IDLE, "idle on the next step")
	_run(attack, 60)
	assert_eq(_frame_of("contact"), -1, "a cancelled windup never reaches contact")
	assert_eq(damage[0], 0, "no damage from a cancelled attack")
	assert_false(attack.is_busy())


func test_dodge_cancels_recovery() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 30)
	assert_eq(attack.phase, BasicAttack.Phase.RECOVERY)
	assert_true(attack.request_dodge(), "dodge cancels recovery")
	assert_false(attack.is_busy())


func test_dodge_wins_over_attack_on_same_tick() -> void:
	var attack := _attack(&"ranger_bow_basic")
	attack.press(Vector3.FORWARD)
	assert_true(attack.request_dodge(), "dodge fires")
	assert_false(attack.is_busy(), "the same-tick attack does not start")
	assert_false(attack.has_buffered_press(), "the same-tick attack is not buffered")
	_run(attack, 60)
	assert_eq(_frame_of("start"), -1, "no one-frame aim pop or windup pose before the dodge")
	assert_eq(_frame_of("contact"), -1)


func test_same_tick_rule_also_holds_mid_attack() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 30)
	attack.press(Vector3.BACK)
	attack.request_dodge()
	assert_false(attack.has_buffered_press(), "same-tick press dropped in recovery")
	_run(attack, 1)
	assert_false(attack.is_busy())


func test_buffered_press_survives_a_cancel() -> void:
	var attack := _attack(&"ranger_bow_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 25)
	attack.press(Vector3.BACK)
	assert_true(attack.request_move(), "the move cancels recovery and frees his feet")
	assert_eq(attack.phase, BasicAttack.Phase.IDLE, "recovery is cancelled")
	# Spec 0002 (#230): the press waits until the bow's 0.65 s (39 ticks) are up.
	_run(attack, 13)
	assert_eq(attack.phase, BasicAttack.Phase.IDLE, "not a tick sooner for having moved")
	assert_true(attack.has_buffered_press(), "but it is kept")
	assert_false(attack.request_move(), "attack beats move on the tick it starts")
	_run(attack, 1)
	assert_eq(attack.phase, BasicAttack.Phase.WINDUP, "buffered press fires on tick 39")
	assert_false(attack.has_buffered_press())


func test_attack_speed_scales_all_phases() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.attack_speed = 2.0
	assert_almost_eq(attack.windup_time(), 0.125)
	assert_almost_eq(attack.total_time(), 0.425)


func test_no_time_scale_change() -> void:
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 60)
	assert_almost_eq(Engine.time_scale, 1.0)


func test_press_buffered_before_a_dodge_waits_for_the_dodge_to_end() -> void:
	# QA (PR 44) and spec 0003 cancel matrix: an attack never cancels a dodge.
	var attack := _attack(&"warrior_axe_basic")
	attack.press(Vector3.FORWARD)
	_run(attack, 30)
	attack.press(Vector3.BACK)
	assert_true(attack.has_buffered_press())
	_run(attack, 1)
	attack.request_dodge(0.25)
	var dodge_frame := frame
	_run(attack, 60)
	var restart := _frame_of("start", 1)
	assert_true(restart != -1, "the buffered press is kept: %s" % [events])
	assert_eq(
		restart, dodge_frame + roundi(0.25 / DELTA) + 1, "fires on the first step after the dodge"
	)


func test_press_during_a_dodge_is_buffered_not_started() -> void:
	var attack := _attack(&"ranger_bow_basic")
	attack.request_dodge(0.25)
	_run(attack, 3)
	assert_true(attack.is_dodging())
	attack.press(Vector3.LEFT)
	_run(attack, 1)
	assert_false(attack.is_busy(), "no attack mid-dodge")
	assert_true(attack.has_buffered_press())
	_run(attack, 30)
	assert_false(attack.is_dodging())
	assert_eq(_frame_of("start"), roundi(0.25 / DELTA) + 1)


func test_dodge_with_no_time_frees_the_next_tick() -> void:
	var attack := _attack(&"mage_staff_basic")
	attack.request_dodge()
	assert_false(attack.is_dodging())
	_run(attack, 1)
	# The dodge tick itself drops presses (same-tick rule); the next is free.
	attack.press(Vector3.RIGHT)
	_run(attack, 1)
	assert_eq(_frame_of("start"), 2)


func test_buffered_press_from_idle_lands_contact_like_a_fresh_press() -> void:
	# QA (PR 44, #35): input gives the same output whichever way it arrives.
	var fresh := _attack(&"warrior_axe_basic")
	fresh.press(Vector3.FORWARD)
	_run(fresh, 60)
	var fresh_delay := _contact_delay(0)
	assert_eq(fresh_delay, roundi(0.25 / DELTA) - 1, "fresh: start tick counts")
	# Buffered in recovery, then a move: exactly like a chained attack, which
	# starts on tick 51 and lands on tick 66 (spec 0002).
	before_each()
	var after_cancel := _attack(&"warrior_axe_basic")
	after_cancel.press(Vector3.FORWARD)
	_run(after_cancel, 40)
	after_cancel.press(Vector3.BACK)
	after_cancel.request_move()
	_run(after_cancel, 60)
	assert_eq(_frame_of("start", 1), 51, "after a cancel: %s" % [events])
	assert_eq(_frame_of("contact", 1), 66, "after a cancel: %s" % [events])
	# Buffered during a dodge: starts from idle once the dodge ends.
	before_each()
	var after_dodge := _attack(&"warrior_axe_basic")
	after_dodge.request_dodge(0.1)
	_run(after_dodge, 2)
	after_dodge.press(Vector3.LEFT)
	_run(after_dodge, 60)
	assert_eq(_contact_delay(0), fresh_delay, "after a dodge: %s" % [events])


func test_press_after_dodge_on_same_tick_is_dropped() -> void:
	# QA (PR 44): the same-tick rule must not depend on call order.
	var attack := _attack(&"ranger_bow_basic")
	attack.request_dodge(0.25)
	attack.press(Vector3.FORWARD)
	assert_false(attack.has_buffered_press(), "dropped, not buffered")
	_run(attack, 60)
	assert_eq(_frame_of("start"), -1, "no attack fires after the dodge: %s" % [events])
	# The next tick's press is normal input again.
	attack.request_dodge(0.0)
	_run(attack, 1)
	attack.press(Vector3.LEFT)
	_run(attack, 1)
	assert_eq(_frame_of("start"), frame)


func test_same_tick_dodge_keeps_a_press_buffered_on_an_earlier_tick() -> void:
	# QA (PR 44, #35): attack (A), queue a swing (B), then dodge on the same
	# tick as a third press (C). C is dropped; B survives and fires after.
	var attack := _attack(&"warrior_axe_basic")
	var aims: Array[Vector3] = []
	attack.started.connect(func(aim: Vector3) -> void: aims.append(aim))
	attack.press(Vector3.FORWARD)
	_run(attack, 1)
	attack.press(Vector3.BACK)
	_run(attack, 1)
	attack.press(Vector3.LEFT)
	attack.request_dodge(0.1)
	assert_true(attack.has_buffered_press(), "B is still buffered")
	var dodge_frame := frame
	_run(attack, 20)
	assert_eq(_frame_of("start", 1), dodge_frame + roundi(0.1 / DELTA) + 1, "%s" % [events])
	assert_eq(_frame_of("start", 2), -1, "only one attack after the dodge: %s" % [events])
	assert_eq(aims, [Vector3.FORWARD, Vector3.BACK] as Array[Vector3], "aimed at B, not C")
