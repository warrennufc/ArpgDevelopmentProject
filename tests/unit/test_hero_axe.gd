extends "res://tests/test_case.gd"
## The two-handed axe in the hero's hands (#57): both fists stay on the haft whatever
## he does, and the swing lands where and when the rules say (spec 0004, 5a).

## Most a fist may be off the haft (docs/animation/weapon-handling.md).
const OFF_HAFT := 0.02

var stage: CombatStage
## The spot in each palm the haft runs through, seen from the hand.
var _palms: Array[Vector3] = []
var _worst := 0.0
var _worst_at := ""
var _doing := ""
## At the drawn moment of the blow: hips off the aim, axe head off the aim, its reach.
var _blow := Vector3.INF
var _since := INF
var _last := Vector3.ZERO


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(scheme := Player.ControlScheme.WASD_MOUSE_AIM, hz := 60) -> void:
	stage = CombatStage.create(tree, scheme, hz)
	await stage.settle()
	stage.aim_at(Vector3(0, 0, -5))
	await stage.seconds(0.6)
	_palms = []
	_worst = 0.0
	_blow = Vector3.INF
	_since = INF
	stage.player.model.held.modification_processed.connect(_look)


## Runs inside the skeleton's update: only there are the drawn bones to be had.
func _look() -> void:
	var model := stage.player.model
	var axe := model.held.axe.transform
	var haft := axe.basis.y.normalized()
	for side in 2:
		var bone := model.skeleton.find_bone(["LeftHand", "RightHand"][side])
		var hand := model.skeleton.get_bone_global_pose(bone).orthonormalized()
		if _palms.size() <= side:
			var along := haft * haft.dot(hand.origin - axe.origin)
			_palms.append(hand.affine_inverse() * (axe.origin + along))
		var to := hand * _palms[side] - axe.origin
		var off := (to - haft * haft.dot(to)).length()
		if off > _worst:
			_worst = off
			_worst_at = "%s %s" % [["left", "right"][side], _doing]
	_catch_blow(model)


## The blow falls between two drawn frames, so it is worked out from both.
func _catch_blow(model: HeroModel) -> void:
	var animator := model.animator
	if animator.state != HeroAnimator.State.SWINGING:
		_since = INF
		return
	var since := animator.swing.since_contact()
	var aim := LocomotionMath.yaw_of(stage.player.attack.swing_aim)
	var tip := model.held.axe.global_transform * HeroModel.BLADE_TIP
	var to := LocomotionMath.flat(tip - model.global_position)
	var now := Vector3(
		absf(rad_to_deg(wrapf(animator.hips_yaw - aim, -PI, PI))),
		rad_to_deg(wrapf(LocomotionMath.yaw_of(to) - aim, -PI, PI)),
		to.length()
	)
	if since >= 0.0 and _since < 0.0:
		_blow = _last.lerp(now, -_since / (since - _since))
		if since - _since > 0.05:
			# A straight line between two frames this far apart cuts the curve short.
			_blow.z = maxf(_last.z, now.z)
	_since = since
	_last = now


func _check_fists() -> void:
	assert_true(_worst <= OFF_HAFT, "%.1f cm off the haft: %s" % [_worst * 100.0, _worst_at])


func _check_blow(label: String) -> void:
	assert_true(_blow.x <= 15.0, "%s: hips %.0f degrees off the aim" % [label, _blow.x])
	assert_true(absf(_blow.y) <= 12.0, "%s: axe %.0f degrees off the aim" % [label, _blow.y])
	assert_true(_blow.z >= 2.1, "%s: reaches %.2f m" % [label, _blow.z])


func test_both_fists_stay_on_the_haft_standing_running_and_dodging() -> void:
	for path: String in ["warrior_leap", "ranger_dash", "mage_blink"]:
		await _open()
		stage.player.dodge_data = load("res://data/dodges/%s.tres" % path)
		_doing = "standing"
		await stage.seconds(0.3)
		_doing = "running"
		Input.action_press(&"move_up")
		await stage.seconds(0.8)
		_doing = path
		await stage.tap(&"dodge")
		await stage.seconds(0.9)
		_doing = "stopping"
		Input.action_release(&"move_up")
		await stage.seconds(0.5)
		_check_fists()
		await CombatStage.close(stage)
		stage = null


