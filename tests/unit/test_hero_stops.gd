extends "res://tests/test_case.gd"
## What the feet do after the player lets go: he brakes, catches himself and stands.
## He does not go on treading the spot (#249).

const Run := preload("res://tests/support/locomotion_run.gd")
const HEROES: Array[String] = ["hero", "shieldmaiden"]
const RATES: Array[int] = [60, 144]
const SPEEDS: Array[float] = [3.0, 4.5, 6.0, 9.0]
## Stops spread over one second of running, so they meet every part of the stride.
const STOPS := 12
## Seconds from letting go to the last landing, and landings until then. When a stop could
## leave the wrong foot in front, he stepped round on the spot afterwards: 1.2 s and five.
const SETTLED := 0.75
const MOST_LANDINGS := 3


func test_the_soldier_stands_soon_after_he_lets_go() -> void:
	_check_stops("hero")


func test_the_shieldmaiden_stands_soon_after_she_lets_go() -> void:
	_check_stops("shieldmaiden")


func _check_stops(who: String) -> void:
	var body := "res://assets/animation/%s_locomotion.glb" % who
	var clips := ClipLibrary.open(body)
	var settings: LocomotionSettings = load("res://data/animation/%s_locomotion.tres" % who)
	for speed in SPEEDS:
		for rate in RATES:
			for i in STOPS:
				var run := Run.new(clips, body, settings)
				var let_go := 0.9 + float(i) / STOPS
				# The clock, the landings after he let go, and the time of the last.
				var seen := {"now": 0.0, "landings": 0, "last": 0.0}
				run.animator.foot_planted.connect(_on_landing.bind(seen, let_go))
				run.drive(let_go + 1.6, rate, _inputs.bind(seen, let_go, speed, i % 3))
				var name := "%s at %.1f m/s, %d Hz, stop %d" % [who, speed, rate, i]
				var settled: float = seen.last - let_go
				assert_true(settled <= SETTLED, "%s: still stepping at %.2f s" % [name, settled])
				assert_true(
					seen.landings <= MOST_LANDINGS, "%s: %d landings" % [name, seen.landings]
				)
				assert_true(run.worst_slide <= 0.01, "%s slides, %s" % [name, run.worst_slide_at])
				assert_true(run.worst_jerk <= 75.0, "%s jolts, %s" % [name, run.worst_jerk_at])
				run.free_scene()


static func _on_landing(_side: int, _at: Vector3, seen: Dictionary, let_go: float) -> void:
	if seen.now >= let_go:
		seen.landings += 1
		seen.last = seen.now


## way 0 is click to move, 1 aims ahead and 2 aims aside.
static func _inputs(
	t: float, _delta: float, seen: Dictionary, let_go: float, speed: float, way: int
) -> LocomotionScenarios.Inputs:
	seen.now = t
	var inputs := LocomotionScenarios.Inputs.new()
	inputs.speed = speed
	inputs.aims = way != 0
	inputs.aim = Vector3.BACK.rotated(Vector3.UP, 1.2 if way == 2 else 0.0)
	inputs.move = Vector3.BACK if t < let_go else Vector3.ZERO
	return inputs
