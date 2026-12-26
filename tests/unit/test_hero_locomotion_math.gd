extends "res://tests/test_case.gd"
## Pure maths behind the hero's movement animation.

const LIMIT := deg_to_rad(46.0)


func test_spring_is_the_same_in_one_tick_or_four() -> void:
	var once := LocomotionMath.spring_decay(1.0, 3.0, 0.08, 1.0 / 30.0)
	var value: Variant = 1.0
	var speed: Variant = 3.0
	for _i in 4:
		var s := LocomotionMath.spring_decay(value, speed, 0.08, 1.0 / 120.0)
		value = s[0]
		speed = s[1]
	assert_almost_eq(value, once[0], 0.0001)
	assert_almost_eq(speed, once[1], 0.001)


func test_damp_halves_every_halflife() -> void:
	assert_almost_eq(LocomotionMath.damp(8.0, 0.0, 0.1, 0.1), 4.0)
	assert_almost_eq(LocomotionMath.damp(8.0, 0.0, 0.1, 0.2), 2.0)


func test_rotation_vector_takes_the_short_way() -> void:
	var q := Quaternion(Vector3.UP, deg_to_rad(350.0))
	var v := LocomotionMath.rotation_vector(q)
	assert_almost_eq(v, Vector3.UP * deg_to_rad(-10.0))
	assert_almost_eq(LocomotionMath.from_rotation_vector(v).angle_to(q), 0.0)


func test_hips_take_their_share_of_the_travel() -> void:
	var offset := LocomotionMath.hips_offset
	assert_almost_eq(offset.call(deg_to_rad(40.0), false, 0.5, LIMIT), deg_to_rad(20.0))
	assert_almost_eq(offset.call(deg_to_rad(90.0), false, 0.5, LIMIT), deg_to_rad(45.0))
	assert_almost_eq(offset.call(deg_to_rad(110.0), false, 0.5, LIMIT), LIMIT)
	# Backpedalling straight back leaves the hips square to the aim.
	assert_almost_eq(offset.call(PI, true, 0.5, LIMIT), 0.0)
	assert_almost_eq(offset.call(deg_to_rad(150.0), true, 0.5, LIMIT), deg_to_rad(-15.0))


func test_soft_limit_never_passes_the_limit() -> void:
	assert_almost_eq(LocomotionMath.soft_limit(0.5, 1.0), 0.5)
	assert_true(LocomotionMath.soft_limit(3.0, 1.0) <= 1.0, "over the limit")
	assert_true(LocomotionMath.soft_limit(-0.9, 1.0) > -0.9, "eases in")


func test_backpedal_needs_a_clear_change() -> void:
	var enter := deg_to_rad(105.0)
	var leave := deg_to_rad(75.0)
	assert_false(LocomotionMath.is_backward(deg_to_rad(90.0), false, enter, leave))
	assert_true(LocomotionMath.is_backward(deg_to_rad(110.0), false, enter, leave))
	assert_true(LocomotionMath.is_backward(deg_to_rad(-90.0), true, enter, leave))
	assert_false(LocomotionMath.is_backward(deg_to_rad(70.0), true, enter, leave))


func test_rate_and_stride_always_cover_the_ground() -> void:
	# A 6 m/s loop: 4 m strides at 1.5 a second.
	for speed: float in [0.5, 1.8, 4.5, 6.0, 8.5, 9.0, 14.0]:
		var split := LocomotionMath.rate_and_stride(speed, 4.0, 1.5, Vector2(0.75, 1.35), 1.4)
		assert_almost_eq(split.x * split.y * 6.0, speed, 0.001, "ground at %s" % speed)
		assert_true(split.y <= 1.4001, "stride at %s" % speed)
	assert_eq(LocomotionMath.rate_and_stride(6.0, 4.0, 1.5, Vector2(0.75, 1.35), 1.4), Vector2.ONE)


func test_windows_wrap_round() -> void:
	assert_true(LocomotionMath.in_window(0.05, 0.9, 0.3))
	assert_false(LocomotionMath.in_window(0.5, 0.9, 0.3))


func test_lean_points_with_the_push_and_is_limited() -> void:
	var lean := LocomotionMath.lean_from_acceleration(Vector3(500, 3, 0), 0.12, 0.3)
	assert_almost_eq(lean, Vector3(0.3, 0, 0), 0.001)
	var up := LocomotionMath.tilt(lean) * Vector3.UP
	assert_true(up.x > 0.0, "should tip toward the push")


func test_knee_angle_reaches_the_distance() -> void:
	var angle := LocomotionMath.knee_angle(0.45, 0.46, 0.7)
	var reached := sqrt(0.45 * 0.45 + 0.46 * 0.46 - 2.0 * 0.45 * 0.46 * cos(angle))
	assert_almost_eq(reached, 0.7)
	assert_true(LocomotionMath.knee_angle(0.45, 0.46, 5.0) <= PI, "never past straight")


func test_curve_between_points() -> void:
	var points := [[0.0, 0.0], [0.5, 2.0], [1.0, 3.0]]
	assert_almost_eq(LocomotionMath.curve_at(points, 0.25), 1.0)
	assert_almost_eq(LocomotionMath.curve_at(points, 9.0), 3.0)


func test_a_step_stays_clear_until_its_last_part() -> void:
	var from_floor := LocomotionMath.step_height.bind(0.0, 0.05)
	assert_almost_eq(from_floor.call(0.0), 0.0)
	assert_true(from_floor.call(0.25) > 0.03, "up early")
	assert_almost_eq(from_floor.call(0.5), 0.05)
	assert_true(from_floor.call(0.8) > 0.035, "still up near the end")
	assert_almost_eq(from_floor.call(1.0), 0.0)
	# One that starts high sinks all the way, but not under the clear height.
	assert_almost_eq(LocomotionMath.step_height(0.0, 0.2, 0.05), 0.2)
	assert_true(LocomotionMath.step_height(0.5, 0.2, 0.05) < 0.2, "sinks")
	assert_almost_eq(LocomotionMath.step_height(1.0, 0.2, 0.05), 0.0)


func test_a_landing_foot_slows_down_to_a_stop() -> void:
	var pace := LocomotionMath.landing_pace
	assert_almost_eq(pace.call(0.05, 0.0, 140.0), 7.1)
	assert_almost_eq(pace.call(-1.0, 0.0, 140.0), 0.1, 0.001, "down: all but still")
	assert_true(pace.call(0.0, 0.2, 140.0) <= 0.51, "a late foot only drifts")


func test_hermite_leaves_and_arrives() -> void:
	var to := Vector3(1, 0, 0)
	assert_eq(LocomotionMath.hermite(Vector3.ZERO, Vector3.UP, to, 0.0, 0.3), Vector3.ZERO)
	assert_eq(LocomotionMath.hermite(Vector3.ZERO, Vector3.UP, to, 1.0, 0.3), to)
