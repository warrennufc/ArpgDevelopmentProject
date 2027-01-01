extends "res://tests/test_case.gd"
## QA (issue #132): planted feet do not make a run look right. A slow jog played
## three times too fast keeps its feet planted and still scurries. So at every
## speed the hero can have, the loops stay near how they were captured and the
## steps near a real runner's. Both are timed from how the steps really go by.

const HERO := "res://assets/animation/hero_locomotion.glb"
const HERO_SETTINGS := "res://data/animation/hero_locomotion.tres"
## The shieldmaiden's own loops (#249), checked by the same limits once they are here.
const HEROINE := "res://assets/animation/shieldmaiden_locomotion.glb"
const HEROINE_SETTINGS := "res://data/animation/shieldmaiden_locomotion.tres"
const RandomPlay := preload("res://tests/support/random_play.gd")

## Spec 0001, "Steps that fit the speed". They are written out here on purpose:
## raising the limits in the hero's settings must not make this test pass.
const SLOWEST_RATE := 0.75
const FASTEST_RATE := 1.35
const LONGEST_STRETCH := 1.25
const MOST_STEPS := 3.85
## The same once he runs faster than BASE_SPEED.
const MOST_FAST_STEPS := 4.25
const LONGEST_STEP := 2.3
## In a turn, a start or a stop the legs may hurry past FASTEST_RATE: this many
## seconds at a time, and gaining no more than this part of a step on that rate.
const LONGEST_HURRY := 0.2
const MOST_EXTRA := 0.2

## Spec 0001: 3.0 m/s is the slowest slow, 6.0 the base and 9.0 the bonus cap.
const BASE_SPEED := 6.0
const SPEEDS: Array[float] = [3.0, 3.6, 3.9, 4.2, 5.1, 6.0, 6.9, 7.8, 9.0]
## Degrees between where he looks and where he goes. 75 is left out: there he
## changes over to backpedalling, so no steady rate can be timed.
const FORWARD: Array[int] = [0, 45, -45, 60, -60]
const OTHER_WAYS: Array[int] = [90, -90, 120, -120, 135, -135, 180]
const TICK_RATES: Array[int] = [60, 120]
const RANDOM_PLAYS := 8
## Issue #393: running faster never means slower steps. Backward they may fall a
## little, because the slow loop itself steps quicker than the fast one.
const MOST_SLOWER_BACKWARD := 0.1
const RISING: Array[int] = [0, 45, -45]
const BACKWARD: Array[int] = [135, -135, 180]

## The start is over after this many seconds; then the steps are timed.
const SETTLE_SECONDS := 1.0
const TIMED_SECONDS := 0.5
## Measuring error allowed on a rate or a stretch.
const TOLERANCE := 0.01


## One hero's loops and the settings they are played with.
class Body:
	var path := ""
	var library: ClipLibrary
	var settings: LocomotionSettings

	func _init(clips: String, tunables: String) -> void:
		path = clips
		library = ClipLibrary.open(clips)
		settings = load(tunables)

	func animator_on(scene: Node) -> HeroAnimator:
		var animator := HeroAnimator.new()
		animator.settings = settings
		animator.setup(scene.find_children("*", "Skeleton3D", true, false)[0], library)
		return animator


## How the loops were played at one steady speed.
class Playback:
	var speed := 0.0
	var rate := 0.0
	var stretch := 0.0
	var steps := 0.0
	## Metres a second the stretched, sped-up steps cover.
	var ground := 0.0

	## Every limit of the spec that is broken, in words; empty if none is.
	func faults() -> String:
		var found := PackedStringArray()
		if rate < SLOWEST_RATE - TOLERANCE or rate > FASTEST_RATE + TOLERANCE:
			found.append("rate %.2f" % rate)
		if stretch > LONGEST_STRETCH + TOLERANCE:
			found.append("stretch %.2f" % stretch)
		var most := MOST_STEPS if speed <= BASE_SPEED else MOST_FAST_STEPS
		if steps > most + TOLERANCE:
			found.append("%.2f steps a second" % steps)
		if speed / steps > LONGEST_STEP + TOLERANCE:
			found.append("%.2f metres a step" % (speed / steps))
		return ", ".join(found)


static var _bodies: Array[Body] = []


func test_forward_runs_keep_the_limits_at_every_speed() -> void:
	_check_ways(FORWARD)


func test_other_directions_keep_the_limits_at_every_speed() -> void:
	_check_ways(OTHER_WAYS)


func test_steps_never_slow_down_as_he_speeds_up() -> void:
	for body in _all():
		for degrees: int in RISING + BACKWARD:
			var allowed := MOST_SLOWER_BACKWARD if BACKWARD.has(degrees) else 0.0
			var quickest := 0.0
			for quarter in range(12, 37):
				var speed := quarter * 0.25
				var steps := _play(body, speed, degrees, 60).steps
				quickest = maxf(quickest, steps)
				assert_true(
					steps >= quickest * (1.0 - allowed) - TOLERANCE,
					(
						"%s, %d degrees off the aim: %.2f steps a second at %.2f m/s after %.2f"
						% [body.path.get_file(), degrees, steps, speed, quickest]
					)
				)


