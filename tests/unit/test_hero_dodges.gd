extends "res://tests/test_case.gd"
## Dodges out of a run: into them at any point of the stride, out of them from a
## standstill, and when nothing can hit the hero. Measured on the committed clips.

const Run := preload("res://tests/support/locomotion_run.gd")
const CLIPS := "res://assets/animation/hero_locomotion.glb"
const DODGES := "res://assets/animation/hero_dodges.glb"
const RATES: Array[int] = [60, 120]
const KINDS: Array[StringName] = [&"leap", &"dash", &"blink"]

static var _library: ClipLibrary


func test_a_dodge_from_any_point_of_the_stride_keeps_the_feet_true() -> void:
	# All through a stride, with another aim and another way out each time.
	for kind in KINDS:
		for rate in RATES:
			for step in range(0, 40, 3):
				var run := _dodge_mid_stride(kind, rate, 1.0 + step / 60.0, step)
				var name := "%s at %d Hz, step %d" % [kind, rate, step]
				assert_true(
					run.worst_skim <= 0.05,
					"%s skims %.1f cm, %s" % [name, run.worst_skim * 100.0, run.worst_skim_at]
				)
				assert_true(
					run.worst_slide <= 0.01,
					"%s slides %.1f cm, %s" % [name, run.worst_slide * 100.0, run.worst_slide_at]
				)
				assert_true(
					run.worst_jerk <= 80.0,
					"%s jerks by %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
				)


func test_a_dodge_straight_back_from_any_point_of_the_stride_does_not_jerk() -> void:
	for kind: StringName in [&"leap", &"dash"]:
		for rate in RATES:
			for step in range(0, 40, 5):
				var run := Run.new(_clips(), CLIPS, _settings())
				var at := 1.0 + step / 60.0
				run.drive(at + 1.2, rate, _turned_inputs.bind(kind, at, 180))
				run.free_scene()
				var name := "%s back at %d Hz, step %d" % [kind, rate, step]
				assert_true(run.worst_slide <= 0.01, name + " slides, " + run.worst_slide_at)
				assert_true(
					run.worst_jerk <= 80.0,
					"%s jerks by %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
				)


func test_a_dodge_out_of_a_run_turns_him_no_faster_than_a_body_can() -> void:
	# He runs and dodges aside or back, then runs on as before, with another aim each
	# time: the chest and head turn from there, not from the way he runs. The hips
	# used to whip round at 1700 degrees a second, going in and again coming out
	# (#275). A real jump with a turn in it spins at about 500 to 700. A dash is over
	# in a third of a second, so it may turn a little harder.
	var limits := {&"leap": 600.0, &"dash": 800.0, &"blink": 600.0}
	for kind in KINDS:
		for turn: int in [90, 180, -90]:
			for step in 12:
				var at := 1.0 + step * 0.05
				var rate := RATES[step % 2]
				var fastest := {&"hips": 0.0, &"chest": 0.0, &"first": 0.0, &"after": 0.0}
				fastest[&"landed"] = 0.0
				var run := Run.new(_clips(), CLIPS, _settings())
				for tick in int((at + 1.2) * rate):
					var inputs := _turned_inputs(float(tick) / rate, 1.0 / rate, kind, at, turn)
					inputs.aim = inputs.aim.rotated(Vector3.UP, step * 0.85)
					_note_turn(run, inputs, 1.0 / rate, fastest)
				run.free_scene()
				var name := "%s at %d degrees, %d Hz, step %d" % [kind, turn, rate, step]
				for part: StringName in [&"hips", &"chest"]:
					var most: float = limits[kind] * (1.0 if part == &"hips" else 1.6)
					assert_true(
						fastest[part] <= most,
						"%s: %s turn at %.0f degrees a second" % [name, part, fastest[part]]
					)
				assert_true(
					fastest[&"after"] <= 500.0,
					"%s: comes out at %.0f degrees a second" % [name, fastest[&"after"]]
				)
				assert_true(fastest[&"first"] > 60.0, name + " does not answer on the first tick")
				assert_true(
					fastest[&"landed"] <= 5.0 or kind != &"leap",
					"%s lands %.0f degrees off its way" % [name, fastest[&"landed"]]
				)


