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
	reactions.take_travel(FRAME)
	var seen := {"Head": _head()}
	await tree.process_frame
	markers.clear()
	reactions.cancel_stagger()
	assert_false(reactions.is_full_body(), "the legs are the player's again")
	assert_eq(reactions.current_kind(), &"")
	_advance(1)
	assert_true(_off(seen) < 0.06, "the pose melts, it does not snap (%.3f m)" % _off(seen))
	for i in 10:
		assert_eq(reactions.take_travel(FRAME), Vector3.ZERO, "no push after the cancel")
		_advance(1)
	assert_true(_off(before) < 0.005, "back on the animation below")
	_advance(60)
	await tree.process_frame
	assert_eq(markers.size(), 0, "the steps that never came make no sound")


func test_a_cancelled_stagger_does_not_whip_round_with_a_hero_who_turns_at_once() -> void:
	_setup_manual()
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		reactions.revive()
		hero.rotation.y = 0.0
		_hit(side, HitReactions.Weight.HEAVY)
		_advance(12)
		var before := {}
		for bone: String in ["Head", "Hips", "LeftFoot", "RightFoot"]:
			before[bone] = hero.global_transform * (drawn[bone] as Transform3D)
		reactions.cancel_stagger()
		# a swing at someone behind him: the hero himself has turned by the next frame
		hero.rotation.y = 2.5
		_advance(1)
		for bone: String in before:
			var now: Transform3D = hero.global_transform * (drawn[bone] as Transform3D)
			var old: Transform3D = before[bone]
			assert_true(
				now.origin.distance_to(old.origin) < 0.12,
				"%s jumped %.2f m" % [bone, now.origin.distance_to(old.origin)]
			)
			if bone == "Hips":
				var turned := rad_to_deg(
					now.basis.get_rotation_quaternion().angle_to(
						old.basis.get_rotation_quaternion()
					)
				)
				assert_true(turned < 15.0, "the hips whipped round %.0f degrees" % turned)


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
			root += reactions.take_travel(FRAME)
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


## How far a point 1.9 m ahead of the chest, about where a long axe's head is at contact, is moved
## by a flinch. The option is set some frames after the hit; the move is read once it has faded.
func _worst_weapon_throw(clip_index: int, side: Vector3, head_only: bool, late: int) -> float:
	reactions.revive()
	reactions.flinch_head_only = head_only and late == 0
	_pose_from(&"stagger_front")
	reactions._flinches = clip_index
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest"))
	var ahead := chest.affine_inverse() * (chest.origin + Vector3.BACK * 1.9)  # the model faces +Z
	var aim := chest * ahead
	var worst := 0.0
	_hit(side, HitReactions.Weight.LIGHT)
	for frame in 30:
		if frame == late:
			reactions.flinch_head_only = head_only
		_advance(1)
		if late == 0 or frame >= late + 3:
			worst = maxf(worst, aim.distance_to((drawn["UpperChest"] as Transform3D) * ahead))
	return worst


func test_a_head_only_flinch_leaves_the_weapon_on_its_arc() -> void:
	_setup_manual()
	var free := 0.0
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		for variant in 2:
			free = maxf(free, _worst_weapon_throw(variant, side, false, 0))
			# before the hit, and at each frame of a flinch already on its way
			for late in 8:
				var moved := _worst_weapon_throw(variant, side, true, late)
				assert_true(moved < 0.1, "set %d frames in, moved %.2f m" % [late, moved])
	assert_true(free > 0.5, "without it the weapon is thrown off (%.2f m)" % free)


func test_a_head_only_flinch_still_shows() -> void:
	_setup_manual()
	_pose_from(&"stagger_front")
	reactions.flinch_head_only = true
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		reactions.revive()
		var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).basis
		_hit(side, HitReactions.Weight.LIGHT)
		var tilt := 0.0
		for i in 6:
			_advance(1)
			var now := (drawn["Head"] as Transform3D).basis.get_rotation_quaternion()
			tilt = maxf(tilt, rad_to_deg(head.get_rotation_quaternion().angle_to(now)))
		assert_true(tilt > 8.0, "the head tilts %.0f degrees" % tilt)


