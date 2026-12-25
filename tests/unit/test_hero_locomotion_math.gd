extends "res://tests/test_case.gd"
## Pure maths behind the hero's movement animation.

const LIMIT := deg_to_rad(65.0)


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


func test_hips_follow_the_travel_up_to_the_twist_limit() -> void:
	var offset := LocomotionMath.hips_offset
	assert_almost_eq(offset.call(deg_to_rad(40.0), false, LIMIT), deg_to_rad(40.0))
	assert_almost_eq(offset.call(deg_to_rad(90.0), false, LIMIT), LIMIT)
	# Backpedalling straight back leaves the hips square to the aim.
	assert_almost_eq(offset.call(PI, true, LIMIT), 0.0)
	assert_almost_eq(offset.call(deg_to_rad(150.0), true, LIMIT), deg_to_rad(-30.0))


func test_backpedal_needs_a_clear_change() -> void:
	var enter := deg_to_rad(105.0)
	var leave := deg_to_rad(75.0)
	assert_false(LocomotionMath.is_backward(deg_to_rad(90.0), false, enter, leave))
	assert_true(LocomotionMath.is_backward(deg_to_rad(110.0), false, enter, leave))
	assert_true(LocomotionMath.is_backward(deg_to_rad(-90.0), true, enter, leave))
	assert_false(LocomotionMath.is_backward(deg_to_rad(70.0), true, enter, leave))


func test_direction_weights() -> void:
	var weights := LocomotionMath.direction_weights
	assert_eq(weights.call(0.0), Vector4(1, 0, 0, 0), "forward")
	assert_eq(weights.call(PI), Vector4(0, 0, 1, 0), "back")
	var left: Vector4 = weights.call(-PI / 4.0)
	assert_almost_eq(left[0], 0.5)
	assert_almost_eq(left[3], 0.5)


func test_speed_weights_use_the_two_nearest_loops() -> void:
	var speeds := PackedFloat32Array([1.0, 3.0, 6.0])
	assert_eq(LocomotionMath.speed_weights(speeds, 0.5), PackedFloat32Array([1, 0, 0]))
	assert_eq(LocomotionMath.speed_weights(speeds, 9.0), PackedFloat32Array([0, 0, 1]))
	assert_eq(LocomotionMath.speed_weights(speeds, 4.5), PackedFloat32Array([0, 0.5, 0.5]))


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
	var middle := LocomotionMath.blend_wrapped([0.9, 0.1], [0.5, 0.5], 1.0)
	assert_almost_eq(wrapf(middle, -0.5, 0.5), 0.0)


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


func test_hermite_leaves_and_arrives() -> void:
	var to := Vector3(1, 0, 0)
	assert_eq(LocomotionMath.hermite(Vector3.ZERO, Vector3.UP, to, 0.0, 0.3), Vector3.ZERO)
	assert_eq(LocomotionMath.hermite(Vector3.ZERO, Vector3.UP, to, 1.0, 0.3), to)