func test_a_leap_or_dash_away_from_the_aim_keeps_his_face_to_it() -> void:
	# Running at the aim, running backward from it, and standing. He used to turn his
	# back to the enemy in the dodge, and round again after it.
	for kind: StringName in [&"leap", &"dash"]:
		for rate in RATES:
			for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.ZERO]:
				for turn: int in [180, 135, -135]:
					var run := Run.new(_clips(), CLIPS, _settings())
					var worst := {&"hips": 0.0, &"chest": 0.0}
					for tick in int(2.0 * rate):
						var t := float(tick) / rate
						var inputs := LocomotionScenarios.Inputs.new()
						inputs.aim = Vector3.RIGHT
						inputs.move = way
						if t >= 0.8:
							inputs.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(turn))
						if tick == ceili(0.8 * rate):
							inputs.dodge = kind
						run.capsule.drive(run.animator, inputs, 1.0 / rate)
						if t < 0.8:
							continue
						var hips := absf(wrapf(run.animator.hips_yaw - PI / 2.0, -PI, PI))
						var chest := wrapf(
							run.animator.hips_yaw + run.animator.twist() - PI / 2.0, -PI, PI
						)
						worst[&"hips"] = maxf(worst[&"hips"], rad_to_deg(hips))
						worst[&"chest"] = maxf(worst[&"chest"], rad_to_deg(absf(chest)))
					run.free_scene()
					var name := (
						"%s %d degrees off the aim, %d Hz, from %s" % [kind, turn, rate, way]
					)
					assert_true(
						worst[&"hips"] <= 180.0 - absf(turn) + 12.0,
						"%s: hips %.0f degrees off the aim" % [name, worst[&"hips"]]
					)
					assert_true(
						worst[&"chest"] <= 20.0,
						"%s: chest %.0f degrees off the aim" % [name, worst[&"chest"]]
					)


func test_only_a_dodge_away_from_the_aim_goes_backward() -> void:
	# The turn off the aim, whether the chest keeps to it, and what is expected.
	var cases := [
		[0, true, false],
		[90, true, false],
		[135, true, true],
		[180, true, true],
		[180, false, false],
	]
	for kind in KINDS:
		for case: Array in cases:
			var run := Run.new(_clips(), CLIPS, _settings())
			var inputs := LocomotionScenarios.Inputs.new()
			inputs.aim = Vector3.RIGHT
			inputs.aims = case[1]
			for _tick in 60:
				run.capsule.drive(run.animator, inputs, 1.0 / 60.0)
			var facing := LocomotionMath.direction_of(run.animator.hips_yaw)
			if case[1]:
				facing = inputs.aim
			var toward := facing.rotated(Vector3.UP, deg_to_rad(case[0]))
			var dodge := run.animator.play_dodge(kind, toward, 5.0)
			var expected: bool = case[2] and kind != &"blink"
			assert_eq(dodge.backward, expected, "%s %s" % [kind, case])
			run.free_scene()


func test_a_backward_dodge_keeps_every_rule_of_the_forward_one() -> void:
	# Spec 0006 has one set of numbers for each dodge, whichever way he faces.
	for kind: StringName in [&"leap", &"dash"]:
		var on := HeroDodge.create(_clips(), kind, Vector3.RIGHT, 5.0)
		var back := HeroDodge.create(_clips(), kind, Vector3.RIGHT, 5.0, true)
		assert_false(on.backward, "%s forward" % kind)
		assert_true(back.backward, "%s backward" % kind)
		assert_almost_eq(back.facing(), Vector3.LEFT)
		assert_eq(back.duration(), on.duration(), "%s length" % kind)
		assert_eq(back.cancel_from(), on.cancel_from(), "%s control returns" % kind)
		for moment: StringName in on.events():
			if not moment.begins_with("foot_plant"):
				assert_eq(back.events()[moment], on.events()[moment], "%s %s" % [kind, moment])
		for tick in 80:
			var t := tick / 120.0
			assert_almost_eq(back.travel(t), on.travel(t), 0.0001, "%s at %.3f s" % [kind, t])


