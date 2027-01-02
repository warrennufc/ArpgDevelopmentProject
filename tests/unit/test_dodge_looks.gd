extends "res://tests/test_case.gd"
## How the three dodges read at the game camera (#17, spec 0006 "How each one reads"): the
## accents laid over their clips and what they leave in the world (spec 0008). None of it
## may touch a rule: path, moments and the tick control returns on are the clip's.

const FILES := {
	&"leap": "res://data/dodges/warrior_leap.tres",
	&"dash": "res://data/dodges/ranger_dash.tres",
	&"blink": "res://data/dodges/mage_blink.tres",
}
const WAYS: Array[StringName] = [&"move_up", &"move_right"]

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_only_a_landing_runs_off_the_clock_and_it_never_runs_back() -> void:
	for kind: StringName in FILES:
		var dodge := _dodge(kind)
		var last := -1.0
		for i in int(dodge.duration() * 240.0) + 1:
			var t := i / 240.0
			var shown := DodgeAccent.clip_seconds(kind, t)
			assert_true(shown >= last, "%s runs back at %.3f s" % [kind, t])
			if last >= 0.0:
				var rate := (shown - last) * 240.0
				assert_true(rate <= 2.2, "%s plays %.1f times too fast" % [kind, rate])
			if t <= dodge.cancel_from():
				assert_almost_eq(shown, t, 0.0001, "%s before control returns" % kind)
			last = shown
		var end := dodge.duration()
		assert_almost_eq(DodgeAccent.clip_seconds(kind, end), end, 0.0001, "%s ends" % kind)


func test_the_held_landing_begins_with_both_feet_down_and_the_way_covered() -> void:
	for clip: StringName in [&"leap", &"leap_back"]:
		var events: Dictionary = HeroModel.library().clip(clip).events
		var held_from: float = DodgeAccent.LANDING[&"leap"][0].x
		for side: String in ["left", "right"]:
			assert_true(held_from > events["foot_plant_" + side], "%s %s foot" % [clip, side])
	var leap := _dodge(&"leap")
	assert_almost_eq(leap.travel(DodgeAccent.LANDING[&"leap"][0].x), 5.0, 0.001)


func test_every_accent_starts_from_nothing_and_ends_in_nothing() -> void:
	for kind: StringName in FILES:
		var dodge := _dodge(kind)
		for accent: Callable in [DodgeAccent.dip, DodgeAccent.bow, DodgeAccent.heave]:
			dodge.seconds = 0.0
			assert_almost_eq(accent.call(dodge), 0.0, 0.0001, "%s starts" % kind)
			var last := 0.0
			for i in int(dodge.duration() * 120.0) + 1:
				dodge.seconds = i / 120.0
				var now: float = accent.call(dodge)
				var step := rad_to_deg(absf(now - last))
				assert_true(step <= 7.0, "%s jumps %.1f at %.2f s" % [kind, step, i / 120.0])
				last = now
			dodge.seconds = dodge.duration()
			assert_almost_eq(accent.call(dodge), 0.0, 0.0001, "%s ends" % kind)


func test_a_leap_is_high_then_deep_and_stays_down_a_moment() -> void:
	for way in WAYS:
		var seen := await _watch(&"leap", way)
		var stand: Array = seen[0]
		var top := -INF
		var low := INF
		for at: Array in seen:
			top = maxf(top, at[0] - stand[0])
			low = minf(low, at[0] - stand[0])
		assert_true(top >= 0.40, "%s: hips only %.2f m up" % [way, top])
		assert_true(low <= -0.45, "%s: hips only %.2f m down" % [way, low])
		var held := seen.filter(func(at: Array) -> bool: return at[0] - stand[0] < low + 0.05)
		var seconds := held.size() / 120.0
		assert_true(seconds >= 0.2, "%s: held for %.2f s" % [way, seconds])
		assert_true(seconds <= 0.35, "%s: stuck for %.2f s" % [way, seconds])
		await after_each()


func test_a_dash_is_low_from_the_first_frames_until_he_plants() -> void:
	for way in WAYS:
		var seen := await _watch(&"dash", way)
		var stand: Array = seen[0]
		for at: Array in seen:
			if at[2] >= 10 and at[2] <= 34:
				var down: float = stand[1] - at[1]
				assert_true(down >= 0.35, "%s tick %d: head %.2f m down" % [way, at[2], down])
		await after_each()


func test_no_joint_flips_in_any_dodge() -> void:
	for kind: StringName in [&"leap", &"dash"]:
		for way in WAYS:
			var thighs := [[], []]
			await _watch(kind, way, thighs)
			for side in 2:
				var worst := 0.0
				for i in range(1, thighs[side].size()):
					var turn: float = thighs[side][i].angle_to(thighs[side][i - 1])
					worst = maxf(worst, rad_to_deg(turn))
				assert_true(worst <= 45.0, "%s %s: %.0f degrees a tick" % [kind, way, worst])
			await after_each()


