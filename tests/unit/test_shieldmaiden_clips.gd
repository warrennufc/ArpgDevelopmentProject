extends "res://tests/test_case.gd"
## The shieldmaiden's own clips (#249) under the same animator as the soldier's: the
## same names, times and distances, so that the choice of hero changes no rule, and
## feet and knees that hold on her shorter legs.

const Run := preload("res://tests/support/locomotion_run.gd")
const RandomPlay := preload("res://tests/support/random_play.gd")
const HIS := "res://assets/animation/hero_%s.glb"
const HERS := "res://assets/animation/shieldmaiden_%s.glb"
const LIBRARIES: Array[String] = ["locomotion", "dodges", "hits"]
const RATES: Array[int] = [60, 120]
const KINDS: Array[StringName] = [&"leap", &"dash", &"blink"]
## His knees may change speed by 80 rad/s in a dodge. At the same speed over the
## ground a leg 0.901 as long turns that much faster.
const MOST_JERK := 80.0 / 0.901

static var _library: ClipLibrary


func test_her_clips_say_the_same_to_the_rules_as_his() -> void:
	for library in LIBRARIES:
		var his := ClipLibrary.read_json((HIS % library).get_basename() + ".clips.json")
		var hers := ClipLibrary.read_json((HERS % library).get_basename() + ".clips.json")
		assert_eq(hers.keys(), his.keys(), library)
		for clip: String in his:
			for key: String in ["frames", "fps", "direction", "style", "cancel_from", "events"]:
				assert_eq(hers[clip].get(key), his[clip].get(key), "%s %s" % [clip, key])
			# A walk's own speed goes with the legs: the animator plays it that much faster.
			if his[clip].get("native_speed"):
				var share: float = hers[clip]["native_speed"] / his[clip]["native_speed"]
				assert_true(share >= 0.89 and share <= 1.0, "%s at %.2f of his" % [clip, share])
			if library == "dodges":
				assert_eq(hers[clip]["travel"], his[clip]["travel"], clip + " travel")


func test_her_feet_hold_in_every_scenario() -> void:
	for scenario: StringName in LocomotionScenarios.LENGTHS:
		var run := _run()
		run.run(scenario, 120)
		run.free_scene()
		_check(run, scenario, 100.0 if scenario.begins_with("dodge") else 55.0)


func test_her_feet_hold_under_random_keys_and_aim() -> void:
	for rate in RATES:
		for dice in 12:
			var run := _run()
			run.drive(RandomPlay.SECONDS, rate, RandomPlay.new(dice).inputs)
			run.free_scene()
			_check(run, "random run %d at %d Hz" % [dice, rate], 75.0)


func test_her_dodges_out_of_a_run_do_not_jerk() -> void:
	# Forward and straight back, all through a stride. With his settings a knee that
	# was nearly straight snapped by up to 107.
	for kind in KINDS:
		for turn: int in [0, 180]:
			for step in range(1, 40, 3):
				var at := 1.0 + step / 60.0
				var run := _run()
				run.drive(at + 1.2, 120, _dodge_inputs.bind(kind, at, turn))
				run.free_scene()
				_check(run, "%s at %d degrees, step %d" % [kind, turn, step], MOST_JERK)


func _check(run: Run, name: String, most_jerk: float) -> void:
	assert_true(run.worst_skim <= 0.05, "%s skims, %s" % [name, run.worst_skim_at])
	assert_true(run.worst_slide <= 0.01, "%s slides, %s" % [name, run.worst_slide_at])
	assert_true(run.lowest >= -0.005, "%s sank %.1f cm" % [name, run.lowest * -100.0])
	assert_true(rad_to_deg(run.least_knee) > 3.0, name + " locks a knee")
	assert_true(rad_to_deg(run.most_ankle) < 42.0, name + " folds an ankle too far")
	assert_true(
		run.worst_jerk <= most_jerk,
		"%s jerks by %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
	)


static func _dodge_inputs(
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


static func _run() -> Run:
	if _library == null:
		_library = ClipLibrary.open(HERS % "locomotion")
		_library.add(HERS % "dodges")
	var settings: LocomotionSettings = load("res://data/animation/shieldmaiden_locomotion.tres")
	return Run.new(_library, HERS % "locomotion", settings)