func test_the_swing_lands_ahead_from_a_stand_a_turn_a_run_and_a_dodge() -> void:
	for hz: int in [60, 120]:
		for start: String in ["stand", "enemy aside", "enemy behind", "run", "dodge away"]:
			await _open(Player.ControlScheme.WASD_MOUSE_AIM, hz)
			_doing = start
			var ahead := Vector3(0, 0, -5)
			match start:
				"enemy aside":
					ahead = Vector3(5, 0, 0)
				"enemy behind":
					ahead = Vector3(0, 0, 5)
				"run":
					Input.action_press(&"move_left")
					await stage.seconds(0.7)
					Input.action_release(&"move_left")
				"dodge away":
					Input.action_press(&"move_down")
					await stage.tap(&"dodge")
					Input.action_release(&"move_down")
			Input.action_press(&"attack_primary")
			for i in hz * 2:
				stage.aim_at(stage.player.global_position + ahead)
				await stage.ticks(1)
				if _blow != Vector3.INF:
					break
			Input.action_release(&"attack_primary")
			await stage.seconds(0.9)
			_check_blow("%s at %d Hz" % [start, hz])
			_check_fists()
			await CombatStage.close(stage)
			stage = null


func test_the_cursor_does_not_turn_him_while_the_axe_cuts() -> void:
	for scheme: Player.ControlScheme in Player.ControlScheme.values():
		for to: Vector3 in [Vector3(5, 0, 0), Vector3(0.5, 0, 5)]:
			await _open(scheme)
			_doing = "cursor moved on"
			var model := stage.player.model
			var hold := model.animator.settings.swing_aim_hold
			if scheme == Player.ControlScheme.CLICK_TO_MOVE:
				stage.player.attack.swing.press(Vector3.FORWARD)
				await stage.ticks(1)
			else:
				await stage.tap(&"attack_primary")
			var aim := LocomotionMath.yaw_of(stage.player.attack.swing_aim)
			await stage.seconds(0.15)
			stage.aim_at(to)
			var most := 0.0
			var fastest := 0.0
			var last := INF
			while model.animator.state == HeroAnimator.State.SWINGING:
				await model.held.modification_processed
				var animator := model.animator
				if animator.state != HeroAnimator.State.SWINGING or animator.swing.seconds < 0.2:
					continue
				if animator.swing.since_contact() < hold:
					most = maxf(most, absf(wrapf(animator.hips_yaw - aim, -PI, PI)))
				if last != INF:
					var turned := absf(wrapf(animator.hips_yaw - last, -PI, PI))
					fastest = maxf(fastest, turned / model.get_process_delta_time())
				last = animator.hips_yaw
			assert_true(most < deg_to_rad(15.0), "turned %.0f degrees" % rad_to_deg(most))
			assert_true(fastest < 7.0, "then at %.1f radians a second" % fastest)
			_check_fists()
			await CombatStage.close(stage)
			stage = null


func test_the_drawn_blow_falls_on_the_contact_tick() -> void:
	await _open()
	var struck := [false]
	stage.player.attack.swing.contact.connect(func(_aim: Vector3) -> void: struck[0] = true)
	stage.tap(&"attack_primary")
	while not struck[0]:
		await stage.ticks(1)
	await stage.player.model.held.modification_processed
	# He is drawn between the last two ticks.
	var late := -stage.player.model.animator.swing.since_contact() * stage.hz
	assert_true(late < 1.5, "the axe is drawn %.1f ticks short of the blow" % late)


func test_the_swing_keeps_the_rules_of_a_clip() -> void:
	var clip := HeroModel.library().clip(PlayerAttack.CLIP)
	var data: AttackData = load("res://data/skills/warrior_axe_basic.tres")
	for rate: float in [
		clip.contact / data.windup, (clip.cancel_from - clip.contact) / data.recovery
	]:
		assert_true(rate >= 0.75 and rate <= 1.5, "played at %.2f of its own speed" % rate)
	assert_true(clip.length >= clip.cancel_from, "a next swing may cut its end")
	assert_eq(
		clip.grip.size(), roundi(clip.length * 60.0) + 1, "the slide of the fist, 60 a second"
	)