func test_hurried_steps_stay_short_under_random_play() -> void:
	for body in _all():
		for speed: float in [3.0, 6.0, 9.0]:
			for tick_rate in TICK_RATES:
				_check_hurry(body, speed, tick_rate)


func test_a_jog_played_as_the_run_is_caught() -> void:
	# The setup issue #132 was written about: one 1.955 m/s jog for every speed.
	var jog := Body.new(HERO, HERO_SETTINGS)
	for clip: ClipLibrary.Clip in jog.library.loops():
		if clip.name != &"run":
			jog.library.clips.erase(clip.name)
	jog.library.clip(&"run").native_speed = 1.955
	assert_eq(_play(jog, 1.8, 0, 60).faults(), "", "the jog at its own speed is fine")
	for speed: float in [6.0, 9.0]:
		assert_true(_play(jog, speed, 0, 60).faults() != "", "a jog at %.1f m/s got past" % speed)


func test_a_loop_sped_up_in_its_file_is_caught() -> void:
	# Its own rate looks fine then, so only the steps he takes give it away.
	var hurried := Body.new(HERO, HERO_SETTINGS)
	for clip: ClipLibrary.Clip in hurried.library.loops():
		if clip.name != &"run_fast":
			hurried.library.clips.erase(clip.name)
	var run := hurried.library.clip(&"run_fast")
	run.length *= 0.5
	var played := _play(hurried, 6.0, 0, 60)
	assert_almost_eq(played.rate, 1.0, TOLERANCE)
	assert_true(played.faults().contains("steps a second"), "got: '%s'" % played.faults())


func _check_ways(ways: Array[int]) -> void:
	for body in _all():
		for degrees in ways:
			for speed in SPEEDS:
				for tick_rate in TICK_RATES:
					var played := _play(body, speed, degrees, tick_rate)
					var what := (
						"%s, %.1f m/s, %d degrees off the aim, %d Hz"
						% [body.path.get_file(), speed, degrees, tick_rate]
					)
					assert_eq(played.faults(), "", what)
					assert_almost_eq(played.ground, speed, speed * 0.03, what + ": ground")


func _check_hurry(body: Body, speed: float, tick_rate: int) -> void:
	var delta := 1.0 / tick_rate
	var most_ticks := roundi(LONGEST_HURRY * tick_rate)
	var hurried := false
	for number in RANDOM_PLAYS:
		var scene := ClipLibrary.load_scene(body.path)
		var animator := body.animator_on(scene)
		var capsule := LocomotionScenarios.Capsule.new()
		var play := RandomPlay.new(number)
		var ticks := 0
		var extra := 0.0
		var longest := 0
		var most_extra := 0.0
		for tick in int(RandomPlay.SECONDS * tick_rate):
			var inputs: LocomotionScenarios.Inputs = play.inputs(tick * delta, delta)
			inputs.speed = speed
			capsule.drive(animator, inputs, delta)
			# His own step, not the change of phase: setting off picks a new phase.
			var over := animator._phase_step - FASTEST_RATE * animator._mixer.cadence * delta
			if animator.state != HeroAnimator.State.MOVING or over <= 0.0001:
				ticks = 0
				extra = 0.0
				continue
			hurried = true
			ticks += 1
			extra += over * 2.0
			longest = maxi(longest, ticks)
			most_extra = maxf(most_extra, extra)
		animator.free()
		scene.free()
		var what := (
			"%s, %.1f m/s, %d Hz, random play %d" % [body.path.get_file(), speed, tick_rate, number]
		)
		assert_true(longest <= most_ticks, "%s: hurries for %d ticks" % [what, longest])
		assert_true(most_extra <= MOST_EXTRA, "%s: %.2f of a step extra" % [what, most_extra])
	assert_true(hurried, "random play at %.1f m/s never hurried him, so nothing was tested" % speed)


## Runs the hero straight on and times the steps.
func _play(body: Body, speed: float, degrees: int, tick_rate: int) -> Playback:
	var scene := ClipLibrary.load_scene(body.path)
	var animator := body.animator_on(scene)
	var capsule := LocomotionScenarios.Capsule.new()
	var inputs := LocomotionScenarios.Inputs.new()
	inputs.move = Vector3.BACK
	inputs.aim = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(degrees))
	inputs.speed = speed
	var delta := 1.0 / tick_rate
	for _tick in int(SETTLE_SECONDS * tick_rate):
		capsule.drive(animator, inputs, delta)
	var cycles := 0.0
	var phase := animator.phase
	for _tick in int(TIMED_SECONDS * tick_rate):
		capsule.drive(animator, inputs, delta)
		cycles += fposmod(animator.phase - phase, 1.0)
		phase = animator.phase
	var mixer := animator._mixer
	var played := Playback.new()
	played.speed = speed
	played.rate = cycles / TIMED_SECONDS / mixer.cadence
	played.stretch = mixer.stretch
	played.steps = cycles / TIMED_SECONDS * 2.0
	played.ground = cycles / TIMED_SECONDS * mixer.stride.length() * mixer.stretch
	animator.free()
	scene.free()
	return played


static func _all() -> Array[Body]:
	if _bodies.is_empty():
		_bodies.append(Body.new(HERO, HERO_SETTINGS))
		if ResourceLoader.exists(HEROINE):
			_bodies.append(Body.new(HEROINE, HEROINE_SETTINGS))
	return _bodies