func test_the_landing_shows_the_reach_of_its_push_on_the_landing_tick() -> void:
	for hz: int in [60, 120]:
		await _open(&"leap", hz)
		var fx := stage.player.get_node(^"DodgeFx") as DodgeFx
		var spray := (stage.player.get_node(^"Feedback") as HitFeedback).spray
		var kick := (stage.player.get_node(^"Feedback") as HitFeedback).kick
		var row := HitTable.event(&"leap_land")
		await stage.tap(&"dodge")
		while not stage.player.dodge.happens_now(&"land"):
			assert_false(fx.ring.visible, "nothing before he lands")
			await stage.ticks(1)
		assert_true(fx.ring.visible, "%d Hz" % hz)
		var at := fx.ring.global_position
		assert_almost_eq(LocomotionMath.flat(at - stage.player.global_position).length(), 0.0, 0.01)
		var paint := fx.ring.material_override as ShaderMaterial
		assert_almost_eq(paint.get_shader_parameter(&"radius"), row["area_m"])
		assert_almost_eq(stage.player.dodge_data.landing_radius, row["area_m"])
		assert_eq(spray.started, int(row["dust"]), "dust")
		assert_almost_eq(kick.offset().length(), row["kick_px"], 0.001, "one kick")
		await stage.seconds(row["mark_seconds"] + 0.1)
		assert_false(fx.ring.visible, "the cracks close")
		await after_each()


func test_the_shockwave_is_out_in_three_frames_and_never_past_its_edge() -> void:
	assert_almost_eq(LandingRing.front_at(3.0 / 60.0), 1.0)
	var last := 0.0
	for i in 20:
		var now := LandingRing.front_at(i / 60.0)
		assert_true(now >= last and now <= 1.0, "frame %d" % i)
		last = now


func test_the_streak_lasts_as_long_as_nothing_can_touch_him() -> void:
	var dash := _dodge(&"dash")
	var most := 0.0
	for i in 60:
		dash.seconds = i / 120.0
		var strength := DodgeFx.streak_at(dash)
		most = maxf(most, strength)
		if dash.seconds >= 0.25:
			assert_almost_eq(strength, 0.0, 0.0001, "at %.2f s he can be hit" % dash.seconds)
	assert_almost_eq(most, 1.0)
	dash.seconds = 0.05
	assert_almost_eq(DodgeFx.streak_at(dash), 1.0, 0.0001, "full in three frames")
	await _open(&"dash", 120)
	var fx := stage.player.get_node(^"DodgeFx") as DodgeFx
	assert_false(fx.is_dashing())
	await stage.tap(&"dodge")
	await stage.ticks(5)
	assert_true(fx.is_dashing())
	await stage.seconds(0.3)
	assert_false(fx.is_dashing())


func test_the_streak_faces_the_camera_whichever_way_he_dashes() -> void:
	var sight := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0)).z
	for i in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16)
		var side := DodgeFx.across(way, sight)
		assert_almost_eq(side.length(), 1.0, 0.001)
		assert_almost_eq(side.dot(way), 0.0, 0.001, "across the way")
		assert_almost_eq(side.dot(sight), 0.0, 0.001, "seen at full width")


func test_a_blink_flashes_where_he_left_and_where_he_came_and_nowhere_else() -> void:
	for hz: int in [60, 120]:
		await _open(&"blink", hz)
		var fx := stage.player.get_node(^"DodgeFx") as DodgeFx
		var from := stage.player.global_position
		var made := fx.get_child_count()
		await stage.tap(&"dodge")
		var lit := [false, false]
		for i in int(0.3 * hz):
			await stage.ticks(1)
			lit = [lit[0] or fx.blink_out.is_lit(), lit[1] or fx.blink_in.is_lit()]
		assert_eq(lit, [true, true], "%d Hz: one at each end" % hz)
		var here := stage.player.global_position
		assert_true(LocomotionMath.flat(here - from).length() > 2.0, "he has gone")
		var out := LocomotionMath.flat(fx.blink_out.global_position - from).length()
		assert_almost_eq(out, 0.0, 0.01, "one where he left")
		var come := LocomotionMath.flat(fx.blink_in.global_position - here).length()
		assert_almost_eq(come, 0.0, 0.01, "one where he came")
		await stage.seconds(0.6)
		assert_false(fx.blink_out.is_lit() or fx.blink_in.is_lit(), "nothing stays")
		assert_eq(fx.get_child_count(), made, "and no node was made for it")
		await after_each()


func _dodge(kind: StringName) -> HeroDodge:
	return HeroDodge.create(HeroModel.library(), kind, Vector3.RIGHT, 5.0)


func _open(kind: StringName, hz: int) -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	stage.player.dodge_data = load(FILES[kind])
	await stage.settle()
	stage.aim_at(Vector3(0, 0, -5))
	await stage.seconds(0.6)


## Dodges one way from a stand and gives [hips, head, tick] as drawn, the stand first.
func _watch(kind: StringName, way: StringName, thighs := [[], []]) -> Array:
	await _open(kind, 120)
	var seen := []
	var skeleton := stage.player.model.skeleton
	var look := func() -> void:
		var heights := ["Hips", "Head"].map(
			func(bone: String) -> float:
				return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin.y
		)
		seen.append([heights[0], heights[1], stage.player.dodge.tick])
		for side in 2:
			var bone := skeleton.find_bone(["LeftUpperLeg", "RightUpperLeg"][side])
			var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
			thighs[side].append(at.basis.get_rotation_quaternion())
	stage.player.model.held.modification_processed.connect(look)
	await stage.ticks(1)
	Input.action_press(way)
	await stage.tap(&"dodge")
	Input.action_release(way)
	await stage.seconds(1.3)
	stage.player.model.held.modification_processed.disconnect(look)
	return seen
