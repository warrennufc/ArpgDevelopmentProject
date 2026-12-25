extends "res://tests/test_case.gd"
## Dodges measured from every part of the stride, and the rules Gameplay reads
## from them. The scripted scenarios are in test_hero_animator.gd.

const Run := preload("res://tests/support/locomotion_run.gd")
const CLIPS := "res://assets/animation/hero_locomotion.glb"
const DODGES := "res://assets/animation/hero_dodges.glb"
const RATES: Array[int] = [60, 120]

static var _library: ClipLibrary


func test_dodges_from_every_part_of_the_stride_keep_the_feet_clean() -> void:
	# The scripted scenarios start each dodge at one moment of the stride only.
	const STARTS := 12
	for kind: StringName in LocomotionScenarios.Capsule.DODGE_METRES:
		for rate in RATES:
			for i in STARTS:
				var at := 0.9 + 0.6 * i / STARTS
				var run := Run.new(_clips(), CLIPS, _settings())
				run.run_inputs(2.0, rate, _run_and_dodge.bind(kind, at, i * TAU / 8.0))
				run.free_scene()
				var name := "%s at %.2f s, %d Hz" % [kind, at, rate]
				assert_true(
					run.worst_skim <= 0.05,
					"%s skims %.1f cm, %s" % [name, run.worst_skim * 100.0, run.worst_skim_at]
				)
				assert_true(
					run.longest_low_skim <= 0.2,
					(
						"%s skims %.1f cm low, %s"
						% [name, run.longest_low_skim * 100.0, run.longest_low_skim_at]
					)
				)
				assert_true(
					run.worst_jerk <= 80.0,
					"%s jerks by %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
				)


func test_a_blink_has_a_foot_on_the_floor_when_it_vanishes() -> void:
	# Whatever part of the stride it starts from, and which way it goes.
	for i in 36:
		var at := 0.9 + i / 60.0
		var turn := PI / 2.0 * (i % 3)
		var run := Run.new(_clips(), CLIPS, _settings())
		var delta := 1.0 / 60.0
		var height := INF
		for tick in int((at + 0.2) / delta):
			var inputs := _run_and_dodge(tick * delta + 0.0001, delta, &"blink", at, turn)
			if inputs.dodge != &"":
				inputs.move = Vector3.RIGHT.rotated(Vector3.UP, turn)
			run.capsule.drive(run.animator, inputs, delta)
			if run.animator.is_hidden():
				break
			height = minf(run.animator.feet[0].height, run.animator.feet[1].height)
		assert_true(run.animator.is_hidden(), "no blink at %.2f s" % at)
		run.free_scene()
		assert_true(
			height < 0.01,
			"%.0f degrees at %.2f s: feet %.1f cm up" % [rad_to_deg(turn), at, height * 100.0]
		)


func test_the_capsule_leaves_a_dodge_from_zero_speed() -> void:
	for kind: StringName in LocomotionScenarios.Capsule.DODGE_METRES:
		for rate in RATES:
			var run := Run.new(_clips(), CLIPS, _settings())
			var delta := 1.0 / rate
			var inputs := LocomotionScenarios.Inputs.new()
			inputs.move = Vector3.RIGHT
			inputs.dodge = kind
			run.capsule.drive(run.animator, inputs, delta)
			inputs.dodge = &""
			var cancel := run.animator.dodge.cancel_from()
			var ticks := 1
			while run.animator.state == HeroAnimator.State.DODGING and ticks < rate * 2:
				assert_almost_eq(run.capsule.velocity, Vector3.ZERO)
				run.capsule.drive(run.animator, inputs, delta)
				ticks += 1
			run.free_scene()
			var name := "%s at %d Hz" % [kind, rate]
			var most := LocomotionScenarios.Capsule.ACCELERATION * delta + 0.001
			assert_true(run.capsule.velocity.length() <= most, name + " leaves at speed")
			assert_almost_eq(ticks * delta, cancel, 2.0 * delta, name + " leaves late")


func test_dash_and_blink_say_when_they_cannot_be_hit() -> void:
	var dash := HeroDodge.create(_clips(), &"dash", Vector3.RIGHT, 5.0).events()
	assert_almost_eq(dash[&"invulnerable_start"], 0.0)
	assert_almost_eq(dash[&"invulnerable_end"], 0.25)
	var blink := HeroDodge.create(_clips(), &"blink", Vector3.RIGHT, 6.0).events()
	assert_almost_eq(blink[&"invulnerable_start"], 0.0)
	assert_almost_eq(blink[&"invulnerable_end"], blink[&"appear"])
	assert_almost_eq(blink[&"invulnerable_end"], 1.0 / 6.0)


## Runs east, dodges at a moment, and leaves the dodge turned by an angle.
static func _run_and_dodge(
	t: float, delta: float, kind: StringName, at: float, turn: float
) -> LocomotionScenarios.Inputs:
	var inputs := LocomotionScenarios.Inputs.new()
	inputs.aims = false
	if t >= 0.2:
		inputs.move = Vector3.RIGHT
	if t >= at and t - delta < at:
		inputs.dodge = kind
	elif t >= at:
		inputs.move = Vector3.RIGHT.rotated(Vector3.UP, turn)
	return inputs


static func _clips() -> ClipLibrary:
	if _library == null:
		_library = ClipLibrary.open(CLIPS)
		_library.add(DODGES)
	return _library


static func _settings() -> LocomotionSettings:
	return load("res://data/animation/hero_locomotion.tres")