func test_a_dodge_aside_or_back_does_not_spin_a_planted_foot() -> void:
	for kind in KINDS:
		for turn: int in [90, 180, -90]:
			for step in 8:
				var at := 1.0 + step * 0.08
				var run := Run.new(_clips(), CLIPS, _settings())
				run.drive(at + 1.2, 60, _turned_inputs.bind(kind, at, turn))
				run.free_scene()
				var spin := rad_to_deg(run.most_spin)
				var name := "%s at %d degrees, step %d" % [kind, turn, step]
				assert_true(
					spin <= 25.0, "%s spins %.0f degrees, %s" % [name, spin, run.most_spin_at]
				)
				assert_true(
					run.worst_slide <= 0.01,
					"%s slides %.1f cm, %s" % [name, run.worst_slide * 100.0, run.worst_slide_at]
				)


func test_a_blink_has_a_foot_on_the_floor_when_it_vanishes() -> void:
	# From every tick of a stride: straight on, to the side and back.
	const DELTA := 1.0 / 60.0
	for turn in 3:
		for start in 36:
			var at := 0.9 + start * DELTA
			var toward := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
			var run := Run.new(_clips(), CLIPS, _settings())
			var inputs := LocomotionScenarios.Inputs.new()
			inputs.aims = false
			inputs.move = Vector3.RIGHT
			for _tick in roundi(at / DELTA):
				run.capsule.drive(run.animator, inputs, DELTA)
			inputs.move = toward
			inputs.dodge = &"blink"
			var height := INF
			for _tick in 12:
				run.capsule.drive(run.animator, inputs, DELTA)
				inputs.dodge = &""
				if run.animator.is_hidden():
					break
				height = minf(run.animator.feet[0].height, run.animator.feet[1].height)
			var name := "%d degrees at %.2f s" % [turn * 90, at]
			assert_true(run.animator.is_hidden(), name + " never vanished")
			assert_true(height < 0.01, "%s: both feet %.1f cm up" % [name, height * 100.0])
			run.free_scene()


func test_a_blink_out_of_a_backpedal_does_not_wring_a_planted_foot() -> void:
	# Found when run_back_fast landed (#192): the hips turned half round on feet that
	# a blink keeps on the floor, up to 76 degrees off them.
	for rate in RATES:
		for off_aim: int in [90, 135, 180, -135]:
			for step in range(0, 40, 4):
				var at := 1.0 + step / 60.0
				var run := Run.new(_clips(), CLIPS, _settings())
				run.drive(at + 0.6, rate, _backpedal_inputs.bind(at, off_aim))
				run.free_scene()
				var twist := rad_to_deg(run.most_foot_twist)
				var what := "%d degrees off the aim at %d Hz, step %d" % [off_aim, rate, step]
				assert_true(
					twist <= 60.0, "%s: %.0f degrees, %s" % [what, twist, run.most_foot_twist_at]
				)


func test_a_blink_ends_facing_its_way_on_slow_frames_too() -> void:
	# He is hidden for 1/60 s, which a slower frame can step right over.
	for rate: int in [24, 30, 45, 60, 120]:
		for step in 8:
			var at := 1.0 + step / 90.0
			var run := Run.new(_clips(), CLIPS, _settings())
			var worst := 0.0
			for tick in int((at + 0.24) * rate):
				var inputs := _backpedal_inputs(float(tick) / rate, 1.0 / rate, at, 180)
				run.capsule.drive(run.animator, inputs, 1.0 / rate)
				var dodge := run.animator.dodge
				if dodge != null and dodge.has_vanished():
					var way := LocomotionMath.yaw_of(dodge.direction)
					worst = maxf(worst, absf(wrapf(run.animator.hips_yaw - way, -PI, PI)))
			run.free_scene()
			assert_true(
				worst < 0.01,
				"%d fps, step %d: %.0f degrees off its way" % [rate, step, rad_to_deg(worst)]
			)


func test_out_of_a_dodge_he_starts_again_from_zero() -> void:
	# Spec 0001 and issue #88.
	for kind in KINDS:
		for rate in RATES:
			var speeds: Array[float] = []
			var run := Run.new(_clips(), CLIPS, _settings())
			var ask := func(t: float, delta: float) -> LocomotionScenarios.Inputs:
				speeds.append(run.capsule.velocity.length())
				return _mid_stride_inputs(t, delta, kind, 0.5, 0)
			run.drive(2.0, rate, ask)
			var end := speeds.rfind(0.0)
			var name := "%s at %d Hz" % [kind, rate]
			assert_true(end > rate / 2, name + " never stood still in the dodge")
			var most := LocomotionScenarios.Capsule.ACCELERATION / rate
			assert_true(
				speeds[end + 1] <= most + 0.001,
				"%s starts off at %.1f m/s" % [name, speeds[end + 1]]
			)
			assert_almost_eq(speeds[-1], 6.0, 0.01, name + " is back at a run")
			run.free_scene()


