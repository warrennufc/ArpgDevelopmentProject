extends "res://tests/test_case.gd"
## Fixture for tools/ci/check_test_runner.sh: not marked, so the game runs in real time.


func test_the_clock_is_the_real_one() -> void:
	var start := Time.get_ticks_msec()
	for i in Engine.physics_ticks_per_second:
		await tree.physics_frame
	var took := (Time.get_ticks_msec() - start) / 1000.0
	assert_true(took > 0.7, "1 s of the game took %.1f s" % took)
