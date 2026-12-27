extends "res://tests/test_case.gd"
## How the hero changes direction in the middle of a run: his feet come down already
## turned, his hips wait for a foot he stands on, and he still gets round in time.

const Run := preload("res://tests/support/locomotion_run.gd")
const CLIPS := "res://assets/animation/hero_locomotion.glb"
const DODGES := "res://assets/animation/hero_dodges.glb"

static var _library: ClipLibrary


## A foot he stands on turns over the ground only as far as a real one pivots on its
## ball. It used to spin by up to 67 degrees as he changed direction.
func test_feet_on_the_floor_do_not_spin() -> void:
	for scenario in LocomotionScenarios.ALL + LocomotionScenarios.EXTRA:
		for rate: int in [60, 120]:
			var run := Run.new(_clips(), CLIPS, _settings())
			run.run(scenario, rate)
			run.free_scene()
			var spin := rad_to_deg(run.most_spin)
			assert_true(
				spin <= 40.0,
				"%s at %d Hz spins %.0f degrees, %s" % [scenario, rate, spin, run.most_spin_at]
			)


## Every change between two of the eight ways to run, at six moments of the stride.
func test_changes_of_direction_do_not_spin_a_planted_foot() -> void:
	var worst := 0.0
	var worst_at := ""
	var total := 0.0
	var count := 0
	for from in [0, 90, 135, 180]:
		for turn in [45, 90, 135, 180, 225, 270, 315]:
			for part in 6:
				var change := 1.0 + part * 0.115
				var run := Run.new(_clips(), CLIPS, _settings())
				run.drive(
					change + 0.6,
					60,
					func(t: float, _delta: float) -> LocomotionScenarios.Inputs:
						var now := LocomotionScenarios.Inputs.new()
						var way := deg_to_rad(from + (turn if t >= change else 0))
						now.aim = Vector3.FORWARD
						now.move = Vector3.FORWARD.rotated(Vector3.UP, way)
						return now
				)
				run.free_scene()
				total += rad_to_deg(run.most_spin)
				count += 1
				if run.most_spin > worst:
					worst = run.most_spin
					worst_at = "%d to %d at %.2f s" % [from, from + turn, change]
	var mean := total / count
	assert_true(rad_to_deg(worst) <= 35.0, "%.0f degrees, %s" % [rad_to_deg(worst), worst_at])
	assert_true(mean <= 3.0, "%.1f degrees on average" % mean)


func test_hips_come_round_in_time_though_they_wait_for_a_foot() -> void:
	# Click to move, turning right round at eight moments of the stride: within half
	# a second he faces the new way.
	for part in 8:
		var change := 1.0 + part * 0.085
		var run := Run.new(_clips(), CLIPS, _settings())
		run.drive(
			change + 0.5,
			60,
			func(t: float, _delta: float) -> LocomotionScenarios.Inputs:
				var now := LocomotionScenarios.Inputs.new()
				now.aims = false
				now.move = Vector3.RIGHT if t < change else Vector3.LEFT
				return now
		)
		var left := absf(wrapf(run.animator.hips_yaw + PI / 2.0, -PI, PI))
		run.free_scene()
		assert_true(
			left < deg_to_rad(20.0), "%.0f degrees to go, change %d" % [rad_to_deg(left), part]
		)


## Sliding along a wall is slow going, not a corner: no hurried steps on the spot.
func test_he_does_not_hurry_along_a_wall() -> void:
	var run := Run.new(_clips(), CLIPS, _settings())
	var wish := Vector3(1, 0, -1).normalized() * 6.0
	var at := Vector3.ZERO
	var before := 0.0
	for tick in 120:
		var velocity := wish if tick < 60 else Vector3(1.2, 0, 0)
		at += velocity / 60.0
		before = run.animator.phase
		run.animator.advance(1.0 / 60.0, at, 0.0, velocity, wish)
	var steps := fposmod(run.animator.phase - before, 1.0) * 60.0
	run.free_scene()
	assert_true(steps < 1.15, "%.2f strides a second" % steps)


static func _clips() -> ClipLibrary:
	if _library == null:
		_library = ClipLibrary.open(CLIPS)
		_library.add(DODGES)
	return _library


static func _settings() -> LocomotionSettings:
	return load("res://data/animation/hero_locomotion.tres")
