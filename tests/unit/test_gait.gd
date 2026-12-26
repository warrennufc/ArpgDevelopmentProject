extends "res://tests/test_case.gd"
## Gait groups, footfall order and stride scaling, with no scene.


func _offsets(legs: int, quad_gait := 0.0, wave := 0.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(legs)
	Gait.fill_offsets(out, legs, quad_gait, wave)
	return out


func _fewest_down(offsets: PackedFloat32Array, duty: float) -> int:
	var fewest := offsets.size()
	for i in 1000:
		fewest = mini(fewest, Gait.feet_down(offsets, i / 1000.0, duty))
	return fewest


func test_two_legs_alternate() -> void:
	assert_eq(_offsets(2), PackedFloat32Array([0.0, 0.5]))


func test_six_legs_make_two_tripods() -> void:
	# Left front, right middle, left back against the other three.
	assert_eq(_offsets(6), PackedFloat32Array([0.0, 0.5, 0.5, 0.0, 0.0, 0.5]))
	assert_eq(_fewest_down(_offsets(6), 0.55), 3)


func test_eight_legs_make_two_rippling_tetrapods() -> void:
	var plain := _offsets(8)
	var first_group := 0
	for i in 8:
		first_group += 1 if plain[i] == 0.0 else 0
		assert_true(plain[i] != plain[i ^ 1], "left and right of pair alternate")
		if i >= 2:
			assert_true(plain[i] != plain[i - 2], "neighbours on a side alternate")
	assert_eq(first_group, 4)
	var rippled := _offsets(8, 0.0, 0.05)
	assert_almost_eq(rippled[6] - plain[6], 0.15, 0.0001, "back pair lags")


func test_crab_always_keeps_three_feet_down() -> void:
	# Grapsid crabs on land "almost never" have fewer than three.
	var motion: CreatureMotionData = load("res://data/animation/shellback_crab.tres")
	var offsets := _offsets(8, 0.0, motion.wave)
	assert_true(_fewest_down(offsets, motion.duty_slow) >= 4)
	assert_true(_fewest_down(offsets, motion.duty_fast) >= 3)


func test_horse_walk_is_a_lateral_sequence() -> void:
	# Touchdown order: left hind, left fore, right hind, right fore.
	var walk := _offsets(4, Gait.Quad.WALK)
	assert_eq(walk, PackedFloat32Array([0.25, 0.75, 0.0, 0.5]))
	assert_true(_fewest_down(walk, 0.63) >= 2)


func test_horse_trot_moves_in_diagonal_pairs() -> void:
	var trot := _offsets(4, Gait.Quad.TROT)
	assert_eq(Gait.phase(0.0, trot[0]), Gait.phase(0.0, trot[3]))
	assert_eq(Gait.phase(0.0, trot[1]), Gait.phase(0.0, trot[2]))


func test_canter_and_gallop_leave_the_ground_once_a_stride() -> void:
	assert_eq(_fewest_down(_offsets(4, Gait.Quad.GALLOP), 0.28), 0)
	var canter := _offsets(4, Gait.Quad.CANTER)
	assert_true(canter[2] < canter[3] and canter[3] < canter[1], "hind, pair, lead")


func test_no_leg_steps_backwards_between_gaits() -> void:
	# A gait change slides offsets; each may only move part of a stride.
	for gait in 3:
		var a := _offsets(4, gait)
		var b := _offsets(4, gait + 1)
		for i in 4:
			assert_true(absf(a[i] - b[i]) <= 0.4, "leg %d, gait %d" % [i, gait])


func test_stride_scales_with_leg_length() -> void:
	# Same Froude number: twice the leg, twice the stride.
	var small := Gait.stride_length(1.0, 0.5, 2.3, 0.3, 0.1)
	var big := Gait.stride_length(sqrt(2.0), 1.0, 2.3, 0.3, 0.1)
	assert_almost_eq(big / small, 2.0, 0.001)
	assert_true(Gait.stride_length(3.0, 1.0, 2.3, 0.3, 0.1) > big, "faster is longer")


func test_gait_choice_has_a_dead_band() -> void:
	var changes := PackedFloat32Array([0.5, 1.5, 3.0])
	assert_eq(Gait.pick_quad(0.1, Gait.Quad.WALK, changes), Gait.Quad.WALK)
	assert_eq(Gait.pick_quad(0.52, Gait.Quad.WALK, changes), Gait.Quad.WALK)
	assert_eq(Gait.pick_quad(0.52, Gait.Quad.TROT, changes), Gait.Quad.TROT)
	assert_eq(Gait.pick_quad(9.0, Gait.Quad.WALK, changes), Gait.Quad.GALLOP)
	assert_eq(Gait.pick_quad(0.0, Gait.Quad.GALLOP, changes), Gait.Quad.WALK)


func test_swing_lift_starts_and_ends_on_the_ground() -> void:
	assert_almost_eq(Gait.swing_lift(0.0), 0.0)
	assert_almost_eq(Gait.swing_lift(1.0), 0.0)
	assert_true(Gait.swing_lift(0.3) > Gait.swing_lift(0.7), "peaks early")