func test_held_attack_swings_again_and_again() -> void:
	await _open()
	var blows := [0]
	stage.player.attack.swing.contact.connect(func(_aim: Vector3) -> void: blows[0] += 1)
	_doing = "swing after swing"
	Input.action_press(&"attack_primary")
	await stage.seconds(stage.player.attack.data.total_time() * 2.0 + 0.7)
	Input.action_release(&"attack_primary")
	assert_eq(blows[0], 3)
	_check_blow("third swing")
	_check_fists()


func test_he_runs_off_out_of_the_follow_through() -> void:
	await _open()
	_doing = "running off"
	stage.tap(&"attack_primary")
	await stage.seconds(stage.player.attack.data.total_time() + 0.05)
	Input.action_press(&"move_left")
	await stage.seconds(0.15)
	assert_eq(stage.player.model.animator.state, HeroAnimator.State.MOVING)
	await stage.seconds(0.3)
	_check_fists()


func test_a_dodge_out_of_a_swing_goes_back_to_the_carry() -> void:
	await _open()
	_doing = "dodging out of a swing"
	var held := stage.player.model.held
	var carried := held.grip
	stage.tap(&"attack_primary")
	await stage.seconds(stage.player.attack.data.windup + 0.05)
	assert_true(held.grip < carried - 0.5, "the fist slid down for the blow")
	stage.tap(&"dodge")
	await stage.seconds(0.6)
	assert_almost_eq(held.grip, carried, 0.01)
	_check_fists()


func test_a_hit_does_not_shake_the_axe_out_of_his_hands() -> void:
	await _open()
	_doing = "being hit"
	stage.player.take_hit(5.0, Vector3(2, 0, 0))
	await stage.seconds(0.2)
	stage.player.take_hit(stage.player.health.max_life * 0.35, Vector3(0, 0, 3))
	await stage.seconds(0.8)
	_check_fists()


func test_the_breath_is_left_as_it_was() -> void:
	# The hold goes over every pose. The breath is a change laid on poses, and the hold
	# in it threw the axe across his back.
	var clip := HeroModel.library().clip(&"breath")
	for bone: String in ["LeftUpperArm", "RightUpperArm"]:
		var turn := clip.animation.rotation_track_interpolate(clip.tracks[bone], 0.5)
		assert_true(turn.get_angle() < deg_to_rad(15.0), bone)


func test_the_streak_fades_and_goes() -> void:
	var trail := BladeTrail.new()
	tree.root.add_child(trail)
	for i in 5:
		trail.follow(1.0 / 60.0, 1.0, Vector3(i, 1, 0), Vector3(i, 0, 0))
	assert_eq((trail.mesh as ImmediateMesh).get_surface_count(), 1)
	for i in 12:
		trail.follow(1.0 / 60.0, 0.0, Vector3.ZERO, Vector3.ZERO)
	assert_eq((trail.mesh as ImmediateMesh).get_surface_count(), 0)
	trail.free()


func test_keys_7_and_8_are_slow_and_close_and_back() -> void:
	var controls := SandboxControls.new()
	tree.root.add_child(controls)
	var player := preload("res://scenes/player/player.tscn").instantiate()
	tree.root.add_child(player)
	var event := InputEventKey.new()
	event.keycode = KEY_7
	event.pressed = true
	controls._unhandled_key_input(event)
	assert_almost_eq(Engine.time_scale, SandboxControls.SLOW)
	controls._unhandled_key_input(event)
	assert_almost_eq(Engine.time_scale, 1.0)
	var camera := Camera3D.new()
	camera.size = 18.0
	tree.root.add_child(camera)
	camera.make_current()
	event.keycode = KEY_8
	controls._unhandled_key_input(event)
	assert_almost_eq(camera.size, SandboxControls.CLOSE)
	controls._unhandled_key_input(event)
	assert_almost_eq(camera.size, 18.0)
	camera.free()
	player.free()
	controls.free()


