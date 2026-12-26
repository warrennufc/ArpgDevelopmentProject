extends "res://tests/test_case.gd"
## Drives the hero's animator with the lab's scripted inputs, on the committed
## clips and with no body, and measures the result.

const Run := preload("res://tests/support/locomotion_run.gd")
const RandomPlay := preload("res://tests/support/random_play.gd")
const CLIPS := "res://assets/animation/hero_locomotion.glb"
const DODGES := "res://assets/animation/hero_dodges.glb"
const RATES: Array[int] = [60, 120]
## Four-second runs of random keys and mouse at each rate.
const RANDOM_RUNS := 40

## Shared by every test: reading the clips takes longer than running them.
static var _library: ClipLibrary
static var _runs := {}


func test_feet_on_the_floor_do_not_drag() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			assert_true(run.contacts.size() > 1, name + " never touched the floor")
			assert_true(
				run.worst_skim <= 0.05,
				"%s skims %.1f cm, %s" % [name, run.worst_skim * 100.0, run.worst_skim_at]
			)
			assert_true(
				run.worst_slide <= 0.01,
				"%s slides %.1f cm, %s" % [name, run.worst_slide * 100.0, run.worst_slide_at]
			)
	)


## The scripted scenarios turn and stop at moments someone picked. A player does not.
func test_feet_hold_under_random_keys_and_aim() -> void:
	for rate in RATES:
		for dice in RANDOM_RUNS:
			var run := Run.new(_clips(), CLIPS, _settings())
			run.drive(RandomPlay.SECONDS, rate, RandomPlay.new(dice).inputs)
			run.free_scene()
			var name := "random run %d at %d Hz" % [dice, rate]
			assert_true(
				run.worst_skim <= 0.05,
				"%s skims %.1f cm, %s" % [name, run.worst_skim * 100.0, run.worst_skim_at]
			)
			assert_true(
				run.worst_slide <= 0.01,
				"%s slides %.1f cm, %s" % [name, run.worst_slide * 100.0, run.worst_slide_at]
			)
			assert_true(
				run.longest_low_skim <= 0.13,
				(
					"%s skims %.1f cm low, %s"
					% [name, run.longest_low_skim * 100.0, run.longest_low_skim_at]
				)
			)
			# A little over the 50 of the scenarios: a knee that is nearly straight as
			# the keys reverse still snaps in by up to 71 (600 runs at each rate).
			assert_true(
				run.worst_jerk <= 75.0,
				"%s jolts %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
			)


func test_travelling_feet_do_not_skim_low_over_the_floor() -> void:
	# Under 2.5 cm and faster than 0.5 m/s. A dash goes at 19 m/s: a foot that
	# comes down in it covers more than that in one tick.
	_each_run(
		func(run: Run, name: String) -> void:
			var dodges := name.begins_with("dodge")
			var once := 0.2 if dodges else 0.13
			var per_second := 0.12 if dodges else 0.08
			var skimmed := maxf(run.low_skims[0], run.low_skims[1]) / run.seconds
			assert_true(
				run.longest_low_skim <= once,
				(
					"%s skims %.1f cm low, %s"
					% [name, run.longest_low_skim * 100.0, run.longest_low_skim_at]
				)
			)
			assert_true(
				skimmed <= per_second, "%s skims %.1f cm a second" % [name, skimmed * 100.0]
			)
	)


func test_planted_feet_are_not_wrung_under_the_hips() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			var twist := rad_to_deg(run.most_foot_twist)
			assert_true(
				twist <= 66.0, "%s twists %.0f degrees, %s" % [name, twist, run.most_foot_twist_at]
			)
	)


func test_feet_stay_above_the_floor() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			assert_true(run.lowest >= -0.005, "%s sank %.1f cm" % [name, run.lowest * -100.0])
	)


func test_joints_stay_inside_what_a_person_can_do() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			var knee := rad_to_deg(run.least_knee)
			var ankle := rad_to_deg(run.most_ankle)
			var twist := rad_to_deg(run.most_twist)
			assert_true(knee > 3.0, "%s knee bends only %.1f degrees" % [name, knee])
			assert_true(ankle < 42.0, "%s ankle folds %.1f degrees" % [name, ankle])
			assert_true(twist < 55.0, "%s chest twists %.1f degrees" % [name, twist])
	)


func test_no_bone_jumps() -> void:
	# A pop changes how fast a bone turns within one tick. The loops themselves do
	# so by up to 25 rad/s at 9 m/s. A dash takes the capsule off its feet at
	# 19 m/s, and its shin follows.
	_each_run(
		func(run: Run, name: String) -> void:
			var limit := 100.0 if name.begins_with("dodge") else 50.0
			assert_true(
				run.worst_jerk <= limit,
				"%s jerks by %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
			)
	)


