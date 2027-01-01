extends "res://tests/test_case.gd"
## Fixture for tools/ci/check_test_runner.sh: marked for the free clock, so five seconds of
## the game must not take five seconds.

const FREE_CLOCK := true


func test_the_clock_runs_free() -> void:
	var start := Time.get_ticks_msec()
	for i in 5 * Engine.physics_ticks_per_second:
		await tree.physics_frame
	var took := (Time.get_ticks_msec() - start) / 1000.0
	assert_true(took < 2.5, "5 s of the game took %.1f s" % took)