func test_a_short_frame_after_a_long_one_does_not_throw_the_arms() -> void:
	var skeleton := Skeleton3D.new()
	var bone := skeleton.add_bone("Hips")
	assert_eq(bone, 0)
	var rig := HeroRig.new(skeleton)
	var blend := PoseBlend.new(rig)
	var still := rig.new_pose()
	var turned := rig.new_pose()
	turned.rotations[0] = Quaternion(Vector3.UP, 0.5)
	blend.reset(still)
	blend.advance(turned, 0.1)
	blend.start(turned, turned, 0.001)
	var most := 0.0
	for i in 60:
		blend.advance(turned, 0.01)
		most = maxf(most, blend.pose.rotations[0].angle_to(turned.rotations[0]))
	assert_true(most < 0.3, "thrown %.1f radians past the pose" % most)
	skeleton.free()


func test_the_axe_leaves_legs_and_trunk_their_own_motion() -> void:
	# Godot's import fills the arms-only clips up with rest poses. Laid on too, they
	# froze his legs in every run and dodge.
	var plain := ClipLibrary.open(HeroModel.LOCOMOTION)
	plain.add(HeroModel.DODGES)
	for clip: ClipLibrary.Clip in plain.clips.values():
		var with_axe := HeroModel.library().clip(clip.name)
		for bone: String in clip.tracks:
			if HeroModel.library().clip(&"axe_idle").bones.has(bone):
				continue
			for part in 5:
				var at := clip.length * part / 5.0
				if bone == "Hips:position":
					var was := clip.animation.position_track_interpolate(clip.tracks[bone], at)
					var now := with_axe.animation.position_track_interpolate(
						with_axe.tracks[bone], at
					)
					assert_almost_eq(now, was, 0.0001, "%s %s" % [clip.name, bone])
					continue
				var before := clip.animation.rotation_track_interpolate(clip.tracks[bone], at)
				var after := with_axe.animation.rotation_track_interpolate(
					with_axe.tracks[bone], at
				)
				assert_true(before.angle_to(after) < 0.01, "%s %s" % [clip.name, bone])


func test_the_haft_stays_clear_of_his_legs_and_the_ground() -> void:
	for dodge: String in ["warrior_leap", "ranger_dash"]:
		await _open()
		var gaps := _watch_gaps()
		await _run_and_dodge(dodge, [&"move_up", &"move_down"])
		# And from a stand away from an enemy, whom he goes on facing.
		stage.player.dodge.reset()
		stage.aim_at(stage.player.global_position + Vector3(-4, 0, -4))
		await stage.seconds(0.6)
		Input.action_press(&"move_down")
		Input.action_press(&"dodge")
		for i in 60:
			stage.aim_at(stage.player.global_position + Vector3(-4, 0, -4))
			await stage.ticks(1)
			Input.action_release(&"move_down")
			Input.action_release(&"dodge")
		# The skin of his knee is about 6 cm from the bone. Where his knee hurt it was 4.6 cm.
		assert_true(gaps[0] > 0.065, "%s: %.3f m from a leg bone" % [dodge, gaps[0]])
		assert_true(gaps[1] > 0.0, "%s: butt at %.2f m" % [dodge, gaps[1]])
		await CombatStage.close(stage)
		stage = null


func test_the_haft_stays_clear_of_his_legs_in_a_swing() -> void:
	await _open()
	var gaps := _watch_gaps()
	for off: float in [0.0, 180.0]:
		stage.aim_at(Vector3(0, 0, -5).rotated(Vector3.UP, deg_to_rad(off)))
		await stage.tap(&"attack_primary")
		await stage.seconds(1.3)
	assert_true(gaps[0] > 0.06, "%.3f m from a leg bone" % gaps[0])
	assert_true(gaps[1] > 0.0, "butt at %.2f m" % gaps[1])