func test_a_head_only_flinch_answers_at_once_and_never_bends_the_chest_late() -> void:
	_setup_manual()
	_pose_from(&"stagger_front")
	var crown := Vector3(0, 0.2, 0)
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		reactions.revive()
		reactions.flinch_head_only = true
		reactions._flinches = 0
		var top := skeleton.get_bone_global_pose(skeleton.find_bone("Head")) * crown
		var chest := skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest")).basis
		_hit(side, HitReactions.Weight.LIGHT)
		_advance(1)
		var moved := ((drawn["Head"] as Transform3D) * crown).distance_to(top)
		assert_true(moved > 0.02, "the head moves %.3f m on the first frame" % moved)
		_advance(3)
		reactions.flinch_head_only = false  # the blow has landed
		for i in 20:
			_advance(1)
			var now := (drawn["UpperChest"] as Transform3D).basis
			assert_true(now.is_equal_approx(chest), "the chest bends %d frames later" % i)


## Where a point 1.9 m ahead of the chest is on each frame after a hit. With [param guarded] true,
## a head-only flinch from the front came first, and its blow landed [param gap] frames later.
func _throw_path(side: Vector3, variant: int, guarded: bool, gap: int) -> Array[Vector3]:
	reactions.revive()
	_pose_from(&"stagger_front")
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest"))
	var ahead := chest.affine_inverse() * (chest.origin + Vector3.BACK * 1.9)
	if guarded:
		reactions.flinch_head_only = true
		_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
		_advance(gap)
	reactions.flinch_head_only = false
	reactions._flinches = variant
	_hit(side, HitReactions.Weight.LIGHT)
	var path: Array[Vector3] = []
	for i in 20:
		_advance(1)
		path.append((drawn["UpperChest"] as Transform3D) * ahead)
	return path


func test_a_flinch_after_a_head_only_one_bends_the_chest_like_any_other() -> void:
	_setup_manual()
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		for variant in 2:
			var clean := _throw_path(side, variant, false, 0)
			for gap: int in [1, 3, 6, 10]:
				var path := _throw_path(side, variant, true, gap)
				var worst := 0.0
				for i in path.size():
					worst = maxf(worst, path[i].distance_to(clean[i]))
				assert_true(worst < 0.05, "%s, %d frames on: %.2f m off" % [side, gap, worst])


func test_a_flinch_never_starts_from_turns_that_held_arms_did_not_show() -> void:
	_setup_manual()
	var hands: Array[Dictionary] = []
	for held: bool in [false, true]:
		reactions.revive()
		_pose_from(&"stagger_front")
		reactions.hold_arms = true
		reactions.flinch_head_only = true  # so the arms are all that could differ
		if held:
			_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
			_advance(4)
		reactions.hold_arms = false
		reactions.flinch_head_only = false
		reactions._flinches = 0
		_hit(Vector3.BACK, HitReactions.Weight.LIGHT)
		_advance(1)
		var at := {}
		for bone: String in ["LeftHand", "RightHand"]:
			at[bone] = (drawn[bone] as Transform3D).origin
		hands.append(at)
	assert_true(_off(hands[0]) < 0.005, "the hands start %.3f m off" % _off(hands[0]))


func test_switching_head_only_never_snaps_the_body() -> void:
	_setup_manual()
	for on: bool in [true, false]:
		reactions.revive()
		_pose_from(&"stagger_front")
		reactions.flinch_head_only = not on
		_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
		_advance(4)  # the peak
		var body: Array[String] = ["UpperChest", "LeftHand", "RightHand"]
		reactions.flinch_head_only = on
		for i in 6:
			var before := {}
			for bone in body:
				before[bone] = (drawn[bone] as Transform3D).origin
			# a hit landing during the fade must not undo it either
			if i == 1:
				_hit(Vector3.FORWARD, HitReactions.Weight.LIGHT)
			_advance(1)
			assert_true(_off(before) < 0.12, "%.3f m in a frame, on %s" % [_off(before), on])