func test_dash_and_blink_name_the_time_nothing_can_hit() -> void:
	var dash := HeroDodge.create(_clips(), &"dash", Vector3.RIGHT, 5.0).events()
	assert_almost_eq(dash[&"invulnerable_start"], 0.0)
	assert_almost_eq(dash[&"invulnerable_end"], 0.25)
	var blink := HeroDodge.create(_clips(), &"blink", Vector3.RIGHT, 6.0).events()
	assert_almost_eq(blink[&"invulnerable_start"], 0.0)
	assert_almost_eq(blink[&"invulnerable_end"], blink[&"appear"])
	assert_almost_eq(blink[&"invulnerable_end"], 1.0 / 6.0, 0.001)


func test_every_moment_of_a_dodge_falls_on_its_own_tick() -> void:
	# Ticks from the press at 60 and 120 Hz, as listed for Gameplay on issue #17.
	var expected := {
		&"leap": {&"takeoff": [7, 14], &"land": [33, 66], &"free": [38, 76]},
		&"dash": {&"invulnerable_end": [15, 30], &"free": [21, 41]},
		&"blink":
		{
			&"vanish": [9, 18],
			&"moved": [9, 18],
			&"hidden": [9, 18],
			&"appear": [10, 20],
			&"invulnerable_end": [10, 20],
			&"shown": [10, 20],
			&"free": [16, 32],
		},
	}
	for kind in KINDS:
		for column in RATES.size():
			var ticks := _ticks_of_moments(kind, RATES[column])
			for moment: StringName in expected[kind]:
				assert_eq(
					ticks.get(moment, -1),
					expected[kind][moment][column],
					"%s %s at %d Hz" % [kind, moment, RATES[column]]
				)


func test_a_held_move_key_takes_over_on_the_tick_a_dodge_allows_it() -> void:
	var expected := {&"leap": [38, 76], &"dash": [21, 41], &"blink": [16, 32]}
	for kind in KINDS:
		for column in RATES.size():
			var run := Run.new(_clips(), CLIPS, _settings())
			var inputs := LocomotionScenarios.Inputs.new()
			inputs.move = Vector3.RIGHT
			inputs.dodge = kind
			var free := 0
			for tick in range(1, 200):
				run.capsule.drive(run.animator, inputs, 1.0 / RATES[column])
				inputs.dodge = &""
				if run.animator.dodge.can_cancel():
					free = tick
					break
			var name := "%s at %d Hz" % [kind, RATES[column]]
			assert_eq(free, expected[kind][column], name)
			run.capsule.drive(run.animator, inputs, 1.0 / RATES[column])
			assert_true(run.capsule.velocity.length() > 0.0, name + " does not set off")
			run.free_scene()


## Runs one tick and keeps the fastest turns, in degrees a second: first is that of
## the chest on the first tick of the dodge (of any bone if he goes backward and has
## no turn to make), after that of the hips once it is over,
## landed how far off its way he lands.
func _note_turn(
	run: Run, inputs: LocomotionScenarios.Inputs, delta: float, fastest: Dictionary
) -> void:
	var animator := run.animator
	var hips := animator.hips_yaw
	var twist := animator.twist()
	var was_gone := animator.dodge != null and animator.dodge.has_vanished()
	var before := animator.final_pose().rotations.duplicate()
	run.capsule.drive(animator, inputs, delta)
	var dodge := animator.dodge
	if dodge != null and dodge.has_vanished() and not was_gone:
		# Out of sight he turns at once.
		return
	if inputs.dodge == &"" and fastest[&"first"] == 0.0:
		# Still on the run before it.
		return
	var turned := wrapf(animator.hips_yaw - hips, -PI, PI)
	var chest := rad_to_deg(absf(turned + animator.twist() - twist)) / delta
	fastest[&"hips"] = maxf(fastest[&"hips"], rad_to_deg(absf(turned)) / delta)
	fastest[&"chest"] = maxf(fastest[&"chest"], chest)
	if inputs.dodge != &"":
		fastest[&"first"] = chest
		if dodge.backward:
			fastest[&"first"] = _most_turned(before, animator.final_pose().rotations) / delta
	if dodge == null and fastest[&"first"] > 0.0:
		fastest[&"after"] = maxf(fastest[&"after"], rad_to_deg(absf(turned)) / delta)
	if dodge != null and dodge.has_landed():
		var off := wrapf(animator.hips_yaw - LocomotionMath.yaw_of(dodge.facing()), -PI, PI)
		fastest[&"landed"] = maxf(fastest[&"landed"], rad_to_deg(absf(off)))