## Straight arms are a stick figure's, and one that locks also snaps open again.
func test_his_left_elbow_stays_bent_and_never_snaps() -> void:
	for dodge: String in ["warrior_leap", "ranger_dash", "mage_blink"]:
		await _open(Player.ControlScheme.WASD_MOUSE_AIM, 120)
		# Least bend, fastest change in degrees a 120th of a second, bend last frame.
		var seen := [INF, 0.0, -1.0]
		var model := stage.player.model
		model.held.modification_processed.connect(
			func() -> void:
				var joints := ["UpperArm", "LowerArm", "Hand"].map(
					func(part: String) -> Vector3:
						var bone := model.skeleton.find_bone("Left" + part)
						return model.skeleton.get_bone_global_pose(bone).origin
				)
				var bend := rad_to_deg((joints[1] - joints[0]).angle_to(joints[2] - joints[1]))
				if seen[2] >= 0.0:
					var ticks := maxf(model.get_process_delta_time() * 120.0, 1.0)
					seen[1] = maxf(seen[1], absf(bend - seen[2]) / ticks)
				seen[0] = minf(seen[0], bend)
				seen[2] = bend
		)
		await _run_and_dodge(dodge, [&"move_up", &"move_down", &"move_left"])
		assert_true(seen[0] >= 25.0, "%s: elbow bent %.0f degrees" % [dodge, seen[0]])
		assert_true(seen[1] <= 6.0, "%s: elbow turns %.1f degrees a tick" % [dodge, seen[1]])
		await CombatStage.close(stage)
		stage = null


func _run_and_dodge(dodge: String, ways: Array[StringName]) -> void:
	stage.player.dodge_data = load("res://data/dodges/%s.tres" % dodge)
	for way in ways:
		Input.action_press(way)
		await stage.seconds(0.9)
		await stage.tap(&"dodge")
		await stage.seconds(0.9)
		Input.action_release(way)
		await stage.seconds(0.3)
		stage.player.dodge.reset()


## From now on: the haft's nearest to a leg bone, and its butt's lowest above the ground.
func _watch_gaps() -> Array[float]:
	var gaps: Array[float] = [INF, INF]
	stage.player.model.held.modification_processed.connect(
		func() -> void:
			gaps[0] = minf(gaps[0], _gap_to_legs())
			gaps[1] = minf(gaps[1], stage.player.model.held.axe.transform.origin.y)
	)
	return gaps


## Metres from the haft to the nearest thigh or shin bone.
func _gap_to_legs() -> float:
	var model := stage.player.model
	var axe := model.held.axe.transform
	var gap := INF
	for side: String in ["Left", "Right"]:
		var joints := ["UpperLeg", "LowerLeg", "Foot"].map(
			func(part: String) -> Vector3:
				var bone := model.skeleton.find_bone(side + part)
				return model.skeleton.get_bone_global_pose(bone).origin
		)
		for i in 2:
			var near := Geometry3D.get_closest_points_between_segments(
				axe.origin, axe * Vector3(0, 1.6, 0), joints[i], joints[i + 1]
			)
			gap = minf(gap, near[0].distance_to(near[1]))
	return gap


## Running one way he strikes at someone right behind him: his feet still point along the run
## when his hips come round, and neither knee may flip over on the way (PR 465).
func test_no_knee_flips_when_he_turns_right_round_into_a_swing() -> void:
	const AHEAD := Vector3(-4, 0, -4)
	const MOST := 45.0  # degrees a thigh may turn in one tick; 28 measured
	for run: int in [66, 72, 78, 84, 90]:
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 120)
		await stage.settle()
		var player := stage.player
		Input.action_press(&"move_up")
		for i in run:
			stage.aim_at(player.global_position + AHEAD)
			await stage.ticks(1)
		Input.action_release(&"move_up")
		stage.aim_at(player.global_position - AHEAD)
		var thighs := [[], []]
		var watch := func() -> void:
			var skeleton := player.model.skeleton
			for side in 2:
				var bone := skeleton.find_bone(["LeftUpperLeg", "RightUpperLeg"][side])
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				thighs[side].append(at.basis.get_rotation_quaternion())
		player.model.held.modification_processed.connect(watch)
		stage.tap(&"attack_primary")
		await stage.seconds(0.45)
		player.model.held.modification_processed.disconnect(watch)
		assert_true(thighs[0].size() > 40, "watched only %d ticks" % thighs[0].size())
		for side in 2:
			var worst := 0.0
			for i in range(1, thighs[side].size()):
				worst = maxf(worst, rad_to_deg(thighs[side][i].angle_to(thighs[side][i - 1])))
			var who := "%s thigh, %d ticks of run" % [["left", "right"][side], run]
			assert_true(worst <= MOST, "%s: %.0f degrees in a tick" % [who, worst])
		await CombatStage.close(stage)
		stage = null