func test_hips_never_step_up_or_down() -> void:
	# Per 1/60 s. Dodges throw the body down into their crouch.
	for scenario in _scenarios():
		for rate in RATES:
			var run := _run(scenario, rate)
			var step := run.worst_hips_step * rate / 60.0 * 100.0
			var limit := 6.0 if scenario.begins_with("dodge") else 3.0
			assert_true(
				step <= limit,
				"%s hips step %.1f cm at %s" % [scenario, step, run.worst_hips_step_at]
			)


func test_feet_keep_up_with_a_shove() -> void:
	for rate in RATES:
		var run := _run(&"shoved", rate)
		assert_true(run.worst_trail < 0.5, "both feet trail %.2f m" % run.worst_trail)


func test_a_push_makes_him_step_before_a_foot_is_left_behind() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	var push := Vector3(5, 0, 0)
	var ticks := 0
	while run.animator.state == HeroAnimator.State.STANDING and ticks < 60:
		ticks += 1
		run.animator.advance(1.0 / 60.0, push * ticks / 60.0, 0.0, push, Vector3.ZERO)
	var trail := 0.0
	for side in 2:
		trail = maxf(trail, ticks * push.x / 60.0 - run.animator.feet[side].position.x)
	run.free_scene()
	assert_true(trail < 0.5, "a foot trails %.2f m as he starts to step" % trail)


func test_a_blink_eases_the_hips_down_from_a_run() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	var travel := Vector3(6, 0, 0)
	for tick in 60:
		run.animator.advance(1.0 / 60.0, travel * tick / 60.0, -PI / 2.0, travel, travel)
	run.animator.play_dodge(&"blink", travel, 6.0)
	var before := run.animator.final_pose().hips.y
	var most := 0.0
	while not run.animator.is_hidden():
		run.animator.advance(1.0 / 60.0, travel, -PI / 2.0, Vector3.ZERO, Vector3.ZERO)
		var now := run.animator.final_pose().hips.y
		most = maxf(most, before - now)
		before = now
	run.free_scene()
	assert_true(most < 0.045, "hips fall %.1f cm in a tick" % (most * 100.0))


func test_feet_come_down_again_where_a_blink_ends() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	var planted: Array[int] = []
	var hidden := [false]
	run.animator.foot_planted.connect(
		func(side: int, _at: Vector3) -> void:
			if hidden[0]:
				planted.append(side)
	)
	var dodge := run.animator.play_dodge(&"blink", Vector3.RIGHT, 6.0)
	for tick in 30:
		hidden[0] = hidden[0] or run.animator.is_hidden()
		var at := Vector3.RIGHT * dodge.travel((tick + 1) / 60.0)
		run.animator.advance(1.0 / 60.0, at, -PI / 2.0, Vector3.ZERO, Vector3.ZERO)
	run.free_scene()
	assert_eq(planted, [0, 1] as Array[int], "feet that land after a blink")


func test_first_tick_after_input_shows() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			if not name.begins_with("shoved") and run.capsule.position.length() > 0.01:
				assert_true(
					run.first_reply > deg_to_rad(1.0),
					"%s first tick turned %.2f degrees" % [name, rad_to_deg(run.first_reply)]
				)
	)


func test_same_motion_at_60_and_120_hz() -> void:
	for scenario in _scenarios():
		var slow := _run(scenario, 60)
		var fast := _run(scenario, 120)
		var total := 0.0
		for i in slow.hips_track.size():
			total += slow.hips_track[i].distance_to(fast.hips_track[i])
		var mean := total / slow.hips_track.size()
		assert_true(mean < 0.025, "%s hips differ by %.1f cm" % [scenario, mean * 100.0])


func test_backpedal_does_not_flicker_at_the_edge() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	var flips := 0
	var was := false
	for tick in 240:
		# Travel wobbles 5 degrees round square-on to the aim.
		var angle := PI / 2.0 + deg_to_rad(5.0) * sin(tick * 0.5)
		var travel := Vector3(sin(angle), 0, -cos(angle)) * 5.0
		run.animator.advance(1.0 / 60.0, travel * (tick / 60.0), 0.0, travel, travel)
		flips += int(run.animator.backward != was)
		was = run.animator.backward
	run.free_scene()
	assert_true(flips <= 1, "switched %d times" % flips)


