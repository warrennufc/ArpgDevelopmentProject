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
const MOST_STEPS := 3.75
## The same once he runs faster than BASE_SPEED.
const MOST_FAST_STEPS := 4.25
const LONGEST_STEP := 2.3
## In a turn, a start or a stop the legs may hurry past FASTEST_RATE: this many
## seconds at a time, and this share of the time.
const LONGEST_HURRY := 0.2
const MOST_HURRY := 0.08

## Spec 0001: 3.0 m/s is the slowest slow, 6.0 the base and 9.0 the bonus cap.
const BASE_SPEED := 6.0
const SPEEDS: Array[float] = [3.0, 4.2, 5.1, 6.0, 6.9, 7.8, 9.0]
## Degrees between where he looks and where he goes. 75 is left out: there he
## changes over to backpedalling, so no steady rate can be timed.
const FORWARD: Array[int] = [0, 45, -45, 60, -60]
const OTHER_WAYS: Array[int] = [90, -90, 120, -120, 135, -135, 180]
const TICK_RATES: Array[int] = [60, 120]
const RANDOM_PLAYS := 12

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


func test_hurried_steps_are_short_and_rare_under_random_play() -> void:
	for body in _all():
		for speed: float in [3.0, 6.0, 9.0]:
			_check_hurry(body, speed)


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
					assert_almost_eq(played.ground, speed, speed * 0.03, what + ": ground covered")


func _check_hurry(body: Body, speed: float) -> void:
	var tick_rate := 60
	var delta := 1.0 / tick_rate
	var moving := 0
	var hurried := 0
	var longest := 0
	for number in RANDOM_PLAYS:
		var scene := ClipLibrary.load_scene(body.path)
		var animator := body.animator_on(scene)
		var capsule := LocomotionScenarios.Capsule.new()
		var play := RandomPlay.new(number)
		var in_a_row := 0
		var phase := animator.phase
		for tick in int(RandomPlay.SECONDS * tick_rate):
			var inputs: LocomotionScenarios.Inputs = play.inputs(tick * delta, delta)
			inputs.speed = speed
			capsule.drive(animator, inputs, delta)
			var cycles := fposmod(animator.phase - phase, 1.0) * tick_rate
			phase = animator.phase
			if animator.state != HeroAnimator.State.MOVING:
				in_a_row = 0
				continue
			moving += 1
			if cycles / animator._mixer.cadence <= FASTEST_RATE + TOLERANCE:
				in_a_row = 0
				continue
			hurried += 1
			in_a_row += 1
			longest = maxi(longest, in_a_row)
		animator.free()
		scene.free()
	var what := "%s at %.1f m/s" % [body.path.get_file(), speed]
	assert_true(moving > RANDOM_PLAYS * tick_rate, what + " hardly moved")
	assert_true(longest * delta <= LONGEST_HURRY, "%s hurries %d ticks" % [what, longest])
	var share := float(hurried) / maxf(moving, 1.0)
	assert_true(share <= MOST_HURRY, "%s hurries %.1f%% of the time" % [what, share * 100.0])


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
