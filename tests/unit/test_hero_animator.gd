extends "res://tests/test_case.gd"
## Drives the hero's animator with the lab's scripted inputs, on the committed
## clips and with no body, and measures the result.

const Run := preload("res://tests/support/locomotion_run.gd")
const CLIPS := "res://assets/animation/hero_locomotion.glb"
const DODGES := "res://assets/animation/hero_dodges.glb"
const RATES: Array[int] = [60, 120]

## Shared by every test: reading the clips takes longer than running them.
static var _library: ClipLibrary
static var _runs := {}


func test_planted_feet_never_slide() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			assert_true(run.stances > 0, name + " never planted a foot")
			assert_true(
				run.worst_slide <= 0.01, "%s slid %.1f cm" % [name, run.worst_slide * 100.0]
			)
	)


func test_feet_stay_above_the_floor() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			assert_true(run.lowest >= -0.02, "%s sank %.1f cm" % [name, run.lowest * -100.0])
	)


func test_knees_never_straighten_past_the_limit() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			assert_true(
				run.least_knee > deg_to_rad(3.0),
				"%s knee bend %.1f degrees" % [name, rad_to_deg(run.least_knee)]
			)
	)


func test_no_bone_jumps() -> void:
	# Starts, pivots and 9 m/s runs legitimately bend knees faster than the loops
	# do; a pop would be well past this at 120 Hz. A dash pulls the capsule off its
	# planted foot at 19 m/s, so its knee opens faster still.
	var in_clips := _fastest_in_clips()
	_each_run(
		func(run: Run, name: String) -> void:
			var limit := in_clips * (4.0 if name.begins_with("dodge") else 2.5)
			assert_true(
				run.fastest_bone <= limit,
				(
					"%s turned %s at %.0f rad/s (limit %.0f) at %.2f s"
					% [name, run.fastest_name, run.fastest_bone, limit, run.fastest_time]
				)
			)
	)


func test_first_tick_after_input_shows() -> void:
	_each_run(
		func(run: Run, name: String) -> void:
			if run.capsule.position.length() > 0.01:
				assert_true(
					run.first_reply > deg_to_rad(1.0),
					"%s first tick turned %.2f degrees" % [name, rad_to_deg(run.first_reply)]
				)
	)


func test_same_motion_at_60_and_120_hz() -> void:
	for scenario in LocomotionScenarios.ALL:
		var slow := _run(scenario, 60)
		var fast := _run(scenario, 120)
		var total := 0.0
		for i in slow.hips_track.size():
			total += slow.hips_track[i].distance_to(fast.hips_track[i])
		var mean := total / slow.hips_track.size()
		assert_true(mean < 0.015, "%s hips differ by %.1f cm" % [scenario, mean * 100.0])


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


func _each_run(check: Callable) -> void:
	for scenario in LocomotionScenarios.ALL:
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


## Fastest any bone turns in the clips themselves, in radians per second.
static func _fastest_in_clips() -> float:
	var scene := ClipLibrary.load_scene(CLIPS)
	var rig := HeroRig.new(scene.find_children("*", "Skeleton3D", true, false)[0])
	var now := rig.new_pose()
	var last := rig.new_pose()
	var fastest := 0.0
	for clip: ClipLibrary.Clip in _clips().clips.values():
		if clip.name == HeroAnimator.IDLE or not clip.loop:
			continue
		var steps := int(clip.length * 60.0)
		for i in steps + 1:
			rig.sample(now, [clip], PackedFloat32Array([1.0]), minf(float(i) / steps, 0.9999))
			for bone in now.rotations.size():
				if i > 0 and bone != rig.hips:
					var turned := now.rotations[bone].angle_to(last.rotations[bone])
					fastest = maxf(fastest, turned * steps / clip.length)
			last.copy_from(now)
	scene.free()
	return fastest