## The furthest any bone turned about its parent, in degrees.
func _most_turned(from: Array[Quaternion], to: Array[Quaternion]) -> float:
	var most := 0.0
	for i in from.size():
		most = maxf(most, rad_to_deg(from[i].angle_to(to[i])))
	return most


## The tick each moment of a dodge comes on, counted from 1. moved is when travel()
## jumps, hidden and shown are when the body goes and returns, free is can_cancel().
func _ticks_of_moments(kind: StringName, rate: int) -> Dictionary:
	var dodge := HeroDodge.create(_clips(), kind, Vector3.RIGHT, 6.0)
	var ticks := {}
	var now := [0]
	var note := func(moment: StringName) -> void:
		assert_true(not ticks.has(moment), "%s %s came twice" % [kind, moment])
		ticks[moment] = now[0]
	dodge.reached.connect(note)
	while not dodge.is_over():
		now[0] += 1
		dodge.advance(1.0 / rate)
		if dodge.teleports() and not ticks.has(&"moved") and dodge.travel(dodge.seconds) > 0.0:
			note.call(&"moved")
		if dodge.is_hidden() and not ticks.has(&"hidden"):
			note.call(&"hidden")
		if ticks.has(&"hidden") and not dodge.is_hidden() and not ticks.has(&"shown"):
			note.call(&"shown")
		if dodge.can_cancel() and not ticks.has(&"free"):
			note.call(&"free")
	return ticks


## A run to the right with a dodge at a chosen moment. step picks the aim and the
## way out of the dodge; 0 is straight on.
func _dodge_mid_stride(kind: StringName, rate: int, at: float, step: int) -> Run:
	var run := Run.new(_clips(), CLIPS, _settings())
	run.drive(at + 1.2, rate, _mid_stride_inputs.bind(kind, at, step))
	run.free_scene()
	return run


## A run to the right at the aim, with a dodge turn degrees off it.
static func _turned_inputs(
	t: float, delta: float, kind: StringName, at: float, turn: int
) -> LocomotionScenarios.Inputs:
	var inputs := LocomotionScenarios.Inputs.new()
	inputs.aim = Vector3.RIGHT
	inputs.move = Vector3.RIGHT
	if t + 0.0001 >= at and t < at + 0.1:
		inputs.move = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(turn))
	if t + 0.0001 >= at and t - delta + 0.0001 < at:
		inputs.dodge = kind
	return inputs


static func _mid_stride_inputs(
	t: float, delta: float, kind: StringName, at: float, step: int
) -> LocomotionScenarios.Inputs:
	var inputs := LocomotionScenarios.Inputs.new()
	inputs.aim = Vector3.RIGHT.rotated(Vector3.UP, step * 0.85)
	inputs.move = (
		Vector3.RIGHT if t < at + 0.1 else Vector3.RIGHT.rotated(Vector3.UP, step * PI / 4.0)
	)
	if t + 0.0001 >= at and t - delta + 0.0001 < at:
		inputs.dodge = kind
	return inputs


static func _backpedal_inputs(
	t: float, delta: float, at: float, off_aim: int
) -> LocomotionScenarios.Inputs:
	var inputs := LocomotionScenarios.Inputs.new()
	inputs.move = Vector3.RIGHT
	inputs.aim = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(off_aim))
	if t + 0.0001 >= at and t - delta + 0.0001 < at:
		inputs.dodge = &"blink"
	return inputs


static func _clips() -> ClipLibrary:
	if _library == null:
		_library = ClipLibrary.open(CLIPS)
		_library.add(DODGES)
	return _library


static func _settings() -> LocomotionSettings:
	return load("res://data/animation/hero_locomotion.tres")