func test_standing_turn_twists_before_it_steps() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	for _tick in 60:
		run.animator.advance(1.0 / 60.0, Vector3.ZERO, deg_to_rad(35.0), Vector3.ZERO, Vector3.ZERO)
	assert_true(run.animator.twist() > deg_to_rad(20.0), "chest did not turn to the aim")
	for foot in run.animator.feet:
		assert_almost_eq(wrapf(foot.yaw - PI, -PI, PI), 0.0, 0.01, "foot turned on the spot")
	for _tick in 120:
		run.animator.advance(
			1.0 / 60.0, Vector3.ZERO, deg_to_rad(100.0), Vector3.ZERO, Vector3.ZERO
		)
	for foot in run.animator.feet:
		var off := wrapf(foot.yaw - deg_to_rad(280.0), -PI, PI)
		assert_true(absf(off) < deg_to_rad(15.0), "foot did not step round")
	run.free_scene()


func test_dodge_starts_and_ends_on_time() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	var events: Array[StringName] = []
	var ends := [0]
	run.animator.dodge_event.connect(func(event: StringName) -> void: events.append(event))
	run.animator.dodge_ended.connect(func() -> void: ends[0] += 1)
	var dodge := run.animator.play_dodge(&"leap", Vector3.RIGHT, 5.0)
	assert_eq(run.animator.state, HeroAnimator.State.DODGING)
	var ticks := ceili(dodge.duration() * 60.0) + 1
	for tick in ticks:
		var at := Vector3.RIGHT * dodge.travel((tick + 1) / 60.0)
		run.animator.advance(1.0 / 60.0, at, -PI / 2.0, Vector3.ZERO, Vector3.ZERO)
	assert_eq(run.animator.state, HeroAnimator.State.STANDING)
	assert_eq(ends[0], 1, "dodge_ended count")
	assert_eq(events.count(&"takeoff"), 1, "takeoff count")
	assert_eq(events.count(&"land"), 1, "land count")
	run.free_scene()


func test_reset_leaves_nothing_behind() -> void:
	var used := Run.new(_clips(), CLIPS, _settings())
	var fresh := Run.new(_clips(), CLIPS, _settings())
	var ends := [0]
	used.animator.dodge_ended.connect(func() -> void: ends[0] += 1)
	for tick in 40:
		var travel := Vector3(6.0 if tick % 20 < 10 else -6.0, 0, 0)
		used.animator.advance(1.0 / 60.0, travel * tick / 60.0, 0.4, travel, travel)
	used.animator.play_dodge(&"leap", Vector3.RIGHT, 5.0)
	used.animator.advance(1.0 / 60.0, Vector3.RIGHT, 0.0, Vector3.ZERO, Vector3.ZERO)
	used.animator.reset(Vector3.ZERO, 1.0)
	fresh.animator.reset(Vector3.ZERO, 1.0)
	assert_eq(ends[0], 1, "dodge_ended on reset")
	for tick in 40:
		var travel := Vector3(0, 0, 4) if tick > 10 else Vector3.ZERO
		var at := travel * maxi(tick - 10, 0) / 60.0
		used.animator.advance(1.0 / 60.0, at, 1.0, travel, travel)
		fresh.animator.advance(1.0 / 60.0, at, 1.0, travel, travel)
		var most := 0.0
		for bone in used.animator.rig.bones.size():
			var one := used.animator.final_pose().rotations[bone]
			var other := fresh.animator.final_pose().rotations[bone]
			var gap := LocomotionMath.rotation_vector(one * other.inverse())
			most = maxf(most, gap.length())
		assert_almost_eq(most, 0.0, 0.0001, "tick %d differs from a new hero" % tick)
	used.free_scene()
	fresh.free_scene()


func test_dodge_without_a_direction_goes_where_the_hero_faces() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	run.animator.reset(Vector3.ZERO, deg_to_rad(90.0))
	var dodge := run.animator.play_dodge(&"dash", Vector3.ZERO, 5.0)
	# A player with rotation.y of 90 degrees looks along -X.
	assert_almost_eq(dodge.direction, Vector3.LEFT)
	run.free_scene()


static func _scenarios() -> Array[StringName]:
	return LocomotionScenarios.ALL + LocomotionScenarios.EXTRA


func _each_run(check: Callable) -> void:
	for scenario in _scenarios():
		for rate in RATES:
			check.call(_run(scenario, rate), "%s at %d Hz" % [scenario, rate])


static func _run(scenario: StringName, rate: int) -> Run:
	var key := "%s %d" % [scenario, rate]
	if not _runs.has(key):
		var run := Run.new(_clips(), CLIPS, _settings())
		run.run(scenario, rate)
		run.free_scene()
		_runs[key] = run
	return _runs[key]


static func _clips() -> ClipLibrary:
	if _library == null:
		_library = ClipLibrary.open(CLIPS)
		_library.add(DODGES)
	return _library


static func _settings() -> LocomotionSettings:
	return load("res://data/animation/hero_locomotion.tres")
