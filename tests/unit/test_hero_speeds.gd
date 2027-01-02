extends "res://tests/test_case.gd"
## The random plays of test_hero_animator.gd at the speeds between and beyond the
## base of 6 m/s, for both heroes (issue #380): a slowed hero, and one at the cap.

const Run := preload("res://tests/support/locomotion_run.gd")
const RandomPlay := preload("res://tests/support/random_play.gd")
const HEROES: Array[String] = ["hero", "shieldmaiden"]
const RATES: Array[int] = [60, 120]
const RANDOM_RUNS := 14
## Plays in which he lets go of the key while he still turns round. At 4.2 to 4.8 m/s
## they once put a foot down pointing backward under him, and the leg flipped over.
const STOPS_IN_A_TURN: Array[int] = [32, 73]
## Radians a second a bone's turn may change by in one tick; as at 6 m/s.
const MOST_JERK := 75.0
## Degrees a stepping foot may be round from the hips. Past half a turn the knee does
## not know which way to point.
const WIDEST_FOOT := 110.0
## Plays in which a stepping foot goes the furthest round, at these speeds: which play,
## and the most degrees inward and outward from the hips. The hips turn on while the
## foot is in the air, so it is more than `step_inward` and `step_off_hips` themselves.
const WIDE_STEPS := {
	4.5: [[99, 81.0, 90.0], [41, 81.0, 95.0], [214, 81.0, 90.0], [377, 81.0, 95.0]],
	9.0: [[50, 81.0, 101.0], [8, 81.0, 97.0], [103, 81.0, 101.0], [86, 81.0, 97.0]],
}

static var _libraries := {}


func test_the_soldiers_legs_hold_at_every_speed() -> void:
	# test_hero_animator.gd has him at 6 m/s.
	for speed: float in [3.0, 4.5, 9.0]:
		_check("hero", speed)


func test_the_shieldmaidens_legs_hold_at_every_speed() -> void:
	for speed: float in [3.0, 4.5, 6.0, 9.0]:
		_check("shieldmaiden", speed)


func test_a_step_on_the_spot_never_goes_backward_under_him() -> void:
	for hero in HEROES:
		for dice in STOPS_IN_A_TURN:
			var run := _new_run(hero)
			var feet := run.animator.feet
			var most := [0.0]
			var play := RandomPlay.new(dice)
			var ask := func(t: float, delta: float) -> LocomotionScenarios.Inputs:
				for foot in feet:
					if foot.is_stepping():
						var off := absf(wrapf(foot.yaw - run.animator.hips_yaw, -PI, PI))
						most[0] = maxf(most[0], rad_to_deg(off))
				return _at_speed(play, t, delta, 4.5)
			run.drive(RandomPlay.SECONDS, 120, ask)
			run.free_scene()
			var name := "%s, random run %d" % [hero, dice]
			assert_true(most[0] > 0.0, name + " never stepped")
			assert_true(most[0] <= WIDEST_FOOT, "%s: foot %.0f degrees round" % [name, most[0]])


func test_a_stepping_foot_turns_less_inward_than_outward() -> void:
	for hero in HEROES:
		for speed: float in WIDE_STEPS:
			for wide: Array in WIDE_STEPS[speed]:
				var most := _widest_steps(hero, wide[0], speed)
				var name := "%s, %.1f m/s, random run %d" % [hero, speed, wide[0]]
				assert_true(most.x > 30.0 and most.y > 30.0, name + " hardly turned a foot")
				assert_true(most.x <= wide[1], "%s: %.1f degrees inward" % [name, most.x])
				assert_true(most.y <= wide[2], "%s: %.1f degrees outward" % [name, most.y])


func test_a_stop_in_a_turn_goes_on_the_short_way_round() -> void:
	# He lets go at 0.86 s in this play, his hips 141 degrees short of the aim. Each
	# foot once chose its own way round, and the hips swung to and fro between them.
	var run := _new_run("hero")
	var animator := run.animator
	var play := RandomPlay.new(STOPS_IN_A_TURN[1])
	var hips := [0.0, 0.0, 0.0]
	var ask := func(t: float, delta: float) -> LocomotionScenarios.Inputs:
		if t > 0.87:
			assert_eq(animator.state, HeroAnimator.State.STANDING)
			var turned := wrapf(animator.hips_yaw - hips[0], -PI, PI)
			hips[1] += maxf(turned, 0.0)
			hips[2] -= minf(turned, 0.0)
		hips[0] = animator.hips_yaw
		return _at_speed(play, t, delta, 4.5)
	run.drive(1.25, 60, ask)
	run.free_scene()
	assert_true(rad_to_deg(hips[1]) > 60.0, "turned %.0f degrees" % rad_to_deg(hips[1]))
	assert_true(rad_to_deg(hips[2]) < 10.0, "and %.0f back" % rad_to_deg(hips[2]))


## Most degrees a stepping foot points inward (x) and outward (y) from the hips.
func _widest_steps(hero: String, dice: int, speed: float) -> Vector2:
	var run := _new_run(hero)
	var play := RandomPlay.new(dice)
	var most: Array[Vector2] = [Vector2.ZERO]
	var ask := func(t: float, delta: float) -> LocomotionScenarios.Inputs:
		for side: int in [HeroRig.LEFT, HeroRig.RIGHT]:
			var foot := run.animator.feet[side]
			if foot.is_stepping():
				var out := rad_to_deg(wrapf(foot.yaw - run.animator.hips_yaw, -PI, PI))
				if side == HeroRig.RIGHT:
					out = -out
				most[0] = most[0].max(Vector2(-out, out))
		return _at_speed(play, t, delta, speed)
	run.drive(RandomPlay.SECONDS, 120, ask)
	run.free_scene()
	return most[0]


func _check(hero: String, speed: float) -> void:
	for rate in RATES:
		for dice: int in range(RANDOM_RUNS) + STOPS_IN_A_TURN:
			var run := _new_run(hero)
			var play := RandomPlay.new(dice)
			var ask := func(t: float, delta: float) -> LocomotionScenarios.Inputs:
				return _at_speed(play, t, delta, speed)
			run.drive(RandomPlay.SECONDS, rate, ask)
			run.free_scene()
			var name := "%s, %.1f m/s, %d Hz, random run %d" % [hero, speed, rate, dice]
			assert_true(
				run.worst_jerk <= MOST_JERK,
				"%s jolts %.0f rad/s, %s" % [name, run.worst_jerk, run.worst_jerk_at]
			)
			assert_true(
				run.worst_slide <= 0.01,
				"%s slides %.1f cm, %s" % [name, run.worst_slide * 100.0, run.worst_slide_at]
			)
			assert_true(
				run.worst_skim <= 0.05,
				"%s skims %.1f cm, %s" % [name, run.worst_skim * 100.0, run.worst_skim_at]
			)


static func _at_speed(
	play: RandomPlay, t: float, delta: float, speed: float
) -> LocomotionScenarios.Inputs:
	var now := play.inputs(t, delta)
	now.speed = speed
	return now


static func _new_run(hero: String) -> Run:
	var clips := "res://assets/animation/%s_locomotion.glb" % hero
	if not _libraries.has(hero):
		_libraries[hero] = ClipLibrary.open(clips)
	return Run.new(_libraries[hero], clips, load("res://data/animation/%s_locomotion.tres" % hero))
