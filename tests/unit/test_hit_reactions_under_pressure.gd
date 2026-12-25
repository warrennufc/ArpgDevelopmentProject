extends "res://tests/support/hit_reactions_case.gd"
## The hero's hit reactions when hits pile up, cut each other off or are cancelled, and at the frame
## rates and tick order of the running game.


func test_piled_up_flinches_never_bend_the_hero_double() -> void:
	_setup_manual()
	_pose_from(&"stagger_front")  # its frame 0 is the idle
	var head := skeleton.find_bone("Head")
	var straight := skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion()
	var at := skeleton.get_bone_global_pose(head).origin
	for gap: int in [24, 9, 4, 2]:
		reactions.revive()
		var tilt := 0.0
		var moved := 0.0
		for hit in 20:
			_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
			for i in gap:
				_advance(1)
				var now := (drawn["Head"] as Transform3D).basis.get_rotation_quaternion()
				tilt = maxf(tilt, rad_to_deg(straight.angle_to(now)))
				moved = maxf(moved, _head().distance_to(at))
		assert_true(tilt < 62.0, "a hit every %d frames tilts the head %.0f degrees" % [gap, tilt])
		assert_true(moved < 0.32, "a hit every %d frames moves the head %.2f m" % [gap, moved])


func test_two_hits_on_one_tick_start_from_the_pose_on_screen() -> void:
	_setup_manual()
	_pose_from(&"stagger_front")
	var standing := _joints()
	_hit(Vector3.FORWARD, HitReactions.Weight.KILL)
	_advance(1)
	var clean := _off(standing)
	for first: HitReactions.Weight in [HitReactions.Weight.LIGHT, HitReactions.Weight.HEAVY]:
		_advance(100)
		reactions.revive()
		_advance(60)
		_hit(Vector3.FORWARD, first)
		_hit(Vector3.FORWARD, HitReactions.Weight.KILL)
		_advance(1)
		assert_almost_eq(_off(standing), clean, 0.01, "the old death's pose is gone")


func test_a_finished_or_cancelled_stagger_leaves_no_pose_behind() -> void:
	_setup_manual()
	for cancel: bool in [false, true]:
		reactions.revive()
		_pose_from(&"stagger_front")
		_hit(Vector3.FORWARD, HitReactions.Weight.HEAVY)
		_advance(8)
		if cancel:
			reactions.cancel_stagger()
		_advance(60)
		# since then the animation below has swung a leg forward
		var thigh := skeleton.find_bone("RightUpperLeg")
		skeleton.set_bone_pose_rotation(
			thigh, skeleton.get_bone_pose_rotation(thigh) * Quaternion(Vector3.RIGHT, -1.0)
		)
		var foot := {"RightFoot": _joints()["RightFoot"]}
		_hit(Vector3.FORWARD, HitReactions.Weight.HEAVY)
		_hit(Vector3.FORWARD, HitReactions.Weight.KILL)
		_advance(1)
		assert_true(_off(foot) < 0.12, "the foot jumped %.2f m (cancel %s)" % [_off(foot), cancel])


func test_a_second_hit_on_the_same_tick_keeps_the_flinch_it_cut() -> void:
	_setup_manual()
	_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
	_advance(4)
	var bent := {"Head": _head()}
	_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
	_hit(Vector3.FORWARD, HitReactions.Weight.HEAVY)
	_advance(1)
	assert_true(_off(bent) < 0.2, "the head jumped %.2f m" % _off(bent))


func test_cancelling_a_stagger_frees_the_hero_at_once() -> void:
	_setup_manual()
	var before := _joints()
	_hit(Vector3.FORWARD, HitReactions.Weight.HEAVY)
	_advance(6)
	reactions.take_travel()
	var seen := {"Head": _head()}
	await tree.process_frame
	markers.clear()
	reactions.cancel_stagger()
	assert_false(reactions.is_full_body(), "the legs are the player's again")
	assert_eq(reactions.current_kind(), &"")
	_advance(1)
	assert_true(_off(seen) < 0.06, "the pose melts, it does not snap (%.3f m)" % _off(seen))
	for i in 10:
		assert_eq(reactions.take_travel(), Vector3.ZERO, "no push after the cancel")
		_advance(1)
	assert_true(_off(before) < 0.005, "back on the animation below")
	_advance(60)
	await tree.process_frame
	assert_eq(markers.size(), 0, "the steps that never came make no sound")


func test_a_flinch_while_a_cancelled_stagger_melts_does_not_snap_the_legs() -> void:
	_setup_manual()
	_hit(Vector3.FORWARD, HitReactions.Weight.HEAVY)
	_advance(9)
	var seen := {}
	for bone: String in ["LeftFoot", "RightFoot", "Hips"]:
		seen[bone] = (drawn[bone] as Transform3D).origin
	reactions.cancel_stagger()
	assert_eq(_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT), &"flinch_front_a")
	_advance(1)
	assert_true(_off(seen) < 0.06, "moved %.3f m in one frame" % _off(seen))


func test_planted_feet_hold_at_any_frame_rate() -> void:
	_setup_manual()
	for rate: int in [30, 60, 144]:
		for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			reactions.revive()
			_pose_from(&"stagger_front")
			var clip := _hit(side, HitReactions.Weight.HEAVY)
			var worst := _worst_slide(clip, rate)
			assert_true(worst < 0.005, "%s slides %.3f m at %d fps" % [clip, worst, rate])


