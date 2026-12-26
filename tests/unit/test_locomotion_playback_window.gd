extends "res://tests/test_case.gd"
## QA (issue #132): planted feet do not make a run look right. A slow jog played
## three times too fast keeps its feet planted and still scurries. So at every
## speed the hero can have, no loop may be played or stretched far from how it
## was captured. Rates are measured from how fast the steps really go by.

const CLIPS := "res://assets/animation/hero_locomotion.glb"
const SETTINGS := "res://data/animation/hero_locomotion.tres"

## PLACEHOLDER (#132): the window until Design puts one in spec 0001. These are
## written out here on purpose: raising the limits in the hero's settings must
## not make this test pass.
const SLOWEST_RATE := 0.75
const FASTEST_RATE := 1.35
const LONGEST_STRIDE := 1.6

## PLACEHOLDER (#192): sideways and backward there is no loop fast enough for a
## speed bonus. Above this speed those directions may reach this rate and no more.
const KNOWN_GAP_FROM := 7.0
const KNOWN_GAP_RATE := 1.75

## Spec 0001: 1.8 m/s is the slowest slow, 6.0 the base and 9.0 the bonus cap.
const SPEEDS: Array[float] = [1.8, 2.4, 3.0, 4.2, 5.1, 6.0, 6.9, 7.8, 9.0]
## Degrees between where he looks and where he goes. 75 is left out: there he
## changes over to backpedalling, so no steady rate can be timed.
const FORWARD: Array[int] = [0, 30, -30, 60, -60]
const OTHER_WAYS: Array[int] = [90, -90, 120, -120, 150, -150, 180]
const TICK_RATES: Array[int] = [60, 120]

## The start is over after this many seconds; then the steps are timed.
const SETTLE_SECONDS := 1.0
const TIMED_SECONDS := 0.5
## Measuring error allowed on a rate or a stretch.
const TOLERANCE := 0.01

static var _library: ClipLibrary


## How the loops were played at one steady speed.
class Playback:
	var rate := 0.0
	var stretch := 0.0
	## Metres a second the stretched, sped-up steps cover.
	var ground := 0.0

	func fits(fastest: float) -> bool:
		return (
			rate >= SLOWEST_RATE - TOLERANCE
			and rate <= fastest + TOLERANCE
			and stretch <= LONGEST_STRIDE + TOLERANCE
		)


func test_forward_runs_stay_inside_the_window_at_every_speed() -> void:
	for degrees in FORWARD:
		for speed in SPEEDS:
			_check(speed, degrees, FASTEST_RATE)


func test_other_directions_stay_inside_the_window_but_for_the_known_gap() -> void:
	for degrees in OTHER_WAYS:
		for speed in SPEEDS:
			_check(speed, degrees, FASTEST_RATE if speed < KNOWN_GAP_FROM else KNOWN_GAP_RATE)


func test_a_jog_played_as_the_run_is_caught() -> void:
	# The setup issue #132 was written about: one 1.955 m/s jog for every speed.
	var jog := _open()
	for clip: ClipLibrary.Clip in jog.loops():
		if clip.name != &"run":
			jog.clips.erase(clip.name)
	jog.clip(&"run").native_speed = 1.955
	assert_true(_play(jog, 1.8, 0, 60).fits(FASTEST_RATE), "the jog at its own speed is fine")
	for speed: float in [6.0, 9.0]:
		var played := _play(jog, speed, 0, 60)
		assert_false(played.fits(FASTEST_RATE), "a %.2fx jog got past" % played.rate)


func _check(speed: float, degrees: int, fastest: float) -> void:
	if _library == null:
		_library = _open()
	for tick_rate in TICK_RATES:
		var played := _play(_library, speed, degrees, tick_rate)
		var what := (
			"%.1f m/s, %d degrees off the aim, %d Hz: rate %.2f, stride %.2f"
			% [speed, degrees, tick_rate, played.rate, played.stretch]
		)
		assert_true(played.fits(fastest), what + " is outside the window")
		assert_almost_eq(played.ground, speed, speed * 0.03, what + " does not cover the ground")


## Runs the hero straight on and times the steps.
func _play(library: ClipLibrary, speed: float, degrees: int, tick_rate: int) -> Playback:
	var body := ClipLibrary.load_scene(CLIPS)
	var animator := HeroAnimator.new()
	animator.settings = load(SETTINGS)
	animator.setup(body.find_children("*", "Skeleton3D", true, false)[0], library)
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
	played.rate = cycles / TIMED_SECONDS / mixer.cadence
	played.stretch = mixer.stretch
	played.ground = cycles / TIMED_SECONDS * mixer.stride.length() * mixer.stretch
	animator.free()
	body.free()
	return played


static func _open() -> ClipLibrary:
	return ClipLibrary.open(CLIPS)