## Plays a stagger the way the main loop does: physics ticks at 60 a second move the hero, then
## the pose is drawn. Returns the furthest a planted foot strays, before the clip hands over.
func _worst_slide(clip: StringName, rate: int) -> float:
	var root := Vector3.ZERO
	var owed := 0.0
	var starts := {}
	var worst := 0.0
	for i in int(0.78 * rate):
		owed += 60.0 / rate
		while owed >= 0.999:
			owed -= 1.0
			root += reactions.take_travel()
		skeleton.advance(1.0 / rate)
		skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
		var frame := 1.0 + i * 60.0 / rate
		for foot: String in ["l", "r"]:
			var toes: Transform3D = drawn["LeftToes" if foot == "l" else "RightToes"]
			var at := Basis(Vector3.UP, PI) * toes.origin + root
			var stances: Array = reactions.metadata(clip)["planted_frames"][foot]
			for n in stances.size():
				if frame < float(stances[n][0]) or frame > float(stances[n][1]):
					continue
				var start: Vector3 = starts.get_or_add("%s%d" % [foot, n], at)
				worst = maxf(worst, Vector2(at.x - start.x, at.z - start.z).length())
	return worst


## The furthest an axe head held out ahead (1.9 m from the chest) strays, frame by frame.
func _axe_drift(frames: int, on_frame: Callable) -> Array[float]:
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest"))
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
	var axe := chest.origin + Vector3(0, 0, 1.9)  # the model faces +Z
	var off: Array[float] = []
	for i in frames:
		on_frame.call(i)
		_advance(1)
		var by_chest: Vector3 = drawn["UpperChest"] * (chest.affine_inverse() * axe)
		var by_hand: Vector3 = drawn["RightHand"] * (hand.affine_inverse() * axe)
		off.append(maxf(by_chest.distance_to(axe), by_hand.distance_to(axe)))
	return off


func test_a_hit_in_a_windup_leaves_the_axe_on_its_arc() -> void:
	_setup_manual()
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		for variant in 2:
			reactions.revive()
			_advance(1)
			var crown_at := _crown()
			var crown := [0.0, 0.0]
			reactions.hold_swing = true
			var hit := func(i: int) -> void:
				if i == 0:
					_hit(side, HitReactions.Weight.LIGHT)
				elif i == 1:
					crown[0] = _crown().distance_to(crown_at)
				if i in range(2, 10):
					crown[1] = maxf(crown[1], _crown().distance_to(crown_at))
				if i == 10:
					reactions.hold_swing = false  # the blow has landed, the flinch has not ended
			var off := _axe_drift(26, hit)
			assert_true(off.max() < 0.001, "%s moves the axe %.3f m" % [side, off.max()])
			assert_true(crown[0] > 0.02, "the head answers on the next frame: %.3f m" % crown[0])
			assert_true(crown[1] > 0.09, "and still shows the hit: %.3f m" % crown[1])


func _crown() -> Vector3:
	return (drawn["Head"] as Transform3D) * Vector3(0, 0.2, 0)


func test_an_attack_started_mid_flinch_gets_a_clean_arc_without_a_snap() -> void:
	_setup_manual()
	for start: int in [1, 3, 5, 9]:
		reactions.revive()
		reactions.hold_swing = false
		_advance(1)
		var hit := func(i: int) -> void:
			if i == 0:
				_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
			reactions.hold_swing = i >= start
		var off := _axe_drift(26, hit)
		assert_true(off.slice(0, start).max() > 0.2, "a full flinch until then")
		for i in range(start, 26):
			# the flinch itself swings this point 0.45 m in its first frame
			assert_true(off[i] - off[i - 1] < 0.3, "frame %d jumps" % i)
			assert_true(
				off[i - 1] - off[i] < 0.25, "frame %d drops back %.3f" % [i, off[i - 1] - off[i]]
			)
			if i >= start + 7:
				assert_true(off[i] < 0.001, "still %.3f m off, %d frames in" % [off[i], i - start])


func test_piled_up_hits_let_go_of_the_axe_too() -> void:
	_setup_manual()
	var hit := func(i: int) -> void:
		reactions.hold_swing = i >= 8 and i < 40
		if i % 2 == 0:
			_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
	var off := _axe_drift(56, hit)
	assert_true(off.slice(16, 40).max() < 0.001, "clear for the whole swing")
	assert_true(off.slice(42, 56).max() > 0.2, "the next hit after it bends the chest again")
	reactions.revive()


func test_every_start_gets_one_finish_or_one_interruption() -> void:
	_setup_manual()
	var log: Array[String] = []
	reactions.reaction_started.connect(
		func(clip: StringName, _kind: StringName) -> void: log.append("start " + clip)
	)
	reactions.reaction_finished.connect(
		func(clip: StringName) -> void: log.append("finish " + clip)
	)
	reactions.reaction_interrupted.connect(
		func(clip: StringName) -> void: log.append("cut " + clip)
	)
	_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
	_advance(3)
	_hit(Vector3.FORWARD, HitReactions.Weight.HEAVY)
	_advance(3)
	reactions.cancel_stagger()
	_hit(Vector3.BACK, HitReactions.Weight.KILL)
	_advance(3)
	reactions.revive()
	_hit(Vector3.BACK, HitReactions.Weight.KILL)
	_advance(120)
	await tree.process_frame
	reactions.revive()
	var expected: Array[String] = [
		"start flinch_front_a",
		"cut flinch_front_a",
		"start stagger_front",
		"cut stagger_front",
		"start death_back",
		"cut death_back",
		"start death_back",
		"finish death_back",
	]
	assert_eq(log, expected)
